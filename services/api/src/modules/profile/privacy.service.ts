import { Inject, Injectable } from '@nestjs/common';
import type pg from 'pg';
import { PG_POOL } from '../../database/pg-pool.token.js';
import type { PrivacySettings, UpdatePrivacyBody } from './dto.js';

const COLUMNS = {
  discoverableBy: 'discoverable_by',
  invitableBy: 'invitable_by',
  avatarVisibility: 'avatar_visibility',
  bioVisibility: 'bio_visibility',
  presenceVisibility: 'presence_visibility',
  storyVisibility: 'story_visibility',
  readReceipts: 'read_receipts_enabled',
  typingIndicator: 'typing_enabled',
  profileCapture: 'profile_capture_enabled',
} as const;

const SELECTION = Object.entries(COLUMNS)
  .map(([name, column]) => `${column} AS "${name}"`)
  .join(', ');

@Injectable()
export class PrivacyService {
  constructor(@Inject(PG_POOL) private readonly pool: pg.Pool) {}

  async read(userId: string): Promise<PrivacySettings> {
    // The row is created on first use, with the protective defaults of ADR 0006.
    await this.pool.query(
      'INSERT INTO user_privacy_settings (user_id) VALUES ($1) ON CONFLICT (user_id) DO NOTHING',
      [userId],
    );
    const { rows } = await this.pool.query<PrivacySettings>(
      `SELECT ${SELECTION} FROM user_privacy_settings WHERE user_id = $1`,
      [userId],
    );
    return rows[0]!;
  }

  async update(userId: string, changes: UpdatePrivacyBody): Promise<PrivacySettings> {
    await this.read(userId);
    // Column names come from the constant above, never from the request.
    const entries = Object.entries(COLUMNS).filter(
      ([name]) => changes[name as keyof UpdatePrivacyBody] != null,
    );
    if (entries.length > 0) {
      const assignments = entries.map(([, column], i) => `${column} = $${i + 2}`);
      await this.pool.query(
        `UPDATE user_privacy_settings SET ${assignments.join(', ')}, updated_at = now()
          WHERE user_id = $1`,
        [userId, ...entries.map(([name]) => changes[name as keyof UpdatePrivacyBody])],
      );
    }
    return this.read(userId);
  }
}
