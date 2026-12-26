import {
  createParamDecorator,
  Inject,
  Injectable,
  UnauthorizedException,
  type CanActivate,
  type ExecutionContext,
} from '@nestjs/common';
import type { Request } from 'express';
import type pg from 'pg';
import { PG_POOL } from '../../database/pg-pool.token.js';
import { TokenService, type AccessClaims } from './token.service.js';

type AuthenticatedRequest = Request & { auth?: AccessClaims };

/** A valid token is not enough: the account and its session must still be live. */
@Injectable()
export class AuthGuard implements CanActivate {
  constructor(
    @Inject(TokenService) private readonly tokens: TokenService,
    @Inject(PG_POOL) private readonly pool: pg.Pool,
  ) {}

  async canActivate(context: ExecutionContext): Promise<boolean> {
    const request = context.switchToHttp().getRequest<AuthenticatedRequest>();
    const [scheme, token] = request.headers.authorization?.split(' ') ?? [];
    if (scheme !== 'Bearer' || !token) throw new UnauthorizedException();
    const claims = await this.tokens.verifyAccess(token);
    const { rowCount } = await this.pool.query(
      `SELECT 1 FROM users u
        WHERE u.id = $1 AND u.status = 'active' AND u.security_version = $2
          AND EXISTS (SELECT 1 FROM device_sessions s
                       WHERE s.family_id = $3 AND s.user_id = u.id
                         AND s.revoked_at IS NULL AND s.expires_at > now())`,
      [claims.userId, claims.securityVersion, claims.sessionId],
    );
    if (!rowCount) throw new UnauthorizedException();
    request.auth = claims;
    return true;
  }
}

export const Auth = createParamDecorator(
  (_data: unknown, context: ExecutionContext): AccessClaims =>
    context.switchToHttp().getRequest<AuthenticatedRequest>().auth!,
);
