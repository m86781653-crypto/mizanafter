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

test('duplicate signup produces the same public notice as other unconfirmed outcomes', async ({ page }) => {
  await mockSupabase(page);
  await page.goto('/onboarding');
  const fields = page.locator('form input');
  await fields.nth(0).fill('existing@example.test');
  await fields.nth(1).fill('valid-test-token');
  await fields.nth(2).fill('StrongPass#123');
  await fields.nth(3).fill('StrongPass#123');
  await page.getByRole('button', { name: 'إنشاء الحساب' }).click();
  await expect(page.getByText('إذا أمكن تفعيل الحساب، اتبع تعليمات البريد الإلكتروني أو سجّل الدخول.')).toBeVisible();
  await expect(page.getByText('تم إنشاء الحساب.', { exact: false })).toHaveCount(0);
});

test('EMAIL-T19 a rejected signup shows the same response as a duplicate identity', async ({ page }) => {
  await page.route('https://test.supabase.co/auth/v1/signup', route => route.fulfill({
    status: 422,
    json: { message: 'Internal Auth details' },
  }));
  await page.goto('/onboarding');
  const fields = page.locator('form input');
  await fields.nth(0).fill('unknown@example.test');
  await fields.nth(1).fill('invalid-test-token');
  await fields.nth(2).fill('StrongPass#123');
  await fields.nth(3).fill('StrongPass#123');
  await page.getByRole('button', { name: 'إنشاء الحساب' }).click();
  await expect(page.getByText('إذا أمكن تفعيل الحساب، اتبع تعليمات البريد الإلكتروني أو سجّل الدخول.')).toBeVisible();
  await expect(page.getByText('Internal Auth details')).toHaveCount(0);
});

