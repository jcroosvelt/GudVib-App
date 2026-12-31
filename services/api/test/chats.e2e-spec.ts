import { randomUUID } from 'node:crypto';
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
import { befriend } from './support/befriend.js';

const CLIENT_ID = 'test-client.apps.googleusercontent.com';
// Unique per run, so that the searches below only meet this run's accounts.
const run = `t${randomBytes(4).toString('hex')}`;

describe('Encrypted message relay (real PostgreSQL)', () => {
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
    put: (url: string) => http().put(url).auth(token, { type: 'bearer' }),
    delete: (url: string) => http().delete(url).auth(token, { type: 'bearer' }),
    patch: (url: string) => http().patch(url).auth(token, { type: 'bearer' }),
  });

  /** Every account of this file is connected to the others. */
  const known: string[] = [];

  async function account(name: string) {
    const session = await signIn(name);
    const username = `k${name}${run.replace(/\W/g, '').slice(-8)}`.toLowerCase();
    await call(session.accessToken)
      .post('/v1/me/profile')
      .send({ username, displayName: name })
      .expect(201);
    known.push(username);
    await befriend(known);
    return { ...session, username };
  }

  const bytes = (text: string) => Buffer.from(text).toString('base64');
  const identityKey = Buffer.alloc(32, 7).toString('base64');

  const publish = (token: string, packages: string[], lastResort?: string) =>
    call(token)
      .put('/v1/me/device/keys')
      .send({ identityKey, keyPackages: packages.map(bytes), lastResort });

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

  async function ready(name: string) {
    const person = await account(name);
    await publish(person.accessToken, ['p1', 'p2', 'p3'], bytes('spare')).expect(200);
    return person;
  }

  const open = (token: string, username: string) =>
    call(token).post('/v1/chats/direct').send({ username });

  const queue = async (token: string) => {
    const response = await call(token).get('/v1/me/envelopes').expect(200);
    return response.body.items as { id: string; kind: string; ciphertext: string }[];
  };

  const send = (token: string, chat: string, epoch: number, text: string) =>
    call(token)
      .post(`/v1/chats/${chat}/messages`)
      .send({ clientMessageId: randomUUID(), epoch, ciphertext: bytes(text) });

  it('gives both people the same chat and hides it from others', async () => {
    const [ann, ben, eve] = [await ready('f'), await ready('g'), await ready('h')];
    const mine = await open(ann.accessToken, ben.username).expect(200);
    const theirs = await open(ben.accessToken, ann.username).expect(200);
    expect(theirs.body.id).toBe(mine.body.id);
    expect(mine.body).toMatchObject({ epoch: 0, peer: { username: ben.username } });
    expect(mine.body.devices).toHaveLength(2);
    await call(eve.accessToken).get(`/v1/chats/${mine.body.id}`).expect(404);
    await send(eve.accessToken, mine.body.id, 1, 'x').expect(404);
    await open(ann.accessToken, ann.username).expect(400);

    // Without an accepted request, nothing: neither opening nor writing.
    await call(ann.accessToken).delete(`/v1/me/contacts/${ben.username}`).expect(204);
    await open(ann.accessToken, ben.username).expect(403);
    await call(ann.accessToken).put(`/v1/me/contacts/${ben.username}`).expect(204);
    await open(ann.accessToken, ben.username).expect(403);
    await call(ben.accessToken).put(`/v1/me/contacts/${ann.username}`).expect(204);
    await open(ann.accessToken, ben.username).expect(200);
  });

  it('wakes a device that waits as soon as something arrives', async () => {
    const [ann, ben] = [await ready('wa'), await ready('wb')];
    const chat = (await open(ann.accessToken, ben.username).expect(200)).body.id as string;
    const wait = (token: string, seconds: number) =>
      call(token).get(`/v1/me/envelopes/wait?seconds=${seconds}`);

    await wait(ben.accessToken, 1).expect(200, { waiting: false, typing: [], changed: [] });

    const started = Date.now();
    const news = wait(ben.accessToken, 25).then((response) => response);
    await new Promise((resolve) => setTimeout(resolve, 300));
    await call(ann.accessToken)
      .post(`/v1/chats/${chat}/commits`)
      .send({
        epoch: 0,
        commit: bytes('commit-1'),
        welcome: bytes('welcome-1'),
        welcomeDeviceIds: [ben.deviceId],
      })
      .expect(200);
    expect((await news).body).toEqual({ waiting: true, typing: [], changed: [] });
    expect(Date.now() - started).toBeLessThan(10_000);
    // Already queued: no wait at all.
    await wait(ben.accessToken, 25).expect(200, { waiting: true, typing: [], changed: [] });

    await wait(ben.accessToken, 26).expect(400);
    await http().get('/v1/me/envelopes/wait').expect(401);
  });

  it('tells that someone is writing, only when they allow it', async () => {
    const [ann, ben] = [await ready('ty'), await ready('tz')];
    const chat = (await open(ann.accessToken, ben.username).expect(200)).body.id as string;
    const wait = (seconds: number) =>
      call(ben.accessToken)
        .get(`/v1/me/envelopes/wait?seconds=${seconds}`)
        .then((response) => response.body as { waiting: boolean; typing: string[] });
    const write = () => call(ann.accessToken).post(`/v1/chats/${chat}/typing`);
    const pause = () => new Promise((resolve) => setTimeout(resolve, 300));

    // Turned off: nothing is passed on.
    await call(ann.accessToken)
      .patch('/v1/me/privacy')
      .send({ typingIndicator: false })
      .expect(200);
    let news = wait(1);
    await pause();
    await write().expect(204);
    expect(await news).toEqual({ waiting: false, typing: [], changed: [] });

    await call(ann.accessToken).patch('/v1/me/privacy').send({ typingIndicator: true }).expect(200);
    // Two tabs of one device both hear it, and neither ends the other.
    const both = [wait(25), wait(25)];
    await pause();
    await write().expect(204);
    for (const heard of await Promise.all(both)) {
      expect(heard).toEqual({ waiting: false, typing: [chat], changed: [] });
    }

    // Someone outside the chat learns nothing about it.
    const eve = await ready('tv');
    await call(eve.accessToken).post(`/v1/chats/${chat}/typing`).expect(404);
  });

  it('orders one change per epoch, queues in order and deletes on receipt', async () => {
    const [ann, ben] = [await ready('i'), await ready('j')];
    const chat = (await open(ann.accessToken, ben.username).expect(200)).body.id as string;
    const setup = {
      epoch: 0,
      commit: bytes('commit-1'),
      welcome: bytes('welcome-1'),
      welcomeDeviceIds: [ben.deviceId],
    };
    const commit = (token: string, body: object) =>
      call(token).post(`/v1/chats/${chat}/commits`).send(body);
    await commit(ann.accessToken, setup).expect(200, { epoch: 1 });
    // The same request again changes nothing; a competing one is refused.
    await commit(ann.accessToken, setup).expect(200, { epoch: 1 });
    await commit(ben.accessToken, { epoch: 0, commit: bytes('other') }).expect(409);
    await send(ann.accessToken, chat, 0 + 1, 'hello').expect(204);
    await send(ann.accessToken, chat, 2, 'early').expect(409);
    // Room for a voice note, and a limit all the same.
    await send(ben.accessToken, chat, 1, 'v'.repeat(500_000)).expect(204);
    await send(ben.accessToken, chat, 1, 'v'.repeat(600_000)).expect(413);

    const waiting = await queue(ben.accessToken);
    expect(waiting.map((e) => e.kind)).toEqual(['welcome', 'message']);
    expect(Buffer.from(waiting[1]!.ciphertext, 'base64').toString()).toBe('hello');
    // Ann only has Ben's large one, not her own.
    expect(await queue(ann.accessToken)).toHaveLength(1);
    // Only the recipient can remove its envelopes.
    const ids = waiting.map((e) => e.id);
    await call(ann.accessToken).post('/v1/me/envelopes/ack').send({ ids }).expect(204);
    expect(await queue(ben.accessToken)).toHaveLength(2);
    await call(ben.accessToken).post('/v1/me/envelopes/ack').send({ ids }).expect(204);
    expect(await queue(ben.accessToken)).toHaveLength(0);

    await call(ben.accessToken).put(`/v1/me/blocks/${ann.username}`).expect(204);
    await send(ann.accessToken, chat, 1, 'blocked').expect(403);
  });

  it('lets a device that lost the group begin a new one', async () => {
    const [ann, ben] = [await ready('r'), await ready('s')];
    const chat = (await open(ann.accessToken, ben.username).expect(200)).body.id as string;
    const commit = (token: string, body: object) =>
      call(token).post(`/v1/chats/${chat}/commits`).send(body);
    const start = (to: string, text: string, epoch: number) => ({
      epoch,
      commit: bytes(`commit-${text}`),
      welcome: bytes(`welcome-${text}`),
      welcomeDeviceIds: [to],
    });
    // Nothing to replace yet.
    await commit(ann.accessToken, { ...start(ben.deviceId, 'x', 0), reset: true }).expect(400);
    await commit(ann.accessToken, start(ben.deviceId, 'a', 0)).expect(200, { epoch: 1 });
    await commit(ann.accessToken, { epoch: 1, commit: bytes('b') }).expect(200, { epoch: 2 });

    const again = { ...start(ann.deviceId, 'c', 2), reset: true };
    await commit(ben.accessToken, again).expect(200, { epoch: 1 });
    // Asked twice after a lost answer: done once.
    await commit(ben.accessToken, again).expect(200, { epoch: 1 });
    await send(ben.accessToken, chat, 1, 'me again').expect(204);
    await send(ann.accessToken, chat, 2, 'old group').expect(409);
    const waiting = await queue(ann.accessToken);
    expect(waiting.map((e) => e.kind)).toEqual(['welcome', 'message']);
  });
});
