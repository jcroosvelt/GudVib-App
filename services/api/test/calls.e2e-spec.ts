import 'reflect-metadata';
import type { NestExpressApplication } from '@nestjs/platform-express';
import { Test } from '@nestjs/testing';
import { createLocalJWKSet, exportJWK, generateKeyPair, SignJWT, type CryptoKey } from 'jose';
import { TokenVerifier } from 'livekit-server-sdk';
import { randomBytes } from 'node:crypto';
import pg from 'pg';
import request from 'supertest';
import { AppModule } from '../src/app.module.js';
import { MEDIA_ROOMS } from '../src/modules/meetings/media-rooms.js';
import { GOOGLE_VERIFIER, GoogleVerifier } from '../src/modules/auth/google-verifier.js';
import { configureApp } from '../src/setup.js';
import { befriend } from './support/befriend.js';

// Test values only: no media server is contacted to sign a token.
process.env.COMMUNICATION_MODULES = 'calls';
process.env.LIVEKIT_URL = 'wss://media.example.test';
process.env.LIVEKIT_API_KEY = 'APItest';
process.env.LIVEKIT_API_SECRET = 'test-secret-that-is-long-enough-for-hmac';

const CLIENT_ID = 'test-client.apps.googleusercontent.com';
// Unique per run, so that the searches below only meet this run's accounts.
const run = `c${randomBytes(4).toString('hex')}`;

