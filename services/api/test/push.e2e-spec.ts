import 'reflect-metadata';
import type { NestExpressApplication } from '@nestjs/platform-express';
import { Test } from '@nestjs/testing';
import { createLocalJWKSet, exportJWK, generateKeyPair, SignJWT, type CryptoKey } from 'jose';
import { randomBytes, randomUUID } from 'node:crypto';
import pg from 'pg';
import request from 'supertest';
import { afterAll, beforeAll, describe, expect, it, vi } from 'vitest';
import { AppModule } from '../src/app.module.js';
import { MEDIA_ROOMS } from '../src/modules/meetings/media-rooms.js';
import { GOOGLE_VERIFIER, GoogleVerifier } from '../src/modules/auth/google-verifier.js';
import { configureApp } from '../src/setup.js';
import { PUSH_GATEWAY, type PushMessage } from '../src/modules/push/push-gateway.js';
import { PushService } from '../src/modules/push/push.service.js';
import { MaintenanceService } from '../src/modules/maintenance/maintenance.service.js';
import { befriend } from './support/befriend.js';

// Test values only: no media server is contacted to sign a token.
process.env.COMMUNICATION_MODULES = 'calls';
process.env.LIVEKIT_URL = 'wss://media.example.test';
process.env.LIVEKIT_API_KEY = 'APItest';
process.env.LIVEKIT_API_SECRET = 'test-secret-that-is-long-enough-for-hmac';

const CLIENT_ID = 'test-client.apps.googleusercontent.com';
// Unique per run, so that the searches below only meet this run's accounts.
const run = `p${randomBytes(4).toString('hex')}`;

