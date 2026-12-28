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
import {
  ApiBearerAuth,
  ApiCreatedResponse,
  ApiNoContentResponse,
  ApiOkResponse,
  ApiTags,
} from '@nestjs/swagger';
import { Throttle } from '../../common/rate-limit.js';
import { Auth, AuthGuard } from '../auth/auth.guard.js';
import type { AccessClaims } from '../auth/token.service.js';
import { CallsService } from './calls.service.js';
import { CallAccess, CallList, CallSummary, StartCallBody } from './dto.js';

@ApiTags('calls')
@ApiBearerAuth()
@UseGuards(AuthGuard)
@Controller('calls')
export class CallsController {
  constructor(@Inject(CallsService) private readonly calls: CallsService) {}

  @Post()
  @Throttle({ default: { limit: 10, ttl: 60_000 } })
  @ApiCreatedResponse({ type: CallAccess })
  start(@Auth() auth: AccessClaims, @Body() body: StartCallBody): Promise<CallAccess> {
    return this.calls.start(auth, body);
  }

  /** The last calls of this account. */
  @Get()
  @ApiOkResponse({ type: CallList })
  list(@Auth() auth: AccessClaims): Promise<CallList> {
    return this.calls.list(auth.userId);
  }

  /** Asked while a call rings, to learn that the other side gave up. */
  @Get(':id')
  @Throttle({ default: { limit: 120, ttl: 60_000 } })
  @ApiOkResponse({ type: CallSummary })
  get(@Auth() auth: AccessClaims, @Param('id', ParseUUIDPipe) id: string): Promise<CallSummary> {
    return this.calls.get(auth.userId, id);
  }

  @Post(':id/answer')
  @HttpCode(200)
  @ApiOkResponse({ type: CallAccess })
  answer(@Auth() auth: AccessClaims, @Param('id', ParseUUIDPipe) id: string): Promise<CallAccess> {
    return this.calls.answer(auth, id);
  }

  @Post(':id/decline')
  @HttpCode(204)
  @ApiNoContentResponse()
  decline(@Auth() auth: AccessClaims, @Param('id', ParseUUIDPipe) id: string): Promise<void> {
    return this.calls.decline(auth.userId, id);
  }

  @Post(':id/end')
  @HttpCode(204)
  @ApiNoContentResponse()
  end(@Auth() auth: AccessClaims, @Param('id', ParseUUIDPipe) id: string): Promise<void> {
    return this.calls.end(auth, id);
  }
}
