import {
  BadRequestException,
  ForbiddenException,
  Inject,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { randomUUID } from 'node:crypto';
import type pg from 'pg';
import { PG_POOL } from '../../database/pg-pool.token.js';
import { ChannelsService } from '../channels/channels.service.js';
import type { PostBody } from '../channels/dto.js';
import { Arrivals } from '../chats/arrivals.js';
import { RECEIVING_DEVICES } from '../chats/devices.sql.js';
import { MEDIA_STORE, type MediaStore } from '../media/media-store.js';
import { isPremium } from '../premium/premium.sql.js';
import { CONNECTED } from '../profile/connections.js';
import { PushService } from '../push/push.service.js';
import type { NewScheduledBody, ScheduledContent, ScheduledItem } from './dto.js';

/** Where the clock that releases reads when to call: the time, in ms. */
export const NEXT_KEY = 'scheduler/next';

const WAITING_MAX = 100;
const AHEAD_MS = 366 * 24 * 3600 * 1000;
/** How long what left stays to be fetched, like any message not yet read. */
const KEPT = "interval '30 days'";

interface Due {
  id: string;
  user: string;
  device: string | null;
  kind: 'chat' | 'status' | 'post';
  everyDays: number;
  runs: number;
  at: Date;
  chatIds: string[];
  mediaIds: string[];
  channelId: string | null;
  posts: PostBody[] | null;
  active: boolean;
}

function zoneOf(name: string | undefined): string {
  if (!name) return 'UTC';
  try {
    return new Intl.DateTimeFormat('en', { timeZone: name }).resolvedOptions().timeZone;
  } catch {
    return 'UTC';
  }
}

@Injectable()
export class ScheduledService {
  constructor(
    @Inject(PG_POOL) private readonly pool: pg.Pool,
    @Inject(ChannelsService) private readonly channels: ChannelsService,
    @Inject(Arrivals) private readonly arrivals: Arrivals,
    @Inject(PushService) private readonly push: PushService,
    @Inject(MEDIA_STORE) private readonly storage: MediaStore | null,
  ) {}

  async add(userId: string, deviceId: string, body: NewScheduledBody): Promise<void> {
    // Sent again after a lost answer: already kept.
    const known = await this.pool.query<{ user: string }>(
      'SELECT user_id AS "user" FROM scheduled_sends WHERE id = $1',
      [body.id],
    );
    if (known.rows[0]) {
      if (known.rows[0].user !== userId) throw new ForbiddenException();
      return;
    }
    const at = new Date(body.at);
    if (at.getTime() > Date.now() + AHEAD_MS) throw new BadRequestException('too_far');
    if (body.everyDays && !(await isPremium(this.pool, userId))) {
      throw new ForbiddenException('premium');
    }
    const waiting = await this.pool.query<{ n: number }>(
      'SELECT count(*)::int AS n FROM scheduled_sends WHERE user_id = $1 AND next_at IS NOT NULL',
      [userId],
    );
    if (waiting.rows[0]!.n >= WAITING_MAX) throw new ForbiddenException('too_many');

    const chatIds = [...new Set(body.chatIds ?? [])];
    const media = new Set(body.mediaIds ?? []);
    if (body.kind === 'post') {
      if (!body.channelId || !body.posts?.length || body.sealed || chatIds.length) {
        throw new BadRequestException();
      }
      await this.channels.mayPublish(userId, body.channelId);
      for (const post of body.posts) {
        if (!post.text.trim() && !post.media) throw new BadRequestException();
        if (post.media) media.add(post.media.id);
      }
    } else {
      if (!body.sealed || !chatIds.length || body.channelId || body.posts) {
        throw new BadRequestException();
      }
      const { rowCount } = await this.pool.query(
        'SELECT 1 FROM chat_members WHERE user_id = $1 AND chat_id = ANY($2) AND left_at IS NULL',
        [userId, chatIds],
      );
      if (rowCount !== chatIds.length) throw new NotFoundException();
    }
    const mediaIds = [...media];
    if (mediaIds.length) {
      // Their own, held until they leave, however far that is.
      const held = await this.pool.query(
        `UPDATE attachment_uploads
            SET expires_at = CASE WHEN $3 THEN 'infinity'
                  ELSE greatest($4::timestamptz, now()) + ${KEPT} END,
                awaiting_devices = false
          WHERE id = ANY($1) AND user_id = $2 AND status = 'completed' AND expires_at > now()
          RETURNING object_key`,
        [mediaIds, userId, body.everyDays > 0, at],
      );
      if (held.rowCount !== mediaIds.length) throw new BadRequestException('no_such_file');
      const keys = held.rows.map((row: { object_key: string }) => row.object_key);
      await this.pool.query('DELETE FROM attachment_deliveries WHERE object_key = ANY($1)', [keys]);
      await this.pool.query(
        `UPDATE message_attachments a SET expires_at = u.expires_at
           FROM attachment_uploads u
          WHERE u.object_key = a.object_key AND a.object_key = ANY($1)`,
        [keys],
      );
    }
    await this.pool.query(
      `INSERT INTO scheduled_sends
         (id, user_id, device_id, kind, next_at, every_days, zone, sealed, chat_ids, media_ids,
          channel_id, posts)
       VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12)
       ON CONFLICT (id) DO NOTHING`,
      [
        body.id,
        userId,
        deviceId,
        body.kind,
        at,
        body.everyDays,
        zoneOf(body.zone),
        body.sealed ? Buffer.from(body.sealed, 'base64') : null,
        chatIds,
        mediaIds,
        body.channelId ?? null,
        body.posts ? JSON.stringify(body.posts) : null,
      ],
    );
    await this.mark();
  }

  async list(userId: string): Promise<ScheduledItem[]> {
    const { rows } = await this.pool.query<{ id: string; at: Date; everyDays: number }>(
      `SELECT id, next_at AS at, every_days AS "everyDays" FROM scheduled_sends
        WHERE user_id = $1 AND next_at IS NOT NULL ORDER BY next_at`,
      [userId],
    );
    return rows.map((row) => ({ ...row, at: row.at.toISOString() }));
  }

  /** Once it has left, for its writer and for those it was sent to. */
  async read(userId: string, id: string): Promise<ScheduledContent> {
    const { rows } = await this.pool.query<{ sealed: Buffer }>(
      `SELECT s.sealed FROM scheduled_sends s
        WHERE s.id = $1 AND s.runs > 0 AND s.sealed IS NOT NULL
          AND (s.user_id = $2 OR EXISTS (
                SELECT 1 FROM chat_members m
                 WHERE m.chat_id = ANY(s.chat_ids) AND m.user_id = $2 AND m.left_at IS NULL))`,
      [id, userId],
    );
    if (!rows[0]) throw new NotFoundException();
    return { sealed: rows[0].sealed.toString('base64') };
  }

  async cancel(userId: string, id: string): Promise<void> {
    const { rows } = await this.pool.query<{ runs: number; mediaIds: string[] }>(
      `SELECT runs, media_ids AS "mediaIds" FROM scheduled_sends WHERE id = $1 AND user_id = $2`,
      [id, userId],
    );
    const found = rows[0];
    if (!found) return;
    // What already left stays readable by those who have not fetched it.
    if (found.runs) {
      await this.pool.query(
        'UPDATE scheduled_sends SET next_at = NULL, every_days = 0 WHERE id = $1',
        [id],
      );
    } else {
      await this.pool.query('DELETE FROM scheduled_sends WHERE id = $1', [id]);
    }
    if (found.mediaIds.length) await this.settle(found.mediaIds, found.runs > 0);
    await this.mark();
  }

  /** The files of what will not leave again go as any sent file does. */
  private async settle(mediaIds: string[], left: boolean): Promise<void> {
    await this.pool.query(
      `WITH settled AS (
         UPDATE attachment_uploads
            SET expires_at = CASE WHEN $2 THEN least(expires_at, now() + ${KEPT}) ELSE now() END
          WHERE id = ANY($1)
          RETURNING object_key, expires_at)
       UPDATE message_attachments a SET expires_at = settled.expires_at
         FROM settled WHERE a.object_key = settled.object_key`,
      [mediaIds, left],
    );
  }

  /** Sends everything due. Returns when the next one is. */
  async release(): Promise<string | null> {
    for (let i = 0; i < 200; i++) {
      const due = await this.take();
      if (!due) break;
      try {
        await this.send(due);
      } catch {
        // One that can no longer leave (rights lost, chat gone) stops none.
      }
    }
    return this.mark();
  }

  /**
   * Takes one that is due and moves it on before it leaves, so that two callers
   * never send it twice.
   */
  private async take(): Promise<Due | null> {
    const { rows } = await this.pool.query<Due>(
      `WITH due AS (
         SELECT s.*, u.status = 'active' AS active,
                s.every_days = 0 OR coalesce(u.premium_until > now(), false) AS may
           FROM scheduled_sends s JOIN users u ON u.id = s.user_id
          WHERE s.next_at <= now()
          ORDER BY s.next_at LIMIT 1
          FOR UPDATE OF s SKIP LOCKED),
       moved AS (
         UPDATE scheduled_sends s
            SET runs = s.runs + 1,
                next_at = CASE WHEN due.every_days > 0 AND due.may THEN (
                  -- The same hour of the writer's clock, the first still to come.
                  SELECT min(t) FROM (
                    SELECT ((due.next_at AT TIME ZONE due.zone)
                             + make_interval(days => (k + n) * due.every_days))
                             AT TIME ZONE due.zone AS t
                      FROM (SELECT floor(extract(epoch FROM now() - due.next_at)
                                         / (86400 * due.every_days))::int AS k) past,
                           generate_series(0, 2) AS n) times
                   WHERE t > now()) END
           FROM due WHERE s.id = due.id)
       SELECT id, user_id AS "user", device_id AS device, kind, every_days AS "everyDays",
              runs + 1 AS runs, next_at AS at, chat_ids AS "chatIds", media_ids AS "mediaIds",
              channel_id AS "channelId", posts, active AND may AS active
         FROM due`,
    );
    return rows[0] ?? null;
  }

  private async send(due: Due): Promise<void> {
    if (!due.active) return;
    if (due.kind === 'post') {
      for (const post of due.posts!) {
        await this.channels.publish(due.user, due.channelId!, post, { again: due.runs > 1 });
      }
      return;
    }
    const woken: string[] = [];
    for (const chatId of due.chatIds) {
      // As a message sent now: a member still, and in a direct conversation
      // still connected, neither having blocked the other.
      const { rows } = await this.pool.query<{ id: string; mine: boolean }>(
        `SELECT d.id, m.user_id = $2 AS mine ${RECEIVING_DEVICES}
            AND m.chat_id = $1
            AND EXISTS (SELECT 1 FROM chat_members me
                         WHERE me.chat_id = $1 AND me.user_id = $2 AND me.left_at IS NULL)
            AND NOT EXISTS (
                  SELECT 1 FROM chats c
                    JOIN chat_members o ON o.chat_id = c.id AND o.user_id <> $2
                   WHERE c.id = $1 AND c.kind = 'direct'
                     AND (NOT ${CONNECTED('$2', 'o.user_id')} OR EXISTS (
                           SELECT 1 FROM user_blocks b
                            WHERE (b.blocker_id = $2 AND b.blocked_id = o.user_id)
                               OR (b.blocker_id = o.user_id AND b.blocked_id = $2))))`,
        [chatId, due.user],
      );
      if (!rows.length) continue;
      const devices = rows.map((row) => row.id);
      await this.pool.query(
        `INSERT INTO message_envelopes
           (chat_id, sender_device_id, recipient_device_id, client_message_id,
            protocol_version, kind, ciphertext, notifies)
         SELECT $1, $2, recipient, $3, 1, 'due', $4, $6 FROM unnest($5::uuid[]) AS recipient`,
        [
          chatId,
          due.device,
          randomUUID(),
          Buffer.from(`${due.id}|${due.runs}|${due.at.toISOString()}`),
          devices,
          due.kind === 'chat',
        ],
      );
      woken.push(...devices);
      const others = rows.filter((row) => !row.mine).map((row) => row.id);
      this.push.later({
        kind: due.kind === 'chat' ? 'message' : 'status',
        chatId,
        from: due.user,
        devices: others,
      });
    }
    await this.arrivals.wake(woken);
  }

  /** Forgets what left long ago, and its files' exceptional life. */
  async tidy(): Promise<void> {
    await this.pool.query(
      `DELETE FROM scheduled_sends WHERE next_at IS NULL AND created_at < now() - ${KEPT}
          AND NOT EXISTS (SELECT 1 FROM message_envelopes e
                           WHERE e.kind = 'due' AND e.expires_at > now()
                             AND e.chat_id = ANY(chat_ids))`,
    );
  }

  /** Writes down when the next one is due, for the clock that releases. */
  private async mark(): Promise<string | null> {
    const { rows } = await this.pool.query<{ next: Date | null }>(
      'SELECT min(next_at) AS next FROM scheduled_sends',
    );
    const next = rows[0]?.next ?? null;
    try {
      await this.storage?.put(NEXT_KEY, Buffer.from(next ? String(next.getTime()) : 'none'));
    } catch {
      // The clock keeps its last value; the daily maintenance catches up.
    }
    return next?.toISOString() ?? null;
  }
}
