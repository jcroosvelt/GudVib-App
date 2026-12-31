import { Inject, Injectable, Logger } from '@nestjs/common';
import { waitUntil } from '@vercel/functions';
import type pg from 'pg';
import { PG_POOL } from '../../database/pg-pool.token.js';
import { PUSH_GATEWAY, type PushGateway, type PushMessage } from './push-gateway.js';
import type { PushBody, PushSoundsBody } from './dto.js';

export type PushKind =
  | 'release'
  | 'updateWaiting'
  | 'unreadOfficial'
  | 'message'
  | 'call'
  | 'missed'
  | 'live'
  | 'request'
  | 'shared'
  | 'channel'
  | 'status'
  | 'reaction'
  | 'joined'
  | 'pinned'
  | 'accepted'
  | 'reply'
  | 'mention';

const TEXT: Record<string, Record<PushKind, string>> = {
  fr: {
    updateWaiting: 'Rappel : une nouvelle version de GudVib vous attend',
    unreadOfficial: 'Rappel : un message officiel non lu vous attend',
    release: 'Nouvelle version de GudVib disponible',
    message: 'Nouveau message',
    call: 'Appel entrant',
    missed: 'Appel manqué',
    live: 'Un direct a commencé',
    request: 'Nouvelle demande de connexion',
    shared: 'Votre statut a été repartagé',
    channel: 'Nouvelle publication',
    status: 'Nouveau statut',
    reaction: 'Nouvelle réaction',
    joined: 'Un de vos contacts a rejoint GudVib',
    pinned: 'Message épinglé',
    accepted: 'Demande de connexion acceptée',
    reply: 'Réponse à votre commentaire',
    mention: 'Vous avez été mentionné',
  },
  en: {
    updateWaiting: 'Reminder: a new version of GudVib is waiting',
    unreadOfficial: 'Reminder: you have an unread official message',
    release: 'A new version of GudVib is available',
    message: 'New message',
    call: 'Incoming call',
    missed: 'Missed call',
    live: 'A live has started',
    request: 'New connection request',
    shared: 'Your status was shared',
    channel: 'New post',
    status: 'New status',
    reaction: 'New reaction',
    joined: 'One of your contacts joined GudVib',
    pinned: 'Message pinned',
    accepted: 'Connection request accepted',
    reply: 'Reply to your comment',
    mention: 'You were mentioned',
  },
  es: {
    updateWaiting: 'Recordatorio: una nueva versión de GudVib le espera',
    unreadOfficial: 'Recordatorio: tiene un mensaje oficial sin leer',
    release: 'Hay una nueva versión de GudVib',
    message: 'Mensaje nuevo',
    call: 'Llamada entrante',
    missed: 'Llamada perdida',
    live: 'Ha empezado un directo',
    request: 'Nueva solicitud de conexión',
    shared: 'Han compartido tu estado',
    channel: 'Nueva publicación',
    status: 'Nuevo estado',
    reaction: 'Nueva reacción',
    joined: 'Un contacto tuyo se ha unido a GudVib',
    pinned: 'Mensaje fijado',
    accepted: 'Solicitud de conexión aceptada',
    reply: 'Respuesta a tu comentario',
    mention: 'Te han mencionado',
  },
  pt: {
    updateWaiting: 'Lembrete: há uma nova versão do GudVib à sua espera',
    unreadOfficial: 'Lembrete: tem uma mensagem oficial por ler',
    release: 'Há uma nova versão do GudVib',
    message: 'Nova mensagem',
    call: 'Chamada recebida',
    missed: 'Chamada perdida',
    live: 'Começou um direto',
    request: 'Novo pedido de ligação',
    shared: 'O seu estado foi partilhado',
    channel: 'Nova publicação',
    status: 'Novo estado',
    reaction: 'Nova reação',
    joined: 'Um contacto seu entrou no GudVib',
    pinned: 'Mensagem fixada',
    accepted: 'Pedido de ligação aceite',
    reply: 'Resposta ao seu comentário',
    mention: 'Foi mencionado',
  },
};

