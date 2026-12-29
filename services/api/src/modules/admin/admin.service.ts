import { BadRequestException, Inject, Injectable, NotFoundException } from '@nestjs/common';
import type pg from 'pg';
import { PG_POOL } from '../../database/pg-pool.token.js';
import { compareVersions } from '../meta/version.js';
import {
  SWITCHES,
  type AnnouncementBody,
  type Announcement,
  type ChannelModeration,
  type ChannelReportDecision,
  type UserReportDecision,
  type VersionsBody,
} from './dto.js';

type Rows = Record<string, unknown>[];

const USER = `
  SELECT u.id, u.status, u.created_at AS "createdAt",
         p.username_normalized AS username, p.display_name AS "displayName",
         EXISTS (SELECT 1 FROM admin_accounts a WHERE a.user_id = u.id) AS admin,
         (SELECT max(d.last_active_on)::text FROM user_devices d WHERE d.user_id = u.id) AS "lastActiveOn",
         (SELECT count(*)::int FROM user_devices d
           WHERE d.user_id = u.id AND d.status <> 'revoked') AS devices,
         (SELECT count(*)::int FROM user_reports r
           WHERE r.reported_id = u.id AND r.status IN ('open', 'reviewing')) AS reports
    FROM users u LEFT JOIN user_profiles p ON p.user_id = u.id`;

const ANNOUNCEMENT = `id, title, public_text AS text, tone,
  created_at AS "createdAt", expires_at AS "expiresAt"`;

/**
 * What those who run the service may see and do. Never a message, a file or a
 * status: they are encrypted on the devices. Every change is written to the log.
 */
@Injectable()
export class AdminService {
  constructor(@Inject(PG_POOL) private readonly pool: pg.Pool) {}

  async overview(): Promise<Record<string, unknown>> {
    const started = performance.now();
    await this.pool.query('SELECT 1');
    const latencyMs = Math.round(performance.now() - started);
    const counts = await this.pool.query<Record<string, number>>(
      `SELECT
         (SELECT count(*)::int FROM users WHERE status <> 'deleted') AS accounts,
         (SELECT count(*)::int FROM users WHERE status = 'suspended') AS suspended,
         (SELECT count(*)::int FROM users WHERE created_at > now() - interval '1 day') AS "newToday",
         (SELECT count(*)::int FROM users WHERE created_at > now() - interval '7 days') AS "newWeek",
         (SELECT count(DISTINCT user_id)::int FROM user_devices
           WHERE last_active_on > current_date - 7 AND status <> 'revoked') AS "activeWeek",
         (SELECT count(*)::int FROM chats WHERE kind = 'direct') AS chats,
         (SELECT count(*)::int FROM chats WHERE kind = 'group') AS groups,
         (SELECT count(*)::int FROM channels WHERE kind = 'channel') AS channels,
         (SELECT count(*)::int FROM channels WHERE kind = 'group') AS "publicGroups",
         (SELECT count(*)::int FROM channel_posts WHERE publish_at <= now()) AS posts,
         (SELECT count(*)::int FROM message_envelopes) AS waiting,
         (SELECT coalesce(sum(byte_size), 0)::float8 FROM attachment_uploads) AS "fileBytes",
         (SELECT pg_database_size(current_database())::float8) AS "databaseBytes",
         (SELECT count(*)::int FROM user_reports WHERE status IN ('open', 'reviewing'))
           + (SELECT count(*)::int FROM channel_reports WHERE resolved_at IS NULL) AS "openReports",
         (SELECT count(*)::int FROM support_requests WHERE handled_at IS NULL) AS "openSupport"`,
    );
    const platforms = await this.pool.query<{ platform: string; n: number }>(
      `SELECT platform, count(*)::int AS n FROM user_devices
        WHERE status <> 'revoked' GROUP BY platform ORDER BY n DESC`,
    );
    const signups = await this.pool.query<{ day: string; n: number }>(
      `SELECT d::date::text AS day, count(u.id)::int AS n
         FROM generate_series(current_date - 13, current_date, interval '1 day') d
         LEFT JOIN users u ON u.created_at >= d AND u.created_at < d + interval '1 day'
        GROUP BY d ORDER BY d`,
    );
    return {
      ...counts.rows[0],
      latencyMs,
      platforms: platforms.rows,
      signups: signups.rows,
    };
  }

