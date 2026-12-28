import { Body, Controller, Get, HttpCode, Inject, Post, UseGuards } from '@nestjs/common';
import { ApiBearerAuth, ApiNoContentResponse, ApiOkResponse, ApiTags } from '@nestjs/swagger';
import { Throttle } from '../../common/rate-limit.js';
import { Auth, AuthGuard } from '../auth/auth.guard.js';
import type { AccessClaims } from '../auth/token.service.js';
import { AccountDataService } from './account-data.service.js';
import { AccountExport, DeleteAccountBody } from './dto.js';

@ApiTags('account')
@ApiBearerAuth()
@UseGuards(AuthGuard)
@Controller('me')
export class AccountDataController {
  constructor(@Inject(AccountDataService) private readonly account: AccountDataService) {}

  @Get('export')
  @Throttle({ default: { limit: 3, ttl: 60_000 } })
  @ApiOkResponse({ type: AccountExport })
  export(@Auth() auth: AccessClaims): Promise<AccountExport> {
    return this.account.export(auth.userId);
  }

  @Post('delete')
  @HttpCode(204)
  @Throttle({ default: { limit: 5, ttl: 60_000 } })
  @ApiNoContentResponse()
  remove(@Auth() auth: AccessClaims, @Body() body: DeleteAccountBody): Promise<void> {
    return this.account.remove(auth.userId, body);
  }
}
