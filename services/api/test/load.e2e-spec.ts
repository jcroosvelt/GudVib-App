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

describe('Many messages at once (real PostgreSQL)', () => {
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
    delete: (url: string) => http().delete(url).auth(token, { type: 'bearer' }),
  });

  /** Every account of this file is connected to the others. */
  const known: string[] = [];

  async function account(name: string) {
    const session = await signIn(name);
    const username = `k${name}${run.replace(/\W/g, '').slice(-8)}`.toLowerCase();
    await call(session.accessToken)
      .post('/v1/me/profile')
      .send({ username, displayName: name })
      .expect(201);
    known.push(username);
    await befriend(known);
    return { ...session, username };
  }

  const bytes = (text: string) => Buffer.from(text).toString('base64');
  const identityKey = Buffer.alloc(32, 7).toString('base64');

  const publish = (token: string, packages: string[], lastResort?: string) =>
    call(token)
      .put('/v1/me/device/keys')
      .send({ identityKey, keyPackages: packages.map(bytes), lastResort });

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
      PIN_PEPPER: randomBytes(32).toString('hex'),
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

  it('delivers each message exactly once when many are sent together', async () => {
    // Sign-in and key publishing stay limited per address: four pairs fit.
    const CHATS = 4;
    const MESSAGES = 75;
    const pairs = [];
    for (let i = 0; i < CHATS; i++) {
      const [from, to] = [await account(`a${i}`), await account(`b${i}`)];
      await publish(from.accessToken, ['p1', 'p2'], bytes('spare')).expect(200);
      await publish(to.accessToken, ['p1', 'p2'], bytes('spare')).expect(200);
      const opened = await call(from.accessToken)
        .post('/v1/chats/direct')
        .send({ username: to.username })
        .expect(200);
      const chat = opened.body.id as string;
      await call(from.accessToken)
        .post(`/v1/chats/${chat}/commits`)
        .send({
          epoch: 0,
          commit: bytes('commit'),
          welcome: bytes('welcome'),
          welcomeDeviceIds: [to.deviceId],
        })
        .expect(200);
      pairs.push({ from, to, chat });
    }
    const times: number[] = [];
    const statuses = new Set<number>();
    const send = async (token: string, chat: string, clientMessageId: string, text: string) => {
      const started = performance.now();
      const { status } = await call(token)
        .post(`/v1/chats/${chat}/messages`)
        .send({ clientMessageId, epoch: 1, ciphertext: bytes(text) });
      times.push(performance.now() - started);
      statuses.add(status);
    };
    const started = performance.now();
    await Promise.all(
      pairs.flatMap(({ from, chat }) =>
        Array.from({ length: MESSAGES }, (_, i) => {
          const id = randomUUID();
          // Every tenth one is sent twice, as a phone does on a bad network.
          const once = () => send(from.accessToken, chat, id, `m${i}`);
          return i % 10 === 0 ? Promise.all([once(), once()]) : once();
        }),
      ),
    );
    const seconds = (performance.now() - started) / 1000;
    expect([...statuses]).toEqual([204]);
    for (const { to } of pairs) {
      // The queue comes in pages: read, confirm, read again, as the app does.
      const messages: string[] = [];
      for (;;) {
        const { body } = await call(to.accessToken).get('/v1/me/envelopes').expect(200);
        const items = body.items as { id: string; kind: string; ciphertext: string }[];
        if (items.length === 0) break;
        messages.push(...items.filter((e) => e.kind === 'message').map((e) => e.ciphertext));
        await call(to.accessToken)
          .post('/v1/me/envelopes/ack')
          .send({ ids: items.map((e) => e.id) })
          .expect(204);
      }
      expect(messages).toHaveLength(MESSAGES);
      expect(new Set(messages).size).toBe(MESSAGES);
    }
    times.sort((x, y) => x - y);
    const at = (q: number) => Math.round(times[Math.floor(q * (times.length - 1))]!);
    process.stdout.write(
      `load: ${times.length} sends in ${seconds.toFixed(1)} s, median ${at(0.5)} ms, p95 ${at(0.95)} ms\n`,
    );
  }, 60_000);
});
