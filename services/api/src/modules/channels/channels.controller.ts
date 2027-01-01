import {
  Body,
  Controller,
  Delete,
  Get,
  HttpCode,
  Inject,
  Param,
  ParseUUIDPipe,
  Patch,
  Post,
  Put,
  Query,
  UseGuards,
} from '@nestjs/common';
import { ApiBearerAuth, ApiNoContentResponse, ApiOkResponse, ApiTags } from '@nestjs/swagger';
import { Throttle } from '../../common/rate-limit.js';
import { Auth, AuthGuard } from '../auth/auth.guard.js';
import type { AccessClaims } from '../auth/token.service.js';
import { ChannelsService } from './channels.service.js';
import {
  Channel,
  ChannelAdmins,
  ChannelComments,
  ChannelList,
  ChannelPost,
  ChannelPosts,
  ChannelReportBody,
  ChannelRoleBody,
  CommentBody,
  CreateChannelBody,
  EditPostBody,
  MuteBody,
  OfficialStatuses,
  PostBody,
  ReactionBody,
  UpdateChannelBody,
} from './dto.js';

@ApiTags('channels')
@ApiBearerAuth()
@UseGuards(AuthGuard)
@Controller('channels')
export class ChannelsController {
  constructor(@Inject(ChannelsService) private readonly channels: ChannelsService) {}

  @Get()
  @ApiOkResponse({ type: ChannelList })
  async mine(@Auth() auth: AccessClaims): Promise<ChannelList> {
    return { channels: await this.channels.mine(auth.userId) };
  }

  @Get('discover')
  @Throttle({ default: { limit: 40, ttl: 60_000 } })
  @ApiOkResponse({ type: ChannelList })
  async discover(
    @Auth() auth: AccessClaims,
    @Query('q') q?: string,
    @Query('kind') kind?: string,
    @Query('adult') adult?: string,
  ): Promise<ChannelList> {
    const query = typeof q === 'string' ? q : '';
    return { channels: await this.channels.discover(auth.userId, query, kind, adult === 'true') };
  }

  @Post()
  @HttpCode(200)
  @Throttle({ default: { limit: 5, ttl: 60_000 } })
  @ApiOkResponse({ type: Channel })
  create(@Auth() auth: AccessClaims, @Body() body: CreateChannelBody): Promise<Channel> {
    return this.channels.create(auth.userId, body);
  }

  @Get('official/admin')
  @ApiOkResponse({ type: Channel })
  adminAccount(@Auth() auth: AccessClaims): Promise<Channel> {
    return this.channels.adminAccount(auth.userId);
  }

  @Get('official/statuses')
  @ApiOkResponse({ type: OfficialStatuses })
  async statuses(
    @Auth() auth: AccessClaims,
    @Query('places') places?: string,
  ): Promise<OfficialStatuses> {
    return { items: await this.channels.statuses(auth.userId, places === 'true') };
  }

  @Post('official/statuses/:postId/view')
  @HttpCode(204)
  @Throttle({ default: { limit: 120, ttl: 60_000 } })
  @ApiNoContentResponse()
  seeStatus(
    @Auth() auth: AccessClaims,
    @Param('postId', ParseUUIDPipe) postId: string,
  ): Promise<void> {
    return this.channels.seeStatus(auth.userId, postId);
  }

  @Get(':id')
  @ApiOkResponse({ type: Channel })
  read(@Auth() auth: AccessClaims, @Param('id', ParseUUIDPipe) id: string): Promise<Channel> {
    return this.channels.read(auth.userId, id);
  }

  @Patch(':id')
  @ApiOkResponse({ type: Channel })
  update(
    @Auth() auth: AccessClaims,
    @Param('id', ParseUUIDPipe) id: string,
    @Body() body: UpdateChannelBody,
  ): Promise<Channel> {
    return this.channels.update(auth.userId, id, body);
  }

  @Delete(':id')
  @HttpCode(204)
  @ApiNoContentResponse()
  remove(@Auth() auth: AccessClaims, @Param('id', ParseUUIDPipe) id: string): Promise<void> {
    return this.channels.remove(auth.userId, id);
  }

  @Post(':id/subscription')
  @HttpCode(200)
  @Throttle({ default: { limit: 30, ttl: 60_000 } })
  @ApiOkResponse({ type: Channel })
  subscribe(@Auth() auth: AccessClaims, @Param('id', ParseUUIDPipe) id: string): Promise<Channel> {
    return this.channels.subscribe(auth.userId, id);
  }

  @Delete(':id/subscription')
  @HttpCode(204)
  @ApiNoContentResponse()
  unsubscribe(@Auth() auth: AccessClaims, @Param('id', ParseUUIDPipe) id: string): Promise<void> {
    return this.channels.unsubscribe(auth.userId, id);
  }

  @Put(':id/mute')
  @HttpCode(204)
  @ApiNoContentResponse()
  mute(
    @Auth() auth: AccessClaims,
    @Param('id', ParseUUIDPipe) id: string,
    @Body() body: MuteBody,
  ): Promise<void> {
    return this.channels.mute(auth.userId, id, body.muted);
  }

