import { Inject, Injectable } from '@nestjs/common';
import type pg from 'pg';
import { PG_POOL } from '../../database/pg-pool.token.js';
import { CONNECTED } from './connections.js';
import type { Presence } from './dto.js';

/** An application that says nothing for this long is no longer online. */
export const ONLINE_SECONDS = 60;

/**
 * Who is online, and when the others last were. Seen by accepted connections
 * only, unless the person chose everyone or nobody. Whoever hides their own
 * presence sees nobody else's.
 */
@Injectable()
export class PresenceService {
  constructor(@Inject(PG_POOL) private readonly pool: pg.Pool) {}

  async beat(
    userId: string,
    deviceId: string,
    active: boolean,
    watch: string[],
  ): Promise<Presence[]> {
    await this.pool.query(
      `UPDATE user_devices
          SET online_until = CASE WHEN $3 THEN now() + make_interval(secs => $4) END
        WHERE id = $2 AND user_id = $1`,
      [userId, deviceId, active, ONLINE_SECONDS],
    );
    await this.pool.query('UPDATE users SET last_seen_at = now() WHERE id = $1', [userId]);
    if (!watch.length) return [];
    const { rows } = await this.pool.query<Presence>(
      `SELECT p.username_normalized AS username,
              EXISTS (SELECT 1 FROM user_devices d
                       WHERE d.user_id = p.user_id AND d.status <> 'revoked'
                         AND d.online_until > now()) AS online,
              u.last_seen_at AS "lastSeenAt"
         FROM user_profiles p
         JOIN users u ON u.id = p.user_id AND u.status = 'active'
         LEFT JOIN user_privacy_settings s ON s.user_id = p.user_id
        WHERE p.username_normalized = ANY($2::text[]) AND p.user_id <> $1
          AND NOT EXISTS (SELECT 1 FROM user_privacy_settings mine
                           WHERE mine.user_id = $1 AND mine.presence_visibility = 'nobody')
          AND (s.presence_visibility = 'everyone'
               OR (COALESCE(s.presence_visibility, 'contacts') = 'contacts'
                   AND ${CONNECTED('$1', 'p.user_id')}))
          AND NOT EXISTS (
                SELECT 1 FROM user_blocks b
                 WHERE (b.blocker_id = $1 AND b.blocked_id = p.user_id)
                    OR (b.blocker_id = p.user_id AND b.blocked_id = $1))`,
      [userId, watch.map((name) => name.toLowerCase())],
    );
    return rows;
  }
}
