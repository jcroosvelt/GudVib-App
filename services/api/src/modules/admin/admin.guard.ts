import {
  Inject,
  Injectable,
  NotFoundException,
  type CanActivate,
  type ExecutionContext,
} from '@nestjs/common';
import type { Request } from 'express';
import type pg from 'pg';
import { PG_POOL } from '../../database/pg-pool.token.js';
import type { AccessClaims } from '../auth/token.service.js';

/**
 * Behind AuthGuard. Anyone else is told there is nothing here: the existence of
 * an administration is not their business.
 */
@Injectable()
export class AdminGuard implements CanActivate {
  constructor(@Inject(PG_POOL) private readonly pool: pg.Pool) {}

  async canActivate(context: ExecutionContext): Promise<boolean> {
    const { auth } = context.switchToHttp().getRequest<Request & { auth?: AccessClaims }>();
    const { rowCount } = await this.pool.query('SELECT 1 FROM admin_accounts WHERE user_id = $1', [
      auth?.userId ?? null,
    ]);
    if (!rowCount) throw new NotFoundException();
    return true;
  }
}
