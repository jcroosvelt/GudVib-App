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
import { adminDigest } from '../src/modules/admin/platform.js';
import {
  PAYMENT_GATEWAY,
  type PaymentGateway,
  type PaymentState,
} from '../src/modules/premium/payment-gateway.js';
import { GOOGLE_VERIFIER, GoogleVerifier } from '../src/modules/auth/google-verifier.js';
import { configureApp } from '../src/setup.js';
import { befriend } from './support/befriend.js';

const CLIENT_ID = 'test-client.apps.googleusercontent.com';
const run = `a${randomBytes(4).toString('hex')}`;

describe('Administration (real PostgreSQL)', () => {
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
  const call = (token: string) => ({
    get: (url: string) => http().get(url).auth(token, { type: 'bearer' }),
    post: (url: string) => http().post(url).auth(token, { type: 'bearer' }),
    put: (url: string) => http().put(url).auth(token, { type: 'bearer' }),
    delete: (url: string) => http().delete(url).auth(token, { type: 'bearer' }),
  });

  /** Every account of this file is connected to the others. */
  const known: string[] = [];

  async function signIn(name: string) {
    const subject = `${run}-${name}`;
    const idToken = await new SignJWT({
      name,
      email: `${subject}@example.test`,
      email_verified: true,
    })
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
    return (body as { accessToken: string }).accessToken;
  }

  async function account(name: string) {
    subjects.push(`${run}-${name}`);
    const token = await signIn(name);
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

  it('is closed to everyone but the administrator, who runs the platform', async () => {
    const boss = await account('boss');
    const bad = await account('bad');
    const reporter = await account('rep');

    // Not an administrator yet: the routes do not exist.
    await call(boss.token).get('/v1/admin/me').expect(404);
    await call(boss.token).get('/v1/admin/overview').expect(404);
    await http().get('/v1/admin/overview').expect(401);
    // Named in the database by the digest of its address: at the next sign-in,
    // whatever its case, the account becomes an administrator.
    await db.query('INSERT INTO platform_admins (digest) VALUES ($1)', [
      adminDigest(`${run}-BOSS@example.test`),
    ]);
    await call(boss.token).get('/v1/admin/me').expect(404);
    boss.token = await signIn('boss');
    await call(boss.token).get('/v1/admin/me').expect(204);
    await call(bad.token).get('/v1/admin/me').expect(404);

    const overview = (await call(boss.token).get('/v1/admin/overview').expect(200)).body as {
      accounts: number;
      days: unknown[];
    };
    expect(overview.accounts).toBeGreaterThanOrEqual(3);
    expect(overview.days).toHaveLength(14);

    const find = async (username: string) =>
      (
        (await call(boss.token).get(`/v1/admin/users?q=${username}`).expect(200)).body as {
          items: {
            id: string;
            username: string;
            premiumUntil: string | null;
          }[];
        }
      ).items[0]!;
    const target = await find(bad.username);
    const own = await find(boss.username);
    const act = (id: string, body: object) =>
      call(boss.token).post(`/v1/admin/users/${id}/action`).send(body);

    await act(target.id, { action: 'grant_premium', months: 2 }).expect(204);
    expect((await find(bad.username)).premiumUntil).not.toBeNull();
    // "@admin" told them, and nobody else is served that message.
    const inbox = async (token: string) =>
      (
        (await call(token).get('/v1/channels').expect(200)).body as {
          channels: {
            id: string;
            official: string | null;
            lastText: string | null;
            unread: number;
            role: string;
          }[];
        }
      ).channels.find((c) => c.official === 'admin');
    const got = (await inbox(bad.token))!;
    expect(got.lastText).toContain(`Salut @${bad.username}`);
    expect(got.lastText).toContain('2 mois');
    expect([got.unread, got.role]).toEqual([1, 'subscriber']);
    expect(await inbox(reporter.token)).toBeUndefined();
    expect(await inbox(boss.token)).toBeUndefined();
    await act(target.id, { action: 'message', text: 'Bonjour à toi seul' }).expect(204);
    await act(target.id, { action: 'message', text: '  ' }).expect(400);
    const posts = async (token: string) =>
      (
        (await call(token).get(`/v1/channels/${got.id}/posts`).expect(200)).body as {
          posts: { text: string }[];
        }
      ).posts.map((p) => p.text);
    expect(await posts(bad.token)).toHaveLength(2);
    expect(await posts(reporter.token)).toEqual([]);
    expect(await posts(boss.token)).toEqual([]);
    await call(boss.token)
      .post(`/v1/channels/${got.id}/posts`)
      .send({ text: 'À tous' })
      .expect(403);
    await act(target.id, { action: 'remove_premium' }).expect(204);
    expect((await find(bad.username)).premiumUntil).toBeNull();
    await act(own.id, { action: 'suspend' }).expect(400);
    await act(own.id, { action: 'sign_out' }).expect(400);
    await act(target.id, { action: 'delete' }).expect(400);

    // A report, then the account it names is suspended at once.
    await call(reporter.token)
      .post(`/v1/users/${bad.username}/report`)
      .send({ reason: 'spam', details: 'Messages répétés' })
      .expect(201);
    const reports = (
      (await call(boss.token).get('/v1/admin/reports').expect(200)).body as {
        items: {
          id: string;
          target: string;
        }[];
      }
    ).items;
    const report = reports.find((r) => r.target === `@${bad.username}`)!;
    await call(boss.token)
      .post(`/v1/admin/reports/account/${report.id}`)
      .send({ decision: 'act' })
      .expect(204);
    await call(bad.token).get('/v1/premium').expect(401);
    await act(target.id, { action: 'restore' }).expect(204);
    await call(bad.token).get('/v1/premium').expect(200);
    await act(target.id, { action: 'sign_out' }).expect(204);
    await call(bad.token).get('/v1/premium').expect(401);

    // A public channel: verified, then taken down.
    const channel = (
      await call(reporter.token)
        .post('/v1/channels')
        .send({ name: `Canal ${run}`, handle: `${run}chan`, kind: 'channel' })
        .expect(200)
    ).body as { id: string };
    await call(boss.token)
      .post(`/v1/admin/channels/${channel.id}`)
      .send({ verified: true })
      .expect(204);
    const listed = (
      (await call(boss.token).get(`/v1/admin/channels?q=${run}`).expect(200)).body as {
        items: {
          verified: boolean;
          members: number;
        }[];
      }
    ).items;
    expect(listed[0]).toMatchObject({ verified: true, members: 1 });
    await call(boss.token)
      .post(`/v1/admin/channels/${channel.id}`)
      .send({ suspended: true })
      .expect(204);
    await call(boss.token).get(`/v1/channels/${channel.id}`).expect(404);

    // The rate, then a price in dollars, both set from the application.
    await call(boss.token).put('/v1/admin/rate').send({ htgPerUsd: 0 }).expect(400);
    await call(boss.token).put('/v1/admin/rate').send({ htgPerUsd: 125 }).expect(204);
    await call(boss.token)
      .put('/v1/admin/plans')
      .send({ months: 24, amountUsdCents: 10, active: true })
      .expect(400);
    await call(boss.token)
      .put('/v1/admin/plans')
      .send({ months: 24, amountUsdCents: 7200, active: true })
      .expect(204);
    await call(boss.token)
      .put('/v1/admin/plans')
      .send({ months: 24, amountUsdCents: 7600, active: false })
      .expect(204);
    const money = (await call(boss.token).get('/v1/admin/premium').expect(200)).body as {
      htgPerUsd: number;
      plans: { code: string; amountUsdCents: number; amountHtg: number; active: boolean }[];
    };
    expect(money.htgPerUsd).toBe(125);
    expect(money.plans.filter((p) => p.code === 'm24')).toEqual([
      { code: 'm24', months: 24, amountUsdCents: 7600, amountHtg: 9500, active: false },
    ]);

    // A gift code: once per account, and no more than its uses.
    const gift = (
      await call(boss.token).post('/v1/admin/gifts').send({ months: 1, uses: 1 }).expect(201)
    ).body as { code: string };
    const redeem = (token: string, code: string) =>
      call(token).post('/v1/premium/redeem').send({ code });
    await redeem(reporter.token, 'ZZZZZZZZZZ').expect(404);
    const after = (await redeem(reporter.token, gift.code).expect(200)).body as {
      until: string | null;
    };
    expect(after.until).not.toBeNull();
    await redeem(boss.token, gift.code).expect(404);
    await call(boss.token).delete(`/v1/admin/gifts/${gift.code}`).expect(204);

    // An announcement everyone reads.
    await call(boss.token)
      .post('/v1/admin/announcements')
      .send({ title: `Annonce ${run}`, body: 'Bonjour à tous.', days: 2 })
      .expect(204);
    const read = (
      (await call(reporter.token).get('/v1/announcements').expect(200)).body as {
        items: {
          id: string;
          title: string;
        }[];
      }
    ).items;
    const mine = read.find((a) => a.title === `Annonce ${run}`)!;
    await call(boss.token).delete(`/v1/admin/announcements/${mine.id}`).expect(204);

    // What is switched off is refused.
    const open = {
      registrationsOpen: true,
      livesEnabled: true,
      meetingsEnabled: true,
      paymentsOpen: true,
    };
    await call(boss.token)
      .put('/v1/admin/settings')
      .send({ ...open, paymentsOpen: false })
      .expect(200);
    const state = (await call(reporter.token).get('/v1/premium').expect(200)).body as {
      available: boolean;
    };
    expect(state.available).toBe(false);
    await call(boss.token).put('/v1/admin/settings').send(open).expect(200);

    // With registrations closed, only those already there come in.
    await call(boss.token)
      .put('/v1/admin/settings')
      .send({ ...open, registrationsOpen: false })
      .expect(200);
    await expect(signIn('late')).rejects.toThrow(/403/);
    await signIn('rep');
    await call(boss.token).put('/v1/admin/settings').send(open).expect(200);

    const services = (await call(boss.token).get('/v1/admin/services').expect(200)).body as {
      database: string;
    };
    expect(services.database).toBe('ok');
    const journal = (
      (await call(boss.token).get('/v1/admin/journal').expect(200)).body as {
        items: {
          admin: string;
          action: string;
        }[];
      }
    ).items;
    expect(journal.map((e) => e.action)).toEqual(
      expect.arrayContaining(['user.suspend', 'gift.create', 'settings.change']),
    );
    expect(journal[0]!.admin).toBe(`@${boss.username}`);

    // Taken away in the database, the role stops at once.
    await db.query(
      `UPDATE users SET is_admin = false WHERE id IN
         (SELECT user_id FROM user_profiles WHERE username_normalized = $1)`,
      [boss.username],
    );
    await call(boss.token).get('/v1/admin/me').expect(404);
    await db.query("DELETE FROM premium_plans WHERE code = 'm24'");
    await db.query('UPDATE platform_settings SET htg_per_usd = NULL');
    await db.query('DELETE FROM gift_codes WHERE code = $1', [gift.code]);
    await db.query('DELETE FROM platform_admins WHERE digest = $1', [
      adminDigest(`${run}-boss@example.test`),
    ]);
  }, 60_000);
});
