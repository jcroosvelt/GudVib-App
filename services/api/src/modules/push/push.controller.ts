import { Body, Controller, Delete, HttpCode, Inject, Put, UseGuards } from '@nestjs/common';
import { ApiBearerAuth, ApiNoContentResponse, ApiTags } from '@nestjs/swagger';
import { Auth, AuthGuard } from '../auth/auth.guard.js';
import type { AccessClaims } from '../auth/token.service.js';
import { PushBody, PushSoundsBody, PushTokenBody } from './dto.js';
import { PushService } from './push.service.js';

@ApiTags('notifications')
@ApiBearerAuth()
@UseGuards(AuthGuard)
@Controller('me/device/push')
export class PushController {
  constructor(@Inject(PushService) private readonly push: PushService) {}

  @Put()
  @HttpCode(204)
  @ApiNoContentResponse()
  register(@Auth() auth: AccessClaims, @Body() body: PushBody): Promise<void> {
    return this.push.register(auth.deviceId, body);
  }

  /** Apart from the registration, which older servers refuse to have grow. */
  @Put('sounds')
  @HttpCode(204)
  @ApiNoContentResponse()
  sounds(@Auth() auth: AccessClaims, @Body() body: PushSoundsBody): Promise<void> {
    return this.push.sounds(auth.deviceId, body);
  }

  /**
   * Only this account is notified on this phone: what the other accounts
   * registered with the same address is forgotten.
   */
  @Put('only')
  @HttpCode(204)
  @ApiNoContentResponse()
  only(@Auth() auth: AccessClaims, @Body() body: PushTokenBody): Promise<void> {
    return this.push.only(auth.deviceId, body.token);
  }

  @Delete()
  @HttpCode(204)
  @ApiNoContentResponse()
  remove(@Auth() auth: AccessClaims): Promise<void> {
    return this.push.remove(auth.deviceId);
  }
}
