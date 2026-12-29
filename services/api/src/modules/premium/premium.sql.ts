import type pg from 'pg';

export async function isPremium(db: pg.Pool, userId: string): Promise<boolean> {
  const { rowCount } = await db.query(
    'SELECT 1 FROM users WHERE id = $1 AND premium_until > now()',
    [userId],
  );
  return Boolean(rowCount);
}
