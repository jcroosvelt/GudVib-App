import { defineConfig } from 'vitest/config';

export default defineConfig({
  test: {
    globals: true,
    include: ['test/**/*.e2e-spec.ts'],
    // The suites share one PostgreSQL database.
    fileParallelism: false,
    hookTimeout: 60_000,
  },
});
