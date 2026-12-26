import 'reflect-metadata';
import type { NestExpressApplication } from '@nestjs/platform-express';
import { Logger } from '@nestjs/common';
import { Test } from '@nestjs/testing';
import request from 'supertest';
import { AppModule } from '../src/app.module.js';
import { configureApp } from '../src/setup.js';

async function createApp(env: Record<string, string>): Promise<NestExpressApplication> {
  Object.assign(process.env, { NODE_ENV: 'test', PURGE_INTERVAL_SECONDS: '0', ...env });
  const module = await Test.createTestingModule({ imports: [AppModule] }).compile();
  const app = module.createNestApplication<NestExpressApplication>({ bodyParser: false });
  configureApp(app);
  await app.init();
  return app;
}

const databaseUrl = process.env.DATABASE_URL!;

describe('API (real PostgreSQL)', () => {
  let app: NestExpressApplication;

  beforeAll(async () => {
    app = await createApp({
      DATABASE_URL: databaseUrl,
      CORS_ORIGINS: 'https://app.example.test',
      RATE_LIMIT_PER_MINUTE: '1000',
    });
  });

  afterAll(async () => {
    await app.close();
  });

  const get = (path: string) => request(app.getHttpServer()).get(path);

  it('is live and ready', async () => {
    await get('/v1/health/live').expect(200, { status: 'ok' });
    await get('/v1/health/ready').expect(200, { status: 'ok', database: 'ok' });
  });

  it('reads compatibility from the database', async () => {
    const response = await get('/v1/meta/compatibility?platform=android&version=0.0.9').expect(200);
    expect(response.body).toEqual({
      supported: false,
      updateAvailable: true,
      minimumVersion: '0.1.0',
      latestVersion: '0.1.0',
    });
  });

  it('rejects invalid and unexpected parameters', async () => {
    for (const query of [
      'platform=windows&version=0.1.0',
      "platform=android&version=1'%20OR%201=1",
      'platform=android&version=0.1.0&admin=true',
      '',
    ]) {
      const response = await get(`/v1/meta/compatibility?${query}`).expect(400);
      expect(response.body.error.code).toBe('bad_request');
    }
  });

  it('uses one error shape and requires the version prefix', async () => {
    await get('/health/live').expect(404, { error: { status: 404, code: 'not_found' } });
  });

  it('rejects oversized and malformed bodies', async () => {
    const post = () =>
      request(app.getHttpServer()).post('/v1/meta/compatibility').type('application/json');
    await post()
      .send(JSON.stringify({ a: 'x'.repeat(200_000) }))
      .expect(413);
    await post().send('{not json').expect(400);
  });

  it('sends security headers', async () => {
    const response = await get('/v1/health/live');
    expect(response.headers['content-security-policy']).toContain("default-src 'self'");
    expect(response.headers['strict-transport-security']).toBeDefined();
    expect(response.headers['x-content-type-options']).toBe('nosniff');
    expect(response.headers['x-powered-by']).toBeUndefined();
    expect(response.headers['x-request-id']).toMatch(/^[0-9a-f-]{36}$/);
  });

  it('only allows the configured CORS origin', async () => {
    const allowed = await get('/v1/health/live').set('Origin', 'https://app.example.test');
    expect(allowed.headers['access-control-allow-origin']).toBe('https://app.example.test');
    const denied = await get('/v1/health/live').set('Origin', 'https://evil.example.test');
    expect(denied.headers['access-control-allow-origin']).toBeUndefined();
  });

  it('keeps query strings, headers and IP out of the request log', async () => {
    const spy = vi.spyOn(Logger.prototype, 'log');
    await get('/v1/meta/compatibility?platform=android&version=9.9.9').set(
      'Authorization',
      'Bearer do-not-log-me',
    );
    const line = JSON.stringify(spy.mock.calls);
    spy.mockRestore();
    expect(line).toContain('/v1/meta/compatibility');
    expect(line).not.toMatch(/9\.9\.9|do-not-log-me|127\.0\.0\.1/);
  });
});

describe('API protections', () => {
  it('rate limits clients', async () => {
    const app = await createApp({ DATABASE_URL: databaseUrl, RATE_LIMIT_PER_MINUTE: '3' });
    const call = () =>
      request(app.getHttpServer()).get('/v1/meta/compatibility?platform=web&version=0.1.0');
    for (let i = 0; i < 3; i++) await call().expect(200);
    const limited = await call().expect(429);
    expect(limited.body.error.code).toBe('rate_limited');
    await app.close();
  });

  it('reports not ready without leaking details when the database is down', async () => {
    const app = await createApp({ DATABASE_URL: 'postgres://nobody:nothing@127.0.0.1:1/none' });
    const response = await request(app.getHttpServer()).get('/v1/health/ready').expect(503);
    expect(response.body).toEqual({ error: { status: 503, code: 'service_unavailable' } });
    await app.close();
  });
});
