import { Inject, Injectable, Logger, type OnModuleDestroy } from '@nestjs/common';
import { randomUUID } from 'node:crypto';
import pg from 'pg';
import { ENV, type Env } from '../../config/env.js';
import { PG_POOL } from '../../database/pg-pool.token.js';

/** Waits held at once for one device: a browser may have several tabs. */
const MAX_WAITS = 5;

/** PostgreSQL channel by which several servers tell each other. */
const CHANNEL = 'gudvib_news';
/** A notification holds 8000 bytes at most: this many device ids fit well. */
const PER_NOTICE = 100;
/** The listening connection is closed this long after the last wait. */
const IDLE_MS = 30_000;

/** A passing signal about a chat: someone writes in it, or it changed. */
export interface Signal {
  typing?: string;
  changed?: string;
}

interface Notice {
  from: string;
  ids: string[];
  signal?: Signal;
}

/** Ends a wait. */
type Wake = (signal?: Signal) => void;

/**
 * Wakes the devices that wait for news. The waits are held in memory. With
 * several servers (`SHARED_STATE`), PostgreSQL carries the news between them.
 */
@Injectable()
export class Arrivals implements OnModuleDestroy {
  private readonly logger = new Logger(Arrivals.name);
  private readonly waiting = new Map<string, Set<Wake>>();
  private readonly origin = randomUUID();
  private listener?: Promise<pg.Client | undefined>;
  private idle?: NodeJS.Timeout;

  constructor(
    @Inject(ENV) private readonly env: Env,
    @Inject(PG_POOL) private readonly pool: pg.Pool,
  ) {}

  /** Resolves once this server hears what the others publish. */
  async ready(): Promise<void> {
    if (!this.env.SHARED_STATE) return;
    clearTimeout(this.idle);
    this.listener ??= this.connect();
    await this.listener;
  }

  listen(deviceId: string, milliseconds: number) {
    const waits = this.waiting.get(deviceId) ?? new Set<Wake>();
    this.waiting.set(deviceId, waits);
    if (waits.size >= MAX_WAITS) waits.values().next().value?.();
    let done!: Wake;
    const woken = new Promise<Signal | undefined>((resolve) => {
      const timer = setTimeout(() => done(), milliseconds);
      done = (signal) => {
        clearTimeout(timer);
        waits.delete(done);
        if (!waits.size && this.waiting.get(deviceId) === waits) this.waiting.delete(deviceId);
        if (!this.waiting.size) this.closeLater();
        resolve(signal);
      };
    });
    waits.add(done);
    return { woken, cancel: () => done() };
  }

  /** A signal is not kept: a device that is not waiting misses it. */
  async wake(deviceIds: string[], signal?: Signal): Promise<void> {
    this.wakeHere(deviceIds, signal);
    if (!this.env.SHARED_STATE) return;
    try {
      const notices: string[] = [];
      for (let i = 0; i < deviceIds.length; i += PER_NOTICE) {
        const notice: Notice = {
          from: this.origin,
          ids: deviceIds.slice(i, i + PER_NOTICE),
          signal,
        };
        notices.push(JSON.stringify(notice));
      }
      // One round trip, even for a group of thousands.
      if (notices.length) {
        await this.pool.query('SELECT pg_notify($1, n) FROM unnest($2::text[]) AS n', [
          CHANNEL,
          notices,
        ]);
      }
    } catch (error) {
      // What was sent is stored: the others find it at the end of their wait.
      this.logger.warn(`Notice not sent: ${(error as Error).name}`);
    }
  }

  async onModuleDestroy() {
    this.wakeHere([...this.waiting.keys()]);
    await this.close();
  }

  private wakeHere(deviceIds: string[], signal?: Signal) {
    for (const deviceId of deviceIds) {
      for (const done of this.waiting.get(deviceId) ?? []) done(signal);
    }
  }

  private async connect(): Promise<pg.Client | undefined> {
    const client = new pg.Client({
      connectionString: this.env.DATABASE_URL,
      connectionTimeoutMillis: 5_000,
    });
    const lost = () => {
      this.listener = undefined;
    };
    client.on('error', lost);
    client.on('end', lost);
    client.on('notification', ({ payload }) => {
      const notice = JSON.parse(payload ?? '{}') as Notice;
      if (notice.from !== this.origin) this.wakeHere(notice.ids, notice.signal);
    });
    try {
      await client.connect();
      await client.query(`LISTEN ${CHANNEL}`);
      return client;
    } catch (error) {
      this.logger.warn(`Cannot listen: ${(error as Error).name}`);
      this.listener = undefined;
      await client.end().catch(() => undefined);
      return undefined;
    }
  }

  private closeLater() {
    if (!this.listener) return;
    clearTimeout(this.idle);
    this.idle = setTimeout(() => void this.close(), IDLE_MS);
    this.idle.unref();
  }

  private async close() {
    clearTimeout(this.idle);
    const listener = this.listener;
    this.listener = undefined;
    await (await listener)?.end().catch(() => undefined);
  }
}
