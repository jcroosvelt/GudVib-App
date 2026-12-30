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

describe('Encrypted groups (real PostgreSQL)', () => {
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
    patch: (url: string) => http().patch(url).auth(token, { type: 'bearer' }),
    delete: (url: string) => http().delete(url).auth(token, { type: 'bearer' }),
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

  const queue = async (token: string) => {
    const response = await call(token).get('/v1/me/envelopes').expect(200);
    return response.body.items as { id: string; kind: string; ciphertext: string }[];
  };

  const send = (token: string, chat: string, epoch: number, text: string) =>
    call(token)
      .post(`/v1/chats/${chat}/messages`)
      .send({ clientMessageId: randomUUID(), epoch, ciphertext: bytes(text) });

  it('runs a group by roles and closes it to whoever is removed', async () => {
    const [ann, ben, cam] = [await ready('ga'), await ready('gb'), await ready('gc')];
    const as = (who: typeof ann) => call(who.accessToken);
    const created = await as(ann)
      .post('/v1/chats/group')
      .send({ usernames: [ben.username, ann.username] })
      .expect(200);
    const chat = created.body.id as string;
    const names = (body: { members: { username: string; role: string }[] }) =>
      body.members.map((m) => `${m.username}:${m.role}`).sort();
    expect(created.body.kind).toBe('group');
    expect(names(created.body)).toEqual([`${ann.username}:owner`, `${ben.username}:member`].sort());

    // Only an administrator adds; outsiders see nothing at all.
    await as(ben).post(`/v1/chats/${chat}/members`).send({ username: cam.username }).expect(403);
    await as(cam).get(`/v1/chats/${chat}`).expect(404);
    await as(cam).post(`/v1/chats/${chat}/leave`).expect(404);
    await as(ann)
      .put(`/v1/chats/${chat}/members/${ben.username}/role`)
      .send({ role: 'admin' })
      .expect(200);
    await as(ben).post(`/v1/chats/${chat}/members`).send({ username: cam.username }).expect(200);
    // An administrator cannot remove the owner, nor give roles.
    await as(ben).delete(`/v1/chats/${chat}/members/${ann.username}`).expect(403);
    await as(ben)
      .put(`/v1/chats/${chat}/members/${cam.username}/role`)
      .send({ role: 'admin' })
      .expect(403);

    await as(ann)
      .post(`/v1/chats/${chat}/commits`)
      .send({
        epoch: 0,
        commit: bytes('commit-1'),
        welcome: bytes('welcome-1'),
        welcomeDeviceIds: [ben.deviceId, cam.deviceId],
      })
      .expect(200);
    const after = await as(ann).delete(`/v1/chats/${chat}/members/${cam.username}`).expect(200);
    expect(after.body.formerMemberIds).toHaveLength(1);
    // What waited for Cam is gone; only the notice of removal is left.
    expect((await queue(cam.accessToken)).map((e) => e.kind)).toEqual(['removed']);
    await send(ann.accessToken, chat, 1, 'without cam').expect(204);
    expect((await queue(cam.accessToken)).map((e) => e.kind)).toEqual(['removed']);
    await as(cam).get(`/v1/chats/${chat}`).expect(404);
    await send(cam.accessToken, chat, 1, 'still here?').expect(404);

    // The owner leaves: an administrator takes over.
    await as(ann).post(`/v1/chats/${chat}/leave`).expect(204);
    const left = await as(ben).get(`/v1/chats/${chat}`).expect(200);
    expect(names(left.body)).toEqual([`${ben.username}:owner`]);
  });

  it('invites those who do not let just anyone add them', async () => {
    const [dan, eve] = [await ready('gd'), await ready('ge')];
    const as = (who: typeof dan) => call(who.accessToken);
    await as(eve).patch('/v1/me/privacy').send({ invitableBy: 'contacts' }).expect(200);
    const created = await as(dan)
      .post('/v1/chats/group')
      .send({ usernames: [eve.username] })
      .expect(200);
    const chat = created.body.id as string;
    expect(created.body.members).toHaveLength(1);
    expect(created.body.invited).toHaveLength(1);
    await as(eve).get(`/v1/chats/${chat}`).expect(404);

    // Declined, then invited again and accepted.
    const first = await as(eve).get('/v1/me/invitations').expect(200);
    expect(first.body.items[0].inviter.username).toBe(dan.username);
    await as(dan).post(`/v1/me/invitations/${first.body.items[0].id}/accept`).expect(404);
    await as(eve).post(`/v1/me/invitations/${first.body.items[0].id}/decline`).expect(204);
    await as(eve).post(`/v1/me/invitations/${first.body.items[0].id}/accept`).expect(404);
    await as(dan).post(`/v1/chats/${chat}/members`).send({ username: eve.username }).expect(200);
    const second = await as(eve).get('/v1/me/invitations').expect(200);
    const waiting = as(dan)
      .get('/v1/me/envelopes/wait?seconds=10')
      .then((r) => r.body);
    await new Promise((resolve) => setTimeout(resolve, 150));
    const joined = await as(eve)
      .post(`/v1/me/invitations/${second.body.items[0].id}/accept`)
      .expect(200);
    expect(joined.body.members).toHaveLength(2);
    // A member who is waiting is told, so as to let the newcomer in.
    expect((await waiting).changed).toEqual([chat]);

    // A cancelled invitation can no longer be accepted.
    await as(eve).post(`/v1/chats/${chat}/leave`).expect(204);
    await as(dan).post(`/v1/chats/${chat}/members`).send({ username: eve.username }).expect(200);
    const third = await as(eve).get('/v1/me/invitations').expect(200);
    await as(dan).delete(`/v1/chats/${chat}/members/${eve.username}`).expect(200);
    await as(eve).post(`/v1/me/invitations/${third.body.items[0].id}/accept`).expect(404);

    await as(eve).patch('/v1/me/privacy').send({ invitableBy: 'nobody' }).expect(200);
    await as(dan).post(`/v1/chats/${chat}/members`).send({ username: eve.username }).expect(403);
  });

  it('lets administrators choose what plain members may do', async () => {
    const [ann, ben, cam] = [await ready('sa'), await ready('sb'), await ready('sc')];
    const as = (who: typeof ann) => call(who.accessToken);
    const created = await as(ann)
      .post('/v1/chats/group')
      .send({ usernames: [ben.username] })
      .expect(200);
    const chat = created.body.id as string;
    expect(created.body.settings).toEqual({
      membersCanSend: true,
      membersCanAdd: false,
      membersCanEdit: false,
    });
    await as(ben).post(`/v1/chats/${chat}/members`).send({ username: cam.username }).expect(403);

    const open = { membersCanSend: false, membersCanAdd: true, membersCanEdit: true };
    // Only administrators change the settings.
    await as(ben).put(`/v1/chats/${chat}/settings`).send(open).expect(403);
    await as(cam).put(`/v1/chats/${chat}/settings`).send(open).expect(404);
    const changed = await as(ann).put(`/v1/chats/${chat}/settings`).send(open).expect(200);
    expect(changed.body.settings).toEqual(open);
    expect((await as(ben).get(`/v1/chats/${chat}`).expect(200)).body.settings).toEqual(open);

    await as(ben).post(`/v1/chats/${chat}/members`).send({ username: cam.username }).expect(200);
    // Turning everything off stays different from the defaults.
    const closed = { membersCanSend: false, membersCanAdd: false, membersCanEdit: false };
    const last = await as(ann).put(`/v1/chats/${chat}/settings`).send(closed).expect(200);
    expect(last.body.settings).toEqual(closed);
  });

  it('keeps the owner of a group anonymous to all the others, if they ask', async () => {
    const [boss, two, late] = [await ready('gh'), await ready('gi'), await ready('gj')];
    const as = (who: typeof boss) => call(who.accessToken);
    await as(late).patch('/v1/me/privacy').send({ invitableBy: 'contacts' }).expect(200);
    const created = await as(boss)
      .post('/v1/chats/group')
      .send({ usernames: [two.username, late.username], anonymous: true })
      .expect(200);
    const chat = created.body.id as string;
    type Seen = { role: string; username: string; displayName: string };
    const owner = (body: { members: Seen[] }) => body.members.find((m) => m.role === 'owner')!;
    // The owner sees their own name.
    expect(created.body.ownerAnonymous).toBe(true);
    expect(owner(created.body).username).toBe(boss.username);

    await as(boss)
      .put(`/v1/chats/${chat}/members/${two.username}/role`)
      .send({ role: 'admin' })
      .expect(200);
    const seen = await as(two).get(`/v1/chats/${chat}`).expect(200);
    expect(owner(seen.body)).toMatchObject({ username: '', displayName: 'Admin', nameColor: 0 });
    expect(JSON.stringify(seen.body)).not.toContain(boss.username);
    const invited = await as(late).get('/v1/me/invitations').expect(200);
    expect(invited.body.items[0].inviter).toMatchObject({ username: '', displayName: 'Admin' });

    // Trying to remove them answers as for a stranger: it names nobody.
    await as(two).delete(`/v1/chats/${chat}/members/${boss.username}`).expect(404);

    // Not even an administrator decides for them.
    await as(two).put(`/v1/chats/${chat}/anonymity`).send({ anonymous: false }).expect(403);
    await as(boss).put(`/v1/chats/${chat}/anonymity`).send({ anonymous: false }).expect(200);
    const named = await as(two).get(`/v1/chats/${chat}`).expect(200);
    expect(owner(named.body).username).toBe(boss.username);

    // Whoever takes over chooses anew.
    await as(boss).put(`/v1/chats/${chat}/anonymity`).send({ anonymous: true }).expect(200);
    await as(boss).post(`/v1/chats/${chat}/leave`).expect(204);
    const after = await as(two).get(`/v1/chats/${chat}`).expect(200);
    expect(after.body.ownerAnonymous).toBe(false);
  });
});
