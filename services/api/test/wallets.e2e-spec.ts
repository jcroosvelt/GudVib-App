import 'reflect-metadata';
import type { NestExpressApplication } from '@nestjs/platform-express';
import { Test } from '@nestjs/testing';
import { createLocalJWKSet, exportJWK, generateKeyPair, SignJWT, type CryptoKey } from 'jose';
import { randomBytes, randomUUID } from 'node:crypto';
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

describe('Group wallets (real PostgreSQL)', () => {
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
    directory = await mkdtemp(join(tmpdir(), 'gudvib-wallets-'));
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

  it('counts only confirmed money, and only for those who may manage', async () => {
    const ann = await account('ann');
    const ben = await account('ben');
    const cat = await account('cat');
    const group = await call(ann.accessToken)
      .post('/v1/chats/group')
      .send({ usernames: [ben.username] })
      .expect(200);
    const chat = group.body.id as string;
    const id = randomUUID();
    const wallet = { id, title: 'Voyage', currency: 'HTG', goal: 100_000 };
    await call(cat.accessToken).post(`/v1/chats/${chat}/wallets`).send(wallet).expect(404);
    for (const bad of [{ currency: 'gourde' }, { goal: 10.5 }, { goal: -1 }, { title: ' ' }]) {
      await call(ben.accessToken)
        .post(`/v1/chats/${chat}/wallets`)
        .send({ ...wallet, ...bad })
        .expect(400);
    }
    // Sent twice, made once; a plain member manages what they opened.
    await call(ben.accessToken).post(`/v1/chats/${chat}/wallets`).send(wallet).expect(201);
    await call(ben.accessToken).post(`/v1/chats/${chat}/wallets`).send(wallet).expect(201);

    const gift = { id: randomUUID(), amount: 40_000, note: 'en espèces' };
    const url = `/v1/wallets/${id}`;
    await call(cat.accessToken).get(url).expect(404);
    await call(ann.accessToken).post(`${url}/contributions`).send(gift).expect(201);
    const declared = await call(ann.accessToken)
      .post(`${url}/contributions`)
      .send(gift)
      .expect(201);
    expect(declared.body).toMatchObject({ confirmed: 0, pending: 40_000, balance: 0 });
    expect(declared.body.contributions).toHaveLength(1);

    const line = `${url}/contributions/${gift.id}`;
    const both = await Promise.all(
      [1, 2].map(() => call(ben.accessToken).post(`${line}/decide`).send({ confirmed: true })),
    );
    for (const answer of both) {
      expect(answer.status).toBe(200);
      expect(answer.body).toMatchObject({ confirmed: 40_000, pending: 0, balance: 40_000 });
    }
    // Decided: it can no longer be refused or taken back.
    await call(ben.accessToken).post(`${line}/decide`).send({ confirmed: false }).expect(404);
    await call(ann.accessToken).delete(line).expect(404);

    const cost = { id: randomUUID(), amount: 15_000, label: 'Transport' };
    const spent = await call(ben.accessToken).post(`${url}/expenses`).send(cost).expect(201);
    expect(spent.body).toMatchObject({ spent: 15_000, balance: 25_000 });
    const voided = await call(ann.accessToken)
      .post(`${url}/expenses/${cost.id}/void`)
      .expect(200);
    expect(voided.body).toMatchObject({ spent: 0, balance: 40_000 });
    expect(voided.body.expenses[0].voided).toBe(true);
    expect(voided.body.journal.map((e: { action: string }) => e.action)).toEqual([
      'voided',
      'spent',
      'confirmed',
      'declared',
      'opened',
    ]);

    await call(ben.accessToken).post(`${url}/close`).expect(200);
    await call(ann.accessToken)
      .post(`${url}/contributions`)
      .send({ id: randomUUID(), amount: 1 })
      .expect(409);
    const list = await call(ann.accessToken).get(`/v1/chats/${chat}/wallets`).expect(200);
    expect(list.body.wallets).toMatchObject([{ id, closed: true, balance: 40_000 }]);
  });

  it('keeps managing for the admins, and leaving shuts the door', async () => {
    const eve = await account('eve');
    const fay = await account('fay');
    const group = await call(eve.accessToken)
      .post('/v1/chats/group')
      .send({ usernames: [fay.username] })
      .expect(200);
    const id = randomUUID();
    await call(eve.accessToken)
      .post(`/v1/chats/${group.body.id}/wallets`)
      .send({ id, title: 'Caisse', currency: 'USD' })
      .expect(201);
    const mine = { id: randomUUID(), amount: 500 };
    const url = `/v1/wallets/${id}`;
    const seen = await call(fay.accessToken).post(`${url}/contributions`).send(mine).expect(201);
    expect(seen.body.manage).toBe(false);
    await call(fay.accessToken)
      .post(`${url}/contributions/${mine.id}/decide`)
      .send({ confirmed: true })
      .expect(403);
    await call(fay.accessToken)
      .post(`${url}/expenses`)
      .send({ id: randomUUID(), amount: 1, label: 'x' })
      .expect(403);
    await call(fay.accessToken).post(`${url}/close`).expect(403);
    await call(fay.accessToken).delete(`${url}/contributions/${mine.id}`).expect(200);
    await db.query(
      `UPDATE chat_members SET left_at = now()
        WHERE chat_id = $1 AND role = 'member'`,
      [group.body.id],
    );
    await call(fay.accessToken).get(url).expect(404);
  });
});
