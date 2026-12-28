import { Controller, Get, Inject, ServiceUnavailableException } from '@nestjs/common';
import { ApiOkResponse, ApiServiceUnavailableResponse, ApiTags } from '@nestjs/swagger';
import { SkipThrottle } from '../../common/rate-limit.js';
import type pg from 'pg';
import { PG_POOL } from '../../database/pg-pool.token.js';

@ApiTags('health')
@SkipThrottle()
@Controller('health')
export class HealthController {
  constructor(@Inject(PG_POOL) private readonly pool: pg.Pool) {}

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
