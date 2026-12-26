import {
  BadRequestException,
  ConflictException,
  ForbiddenException,
  Inject,
  Injectable,
} from '@nestjs/common';
import type pg from 'pg';
import { PG_POOL } from '../../database/pg-pool.token.js';
import { DirectoryService } from '../profile/directory.service.js';
import { normalizeUsername } from '../auth/username.js';
import type { ClaimedKeyPackage, KeyStatus, PublishKeysBody } from './dto.js';

/** Shorter than the lifetime MLS gives a key package. */
const LIFETIME_DAYS = 60;
const MAX_STORED = 100;

const identity = (userId: string, deviceId: string) => `${userId}:${deviceId}`;

/** Public key material only: private keys never leave a device. */
@Injectable()
export class KeysService {
  constructor(
    @Inject(PG_POOL) private readonly pool: pg.Pool,
    @Inject(DirectoryService) private readonly directory: DirectoryService,
  ) {}

  async status(userId: string, deviceId: string, db: pg.Pool | pg.PoolClient = this.pool) {
    const { rows } = await db.query<Omit<KeyStatus, 'identity'>>(
      `SELECT d.identity_public_key IS NOT NULL AS published,
              count(b.id) FILTER (WHERE b.kind = 'key_package')::int AS available,
              count(b.id) FILTER (WHERE b.kind = 'last_resort_prekey') > 0 AS "hasLastResort"
         FROM user_devices d
         LEFT JOIN device_key_bundles b
           ON b.device_id = d.id AND b.consumed_at IS NULL AND b.expires_at > now()
        WHERE d.id = $1 AND d.user_id = $2
        GROUP BY d.id`,
      [deviceId, userId],
    );
    return { identity: identity(userId, deviceId), ...rows[0]! };
  }

  async publish(userId: string, deviceId: string, body: PublishKeysBody): Promise<KeyStatus> {
    const key = Buffer.from(body.identityKey, 'base64');
    if (key.length !== 32) throw new BadRequestException();
    const db = await this.pool.connect();
    try {
      await db.query('BEGIN');
      // Also serialises concurrent uploads of this device.
      const { rows } = await db.query<{ key: Buffer | null }>(
        `SELECT identity_public_key AS key FROM user_devices
          WHERE id = $1 AND user_id = $2 AND status <> 'revoked' FOR UPDATE`,
        [deviceId, userId],
      );
      if (!rows[0]) throw new ForbiddenException();
      // A changed key would let a stolen session impersonate the device.
      if (rows[0].key && !rows[0].key.equals(key)) throw new ConflictException();
      if (!rows[0].key) {
        await db.query('UPDATE user_devices SET identity_public_key = $2 WHERE id = $1', [
          deviceId,
          key,
        ]);
      }
      await db.query(
        `DELETE FROM device_key_bundles
          WHERE device_id = $1 AND (consumed_at IS NOT NULL OR expires_at <= now())`,
        [deviceId],
      );
      const stored = await this.status(userId, deviceId, db);
      if (stored.available + body.keyPackages.length > MAX_STORED) throw new BadRequestException();
      for (const data of body.keyPackages) await this.insert(db, deviceId, 'key_package', data);
      if (body.lastResort) {
        await db.query(
          `DELETE FROM device_key_bundles WHERE device_id = $1 AND kind = 'last_resort_prekey'`,
          [deviceId],
        );
        await this.insert(db, deviceId, 'last_resort_prekey', body.lastResort);
      }
      const status = await this.status(userId, deviceId, db);
      await db.query('COMMIT');
      return status;
    } catch (error) {
      await db.query('ROLLBACK');
      throw error;
    } finally {
      db.release();
    }
  }

  /**
   * One key package for each signed-in device of an account, to add them to a
   * conversation. One's own username gives the other devices.
   */
  async claim(userId: string, deviceId: string, username: string): Promise<ClaimedKeyPackage[]> {
    const owner = await this.contactable(userId, username);
    const { rows: devices } = await this.pool.query<{ id: string; key: Buffer }>(
      `SELECT d.id, d.identity_public_key AS key FROM user_devices d
        WHERE d.user_id = $1 AND d.id <> $2 AND d.status <> 'revoked'
          AND d.identity_public_key IS NOT NULL
          AND EXISTS (SELECT 1 FROM device_sessions s
                       WHERE s.device_id = d.id AND s.revoked_at IS NULL
                         AND s.expires_at > now())
        ORDER BY d.created_at`,
      [owner, deviceId],
    );
    const claimed: ClaimedKeyPackage[] = [];
    for (const device of devices) {
      const data = await this.take(device.id);
      if (data) {
        claimed.push({
          identity: identity(owner, device.id),
          signatureKey: device.key.toString('base64'),
          data: data.toString('base64'),
        });
      }
    }
    return claimed;
  }

  /** The account behind a username, if this account may write to it. */
  async contactable(userId: string, username: string): Promise<string> {
    const found = await this.reach(userId, username);
    if (!found.direct) throw new ForbiddenException();
    return found.userId;
  }

  /**
   * The account behind a username, and whether it may be written to or added
   * straight away (`direct`), or only invited.
   */
  async reach(userId: string, username: string): Promise<{ userId: string; direct: boolean }> {
    const name = normalizeUsername(username);
    const own = await this.pool.query(
      'SELECT 1 FROM user_profiles WHERE user_id = $1 AND username_normalized = $2',
      [userId, name],
    );
    if (own.rowCount) return { userId, direct: true };
    // Hidden, blocked and unknown accounts: 404, as in the directory.
    await this.directory.find(userId, name);
    const { rows } = await this.pool.query<{ user_id: string; audience: string }>(
      `SELECT p.user_id, COALESCE(s.invitable_by, 'everyone') AS audience
         FROM user_profiles p
         LEFT JOIN user_privacy_settings s ON s.user_id = p.user_id
        WHERE p.username_normalized = $1`,
      [name],
    );
    if (!rows[0] || rows[0].audience === 'nobody') throw new ForbiddenException();
    return { userId: rows[0].user_id, direct: rows[0].audience === 'everyone' };
  }

  async take(deviceId: string): Promise<Buffer | undefined> {
    const single = await this.pool.query<{ data: Buffer }>(
      `UPDATE device_key_bundles SET consumed_at = now()
        WHERE id = (SELECT id FROM device_key_bundles
                     WHERE device_id = $1 AND kind = 'key_package'
                       AND consumed_at IS NULL AND expires_at > now()
                     ORDER BY key_id LIMIT 1 FOR UPDATE SKIP LOCKED)
        RETURNING public_data AS data`,
      [deviceId],
    );
    if (single.rows[0]) return single.rows[0].data;
    const fallback = await this.pool.query<{ data: Buffer }>(
      `SELECT public_data AS data FROM device_key_bundles
        WHERE device_id = $1 AND kind = 'last_resort_prekey' AND expires_at > now()`,
      [deviceId],
    );
    return fallback.rows[0]?.data;
  }

  private async insert(db: pg.PoolClient, deviceId: string, kind: string, data: string) {
    await db.query(
      `INSERT INTO device_key_bundles (device_id, kind, key_id, public_data, expires_at)
       SELECT $1, $2::text, COALESCE(max(key_id) + 1, 0), $3, now() + make_interval(days => $4)
         FROM device_key_bundles WHERE device_id = $1 AND kind = $2::text`,
      [deviceId, kind, Buffer.from(data, 'base64'), LIFETIME_DAYS],
    );
  }
}