/** As long as a message waits on the server; a call, as long as it rings. */
const SECONDS: Record<PushKind, number> = {
  release: 1_209_600,
  // The next day brings its own.
  updateWaiting: 72_000,
  unreadOfficial: 72_000,
  message: 1_209_600,
  call: 60,
  missed: 86_400,
  live: 600,
  request: 1_209_600,
  shared: 86_400,
  channel: 86_400,
  status: 86_400,
  reaction: 86_400,
  joined: 1_209_600,
  pinned: 86_400,
  accepted: 1_209_600,
  reply: 86_400,
  mention: 1_209_600,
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
  /** For a call: which one, so that the phone can refuse it. */
  callId?: string;
}

interface Target {
  chat: string;
  id: string;
  token: string;
  language: string;
  /** The sound chosen for this kind of notification, if the phone said. */
  tone: number | null;
  /** Messages of that chat not fetched yet. */
  waiting?: number;
  /** The phone writes the notification itself. */
  rich: boolean;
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
         (device_id, provider, token, language, notify_direct, notify_groups, muted_chats,
          notify_channels, notify_statuses, notify_reactions, notify_joined, notify_requests,
          notify_pinned, muted_statuses, rich, app_build)
       VALUES ($1, 'fcm', $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12, $13, $14, $15)
       ON CONFLICT (device_id) DO UPDATE
         SET token = $2, language = $3, notify_direct = $4, notify_groups = $5,
             muted_chats = $6, notify_channels = $7, notify_statuses = $8,
             notify_reactions = $9, notify_joined = $10, notify_requests = $11,
             notify_pinned = $12, muted_statuses = $13, rich = $14, app_build = $15,
             revoked_at = NULL, expires_at = now() + interval '90 days'`,
      [
        deviceId,
        body.token,
        body.language,
        body.direct,
        body.groups,
        body.muted,
        body.channels ?? false,
        body.statuses ?? false,
        body.reactions ?? false,
        body.joined ?? false,
        body.requests ?? null,
        body.pinned ?? false,
        body.mutedStatuses ?? [],
        body.rich ?? false,
        body.build ?? null,
      ],
    );
  }

  async sounds(deviceId: string, body: PushSoundsBody): Promise<void> {
    await this.pool.query(
      `UPDATE push_tokens SET tone_direct = $2, tone_groups = $3, ringtone = $4
        WHERE device_id = $1`,
      [deviceId, body.direct, body.groups, body.ringtone],
    );
  }

  /** Forgets the other registrations of the phone which has [token]. */
  async only(deviceId: string, token: string): Promise<void> {
    // The token is known to this phone alone, and this device must hold it.
    await this.pool.query(
      `DELETE FROM push_tokens WHERE token = $2 AND device_id <> $1
          AND EXISTS (SELECT 1 FROM push_tokens WHERE device_id = $1 AND token = $2)`,
      [deviceId, token],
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
      `SELECT t.id, t.token, t.rich, t.language, '' AS chat, t.tone_direct AS tone
         FROM push_tokens t
         JOIN user_devices d ON d.id = t.device_id AND d.status <> 'revoked'
        WHERE d.user_id = $1 AND coalesce(t.notify_requests, t.notify_direct)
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

  /** A new publication of a channel or a public group, to those who follow it. */
  posted(channelId: string, from: string, except: string[] = []): void {
    this.tell(
      'channel',
      channelId,
      `SELECT t.id, t.token, t.rich, t.language, $1::uuid AS chat, t.tone_groups AS tone
         FROM push_tokens t
         JOIN user_devices d ON d.id = t.device_id AND d.status <> 'revoked'
         JOIN channel_members m ON m.channel_id = $1 AND m.user_id = d.user_id AND NOT m.muted
        WHERE d.user_id <> $2 AND t.notify_channels AND NOT d.user_id = ANY($3::uuid[])
          AND t.revoked_at IS NULL AND t.expires_at > now()
          AND EXISTS (SELECT 1 FROM device_sessions s
                       WHERE s.device_id = d.id AND s.revoked_at IS NULL AND s.expires_at > now())
        LIMIT 10000`,
      [channelId, from, except],
    );
  }

