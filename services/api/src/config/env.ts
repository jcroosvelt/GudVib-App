import { z } from 'zod';

const flag = z
  .enum(['true', 'false'])
  .default('false')
  .transform((value) => value === 'true');

const settings = z.object({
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
  /**
   * Several servers, or one that sleeps between requests (Vercel): news, request
   * counts and clean-up then go through the database. On by itself on Vercel.
   */
  SHARED_STATE: z.enum(['true', 'false']).optional(),
  /** Lets the host's scheduler start the clean-up. */
  CRON_SECRET: z
    .string()
    .min(16)
    .optional()
    .or(z.literal('').transform(() => undefined)),
  VERCEL: z.string().optional(),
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
  /** Media server of the calls and meetings (LiveKit). A wrong value turns them off. */
  LIVEKIT_URL: z.string().optional(),
  LIVEKIT_API_KEY: z.string().optional(),
  LIVEKIT_API_SECRET: z.string().optional(),
  /** Where encrypted files go. `local` is a folder, for development and tests. */
  /** Absent: `r2` as soon as the R2 values are there and well formed. */
  MEDIA_STORE: z
    .enum(['off', 'local', 'r2'])
    .optional()
    .or(z.literal('').transform(() => undefined)),
  MEDIA_DIR: z.string().default('.media'),
  /** Largest file accepted, before encryption. 100 MB without Premium. */
  MEDIA_MAX_BYTES: z.coerce.number().int().positive().max(262_144_000).default(104_857_600),
  R2_ACCOUNT_ID: z.string().optional(),
  R2_ACCESS_KEY_ID: z.string().optional(),
  R2_SECRET_ACCESS_KEY: z.string().optional(),
  R2_BUCKET: z
    .string()
    .optional()
    .transform((value) => value || 'gudvib-media'),
  /** Merchant number of PlopPlop: Premium can be paid, or cannot. */
  PLOPPLOP_CLIENT_ID: z.string().optional(),
  /** The service account key file of Firebase, whole: notifications, or none. */
  FIREBASE_SERVICE_ACCOUNT: z.string().optional(),
  /**
   * Communication modules switched on, comma separated. Absent: all of them as
   * soon as the LiveKit values are there and well formed.
   */
  COMMUNICATION_MODULES: z
    .string()
    .optional()
    .transform((value) =>
      value
        ?.split(',')
        .map((name) => name.trim())
        .filter(Boolean),
    )
    .pipe(z.array(z.enum(['meetings', 'calls', 'lives'])).optional()),
});

const KNOWN = settings.shape;

/** Public by design: the app carries it too. Used on Vercel when none is given. */
const GOOGLE_WEB_CLIENT_ID =
  '342262148791-a4qhfssj1bujs5i7s689m2rs84o2se52.apps.googleusercontent.com';

/** The shape Cloudflare gives each R2 value. Only the name is ever reported. */
const R2_SHAPES = {
  R2_ACCOUNT_ID: /^[0-9a-f]{32}$/,
  R2_ACCESS_KEY_ID: /^[0-9a-f]{32}$/,
  R2_SECRET_ACCESS_KEY: /^[0-9a-f]{64}$/,
} as const;

/** Which R2 value is absent or cannot be right; null when all three can be. */
function r2Problem(env: Partial<Record<keyof typeof R2_SHAPES, string>>): string | null {
  const wrong = Object.entries(R2_SHAPES).flatMap(([name, shape]) => {
    const value = env[name as keyof typeof R2_SHAPES];
    if (!value) return [`${name} missing`];
    return shape.test(value) ? [] : [`${name} malformed`];
  });
  return wrong.length ? wrong.join(', ') : null;
}

/** Which LiveKit value is absent or cannot be right; null when all three can be. */
function liveKitProblem(url?: string, key?: string, secret?: string): string | null {
  const wrong = (
    [
      ['LIVEKIT_URL', url, /^wss?:\/\/[a-z0-9.-]+(:\d+)?$/i],
      ['LIVEKIT_API_KEY', key, /^API\w+$/],
      ['LIVEKIT_API_SECRET', secret, /^\S{32,}$/],
    ] as const
  ).flatMap(([name, value, shape]) => {
    if (!value) return [`${name} missing`];
    return shape.test(value) ? [] : [`${name} malformed`];
  });
  return wrong.length ? wrong.join(', ') : null;
}

/**
 * Reads the service account key, pasted as it is or in base64. The problem names
 * what to do, never a value.
 */
function firebaseAccount(raw: string | undefined) {
  if (!raw) return { account: undefined, problem: null };
  const wrong = (problem: string) => ({
    account: undefined,
    problem: `FIREBASE_SERVICE_ACCOUNT ${problem}`,
  });
  const text = raw.startsWith('{') ? raw : Buffer.from(raw, 'base64').toString('utf8');
  let file: Record<string, unknown>;
  try {
    file = JSON.parse(text) as Record<string, unknown>;
  } catch {
    return wrong('is not the whole JSON file');
  }
  if (file.project_info) {
    return wrong('is google-services.json, the file of the app, not the service account key');
  }
  const { project_id: projectId, client_email: clientEmail, private_key: privateKey } = file;
  if (
    typeof projectId !== 'string' ||
    typeof clientEmail !== 'string' ||
    typeof privateKey !== 'string' ||
    !privateKey.includes('PRIVATE KEY')
  ) {
    return wrong('has no project_id, client_email or private_key');
  }
  return { account: { projectId, clientEmail, privateKey }, problem: null };
}

