import { Body, Controller, HttpCode, Inject, Post, UseGuards } from '@nestjs/common';
import { ApiBearerAuth, ApiNoContentResponse, ApiOkResponse, ApiTags } from '@nestjs/swagger';
import { Throttle } from '../../common/rate-limit.js';
import { Auth, AuthGuard } from './auth.guard.js';
import { AuthService } from './auth.service.js';
import { GoogleSignInBody, RefreshBody, SessionResponse } from './dto.js';
import type { AccessClaims } from './token.service.js';

const STRICT = { default: { limit: 20, ttl: 60_000 } };

@ApiTags('auth')
@Controller('auth')
export class AuthController {
  constructor(@Inject(AuthService) private readonly auth: AuthService) {}

  @Post('google')
  @HttpCode(200)
  @Throttle(STRICT)
  @ApiOkResponse({ type: SessionResponse })
  google(@Body() body: GoogleSignInBody): Promise<SessionResponse> {
    return this.auth.signInWithGoogle(body);
  }

  @Post('refresh')
  @HttpCode(200)
  @Throttle(STRICT)
  @ApiOkResponse({ type: SessionResponse })
  refresh(@Body() body: RefreshBody): Promise<SessionResponse> {
    return this.auth.refresh(body.refreshToken);
  }

  @Post('logout')
  @HttpCode(204)
  @UseGuards(AuthGuard)
  @ApiBearerAuth()
  @ApiNoContentResponse()
  logout(@Auth() auth: AccessClaims): Promise<void> {
    return this.auth.signOut(auth.sessionId);
  }
}
