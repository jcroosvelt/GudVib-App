// Hosts recognise a NestJS entry file by this import.
import type {} from '@nestjs/core';
import { serveSetupRequired } from './config/setup-required.js';

// Loaded here so that a failure while loading is reported too. No `await`
// outside a function: a host may load this file with require().
void import('./bootstrap.js')
  .then(({ bootstrap }) => bootstrap())
  .catch((error: unknown) => {
    const problem = describe(error);
    console.error(problem);
    serveSetupRequired(problem, Number(process.env.PORT) || 3000);
  });

/** The error in one line, without addresses or long strings that may be secret. */
function describe(error: unknown): string {
  const { name, code, message } = error as { name?: string; code?: string; message?: string };
  const text = String(message)
    .replace(/\b[a-z][a-z+]*:\/\/\S+/gi, '[address]')
    .replace(/[A-Za-z0-9+=_-]{24,}/g, '[hidden]');
  return [name, code, text].filter(Boolean).join(' · ').slice(0, 600);
}
