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

describe('the LiveKit values', () => {
  const base = { DATABASE_URL: 'postgres://u:p@localhost:5432/db' };
  const secret = 's'.repeat(43);

  it('switches calls and meetings on by itself once the three values are there', () => {
    const env = loadEnv({
      ...base,
      LIVEKIT_URL: ' "https://gudvib-abc.livekit.cloud/" ',
      LIVEKIT_API_KEY: 'LIVEKIT_API_KEY=APIabc123',
      LIVEKIT_API_SECRET: `'${secret}'`,
    });
    expect(env.LIVEKIT_URL).toBe('wss://gudvib-abc.livekit.cloud');
    expect(env.COMMUNICATION_MODULES).toEqual(['meetings', 'calls', 'lives']);
    expect(env.LIVEKIT_PROBLEM).toBeNull();
  });

  it('names the wrong value without showing it, and keeps the server up', () => {
    const env = loadEnv({ ...base, LIVEKIT_URL: 'gudvib', LIVEKIT_API_KEY: secret });
    expect(env.COMMUNICATION_MODULES).toEqual([]);
    expect(env.LIVEKIT_PROBLEM).toBe(
      'LIVEKIT_URL malformed, LIVEKIT_API_KEY malformed, LIVEKIT_API_SECRET missing',
    );
  });

  it('says nothing when LiveKit was never set up', () => {
    expect(loadEnv(base).LIVEKIT_PROBLEM).toBeNull();
    expect(loadEnv(base).COMMUNICATION_MODULES).toEqual([]);
  });
});

describe('the Firebase key', () => {
  const base = { DATABASE_URL: 'postgres://u:p@localhost:5432/db' };
  const file = JSON.stringify({
    project_id: 'demo',
    client_email: 'push@demo.iam.gserviceaccount.com',
    private_key: '-----BEGIN PRIVATE KEY-----\nabc\n-----END PRIVATE KEY-----\n',
  });

  it('is read whole, quoted or in base64', () => {
    for (const value of [file, ` '${file}' `, Buffer.from(file).toString('base64')]) {
      const env = loadEnv({ ...base, FIREBASE_SERVICE_ACCOUNT: value });
      expect(env.FIREBASE?.projectId).toBe('demo');
      expect(env.PUSH_PROBLEM).toBeNull();
    }
  });

  it('says what was pasted by mistake, and keeps the server up', () => {
    const app = loadEnv({ ...base, FIREBASE_SERVICE_ACCOUNT: '{"project_info":{}}' });
    expect(app.FIREBASE).toBeUndefined();
    expect(app.PUSH_PROBLEM).toContain('google-services.json');
    const cut = loadEnv({ ...base, FIREBASE_SERVICE_ACCOUNT: file.slice(0, 40) });
    expect(cut.PUSH_PROBLEM).toBe('FIREBASE_SERVICE_ACCOUNT is not the whole JSON file');
  });
});
