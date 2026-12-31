import { BadRequestException, Inject, Injectable } from '@nestjs/common';
import type pg from 'pg';
import { PG_POOL } from '../../database/pg-pool.token.js';
import { PinService } from '../auth/pin.service.js';
import { GroupsService } from '../chats/groups.service.js';
import { BackupService } from '../backup/backup.service.js';
import { MediaService } from '../media/media.service.js';
import type { AccountExport, DeleteAccountBody } from './dto.js';

/** A username stays unavailable this long after its account is gone. */
const RESERVED_DAYS = 30;

/**
 * Everything the server holds about the account, readable by its owner. No
 * secret, no hash and no message: the server cannot read those.
 */
const EXPORT: Record<string, string> = {
  account: 'SELECT status, premium_until, created_at FROM users WHERE id = $1',
  premiumOrders: `SELECT reference, months, amount_htg, method, status, created_at, paid_at
                    FROM premium_orders WHERE user_id = $1 ORDER BY created_at`,
  signIn: 'SELECT provider, created_at FROM auth_identities WHERE user_id = $1',
  profile: `SELECT username_normalized AS username, display_name, bio, created_at
              FROM user_profiles WHERE user_id = $1`,
  details: `SELECT first_name, last_name, birth_date::text, contact_email, city, situation, phone_end,
                   hidden_fields
              FROM user_details WHERE user_id = $1`,
  photo: `SELECT encode(image, 'base64') AS jpeg_base64, created_at
            FROM user_avatars WHERE user_id = $1`,
  contacts: `SELECT p.username_normalized AS username, c.created_at
               FROM user_contacts c JOIN user_profiles p ON p.user_id = c.contact_id
              WHERE c.owner_id = $1`,
  // Kept as fingerprints only: how many, not which.
  phonebookNumbers: 'SELECT count(*)::int AS count FROM phonebook_entries WHERE user_id = $1',
  nearbyPosition: `SELECT latitude, longitude, expires_at FROM nearby_positions
                    WHERE user_id = $1 AND expires_at > now()`,
  supportRequests: `SELECT category, details, created_at FROM support_requests WHERE user_id = $1`,
  reportsMade: 'SELECT reason_code, details, created_at FROM user_reports WHERE reporter_id = $1',
  privacy: `SELECT discoverable_by, invitable_by, avatar_visibility, bio_visibility,
                   presence_visibility, story_visibility, read_receipts_enabled, typing_enabled,
                   profile_capture_enabled
              FROM user_privacy_settings WHERE user_id = $1`,
  presence: `SELECT last_seen_at FROM users WHERE id = $1`,
  devices: `SELECT platform, status, last_active_on, created_at
              FROM user_devices WHERE user_id = $1 ORDER BY created_at`,
  chats: `SELECT c.kind, m.role, m.joined_at, m.left_at
            FROM chat_members m JOIN chats c ON c.id = m.chat_id
           WHERE m.user_id = $1 ORDER BY m.joined_at`,
  channels: `SELECT c.name, c.handle, m.role, m.muted, m.created_at
               FROM channel_members m JOIN channels c ON c.id = m.channel_id
              WHERE m.user_id = $1 ORDER BY m.created_at`,
  channelPosts: `SELECT public_text, publish_at, edited_at FROM channel_posts
                  WHERE author_id = $1 ORDER BY publish_at`,
  channelComments: `SELECT public_text, created_at FROM channel_comments
                     WHERE author_id = $1 ORDER BY created_at`,
  channelReactions: `SELECT emoji, created_at FROM channel_post_reactions WHERE user_id = $1`,
  giftCodes: `SELECT g.code, g.months, r.created_at FROM gift_redemptions r
                JOIN gift_codes g ON g.id = r.gift_id WHERE r.user_id = $1`,
  channelReports: `SELECT reason_code, created_at FROM channel_reports WHERE reporter_id = $1`,
  blocked: `SELECT p.username_normalized AS username, b.created_at
              FROM user_blocks b JOIN user_profiles p ON p.user_id = b.blocked_id
             WHERE b.blocker_id = $1`,
  calls: `SELECT s.media, s.created_at, p.joined_at, p.left_at
            FROM call_participants p JOIN call_sessions s ON s.id = p.call_id
           WHERE p.user_id = $1 ORDER BY s.created_at`,
  meetings: 'SELECT code, created_at, expires_at FROM meetings WHERE host_id = $1',
  files: `SELECT byte_size, created_at, expires_at
            FROM attachment_uploads WHERE user_id = $1`,
  backup: `SELECT created_at FROM account_recovery_options
            WHERE user_id = $1 AND method = 'encrypted_backup'`,
  securityEvents: `SELECT event_code, created_at FROM security_events
                    WHERE user_id = $1 ORDER BY created_at`,
};

