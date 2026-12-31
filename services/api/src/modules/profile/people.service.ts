import { BadRequestException, Inject, Injectable, NotFoundException } from '@nestjs/common';
import type pg from 'pg';
import { PG_POOL } from '../../database/pg-pool.token.js';
import { normalizeUsername } from '../auth/username.js';
import { Arrivals } from '../chats/arrivals.js';
import { PushService } from '../push/push.service.js';
import { TokenService } from '../auth/token.service.js';
import { CONNECTED } from './connections.js';
import { normalizePhone } from './phone.js';
import {
  SHOWABLE,
  type Contact,
  type Details,
  type ReportBody,
  type SupportBody,
  type UpdateDetailsBody,
} from './people.dto.js';

/** The longest photo accepted, once decoded. */
export const AVATAR_BYTES = 100 * 1024;

const BLOCKED = (a: string, b: string): string => `EXISTS (
  SELECT 1 FROM user_blocks x
   WHERE (x.blocker_id = ${a} AND x.blocked_id = ${b})
      OR (x.blocker_id = ${b} AND x.blocked_id = ${a}))`;

const DETAILS = `first_name AS "firstName", last_name AS "lastName",
  birth_date::text AS "birthDate", contact_email AS "contactEmail", city, situation,
  phone_end AS "phoneEnd",
  ARRAY(SELECT f FROM unnest('{${SHOWABLE.join(',')}}'::text[]) f
         WHERE f <> ALL(hidden_fields)) AS "shown"`;

const NO_DETAILS: Details = {
  firstName: null,
  lastName: null,
  birthDate: null,
  contactEmail: null,
  city: null,
  situation: null,
  phoneEnd: null,
  shown: [...SHOWABLE],
};

/** Photo, private details, contacts, help requests and reports. */
@Injectable()
export class PeopleService {
  constructor(
    @Inject(PG_POOL) private readonly pool: pg.Pool,
    @Inject(TokenService) private readonly tokens: TokenService,
    @Inject(Arrivals) private readonly arrivals: Arrivals,
    @Inject(PushService) private readonly push: PushService,
  ) {}

  async details(userId: string): Promise<Details> {
    const { rows } = await this.pool.query<Details>(
      `SELECT ${DETAILS} FROM user_details WHERE user_id = $1`,
      [userId],
    );
    return rows[0] ?? NO_DETAILS;
  }

  /**
   * Replaces them all: an empty field is removed. The number alone is kept when
   * it is left out, since the app cannot send back what is never stored.
   */
  async saveDetails(userId: string, body: UpdateDetailsBody): Promise<Details> {
    const text = (value?: string | null): string | null => value?.trim() || null;
    const birth = text(body.birthDate);
    if (birth && !isPastDate(birth)) throw new BadRequestException();
    const typed = text(body.phone);
    const phone = typed ? normalizePhone(typed) : null;
    if (typed && !phone) throw new BadRequestException();
    const keepPhone = body.phone === undefined;
    // Whether this is the first number of the account: it has then just joined
    // for those who keep it in their phone book.
    const first =
      !!phone &&
      !(
        await this.pool.query(
          'SELECT 1 FROM user_details WHERE user_id = $1 AND phone_hash IS NOT NULL',
          [userId],
        )
      ).rows.length;
    await this.pool.query(
      `INSERT INTO user_details
         (user_id, first_name, last_name, birth_date, contact_email, city, situation,
          phone_hash, phone_end, hidden_fields)
       VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, coalesce($11::text[], '{}'))
       ON CONFLICT (user_id) DO UPDATE SET
         first_name = $2, last_name = $3, birth_date = $4, contact_email = $5,
         city = $6, situation = $7,
         hidden_fields = coalesce($11::text[], user_details.hidden_fields),
         phone_hash = CASE WHEN $10 THEN user_details.phone_hash ELSE $8 END,
         phone_end = CASE WHEN $10 THEN user_details.phone_end ELSE $9 END`,
      [
        userId,
        text(body.firstName),
        text(body.lastName),
        birth,
        text(body.contactEmail),
        text(body.city),
        body.situation || null,
        phone && this.tokens.fingerprint('phone', phone),
        phone && phone.slice(-2),
        keepPhone,
        body.shown ? SHOWABLE.filter((field) => !body.shown!.includes(field)) : null,
      ],
    );
    if (first) this.push.joined(userId);
    return this.details(userId);
  }

