import { z } from 'zod';

const flag = z
  .enum(['true', 'false'])
  .default('false')
  .transform((value) => value === 'true');

const schema = z
  .object({
    NODE_ENV: z.enum(['development', 'test', 'staging', 'production']).default('development'),
    PORT: z.coerce.number().int().min(1).max(65535).default(3000),
    DATABASE_URL: z.url({ protocol: /^postgres(ql)?$/ }),
    /** Comma-separated list of exact browser origins. Empty: no cross-origin access. */
    CORS_ORIGINS: z
      .string()
      .default('')
      .transform((value) =>
        value
          .split(',')
          .map((origin) => origin.trim())
          .filter(Boolean),
      )
      .refine((origins) => !origins.includes('*'), 'wildcard origins are not allowed'),
    /** Number of reverse proxies in front of the API (used for rate limiting). */
    TRUST_PROXY_HOPS: z.coerce.number().int().min(0).max(5).default(0),
    RATE_LIMIT_PER_MINUTE: z.coerce.number().int().positive().default(120),
    PURGE_INTERVAL_SECONDS: z.coerce.number().int().min(0).default(60),
    ENABLE_API_DOCS: flag,
    /** OAuth client IDs accepted as audience of Google ID tokens. Empty: sign-in is off. */
    GOOGLE_CLIENT_IDS: z
      .string()
      .default('')
      .transform((value) =>
        value
          .split(',')
          .map((id) => id.trim())
          .filter(Boolean),
      ),
    /** Signs access tokens. Absent: sign-in is off. */
    AUTH_TOKEN_SECRET: z
      .string()
      .min(32)
      .optional()
      .or(z.literal('').transform(() => undefined)),
    /** Secret part of the two-factor code hashes. Absent: codes are off. */
    PIN_PEPPER: z
      .string()
      .min(32)
      .optional()
      .or(z.literal('').transform(() => undefined)),
    /** Media server of the meetings (LiveKit). Any of the three absent: meetings are off. */
    LIVEKIT_URL: z
      .url({ protocol: /^wss?$/ })
      .optional()
      .or(z.literal('').transform(() => undefined)),
    LIVEKIT_API_KEY: z.string().optional(),
    LIVEKIT_API_SECRET: z.string().optional(),
    /** Communication modules switched on, comma separated. None by default. */
    COMMUNICATION_MODULES: z
      .string()
      .default('')
      .transform((value) =>
        value
          .split(',')
          .map((name) => name.trim())
          .filter(Boolean),
      )
      .pipe(z.array(z.enum(['meetings']))),
  })
  .refine((env) => env.NODE_ENV !== 'production' || !env.LIVEKIT_URL?.startsWith('ws:'), {
    message: 'LIVEKIT_URL must use TLS in production',
    path: ['LIVEKIT_URL'],
  })
  .refine(
    (env) =>
      env.NODE_ENV !== 'production' ||
      /[?&]sslmode=(require|verify-ca|verify-full)/.test(env.DATABASE_URL),
    { message: 'DATABASE_URL must require TLS in production', path: ['DATABASE_URL'] },
  );

export type Env = z.infer<typeof schema>;

export const ENV = Symbol('ENV');

/** Fails fast on bad configuration. Never echoes the offending values. */
export function loadEnv(source: Record<string, string | undefined> = process.env): Env {
  const result = schema.safeParse(source);
  if (result.success) return result.data;
  const problems = result.error.issues
    .map((issue) => `${issue.path.join('.')}: ${issue.message}`)
    .join('; ');
  throw new Error(`Invalid configuration — ${problems}`);
}
