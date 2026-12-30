import 'reflect-metadata';
import type { NestExpressApplication } from '@nestjs/platform-express';
import { Test } from '@nestjs/testing';
import { createLocalJWKSet, exportJWK, generateKeyPair, SignJWT, type CryptoKey } from 'jose';
import { createHash, randomBytes } from 'node:crypto';
import pg from 'pg';
import request from 'supertest';
import { AppModule } from '../src/app.module.js';
import { GOOGLE_VERIFIER, GoogleVerifier } from '../src/modules/auth/google-verifier.js';
import { RELEASE_SOURCE, type ReleaseFile } from '../src/modules/releases/release-source.js';
import { configureApp } from '../src/setup.js';

const CLIENT_ID = 'test-client.apps.googleusercontent.com';
const run = `u${randomBytes(4).toString('hex')}`;

describe('Updates of the application (real PostgreSQL)', () => {
  let app: NestExpressApplication;
  let privateKey: CryptoKey;
  const db = new pg.Pool({ connectionString: process.env.DATABASE_URL });
  const subjects: string[] = [];
  let files: ReleaseFile[] = [];
  const http = () => request(app.getHttpServer());

  const as = (token: string) => ({
    get: (url: string) => http().get(url).auth(token, { type: 'bearer' }),
    post: (url: string) => http().post(url).auth(token, { type: 'bearer' }),
    put: (url: string) => http().put(url).auth(token, { type: 'bearer' }),
    delete: (url: string) => http().delete(url).auth(token, { type: 'bearer' }),
  });

  async function account(name: string) {
    const subject = `${run}-${name}`;
    subjects.push(subject);
    const idToken = await new SignJWT({ name })
      .setProtectedHeader({ alg: 'RS256' })
      .setSubject(subject)
      .setIssuer('https://accounts.google.com')
      .setAudience(CLIENT_ID)
      .setExpirationTime('5m')
      .sign(privateKey);
    const session = await http()
      .post('/v1/auth/google')
      .send({ idToken, platform: 'android' })
      .expect(200);
    const token = (session.body as { accessToken: string }).accessToken;
    const username = `o${name}${run.slice(-8)}`;
    await as(token).post('/v1/me/profile').send({ username, displayName: name }).expect(201);
    return { username, ...as(token) };
  }

  beforeAll(async () => {
    const pair = await generateKeyPair('RS256');
    privateKey = pair.privateKey;
    const jwks = createLocalJWKSet({
      keys: [{ ...(await exportJWK(pair.publicKey)), alg: 'RS256' }],
    });
    Object.assign(process.env, {
      NODE_ENV: 'test',
      PURGE_INTERVAL_SECONDS: '0',
      RATE_LIMIT_PER_MINUTE: '1000',
      AUTH_TOKEN_SECRET: randomBytes(32).toString('hex'),
      GOOGLE_CLIENT_IDS: CLIENT_ID,
    });
    const module = await Test.createTestingModule({ imports: [AppModule] })
      .overrideProvider(GOOGLE_VERIFIER)
      .useValue(new GoogleVerifier([CLIENT_ID], jwks))
      .overrideProvider(RELEASE_SOURCE)
      .useValue({ latest: () => Promise.resolve(files) })
      .compile();
    app = module.createNestApplication<NestExpressApplication>({ bodyParser: false });
    configureApp(app);
    await app.init();
  });

  afterAll(async () => {
    await db.query(`DELETE FROM channel_posts WHERE id IN (SELECT post_id FROM app_releases)`);
    await db.query('DELETE FROM app_releases');
    await db.query(
      `DELETE FROM users WHERE id IN
         (SELECT user_id FROM auth_identities WHERE provider_subject = ANY($1))`,
      [subjects],
    );
    await db.end();
    await app.close();
  });

  it('hands out each new version, from an administrator only', async () => {
    const boss = await account('boss');
    const reader = await account('reader');
    await db.query(
      `UPDATE users SET is_admin = true WHERE id =
         (SELECT user_id FROM user_profiles WHERE username_normalized = $1)`,
      [boss.username],
    );
    const sha256 = createHash('sha256').update('apk').digest('hex');
    const apk = (build: number): ReleaseFile => ({
      name: `GudVib-1.1.${build}-${build}.apk`,
      size: 2048,
      digest: `sha256:${sha256}`,
      url: `https://example.test/GudVib-${build}.apk`,
    });
    const announce = (who: typeof boss) =>
      who.post('/v1/admin/releases').send({ notes: 'Corrections.' });
    const latest = async () =>
      (
        (await reader.get('/v1/app/release').expect(200)).body as {
          release: { build: number; url: string; postId: string; sha256: string } | null;
        }
      ).release;

    await http().get('/v1/app/release').expect(401);
    await reader.get('/v1/admin/releases').expect(404);
    await announce(reader).expect(404);
    expect(await latest()).toBeNull();

    // Nothing is announced without a file, nor one that cannot be checked.
    await announce(boss).expect(409);
    files = [{ ...apk(5), digest: null }];
    await announce(boss).expect(409);
    files = [apk(5)];
    await announce(boss).expect(204);

    const offered = (await latest())!;
    expect(offered).toMatchObject({ build: 5, sha256, url: apk(5).url });
    // Everyone finds the team's message that carries it.
    const channels = (await reader.get('/v1/channels').expect(200)).body as {
      channels: { id: string; official: string | null }[];
    };
    const team = channels.channels.find((c) => c.official === 'team')!.id;
    const posts = (await reader.get(`/v1/channels/${team}/posts`).expect(200)).body as {
      posts: { id: string; text: string }[];
    };
    expect(posts.posts.find((p) => p.id === offered.postId)?.text).toContain('GudVib 1.1.5');

    // Never back, and never twice the same.
    await announce(boss).expect(409);
    files = [apk(4)];
    await announce(boss).expect(409);

    const list = (await boss.get('/v1/admin/releases').expect(200)).body as {
      page: string;
      items: { id: string; status: string }[];
    };
    expect(list.page).toContain('/releases/new');
    expect(list.items[0]).toMatchObject({ status: 'published' });
    await boss.delete(`/v1/admin/releases/${list.items[0]!.id}`).expect(204);
    expect(await latest()).toBeNull();
  });
});
