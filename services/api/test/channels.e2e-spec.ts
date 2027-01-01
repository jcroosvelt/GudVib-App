import { mkdtempSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import 'reflect-metadata';
import type { NestExpressApplication } from '@nestjs/platform-express';
import { Test } from '@nestjs/testing';
import { createLocalJWKSet, exportJWK, generateKeyPair, SignJWT, type CryptoKey } from 'jose';
import { randomBytes } from 'node:crypto';
import pg from 'pg';
import request from 'supertest';
import { AppModule } from '../src/app.module.js';
import { GOOGLE_VERIFIER, GoogleVerifier } from '../src/modules/auth/google-verifier.js';
import { ChannelsService } from '../src/modules/channels/channels.service.js';
import { configureApp } from '../src/setup.js';
import { MediaService } from '../src/modules/media/media.service.js';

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
      MEDIA_STORE: 'local',
      MEDIA_DIR: mkdtempSync(join(tmpdir(), 'gudvib-media-')),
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
    delete process.env.MEDIA_STORE;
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
    expect(found.body).toMatchObject({ channels: [{ id, role: null }] });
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
    // Followers are not told who runs the channel.
    await reader.get(`/v1/channels/${id}/admins`).expect(403);
    const admins = await owner.get(`/v1/channels/${id}/admins`).expect(200);
    expect((admins.body as { admins: { role: string }[] }).admins).toMatchObject([
      { role: 'owner' },
    ]);
    await owner.delete(`/v1/channels/${id}/comments/${comment.id}`).expect(204);
    // Those who run the channel close and reopen the comments of one post.
    await reader.patch(post).send({ commentsEnabled: true }).expect(403);
    await owner.patch(post).send({ commentsEnabled: false }).expect(200);
    await reader.post(`${post}/comments`).send({ text: 'fermé' }).expect(403);
    await owner.patch(post).send({ commentsEnabled: true }).expect(200);
    await owner.patch(`/v1/channels/${id}`).send({ commentsEnabled: false }).expect(200);
    await reader.post(`${post}/comments`).send({ text: 'encore' }).expect(403);
    await reader.post(`/v1/channels/${id}/reports`).send({ reason: 'spam' }).expect(204);
    // The owner does not leave their channel to nobody.
    await owner.delete(`/v1/channels/${id}/subscription`).expect(403);
    await reader.delete(`/v1/channels/${id}/subscription`).expect(204);
    await reader.delete(`/v1/channels/${id}`).expect(403);
    await owner.delete(`/v1/channels/${id}`).expect(204);
  });

  it('is open to anyone, and lets the owner name administrators', async () => {
    const owner = await account('boss');
    const guest = await account('guest');
    await owner.post('/v1/channels').send({ name: 'Sans nom public' }).expect(400);
    const made = await owner
      .post('/v1/channels')
      .send({ name: 'Ouvert', handle: `open${run.slice(-8)}` })
      .expect(200);
    const { id } = made.body as { id: string };
    await guest.post(`/v1/channels/${id}/subscription`).expect(200);
    await owner
      .put(`/v1/channels/${id}/members/${guest.username}/role`)
      .send({ role: 'admin' })
      .expect(204);
    await guest.post(`/v1/channels/${id}/posts`).send({ text: 'Salut' }).expect(200);

    // Those who run it, and only them, change its picture and description.
    const reader = await account('photofan');
    await reader.post(`/v1/channels/${id}/subscription`).expect(200);
    await reader.patch(`/v1/channels/${id}`).send({ name: 'Pirate', photo: '' }).expect(403);
    await guest.patch(`/v1/channels/${id}`).send({ photo: 'not base64 !' }).expect(400);
    const changed = await guest
      .patch(`/v1/channels/${id}`)
      .send({ name: 'Après', description: 'Les nouvelles', photo: 'aW1n' })
      .expect(200);
    expect(changed.body).toMatchObject({ name: 'Après', photo: 'aW1n' });
    const seen = await reader.get(`/v1/channels/${id}`).expect(200);
    expect(seen.body).toMatchObject({ description: 'Les nouvelles', photo: 'aW1n' });
    const removed = await owner.patch(`/v1/channels/${id}`).send({ photo: '' }).expect(200);
    expect(removed.body).toMatchObject({ name: 'Après', photo: '' });
  });

  it('lets anyone into a public group, where every member writes', async () => {
    const owner = await account('gowner');
    const ana = await account('gana');
    const bob = await account('gbob');
    const made = await owner
      .post('/v1/channels')
      .send({ name: 'Quartier', handle: `bloc${run.slice(-8)}`, kind: 'group' })
      .expect(200);
    const { id } = made.body as { id: string };
    expect(made.body).toMatchObject({ kind: 'group', role: 'owner' });
    // Nobody writes before joining.
    await ana.post(`/v1/channels/${id}/posts`).send({ text: 'non' }).expect(403);
    await ana.post(`/v1/channels/${id}/subscription`).expect(200);
    await bob.post(`/v1/channels/${id}/subscription`).expect(200);
    const sent = await ana.post(`/v1/channels/${id}/posts`).send({ text: 'Bonjour' }).expect(200);
    expect(sent.body).toMatchObject({ authorUsername: ana.username, mine: true });
    const post = `/v1/channels/${id}/posts/${(sent.body as { id: string }).id}`;
    // Each rewrites and deletes only their own; only staff pins or expels.
    await bob.patch(post).send({ text: 'faux' }).expect(403);
    await bob.delete(post).expect(403);
    await ana.patch(post).send({ pinned: true }).expect(403);
    await ana.patch(post).send({ text: 'Bonjour à tous' }).expect(200);
    await owner.patch(post).send({ text: 'autre' }).expect(403);
    await bob.delete(`/v1/channels/${id}/members/${ana.username}`).expect(403);
    await owner.delete(`/v1/channels/${id}/members/${ana.username}`).expect(204);
    // Put out for good.
    await ana.delete(`/v1/channels/${id}/subscription`).expect(403);
    await ana.post(`/v1/channels/${id}/subscription`).expect(403);
    await ana.post(`/v1/channels/${id}/posts`).send({ text: 'encore' }).expect(403);
    await ana.put(`${post}/reaction`).send({ emoji: '👍' }).expect(403);
    await bob.put(`${post}/reaction`).send({ emoji: '👍' }).expect(200);
    const seen = await bob.get(`/v1/channels/${id}`).expect(200);
    expect(seen.body).toMatchObject({ subscribers: 2 });
    await owner.delete(post).expect(204);
    await owner.delete(`/v1/channels/${id}`).expect(204);
  });

  it('keeps adult places from those who did not ask, and from minors', async () => {
    const owner = await account('adowner');
    const adult = await account('adgrown');
    const minor = await account('adyoung');
    const handle = `adult${run.slice(-8)}`;
    const born = (who: typeof owner, birthDate: string) =>
      who.put('/v1/me/details').send({ birthDate }).expect(200);
    // Without a date of birth, nothing reserved to adults can be made.
    await owner.post('/v1/channels').send({ name: 'x', handle, adult: true }).expect(403);
    await born(owner, '1990-05-01');
    await born(adult, '1990-05-01');
    const made = await owner
      .post('/v1/channels')
      .send({ name: 'Réservé', handle, adult: true })
      .expect(200);
    const { id } = made.body as { id: string };
    expect(made.body).toMatchObject({ adult: true });
    await born(minor, '2015-05-01');
    await owner.post(`/v1/channels/${id}/posts`).send({ text: 'secret' }).expect(200);
    const found = async (who: typeof adult, extra = '') =>
      (
        (await who.get(`/v1/channels/discover?q=${handle}${extra}`).expect(200)).body
          .channels as unknown[]
      ).length;
    expect(await found(adult)).toBe(0);
    expect(await found(adult, '&adult=true')).toBe(1);
    expect(await found(minor, '&adult=true')).toBe(0);
    await minor.post(`/v1/channels/${id}/subscription`).expect(403);
    // Not even by the link: its page says it is there, and nothing of what it holds.
    const shown = await minor.get(`/v1/channels/${id}`).expect(200);
    expect(shown.body).toMatchObject({ adult: true, lastText: null, photo: null });
    await minor.get(`/v1/channels/${id}/posts`).expect(403);
    const unsaid = await account('adsilent');
    await unsaid.get(`/v1/channels/${id}/posts`).expect(403);
    await unsaid.post(`/v1/channels/${id}/subscription`).expect(403);
    await adult.get(`/v1/channels/${id}/posts`).expect(200);
    await adult.post(`/v1/channels/${id}/subscription`).expect(200);
    await owner.patch(`/v1/channels/${id}`).send({ adult: false }).expect(200);
    expect(await found(minor)).toBe(1);
    // The colour of a name travels with what its owner writes in a group.
    await adult.patch('/v1/me/profile').send({ nameColor: 3 }).expect(200);
    await adult.patch('/v1/me/profile').send({ nameColor: 12 }).expect(400);
    const group = await owner
      .post('/v1/channels')
      .send({ name: 'Couleurs', handle: `hue${run.slice(-8)}`, kind: 'group' })
      .expect(200);
    const place = (group.body as { id: string }).id;
    await adult.post(`/v1/channels/${place}/subscription`).expect(200);
    const said = await adult.post(`/v1/channels/${place}/posts`).send({ text: 'x' }).expect(200);
    expect(said.body).toMatchObject({ authorColor: 3 });
    await owner.delete(`/v1/channels/${id}`).expect(204);
    await owner.delete(`/v1/channels/${place}`).expect(204);
  });

  it('shows an anonymous owner of a public group as Admin to everyone else', async () => {
    const boss = await account('hidboss');
    const member = await account('hidmember');
    const made = await boss
      .post('/v1/channels')
      .send({
        name: 'Discret',
        handle: `hid${run.slice(-8)}`,
        kind: 'group',
        ownerAnonymous: true,
      })
      .expect(200);
    const { id } = made.body as { id: string };
    expect(made.body).toMatchObject({ ownerAnonymous: true });
    await member.post(`/v1/channels/${id}/subscription`).expect(200);
    await boss.post(`/v1/channels/${id}/posts`).send({ text: 'Bienvenue' }).expect(200);
    const read = async (who: typeof boss) =>
      (
        (await who.get(`/v1/channels/${id}/posts`).expect(200)).body as {
          posts: Record<string, unknown>[];
        }
      ).posts[0]!;
    const seen = await read(member);
    expect(seen).toMatchObject({ author: 'Admin', authorUsername: null, authorColor: null });
    expect(JSON.stringify(seen)).not.toContain(boss.username);
    // Themselves, and an administrator, see what is meant for each.
    expect((await read(boss)).author).not.toBe('Admin');
    await boss
      .put(`/v1/channels/${id}/members/${member.username}/role`)
      .send({ role: 'admin' })
      .expect(204);
    const staff = await member.get(`/v1/channels/${id}/admins`).expect(200);
    expect(JSON.stringify(staff.body)).not.toContain(boss.username);
    expect(JSON.stringify(staff.body)).toContain('"Admin"');
    // Theirs alone to change.
    await member.patch(`/v1/channels/${id}`).send({ ownerAnonymous: false }).expect(403);
    await boss.patch(`/v1/channels/${id}`).send({ ownerAnonymous: false }).expect(200);
    expect((await read(member)).author).not.toBe('Admin');
    await boss.delete(`/v1/channels/${id}`).expect(204);
  });

  it('lets an account without a subscription own 20 channels and 20 groups', async () => {
    const owner = await account('many');
    const handle = (i: number) => `m${i}x${run.slice(-8)}`;
    await db.query(
      `INSERT INTO channels (owner_id, handle, invite_code, name, kind)
       SELECT p.user_id, 'seed' || n || $2, 'code' || n || $2, 'x',
              CASE WHEN n <= 20 THEN 'channel' ELSE 'group' END
         FROM user_profiles p, generate_series(1, 39) AS n
        WHERE p.username_normalized = $1`,
      [owner.username, run.slice(-8)],
    );
    // 20 channels and 19 groups: one group left, no channel. The service is
    // asked directly, past the per-minute limit on creations.
    const { rows } = await db.query<{ id: string }>(
      'SELECT user_id AS id FROM user_profiles WHERE username_normalized = $1',
      [owner.username],
    );
    const channels = app.get(ChannelsService);
    const make = (i: number, kind: 'channel' | 'group') =>
      channels.create(rows[0]!.id, { name: 'x', handle: handle(i), kind });
    await expect(make(0, 'channel')).rejects.toMatchObject({ status: 402 });
    await make(1, 'group');
    await expect(make(2, 'group')).rejects.toMatchObject({ status: 402 });
  });

  it('publishes a file that whoever reads the channel may fetch, until it is deleted', async () => {
    const owner = await account('filer');
    const reader = await account('looker');
    // Made by the service: creations are limited per minute.
    const make = async (username: string, name: string, kind: 'channel' | 'group') => {
      const { rows } = await db.query<{ id: string }>(
        'SELECT user_id AS id FROM user_profiles WHERE username_normalized = $1',
        [username],
      );
      const made = await app
        .get(ChannelsService)
        .create(rows[0]!.id, { name, handle: `${kind[0]}f${run.slice(-10)}`, kind });
      return made.id;
    };
    const id = await make(owner.username, 'Photos', 'channel');
    const sealed = Buffer.from('sealed bytes');
    const upload = await owner
      .post('/v1/media')
      .send({ byteSize: sealed.length, purpose: 'post' })
      .expect(201);
    const file = (upload.body as { id: string; url: string }).id;
    await request(app.getHttpServer())
      .put(`/v1/${(upload.body as { url: string }).url}`)
      .set('content-type', 'application/octet-stream')
      .send(sealed)
      .expect(200);
    await owner
      .post(`/v1/media/${file}/complete`)
      .send({ chatIds: [], digest: Buffer.alloc(32).toString('base64') })
      .expect(204);
    // Not published yet: only its sender may fetch it.
    await reader.get(`/v1/media/${file}`).expect(404);
    const media = {
      id: file,
      key: Buffer.alloc(32).toString('base64'),
      mime: 'image/jpeg',
      size: 3,
      width: 1,
      height: 1,
    };
    // Nobody publishes the file of another.
    const other = await make(reader.username, 'x', 'group');
    await reader.post(`/v1/channels/${other}/posts`).send({ text: '', media }).expect(400);
    const post = await owner.post(`/v1/channels/${id}/posts`).send({ text: '', media }).expect(200);
    await reader.get(`/v1/media/${file}`).expect(200);
    // It stays 45 days from the publication.
    const { rows: kept } = await db.query<{ days: string }>(
      `SELECT round(extract(epoch FROM expires_at - now()) / 86400) AS days
         FROM attachment_uploads WHERE id = $1`,
      [file],
    );
    expect(Number(kept[0]!.days)).toBe(45);
    const listed = await reader.get('/v1/channels/discover?q=Photos').expect(200);
    expect((listed.body as { channels: { lastText: string }[] }).channels[0]!.lastText).toBe('📷');
    await owner.delete(`/v1/channels/${id}/posts/${(post.body as { id: string }).id}`).expect(204);
    await reader.get(`/v1/media/${file}`).expect(404);
    expect(await app.get(MediaService).sweep()).toBeGreaterThanOrEqual(1);
    const left = await db.query('SELECT 1 FROM attachment_uploads WHERE id = $1', [file]);
    expect(left.rowCount).toBe(0);
  });

  it('shows the statuses of a channel to its followers, and keeps a repeated post once', async () => {
    const owner = await account('sto');
    const reader = await account('str');
    const made = await owner
      .post('/v1/channels')
      .send({ name: 'Stories', description: '', handle: `st${run.slice(-8)}` })
      .expect(200);
    const id = (made.body as { id: string }).id;
    const clientId = '11111111-2222-4333-8444-555555555555';
    const first = await owner
      .post(`/v1/channels/${id}/posts`)
      .send({ text: 'Une', clientId })
      .expect(200);
    const again = await owner
      .post(`/v1/channels/${id}/posts`)
      .send({ text: 'Une', clientId })
      .expect(200);
    expect((again.body as { id: string }).id).toBe((first.body as { id: string }).id);

    await owner
      .post(`/v1/channels/${id}/posts`)
      .send({ text: 'Du jour', statusDays: 1 })
      .expect(200);
    const seenBy = async (who: typeof owner) => {
      const answer = await who.get('/v1/channels/official/statuses?places=true').expect(200);
      return (answer.body as { items: { channelId: string; text: string }[] }).items
        .filter((item) => item.channelId === id)
        .map((item) => item.text);
    };
    expect(await seenBy(reader)).toEqual([]);
    await reader.post(`/v1/channels/${id}/subscription`).expect(200);
    expect(await seenBy(reader)).toEqual(['Du jour']);
    await reader.post(`/v1/channels/${id}/posts`).send({ text: 'Moi', statusDays: 1 }).expect(403);

    await reader.put(`/v1/me/likes/${owner.username}`).expect(204);
    await reader.put(`/v1/me/likes/${owner.username}`).expect(204);
    const liked = await reader.get(`/v1/users/${owner.username}`).expect(200);
    expect(liked.body).toMatchObject({ likes: 1, liked: true });
    await reader.delete(`/v1/me/likes/${owner.username}`).expect(204);
    const after = await reader.get(`/v1/users/${owner.username}`).expect(200);
    expect(after.body).toMatchObject({ likes: 0, liked: false });
  });
});
