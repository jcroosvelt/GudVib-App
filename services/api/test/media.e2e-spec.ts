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
import { configureApp } from '../src/setup.js';
import { befriend } from './support/befriend.js';

const CLIENT_ID = 'test-client.apps.googleusercontent.com';
const run = `m${randomBytes(4).toString('hex')}`;

describe('Encrypted files (real PostgreSQL, local storage)', () => {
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
    const username = `m${name}${run.slice(-8)}`.toLowerCase();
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
      MEDIA_MAX_BYTES: '1000',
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

  it('stores a file, shares it with a conversation only, and erases it', async () => {
    const alice = await account('alice');
    const bruno = await account('bruno');
    const carl = await account('carl');
    const chat = await call(alice.token)
      .post('/v1/chats/direct')
      .send({ username: bruno.username })
      .expect(200);
    const chatId = (chat.body as { id: string }).id;

    const { body } = await call(alice.token)
      .post('/v1/media')
      .send({ byteSize: file.length, purpose: 'message' })
      .expect(201);
    const { id, url } = body as { id: string; url: string };

    // Nothing to share before the file is there.
    await call(alice.token)
      .post(`/v1/media/${id}/complete`)
      .send({ chatIds: [chatId], digest })
      .expect(400);
    // A forged link, or a longer file, is refused.
    await http()
      .put(`/v1/${url.replace(/sig=[^&]+/, 'sig=no')}`)
      .send(file)
      .expect(403);
    await http()
      .put(`/v1/${url}`)
      .set('content-type', 'application/octet-stream')
      .send(Buffer.concat([file, file]))
      .expect(403);
    await http()
      .put(`/v1/${url}`)
      .set('content-type', 'application/octet-stream')
      .send(file)
      .expect(200);

    // Only a member of a conversation can share into it.
    await call(carl.token)
      .post(`/v1/media/${id}/complete`)
      .send({ chatIds: [chatId], digest })
      .expect(404);
    await call(bruno.token).get(`/v1/media/${id}`).expect(404);
    await call(alice.token)
      .post(`/v1/media/${id}/complete`)
      .send({ chatIds: [chatId], digest })
      .expect(204);

    const link = await call(bruno.token).get(`/v1/media/${id}`).expect(200);
    const fetched = await http()
      .get(`/v1/${(link.body as { url: string }).url}`)
      .buffer(true)
      .parse((response, done) => {
        const chunks: Buffer[] = [];
        response.on('data', (chunk: Buffer) => chunks.push(chunk));
        response.on('end', () => done(null, Buffer.concat(chunks)));
      })
      .expect(200);
    expect(Buffer.compare(fetched.body as Buffer, file)).toBe(0);

    await call(carl.token).get(`/v1/media/${id}`).expect(404);
    await call(bruno.token).delete(`/v1/media/${id}`).expect(404);
    await call(alice.token).delete(`/v1/media/${id}`).expect(204);
    await call(bruno.token).get(`/v1/media/${id}`).expect(404);
    expect(await readdir(directory)).toEqual([]);
  });

  it('refuses a file over the limit and sweeps the expired ones', async () => {
    const dana = await account('dana');
    await call(dana.token)
      .post('/v1/media')
      .send({ byteSize: 1017, purpose: 'status' })
      .expect(413);
    const { body } = await call(dana.token)
      .post('/v1/media')
      .send({ byteSize: file.length, purpose: 'status' })
      .expect(201);
    const { id, url } = body as { id: string; url: string };
    await http()
      .put(`/v1/${url}`)
      .set('content-type', 'application/octet-stream')
      .send(file)
      .expect(200);
    await db.query('UPDATE attachment_uploads SET expires_at = now() WHERE id = $1', [id]);
    expect(await app.get(MediaService).sweep()).toBeGreaterThanOrEqual(1);
    expect(await readdir(directory)).toEqual([]);
  });

  it('erases a file once every other device of the conversation has it', async () => {
    const erin = await account('erin');
    const femi = await account('femi');
    for (const [index, { token }] of [erin, femi].entries()) {
      await http()
        .put('/v1/me/device/keys')
        .set('authorization', `Bearer ${token}`)
        .send({
          identityKey: Buffer.alloc(32, index + 1).toString('base64'),
          keyPackages: [Buffer.from(`package ${index}`).toString('base64')],
        })
        .expect(200);
    }
    const chat = await call(erin.token)
      .post('/v1/chats/direct')
      .send({ username: femi.username })
      .expect(200);
    const chatId = (chat.body as { id: string }).id;
    const { body } = await call(erin.token)
      .post('/v1/media')
      .send({ byteSize: file.length, purpose: 'message' })
      .expect(201);
    const { id, url } = body as { id: string; url: string };
    await http()
      .put(`/v1/${url}`)
      .set('content-type', 'application/octet-stream')
      .send(file)
      .expect(200);
    await call(erin.token)
      .post(`/v1/media/${id}/complete`)
      .send({ chatIds: [chatId], digest })
      .expect(204);
    const { rows } = await db.query<{ days: string }>(
      `SELECT round(extract(epoch FROM expires_at - now()) / 86400) AS days
         FROM attachment_uploads WHERE id = $1`,
      [id],
    );
    expect(Number(rows[0]!.days)).toBe(10);

    // Its sender is not waited for: saying so changes nothing.
    await call(erin.token).post(`/v1/media/${id}/received`).expect(204);
    await call(femi.token).get(`/v1/media/${id}`).expect(200);
    await call(femi.token).post(`/v1/media/${id}/received`).expect(204);
    // Everyone has it: two more days, then it goes.
    await call(femi.token).get(`/v1/media/${id}`).expect(200);
    const after = await db.query<{ days: string }>(
      `SELECT round(extract(epoch FROM expires_at - now()) / 86400) AS days
         FROM attachment_uploads WHERE id = $1`,
      [id],
    );
    expect(Number(after.rows[0]!.days)).toBe(2);
    await db.query('UPDATE attachment_uploads SET expires_at = now() WHERE id = $1', [id]);
    await app.get(MediaService).sweep();
    await call(femi.token).get(`/v1/media/${id}`).expect(404);
    expect(await readdir(directory)).toEqual([]);
  });
});
