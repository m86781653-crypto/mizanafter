import { expect, test, type Page } from '@playwright/test';

const testUserId = '00000000-0000-4000-8000-000000000123';
const testAccessToken = 'test-access-token';

async function mockSupabase(page: Page, options: { profile?: Record<string, unknown> | null } = {}) {
  await page.route('https://test.supabase.co/**', async (route) => {
    const url = new URL(route.request().url());
    if (url.pathname === '/auth/v1/user') {
      await route.fulfill({
        status: 200,
        contentType: 'application/json',
        body: JSON.stringify({ id: testUserId, aud: 'authenticated', role: 'authenticated', email: 'existing@example.test', user_metadata: {} }),
      });
      return;
    }
    if (url.pathname === '/rest/v1/profiles') {
      const profile = options.profile;
      await route.fulfill({
        status: 200,
        contentType: 'application/json',
        body: JSON.stringify(profile ?? null),
      });
      return;
    }
    if (url.pathname === '/auth/v1/signup') {
      await route.fulfill({
        status: 200,
        contentType: 'application/json',
        body: JSON.stringify({ id: testUserId, email: 'existing@example.test', identities: [] }),
      });
      return;
    }
    await route.fulfill({ status: 200, contentType: 'application/json', body: '{}' });
  });
}

function sessionPayload() {
  return {
    access_token: testAccessToken,
    token_type: 'bearer',
    expires_in: 3600,
    expires_at: Math.floor(Date.now() / 1000) + 3600,
    refresh_token: 'test-refresh-token',
    user: { id: testUserId, aud: 'authenticated', role: 'authenticated', email: 'existing@example.test', user_metadata: {} },
  };
}

test('login page exposes the onboarding activation route', async ({ page }) => {
  await page.goto('/');
  await expect(page.getByRole('link', { name: 'لديك رمز تهيئة؟ تفعيل الحساب' })).toHaveAttribute('href', '/onboarding');
});

test('duplicate signup identities array is rejected without success notice', async ({ page }) => {
  await mockSupabase(page);
  await page.goto('/onboarding');
  const fields = page.locator('form input');
  await fields.nth(0).fill('existing@example.test');
  await fields.nth(1).fill('valid-test-token');
  await fields.nth(2).fill('StrongPass#123');
  await fields.nth(3).fill('StrongPass#123');
  await page.getByRole('button', { name: 'إنشاء الحساب' }).click();
  await expect(page.getByText('هذا البريد الإلكتروني مسجل مسبقاً. يرجى تسجيل الدخول أو التواصل مع المسؤول.')).toBeVisible();
  await expect(page.getByText('تم إنشاء الحساب.', { exact: false })).toHaveCount(0);
});

test('authenticated user with an existing profile is redirected away from onboarding', async ({ page }) => {
  await page.addInitScript((session) => {
    localStorage.setItem('sb-test-auth-token', JSON.stringify(session));
  }, sessionPayload());
  await mockSupabase(page, { profile: {
    id: testUserId,
    email: 'existing@example.test',
    full_name: 'Existing User',
    role: 'project_manager',
    project_id: '00000000-0000-4000-8000-000000000222',
    tenant_id: '00000000-0000-4000-8000-000000000333',
    must_change_password: false,
  } });
  await page.goto('/onboarding');
  await expect(page).toHaveURL('/');
});
