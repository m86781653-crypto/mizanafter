import { defineConfig } from '@playwright/test';
import onboarding from '../../playwright.onboarding.config';

export default defineConfig({
  ...onboarding,
  webServer: { ...onboarding.webServer, cwd: process.cwd(), reuseExistingServer: false },
  testDir: '.',
  testMatch: ['p1-06-p1-02.spec.ts', 'group-a.spec.ts'],
});
