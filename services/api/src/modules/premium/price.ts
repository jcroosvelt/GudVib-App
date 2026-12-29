/** What the provider is asked for a price in US cents, at the set rate. */
export const inGourdes = (usdCents: number, htgPerUsd: number): number =>
  Math.round((usdCents * htgPerUsd) / 100);

/** The provider takes no payment below this. */
export const LEAST_GOURDES = 20;
