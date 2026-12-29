import pg from 'pg';

/**
 * Connects all these accounts to one another, as if each request had been
 * accepted: conversations require it.
 */
export async function befriend(usernames: string[]): Promise<void> {
  const db = new pg.Client({ connectionString: process.env['DATABASE_URL'] });
  await db.connect();
  try {
    await db.query(
      `INSERT INTO user_contacts (owner_id, contact_id, accepted_at)
       SELECT a.user_id, b.user_id, now()
         FROM user_profiles a JOIN user_profiles b ON a.user_id < b.user_id
        WHERE a.username_normalized = ANY($1) AND b.username_normalized = ANY($1)
       ON CONFLICT DO NOTHING`,
      [usernames],
    );
  } finally {
    await db.end();
  }
}
