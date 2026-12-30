import 'reflect-metadata';
import type { NestExpressApplication } from '@nestjs/platform-express';
import { Test } from '@nestjs/testing';
import { createLocalJWKSet, exportJWK, generateKeyPair, SignJWT, type CryptoKey } from 'jose';
import { randomBytes, randomUUID } from 'node:crypto';
import type { AddressInfo } from 'node:net';
import pg from 'pg';
import { AppModule } from '../src/app.module.js';
import { GOOGLE_VERIFIER, GoogleVerifier } from '../src/modules/auth/google-verifier.js';
import { configureApp } from '../src/setup.js';
import { befriend } from './support/befriend.js';

/*
 * A crowd using the service at once, set up as it runs online: two servers that
 * share one database, and everyone behind the same address, as the customers of
 * one mobile operator are. `CROWD=100` changes the size.
 */

const CLIENT_ID = 'test-client.apps.googleusercontent.com';
const run = `c${randomBytes(4).toString('hex')}`;
const CROWD = Number(process.env['CROWD'] ?? 50);
const SHARED_ADDRESS = '203.0.113.9';
/** The start of a JPEG is what the server looks at. */
const PHOTO = Buffer.concat([Buffer.from([0xff, 0xd8, 0xff]), Buffer.alloc(600, 1)]).toString(
  'base64',
);

interface Person {
  username: string;
  token: string;
  refreshToken: string;
  deviceId: string;
  /** Which of the two servers this phone happens to reach. */
  server: string;
}

