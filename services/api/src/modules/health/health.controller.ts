import { Controller, Get, Inject, ServiceUnavailableException } from '@nestjs/common';
import { ApiOkResponse, ApiServiceUnavailableResponse, ApiTags } from '@nestjs/swagger';
import { SkipThrottle } from '../../common/rate-limit.js';
import type pg from 'pg';
import { ENV, type Env } from '../../config/env.js';
import { PG_POOL } from '../../database/pg-pool.token.js';
import { MEDIA_STORE, R2Store, type MediaStore } from '../media/media-store.js';
import { checkLiveKit } from '../meetings/media-rooms.js';

@ApiTags('health')
@SkipThrottle()
@Controller('health')
export class HealthController {
  private media_?: { at: number; answer: Promise<string> };
  private calls_?: { at: number; answer: Promise<string> };

  constructor(
    @Inject(PG_POOL) private readonly pool: pg.Pool,
    @Inject(ENV) private readonly env: Env,
    @Inject(MEDIA_STORE) private readonly store: MediaStore | null,
  ) {}

  /** Whether files can be stored; if not, which setting to look at. No value is shown. */
  @Get('media')
  @ApiOkResponse()
  async media() {
    const store = this.store;
    if (!(store instanceof R2Store)) {
      return { media: this.env.MEDIA_PROBLEM ?? (store ? 'ok' : 'off') };
    }
    // Asked of the storage at most twice a minute, however often this is called.
    if (!this.media_ || Date.now() - this.media_.at > 30_000) {
      this.media_ = { at: Date.now(), answer: store.check() };
    }
    return { media: await this.media_.answer };
  }

  /** Whether calls and meetings can be held; if not, which setting to look at. */
  @Get('calls')
  @ApiOkResponse()
  async calls() {
    if (!this.env.LIVEKIT_URL) return { calls: this.env.LIVEKIT_PROBLEM ?? 'off' };
    if (!this.calls_ || Date.now() - this.calls_.at > 30_000) {
      this.calls_ = { at: Date.now(), answer: checkLiveKit(this.env) };
    }
    return { calls: await this.calls_.answer };
  }

  /** The process is up. Does not touch the database. */
  @Get('live')
  @ApiOkResponse()
  live() {
    return { status: 'ok' as const };
  }

  /** The API can serve requests: database reachable and schema migrated. */
  @Get('ready')
  @ApiOkResponse()
  @ApiServiceUnavailableResponse()
  async ready() {
    try {
      await this.pool.query('SELECT 1 FROM app_versions LIMIT 1');
    } catch {
      throw new ServiceUnavailableException();
    }
    return { status: 'ok' as const, database: 'ok' as const };
  }
}