  /** Newest first; [query] starts a username or appears in a name. */
  async users(query: string, status: string): Promise<Rows> {
    const word = query
      .trim()
      .replace(/^@/, '')
      .slice(0, 40)
      .replace(/[\\%_]/g, '\\$&');
    const { rows } = await this.pool.query<Record<string, unknown>>(
      `${USER}
        WHERE u.status <> 'deleted'
          AND ($1 = '' OR p.username_normalized LIKE lower($1) || '%'
               OR p.display_name ILIKE '%' || $1 || '%')
          AND ($2 = '' OR u.status = $2)
        ORDER BY u.created_at DESC LIMIT 100`,
      [word, status],
    );
    return rows;
  }

  async suspend(admin: string, userId: string): Promise<void> {
    await this.transaction(async (db) => {
      // Those who run the service cannot lock one another, or themselves, out.
      const { rowCount } = await db.query(
        `UPDATE users SET status = 'suspended'
          WHERE id = $1 AND status = 'active'
            AND NOT EXISTS (SELECT 1 FROM admin_accounts a WHERE a.user_id = $1)`,
        [userId],
      );
      if (!rowCount) throw new NotFoundException();
      await this.endSessions(db, userId);
      await this.log(db, admin, 'user.suspended', userId);
    });
  }

  async reactivate(admin: string, userId: string): Promise<void> {
    const { rowCount } = await this.pool.query(
      `UPDATE users SET status = 'active' WHERE id = $1 AND status = 'suspended'`,
      [userId],
    );
    if (!rowCount) throw new NotFoundException();
    await this.log(this.pool, admin, 'user.reactivated', userId);
  }

  async signOut(admin: string, userId: string): Promise<void> {
    await this.exists('SELECT 1 FROM users WHERE id = $1', userId);
    await this.endSessions(this.pool, userId);
    await this.log(this.pool, admin, 'user.signed_out', userId);
  }

  async removePhoto(admin: string, userId: string): Promise<void> {
    const { rowCount } = await this.pool.query('DELETE FROM user_avatars WHERE user_id = $1', [
      userId,
    ]);
    if (!rowCount) throw new NotFoundException();
    await this.log(this.pool, admin, 'user.photo_removed', userId);
  }

  /** Those still waiting for a decision, about people and about channels. */
  async reports(): Promise<Rows> {
    const { rows } = await this.pool.query<Record<string, unknown>>(
      `SELECT * FROM (
         SELECT r.id, 'user' AS kind, r.reason_code AS reason, r.details, r.created_at AS "createdAt",
                p.username_normalized AS target, p.display_name AS "targetName",
                NULL AS excerpt, false AS "hasPost"
           FROM user_reports r LEFT JOIN user_profiles p ON p.user_id = r.reported_id
          WHERE r.status IN ('open', 'reviewing')
         UNION ALL
         SELECT r.id, 'channel', r.reason_code, NULL, r.created_at, c.handle, c.name,
                left(k.public_text, 300), r.post_id IS NOT NULL
           FROM channel_reports r JOIN channels c ON c.id = r.channel_id
           LEFT JOIN channel_posts k ON k.id = r.post_id
          WHERE r.resolved_at IS NULL
       ) all_reports ORDER BY "createdAt" LIMIT 200`,
    );
    return rows;
  }

  async decideUserReport(admin: string, id: string, body: UserReportDecision): Promise<void> {
    const { rows } = await this.pool.query<{ reported_id: string | null }>(
      `SELECT reported_id FROM user_reports WHERE id = $1 AND status IN ('open', 'reviewing')`,
      [id],
    );
    if (!rows[0]) throw new NotFoundException();
    const reported = rows[0].reported_id;
    if (body.decision === 'suspend') {
      if (!reported) throw new NotFoundException();
      await this.suspend(admin, reported);
      // One decision settles every report about this account.
      await this.pool.query(
        `UPDATE user_reports SET status = 'actioned'
          WHERE reported_id = $1 AND status IN ('open', 'reviewing')`,
        [reported],
      );
    } else {
      await this.pool.query(`UPDATE user_reports SET status = 'dismissed' WHERE id = $1`, [id]);
    }
    await this.log(this.pool, admin, `report.user_${body.decision}`, id);
  }