@Injectable()
export class AccountDataService {
  constructor(
    @Inject(PG_POOL) private readonly pool: pg.Pool,
    @Inject(PinService) private readonly pins: PinService,
    @Inject(GroupsService) private readonly groups: GroupsService,
    @Inject(MediaService) private readonly media: MediaService,
    @Inject(BackupService) private readonly backups: BackupService,
  ) {}

  async export(userId: string): Promise<AccountExport> {
    const data: Record<string, unknown[]> = {};
    for (const [subject, sql] of Object.entries(EXPORT)) {
      data[subject] = (await this.pool.query(sql, [userId])).rows;
    }
    return { createdAt: new Date().toISOString(), data };
  }

  /** At once and for good: nothing personal is left behind. */
  async remove(userId: string, body: DeleteAccountBody): Promise<void> {
    const { rows } = await this.pool.query<{ username: string }>(
      'SELECT username_normalized AS username FROM user_profiles WHERE user_id = $1',
      [userId],
    );
    const username = rows[0]?.username ?? '';
    if (body.username.trim().replace(/^@/, '').toLowerCase() !== username) {
      throw new BadRequestException();
    }
    await this.pins.confirm(userId, body.pin);

    // Leaving first: each group gets another owner and hears of it.
    await this.groups.leaveAll(userId);
    await this.media.eraseOf(userId);
    await this.backups.remove(userId);

    const client = await this.pool.connect();
    try {
      await client.query('BEGIN');
      if (username) {
        // Nobody can take the name at once and pass for this person.
        await client.query(
          `INSERT INTO username_history (user_id, username_normalized, reserved_until)
           VALUES ($1, $2, now() + make_interval(days => $3))`,
          [userId, username, RESERVED_DAYS],
        );
      }
      await client.query(
        `DELETE FROM chats WHERE kind = 'direct'
            AND id IN (SELECT chat_id FROM chat_members WHERE user_id = $1)`,
        [userId],
      );
      const former = await client.query<{ chat_id: string }>(
        'SELECT chat_id FROM chat_members WHERE user_id = $1',
        [userId],
      );
      await client.query('DELETE FROM users WHERE id = $1', [userId]);
      // An empty shell keeps the random id in the groups it was in, so that
      // their members can tell its old keys from a stranger's and remove them.
      if (former.rowCount) {
        await client.query(`INSERT INTO users (id, status) VALUES ($1, 'deleted')`, [userId]);
        await client.query(
          `INSERT INTO chat_members (chat_id, user_id, left_at)
           SELECT unnest($2::uuid[]), $1, now()`,
          [userId, former.rows.map((row) => row.chat_id)],
        );
      }
      await client.query(
        `INSERT INTO data_deletion_jobs (user_id, status, scheduled_at, completed_at)
         VALUES ($1, 'completed', now(), now())`,
        [userId],
      );
      await client.query('COMMIT');
    } catch (error) {
      await client.query('ROLLBACK');
      throw error;
    } finally {
      client.release();
    }
  }
}
