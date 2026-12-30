import { ValidationPipe, VersioningType } from '@nestjs/common';
import type { NestExpressApplication } from '@nestjs/platform-express';
import { DocumentBuilder, SwaggerModule, type OpenAPIObject } from '@nestjs/swagger';
import { json } from 'express';
import type { RequestHandler } from 'express';
import helmet from 'helmet';
import { ApiExceptionFilter } from './common/api-exception.filter.js';
import { requestLog } from './common/request-log.middleware.js';
import { ENV, type Env } from './config/env.js';
import { MaintenanceService } from './modules/maintenance/maintenance.service.js';

/** HTTP hardening shared by the server and the end-to-end tests. */
export function configureApp(app: NestExpressApplication): void {
  const env = app.get<Env>(ENV);
  app.set('trust proxy', env.TRUST_PROXY_HOPS);
  app.disable('x-powered-by');
  app.use(requestLog);
  // Cast: some builders read helmet's CommonJS declarations and refuse the call.
  app.use((helmet as unknown as () => RequestHandler)());
  if (env.SHARED_STATE) {
    const maintenance = app.get(MaintenanceService);
    app.use((_request: unknown, _response: unknown, next: () => void) => {
      void maintenance.runIfDue().then(next);
    });
  }
  // Only messages (voice notes), the sealed backup and the photo may be large. Parsed
  // first, so the general limit below does not apply to them.
  app.use(/^\/v1\/me\/backup$/, json({ limit: '4200kb' }));
  app.use(/^\/v1\/chats\/[^/]+\/messages$/, json({ limit: '720kb' }));
  // A change to a large group; the platform accepts 4.5 MB at most.
  app.use(/^\/v1\/chats\/[^/]+\/commits$/, json({ limit: '4mb' }));
  app.use(/^\/v1\/me\/avatar$/, json({ limit: '140kb' }));
  app.useBodyParser('json', { limit: '100kb' });
  app.enableCors({
    origin: env.CORS_ORIGINS.length > 0 ? env.CORS_ORIGINS : false,
    methods: ['GET', 'POST', 'PUT', 'PATCH', 'DELETE'],
    maxAge: 600,
  });
  app.enableVersioning({ type: VersioningType.URI, defaultVersion: '1' });
  app.useGlobalPipes(
    new ValidationPipe({ whitelist: true, forbidNonWhitelisted: true, transform: true }),
  );
  app.useGlobalFilters(new ApiExceptionFilter());
  app.enableShutdownHooks();
}

export function buildOpenApi(app: NestExpressApplication): OpenAPIObject {
  const config = new DocumentBuilder().setTitle('GudVib API').setVersion('0.1.0').build();
  return SwaggerModule.createDocument(app, config);
}
