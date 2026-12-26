import 'reflect-metadata';
import { mkdir, writeFile } from 'node:fs/promises';
import { dirname, resolve } from 'node:path';
import { NestFactory } from '@nestjs/core';
import type { NestExpressApplication } from '@nestjs/platform-express';
import { AppModule } from './app.module.js';
import { buildOpenApi, configureApp } from './setup.js';

// Writes the contract without listening. No database connection is opened.
process.env.DATABASE_URL ??= 'postgres://unused:unused@127.0.0.1:1/unused';
const target = resolve(process.argv[2] ?? 'openapi.json');
const app = await NestFactory.create<NestExpressApplication>(AppModule, {
  bodyParser: false,
  logger: false,
});
configureApp(app);
await app.init();
await mkdir(dirname(target), { recursive: true });
await writeFile(target, `${JSON.stringify(buildOpenApi(app), null, 2)}\n`);
await app.close();
