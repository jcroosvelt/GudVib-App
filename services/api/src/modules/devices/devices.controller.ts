import {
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
import { ApiBearerAuth, ApiNoContentResponse, ApiOkResponse, ApiTags } from '@nestjs/swagger';
import { Auth, AuthGuard } from '../auth/auth.guard.js';
import type { AccessClaims } from '../auth/token.service.js';
import { DevicesService } from './devices.service.js';
import { DeviceList, SecurityEventList } from './dto.js';

@ApiTags('devices')
@ApiBearerAuth()
@UseGuards(AuthGuard)
@Controller('me')
export class DevicesController {
  constructor(@Inject(DevicesService) private readonly devices: DevicesService) {}

  @Get('devices')
  @ApiOkResponse({ type: DeviceList })
  async list(@Auth() auth: AccessClaims): Promise<DeviceList> {
    return { items: await this.devices.list(auth.userId, auth.deviceId) };
  }

  @Delete('devices/:id')
  @HttpCode(204)
  @ApiNoContentResponse()
  revoke(@Auth() auth: AccessClaims, @Param('id', ParseUUIDPipe) id: string): Promise<void> {
    return this.devices.revoke(auth.userId, auth.deviceId, id);
  }

  @Post('devices/revoke-others')
  @HttpCode(204)
  @ApiNoContentResponse()
  revokeOthers(@Auth() auth: AccessClaims): Promise<void> {
    return this.devices.revokeOthers(auth.userId, auth.deviceId);
  }

  @Get('security-events')
  @ApiOkResponse({ type: SecurityEventList })
  async events(@Auth() auth: AccessClaims): Promise<SecurityEventList> {
    return { items: await this.devices.events(auth.userId) };
  }
}
