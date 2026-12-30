// What an administrator may see and do. Never the content of a conversation:
// the server holds only what is encrypted, and what is public by design.

import { randomBytes } from 'node:crypto';
import { BadRequestException, Inject, Injectable, NotFoundException } from '@nestjs/common';
import type pg from 'pg';
import { ENV, type Env } from '../../config/env.js';
import { inGourdes, LEAST_GOURDES } from '../premium/price.js';
import { PG_POOL } from '../../database/pg-pool.token.js';
import { MEDIA_STORE, R2Store, type MediaStore } from '../media/media-store.js';
import { checkLiveKit } from '../meetings/media-rooms.js';
import { PUSH_GATEWAY, type PushGateway } from '../push/push-gateway.js';
import { PushService } from '../push/push.service.js';
import type {
  AdminChannel,
  AdminEntry,
  AdminOverview,
  AdminPremium,
  AdminReport,
  AdminServices,
  AdminSettings,
  AdminUser,
  Announcement,
  AnnouncementBody,
  ChannelActionBody,
  GiftBody,
  PlanBody,
  RateBody,
  ReportDecisionBody,
  UserActionBody,
} from './dto.js';
import { platformSettings } from './platform.js';

/** Signs no one reads wrong: no O, 0, I or 1. */
const GIFT_ALPHABET = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';

const like = (text: string) => `%${text.trim().replace(/[\\%_]/g, '\\$&')}%`;

@Injectable()
export class AdminToolsService {
  constructor(
    @Inject(PG_POOL) private readonly pool: pg.Pool,
    @Inject(ENV) private readonly env: Env,
    @Inject(MEDIA_STORE) private readonly store: MediaStore | null,
    @Inject(PUSH_GATEWAY) private readonly gateway: PushGateway | null,
    @Inject(PushService) private readonly push: PushService,
  ) {}

  async overview(): Promise<AdminOverview> {
    const { rows } = await this.pool.query<Omit<AdminOverview, 'days'>>(`
      SELECT
        (SELECT count(*)::int FROM users WHERE status <> 'deleted') AS accounts,
        (SELECT count(*)::int FROM users WHERE created_at > now() - interval '7 days')
          AS "newAccounts",
        (SELECT count(DISTINCT user_id)::int FROM user_devices
          WHERE last_active_on >= current_date) AS "activeToday",
        (SELECT count(DISTINCT user_id)::int FROM user_devices
          WHERE last_active_on > current_date - 7) AS "activeWeek",
        (SELECT count(*)::int FROM users WHERE status = 'suspended') AS suspended,
        (SELECT count(*)::int FROM users WHERE premium_until > now()) AS premium,
        (SELECT coalesce(sum(amount_htg), 0)::int FROM premium_orders WHERE status = 'paid')
          AS revenue,
        (SELECT coalesce(sum(amount_htg), 0)::int FROM premium_orders
          WHERE status = 'paid' AND paid_at > now() - interval '30 days') AS "revenueMonth",
        (SELECT count(*)::int FROM channels WHERE kind = 'channel' AND official IS NULL) AS channels,
        (SELECT count(*)::int FROM channels WHERE kind = 'group') AS groups,
        (SELECT count(*)::int FROM user_reports WHERE status IN ('open', 'reviewing'))
          + (SELECT count(*)::int FROM channel_reports WHERE status = 'open') AS "openReports",
        (SELECT coalesce(sum(byte_size), 0)::float8 FROM attachment_uploads
          WHERE status <> 'aborted') AS "storageBytes",
        (SELECT count(*)::int FROM call_sessions WHERE created_at >= current_date)
          AS "callsToday",
        (SELECT count(*)::int FROM lives
          WHERE expires_at > now() AND seen_at > now() - interval '2 minutes') AS "livesNow"
    `);
    const { rows: days } = await this.pool.query<{ day: string; accounts: number }>(`
      SELECT to_char(d, 'YYYY-MM-DD') AS day, count(u.id)::int AS accounts
        FROM generate_series(current_date - 13, current_date, interval '1 day') AS d
        LEFT JOIN users u ON u.created_at >= d AND u.created_at < d + interval '1 day'
       GROUP BY d ORDER BY d
    `);
    return { ...rows[0]!, days };
  }

