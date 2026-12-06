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

test('LOGIN-F08 displays the generic error when password sign-in times out', async ({ page }) => {
  await page.clock.install();
  let finishRequest!: () => void;
  const pending = new Promise<void>(resolve => { finishRequest = resolve; });
  await page.route('https://test.supabase.co/auth/v1/token?**', async route => {
    await pending;
    await route.abort();
  });

  try {
    await page.goto('/');
    await page.locator('input[type=email]').fill('existing@example.test');
    await page.locator('input[type=password]').fill('StrongPass#123');
    await Promise.all([
      page.waitForRequest(request => new URL(request.url()).pathname === '/auth/v1/token'),
      page.getByRole('button', { name: 'تسجيل الدخول', exact: true }).click(),
    ]);
    await page.clock.fastForward(16_000);
    await expect(page.getByText('تعذر إكمال تسجيل الدخول. يرجى المحاولة مرة أخرى.', { exact: true })).toBeVisible();
  } finally {
    finishRequest();
  }
});

test('login claims a pending onboarding token and loads the created profile', async ({ page }) => {
  const token = 'claim-test-token';
  const session = sessionPayload();
  const user = { ...session.user, user_metadata: { onboarding_token: token } };
  const profile = {
    id: testUserId,
    email: user.email,
    full_name: 'New Claim User',
    role: 'project_manager',
    project_id: '00000000-0000-4000-8000-000000000222',
    tenant_id: '00000000-0000-4000-8000-000000000333',
    must_change_password: true,
  };
  let claimed = false;
  await mockSupabase(page, { profile });
  await page.route('https://test.supabase.co/**', async route => {
    const request = route.request();
    const path = new URL(request.url()).pathname;
    if (path === '/auth/v1/token') {
      await route.fulfill({ json: { ...session, user } });
    } else if (path === '/rest/v1/profiles' && !claimed) {
      await route.fulfill({ body: 'null', contentType: 'application/json' });
    } else if (path === '/rest/v1/rpc/mizan_claim_subtenant_user_slot') {
      expect(request.postDataJSON()).toEqual({ p_onboarding_token: token });
      claimed = true;
      await route.fulfill({ json: { must_change_password: true } });
    } else if (path === '/auth/v1/user' && request.method() === 'PUT') {
      expect(request.postDataJSON()).toMatchObject({ data: { onboarding_token: null } });
      await route.fulfill({ json: { ...user, user_metadata: {} } });
    } else {
      await route.fallback();
    }
  });

  await page.goto('/');
  await page.locator('input[type=email]').fill(user.email);
  await page.locator('input[type=password]').fill('StrongPass#123');
  await page.getByRole('button', { name: 'تسجيل الدخول', exact: true }).click();
  await expect(page.getByRole('heading', { name: 'تغيير كلمة المرور', exact: true })).toBeVisible();
  expect(claimed).toBe(true);
});
