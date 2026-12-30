import { ForbiddenException, Inject, Injectable, UnauthorizedException } from '@nestjs/common';
import { randomUUID } from 'node:crypto';
import type pg from 'pg';
import { PG_POOL } from '../../database/pg-pool.token.js';
import type { GoogleSignInBody, SessionResponse } from './dto.js';
import { GOOGLE_VERIFIER, type GoogleVerifier } from './google-verifier.js';
import { PinService } from './pin.service.js';
import { ProfileService } from './profile.service.js';
import { ACCESS_TOKEN_SECONDS, TokenService } from './token.service.js';
import { adminDigest, platformSettings } from '../admin/platform.js';

const SESSION_DAYS = 30;

interface Account {
  id: string;
  status: string;
  security_version: number;
}

@Injectable()
export class AuthService {
  constructor(
    @Inject(PG_POOL) private readonly pool: pg.Pool,
    @Inject(GOOGLE_VERIFIER) private readonly google: GoogleVerifier,
    @Inject(TokenService) private readonly tokens: TokenService,
    @Inject(ProfileService) private readonly profiles: ProfileService,
    @Inject(PinService) private readonly pins: PinService,
  ) {}

  async signInWithGoogle(body: GoogleSignInBody): Promise<SessionResponse> {
    this.tokens.assertConfigured();
    const identity = await this.google.verify(body.idToken);
    // Outside the transaction below: a wrong code must stay counted.
    await this.secondFactor(identity.subject, body);
    const signIn = () =>
      this.transaction(async (db) => {
        const account = await this.findOrCreate(db, identity.subject);
        if (account.status !== 'active') throw new ForbiddenException();
        if (identity.email) {
          await db.query(
            `UPDATE auth_identities SET email_hash = $2
              WHERE provider = 'google' AND provider_subject = $1`,
            [identity.subject, this.tokens.fingerprint('email', identity.email)],
          );
          await db.query(
            `UPDATE users SET is_admin = true
              WHERE id = $1 AND EXISTS (SELECT 1 FROM platform_admins WHERE digest = $2)`,
            [account.id, adminDigest(identity.email)],
          );
        }
        const deviceId = await this.device(db, account.id, body);
        const secret = this.tokens.newRefresh();
        await db.query('UPDATE user_devices SET secret_hash = $2 WHERE id = $1', [
          deviceId,
          secret.hash,
        ]);
        const session = await this.openSession(db, account, deviceId, randomUUID());
        await db.query(
          `INSERT INTO security_events (user_id, event_code) VALUES ($1, 'auth.signed_in')`,
          [account.id],
        );
        return { ...session, deviceSecret: secret.token, suggestedName: identity.name };
      });
    try {
      return await signIn();
    } catch (error) {
      // Two first sign-ins raced: the other one created the account.
      if ((error as { code?: string }).code === '23505') return signIn();
      throw error;
    }
  }

  /**
   * Rotates the refresh token. On a bad network the answer is often lost and the
   * phone comes back with the token it still has: that is accepted as long as
   * nothing newer of this sign-in was used. After that, an old token means two
   * holders, and the whole sign-in ends.
   */
  async refresh(refreshToken: string): Promise<SessionResponse> {
    this.tokens.assertConfigured();
    const result = await this.transaction(async (db) => {
      const { rows } = await db.query<
        Account & {
          session_id: string;
          family_id: string;
          device_id: string;
          rotated: boolean;
          replaced: boolean;
          followed: boolean;
          dead: boolean;
        }
      >(
        `SELECT u.id, u.status, u.security_version, s.id AS session_id, s.family_id,
                s.device_id, s.rotated_at IS NOT NULL AS rotated,
                s.revoked_at IS NOT NULL AS replaced,
                EXISTS (SELECT 1 FROM device_sessions n
                         WHERE n.family_id = s.family_id AND n.created_at > s.created_at
                           AND n.rotated_at IS NOT NULL) AS followed,
                (s.expires_at <= now() OR d.status = 'revoked'
                 OR NOT EXISTS (SELECT 1 FROM device_sessions o
                                 WHERE o.family_id = s.family_id
                                   AND o.revoked_at IS NULL)) AS dead
           FROM device_sessions s
           JOIN users u ON u.id = s.user_id
           JOIN user_devices d ON d.id = s.device_id
          WHERE s.refresh_token_hash = $1
          FOR UPDATE OF s`,
        [this.tokens.hashRefresh(refreshToken)],
      );
      const row = rows[0];
      if (!row || row.dead || row.status !== 'active') return null;
      // Set aside when another token of the same sign-in was used, or older
      // than one that was: someone else holds the newer one.
      if (row.replaced || (row.rotated && row.followed)) {
        // Committed before the caller is rejected.
        await this.revoke(db, row.family_id);
        await db.query(
          `INSERT INTO security_events (user_id, event_code) VALUES ($1, 'auth.refresh_reused')`,
          [row.id],
        );
        return null;
      }
      if (!row.rotated) {
        await db.query('UPDATE device_sessions SET rotated_at = now() WHERE id = $1', [
          row.session_id,
        ]);
        // The answers that were lost: their tokens are no longer good.
        await db.query(
          `UPDATE device_sessions SET revoked_at = now()
            WHERE family_id = $1 AND rotated_at IS NULL AND revoked_at IS NULL`,
          [row.family_id],
        );
      }
      await this.pins.cancelReset(row.id, db);
      return this.openSession(db, row, row.device_id, row.family_id);
    });
    if (!result) throw new UnauthorizedException();
    return { ...result, suggestedName: null };
  }

