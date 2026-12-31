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
  Redirect,
  UseGuards,
} from '@nestjs/common';
import { ApiBearerAuth, ApiOkResponse, ApiTags } from '@nestjs/swagger';
import { Throttle } from '../../common/rate-limit.js';
import { AdminGuard } from '../admin/admin.guard.js';
import { Auth, AuthGuard } from '../auth/auth.guard.js';
import type { AccessClaims } from '../auth/token.service.js';
import {
  AdminReleaseList,
  Confirmation,
  LatestRelease,
  NextRelease,
  ReleaseBody,
  ReleaseUpload,
} from './dto.js';
import { ReleasesService } from './releases.service.js';

/** Before any version is announced: the file kept in the repository. */
const FIRST_DOWNLOAD = 'https://github.com/jcroosvelt/GudVib-App/raw/main/apk/beta/GudVib.apk';

/** What the repository's robot and the website ask, with no account. */
@ApiTags('releases')
@Throttle({ default: { limit: 30, ttl: 60_000 } })
@Controller('app/release')
export class ReleaseRobotController {
  constructor(@Inject(ReleasesService) private readonly releases: ReleasesService) {}

  /** The button of the website: always the last version put online. */
  @Get('download')
  @Redirect()
  async download(): Promise<{ url: string; statusCode: number }> {
    const latest = await this.releases.latest();
    return { url: latest?.url ?? FIRST_DOWNLOAD, statusCode: 302 };
  }

  @Get('waiting')
  @ApiOkResponse({ type: NextRelease })
  async waiting(): Promise<NextRelease> {
    return { release: await this.releases.next() };
  }

  @Post('confirm')
  @HttpCode(200)
  @ApiOkResponse({ type: Confirmation })
  async confirm(): Promise<Confirmation> {
    return { done: await this.releases.confirm() };
  }
}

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
    return { items: await this.releases.list() };
  }

  @Post()
  @HttpCode(200)
  @ApiOkResponse({ type: ReleaseUpload })
  prepare(@Auth() auth: AccessClaims, @Body() body: ReleaseBody): Promise<ReleaseUpload> {
    return this.releases.prepare(auth.userId, body);
  }

  @Post(':id/submit')
  @HttpCode(204)
  submit(@Auth() auth: AccessClaims, @Param('id', ParseUUIDPipe) id: string): Promise<void> {
    return this.releases.submit(auth.userId, id);
  }

  @Delete(':id')
  @HttpCode(204)
  withdraw(@Auth() auth: AccessClaims, @Param('id', ParseUUIDPipe) id: string): Promise<void> {
    return this.releases.withdraw(auth.userId, id);
  }
}
