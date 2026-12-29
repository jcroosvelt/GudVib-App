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

describe('the R2 values', () => {
  const base = { DATABASE_URL: 'postgres://u:p@localhost:5432/db' };
  const account = 'a'.repeat(32);
  const id = 'b'.repeat(32);
  const secret = 'c'.repeat(64);

  it('switches the files on by itself once the three values are there', () => {
    const env = loadEnv({
      ...base,
      R2_ACCOUNT_ID: ` "https://${account}.r2.cloudflarestorage.com" `,
      R2_ACCESS_KEY_ID: `R2_ACCESS_KEY_ID=${id}`,
      R2_SECRET_ACCESS_KEY: `${secret}\n`,
    });
    expect(env.MEDIA_STORE).toBe('r2');
    expect(env.R2_ACCOUNT_ID).toBe(account);
    expect(env.R2_BUCKET).toBe('gudvib-media');
    expect(env.MEDIA_PROBLEM).toBeNull();
  });

  it('names the wrong value without showing it, and keeps the server up', () => {
    const env = loadEnv({ ...base, R2_ACCOUNT_ID: account, R2_ACCESS_KEY_ID: 'cfat_oops' });
    expect(env.MEDIA_STORE).toBe('off');
    expect(env.MEDIA_PROBLEM).toBe('R2_ACCESS_KEY_ID malformed, R2_SECRET_ACCESS_KEY missing');
  });

  it('says nothing when R2 was never set up', () => {
    expect(loadEnv(base).MEDIA_PROBLEM).toBeNull();
  });
});
