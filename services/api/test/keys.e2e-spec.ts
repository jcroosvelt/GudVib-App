import 'reflect-metadata';
import type { NestExpressApplication } from '@nestjs/platform-express';
import { Test } from '@nestjs/testing';
import { createLocalJWKSet, exportJWK, generateKeyPair, SignJWT, type CryptoKey } from 'jose';
import { randomBytes, randomUUID } from 'node:crypto';
import pg from 'pg';
import request from 'supertest';
import { AppModule } from '../src/app.module.js';
import { GOOGLE_VERIFIER, GoogleVerifier } from '../src/modules/auth/google-verifier.js';
import { configureApp } from '../src/setup.js';
import { befriend } from './support/befriend.js';

const CLIENT_ID = 'test-client.apps.googleusercontent.com';
// Unique per run, so that the searches below only meet this run's accounts.
const run = `t${randomBytes(4).toString('hex')}`;

describe('Device keys (real PostgreSQL)', () => {
  let app: NestExpressApplication;
  let privateKey: CryptoKey;
  const db = new pg.Pool({ connectionString: process.env.DATABASE_URL });
  const subjects: string[] = [];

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
    const username = `k${name}${run.replace(/\W/g, '').slice(-8)}`.toLowerCase();
    await call(session.accessToken)
      .post('/v1/me/profile')
      .send({ username, displayName: name })
      .expect(201);
    return { ...session, username };
  }

  const bytes = (text: string) => Buffer.from(text).toString('base64');
  const identityKey = Buffer.alloc(32, 7).toString('base64');

  const publish = (token: string, packages: string[], lastResort?: string) =>
    call(token)
      .put('/v1/me/device/keys')
      .send({ identityKey, keyPackages: packages.map(bytes), lastResort });

  const claim = (token: string, username: string) =>
    call(token).post(`/v1/users/${username}/key-packages`);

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
    await db.query(
      `DELETE FROM users WHERE id IN
         (SELECT user_id FROM auth_identities WHERE provider_subject = ANY($1))`,
      [subjects],
    );
    await db.end();
    await app.close();
  });

  it('publishes keys once per device and never replaces the identity key', async () => {
    const me = await account('a');
    const before = await call(me.accessToken).get('/v1/me/device/keys').expect(200);
    expect(before.body).toMatchObject({ published: false, available: 0, hasLastResort: false });
    expect(before.body.identity).toMatch(new RegExp(`:${me.deviceId}$`));
    const after = await publish(me.accessToken, ['one', 'two'], bytes('spare')).expect(200);
    expect(after.body).toMatchObject({ published: true, available: 2, hasLastResort: true });
    await call(me.accessToken)
      .put('/v1/me/device/keys')
      .send({ identityKey: Buffer.alloc(32, 8).toString('base64'), keyPackages: [] })
      .expect(409);
    await call(me.accessToken)
      .put('/v1/me/device/keys')
      .send({ identityKey: bytes('short'), keyPackages: [] })
      .expect(400);
  });

  it('hands each package out once, then the last resort one', async () => {
    const [alice, bob] = [await account('b'), await account('c')];
    await publish(bob.accessToken, ['first'], bytes('spare')).expect(200);
    const taken: string[] = [];
    for (let i = 0; i < 3; i++) {
      const response = await claim(alice.accessToken, bob.username).expect(200);
      expect(response.body.items[0].signatureKey).toBe(identityKey);
      taken.push(Buffer.from(response.body.items[0].data, 'base64').toString());
    }
    expect(taken).toEqual(['first', 'spare', 'spare']);
  });

  it('gives nothing for a revoked device, a blocked or closed account', async () => {
    const [alice, bob] = [await account('d'), await account('e')];
    const phone = await signIn('e');
    await publish(phone.accessToken, ['phone']).expect(200);
    await publish(bob.accessToken, ['old', 'older']).expect(200);
    // Own username: the other devices only.
    const own = await claim(bob.accessToken, bob.username).expect(200);
    expect(own.body.items).toHaveLength(1);
    await call(bob.accessToken).post('/v1/me/devices/revoke-others').expect(204);
    const one = await claim(alice.accessToken, bob.username).expect(200);
    expect(one.body.items).toHaveLength(1);
    await call(bob.accessToken).patch('/v1/me/privacy').send({ invitableBy: 'nobody' }).expect(200);
    await claim(alice.accessToken, bob.username).expect(403);
    await call(bob.accessToken).put(`/v1/me/blocks/${alice.username}`).expect(204);
    await claim(alice.accessToken, bob.username).expect(404);
  });

  it('lets a message be sent to someone signed out everywhere', async () => {
    const [sam, tia] = [await account('s'), await account('t')];
    await publish(tia.accessToken, ['p1'], bytes('spare')).expect(200);
    await befriend([sam.username, tia.username]);
    const opened = await call(sam.accessToken)
      .post('/v1/chats/direct')
      .send({ username: tia.username })
      .expect(200);
    const chat = opened.body.id as string;
    await call(tia.accessToken).post('/v1/auth/logout').expect(204);

    // Still there, with keys to add it, and the message leaves.
    const seen = await call(sam.accessToken).get(`/v1/chats/${chat}`).expect(200);
    expect(seen.body.devices.map((d: { deviceId: string }) => d.deviceId)).toContain(tia.deviceId);
    const claimed = await claim(sam.accessToken, tia.username).expect(200);
    expect(claimed.body.items).toHaveLength(1);
    await call(sam.accessToken)
      .post(`/v1/chats/${chat}/commits`)
      .send({
        epoch: 0,
        commit: bytes('commit'),
        welcome: bytes('welcome'),
        welcomeDeviceIds: [tia.deviceId],
      })
      .expect(200);
    await call(sam.accessToken)
      .post(`/v1/chats/${chat}/messages`)
      .send({ clientMessageId: randomUUID(), epoch: 1, ciphertext: bytes('pour plus tard') })
      .expect(204);

    // It was waiting for the return on the same phone.
    const back = await signIn('t', tia.deviceId);
    const waiting = await call(back.accessToken).get('/v1/me/envelopes').expect(200);
    expect(waiting.body.items.map((item: { ciphertext: string }) => item.ciphertext)).toContain(
      bytes('pour plus tard'),
    );

    // A new phone takes over: the signed-out one is no longer written to.
    await call(back.accessToken).post('/v1/auth/logout').expect(204);
    const other = await signIn('t');
    await publish(other.accessToken, ['q1'], bytes('spare2')).expect(200);
    const after = await call(sam.accessToken).get(`/v1/chats/${chat}`).expect(200);
    const devices = after.body.devices.map((d: { deviceId: string }) => d.deviceId);
    expect(devices).toContain(other.deviceId);
    expect(devices).not.toContain(tia.deviceId);

    // A removed device receives nothing, signed out or not.
    await db.query(`UPDATE user_devices SET status = 'revoked', revoked_at = now() WHERE id = $1`, [
      other.deviceId,
    ]);
    const last = await call(sam.accessToken).get(`/v1/chats/${chat}`).expect(200);
    const left = last.body.devices.map((d: { deviceId: string }) => d.deviceId);
    expect(left).not.toContain(other.deviceId);
  });
});
