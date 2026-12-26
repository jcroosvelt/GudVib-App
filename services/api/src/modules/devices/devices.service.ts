import { ConflictException, Inject, Injectable, NotFoundException } from '@nestjs/common';
import type pg from 'pg';
import { PG_POOL } from '../../database/pg-pool.token.js';
import type { Device, SecurityEvent } from './dto.js';

/** Revokes every device of `$1` matched by the condition, and its sessions. */
const revokeWhere = (condition: string) => `
  WITH gone AS (
    UPDATE user_devices SET status = 'revoked', revoked_at = now(), updated_at = now()
     WHERE user_id = $1 AND status <> 'revoked' AND ${condition}
    RETURNING id
  ), ended AS (
    UPDATE device_sessions SET revoked_at = now()
     WHERE device_id IN (SELECT id FROM gone) AND revoked_at IS NULL
  )
  INSERT INTO security_events (user_id, event_code)
  SELECT $1, 'device.revoked' FROM gone`;

@Injectable()
export class DevicesService {
  constructor(@Inject(PG_POOL) private readonly pool: pg.Pool) {}

  /** Devices that are signed in. */
  async list(userId: string, currentId: string): Promise<Device[]> {
    const { rows } = await this.pool.query<Device>(
      `SELECT d.id, d.platform, d.id = $2 AS current,
              to_char(d.created_at, 'YYYY-MM-DD') AS "addedOn",
              to_char(d.last_active_on, 'YYYY-MM-DD') AS "lastActiveOn"
         FROM user_devices d
        WHERE d.user_id = $1 AND d.status <> 'revoked'
          AND EXISTS (SELECT 1 FROM device_sessions s
                       WHERE s.device_id = d.id AND s.revoked_at IS NULL
                         AND s.expires_at > now())
        ORDER BY current DESC, d.last_active_on DESC NULLS LAST, d.created_at DESC`,
      [userId, currentId],
    );
    return rows;
  }

  async revoke(userId: string, currentId: string, deviceId: string): Promise<void> {
    // Leaving the current device is what signing out does.
    if (deviceId === currentId) throw new ConflictException();
    const { rowCount } = await this.pool.query(revokeWhere('id = $2'), [userId, deviceId]);
    if (!rowCount) throw new NotFoundException();
  }

  async revokeOthers(userId: string, currentId: string): Promise<void> {
    await this.pool.query(revokeWhere('id <> $2'), [userId, currentId]);
  }

  async events(userId: string): Promise<SecurityEvent[]> {
    const { rows } = await this.pool.query<{ code: string; at: Date }>(
      `SELECT event_code AS code, created_at AS at FROM security_events
        WHERE user_id = $1 AND expires_at > now()
        ORDER BY created_at DESC LIMIT 50`,
      [userId],
    );
    return rows.map((row) => ({ code: row.code, at: row.at.toISOString() }));
  }
}
