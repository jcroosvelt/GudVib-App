import 'reflect-metadata';
import type { NestExpressApplication } from '@nestjs/platform-express';
import { Test } from '@nestjs/testing';
import { createLocalJWKSet, exportJWK, generateKeyPair, SignJWT, type CryptoKey } from 'jose';
import { createHash, randomBytes } from 'node:crypto';
import { mkdtemp, rm } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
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
  let directory: string;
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
    directory = await mkdtemp(join(tmpdir(), 'gudvib-release-'));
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
      MEDIA_STORE: 'local',
      MEDIA_DIR: directory,
    });
    const module = await Test.createTestingModule({ imports: [AppModule] })
      .overrideProvider(GOOGLE_VERIFIER)
      .useValue(new GoogleVerifier([CLIENT_ID], jwks))
      .overrideProvider(RELEASE_SOURCE)
      .useValue({ files: () => Promise.resolve(files) })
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
    await rm(directory, { recursive: true, force: true });
    delete process.env.MEDIA_STORE;
  });

  it('hands out each new version, from an administrator only', async () => {
    const boss = await account('boss');
    const reader = await account('reader');
    await db.query(
      `UPDATE users SET is_admin = true WHERE id =
         (SELECT user_id FROM user_profiles WHERE username_normalized = $1)`,
      [boss.username],
    );
    const file = randomBytes(2048);
    const sha256 = createHash('sha256').update(file).digest('hex');
    const version = (build: number) => ({
      version: `1.1.${build}`,
      build,
      size: file.length,
      sha256,
      notes: 'Corrections.',
    });
    const latest = async () =>
      (
        (await reader.get('/v1/app/release').expect(200)).body as {
          release: { build: number; url: string; postId: string } | null;
        }
      ).release;
    const waiting = async () =>
      (
        (await http().get('/v1/app/release/waiting').expect(200)).body as {
          release: { tag: string; url: string; sha256: string } | null;
        }
      ).release;
    const confirm = async () =>
      ((await http().post('/v1/app/release/confirm').expect(200)).body as { done: boolean }).done;

    await http().get('/v1/app/release').expect(401);
    await reader.get('/v1/admin/releases').expect(404);
    await reader.post('/v1/admin/releases').send(version(5)).expect(404);
    expect(await waiting()).toBeNull();

    const { body } = await boss.post('/v1/admin/releases').send(version(5)).expect(200);
    const { id, uploadUrl } = body as { id: string; uploadUrl: string };
    // Nothing waits before the file is there.
    await boss.post(`/v1/admin/releases/${id}/submit`).expect(400);
    expect(await waiting()).toBeNull();
    await http().put(`/v1/${uploadUrl}`).send(file).expect(200);
    await reader.post(`/v1/admin/releases/${id}/submit`).expect(404);
    await boss.post(`/v1/admin/releases/${id}/submit`).expect(204);

    // The robot fetches the file, with no account.
    const next = (await waiting())!;
    expect(next).toMatchObject({ tag: 'v1.1.5-5', sha256 });
    const got = await http().get(`/v1/${next.url}`).buffer(true).expect(200);
    expect(Buffer.from(got.body as Buffer).equals(file)).toBe(true);
    // Nothing is announced until the repository holds that very file.
    expect(await confirm()).toBe(false);
    const published = {
      name: 'GudVib-1.1.5-5.apk',
      size: file.length,
      digest: `sha256:${sha256}`,
      url: 'https://example.test/GudVib.apk',
    };
    files = [{ ...published, digest: `sha256:${'0'.repeat(64)}` }];
    expect(await confirm()).toBe(false);
    expect(await latest()).toBeNull();
    files = [published];
    expect(await confirm()).toBe(true);
    expect(await confirm()).toBe(true);

    const offered = (await latest())!;
    expect(offered).toMatchObject({ build: 5, url: published.url });
    // The website's button follows it, with no account.
    const followed = await http().get('/v1/app/release/download').expect(302);
    expect(followed.headers.location).toBe(published.url);
    expect(await waiting()).toBeNull();
    // Everyone finds the team's message that carries it, once.
    const channels = (await reader.get('/v1/channels').expect(200)).body as {
      channels: { id: string; official: string | null }[];
    };
    const team = channels.channels.find((c) => c.official === 'team')!.id;
    const posts = (await reader.get(`/v1/channels/${team}/posts`).expect(200)).body as {
      posts: { id: string; text: string }[];
    };
    expect(posts.posts.filter((p) => p.text.includes('GudVib 1.1.5'))).toHaveLength(1);
    expect(posts.posts.find((p) => p.id === offered.postId)?.text).toContain('GudVib 1.1.5');

    // Never back, and never twice the same.
    await boss.post('/v1/admin/releases').send(version(5)).expect(409);
    await boss.post('/v1/admin/releases').send(version(4)).expect(409);
    await boss
      .post('/v1/admin/releases')
      .send({ ...version(6), sha256: 'x' })
      .expect(400);

    const list = (await boss.get('/v1/admin/releases').expect(200)).body as {
      items: { id: string; status: string }[];
    };
    expect(list.items[0]).toMatchObject({ id, status: 'published' });
    await boss.delete(`/v1/admin/releases/${id}`).expect(204);
    expect(await latest()).toBeNull();
    // With none online, the button still gives a file.
    const first = await http().get('/v1/app/release/download').expect(302);
    expect(first.headers.location).toContain('/apk/beta/GudVib.apk');
  });
});
