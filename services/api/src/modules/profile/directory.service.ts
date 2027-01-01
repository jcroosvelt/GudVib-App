import { BadRequestException, Inject, Injectable, NotFoundException } from '@nestjs/common';
import type pg from 'pg';
import { PG_POOL } from '../../database/pg-pool.token.js';
import { normalizeUsername } from '../auth/username.js';
import { TokenService } from '../auth/token.service.js';
import type { PublicProfile, ShownDetails } from './dto.js';
import { normalizePhone } from './phone.js';

const MAX_RESULTS = 20;
const USERNAME_START = /^[a-z][a-z0-9_.]{2,29}$/;

/** Lower case without accents, so that « noel » finds « Noël ». */
const plain = (sql: string): string =>
  `translate(lower(${sql}), 'àâäáãåçéèêëíìîïñóòôöõúùûüýÿ', 'aaaaaaceeeeiiiinooooouuuuyy')`;

/**
 * Accounts that `$1` may find. There are no contacts yet, so "contacts only"
 * hides as "nobody" does. A block hides both sides from each other.
 */
const VISIBLE = `
  SELECT p.username_normalized AS username,
         p.display_name AS "displayName",
         CASE WHEN COALESCE(s.bio_visibility, 'contacts') = 'everyone' THEN p.bio END AS bio,
         COALESCE(s.profile_capture_enabled, true) AS "captureAllowed",
         COALESCE((
           SELECT CASE WHEN k.accepted_at IS NOT NULL THEN 'accepted'
                       WHEN k.owner_id = $1 THEN 'sent' ELSE 'received' END
             FROM user_contacts k
            WHERE (k.owner_id = $1 AND k.contact_id = p.user_id)
               OR (k.contact_id = $1 AND k.owner_id = p.user_id)), 'none') AS link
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
  constructor(
    @Inject(PG_POOL) private readonly pool: pg.Pool,
    @Inject(TokenService) private readonly tokens: TokenService,
  ) {}

  async search(userId: string, query: string): Promise<PublicProfile[]> {
    const prefix = normalizeUsername(query);
    // Short prefixes would make listing every account cheap.
    if (!USERNAME_START.test(prefix)) throw new BadRequestException();
    const { rows } = await this.pool.query<PublicProfile>(
      `${VISIBLE} AND p.username_normalized LIKE $2
        ORDER BY p.username_normalized LIMIT ${MAX_RESULTS}`,
      [userId, `${prefix.replace(/[_\\]/g, '\\$&')}%`],
    );
    return rows;
  }

  /**
   * By username, or exactly by email address or phone number. Neither is ever
   * sent back: the answer only says who.
   */
  async lookup(userId: string, query: string): Promise<PublicProfile[]> {
    const text = query.trim();
    if (/^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(text)) {
      const { rows } = await this.pool.query<PublicProfile>(
        `${VISIBLE} AND p.user_id IN (SELECT user_id FROM auth_identities WHERE email_hash = $2)`,
        [userId, this.tokens.fingerprint('email', text)],
      );
      return rows;
    }
    if (/^(\+|00)[0-9\s().-]+$/.test(text)) {
      const phone = normalizePhone(text);
      // Still being typed.
      if (!phone) return [];
      const { rows } = await this.pool.query<PublicProfile>(
        `${VISIBLE} AND p.user_id IN (SELECT user_id FROM user_details WHERE phone_hash = $2)
          ORDER BY p.username_normalized LIMIT ${MAX_RESULTS}`,
        [userId, this.tokens.fingerprint('phone', phone)],
      );
      return rows;
    }
    // An address half typed finds nobody.
    if (/^[^@]+@/.test(text)) return [];
    return this.byName(userId, text);
  }

  /**
   * By the start of the username, or of a word of the displayed or full name,
   * accents and case aside. The private names are matched, never returned.
   */
  private async byName(userId: string, query: string): Promise<PublicProfile[]> {
    const words = query.replace(/^@/, '').trim().replace(/\s+/g, ' ');
    // Short queries would make listing every account cheap.
    if (words.length < 3) return [];
    const typed = words.replace(/[%_\\]/g, '\\$&');
    const { rows } = await this.pool.query<PublicProfile>(
      `${VISIBLE} AND (
          p.username_normalized LIKE ${plain('$2')} || '%'
          OR ' ' || ${plain('p.display_name')} LIKE '% ' || ${plain('$2')} || '%'
          OR EXISTS (
               SELECT 1 FROM user_details d
                WHERE d.user_id = p.user_id
                  AND (' ' || ${plain("concat_ws(' ', d.first_name, d.last_name)")} LIKE '% ' || ${plain('$2')} || '%'
                    OR ' ' || ${plain("concat_ws(' ', d.last_name, d.first_name)")} LIKE '% ' || ${plain('$2')} || '%')))
        ORDER BY p.username_normalized LIMIT ${MAX_RESULTS}`,
      [userId, typed],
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
    const found = { ...rows[0], ...(await this.likes(userId, rows[0].username)) };
    if (found.link !== 'accepted') return found;
    return { ...found, details: await this.shownDetails(found.username) };
  }

  /** How many like this account's own profile. */
  async likedBy(userId: string): Promise<number> {
    const { rows } = await this.pool.query<{ likes: number }>(
      'SELECT count(*)::int AS likes FROM profile_likes WHERE liked_id = $1',
      [userId],
    );
    return rows[0]?.likes ?? 0;
  }

  private async likes(
    userId: string,
    username: string,
  ): Promise<{ likes: number; liked: boolean }> {
    const { rows } = await this.pool.query<{ likes: number; liked: boolean }>(
      `SELECT count(l.user_id)::int AS likes, coalesce(bool_or(l.user_id = $1), false) AS liked
         FROM user_profiles p LEFT JOIN profile_likes l ON l.liked_id = p.user_id
        WHERE p.username_normalized = $2`,
      [userId, username],
    );
    return rows[0] ?? { likes: 0, liked: false };
  }

  /** Likes or stops liking a profile that can be seen. */
  async like(userId: string, username: string, liked: boolean): Promise<void> {
    await this.find(userId, username);
    await this.pool.query(
      liked
        ? `INSERT INTO profile_likes (user_id, liked_id)
             SELECT $1, user_id FROM user_profiles
              WHERE username_normalized = $2 AND user_id <> $1
           ON CONFLICT DO NOTHING`
        : `DELETE FROM profile_likes WHERE user_id = $1 AND liked_id =
             (SELECT user_id FROM user_profiles WHERE username_normalized = $2)`,
      [userId, normalizeUsername(username)],
    );
  }

  /** Each detail leaves unless its owner hid it. */
  private async shownDetails(username: string): Promise<ShownDetails> {
    const show = (column: string, field: string): string =>
      `CASE WHEN '${field}' <> ALL(d.hidden_fields) THEN ${column} END AS "${field}"`;
    const { rows } = await this.pool.query<Record<string, string | null>>(
      `SELECT ${show('d.first_name', 'firstName')}, ${show('d.last_name', 'lastName')},
              ${show('d.birth_date::text', 'birthDate')},
              ${show('d.contact_email', 'contactEmail')},
              ${show('d.city', 'city')}, ${show('d.situation', 'situation')}
         FROM user_details d
         JOIN user_profiles p ON p.user_id = d.user_id
        WHERE p.username_normalized = $1`,
      [username],
    );
    return Object.fromEntries(Object.entries(rows[0] ?? {}).filter(([, value]) => value !== null));
  }

  async block(userId: string, username: string): Promise<void> {
    const { rows } = await this.pool.query<{ user_id: string }>(
      'SELECT user_id FROM user_profiles WHERE username_normalized = $1 AND user_id <> $2',
      [normalizeUsername(username), userId],
    );
    if (!rows[0]) throw new NotFoundException();
    // Blocking ends the connection: unblocking does not bring it back.
    await this.pool.query(
      `DELETE FROM user_contacts
        WHERE (owner_id = $1 AND contact_id = $2) OR (owner_id = $2 AND contact_id = $1)`,
      [userId, rows[0].user_id],
    );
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
              NULL AS bio, true AS "captureAllowed", 'none' AS link
         FROM user_blocks b
         JOIN user_profiles p ON p.user_id = b.blocked_id
        WHERE b.blocker_id = $1
        ORDER BY p.username_normalized`,
      [userId],
    );
    return rows;
  }
}
