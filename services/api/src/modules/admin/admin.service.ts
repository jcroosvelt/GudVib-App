import {
  BadRequestException,
  ForbiddenException,
  Inject,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import type pg from 'pg';
import { PG_POOL } from '../../database/pg-pool.token.js';
import { MaintenanceService } from '../maintenance/maintenance.service.js';
import type { Platform } from '../meta/compatibility.dto.js';
import { compareVersions } from '../meta/version.js';
import type {
  AnnouncementBody,
  ChannelFlagsBody,
  DecisionBody,
  SwitchesBody,
  VersionBody,
} from './dto.js';
import { SWITCHES, switchedOn, type Switch } from './switches.js';

type Row = Record<string, unknown>;

/** `%` and `_` typed by the administrator are only characters. */
const like = (value: string) =>
  `%${value
    .trim()
    .slice(0, 60)
    .replace(/[\\%_]/g, '\\$&')}%`;

/**
 * What the team sees and decides. It never reaches an encrypted conversation,
 * group or status: the server cannot read them. Every decision is logged.
 */
@Injectable()
export class AdminService {
  constructor(
    @Inject(PG_POOL) private readonly pool: pg.Pool,
    @Inject(MaintenanceService) private readonly maintenance: MaintenanceService,
  ) {}

  async isAdmin(userId: string): Promise<boolean> {
    const { rowCount } = await this.pool.query('SELECT 1 FROM admin_accounts WHERE user_id = $1', [
      userId,
    ]);
    return Boolean(rowCount);
  }

  async overview(): Promise<Row> {
    const totals = await this.pool.query<Row>(`
      SELECT
        (SELECT count(*)::int FROM users WHERE status <> 'deleted') AS users,
        (SELECT count(*)::int FROM users
          WHERE status <> 'deleted' AND created_at > now() - interval '24 hours') AS "newToday",
        (SELECT count(*)::int FROM users
          WHERE status <> 'deleted' AND created_at > now() - interval '7 days') AS "newWeek",
        (SELECT count(*)::int FROM users WHERE status = 'suspended') AS suspended,
        (SELECT count(DISTINCT user_id)::int FROM user_devices
          WHERE status <> 'revoked' AND last_active_on >= current_date - 6) AS "activeWeek",
        (SELECT count(*)::int FROM user_devices WHERE status <> 'revoked') AS devices,
        (SELECT count(*)::int FROM chats WHERE kind = 'group') AS groups,
        (SELECT count(*)::int FROM channels) AS channels,
        (SELECT count(*)::int FROM channel_posts) AS posts,
        (SELECT count(*)::int FROM message_envelopes) AS "waitingMessages",
        (SELECT count(*)::int FROM user_reports WHERE status IN ('open', 'reviewing'))
          + (SELECT count(*)::int FROM channel_reports WHERE resolved_at IS NULL) AS "openReports",
        (SELECT count(*)::int FROM support_requests WHERE closed_at IS NULL) AS "openSupport",
        pg_database_size(current_database())::float8 AS "databaseBytes"`);
    const signups = await this.pool.query<{ day: string; count: number }>(`
      SELECT to_char(d, 'YYYY-MM-DD') AS day, count(u.id)::int AS count
        FROM generate_series(current_date - 13, current_date, interval '1 day') d
        LEFT JOIN users u ON u.created_at >= d AND u.created_at < d + interval '1 day'
                         AND u.status <> 'deleted'
       GROUP BY d ORDER BY d`);
    return { ...totals.rows[0], signups: signups.rows };
  }

  async users(query: string): Promise<Row[]> {
    const { rows } = await this.pool.query<Row>(
      `SELECT u.id, p.username_normalized AS username, p.display_name AS "displayName",
              u.status, u.created_at AS "createdAt",
              (SELECT count(*)::int FROM user_devices d
                WHERE d.user_id = u.id AND d.status <> 'revoked') AS devices,
              (SELECT max(d.last_active_on)::text FROM user_devices d
                WHERE d.user_id = u.id) AS "lastActiveOn",
              (SELECT count(*)::int FROM user_reports r WHERE r.reported_id = u.id) AS reports,
              EXISTS (SELECT 1 FROM admin_accounts a WHERE a.user_id = u.id) AS admin
         FROM users u LEFT JOIN user_profiles p ON p.user_id = u.id
        WHERE u.status <> 'deleted'
          AND ($1 = '%%' OR p.username_normalized ILIKE $1 OR p.display_name ILIKE $1)
        ORDER BY u.created_at DESC LIMIT 100`,
      [like(query.replace(/^@/, ''))],
    );
    return rows;
  }

  /** Suspended: signed out everywhere and hidden, nothing erased. */
  async setSuspended(adminId: string, userId: string, suspended: boolean): Promise<void> {
    await this.notAnAdmin(userId);
    const { rowCount } = await this.pool.query(
      `UPDATE users SET status = $2, security_version = security_version + 1
        WHERE id = $1 AND status = $3`,
      [userId, suspended ? 'suspended' : 'active', suspended ? 'active' : 'suspended'],
    );
    if (!rowCount) throw new NotFoundException();
    if (suspended) await this.endSessions(userId);
    await this.log(adminId, suspended ? 'user.suspended' : 'user.reactivated', userId);
  }

  async signOut(adminId: string, userId: string): Promise<void> {
    await this.notAnAdmin(userId);
    await this.endSessions(userId);
    await this.log(adminId, 'user.signed_out', userId);
  }

  async reports(): Promise<{ accounts: Row[]; channels: Row[] }> {
    const accounts = await this.pool.query<Row>(`
      SELECT r.id, r.reason_code AS reason, r.details, r.created_at AS "createdAt",
             r.reported_id AS "reportedId", p.username_normalized AS reported,
             q.username_normalized AS reporter, u.status AS "reportedStatus"
        FROM user_reports r
        LEFT JOIN users u ON u.id = r.reported_id
        LEFT JOIN user_profiles p ON p.user_id = r.reported_id
        LEFT JOIN user_profiles q ON q.user_id = r.reporter_id
       WHERE r.status IN ('open', 'reviewing')
       ORDER BY r.created_at LIMIT 100`);
    const channels = await this.pool.query<Row>(`
      SELECT r.id, r.reason_code AS reason, r.created_at AS "createdAt",
             r.channel_id AS "channelId", c.name AS channel, c.suspended,
             r.post_id AS "postId", o.public_text AS "postText"
        FROM channel_reports r
        JOIN channels c ON c.id = r.channel_id
        LEFT JOIN channel_posts o ON o.id = r.post_id
       WHERE r.resolved_at IS NULL
       ORDER BY r.created_at LIMIT 100`);
    return { accounts: accounts.rows, channels: channels.rows };
  }

  async decideAccountReport(adminId: string, id: string, body: DecisionBody): Promise<void> {
    const { rowCount } = await this.pool.query(
      `UPDATE user_reports SET status = $2, updated_at = now()
        WHERE id = $1 AND status IN ('open', 'reviewing')`,
      [id, body.decision],
    );
    if (!rowCount) throw new NotFoundException();
    await this.log(adminId, `report.${body.decision}`, id);
  }

  async resolveChannelReport(adminId: string, id: string): Promise<void> {
    const { rowCount } = await this.pool.query(
      'UPDATE channel_reports SET resolved_at = now() WHERE id = $1 AND resolved_at IS NULL',
      [id],
    );
    if (!rowCount) throw new NotFoundException();
    await this.log(adminId, 'report.resolved', id);
  }

  /** Public channels, and the private ones someone reported. */
  async channels(query: string): Promise<Row[]> {
    const { rows } = await this.pool.query<Row>(
      `SELECT c.id, c.name, c.handle, c.verified, c.suspended, c.created_at AS "createdAt",
              (SELECT count(*)::int FROM channel_members m WHERE m.channel_id = c.id)
                AS subscribers,
              (SELECT count(*)::int FROM channel_posts o WHERE o.channel_id = c.id) AS posts,
              (SELECT count(*)::int FROM channel_reports r
                WHERE r.channel_id = c.id AND r.resolved_at IS NULL) AS reports
         FROM channels c
        WHERE (c.handle IS NOT NULL OR c.suspended
               OR EXISTS (SELECT 1 FROM channel_reports r WHERE r.channel_id = c.id))
          AND (c.name ILIKE $1 OR coalesce(c.handle, '') ILIKE $1)
        ORDER BY reports DESC, subscribers DESC, c.created_at DESC LIMIT 100`,
      [like(query.replace(/^@/, ''))],
    );
    return rows;
  }

  async setChannel(adminId: string, id: string, body: ChannelFlagsBody): Promise<void> {
    const { rowCount } = await this.pool.query(
      `UPDATE channels SET verified = coalesce($2, verified), suspended = coalesce($3, suspended)
        WHERE id = $1`,
      [id, body.verified ?? null, body.suspended ?? null],
    );
    if (!rowCount) throw new NotFoundException();
    if (body.verified != null) {
      await this.log(adminId, body.verified ? 'channel.verified' : 'channel.unverified', id);
    }
    if (body.suspended != null) {
      await this.log(adminId, body.suspended ? 'channel.suspended' : 'channel.restored', id);
    }
  }

  /** Only a publication someone reported. */
  async removePost(adminId: string, postId: string): Promise<void> {
    const client = await this.pool.connect();
    try {
      await client.query('BEGIN');
      const reported = await client.query(
        `UPDATE channel_reports SET resolved_at = coalesce(resolved_at, now())
          WHERE post_id = $1`,
        [postId],
      );
      if (!reported.rowCount) throw new NotFoundException();
      await client.query('DELETE FROM channel_posts WHERE id = $1', [postId]);
      await client.query('COMMIT');
    } catch (error) {
      await client.query('ROLLBACK');
      throw error;
    } finally {
      client.release();
    }
    await this.log(adminId, 'post.removed', postId);
  }

  async support(): Promise<Row[]> {
    const { rows } = await this.pool.query<Row>(`
      SELECT s.id, s.category, s.details AS request, s.reply, s.created_at AS "createdAt",
             s.closed_at IS NOT NULL AS closed, p.username_normalized AS username
        FROM support_requests s LEFT JOIN user_profiles p ON p.user_id = s.user_id
       ORDER BY s.closed_at IS NOT NULL, s.created_at DESC LIMIT 100`);
    return rows;
  }

  async reply(adminId: string, id: string, reply: string): Promise<void> {
    const text = reply.trim();
    if (!text) throw new BadRequestException();
    const { rowCount } = await this.pool.query(
      'UPDATE support_requests SET reply = $2, closed_at = now() WHERE id = $1',
      [id, text],
    );
    if (!rowCount) throw new NotFoundException();
    await this.log(adminId, 'support.answered', id);
  }

  async close(adminId: string, id: string): Promise<void> {
    const { rowCount } = await this.pool.query(
      'UPDATE support_requests SET closed_at = now() WHERE id = $1 AND closed_at IS NULL',
      [id],
    );
    if (!rowCount) throw new NotFoundException();
    await this.log(adminId, 'support.closed', id);
  }

  /** Those still up, the newest first. */
  async announcements(): Promise<Row[]> {
    const { rows } = await this.pool.query<Row>(`
      SELECT id, title, public_text AS text, level,
             created_at AS "createdAt", expires_at AS "expiresAt"
        FROM announcements WHERE expires_at > now()
       ORDER BY created_at DESC LIMIT 20`);
    return rows;
  }

  async announce(adminId: string, body: AnnouncementBody): Promise<void> {
    const title = body.title.trim();
    const text = body.text.trim();
    if (!title || !text) throw new BadRequestException();
    const { rows } = await this.pool.query<{ id: string }>(
      `INSERT INTO announcements (title, public_text, level, expires_at)
       VALUES ($1, $2, $3, now() + make_interval(days => $4)) RETURNING id`,
      [title, text, body.level, body.days],
    );
    await this.log(adminId, 'announcement.published', rows[0]!.id);
  }

  async withdraw(adminId: string, id: string): Promise<void> {
    const { rowCount } = await this.pool.query('DELETE FROM announcements WHERE id = $1', [id]);
    if (!rowCount) throw new NotFoundException();
    await this.log(adminId, 'announcement.withdrawn', id);
  }

  async settings(): Promise<Row> {
    const switches: Row = {};
    for (const name of Object.keys(SWITCHES) as Switch[]) {
      switches[name] = await switchedOn(this.pool, name);
    }
    const versions = await this.pool.query<Row>(
      `SELECT platform, minimum_version AS "minimumVersion", latest_version AS "latestVersion"
         FROM app_versions ORDER BY platform`,
    );
    return { switches, versions: versions.rows };
  }

  async setSwitches(adminId: string, body: SwitchesBody): Promise<void> {
    for (const name of Object.keys(SWITCHES) as Switch[]) {
      const value = body[name];
      if (value == null) continue;
      await this.pool.query(
        `INSERT INTO feature_flags (key, enabled) VALUES ($1, $2)
         ON CONFLICT (key) DO UPDATE SET enabled = $2`,
        [SWITCHES[name], value],
      );
      await this.log(adminId, value ? 'switch.on' : 'switch.off', null);
    }
  }

  async setVersion(adminId: string, platform: Platform, body: VersionBody): Promise<void> {
    // Otherwise the newest application there is would be refused.
    if (compareVersions(body.minimumVersion, body.latestVersion) > 0) {
      throw new BadRequestException();
    }
    await this.pool.query(
      'UPDATE app_versions SET minimum_version = $2, latest_version = $3 WHERE platform = $1',
      [platform, body.minimumVersion, body.latestVersion],
    );
    await this.log(adminId, 'version.changed', null);
  }

  async audit(): Promise<Row[]> {
    const { rows } = await this.pool.query<Row>(
      `SELECT a.action_code AS action, a.created_at AS at, p.username_normalized AS admin
         FROM admin_audit_logs a
         LEFT JOIN user_profiles p ON p.user_id::text = a.admin_ref
        ORDER BY a.created_at DESC LIMIT 100`,
    );
    return rows;
  }

  /** Erases at once what has expired, without waiting for the daily pass. */
  async cleanUp(adminId: string): Promise<void> {
    await this.maintenance.run();
    await this.log(adminId, 'system.cleaned', null);
  }

  private async notAnAdmin(userId: string): Promise<void> {
    if (await this.isAdmin(userId)) throw new ForbiddenException();
  }

  private async endSessions(userId: string): Promise<void> {
    await this.pool.query(
      'UPDATE device_sessions SET revoked_at = now() WHERE user_id = $1 AND revoked_at IS NULL',
      [userId],
    );
  }

  private async log(adminId: string, action: string, target: string | null): Promise<void> {
    await this.pool.query(
      'INSERT INTO admin_audit_logs (admin_ref, action_code, target_id) VALUES ($1, $2, $3)',
      [adminId, action, target],
    );
  }
}
