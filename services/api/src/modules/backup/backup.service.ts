import {
  Inject,
  Injectable,
  PayloadTooLargeException,
  ServiceUnavailableException,
} from '@nestjs/common';
import { createCipheriv, createDecipheriv, createHmac, randomBytes, randomUUID } from 'node:crypto';
import type pg from 'pg';
import { ENV, type Env } from '../../config/env.js';
import { PG_POOL } from '../../database/pg-pool.token.js';
import { MEDIA_STORE, type MediaStore } from '../media/media-store.js';
import { MAX_BACKUP_BYTES, type Backup } from './dto.js';

/** The copies of the history: the sealed one, and the key of the phone's. */
@Injectable()
export class BackupService {
  constructor(
    @Inject(PG_POOL) private readonly pool: pg.Pool,
    @Inject(ENV) private readonly env: Env,
    @Inject(MEDIA_STORE) private readonly store: MediaStore | null,
  ) {}

  /**
   * The key of the copy the phone keeps among its own files, made at the first
   * request. It comes back to whoever signs in to this account.
   */
  async copyKey(userId: string): Promise<string> {
    if (!this.env.PIN_PEPPER) throw new ServiceUnavailableException();
    // Not the secret itself: one derived from it, for this use alone.
    const secret = createHmac('sha256', this.env.PIN_PEPPER).update('gudvib-local-copy').digest();
    const read = () =>
      this.pool.query<{ sealed: Buffer }>(
        `SELECT encrypted_payload AS sealed FROM account_recovery_options
          WHERE user_id = $1 AND method = 'local_copy_key'`,
        [userId],
      );
    let { rows } = await read();
    if (!rows[0]) {
      const iv = randomBytes(12);
      const cipher = createCipheriv('aes-256-gcm', secret, iv).setAAD(Buffer.from(userId));
      const sealed = Buffer.concat([iv, cipher.update(randomBytes(32)), cipher.final()]);
      // Asked twice at once: the first one stays.
      await this.pool.query(
        `INSERT INTO account_recovery_options (user_id, method, encrypted_payload)
         VALUES ($1, 'local_copy_key', $2) ON CONFLICT (user_id, method) DO NOTHING`,
        [userId, Buffer.concat([sealed, cipher.getAuthTag()])],
      );
      ({ rows } = await read());
    }
    const sealed = rows[0]!.sealed;
    const open = createDecipheriv('aes-256-gcm', secret, sealed.subarray(0, 12))
      .setAAD(Buffer.from(userId))
      .setAuthTag(sealed.subarray(-16));
    return Buffer.concat([open.update(sealed.subarray(12, -16)), open.final()]).toString('base64');
  }

  async read(userId: string): Promise<Backup> {
    const { rows } = await this.pool.query<{
      key: string | null;
      payload: Buffer | null;
      at: Date;
    }>(
      `SELECT object_key AS key, encrypted_payload AS payload, updated_at AS at
         FROM account_recovery_options
        WHERE user_id = $1 AND method = 'encrypted_backup'`,
      [userId],
    );
    const row = rows[0];
    // A backup made before the file store is still in the database.
    const bytes = row && (row.key ? await this.files().get(row.key) : row.payload);
    return row && bytes
      ? { payload: bytes.toString('base64'), updatedAt: row.at.toISOString() }
      : { payload: null, updatedAt: null };
  }

  async write(userId: string, payload: string): Promise<void> {
    const bytes = Buffer.from(payload, 'base64');
    if (bytes.length > MAX_BACKUP_BYTES) throw new PayloadTooLargeException();
    const store = this.files();
    // The same place for each account, written over.
    const { rows } = await this.pool.query<{ key: string }>(
      `INSERT INTO account_recovery_options (user_id, method, object_key)
       VALUES ($1, 'encrypted_backup', $2)
       ON CONFLICT (user_id, method) DO UPDATE
         SET object_key = coalesce(account_recovery_options.object_key, $2),
             updated_at = now(),
             encrypted_payload = NULL
       RETURNING object_key AS key`,
      [userId, randomUUID()],
    );
    await store.put(rows[0]!.key, bytes);
  }

  async remove(userId: string): Promise<void> {
    const { rows } = await this.pool.query<{ key: string | null }>(
      `DELETE FROM account_recovery_options WHERE user_id = $1 AND method = 'encrypted_backup'
       RETURNING object_key AS key`,
      [userId],
    );
    if (rows[0]?.key) await this.store?.remove(rows[0].key);
  }

  private files(): MediaStore {
    if (!this.store) throw new ServiceUnavailableException({ reason: 'media_off' });
    return this.store;
  }
}
