import 'reflect-metadata';
import type { NestExpressApplication } from '@nestjs/platform-express';
import { Test } from '@nestjs/testing';
import { createLocalJWKSet, exportJWK, generateKeyPair, SignJWT, type CryptoKey } from 'jose';
import { randomBytes } from 'node:crypto';
import pg from 'pg';
import request from 'supertest';
import { afterAll, beforeAll, describe, expect, it, vi } from 'vitest';
import { AppModule } from '../src/app.module.js';
import { MEDIA_ROOMS } from '../src/modules/meetings/media-rooms.js';
import { GOOGLE_VERIFIER, GoogleVerifier } from '../src/modules/auth/google-verifier.js';
import { configureApp } from '../src/setup.js';
import { PUSH_GATEWAY, type PushMessage } from '../src/modules/push/push-gateway.js';
import { befriend } from './support/befriend.js';

// Test values only: no media server is contacted to sign a token.
process.env.COMMUNICATION_MODULES = 'lives';
process.env.LIVEKIT_URL = 'wss://media.example.test';
process.env.LIVEKIT_API_KEY = 'APItest';
process.env.LIVEKIT_API_SECRET = 'test-secret-that-is-long-enough-for-hmac';

const CLIENT_ID = 'test-client.apps.googleusercontent.com';
// Unique per run, so that the searches below only meet this run's accounts.
const run = `v${randomBytes(4).toString('hex')}`;

