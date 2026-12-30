import {
  BadRequestException,
  ConflictException,
  ForbiddenException,
  Inject,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { randomUUID } from 'node:crypto';
import type pg from 'pg';
import { PG_POOL } from '../../database/pg-pool.token.js';
import { KeysService } from '../keys/keys.service.js';
import { CONNECTED } from '../profile/connections.js';
import { Arrivals } from './arrivals.js';
import { withinLimit } from './limits.js';
import { ChatsService, groupSettings } from './chats.service.js';
import type { Chat, GroupSettings, Invitation, Peer } from './dto.js';

/** People in a private group; each may have several devices. */
export const MAX_MEMBERS = 5000;

type Role = 'owner' | 'admin' | 'member';

/**
 * Who is in a group and who runs it. The name and the messages are encrypted
 * between the members: the server never sees them.
 */
@Injectable()
export class GroupsService {
  constructor(
    @Inject(PG_POOL) private readonly pool: pg.Pool,
    @Inject(KeysService) private readonly keys: KeysService,
    @Inject(ChatsService) private readonly chats: ChatsService,
    @Inject(Arrivals) private readonly arrivals: Arrivals,
  ) {}

  /** Adds those who allow it, and invites those who only accept invitations. */
  async create(userId: string, usernames: string[], anonymous = false): Promise<Chat> {
    await withinLimit(this.pool, userId, 'group');
    const others = new Map<string, boolean>();
    for (const username of usernames) {
      const found = await this.keys.reach(userId, username);
      await this.onlyContacts(userId, found.userId);
      others.set(found.userId, found.direct);
    }
    others.delete(userId);
    if (!others.size) throw new BadRequestException();
    const chosen = (direct: boolean) => [...others].filter((o) => o[1] === direct).map((o) => o[0]);
    const id = await this.transaction(async (db) => {
      const { rows } = await db.query<{ id: string }>(
        `INSERT INTO chats (kind, owner_anonymous) VALUES ('group', $1) RETURNING id`,
        [anonymous],
      );
      const chatId = rows[0]!.id;
      await db.query(`INSERT INTO chat_members (chat_id, user_id, role) VALUES ($1, $2, 'owner')`, [
        chatId,
        userId,
      ]);
      await db.query(
        `INSERT INTO chat_members (chat_id, user_id)
         SELECT $1, member FROM unnest($2::uuid[]) AS member`,
        [chatId, chosen(true)],
      );
      await db.query(
        `INSERT INTO chat_invitations (chat_id, inviter_id, invitee_id)
         SELECT $1, $2, invitee FROM unnest($3::uuid[]) AS invitee`,
        [chatId, userId, chosen(false)],
      );
      return chatId;
    });
    await this.signal(chosen(false), id);
    return this.chats.read(userId, id);
  }

  async add(userId: string, chatId: string, username: string): Promise<Chat> {
    const added = await this.keys.reach(userId, username);
    await this.onlyContacts(userId, added.userId);
    await this.transaction(async (db) => {
      await this.requireAdder(db, userId, chatId);
      if (await this.present(db, chatId, added.userId)) return;
      if (added.direct) return this.enter(db, chatId, userId, added.userId);
      // An expired invitation makes way for the new one.
      await db.query(
        `UPDATE chat_invitations SET status = 'revoked'
          WHERE chat_id = $1 AND invitee_id = $2 AND status = 'pending'`,
        [chatId, added.userId],
      );
      await db.query(
        'INSERT INTO chat_invitations (chat_id, inviter_id, invitee_id) VALUES ($1, $2, $3)',
        [chatId, userId, added.userId],
      );
    });
    if (!added.direct) await this.signal([added.userId], chatId);
    return this.chats.read(userId, chatId);
  }

  /** A private group only takes people from one's contacts. */
  private async onlyContacts(userId: string, other: string): Promise<void> {
    const { rowCount } = await this.pool.query(
      `SELECT 1 WHERE $1::uuid = $2::uuid OR ${CONNECTED('$1', '$2')}`,
      [userId, other],
    );
    if (!rowCount) throw new ForbiddenException('not_connected');
  }

  async invitations(userId: string): Promise<Invitation[]> {
    const { rows } = await this.pool.query<Peer & { id: string; chatId: string }>(
      `SELECT i.id, i.chat_id AS "chatId", p.user_id AS "userId",
              CASE WHEN h.hidden THEN '' ELSE p.username_normalized END AS username,
              CASE WHEN h.hidden THEN 'Admin' ELSE p.display_name END AS "displayName",
              CASE WHEN h.hidden THEN 0 ELSE p.name_color END AS "nameColor"
         FROM chat_invitations i
         JOIN user_profiles p ON p.user_id = i.inviter_id
        CROSS JOIN LATERAL (
              SELECT EXISTS (SELECT 1 FROM chats c JOIN chat_members m ON m.chat_id = c.id
                              WHERE c.id = i.chat_id AND c.owner_anonymous
                                AND m.user_id = i.inviter_id AND m.role = 'owner') AS hidden) AS h
        WHERE i.invitee_id = $1 AND i.status = 'pending' AND i.expires_at > now()
          AND NOT EXISTS (SELECT 1 FROM user_blocks b
                           WHERE b.blocker_id = $1 AND b.blocked_id = i.inviter_id)
        ORDER BY i.created_at DESC`,
      [userId],
    );
    return rows.map(({ id, chatId, ...inviter }) => ({ id, chatId, inviter }));
  }

  async accept(userId: string, invitationId: string): Promise<Chat> {
    const chatId = await this.transaction(async (db) => {
      const invitation = await this.pending(db, userId, invitationId);
      // The invitation is only as good as the one who sent it still is.
      await this.requireAdder(db, invitation.inviterId, invitation.chatId);
      if (!(await this.present(db, invitation.chatId, userId))) {
        await this.enter(db, invitation.chatId, invitation.inviterId, userId);
      }
      await db.query(`UPDATE chat_invitations SET status = 'accepted' WHERE id = $1`, [
        invitationId,
      ]);
      return invitation.chatId;
    });
    // A member who is there lets the newcomer into the encrypted group.
    const { rows } = await this.pool.query<{ user_id: string }>(
      'SELECT user_id FROM chat_members WHERE chat_id = $1 AND left_at IS NULL AND user_id <> $2',
      [chatId, userId],
    );
    await this.signal(
      rows.map((row) => row.user_id),
      chatId,
    );
    return this.chats.read(userId, chatId);
  }

  async decline(userId: string, invitationId: string): Promise<void> {
    await this.transaction(async (db) => {
      await this.pending(db, userId, invitationId);
      await db.query(`UPDATE chat_invitations SET status = 'declined' WHERE id = $1`, [
        invitationId,
      ]);
    });
  }

  private async pending(db: pg.PoolClient, userId: string, invitationId: string) {
    const { rows } = await db.query<{ chatId: string; inviterId: string }>(
      `SELECT chat_id AS "chatId", inviter_id AS "inviterId" FROM chat_invitations
        WHERE id = $1 AND invitee_id = $2 AND status = 'pending' AND expires_at > now()
        FOR UPDATE`,
      [invitationId, userId],
    );
    if (!rows[0]) throw new NotFoundException();
    return rows[0];
  }

  private async present(db: pg.PoolClient, chatId: string, userId: string) {
    const { rowCount } = await db.query(
      'SELECT 1 FROM chat_members WHERE chat_id = $1 AND user_id = $2 AND left_at IS NULL',
      [chatId, userId],
    );
    return !!rowCount;
  }

  private async enter(db: pg.PoolClient, chatId: string, actor: string, userId: string) {
    const { rows } = await db.query<{ count: number }>(
      'SELECT count(*)::int AS count FROM chat_members WHERE chat_id = $1 AND left_at IS NULL',
      [chatId],
    );
    if (rows[0]!.count >= MAX_MEMBERS) throw new ConflictException();
    await db.query(
      `INSERT INTO chat_members (chat_id, user_id) VALUES ($1, $2)
       ON CONFLICT (chat_id, user_id)
       DO UPDATE SET left_at = NULL, role = 'member', joined_at = now()`,
      [chatId, userId],
    );
    await this.record(db, chatId, actor, userId, 'member_added');
  }

  /** Tells the devices of these accounts that something changed in the chat. */
  private async signal(userIds: string[], chatId: string) {
    const { rows } = await this.pool.query<{ id: string }>(
      `SELECT id FROM user_devices WHERE user_id = ANY($1) AND status <> 'revoked'`,
      [userIds],
    );
    await this.arrivals.wake(
      rows.map((row) => row.id),
      { changed: chatId },
    );
  }

  /** The owner can remove anyone else; an administrator, plain members. */
  async remove(userId: string, deviceId: string, chatId: string, username: string): Promise<Chat> {
    const devices = await this.transaction(async (db) => {
      const role = await this.require(db, userId, chatId, ['owner', 'admin']);
      // Removing someone who has not answered cancels the invitation.
      const invited = await db.query(
        `UPDATE chat_invitations i SET status = 'revoked' FROM user_profiles p
          WHERE p.user_id = i.invitee_id AND p.username_normalized = lower($2)
            AND i.chat_id = $1 AND i.status = 'pending'`,
        [chatId, username],
      );
      if (invited.rowCount) return [];
      const target = await this.member(db, chatId, username);
      if (target.userId === userId) throw new BadRequestException();
      // A refusal would tell that this username is the owner who stays unnamed.
      if (target.role === 'owner') {
        const hidden = await db.query('SELECT 1 FROM chats WHERE id = $1 AND owner_anonymous', [
          chatId,
        ]);
        if (hidden.rowCount) throw new NotFoundException();
      }
      if (target.role === 'owner' || (target.role === 'admin' && role !== 'owner')) {
        throw new ForbiddenException();
      }
      const gone = await this.drop(db, chatId, target.userId);
      if (gone.length) {
        // No content: only says that the group is closed to these devices.
        await db.query(
          `INSERT INTO message_envelopes
             (chat_id, sender_device_id, recipient_device_id, client_message_id,
              protocol_version, kind, ciphertext)
           SELECT $1, $2, device, $3, 1, 'removed', '\\x00'
             FROM unnest($4::uuid[]) AS device`,
          [chatId, deviceId, randomUUID(), gone],
        );
      }
      await this.record(db, chatId, userId, target.userId, 'member_removed');
      return gone;
    });
    await this.arrivals.wake(devices);
    return this.chats.read(userId, chatId);
  }

  async setRole(userId: string, chatId: string, username: string, role: 'admin' | 'member') {
    await this.transaction(async (db) => {
      await this.require(db, userId, chatId, ['owner']);
      const target = await this.member(db, chatId, username);
      if (target.userId === userId) throw new BadRequestException();
      await db.query('UPDATE chat_members SET role = $3 WHERE chat_id = $1 AND user_id = $2', [
        chatId,
        target.userId,
        role,
      ]);
      await this.record(db, chatId, userId, target.userId, 'role_changed');
    });
    return this.chats.read(userId, chatId);
  }

  async setSettings(userId: string, chatId: string, settings: GroupSettings): Promise<Chat> {
    await this.transaction(async (db) => {
      await this.require(db, userId, chatId, ['owner', 'admin']);
      // Administrators keep every permission; their rows mark the settings as chosen.
      const granted = [
        ['send_messages', settings.membersCanSend],
        ['invite', settings.membersCanAdd],
        ['edit_metadata', settings.membersCanEdit],
      ] as const;
      await db.query('DELETE FROM group_roles_permissions WHERE chat_id = $1', [chatId]);
      await db.query(
        `INSERT INTO group_roles_permissions (chat_id, role, permission)
         SELECT $1::uuid, role, permission
           FROM unnest(ARRAY['owner', 'admin']) AS role,
                unnest(ARRAY['invite', 'remove_member', 'edit_metadata',
                             'send_messages', 'manage_roles']) AS permission
          WHERE role = 'owner' OR permission <> 'manage_roles'
         UNION ALL
         SELECT $1::uuid, 'member', permission FROM unnest($2::text[]) AS permission`,
        [chatId, granted.filter(([, on]) => on).map(([permission]) => permission)],
      );
      await this.record(db, chatId, userId, userId, 'metadata_changed');
    });
    const { rows } = await this.pool.query<{ user_id: string }>(
      'SELECT user_id FROM chat_members WHERE chat_id = $1 AND left_at IS NULL',
      [chatId],
    );
    await this.signal(
      rows.map((row) => row.user_id),
      chatId,
    );
    return this.chats.read(userId, chatId);
  }

  /** Whether the owner is named to the others: theirs alone to choose. */
  async setAnonymous(userId: string, chatId: string, anonymous: boolean): Promise<Chat> {
    await this.transaction(async (db) => {
      await this.require(db, userId, chatId, ['owner']);
      await db.query('UPDATE chats SET owner_anonymous = $2 WHERE id = $1', [chatId, anonymous]);
      await this.record(db, chatId, userId, userId, 'metadata_changed');
    });
    const { rows } = await this.pool.query<{ user_id: string }>(
      'SELECT user_id FROM chat_members WHERE chat_id = $1 AND left_at IS NULL',
      [chatId],
    );
    await this.signal(
      rows.map((row) => row.user_id),
      chatId,
    );
    return this.chats.read(userId, chatId);
  }

  async leave(userId: string, chatId: string): Promise<void> {
    await this.transaction(async (db) => {
      const role = await this.require(db, userId, chatId, ['owner', 'admin', 'member']);
      await this.drop(db, chatId, userId);
      await this.record(db, chatId, userId, userId, 'member_left');
      if (role !== 'owner') return;
      // The one who takes over chooses anew whether to be named.
      await db.query('UPDATE chats SET owner_anonymous = false WHERE id = $1', [chatId]);
      // The group keeps an owner: the longest-standing administrator, or member.
      await db.query(
        `UPDATE chat_members SET role = 'owner'
          WHERE id = (SELECT id FROM chat_members
                       WHERE chat_id = $1 AND left_at IS NULL
                       ORDER BY (role = 'admin') DESC, joined_at, id LIMIT 1)`,
        [chatId],
      );
    });
  }

  /** Leaves every group and tells those who stay; a group left empty is removed. */
  async leaveAll(userId: string): Promise<void> {
    const { rows } = await this.pool.query<{ id: string }>(
      `SELECT c.id FROM chat_members m JOIN chats c ON c.id = m.chat_id
        WHERE m.user_id = $1 AND m.left_at IS NULL AND c.kind = 'group'`,
      [userId],
    );
    for (const { id } of rows) {
      await this.leave(userId, id);
      const stay = await this.pool.query<{ user_id: string }>(
        'SELECT user_id FROM chat_members WHERE chat_id = $1 AND left_at IS NULL',
        [id],
      );
      if (!stay.rowCount) await this.pool.query('DELETE FROM chats WHERE id = $1', [id]);
      else {
        await this.signal(
          stay.rows.map((row) => row.user_id),
          id,
        );
      }
    }
  }

  /** Marks the member gone and forgets what was still waiting for them. */
  private async drop(db: pg.PoolClient, chatId: string, userId: string): Promise<string[]> {
    const { rows } = await db.query<{ id: string }>(
      `SELECT id FROM user_devices
        WHERE user_id = $1 AND status <> 'revoked' AND identity_public_key IS NOT NULL`,
      [userId],
    );
    const devices = rows.map((row) => row.id);
    await db.query('UPDATE chat_members SET left_at = now() WHERE chat_id = $1 AND user_id = $2', [
      chatId,
      userId,
    ]);
    await db.query(
      'DELETE FROM message_envelopes WHERE chat_id = $1 AND recipient_device_id = ANY($2)',
      [chatId, devices],
    );
    return devices;
  }

  /** Locks the group and checks what this account may do in it. */
  private async require(db: pg.PoolClient, userId: string, chatId: string, roles: Role[]) {
    const group = await db.query(
      `SELECT 1 FROM chats WHERE id = $1 AND kind = 'group' FOR UPDATE`,
      [chatId],
    );
    const { rows } = await db.query<{ role: Role }>(
      'SELECT role FROM chat_members WHERE chat_id = $1 AND user_id = $2 AND left_at IS NULL',
      [chatId, userId],
    );
    // Other people's groups do not exist for this account.
    if (!group.rowCount || !rows[0]) throw new NotFoundException();
    if (!roles.includes(rows[0].role)) throw new ForbiddenException();
    return rows[0].role;
  }

  /** Administrators, and members when the group allows it. */
  private async requireAdder(db: pg.PoolClient, userId: string, chatId: string) {
    const role = await this.require(db, userId, chatId, ['owner', 'admin', 'member']);
    if (role === 'member' && !(await groupSettings(db, chatId)).membersCanAdd) {
      throw new ForbiddenException();
    }
  }

  private async member(db: pg.PoolClient, chatId: string, username: string) {
    const { rows } = await db.query<{ userId: string; role: Role }>(
      `SELECT m.user_id AS "userId", m.role FROM chat_members m
         JOIN user_profiles p ON p.user_id = m.user_id
        WHERE m.chat_id = $1 AND m.left_at IS NULL AND p.username_normalized = lower($2)`,
      [chatId, username],
    );
    if (!rows[0]) throw new NotFoundException();
    return rows[0];
  }

  private async record(
    db: pg.PoolClient,
    chatId: string,
    actor: string,
    target: string,
    change: string,
  ) {
    await db.query(
      `INSERT INTO group_change_events (chat_id, actor_id, target_user_id, change_type)
       VALUES ($1, $2, $3, $4)`,
      [chatId, actor, target, change],
    );
  }

  private async transaction<T>(action: (db: pg.PoolClient) => Promise<T>): Promise<T> {
    const db = await this.pool.connect();
    try {
      await db.query('BEGIN');
      const result = await action(db);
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
