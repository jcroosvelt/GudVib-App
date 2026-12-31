import { randomUUID } from 'node:crypto';
import {
  BadRequestException,
  ConflictException,
  Inject,
  Injectable,
  Logger,
  NotFoundException,
  PayloadTooLargeException,
  ServiceUnavailableException,
  type OnApplicationBootstrap,
  type OnModuleDestroy,
} from '@nestjs/common';
import type pg from 'pg';
import { ENV, type Env } from '../../config/env.js';
import { PG_POOL } from '../../database/pg-pool.token.js';
import type {
  CompleteUploadBody,
  CreateUploadBody,
  Download,
  PartLink,
  Parts,
  Upload,
} from './dto.js';
import { RECEIVING_DEVICES } from '../chats/devices.sql.js';
import { MEDIA_STORE, PART_BYTES, type MediaStore } from './media-store.js';
import { isPremium } from '../premium/premium.sql.js';

/**
 * A status lives one day. A file of a conversation goes two days after every
 * device has it, after ten days at most. A file for a publication waits one day
 * to be published.
 */
const KEEP_SECONDS = { status: 86_400, message: 864_000, post: 86_400 };

/** How long a file of a conversation stays once everyone has it. */
const RECEIVED_SECONDS = 172_800;

/** A Premium status may stay a week, and its largest file is larger. */
const PREMIUM_STATUS_SECONDS = 604_800;
const PREMIUM_MAX_BYTES = 262_144_000;

/** How long the file of a publication stays; devices that opened it keep it. */
export const PUBLISHED_SECONDS = 3_888_000;

const NOBODY_WAITED_FOR = `NOT EXISTS (
  SELECT 1 FROM attachment_deliveries w WHERE w.object_key = u.object_key)`;

/** Encryption adds a tag of 16 bytes to each block of 1 MiB. */
const sealedSize = (bytes: number) => bytes + Math.ceil(bytes / 1_048_576) * 16;

/** The size of part [number] of a file of [size] bytes; none past the end. */
const partSize = (size: number, number: number) =>
  number < 1 ? 0 : Math.min(PART_BYTES, size - (number - 1) * PART_BYTES);

/** Uploads one account may have in progress. */
const MAX_PENDING = 20;

@Injectable()
export class MediaService implements OnApplicationBootstrap, OnModuleDestroy {
  private readonly logger = new Logger(MediaService.name);
  private timer?: NodeJS.Timeout;

  constructor(
    @Inject(PG_POOL) private readonly pool: pg.Pool,
    @Inject(ENV) private readonly env: Env,
    @Inject(MEDIA_STORE) private readonly store: MediaStore | null,
  ) {}

  onApplicationBootstrap(): void {
    if (this.env.PURGE_INTERVAL_SECONDS === 0) return;
    this.timer = setInterval(() => {
      this.sweep().catch((error: Error) => this.logger.warn(`Sweep failed: ${error.name}`));
    }, this.env.PURGE_INTERVAL_SECONDS * 1000);
    this.timer.unref();
  }

  onModuleDestroy(): void {
    clearInterval(this.timer);
  }

  private get storage(): MediaStore {
    if (!this.store) throw new ServiceUnavailableException({ reason: 'media_off' });
    return this.store;
  }

  async create(userId: string, body: CreateUploadBody): Promise<Upload> {
    const storage = this.storage;
    const premium = await isPremium(this.pool, userId);
    const max = premium ? PREMIUM_MAX_BYTES : this.env.MEDIA_MAX_BYTES;
    if (body.byteSize > sealedSize(max)) throw new PayloadTooLargeException();
    const keep =
      premium && body.purpose === 'status' ? PREMIUM_STATUS_SECONDS : KEEP_SECONDS[body.purpose];
    const { rows: pending } = await this.pool.query<{ n: number }>(
      `SELECT count(*)::int AS n FROM attachment_uploads
        WHERE user_id = $1 AND status = 'pending' AND expires_at > now()`,
      [userId],
    );
    if (pending[0]!.n >= MAX_PENDING) throw new ConflictException();
    const id = randomUUID();
    await this.pool.query(
      `INSERT INTO attachment_uploads (id, user_id, object_key, byte_size, keep_seconds)
       VALUES ($1, $2, $3, $4, $5)`,
      [id, userId, id, body.byteSize, keep],
    );
    if (body.resumable && body.byteSize > PART_BYTES) {
      try {
        const upload = await storage.multipart.start(id);
        // Time to come back after a long cut.
        await this.pool.query(
          `UPDATE attachment_uploads
              SET multipart_id = $2, expires_at = now() + interval '1 day'
            WHERE id = $1`,
          [id, upload],
        );
        return { id, url: '', partSize: PART_BYTES };
      } catch (error) {
        // Sent in one piece, as before.
        this.logger.warn(`Parts unavailable: ${(error as Error).name}`);
      }
    }
    return { id, url: await storage.uploadUrl(id, body.byteSize) };
  }

