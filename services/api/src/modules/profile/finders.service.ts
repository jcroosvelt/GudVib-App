import { Inject, Injectable } from '@nestjs/common';
import type pg from 'pg';
import { PG_POOL } from '../../database/pg-pool.token.js';
import { TokenService } from '../auth/token.service.js';
import type { NearbyPerson, PositionBody, Suggestions } from './finders.dto.js';
import { normalizePhone } from './phone.js';

/** How long one stays visible after asking with an older application. */
const VISIBLE_MINUTES = 30;

/** About 500 m: a position is never kept more precisely. */
const CELL = 0.005;

const rounded = (degrees: number) => Math.round(degrees / CELL) * CELL;

/** Neither side blocked the other, and the account is in use. */
const OPEN = `
    FROM user_profiles p
    JOIN users u ON u.id = p.user_id AND u.status = 'active'
    LEFT JOIN user_privacy_settings s ON s.user_id = p.user_id
    LEFT JOIN user_contacts k
      ON (k.owner_id = $1 AND k.contact_id = p.user_id)
      OR (k.contact_id = $1 AND k.owner_id = p.user_id)`;

const UNBLOCKED = `
     AND p.user_id <> $1
     AND NOT EXISTS (
           SELECT 1 FROM user_blocks b
            WHERE (b.blocker_id = $1 AND b.blocked_id = p.user_id)
               OR (b.blocker_id = p.user_id AND b.blocked_id = $1))`;

const FINDABLE = `COALESCE(s.discoverable_by, 'everyone') = 'everyone'`;

/** Says they are under 18: strangers nearby neither see them nor are seen. */
const minor = (id: string) => `EXISTS (
    SELECT 1 FROM user_details a
     WHERE a.user_id = ${id} AND a.birth_date > current_date - interval '18 years')`;

/** Finding people one did not search for: phone book and proximity. */
@Injectable()
export class FindersService {
  constructor(
    @Inject(PG_POOL) private readonly pool: pg.Pool,
    @Inject(TokenService) private readonly tokens: TokenService,
  ) {}

  /** Replaces the fingerprints of the phone book with these numbers'. */
  async savePhonebook(userId: string, numbers: string[]): Promise<void> {
    const hashes = new Set<string>();
    for (const number of numbers) {
      const phone = normalizePhone(number);
      if (phone) hashes.add(this.tokens.fingerprint('phone', phone));
    }
    const client = await this.pool.connect();
    try {
      await client.query('BEGIN');
      await client.query('DELETE FROM phonebook_entries WHERE user_id = $1', [userId]);
      await client.query(
        `INSERT INTO phonebook_entries (user_id, phone_hash)
         SELECT $1, unnest($2::text[]) ON CONFLICT DO NOTHING`,
        [userId, [...hashes]],
      );
      await client.query('COMMIT');
    } catch (error) {
      await client.query('ROLLBACK');
      throw error;
    } finally {
      client.release();
    }
  }

  async forgetPhonebook(userId: string): Promise<void> {
    await this.pool.query('DELETE FROM phonebook_entries WHERE user_id = $1', [userId]);
  }

  /**
   * People whose number is in my phone book, and people who have mine in
   * theirs, with whom nothing is started yet.
   */
  async suggestions(userId: string): Promise<Suggestions> {
    const [{ rows: state }, { rows: items }] = await Promise.all([
      this.pool.query<{ enabled: boolean; hasNumber: boolean }>(
        `SELECT EXISTS (SELECT 1 FROM phonebook_entries WHERE user_id = $1) AS enabled,
                EXISTS (SELECT 1 FROM user_details
                         WHERE user_id = $1 AND phone_hash IS NOT NULL) AS "hasNumber"`,
        [userId],
      ),
      this.pool.query<{ username: string; displayName: string }>(
        `SELECT p.username_normalized AS username, p.display_name AS "displayName",
                false AS saved ${OPEN}
          WHERE ${FINDABLE} AND k.owner_id IS NULL ${UNBLOCKED}
            AND p.user_id IN (
                  SELECT d.user_id FROM phonebook_entries e
                    JOIN user_details d ON d.phone_hash = e.phone_hash
                   WHERE e.user_id = $1
                  UNION
                  SELECT e.user_id FROM user_details d
                    JOIN phonebook_entries e ON e.phone_hash = d.phone_hash
                   WHERE d.user_id = $1)
          ORDER BY lower(p.display_name), p.username_normalized
          LIMIT 30`,
        [userId],
      ),
    ]);
    return { ...state[0]!, items: items as Suggestions['items'] };
  }

  /**
   * Makes this account visible nearby, until it says otherwise, and lists who else is within
   * about five kilometres. A connected person is seen whatever they chose for
   * search; a stranger only if they may be found by everyone and both are
   * adults, as far as they say.
   */
  async nearby(userId: string, position: PositionBody): Promise<NearbyPerson[]> {
    const latitude = rounded(position.latitude);
    const longitude = rounded(position.longitude);
    await this.pool.query('DELETE FROM nearby_positions WHERE expires_at <= now()');
    await this.pool.query(
      `INSERT INTO nearby_positions (user_id, latitude, longitude, expires_at)
       VALUES ($1, $2, $3, CASE WHEN $4 THEN 'infinity'::timestamptz
                                ELSE now() + make_interval(mins => $5) END)
       ON CONFLICT (user_id) DO UPDATE
         SET latitude = $2, longitude = $3, expires_at = EXCLUDED.expires_at`,
      [userId, latitude, longitude, position.stay === true, VISIBLE_MINUTES],
    );
    const { rows } = await this.pool.query<NearbyPerson>(
      `SELECT * FROM (
         SELECT p.username_normalized AS username, p.display_name AS "displayName",
                CASE WHEN k.accepted_at IS NOT NULL THEN 'accepted'
                     WHEN k.owner_id = $1 THEN 'sent'
                     WHEN k.owner_id IS NOT NULL THEN 'received'
                     ELSE 'none' END AS link,
                12742 * asin(sqrt(
                  power(sin(radians(n.latitude - $2) / 2), 2) +
                  cos(radians($2)) * cos(radians(n.latitude)) *
                  power(sin(radians(n.longitude - $3) / 2), 2))) AS away
           ${OPEN}
           JOIN nearby_positions n ON n.user_id = p.user_id AND n.expires_at > now()
          WHERE (k.accepted_at IS NOT NULL
                 OR (${FINDABLE} AND NOT ${minor('p.user_id')} AND NOT ${minor('$1')}))
                ${UNBLOCKED}
       ) found
       WHERE away <= 5.5
       ORDER BY (link <> 'accepted'), away, username
       LIMIT 30`,
      [userId, latitude, longitude],
    );
    return rows.map(({ username, displayName, link, ...row }) => ({
      username,
      displayName,
      link,
      km: (row as unknown as { away: number }).away <= 1.2 ? 1 : 5,
    }));
  }

  async leaveNearby(userId: string): Promise<void> {
    await this.pool.query('DELETE FROM nearby_positions WHERE user_id = $1', [userId]);
  }
}
