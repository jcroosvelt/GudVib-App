import { loadEnv } from '../../src/config/env.js';
import { serveSetupRequired } from '../../src/config/setup-required.js';
import type { AddressInfo } from 'node:net';

const secret = 's'.repeat(40);

describe('Settings typed into a host’s form', () => {
  it('forgives spaces, quotes, the variable name and the psql command', () => {
    const env = loadEnv({
      NODE_ENV: 'production',
      DATABASE_URL: "psql 'postgresql://u:p@db.example/app?sslmode=require'\n",
      AUTH_TOKEN_SECRET: ` "${secret}" `,
      PIN_PEPPER: `PIN_PEPPER=${secret}`,
    });
    expect(env.DATABASE_URL).toBe('postgresql://u:p@db.example/app?sslmode=require');
    expect(env.AUTH_TOKEN_SECRET).toBe(secret);
    expect(env.PIN_PEPPER).toBe(secret);
  });

  it('names the faulty setting without showing its value', async () => {
    let problem = '';
    try {
      loadEnv({ DATABASE_URL: 'not-an-address-hunter2', PIN_PEPPER: 'short-hunter2' });
    } catch (error) {
      problem = (error as Error).message;
    }
    expect(problem).toContain('DATABASE_URL');
    expect(problem).toContain('PIN_PEPPER');
    expect(problem).not.toContain('hunter2');

    const server = serveSetupRequired(problem, 0);
    await new Promise((resolve) => server.once('listening', resolve));
    const { port } = server.address() as AddressInfo;
    const response = await fetch(`http://127.0.0.1:${port}/v1/health/ready`);
    expect(response.status).toBe(503);
    expect(await response.json()).toEqual({ status: 'setup_required', problem });
    server.close();
  });
});
