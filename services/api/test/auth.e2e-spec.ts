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
      // Lets each test of the codes come from its own address, so that the
      // per address limit of sign-ins does not mix them up.
      TRUST_PROXY_HOPS: '1',
      PIN_PEPPER: randomBytes(32).toString('hex'),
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
  const idToken = (subject: string, audience = CLIENT_ID, expires = '5m', email?: string) => {
    subjects.push(subject);
    return new SignJWT({ name: 'Marie Test', ...(email && { email, email_verified: true }) })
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
    expect(created.body).toEqual({ username, displayName: 'Marie D.', bio: null, nameColor: 0 });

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

  const refresh = (refreshToken: string) => http().post('/v1/auth/refresh').send({ refreshToken });

  const closed = async (accessToken: string) =>
    http()
      .get('/v1/me')
      .set(...bearer(accessToken))
      .expect(401);

  it('rotates refresh tokens and ends the session when a used one comes back', async () => {
    const session = await signIn();
    const next = await refresh(session.refreshToken).expect(200);
    expect(next.body.refreshToken).not.toBe(session.refreshToken);
    const third = await refresh(next.body.refreshToken).expect(200);
    await refresh(session.refreshToken).expect(401);
    await refresh(third.body.refreshToken).expect(401);
    await closed(third.body.accessToken);
  });

  it('keeps the session when an answer was lost on a bad network', async () => {
    const session = await signIn();
    // Two answers never reach the phone: it comes back with what it has.
    await refresh(session.refreshToken).expect(200);
    await refresh(session.refreshToken).expect(200);
    const received = await refresh(session.refreshToken).expect(200);
    const next = await refresh(received.body.refreshToken).expect(200);
    await refresh(next.body.refreshToken).expect(200);
  });

  it('keeps the session when two renewals cross', async () => {
    const session = await signIn();
    const both = await Promise.all([refresh(session.refreshToken), refresh(session.refreshToken)]);
    expect(both.map((r) => r.status)).toEqual([200, 200]);
    await refresh(both[1]!.body.refreshToken).expect(200);
  });

  it('ends the session when two holders go on with the same token', async () => {
    const session = await signIn();
    const phone = await refresh(session.refreshToken).expect(200);
    // Someone else presents the old token before the phone uses the new one.
    const other = await refresh(session.refreshToken).expect(200);
    const moved = await refresh(phone.body.refreshToken).expect(200);
    await refresh(other.body.refreshToken).expect(401);
    await refresh(moved.body.refreshToken).expect(401);
    await closed(moved.body.accessToken);
  });

  it('refuses a session past its end date', async () => {
    const session = await signIn();
    await db.query(
      `UPDATE device_sessions SET created_at = now() - interval '2 days', expires_at = now() - interval '1 second'
        WHERE device_id = $1`,
      [session.deviceId],
    );
    await http().post('/v1/auth/refresh').send({ refreshToken: session.refreshToken }).expect(401);
    await http()
      .get('/v1/me')
      .set(...bearer(session.accessToken))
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

  describe('two-factor code', () => {
    let address = 0;
    beforeEach(() => {
      address++;
    });
    const from = () => `10.0.0.${address}`;

    const account = async () => {
      const subject = randomUUID();
      const response = await http()
        .post('/v1/auth/google')
        .set('X-Forwarded-For', from())
        .send({ idToken: await idToken(subject), platform: 'android' })
        .expect(200);
      const session = response.body as {
        accessToken: string;
        refreshToken: string;
        deviceId: string;
        deviceSecret: string;
        hasPin: boolean;
      };
      expect(session.hasPin).toBe(false);
      await http()
        .put('/v1/me/pin')
        .set(...bearer(session.accessToken))
        .send({ pin: '4821' })
        .expect(204);
      return { subject, session };
    };
    const attempt = async (subject: string, extra: object = {}) =>
      http()
        .post('/v1/auth/google')
        .set('X-Forwarded-For', from())
        .send({ idToken: await idToken(subject), platform: 'android', ...extra });
    const code = (response: { body: unknown }) =>
      (response.body as { error: { code: string } }).error.code;

    it('is asked from a new installation only, never on the device id alone', async () => {
      const { subject, session } = await account();
      const { deviceId, deviceSecret } = session;
      expect((await attempt(subject, { deviceId, deviceSecret })).status).toBe(200);
      expect(code(await attempt(subject))).toBe('pin_required');
      // Correspondents know device ids.
      expect(code(await attempt(subject, { deviceId }))).toBe('pin_required');
      expect(code(await attempt(subject, { pin: '0000' }))).toBe('pin_wrong');
      const ok = await attempt(subject, { pin: '4821' });
      expect(ok.status).toBe(200);
      expect((ok.body as { hasPin: boolean }).hasPin).toBe(true);
    });

    it('pauses after five wrong codes, also in parallel', async () => {
      const { subject } = await account();
      const answers = await Promise.all(
        Array.from({ length: 8 }, () => attempt(subject, { pin: '0000' })),
      );
      const codes = answers.map(code).sort();
      expect(codes.filter((c) => c === 'pin_wrong')).toHaveLength(5);
      expect(codes.filter((c) => c === 'pin_locked')).toHaveLength(3);
      expect(code(await attempt(subject, { pin: '4821' }))).toBe('pin_locked');
    });

    it('changes only with the current code', async () => {
      const { session } = await account();
      const put = (body: object) =>
        http()
          .put('/v1/me/pin')
          .set(...bearer(session.accessToken))
          .send(body);
      expect(code(await put({ pin: '1111' }))).toBe('pin_required');
      expect(code(await put({ pin: '1111', currentPin: '0000' }))).toBe('pin_wrong');
      expect((await put({ pin: '1111', currentPin: '4821' })).status).toBe(204);
      expect((await put({ pin: '12345' })).status).toBe(400);
    });

    it('removes a forgotten code after seven days, unless a device is still in use', async () => {
      const { subject, session } = await account();
      expect(code(await attempt(subject, { forgotPin: true }))).toBe('pin_reset_pending');
      await http()
        .post('/v1/auth/refresh')
        .send({ refreshToken: session.refreshToken })
        .expect(200);
      const pending = async () =>
        (
          await db.query<{ reset_after: Date | null }>(
            `SELECT p.reset_after FROM account_recovery_options p
               JOIN auth_identities a USING (user_id) WHERE a.provider_subject = $1`,
            [subject],
          )
        ).rows[0]?.reset_after;
      expect(await pending()).toBeNull();
      await attempt(subject, { forgotPin: true });
      await db.query(
        `UPDATE account_recovery_options SET reset_after = now() - interval '1 minute'
          WHERE user_id = (SELECT user_id FROM auth_identities WHERE provider_subject = $1)`,
        [subject],
      );
      const response = await attempt(subject);
      expect(response.status).toBe(200);
      expect((response.body as { hasPin: boolean }).hasPin).toBe(false);
    });
  });

  it('finds someone by email or phone, without ever sending them back', async () => {
    const person = async (email: string) => {
      const response = await http()
        .post('/v1/auth/google')
        .send({
          idToken: await idToken(randomUUID(), CLIENT_ID, '5m', email),
          platform: 'android',
        })
        .expect(200);
      const bearer = `Bearer ${(response.body as { accessToken: string }).accessToken}`;
      const username = `u${randomUUID().replace(/-/g, '').slice(0, 20)}`;
      await http()
        .post('/v1/me/profile')
        .set('authorization', bearer)
        .send({ username, displayName: 'Nadia' })
        .expect(201);
      return { bearer, username };
    };
    const address = `${randomUUID()}@example.org`;
    const tag = randomUUID().replace(/-/g, '').slice(0, 10);
    const found = await person(address);
    const seeker = await person(`${randomUUID()}@example.org`);
    const phone = `+509${String(Math.floor(Math.random() * 1e8)).padStart(8, '0')}`;
    await http()
      .put('/v1/me/details')
      .set('authorization', found.bearer)
      .send({ phone: `${phone.slice(0, 4)} ${phone.slice(4, 8)}-${phone.slice(8)}` })
      .expect(200);
    // Saving the rest of the details keeps the number, which is never sent back.
    const saved = await http()
      .put('/v1/me/details')
      .set('authorization', found.bearer)
      .send({ city: 'Jacmel', firstName: 'Zoé', lastName: `Dorvil${tag}` })
      .expect(200);
    expect(saved.body).toMatchObject({ phoneEnd: phone.slice(-2) });
    expect(JSON.stringify(saved.body)).not.toContain(phone);
    const lookup = (query: string) =>
      http().post('/v1/users/lookup').set('authorization', seeker.bearer).send({ query });
    for (const query of [address.toUpperCase(), phone, found.username]) {
      const answer = await lookup(query).expect(200);
      expect(answer.body).toMatchObject({ items: [{ username: found.username }] });
      expect(JSON.stringify(answer.body)).not.toContain('@example');
    }
    // By full name, in either order, without accents; private names stay private.
    for (const query of [`zoe dorvil${tag}`, `Dorvil${tag} Zo`]) {
      const answer = await lookup(query).expect(200);
      expect(answer.body).toMatchObject({ items: [{ username: found.username }] });
      expect(JSON.stringify(answer.body)).not.toContain('Dorvil');
    }
    for (const query of [`x${address}`, '+509 12', 'nadia@exam', '37123456', 'zz', '%%%']) {
      expect((await lookup(query).expect(200)).body).toEqual({ items: [] });
    }
    // Whoever does not want to be found is not.
    await http()
      .patch('/v1/me/privacy')
      .set('authorization', found.bearer)
      .send({ discoverableBy: 'nobody' })
      .expect(200);
    expect((await lookup(address).expect(200)).body).toEqual({ items: [] });
  });
});
