import { defineConfig } from '@playwright/test';

export default defineConfig({
  testDir: './tests/mrx-browser',
  testMatch: 'mrx-browser-runtime.spec.ts',
  fullyParallel: false,
  retries: 0,
  timeout: 75_000,
  expect: { timeout: 5_000 },
  reporter: 'list',
  use: {
    baseURL: 'http://127.0.0.1:4173',
    browserName: 'chromium',
    headless: true,
    // These tests inject OCR results and exercise the real IndexedDB queue.
    serviceWorkers: 'block',
  },
  webServer: {
    command: 'npm run dev -- --host 127.0.0.1 --port 4173 --strictPort',
    url: 'http://127.0.0.1:4173/tests/mrx-browser/harness.html',
    reuseExistingServer: !process.env.CI,
    timeout: 120_000,
    env: {
      VITE_SUPABASE_URL: 'https://test.supabase.co',
      VITE_SUPABASE_ANON_KEY: 'mrx-browser-runtime-test-key',
    },
  },
});
