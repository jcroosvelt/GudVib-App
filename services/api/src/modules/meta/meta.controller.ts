import { Controller, Get, Inject, NotFoundException, Query } from '@nestjs/common';
import { ApiOkResponse, ApiTags } from '@nestjs/swagger';
import type pg from 'pg';
import { PG_POOL } from '../../database/pg-pool.token.js';
import { CompatibilityQuery, CompatibilityResponse } from './compatibility.dto.js';
import { compareVersions } from './version.js';

@ApiTags('meta')
@Controller('meta')
export class MetaController {
  constructor(@Inject(PG_POOL) private readonly pool: pg.Pool) {}

  /** Tells a client whether its version may still talk to this API. */
  @Get('compatibility')
  @ApiOkResponse({ type: CompatibilityResponse })
  async compatibility(@Query() query: CompatibilityQuery): Promise<CompatibilityResponse> {
    const { rows } = await this.pool.query<{ minimum_version: string; latest_version: string }>(
      'SELECT minimum_version, latest_version FROM app_versions WHERE platform = $1',
      [query.platform],
    );
    const row = rows[0];
    if (!row) throw new NotFoundException();
    return {
      supported: compareVersions(query.version, row.minimum_version) >= 0,
      updateAvailable: compareVersions(query.version, row.latest_version) < 0,
      minimumVersion: row.minimum_version,
      latestVersion: row.latest_version,
    };
  }
}
