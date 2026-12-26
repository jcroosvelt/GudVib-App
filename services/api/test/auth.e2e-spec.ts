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

const CLIENT_ID = 'test-client.apps.googleusercontent.com';

describe('Sign-in and username (real PostgreSQL, locally signed Google tokens)', () => {
  let app: NestExpressApplication;
  let privateKey: CryptoKey;
  const db = new pg.Pool({ connectionString: process.env.DATABASE_URL });
  const subjects: string[] = [];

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

  const http = () => request(app.getHttpServer());
  const idToken = (subject: string, audience = CLIENT_ID, expires = '5m') => {
    subjects.push(subject);
    return new SignJWT({ name: 'Marie Test' })
      .setProtectedHeader({ alg: 'RS256' })
      .setSubject(subject)
      .setIssuer('https://accounts.google.com')
      .setAudience(audience)
      .setExpirationTime(expires)
      .sign(privateKey);
  };
  const signIn = async (subject = randomUUID(), deviceId?: string) => {
    const response = await http()
      .post('/v1/auth/google')
      .send({ idToken: await idToken(subject), platform: 'android', deviceId })
      .expect(200);
    return response.body as {
      accessToken: string;
      refreshToken: string;
      deviceId: string;
      profile: unknown;
      suggestedName: string;
    };
  };
  const bearer = (token: string): [string, string] => ['Authorization', `Bearer ${token}`];
  const name = () => `t${randomBytes(6).toString('hex')}`;

  it('creates one account per Google identity and reuses the device', async () => {
    const subject = randomUUID();
    const first = await signIn(subject);
    expect(first.profile).toBeNull();
    expect(first.suggestedName).toBe('Marie Test');
    const second = await signIn(subject, first.deviceId);
    expect(second.deviceId).toBe(first.deviceId);
    const { rows } = await db.query(
      'SELECT count(*)::int AS n FROM auth_identities WHERE provider_subject = $1',
      [subject],
    );
    expect(rows[0].n).toBe(1);
  });

  it('rejects tokens for another app, expired or forged', async () => {
    for (const token of [
      await idToken('x1', 'someone-else'),
      await idToken('x2', CLIENT_ID, '-1m'),
      `${await idToken('x3')}tampered`,
    ]) {
      await http()
        .post('/v1/auth/google')
        .send({ idToken: token, platform: 'android' })
        .expect(401);
    }
  });

  it('chooses a unique username', async () => {
    const marie = await signIn();
    const jean = await signIn();
    const username = name();
    const check = (token: string, value: string) =>
      http()
        .get(`/v1/usernames/${value}/availability`)
        .set(...bearer(token))
        .expect(200);

    expect((await check(marie.accessToken, username)).body.available).toBe(true);
    expect((await check(marie.accessToken, 'ab')).body.reason).toBe('invalid');
    expect((await check(marie.accessToken, 'Support')).body.reason).toBe('reserved');

    const created = await http()
      .post('/v1/me/profile')
      .set(...bearer(marie.accessToken))
      .send({ username: `@${username.toUpperCase()}`, displayName: '  Marie   D.  ' })
      .expect(201);
    expect(created.body).toEqual({ username, displayName: 'Marie D.', bio: null });

    expect((await check(jean.accessToken, username)).body.reason).toBe('taken');
    await http()
      .post('/v1/me/profile')
      .set(...bearer(jean.accessToken))
      .send({ username, displayName: 'Jean' })
      .expect(409);
    const me = await http()
      .get('/v1/me')
      .set(...bearer(marie.accessToken))
      .expect(200);
    expect(me.body.profile.username).toBe(username);
  });

  it('rotates refresh tokens and ends the session when one is replayed', async () => {
    const session = await signIn();
    const refresh = (refreshToken: string) =>
      http().post('/v1/auth/refresh').send({ refreshToken });
    const next = await refresh(session.refreshToken).expect(200);
    expect(next.body.refreshToken).not.toBe(session.refreshToken);
    await refresh(session.refreshToken).expect(401);
    await refresh(next.body.refreshToken).expect(401);
    await http()
      .get('/v1/me')
      .set(...bearer(next.body.accessToken))
      .expect(401);
  });

  it('signs out and refuses requests without a valid token', async () => {
    const session = await signIn();
    await http().get('/v1/me').expect(401);
    await http()
      .get('/v1/me')
      .set(...bearer('nonsense'))
      .expect(401);
    await http()
      .post('/v1/auth/logout')
      .set(...bearer(session.accessToken))
      .expect(204);
    await http()
      .get('/v1/me')
      .set(...bearer(session.accessToken))
      .expect(401);
  });
});
