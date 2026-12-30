import 'reflect-metadata';
import { BadGatewayException } from '@nestjs/common';
import { randomBytes } from 'node:crypto';
import { mkdtemp, rm } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import type { NestExpressApplication } from '@nestjs/platform-express';
import { Test } from '@nestjs/testing';
import { createLocalJWKSet, exportJWK, generateKeyPair, SignJWT, type CryptoKey } from 'jose';
import pg from 'pg';
import request from 'supertest';
import { AppModule } from '../src/app.module.js';
import {
  PAYMENT_GATEWAY,
  type PaymentGateway,
  type PaymentState,
} from '../src/modules/premium/payment-gateway.js';
import { GOOGLE_VERIFIER, GoogleVerifier } from '../src/modules/auth/google-verifier.js';
import { configureApp } from '../src/setup.js';
import { befriend } from './support/befriend.js';

const CLIENT_ID = 'test-client.apps.googleusercontent.com';
const run = `p${randomBytes(4).toString('hex')}`;

describe('Premium and its payment (real PostgreSQL)', () => {
  let app: NestExpressApplication;
  let privateKey: CryptoKey;
  let directory: string;
  const db = new pg.Pool({ connectionString: process.env.DATABASE_URL });
  const subjects: string[] = [];

  const http = () => request(app.getHttpServer());

  // Stands for PlopPlop: what it would be asked, and what it would answer.
  const created: { reference: string; amount: number; method: string }[] = [];
  const paid = new Map<string, PaymentState>();
  let refuses = false;
  const provider: PaymentGateway = {
    create: async (reference, amount, method) => {
      if (refuses) throw new BadGatewayException({ reason: 'payment_refused' });
      created.push({ reference, amount, method });
      return `https://pay.example.test/${reference}`;
    },
    verify: async (reference) => paid.get(reference) ?? { paid: false, amount: 0 },
  };
  const plan = `t_${run}`;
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
      MEDIA_MAX_BYTES: '1000',
    });
    const module = await Test.createTestingModule({ imports: [AppModule] })
      .overrideProvider(GOOGLE_VERIFIER)
      .useValue(new GoogleVerifier([CLIENT_ID], jwks))
      .overrideProvider(PAYMENT_GATEWAY)
      .useValue(provider)
      .compile();
    app = module.createNestApplication<NestExpressApplication>({ bodyParser: false });
    configureApp(app);
    await app.init();
  });

  afterAll(async () => {
    await db.query('DELETE FROM premium_plans WHERE code = $1', [plan]);
    await db.query('UPDATE platform_settings SET htg_per_usd = NULL');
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

  interface State {
    available: boolean;
    methods: string[];
    plans: { code: string; amountUsdCents: number; amountHtg: number }[];
    until: string | null;
    pending: boolean;
    contacts: string[];
  }
  const state = async (token: string) =>
    (await call(token).get('/v1/premium').expect(200)).body as State;
  const monthsFromNow = (date: string | null) =>
    (Date.parse(date ?? '') - Date.now()) / (30.4 * 86_400_000);
  const upload = (token: string, byteSize: number, purpose: 'status' | 'message') =>
    call(token).post('/v1/media').send({ byteSize, purpose });
  const order = (token: string, method: string) =>
    call(token).post('/v1/premium/orders').send({ plan, method });
  // The screen asks at most every ten seconds: the test does not wait.
  const forget = () => db.query('UPDATE premium_orders SET checked_at = NULL');

  it('gives Premium on the word of the payment provider only, once per order', async () => {
    await http().get('/v1/premium').expect(401);
    const marie = await account('marie');
    const jean = await account('jean');
    // Four dollars.
    await db.query(
      'INSERT INTO premium_plans (code, months, amount_usd_cents) VALUES ($1, 1, 400)',
      [plan],
    );
    // Without a rate, nothing can be bought.
    await db.query('UPDATE platform_settings SET htg_per_usd = NULL');
    expect(await state(marie.token)).toMatchObject({ available: false, plans: [] });
    await db.query('UPDATE platform_settings SET htg_per_usd = 125');
    const offer = await state(marie.token);
    expect(offer.available).toBe(true);
    expect(offer.methods).toEqual(['moncash', 'natcash', 'kashpaw']);
    expect(offer).toMatchObject({ unavailable: ['carte'] });
    expect(offer.plans).toContainEqual({
      code: plan,
      months: 1,
      amountUsdCents: 400,
      amountHtg: 500,
    });
    expect(offer).toMatchObject({ until: null, pending: false, contacts: [] });

    await order(marie.token, 'virement').expect(400);
    await call(marie.token)
      .post('/v1/premium/orders')
      .send({ plan: 'inconnu', method: 'moncash' })
      .expect(404);
    refuses = true;
    await order(marie.token, 'moncash').expect(502);
    refuses = false;
    expect((await state(marie.token)).pending).toBe(false);

    const { body: opened } = await order(marie.token, 'moncash').expect(201);
    const reference = created.at(-1)!.reference;
    expect(reference).toMatch(/^GUDVIB-[0-9a-f]{16}$/);
    expect((opened as { url: string }).url).toBe(`https://pay.example.test/${reference}`);
    // The price is the server's own.
    expect(created.at(-1)).toMatchObject({ amount: 500, method: 'moncash' });
    const check = `/v1/premium/orders/${(opened as { id: string }).id}/check`;
    await call(jean.token).post(check).expect(404);
    expect((await call(marie.token).post(check).expect(200)).body).toMatchObject({
      until: null,
      pending: true,
    });

    // Paid, but less than asked: nothing is given.
    paid.set(reference, { paid: true, amount: 20 });
    expect((await call(marie.token).post(check).expect(200)).body).toMatchObject({ until: null });

    paid.set(reference, { paid: true, amount: 500 });
    await forget();
    const first = await state(marie.token);
    expect(monthsFromNow(first.until)).toBeGreaterThan(0.9);
    expect(monthsFromNow(first.until)).toBeLessThan(1.1);
    expect(first.pending).toBe(false);
    // Asked again, the same order gives nothing more.
    const again = (await call(marie.token).post(check).expect(200)).body as State;
    expect(again.until).toBe(first.until);
    // Their connections see the badge.
    expect((await state(jean.token)).contacts).toContain(marie.username);

    // A card is charged in another currency: its amount is not compared.
    // Closed for now, but one opened before is still honoured.
    await order(jean.token, 'carte').expect(503);
    await order(marie.token, 'moncash').expect(201);
    await db.query(`UPDATE premium_orders SET method = 'carte' WHERE reference = $1`, [
      created.at(-1)!.reference,
    ]);
    paid.set(created.at(-1)!.reference, { paid: true, amount: 4 });
    await forget();
    expect(monthsFromNow((await state(marie.token)).until)).toBeGreaterThan(1.9);

    // Paid after the application stopped waiting: still credited later, and
    // what the provider said it received is kept.
    const before = (await state(marie.token)).until;
    await order(marie.token, 'natcash').expect(201);
    const late = created.at(-1)!.reference;
    await db.query(
      `UPDATE premium_orders SET created_at = now() - interval '5 days', checked_at = NULL
        WHERE reference = $1`,
      [late],
    );
    paid.set(late, { paid: true, amount: 500 });
    const after = await state(marie.token);
    expect(Date.parse(after.until!)).toBeGreaterThan(Date.parse(before!));
    const kept = await db.query<{ amount: string }>(
      'SELECT provider_amount AS amount FROM premium_orders WHERE reference = $1',
      [late],
    );
    expect(Number(kept.rows[0]!.amount)).toBe(500);

    // What Premium opens: larger files, and statuses kept a week.
    const big = 1_000_000;
    await upload(jean.token, big, 'status').expect(413);
    const { body: file } = await upload(marie.token, big, 'status').expect(201);
    const { rows } = await db.query<{ keep_seconds: number }>(
      'SELECT keep_seconds FROM attachment_uploads WHERE id = $1',
      [(file as { id: string }).id],
    );
    expect(rows[0]!.keep_seconds).toBe(604_800);
    await upload(marie.token, 300_000_000, 'message').expect(413);

    const { body: copy } = await call(marie.token).get('/v1/me/export').expect(200);
    expect((copy as { data: { premiumOrders: unknown[] } }).data.premiumOrders).toHaveLength(3);
  });
});
