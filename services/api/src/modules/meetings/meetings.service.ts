import { Inject, Injectable, NotFoundException, ServiceUnavailableException } from '@nestjs/common';
import { AccessToken } from 'livekit-server-sdk';
import { randomInt } from 'node:crypto';
import type pg from 'pg';
import { ENV, type Env } from '../../config/env.js';
import { PG_POOL } from '../../database/pg-pool.token.js';
import type { AccessClaims } from '../auth/token.service.js';
import type { Meeting, MeetingAccess } from './dto.js';
import { MEDIA_ROOMS, type MediaRooms } from './media-rooms.js';
import { platformSettings } from '../admin/platform.js';

/** Time to connect with a token; the media server renews it afterwards. */
const TOKEN_TTL = '10m';
export const CODE_PATTERN = /^[a-z]{3}-[a-z]{4}-[a-z]{3}$/;

const letters = (length: number) =>
  Array.from({ length }, () => String.fromCharCode(97 + randomInt(26))).join('');

@Injectable()
export class MeetingsService {
  constructor(
    @Inject(PG_POOL) private readonly pool: pg.Pool,
    @Inject(ENV) private readonly env: Env,
    @Inject(MEDIA_ROOMS) private readonly rooms: MediaRooms,
  ) {}

  /** Address and keys of the media server, or meetings are off. */
  private server() {
    const { LIVEKIT_URL: url, LIVEKIT_API_KEY: key, LIVEKIT_API_SECRET: secret } = this.env;
    if (!this.env.COMMUNICATION_MODULES.includes('meetings') || !url || !key || !secret) {
      throw new ServiceUnavailableException('meetings are off');
    }
    return { url, key, secret };
  }

  async create(userId: string): Promise<Meeting> {
    this.server();
    if (!(await platformSettings(this.pool)).meetingsEnabled) {
      throw new ServiceUnavailableException({ reason: 'meetings_off' });
    }
    // 26^10 codes: a collision is not worth a retry.
    const code = `${letters(3)}-${letters(4)}-${letters(3)}`;
    await this.pool.query('INSERT INTO meetings (code, host_id) VALUES ($1, $2)', [code, userId]);
    return { code };
  }

  async join(auth: AccessClaims, code: string): Promise<MeetingAccess> {
    const server = this.server();
    if (!CODE_PATTERN.test(code)) throw new NotFoundException();
    // A block either way reads as a meeting that does not exist.
    const { rows } = await this.pool.query<{ id: string; host_id: string; name: string }>(
      `SELECT m.id, m.host_id, p.username_normalized AS name
         FROM meetings m
         JOIN user_profiles p ON p.user_id = $2
        WHERE m.code = $1 AND m.expires_at > now() AND NOT $2 = ANY(m.removed)
          AND NOT EXISTS (SELECT 1 FROM user_blocks b
                           WHERE (b.blocker_id = m.host_id AND b.blocked_id = $2)
                              OR (b.blocker_id = $2 AND b.blocked_id = m.host_id))`,
      [code, auth.userId],
    );
    const meeting = rows[0];
    if (!meeting) throw new NotFoundException();
    // One identity per device, so that a second device does not eject the first.
    const token = new AccessToken(server.key, server.secret, {
      identity: auth.deviceId,
      name: meeting.name,
      ttl: TOKEN_TTL,
    });
    token.addGrant({
      room: meeting.id,
      roomJoin: true,
      canPublish: true,
      canSubscribe: true,
      canPublishData: true,
    });
    return { url: server.url, token: await token.toJwt(), host: meeting.host_id === auth.userId };
  }

  /** The meeting, if this person hosts it; anyone else is told it is unknown. */
  private async hosted(userId: string, code: string): Promise<string> {
    this.server();
    const { rows } = await this.pool.query<{ id: string }>(
      'SELECT id FROM meetings WHERE code = $1 AND host_id = $2 AND expires_at > now()',
      [code, userId],
    );
    if (!rows[0]) throw new NotFoundException();
    return rows[0].id;
  }

  /** Ends the meeting for everyone; its code stops working. */
  async end(userId: string, code: string): Promise<void> {
    const id = await this.hosted(userId, code);
    await this.pool.query('DELETE FROM meetings WHERE id = $1', [id]);
    await this.rooms.close(id);
  }

  /** Puts a participant out and refuses that person a new access. */
  async remove(userId: string, code: string, deviceId: string): Promise<void> {
    const id = await this.hosted(userId, code);
    const { rowCount } = await this.pool.query(
      `UPDATE meetings m SET removed = array_append(m.removed, d.user_id)
         FROM user_devices d
        WHERE m.id = $1 AND d.id = $2 AND d.user_id <> m.host_id`,
      [id, deviceId],
    );
    if (!rowCount) throw new NotFoundException();
    await this.rooms.remove(id, deviceId);
  }
}
