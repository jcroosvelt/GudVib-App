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
  UseGuards,
} from '@nestjs/common';
import { ApiBearerAuth, ApiCreatedResponse, ApiOkResponse, ApiTags } from '@nestjs/swagger';
import { Throttle } from '../../common/rate-limit.js';
import { Auth, AuthGuard } from '../auth/auth.guard.js';
import type { AccessClaims } from '../auth/token.service.js';
import {
  DecisionBody,
  NewContributionBody,
  NewExpenseBody,
  NewWalletBody,
  Wallet,
  WalletList,
} from './dto.js';
import { WalletsService } from './wallets.service.js';

const WRITES = { default: { limit: 30, ttl: 60_000 } };

@ApiTags('wallets')
@ApiBearerAuth()
@UseGuards(AuthGuard)
@Controller()
export class WalletsController {
  constructor(@Inject(WalletsService) private readonly wallets: WalletsService) {}

  @Get('chats/:id/wallets')
  @ApiOkResponse({ type: WalletList })
  list(@Auth() auth: AccessClaims, @Param('id', ParseUUIDPipe) id: string): Promise<WalletList> {
    return this.wallets.list(auth.userId, id);
  }

  @Post('chats/:id/wallets')
  @Throttle(WRITES)
  @ApiCreatedResponse({ type: Wallet })
  create(
    @Auth() auth: AccessClaims,
    @Param('id', ParseUUIDPipe) id: string,
    @Body() body: NewWalletBody,
  ): Promise<Wallet> {
    return this.wallets.create(auth.userId, id, body);
  }

  @Get('wallets/:id')
  @ApiOkResponse({ type: Wallet })
  read(@Auth() auth: AccessClaims, @Param('id', ParseUUIDPipe) id: string): Promise<Wallet> {
    return this.wallets.read(auth.userId, id);
  }

  @Post('wallets/:id/contributions')
  @Throttle(WRITES)
  @ApiCreatedResponse({ type: Wallet })
  contribute(
    @Auth() auth: AccessClaims,
    @Param('id', ParseUUIDPipe) id: string,
    @Body() body: NewContributionBody,
  ): Promise<Wallet> {
    return this.wallets.contribute(auth.userId, id, body);
  }

  @Post('wallets/:id/contributions/:line/decide')
  @HttpCode(200)
  @Throttle(WRITES)
  @ApiOkResponse({ type: Wallet })
  decide(
    @Auth() auth: AccessClaims,
    @Param('id', ParseUUIDPipe) id: string,
    @Param('line', ParseUUIDPipe) line: string,
    @Body() body: DecisionBody,
  ): Promise<Wallet> {
    return this.wallets.decide(auth.userId, id, line, body.confirmed);
  }

  @Delete('wallets/:id/contributions/:line')
  @Throttle(WRITES)
  @ApiOkResponse({ type: Wallet })
  withdraw(
    @Auth() auth: AccessClaims,
    @Param('id', ParseUUIDPipe) id: string,
    @Param('line', ParseUUIDPipe) line: string,
  ): Promise<Wallet> {
    return this.wallets.withdraw(auth.userId, id, line);
  }

  @Post('wallets/:id/expenses')
  @Throttle(WRITES)
  @ApiCreatedResponse({ type: Wallet })
  spend(
    @Auth() auth: AccessClaims,
    @Param('id', ParseUUIDPipe) id: string,
    @Body() body: NewExpenseBody,
  ): Promise<Wallet> {
    return this.wallets.spend(auth.userId, id, body);
  }

  @Post('wallets/:id/expenses/:line/void')
  @HttpCode(200)
  @Throttle(WRITES)
  @ApiOkResponse({ type: Wallet })
  voidExpense(
    @Auth() auth: AccessClaims,
    @Param('id', ParseUUIDPipe) id: string,
    @Param('line', ParseUUIDPipe) line: string,
  ): Promise<Wallet> {
    return this.wallets.voidExpense(auth.userId, id, line);
  }

  @Post('wallets/:id/close')
  @HttpCode(200)
  @Throttle(WRITES)
  @ApiOkResponse({ type: Wallet })
  close(@Auth() auth: AccessClaims, @Param('id', ParseUUIDPipe) id: string): Promise<Wallet> {
    return this.wallets.close(auth.userId, id);
  }
}
