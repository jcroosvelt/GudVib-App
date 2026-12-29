import {
  BadRequestException,
  ConflictException,
  HttpException,
  HttpStatus,
  Inject,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import type pg from 'pg';
import type { UpdateProfileBody } from '../profile/dto.js';
import { PG_POOL } from '../../database/pg-pool.token.js';
import type { AvailabilityResponse, Profile } from './dto.js';
import { normalizeUsername, usernameProblem } from './username.js';

/** Days between two username changes. */
export const USERNAME_CHANGE_DAYS = 30;

@Injectable()
export class ProfileService {
  constructor(@Inject(PG_POOL) private readonly pool: pg.Pool) {}

  async isAdmin(userId: string): Promise<boolean> {
    const { rowCount } = await this.pool.query('SELECT 1 FROM admin_accounts WHERE user_id = $1', [
      userId,
    ]);
    return Boolean(rowCount);
  }

  async find(userId: string, db: pg.Pool | pg.PoolClient = this.pool): Promise<Profile | null> {
    const { rows } = await db.query<Profile>(
      `SELECT username_normalized AS username, display_name AS "displayName", bio
         FROM user_profiles WHERE user_id = $1`,
      [userId],
    );
    return rows[0] ?? null;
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
    const displayName = cleanName(name);
    if (usernameProblem(username)) throw new BadRequestException();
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
    return { username, displayName, bio: null };
  }

  /**
   * Changes the name, the bio or the username. A username may change once per
   * period; the previous one stays reserved that long, so nobody can take it
   * over and pass for its former owner.
   */
  async update(userId: string, changes: UpdateProfileBody): Promise<Profile> {
    const client = await this.pool.connect();
    try {
      await client.query('BEGIN');
      // Locks the profile: two concurrent renames cannot both pass the check.
      const { rows } = await client.query<Profile>(
        `SELECT username_normalized AS username, display_name AS "displayName", bio
           FROM user_profiles WHERE user_id = $1 FOR UPDATE`,
        [userId],
      );
      const current = rows[0];
      if (!current) throw new NotFoundException();

      const next: Profile = {
        username: current.username,
        displayName: current.displayName,
        bio: current.bio,
      };
      if (changes.displayName != null) next.displayName = cleanName(changes.displayName);
      if (changes.bio != null) {
        const bio = changes.bio.trim();
        if (Array.from(bio).length > 160) throw new BadRequestException();
        next.bio = bio || null;
      }
      if (changes.username != null) next.username = normalizeUsername(changes.username);

      if (next.username !== current.username) {
        if (usernameProblem(next.username)) throw new BadRequestException();
        const recent = await client.query(
          `SELECT 1 FROM username_history WHERE user_id = $1 AND reserved_until > now()
              AND username_normalized <> $2`,
          [userId, next.username],
        );
        if (recent.rowCount) {
          throw new HttpException('Username changed recently', HttpStatus.TOO_MANY_REQUESTS);
        }
        if (!(await this.availability(userId, next.username)).available) {
          throw new ConflictException();
        }
        await client.query(
          `INSERT INTO username_history (user_id, username_normalized, reserved_until)
           VALUES ($1, $2, now() + make_interval(days => $3))`,
          [userId, current.username, USERNAME_CHANGE_DAYS],
        );
      }
      await client.query(
        `UPDATE user_profiles
            SET username_normalized = $2, display_name = $3, bio = $4, updated_at = now()
          WHERE user_id = $1`,
        [userId, next.username, next.displayName, next.bio],
      );
      await client.query('COMMIT');
      return next;
    } catch (error) {
      await client.query('ROLLBACK');
      if ((error as { code?: string }).code === '23505') throw new ConflictException();
      throw error;
    } finally {
      client.release();
    }
  }
}

function cleanName(name: string): string {
  const displayName = name.trim().replace(/\s+/g, ' ');
  // Code points, as PostgreSQL counts them.
  const length = Array.from(displayName).length;
  if (length < 1 || length > 50) throw new BadRequestException();
  return displayName;
}