  private async resumable(userId: string, id: string) {
    const { rows } = await this.pool.query<{ byte_size: string; multipart_id: string | null }>(
      `SELECT byte_size, multipart_id FROM attachment_uploads
        WHERE id = $1 AND user_id = $2 AND status <> 'aborted' AND expires_at > now()`,
      [id, userId],
    );
    if (!rows[0]) throw new NotFoundException();
    return { size: Number(rows[0].byte_size), upload: rows[0].multipart_id };
  }

  /** Where a large upload stands, to send only what is missing. */
  async parts(userId: string, id: string): Promise<Parts> {
    const storage = this.storage;
    const { size, upload } = await this.resumable(userId, id);
    if ((await storage.size(id)) === size) {
      return { done: [], partSize: PART_BYTES, complete: true };
    }
    if (!upload) throw new NotFoundException();
    const parts = await storage.multipart.parts(id, upload);
    const done = parts.filter((p) => p.size === partSize(size, p.number)).map((p) => p.number);
    return { done, partSize: PART_BYTES, complete: false };
  }

  async part(userId: string, id: string, number: number): Promise<PartLink> {
    const storage = this.storage;
    const { size, upload } = await this.resumable(userId, id);
    const length = partSize(size, number);
    if (!upload || length <= 0) throw new NotFoundException();
    await this.pool.query(
      `UPDATE attachment_uploads SET expires_at = now() + interval '1 day'
        WHERE id = $1 AND status = 'pending'`,
      [id],
    );
    return { url: await storage.multipart.partUrl(id, upload, number, length) };
  }

  /** Puts the parts together, once they are all in. */
  private async assemble(id: string, size: number, upload: string): Promise<void> {
    const parts = (await this.storage.multipart.parts(id, upload)).sort(
      (a, b) => a.number - b.number,
    );
    const whole =
      parts.length === Math.ceil(size / PART_BYTES) &&
      parts.every((p, at) => p.number === at + 1 && p.size === partSize(size, p.number));
    if (whole) await this.storage.multipart.finish(id, upload, parts);
  }

  /** The file is in: share it with the conversations that will carry its key. */
  async complete(
    userId: string,
    deviceId: string,
    id: string,
    body: CompleteUploadBody,
  ): Promise<void> {
    const storage = this.storage;
    const { rows } = await this.pool.query<{
      byte_size: string;
      keep_seconds: number;
      status: string;
      multipart_id: string | null;
    }>(
      `SELECT byte_size, keep_seconds, status, multipart_id FROM attachment_uploads
        WHERE id = $1 AND user_id = $2 AND status <> 'aborted' AND expires_at > now()`,
      [id, userId],
    );
    const upload = rows[0];
    if (!upload) throw new NotFoundException();
    if (upload.multipart_id && (await storage.size(id)) === null) {
      await this.assemble(id, Number(upload.byte_size), upload.multipart_id);
    }
    if ((await storage.size(id)) !== Number(upload.byte_size)) {
      throw new BadRequestException({ reason: 'incomplete' });
    }
    const chatIds = [...new Set(body.chatIds)];
    // Without a conversation, only a publication can make it readable.
    const { rowCount } = await this.pool.query(
      'SELECT 1 FROM chat_members WHERE user_id = $1 AND chat_id = ANY($2) AND left_at IS NULL',
      [userId, chatIds],
    );
    if (rowCount !== chatIds.length) throw new NotFoundException();
    await this.pool.query(
      `INSERT INTO message_attachments
         (chat_id, uploader_id, object_key, byte_size, digest_sha256, expires_at)
       SELECT chat, $2, $3, $4, $5, now() + make_interval(secs => $6)
         FROM unnest($1::uuid[]) AS chat
       ON CONFLICT (object_key, chat_id) DO NOTHING`,
      [
        chatIds,
        userId,
        id,
        upload.byte_size,
        Buffer.from(body.digest, 'base64'),
        upload.keep_seconds,
      ],
    );
    if (upload.status === 'pending' && upload.keep_seconds === KEEP_SECONDS.message) {
      await this.pool.query(
        `WITH waited AS (
           INSERT INTO attachment_deliveries (object_key, device_id)
           SELECT DISTINCT $1, d.id ${RECEIVING_DEVICES}
              AND m.chat_id = ANY($2) AND d.id <> $3
           ON CONFLICT DO NOTHING
           RETURNING 1)
         UPDATE attachment_uploads SET awaiting_devices = true
          WHERE object_key = $1 AND EXISTS (SELECT 1 FROM waited)`,
        [id, chatIds, deviceId],
      );
    }
    await this.pool.query(
      `UPDATE attachment_uploads
          SET status = 'completed', expires_at = now() + make_interval(secs => keep_seconds)
        WHERE id = $1 AND status = 'pending'`,
      [id],
    );
  }

