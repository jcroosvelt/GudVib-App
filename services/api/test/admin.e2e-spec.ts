import 'reflect-metadata';
import type { NestExpressApplication } from '@nestjs/platform-express';
import { Test } from '@nestjs/testing';
import { createLocalJWKSet, exportJWK, generateKeyPair, SignJWT, type CryptoKey } from 'jose';
import { createHash, randomBytes } from 'node:crypto';
import pg from 'pg';
import request from 'supertest';
import { AppModule } from '../src/app.module.js';
import { GOOGLE_VERIFIER, GoogleVerifier } from '../src/modules/auth/google-verifier.js';
import { configureApp } from '../src/setup.js';

const CLIENT_ID = 'test-client.apps.googleusercontent.com';
const run = `a${randomBytes(4).toString('hex')}`;
const ADMIN_EMAIL = `${run}-Boss@Example.test`;

describe('Administration (real PostgreSQL)', () => {
  let app: NestExpressApplication;
  let privateKey: CryptoKey;
  const db = new pg.Pool({ connectionString: process.env.DATABASE_URL });
  const subjects: string[] = [];
  let admin: string;
  let bob: string;
  let bobId: string;

  const http = () => request(app.getHttpServer());

  const idToken = (name: string, email?: string, verified = true) => {
    const subject = `${run}-${name}`;
    subjects.push(subject);
    return new SignJWT(email ? { name, email, email_verified: verified } : { name })
      .setProtectedHeader({ alg: 'RS256' })
      .setSubject(subject)
      .setIssuer('https://accounts.google.com')
      .setAudience(CLIENT_ID)
      .setExpirationTime('5m')
      .sign(privateKey);
  };

  const signIn = async (name: string, email?: string, verified = true) =>
    http()
      .post('/v1/auth/google')
      .send({ idToken: await idToken(name, email, verified), platform: 'android' });

  async function signUp(name: string, email?: string): Promise<string> {
    const session = await signIn(name, email);
    expect(session.status).toBe(200);
    const token = session.body.accessToken as string;
    await call(token)
      .post('/v1/me/profile')
      .send({ username: `${run}${name}`, displayName: name })
      .expect(201);
    return token;
  }

  const call = (token: string) => ({
    get: (url: string) => http().get(url).auth(token, { type: 'bearer' }),
    post: (url: string) => http().post(url).auth(token, { type: 'bearer' }),
    patch: (url: string) => http().patch(url).auth(token, { type: 'bearer' }),
    put: (url: string) => http().put(url).auth(token, { type: 'bearer' }),
    delete: (url: string) => http().delete(url).auth(token, { type: 'bearer' }),
  });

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
      ADMIN_EMAIL_SHA256: createHash('sha256').update(ADMIN_EMAIL.toLowerCase()).digest('hex'),
    });
    const module = await Test.createTestingModule({ imports: [AppModule] })
      .overrideProvider(GOOGLE_VERIFIER)
      .useValue(new GoogleVerifier([CLIENT_ID], jwks))
      .compile();
    app = module.createNestApplication<NestExpressApplication>({ bodyParser: false });
    configureApp(app);
    await app.init();
    admin = await signUp('boss', ADMIN_EMAIL);
    bob = await signUp('bob', `${run}-bob@example.test`);
    const { rows } = await db.query<{ user_id: string }>(
      'SELECT user_id FROM user_profiles WHERE username_normalized = $1',
      [`${run}bob`],
    );
    bobId = rows[0]!.user_id;
  });

  afterAll(async () => {
    await db.query("DELETE FROM feature_flags WHERE key LIKE 'admin.%'");
    await db.query(
      `DELETE FROM users WHERE id IN
         (SELECT user_id FROM auth_identities WHERE provider_subject = ANY($1))`,
      [subjects],
    );
    await db.end();
    await app.close();
  });

  it('is only there for the administrator', async () => {
    expect((await call(admin).get('/v1/me/role').expect(200)).body).toEqual({ admin: true });
    expect((await call(bob).get('/v1/me/role').expect(200)).body).toEqual({ admin: false });
    await call(bob).get('/v1/admin/overview').expect(404);
    await call(bob).post(`/v1/admin/users/${bobId}/suspend`).expect(404);
    await http().get('/v1/admin/overview').expect(401);
    // An address Google does not vouch for gives nothing.
    const other = await signIn('fake', ADMIN_EMAIL, false);
    await call(other.body.accessToken).get('/v1/admin/overview').expect(404);
  });

  it('shows the figures', async () => {
    const { body } = await call(admin).get('/v1/admin/overview').expect(200);
    expect(body.users).toBeGreaterThanOrEqual(2);
    expect(body.signups).toHaveLength(14);
    expect(body.databaseBytes).toBeGreaterThan(0);
  });

  it('suspends and reactivates an account, never an administrator', async () => {
    const found = await call(admin).get(`/v1/admin/users?q=${run}bob`).expect(200);
    expect(found.body.items).toMatchObject([{ id: bobId, status: 'active', admin: false }]);
    await call(admin).post(`/v1/admin/users/${bobId}/suspend`).expect(204);
    await call(bob).get('/v1/me').expect(401);
    const refused = await signIn('bob');
    expect(refused.status).toBe(403);
    expect(refused.body.error.code).toBe('account_suspended');
    await call(admin).post(`/v1/admin/users/${bobId}/reactivate`).expect(204);
    bob = (await signIn('bob')).body.accessToken;
    await call(bob).get('/v1/me').expect(200);
    const self = await call(admin).get(`/v1/admin/users?q=${run}boss`).expect(200);
    await call(admin).post(`/v1/admin/users/${self.body.items[0].id}/suspend`).expect(403);
    await call(admin).post('/v1/admin/users/not-an-id/suspend').expect(400);
  });

  it('publishes an announcement to everyone, then withdraws it', async () => {
    await call(admin)
      .post('/v1/admin/announcements')
      .send({ title: run, text: 'Bonjour à tous', level: 'celebration', days: 3 })
      .expect(204);
    await call(bob).post('/v1/admin/announcements').send({}).expect(404);
    const seen = await call(bob).get('/v1/announcements').expect(200);
    const mine = (seen.body.items as { id: string; title: string }[]).find((a) => a.title === run)!;
    expect(mine).toBeDefined();
    await call(admin).delete(`/v1/admin/announcements/${mine.id}`).expect(204);
    await call(admin).delete(`/v1/admin/announcements/${mine.id}`).expect(404);
  });

  it('answers a request for help', async () => {
    await call(bob).post('/v1/support').send({ category: 'help', message: run }).expect(201);
    const list = await call(admin).get('/v1/admin/support').expect(200);
    const item = (list.body.items as { id: string; request: string }[]).find(
      (s) => s.request === run,
    )!;
    await call(admin)
      .post(`/v1/admin/support/${item.id}/reply`)
      .send({ reply: 'Voici la réponse' })
      .expect(204);
    const mine = await call(bob).get('/v1/me/support').expect(200);
    expect(mine.body.items[0]).toMatchObject({ reply: 'Voici la réponse', closed: true });
  });

  it('handles reports, verifies and suspends a channel', async () => {
    const channel = await call(bob)
      .post('/v1/channels')
      .send({ name: `Canal ${run}`, handle: `${run}chan` })
      .expect(200);
    const id = channel.body.id as string;
    const post = await call(bob).post(`/v1/channels/${id}/posts`).send({ text: 'x' }).expect(200);
    await call(admin).delete(`/v1/admin/posts/${post.body.id}`).expect(404);
    await call(admin)
      .post(`/v1/channels/${id}/reports`)
      .send({ reason: 'spam', postId: post.body.id })
      .expect(204);
    await call(admin)
      .post(`/v1/users/${run}bob/report`)
      .send({ reason: 'spam', details: run })
      .expect(201);
    const reports = (await call(admin).get('/v1/admin/reports').expect(200)).body;
    const account = (reports.accounts as { id: string; details: string }[]).find(
      (r) => r.details === run,
    )!;
    await call(admin)
      .post(`/v1/admin/reports/accounts/${account.id}`)
      .send({ decision: 'dismissed' })
      .expect(204);
    expect((reports.channels as { channelId: string }[]).some((r) => r.channelId === id)).toBe(
      true,
    );
    await call(admin).delete(`/v1/admin/posts/${post.body.id}`).expect(204);
    await call(admin).patch(`/v1/admin/channels/${id}`).send({ verified: true }).expect(204);
    expect((await call(bob).get(`/v1/channels/${id}`).expect(200)).body.verified).toBe(true);
    await call(admin).patch(`/v1/admin/channels/${id}`).send({ suspended: true }).expect(204);
    await call(bob).get(`/v1/channels/${id}`).expect(404);
  });

  it('closes sign-ups and pauses publications, for others than itself', async () => {
    await call(admin)
      .patch('/v1/admin/settings')
      .send({ signupsClosed: true, channelCreationClosed: true })
      .expect(204);
    const refused = await signIn('newcomer');
    expect(refused.body.error.code).toBe('signups_closed');
    expect((await signIn('bob')).status).toBe(200);
    const closed = await call(admin)
      .post('/v1/channels')
      .send({ name: 'x', handle: `${run}closed` })
      .expect(403);
    expect(closed.body.error.code).toBe('channel_creation_closed');
    await call(admin)
      .patch('/v1/admin/settings')
      .send({ signupsClosed: false, channelCreationClosed: false })
      .expect(204);
    expect((await signIn('newcomer')).status).toBe(200);
  });

  it('refuses a minimum version above the latest one', async () => {
    await call(admin)
      .put('/v1/admin/versions/android')
      .send({ minimumVersion: '9.0.0', latestVersion: '0.1.0' })
      .expect(400);
    await call(admin)
      .put('/v1/admin/versions/windows')
      .send({ minimumVersion: '0.1.0', latestVersion: '0.1.0' })
      .expect(400);
  });

  it('keeps a journal and cleans up', async () => {
    await call(admin).post('/v1/admin/clean-up').expect(204);
    const { body } = await call(admin).get('/v1/admin/audit').expect(200);
    const actions = (body.items as { action: string }[]).map((a) => a.action);
    expect(actions).toEqual(expect.arrayContaining(['system.cleaned', 'user.suspended']));
  });
});
