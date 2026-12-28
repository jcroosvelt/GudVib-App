import 'reflect-metadata';
import type { NestExpressApplication } from '@nestjs/platform-express';
import { Test } from '@nestjs/testing';
import { randomBytes, randomUUID } from 'node:crypto';
import pg from 'pg';
import request from 'supertest';
import { AppModule } from '../src/app.module.js';
import { Arrivals } from '../src/modules/chats/arrivals.js';
import { configureApp } from '../src/setup.js';

// Two servers on one database, as on a host that starts several copies.
describe('Several servers at once (real PostgreSQL)', () => {
  const apps: NestExpressApplication[] = [];
  const db = new pg.Pool({ connectionString: process.env.DATABASE_URL });
  const secret = randomBytes(12).toString('hex');

  async function start() {
    Object.assign(process.env, {
      NODE_ENV: 'test',
      SHARED_STATE: 'true',
      CRON_SECRET: secret,
      RATE_LIMIT_PER_MINUTE: '5',
    });
    const module = await Test.createTestingModule({ imports: [AppModule] }).compile();
    const app = module.createNestApplication<NestExpressApplication>({ bodyParser: false });
    configureApp(app);
    await app.init();
    apps.push(app);
    return app;
  }

  beforeAll(async () => {
    await db.query('DELETE FROM rate_limit_counters');
    await start();
    await start();
  });

  afterAll(async () => {
    delete process.env.SHARED_STATE;
    delete process.env.CRON_SECRET;
    await db.query('DELETE FROM rate_limit_counters');
    await db.end();
    await Promise.all(apps.map((app) => app.close()));
  });

  it('wakes a device that waits on another server', async () => {
    const [one, two] = apps.map((app) => app.get(Arrivals));
    const device = randomUUID();
    await one!.ready();
    const { woken } = one!.listen(device, 10_000);
    const started = Date.now();
    await two!.wake([device], { typing: 'chat' });
    await expect(woken).resolves.toEqual({ typing: 'chat' });
    expect(Date.now() - started).toBeLessThan(3_000);
  });

  it('counts requests together, without keeping who sent them', async () => {
    const meta = (app: NestExpressApplication) =>
      request(app.getHttpServer()).get('/v1/meta/compatibility?platform=android&version=0.1.0');
    const statuses = [];
    for (let i = 0; i < 8; i++) statuses.push((await meta(apps[i % 2]!)).status);
    // A new window may open half way: then the count starts again.
    expect(statuses.filter((s) => s === 429).length).toBeGreaterThan(0);
    const { rows } = await db.query<{ size: number }>(
      'SELECT octet_length(key_hash) AS size FROM rate_limit_counters LIMIT 1',
    );
    expect(rows[0]!.size).toBe(32);
  });

  it('cleans up only for the scheduler that knows the secret', async () => {
    await db.query('DELETE FROM rate_limit_counters');
    const run = () => request(apps[0]!.getHttpServer()).get('/v1/maintenance');
    await run().expect(401);
    await run().set('authorization', 'Bearer wrong').expect(401);
    await run().set('authorization', `Bearer ${secret}`).expect(200, { ok: true });
  });
});