describe('Calls (real PostgreSQL)', () => {
  let app: NestExpressApplication;
  let privateKey: CryptoKey;
  const db = new pg.Pool({ connectionString: process.env.DATABASE_URL });
  const subjects: string[] = [];
  const asked: string[] = [];

  const http = () => request(app.getHttpServer());

  async function signIn(name: string, deviceId?: string) {
    const subject = `${run}-${name}`;
    subjects.push(subject);
    const idToken = await new SignJWT({ name })
      .setProtectedHeader({ alg: 'RS256' })
      .setSubject(subject)
      .setIssuer('https://accounts.google.com')
      .setAudience(CLIENT_ID)
      .setExpirationTime('5m')
      .sign(privateKey);
    const response = await http()
      .post('/v1/auth/google')
      .send({ idToken, platform: 'android', deviceId })
      .expect(200);
    return response.body as { accessToken: string; refreshToken: string; deviceId: string };
  }

  const call = (token: string) => ({
    get: (url: string) => http().get(url).auth(token, { type: 'bearer' }),
    post: (url: string) => http().post(url).auth(token, { type: 'bearer' }),
    put: (url: string) => http().put(url).auth(token, { type: 'bearer' }),
    patch: (url: string) => http().patch(url).auth(token, { type: 'bearer' }),
  });

  /** Every account of this file is connected to the others. */
  const known: string[] = [];

  async function account(name: string) {
    const session = await signIn(name);
    const username = `c${name}${run.replace(/\W/g, '').slice(-8)}`.toLowerCase();
    await call(session.accessToken)
      .post('/v1/me/profile')
      .send({ username, displayName: name })
      .expect(201);
    known.push(username);
    await befriend(known);
    return { ...session, username };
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
      .overrideProvider(MEDIA_ROOMS)
      .useValue({
        close: async () => void asked.push('close'),
        remove: async (_room: string, identity: string) => void asked.push(identity),
      })
      .compile();
    app = module.createNestApplication<NestExpressApplication>({ bodyParser: false });
    configureApp(app);
    await app.init();
  });

  afterAll(async () => {
    await db.query(
      `DELETE FROM users WHERE id IN
         (SELECT user_id FROM auth_identities WHERE provider_subject = ANY($1))`,
      [subjects],
    );
    await db.end();
    await app.close();
  });

  type Person = Awaited<ReturnType<typeof account>>;

  async function directChat(from: Person, to: Person) {
    const { body } = await call(from.accessToken)
      .post('/v1/chats/direct')
      .send({ username: to.username })
      .expect(200);
    return body.id as string;
  }

  const ring = async (from: Person, chatId: string, media = 'audio') =>
    (await call(from.accessToken).post('/v1/calls').send({ chatId, media }).expect(201)).body as {
      id: string;
      url: string;
      token: string;
    };

  const stateOf = async (who: Person, id: string) =>
    (await call(who.accessToken).get(`/v1/calls/${id}`).expect(200)).body.state as string;

  it('rings, answers once, hangs up and keeps the history', async () => {
    const alice = await account('alice');
    const bruno = await account('bruno');
    const chatId = await directChat(alice, bruno);
    const started = await ring(alice, chatId, 'video');
    const claims = await new TokenVerifier('APItest', process.env.LIVEKIT_API_SECRET!).verify(
      started.token,
    );
    expect(claims.sub).toBe(alice.deviceId);
    expect(claims.video).toMatchObject({ room: started.id, roomJoin: true });

    // The caller cannot answer for the other person.
    await call(alice.accessToken).post(`/v1/calls/${started.id}/answer`).expect(409);
    expect(await stateOf(bruno, started.id)).toBe('ringing');
    await call(bruno.accessToken).post(`/v1/calls/${started.id}/answer`).expect(200);
    await call(bruno.accessToken).post(`/v1/calls/${started.id}/answer`).expect(409);
    // A late "no" from another device leaves the call alone.
    await call(bruno.accessToken).post(`/v1/calls/${started.id}/decline`).expect(204);
    expect(await stateOf(alice, started.id)).toBe('ongoing');

    asked.length = 0;
    await call(bruno.accessToken).post(`/v1/calls/${started.id}/end`).expect(204);
    await call(alice.accessToken).post(`/v1/calls/${started.id}/end`).expect(204);
    expect(asked).toEqual(['close']);

    const mine = (await call(alice.accessToken).get('/v1/calls').expect(200)).body.items;
    expect(mine[0]).toMatchObject({
      id: started.id,
      chatId,
      username: bruno.username,
      media: 'video',
      outgoing: true,
      state: 'ended',
    });
    expect(mine[0].seconds).toBeGreaterThanOrEqual(0);
  });

  it('tells a declined call from a missed one', async () => {
    const alice = await account('dora');
    const bruno = await account('evan');
    const chatId = await directChat(alice, bruno);
    const refused = await ring(alice, chatId);
    await call(bruno.accessToken).post(`/v1/calls/${refused.id}/decline`).expect(204);
    expect(await stateOf(alice, refused.id)).toBe('declined');

    const dropped = await ring(alice, chatId);
    await call(alice.accessToken).post(`/v1/calls/${dropped.id}/end`).expect(204);
    expect(await stateOf(bruno, dropped.id)).toBe('missed');

    const old = await ring(alice, chatId);
    await db.query(
      "UPDATE call_sessions SET created_at = now() - interval '2 minutes' WHERE id = $1",
      [old.id],
    );
    expect(await stateOf(bruno, old.id)).toBe('missed');
    await call(bruno.accessToken).post(`/v1/calls/${old.id}/answer`).expect(409);
  });

  it('refuses strangers and blocked people', async () => {
    const alice = await account('fred');
    const bruno = await account('gina');
    const eve = await account('hugo');
    const chatId = await directChat(alice, bruno);
    const started = await ring(alice, chatId);
    await call(eve.accessToken).post('/v1/calls').send({ chatId, media: 'audio' }).expect(404);
    await call(eve.accessToken).get(`/v1/calls/${started.id}`).expect(404);
    await call(eve.accessToken).post(`/v1/calls/${started.id}/answer`).expect(404);
    await call(eve.accessToken).post(`/v1/calls/${started.id}/end`).expect(404);

    await call(bruno.accessToken).put(`/v1/me/blocks/${alice.username}`).expect(204);
    await call(alice.accessToken).post('/v1/calls').send({ chatId, media: 'audio' }).expect(404);
  });
});
