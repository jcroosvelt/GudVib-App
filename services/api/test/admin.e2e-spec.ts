import 'reflect-metadata';
import type { NestExpressApplication } from '@nestjs/platform-express';
import { Test } from '@nestjs/testing';
import { createLocalJWKSet, exportJWK, generateKeyPair, SignJWT, type CryptoKey } from 'jose';
import { randomBytes } from 'node:crypto';
import pg from 'pg';
import request from 'supertest';
import { AppModule } from '../src/app.module.js';
import { isAdminAddress } from '../src/modules/admin/admin-access.js';
import { GOOGLE_VERIFIER, GoogleVerifier } from '../src/modules/auth/google-verifier.js';
import { buildOpenApi, configureApp } from '../src/setup.js';

const CLIENT_ID = 'test-client.apps.googleusercontent.com';
const run = `t${randomBytes(4).toString('hex')}`;
const BOSS = `boss-${run}@example.com`;

interface Item {
  id: string;
  [key: string]: unknown;
}

describe('Administration (real PostgreSQL)', () => {
  let app: NestExpressApplication;
  let privateKey: CryptoKey;
  const db = new pg.Pool({ connectionString: process.env.DATABASE_URL });
  const subjects: string[] = [];
  const http = () => request(app.getHttpServer());

  const as = (token: string) => ({
    get: (url: string) => http().get(url).auth(token, { type: 'bearer' }),
    post: (url: string) => http().post(url).auth(token, { type: 'bearer' }),
    put: (url: string) => http().put(url).auth(token, { type: 'bearer' }),
    patch: (url: string) => http().patch(url).auth(token, { type: 'bearer' }),
    delete: (url: string) => http().delete(url).auth(token, { type: 'bearer' }),
  });

  async function signIn(name: string, email: string, verified = true) {
    const subject = `${run}-${name}`;
    subjects.push(subject);
    const idToken = await new SignJWT({ name, email, email_verified: verified })
      .setProtectedHeader({ alg: 'RS256' })
      .setSubject(subject)
      .setIssuer('https://accounts.google.com')
      .setAudience(CLIENT_ID)
      .setExpirationTime('5m')
      .sign(privateKey);
    return http().post('/v1/auth/google').send({ idToken, platform: 'android' });
  }

  async function account(name: string, email = `${name}-${run}@example.com`) {
    const session = await signIn(name, email);
    expect(session.status).toBe(200);
    const { accessToken, refreshToken } = session.body as {
      accessToken: string;
      refreshToken: string;
    };
    const username = `a${name}${run.slice(-8)}`;
    await as(accessToken).post('/v1/me/profile').send({ username, displayName: name }).expect(201);
    return { username, refreshToken, ...as(accessToken) };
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
      RATE_LIMIT_PER_MINUTE: '100000',
      AUTH_TOKEN_SECRET: randomBytes(32).toString('hex'),
      GOOGLE_CLIENT_IDS: CLIENT_ID,
      ADMIN_EMAILS: BOSS,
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
    delete process.env.ADMIN_EMAILS;
    await db.query('UPDATE feature_flags SET enabled = false');
    await db.query(`DELETE FROM announcements`);
    await db.query(
      `DELETE FROM users WHERE id IN
         (SELECT user_id FROM auth_identities WHERE provider_subject = ANY($1))`,
      [subjects],
    );
    await db.end();
    await app.close();
  });

  const find = async (boss: Awaited<ReturnType<typeof account>>, username: string) => {
    const found = await boss.get(`/v1/admin/users?q=${username}`).expect(200);
    return (found.body as { items: Item[] }).items[0]!;
  };

  it('recognises only a verified address of the list', async () => {
    expect(isAdminAddress(` ${BOSS.toUpperCase()} `, [BOSS])).toBe(true);
    expect(isAdminAddress(null, [BOSS])).toBe(false);
    expect(isAdminAddress('someone@example.com', [])).toBe(false);
    const fake = await signIn('unverified', BOSS, false);
    const token = (fake.body as { accessToken: string }).accessToken;
    await as(token).get('/v1/admin/overview').expect(403);
  });

  it('refuses every administration route to other accounts', async () => {
    const plain = await account('plain');
    const routes = Object.entries(buildOpenApi(app).paths)
      .filter(([path]) => path.startsWith('/v1/admin/'))
      .flatMap(([path, operations]) => Object.keys(operations).map((method) => [method, path]));
    expect(routes.length).toBeGreaterThan(18);
    for (const [method, path] of routes) {
      const url = path!.replace(/\{[^}]+\}/g, '00000000-0000-4000-8000-000000000000');
      const { status } = await plain[method as 'get'](url);
      expect(`${method} ${path} ${status}`).toBe(`${method} ${path} 403`);
    }
    expect((await plain.get('/v1/me').expect(200)).body).toMatchObject({ admin: false });
  });

  it('counts, suspends and lets back in', async () => {
    const boss = await account('boss', BOSS);
    const bad = await account('bad');
    expect((await boss.get('/v1/me').expect(200)).body).toMatchObject({ admin: true });
    const overview = await boss.get('/v1/admin/overview').expect(200);
    expect(overview.body).toMatchObject({ signups: expect.any(Array) as unknown });
    expect((overview.body as { accounts: number }).accounts).toBeGreaterThanOrEqual(2);

    await bad.post(`/v1/users/${boss.username}/report`).send({ reason: 'spam' }).expect(201);
    await boss.post(`/v1/users/${bad.username}/report`).send({ reason: 'harassment' }).expect(201);
    const open = await boss.get('/v1/admin/reports').expect(200);
    const report = (open.body as { items: Item[] }).items.find(
      (r) => r['target'] === bad.username,
    )!;
    await boss
      .post(`/v1/admin/reports/users/${report.id}`)
      .send({ decision: 'suspend' })
      .expect(204);

    await bad.get('/v1/me').expect(401);
    await http().post('/v1/auth/refresh').send({ refreshToken: bad.refreshToken }).expect(401);
    const again = await signIn('bad', `bad-${run}@example.com`);
    expect(again.body).toMatchObject({ error: { code: 'account_suspended' } });

    const user = await find(boss, bad.username);
    expect(user['status']).toBe('suspended');
    await boss.post(`/v1/admin/users/${user.id}/reactivate`).expect(204);
    expect((await signIn('bad', `bad-${run}@example.com`)).status).toBe(200);

    // Nobody locks an administrator out.
    const me = await find(boss, boss.username);
    await boss.post(`/v1/admin/users/${me.id}/suspend`).expect(404);

    const journal = await boss.get('/v1/admin/journal').expect(200);
    expect((journal.body as { items: Item[] }).items.map((l) => l['action'])).toEqual(
      expect.arrayContaining(['user.suspended', 'user.reactivated', 'report.user_suspend']),
    );
  });

  it('moderates channels', async () => {
    const boss = await account('boss2', BOSS);
    const owner = await account('owner');
    const made = await owner
      .post('/v1/channels')
      .send({ name: 'Bruit', handle: `bruit${run.slice(-8)}` })
      .expect(200);
    const id = (made.body as Item).id;
    const post = await owner.post(`/v1/channels/${id}/posts`).send({ text: 'Spam' }).expect(200);
    await boss
      .post(`/v1/channels/${id}/reports`)
      .send({ reason: 'spam', postId: (post.body as Item).id })
      .expect(204);

    const open = await boss.get('/v1/admin/reports').expect(200);
    const report = (open.body as { items: Item[] }).items.find(
      (r) => r['target'] === `bruit${run.slice(-8)}`,
    )!;
    await boss
      .post(`/v1/admin/reports/channels/${report.id}`)
      .send({ decision: 'remove_post' })
      .expect(204);
    const posts = await owner.get(`/v1/channels/${id}/posts`).expect(200);
    expect(posts.body).toMatchObject({ posts: [] });

    await boss.patch(`/v1/admin/channels/${id}`).send({ verified: true }).expect(204);
    expect((await owner.get(`/v1/channels/${id}`).expect(200)).body).toMatchObject({
      verified: true,
    });
    await boss.patch(`/v1/admin/channels/${id}`).send({ suspended: true }).expect(204);
    await owner.get(`/v1/channels/${id}`).expect(404);
  });

  it('answers requests, announces, and turns features off', async () => {
    const boss = await account('boss3', BOSS);
    const someone = await account('ask');
    await someone.post('/v1/support').send({ category: 'idea', message: 'Un jeu ?' }).expect(201);
    const waiting = await boss.get('/v1/admin/support').expect(200);
    const asked = (waiting.body as { items: Item[] }).items.find(
      (s) => s['username'] === someone.username,
    )!;
    await boss.post(`/v1/admin/support/${asked.id}`).send({ reply: 'Bientôt !' }).expect(204);
    expect((await someone.get('/v1/me/support').expect(200)).body).toMatchObject({
      items: [{ details: 'Un jeu ?', reply: 'Bientôt !' }],
    });

    const news = await boss
      .post('/v1/admin/announcements')
      .send({ title: 'Fête', text: 'Bonne année', tone: 'party', days: 3 })
      .expect(201);
    expect((await someone.get('/v1/announcements').expect(200)).body).toMatchObject({
      items: [{ title: 'Fête', tone: 'party' }],
    });
    await boss.delete(`/v1/admin/announcements/${(news.body as Item).id}`).expect(204);
    expect((await someone.get('/v1/announcements').expect(200)).body).toEqual({ items: [] });

    await boss
      .put('/v1/admin/settings/switches/channels.creation_paused')
      .send({ enabled: true })
      .expect(204);
    await someone
      .post('/v1/channels')
      .send({ name: 'Non', handle: `non${run.slice(-8)}` })
      .expect(403);
    await boss
      .put('/v1/admin/settings/switches/signups.closed')
      .send({ enabled: true })
      .expect(204);
    const late = await signIn('late', `late-${run}@example.com`);
    expect(late.body).toMatchObject({ error: { code: 'signups_closed' } });
    // Those who are already there still come in.
    expect((await signIn('ask', `ask-${run}@example.com`)).status).toBe(200);
    await boss.put('/v1/admin/settings/switches/unknown').send({ enabled: true }).expect(404);

    await boss
      .put('/v1/admin/settings/versions/android')
      .send({ minimum: '9.0.0', latest: '1.0.0' })
      .expect(400);
    await boss
      .put('/v1/admin/settings/versions/android')
      .send({ minimum: '0.1.0', latest: '0.1.0' })
      .expect(204);
    expect((await boss.get('/v1/admin/settings').expect(200)).body).toMatchObject({
      switches: [
        { key: 'signups.closed', enabled: true },
        { key: 'channels.creation_paused', enabled: true },
      ],
    });
  });

  it('takes the role back when the address leaves the list', async () => {
    const boss = await account('boss4', BOSS);
    const again = await signIn('boss4', `gone-${run}@example.com`);
    expect(again.status).toBe(200);
    await boss.get('/v1/admin/overview').expect(403);
  });
});
