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
 * Whether the account administers GudVib. Asked of the database at every
 * request, so that the role can be taken away at once.
 */
@Injectable()
export class AdminService {
  constructor(@Inject(PG_POOL) private readonly pool: pg.Pool) {}

  async isAdmin(userId: string): Promise<boolean> {
    const { rows } = await this.pool.query<{ admin: boolean }>(
      'SELECT is_admin AS admin FROM users WHERE id = $1',
      [userId],
    );
    return rows[0]?.admin ?? false;
  }
}

/** To anyone else, these routes do not exist. Used after [AuthGuard]. */
@Injectable()
export class AdminGuard implements CanActivate {
  constructor(@Inject(AdminService) private readonly admins: AdminService) {}

  async canActivate(context: ExecutionContext): Promise<boolean> {
    const request = context.switchToHttp().getRequest<Request & { auth?: AccessClaims }>();
    if (!request.auth || !(await this.admins.isAdmin(request.auth.userId))) {
      throw new NotFoundException();
    }
    return true;
  }
}