  @Put(':id/members/:username/role')
  @HttpCode(204)
  @ApiNoContentResponse()
  role(
    @Auth() auth: AccessClaims,
    @Param('id', ParseUUIDPipe) id: string,
    @Param('username') username: string,
    @Body() body: ChannelRoleBody,
  ): Promise<void> {
    return this.channels.setRole(auth.userId, id, username, body.role);
  }

  @Delete(':id/members/:username')
  @HttpCode(204)
  @ApiNoContentResponse()
  expel(
    @Auth() auth: AccessClaims,
    @Param('id', ParseUUIDPipe) id: string,
    @Param('username') username: string,
  ): Promise<void> {
    return this.channels.expel(auth.userId, id, username);
  }

  @Get(':id/posts')
  @ApiOkResponse({ type: ChannelPosts })
  posts(
    @Auth() auth: AccessClaims,
    @Param('id', ParseUUIDPipe) id: string,
    @Query('before') before?: string,
  ): Promise<ChannelPosts> {
    return this.channels.posts(auth.userId, id, typeof before === 'string' ? before : undefined);
  }

  @Post(':id/posts')
  @HttpCode(200)
  @Throttle({ default: { limit: 20, ttl: 60_000 } })
  @ApiOkResponse({ type: ChannelPost })
  publish(
    @Auth() auth: AccessClaims,
    @Param('id', ParseUUIDPipe) id: string,
    @Body() body: PostBody,
  ): Promise<ChannelPost> {
    return this.channels.publish(auth.userId, id, body);
  }

  @Patch(':id/posts/:postId')
  @ApiOkResponse({ type: ChannelPost })
  edit(
    @Auth() auth: AccessClaims,
    @Param('id', ParseUUIDPipe) id: string,
    @Param('postId', ParseUUIDPipe) postId: string,
    @Body() body: EditPostBody,
  ): Promise<ChannelPost> {
    return this.channels.edit(auth.userId, id, postId, body);
  }

  @Delete(':id/posts/:postId')
  @HttpCode(204)
  @ApiNoContentResponse()
  deletePost(
    @Auth() auth: AccessClaims,
    @Param('id', ParseUUIDPipe) id: string,
    @Param('postId', ParseUUIDPipe) postId: string,
  ): Promise<void> {
    return this.channels.deletePost(auth.userId, id, postId);
  }

  @Put(':id/posts/:postId/reaction')
  @Throttle({ default: { limit: 60, ttl: 60_000 } })
  @ApiOkResponse({ type: ChannelPost })
  react(
    @Auth() auth: AccessClaims,
    @Param('id', ParseUUIDPipe) id: string,
    @Param('postId', ParseUUIDPipe) postId: string,
    @Body() body: ReactionBody,
  ): Promise<ChannelPost> {
    return this.channels.react(auth.userId, id, postId, body.emoji);
  }

  @Get(':id/admins')
  @ApiOkResponse({ type: ChannelAdmins })
  async admins(
    @Auth() auth: AccessClaims,
    @Param('id', ParseUUIDPipe) id: string,
  ): Promise<ChannelAdmins> {
    return { admins: await this.channels.admins(auth.userId, id) };
  }

  @Get(':id/posts/:postId/comments')
  @ApiOkResponse({ type: ChannelComments })
  async comments(
    @Auth() auth: AccessClaims,
    @Param('id', ParseUUIDPipe) id: string,
    @Param('postId', ParseUUIDPipe) postId: string,
  ): Promise<ChannelComments> {
    return { comments: await this.channels.comments(auth.userId, id, postId) };
  }

  @Post(':id/posts/:postId/comments')
  @HttpCode(200)
  @Throttle({ default: { limit: 20, ttl: 60_000 } })
  @ApiOkResponse({ type: ChannelComments })
  async comment(
    @Auth() auth: AccessClaims,
    @Param('id', ParseUUIDPipe) id: string,
    @Param('postId', ParseUUIDPipe) postId: string,
    @Body() body: CommentBody,
  ): Promise<ChannelComments> {
    return { comments: await this.channels.comment(auth.userId, id, postId, body) };
  }

  @Delete(':id/comments/:commentId')
  @HttpCode(204)
  @ApiNoContentResponse()
  deleteComment(
    @Auth() auth: AccessClaims,
    @Param('id', ParseUUIDPipe) id: string,
    @Param('commentId', ParseUUIDPipe) commentId: string,
  ): Promise<void> {
    return this.channels.deleteComment(auth.userId, id, commentId);
  }

  @Post(':id/reports')
  @HttpCode(204)
  @Throttle({ default: { limit: 10, ttl: 60_000 } })
  @ApiNoContentResponse()
  report(
    @Auth() auth: AccessClaims,
    @Param('id', ParseUUIDPipe) id: string,
    @Body() body: ChannelReportBody,
  ): Promise<void> {
    return this.channels.report(auth.userId, id, body);
  }
}