describe('Live broadcasts (real PostgreSQL)', () => {
  let app: NestExpressApplication;
  let privateKey: CryptoKey;
  const db = new pg.Pool({ connectionString: process.env.DATABASE_URL });
  const subjects: string[] = [];
  const asked: string[] = [];
  const sent: PushMessage[] = [];
  const gone = new Set<string>();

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
    patch: (url: string) => http().patch(url).auth(token, { type: 'bearer' }),
  });

  /** Every account of this file is connected to the others. */
  const known: string[] = [];

  async function account(name: string) {
    const session = await signIn(name);
    const username = `v${name}${run.replace(/\W/g, '').slice(-8)}`.toLowerCase();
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
      .overrideProvider(MEDIA_ROOMS)
      .useValue({
        close: async () => void asked.push('close'),
        remove: async (_room: string, identity: string) => void asked.push(identity),
        publish: async (_room: string, identity: string, on: boolean) =>
          void asked.push(`${on ? 'up' : 'down'}:${identity}`),
      })
      .overrideProvider(PUSH_GATEWAY)
      .useValue({
        send: async (message: PushMessage) => {
          if (gone.has(message.token)) return 'gone' as const;
          sent.push(message);
          return 'sent' as const;
        },
        check: async () => 'ok',
      })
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

  type Person = Awaited<ReturnType<typeof account>>;

  async function directChat(from: Person, to: Person) {
    const { body } = await call(from.accessToken)
      .post('/v1/chats/direct')
      .send({ username: to.username })
      .expect(200);
    return body.id as string;
  }

  const register = (who: Person, token: string, more: Record<string, unknown> = {}) =>
    call(who.accessToken)
      .put('/v1/me/device/push')
      .send({ token, language: 'fr', direct: true, groups: true, muted: [], ...more });

  const start = async (who: Person, video = true) =>
    (await call(who.accessToken).post('/v1/lives').send({ video }).expect(201)).body as {
      id: string;
      url: string;
      token: string;
    };

  const announce = (who: Person, id: string, people: { userId: string }[]) =>
    call(who.accessToken)
      .post(`/v1/lives/${id}/announce`)
      .send({ userIds: people.map((p) => p.userId) });

  const watch = (who: Person, id: string) => call(who.accessToken).post(`/v1/lives/${id}/watch`);

  const onAir = async (who: Person) =>
    (await call(who.accessToken).get('/v1/lives').expect(200)).body.lives as {
      id: string;
      hostId: string;
      video: boolean;
    }[];

  const grants = (token: string) =>
    (
      JSON.parse(Buffer.from(token.split('.')[1]!, 'base64url').toString()) as {
        video: Record<string, unknown>;
      }
    ).video;

  async function person(name: string) {
    const session = await account(name);
    const { rows } = await db.query<{ user_id: string }>(
      'SELECT user_id FROM user_profiles WHERE username_normalized = $1',
      [session.username],
    );
    await subscribe(rows[0]!.user_id);
    return { ...session, userId: rows[0]!.user_id };
  }

  const subscribe = (userId: string, until = '1 day') =>
    db.query('UPDATE users SET premium_until = now() + $2::interval WHERE id = $1', [
      userId,
      until,
    ]);

  const settle = () => new Promise((resolve) => setTimeout(resolve, 150));

  it('lets only subscribers go on air', async () => {
    const gil = await person('gil');
    await subscribe(gil.userId, '-1 day');
    const refused = await call(gil.accessToken).post('/v1/lives').send({ video: true }).expect(403);
    expect(JSON.stringify(refused.body)).toContain('premium_required');
    await subscribe(gil.userId);
    await start(gil);
  });

  it('lets in only the connections that were told, without the right to broadcast', async () => {
    const ana = await person('ana');
    const bob = await person('bob');
    const cid = await person('cid');
    const chatId = await directChat(ana, bob);
    await register(bob, `${run}-bob`, { language: 'en' }).expect(204);
    await register(cid, `${run}-cid`).expect(204);

    const live = await start(ana);
    expect(live.url).toBe('wss://media.example.test');
    expect(grants(live.token)).toMatchObject({ room: live.id, canPublish: true });
    // Nobody was told yet: nobody gets in.
    await watch(bob, live.id).expect(404);
    expect(await onAir(bob)).toEqual([]);

    await announce(ana, live.id, [bob]).expect(204);
    await vi.waitFor(() => expect(sent).toHaveLength(1));
    expect(sent[0]).toMatchObject({
      token: `${run}-bob`,
      body: 'A live has started',
      data: { kind: 'live', chat: chatId },
      seconds: 600,
    });
    // Said again, it tells nobody twice.
    await announce(ana, live.id, [bob]).expect(204);
    await settle();
    expect(sent).toHaveLength(1);

    expect(await onAir(bob)).toMatchObject([{ id: live.id, hostId: ana.userId, video: true }]);
    const viewer = await watch(bob, live.id).expect(200);
    expect(grants((viewer.body as { token: string }).token)).toMatchObject({
      room: live.id,
      canPublish: false,
      canSubscribe: true,
      canPublishData: true,
    });
    await watch(cid, live.id).expect(404);
    expect(await onAir(cid)).toEqual([]);

    // Only the host brings someone up, or takes them down again.
    const stage = (who: Person, on: boolean, identity = bob.deviceId) =>
      call(who.accessToken).post(`/v1/lives/${live.id}/stage`).send({ identity, on });
    await stage(bob, true).expect(404);
    await stage(ana, true, ana.deviceId).expect(404);
    await stage(ana, true).expect(204);
    await stage(ana, false).expect(204);
    expect(asked.splice(0)).toEqual([`up:${bob.deviceId}`, `down:${bob.deviceId}`]);

    // Only the author keeps it on air, or takes it off.
    await call(bob.accessToken).post(`/v1/lives/${live.id}/ping`).expect(404);
    await call(bob.accessToken).post(`/v1/lives/${live.id}/end`).expect(404);
    await announce(bob, live.id, [cid]).expect(404);
    await call(ana.accessToken).post(`/v1/lives/${live.id}/ping`).expect(204);
    await call(ana.accessToken).post(`/v1/lives/${live.id}/end`).expect(204);
    expect(asked).toEqual(['close']);
    await watch(bob, live.id).expect(404);
    expect(await onAir(bob)).toEqual([]);
  });

  it('ignores strangers and blocked people, and forgets a silent broadcast', async () => {
    sent.length = 0;
    const dan = await person('dan');
    const eve = await person('eve');
    const fay = await person('fay');
    await directChat(dan, eve);
    await register(eve, `${run}-eve`).expect(204);
    await register(fay, `${run}-fay`).expect(204);
    await call(dan.accessToken).put(`/v1/me/blocks/${fay.username}`).expect(204);

    const first = await start(dan, false);
    await announce(dan, first.id, [fay]).expect(204);
    await settle();
    expect(sent).toEqual([]);
    await watch(fay, first.id).expect(404);

    // A new one replaces the previous.
    const second = await start(dan, false);
    await watch(eve, first.id).expect(404);
    await announce(dan, second.id, [eve]).expect(204);
    expect(await onAir(eve)).toMatchObject([{ id: second.id, video: false }]);

    await db.query("UPDATE lives SET seen_at = now() - interval '2 minutes' WHERE id = $1", [
      second.id,
    ]);
    expect(await onAir(eve)).toEqual([]);
    await watch(eve, second.id).expect(404);
    await call(dan.accessToken).post(`/v1/lives/${second.id}/ping`).expect(404);
  });
});