const schema = settings
  .transform(({ VERCEL, SHARED_STATE, FIREBASE_SERVICE_ACCOUNT, ...env }) => {
    const firebase = firebaseAccount(FIREBASE_SERVICE_ACCOUNT);
    const shared = SHARED_STATE ? SHARED_STATE === 'true' : VERCEL === '1';
    // The address of the storage may be pasted instead of the account number.
    const account = env.R2_ACCOUNT_ID?.replace(
      /^https:\/\/([0-9a-f]{32})\.(?:eu\.)?r2\.cloudflarestorage\.com.*$/,
      '$1',
    );
    const problem = r2Problem({ ...env, R2_ACCOUNT_ID: account });
    const started = Boolean(account || env.R2_ACCESS_KEY_ID || env.R2_SECRET_ACCESS_KEY);
    const store = env.MEDIA_STORE ?? (problem ? 'off' : 'r2');
    // The page of the project may be pasted with `https`, or with a final slash.
    const url = env.LIVEKIT_URL?.replace(/^http/, 'ws').replace(/\/+$/, '') || undefined;
    const talk =
      liveKitProblem(url, env.LIVEKIT_API_KEY, env.LIVEKIT_API_SECRET) ??
      (env.NODE_ENV === 'production' && url!.startsWith('ws:')
        ? 'LIVEKIT_URL must start with wss'
        : null);
    const talking = Boolean(url || env.LIVEKIT_API_KEY || env.LIVEKIT_API_SECRET);
    // A label pasted with the value is not part of it.
    const merchant = env.PLOPPLOP_CLIENT_ID?.replace(/^client_id\s*[:=]\s*/i, '') || undefined;
    const merchantOk = merchant !== undefined && /^[\w-]{4,128}$/.test(merchant);
    return {
      ...env,
      PLOPPLOP_CLIENT_ID: merchantOk ? merchant : undefined,
      /** Why payments stay off although a merchant number was entered. */
      PAYMENT_PROBLEM: merchant && !merchantOk ? 'PLOPPLOP_CLIENT_ID malformed' : null,
      LIVEKIT_URL: talk ? undefined : url,
      COMMUNICATION_MODULES:
        env.COMMUNICATION_MODULES ??
        (talk ? [] : (['meetings', 'calls', 'lives'] as const).slice()),
      FIREBASE: firebase.account,
      /** Why notifications stay off although a key was entered. */
      PUSH_PROBLEM: firebase.problem,
      /** Why calls stay off although LiveKit values were entered. */
      LIVEKIT_PROBLEM: talking ? talk : null,
      R2_ACCOUNT_ID: account,
      MEDIA_STORE: store,
      /** Why the files stay off although R2 values were entered. */
      MEDIA_PROBLEM: env.MEDIA_STORE === undefined && started ? problem : null,
      SHARED_STATE: shared,
      GOOGLE_CLIENT_IDS:
        VERCEL === '1' && !env.GOOGLE_CLIENT_IDS.length
          ? [GOOGLE_WEB_CLIENT_ID]
          : env.GOOGLE_CLIENT_IDS,
      // Vercel's proxy stands in front: without this, everyone counts as one address.
      TRUST_PROXY_HOPS: VERCEL === '1' ? Math.max(env.TRUST_PROXY_HOPS, 1) : env.TRUST_PROXY_HOPS,
      // Neon: the direct address, the pooled one refuses the time limit and LISTEN.
      DATABASE_URL: shared ? env.DATABASE_URL.replace('-pooler.', '.') : env.DATABASE_URL,
      // No timer on a server that sleeps: see MaintenanceService.
      PURGE_INTERVAL_SECONDS: shared ? 0 : env.PURGE_INTERVAL_SECONDS,
    };
  })
  .refine(
    (env) =>
      env.MEDIA_STORE !== 'r2' ||
      Boolean(
        env.R2_ACCOUNT_ID && env.R2_ACCESS_KEY_ID && env.R2_SECRET_ACCESS_KEY && env.R2_BUCKET,
      ),
    { message: 'r2 needs the three R2_ values', path: ['MEDIA_STORE'] },
  )
  .refine((env) => env.MEDIA_STORE !== 'local' || env.NODE_ENV !== 'production', {
    message: 'the local storage is not for production',
    path: ['MEDIA_STORE'],
  })
  .refine((env) => env.MEDIA_STORE !== 'local' || Boolean(env.AUTH_TOKEN_SECRET), {
    message: 'the local storage needs AUTH_TOKEN_SECRET',
    path: ['MEDIA_STORE'],
  })
  .refine(
    (env) =>
      env.NODE_ENV !== 'production' ||
      /[?&]sslmode=(require|verify-ca|verify-full)/.test(env.DATABASE_URL),
    { message: 'DATABASE_URL must require TLS in production', path: ['DATABASE_URL'] },
  );

export type Env = z.infer<typeof schema>;

export const ENV = Symbol('ENV');

/**
 * Forgives what is often pasted along with a value in a host's form: spaces,
 * line ends, quotes, `NAME=`, and the `psql` command around a database address.
 */
function tidy(source: Record<string, string | undefined>) {
  return Object.fromEntries(
    Object.entries(source).map(([name, raw]) => {
      if (raw === undefined || !(name in KNOWN)) return [name, raw];
      let value = raw.trim();
      if (value.startsWith(`${name}=`)) value = value.slice(name.length + 1);
      if (name === 'DATABASE_URL') value = value.replace(/^psql\s+/, '');
      return [name, value.replace(/^(['"])(.*)\1$/s, '$2').trim()];
    }),
  );
}

/** Fails fast on bad configuration. Never echoes the offending values. */
export function loadEnv(source: Record<string, string | undefined> = process.env): Env {
  const result = schema.safeParse(tidy(source));
  if (result.success) return result.data;
  const problems = result.error.issues
    .map((issue) => `${issue.path.join('.')}: ${issue.message}`)
    .join('; ');
  throw new Error(`Invalid configuration — ${problems}`);
}