  /** A JPEG only: the app resizes and strips the camera data before sending. */
  async saveAvatar(userId: string, encoded: string): Promise<{ version: number }> {
    const image = Buffer.from(encoded, 'base64');
    const jpeg = image.length > 4 && image[0] === 0xff && image[1] === 0xd8 && image[2] === 0xff;
    if (!jpeg || image.length > AVATAR_BYTES) throw new BadRequestException();
    const { rows } = await this.pool.query<{ version: number }>(
      `INSERT INTO user_avatars (user_id, image) VALUES ($1, $2)
       ON CONFLICT (user_id) DO UPDATE SET image = $2, version = user_avatars.version + 1
       RETURNING version`,
      [userId, image],
    );
    return rows[0]!;
  }

  async removeAvatar(userId: string): Promise<void> {
    await this.pool.query('DELETE FROM user_avatars WHERE user_id = $1', [userId]);
  }

  /** As far as the owner lets the viewer see it; otherwise "not found". */
  async avatar(viewerId: string, username: string): Promise<{ image: string; version: number }> {
    const { rows } = await this.pool.query<{ image: Buffer; version: number }>(
      `SELECT a.image, a.version
         FROM user_profiles p
         JOIN users u ON u.id = p.user_id AND u.status = 'active'
         JOIN user_avatars a ON a.user_id = p.user_id
         LEFT JOIN user_privacy_settings s ON s.user_id = p.user_id
        WHERE p.username_normalized = $2
          AND (p.user_id = $1 OR (
            NOT ${BLOCKED('$1', 'p.user_id')}
            AND (COALESCE(s.avatar_visibility, 'everyone') = 'everyone'
              OR (s.avatar_visibility = 'contacts' AND ${CONNECTED('p.user_id', '$1')}))))`,
      [viewerId, normalizeUsername(username)],
    );
    const found = rows[0];
    if (!found) throw new NotFoundException();
    return { image: found.image.toString('base64'), version: found.version };
  }

  /** Those who accepted, or whom one accepted; never anyone blocked. */
  async contacts(userId: string): Promise<Contact[]> {
    const { rows } = await this.pool.query<Contact>(
      `SELECT p.username_normalized AS username, p.display_name AS "displayName", true AS saved
         FROM user_profiles p
         JOIN users u ON u.id = p.user_id AND u.status = 'active'
        WHERE p.user_id <> $1 AND ${CONNECTED('$1', 'p.user_id')}
          AND NOT ${BLOCKED('$1', 'p.user_id')}
        ORDER BY lower(p.display_name), p.username_normalized
        LIMIT 500`,
      [userId],
    );
    return rows;
  }

  /** Those waiting for an answer from this account, newest first. */
  async requests(userId: string): Promise<Contact[]> {
    const { rows } = await this.pool.query<Contact>(
      `SELECT p.username_normalized AS username, p.display_name AS "displayName", false AS saved
         FROM user_contacts k
         JOIN user_profiles p ON p.user_id = k.owner_id
         JOIN users u ON u.id = p.user_id AND u.status = 'active'
        WHERE k.contact_id = $1 AND k.accepted_at IS NULL
          AND NOT ${BLOCKED('$1', 'p.user_id')}
        ORDER BY k.created_at DESC
        LIMIT 500`,
      [userId],
    );
    return rows;
  }

  /** Who accepted a request of this account, in the last day. */
  async accepted(userId: string): Promise<Contact[]> {
    const { rows } = await this.pool.query<Contact>(
      `SELECT p.username_normalized AS username, p.display_name AS "displayName", true AS saved
         FROM user_contacts k
         JOIN user_profiles p ON p.user_id = k.contact_id
         JOIN users u ON u.id = p.user_id AND u.status = 'active'
        WHERE k.owner_id = $1 AND k.accepted_at > now() - interval '1 day'
          AND NOT ${BLOCKED('$1', 'p.user_id')}
        ORDER BY k.accepted_at DESC
        LIMIT 5`,
      [userId],
    );
    return rows;
  }

