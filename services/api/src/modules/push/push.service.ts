import { Inject, Injectable, Logger } from '@nestjs/common';
import { waitUntil } from '@vercel/functions';
import type pg from 'pg';
import { PG_POOL } from '../../database/pg-pool.token.js';
import { PUSH_GATEWAY, type PushGateway, type PushMessage } from './push-gateway.js';
import type { PushBody, PushSoundsBody } from './dto.js';

export type PushKind = 'message' | 'call' | 'missed' | 'live' | 'request' | 'shared';

const TEXT: Record<string, Record<PushKind, string>> = {
  fr: {
    message: 'Nouveau message',
    call: 'Appel entrant',
    missed: 'Appel manqué',
    live: 'Un direct a commencé',
    request: 'Nouvelle demande de connexion',
    shared: 'Votre statut a été repartagé',
  },
  en: {
    message: 'New message',
    call: 'Incoming call',
    missed: 'Missed call',
    live: 'A live has started',
    request: 'New connection request',
    shared: 'Your status was shared',
  },
  es: {
    message: 'Mensaje nuevo',
    call: 'Llamada entrante',
    missed: 'Llamada perdida',
    live: 'Ha empezado un directo',
    request: 'Nueva solicitud de conexión',
    shared: 'Han compartido tu estado',
  },
  pt: {
    message: 'Nova mensagem',
    call: 'Chamada recebida',
    missed: 'Chamada perdida',
    live: 'Começou um direto',
    request: 'Novo pedido de ligação',
    shared: 'O seu estado foi partilhado',
  },
};

/** As long as a message waits on the server; a call, as long as it rings. */
const SECONDS: Record<PushKind, number> = {
  message: 1_209_600,
  call: 60,
  missed: 86_400,
  live: 600,
  request: 1_209_600,
  shared: 86_400,
};

/** Sent at once: a group of thousands goes in several rounds. */
const AT_ONCE = 50;

export interface Alert {
  kind: PushKind;
  /** Without one, each person is told of their direct chat with [from]. */
  chatId?: string;
  /** The account that acted: its own devices are not told. */
  from: string;
  /** Who may be told: these devices, or every device of these accounts. */
  devices?: string[];
  users?: string[];
}

interface Target {
  chat: string;
  id: string;
  token: string;
  language: string;
  /** The sound chosen for this kind of notification, if the phone said. */
  tone: number | null;
}

const channelOf = (kind: 'messages' | 'calls', tone: number | null) =>
  tone === null ? kind : `${kind}_${tone}`;

@Injectable()
export class PushService {
  private readonly logger = new Logger(PushService.name);

  constructor(
    @Inject(PG_POOL) private readonly pool: pg.Pool,
    @Inject(PUSH_GATEWAY) private readonly gateway: PushGateway | null,
  ) {}

  async register(deviceId: string, body: PushBody): Promise<void> {
    await this.pool.query(
      `INSERT INTO push_tokens
         (device_id, provider, token, language, notify_direct, notify_groups, muted_chats)
       VALUES ($1, 'fcm', $2, $3, $4, $5, $6)
       ON CONFLICT (device_id) DO UPDATE
         SET token = $2, language = $3, notify_direct = $4, notify_groups = $5,
             muted_chats = $6, revoked_at = NULL, expires_at = now() + interval '90 days'`,
      [deviceId, body.token, body.language, body.direct, body.groups, body.muted],
    );
  }

  async sounds(deviceId: string, body: PushSoundsBody): Promise<void> {
    await this.pool.query(
      `UPDATE push_tokens SET tone_direct = $2, tone_groups = $3, ringtone = $4
        WHERE device_id = $1`,
      [deviceId, body.direct, body.groups, body.ringtone],
    );
  }

  async remove(deviceId: string): Promise<void> {
    await this.pool.query('DELETE FROM push_tokens WHERE device_id = $1', [deviceId]);
  }

  /** Sends behind the answer: nobody waits for a notification to leave. */
  later(alert: Alert): void {
    if (!this.gateway) return;
    waitUntil(
      this.notify(alert).catch((error: unknown) => {
        // Never the token nor the account.
        this.logger.warn(`Notification not sent: ${(error as Error).name}`);
      }),
    );
  }

  /** Tells the phones of [userId] that someone asks to connect, without a name. */
  asked(userId: string): void {
    if (!this.gateway) return;
    waitUntil(
      this.ring(userId).catch((error: unknown) => {
        this.logger.warn(`Notification not sent: ${(error as Error).name}`);
      }),
    );
  }

