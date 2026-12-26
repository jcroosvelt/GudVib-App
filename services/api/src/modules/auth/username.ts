const PATTERN = /^[a-z][a-z0-9_.]{2,29}$/;

/** Names that could pass for the service or its staff. */
const RESERVED = new Set([
  'admin',
  'administrator',
  'gudvib',
  'gud.vib',
  'gud_vib',
  'help',
  'moderator',
  'official',
  'root',
  'security',
  'support',
  'system',
]);

export function normalizeUsername(value: string): string {
  return value.trim().replace(/^@/, '').toLowerCase();
}

export function usernameProblem(normalized: string): 'invalid' | 'reserved' | null {
  if (!PATTERN.test(normalized) || /[._]$|[._]{2}/.test(normalized)) return 'invalid';
  return RESERVED.has(normalized) ? 'reserved' : null;
}
