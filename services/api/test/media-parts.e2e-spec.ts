import 'reflect-metadata';
import { createHash, randomBytes } from 'node:crypto';
import { mkdtemp, readdir, rm } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import type { NestExpressApplication } from '@nestjs/platform-express';
import { Test } from '@nestjs/testing';
import { createLocalJWKSet, exportJWK, generateKeyPair, SignJWT, type CryptoKey } from 'jose';
import pg from 'pg';
import request from 'supertest';
import { AppModule } from '../src/app.module.js';
import { GOOGLE_VERIFIER, GoogleVerifier } from '../src/modules/auth/google-verifier.js';
import { MediaService } from '../src/modules/media/media.service.js';
import { PART_BYTES } from '../src/modules/media/media-store.js';
import { configureApp } from '../src/setup.js';
import { befriend } from './support/befriend.js';

const CLIENT_ID = 'test-client.apps.googleusercontent.com';
const run = `m${randomBytes(4).toString('hex')}`;

describe('A large file sent in parts (real PostgreSQL, local storage)', () => {
  let app: NestExpressApplication;
  let privateKey: CryptoKey;
  let directory: string;
  const db = new pg.Pool({ connectionString: process.env.DATABASE_URL });
  const subjects: string[] = [];

  const http = () => request(app.getHttpServer());
  const call = (token: string) => ({
    get: (url: string) => http().get(url).auth(token, { type: 'bearer' }),
    post: (url: string) => http().post(url).auth(token, { type: 'bearer' }),
    delete: (url: string) => http().delete(url).auth(token, { type: 'bearer' }),
  });

  /** Every account of this file is connected to the others. */
  const known: string[] = [];

  async function account(name: string) {
    const subject = `${run}-${name}`;
    subjects.push(subject);
    const idToken = await new SignJWT({ name })
      .setProtectedHeader({ alg: 'RS256' })
      .setSubject(subject)
      .setIssuer('https://accounts.google.com')
      .setAudience(CLIENT_ID)
      .setExpirationTime('5m')
      .sign(privateKey);
    const { body } = await http()
      .post('/v1/auth/google')
      .send({ idToken, platform: 'android' })
      .expect(200);
    const token = (body as { accessToken: string }).accessToken;
    const username = `p${name}${run.slice(-8)}`.toLowerCase();
    await call(token).post('/v1/me/profile').send({ username, displayName: name }).expect(201);
    known.push(username);
    await befriend(known);
    return { token, username };
  }

  beforeAll(async () => {
    directory = await mkdtemp(join(tmpdir(), 'gudvib-media-'));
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
      MEDIA_STORE: 'local',
      MEDIA_DIR: directory,
      MEDIA_MAX_BYTES: '20000000',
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
    await rm(directory, { recursive: true, force: true });
    delete process.env.MEDIA_STORE;
  });

  const file = Buffer.from('already encrypted on the device');
  const digest = createHash('sha256').update(file).digest('base64');

  it('keeps the parts that arrived, and puts the file together', async () => {
    const ada = await account('ada');
    const ben = await account('ben');
    const chatId = (
      (await call(ada.token).post('/v1/chats/direct').send({ username: ben.username }).expect(200))
        .body as { id: string }
    ).id;
    const file = randomBytes(PART_BYTES * 2 + 100);
    const create = { byteSize: file.length, purpose: 'message', resumable: true };
    const { body } = await call(ada.token).post('/v1/media').send(create).expect(201);
    const { id, partSize, url } = body as { id: string; partSize: number; url: string };
    expect({ partSize, url }).toEqual({ partSize: PART_BYTES, url: '' });

    const send = async (number: number) => {
      const link = await call(ada.token).post(`/v1/media/${id}/parts/${number}`).expect(200);
      const bytes = file.subarray((number - 1) * PART_BYTES, number * PART_BYTES);
      await http()
        .put(`/v1/${(link.body as { url: string }).url}`)
        .set('content-type', 'application/octet-stream')
        .send(bytes)
        .expect(200);
    };
    const state = async () => (await call(ada.token).get(`/v1/media/${id}/parts`).expect(200)).body;
    const done = { chatIds: [chatId], digest: createHash('sha256').update(file).digest('base64') };

    await send(1);
    await send(3);
    expect(await state()).toEqual({ done: [1, 3], partSize: PART_BYTES, complete: false });
    // Not all there yet, and nobody else may look or add to it.
    await call(ada.token).post(`/v1/media/${id}/complete`).send(done).expect(400);
    await call(ben.token).get(`/v1/media/${id}/parts`).expect(404);
    await call(ben.token).post(`/v1/media/${id}/parts/2`).expect(404);
    await call(ada.token).post(`/v1/media/${id}/parts/4`).expect(404);

    await send(2);
    await call(ada.token).post(`/v1/media/${id}/complete`).send(done).expect(204);
    // The answer may have been lost: asked again, it is simply there.
    expect(await state()).toMatchObject({ complete: true });
    await call(ada.token).post(`/v1/media/${id}/complete`).send(done).expect(204);

    const link = await call(ben.token).get(`/v1/media/${id}`).expect(200);
    const got = await http()
      .get(`/v1/${(link.body as { url: string }).url}`)
      .buffer(true)
      .parse((res, end) => {
        const chunks: Buffer[] = [];
        res.on('data', (chunk: Buffer) => chunks.push(chunk));
        res.on('end', () => end(null, Buffer.concat(chunks)));
      })
      .expect(200);
    expect((got.body as Buffer).equals(file)).toBe(true);

    // A small file, or an older application, sends in one piece as before.
    const small = await call(ada.token)
      .post('/v1/media')
      .send({ ...create, byteSize: 100 })
      .expect(201);
    expect((small.body as { url: string }).url).not.toBe('');
    const old = await call(ada.token)
      .post('/v1/media')
      .send({ byteSize: file.length, purpose: 'message' })
      .expect(201);
    expect((old.body as { partSize?: number }).partSize).toBeUndefined();
  });
});
