import {
  Body,
  Controller,
  Get,
  HttpCode,
  Inject,
  Param,
  ParseUUIDPipe,
  Post,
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
import { Auth, AuthGuard } from '../auth/auth.guard.js';
import type { AccessClaims } from '../auth/token.service.js';
import { AnnounceLiveBody, LiveAccess, LiveList, StageBody, StartLiveBody } from './dto.js';
import { LivesService } from './lives.service.js';

@ApiTags('lives')
@ApiBearerAuth()
@UseGuards(AuthGuard)
@Controller('lives')
export class LivesController {
  constructor(@Inject(LivesService) private readonly lives: LivesService) {}

  @Post()
  @Throttle({ default: { limit: 10, ttl: 60_000 } })
  @ApiCreatedResponse({ type: LiveAccess })
  start(@Auth() auth: AccessClaims, @Body() body: StartLiveBody): Promise<LiveAccess> {
    return this.lives.start(auth, body.video);
  }

  @Get()
  @ApiOkResponse({ type: LiveList })
  list(@Auth() auth: AccessClaims): Promise<LiveList> {
    return this.lives.list(auth.userId);
  }

  @Post(':id/announce')
  @HttpCode(204)
  @ApiNoContentResponse()
  announce(
    @Auth() auth: AccessClaims,
    @Param('id', ParseUUIDPipe) id: string,
    @Body() body: AnnounceLiveBody,
  ): Promise<void> {
    return this.lives.announce(auth, id, body.userIds);
  }

  @Post(':id/ping')
  @HttpCode(204)
  @ApiNoContentResponse()
  ping(@Auth() auth: AccessClaims, @Param('id', ParseUUIDPipe) id: string): Promise<void> {
    return this.lives.ping(auth, id);
  }

  @Post(':id/watch')
  @HttpCode(200)
  @Throttle({ default: { limit: 30, ttl: 60_000 } })
  @ApiOkResponse({ type: LiveAccess })
  watch(@Auth() auth: AccessClaims, @Param('id', ParseUUIDPipe) id: string): Promise<LiveAccess> {
    return this.lives.watch(auth, id);
  }

  @Post(':id/stage')
  @HttpCode(204)
  @ApiNoContentResponse()
  stage(
    @Auth() auth: AccessClaims,
    @Param('id', ParseUUIDPipe) id: string,
    @Body() body: StageBody,
  ): Promise<void> {
    return this.lives.stage(auth, id, body.identity, body.on);
  }

  @Post(':id/end')
  @HttpCode(204)
  @ApiNoContentResponse()
  end(@Auth() auth: AccessClaims, @Param('id', ParseUUIDPipe) id: string): Promise<void> {
    return this.lives.end(auth.userId, id);
  }
}