  async users(search = ''): Promise<AdminUser[]> {
    const { rows } = await this.pool.query<
      Omit<AdminUser, 'createdAt' | 'premiumUntil'> & {
        createdAt: Date;
        premiumUntil: Date | null;
      }
    >(
      `SELECT u.id, coalesce(p.username_normalized, '') AS username,
              coalesce(p.display_name, '') AS "displayName",
              u.status = 'suspended' AS suspended, u.is_admin AS admin,
              u.created_at AS "createdAt",
              CASE WHEN u.premium_until > now() THEN u.premium_until END AS "premiumUntil",
              (SELECT count(*)::int FROM user_devices d
                WHERE d.user_id = u.id AND d.status <> 'revoked') AS devices,
              (SELECT count(*)::int FROM user_reports r WHERE r.reported_id = u.id) AS reports
         FROM users u LEFT JOIN user_profiles p ON p.user_id = u.id
        WHERE u.status <> 'deleted'
          AND (p.username_normalized ILIKE $1 OR p.display_name ILIKE $1
               OR ($1 = '%%' AND p.user_id IS NULL))
        ORDER BY u.created_at DESC LIMIT 100`,
      [like(search)],
    );
    return rows.map((row) => ({
      ...row,
      createdAt: row.createdAt.toISOString(),
      premiumUntil: row.premiumUntil?.toISOString() ?? null,
    }));
  }

  async act(adminId: string, userId: string, body: UserActionBody): Promise<void> {
    const { rows } = await this.pool.query<{ admin: boolean }>(
      `SELECT is_admin AS admin FROM users WHERE id = $1 AND status <> 'deleted'`,
      [userId],
    );
    if (!rows[0]) throw new NotFoundException();
    // Nobody shuts an administrator out from here, themselves included.
    if ((body.action === 'suspend' || body.action === 'sign_out') && userId === adminId) {
      throw new BadRequestException({ reason: 'own_account' });
    }
    if (body.action === 'suspend' && rows[0].admin) {
      throw new BadRequestException({ reason: 'administrator' });
    }
    switch (body.action) {
      case 'suspend':
        await this.pool.query(
          `UPDATE users SET status = 'suspended', updated_at = now()
            WHERE id = $1 AND status = 'active'`,
          [userId],
        );
        break;
      case 'restore':
        await this.pool.query(
          `UPDATE users SET status = 'active', updated_at = now()
            WHERE id = $1 AND status = 'suspended'`,
          [userId],
        );
        break;
      case 'sign_out':
        await this.pool.query(
          `UPDATE users SET security_version = security_version + 1 WHERE id = $1`,
          [userId],
        );
        await this.pool.query(
          `UPDATE device_sessions SET revoked_at = now()
            WHERE user_id = $1 AND revoked_at IS NULL`,
          [userId],
        );
        break;
      case 'grant_premium': {
        const months = body.months ?? 1;
        const granted = await this.pool.query<{ until: Date; username: string | null }>(
          `UPDATE users u SET premium_until =
             greatest(coalesce(premium_until, now()), now()) + make_interval(months => $2)
            WHERE u.id = $1
            RETURNING u.premium_until AS until,
              (SELECT username_normalized FROM user_profiles p WHERE p.user_id = u.id) AS username`,
          [userId, months],
        );
        const { until, username } = granted.rows[0]!;
        const length = months === 12 ? '1 an' : `${months} mois`;
        const last = until.toLocaleDateString('fr-FR', { dateStyle: 'long', timeZone: 'UTC' });
        await this.write(
          adminId,
          userId,
          `Salut ${username ? `@${username}` : ''}, nous vous avons offert ${length} ` +
            `de GudVib Premium. Il est actif jusqu’au ${last}. Profitez-en !`,
        );
        break;
      }
      case 'message': {
        const text = body.text?.trim();
        if (!text) throw new BadRequestException();
        await this.write(adminId, userId, text);
        break;
      }
      case 'remove_premium':
        await this.pool.query('UPDATE users SET premium_until = NULL WHERE id = $1', [userId]);
        break;
    }
    await this.log(adminId, `user.${body.action}`, userId);
  }

