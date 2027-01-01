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
// Unique per run, so that the searches below only meet this run's accounts.
const run = `t${randomBytes(4).toString('hex')}`;

describe('Profile, privacy and directory (real PostgreSQL)', () => {
  let app: NestExpressApplication;
  let privateKey: CryptoKey;
  const db = new pg.Pool({ connectionString: process.env.DATABASE_URL });
  const subjects: string[] = [];
  let alice: string;
  let bob: string;

  const http = () => request(app.getHttpServer());

  async function signUp(name: string): Promise<string> {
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

  const found = async (token: string, query: string): Promise<string[]> => {
    const response = await call(token).get(`/v1/users?q=${query}`).expect(200);
    return (response.body.items as { username: string }[]).map((item) => item.username);
  };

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
    alice = await signUp('alice');
    bob = await signUp('bob');
  });

  afterAll(async () => {
    await db.query('DELETE FROM username_history WHERE starts_with(username_normalized, $1)', [
      run,
    ]);
    await db.query(
      `DELETE FROM users WHERE id IN
         (SELECT user_id FROM auth_identities WHERE provider_subject = ANY($1))`,
      [subjects],
    );
    await db.end();
    await app.close();
  });

  it('refuses anonymous lookups', async () => {
    await http().get(`/v1/users?q=${run}`).expect(401);
    await http().get('/v1/me/privacy').expect(401);
  });

  it('changes the name and bio, and rejects a bio that is too long', async () => {
    const response = await call(alice)
      .patch('/v1/me/profile')
      .send({ displayName: '  Alice   A ', bio: 'Bonjour' })
      .expect(200);
    expect(response.body).toMatchObject({ displayName: 'Alice A', bio: 'Bonjour' });
    await call(alice)
      .patch('/v1/me/profile')
      .send({ bio: 'x'.repeat(161) })
      .expect(400);
    await call(alice).patch('/v1/me/profile').send({ displayName: '   ' }).expect(400);
  });

  it('starts with protective settings, which hide the bio', async () => {
    const settings = await call(alice).get('/v1/me/privacy').expect(200);
    expect(settings.body).toMatchObject({
      discoverableBy: 'everyone',
      bioVisibility: 'contacts',
      presenceVisibility: 'contacts',
      // On unless turned off, as the owner asked.
      readReceipts: true,
      typingIndicator: true,
    });
    const seen = await call(bob).get(`/v1/users/${run}alice`).expect(200);
    expect(seen.body).toEqual({
      username: `${run}alice`,
      displayName: 'Alice A',
      bio: null,
      captureAllowed: true,
      link: 'none',
      likes: 0,
      liked: false,
    });
  });

  it('counts who likes a profile, once each', async () => {
    const path = `/v1/me/likes/${run}alice`;
    await call(bob).put(path).expect(204);
    await call(bob).put(path).expect(204);
    const seen = await call(bob).get(`/v1/users/${run}alice`).expect(200);
    expect(seen.body).toMatchObject({ likes: 1, liked: true });
    const mine = await call(alice).get('/v1/me/likes').expect(200);
    expect(mine.body).toEqual({ likes: 1 });
    await call(bob).delete(path).expect(204);
    const after = await call(alice).get('/v1/me/likes').expect(200);
    expect(after.body).toEqual({ likes: 0 });
  });

  it('applies changed settings', async () => {
    await call(alice).patch('/v1/me/privacy').send({ bioVisibility: 'everyone' }).expect(200);
    const seen = await call(bob).get(`/v1/users/${run}alice`).expect(200);
    expect(seen.body.bio).toBe('Bonjour');
    await call(alice).patch('/v1/me/privacy').send({ discoverableBy: 'nobody' }).expect(200);
    expect(await found(bob, `${run}ali`)).toEqual([]);
    await call(bob).get(`/v1/users/${run}alice`).expect(404);
    await call(alice).patch('/v1/me/privacy').send({ discoverableBy: 'everyone' }).expect(200);
    await call(alice).patch('/v1/me/privacy').send({ discoverableBy: 'all' }).expect(400);
  });

  it('searches by prefix, without listing everyone or oneself', async () => {
    expect(await found(bob, `%40${run}ali`)).toEqual([`${run}alice`]);
    expect(await found(bob, `${run}bob`)).toEqual([]);
    await call(bob).get('/v1/users?q=ab').expect(400);
    await call(bob).get('/v1/users?q=%25%25%25').expect(400);
    // An underscore is a letter here, not a wildcard.
    expect(await found(bob, `${run}_li`)).toEqual([]);
  });

  it('hides both sides of a block until it is removed', async () => {
    await call(alice).put(`/v1/me/blocks/${run}bob`).expect(204);
    await call(alice).put(`/v1/me/blocks/${run}bob`).expect(204);
    expect(await found(bob, `${run}ali`)).toEqual([]);
    expect(await found(alice, `${run}bob`)).toEqual([]);
    const list = await call(alice).get('/v1/me/blocks').expect(200);
    expect(list.body.items).toHaveLength(1);
    await call(alice).delete(`/v1/me/blocks/${run}bob`).expect(204);
    expect(await found(bob, `${run}ali`)).toEqual([`${run}alice`]);
  });

  it('changes a username once per period and keeps the old one reserved', async () => {
    await call(alice)
      .patch('/v1/me/profile')
      .send({ username: `${run}bob` })
      .expect(409);
    await call(alice)
      .patch('/v1/me/profile')
      .send({ username: `${run}alicia` })
      .expect(200);
    const old = await call(bob).get(`/v1/usernames/${run}alice/availability`).expect(200);
    expect(old.body).toEqual({ available: false, reason: 'taken' });
    await call(alice)
      .patch('/v1/me/profile')
      .send({ username: `${run}third` })
      .expect(429);
    // Going back to the reserved name is allowed to its former owner.
    await call(alice)
      .patch('/v1/me/profile')
      .send({ username: `${run}alice` })
      .expect(200);
  });

  it('refuses empty forms and values that are too long', async () => {
    const long = 'a'.repeat(5_000);
    const refused = [
      call(alice).post('/v1/me/profile').send({}),
      call(alice).post('/v1/me/profile').send({ username: long, displayName: 'A' }),
      call(alice).patch('/v1/me/profile').send({ displayName: '' }),
      call(alice).patch('/v1/me/profile').send({ displayName: long }),
      call(alice).patch('/v1/me/profile').send({ bio: long }),
      call(alice).post('/v1/chats/direct').send({}),
      call(alice).post('/v1/chats/direct').send({ username: long }),
      call(alice).post('/v1/chats/group').send({ usernames: [] }),
      call(alice).put('/v1/me/pin').send({ pin: '' }),
      call(alice).get(`/v1/users?q=${'a'.repeat(200)}`),
      http().post('/v1/auth/google').send({}),
      http().post('/v1/auth/refresh').send({ refreshToken: long }),
    ];
    for (const [index, attempt] of refused.entries()) {
      const response = await attempt;
      // The index says which request was not refused.
      expect({ index, status: response.status }).toEqual({ index, status: 400 });
    }
  });
});
