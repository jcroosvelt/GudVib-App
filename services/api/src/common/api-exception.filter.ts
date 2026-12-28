import { ArgumentsHost, Catch, ExceptionFilter, HttpException, Logger } from '@nestjs/common';
import type { Response } from 'express';

export interface ApiError {
  error: { status: number; code: string; details?: string[] };
}

const CODES: Record<number, string> = {
  400: 'bad_request',
  401: 'unauthorized',
  403: 'forbidden',
  404: 'not_found',
  409: 'conflict',
  413: 'payload_too_large',
  429: 'rate_limited',
  503: 'service_unavailable',
};

/** Gives every error the same shape and never leaks internals to the client. */
@Catch()
export class ApiExceptionFilter implements ExceptionFilter {
  private readonly logger = new Logger(ApiExceptionFilter.name);

  catch(exception: unknown, host: ArgumentsHost): void {
    const response = host.switchToHttp().getResponse<Response>();
    const status = statusOf(exception);
    if (status >= 500) {
      // Name only: driver messages can embed values from the query.
      const name = exception instanceof Error ? exception.name : typeof exception;
      this.logger.error(`Unhandled ${name} (${status})`);
    }
    const code = reasonOf(exception) ?? CODES[status] ?? 'internal_error';
    const body: ApiError = { error: { status, code } };
    const details = validationDetails(exception);
    if (details) body.error.details = details;
    response.status(status).json(body);
  }
}

/** A finer code that our own exceptions may carry. */
function reasonOf(exception: unknown): string | undefined {
  if (!(exception instanceof HttpException)) return undefined;
  const reason = (exception.getResponse() as { reason?: unknown }).reason;
  return typeof reason === 'string' ? reason : undefined;
}

function statusOf(exception: unknown): number {
  if (exception instanceof HttpException) return exception.getStatus();
  // PostgreSQL class 22, "data exception": the caller sent a value no column
  // can hold, such as a NUL character in a name.
  const code = (exception as { code?: unknown } | null)?.code;
  if (typeof code === 'string' && /^22[0-9A-Z]{3}$/.test(code)) return 400;
  // Errors raised by the body parser carry their own 4xx status.
  const status = (exception as { status?: unknown } | null)?.status;
  return typeof status === 'number' && status >= 400 && status < 500 ? status : 500;
}

function validationDetails(exception: unknown): string[] | undefined {
  if (!(exception instanceof HttpException) || exception.getStatus() !== 400) return undefined;
  const payload = exception.getResponse();
  const message = typeof payload === 'object' ? (payload as { message?: unknown }).message : null;
  return Array.isArray(message) ? message.map(String) : undefined;
}