  /** "@admin" writes to one person, who alone is served it. */
  private async write(adminId: string, userId: string, text: string): Promise<void> {
    const { rows } = await this.pool.query<{ channel: string }>(
      `INSERT INTO channel_posts
         (channel_id, author_id, public_text, comments_enabled, recipient_id)
       SELECT id, $1, $3, false, $2 FROM channels WHERE official = 'admin'
       RETURNING channel_id AS channel`,
      [adminId, userId, text],
    );
    this.push.addressed(rows[0]!.channel, userId);
  }

  async reports(): Promise<AdminReport[]> {
    const { rows } = await this.pool.query<Omit<AdminReport, 'at'> & { at: Date }>(`
      SELECT r.id, 'account' AS kind, r.reason_code AS reason,
             coalesce(r.details, '') AS details,
             coalesce('@' || t.username_normalized, '') AS target,
             coalesce('@' || f.username_normalized, '') AS reporter, r.created_at AS at
        FROM user_reports r
        LEFT JOIN user_profiles t ON t.user_id = r.reported_id
        LEFT JOIN user_profiles f ON f.user_id = r.reporter_id
       WHERE r.status IN ('open', 'reviewing')
      UNION ALL
      SELECT r.id, 'channel', r.reason_code, coalesce(left(p.public_text, 300), ''),
             c.name, coalesce('@' || f.username_normalized, ''), r.created_at
        FROM channel_reports r
        JOIN channels c ON c.id = r.channel_id
        LEFT JOIN channel_posts p ON p.id = r.post_id
        LEFT JOIN user_profiles f ON f.user_id = r.reporter_id
       WHERE r.status = 'open'
       ORDER BY at DESC LIMIT 100
    `);
    return rows.map((row) => ({ ...row, at: row.at.toISOString() }));
  }

  async decide(
    adminId: string,
    kind: 'account' | 'channel',
    id: string,
    body: ReportDecisionBody,
  ): Promise<void> {
    const status = body.decision === 'dismiss' ? 'dismissed' : 'actioned';
    if (kind === 'account') {
      if (body.decision === 'delete_post') throw new BadRequestException();
      const { rows } = await this.pool.query<{ reported: string | null }>(
        'SELECT reported_id AS reported FROM user_reports WHERE id = $1',
        [id],
      );
      if (!rows[0]) throw new NotFoundException();
      if (body.decision === 'act' && rows[0].reported) {
        await this.act(adminId, rows[0].reported, { action: 'suspend' });
      }
      await this.pool.query(
        'UPDATE user_reports SET status = $2, updated_at = now() WHERE id = $1',
        [id, status],
      );
    } else {
      const { rows } = await this.pool.query<{ channel: string; post: string | null }>(
        'SELECT channel_id AS channel, post_id AS post FROM channel_reports WHERE id = $1',
        [id],
      );
      const report = rows[0];
      if (!report) throw new NotFoundException();
      if (body.decision === 'delete_post') {
        if (!report.post) throw new BadRequestException();
        await this.pool.query('DELETE FROM channel_posts WHERE id = $1', [report.post]);
      }
      if (body.decision === 'act') {
        await this.setChannel(adminId, report.channel, { suspended: true });
      }
      await this.pool.query('UPDATE channel_reports SET status = $2 WHERE id = $1', [id, status]);
    }
    await this.log(adminId, `report.${body.decision}`, id);
  }

  async channels(search = ''): Promise<AdminChannel[]> {
    const { rows } = await this.pool.query<AdminChannel>(
      `SELECT c.id, c.kind, c.name, coalesce(c.handle, '') AS handle, c.verified, c.suspended,
              (SELECT count(*)::int FROM channel_members m
                WHERE m.channel_id = c.id AND m.role <> 'banned') AS members
         FROM channels c
        WHERE c.official IS NULL AND (c.name ILIKE $1 OR c.handle ILIKE $1)
        ORDER BY members DESC, c.name LIMIT 100`,
      [like(search)],
    );
    return rows;
  }

