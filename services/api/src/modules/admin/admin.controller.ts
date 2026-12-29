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
  Post,
  Put,
  Query,
  UseGuards,
} from '@nestjs/common';
import { ApiBearerAuth, ApiOkResponse, ApiTags } from '@nestjs/swagger';
import { Throttle } from '../../common/rate-limit.js';
import { Auth, AuthGuard } from '../auth/auth.guard.js';
import type { AccessClaims } from '../auth/token.service.js';
import { AdminGuard } from './admin.guard.js';
import { AdminToolsService } from './admin.service.js';
import {
  AdminChannelList,
  AdminEntryList,
  AdminOverview,
  AdminPremium,
  AdminReportList,
  AdminServices,
  AdminSettings,
  AdminUserList,
  AnnouncementBody,
  AnnouncementList,
  ChannelActionBody,
  GiftBody,
  GiftCodeParam,
  PlanBody,
  RateBody,
  ReportDecisionBody,
  SearchQuery,
  UserActionBody,
} from './dto.js';

/** What everyone reads: the announcements of the moment. */
@ApiTags('announcements')
@ApiBearerAuth()
@UseGuards(AuthGuard)
@Controller('announcements')
export class AnnouncementsController {
  constructor(@Inject(AdminToolsService) private readonly tools: AdminToolsService) {}

  @Get()
  @ApiOkResponse({ type: AnnouncementList })
  async list(): Promise<AnnouncementList> {
    return { items: await this.tools.announcements() };
  }
}

@ApiTags('admin')
@ApiBearerAuth()
@UseGuards(AuthGuard, AdminGuard)
@Throttle({ default: { limit: 120, ttl: 60_000 } })
@Controller('admin')
export class AdminController {
  constructor(@Inject(AdminToolsService) private readonly tools: AdminToolsService) {}

  /** Answers 204 to an administrator, and 404 to anyone else. */
  @Get('me')
  @HttpCode(204)
  me(): void {}

  @Get('overview')
  @ApiOkResponse({ type: AdminOverview })
  overview(): Promise<AdminOverview> {
    return this.tools.overview();
  }

  @Get('users')
  @ApiOkResponse({ type: AdminUserList })
  async users(@Query() query: SearchQuery): Promise<AdminUserList> {
    return { items: await this.tools.users(query.q) };
  }

  @Post('users/:id/action')
  @HttpCode(204)
  act(
    @Auth() auth: AccessClaims,
    @Param('id', ParseUUIDPipe) id: string,
    @Body() body: UserActionBody,
  ): Promise<void> {
    return this.tools.act(auth.userId, id, body);
  }

  @Get('reports')
  @ApiOkResponse({ type: AdminReportList })
  async reports(): Promise<AdminReportList> {
    return { items: await this.tools.reports() };
  }

  @Post('reports/:kind/:id')
  @HttpCode(204)
  decide(
    @Auth() auth: AccessClaims,
    @Param('kind', new ParseEnumPipe({ account: 'account', channel: 'channel' }))
    kind: 'account' | 'channel',
    @Param('id', ParseUUIDPipe) id: string,
    @Body() body: ReportDecisionBody,
  ): Promise<void> {
    return this.tools.decide(auth.userId, kind, id, body);
  }

  @Get('channels')
  @ApiOkResponse({ type: AdminChannelList })
  async channels(@Query() query: SearchQuery): Promise<AdminChannelList> {
    return { items: await this.tools.channels(query.q) };
  }

  @Post('channels/:id')
  @HttpCode(204)
  setChannel(
    @Auth() auth: AccessClaims,
    @Param('id', ParseUUIDPipe) id: string,
    @Body() body: ChannelActionBody,
  ): Promise<void> {
    return this.tools.setChannel(auth.userId, id, body);
  }

  @Get('premium')
  @ApiOkResponse({ type: AdminPremium })
  premium(): Promise<AdminPremium> {
    return this.tools.premium();
  }

  @Put('rate')
  @HttpCode(204)
  setRate(@Auth() auth: AccessClaims, @Body() body: RateBody): Promise<void> {
    return this.tools.setRate(auth.userId, body);
  }

  @Put('plans')
  @HttpCode(204)
  setPlan(@Auth() auth: AccessClaims, @Body() body: PlanBody): Promise<void> {
    return this.tools.setPlan(auth.userId, body);
  }

  @Post('gifts')
  createGift(@Auth() auth: AccessClaims, @Body() body: GiftBody): Promise<{ code: string }> {
    return this.tools.createGift(auth.userId, body);
  }

  @Delete('gifts/:code')
  @HttpCode(204)
  closeGift(@Auth() auth: AccessClaims, @Param() param: GiftCodeParam): Promise<void> {
    return this.tools.closeGift(auth.userId, param.code);
  }

  @Post('announcements')
  @HttpCode(204)
  announce(@Auth() auth: AccessClaims, @Body() body: AnnouncementBody): Promise<void> {
    return this.tools.announce(auth.userId, body);
  }

  @Delete('announcements/:id')
  @HttpCode(204)
  withdraw(@Auth() auth: AccessClaims, @Param('id', ParseUUIDPipe) id: string): Promise<void> {
    return this.tools.withdraw(auth.userId, id);
  }

  @Get('settings')
  @ApiOkResponse({ type: AdminSettings })
  settings(): Promise<AdminSettings> {
    return this.tools.settings();
  }

  @Put('settings')
  @ApiOkResponse({ type: AdminSettings })
  saveSettings(@Auth() auth: AccessClaims, @Body() body: AdminSettings): Promise<AdminSettings> {
    return this.tools.saveSettings(auth.userId, body);
  }

  @Get('services')
  @ApiOkResponse({ type: AdminServices })
  services(): Promise<AdminServices> {
    return this.tools.services();
  }

  @Get('journal')
  @ApiOkResponse({ type: AdminEntryList })
  async journal(): Promise<AdminEntryList> {
    return { items: await this.tools.journal() };
  }
}
