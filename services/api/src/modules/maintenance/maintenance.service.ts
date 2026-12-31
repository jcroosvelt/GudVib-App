import { ScheduledService } from '../scheduled/scheduled.service.js';
import { Inject, Injectable, Logger } from '@nestjs/common';
import { PurgeService } from '../../database/purge.service.js';
import { MediaService } from '../media/media.service.js';

const HOUR_MS = 3_600_000;

/**
 * Erases what has expired, where no timer can be trusted: a server that only
 * runs while it answers (`SHARED_STATE`).
 */
import type pg from 'pg';
import { PG_POOL } from '../../database/pg-pool.token.js';
import { PushService } from '../push/push.service.js';
@Injectable()
export class MaintenanceService {
  private readonly logger = new Logger(MaintenanceService.name);
  private last = 0;

  constructor(
    @Inject(PurgeService) private readonly purge: PurgeService,
    @Inject(MediaService) private readonly media: MediaService,
    @Inject(PG_POOL) private readonly pool: pg.Pool,
    @Inject(PushService) private readonly push: PushService,
    @Inject(ScheduledService) private readonly scheduled: ScheduledService,
  ) {}

  async run(): Promise<void> {
    this.last = Date.now();
    // Files first: the purge function leaves them to the sweep.
    await this.media.sweep();
    await this.purge.purge();
    await this.premiumEnding();
    // What the clock would have missed.
    await this.scheduled.release();
    await this.scheduled.tidy();
  }

  remind(now?: Date): Promise<void> {
    return this.push.remind(now);
  }

  /** "@admin" says, three days ahead and once, that Premium is about to end. */
  async premiumEnding(): Promise<void> {
    const { rows } = await this.pool.query<{ user: string; channel: string }>(
      `WITH ending AS (
         UPDATE users u SET premium_warned_for = u.premium_until
          WHERE u.status = 'active' AND u.premium_until > now()
            AND u.premium_until <= now() + interval '3 days'
            AND u.premium_warned_for IS DISTINCT FROM u.premium_until
          RETURNING u.id, u.premium_until),
       written AS (
         INSERT INTO channel_posts (channel_id, public_text, comments_enabled, recipient_id)
         SELECT c.id,
                'Salut' || coalesce(' @' || p.username_normalized, '') ||
                ', votre GudVib Premium se termine le ' ||
                to_char(e.premium_until AT TIME ZONE 'UTC', 'DD/MM/YYYY') ||
                '. Renouvelez-le dans Réglages > Premium pour le garder.',
                false, e.id
           FROM ending e
           JOIN channels c ON c.official = 'admin'
           LEFT JOIN user_profiles p ON p.user_id = e.id
         RETURNING channel_id, recipient_id)
       SELECT channel_id AS channel, recipient_id AS "user" FROM written`,
    );
    for (const row of rows) this.push.addressed(row.channel, row.user);
  }

  /** At most hourly for one server, on the way of a request. */
  async runIfDue(): Promise<void> {
    if (Date.now() - this.last < HOUR_MS) return;
    await this.run().catch((error: Error) => this.logger.warn(`Maintenance failed: ${error.name}`));
  }
}
