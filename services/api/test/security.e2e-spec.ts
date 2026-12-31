import 'reflect-metadata';
import type { NestExpressApplication } from '@nestjs/platform-express';
import { Test } from '@nestjs/testing';
import { createLocalJWKSet, exportJWK, generateKeyPair, SignJWT, type CryptoKey } from 'jose';
import { randomBytes } from 'node:crypto';
import pg from 'pg';
import request from 'supertest';
import { AppModule } from '../src/app.module.js';
import { GOOGLE_VERIFIER, GoogleVerifier } from '../src/modules/auth/google-verifier.js';
import { buildOpenApi, configureApp } from '../src/setup.js';

const CLIENT_ID = 'test-client.apps.googleusercontent.com';
// Unique per run, so that the searches below only meet this run's accounts.
const run = `t${randomBytes(4).toString('hex')}`;

describe('Every route against strangers and junk (real PostgreSQL)', () => {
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

  async function account(name: string) {
    const session = await signIn(name);
    const username = `k${name}${run.replace(/\W/g, '').slice(-8)}`.toLowerCase();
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
      RATE_LIMIT_PER_MINUTE: '100000',
      MEDIA_STORE: 'local',
      MEDIA_DIR: '.media/security-test',
      COMMUNICATION_MODULES: 'meetings,calls,lives',
      LIVEKIT_URL: 'ws://127.0.0.1:1',
      LIVEKIT_API_KEY: 'APItest',
      LIVEKIT_API_SECRET: 'x'.repeat(32),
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

  type Method = 'get' | 'post' | 'put' | 'patch' | 'delete';

  /** Every route of the API, as its own description lists them. */
  function routes(): { method: Method; path: string }[] {
    return Object.entries(buildOpenApi(app).paths).flatMap(([path, operations]) =>
      Object.keys(operations).map((method) => ({ method: method as Method, path })),
    );
  }

  // Answered without an account: each one is deliberate.
  const open = [
    'get /v1/health/live',
    'get /v1/health/ready',
    // Says which setting is wrong, never a value.
    'get /v1/health/media',
    'get /v1/health/calls',
    'get /v1/health/push',
    'get /v1/health/payments',
    'get /v1/meta/compatibility',
    // The website's download link: the application is public.
    'get /v1/app/release/download',
    'post /v1/auth/google',
    'post /v1/auth/refresh',
    'post /v1/auth/logout',
    // Does, once, what its hour asks, whoever calls: the clock holds no secret.
    'post /v1/scheduled/release',
  ];

  const fill = (path: string, value: string) => path.replace(/\{[^}]+\}/g, value);

  it('answers a stranger only on the open routes', async () => {
    const answered: string[] = [];
    for (const { method, path } of routes()) {
      const name = `${method} ${path}`;
      if (open.includes(name)) continue;
      for (const header of [undefined, 'Bearer not-a-token']) {
        const call = http()[method](fill(path, '00000000-0000-4000-8000-000000000000'));
        if (header) void call.set('authorization', header);
        const { status } = await call;
        if (status !== 401) answered.push(`${name} -> ${status}`);
      }
    }
    expect(routes().length).toBeGreaterThan(40);
    expect(answered).toEqual([]);
  });

  it('never fails on junk from a signed-in account', async () => {
    const session = await account('junk');
    const long = 'a'.repeat(5_000);
    const values = ['00000000-0000-4000-8000-000000000000', 'x', "1'%20OR%20'1'='1", '%00', long];
    const bodies: (object | string)[] = [
      {},
      [],
      { pin: long, username: long, id: long, usernames: [long], ciphertext: long },
      { pin: '\u0000', username: '\u0000', usernames: ['\u0000'], displayName: '\u0000' },
      { epoch: 1e300, seq: -1, size: -1, usernames: Array.from({ length: 2_000 }, () => 'x') },
    ];
    const broken = new Set<string>();
    for (const { method, path } of routes()) {
      // The long poll waits on purpose; signing out would end the session.
      if (path.endsWith('/wait') || path.startsWith('/v1/auth/')) continue;
      // Deleting the account or this device would end the session too.
      if (path === '/v1/me/delete' || (method === 'delete' && path.includes('devices'))) continue;
      for (const value of values) {
        for (const body of method === 'get' || method === 'delete' ? [undefined] : bodies) {
          const request_ = call(session.accessToken)[method](
            `${fill(path, value)}?q=${value}&after=${value}`,
          );
          const { status } = await (body === undefined ? request_ : request_.send(body));
          if (status >= 500 && status !== 503) broken.add(`${method} ${path} -> ${status}`);
        }
      }
    }
    expect([...broken]).toEqual([]);
  }, 60_000);
});
