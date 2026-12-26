import { defineConfig } from '@playwright/test';

export default defineConfig({
  // Each suite creates a loopback server and intercepts all Supabase requests.
  testDir: './tests/e2e',
  testMatch: [
    'cm-b01-production-capture-binding.spec.ts',
    'cm-b02-subscriber-capture-isolation.spec.ts',
    'cm-b04-field-cache-isolation.spec.ts',
    'cm-b07-sync-finalization-durability.spec.ts',
    'cm-prod-unified.spec.ts',
  ],
  workers: 1,
  timeout: 75_000,
  reporter: 'list',
  use: { browserName: 'chromium' },
});
