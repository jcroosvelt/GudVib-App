import {
  Body,
  Controller,
  Get,
  HttpCode,
  Inject,
  Param,
  ParseUUIDPipe,
  Post,
  Query,
  UseGuards,
} from '@nestjs/common';
import { ApiBearerAuth, ApiNoContentResponse, ApiOkResponse, ApiTags } from '@nestjs/swagger';
import { Throttle } from '../../common/rate-limit.js';
import { Auth, AuthGuard } from '../auth/auth.guard.js';
import type { AccessClaims } from '../auth/token.service.js';
import { ClaimedKeyPackageList } from '../keys/dto.js';
import { ChatsService } from './chats.service.js';
import {
  AckBody,
  Chat,
  ClaimBody,
  CommitBody,
  EnvelopeList,
  Epoch,
  News,
  OpenDirectChatBody,
  SendBody,
  WaitQuery,
} from './dto.js';

const RECEIVING = { default: { limit: 600, ttl: 60_000 } };

@ApiTags('chats')
@ApiBearerAuth()
@UseGuards(AuthGuard)
@Controller()
export class ChatsController {
  constructor(@Inject(ChatsService) private readonly chats: ChatsService) {}

  @Post('chats/direct')
  @HttpCode(200)
  @Throttle({ default: { limit: 30, ttl: 60_000 } })
  @ApiOkResponse({ type: Chat })
  open(@Auth() auth: AccessClaims, @Body() body: OpenDirectChatBody): Promise<Chat> {
    return this.chats.openDirect(auth.userId, body.username);
  }

  @Get('chats/:id')
  @ApiOkResponse({ type: Chat })
  read(@Auth() auth: AccessClaims, @Param('id', ParseUUIDPipe) id: string): Promise<Chat> {
    return this.chats.read(auth.userId, id);
  }

  @Post('chats/:id/key-packages')
  @HttpCode(200)
  @Throttle({ default: { limit: 20, ttl: 60_000 } })
  @ApiOkResponse({ type: ClaimedKeyPackageList })
  async claim(
    @Auth() auth: AccessClaims,
    @Param('id', ParseUUIDPipe) id: string,
    @Body() body: ClaimBody,
  ): Promise<ClaimedKeyPackageList> {
    return { items: await this.chats.claim(auth.userId, id, body.deviceIds) };
  }

  @Post('chats/:id/commits')
  @HttpCode(200)
  @ApiOkResponse({ type: Epoch })
  commit(
    @Auth() auth: AccessClaims,
    @Param('id', ParseUUIDPipe) id: string,
    @Body() body: CommitBody,
  ): Promise<Epoch> {
    return this.chats.commit(auth.userId, auth.deviceId, id, body);
  }

  @Post('chats/:id/messages')
  @HttpCode(204)
  // An album is many messages at once.
  @Throttle({ default: { limit: 240, ttl: 60_000 } })
  @ApiNoContentResponse()
  send(
    @Auth() auth: AccessClaims,
    @Param('id', ParseUUIDPipe) id: string,
    @Body() body: SendBody,
  ): Promise<void> {
    return this.chats.send(auth.userId, auth.deviceId, id, body);
  }

  @Post('chats/:id/typing')
  @HttpCode(204)
  @Throttle({ default: { limit: 40, ttl: 60_000 } })
  @ApiNoContentResponse()
  typing(@Auth() auth: AccessClaims, @Param('id', ParseUUIDPipe) id: string): Promise<void> {
    return this.chats.typing(auth.userId, auth.deviceId, id);
  }

  @Get('me/envelopes')
  // A lively group: the phone reads and confirms after each piece of news.
  @Throttle(RECEIVING)
  @ApiOkResponse({ type: EnvelopeList })
  async pending(@Auth() auth: AccessClaims): Promise<EnvelopeList> {
    return { items: await this.chats.pending(auth.deviceId) };
  }

  @Get('me/envelopes/wait')
  @Throttle(RECEIVING)
  @ApiOkResponse({ type: News })
  async wait(@Auth() auth: AccessClaims, @Query() query: WaitQuery): Promise<News> {
    return this.chats.waitForNews(auth.deviceId, query.seconds ?? 25);
  }

  @Post('me/envelopes/ack')
  @HttpCode(204)
  @Throttle(RECEIVING)
  @ApiNoContentResponse()
  acknowledge(@Auth() auth: AccessClaims, @Body() body: AckBody): Promise<void> {
    return this.chats.acknowledge(auth.deviceId, body.ids);
  }
}
