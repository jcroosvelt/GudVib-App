import { Controller, Get, Inject, UseGuards } from '@nestjs/common';
import { ApiBearerAuth, ApiTags } from '@nestjs/swagger';
import { Auth, AuthGuard } from '../auth/auth.guard.js';
import type { AccessClaims } from '../auth/token.service.js';
import { AdminService } from './admin.service.js';

/** What every signed-in account reads: the news, and whether it runs the service. */
@ApiTags('announcements')
@ApiBearerAuth()
@UseGuards(AuthGuard)
@Controller()
export class AnnouncementsController {
  constructor(@Inject(AdminService) private readonly admin: AdminService) {}

  @Get('announcements')
  async announcements() {
    return { items: await this.admin.announcements() };
  }

  @Get('me/role')
  async role(@Auth() auth: AccessClaims) {
    return { admin: await this.admin.isAdmin(auth.userId) };
  }
}
