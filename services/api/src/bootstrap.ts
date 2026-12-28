import 'reflect-metadata';
import { ConsoleLogger } from '@nestjs/common';
import { NestFactory } from '@nestjs/core';
import type { NestExpressApplication } from '@nestjs/platform-express';
import { SwaggerModule } from '@nestjs/swagger';
import { AppModule } from './app.module.js';
import { ENV, type Env, loadEnv } from './config/env.js';
import { buildOpenApi, configureApp } from './setup.js';

export async function bootstrap() {
  loadEnv();
  const app = await NestFactory.create<NestExpressApplication>(AppModule, {
    bodyParser: false,
    logger: new ConsoleLogger({ json: true }),
    // Fail with the error instead of leaving the process: main.ts reports it.
    abortOnError: false,
  });
  configureApp(app);
  const env = app.get<Env>(ENV);
  if (env.ENABLE_API_DOCS) SwaggerModule.setup('docs', app, buildOpenApi(app));
  await app.listen(env.PORT);
}
