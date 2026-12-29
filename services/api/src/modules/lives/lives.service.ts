import {
  ForbiddenException,
  Inject,
  Injectable,
  NotFoundException,
  ServiceUnavailableException,
} from '@nestjs/common';
import { AccessToken } from 'livekit-server-sdk';
import type pg from 'pg';
import { ENV, type Env } from '../../config/env.js';
import { PG_POOL } from '../../database/pg-pool.token.js';
import type { AccessClaims } from '../auth/token.service.js';
import { MEDIA_ROOMS, type MediaRooms } from '../meetings/media-rooms.js';
import { CONNECTED } from '../profile/connections.js';
import { PushService } from '../push/push.service.js';
import type { LiveAccess, LiveList, LiveSummary } from './dto.js';
import { platformSettings } from '../admin/platform.js';
import { isPremium } from '../premium/premium.sql.js';

const TOKEN_TTL = '10m';
/** A broadcasting device silent for this long is gone. */
export const SILENCE_SECONDS = 90;

const ALIVE = `l.seen_at > now() - interval '${SILENCE_SECONDS} seconds' AND l.expires_at > now()`;

const UNBLOCKED = (a: string, b: string) => `NOT EXISTS (
  SELECT 1 FROM user_blocks x
   WHERE (x.blocker_id = ${a} AND x.blocked_id = ${b})
      OR (x.blocker_id = ${b} AND x.blocked_id = ${a}))`;

@Injectable()
export class LivesService {
  constructor(
    @Inject(PG_POOL) private readonly pool: pg.Pool,
    @Inject(ENV) private readonly env: Env,
    @Inject(MEDIA_ROOMS) private readonly rooms: MediaRooms,
    @Inject(PushService) private readonly push: PushService,
  ) {}

  private server() {
    const { LIVEKIT_URL: url, LIVEKIT_API_KEY: key, LIVEKIT_API_SECRET: secret } = this.env;
    if (!this.env.COMMUNICATION_MODULES.includes('lives') || !url || !key || !secret) {
      throw new ServiceUnavailableException('lives are off');
    }
    return { url, key, secret };
  }

  /** The right for one device to enter one broadcast; only its author sends
   * sound and picture, until it invites someone up. */
  private async access(auth: AccessClaims, id: string, host: boolean): Promise<LiveAccess> {
    const server = this.server();
    const { rows } = await this.pool.query<{ name: string }>(
      'SELECT username_normalized AS name FROM user_profiles WHERE user_id = $1',
      [auth.userId],
    );
    const token = new AccessToken(server.key, server.secret, {
      identity: auth.deviceId,
      name: rows[0]?.name ?? '',
      // Tells the others who leads: nobody can change it from their device.
      metadata: host ? 'host' : '',
      ttl: TOKEN_TTL,
    });
    token.addGrant({
      room: id,
      roomJoin: true,
      canPublish: host,
      canSubscribe: true,
      // Comments and hearts, encrypted like the sound and the picture.
      canPublishData: true,
    });
    return { id, url: server.url, token: await token.toJwt() };
  }

  /** One broadcast per account: a new one ends the previous. Going on air is
   * for subscribers; watching and being invited up are for everyone. */
  async start(auth: AccessClaims, video: boolean): Promise<LiveAccess> {
    this.server();
    if (!(await platformSettings(this.pool)).livesEnabled) {
      throw new ServiceUnavailableException({ reason: 'lives_off' });
    }
    if (!(await isPremium(this.pool, auth.userId))) {
      throw new ForbiddenException({ reason: 'premium_required' });
    }
    const previous = await this.pool.query<{ id: string }>(
      'DELETE FROM lives WHERE host_id = $1 RETURNING id',
      [auth.userId],
    );
    await Promise.all(previous.rows.map((row) => this.rooms.close(row.id)));
    const created = await this.pool.query<{ id: string }>(
      'INSERT INTO lives (host_id, device_id, video) VALUES ($1, $2, $3) RETURNING id',
      [auth.userId, auth.deviceId, video],
    );
    return this.access(auth, created.rows[0]!.id, true);
  }

