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
import {
  ApiBearerAuth,
  ApiCreatedResponse,
  ApiNoContentResponse,
  ApiOkResponse,
  ApiTags,
} from '@nestjs/swagger';
import { Auth, AuthGuard } from '../auth/auth.guard.js';
import type { AccessClaims } from '../auth/token.service.js';
import { AdminGuard } from './admin.guard.js';
import { AdminService } from './admin.service.js';
import {
  AdminList,
  Announcement,
  AnnouncementBody,
  Announcements,
  ChannelModeration,
  ChannelReportDecision,
  SupportAnswer,
  SwitchBody,
  UserReportDecision,
  VersionsBody,
} from './dto.js';

/** The administration space. Every route asks for an administrator. */
@ApiTags('admin')
@ApiBearerAuth()
@UseGuards(AuthGuard, AdminGuard)
@Controller('admin')
export class AdminController {
  constructor(@Inject(AdminService) private readonly admin: AdminService) {}

  @Get('overview')
  @ApiOkResponse({ schema: { type: 'object', additionalProperties: true } })
  overview(): Promise<Record<string, unknown>> {
    return this.admin.overview();
  }

  @Get('users')
  @ApiOkResponse({ type: AdminList })
  async users(@Query('q') q?: string, @Query('status') status?: string): Promise<AdminList> {
    return {
      items: await this.admin.users(
        text(q),
        status === 'suspended' || status === 'active' ? status : '',
      ),
    };
  }

  @Post('users/:id/suspend')
  @HttpCode(204)
  @ApiNoContentResponse()
  suspend(@Auth() auth: AccessClaims, @Param('id', ParseUUIDPipe) id: string): Promise<void> {
    return this.admin.suspend(auth.userId, id);
  }

  @Post('users/:id/reactivate')
  @HttpCode(204)
  @ApiNoContentResponse()
  reactivate(@Auth() auth: AccessClaims, @Param('id', ParseUUIDPipe) id: string): Promise<void> {
    return this.admin.reactivate(auth.userId, id);
  }

  @Post('users/:id/sign-out')
  @HttpCode(204)
  @ApiNoContentResponse()
  signOut(@Auth() auth: AccessClaims, @Param('id', ParseUUIDPipe) id: string): Promise<void> {
    return this.admin.signOut(auth.userId, id);
  }

  @Delete('users/:id/photo')
  @HttpCode(204)
  @ApiNoContentResponse()
  removePhoto(@Auth() auth: AccessClaims, @Param('id', ParseUUIDPipe) id: string): Promise<void> {
    return this.admin.removePhoto(auth.userId, id);
  }

  @Get('reports')
  @ApiOkResponse({ type: AdminList })
  async reports(): Promise<AdminList> {
    return { items: await this.admin.reports() };
  }

  @Post('reports/users/:id')
  @HttpCode(204)
  @ApiNoContentResponse()
  userReport(
    @Auth() auth: AccessClaims,
    @Param('id', ParseUUIDPipe) id: string,
    @Body() body: UserReportDecision,
  ): Promise<void> {
    return this.admin.decideUserReport(auth.userId, id, body);
  }

  @Post('reports/channels/:id')
  @HttpCode(204)
  @ApiNoContentResponse()
  channelReport(
    @Auth() auth: AccessClaims,
    @Param('id', ParseUUIDPipe) id: string,
    @Body() body: ChannelReportDecision,
  ): Promise<void> {
    return this.admin.decideChannelReport(auth.userId, id, body);
  }

  @Get('channels')
  @ApiOkResponse({ type: AdminList })
  async channels(@Query('q') q?: string): Promise<AdminList> {
    return { items: await this.admin.channels(text(q)) };
  }

  @Patch('channels/:id')
  @HttpCode(204)
  @ApiNoContentResponse()
  moderate(
    @Auth() auth: AccessClaims,
    @Param('id', ParseUUIDPipe) id: string,
    @Body() body: ChannelModeration,
  ): Promise<void> {
    return this.admin.moderate(auth.userId, id, body);
  }

  @Get('support')
  @ApiOkResponse({ type: AdminList })
  async support(): Promise<AdminList> {
    return { items: await this.admin.support() };
  }

  @Post('support/:id')
  @HttpCode(204)
  @ApiNoContentResponse()
  answer(
    @Auth() auth: AccessClaims,
    @Param('id', ParseUUIDPipe) id: string,
    @Body() body: SupportAnswer,
  ): Promise<void> {
    return this.admin.answer(auth.userId, id, body.reply ?? '');
  }

  @Get('announcements')
  @ApiOkResponse({ type: Announcements })
  async announcements(): Promise<Announcements> {
    return { items: await this.admin.announcements() };
  }

  @Post('announcements')
  @ApiCreatedResponse({ type: Announcement })
  announce(@Auth() auth: AccessClaims, @Body() body: AnnouncementBody): Promise<Announcement> {
    return this.admin.announce(auth.userId, body);
  }

  @Delete('announcements/:id')
  @HttpCode(204)
  @ApiNoContentResponse()
  withdraw(@Auth() auth: AccessClaims, @Param('id', ParseUUIDPipe) id: string): Promise<void> {
    return this.admin.withdraw(auth.userId, id);
  }

  @Get('settings')
  @ApiOkResponse({ schema: { type: 'object', additionalProperties: true } })
  settings(): Promise<Record<string, unknown>> {
    return this.admin.settings();
  }

  @Put('settings/switches/:key')
  @HttpCode(204)
  @ApiNoContentResponse()
  setSwitch(
    @Auth() auth: AccessClaims,
    @Param('key') key: string,
    @Body() body: SwitchBody,
  ): Promise<void> {
    return this.admin.setSwitch(auth.userId, key, body.enabled);
  }

  @Put('settings/versions/:platform')
  @HttpCode(204)
  @ApiNoContentResponse()
  setVersions(
    @Auth() auth: AccessClaims,
    @Param('platform') platform: string,
    @Body() body: VersionsBody,
  ): Promise<void> {
    return this.admin.setVersions(auth.userId, platform, body);
  }

  @Get('journal')
  @ApiOkResponse({ type: AdminList })
  async journal(): Promise<AdminList> {
    return { items: await this.admin.journal() };
  }
}

/** A query parameter repeated in the address arrives as a list. */
const text = (value: unknown): string => (typeof value === 'string' ? value : '');

/** What every signed-in account reads from those who run the service. */
@ApiTags('account')
@ApiBearerAuth()
@UseGuards(AuthGuard)
@Controller()
export class TeamController {
  constructor(@Inject(AdminService) private readonly admin: AdminService) {}

  @Get('announcements')
  @ApiOkResponse({ type: Announcements })
  async announcements(): Promise<Announcements> {
    return { items: await this.admin.announcements() };
  }

  @Get('me/support')
  @ApiOkResponse({ type: AdminList })
  async requests(@Auth() auth: AccessClaims): Promise<AdminList> {
    return { items: await this.admin.myRequests(auth.userId) };
  }
}