describe(`A crowd of ${CROWD} at once (real PostgreSQL)`, () => {
  const apps: NestExpressApplication[] = [];
  const servers: string[] = [];
  let privateKey: CryptoKey;
  const db = new pg.Pool({ connectionString: process.env.DATABASE_URL, max: 2 });
  const subjects: string[] = [];
  /** Every answer that was not a success, with the request that got it. */
  const refused = new Map<string, number>();
  const times: number[] = [];
  const people: Person[] = [];
  const before = { ...process.env };

  async function api<T = unknown>(
    who: { server: string; token?: string },
    method: string,
    path: string,
    body?: unknown,
  ): Promise<T> {
    const started = performance.now();
    const response = await fetch(`${who.server}/v1/${path}`, {
      method,
      headers: {
        'x-forwarded-for': SHARED_ADDRESS,
        ...(who.token ? { authorization: `Bearer ${who.token}` } : {}),
        ...(body === undefined ? {} : { 'content-type': 'application/json' }),
      },
      body: body === undefined ? undefined : JSON.stringify(body),
    });
    const text = await response.text();
    if (!path.startsWith('me/envelopes/wait')) times.push(performance.now() - started);
    if (!response.ok) {
      const route = `${response.status} ${method} ${path.replace(/[0-9a-f-]{36}/g, ':id').split('?')[0]}`;
      refused.set(route, (refused.get(route) ?? 0) + 1);
    }
    return (text.startsWith('{') || text.startsWith('[') ? JSON.parse(text) : {}) as T;
  }

  /** Nothing was refused since the last step. */
  function clean(step: string) {
    const found = Object.fromEntries(refused);
    refused.clear();
    expect({ step, refused: found }).toEqual({ step, refused: {} });
  }

  const bytes = (text: string) => Buffer.from(text).toString('base64');
  const everyone = <T>(work: (person: Person, i: number) => Promise<T>) =>
    Promise.all(people.map(work));

  beforeAll(async () => {
    const pair = await generateKeyPair('RS256');
    privateKey = pair.privateKey;
    const jwks = createLocalJWKSet({
      keys: [{ ...(await exportJWK(pair.publicKey)), alg: 'RS256' }],
    });
    Object.assign(process.env, {
      NODE_ENV: 'test',
      SHARED_STATE: 'true',
      TRUST_PROXY_HOPS: '1',
      RATE_LIMIT_PER_MINUTE: '120',
      AUTH_TOKEN_SECRET: randomBytes(32).toString('hex'),
      PIN_PEPPER: randomBytes(32).toString('hex'),
      GOOGLE_CLIENT_IDS: CLIENT_ID,
    });
    for (let i = 0; i < 2; i++) {
      const module = await Test.createTestingModule({ imports: [AppModule] })
        .overrideProvider(GOOGLE_VERIFIER)
        .useValue(new GoogleVerifier([CLIENT_ID], jwks))
        .compile();
      const app = module.createNestApplication<NestExpressApplication>({ bodyParser: false });
      configureApp(app);
      await app.listen(0, '127.0.0.1');
      apps.push(app);
      servers.push(`http://127.0.0.1:${(app.getHttpServer().address() as AddressInfo).port}`);
    }
    // The counts of an earlier run would still be there.
    await db.query('DELETE FROM rate_limit_counters');
  }, 60_000);

  afterAll(async () => {
    await db.query(
      `DELETE FROM users WHERE id IN
         (SELECT user_id FROM auth_identities WHERE provider_subject = ANY($1))`,
      [subjects],
    );
    await db.query('DELETE FROM rate_limit_counters');
    await db.end();
    for (const app of apps) await app.close();
    for (const key of Object.keys(process.env)) if (!(key in before)) delete process.env[key];
    Object.assign(process.env, before);
  }, 60_000);

  it('signs everyone up in the same minute', async () => {
    await Promise.all(
      Array.from({ length: CROWD }, async (_, i) => {
        const subject = `${run}-${i}`;
        subjects.push(subject);
        const idToken = await new SignJWT({ name: `Personne ${i}` })
          .setProtectedHeader({ alg: 'RS256' })
          .setSubject(subject)
          .setIssuer('https://accounts.google.com')
          .setAudience(CLIENT_ID)
          .setExpirationTime('10m')
          .sign(privateKey);
        const server = servers[i % 2]!;
        const session = await api<{ accessToken: string; refreshToken: string; deviceId: string }>(
          { server },
          'POST',
          'auth/google',
          { idToken, platform: 'android' },
        );
        const person = {
          username: `${run}p${i}`,
          token: session.accessToken,
          refreshToken: session.refreshToken,
          deviceId: session.deviceId,
          server,
        };
        people[i] = person;
        if (!person.token) return;
        await api(person, 'POST', 'me/profile', {
          username: person.username,
          displayName: `Personne ${i}`,
        });
        await api(person, 'PUT', 'me/device/keys', {
          identityKey: Buffer.alloc(32, 7).toString('base64'),
          keyPackages: ['p1', 'p2', 'p3', 'p4', 'p5'].map(bytes),
          lastResort: bytes('spare'),
        });
      }),
    );
    clean('inscription');
  }, 120_000);

  it('opens the application: profile, contacts, conversations, channels', async () => {
    await everyone(async (person) => {
      await api(person, 'GET', 'me');
      await api(person, 'GET', 'me/privacy');
      await api(person, 'GET', 'me/details');
      await api(person, 'GET', 'me/contacts');
      await api(person, 'GET', 'me/requests');
      await api(person, 'GET', 'me/invitations');
      await api(person, 'GET', 'me/envelopes');
      await api(person, 'GET', 'channels');
      await api(person, 'GET', 'announcements');
      await api(person, 'GET', 'premium');
      await api(person, 'GET', 'calls');
      await api(person, 'GET', 'lives');
      await api(person, 'POST', 'me/presence', { active: true, watch: [] });
      // The daily return: the access token is renewed.
      const renewed = await api<{ accessToken?: string; refreshToken: string }>(
        { server: person.server },
        'POST',
        'auth/refresh',
        { refreshToken: person.refreshToken },
      );
      if (renewed.accessToken) {
        person.token = renewed.accessToken;
        person.refreshToken = renewed.refreshToken;
      }
    });
    clean('ouverture');
  }, 120_000);

  it('connects people, who find and accept one another', async () => {
    const at = (i: number) => people[((i % CROWD) + CROWD) % CROWD]!;
    await everyone(async (person, i) => {
      await api(person, 'GET', `users?q=${run}p${(i + 1) % CROWD}`);
      for (const step of [1, 2, 3]) {
        await api(person, 'PUT', `me/contacts/${at(i + step).username}`);
      }
    });
    await everyone(async (person, i) => {
      for (const step of [1, 2, 3]) {
        await api(person, 'PUT', `me/contacts/${at(i - step).username}`);
      }
    });
    clean('connexions');
    const { rows } = await db.query<{ n: string }>(
      `SELECT count(*) AS n FROM user_contacts c
         JOIN user_profiles p ON p.user_id = c.owner_id
        WHERE p.username_normalized LIKE $1 AND c.accepted_at IS NOT NULL`,
      [`${run}p%`],
    );
    expect(Number(rows[0]!.n)).toBeGreaterThanOrEqual(CROWD * 3);
  }, 120_000);

  /** Waits as the application does, then reads and confirms what arrived. */
  async function receive(person: Person, expected: number): Promise<string[]> {
    const got: string[] = [];
    const deadline = Date.now() + 45_000;
    while (got.length < expected && Date.now() < deadline) {
      const { items } = await api<{ items: { id: string; kind: string; ciphertext: string }[] }>(
        person,
        'GET',
        'me/envelopes',
      );
      if (items?.length) {
        got.push(...items.filter((e) => e.kind === 'message').map((e) => e.ciphertext));
        await api(person, 'POST', 'me/envelopes/ack', { ids: items.map((e) => e.id) });
      } else {
        await api(person, 'GET', 'me/envelopes/wait?seconds=5');
      }
    }
    return got;
  }

  it('carries private messages between pairs while they wait for them', async () => {
    const MESSAGES = 8;
    const pairs: { from: Person; to: Person; chat: string }[] = [];
    await Promise.all(
      Array.from({ length: Math.floor(CROWD / 2) }, async (_, k) => {
        const from = people[2 * k]!;
        const to = people[2 * k + 1]!;
        const { id: chat } = await api<{ id: string }>(from, 'POST', 'chats/direct', {
          username: to.username,
        });
        await api(from, 'POST', `chats/${chat}/key-packages`, { deviceIds: [to.deviceId] });
        await api(from, 'POST', `chats/${chat}/commits`, {
          epoch: 0,
          commit: bytes('commit'),
          welcome: bytes('welcome'),
          welcomeDeviceIds: [to.deviceId],
        });
        pairs.push({ from, to, chat });
      }),
    );
    const delays: number[] = [];
    await Promise.all(
      pairs.map(async ({ from, to, chat }) => {
        const sent = new Map<string, number>();
        const arrived = (async () => {
          let count = 0;
          while (count < MESSAGES) {
            const [text] = await receive(to, 1);
            if (!text) return count;
            for (const one of [text]) delays.push(performance.now() - sent.get(one)!);
            count++;
          }
          return count;
        })();
        for (let i = 0; i < MESSAGES; i++) {
          const text = bytes(`${chat}:${i}`);
          sent.set(text, performance.now());
          await api(from, 'POST', `chats/${chat}/typing`);
          await api(from, 'POST', `chats/${chat}/messages`, {
            clientMessageId: randomUUID(),
            epoch: 1,
            ciphertext: text,
          });
          await new Promise((resolve) => setTimeout(resolve, 300));
        }
        expect(await arrived).toBeGreaterThan(0);
      }),
    );
    clean('messages privés');
    delays.sort((x, y) => x - y);
    process.stdout.write(
      `foule: message reçu en ${Math.round(delays[Math.floor(delays.length / 2)]!)} ms (médiane), ` +
        `${Math.round(delays[Math.floor(delays.length * 0.95)]!)} ms (95 %)\n`,
    );
  }, 180_000);

  it('gathers everyone in one encrypted group, where each message reaches each', async () => {
    const [owner, ...rest] = people as [Person, ...Person[]];
    // A private group takes connections only: the first person has them all, as
    // after months of use.
    await befriend(people.map((p) => p.username));
    const made = await api<{ id: string }>(owner, 'POST', 'chats/group', {
      usernames: rest.map((p) => p.username),
    });
    await Promise.all(
      rest.map(async (person) => {
        const { items } = await api<{ items: { id: string }[] }>(person, 'GET', 'me/invitations');
        for (const invitation of items) {
          await api(person, 'POST', `me/invitations/${invitation.id}/accept`);
        }
      }),
    );
    const chat = made.id;
    await api(owner, 'POST', `chats/${chat}/key-packages`, {
      deviceIds: rest.map((p) => p.deviceId),
    });
    await api(owner, 'POST', `chats/${chat}/commits`, {
      epoch: 0,
      commit: bytes('commit'),
      welcome: bytes('welcome'),
      welcomeDeviceIds: rest.map((p) => p.deviceId),
    });
    const speakers = people.slice(0, 10);
    const waiting = rest.slice(9).map((person) => receive(person, speakers.length));
    await Promise.all(
      speakers.map((person, i) =>
        api(person, 'POST', `chats/${chat}/messages`, {
          clientMessageId: randomUUID(),
          epoch: 1,
          ciphertext: bytes(`groupe ${i}`),
        }),
      ),
    );
    const received = await Promise.all(waiting);
    clean('groupe chiffré');
    expect(received.filter((texts) => texts.length !== speakers.length)).toEqual([]);
  }, 180_000);

  it('fills a public group and a channel: posts, reactions, comments', async () => {
    const owner = people[0]!;
    const make = (kind: 'group' | 'channel') =>
      api<{ id: string }>(owner, 'POST', 'channels', {
        name: kind,
        handle: `${run}${kind[0]}`,
        kind,
      });
    const group = (await make('group')).id;
    const channel = (await make('channel')).id;
    await everyone(async (person) => {
      await api(person, 'GET', `channels/discover?q=${run}`);
      if (person === owner) return;
      await api(person, 'POST', `channels/${group}/subscription`);
      await api(person, 'POST', `channels/${channel}/subscription`);
    });
    const { id: post } = await api<{ id: string }>(owner, 'POST', `channels/${channel}/posts`, {
      text: 'Bonjour à tous',
    });
    await everyone(async (person) => {
      await api(person, 'GET', `channels/${channel}/posts`);
      await api(person, 'PUT', `channels/${channel}/posts/${post}/reaction`, { emoji: '👍' });
      await api(person, 'POST', `channels/${channel}/posts/${post}/comments`, { text: 'Merci' });
      await api(person, 'POST', `channels/${group}/posts`, { text: 'Présent' });
    });
    // What the application asks every few seconds while a group is open.
    for (let round = 0; round < 3; round++) {
      await everyone((person) => api(person, 'GET', `channels/${group}/posts`));
    }
    const seen = await api<{ subscribers: number }>(owner, 'GET', `channels/${channel}`);
    clean('canal et groupe public');
    expect(seen.subscribers).toBe(CROWD);
    await api(owner, 'DELETE', `channels/${group}`);
    await api(owner, 'DELETE', `channels/${channel}`);
  }, 180_000);

  it('keeps saying who is online, and shows photos', async () => {
    const names = people.slice(0, 20).map((p) => p.username);
    // Three beats of each: more than a minute of use in one go.
    for (let round = 0; round < 3; round++) {
      await everyone((person) =>
        api(person, 'POST', 'me/presence', { active: true, watch: names }),
      );
    }
    await everyone(async (person, i) => {
      await api(person, 'PUT', 'me/avatar', { image: PHOTO });
      for (const step of [1, 2, 3, 4, 5]) {
        await api(person, 'GET', `users/${people[(i + step) % CROWD]!.username}/avatar`);
      }
    });
    clean('présence et photos');
    times.sort((x, y) => x - y);
    const at = (q: number) => Math.round(times[Math.floor(q * (times.length - 1))]!);
    process.stdout.write(
      `foule: ${times.length} requêtes, médiane ${at(0.5)} ms, 95 % sous ${at(0.95)} ms, ` +
        `la plus lente ${at(1)} ms\n`,
    );
  }, 180_000);

  it('still refuses whoever insists too much', async () => {
    const person = people[1]!;
    const asked = await Promise.all(
      Array.from({ length: 200 }, () => api(person, 'GET', 'me/privacy')),
    );
    expect(asked).toHaveLength(200);
    expect([...refused.keys()]).toEqual(['429 GET me/privacy']);
    refused.clear();
    // One account that insists does not shut out the others at the same address.
    await api(people[2]!, 'GET', 'me/privacy');
    clean('les autres continuent');
  }, 60_000);
});
