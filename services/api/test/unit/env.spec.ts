import { loadEnv } from '../../src/config/env.js';

const url = 'postgres://user:s3cret-value@localhost:5432/gudvib';

describe('loadEnv', () => {
  it('applies safe defaults', () => {
    const env = loadEnv({ DATABASE_URL: url });
    expect(env.CORS_ORIGINS).toEqual([]);
    expect(env.ENABLE_API_DOCS).toBe(false);
    expect(env.PORT).toBe(3000);
  });

  it('requires a PostgreSQL URL', () => {
    expect(() => loadEnv({})).toThrow(/DATABASE_URL/);
    expect(() => loadEnv({ DATABASE_URL: 'https://example.com' })).toThrow(/DATABASE_URL/);
  });

  it('rejects wildcard CORS', () => {
    expect(() => loadEnv({ DATABASE_URL: url, CORS_ORIGINS: '*' })).toThrow(/wildcard/);
  });

  it('requires TLS to the database in production', () => {
    expect(() => loadEnv({ DATABASE_URL: url, NODE_ENV: 'production' })).toThrow(/TLS/);
    expect(
      loadEnv({ DATABASE_URL: `${url}?sslmode=require`, NODE_ENV: 'production' }).NODE_ENV,
    ).toBe('production');
  });

  it('never echoes configuration values in errors', () => {
    let message = '';
    try {
      loadEnv({ DATABASE_URL: url, PORT: 'not-a-port' });
    } catch (error) {
      message = (error as Error).message;
    }
    expect(message).toContain('PORT');
    expect(message).not.toContain('s3cret-value');
  });
});
