import 'reflect-metadata';
import type { NestExpressApplication } from '@nestjs/platform-express';
import { Test } from '@nestjs/testing';
import { createLocalJWKSet, exportJWK, generateKeyPair, SignJWT, type CryptoKey } from 'jose';
import { mkdtemp } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { randomBytes } from 'node:crypto';
import pg from 'pg';
import request from 'supertest';
import { AppModule } from '../src/app.module.js';
import { GOOGLE_VERIFIER, GoogleVerifier } from '../src/modules/auth/google-verifier.js';
import { configureApp } from '../src/setup.js';

const CLIENT_ID = 'test-client.apps.googleusercontent.com';
// Unique per run, so that the searches below only meet this run's accounts.
const run = `t${randomBytes(4).toString('hex')}`;

describe('Devices and sessions (real PostgreSQL)', () => {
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
    delete: (url: string) => http().delete(url).auth(token, { type: 'bearer' }),
  });

  const devices = async (token: string) => {
    const response = await call(token).get('/v1/me/devices').expect(200);
    return response.body.items as { id: string; current: boolean; lastActiveOn: string }[];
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
      PIN_PEPPER: randomBytes(32).toString('hex'),
      // The sealed backups go to the file store.
      MEDIA_STORE: 'local',
      MEDIA_DIR: await mkdtemp(join(tmpdir(), 'gudvib-backup-')),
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

  it('lists signed-in devices, the current one first', async () => {
    const phone = await signIn('a');
    const tablet = await signIn('a');
    const list = await devices(tablet.accessToken);
    expect(list.map((d) => [d.id, d.current])).toEqual([
      [tablet.deviceId, true],
      [phone.deviceId, false],
    ]);
    expect(list[0]!.lastActiveOn).toMatch(/^\d{4}-\d{2}-\d{2}$/);
  });

  it('cuts off a revoked device at once', async () => {
    const phone = await signIn('b');
    const lost = await signIn('b');
    await call(phone.accessToken).delete(`/v1/me/devices/${lost.deviceId}`).expect(204);
    await call(lost.accessToken).get('/v1/me').expect(401);
    await http().post('/v1/auth/refresh').send({ refreshToken: lost.refreshToken }).expect(401);
    expect(await devices(phone.accessToken)).toHaveLength(1);
    // Signing in again on it creates a new device.
    const again = await signIn('b', lost.deviceId);
    expect(again.deviceId).not.toBe(lost.deviceId);
  });

  it('protects the current device and those of other accounts', async () => {
    const mine = await signIn('c');
    const theirs = await signIn('d');
    await call(mine.accessToken).delete(`/v1/me/devices/${mine.deviceId}`).expect(409);
    await call(mine.accessToken).delete(`/v1/me/devices/${theirs.deviceId}`).expect(404);
    await call(mine.accessToken).delete('/v1/me/devices/not-a-uuid').expect(400);
    await call(theirs.accessToken).get('/v1/me').expect(200);
  });

  it('signs out every other device and records it', async () => {
    const first = await signIn('e');
    const second = await signIn('e');
    await call(second.accessToken).post('/v1/me/devices/revoke-others').expect(204);
    await call(first.accessToken).get('/v1/me').expect(401);
    expect(await devices(second.accessToken)).toHaveLength(1);
    const events = await call(second.accessToken).get('/v1/me/security-events').expect(200);
    const codes = (events.body.items as { code: string }[]).map((e) => e.code);
    expect(codes).toContain('device.revoked');
    expect(codes.filter((c) => c === 'device.added')).toHaveLength(2);
  });

  it('gives each account its own key for the copy on the phone', async () => {
    const mine = await signIn('copy');
    const other = await signIn('copy-other');
    const key = async (token: string) =>
      ((await call(token).get('/v1/me/backup/local-key').expect(200)).body as { key: string }).key;
    const first = await key(mine.accessToken);
    expect(Buffer.from(first, 'base64')).toHaveLength(32);
    // Asked again, after a reinstall: the same one.
    expect(await key(mine.accessToken)).toBe(first);
    expect(await key(other.accessToken)).not.toBe(first);
    await http().get('/v1/me/backup/local-key').expect(401);
  });

  it('keeps one sealed backup per account, for its owner only', async () => {
    const mine = await signIn('backup');
    const other = await signIn('backup-other');
    const put = (token: string, payload: string) =>
      http().put('/v1/me/backup').auth(token, { type: 'bearer' }).send({ payload });
    const read = async (token: string) =>
      (await call(token).get('/v1/me/backup').expect(200)).body as { payload: string | null };

    expect((await read(mine.accessToken)).payload).toBeNull();
    await put(mine.accessToken, randomBytes(64).toString('base64')).expect(204);
    const sealed = randomBytes(900 * 1024).toString('base64');
    await put(mine.accessToken, sealed).expect(204);
    expect((await read(mine.accessToken)).payload).toBe(sealed);
    expect((await read(other.accessToken)).payload).toBeNull();

    await put(mine.accessToken, 'not base64 !').expect(400);
    await put(mine.accessToken, '').expect(400);
    await put(mine.accessToken, randomBytes(3 * 1024 * 1024 + 3).toString('base64')).expect(400);
    await http().get('/v1/me/backup').expect(401);

    await call(mine.accessToken).delete('/v1/me/backup').expect(204);
    expect((await read(mine.accessToken)).payload).toBeNull();
  });
});
