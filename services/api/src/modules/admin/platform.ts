// What the operator can switch off without a new release.

import { createHash } from 'node:crypto';
import type pg from 'pg';

export interface PlatformSettings {
  registrationsOpen: boolean;
  livesEnabled: boolean;
  meetingsEnabled: boolean;
  paymentsOpen: boolean;
  /** Gourdes for one US dollar; without it nothing can be bought. */
  htgPerUsd: number | null;
}

export async function platformSettings(db: pg.Pool | pg.PoolClient): Promise<PlatformSettings> {
  const { rows } = await db.query<PlatformSettings>(
    `SELECT registrations_open AS "registrationsOpen", lives_enabled AS "livesEnabled",
            meetings_enabled AS "meetingsEnabled", payments_open AS "paymentsOpen",
            htg_per_usd::float8 AS "htgPerUsd"
       FROM platform_settings`,
  );
  // Without its row, nothing is closed.
  return (
    rows[0] ?? {
      registrationsOpen: true,
      livesEnabled: true,
      meetingsEnabled: true,
      paymentsOpen: true,
      htgPerUsd: null,
    }
  );
}

/** How an administrator's address is named in the database. */
export function adminDigest(email: string): string {
  return createHash('sha256').update(email.trim().toLowerCase()).digest('hex');
}