  /** Lets these connections in, and tells their closed phones. */
  async announce(auth: AccessClaims, id: string, userIds: string[]): Promise<void> {
    this.server();
    const { rows } = await this.pool.query<{ fresh: string[] }>(
      `WITH live AS (
         SELECT l.id, l.audience FROM lives l
          WHERE l.id = $1 AND l.host_id = $2 AND l.device_id = $3 AND ${ALIVE}
          FOR UPDATE),
       fresh AS (
         SELECT DISTINCT t.u FROM unnest($4::uuid[]) AS t(u), live
          WHERE t.u <> $2 AND NOT t.u = ANY(live.audience)
            AND ${CONNECTED('$2::uuid', 't.u')} AND ${UNBLOCKED('$2::uuid', 't.u')}),
       kept AS (
         UPDATE lives SET audience = lives.audience || ARRAY(SELECT u FROM fresh)
           FROM live WHERE lives.id = live.id)
       SELECT ARRAY(SELECT u FROM fresh)::text[] AS fresh FROM live`,
      [id, auth.userId, auth.deviceId, userIds],
    );
    if (!rows[0]) throw new NotFoundException();
    if (rows[0].fresh.length) {
      this.push.later({ kind: 'live', from: auth.userId, users: rows[0].fresh });
    }
  }

  /** The broadcasting device says it is still there. */
  async ping(auth: AccessClaims, id: string): Promise<void> {
    const { rowCount } = await this.pool.query(
      `UPDATE lives l SET seen_at = now()
        WHERE l.id = $1 AND l.host_id = $2 AND l.device_id = $3 AND ${ALIVE}`,
      [id, auth.userId, auth.deviceId],
    );
    if (!rowCount) throw new NotFoundException();
  }

  /** Those one was told about, still on air. */
  private async onAir(userId: string, id?: string): Promise<LiveSummary[]> {
    const { rows } = await this.pool.query<LiveSummary>(
      `SELECT l.id, l.host_id AS "hostId", l.video, l.created_at AS "startedAt"
         FROM lives l
        WHERE l.audience @> ARRAY[$1::uuid] AND ${ALIVE}
          AND ($2::uuid IS NULL OR l.id = $2)
          AND ${CONNECTED('$1::uuid', 'l.host_id')} AND ${UNBLOCKED('$1::uuid', 'l.host_id')}
        ORDER BY l.created_at DESC
        LIMIT 100`,
      [userId, id ?? null],
    );
    return rows;
  }

  async list(userId: string): Promise<LiveList> {
    return { lives: await this.onAir(userId) };
  }

  async watch(auth: AccessClaims, id: string): Promise<LiveAccess> {
    this.server();
    // Not told, ended, or blocked since: a broadcast that does not exist.
    if (!(await this.onAir(auth.userId, id)).length) throw new NotFoundException();
    return this.access(auth, id, false);
  }

  /** The host brings someone who asked onto the stage, or takes them off. */
  async stage(auth: AccessClaims, id: string, identity: string, on: boolean): Promise<void> {
    this.server();
    const { rowCount } = await this.pool.query(
      `SELECT 1 FROM lives l
        WHERE l.id = $1 AND l.host_id = $2 AND l.device_id = $3 AND ${ALIVE}`,
      [id, auth.userId, auth.deviceId],
    );
    // The host's own rights do not change.
    if (!rowCount || identity === auth.deviceId) throw new NotFoundException();
    await this.rooms.publish(id, identity, on);
  }

  /** Ends it for everyone. */
  async end(userId: string, id: string): Promise<void> {
    this.server();
    const { rowCount } = await this.pool.query('DELETE FROM lives WHERE id = $1 AND host_id = $2', [
      id,
      userId,
    ]);
    if (!rowCount) throw new NotFoundException();
    await this.rooms.close(id);
  }
}
