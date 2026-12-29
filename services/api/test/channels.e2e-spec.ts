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

const CLIENT_ID = 'test-client.apps.googleusercontent.com';
const run = `t${randomBytes(4).toString('hex')}`;

describe('Channels (real PostgreSQL)', () => {
  let app: NestExpressApplication;
  let privateKey: CryptoKey;
  const db = new pg.Pool({ connectionString: process.env.DATABASE_URL });
  const subjects: string[] = [];
  const http = () => request(app.getHttpServer());

  const as = (token: string) => ({
    get: (url: string) => http().get(url).auth(token, { type: 'bearer' }),
    post: (url: string) => http().post(url).auth(token, { type: 'bearer' }),
    put: (url: string) => http().put(url).auth(token, { type: 'bearer' }),
    patch: (url: string) => http().patch(url).auth(token, { type: 'bearer' }),
    delete: (url: string) => http().delete(url).auth(token, { type: 'bearer' }),
  });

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
    const session = await http()
      .post('/v1/auth/google')
      .send({ idToken, platform: 'android' })
      .expect(200);
    const token = (session.body as { accessToken: string }).accessToken;
    const username = `c${name}${run.slice(-8)}`;
    await as(token).post('/v1/me/profile').send({ username, displayName: name }).expect(201);
    return { username, ...as(token) };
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

  it('publishes to subscribers, counting each reader once', async () => {
    const owner = await account('owner');
    const reader = await account('reader');
    const handle = `news${run.slice(-8)}`;
    const made = await owner.post('/v1/channels').send({ name: 'Nouvelles', handle }).expect(200);
    const id = (made.body as { id: string }).id;
    expect(made.body).toMatchObject({ role: 'owner', subscribers: 1 });
    await reader.post('/v1/channels').send({ name: 'Autre', handle }).expect(409);

    const found = await reader.get(`/v1/channels/discover?q=${handle}`).expect(200);
    expect(found.body).toMatchObject({ channels: [{ id, role: null, inviteCode: null }] });
    // Only those who run it publish.
    await reader.post(`/v1/channels/${id}/posts`).send({ text: 'non' }).expect(403);
    await reader.post(`/v1/channels/${id}/subscription`).expect(200);
    // The preview travels with the post, so readers ask nothing of the site.
    const preview = { url: 'https://example.org/a', title: 'Un article' };
    const sent = await owner
      .post(`/v1/channels/${id}/posts`)
      .send({ text: 'Bonjour à tous', preview })
      .expect(200);
    expect(sent.body).toMatchObject({ preview });
    await owner
      .post(`/v1/channels/${id}/posts`)
      .send({ text: 'x', preview: { url: 'javascript:alert(1)', title: 'x' } })
      .expect(400);
    await owner
      .post(`/v1/channels/${id}/posts`)
      .send({ text: 'Plus tard', publishAt: new Date(Date.now() + 3_600_000).toISOString() })
      .expect(200);

    const list = await reader.get('/v1/channels').expect(200);
    expect(list.body).toMatchObject({ channels: [{ id, unread: 1, subscribers: 2 }] });
    await reader.get(`/v1/channels/${id}/posts`).expect(200);
    const again = await reader.get(`/v1/channels/${id}/posts`).expect(200);
    const posts = (again.body as { posts: { id: string; text: string; views: number }[] }).posts;
    // The scheduled one is not there yet for a subscriber.
    expect(posts.map((p) => [p.text, p.views])).toEqual([['Bonjour à tous', 1]]);
    const mine = await owner.get(`/v1/channels/${id}/posts`).expect(200);
    expect((mine.body as { posts: unknown[] }).posts).toHaveLength(2);

    const post = `/v1/channels/${id}/posts/${posts[0]!.id}`;
    await reader.put(`${post}/reaction`).send({ emoji: '👍' }).expect(200);
    const changed = await reader.put(`${post}/reaction`).send({ emoji: '❤️' }).expect(200);
    expect(changed.body).toMatchObject({ reactions: [{ emoji: '❤️', count: 1 }] });
    const said = await reader.post(`${post}/comments`).send({ text: 'Merci' }).expect(200);
    const comment = (said.body as { comments: { id: string }[] }).comments[0]!;
    // No comment names anyone, and only those who run the channel are listed.
    expect(Object.keys(comment).sort()).toEqual(
      ['createdAt', 'id', 'mine', 'replyTo', 'staff', 'text'].sort(),
    );
    const admins = await reader.get(`/v1/channels/${id}/admins`).expect(200);
    expect((admins.body as { admins: { role: string }[] }).admins).toMatchObject([
      { role: 'owner' },
    ]);
    await owner.delete(`/v1/channels/${id}/comments/${comment.id}`).expect(204);
    await owner.patch(`/v1/channels/${id}`).send({ commentsEnabled: false }).expect(200);
    await reader.post(`${post}/comments`).send({ text: 'encore' }).expect(403);
    await reader.post(`/v1/channels/${id}/reports`).send({ reason: 'spam' }).expect(204);
    // The owner does not leave their channel to nobody.
    await owner.delete(`/v1/channels/${id}/subscription`).expect(403);
    await reader.delete(`/v1/channels/${id}/subscription`).expect(204);
    await reader.delete(`/v1/channels/${id}`).expect(403);
    await owner.delete(`/v1/channels/${id}`).expect(204);
  });

  it('hides a private channel from those without its code', async () => {
    const owner = await account('boss');
    const guest = await account('guest');
    const made = await owner.post('/v1/channels').send({ name: 'Privé' }).expect(200);
    const { id, inviteCode } = made.body as { id: string; inviteCode: string };
    await guest.get(`/v1/channels/${id}`).expect(404);
    await guest.get(`/v1/channels/${id}/posts`).expect(404);
    await guest.post(`/v1/channels/${id}/subscription`).expect(404);
    await owner.post(`/v1/channels/${id}/invite-code`).expect(200);
    await guest.post('/v1/channels/join').send({ code: inviteCode }).expect(404);
    const now = await owner.get(`/v1/channels/${id}`).expect(200);
    const joined = await guest
      .post('/v1/channels/join')
      .send({ code: (now.body as { inviteCode: string }).inviteCode })
      .expect(200);
    expect(joined.body).toMatchObject({ role: 'subscriber', inviteCode: null });
    await owner
      .put(`/v1/channels/${id}/members/${guest.username}/role`)
      .send({ role: 'admin' })
      .expect(204);
    await guest.post(`/v1/channels/${id}/posts`).send({ text: 'Salut' }).expect(200);
  });
});