test('EMAIL-T19 password recovery hides account-dependent backend responses', async ({ page }) => {
  await page.route('https://test.supabase.co/auth/v1/recover?**', route => route.fulfill({
    status: 422,
    json: { message: 'Unknown account' },
  }));
  await page.goto('/');
  await page.locator('input[type=email]').fill('unknown@example.test');
  await page.getByRole('button', { name: /نسيت كلمة المرور/ }).click();
  await expect(page.getByText('إذا كان الحساب مسجلاً، ستصلك تعليمات استعادة كلمة المرور.')).toBeVisible();
  await expect(page.getByText('Unknown account')).toHaveCount(0);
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

test('governance issues, rotates and closes an invitation without re-reading its token', async ({ page }) => {
  const parentId = '00000000-0000-4000-8000-000000000313';
  const projectId = '00000000-0000-4000-8000-000000000314';
  const childId = '00000000-0000-4000-8000-000000000315';
  const profile = {
    id: testUserId, email: 'authority@example.test', full_name: 'Test Authority',
    role: 'central_governance', tenant_id: parentId, must_change_password: false,
  };
  await page.addInitScript(session => {
    localStorage.setItem('sb-test-auth-token', JSON.stringify(session));
  }, sessionPayload());
  await mockSupabase(page, { profile });
  let slot: { id: string; role: string; status: string } | undefined;
  await page.route('https://test.supabase.co/**', async route => {
    const request = route.request();
    const path = new URL(request.url()).pathname;
    if (path === '/rest/v1/tenants') {
      await route.fulfill({ json: { id: parentId, tenant_type: 'main_tenant', status: 'active' } });
    } else if (path === '/rest/v1/projects') {
      const params = new URL(request.url()).searchParams;
      expect(params.get('directory_tenant.parent_tenant_id')).toBe('eq.' + parentId);
      await route.fulfill({ json: params.get('id') === 'gt.' + projectId
        ? [] : [{ id: projectId, name_ar: 'Test Project', status: 'active', tenant_id: childId }] });
    } else if (path.endsWith('/mizan_central_supervisory_report')) {
      await route.fulfill({json:[]});
    } else if (path.endsWith('/mizan_list_project_users')) {
      await route.fulfill({ json: { users: [] } });
    } else if (path.endsWith('/mizan_list_subtenant_user_slots')) {
      await route.fulfill({ json: slot ? [slot] : [] });
    } else if (path.endsWith('/mizan_issue_subtenant_user_slot')) {
      expect(request.postDataJSON()).toMatchObject({
        p_project_id: projectId, p_role: 'project_manager', p_email: 'invite@example.test',
      });
      slot = { id: 'first-slot', role: 'project_manager', status: 'pending' };
      await route.fulfill({ json: { ...slot, onboarding_token: 'test-token-first' } });
    } else if (path.endsWith('/mizan_reissue_subtenant_user_slot')) {
      expect(request.postDataJSON()).toEqual({ p_project_id: projectId, p_slot_id: 'first-slot' });
      slot = { id: 'second-slot', role: 'project_manager', status: 'pending' };
      await route.fulfill({ json: { ...slot, onboarding_token: 'test-token-second' } });
    } else if (path.endsWith('/mizan_revoke_subtenant_user_slot')) {
      expect(request.postDataJSON()).toEqual({ p_project_id: projectId, p_slot_id: 'second-slot' });
      slot = { id: 'second-slot', role: 'project_manager', status: 'revoked' };
      await route.fulfill({ json: slot });
    } else if (path.startsWith('/rest/v1/') && !path.startsWith('/rest/v1/rpc/') && path !== '/rest/v1/profiles') {
      await route.fulfill({ json: [] });
    } else {
      await route.fallback();
    }
  });

  await page.goto('/');
  await expect(page.getByRole('button', { name: 'فتح Test Project', exact: true })).toBeVisible();
  await page.getByRole('navigation').getByRole('button', { name: 'مستخدمو المشروع', exact: true }).click();
  const manager = page.locator('.card').filter({ has: page.getByRole('heading', { name: 'مدير المشروع' }) });
  await manager.getByRole('button', { name: 'إصدار دعوة', exact: true }).click();
  await page.getByLabel('الاسم الكامل').fill('Test Manager');
  await page.getByLabel('البريد الإلكتروني').fill('invite@example.test');
  await page.getByRole('button', { name: 'إصدار', exact: true }).click();
  await expect(page.getByText('test-token-first')).toBeVisible();
  await page.getByRole('button', { name: 'إغلاق' }).click();
  await expect(page.getByText('test-token-first')).toHaveCount(0);
  await manager.getByRole('button', { name: 'إعادة إصدار الدعوة' }).click();
  await expect(page.getByText('test-token-second')).toBeVisible();
  await page.getByRole('button', { name: 'إغلاق' }).click();
  await manager.getByRole('button', { name: 'إلغاء الدعوة' }).click();
  await expect(manager.getByText('دعوة ملغاة')).toBeVisible();
});

test('an authenticated account without a profile can redeem a reissued token', async ({ page }) => {
  const profile = {
    id: testUserId, full_name: 'Test Claimant', email: 'existing@example.test',
    role: 'project_manager', must_change_password: true,
  };
  await page.addInitScript(session => {
    localStorage.setItem('sb-test-auth-token', JSON.stringify(session));
  }, sessionPayload());
  let claimed = false;
  await mockSupabase(page);
  await page.route('https://test.supabase.co/rest/v1/**', async route => {
    const path = new URL(route.request().url()).pathname;
    if (path === '/rest/v1/profiles') {
      await route.fulfill({ json: claimed ? profile : null });
    } else if (path.endsWith('/mizan_claim_subtenant_user_slot')) {
      expect(route.request().postDataJSON()).toEqual({ p_onboarding_token: 'rotation-test-token' });
      claimed = true;
      await route.fulfill({ json: { must_change_password: true } });
    } else {
      await route.fallback();
    }
  });

  await page.goto('/onboarding');
  await page.locator('input[autocomplete=one-time-code]').fill('rotation-test-token');
  await page.getByRole('button', { name: 'ربط الحساب' }).click();
  await expect(page).toHaveURL(/\/$/, {timeout:15_000});
  await expect(page.getByRole('heading', { name: 'تغيير كلمة المرور', exact: true })).toBeVisible({timeout:15_000});
});

test('EMAIL-T19 unconfirmed successful signup renders the same public notice', async ({ page }) => {
  await page.route('https://test.supabase.co/auth/v1/signup', route => route.fulfill({
    json: { id: testUserId, email: 'fresh@example.test', identities: [{ id: testUserId }] },
  }));
  await page.goto('/onboarding');
  const fields = page.locator('form input');
  await fields.nth(0).fill('fresh@example.test');
  await fields.nth(1).fill('valid-test-token');
  await fields.nth(2).fill('StrongPass#123');
  await fields.nth(3).fill('StrongPass#123');
  await page.getByRole('button', { name: 'إنشاء الحساب' }).click();
  await expect(page.getByText('إذا أمكن تفعيل الحساب، اتبع تعليمات البريد الإلكتروني أو سجّل الدخول.')).toBeVisible();
  await expect(page).toHaveURL('/onboarding');
});

test('EMAIL-T19 login errors do not reveal Auth account errors', async ({ page }) => {
  await page.route('https://test.supabase.co/auth/v1/token?**', route => route.fulfill({
    status: 400,
    json: { message: 'Email not confirmed' },
  }));
  await page.goto('/');
  await page.locator('input[type=email]').fill('unconfirmed@example.test');
  await page.locator('input[type=password]').fill('StrongPass#123');
  await page.getByRole('button', { name: 'تسجيل الدخول', exact: true }).click();
  await expect(page.getByText('تعذر إكمال تسجيل الدخول. يرجى المحاولة مرة أخرى.')).toBeVisible();
  await expect(page.getByText('Email not confirmed')).toHaveCount(0);
});

test('a cold offline startup displays only recovery even with a cached session', async ({ page }) => {
  // Allow the isolated Vite server to compile the initial module graph.
  test.setTimeout(75_000);
  await page.addInitScript(session => {
    localStorage.setItem('sb-test-auth-token', JSON.stringify(session));
    Object.defineProperty(navigator, 'onLine', { get: () => false });
  }, sessionPayload());
  const operationalRequests: string[] = [];
  await page.route('https://test.supabase.co/rest/v1/**', async route => {
    operationalRequests.push(route.request().url());
    await route.abort();
  });
  await page.goto('/', { waitUntil: 'domcontentloaded' });
  await expect(page.getByRole('heading', { name: 'يلزم الاتصال للتحقق من الوصول' })).toBeVisible();
  await expect(page.getByRole('button', { name: 'إعادة التحقق' })).toBeVisible();
  await expect(page.getByRole('navigation')).toHaveCount(0);
  expect(operationalRequests).toEqual([]);
});
