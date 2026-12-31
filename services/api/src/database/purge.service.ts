import {
  Inject,
  Injectable,
  Logger,
  type OnApplicationBootstrap,
  type OnModuleDestroy,
} from '@nestjs/common';
import type pg from 'pg';
import { ENV, type Env } from '../config/env.js';
import { PG_POOL } from './pg-pool.token.js';

/** Runs the retention function of migration 0004 on a fixed interval. */
@Injectable()
export class PurgeService implements OnApplicationBootstrap, OnModuleDestroy {
  private readonly logger = new Logger(PurgeService.name);
  private timer?: NodeJS.Timeout;

  constructor(
    @Inject(PG_POOL) private readonly pool: pg.Pool,
    @Inject(ENV) private readonly env: Env,
  ) {}

  onApplicationBootstrap(): void {
    if (this.env.PURGE_INTERVAL_SECONDS === 0) return;
    this.timer = setInterval(() => {
      this.purge().catch((error: Error) => this.logger.warn(`Purge failed: ${error.name}`));
    }, this.env.PURGE_INTERVAL_SECONDS * 1000);
    this.timer.unref();
  }

  onModuleDestroy(): void {
    clearInterval(this.timer);
  }

  async purge(): Promise<number> {
    const { rows } = await this.pool.query<{ deleted: string }>(
      'SELECT gudvib_purge_expired() AS deleted',
    );
    // A capsule opened long ago has been kept by the devices that wanted it.
    await this.pool.query(
      `DELETE FROM message_capsules WHERE unlock_at < now() - interval '90 days'`,
    );
    return Number(rows[0]?.deleted ?? 0);
  }
}
