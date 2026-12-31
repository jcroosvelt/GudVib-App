import 'reflect-metadata';
import type { NestExpressApplication } from '@nestjs/platform-express';
import { Test } from '@nestjs/testing';
import { createLocalJWKSet, exportJWK, generateKeyPair, SignJWT, type CryptoKey } from 'jose';
import { randomBytes, randomInt } from 'node:crypto';
import pg from 'pg';
import request from 'supertest';
import { AppModule } from '../src/app.module.js';
import { GOOGLE_VERIFIER, GoogleVerifier } from '../src/modules/auth/google-verifier.js';
import { configureApp } from '../src/setup.js';

const CLIENT_ID = 'test-client.apps.googleusercontent.com';
const run = `f${randomBytes(4).toString('hex')}`;
const number = () => `+509${randomInt(10_000_000, 99_999_999)}`;
// A place no other run of these tests is likely to be at.
const here = { latitude: randomInt(-60_000, 60_000) / 1000, longitude: randomInt(-170, 170) };

describe('Phone book suggestions and people nearby (real PostgreSQL)', () => {
  let app: NestExpressApplication;
  let privateKey: CryptoKey;
  const db = new pg.Pool({ connectionString: process.env.DATABASE_URL });
  const subjects: string[] = [];
  let alice: string;
  let bob: string;
  let carol: string;
  const aliceNumber = number();
  const bobNumber = number();

  const http = () => request(app.getHttpServer());

  const call = (token: string) => ({
    get: (url: string) => http().get(url).auth(token, { type: 'bearer' }),
    post: (url: string) => http().post(url).auth(token, { type: 'bearer' }),
    put: (url: string) => http().put(url).auth(token, { type: 'bearer' }),
    delete: (url: string) => http().delete(url).auth(token, { type: 'bearer' }),
  });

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

  const suggested = async (token: string): Promise<string[]> => {
    const { body } = await call(token).get('/v1/me/suggestions').expect(200);
    return (body.items as { username: string }[]).map((p) => p.username);
  };

  const around = async (token: string, at = here) => {
    const { body } = await call(token).put('/v1/me/nearby').send(at).expect(200);
    return (body.items as { username: string; km: number; link: string }[]).filter((p) =>
      p.username.startsWith(run),
    );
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
    carol = await signUp('carol');
    await call(alice).put('/v1/me/details').send({ phone: aliceNumber }).expect(200);
    await call(bob).put('/v1/me/details').send({ phone: bobNumber }).expect(200);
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

  it('suggests each to the other as soon as one has the number', async () => {
    expect(await suggested(alice)).toEqual([]);
    await call(alice)
      .put('/v1/me/phonebook')
      .send({ numbers: [bobNumber, '12345', 'not a number'] })
      .expect(204);
    expect(await suggested(alice)).toEqual([`${run}bob`]);
    // Bob gave nothing: Alice has his number, that is enough.
    expect(await suggested(bob)).toEqual([`${run}alice`]);
    expect(await suggested(carol)).toEqual([]);
    const { body } = await call(alice).get('/v1/me/suggestions').expect(200);
    expect(body).toMatchObject({ enabled: true, hasNumber: true });
  });

  it('keeps no number, only fingerprints', async () => {
    const { rows } = await db.query<{ phone_hash: string }>(
      'SELECT phone_hash FROM phonebook_entries',
    );
    expect(rows.some((row) => row.phone_hash.includes(bobNumber.slice(1)))).toBe(false);
  });

  it('leaves out who hides, and forgets the phone book on request', async () => {
    await db.query(
      `INSERT INTO user_privacy_settings (user_id, discoverable_by)
       SELECT user_id, 'nobody' FROM user_profiles WHERE username_normalized = $1
       ON CONFLICT (user_id) DO UPDATE SET discoverable_by = 'nobody'`,
      [`${run}bob`],
    );
    expect(await suggested(alice)).toEqual([]);
    await db.query(
      `UPDATE user_privacy_settings SET discoverable_by = 'everyone'
        WHERE user_id = (SELECT user_id FROM user_profiles WHERE username_normalized = $1)`,
      [`${run}bob`],
    );
    await call(alice).delete('/v1/me/phonebook').expect(204);
    expect(await suggested(alice)).toEqual([]);
    expect(await suggested(bob)).toEqual([]);
  });

  it('no longer suggests once a request was sent', async () => {
    await call(alice)
      .put('/v1/me/phonebook')
      .send({ numbers: [bobNumber] })
      .expect(204);
    await call(alice).put(`/v1/me/contacts/${run}bob`).expect(204);
    expect(await suggested(alice)).toEqual([]);
    expect(await suggested(bob)).toEqual([]);
  });

  it('shows who asked too and is close, without saying where', async () => {
    expect(await around(carol)).toEqual([]);
    const near = { latitude: here.latitude + 0.02, longitude: here.longitude };
    const found = await around(alice, near);
    expect(found).toEqual([{ username: `${run}carol`, displayName: 'carol', link: 'none', km: 5 }]);
    const far = { latitude: here.latitude + 0.3, longitude: here.longitude };
    expect(await around(bob, far)).toEqual([]);
    await call(carol).delete('/v1/me/nearby').expect(204);
    expect(await around(alice, near)).toEqual([]);
  });

  it('keeps a position roughly, and only for a while', async () => {
    await around(carol, { latitude: here.latitude + 0.00123, longitude: here.longitude });
    const { rows } = await db.query<{ latitude: number; minutes: number }>(
      `SELECT latitude, extract(epoch FROM expires_at - now()) / 60 AS minutes
         FROM nearby_positions WHERE user_id =
              (SELECT user_id FROM user_profiles WHERE username_normalized = $1)`,
      [`${run}carol`],
    );
    expect(
      Math.abs(rows[0]!.latitude / 0.005 - Math.round(rows[0]!.latitude / 0.005)),
    ).toBeLessThan(1e-6);
    expect(Number(rows[0]!.minutes)).toBeLessThanOrEqual(30);
  });

  it('stays visible until told otherwise when the application says so', async () => {
    await around(carol, { ...here, stay: true } as typeof here);
    const { rows } = await db.query<{ forever: boolean }>(
      `SELECT expires_at = 'infinity' AS forever FROM nearby_positions WHERE user_id =
              (SELECT user_id FROM user_profiles WHERE username_normalized = $1)`,
      [`${run}carol`],
    );
    expect(rows[0]!.forever).toBe(true);
    // Purged like the others, it stays.
    await db.query('SELECT gudvib_purge_expired()');
    expect((await around(alice)).map((p) => p.username)).toEqual([`${run}carol`]);
    await call(carol).delete('/v1/me/nearby').expect(204);
    expect(await around(alice)).toEqual([]);
  });

  it('does not show a stranger under 18 to anyone nearby', async () => {
    await call(carol).put('/v1/me/details').send({ birthDate: '2015-01-01' }).expect(200);
    await around(carol);
    expect(await around(alice)).toEqual([]);
    expect(await around(carol)).toEqual([]);
  });

  it('refuses a position that is not one', async () => {
    await call(alice).put('/v1/me/nearby').send({ latitude: 91, longitude: 0 }).expect(400);
    await call(alice).put('/v1/me/nearby').send({ latitude: 0 }).expect(400);
  });
});