  /** Tells those whose phone book holds this account's number that it joined. */
  joined(userId: string): void {
    this.tell(
      'joined',
      '',
      `SELECT t.id, t.token, t.rich, t.language, '' AS chat, t.tone_direct AS tone
         FROM push_tokens t
         JOIN user_devices d ON d.id = t.device_id AND d.status <> 'revoked'
        WHERE t.notify_joined AND d.user_id <> $1
          AND d.user_id IN (
                SELECT e.user_id FROM user_details mine
                  JOIN phonebook_entries e ON e.phone_hash = mine.phone_hash
                 WHERE mine.user_id = $1)
          AND NOT EXISTS (SELECT 1 FROM user_blocks b
                           WHERE (b.blocker_id = $1 AND b.blocked_id = d.user_id)
                              OR (b.blocker_id = d.user_id AND b.blocked_id = $1))
          AND t.revoked_at IS NULL AND t.expires_at > now()
          AND EXISTS (SELECT 1 FROM device_sessions s
                       WHERE s.device_id = d.id AND s.revoked_at IS NULL AND s.expires_at > now())
        LIMIT 500`,
      [userId],
    );
  }

  private tell(
    kind: 'channel' | 'joined' | 'accepted' | 'reply' | 'mention',
    chat: string,
    sql: string,
    values: unknown[],
  ) {
    if (!this.gateway) return;
    waitUntil(
      (async () => {
        const { rows } = await this.pool.query<Target>(sql, values);
        await this.deliver(rows, (target) => ({
          token: target.token,
          body: (TEXT[target.language] ?? TEXT.fr!)[kind],
          channel: channelOf('messages', target.tone),
          // One notification for each place, however many publications.
          tag: kind === 'reply' || kind === 'mention' ? `${kind}-${chat}` : chat || kind,
          data: { kind, ...(chat && { chat }) },
          seconds: SECONDS[kind],
        }));
      })().catch((error: unknown) => {
        this.logger.warn(`Notification not sent: ${(error as Error).name}`);
      }),
    );
  }

  /** Tells the one who asked that the other accepted. */
  accepted(userId: string): void {
    this.tell(
      'accepted',
      '',
      `SELECT t.id, t.token, t.rich, t.language, '' AS chat, t.tone_direct AS tone
         FROM push_tokens t
         JOIN user_devices d ON d.id = t.device_id AND d.status <> 'revoked'
        WHERE d.user_id = $1 AND coalesce(t.notify_requests, t.notify_direct)
          AND t.revoked_at IS NULL AND t.expires_at > now()
          AND EXISTS (SELECT 1 FROM device_sessions s
                       WHERE s.device_id = d.id AND s.revoked_at IS NULL AND s.expires_at > now())`,
      [userId],
    );
  }

  /** An answer to a comment, or a name written in a channel or a public group. */
  addressedIn(kind: 'reply' | 'mention', channelId: string, userIds: string[]): void {
    if (!userIds.length) return;
    this.tell(
      kind,
      channelId,
      `SELECT t.id, t.token, t.rich, t.language, $1::uuid AS chat, t.tone_groups AS tone
         FROM push_tokens t
         JOIN user_devices d ON d.id = t.device_id AND d.status <> 'revoked'
        WHERE d.user_id = ANY($2::uuid[]) AND t.notify_channels
          AND t.revoked_at IS NULL AND t.expires_at > now()
          AND EXISTS (SELECT 1 FROM device_sessions s
                       WHERE s.device_id = d.id AND s.revoked_at IS NULL AND s.expires_at > now())`,
      [channelId, userIds],
    );
  }

  /** Tells one person that "@admin" wrote to them. */
  addressed(channelId: string, userId: string): void {
    if (!this.gateway) return;
    waitUntil(
      (async () => {
        const { rows } = await this.pool.query<Target>(
          `SELECT t.id, t.token, t.rich, t.language, $1::uuid AS chat, t.tone_direct AS tone
             FROM push_tokens t
             JOIN user_devices d ON d.id = t.device_id AND d.status <> 'revoked'
            WHERE d.user_id = $2
              AND t.revoked_at IS NULL AND t.expires_at > now()
              AND EXISTS (SELECT 1 FROM device_sessions s
                           WHERE s.device_id = d.id AND s.revoked_at IS NULL
                             AND s.expires_at > now())`,
          [channelId, userId],
        );
        await this.official(rows);
      })().catch((error: unknown) => {
        this.logger.warn(`Notification not sent: ${(error as Error).name}`);
      }),
    );
  }

