// A capsule waits here, sealed. The date is checked by the database's clock.
import {
  BadRequestException,
  ConflictException,
  Inject,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import type pg from 'pg';
import { PG_POOL } from '../../database/pg-pool.token.js';
import type { CapsuleState, CreatedCapsule, NewCapsuleBody } from './dto.js';

/** How far ahead a date may be, and how many may wait at once per account. */
const MAX_YEARS = 10;
export const MAX_WAITING = 100;

/** A member of the chat, still in it; in a direct chat, with no block. */
const MEMBER = (chat: string, user: string) => `EXISTS (
  SELECT 1 FROM chat_members m JOIN chats c ON c.id = m.chat_id
   WHERE m.chat_id = ${chat} AND m.user_id = ${user} AND m.left_at IS NULL
     AND (c.kind = 'group' OR NOT EXISTS (
           SELECT 1 FROM chat_members o JOIN user_blocks b
               ON (b.blocker_id = o.user_id AND b.blocked_id = ${user})
               OR (b.blocker_id = ${user} AND b.blocked_id = o.user_id)
            WHERE o.chat_id = ${chat} AND o.user_id <> ${user})))`;

@Injectable()
export class CapsulesService {
  constructor(@Inject(PG_POOL) private readonly pool: pg.Pool) {}

  async create(userId: string, chatId: string, body: NewCapsuleBody): Promise<CreatedCapsule> {
    const at = new Date(body.unlockAt);
    const latest = new Date();
    latest.setUTCFullYear(latest.getUTCFullYear() + MAX_YEARS);
    if (!(at.getTime() > Date.now()) || at > latest) {
      throw new BadRequestException('the date must be in the future');
    }
    const sealed = Buffer.from(body.sealed, 'base64');
    if (sealed.length === 0) throw new BadRequestException('empty');
    const { rows: may } = await this.pool.query<{ member: boolean; waiting: number }>(
      `SELECT ${MEMBER('$1', '$2')} AS member,
              (SELECT count(*)::int FROM message_capsules
                WHERE creator_id = $2 AND unlock_at > now()) AS waiting`,
      [chatId, userId],
    );
    if (!may[0]?.member) throw new NotFoundException();
    if (may[0].waiting >= MAX_WAITING) throw new ConflictException('too many capsules waiting');
    if (body.mediaId) await this.hold(userId, chatId, body.mediaId, at);
    const { rows } = await this.pool.query<{ id: string }>(
      `INSERT INTO message_capsules (chat_id, creator_id, sealed, unlock_at, media_id)
       VALUES ($1, $2, $3, $4, $5) RETURNING id`,
      [chatId, userId, sealed, at, body.mediaId ?? null],
    );
    return { id: rows[0]!.id };
  }

  /**
   * The file of a capsule waits for the date, then as long as any file of a
   * conversation. Only its sender's own file, shared with that conversation.
   */
  private async hold(userId: string, chatId: string, mediaId: string, at: Date): Promise<void> {
    const { rowCount } = await this.pool.query(
      `WITH file AS (
         UPDATE attachment_uploads u
            SET expires_at = $4::timestamptz + interval '10 days', awaiting_devices = false
          WHERE u.id = $1 AND u.user_id = $2 AND u.status = 'completed'
            AND NOT EXISTS (SELECT 1 FROM message_capsules c WHERE c.media_id = u.id)
            AND EXISTS (SELECT 1 FROM message_attachments a
                         WHERE a.object_key = u.object_key AND a.chat_id = $3)
          RETURNING u.object_key, u.expires_at),
       waited AS (
         DELETE FROM attachment_deliveries WHERE object_key IN (SELECT object_key FROM file)),
       shared AS (
         UPDATE message_attachments a SET expires_at = file.expires_at
           FROM file WHERE a.object_key = file.object_key)
       SELECT 1 FROM file`,
      [mediaId, userId, chatId, at],
    );
    if (!rowCount) throw new NotFoundException();
  }

  async read(userId: string, id: string): Promise<CapsuleState> {
    // The content leaves the database only once due.
    const { rows } = await this.pool.query<{ at: Date; sealed: Buffer | null }>(
      `SELECT unlock_at AS at, CASE WHEN unlock_at <= now() THEN sealed END AS sealed
         FROM message_capsules WHERE id = $1 AND ${MEMBER('message_capsules.chat_id', '$2')}`,
      [id, userId],
    );
    const found = rows[0];
    if (!found) throw new NotFoundException();
    return {
      unlockAt: found.at.toISOString(),
      locked: found.sealed === null,
      sealed: found.sealed?.toString('base64') ?? null,
    };
  }

  /** Its author takes it back, as long as nobody could open it. */
  async cancel(userId: string, id: string): Promise<void> {
    // Its file, still locked, is left to be swept away.
    const { rowCount } = await this.pool.query(
      `WITH gone AS (
         DELETE FROM message_capsules
          WHERE id = $1 AND creator_id = $2 AND unlock_at > now()
          RETURNING media_id),
       file AS (
         UPDATE attachment_uploads SET expires_at = now()
          WHERE id IN (SELECT media_id FROM gone))
       SELECT 1 FROM gone`,
      [id, userId],
    );
    if (!rowCount) throw new NotFoundException();
  }
}