  async setChannel(adminId: string, id: string, body: ChannelActionBody): Promise<void> {
    const { rowCount } = await this.pool.query(
      `UPDATE channels SET verified = coalesce($2, verified), suspended = coalesce($3, suspended)
        WHERE id = $1 AND official IS NULL`,
      [id, body.verified ?? null, body.suspended ?? null],
    );
    if (!rowCount) throw new NotFoundException();
    if (body.verified !== undefined) {
      await this.log(adminId, `channel.${body.verified ? 'verify' : 'unverify'}`, id);
    }
    if (body.suspended !== undefined) {
      await this.log(adminId, `channel.${body.suspended ? 'suspend' : 'restore'}`, id);
    }
  }

  async premium(): Promise<AdminPremium> {
    const { rows: plans } = await this.pool.query<AdminPremium['plans'][number]>(
      `SELECT code, months, amount_usd_cents AS "amountUsdCents", amount_htg AS "amountHtg",
              active
         FROM premium_plans ORDER BY months, amount_usd_cents`,
    );
    const { htgPerUsd } = await platformSettings(this.pool);
    for (const plan of plans) {
      if (plan.amountUsdCents !== null) {
        plan.amountHtg = htgPerUsd ? inGourdes(plan.amountUsdCents, htgPerUsd) : null;
      }
    }
    const { rows: payments } = await this.pool.query<
      Omit<AdminPremium['payments'][number], 'at'> & { at: Date }
    >(
      `SELECT coalesce(p.username_normalized, '') AS username, o.amount_htg AS "amountHtg",
              o.amount_usd_cents AS "amountUsdCents",
              o.months, o.method, o.status = 'paid' AS paid, coalesce(o.paid_at, o.created_at) AS at
         FROM premium_orders o LEFT JOIN user_profiles p ON p.user_id = o.user_id
        ORDER BY at DESC LIMIT 50`,
    );
    const { rows: gifts } = await this.pool.query<AdminPremium['gifts'][number]>(
      'SELECT code, months, uses, used, note, active FROM gift_codes ORDER BY created_at DESC LIMIT 50',
    );
    return {
      htgPerUsd,
      plans,
      payments: payments.map((row) => ({ ...row, at: row.at.toISOString() })),
      gifts,
    };
  }

  /** One plan per length: the price of "3 months" is changed by naming it again. */
  async setPlan(adminId: string, body: PlanBody): Promise<void> {
    const { htgPerUsd } = await platformSettings(this.pool);
    if (htgPerUsd && inGourdes(body.amountUsdCents, htgPerUsd) < LEAST_GOURDES) {
      throw new BadRequestException({ reason: 'price_too_low' });
    }
    await this.pool.query(
      `INSERT INTO premium_plans (code, months, amount_usd_cents, active)
       VALUES ('m' || $1::int, $1, $2, $3)
       ON CONFLICT (code) DO UPDATE SET amount_usd_cents = $2, amount_htg = NULL, active = $3`,
      [body.months, body.amountUsdCents, body.active],
    );
    await this.log(adminId, 'premium.plan', null);
  }

  /** Changes what every price comes to in gourdes, at once. */
  async setRate(adminId: string, body: RateBody): Promise<void> {
    await this.pool.query('UPDATE platform_settings SET htg_per_usd = $1', [body.htgPerUsd]);
    await this.log(adminId, 'premium.rate', null);
  }

  async createGift(adminId: string, body: GiftBody): Promise<{ code: string }> {
    const code = [...randomBytes(10)].map((byte) => GIFT_ALPHABET[byte % 32]).join('');
    await this.pool.query(
      'INSERT INTO gift_codes (code, months, uses, note) VALUES ($1, $2, $3, $4)',
      [code, body.months, body.uses, body.note?.trim() ?? ''],
    );
    await this.log(adminId, 'gift.create', null);
    return { code };
  }

