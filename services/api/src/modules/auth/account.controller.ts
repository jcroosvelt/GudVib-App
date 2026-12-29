import {
  Body,
  Controller,
  Get,
  HttpCode,
  Inject,
  Param,
  Post,
  Put,
  UseGuards,
} from '@nestjs/common';
import {
  ApiBearerAuth,
  ApiCreatedResponse,
  ApiNoContentResponse,
  ApiOkResponse,
  ApiTags,
} from '@nestjs/swagger';
import { Throttle } from '../../common/rate-limit.js';
import { Auth, AuthGuard } from './auth.guard.js';
import { AvailabilityResponse, CreateProfileBody, MeResponse, PinBody, Profile } from './dto.js';
import { PinService } from './pin.service.js';
import { ProfileService } from './profile.service.js';
import type { AccessClaims } from './token.service.js';

@ApiTags('account')
@ApiBearerAuth()
@UseGuards(AuthGuard)
@Controller()
export class AccountController {
  constructor(
    @Inject(ProfileService) private readonly profiles: ProfileService,
    @Inject(PinService) private readonly pins: PinService,
  ) {}

  /** Chooses or changes the two-factor code. */
  @Put('me/pin')
  @HttpCode(204)
  @Throttle({ default: { limit: 10, ttl: 60_000 } })
  @ApiNoContentResponse()
  setPin(@Auth() auth: AccessClaims, @Body() body: PinBody): Promise<void> {
    return this.pins.set(auth.userId, body.pin, body.currentPin);
  }

  @Get('me')
  @ApiOkResponse({ type: MeResponse })
  async me(@Auth() auth: AccessClaims): Promise<MeResponse> {
    return {
      profile: await this.profiles.find(auth.userId),
      admin: await this.profiles.isAdmin(auth.userId),
    };
  }

  @Post('me/profile')
  @ApiCreatedResponse({ type: Profile })
  create(@Auth() auth: AccessClaims, @Body() body: CreateProfileBody): Promise<Profile> {
    return this.profiles.create(auth.userId, body.username, body.displayName);
  }

  /** Limited: it would otherwise let anyone enumerate the accounts. */
  @Get('usernames/:username/availability')
  @Throttle({ default: { limit: 30, ttl: 60_000 } })
  @ApiOkResponse({ type: AvailabilityResponse })
  availability(
    @Auth() auth: AccessClaims,
    @Param('username') username: string,
  ): Promise<AvailabilityResponse> {
    return this.profiles.availability(auth.userId, username.slice(0, 40));
  }
}
