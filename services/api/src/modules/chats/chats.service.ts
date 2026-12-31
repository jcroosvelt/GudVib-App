import {
  BadRequestException,
  ConflictException,
  ForbiddenException,
  Inject,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { createHash, randomUUID } from 'node:crypto';
import type pg from 'pg';
import { PG_POOL } from '../../database/pg-pool.token.js';
import { KeysService } from '../keys/keys.service.js';
import { CONNECTED } from '../profile/connections.js';
import { Arrivals } from './arrivals.js';
import { PushService } from '../push/push.service.js';
import type {
  Chat,
  GroupSettings,
  ChatDevice,
  CommitBody,
  Envelope,
  Member,
  Peer,
  SendBody,
} from './dto.js';
import { RECEIVING_DEVICES } from './devices.sql.js';

const PAGE = 20;
/** The platform answers 4.5 MB at most: a page stops before, in bytes. */
const PAGE_BYTES = 2_500_000;
/** Above this, one content for several devices is kept once. */
const SHARED_ABOVE = 1_000_000;
const INLINE_MAX = 65_536;

/** Devices signed in with published keys, of the members of chat `$1`. */
const DEVICES = `
  SELECT d.id AS "deviceId", d.user_id || ':' || d.id AS identity,
         encode(d.identity_public_key, 'base64') AS "signatureKey"
   ${RECEIVING_DEVICES}
     AND m.chat_id = $1
   ORDER BY d.created_at, d.id`;

/**
 * Relays ciphertext between devices. The server orders changes to the group
 * and keeps each envelope only until the device has it, at most 30 days.
 */
/** Without rows of its own, a group has the default settings. */
export async function groupSettings(
  db: pg.Pool | pg.PoolClient,
  chatId: string,
): Promise<GroupSettings> {
  const { rows } = await db.query<{ role: string; permission: string }>(
    'SELECT role, permission FROM group_roles_permissions WHERE chat_id = $1',
    [chatId],
  );
  const members = new Set(rows.filter((r) => r.role === 'member').map((r) => r.permission));
  return {
    membersCanSend: !rows.length || members.has('send_messages'),
    membersCanAdd: members.has('invite'),
    membersCanEdit: members.has('edit_metadata'),
  };
}

@Injectable()
export class ChatsService {
  constructor(
    @Inject(PG_POOL) private readonly pool: pg.Pool,
    @Inject(KeysService) private readonly keys: KeysService,
    @Inject(Arrivals) private readonly arrivals: Arrivals,
    @Inject(PushService) private readonly push: PushService,
  ) {}

  async openDirect(userId: string, username: string): Promise<Chat> {
    const peerId = await this.keys.contactable(userId, username);
    if (peerId === userId) throw new BadRequestException();
    const { rowCount } = await this.pool.query(`SELECT 1 WHERE ${CONNECTED('$1', '$2')}`, [
      userId,
      peerId,
    ]);
    if (!rowCount) throw new ForbiddenException('not_connected');
    const pair = createHash('sha256').update([userId, peerId].sort().join(':')).digest();
    const id = await this.transaction(async (db) => {
      // The update is a no-op that returns the existing chat.
      const { rows } = await db.query<{ id: string }>(
        `INSERT INTO chats (kind, direct_key) VALUES ('direct', $1)
         ON CONFLICT (direct_key) DO UPDATE SET direct_key = EXCLUDED.direct_key
         RETURNING id`,
        [pair],
      );
      await db.query(
        `INSERT INTO chat_members (chat_id, user_id) VALUES ($1, $2), ($1, $3)
         ON CONFLICT (chat_id, user_id) DO NOTHING`,
        [rows[0]!.id, userId, peerId],
      );
      return rows[0]!.id;
    });
    return this.read(userId, id);
  }

  async read(userId: string, chatId: string): Promise<Chat> {
    await this.member(this.pool, userId, chatId);
    const { rows } = await this.pool.query<
      Member & { left: boolean; kind: 'direct' | 'group'; anonymous: boolean }
    >(
      `SELECT c.kind, c.owner_anonymous AS anonymous, m.role, m.left_at IS NOT NULL AS left, m.user_id AS "userId",
              p.username_normalized AS username, p.display_name AS "displayName",
              p.name_color AS "nameColor"
         FROM chats c
         JOIN chat_members m ON m.chat_id = c.id
         LEFT JOIN user_profiles p ON p.user_id = m.user_id
        WHERE c.id = $1
        ORDER BY m.joined_at, p.username_normalized`,
      [chatId],
    );
    const kind = rows[0]?.kind ?? 'direct';
    const anonymous = rows[0]?.anonymous ?? false;
    const present = rows
      .filter((row) => !row.left)
      .map((row) =>
        // Nobody else learns the name, the handle or the colour of such an owner.
        anonymous && row.role === 'owner' && row.userId !== userId
          ? { userId: row.userId, username: '', displayName: 'Admin', nameColor: 0, role: row.role }
          : {
              userId: row.userId,
              username: row.username,
              displayName: row.displayName,
              nameColor: row.nameColor,
              role: row.role,
            },
      );
    const peer = present.find((member) => member.userId !== userId);
    if (kind === 'direct' && !peer) throw new NotFoundException();
    const devices = await this.pool.query<ChatDevice>(DEVICES, [chatId]);
    const invited =
      kind === 'group'
        ? await this.pool.query<Peer>(
            `SELECT p.user_id AS "userId", p.username_normalized AS username,
                    p.display_name AS "displayName",
              p.name_color AS "nameColor"
               FROM chat_invitations i JOIN user_profiles p ON p.user_id = i.invitee_id
              WHERE i.chat_id = $1 AND i.status = 'pending' AND i.expires_at > now()
              ORDER BY i.created_at, p.username_normalized`,
            [chatId],
          )
        : undefined;
    return {
      id: chatId,
      kind,
      epoch: await this.epoch(this.pool, chatId),
      ...(kind === 'direct'
        ? {
            peer: {
              userId: peer!.userId,
              username: peer!.username,
              displayName: peer!.displayName,
              nameColor: peer!.nameColor,
            },
          }
        : {
            members: present,
            ownerAnonymous: anonymous,
            formerMemberIds: rows.filter((row) => row.left).map((row) => row.userId),
            invited: invited!.rows,
            settings: await groupSettings(this.pool, chatId),
          }),
      devices: devices.rows,
    };
  }

  /** Key packages of chosen devices of the chat, to add them to it. */
  async claim(userId: string, chatId: string, deviceIds: string[]) {
    await this.member(this.pool, userId, chatId);
    await this.notBlocked(this.pool, userId, chatId);
    const { rows } = await this.pool.query<ChatDevice>(DEVICES, [chatId]);
    const items = [];
    for (const device of rows.filter((d) => deviceIds.includes(d.deviceId))) {
      const data = await this.keys.take(device.deviceId);
      if (data) {
        items.push({
          identity: device.identity,
          signatureKey: device.signatureKey.replace(/\n/g, ''),
          data: data.toString('base64'),
        });
      }
    }
    return items;
  }

  /** Accepts one change per epoch: the first to arrive wins. */
  async commit(userId: string, deviceId: string, chatId: string, body: CommitBody) {
    const commit = Buffer.from(body.commit, 'base64');
    let recipients: string[] = [];
    const result = await this.transaction(async (db) => {
      await this.lock(db, userId, chatId);
      const current = await this.epoch(db, chatId);
      // A new group counts from the start again.
      const next = body.reset ? 1 : body.epoch + 1;
      if (current === next) {
        // The same request again, after a lost answer.
        const same = await db.query(
          `SELECT 1 FROM group_key_epochs
            WHERE chat_id = $1 AND epoch = $2 AND commit_message = $3`,
          [chatId, current, commit],
        );
        if (same.rowCount) return { epoch: current };
      }
      if (current !== body.epoch) throw new ConflictException();
      if (body.reset) {
        // Only a group that exists is replaced, and everyone must be let in.
        if (current === 0 || !body.welcome) throw new BadRequestException();
        await db.query('DELETE FROM group_key_epochs WHERE chat_id = $1', [chatId]);
      } else {
        await db.query(
          `UPDATE group_key_epochs SET state = 'superseded', commit_message = NULL
            WHERE chat_id = $1 AND state = 'active'`,
          [chatId],
        );
      }
      await db.query(
        `INSERT INTO group_key_epochs (chat_id, epoch, commit_message) VALUES ($1, $2, $3)`,
        [chatId, next, commit],
      );
      const devices = (await db.query<ChatDevice>(DEVICES, [chatId])).rows.map((d) => d.deviceId);
      const welcomed = body.welcome ? (body.welcomeDeviceIds ?? []) : [];
      if (welcomed.some((id) => !devices.includes(id))) throw new BadRequestException();
      const messageId = randomUUID();
      const others = devices.filter((id) => id !== deviceId && !welcomed.includes(id));
      recipients = [...others, ...welcomed];
      // A commit of the new group says nothing to those still in the old one.
      if (!body.reset) {
        await this.deliver(db, chatId, deviceId, others, 'commit', messageId, commit);
      }
      if (body.welcome) {
        const welcome = Buffer.from(body.welcome, 'base64');
        await this.deliver(db, chatId, deviceId, welcomed, 'welcome', randomUUID(), welcome);
      }
      return { epoch: next };
    });
    await this.arrivals.wake(recipients);
    return result;
  }

  async send(userId: string, deviceId: string, chatId: string, body: SendBody): Promise<void> {
    const recipients = await this.transaction(async (db) => {
      await this.lock(db, userId, chatId);
      // Encrypted before the last change: the sender must encrypt it again.
      if ((await this.epoch(db, chatId)) !== body.epoch) throw new ConflictException();
      const devices = (await db.query<ChatDevice>(DEVICES, [chatId])).rows
        .map((d) => d.deviceId)
        .filter((id) => id !== deviceId);
      await this.deliver(
        db,
        chatId,
        deviceId,
        devices,
        'message',
        body.clientMessageId,
        Buffer.from(body.ciphertext, 'base64'),
        body.notify === true,
      );
      return devices;
    });
    await this.arrivals.wake(recipients);
    if (body.notify) {
      // Those named are told of that rather than of a message among others.
      const named = body.mentions?.length
        ? (
            await this.pool.query<{ id: string }>(
              `SELECT id FROM user_devices
                WHERE id = ANY($1::uuid[]) AND user_id = ANY($2::uuid[])`,
              [recipients, body.mentions],
            )
          ).rows.map((row) => row.id)
        : [];
      const others = recipients.filter((id) => !named.includes(id));
      this.push.later({ kind: 'message', chatId, from: userId, devices: others });
      if (named.length) {
        this.push.later({ kind: 'mention', chatId, from: userId, devices: named });
      }
    }
    if (body.story) {
      this.push.later({ kind: 'status', chatId, from: userId, devices: recipients });
    }
    if (body.pinned) {
      this.push.later({ kind: 'pinned', chatId, from: userId, devices: recipients });
    }
    if (body.shared) await this.tellOne('shared', chatId, userId, body.shared, recipients);
    if (body.reactedTo) {
      await this.tellOne('reaction', chatId, userId, body.reactedTo, recipients);
    }
  }

  /** Tells one account alone, and only among those this message goes to. */
  private async tellOne(
    kind: 'shared' | 'reaction',
    chatId: string,
    from: string,
    about: string,
    recipients: string[],
  ) {
    const { rows } = await this.pool.query<{ id: string }>(
      'SELECT id FROM user_devices WHERE id = ANY($1::uuid[]) AND user_id = $2',
      [recipients, about],
    );
    if (rows.length) {
      const devices = rows.map((row) => row.id);
      this.push.later({ kind, chatId, from, devices });
    }
  }

  /** Answers as soon as there is news for the device, or after `seconds`. */
  async waitForNews(deviceId: string, seconds: number) {
    // Listening first: nothing can slip between the look and the wait.
    await this.arrivals.ready();
    const { woken, cancel } = this.arrivals.listen(deviceId, seconds * 1000);
    try {
      if (await this.queued(deviceId)) return { waiting: true, typing: [], changed: [] };
      const signal = await woken;
      return {
        waiting: await this.queued(deviceId),
        typing: signal?.typing ? [signal.typing] : [],
        changed: signal?.changed ? [signal.changed] : [],
      };
    } finally {
      cancel();
    }
  }

  /**
   * Tells the other members that this account is writing, if its settings allow
   * it. Carries no text, and nothing is stored.
   */
  async typing(userId: string, deviceId: string, chatId: string): Promise<void> {
    await this.member(this.pool, userId, chatId);
    await this.notBlocked(this.pool, userId, chatId);
    const { rowCount } = await this.pool.query(
      'SELECT 1 FROM user_privacy_settings WHERE user_id = $1 AND typing_enabled',
      [userId],
    );
    if (!rowCount) return;
    const { rows } = await this.pool.query<ChatDevice>(DEVICES, [chatId]);
    // The identity starts with the account: its own devices are not told.
    const others = rows.filter(
      (d) => d.deviceId !== deviceId && !d.identity.startsWith(`${userId}:`),
    );
    await this.arrivals.wake(
      others.map((d) => d.deviceId),
      { typing: chatId },
    );
  }

  private async queued(deviceId: string) {
    const { rowCount } = await this.pool.query(
      `SELECT 1 FROM message_envelopes
        WHERE recipient_device_id = $1 AND expires_at > now() LIMIT 1`,
      [deviceId],
    );
    return !!rowCount;
  }

  async pending(deviceId: string): Promise<Envelope[]> {
    const { rows } = await this.pool.query<{
      id: string;
      chatId: string;
      kind: string;
      ciphertext: Buffer;
      sentAt: Date;
    }>(
      // At least one, then as many as the answer can carry.
      `SELECT id, "chatId", kind, ciphertext, "sentAt" FROM (
         SELECT e.id, e.chat_id AS "chatId", e.kind, e.seq,
                coalesce(e.ciphertext, p.ciphertext) AS ciphertext,
                e.created_at AS "sentAt",
                sum(octet_length(coalesce(e.ciphertext, p.ciphertext)))
                  OVER (ORDER BY e.seq)
                  - octet_length(coalesce(e.ciphertext, p.ciphertext)) AS before
           FROM (SELECT * FROM message_envelopes
                  WHERE recipient_device_id = $1 AND expires_at > now()
                  ORDER BY seq LIMIT ${PAGE}) e
           LEFT JOIN envelope_payloads p ON p.id = e.payload_id) page
        WHERE before < ${PAGE_BYTES}
        ORDER BY seq`,
      [deviceId],
    );
    return rows.map((row) => ({
      ...row,
      ciphertext: row.ciphertext.toString('base64'),
      sentAt: row.sentAt.toISOString(),
    }));
  }

  /** Delivered envelopes are deleted: the history lives on the devices. */
  async acknowledge(deviceId: string, ids: string[]): Promise<void> {
    const { rows } = await this.pool.query<{ payload: string }>(
      `DELETE FROM message_envelopes WHERE recipient_device_id = $1 AND id = ANY($2)
       RETURNING payload_id AS payload`,
      [deviceId, ids],
    );
    // A shared content goes with its last reader.
    const shared = rows.map((row) => row.payload).filter(Boolean);
    if (!shared.length) return;
    await this.pool.query(
      `DELETE FROM envelope_payloads p WHERE p.id = ANY($1)
          AND NOT EXISTS (SELECT 1 FROM message_envelopes e WHERE e.payload_id = p.id)`,
      [shared],
    );
  }

  private async deliver(
    db: pg.PoolClient,
    chatId: string,
    sender: string,
    recipients: string[],
    kind: string,
    messageId: string,
    ciphertext: Buffer,
    notifies = false,
  ) {
    const shared =
      ciphertext.length > INLINE_MAX * 8 ||
      (recipients.length > 1 && ciphertext.length * recipients.length > SHARED_ABOVE);
    let payload: string | null = null;
    if (shared && recipients.length) {
      const { rows } = await db.query<{ id: string }>(
        'INSERT INTO envelope_payloads (ciphertext) VALUES ($1) RETURNING id',
        [ciphertext],
      );
      payload = rows[0]!.id;
    }
    await db.query(
      `INSERT INTO message_envelopes
         (chat_id, sender_device_id, recipient_device_id, client_message_id,
          protocol_version, kind, ciphertext, payload_id, notifies)
       SELECT $1, $2, recipient, $3, 1, $4, $5, $7, $8 FROM unnest($6::uuid[]) AS recipient
       ON CONFLICT (sender_device_id, client_message_id, recipient_device_id) DO NOTHING`,
      [chatId, sender, messageId, kind, payload ? null : ciphertext, recipients, payload, notifies],
    );
  }

  /** Orders the writes of one chat, so envelopes are queued in epoch order. */
  private async lock(db: pg.PoolClient, userId: string, chatId: string) {
    await this.member(db, userId, chatId);
    await db.query('SELECT 1 FROM chats WHERE id = $1 FOR UPDATE', [chatId]);
    await this.notBlocked(db, userId, chatId);
  }

  private async member(db: pg.Pool | pg.PoolClient, userId: string, chatId: string) {
    const { rowCount } = await db.query(
      'SELECT 1 FROM chat_members WHERE chat_id = $1 AND user_id = $2 AND left_at IS NULL',
      [chatId, userId],
    );
    // Other people's chats do not exist for this account.
    if (!rowCount) throw new NotFoundException();
  }

  private async notBlocked(db: pg.Pool | pg.PoolClient, userId: string, chatId: string) {
    const { rowCount } = await db.query(
      `SELECT 1 FROM chats c
         JOIN chat_members m ON m.chat_id = c.id AND m.user_id <> $2
         JOIN user_blocks b ON (b.blocker_id = $2 AND b.blocked_id = m.user_id)
                            OR (b.blocker_id = m.user_id AND b.blocked_id = $2)
        WHERE c.id = $1 AND c.kind = 'direct'`,
      [chatId, userId],
    );
    if (rowCount) throw new ForbiddenException();
    const strangers = await db.query(
      `SELECT 1 FROM chats c
         JOIN chat_members m ON m.chat_id = c.id AND m.user_id <> $2
        WHERE c.id = $1 AND c.kind = 'direct' AND NOT ${CONNECTED('$2', 'm.user_id')}`,
      [chatId, userId],
    );
    if (strangers.rowCount) throw new ForbiddenException('not_connected');
  }

  private async epoch(db: pg.Pool | pg.PoolClient, chatId: string): Promise<number> {
    const { rows } = await db.query<{ epoch: string }>(
      `SELECT epoch FROM group_key_epochs WHERE chat_id = $1 AND state = 'active'`,
      [chatId],
    );
    return Number(rows[0]?.epoch ?? 0);
  }

  private async transaction<T>(work: (db: pg.PoolClient) => Promise<T>): Promise<T> {
    const db = await this.pool.connect();
    try {
      await db.query('BEGIN');
      const result = await work(db);
      await db.query('COMMIT');
      return result;
    } catch (error) {
      await db.query('ROLLBACK');
      throw error;
    } finally {
      db.release();
    }
  }
}
