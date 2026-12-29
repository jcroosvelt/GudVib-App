import {
  Body,
  Controller,
  Delete,
  Get,
  HttpCode,
  Inject,
  Param,
  Patch,
  Post,
  Put,
  Query,
  UseGuards,
} from '@nestjs/common';
import { ApiBearerAuth, ApiNoContentResponse, ApiOkResponse, ApiTags } from '@nestjs/swagger';
import { Throttle } from '../../common/rate-limit.js';
import { Auth, AuthGuard } from '../auth/auth.guard.js';
import { Profile } from '../auth/dto.js';
import { ProfileService } from '../auth/profile.service.js';
import type { AccessClaims } from '../auth/token.service.js';
import { DirectoryService } from './directory.service.js';
import {
  LookupBody,
  PrivacySettings,
  PublicProfile,
  PublicProfileList,
  UpdatePrivacyBody,
  UpdateProfileBody,
} from './dto.js';
import { PrivacyService } from './privacy.service.js';

/** Looking people up is limited, to make harvesting accounts slow. */
const LOOKUP = { default: { limit: 30, ttl: 60_000 } };

@ApiTags('profile')
@ApiBearerAuth()
@UseGuards(AuthGuard)
@Controller()
export class ProfileController {
  constructor(
    @Inject(ProfileService) private readonly profiles: ProfileService,
    @Inject(PrivacyService) private readonly privacy: PrivacyService,
    @Inject(DirectoryService) private readonly directory: DirectoryService,
  ) {}

  @Patch('me/profile')
  @Throttle({ default: { limit: 20, ttl: 60_000 } })
  @ApiOkResponse({ type: Profile })
  update(@Auth() auth: AccessClaims, @Body() body: UpdateProfileBody): Promise<Profile> {
    return this.profiles.update(auth.userId, body);
  }

  @Get('me/privacy')
  @ApiOkResponse({ type: PrivacySettings })
  settings(@Auth() auth: AccessClaims): Promise<PrivacySettings> {
    return this.privacy.read(auth.userId);
  }

  @Patch('me/privacy')
  @ApiOkResponse({ type: PrivacySettings })
  changeSettings(
    @Auth() auth: AccessClaims,
    @Body() body: UpdatePrivacyBody,
  ): Promise<PrivacySettings> {
    return this.privacy.update(auth.userId, body);
  }

  @Get('users')
  @Throttle(LOOKUP)
  @ApiOkResponse({ type: PublicProfileList })
  async search(@Auth() auth: AccessClaims, @Query('q') q = ''): Promise<PublicProfileList> {
    return { items: await this.directory.search(auth.userId, String(q).slice(0, 40)) };
  }

  /** A body, so that addresses and numbers stay out of URLs and their logs. */
  @Post('users/lookup')
  @HttpCode(200)
  @Throttle({ default: { limit: 20, ttl: 60_000 } })
  @ApiOkResponse({ type: PublicProfileList })
  async lookup(@Auth() auth: AccessClaims, @Body() body: LookupBody): Promise<PublicProfileList> {
    return { items: await this.directory.lookup(auth.userId, body.query) };
  }

  @Get('users/:username')
  @Throttle(LOOKUP)
  @ApiOkResponse({ type: PublicProfile })
  find(@Auth() auth: AccessClaims, @Param('username') username: string): Promise<PublicProfile> {
    return this.directory.find(auth.userId, username.slice(0, 40));
  }

  @Get('me/blocks')
  @ApiOkResponse({ type: PublicProfileList })
  async blocked(@Auth() auth: AccessClaims): Promise<PublicProfileList> {
    return { items: await this.directory.blocked(auth.userId) };
  }

  @Put('me/blocks/:username')
  @HttpCode(204)
  @Throttle(LOOKUP)
  @ApiNoContentResponse()
  block(@Auth() auth: AccessClaims, @Param('username') username: string): Promise<void> {
    return this.directory.block(auth.userId, username.slice(0, 40));
  }

  @Delete('me/blocks/:username')
  @HttpCode(204)
  @ApiNoContentResponse()
  unblock(@Auth() auth: AccessClaims, @Param('username') username: string): Promise<void> {
    return this.directory.unblock(auth.userId, username.slice(0, 40));
  }
}
