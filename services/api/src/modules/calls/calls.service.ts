import {
  ConflictException,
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
import type { CallAccess, CallList, CallSummary, StartCallBody } from './dto.js';
import { PushService } from '../push/push.service.js';
import { CONNECTED } from '../profile/connections.js';

const TOKEN_TTL = '10m';
/** A call nobody answered after this long is missed. */
export const RING_SECONDS = 60;

const STATE = `CASE WHEN c.state = 'ringing' AND c.created_at < now() - interval '${RING_SECONDS} seconds'
                    THEN 'missed' ELSE c.state END`;

@Injectable()
export class CallsService {
  constructor(
    @Inject(PG_POOL) private readonly pool: pg.Pool,
    @Inject(ENV) private readonly env: Env,
    @Inject(MEDIA_ROOMS) private readonly rooms: MediaRooms,
    @Inject(PushService) private readonly push: PushService,
  ) {}

  private server() {
    const { LIVEKIT_URL: url, LIVEKIT_API_KEY: key, LIVEKIT_API_SECRET: secret } = this.env;
    if (!this.env.COMMUNICATION_MODULES.includes('calls') || !url || !key || !secret) {
      throw new ServiceUnavailableException('calls are off');
    }
    return { url, key, secret };
  }

  /** The right for one device to enter the room of one call. */
  private async access(auth: AccessClaims, id: string): Promise<CallAccess> {
    const server = this.server();
    const { rows } = await this.pool.query<{ name: string }>(
      'SELECT username_normalized AS name FROM user_profiles WHERE user_id = $1',
      [auth.userId],
    );
    const token = new AccessToken(server.key, server.secret, {
      identity: auth.deviceId,
      name: rows[0]?.name ?? '',
      ttl: TOKEN_TTL,
    });
    token.addGrant({ room: id, roomJoin: true, canPublish: true, canSubscribe: true });
    return { id, url: server.url, token: await token.toJwt() };
  }

  /** Starts ringing the other person of a direct chat. */
  async start(auth: AccessClaims, body: StartCallBody): Promise<CallAccess> {
    this.server();
    // Not a member, not a direct chat, or a block either way: no such chat.
    const { rows } = await this.pool.query<{ peer: string }>(
      `SELECT other.user_id AS peer
         FROM chats c
         JOIN chat_members me ON me.chat_id = c.id AND me.user_id = $2 AND me.left_at IS NULL
         JOIN chat_members other ON other.chat_id = c.id AND other.user_id <> $2
                                AND other.left_at IS NULL
        WHERE c.id = $1 AND c.kind = 'direct'
          AND ${CONNECTED('$2', 'other.user_id')}
          AND NOT EXISTS (SELECT 1 FROM user_blocks b
                           WHERE (b.blocker_id = other.user_id AND b.blocked_id = $2)
                              OR (b.blocker_id = $2 AND b.blocked_id = other.user_id))`,
      [body.chatId, auth.userId],
    );
    if (!rows[0]) throw new NotFoundException();
    const created = await this.pool.query<{ id: string }>(
      `WITH call AS (
         INSERT INTO call_sessions (chat_id, initiator_id, media) VALUES ($1, $2, $5)
         RETURNING id)
       INSERT INTO call_participants (call_id, user_id, device_id, role, state, joined_at)
       SELECT call.id, $2::uuid, $3::uuid, 'caller', 'joined', now() FROM call
       UNION ALL
       SELECT call.id, $4::uuid, NULL, 'callee', 'invited', NULL FROM call
       RETURNING call_id AS id`,
      [body.chatId, auth.userId, auth.deviceId, rows[0].peer, body.media],
    );
    this.push.later({
      kind: 'call',
      chatId: body.chatId,
      from: auth.userId,
      users: [rows[0].peer],
      callId: created.rows[0]!.id,
    });
    return this.access(auth, created.rows[0]!.id);
  }

  /** Takes a ringing call. Only the first device to answer gets in. */
  async answer(auth: AccessClaims, id: string): Promise<CallAccess> {
    this.server();
    const { rowCount } = await this.pool.query(
      `UPDATE call_sessions c SET state = 'ongoing', answered_at = now()
        WHERE c.id = $1 AND c.state = 'ringing'
          AND c.created_at >= now() - interval '${RING_SECONDS} seconds'
          AND EXISTS (SELECT 1 FROM call_participants p
                       WHERE p.call_id = c.id AND p.user_id = $2 AND p.role = 'callee')`,
      [id, auth.userId],
    );
    if (!rowCount) {
      await this.get(auth.userId, id);
      throw new ConflictException('not ringing');
    }
    await this.pool.query(
      `UPDATE call_participants SET state = 'joined', joined_at = now(), device_id = $3
        WHERE call_id = $1 AND user_id = $2`,
      [id, auth.userId, auth.deviceId],
    );
    return this.access(auth, id);
  }

  /** The person called says no. An answered call is left alone. */
  async decline(userId: string, id: string): Promise<void> {
    this.server();
    const { rowCount } = await this.pool.query(
      `UPDATE call_sessions c SET state = 'declined', ended_at = now()
        WHERE c.id = $1 AND c.state = 'ringing'
          AND EXISTS (SELECT 1 FROM call_participants p
                       WHERE p.call_id = c.id AND p.user_id = $2 AND p.role = 'callee')`,
      [id, userId],
    );
    if (rowCount) await this.rooms.close(id);
    else await this.get(userId, id);
  }

  /** Hangs up, from a device that is in the call. */
  async end(auth: AccessClaims, id: string): Promise<void> {
    this.server();
    const { rowCount, rows } = await this.pool.query<{ state: string; chatId: string }>(
      `UPDATE call_sessions c
          SET state = CASE WHEN c.state = 'ongoing' THEN 'ended' ELSE 'missed' END,
              ended_at = now()
        WHERE c.id = $1 AND c.state IN ('ringing', 'ongoing')
          AND EXISTS (SELECT 1 FROM call_participants p
                       WHERE p.call_id = c.id AND p.user_id = $2 AND p.device_id = $3
                         AND p.state = 'joined')
      RETURNING c.state, c.chat_id AS "chatId"`,
      [id, auth.userId, auth.deviceId],
    );
    if (rowCount) await this.rooms.close(id);
    else await this.get(auth.userId, id);
    // Given up before an answer: the ringing notification becomes a missed call.
    const call = rows[0];
    if (call?.state === 'missed') {
      const { rows: others } = await this.pool.query<{ id: string }>(
        `SELECT user_id AS id FROM call_participants WHERE call_id = $1 AND role = 'callee'`,
        [id],
      );
      this.push.later({
        kind: 'missed',
        chatId: call.chatId,
        from: auth.userId,
        users: others.map((other) => other.id),
      });
    }
  }

  private async summaries(userId: string, id: string | null): Promise<CallSummary[]> {
    const { rows } = await this.pool.query<CallSummary>(
      `SELECT c.id, c.chat_id AS "chatId", c.media,
              p.username_normalized AS username, p.display_name AS "displayName",
              mine.role = 'caller' AS outgoing, ${STATE} AS state,
              to_char(c.created_at AT TIME ZONE 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS.MS"Z"') AS "startedAt",
              round(extract(epoch FROM c.ended_at - c.answered_at))::int AS seconds
         FROM call_participants mine
         JOIN call_sessions c ON c.id = mine.call_id
         JOIN call_participants peer ON peer.call_id = c.id AND peer.user_id <> mine.user_id
         JOIN user_profiles p ON p.user_id = peer.user_id
        WHERE mine.user_id = $1 AND ($2::uuid IS NULL OR c.id = $2) AND c.expires_at > now()
        ORDER BY c.created_at DESC
        LIMIT 50`,
      [userId, id],
    );
    return rows;
  }

  async list(userId: string): Promise<CallList> {
    return { items: await this.summaries(userId, null) };
  }

  /** One call of this person; anyone else is told it is unknown. */
  async get(userId: string, id: string): Promise<CallSummary> {
    const [call] = await this.summaries(userId, id);
    if (!call) throw new NotFoundException();
    return call;
  }
}
