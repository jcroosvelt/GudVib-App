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

describe('Online and last seen (real PostgreSQL)', () => {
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

  const name = (who: string) => `${run}${who}`;

  const beat = async (token: string, watch: string[], active = true) =>
    (
      await call(token)
        .post('/v1/me/presence')
        .send({ active, watch: watch.map(name) })
        .expect(200)
    ).body.items as { username: string; online: boolean; lastSeenAt: string | null }[];
  const show = (token: string, presenceVisibility: string) =>
    call(token).patch('/v1/me/privacy').send({ presenceVisibility }).expect(200);

  it('tells accepted connections only, until it is hidden', async () => {
    await beat(bob, []);
    // Not connected yet: nothing is said.
    expect(await beat(alice, ['bob'])).toEqual([]);
    await call(alice)
      .put(`/v1/me/contacts/${name('bob')}`)
      .expect(204);
    expect(await beat(alice, ['bob'])).toEqual([]);
    await call(bob)
      .put(`/v1/me/contacts/${name('alice')}`)
      .expect(204);

    const [seen] = await beat(alice, ['bob']);
    expect(seen).toMatchObject({ username: name('bob'), online: true });
    expect(Date.parse(seen!.lastSeenAt!)).toBeGreaterThan(Date.now() - 60_000);

    // Leaving the screen: offline at once, the last connection stays.
    await beat(bob, [], false);
    expect((await beat(alice, ['bob']))[0]).toMatchObject({ online: false });

    // A silent application stops being online on its own.
    await beat(bob, []);
    await db.query(
      `UPDATE user_devices SET online_until = now() - interval '1 second'
        WHERE user_id = (SELECT user_id FROM user_profiles WHERE username_normalized = $1)`,
      [name('bob')],
    );
    expect((await beat(alice, ['bob']))[0]).toMatchObject({ online: false });
    await beat(bob, []);

    // Whoever hides is not seen, and sees nobody.
    await show(bob, 'nobody');
    expect(await beat(alice, ['bob'])).toEqual([]);
    expect(await beat(bob, ['alice'])).toEqual([]);
    await show(bob, 'contacts');
    expect(await beat(bob, ['alice'])).toHaveLength(1);
  });

  it('says nothing across a block, and checks what is asked', async () => {
    await call(alice)
      .put(`/v1/me/blocks/${name('bob')}`)
      .expect(204);
    expect(await beat(alice, ['bob'])).toEqual([]);
    expect(await beat(bob, ['alice'])).toEqual([]);
    await call(alice).post('/v1/me/presence').send({ watch: [] }).expect(400);
    await call(alice)
      .post('/v1/me/presence')
      .send({ active: true, watch: Array.from({ length: 201 }, () => 'abc') })
      .expect(400);
    await http().post('/v1/me/presence').send({ active: true }).expect(401);
  });
});