  /**
   * Tells every phone that the team wrote, behind the answer. A new version of
   * the application is told to the phone that published it too.
   */
  announce(channelId: string, from: string, release = false): void {
    if (!this.gateway) return;
    waitUntil(
      this.broadcast(channelId, release ? null : from, release ? 'release' : 'message').catch(
        (error: unknown) => {
          this.logger.warn(`Notification not sent: ${(error as Error).name}`);
        },
      ),
    );
  }

  /**
   * Once a day, in the daytime of Haiti: an update left aside, or else an
   * official word left unread. One notification at most for each phone, however
   * often this is asked.
   */
  async remind(now = new Date()): Promise<void> {
    if (!this.gateway) return;
    const { rows } = await this.pool.query<Target & { kind: 'updateWaiting' | 'unreadOfficial' }>(
      `WITH clock AS (
         SELECT ($1::timestamptz AT TIME ZONE 'America/Port-au-Prince') AS local),
       latest AS (
         SELECT build FROM app_releases
          WHERE status = 'published' AND created_at <= $1::timestamptz - interval '12 hours'
          ORDER BY build DESC LIMIT 1),
       phones AS (
         SELECT t.id, d.user_id, t.app_build
           FROM push_tokens t
           JOIN user_devices d ON d.id = t.device_id AND d.status <> 'revoked'
          WHERE t.revoked_at IS NULL AND t.expires_at > now()
            AND (t.reminded_on IS NULL OR t.reminded_on < (SELECT local::date FROM clock))
            AND (SELECT extract(hour FROM local) BETWEEN 8 AND 20 FROM clock)
            AND EXISTS (SELECT 1 FROM device_sessions s
                         WHERE s.device_id = d.id AND s.revoked_at IS NULL
                           AND s.expires_at > now())),
       due AS (
         -- A version from before phones said theirs is older than the one of
         -- number 11, the first to say it.
         SELECT p.id, 'updateWaiting' AS kind, c.id AS chat, 1 AS rank
           FROM phones p
           JOIN latest l ON l.build >= 11 AND coalesce(p.app_build, 0) < l.build
           JOIN channels c ON c.official = 'team'
          WHERE NOT EXISTS (SELECT 1 FROM channel_members m
                             WHERE m.channel_id = c.id AND m.user_id = p.user_id AND m.muted)
         UNION ALL
         SELECT p.id, 'unreadOfficial', c.id, 2
           FROM phones p
           JOIN users u ON u.id = p.user_id
           JOIN channels c ON c.official IS NOT NULL AND (c.official <> 'admin' OR NOT u.is_admin)
           LEFT JOIN channel_members m ON m.channel_id = c.id AND m.user_id = u.id
          WHERE NOT coalesce(m.muted, false)
            AND EXISTS (
                  SELECT 1 FROM channel_posts w
                   WHERE w.channel_id = c.id AND w.status_until IS NULL
                     AND (w.recipient_id IS NULL OR w.recipient_id = u.id)
                     AND w.author_id IS DISTINCT FROM u.id
                     AND w.publish_at > coalesce(m.read_at, u.created_at)
                     AND w.publish_at <= $1::timestamptz - interval '12 hours')),
       chosen AS (
         SELECT DISTINCT ON (id) id, kind, chat FROM due ORDER BY id, rank),
       claimed AS (
         UPDATE push_tokens t SET reminded_on = (SELECT local::date FROM clock)
           FROM chosen WHERE t.id = chosen.id
            AND (t.reminded_on IS NULL OR t.reminded_on < (SELECT local::date FROM clock))
         RETURNING t.id, t.token, t.language, t.tone_direct, chosen.kind, chosen.chat)
       SELECT id, token, false AS rich, language, chat, tone_direct AS tone, kind FROM claimed`,
      [now],
    );
    for (const kind of ['updateWaiting', 'unreadOfficial'] as const) {
      // Shown by the phone's system itself, with these words.
      await this.official(
        rows.filter((row) => row.kind === kind),
        kind,
      );
    }
  }

