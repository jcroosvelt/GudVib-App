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
import { ApiBearerAuth, ApiCreatedResponse, ApiOkResponse, ApiTags } from '@nestjs/swagger';
import { Throttle } from '../../common/rate-limit.js';
import { Auth, AuthGuard } from '../auth/auth.guard.js';
import type { AccessClaims } from '../auth/token.service.js';
import { PremiumOrder, PremiumOrderBody, PremiumState, RedeemBody } from './dto.js';
import { PremiumService } from './premium.service.js';

@ApiTags('premium')
@ApiBearerAuth()
@UseGuards(AuthGuard)
@Controller('premium')
export class PremiumController {
  constructor(@Inject(PremiumService) private readonly premium: PremiumService) {}

  @Get()
  @Throttle({ default: { limit: 60, ttl: 60_000 } })
  @ApiOkResponse({ type: PremiumState })
  state(@Auth() auth: AccessClaims): Promise<PremiumState> {
    return this.premium.state(auth.userId);
  }

  @Post('orders')
  @Throttle({ default: { limit: 6, ttl: 60_000 } })
  @ApiCreatedResponse({ type: PremiumOrder })
  order(@Auth() auth: AccessClaims, @Body() body: PremiumOrderBody): Promise<PremiumOrder> {
    return this.premium.order(auth.userId, body);
  }

  @Post('redeem')
  @HttpCode(200)
  @Throttle({ default: { limit: 5, ttl: 60_000 } })
  @ApiOkResponse({ type: PremiumState })
  redeem(@Auth() auth: AccessClaims, @Body() body: RedeemBody): Promise<PremiumState> {
    return this.premium.redeem(auth.userId, body.code);
  }

  @Post('orders/:id/check')
  @HttpCode(200)
  @Throttle({ default: { limit: 20, ttl: 60_000 } })
  @ApiOkResponse({ type: PremiumState })
  check(@Auth() auth: AccessClaims, @Param('id', ParseUUIDPipe) id: string): Promise<PremiumState> {
    return this.premium.check(auth.userId, id);
  }
}