  async closeGift(adminId: string, code: string): Promise<void> {
    const { rowCount } = await this.pool.query(
      'UPDATE gift_codes SET active = false WHERE code = $1',
      [code],
    );
    if (!rowCount) throw new NotFoundException();
    await this.log(adminId, 'gift.close', null);
  }

  /** Those still on screen, the newest first. */
  async announcements(): Promise<Announcement[]> {
    const { rows } = await this.pool.query<Omit<Announcement, 'endsAt'> & { endsAt: Date }>(
      `SELECT id, title, notice AS body, ends_at AS "endsAt" FROM announcements
        WHERE ends_at > now() ORDER BY created_at DESC LIMIT 5`,
    );
    return rows.map((row) => ({ ...row, endsAt: row.endsAt.toISOString() }));
  }

  async announce(adminId: string, body: AnnouncementBody): Promise<void> {
    const { rows } = await this.pool.query<{ id: string }>(
      `INSERT INTO announcements (title, notice, ends_at)
       VALUES ($1, $2, now() + make_interval(days => $3)) RETURNING id`,
      [body.title.trim(), body.body.trim(), body.days],
    );
    await this.log(adminId, 'announcement.publish', rows[0]!.id);
  }

  async withdraw(adminId: string, id: string): Promise<void> {
    const { rowCount } = await this.pool.query('DELETE FROM announcements WHERE id = $1', [id]);
    if (!rowCount) throw new NotFoundException();
    await this.log(adminId, 'announcement.withdraw', id);
  }

  settings(): Promise<AdminSettings> {
    return platformSettings(this.pool);
  }

  async saveSettings(adminId: string, body: AdminSettings): Promise<AdminSettings> {
    await this.pool.query(
      `UPDATE platform_settings SET registrations_open = $1, lives_enabled = $2,
              meetings_enabled = $3, payments_open = $4, updated_at = now()`,
      [body.registrationsOpen, body.livesEnabled, body.meetingsEnabled, body.paymentsOpen],
    );
    await this.log(adminId, 'settings.change', null);
    return this.settings();
  }

  /** The state of each service: `ok`, `off`, or the setting to look at. */
  async services(): Promise<AdminServices> {
    const guarded = async (check: () => Promise<string>) => {
      try {
        return await check();
      } catch {
        return 'unreachable';
      }
    };
    return {
      database: await guarded(async () => {
        await this.pool.query('SELECT 1');
        return 'ok';
      }),
      files: await guarded(async () =>
        this.store instanceof R2Store
          ? await this.store.check()
          : (this.env.MEDIA_PROBLEM ?? (this.store ? 'ok' : 'off')),
      ),
      calls: await guarded(async () =>
        this.env.LIVEKIT_URL ? await checkLiveKit(this.env) : (this.env.LIVEKIT_PROBLEM ?? 'off'),
      ),
      notifications: await guarded(async () =>
        this.gateway ? await this.gateway.check() : (this.env.PUSH_PROBLEM ?? 'off'),
      ),
      payments: this.env.PLOPPLOP_CLIENT_ID ? 'ok' : (this.env.PAYMENT_PROBLEM ?? 'off'),
    };
  }

  async journal(): Promise<AdminEntry[]> {
    const { rows } = await this.pool.query<Omit<AdminEntry, 'at'> & { at: Date }>(
      `SELECT coalesce('@' || a.username_normalized, '') AS admin, l.action_code AS action,
              coalesce('@' || t.username_normalized, c.name, '') AS target, l.created_at AS at
         FROM admin_audit_logs l
         LEFT JOIN user_profiles a ON a.user_id::text = l.admin_ref
         LEFT JOIN user_profiles t ON t.user_id = l.target_id
         LEFT JOIN channels c ON c.id = l.target_id
        ORDER BY l.created_at DESC LIMIT 100`,
    );
    return rows.map((row) => ({ ...row, at: row.at.toISOString() }));
  }

  private async log(adminId: string, action: string, target: string | null): Promise<void> {
    await this.pool.query(
      'INSERT INTO admin_audit_logs (admin_ref, action_code, target_id) VALUES ($1, $2, $3)',
      [adminId, action, target],
    );
  }
}
