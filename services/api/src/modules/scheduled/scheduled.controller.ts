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
import { ApiBearerAuth, ApiNoContentResponse, ApiOkResponse, ApiTags } from '@nestjs/swagger';
import { Throttle } from '../../common/rate-limit.js';
import { Auth, AuthGuard } from '../auth/auth.guard.js';
import type { AccessClaims } from '../auth/token.service.js';
import { NewScheduledBody, ReleaseResult, ScheduledContent, ScheduledList } from './dto.js';
import { ScheduledService } from './scheduled.service.js';

@ApiTags('scheduled')
@Controller('scheduled')
export class ScheduledController {
  constructor(@Inject(ScheduledService) private readonly scheduled: ScheduledService) {}

  @Post()
  @UseGuards(AuthGuard)
  @ApiBearerAuth()
  @HttpCode(204)
  @Throttle({ default: { limit: 30, ttl: 60_000 } })
  @ApiNoContentResponse()
  add(@Auth() auth: AccessClaims, @Body() body: NewScheduledBody): Promise<void> {
    return this.scheduled.add(auth.userId, auth.deviceId, body);
  }

  @Get()
  @UseGuards(AuthGuard)
  @ApiBearerAuth()
  @Throttle({ default: { limit: 60, ttl: 60_000 } })
  @ApiOkResponse({ type: ScheduledList })
  async list(@Auth() auth: AccessClaims): Promise<ScheduledList> {
    return { items: await this.scheduled.list(auth.userId) };
  }

  /**
   * Sends what is due. Open to anyone: it only does, once, what its hour asks,
   * whoever calls. The clock that calls it holds no secret.
   */
  @Post('release')
  @HttpCode(200)
  @Throttle({ default: { limit: 30, ttl: 60_000 } })
  @ApiOkResponse({ type: ReleaseResult })
  async release(): Promise<ReleaseResult> {
    return { next: await this.scheduled.release() };
  }

  @Get(':id')
  @UseGuards(AuthGuard)
  @ApiBearerAuth()
  @Throttle({ default: { limit: 120, ttl: 60_000 } })
  @ApiOkResponse({ type: ScheduledContent })
  read(
    @Auth() auth: AccessClaims,
    @Param('id', ParseUUIDPipe) id: string,
  ): Promise<ScheduledContent> {
    return this.scheduled.read(auth.userId, id);
  }

  @Delete(':id')
  @UseGuards(AuthGuard)
  @ApiBearerAuth()
  @HttpCode(204)
  @ApiNoContentResponse()
  cancel(@Auth() auth: AccessClaims, @Param('id', ParseUUIDPipe) id: string): Promise<void> {
    return this.scheduled.cancel(auth.userId, id);
  }
}
