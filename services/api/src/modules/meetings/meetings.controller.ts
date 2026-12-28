import { Body, Controller, HttpCode, Inject, Param, Post, UseGuards } from '@nestjs/common';
import {
  ApiBearerAuth,
  ApiCreatedResponse,
  ApiNoContentResponse,
  ApiOkResponse,
  ApiTags,
} from '@nestjs/swagger';
import { Throttle } from '../../common/rate-limit.js';
import { Auth, AuthGuard } from '../auth/auth.guard.js';
import type { AccessClaims } from '../auth/token.service.js';
import { Meeting, MeetingAccess, RemoveParticipantBody } from './dto.js';
import { MeetingsService } from './meetings.service.js';

@ApiTags('meetings')
@ApiBearerAuth()
@UseGuards(AuthGuard)
@Controller('meetings')
export class MeetingsController {
  constructor(@Inject(MeetingsService) private readonly meetings: MeetingsService) {}

  @Post()
  @Throttle({ default: { limit: 10, ttl: 60_000 } })
  @ApiCreatedResponse({ type: Meeting })
  create(@Auth() auth: AccessClaims): Promise<Meeting> {
    return this.meetings.create(auth.userId);
  }

  /** Limited, so that codes cannot be guessed. */
  @Post(':code/join')
  @HttpCode(200)
  @Throttle({ default: { limit: 20, ttl: 60_000 } })
  @ApiOkResponse({ type: MeetingAccess })
  join(@Auth() auth: AccessClaims, @Param('code') code: string): Promise<MeetingAccess> {
    return this.meetings.join(auth, code);
  }

  @Post(':code/end')
  @HttpCode(204)
  @ApiNoContentResponse()
  end(@Auth() auth: AccessClaims, @Param('code') code: string): Promise<void> {
    return this.meetings.end(auth.userId, code);
  }

  @Post(':code/remove')
  @HttpCode(204)
  @ApiNoContentResponse()
  remove(
    @Auth() auth: AccessClaims,
    @Param('code') code: string,
    @Body() body: RemoveParticipantBody,
  ): Promise<void> {
    return this.meetings.remove(auth.userId, code, body.deviceId);
  }
}