  async decideChannelReport(admin: string, id: string, body: ChannelReportDecision): Promise<void> {
    await this.transaction(async (db) => {
      const { rows } = await db.query<{ channel_id: string; post_id: string | null }>(
        `SELECT channel_id, post_id FROM channel_reports
          WHERE id = $1 AND resolved_at IS NULL FOR UPDATE`,
        [id],
      );
      const report = rows[0];
      if (!report) throw new NotFoundException();
      if (body.decision === 'remove_post') {
        if (!report.post_id) throw new BadRequestException();
        // The other reports of this publication are settled with it.
        await db.query('UPDATE channel_reports SET resolved_at = now() WHERE post_id = $1', [
          report.post_id,
        ]);
        await db.query('DELETE FROM channel_posts WHERE id = $1', [report.post_id]);
      } else if (body.decision === 'suspend_channel') {
        await db.query('UPDATE channels SET suspended = true WHERE id = $1', [report.channel_id]);
        await db.query('UPDATE channel_reports SET resolved_at = now() WHERE channel_id = $1', [
          report.channel_id,
        ]);
      }
      await db.query(
        'UPDATE channel_reports SET resolved_at = now() WHERE id = $1 AND resolved_at IS NULL',
        [id],
      );
      await this.log(db, admin, `report.channel_${body.decision}`, report.channel_id);
    });
  }

  async channels(query: string): Promise<Rows> {
    const word = query
      .trim()
      .replace(/^@/, '')
      .slice(0, 60)
      .replace(/[\\%_]/g, '\\$&');
    // A private channel is listed by name only: its invitation code never is.
    const { rows } = await this.pool.query<Record<string, unknown>>(
      `SELECT c.id, c.kind, c.handle, c.name, c.description, c.verified, c.suspended,
              c.created_at AS "createdAt",
              (SELECT count(*)::int FROM channel_members m
                WHERE m.channel_id = c.id AND m.role <> 'banned') AS subscribers,
              (SELECT count(*)::int FROM channel_posts p WHERE p.channel_id = c.id) AS posts
         FROM channels c
        WHERE $1 = '' OR c.handle LIKE lower($1) || '%' OR c.name ILIKE '%' || $1 || '%'
        ORDER BY subscribers DESC, c.created_at DESC LIMIT 100`,
      [word],
    );
    return rows;
  }

  async moderate(admin: string, channelId: string, body: ChannelModeration): Promise<void> {
    const { rowCount } = await this.pool.query(
      `UPDATE channels SET verified = coalesce($2, verified), suspended = coalesce($3, suspended)
        WHERE id = $1`,
      [channelId, body.verified ?? null, body.suspended ?? null],
    );
    if (!rowCount) throw new NotFoundException();
    if (body.verified !== undefined) {
      const code = body.verified ? 'channel.verified' : 'channel.unverified';
      await this.log(this.pool, admin, code, channelId);
    }
    if (body.suspended !== undefined) {
      const code = body.suspended ? 'channel.suspended' : 'channel.restored';
      await this.log(this.pool, admin, code, channelId);
    }
  }

  /** Waiting ones first, the oldest of them on top. */
  async support(): Promise<Rows> {
    const { rows } = await this.pool.query<Record<string, unknown>>(
      `SELECT s.id, s.category, s.details, s.reply, s.created_at AS "createdAt",
              s.handled_at AS "handledAt", p.username_normalized AS username,
              p.display_name AS "displayName"
         FROM support_requests s LEFT JOIN user_profiles p ON p.user_id = s.user_id
        ORDER BY s.handled_at IS NOT NULL,
                 CASE WHEN s.handled_at IS NULL THEN s.created_at END,
                 s.handled_at DESC
        LIMIT 200`,
    );
    return rows;
  }

  async answer(admin: string, id: string, reply: string): Promise<void> {
    const { rowCount } = await this.pool.query(
      `UPDATE support_requests SET reply = coalesce($2, reply), handled_at = now() WHERE id = $1`,
      [id, reply.trim() || null],
    );
    if (!rowCount) throw new NotFoundException();
    await this.log(this.pool, admin, 'support.handled', id);
  }

  /** What one asked the team, with its answers. */
  async myRequests(userId: string): Promise<Rows> {
    const { rows } = await this.pool.query<Record<string, unknown>>(
      `SELECT category, details, reply, created_at AS "createdAt", handled_at AS "handledAt"
         FROM support_requests WHERE user_id = $1 ORDER BY created_at DESC LIMIT 50`,
      [userId],
    );
    return rows;
  }