  private async broadcast(channelId: string, from: string | null, kind: PushKind) {
    const { rows } = await this.pool.query<Target>(
      `SELECT t.id, t.token, t.rich, t.language, $1::uuid AS chat, t.tone_direct AS tone
         FROM push_tokens t
         JOIN user_devices d ON d.id = t.device_id AND d.status <> 'revoked'
        WHERE d.user_id IS DISTINCT FROM $2::uuid
          AND t.revoked_at IS NULL AND t.expires_at > now()
          AND NOT EXISTS (SELECT 1 FROM channel_members m
                           WHERE m.channel_id = $1 AND m.user_id = d.user_id AND m.muted)
          AND EXISTS (SELECT 1 FROM device_sessions s
                       WHERE s.device_id = d.id AND s.revoked_at IS NULL AND s.expires_at > now())`,
      [channelId, from],
    );
    await this.official(rows, kind);
  }

  private async official(rows: Target[], kind: PushKind = 'message') {
    await this.deliver(rows, (target) => ({
      token: target.token,
      body: (TEXT[target.language] ?? TEXT.fr!)[kind],
      channel: channelOf('messages', target.tone),
      tag: target.chat,
      data: { kind: 'official', chat: target.chat },
      seconds: SECONDS[kind],
    }));
  }

  private async notify(alert: Alert) {
    const { rows } = await this.pool.query<Target>(
      `SELECT t.id, t.token, t.rich, t.language, c.id AS chat,
              CASE WHEN $5::boolean THEN t.ringtone
                   WHEN c.kind = 'direct' THEN t.tone_direct ELSE t.tone_groups END AS tone,
              (SELECT count(*)::int FROM message_envelopes e
                WHERE e.recipient_device_id = d.id AND e.chat_id = c.id AND e.notifies) AS waiting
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
          AND ($6::text = 'mention' OR NOT (c.id = ANY(t.muted_chats)))
          AND CASE $6::text
                WHEN 'status' THEN t.notify_statuses
                     AND NOT (c.id = ANY(t.muted_statuses) OR $2::uuid = ANY(t.muted_statuses))
                WHEN 'pinned' THEN t.notify_pinned
                WHEN 'reaction' THEN t.notify_reactions
                WHEN 'mention' THEN true
                ELSE CASE WHEN c.kind = 'direct' THEN t.notify_direct ELSE t.notify_groups END
              END
          AND EXISTS (SELECT 1 FROM device_sessions s
                       WHERE s.device_id = d.id AND s.revoked_at IS NULL AND s.expires_at > now())`,
      [
        alert.chatId ?? null,
        alert.from,
        alert.devices ?? [],
        alert.users ?? [],
        alert.kind === 'call',
        alert.kind,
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
          : alert.kind === 'message'
            ? target.chat
            : `${alert.kind}-${target.chat}`,
      ...(alert.kind === 'message' && target.waiting && { count: target.waiting }),
      data: {
        kind: alert.kind,
        chat: target.chat,
        ...(alert.callId && { call: alert.callId }),
      },
      seconds: SECONDS[alert.kind],
    }));
  }

  private async deliver(rows: Target[], message: (target: Target) => PushMessage) {
    const gone: string[] = [];
    for (let i = 0; i < rows.length; i += AT_ONCE) {
      await Promise.all(
        rows.slice(i, i + AT_ONCE).map(async (target) => {
          const sent = await this.gateway!.send({ ...message(target), silent: target.rich });
          if (sent === 'gone') gone.push(target.id);
          // The status only: neither the phone nor what was said.
          if (sent === 'failed') this.logger.warn('Notification refused by the service');
        }),
      );
    }
    if (gone.length) {
      await this.pool.query('DELETE FROM push_tokens WHERE id = ANY($1::uuid[])', [gone]);
    }
  }
}
