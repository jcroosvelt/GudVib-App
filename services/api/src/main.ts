import 'reflect-metadata';
import { ConsoleLogger } from '@nestjs/common';
import { NestFactory } from '@nestjs/core';
import type { NestExpressApplication } from '@nestjs/platform-express';
import { SwaggerModule } from '@nestjs/swagger';
import { AppModule } from './app.module.js';
import { ENV, type Env, loadEnv } from './config/env.js';
import { serveSetupRequired } from './config/setup-required.js';
import { buildOpenApi, configureApp } from './setup.js';

let problem: string | undefined;
try {
  loadEnv();
} catch (error) {
  problem = (error as Error).message;
}

// No `await` outside a function: a host may load this file with require().
async function bootstrap() {
  if (problem) {
    console.error(problem);
    serveSetupRequired(problem, Number(process.env.PORT) || 3000);
    return;
  }
  const app = await NestFactory.create<NestExpressApplication>(AppModule, {
    bodyParser: false,
    logger: new ConsoleLogger({ json: true }),
  });
  configureApp(app);
  const env = app.get<Env>(ENV);
  if (env.ENABLE_API_DOCS) SwaggerModule.setup('docs', app, buildOpenApi(app));
  await app.listen(env.PORT);
}

void bootstrap();
