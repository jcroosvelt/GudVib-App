import type pg from 'pg';

/** What the administrator can switch off, each a row of `feature_flags` when on. */
export const SWITCHES = {
  signupsClosed: 'admin.signups_closed',
  channelCreationClosed: 'admin.channel_creation_closed',
  publishingPaused: 'admin.publishing_paused',
} as const;

export type Switch = keyof typeof SWITCHES;

export async function switchedOn(db: pg.Pool | pg.PoolClient, name: Switch): Promise<boolean> {
  const { rowCount } = await db.query('SELECT 1 FROM feature_flags WHERE key = $1 AND enabled', [
    SWITCHES[name],
  ]);
  return Boolean(rowCount);
}