  /** Asks to communicate, or accepts when the other one already asked. */
  async addContact(userId: string, username: string): Promise<void> {
    const contactId = await this.visibleId(userId, username);
    const accepted = await this.pool.query(
      `UPDATE user_contacts SET accepted_at = now()
        WHERE owner_id = $2 AND contact_id = $1 AND accepted_at IS NULL`,
      [userId, contactId],
    );
    if (accepted.rowCount) {
      this.push.accepted(contactId);
      return this.wake(contactId, userId);
    }
    const asked = await this.pool.query(
      `INSERT INTO user_contacts (owner_id, contact_id) VALUES ($1, $2)
       ON CONFLICT DO NOTHING`,
      [userId, contactId],
    );
    if (!asked.rowCount) return;
    await this.wake(contactId, userId);
    this.push.asked(contactId);
  }

  /** Their open applications look again at requests and contacts. */
  private async wake(userId: string, about: string): Promise<void> {
    const { rows } = await this.pool.query<{ id: string }>(
      `SELECT id FROM user_devices WHERE user_id = $1 AND status <> 'revoked'`,
      [userId],
    );
    await this.arrivals.wake(
      rows.map((row) => row.id),
      { changed: about },
    );
  }

  /** Refuses, cancels or ends, whoever asked. */
  async removeContact(userId: string, username: string): Promise<void> {
    await this.pool.query(
      `DELETE FROM user_contacts c USING user_profiles p
        WHERE p.username_normalized = $2
          AND ((c.owner_id = $1 AND c.contact_id = p.user_id)
            OR (c.contact_id = $1 AND c.owner_id = p.user_id))`,
      [userId, normalizeUsername(username)],
    );
  }

  async support(userId: string, body: SupportBody): Promise<void> {
    const message = body.message.trim();
    if (!message) throw new BadRequestException();
    await this.pool.query(
      'INSERT INTO support_requests (user_id, category, details) VALUES ($1, $2, $3)',
      [userId, body.category, message],
    );
  }

  async report(userId: string, username: string, body: ReportBody): Promise<void> {
    const reported = await this.visibleId(userId, username);
    await this.pool.query(
      `INSERT INTO user_reports (reporter_id, reported_id, reason_code, details)
       VALUES ($1, $2, $3, $4)`,
      [userId, reported, body.reason, body.details?.trim() || null],
    );
  }

  /** Someone else the account may find, or already talks with. */
  private async visibleId(userId: string, username: string): Promise<string> {
    const { rows } = await this.pool.query<{ id: string }>(
      `SELECT p.user_id AS id
         FROM user_profiles p
         JOIN users u ON u.id = p.user_id AND u.status = 'active'
         LEFT JOIN user_privacy_settings s ON s.user_id = p.user_id
        WHERE p.username_normalized = $2 AND p.user_id <> $1
          AND NOT ${BLOCKED('$1', 'p.user_id')}
          AND (COALESCE(s.discoverable_by, 'everyone') = 'everyone'
               OR EXISTS (SELECT 1 FROM user_contacts k
                            WHERE (k.owner_id = p.user_id AND k.contact_id = $1)
                               OR (k.owner_id = $1 AND k.contact_id = p.user_id)))`,
      [userId, normalizeUsername(username)],
    );
    if (!rows[0]) throw new NotFoundException();
    return rows[0].id;
  }
}

/** A real day, `AAAA-MM-JJ`, between 1900 and today. */
function isPastDate(value: string): boolean {
  if (!/^\d{4}-\d{2}-\d{2}$/.test(value)) return false;
  const date = new Date(`${value}T00:00:00Z`);
  return (
    !Number.isNaN(date.getTime()) &&
    date.toISOString().startsWith(value) &&
    value > '1900-01-01' &&
    date.getTime() <= Date.now()
  );
}
