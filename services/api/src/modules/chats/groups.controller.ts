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
  Put,
  UseGuards,
} from '@nestjs/common';
import { ApiBearerAuth, ApiNoContentResponse, ApiOkResponse, ApiTags } from '@nestjs/swagger';
import { Throttle } from '../../common/rate-limit.js';
import { Auth, AuthGuard } from '../auth/auth.guard.js';
import type { AccessClaims } from '../auth/token.service.js';
import {
  AnonymityBody,
  Chat,
  CreateGroupBody,
  GroupSettings,
  InvitationList,
  MemberBody,
  RoleBody,
} from './dto.js';
import { GroupsService } from './groups.service.js';

@ApiTags('groups')
@ApiBearerAuth()
@UseGuards(AuthGuard)
@Controller('chats')
export class GroupsController {
  constructor(@Inject(GroupsService) private readonly groups: GroupsService) {}

  @Post('group')
  @HttpCode(200)
  @Throttle({ default: { limit: 10, ttl: 60_000 } })
  @ApiOkResponse({ type: Chat })
  create(@Auth() auth: AccessClaims, @Body() body: CreateGroupBody): Promise<Chat> {
    return this.groups.create(auth.userId, body.usernames, body.anonymous ?? false);
  }

  @Post(':id/members')
  @HttpCode(200)
  @Throttle({ default: { limit: 40, ttl: 60_000 } })
  @ApiOkResponse({ type: Chat })
  add(
    @Auth() auth: AccessClaims,
    @Param('id', ParseUUIDPipe) id: string,
    @Body() body: MemberBody,
  ): Promise<Chat> {
    return this.groups.add(auth.userId, id, body.username);
  }

  @Delete(':id/members/:username')
  @ApiOkResponse({ type: Chat })
  remove(
    @Auth() auth: AccessClaims,
    @Param('id', ParseUUIDPipe) id: string,
    @Param('username') username: string,
  ): Promise<Chat> {
    return this.groups.remove(auth.userId, auth.deviceId, id, username);
  }

  @Put(':id/members/:username/role')
  @ApiOkResponse({ type: Chat })
  role(
    @Auth() auth: AccessClaims,
    @Param('id', ParseUUIDPipe) id: string,
    @Param('username') username: string,
    @Body() body: RoleBody,
  ): Promise<Chat> {
    return this.groups.setRole(auth.userId, id, username, body.role);
  }

  @Put(':id/settings')
  @ApiOkResponse({ type: Chat })
  settings(
    @Auth() auth: AccessClaims,
    @Param('id', ParseUUIDPipe) id: string,
    @Body() body: GroupSettings,
  ): Promise<Chat> {
    return this.groups.setSettings(auth.userId, id, body);
  }

  /** The owner is named to the others, or shown as "Admin". */
  @Put(':id/anonymity')
  @ApiOkResponse({ type: Chat })
  anonymity(
    @Auth() auth: AccessClaims,
    @Param('id', ParseUUIDPipe) id: string,
    @Body() body: AnonymityBody,
  ): Promise<Chat> {
    return this.groups.setAnonymous(auth.userId, id, body.anonymous);
  }

  @Post(':id/leave')
  @HttpCode(204)
  @ApiNoContentResponse()
  leave(@Auth() auth: AccessClaims, @Param('id', ParseUUIDPipe) id: string): Promise<void> {
    return this.groups.leave(auth.userId, id);
  }
}

@ApiTags('groups')
@ApiBearerAuth()
@UseGuards(AuthGuard)
@Controller('me/invitations')
export class InvitationsController {
  constructor(@Inject(GroupsService) private readonly groups: GroupsService) {}

  @Get()
  @ApiOkResponse({ type: InvitationList })
  async list(@Auth() auth: AccessClaims): Promise<InvitationList> {
    return { items: await this.groups.invitations(auth.userId) };
  }

  @Post(':id/accept')
  @HttpCode(200)
  @ApiOkResponse({ type: Chat })
  accept(@Auth() auth: AccessClaims, @Param('id', ParseUUIDPipe) id: string): Promise<Chat> {
    return this.groups.accept(auth.userId, id);
  }

  @Post(':id/decline')
  @HttpCode(204)
  @ApiNoContentResponse()
  decline(@Auth() auth: AccessClaims, @Param('id', ParseUUIDPipe) id: string): Promise<void> {
    return this.groups.decline(auth.userId, id);
  }
}
