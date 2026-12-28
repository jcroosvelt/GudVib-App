import type { ThrottlerStorage } from '@nestjs/throttler';
import { createHmac } from 'node:crypto';
import type pg from 'pg';

/**
 * Request counts shared by several servers, in fixed windows. Only a keyed hash
 * of who is counted is stored; the purge removes the old windows.
 */
export class PgThrottlerStorage implements ThrottlerStorage {
  constructor(
    private readonly pool: pg.Pool,
    private readonly secret: string,
  ) {}

  async increment(key: string, ttl: number, limit: number) {
    const hash = createHmac('sha256', this.secret).update(key).digest();
    const { rows } = await this.pool.query<{ hits: number; seconds: number }>(
      `WITH w AS (
         SELECT to_timestamp(floor(extract(epoch FROM now()) / $2) * $2) AS start
       )
       INSERT INTO rate_limit_counters (key_hash, window_start, expires_at)
       SELECT $1, w.start, w.start + make_interval(secs => $2) FROM w
       ON CONFLICT (key_hash, window_start)
         DO UPDATE SET hits = rate_limit_counters.hits + 1
       RETURNING hits, ceil(extract(epoch FROM expires_at - now()))::int AS seconds`,
      [hash, ttl / 1000],
    );
    const { hits, seconds } = rows[0]!;
    const isBlocked = hits > limit;
    return {
      totalHits: hits,
      timeToExpire: seconds,
      isBlocked,
      timeToBlockExpire: isBlocked ? seconds : 0,
    };
  }
}