  async announcements(): Promise<Announcement[]> {
    const { rows } = await this.pool.query<Announcement>(
      `SELECT ${ANNOUNCEMENT} FROM announcements WHERE expires_at > now()
        ORDER BY created_at DESC LIMIT 20`,
    );
    return rows;
  }

  async announce(admin: string, body: AnnouncementBody): Promise<Announcement> {
    const title = body.title.trim();
    const text = body.text.trim();
    if (!title || !text) throw new BadRequestException();
    const { rows } = await this.pool.query<Announcement>(
      `INSERT INTO announcements (title, public_text, tone, created_by, expires_at)
       VALUES ($1, $2, $3, $4, now() + make_interval(days => $5))
       RETURNING ${ANNOUNCEMENT}`,
      [title, text, body.tone, admin, body.days],
    );
    await this.log(this.pool, admin, 'announcement.published', rows[0]!.id);
    return rows[0]!;
  }

  async withdraw(admin: string, id: string): Promise<void> {
    const { rowCount } = await this.pool.query('DELETE FROM announcements WHERE id = $1', [id]);
    if (!rowCount) throw new NotFoundException();
    await this.log(this.pool, admin, 'announcement.withdrawn', id);
  }

  async settings(): Promise<Record<string, unknown>> {
    const on = await this.pool.query<{ key: string }>(
      'SELECT key FROM feature_flags WHERE enabled',
    );
    const versions = await this.pool.query(
      `SELECT platform, minimum_version AS minimum, latest_version AS latest
         FROM app_versions ORDER BY platform`,
    );
    const enabled = new Set(on.rows.map((row) => row.key));
    return {
      switches: SWITCHES.map((key) => ({ key, enabled: enabled.has(key) })),
      versions: versions.rows,
    };
  }

  async setSwitch(admin: string, key: string, enabled: boolean): Promise<void> {
    if (!(SWITCHES as readonly string[]).includes(key)) throw new NotFoundException();
    await this.pool.query(
      `INSERT INTO feature_flags (key, enabled) VALUES ($1, $2)
       ON CONFLICT (key) DO UPDATE SET enabled = excluded.enabled`,
      [key, enabled],
    );
    const action = enabled ? 'switch.on' : 'switch.off';
    await this.log(this.pool, admin, `${action}.${key}`, null);
  }

  async setVersions(admin: string, platform: string, body: VersionsBody): Promise<void> {
    // A minimum above the latest would shut every installation out.
    if (compareVersions(body.minimum, body.latest) > 0) throw new BadRequestException();
    const { rowCount } = await this.pool.query(
      'UPDATE app_versions SET minimum_version = $2, latest_version = $3 WHERE platform = $1',
      [platform, body.minimum, body.latest],
    );
    if (!rowCount) throw new NotFoundException();
    await this.log(this.pool, admin, `versions.${platform}`, null);
  }

  async journal(): Promise<Rows> {
    const { rows } = await this.pool.query<Record<string, unknown>>(
      `SELECT l.action_code AS action, l.created_at AS "createdAt",
              p.username_normalized AS admin, t.username_normalized AS target
         FROM admin_audit_logs l
         LEFT JOIN user_profiles p ON p.user_id::text = l.admin_ref
         LEFT JOIN user_profiles t ON t.user_id = l.target_id
        ORDER BY l.created_at DESC LIMIT 200`,
    );
    return rows;
  }

  private async endSessions(db: pg.Pool | pg.PoolClient, userId: string): Promise<void> {
    await db.query(
      'UPDATE device_sessions SET revoked_at = now() WHERE user_id = $1 AND revoked_at IS NULL',
      [userId],
    );
  }

  private async exists(sql: string, id: string): Promise<void> {
    const { rowCount } = await this.pool.query(sql, [id]);
    if (!rowCount) throw new NotFoundException();
  }

  private async log(
    db: pg.Pool | pg.PoolClient,
    admin: string,
    action: string,
    target: string | null,
  ): Promise<void> {
    await db.query(
      'INSERT INTO admin_audit_logs (admin_ref, action_code, target_id) VALUES ($1, $2, $3)',
      [admin, action, target],
    );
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
