import 'reflect-metadata';
import type { NestExpressApplication } from '@nestjs/platform-express';
import { Test } from '@nestjs/testing';
import { createLocalJWKSet, exportJWK, generateKeyPair, SignJWT, type CryptoKey } from 'jose';
import { createHash, randomBytes } from 'node:crypto';
import { mkdtemp, rm } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import pg from 'pg';
import request from 'supertest';
import { AppModule } from '../src/app.module.js';
import { GOOGLE_VERIFIER, GoogleVerifier } from '../src/modules/auth/google-verifier.js';
import { configureApp } from '../src/setup.js';
import { befriend } from './support/befriend.js';

const CLIENT_ID = 'test-client.apps.googleusercontent.com';
// Unique per run, so that the searches below only meet this run's accounts.
const run = `t${randomBytes(4).toString('hex')}`;

describe('Time capsules (real PostgreSQL)', () => {
  let app: NestExpressApplication;
  let privateKey: CryptoKey;
  const db = new pg.Pool({ connectionString: process.env.DATABASE_URL });
  const subjects: string[] = [];
  let directory: string;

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
    delete: (url: string) => http().delete(url).auth(token, { type: 'bearer' }),
  });

  /** Every account of this file is connected to the others. */
  const known: string[] = [];

  async function account(name: string) {
    const session = await signIn(name);
    const username = `t${name}${run.replace(/\W/g, '').slice(-8)}`.toLowerCase();
    await call(session.accessToken)
      .post('/v1/me/profile')
      .send({ username, displayName: name })
      .expect(201);
    known.push(username);
    await befriend(known);
    return { ...session, username };
  }

  beforeAll(async () => {
    const pair = await generateKeyPair('RS256');
    privateKey = pair.privateKey;
    const jwks = createLocalJWKSet({
      keys: [{ ...(await exportJWK(pair.publicKey)), alg: 'RS256' }],
    });
    directory = await mkdtemp(join(tmpdir(), 'gudvib-capsules-'));
    Object.assign(process.env, {
      MEDIA_STORE: 'local',
      MEDIA_DIR: directory,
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
    await rm(directory, { recursive: true, force: true });
    delete process.env.MEDIA_STORE;
  });

  type Person = Awaited<ReturnType<typeof account>>;

  async function directChat(from: Person, to: Person) {
    const { body } = await call(from.accessToken)
      .post('/v1/chats/direct')
      .send({ username: to.username })
      .expect(200);
    return body.id as string;
  }

  it('hands the content out to members only, and only once due', async () => {
    const ann = await account('ann');
    const ben = await account('ben');
    const eve = await account('eve');
    const chat = (
      await call(ann.accessToken).post('/v1/chats/direct').send({ username: ben.username })
    ).body as { id: string };
    const sealed = randomBytes(48).toString('base64');
    const url = `/v1/chats/${chat.id}/capsules`;
    const soon = new Date(Date.now() + 3_600_000).toISOString();

    await call(ann.accessToken)
      .post(url)
      .send({ sealed, unlockAt: new Date(Date.now() - 1000).toISOString() })
      .expect(400);
    await call(ann.accessToken).post(url).send({ sealed: '', unlockAt: soon }).expect(400);
    await call(eve.accessToken).post(url).send({ sealed, unlockAt: soon }).expect(404);
    const { id } = (
      await call(ann.accessToken).post(url).send({ sealed, unlockAt: soon }).expect(201)
    ).body as { id: string };

    // Not even its author is handed the content before the date.
    for (const who of [ann, ben]) {
      const locked = await call(who.accessToken).get(`/v1/capsules/${id}`).expect(200);
      expect(locked.body).toEqual({ unlockAt: soon, locked: true, sealed: null });
    }
    await call(eve.accessToken).get(`/v1/capsules/${id}`).expect(404);
    await call(ben.accessToken).delete(`/v1/capsules/${id}`).expect(404);

    await db.query('UPDATE message_capsules SET unlock_at = now() WHERE id = $1', [id]);
    const open = await call(ben.accessToken).get(`/v1/capsules/${id}`).expect(200);
    expect(open.body).toMatchObject({ locked: false, sealed });
    await call(eve.accessToken).get(`/v1/capsules/${id}`).expect(404);
    // Once it could be read, it is not taken back.
    await call(ann.accessToken).delete(`/v1/capsules/${id}`).expect(404);

    const other = (
      await call(ann.accessToken).post(url).send({ sealed, unlockAt: soon }).expect(201)
    ).body as { id: string };
    await call(ann.accessToken).delete(`/v1/capsules/${other.id}`).expect(204);
    await call(ben.accessToken).get(`/v1/capsules/${other.id}`).expect(404);
  });

  it('keeps the file of a capsule out of reach until the date, and past ten days', async () => {
    const ann = await account('cleo');
    const ben = await account('dino');
    const chatId = await directChat(ann, ben);
    const file = Buffer.from('already encrypted on the device');
    const upload = (
      await call(ann.accessToken)
        .post('/v1/media')
        .send({ byteSize: file.length, purpose: 'message' })
        .expect(201)
    ).body as { id: string; url: string };
    await http()
      .put(`/v1/${upload.url}`)
      .set('content-type', 'application/octet-stream')
      .send(file)
      .expect(200);
    await call(ann.accessToken)
      .post(`/v1/media/${upload.id}/complete`)
      .send({ chatIds: [chatId], digest: createHash('sha256').update(file).digest('base64') })
      .expect(204);
    const unlockAt = new Date(Date.now() + 40 * 86_400_000).toISOString();
    const body = { sealed: 'AAAA', unlockAt, mediaId: upload.id };
    const url = `/v1/chats/${chatId}/capsules`;
    // Only its sender's own file.
    await call(ben.accessToken).post(url).send(body).expect(404);
    const { id } = (await call(ann.accessToken).post(url).send(body).expect(201)).body as {
      id: string;
    };
    await call(ann.accessToken).post(url).send(body).expect(404);
    await call(ben.accessToken).get(`/v1/media/${upload.id}`).expect(404);
    await call(ann.accessToken).get(`/v1/media/${upload.id}`).expect(404);
    const { rows } = await db.query<{ kept: boolean }>(
      'SELECT expires_at > $2::timestamptz AS kept FROM attachment_uploads WHERE id = $1',
      [upload.id, unlockAt],
    );
    expect(rows[0]!.kept).toBe(true);
    await db.query('UPDATE message_capsules SET unlock_at = now() WHERE id = $1', [id]);
    await call(ben.accessToken).get(`/v1/media/${upload.id}`).expect(200);
  });
});
