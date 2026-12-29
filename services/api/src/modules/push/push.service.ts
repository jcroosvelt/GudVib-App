import { Inject, Injectable, Logger } from '@nestjs/common';
import { waitUntil } from '@vercel/functions';
import type pg from 'pg';
import { PG_POOL } from '../../database/pg-pool.token.js';
import { PUSH_GATEWAY, type PushGateway } from './push-gateway.js';
import type { PushBody } from './dto.js';

export type PushKind = 'message' | 'call' | 'missed';

const TEXT: Record<string, Record<PushKind, string>> = {
  fr: { message: 'Nouveau message', call: 'Appel entrant', missed: 'Appel manqué' },
  en: { message: 'New message', call: 'Incoming call', missed: 'Missed call' },
  es: { message: 'Mensaje nuevo', call: 'Llamada entrante', missed: 'Llamada perdida' },
  pt: { message: 'Nova mensagem', call: 'Chamada recebida', missed: 'Chamada perdida' },
};

/** As long as a message waits on the server; a call, as long as it rings. */
const SECONDS: Record<PushKind, number> = { message: 1_209_600, call: 60, missed: 86_400 };

/** Sent at once: a group of thousands goes in several rounds. */
const AT_ONCE = 50;

export interface Alert {
  kind: PushKind;
  chatId: string;
  /** The account that acted: its own devices are not told. */
  from: string;
  /** Who may be told: these devices, or every device of these accounts. */
  devices?: string[];
  users?: string[];
}

interface Target {
  id: string;
  token: string;
  language: string;
}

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

  private async notify(alert: Alert) {
    const { rows } = await this.pool.query<Target>(
      `SELECT t.id, t.token, t.language
         FROM push_tokens t
         JOIN user_devices d ON d.id = t.device_id AND d.status <> 'revoked'
         JOIN chats c ON c.id = $1
        WHERE (t.device_id = ANY($3::uuid[]) OR d.user_id = ANY($4::uuid[]))
          AND d.user_id <> $2
          AND t.revoked_at IS NULL AND t.expires_at > now()
          AND NOT ($1::uuid = ANY(t.muted_chats))
          AND CASE WHEN c.kind = 'direct' THEN t.notify_direct ELSE t.notify_groups END
          AND EXISTS (SELECT 1 FROM device_sessions s
                       WHERE s.device_id = d.id AND s.revoked_at IS NULL AND s.expires_at > now())`,
      [alert.chatId, alert.from, alert.devices ?? [], alert.users ?? []],
    );
    const call = alert.kind !== 'message';
    const gone: string[] = [];
    for (let i = 0; i < rows.length; i += AT_ONCE) {
      await Promise.all(
        rows.slice(i, i + AT_ONCE).map(async (target) => {
          const sent = await this.gateway!.send({
            token: target.token,
            body: (TEXT[target.language] ?? TEXT.fr!)[alert.kind],
            channel: alert.kind === 'call' ? 'calls' : 'messages',
            tag: call ? `call-${alert.chatId}` : alert.chatId,
            data: { kind: alert.kind, chat: alert.chatId },
            seconds: SECONDS[alert.kind],
          });
          if (sent === 'gone') gone.push(target.id);
        }),
      );
    }
    if (gone.length) {
      await this.pool.query('DELETE FROM push_tokens WHERE id = ANY($1::uuid[])', [gone]);
    }
  }
}
