import { Inject, Injectable, PayloadTooLargeException } from '@nestjs/common';
import type pg from 'pg';
import { PG_POOL } from '../../database/pg-pool.token.js';
import type { Backup } from './dto.js';

/** One sealed copy of the history per account. */
@Injectable()
export class BackupService {
  constructor(@Inject(PG_POOL) private readonly pool: pg.Pool) {}

  async read(userId: string): Promise<Backup> {
    const { rows } = await this.pool.query<{ payload: Buffer; at: Date }>(
      `SELECT encrypted_payload AS payload, updated_at AS at FROM account_recovery_options
        WHERE user_id = $1 AND method = 'encrypted_backup' AND encrypted_payload IS NOT NULL`,
      [userId],
    );
    const row = rows[0];
    return row
      ? { payload: row.payload.toString('base64'), updatedAt: row.at.toISOString() }
      : { payload: null, updatedAt: null };
  }

  async write(userId: string, payload: string): Promise<void> {
    const bytes = Buffer.from(payload, 'base64');
    if (bytes.length > 1024 * 1024) throw new PayloadTooLargeException();
    await this.pool.query(
      `INSERT INTO account_recovery_options (user_id, method, encrypted_payload)
       VALUES ($1, 'encrypted_backup', $2)
       ON CONFLICT (user_id, method) DO UPDATE SET encrypted_payload = $2`,
      [userId, bytes],
    );
  }

  async remove(userId: string): Promise<void> {
    await this.pool.query(
      `DELETE FROM account_recovery_options WHERE user_id = $1 AND method = 'encrypted_backup'`,
      [userId],
    );
  }
}
