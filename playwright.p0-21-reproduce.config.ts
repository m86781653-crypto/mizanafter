import { defineConfig, type Page } from '@playwright/test';
import onboarding from './playwright.onboarding.config';

export default defineConfig({
  ...onboarding,
  testDir: './tests/e2e',
  testMatch: [
    'p0-21-f02-silent-zero-reproduce.spec.ts',
    'p0-21-f03-copilot-source-reproduce.spec.ts',
  ],
  workers: 1,
  maxFailures: 1,
  use: { ...onboarding.use, serviceWorkers: 'block' },
});

// Shared isolated session. Individual specs intercept only their target requests.
export const project = { id: '00000000-0000-4000-8000-000000008001',
  tenant_id: '00000000-0000-4000-8000-000000008002', status: 'active', name_ar: 'مشروع تجريبي' };

export async function mockProject(page: Page, role: 'tenant_manager' | 'project_manager') {
  const user = { id: '00000000-0000-4000-8000-000000008000', email: 'qa@example.test',
    aud: 'authenticated', role: 'authenticated', app_metadata: {}, user_metadata: {} };
  await page.addInitScript(user => localStorage.setItem('sb-test-auth-token', JSON.stringify({
    user, token_type: 'bearer', access_token: 'local-test', refresh_token: 'local-refresh',
    expires_in: 3600, expires_at: Math.floor(Date.now() / 1000) + 3600,
  })), user);
  const fixtures: Record<string, unknown> = {
    user, projects: [project], tenants: { id: project.tenant_id, tenant_type: 'sub_tenant' },
    profiles: { id: user.id, role, project_id: project.id, tenant_id: project.tenant_id },
    mizan_operational_report: { project_id: project.id, invoiced_amount: 0 },
    mizan_billed_consumption: 0,
  };
  await page.routeWebSocket('**/*', () => {});
  await page.route('**/*', route => {
    const url = new URL(route.request().url());
    if (url.origin === onboarding.use!.baseURL) return route.continue();
    if (url.origin !== 'https://test.supabase.co') return route.abort();
    if (route.request().method() === 'HEAD') return route.fulfill({ headers: { 'content-range': '*/0' } });
    return route.fulfill({ json: fixtures[url.pathname.split('/').pop()!] ?? [] });
  });
}
