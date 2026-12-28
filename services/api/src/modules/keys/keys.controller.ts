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
import { ApiBearerAuth, ApiOkResponse, ApiTags } from '@nestjs/swagger';
import { Throttle } from '../../common/rate-limit.js';
import { Auth, AuthGuard } from '../auth/auth.guard.js';
import type { AccessClaims } from '../auth/token.service.js';
import { ClaimedKeyPackageList, KeyStatus, PublishKeysBody } from './dto.js';
import { KeysService } from './keys.service.js';

@ApiTags('keys')
@ApiBearerAuth()
@UseGuards(AuthGuard)
@Controller()
export class KeysController {
  constructor(@Inject(KeysService) private readonly keys: KeysService) {}

  @Get('me/device/keys')
  @ApiOkResponse({ type: KeyStatus })
  status(@Auth() auth: AccessClaims): Promise<KeyStatus> {
    return this.keys.status(auth.userId, auth.deviceId);
  }

  @Put('me/device/keys')
  @Throttle({ default: { limit: 10, ttl: 60_000 } })
  @ApiOkResponse({ type: KeyStatus })
  publish(@Auth() auth: AccessClaims, @Body() body: PublishKeysBody): Promise<KeyStatus> {
    return this.keys.publish(auth.userId, auth.deviceId, body);
  }

  /** Limited: claiming uses up the single-use packages of the other person. */
  @Post('users/:username/key-packages')
  @HttpCode(200)
  @Throttle({ default: { limit: 10, ttl: 60_000 } })
  @ApiOkResponse({ type: ClaimedKeyPackageList })
  async claim(
    @Auth() auth: AccessClaims,
    @Param('username') username: string,
  ): Promise<ClaimedKeyPackageList> {
    return { items: await this.keys.claim(auth.userId, auth.deviceId, username) };
  }
}
