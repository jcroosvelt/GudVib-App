import 'reflect-metadata';
import { ConsoleLogger } from '@nestjs/common';
import { NestFactory } from '@nestjs/core';
import type { NestExpressApplication } from '@nestjs/platform-express';
import { SwaggerModule } from '@nestjs/swagger';
import { AppModule } from './app.module.js';
import { ENV, type Env } from './config/env.js';
import { buildOpenApi, configureApp } from './setup.js';

const app = await NestFactory.create<NestExpressApplication>(AppModule, {
  bodyParser: false,
  logger: new ConsoleLogger({ json: true }),
});
configureApp(app);
const env = app.get<Env>(ENV);
if (env.ENABLE_API_DOCS) SwaggerModule.setup('docs', app, buildOpenApi(app));
await app.listen(env.PORT);
