import {
  type CanActivate,
  type ExecutionContext,
  HttpException,
  HttpStatus,
  Injectable,
  SetMetadata,
} from '@nestjs/common';
import { Reflector } from '@nestjs/core';
import type { Request, Response } from 'express';
import { createHmac } from 'node:crypto';
import { isIPv6 } from 'node:net';
import type pg from 'pg';

/*
 * Request limits, per route and per account: the customers of one mobile
 * operator, or the phones on one Wi-Fi, often show the same address. Before
 * sign-in only the address is known. Written here rather than taken from
 * a library: the one we had could not be loaded by the host (CommonJS).
 */

export interface Limit {
  limit: number;
  /** Length of the window, in milliseconds. */
  ttl: number;
}

const LIMIT = 'rate-limit';
const SKIP = 'rate-limit-skip';

/** Replaces the general limit on a route or a controller. */
export const Throttle = ({ default: limit }: { default: Limit }) => SetMetadata(LIMIT, limit);
export const SkipThrottle = () => SetMetadata(SKIP, true);

export interface Count {
  hits: number;
  /** Seconds until the window closes. */
  seconds: number;
}

/** Counts in fixed windows. */
export abstract class RateLimitStore {
  abstract increment(key: string, ttl: number): Promise<Count>;
}

/** For one server: counts are lost when it stops. */
export class MemoryRateLimitStore extends RateLimitStore {
  private readonly windows = new Map<string, { hits: number; end: number }>();
  private prunedAt = 0;

  async increment(key: string, ttl: number): Promise<Count> {
    const now = Date.now();
    if (now - this.prunedAt > 60_000) {
      this.prunedAt = now;
      for (const [k, w] of this.windows) if (w.end <= now) this.windows.delete(k);
    }
    let window = this.windows.get(key);
    if (!window || window.end <= now) {
      window = { hits: 0, end: now + ttl };
      this.windows.set(key, window);
    }
    window.hits++;
    return { hits: window.hits, seconds: Math.ceil((window.end - now) / 1000) };
  }
}

/**
 * Shared by several servers. Only a keyed hash of who is counted is stored; the
 * purge removes the old windows.
 */
export class PgRateLimitStore extends RateLimitStore {
  constructor(
    private readonly pool: pg.Pool,
    private readonly secret: string,
  ) {
    super();
  }

  async increment(key: string, ttl: number): Promise<Count> {
    const hash = createHmac('sha256', this.secret).update(key).digest();
    const { rows } = await this.pool.query<Count>(
      `WITH w AS (
         SELECT to_timestamp(floor(extract(epoch FROM now()) / $2) * $2) AS start
       )
       INSERT INTO rate_limit_counters (key_hash, window_start, expires_at)
       SELECT $1, w.start, w.start + make_interval(secs => $2) FROM w
       ON CONFLICT (key_hash, window_start)
         DO UPDATE SET hits = rate_limit_counters.hits + 1
       RETURNING hits, ceil(extract(epoch FROM expires_at - now()))::int AS seconds`,
      [hash, ttl / 1000],
    );
    return rows[0]!;
  }
}

/** One IPv6 subscriber holds a whole /64: it counts as one address. */
export function tracker(address: string): string {
  if (!isIPv6(address) || address.includes('.')) return address;
  const [head, tail] = address.split('::') as [string, string?];
  const start = head ? head.split(':') : [];
  const end = tail ? tail.split(':') : [];
  const zeros = tail === undefined ? 0 : 8 - start.length - end.length;
  return [...start, ...Array<string>(zeros).fill('0'), ...end].slice(0, 4).join(':');
}

@Injectable()
export class RateLimitGuard implements CanActivate {
  constructor(
    private readonly reflector: Reflector,
    private readonly store: RateLimitStore,
    private readonly general: Limit,
    /** Whose request this is, when it carries a genuine access token. */
    private readonly account: (authorization: string) => Promise<string | undefined>,
  ) {}

  async canActivate(context: ExecutionContext): Promise<boolean> {
    const targets = [context.getHandler(), context.getClass()];
    if (this.reflector.getAllAndOverride<boolean>(SKIP, targets)) return true;
    const { limit, ttl } = this.reflector.getAllAndOverride<Limit>(LIMIT, targets) ?? this.general;
    const http = context.switchToHttp();
    const request = http.getRequest<Request>();
    const account = await this.account(request.headers.authorization ?? '');
    const who = account ? `account ${account}` : tracker(request.ip ?? '');
    const key = `${context.getClass().name}.${context.getHandler().name} ${who}`;
    const { hits, seconds } = await this.store.increment(key, ttl);
    if (hits <= limit) return true;
    http.getResponse<Response>().setHeader('Retry-After', seconds);
    throw new HttpException('Too Many Requests', HttpStatus.TOO_MANY_REQUESTS);
  }
}
