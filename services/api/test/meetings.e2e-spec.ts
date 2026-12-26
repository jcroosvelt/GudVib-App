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

// Test values only: no media server is contacted to sign a token.
process.env.COMMUNICATION_MODULES = 'meetings';
process.env.LIVEKIT_URL = 'wss://media.example.test';
process.env.LIVEKIT_API_KEY = 'APItest';
process.env.LIVEKIT_API_SECRET = 'test-secret-that-is-long-enough-for-hmac';

const CLIENT_ID = 'test-client.apps.googleusercontent.com';
// Unique per run, so that the searches below only meet this run's accounts.
const run = `t${randomBytes(4).toString('hex')}`;

describe('Meetings (real PostgreSQL)', () => {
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

  async function account(name: string) {
    const session = await signIn(name);
    const username = `m${name}${run.replace(/\W/g, '').slice(-8)}`.toLowerCase();
    await call(session.accessToken)
      .post('/v1/me/profile')
      .send({ username, displayName: name })
      .expect(201);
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

  it('gives a signed access to the meeting to whoever has the code', async () => {
    const host = await account('host');
    const guest = await account('guest');
    const { body } = await call(host.accessToken).post('/v1/meetings').expect(201);
    expect(body.code).toMatch(/^[a-z]{3}-[a-z]{4}-[a-z]{3}$/);

    const mine = await call(host.accessToken).post(`/v1/meetings/${body.code}/join`).expect(200);
    const theirs = await call(guest.accessToken).post(`/v1/meetings/${body.code}/join`).expect(200);
    expect(mine.body).toMatchObject({ url: 'wss://media.example.test', host: true });
    expect(theirs.body.host).toBe(false);

    const verifier = new TokenVerifier('APItest', process.env.LIVEKIT_API_SECRET!);
    const a = await verifier.verify(mine.body.token);
    const b = await verifier.verify(theirs.body.token);
    expect(a.video).toMatchObject({ roomJoin: true, room: b.video!.room });
    // Not the code: the room name seen by the media server gives no way in.
    expect(a.video!.room).not.toContain(body.code);
    expect(b.name).toBe(guest.username);
    expect(b.sub).toBe(guest.deviceId);
  });

  it('refuses unknown, expired and blocked access, and anonymous calls', async () => {
    const host = await account('owner');
    const other = await account('other');
    const { body } = await call(host.accessToken).post('/v1/meetings').expect(201);
    await call(other.accessToken).post('/v1/meetings/zzz-zzzz-zzz/join').expect(404);
    await call(other.accessToken).post('/v1/meetings/nonsense/join').expect(404);
    await http().post(`/v1/meetings/${body.code}/join`).expect(401);

    await call(host.accessToken).put(`/v1/me/blocks/${other.username}`).expect(204);
    await call(other.accessToken).post(`/v1/meetings/${body.code}/join`).expect(404);

    await db.query("UPDATE meetings SET expires_at = now() - interval '1 minute' WHERE code = $1", [
      body.code,
    ]);
    await call(host.accessToken).post(`/v1/meetings/${body.code}/join`).expect(404);
  });

  it('lets only the host put someone out or end the meeting', async () => {
    const host = await account('chair');
    const guest = await account('noisy');
    const { body } = await call(host.accessToken).post('/v1/meetings').expect(201);
    const url = `/v1/meetings/${body.code}`;

    await call(guest.accessToken).post(`${url}/end`).expect(404);
    await call(guest.accessToken)
      .post(`${url}/remove`)
      .send({ deviceId: host.deviceId })
      .expect(404);
    await call(host.accessToken)
      .post(`${url}/remove`)
      .send({ deviceId: host.deviceId })
      .expect(404);
    await call(host.accessToken).post(`${url}/remove`).send({ deviceId: 'nobody' }).expect(400);

    await call(host.accessToken)
      .post(`${url}/remove`)
      .send({ deviceId: guest.deviceId })
      .expect(204);
    await call(guest.accessToken).post(`${url}/join`).expect(404);
    await call(host.accessToken).post(`${url}/end`).expect(204);
    await call(host.accessToken).post(`${url}/join`).expect(404);
    expect(asked).toEqual([guest.deviceId, 'close']);
  });
});
