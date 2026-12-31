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
import { CapsulesService } from './capsules.service.js';
import { CapsuleState, CreatedCapsule, NewCapsuleBody } from './dto.js';

@ApiTags('capsules')
@ApiBearerAuth()
@UseGuards(AuthGuard)
@Controller()
export class CapsulesController {
  constructor(@Inject(CapsulesService) private readonly capsules: CapsulesService) {}

  @Post('chats/:id/capsules')
  @Throttle({ default: { limit: 10, ttl: 60_000 } })
  @ApiCreatedResponse({ type: CreatedCapsule })
  create(
    @Auth() auth: AccessClaims,
    @Param('id', ParseUUIDPipe) chatId: string,
    @Body() body: NewCapsuleBody,
  ): Promise<CreatedCapsule> {
    return this.capsules.create(auth.userId, chatId, body);
  }

  @Get('capsules/:id')
  @Throttle({ default: { limit: 60, ttl: 60_000 } })
  @ApiOkResponse({ type: CapsuleState })
  read(@Auth() auth: AccessClaims, @Param('id', ParseUUIDPipe) id: string): Promise<CapsuleState> {
    return this.capsules.read(auth.userId, id);
  }

  @Delete('capsules/:id')
  @HttpCode(204)
  @ApiNoContentResponse()
  cancel(@Auth() auth: AccessClaims, @Param('id', ParseUUIDPipe) id: string): Promise<void> {
    return this.capsules.cancel(auth.userId, id);
  }
}
