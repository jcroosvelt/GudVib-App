import { createHash } from 'node:crypto';

/**
 * Who runs the service. The repository is public, so the owner's address is kept
 * as its SHA-256 only; `ADMIN_EMAILS` replaces it.
 */
const OWNER = '2ff32bb00008ea7dfcf30b837d33c889e8eed778f11237c5a0e14c0a82d43413';

export const addressHash = (email: string): string =>
  createHash('sha256').update(email.trim().toLowerCase()).digest('hex');

/** [email] must be one Google has verified. */
export function isAdminAddress(email: string | null, configured: string[]): boolean {
  if (!email) return false;
  const allowed = configured.length ? configured.map(addressHash) : [OWNER];
  return allowed.includes(addressHash(email));
}
