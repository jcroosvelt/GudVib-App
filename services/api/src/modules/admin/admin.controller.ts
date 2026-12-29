import {
  Body,
  Controller,
  Delete,
  Get,
  HttpCode,
  Inject,
  Param,
  ParseEnumPipe,
  ParseUUIDPipe,
  Patch,
  Post,
  Put,
  Query,
  UseGuards,
} from '@nestjs/common';
import { ApiBearerAuth, ApiTags } from '@nestjs/swagger';
import { Auth, AuthGuard } from '../auth/auth.guard.js';
import type { AccessClaims } from '../auth/token.service.js';
import { PLATFORMS, type Platform } from '../meta/compatibility.dto.js';
import { AdminGuard } from './admin.guard.js';
import { AdminService } from './admin.service.js';
import {
  AnnouncementBody,
  ChannelFlagsBody,
  DecisionBody,
  SupportReplyBody,
  SwitchesBody,
  VersionBody,
} from './dto.js';

const Id = () => Param('id', ParseUUIDPipe);

@ApiTags('admin')
@ApiBearerAuth()
@UseGuards(AuthGuard, AdminGuard)
@Controller('admin')
export class AdminController {
  constructor(@Inject(AdminService) private readonly admin: AdminService) {}

  @Get('overview')
  overview() {
    return this.admin.overview();
  }

  @Get('users')
  async users(@Query('q') query = '') {
    return { items: await this.admin.users(String(query)) };
  }

  @Post('users/:id/suspend')
  @HttpCode(204)
  suspend(@Auth() auth: AccessClaims, @Id() id: string): Promise<void> {
    return this.admin.setSuspended(auth.userId, id, true);
  }

  @Post('users/:id/reactivate')
  @HttpCode(204)
  reactivate(@Auth() auth: AccessClaims, @Id() id: string): Promise<void> {
    return this.admin.setSuspended(auth.userId, id, false);
  }

  @Post('users/:id/sign-out')
  @HttpCode(204)
  signOut(@Auth() auth: AccessClaims, @Id() id: string): Promise<void> {
    return this.admin.signOut(auth.userId, id);
  }

  @Get('reports')
  reports() {
    return this.admin.reports();
  }

  @Post('reports/accounts/:id')
  @HttpCode(204)
  decide(@Auth() auth: AccessClaims, @Id() id: string, @Body() body: DecisionBody): Promise<void> {
    return this.admin.decideAccountReport(auth.userId, id, body);
  }

  @Post('reports/channels/:id/resolve')
  @HttpCode(204)
  resolve(@Auth() auth: AccessClaims, @Id() id: string): Promise<void> {
    return this.admin.resolveChannelReport(auth.userId, id);
  }

  @Get('channels')
  async channels(@Query('q') query = '') {
    return { items: await this.admin.channels(String(query)) };
  }

  @Patch('channels/:id')
  @HttpCode(204)
  channel(
    @Auth() auth: AccessClaims,
    @Id() id: string,
    @Body() body: ChannelFlagsBody,
  ): Promise<void> {
    return this.admin.setChannel(auth.userId, id, body);
  }

  @Delete('posts/:id')
  @HttpCode(204)
  removePost(@Auth() auth: AccessClaims, @Id() id: string): Promise<void> {
    return this.admin.removePost(auth.userId, id);
  }

  @Get('support')
  async support() {
    return { items: await this.admin.support() };
  }

  @Post('support/:id/reply')
  @HttpCode(204)
  reply(
    @Auth() auth: AccessClaims,
    @Id() id: string,
    @Body() body: SupportReplyBody,
  ): Promise<void> {
    return this.admin.reply(auth.userId, id, body.reply);
  }

  @Post('support/:id/close')
  @HttpCode(204)
  close(@Auth() auth: AccessClaims, @Id() id: string): Promise<void> {
    return this.admin.close(auth.userId, id);
  }

  @Get('announcements')
  async announcements() {
    return { items: await this.admin.announcements() };
  }

  @Post('announcements')
  @HttpCode(204)
  announce(@Auth() auth: AccessClaims, @Body() body: AnnouncementBody): Promise<void> {
    return this.admin.announce(auth.userId, body);
  }

  @Delete('announcements/:id')
  @HttpCode(204)
  withdraw(@Auth() auth: AccessClaims, @Id() id: string): Promise<void> {
    return this.admin.withdraw(auth.userId, id);
  }

  @Get('settings')
  settings() {
    return this.admin.settings();
  }

  @Patch('settings')
  @HttpCode(204)
  setSwitches(@Auth() auth: AccessClaims, @Body() body: SwitchesBody): Promise<void> {
    return this.admin.setSwitches(auth.userId, body);
  }

  @Put('versions/:platform')
  @HttpCode(204)
  setVersion(
    @Auth() auth: AccessClaims,
    @Param('platform', new ParseEnumPipe(Object.fromEntries(PLATFORMS.map((p) => [p, p]))))
    platform: Platform,
    @Body() body: VersionBody,
  ): Promise<void> {
    return this.admin.setVersion(auth.userId, platform, body);
  }

  @Get('audit')
  async audit() {
    return { items: await this.admin.audit() };
  }

  @Post('clean-up')
  @HttpCode(204)
  cleanUp(@Auth() auth: AccessClaims): Promise<void> {
    return this.admin.cleanUp(auth.userId);
  }
}
