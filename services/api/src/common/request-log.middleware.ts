import { Logger } from '@nestjs/common';
import { randomUUID } from 'node:crypto';
import type { NextFunction, Request, Response } from 'express';

const logger = new Logger('HTTP');

/**
 * One structured line per request. Deliberately excludes IP address, headers,
 * query string, body and raw URL: only the route pattern is recorded.
 */
export function requestLog(request: Request, response: Response, next: NextFunction): void {
  const requestId = randomUUID();
  const startedAt = process.hrtime.bigint();
  response.setHeader('x-request-id', requestId);
  response.on('finish', () => {
    const route = (request.route as { path?: string } | undefined)?.path ?? 'unmatched';
    logger.log({
      requestId,
      method: request.method,
      route,
      status: response.statusCode,
      durationMs: Number((process.hrtime.bigint() - startedAt) / 1_000_000n),
    });
  });
  next();
}