describe('Notifications (real PostgreSQL)', () => {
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
    delete: (url: string) => http().delete(url).auth(token, { type: 'bearer' }),
  });

  /** Every account of this file is connected to the others. */
  const known: string[] = [];

  async function account(name: string) {
    const session = await signIn(name);
    const username = `p${name}${run.replace(/\W/g, '').slice(-8)}`.toLowerCase();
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

  const ring = async (from: Person, chatId: string, media = 'audio') =>
    (await call(from.accessToken).post('/v1/calls').send({ chatId, media }).expect(201)).body as {
      id: string;
      url: string;
      token: string;
    };

  const register = (who: Person, token: string, more: Record<string, unknown> = {}) =>
    call(who.accessToken)
      .put('/v1/me/device/push')
      .send({ token, language: 'fr', direct: true, groups: true, muted: [], ...more });

  async function publish(who: Person, seed: number) {
    await call(who.accessToken)
      .put('/v1/me/device/keys')
      .send({
        identityKey: Buffer.alloc(32, seed).toString('base64'),
        keyPackages: [Buffer.from(`package ${seed}`).toString('base64')],
      })
      .expect(200);
  }

  const write = (from: Person, chatId: string, notify?: boolean) =>
    call(from.accessToken)
      .post(`/v1/chats/${chatId}/messages`)
      .send({
        clientMessageId: randomUUID(),
        epoch: 1,
        ciphertext: Buffer.from('sealed').toString('base64'),
        notify,
      })
      .expect(204);

  /** Sending happens behind the answer. */
  const received = async (token: string) => {
    await vi.waitFor(() => expect(sent.some((m) => m.token === token)).toBe(true));
    return sent.filter((m) => m.token === token);
  };
  const settle = () => new Promise((resolve) => setTimeout(resolve, 150));

  it('tells a phone that someone asks to connect, without saying who', async () => {
    const pia = await account('zoe');
    const rui = await account('yan');
    // The accounts of this file start connected: take that back first.
    await http()
      .delete(`/v1/me/contacts/${rui.username}`)
      .auth(pia.accessToken, { type: 'bearer' })
      .expect(204);
    await register(rui, `${run}-rui`, { language: 'pt' }).expect(204);
    await call(pia.accessToken).put(`/v1/me/contacts/${rui.username}`).expect(204);
    const [message] = await received(`${run}-rui`);
    expect(message).toMatchObject({
      body: 'Novo pedido de ligação',
      channel: 'messages',
      data: { kind: 'request' },
    });
    expect(JSON.stringify(message)).not.toContain(pia.username);
    // Asking again, or accepting, rings nobody.
    sent.length = 0;
    await call(pia.accessToken).put(`/v1/me/contacts/${rui.username}`).expect(204);
    await call(rui.accessToken).put(`/v1/me/contacts/${pia.username}`).expect(204);
    await settle();
    expect(sent).toEqual([]);
  });

  it('tells every phone of a new version, the publisher included', async () => {
    const boss = await account('pub');
    await register(boss, `${run}-pub`).expect(204);
    const { rows } = await db.query<{ id: string; user: string }>(
      `SELECT c.id, i.user_id AS user FROM channels c, auth_identities i
        WHERE c.official = 'team' AND i.provider_subject = $1`,
      [subjects.at(-1)],
    );
    sent.length = 0;
    app.get(PushService).announce(rows[0]!.id, rows[0]!.user, true);
    const [message] = await received(`${run}-pub`);
    expect(message).toMatchObject({
      body: 'Nouvelle version de GudVib disponible',
      data: { kind: 'official', chat: rows[0]!.id },
    });

    // Any other word of the team does not ring its own author.
    sent.length = 0;
    app.get(PushService).announce(rows[0]!.id, rows[0]!.user);
    await settle();
    expect(sent.some((m) => m.token === `${run}-pub`)).toBe(false);
  });

  it('reminds once a day of an update left aside, then of an unread word', async () => {
    const old = await account('rem');
    await register(old, `${run}-rem`, { rich: true }).expect(204);
    const push = app.get(PushService);
    const mine = () => sent.filter((m) => m.token === `${run}-rem`);
    const { rows: team } = await db.query<{ id: string }>(
      "SELECT id FROM channels WHERE official = 'team'",
    );
    const { rows: post } = await db.query<{ id: string }>(
      `INSERT INTO channel_posts (channel_id, public_text, publish_at)
       VALUES ($1, 'Du neuf', now() + interval '1 second') RETURNING id`,
      [team[0]!.id],
    );
    await db.query(
      `INSERT INTO app_releases (version, build, byte_size, sha256, url, status)
       VALUES ('9.9.9', 900000, 1, $1, 'x', 'published')`,
      ['a'.repeat(64)],
    );
    try {
      // Noon in Haiti, two days on; then night, when nothing rings.
      const noon = new Date();
      noon.setUTCDate(noon.getUTCDate() + 2);
      noon.setUTCHours(17, 0, 0, 0);
      const night = new Date(noon);
      night.setUTCHours(7);
      sent.length = 0;
      await push.remind(night);
      expect(mine()).toEqual([]);
      await push.remind(noon);
      expect(mine()).toMatchObject([
        { body: 'Rappel : une nouvelle version de GudVib vous attend', silent: false },
      ]);
      sent.length = 0;
      await push.remind(noon);
      expect(mine()).toEqual([]);

      // Updated: only the word left unread remains, until it is read.
      await register(old, `${run}-rem`, { build: 900000 }).expect(204);
      const tomorrow = new Date(noon.getTime() + 86_400_000);
      await push.remind(tomorrow);
      expect(mine()).toMatchObject([
        { body: 'Rappel : un message officiel non lu vous attend', data: { kind: 'official' } },
      ]);
      await call(old.accessToken).get(`/v1/channels/${team[0]!.id}/posts`).expect(200);
      await db.query(
        `UPDATE channel_members SET read_at = $2 WHERE user_id IN
           (SELECT d.user_id FROM push_tokens t JOIN user_devices d ON d.id = t.device_id
             WHERE t.token = $1)`,
        [`${run}-rem`, tomorrow],
      );
      sent.length = 0;
      await push.remind(new Date(tomorrow.getTime() + 86_400_000));
      expect(mine()).toEqual([]);
    } finally {
      await db.query('DELETE FROM app_releases WHERE build = 900000');
      await db.query('DELETE FROM channel_posts WHERE id = $1', [post[0]!.id]);
    }
  });

  it('rings with the sounds the phone chose', async () => {
    const lea = await account('lea');
    const max = await account('max');
    await publish(lea, 11);
    await publish(max, 12);
    const chatId = await directChat(lea, max);
    await db.query('INSERT INTO group_key_epochs (chat_id, epoch) VALUES ($1, 1)', [chatId]);
    await register(max, `${run}-max`).expect(204);
    const sounds = (body: object) =>
      call(max.accessToken).put('/v1/me/device/push/sounds').send(body);
    await sounds({ direct: -1, groups: 1, ringtone: 1 }).expect(400);
    // A file of the phone, numbered after it.
    await sounds({ direct: 1_000_048, groups: 1, ringtone: 1 }).expect(204);
    await sounds({ direct: 3, groups: 0, ringtone: 5 }).expect(204);
    await write(lea, chatId, true);
    const [message] = await received(`${run}-max`);
    // With the number of messages that wait, for the icon.
    expect(message).toMatchObject({ channel: 'messages_3', count: 1 });
    // Registering again keeps them.
    sent.length = 0;
    await register(max, `${run}-max`).expect(204);
    await ring(lea, chatId);
    const [ringing] = await received(`${run}-max`);
    expect(ringing).toMatchObject({ channel: 'calls_5' });
    // Nothing of this one is left for the next.
    await settle();
    sent.length = 0;
  });

  it('keeps notifying a phone that only renews its session in the background', async () => {
    const ada = await account('ada');
    await register(ada, `${run}-ada`).expect(204);
    const left = async () => {
      const { rows } = await db.query<{ days: number }>(
        `SELECT extract(day FROM expires_at - now())::int AS days
           FROM push_tokens WHERE token = $1`,
        [`${run}-ada`],
      );
      return rows[0]!.days;
    };
    await db.query(
      "UPDATE push_tokens SET expires_at = now() + interval '1 day' WHERE token = $1",
      [`${run}-ada`],
    );
    await http().post('/v1/auth/refresh').send({ refreshToken: ada.refreshToken }).expect(200);
    expect(await left()).toBeGreaterThan(80);
  });

  it('tells the author of a status that it was shared again, and nobody else', async () => {
    const ines = await account('ilan');
    const paul = await account('paul');
    await publish(ines, 13);
    await publish(paul, 14);
    const chatId = await directChat(ines, paul);
    await db.query('INSERT INTO group_key_epochs (chat_id, epoch) VALUES ($1, 1)', [chatId]);
    await register(ines, `${run}-ines`).expect(204);
    await register(paul, `${run}-paul`).expect(204);
    const { rows } = await db.query<{ user_id: string }>(
      'SELECT user_id FROM user_profiles WHERE username_normalized = $1',
      [ines.username],
    );
    await call(paul.accessToken)
      .post(`/v1/chats/${chatId}/messages`)
      .send({
        clientMessageId: randomUUID(),
        epoch: 1,
        ciphertext: Buffer.from('sealed').toString('base64'),
        shared: rows[0]!.user_id,
      })
      .expect(204);
    const [message] = await received(`${run}-ines`);
    expect(message).toMatchObject({
      body: 'Votre statut a été repartagé',
      data: { kind: 'shared', chat: chatId },
    });
    expect(JSON.stringify(message)).not.toContain(paul.username);
    await settle();
    expect(sent).toHaveLength(1);
    sent.length = 0;
  });

  it('tells the other phone of a message, in neutral words, and only of a real one', async () => {
    const nora = await account('nora');
    const omar = await account('omar');
    await publish(nora, 1);
    await publish(omar, 2);
    const chatId = await directChat(nora, omar);
    await db.query('INSERT INTO group_key_epochs (chat_id, epoch) VALUES ($1, 1)', [chatId]);
    await register(nora, `${run}-nora`).expect(204);
    await register(omar, `${run}-omar`, { language: 'es' }).expect(204);

    // A receipt or a reaction: nothing to announce.
    await write(nora, chatId);
    await settle();
    expect(sent).toEqual([]);

    await write(nora, chatId, true);
    const [message] = await received(`${run}-omar`);
    expect(message).toMatchObject({
      body: 'Mensaje nuevo',
      channel: 'messages',
      data: { kind: 'message', chat: chatId },
    });
    expect(JSON.stringify(message)).not.toContain('nora"');
    await settle();
    expect(sent).toHaveLength(1);

    // Muted, switched off, or removed: silence.
    for (const change of [{ muted: [chatId] }, { direct: false }]) {
      sent.length = 0;
      await register(omar, `${run}-omar`, change).expect(204);
      await write(nora, chatId, true);
      await settle();
      expect(sent).toEqual([]);
    }
    await register(omar, `${run}-omar`).expect(204);
    await call(omar.accessToken).post('/v1/me/device/push').expect(404);
    await http()
      .delete('/v1/me/device/push')
      .auth(omar.accessToken, { type: 'bearer' })
      .expect(204);
    await write(nora, chatId, true);
    await settle();
    expect(sent).toEqual([]);

    // A token Firebase no longer knows is forgotten.
    await register(omar, `${run}-old`).expect(204);
    gone.add(`${run}-old`);
    await write(nora, chatId, true);
    await vi.waitFor(async () => {
      const left = await db.query('SELECT 1 FROM push_tokens WHERE token = $1', [`${run}-old`]);
      expect(left.rowCount).toBe(0);
    });
  });

  it('rings a closed phone, then says the call was missed', async () => {
    sent.length = 0;
    const pia = await account('pia');
    const rui = await account('rui');
    const chatId = await directChat(pia, rui);
    await register(rui, `${run}-rui`).expect(204);
    const { id } = await ring(pia, chatId);
    const [ringing] = await received(`${run}-rui`);
    expect(ringing).toMatchObject({ body: 'Appel entrant', channel: 'calls', seconds: 60 });
    await call(pia.accessToken).post(`/v1/calls/${id}/end`).expect(204);
    await vi.waitFor(() => expect(sent).toHaveLength(2));
    expect(sent[1]).toMatchObject({ body: 'Appel manqué', channel: 'messages', tag: ringing!.tag });
  });

  it('tells of statuses and reactions only those who asked, and only the one meant', async () => {
    sent.length = 0;
    const eva = await account('eva');
    const luc = await account('luc');
    await publish(eva, 21);
    await publish(luc, 22);
    const chatId = await directChat(eva, luc);
    await db.query('INSERT INTO group_key_epochs (chat_id, epoch) VALUES ($1, 1)', [chatId]);
    const send = (more: object) =>
      call(eva.accessToken)
        .post(`/v1/chats/${chatId}/messages`)
        .send({
          clientMessageId: randomUUID(),
          epoch: 1,
          ciphertext: Buffer.from('sealed').toString('base64'),
          ...more,
        })
        .expect(204);
    const { rows } = await db.query<{ user_id: string }>(
      'SELECT user_id FROM user_profiles WHERE username_normalized = $1',
      [luc.username],
    );
    // An application which did not ask hears of neither.
    await register(luc, `${run}-luc`).expect(204);
    await send({ story: true });
    await send({ reactedTo: rows[0]!.user_id });
    await send({ pinned: true });
    await settle();
    expect(sent).toEqual([]);

    // A silenced author: nothing.
    const author = await db.query<{ user_id: string }>(
      'SELECT user_id FROM user_profiles WHERE username_normalized = $1',
      [eva.username],
    );
    await register(luc, `${run}-luc`, {
      statuses: true,
      mutedStatuses: [author.rows[0]!.user_id],
    }).expect(204);
    await send({ story: true });
    await settle();
    expect(sent).toEqual([]);

    await register(luc, `${run}-luc`, { pinned: true }).expect(204);
    await send({ pinned: true });
    const [pin] = await received(`${run}-luc`);
    expect(pin).toMatchObject({ body: 'Message épinglé', data: { kind: 'pinned' } });
    await settle();
    sent.length = 0;

    await register(luc, `${run}-luc`, { statuses: true, reactions: true }).expect(204);
    await send({ story: true });
    const [status] = await received(`${run}-luc`);
    expect(status).toMatchObject({ body: 'Nouveau statut', data: { kind: 'status' } });
    await settle();
    sent.length = 0;
    await send({ reactedTo: rows[0]!.user_id });
    const [reaction] = await received(`${run}-luc`);
    expect(reaction).toMatchObject({ body: 'Nouvelle réaction', data: { kind: 'reaction' } });
    await settle();
    expect(sent).toHaveLength(1);
    sent.length = 0;
  });

  it('tells the followers of a publication, unless they silenced the place', async () => {
    sent.length = 0;
    const ana = await account('ana');
    const bob = await account('bob');
    const handle = `n${run}`;
    const { body: channel } = await call(ana.accessToken)
      .post('/v1/channels')
      .send({ name: 'Nouvelles', description: '', handle })
      .expect(200);
    await call(bob.accessToken).post(`/v1/channels/${channel.id}/subscription`).expect(200);
    await register(bob, `${run}-bob`, { channels: true }).expect(204);
    const post = () =>
      call(ana.accessToken)
        .post(`/v1/channels/${channel.id}/posts`)
        .send({ text: 'Bonjour' })
        .expect(200);
    await post();
    const [message] = await received(`${run}-bob`);
    expect(message).toMatchObject({
      body: 'Nouvelle publication',
      data: { kind: 'channel', chat: channel.id },
    });
    expect(JSON.stringify(message)).not.toContain('Bonjour');
    sent.length = 0;
    await call(bob.accessToken)
      .put(`/v1/channels/${channel.id}/mute`)
      .send({ muted: true })
      .expect(204);
    await post();
    await settle();
    expect(sent).toEqual([]);
  });

  it('leaves the words to a phone that writes its own, and tells the newer things', async () => {
    const ines = await account('nils');
    const jo = await account('maya');
    const { rows } = await db.query<{ user_id: string }>(
      'SELECT user_id FROM user_profiles WHERE username_normalized = $1',
      [jo.username],
    );
    const joId = rows[0]!.user_id;
    await publish(ines, 31);
    await publish(jo, 32);
    const chatId = await directChat(ines, jo);
    await db.query('INSERT INTO group_key_epochs (chat_id, epoch) VALUES ($1, 1)', [chatId]);
    await register(jo, `${run}-jo`, { rich: true, muted: [chatId], channels: true }).expect(204);

    // Named in a silenced conversation: told all the same, as data alone.
    sent.length = 0;
    await call(ines.accessToken)
      .post(`/v1/chats/${chatId}/messages`)
      .send({
        clientMessageId: randomUUID(),
        epoch: 1,
        ciphertext: Buffer.from('sealed').toString('base64'),
        notify: true,
        mentions: [joId],
      })
      .expect(204);
    const [mention] = await received(`${run}-jo`);
    expect(mention).toMatchObject({ silent: true, data: { kind: 'mention', chat: chatId } });
    await settle();
    expect(sent).toHaveLength(1);

    // An answer to a comment, and a name written in a public group.
    const { body: place } = await call(ines.accessToken)
      .post('/v1/channels')
      .send({ name: 'Voisins', description: '', handle: `v${run}` })
      .expect(200);
    await call(jo.accessToken).post(`/v1/channels/${place.id}/subscription`).expect(200);
    const { body: post } = await call(ines.accessToken)
      .post(`/v1/channels/${place.id}/posts`)
      .send({ text: 'Bonjour' })
      .expect(200);
    const comments = `/v1/channels/${place.id}/posts/${post.id}/comments`;
    const { body: first } = await call(jo.accessToken)
      .post(comments)
      .send({ text: 'Salut' })
      .expect(200);
    await settle();
    sent.length = 0;
    await call(ines.accessToken)
      .post(comments)
      .send({ text: 'Merci', replyTo: first.comments[0].id })
      .expect(200);
    const [reply] = await received(`${run}-jo`);
    expect(reply).toMatchObject({ data: { kind: 'reply', chat: place.id } });
    await settle();
    sent.length = 0;
    await call(ines.accessToken)
      .post(`/v1/channels/${place.id}/posts`)
      .send({ text: `Voici @${jo.username}.` })
      .expect(200);
    const [named] = await received(`${run}-jo`);
    expect(named).toMatchObject({ data: { kind: 'mention', chat: place.id } });
    await settle();
    expect(sent).toHaveLength(1);

    // The one who asked hears that the other accepted.
    await register(ines, `${run}-ines`, { rich: true }).expect(204);
    await call(ines.accessToken).delete(`/v1/me/contacts/${jo.username}`).expect(204);
    await call(ines.accessToken).put(`/v1/me/contacts/${jo.username}`).expect(204);
    await settle();
    sent.length = 0;
    await call(jo.accessToken).put(`/v1/me/contacts/${ines.username}`).expect(204);
    const [yes] = await received(`${run}-ines`);
    expect(yes).toMatchObject({ data: { kind: 'accepted' } });
    const { body: who } = await call(ines.accessToken).get('/v1/me/accepted').expect(200);
    expect((who as { items: { username: string }[] }).items[0]!.username).toBe(jo.username);

    // Premium about to end: "@admin" says so, once.
    await db.query(`UPDATE users SET premium_until = now() + interval '2 days' WHERE id = $1`, [
      joId,
    ]);
    await settle();
    sent.length = 0;
    const maintenance = app.get(MaintenanceService);
    await maintenance.premiumEnding();
    await maintenance.premiumEnding();
    const [ending] = await received(`${run}-jo`);
    expect(ending).toMatchObject({ data: { kind: 'official' } });
    const written = await db.query('SELECT 1 FROM channel_posts WHERE recipient_id = $1', [joId]);
    expect(written.rowCount).toBe(1);
  });

  it('forgets the other accounts of a phone when only one is wanted', async () => {
    const one = await account('uno');
    const two = await account('due');
    await register(one, `${run}-phone`).expect(204);
    await register(two, `${run}-phone`).expect(204);
    const left = async () =>
      (await db.query('SELECT 1 FROM push_tokens WHERE token = $1', [`${run}-phone`])).rowCount;
    // Knowing an address is not enough: the account must have it too.
    const other = await account('tre');
    await call(other.accessToken)
      .put('/v1/me/device/push/only')
      .send({ token: `${run}-phone` })
      .expect(204);
    expect(await left()).toBe(2);
    await call(one.accessToken)
      .put('/v1/me/device/push/only')
      .send({ token: `${run}-phone` })
      .expect(204);
    expect(await left()).toBe(1);
  });

  it('tells whoever keeps a number that its owner has joined, once', async () => {
    const tom = await account('tom');
    const sam = await account('sam');
    const number = `+509${randomBytes(4).readUInt32BE(0).toString().padStart(8, '0').slice(0, 8)}`;
    await register(tom, `${run}-tom`, { joined: true }).expect(204);
    await call(tom.accessToken)
      .put('/v1/me/phonebook')
      .send({ numbers: [number] })
      .expect(204);
    sent.length = 0;
    await call(sam.accessToken).put('/v1/me/details').send({ phone: number }).expect(200);
    const [message] = await received(`${run}-tom`);
    expect(message).toMatchObject({ data: { kind: 'joined' } });
    expect(JSON.stringify(message)).not.toContain(sam.username);
    expect(JSON.stringify(message)).not.toContain(number);
    sent.length = 0;
    await call(sam.accessToken).put('/v1/me/details').send({ phone: number }).expect(200);
    await settle();
    expect(sent).toEqual([]);
  });
});
