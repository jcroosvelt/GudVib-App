import 'reflect-metadata';
import type { NestExpressApplication } from '@nestjs/platform-express';
import { Test } from '@nestjs/testing';
import { createLocalJWKSet, exportJWK, generateKeyPair, SignJWT, type CryptoKey } from 'jose';
import { createHash, randomBytes, randomUUID } from 'node:crypto';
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

describe('Scheduled sends (real PostgreSQL)', () => {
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
    // Only a device with keys is sent anything.
    await call(session.accessToken)
      .put('/v1/me/device/keys')
      .send({
        identityKey: randomBytes(32).toString('base64'),
        keyPackages: [randomBytes(32).toString('base64')],
      })
      .expect(200);
    return { ...session, username };
  }

  beforeAll(async () => {
    const pair = await generateKeyPair('RS256');
    privateKey = pair.privateKey;
    const jwks = createLocalJWKSet({
      keys: [{ ...(await exportJWK(pair.publicKey)), alg: 'RS256' }],
    });
    directory = await mkdtemp(join(tmpdir(), 'gudvib-scheduled-'));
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

  const soon = () => new Date(Date.now() + 3_600_000).toISOString();
  const sealed = () => randomBytes(60).toString('base64');
  const due = (id: string) =>
    db.query("UPDATE scheduled_sends SET next_at = now() - interval '1 second' WHERE id = $1", [
      id,
    ]);
  const release = () => http().post('/v1/scheduled/release').expect(200);
  const envelopes = async (who: Person) =>
    (
      (await call(who.accessToken).get('/v1/me/envelopes').expect(200)).body as {
        items: { kind: string; ciphertext: string; chatId: string }[];
      }
    ).items.filter((e) => e.kind === 'due');

  it('leaves at its hour without its writer, once, and only for its chats', async () => {
    const ann = await account('ann');
    const ben = await account('ben');
    const eve = await account('eve');
    const chatId = await directChat(ann, ben);
    const content = sealed();
    const id = randomUUID();
    const body = { id, kind: 'chat', at: soon(), everyDays: 0, chatIds: [chatId], sealed: content };
    await call(eve.accessToken).post('/v1/scheduled').send(body).expect(404);
    await call(ann.accessToken).post('/v1/scheduled').send(body).expect(204);
    // Sent again after a lost answer: kept once.
    await call(ann.accessToken).post('/v1/scheduled').send(body).expect(204);
    await call(eve.accessToken).post('/v1/scheduled').send(body).expect(403);
    const list = await call(ann.accessToken).get('/v1/scheduled').expect(200);
    expect(list.body.items).toEqual([{ id, at: body.at, everyDays: 0 }]);

    // Nothing leaves early, not even to its writer.
    expect((await release()).body.next).toBeTruthy();
    expect(await envelopes(ben)).toEqual([]);
    await call(ben.accessToken).get(`/v1/scheduled/${id}`).expect(404);

    await due(id);
    await release();
    await release();
    for (const who of [ann, ben]) {
      const got = await envelopes(who);
      expect(got).toHaveLength(1);
      expect(got[0]!.chatId).toBe(chatId);
      expect(Buffer.from(got[0]!.ciphertext, 'base64').toString()).toMatch(
        new RegExp(`^${id}\\|1\\|`),
      );
      const read = await call(who.accessToken).get(`/v1/scheduled/${id}`).expect(200);
      expect(read.body).toEqual({ sealed: content });
    }
    expect(await envelopes(eve)).toEqual([]);
    await call(eve.accessToken).get(`/v1/scheduled/${id}`).expect(404);
    expect((await call(ann.accessToken).get('/v1/scheduled')).body.items).toEqual([]);
  });

  it('can be taken back, and repeats for Premium only', async () => {
    const ann = await account('cleo');
    const ben = await account('dino');
    const chatId = await directChat(ann, ben);
    const id = randomUUID();
    const body = {
      id,
      kind: 'status',
      at: soon(),
      everyDays: 0,
      chatIds: [chatId],
      sealed: sealed(),
    };
    await call(ann.accessToken).post('/v1/scheduled').send(body).expect(204);
    await call(ben.accessToken).delete(`/v1/scheduled/${id}`).expect(204);
    expect((await call(ann.accessToken).get('/v1/scheduled')).body.items).toHaveLength(1);
    await call(ann.accessToken).delete(`/v1/scheduled/${id}`).expect(204);
    await due(id);
    await release();
    expect(await envelopes(ben)).toEqual([]);

    const daily = { ...body, id: randomUUID(), everyDays: 1, zone: 'America/Port-au-Prince' };
    await call(ann.accessToken).post('/v1/scheduled').send(daily).expect(403);
    await db.query(
      `UPDATE users SET premium_until = now() + interval '1 year' WHERE id =
         (SELECT user_id FROM user_profiles WHERE username_normalized = $1)`,
      [ann.username],
    );
    await call(ann.accessToken).post('/v1/scheduled').send(daily).expect(204);
    await due(daily.id);
    await release();
    expect(await envelopes(ben)).toHaveLength(1);
    const [next] = (await call(ann.accessToken).get('/v1/scheduled')).body.items as {
      at: string;
    }[];
    expect(new Date(next!.at).getTime()).toBeGreaterThan(Date.now() + 20 * 3_600_000);
    // What was taken back after it left once stays readable, and leaves no more.
    await call(ann.accessToken).delete(`/v1/scheduled/${daily.id}`).expect(204);
    await call(ben.accessToken).get(`/v1/scheduled/${daily.id}`).expect(200);
    expect((await call(ann.accessToken).get('/v1/scheduled')).body.items).toEqual([]);
  });

  it('holds its files, and leaves nothing to someone blocked since', async () => {
    const ann = await account('fay');
    const ben = await account('gil');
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
    const id = randomUUID();
    const at = new Date(Date.now() + 40 * 24 * 3_600_000).toISOString();
    await call(ann.accessToken)
      .post('/v1/scheduled')
      .send({
        id,
        kind: 'chat',
        at,
        everyDays: 0,
        chatIds: [chatId],
        sealed: sealed(),
        mediaIds: [upload.id],
      })
      .expect(204);
    const { rows } = await db.query<{ until: Date }>(
      'SELECT expires_at AS until FROM attachment_uploads WHERE id = $1',
      [upload.id],
    );
    expect(rows[0]!.until.getTime()).toBeGreaterThan(new Date(at).getTime());

    await call(ben.accessToken).put(`/v1/me/blocks/${ann.username}`).expect(204);
    await due(id);
    await release();
    expect(await envelopes(ben)).toEqual([]);
  });

  it('publishes in a channel at its hour', async () => {
    const owner = await account('hal');
    const made = await call(owner.accessToken)
      .post('/v1/channels')
      .send({ name: 'Nouvelles', handle: `s${run}` })
      .expect(200);
    const channelId = (made.body as { id: string }).id;
    const id = randomUUID();
    await call(owner.accessToken)
      .post('/v1/scheduled')
      .send({
        id,
        kind: 'post',
        at: soon(),
        everyDays: 0,
        channelId,
        posts: [{ text: 'un' }, { text: 'deux' }],
      })
      .expect(204);
    const posts = async () =>
      (
        (await call(owner.accessToken).get(`/v1/channels/${channelId}/posts`).expect(200)).body as {
          posts: { text: string }[];
        }
      ).posts.map((p) => p.text);
    expect(await posts()).toEqual([]);
    await due(id);
    await release();
    expect((await posts()).sort()).toEqual(['deux', 'un']);
  });
});
