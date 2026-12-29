/** `+` and 8 to 15 digits, or null. Spaces, dots and dashes are ignored. */
export function normalizePhone(value: string): string | null {
  const phone = value.replace(/[\s().-]/g, '').replace(/^00/, '+');
  return /^\+[1-9][0-9]{7,14}$/.test(phone) ? phone : null;
}
