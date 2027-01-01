import 'reflect-metadata';
import type { NestExpressApplication } from '@nestjs/platform-express';
import { Test } from '@nestjs/testing';
import { createLocalJWKSet, exportJWK, generateKeyPair, SignJWT, type CryptoKey } from 'jose';
import { randomBytes } from 'node:crypto';
import pg from 'pg';
import request from 'supertest';
import { AppModule } from '../src/app.module.js';
import { GOOGLE_VERIFIER, GoogleVerifier } from '../src/modules/auth/google-verifier.js';
import { configureApp } from '../src/setup.js';

const CLIENT_ID = 'test-client.apps.googleusercontent.com';
const run = `t${randomBytes(4).toString('hex')}`;

interface Followed {
  id: string;
  official: string | null;
  role: string | null;
  unread: number;
  lastText: string | null;
}

describe('Official accounts (real PostgreSQL)', () => {
  let app: NestExpressApplication;
  let privateKey: CryptoKey;
  const db = new pg.Pool({ connectionString: process.env.DATABASE_URL });
  const subjects: string[] = [];
  const posts: string[] = [];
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
      .compile();
    app = module.createNestApplication<NestExpressApplication>({ bodyParser: false });
    configureApp(app);
    await app.init();
  });

  afterAll(async () => {
    await db.query('DELETE FROM channel_posts WHERE id = ANY($1)', [posts]);
    await db.query(
      `DELETE FROM users WHERE id IN
         (SELECT user_id FROM auth_identities WHERE provider_subject = ANY($1))`,
      [subjects],
    );
    await db.end();
    await app.close();
  });

  it('speaks to everyone, and only an administrator can', async () => {
    const boss = await account('boss');
    const reader = await account('reader');
    await db.query(
      `UPDATE users SET is_admin = true WHERE id =
         (SELECT user_id FROM user_profiles WHERE username_normalized = $1)`,
      [boss.username],
    );
    const followed = async (who: typeof boss) =>
      (
        (await who.get('/v1/channels').expect(200)).body as { channels: Followed[] }
      ).channels.filter((c) => c.official);

    // Whoever runs them sees both, even before anything was published.
    const mine = await followed(boss);
    expect(mine.map((c) => c.official)).toEqual(expect.arrayContaining(['ads', 'team']));
    expect(mine.every((c) => c.role === 'admin')).toBe(true);
    const team = mine.find((c) => c.official === 'team')!.id;
    const ads = mine.find((c) => c.official === 'ads')!.id;
    expect(mine).toEqual(
      expect.arrayContaining([
        expect.objectContaining({ commentsEnabled: false, reactionsEnabled: false }),
      ]),
    );

    // A reader cannot write there.
    await reader.post(`/v1/channels/${team}/posts`).send({ text: 'moi aussi' }).expect(403);

    const text = `Bienvenue ${run}`;
    const sent = await boss.post(`/v1/channels/${team}/posts`).send({ text }).expect(200);
    posts.push((sent.body as { id: string }).id);

    // It reaches everyone without following anything.
    const seen = (await followed(reader)).find((c) => c.official === 'team')!;
    expect(seen.role).toBe('subscriber');
    expect(seen.lastText).toBe(text);
    expect(seen.unread).toBeGreaterThan(0);
    await reader.get(`/v1/channels/${team}/posts`).expect(200);
    expect((await followed(reader)).find((c) => c.official === 'team')!.unread).toBe(0);
    // It can be silenced, not left.
    await reader.put(`/v1/channels/${team}/mute`).send({ muted: true }).expect(204);
    await reader.delete(`/v1/channels/${team}/subscription`).expect(403);

    // A status goes to the statuses, never to the conversation.
    const made = await boss
      .post(`/v1/channels/${ads}/posts`)
      .send({
        text: `Offre ${run}`,
        statusDays: 1,
        statusStyle: { background: 2, font: 0, effect: 'none', motion: 'none' },
      })
      .expect(200);
    const status = (made.body as { id: string }).id;
    posts.push(status);
    const statuses = async (who: typeof boss) =>
      (
        (await who.get('/v1/channels/official/statuses').expect(200)).body as {
          items: { id: string; official: string; views: number | null }[];
        }
      ).items.filter((s) => s.id === status);
    expect((await statuses(reader))[0]).toMatchObject({ official: 'ads', views: null });
    await reader.post(`/v1/channels/official/statuses/${status}/view`).expect(204);
    await reader.post(`/v1/channels/official/statuses/${status}/view`).expect(204);
    expect((await statuses(boss))[0]!.views).toBe(1);
    const talk = (await reader.get(`/v1/channels/${ads}/posts`).expect(200)).body as {
      posts: { id: string }[];
    };
    expect(talk.posts.some((p) => p.id === status)).toBe(false);

    // A channel publishes statuses too, through those who run it.
    const channel = await reader
      .post('/v1/channels')
      .send({ name: 'Mon canal', handle: `off${run.slice(-8)}` })
      .expect(200);
    await reader
      .post(`/v1/channels/${(channel.body as { id: string }).id}/posts`)
      .send({ text: 'a', statusDays: 1 })
      .expect(200);

    // The dashboard does not count them as channels of the public.
    const listed = (await boss.get('/v1/admin/channels?q=GudVib').expect(200)).body as {
      items: { id: string }[];
    };
    expect(listed.items.some((c) => c.id === team)).toBe(false);

    await boss.delete(`/v1/channels/${ads}/posts/${status}`).expect(204);
    expect(await statuses(reader)).toHaveLength(0);

    // "@admin" has statuses for everyone, and no message to all.
    await reader.get('/v1/channels/official/admin').expect(403);
    const gate = await boss.get('/v1/channels/official/admin').expect(200);
    const admin = (gate.body as { id: string }).id;
    await boss.post(`/v1/channels/${admin}/posts`).send({ text: 'à tous' }).expect(403);
    await reader.post(`/v1/channels/${admin}/posts`).send({ text: 'a', statusDays: 1 }).expect(403);
    const own = (
      (
        await boss
          .post(`/v1/channels/${admin}/posts`)
          .send({ text: `Info ${run}`, statusDays: 1 })
          .expect(200)
      ).body as { id: string }
    ).id;
    posts.push(own);
    const all = (await reader.get('/v1/channels/official/statuses').expect(200)).body as {
      items: { id: string; official: string }[];
    };
    expect(all.items.find((i) => i.id === own)?.official).toBe('admin');
    await reader.delete(`/v1/channels/${admin}/posts/${own}`).expect(403);
    await boss.delete(`/v1/channels/${admin}/posts/${own}`).expect(204);
  });
});
