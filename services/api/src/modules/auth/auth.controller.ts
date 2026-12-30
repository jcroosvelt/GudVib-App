import { Body, Controller, HttpCode, Inject, Post, UseGuards } from '@nestjs/common';
import { ApiBearerAuth, ApiNoContentResponse, ApiOkResponse, ApiTags } from '@nestjs/swagger';
import { Throttle } from '../../common/rate-limit.js';
import { Auth, AuthGuard } from './auth.guard.js';
import { AuthService } from './auth.service.js';
import { GoogleSignInBody, RefreshBody, SessionResponse } from './dto.js';
import type { AccessClaims } from './token.service.js';

/*
 * Counted by address, which many people may share. A sign-in needs a token
 * signed by Google, and a renewal a secret nobody can guess.
 */
const SIGN_IN = { default: { limit: 120, ttl: 60_000 } };
const RENEW = { default: { limit: 600, ttl: 60_000 } };

@ApiTags('auth')
@Controller('auth')
export class AuthController {
  constructor(@Inject(AuthService) private readonly auth: AuthService) {}

  @Post('google')
  @HttpCode(200)
  @Throttle(SIGN_IN)
  @ApiOkResponse({ type: SessionResponse })
  google(@Body() body: GoogleSignInBody): Promise<SessionResponse> {
    return this.auth.signInWithGoogle(body);
  }

  @Post('refresh')
  @HttpCode(200)
  @Throttle(RENEW)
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
