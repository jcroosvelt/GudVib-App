import { BadRequestException, ConflictException, Inject, Injectable } from '@nestjs/common';
import type pg from 'pg';
import { PG_POOL } from '../../database/pg-pool.token.js';
import type { AvailabilityResponse, Profile } from './dto.js';
import { normalizeUsername, usernameProblem } from './username.js';

@Injectable()
export class ProfileService {
  constructor(@Inject(PG_POOL) private readonly pool: pg.Pool) {}

  async find(userId: string, db: pg.Pool | pg.PoolClient = this.pool): Promise<Profile | null> {
    const { rows } = await db.query<{ username_normalized: string; display_name: string }>(
      'SELECT username_normalized, display_name FROM user_profiles WHERE user_id = $1',
      [userId],
    );
    const row = rows[0];
    return row ? { username: row.username_normalized, displayName: row.display_name } : null;
  }

  async availability(userId: string, value: string): Promise<AvailabilityResponse> {
    const username = normalizeUsername(value);
    const problem = usernameProblem(username);
    if (problem) return { available: false, reason: problem };
    const { rowCount } = await this.pool.query(
      `SELECT 1 FROM user_profiles WHERE username_normalized = $1 AND user_id <> $2
       UNION ALL
       SELECT 1 FROM username_history
        WHERE username_normalized = $1 AND reserved_until > now()
          AND user_id IS DISTINCT FROM $2`,
      [username, userId],
    );
    return rowCount ? { available: false, reason: 'taken' } : { available: true, reason: null };
  }

  async create(userId: string, value: string, name: string): Promise<Profile> {
    const username = normalizeUsername(value);
    const displayName = name.trim().replace(/\s+/g, ' ');
    // Code points, as PostgreSQL counts them.
    const length = Array.from(displayName).length;
    if (usernameProblem(username) || length < 1 || length > 50) {
      throw new BadRequestException();
    }
    if (!(await this.availability(userId, username)).available) throw new ConflictException();
    try {
      await this.pool.query(
        `INSERT INTO user_profiles (user_id, username_normalized, display_name)
         VALUES ($1, $2, $3)`,
        [userId, username, displayName],
      );
    } catch (error) {
      // Taken in the meantime, or this account already has a profile.
      if ((error as { code?: string }).code === '23505') throw new ConflictException();
      throw error;
    }
    return { username, displayName };
  }
}
