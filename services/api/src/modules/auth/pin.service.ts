import {
  ForbiddenException,
  HttpException,
  Inject,
  Injectable,
  ServiceUnavailableException,
} from '@nestjs/common';
import { createHmac, randomBytes, scrypt, timingSafeEqual } from 'node:crypto';
import type pg from 'pg';
import { ENV, type Env } from '../../config/env.js';
import { PG_POOL } from '../../database/pg-pool.token.js';

/** Wrong codes before a pause, and the pauses in minutes. */
export const PIN_TRIES = 5;
const PAUSES = [15, 60, 1440];
const RESET_DAYS = 7;

/** A refusal the app can tell apart, by its `reason`. */
const refused = (reason: 'pin_required' | 'pin_wrong' | 'pin_reset_pending') =>
  new ForbiddenException({ reason });

@Injectable()
export class PinService {
  constructor(
    @Inject(PG_POOL) private readonly pool: pg.Pool,
    @Inject(ENV) private readonly env: Env,
  ) {}

  async has(userId: string, db: pg.Pool | pg.PoolClient = this.pool): Promise<boolean> {
    const { rowCount } = await db.query(
      "SELECT 1 FROM account_recovery_options WHERE user_id = $1 AND method = 'sign_in_pin'",
      [userId],
    );
    return Boolean(rowCount);
  }

  /** Chooses the code; changing it needs the current one. */
  async set(userId: string, pin: string, currentPin?: string): Promise<void> {
    if (await this.has(userId)) {
      if (!currentPin) throw refused('pin_required');
      await this.verify(userId, currentPin);
    }
    const salt = randomBytes(16);
    await this.pool.query(
      `INSERT INTO account_recovery_options (user_id, method, verifier_hash, salt)
       VALUES ($1, 'sign_in_pin', $2, $3)
       ON CONFLICT (user_id, method) DO UPDATE
         SET verifier_hash = $2, salt = $3, failures = 0, lockouts = 0,
             locked_until = NULL, reset_after = NULL`,
      [userId, await this.hash(pin, salt), salt],
    );
    await this.log(userId, 'pin.set');
  }

  /** For what cannot be undone: the code, when the account has one. */
  async confirm(userId: string, pin?: string): Promise<void> {
    if (!(await this.has(userId))) return;
    if (!pin) throw refused('pin_required');
    await this.verify(userId, pin);
  }

  /**
   * Gate of a sign-in from a new installation. `forgot` starts, or honours, the
   * delayed removal of a forgotten code.
   */
  async admit(userId: string, pin?: string, forgot = false): Promise<void> {
    const { rows } = await this.pool.query<{ due: boolean | null }>(
      `SELECT reset_after <= now() AS due FROM account_recovery_options
        WHERE user_id = $1 AND method = 'sign_in_pin'`,
      [userId],
    );
    const row = rows[0];
    if (!row) return;
    if (row.due) {
      await this.pool.query(
        "DELETE FROM account_recovery_options WHERE user_id = $1 AND method = 'sign_in_pin'",
        [userId],
      );
      await this.log(userId, 'pin.reset');
      return;
    }
    if (pin) return this.verify(userId, pin);
    if (!forgot) throw refused('pin_required');
    await this.pool.query(
      `UPDATE account_recovery_options
          SET reset_after = COALESCE(reset_after, now() + make_interval(days => $2))
        WHERE user_id = $1 AND method = 'sign_in_pin'`,
      [userId, RESET_DAYS],
    );
    await this.log(userId, 'pin.reset_requested');
    throw refused('pin_reset_pending');
  }

  /** A signed-in device is still in use: the owner did not lose the account. */
  async cancelReset(userId: string, db: pg.PoolClient): Promise<void> {
    await db.query(
      "UPDATE account_recovery_options SET reset_after = NULL WHERE user_id = $1 AND method = 'sign_in_pin'",
      [userId],
    );
  }

  private async verify(userId: string, pin: string): Promise<void> {
    // The try is counted before the code is compared, in one statement, so
    // parallel guesses cannot slip past the limit.
    const { rows } = await this.pool.query<{ verifier_hash: Buffer; salt: Buffer }>(
      `UPDATE account_recovery_options
          SET failures = CASE WHEN failures + 1 >= $2 THEN 0 ELSE failures + 1 END,
              lockouts = CASE WHEN failures + 1 >= $2 THEN lockouts + 1 ELSE lockouts END,
              locked_until = CASE WHEN failures + 1 >= $2
                THEN now() + make_interval(mins => ($3::int[])[LEAST(lockouts, $4) + 1])
              END
        WHERE user_id = $1 AND method = 'sign_in_pin' AND (locked_until IS NULL OR locked_until <= now())
      RETURNING verifier_hash, salt`,
      [userId, PIN_TRIES, PAUSES, PAUSES.length - 1],
    );
    const row = rows[0];
    if (!row) throw new HttpException({ reason: 'pin_locked' }, 429);
    if (!timingSafeEqual(await this.hash(pin, row.salt), row.verifier_hash)) {
      await this.log(userId, 'pin.wrong');
      throw refused('pin_wrong');
    }
    await this.pool.query(
      `UPDATE account_recovery_options SET failures = 0, lockouts = 0, locked_until = NULL, reset_after = NULL
        WHERE user_id = $1 AND method = 'sign_in_pin'`,
      [userId],
    );
  }

  /** The pepper is not in the database: a copy of it alone cannot be searched. */
  private hash(pin: string, salt: Buffer): Promise<Buffer> {
    if (!this.env.PIN_PEPPER) throw new ServiceUnavailableException();
    const peppered = createHmac('sha256', this.env.PIN_PEPPER).update(pin).digest();
    return new Promise((resolve, reject) =>
      scrypt(peppered, salt, 32, (error, key) => (error ? reject(error) : resolve(key))),
    );
  }

  private async log(userId: string, event: string): Promise<void> {
    await this.pool.query('INSERT INTO security_events (user_id, event_code) VALUES ($1, $2)', [
      userId,
      event,
    ]);
  }
}
