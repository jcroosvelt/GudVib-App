import { Global, Inject, Logger, Module, type OnApplicationShutdown } from '@nestjs/common';
import pg from 'pg';
import { ENV, type Env } from '../config/env.js';
import { PG_POOL } from './pg-pool.token.js';
import { PurgeService } from './purge.service.js';

function createPool(env: Env): pg.Pool {
  const pool = new pg.Pool({
    connectionString: env.DATABASE_URL,
    // Several servers share the database's connections, and let it sleep. A
    // crowd arriving at once waits for its turn rather than being turned away.
    max: env.SHARED_STATE ? 10 : 20,
    connectionTimeoutMillis: 10_000,
    idleTimeoutMillis: env.SHARED_STATE ? 5_000 : 30_000,
    statement_timeout: 10_000,
  });
  // Neon closes idle connections; without a listener this would crash the process.
  pool.on('error', (error) => new Logger('Database').warn(`Idle connection lost: ${error.name}`));
  return pool;
}

@Global()
@Module({
  providers: [{ provide: PG_POOL, useFactory: createPool, inject: [ENV] }, PurgeService],
  exports: [PG_POOL, PurgeService],
})
export class DatabaseModule implements OnApplicationShutdown {
  constructor(@Inject(PG_POOL) private readonly pool: pg.Pool) {}

  async onApplicationShutdown(): Promise<void> {
    await this.pool.end();
  }
}
