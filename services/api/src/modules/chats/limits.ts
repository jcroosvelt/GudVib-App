import { HttpException, HttpStatus } from '@nestjs/common';
import type pg from 'pg';

/**
 * What an account without a subscription may own. No subscription can be bought
 * yet, so this is what every account may own.
 */
export const FREE_CHANNELS = 20;
export const FREE_GROUPS = 20;

/** Refuses with 402 once the account owns as many as it may. */
export async function withinLimit(
  db: pg.Pool | pg.PoolClient,
  userId: string,
  what: 'channel' | 'group',
): Promise<void> {
  const { rows } = await db.query<{ n: number }>(
    what === 'channel'
      ? `SELECT count(*)::int AS n FROM channels WHERE owner_id = $1 AND kind = 'channel'`
      : // Public and private groups together.
        `SELECT (SELECT count(*) FROM channels WHERE owner_id = $1 AND kind = 'group')::int
              + (SELECT count(*) FROM chat_members m JOIN chats c ON c.id = m.chat_id
                  WHERE m.user_id = $1 AND m.role = 'owner' AND m.left_at IS NULL
                    AND c.kind = 'group')::int AS n`,
    [userId],
  );
  if (rows[0]!.n >= (what === 'channel' ? FREE_CHANNELS : FREE_GROUPS)) {
    throw new HttpException('limit_reached', HttpStatus.PAYMENT_REQUIRED);
  }
}