  private async ring(userId: string) {
    const { rows } = await this.pool.query<Target>(
      `SELECT t.id, t.token, t.language, '' AS chat, t.tone_direct AS tone
         FROM push_tokens t
         JOIN user_devices d ON d.id = t.device_id AND d.status <> 'revoked'
        WHERE d.user_id = $1 AND t.notify_direct
          AND t.revoked_at IS NULL AND t.expires_at > now()
          AND EXISTS (SELECT 1 FROM device_sessions s
                       WHERE s.device_id = d.id AND s.revoked_at IS NULL AND s.expires_at > now())`,
      [userId],
    );
    await this.deliver(rows, (target) => ({
      token: target.token,
      body: (TEXT[target.language] ?? TEXT.fr!).request,
      channel: channelOf('messages', target.tone),
      tag: 'request',
      data: { kind: 'request' },
      seconds: SECONDS.request,
    }));
  }

  /** Tells every phone that the team wrote, behind the answer. */
  announce(channelId: string, from: string): void {
    if (!this.gateway) return;
    waitUntil(
      this.broadcast(channelId, from).catch((error: unknown) => {
        this.logger.warn(`Notification not sent: ${(error as Error).name}`);
      }),
    );
  }

  private async broadcast(channelId: string, from: string) {
    const { rows } = await this.pool.query<Target>(
      `SELECT t.id, t.token, t.language, $1::uuid AS chat, t.tone_direct AS tone
         FROM push_tokens t
         JOIN user_devices d ON d.id = t.device_id AND d.status <> 'revoked'
        WHERE d.user_id <> $2
          AND t.revoked_at IS NULL AND t.expires_at > now()
          AND NOT EXISTS (SELECT 1 FROM channel_members m
                           WHERE m.channel_id = $1 AND m.user_id = d.user_id AND m.muted)
          AND EXISTS (SELECT 1 FROM device_sessions s
                       WHERE s.device_id = d.id AND s.revoked_at IS NULL AND s.expires_at > now())`,
      [channelId, from],
    );
    await this.deliver(rows, (target) => ({
      token: target.token,
      body: (TEXT[target.language] ?? TEXT.fr!).message,
      channel: channelOf('messages', target.tone),
      tag: target.chat,
      data: { kind: 'official', chat: target.chat },
      seconds: SECONDS.message,
    }));
  }

  private async notify(alert: Alert) {
    const { rows } = await this.pool.query<Target>(
      `SELECT t.id, t.token, t.language, c.id AS chat,
              CASE WHEN $5::boolean THEN t.ringtone
                   WHEN c.kind = 'direct' THEN t.tone_direct ELSE t.tone_groups END AS tone
         FROM push_tokens t
         JOIN user_devices d ON d.id = t.device_id AND d.status <> 'revoked'
         JOIN chats c ON c.id = COALESCE($1::uuid, (
                SELECT k.id FROM chats k
                  JOIN chat_members a ON a.chat_id = k.id AND a.user_id = d.user_id
                                     AND a.left_at IS NULL
                  JOIN chat_members b ON b.chat_id = k.id AND b.user_id = $2
                                     AND b.left_at IS NULL
                 WHERE k.kind = 'direct'
                 LIMIT 1))
        WHERE (t.device_id = ANY($3::uuid[]) OR d.user_id = ANY($4::uuid[]))
          AND d.user_id <> $2
          AND t.revoked_at IS NULL AND t.expires_at > now()
          AND NOT (c.id = ANY(t.muted_chats))
          AND CASE WHEN c.kind = 'direct' THEN t.notify_direct ELSE t.notify_groups END
          AND EXISTS (SELECT 1 FROM device_sessions s
                       WHERE s.device_id = d.id AND s.revoked_at IS NULL AND s.expires_at > now())`,
      [
        alert.chatId ?? null,
        alert.from,
        alert.devices ?? [],
        alert.users ?? [],
        alert.kind === 'call',
      ],
    );
    const call = alert.kind === 'call' || alert.kind === 'missed';
    await this.deliver(rows, (target) => ({
      token: target.token,
      body: (TEXT[target.language] ?? TEXT.fr!)[alert.kind],
      channel: channelOf(alert.kind === 'call' ? 'calls' : 'messages', target.tone),
      tag: call
        ? `call-${target.chat}`
        : alert.kind === 'live'
          ? `live-${target.chat}`
          : alert.kind === 'shared'
            ? `shared-${target.chat}`
            : target.chat,
      data: { kind: alert.kind, chat: target.chat },
      seconds: SECONDS[alert.kind],
    }));
  }

  private async deliver(rows: Target[], message: (target: Target) => PushMessage) {
    const gone: string[] = [];
    for (let i = 0; i < rows.length; i += AT_ONCE) {
      await Promise.all(
        rows.slice(i, i + AT_ONCE).map(async (target) => {
          const sent = await this.gateway!.send(message(target));
          if (sent === 'gone') gone.push(target.id);
        }),
      );
    }
    if (gone.length) {
      await this.pool.query('DELETE FROM push_tokens WHERE id = ANY($1::uuid[])', [gone]);
    }
  }
}
