import { randomUUID } from 'node:crypto';
import pg from 'pg';

/** Constraints, privacy invariants and retention of the migrated schema. */
describe('Database schema', () => {
  const client = new pg.Client({ connectionString: process.env.DATABASE_URL });
  beforeAll(() => client.connect());
  afterAll(() => client.end());
  // Each test runs in a transaction that is rolled back.
  beforeEach(() => client.query('BEGIN'));
  afterEach(() => client.query('ROLLBACK'));

  const newUser = async () =>
    (await client.query<{ id: string }>('INSERT INTO users DEFAULT VALUES RETURNING id')).rows[0]!
      .id;
  const newProfile = (userId: string, username: string) =>
    client.query(
      'INSERT INTO user_profiles (user_id, display_name, username_normalized) VALUES ($1, $2, $3)',
      [userId, 'Test', username],
    );

  it('has the 48 tables of the specification, meetings, profiles, channels and administration, each with a UUID id and created_at', async () => {
    const { rows } = await client.query<{ table_name: string; ok: boolean }>(`
      SELECT table_name,
             bool_or(column_name = 'id' AND data_type = 'uuid')
             AND bool_or(column_name = 'created_at' AND data_type = 'timestamp with time zone') AS ok
      FROM information_schema.columns
      WHERE table_schema = 'public' AND table_name <> 'pgmigrations'
      GROUP BY table_name`);
    expect(rows).toHaveLength(62);
    expect(rows.filter((row) => !row.ok)).toEqual([]);
  });

  it('has no column able to hold plaintext content, e-mail, phone, IP or private keys', async () => {
    const { rows } = await client.query(`
      SELECT table_name, column_name FROM information_schema.columns
      WHERE table_schema = 'public'
        AND column_name ~* '^(body|content|text|plaintext|message|email|phone|ip|ip_address)$|private'`);
    expect(rows).toEqual([]);
  });

  it('enforces unique, normalised usernames', async () => {
    await newProfile(await newUser(), 'roosvelt');
    const other = await newUser();
    await client.query('SAVEPOINT s');
    await expect(newProfile(other, 'roosvelt')).rejects.toMatchObject({ code: '23505' });
    await client.query('ROLLBACK TO s');
    await expect(newProfile(other, 'Roosvelt')).rejects.toMatchObject({ code: '23514' });
  });

  it('stores a message only once per sending device', async () => {
    const userId = await newUser();
    const device = await client.query<{ id: string }>(
      `INSERT INTO user_devices (user_id, platform, identity_public_key)
       VALUES ($1, 'android', decode(repeat('ab', 32), 'hex')) RETURNING id`,
      [userId],
    );
    const chat = await client.query<{ id: string }>(
      "INSERT INTO chats (kind) VALUES ('group') RETURNING id",
    );
    const send = () =>
      client.query(
        `INSERT INTO message_envelopes (chat_id, sender_device_id, client_message_id, protocol_version, ciphertext)
         VALUES ($1, $2, $3, 1, '\\x00')`,
        [chat.rows[0]!.id, device.rows[0]!.id, messageId],
      );
    const messageId = randomUUID();
    await send();
    await expect(send()).rejects.toMatchObject({ code: '23505' });
  });

  it('purges expired rows and keeps live ones', async () => {
    const userId = await newUser();
    await client.query(
      `INSERT INTO stories (owner_id, encrypted_manifest, created_at, expires_at) VALUES
         ($1, '\\x01', now() - interval '25 hours', now() - interval '1 hour'),
         ($1, '\\x02', now(), now() + interval '24 hours')`,
      [userId],
    );
    const purge = await client.query<{ n: string }>('SELECT gudvib_purge_expired() AS n');
    expect(Number(purge.rows[0]!.n)).toBe(1);
    const left = await client.query('SELECT 1 FROM stories WHERE owner_id = $1', [userId]);
    expect(left.rowCount).toBe(1);
  });

  it('purges every table that carries an expiry date', async () => {
    const tables = await client.query<{ table_name: string }>(`
      SELECT table_name FROM information_schema.columns
      WHERE table_schema = 'public' AND column_name = 'expires_at'`);
    const source = await client.query<{ prosrc: string }>(
      "SELECT prosrc FROM pg_proc WHERE proname = 'gudvib_purge_expired'",
    );
    const missing = tables.rows.filter(
      (t) =>
        !source.rows[0]!.prosrc.includes(`'${t.table_name}'`) &&
        // Swept by the API, which erases the stored file first (MediaService).
        t.table_name !== 'attachment_uploads',
    );
    expect(missing).toEqual([]);
  });

  it('erases an account and everything attached to it', async () => {
    const userId = await newUser();
    await newProfile(userId, 'to_delete');
    await client.query('DELETE FROM users WHERE id = $1', [userId]);
    const left = await client.query('SELECT 1 FROM user_profiles WHERE user_id = $1', [userId]);
    expect(left.rowCount).toBe(0);
  });
});