  async signOut(sessionId: string): Promise<void> {
    await this.revoke(this.pool, sessionId);
  }

  /** A new installation of an account that has a code must give it. */
  private async secondFactor(subject: string, body: GoogleSignInBody): Promise<void> {
    const { rows } = await this.pool.query<{ user_id: string; known: boolean }>(
      `SELECT a.user_id,
              EXISTS (SELECT 1 FROM user_devices d
                       WHERE d.user_id = a.user_id AND d.id = $2 AND d.secret_hash = $3
                         AND d.status <> 'revoked') AS known
         FROM auth_identities a
        WHERE a.provider = 'google' AND a.provider_subject = $1`,
      [
        subject,
        body.deviceId ?? null,
        body.deviceSecret ? this.tokens.hashRefresh(body.deviceSecret) : null,
      ],
    );
    const account = rows[0];
    if (account && !account.known) {
      await this.pins.admit(account.user_id, body.pin, body.forgotPin);
    }
  }

  private async revoke(db: pg.Pool | pg.PoolClient, familyId: string): Promise<void> {
    await db.query(
      'UPDATE device_sessions SET revoked_at = now() WHERE family_id = $1 AND revoked_at IS NULL',
      [familyId],
    );
  }

  private async findOrCreate(db: pg.PoolClient, subject: string): Promise<Account> {
    const existing = await db.query<Account>(
      `SELECT u.id, u.status, u.security_version
         FROM auth_identities a JOIN users u ON u.id = a.user_id
        WHERE a.provider = 'google' AND a.provider_subject = $1`,
      [subject],
    );
    if (existing.rows[0]) return existing.rows[0];
    if (!(await platformSettings(db)).registrationsOpen) {
      throw new ForbiddenException({ reason: 'registrations_closed' });
    }
    const { rows } = await db.query<Account>(
      'INSERT INTO users DEFAULT VALUES RETURNING id, status, security_version',
    );
    const account = rows[0]!;
    await db.query(
      `INSERT INTO auth_identities (user_id, provider, provider_subject)
       VALUES ($1, 'google', $2)`,
      [account.id, subject],
    );
    await db.query('INSERT INTO user_privacy_settings (user_id) VALUES ($1)', [account.id]);
    await db.query('INSERT INTO notification_preferences (user_id) VALUES ($1)', [account.id]);
    return account;
  }

  private async device(db: pg.PoolClient, userId: string, body: GoogleSignInBody): Promise<string> {
    if (body.deviceId) {
      const known = await db.query(
        `SELECT 1 FROM user_devices WHERE id = $1 AND user_id = $2 AND status <> 'revoked'`,
        [body.deviceId, userId],
      );
      if (known.rowCount) return body.deviceId;
    }
    const { rows } = await db.query<{ id: string }>(
      'INSERT INTO user_devices (user_id, platform) VALUES ($1, $2) RETURNING id',
      [userId, body.platform],
    );
    await db.query(
      `INSERT INTO security_events (user_id, event_code) VALUES ($1, 'device.added')`,
      [userId],
    );
    return rows[0]!.id;
  }

  private async openSession(
    db: pg.PoolClient,
    account: Account,
    deviceId: string,
    familyId: string,
  ): Promise<Omit<SessionResponse, 'suggestedName'>> {
    const refresh = this.tokens.newRefresh();
    await db.query('UPDATE user_devices SET last_active_on = current_date WHERE id = $1', [
      deviceId,
    ]);
    await db.query(
      `INSERT INTO device_sessions (user_id, device_id, family_id, refresh_token_hash, expires_at)
       VALUES ($1, $2, $3, $4, now() + make_interval(days => $5))`,
      [account.id, deviceId, familyId, refresh.hash, SESSION_DAYS],
    );
    // A phone that still renews its session is still to be notified.
    await db.query(
      `UPDATE push_tokens SET expires_at = now() + interval '90 days'
        WHERE device_id = $1 AND revoked_at IS NULL`,
      [deviceId],
    );
    return {
      accessToken: await this.tokens.signAccess({
        userId: account.id,
        sessionId: familyId,
        deviceId,
        securityVersion: account.security_version,
      }),
      expiresIn: ACCESS_TOKEN_SECONDS,
      refreshToken: refresh.token,
      deviceId,
      profile: await this.profiles.find(account.id, db),
      hasPin: await this.pins.has(account.id, db),
    };
  }

  private async transaction<T>(work: (db: pg.PoolClient) => Promise<T>): Promise<T> {
    const db = await this.pool.connect();
    try {
      await db.query('BEGIN');
      const result = await work(db);
      await db.query('COMMIT');
      return result;
    } catch (error) {
      await db.query('ROLLBACK');
      throw error;
    } finally {
      db.release();
    }
  }
}
