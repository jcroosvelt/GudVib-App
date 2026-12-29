import { BadRequestException, Inject, Injectable, NotFoundException } from '@nestjs/common';
import type pg from 'pg';
import { PG_POOL } from '../../database/pg-pool.token.js';
import { normalizeUsername } from '../auth/username.js';
import type { PublicProfile } from './dto.js';

const MAX_RESULTS = 20;

/**
 * Accounts that `$1` may find. There are no contacts yet, so "contacts only"
 * hides as "nobody" does. A block hides both sides from each other.
 */
const VISIBLE = `
  SELECT p.username_normalized AS username,
         p.display_name AS "displayName",
         CASE WHEN COALESCE(s.bio_visibility, 'contacts') = 'everyone' THEN p.bio END AS bio,
         COALESCE(s.profile_capture_enabled, true) AS "captureAllowed"
    FROM user_profiles p
    JOIN users u ON u.id = p.user_id AND u.status = 'active'
    LEFT JOIN user_privacy_settings s ON s.user_id = p.user_id
   WHERE p.user_id <> $1
     AND COALESCE(s.discoverable_by, 'everyone') = 'everyone'
     AND NOT EXISTS (
           SELECT 1 FROM user_blocks b
            WHERE (b.blocker_id = $1 AND b.blocked_id = p.user_id)
               OR (b.blocker_id = p.user_id AND b.blocked_id = $1))`;

/** Finding other people by username, and blocking them. */
@Injectable()
export class DirectoryService {
  constructor(@Inject(PG_POOL) private readonly pool: pg.Pool) {}

  async search(userId: string, query: string): Promise<PublicProfile[]> {
    const prefix = normalizeUsername(query);
    // Short prefixes would make listing every account cheap.
    if (!/^[a-z][a-z0-9_.]{2,29}$/.test(prefix)) throw new BadRequestException();
    const { rows } = await this.pool.query<PublicProfile>(
      `${VISIBLE} AND p.username_normalized LIKE $2
        ORDER BY p.username_normalized LIMIT ${MAX_RESULTS}`,
      [userId, `${prefix.replace(/[_\\]/g, '\\$&')}%`],
    );
    return rows;
  }

  async find(userId: string, username: string): Promise<PublicProfile> {
    const { rows } = await this.pool.query<PublicProfile>(
      `${VISIBLE} AND p.username_normalized = $2`,
      [userId, normalizeUsername(username)],
    );
    // Hidden, blocked and unknown accounts are indistinguishable.
    if (!rows[0]) throw new NotFoundException();
    return rows[0];
  }

  async block(userId: string, username: string): Promise<void> {
    const { rows } = await this.pool.query<{ user_id: string }>(
      'SELECT user_id FROM user_profiles WHERE username_normalized = $1 AND user_id <> $2',
      [normalizeUsername(username), userId],
    );
    if (!rows[0]) throw new NotFoundException();
    await this.pool.query(
      `INSERT INTO user_blocks (blocker_id, blocked_id) VALUES ($1, $2)
       ON CONFLICT (blocker_id, blocked_id) DO NOTHING`,
      [userId, rows[0].user_id],
    );
  }

  async unblock(userId: string, username: string): Promise<void> {
    await this.pool.query(
      `DELETE FROM user_blocks b USING user_profiles p
        WHERE b.blocker_id = $1 AND p.user_id = b.blocked_id AND p.username_normalized = $2`,
      [userId, normalizeUsername(username)],
    );
  }

  async blocked(userId: string): Promise<PublicProfile[]> {
    const { rows } = await this.pool.query<PublicProfile>(
      `SELECT p.username_normalized AS username, p.display_name AS "displayName",
              NULL AS bio, true AS "captureAllowed"
         FROM user_blocks b
         JOIN user_profiles p ON p.user_id = b.blocked_id
        WHERE b.blocker_id = $1
        ORDER BY p.username_normalized`,
      [userId],
    );
    return rows;
  }
}
