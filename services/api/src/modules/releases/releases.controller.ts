import {
  Body,
  Controller,
  Delete,
  Get,
  HttpCode,
  Inject,
  Param,
  ParseUUIDPipe,
  Post,
  UseGuards,
} from '@nestjs/common';
import { ApiBearerAuth, ApiOkResponse, ApiTags } from '@nestjs/swagger';
import { Throttle } from '../../common/rate-limit.js';
import { AdminGuard } from '../admin/admin.guard.js';
import { Auth, AuthGuard } from '../auth/auth.guard.js';
import type { AccessClaims } from '../auth/token.service.js';
import { AdminReleaseList, LatestRelease, ReleaseBody } from './dto.js';
import { RELEASE_PAGE } from './release-source.js';
import { ReleasesService } from './releases.service.js';

@ApiTags('releases')
@ApiBearerAuth()
@UseGuards(AuthGuard)
@Controller('app')
export class ReleasesController {
  constructor(@Inject(ReleasesService) private readonly releases: ReleasesService) {}

  @Get('release')
  @Throttle({ default: { limit: 30, ttl: 60_000 } })
  @ApiOkResponse({ type: LatestRelease })
  async latest(): Promise<LatestRelease> {
    return { release: await this.releases.latest() };
  }
}

@ApiTags('admin')
@ApiBearerAuth()
@UseGuards(AuthGuard, AdminGuard)
@Throttle({ default: { limit: 30, ttl: 60_000 } })
@Controller('admin/releases')
export class AdminReleasesController {
  constructor(@Inject(ReleasesService) private readonly releases: ReleasesService) {}

  @Get()
  @ApiOkResponse({ type: AdminReleaseList })
  async list(): Promise<AdminReleaseList> {
    return { page: RELEASE_PAGE, items: await this.releases.list() };
  }

  /** Announces the file added to the latest release. */
  @Post()
  @HttpCode(204)
  publish(@Auth() auth: AccessClaims, @Body() body: ReleaseBody): Promise<void> {
    return this.releases.publish(auth.userId, body.notes);
  }

  @Delete(':id')
  @HttpCode(204)
  withdraw(@Auth() auth: AccessClaims, @Param('id', ParseUUIDPipe) id: string): Promise<void> {
    return this.releases.withdraw(auth.userId, id);
  }
}
