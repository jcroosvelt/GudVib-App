import { Controller, Get, Headers, Inject, UnauthorizedException } from '@nestjs/common';
import { ApiExcludeController } from '@nestjs/swagger';
import { timingSafeEqual } from 'node:crypto';
import { ENV, type Env } from '../../config/env.js';
import { MaintenanceService } from './maintenance.service.js';

/** Called once a day by the host's scheduler, with its secret. */
@ApiExcludeController()
@Controller('maintenance')
export class MaintenanceController {
  constructor(
    @Inject(ENV) private readonly env: Env,
    @Inject(MaintenanceService) private readonly maintenance: MaintenanceService,
  ) {}

  @Get()
  async run(@Headers('authorization') authorization = '') {
    const expected = Buffer.from(`Bearer ${this.env.CRON_SECRET}`);
    const given = Buffer.from(authorization);
    if (
      !this.env.CRON_SECRET ||
      given.length !== expected.length ||
      !timingSafeEqual(given, expected)
    ) {
      throw new UnauthorizedException();
    }
    await this.maintenance.run();
    return { ok: true };
  }
}
