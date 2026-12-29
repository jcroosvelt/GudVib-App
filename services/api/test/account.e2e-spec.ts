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
import { befriend } from './support/befriend.js';

const CLIENT_ID = 'test-client.apps.googleusercontent.com';
// Unique per run, so that the searches below only meet this run's accounts.
const run = `t${randomBytes(4).toString('hex')}`;

describe('Account export and deletion (real PostgreSQL)', () => {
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
      RATE_LIMIT_PER_MINUTE: '1000',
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

  it('exports what is held about the account, without any secret', async () => {
    const me = await account('expo');
    await call(me.accessToken).put('/v1/me/pin').send({ pin: '4821' }).expect(204);
    const { body } = await call(me.accessToken).get('/v1/me/export').expect(200);
    const data = body.data as Record<string, Record<string, unknown>[]>;
    expect(data['profile']![0]!['username']).toBe(me.username);
    expect(data['devices']).toHaveLength(1);
    expect(JSON.stringify(body)).not.toMatch(/hash|salt|provider_subject|secret/);
  });

  it('asks for the name and the code, then leaves nothing personal behind', async () => {
    const owner = await account('gone');
    const friend = await account('stay');
    await publish(owner.accessToken, ['p1', 'p2'], bytes('spare')).expect(200);
    await publish(friend.accessToken, ['p1', 'p2'], bytes('spare')).expect(200);
    await call(owner.accessToken).put('/v1/me/pin').send({ pin: '4821' }).expect(204);
    const direct = await call(owner.accessToken)
      .post('/v1/chats/direct')
      .send({ username: friend.username })
      .expect(200);
    const group = await call(owner.accessToken)
      .post('/v1/chats/group')
      .send({ usernames: [friend.username] })
      .expect(200);
    const { rows } = await db.query<{ user_id: string }>(
      'SELECT user_id FROM user_profiles WHERE username_normalized = $1',
      [owner.username],
    );
    const id = rows[0]!.user_id;
    const remove = (body: object) => call(owner.accessToken).post('/v1/me/delete').send(body);

    await remove({ username: friend.username, pin: '4821' }).expect(400);
    await remove({ username: owner.username }).expect(403);
    await remove({ username: owner.username, pin: '0000' }).expect(403);
    await remove({ username: owner.username, pin: '4821' }).expect(204);

    await call(owner.accessToken).get('/v1/me').expect(401);
    for (const table of ['auth_identities', 'user_profiles', 'user_devices', 'security_events']) {
      const left = await db.query(`SELECT 1 FROM ${table} WHERE user_id = $1`, [id]);
      expect(left.rowCount, table).toBe(0);
    }
    await call(friend.accessToken).get(`/v1/chats/${direct.body.id}`).expect(404);
    const after = await call(friend.accessToken).get(`/v1/chats/${group.body.id}`).expect(200);
    expect(after.body.members.map((member: { role: string }) => member.role)).toEqual(['owner']);
    expect(after.body.formerMemberIds).toEqual([id]);
    const name = await call(friend.accessToken)
      .get(`/v1/usernames/${owner.username}/availability`)
      .expect(200);
    expect(name.body.available).toBe(false);
    // The same Google account starts again from nothing.
    const again = await signIn('gone');
    const me = await call(again.accessToken).get('/v1/me').expect(200);
    expect(me.body.profile).toBeNull();
    await db.query('DELETE FROM users WHERE id = $1', [id]);
  });
});
