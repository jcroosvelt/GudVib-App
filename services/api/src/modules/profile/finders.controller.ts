import { Body, Controller, Delete, Get, HttpCode, Inject, Put, UseGuards } from '@nestjs/common';
import { ApiBearerAuth, ApiNoContentResponse, ApiOkResponse, ApiTags } from '@nestjs/swagger';
import { Throttle } from '../../common/rate-limit.js';
import { Auth, AuthGuard } from '../auth/auth.guard.js';
import type { AccessClaims } from '../auth/token.service.js';
import { NearbyList, PhonebookBody, PositionBody, Suggestions } from './finders.dto.js';
import { FindersService } from './finders.service.js';

/** Sending a whole phone book, or moving about, is not done often. */
const BOOK = { default: { limit: 10, ttl: 3_600_000 } };
const AROUND = { default: { limit: 10, ttl: 60_000 } };

@ApiTags('profile')
@ApiBearerAuth()
@UseGuards(AuthGuard)
@Controller('me')
export class FindersController {
  constructor(@Inject(FindersService) private readonly finders: FindersService) {}

  @Put('phonebook')
  @HttpCode(204)
  @Throttle(BOOK)
  @ApiNoContentResponse()
  savePhonebook(@Auth() auth: AccessClaims, @Body() body: PhonebookBody): Promise<void> {
    return this.finders.savePhonebook(auth.userId, body.numbers);
  }

  @Delete('phonebook')
  @HttpCode(204)
  @ApiNoContentResponse()
  forgetPhonebook(@Auth() auth: AccessClaims): Promise<void> {
    return this.finders.forgetPhonebook(auth.userId);
  }

  @Get('suggestions')
  @ApiOkResponse({ type: Suggestions })
  suggestions(@Auth() auth: AccessClaims): Promise<Suggestions> {
    return this.finders.suggestions(auth.userId);
  }

  @Put('nearby')
  @Throttle(AROUND)
  @ApiOkResponse({ type: NearbyList })
  async nearby(@Auth() auth: AccessClaims, @Body() body: PositionBody): Promise<NearbyList> {
    return { items: await this.finders.nearby(auth.userId, body) };
  }

  @Delete('nearby')
  @HttpCode(204)
  @ApiNoContentResponse()
  leaveNearby(@Auth() auth: AccessClaims): Promise<void> {
    return this.finders.leaveNearby(auth.userId);
  }
}
