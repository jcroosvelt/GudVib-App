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

describe('Photo, details, contacts and help (real PostgreSQL)', () => {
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

  const jpeg = Buffer.from([0xff, 0xd8, 0xff, 0xe0, 1, 2, 3, 4]).toString('base64');
  const name = (who: string) => `${run}${who}`;

  it('keeps private details, checked, and gives them to their owner only', async () => {
    await call(alice)
      .put('/v1/me/details')
      .send({ firstName: ' Alice ', birthDate: '1990-02-28', city: 'Jacmel', situation: 'single' })
      .expect(200);
    const mine = await call(alice).get('/v1/me/details').expect(200);
    expect(mine.body).toEqual({
      firstName: 'Alice',
      lastName: null,
      birthDate: '1990-02-28',
      contactEmail: null,
      city: 'Jacmel',
      situation: 'single',
      phoneEnd: null,
      shown: ['firstName', 'lastName', 'birthDate', 'contactEmail', 'city', 'situation'],
    });
    const other = await call(bob).get('/v1/me/details').expect(200);
    expect(other.body.city).toBeNull();
    for (const bad of [
      { birthDate: '2090-01-01' },
      { birthDate: '1990-02-31' },
      { contactEmail: 'not an address' },
      { situation: 'unknown' },
      { firstName: 'x'.repeat(61) },
    ]) {
      await call(alice).put('/v1/me/details').send(bad).expect(400);
    }
  });

  it('shows on a profile all but what was hidden, to accepted connections', async () => {
    const carl = await signUp('carl');
    const see = async (token: string) =>
      (
        await call(token)
          .get(`/v1/users/${name('carl')}`)
          .expect(200)
      ).body as {
        details?: Record<string, string>;
      };
    const typed = { firstName: 'Carl', city: 'Jacmel', contactEmail: 'carl@example.com' };
    await call(carl).put('/v1/me/details').send(typed).expect(200);
    await call(carl)
      .put(`/v1/me/contacts/${name('bob')}`)
      .expect(204);
    await call(bob)
      .put(`/v1/me/contacts/${name('carl')}`)
      .expect(204);
    // Everything filled in shows until it is hidden.
    expect((await see(bob)).details).toEqual(typed);
    await call(carl)
      .put('/v1/me/details')
      .send({ ...typed, shown: ['firstName', 'city'] })
      .expect(200);
    expect((await see(bob)).details).toEqual({ firstName: 'Carl', city: 'Jacmel' });
    // Left out, the choice stays; a stranger sees none of it.
    await call(carl).put('/v1/me/details').send(typed).expect(200);
    expect((await see(bob)).details).toEqual({ firstName: 'Carl', city: 'Jacmel' });
    expect((await see(alice)).details).toBeUndefined();
    await call(carl)
      .put('/v1/me/details')
      .send({ shown: ['phone'] })
      .expect(400);
  });

  it('lists saved contacts, and forgets them when removed or blocked', async () => {
    const list = async () =>
      (await call(alice).get('/v1/me/contacts').expect(200)).body.items as unknown[];
    expect(await list()).toEqual([]);
    await call(alice)
      .put(`/v1/me/contacts/${name('bob')}`)
      .expect(204);
    await call(alice)
      .put(`/v1/me/contacts/${name('bob')}`)
      .expect(204);
    // Asking is not enough: the other one accepts.
    expect(await list()).toEqual([]);
    const waiting = await call(bob).get('/v1/me/requests').expect(200);
    expect(waiting.body.items).toMatchObject([{ username: name('alice') }]);
    await call(bob)
      .put(`/v1/me/contacts/${name('alice')}`)
      .expect(204);
    expect(await list()).toEqual([{ username: name('bob'), displayName: 'bob', saved: true }]);
    await call(alice)
      .put(`/v1/me/contacts/${name('alice')}`)
      .expect(404);
    await call(alice)
      .put(`/v1/me/blocks/${name('bob')}`)
      .expect(204);
    expect(await list()).toEqual([]);
    await call(alice)
      .delete(`/v1/me/blocks/${name('bob')}`)
      .expect(204);
    await call(alice)
      .delete(`/v1/me/contacts/${name('bob')}`)
      .expect(204);
    expect(await list()).toEqual([]);
  });

  it('stores a small JPEG photo and shows it only as far as allowed', async () => {
    await call(alice).put('/v1/me/avatar').send({ image: 'aGVsbG8=' }).expect(400);
    const big = Buffer.alloc(100 * 1024 + 1, 0xff);
    big[1] = 0xd8;
    await call(alice)
      .put('/v1/me/avatar')
      .send({ image: big.toString('base64') })
      .expect(400);
    await call(alice).put('/v1/me/avatar').send({ image: jpeg }).expect(200);
    const second = await call(alice).put('/v1/me/avatar').send({ image: jpeg }).expect(200);
    expect(second.body.version).toBe(2);

    const see = (token: string) => call(token).get(`/v1/users/${name('alice')}/avatar`);
    expect((await see(bob).expect(200)).body).toEqual({ image: jpeg, version: 2 });
    await call(alice).patch('/v1/me/privacy').send({ avatarVisibility: 'contacts' }).expect(200);
    await see(bob).expect(404);
    await see(alice).expect(200);
    await call(alice)
      .put(`/v1/me/contacts/${name('bob')}`)
      .expect(204);
    await see(bob).expect(404);
    await call(bob)
      .put(`/v1/me/contacts/${name('alice')}`)
      .expect(204);
    await see(bob).expect(200);
    await call(alice).patch('/v1/me/privacy').send({ avatarVisibility: 'nobody' }).expect(200);
    await see(bob).expect(404);
    await call(alice).patch('/v1/me/privacy').send({ avatarVisibility: 'everyone' }).expect(200);
    await call(alice)
      .put(`/v1/me/blocks/${name('bob')}`)
      .expect(204);
    await see(bob).expect(404);
    await call(alice).delete('/v1/me/avatar').expect(204);
    await see(alice).expect(404);
  });

  it('records help requests and reports', async () => {
    await call(bob)
      .post('/v1/support')
      .send({ category: 'bug', message: '  ça plante ' })
      .expect(201);
    await call(bob).post('/v1/support').send({ category: 'bug', message: '   ' }).expect(400);
    await call(bob).post('/v1/support').send({ category: 'x', message: 'a' }).expect(400);
    const stored = await db.query<{ message: string }>(
      `SELECT r.details AS message FROM support_requests r JOIN user_profiles p ON p.user_id = r.user_id
        WHERE p.username_normalized = $1`,
      [name('bob')],
    );
    expect(stored.rows).toEqual([{ message: 'ça plante' }]);
    await call(alice)
      .delete(`/v1/me/blocks/${name('bob')}`)
      .expect(204);
    await call(alice)
      .post(`/v1/users/${name('bob')}/report`)
      .send({ reason: 'spam' })
      .expect(201);
    await call(alice).post(`/v1/users/nobody${run}/report`).send({ reason: 'spam' }).expect(404);
    const exported = await call(bob).get('/v1/me/export').expect(200);
    expect(exported.body.data.supportRequests).toHaveLength(1);
  });
});
