import { expect, test, type Page } from '@playwright/test';

test.use({ serviceWorkers: 'block' });

test('P1-08 login and onboarding fields are named, keyboard operable and announce errors', async ({page}) => {
  await page.route('https://test.supabase.co/**', route => route.fulfill({ status: 400, json: { message: 'internal' } }));
  await page.goto('/');
  const email = page.getByLabel('البريد الإلكتروني', { exact: true });
  await expect(email).toHaveAttribute('autocomplete', 'username');
  await email.fill('user@example.test');
  await page.keyboard.press('Tab');
  const password = page.getByLabel('كلمة المرور', { exact: true });
  await expect(password).toBeFocused();
  await password.fill('fixture-password');
  await page.keyboard.press('Tab');
  await expect(page.getByRole('button', { name: 'إظهار كلمة المرور' })).toBeFocused();
  await page.keyboard.press('Space');
  await expect(password).toHaveAttribute('type', 'text');
  await page.getByRole('button', { name: 'تسجيل الدخول', exact: true }).click();
  await expect(page.getByRole('alert')).toContainText('تعذر إكمال تسجيل الدخول');
  await expect(page.getByRole('alert')).not.toContainText('internal');
  await page.getByRole('link', {name: /تفعيل الحساب/}).click();
  for (const label of ['البريد الإلكتروني','رمز التهيئة','كلمة المرور الجديدة','تأكيد كلمة المرور']) {
    await expect(page.getByLabel(label, {exact:true})).toBeVisible();
  }
});

const project = { id:'00000000-0000-4000-8000-000000009103', name_ar:'مشروع الوادي',
  tenant_id:'00000000-0000-4000-8000-000000009102', status:'active', design_capacity: 90 };
const cycles = [1,2,3].map(n => ({
  closure_id: 'proof-' + n, period_start: '2026-01-0' + n,
  period_end_exclusive: '2026-01-0' + (n+1), snapshot_version: 2,
}));

async function portfolio(page: Page, mode: 'history'|'empty'|'foreign'|'change') {
  const user = { id:'00000000-0000-4000-8000-000000009130', aud:'authenticated', role:'authenticated',
    email:'example@example.test', app_metadata:{}, user_metadata:{} };
  await page.addInitScript(session => localStorage.setItem('sb-test-auth-token', JSON.stringify(session)), {
    user, access_token:'test-access-token', refresh_token:'test-refresh-token', expires_in:3600,
    expires_at:Math.floor(Date.now()/1000)+3600, token_type:'bearer',
  });
  const requests: string[] = [];
  await page.route('https://test.supabase.co/**', async route => {
    const req = route.request();
    const endpoint = new URL(req.url()).pathname.split('/').pop();
    const reply = (json: unknown) => route.fulfill({json});
    if (endpoint === 'profiles') return reply({ id:user.id, role:'central_governance', full_name:'مشرف',
      email:user.email, tenant_id:'main', project_id:null, must_change_password:mode === 'change' });
    if (endpoint === 'tenants') return reply(req.url().includes('parent_tenant_id') ?
      [{id:project.tenant_id}] : {id:'main',tenant_type:'main_tenant'});
    if (endpoint === 'projects') return reply([project]);
    if (endpoint === 'mizan_list_reporting_cycles' || endpoint === 'mizan_get_certified_report') {
      const args = req.postDataJSON();
      requests.push(args.p_project_id);
      if (endpoint === 'mizan_list_reporting_cycles') return reply(mode === 'empty' ? [] : [...cycles].reverse());
      const cycle = cycles.find(c => c.period_start === args.p_period_start && c.period_end_exclusive === args.p_period_end);
      if (!cycle) return reply(null);
      return reply({...cycle, project_id:mode === 'foreign' ? 'other' : project.id,
        timezone:'Asia/Aden', report_source:'closed', report_snapshot:{
          identity:{project_id:project.id, design_capacity_m3_day:35},
          operation:{project_id:project.id, has_production_measurement:true, production_m3:0},
          supervisory:{assets:[{}, {total:2}]},
        }});
    }
    return reply([]);
  });
  await page.goto('/');
  return requests;
}

test('P1-08 changing a password keeps focus through typing and uniquely labels controls', async ({page}) => {
  await portfolio(page, 'change');
  const current = page.getByLabel('كلمة المرور الحالية', {exact:true});
  await current.focus();
  await page.keyboard.type('abc123');
  await expect(current).toHaveValue('abc123');
  await expect(current).toBeFocused();
  await expect(page.getByRole('button', {name:'إظهار كلمة المرور الحالية'})).toBeVisible();
});

test('P1-01 and P1-08 on-demand certified history keeps scope, keyboard focus and the first baseline', async ({page}) => {
  const calls = await portfolio(page, 'history');
  const open = page.getByRole('button', {name:/خط الأساس والمتابعة/});
  await expect(open).toBeVisible();
  expect(calls).toEqual([]);
  await open.focus();
  await page.keyboard.press('Enter');
  const dialog = page.getByRole('dialog', {name:/خط الأساس والمتابعة/});
  await expect(dialog).toBeVisible();
  await expect(dialog.getByRole('button',{name:'إغلاق',exact:true})).toBeFocused();
  const baseline = dialog.getByRole('region',{name:/أول إغلاق/});
  await expect(baseline).toContainText('proof-1');
  await expect(baseline).toContainText('الطاقة التصميمية: 35');
  await expect(baseline).toContainText('متوسط الإنتاج المقاس: 0');
  await expect(dialog).toContainText('proof-3');
  await dialog.getByRole('combobox').selectOption('proof-2');
  await expect(dialog).toContainText('proof-2');
  await expect(baseline).toContainText('proof-1');
  expect(new Set(calls)).toEqual(new Set([project.id]));
  await page.keyboard.press('Escape');
  await expect(dialog).toHaveCount(0);
  await expect(open).toBeFocused();
});

for (const mode of ['empty','foreign'] as const) {
  test('P1-01 no fabricated baseline: ' + mode, async ({page}) => {
    await portfolio(page, mode);
    await page.getByRole('button',{name:/خط الأساس والمتابعة/}).click();
    const dialog = page.getByRole('dialog');
    if (mode === 'empty') await expect(dialog.getByRole('status')).toContainText('خط الأساس التشغيلي غير متاح');
    else await expect(dialog.getByRole('alert')).toHaveCount(2);
    await expect(dialog).not.toContainText('proof-');
  });
}