  /** Only for the uploader and the members of a conversation it was shared with. */
  async download(userId: string, id: string): Promise<Download> {
    const storage = this.storage;
    const { rows } = await this.pool.query<{ byte_size: string }>(
      `SELECT u.byte_size FROM attachment_uploads u
        WHERE u.id = $1 AND u.status = 'completed' AND u.expires_at > now()
          AND NOT EXISTS (
                SELECT 1 FROM message_capsules t WHERE t.media_id = u.id AND t.unlock_at > now())
          AND (u.user_id = $2 OR EXISTS (
                SELECT 1 FROM message_attachments a
                  JOIN chat_members m ON m.chat_id = a.chat_id AND m.left_at IS NULL
                 WHERE a.object_key = u.object_key AND a.expires_at > now() AND m.user_id = $2)
            OR EXISTS (
                SELECT 1 FROM channel_posts p
                  JOIN channels c ON c.id = p.channel_id AND NOT c.suspended
                 WHERE p.media_id = u.id
                   AND (NOT c.adult OR EXISTS (
                         SELECT 1 FROM user_details d
                          WHERE d.user_id = $2
                            AND d.birth_date <= current_date - interval '18 years'))
                   AND NOT EXISTS (
                         SELECT 1 FROM channel_members x
                          WHERE x.channel_id = c.id AND x.user_id = $2 AND x.role = 'banned')
                   AND (p.publish_at <= now() OR EXISTS (
                         SELECT 1 FROM channel_members s
                          WHERE s.channel_id = c.id AND s.user_id = $2
                            AND s.role IN ('owner', 'admin')))))`,
      [id, userId],
    );
    if (!rows[0]) throw new NotFoundException();
    return { url: await storage.downloadUrl(id), byteSize: Number(rows[0].byte_size) };
  }

  /** This device has the file. After the last one waited for, it stays two days. */
  async received(deviceId: string, id: string): Promise<void> {
    const { rowCount } = await this.pool.query(
      'DELETE FROM attachment_deliveries WHERE object_key = $1 AND device_id = $2',
      [id, deviceId],
    );
    if (!rowCount) return;
    await this.pool.query(
      `WITH done AS (
         UPDATE attachment_uploads u
            SET expires_at = least(u.expires_at, now() + make_interval(secs => $2))
          WHERE u.object_key = $1 AND u.awaiting_devices AND ${NOBODY_WAITED_FOR}
         RETURNING u.object_key, u.expires_at)
       UPDATE message_attachments a SET expires_at = done.expires_at
         FROM done WHERE a.object_key = done.object_key`,
      [id, RECEIVED_SECONDS],
    );
  }

  /** Takes back a file of one's own, for everyone. */
  async remove(userId: string, id: string): Promise<void> {
    const storage = this.storage;
    const { rows } = await this.pool.query(
      'SELECT 1 FROM attachment_uploads WHERE id = $1 AND user_id = $2',
      [id, userId],
    );
    if (!rows[0]) throw new NotFoundException();
    await storage.remove(id);
    await this.forget(id);
  }

  /** Every file this account sent, before the account goes. */
  async eraseOf(userId: string): Promise<void> {
    const { rows } = await this.pool.query<{ object_key: string }>(
      'SELECT object_key FROM attachment_uploads WHERE user_id = $1',
      [userId],
    );
    for (const { object_key: key } of rows) {
      await this.store?.remove(key);
      await this.forget(key);
    }
  }

  /** Erases the files whose time is over, then their trace. */
  async sweep(): Promise<number> {
    const { rows } = await this.pool.query<{ object_key: string }>(
      // And the files whose publication was deleted.
      `SELECT object_key FROM attachment_uploads u
        WHERE expires_at <= now()
           OR (keep_seconds = $1
               AND NOT EXISTS (SELECT 1 FROM channel_posts p WHERE p.media_id = u.id))
        LIMIT 500`,
      [PUBLISHED_SECONDS],
    );
    for (const { object_key: key } of rows) {
      // Without a storage there is no file to erase.
      await this.store?.remove(key);
      await this.forget(key);
    }
    return rows.length;
  }

  private async forget(key: string): Promise<void> {
    await this.pool.query('DELETE FROM message_attachments WHERE object_key = $1', [key]);
    await this.pool.query('DELETE FROM attachment_uploads WHERE object_key = $1', [key]);
  }
}
