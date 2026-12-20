import { expect, test, type Page } from '@playwright/test';

const alpha = {
  id: '00000000-0000-4000-8000-000000009103', name_ar: 'مشروع الوادي',
  tenant_id: '00000000-0000-4000-8000-000000009102', status: 'active',
  design_capacity: 100, operational_capacity: 80,
};
const beta = { ...alpha, id: '00000000-0000-4000-8000-000000009133', name_ar: 'مشروع الجبل',
  tenant_id: '00000000-0000-4000-8000-000000009131', operational_capacity: 0 };
const rootId = '00000000-0000-4000-8000-000000009101';
const first = '2026-01-02T21:00:00.000Z';
const until = '2026-01-04T21:00:00.000Z';
const observed_at = '2026-01-06T12:00:00Z';
const records = {
  pump_operation_cycles: { id: 'cycle-A', stopped_at: first, production_m3: 50 },
  faults: { id: 'fault-A', reported_at: first, fault_number: 'TRACE-A' },
  maintenance_work_orders: { id: 'order-A', created_at: '2026-01-01T10:00:00Z', work_order_number: 'TRACE-WO' },
};

// Transport fixtures exercise the UI. The companion pgTAP contract exercises actual RLS.
async function openReports(page: Page, mode: 'live'|'deny'|'foreign'|'closed'|'manager'|'zero' = 'live') {
  const requests: URL[] = [];
  const central = mode !== 'manager';
  const user = { id: '00000000-0000-4000-8000-000000009130', aud: 'authenticated',
    email: 'trace@example.test', role: 'authenticated', app_metadata: {}, user_metadata: {} };
  await page.addInitScript(value => localStorage.setItem('sb-test-auth-token', JSON.stringify(value)), {
    access_token: 'browser-test-access-token', refresh_token: 'browser-test-refresh-token',
    expires_in: 3600, expires_at: Math.floor(Date.now() / 1000) + 3600, token_type: 'bearer', user,
  });
  await page.route('https://test.supabase.co/**', async route => {
    const request = route.request();
    const url = new URL(request.url());
    const name = url.pathname.split('/').pop()!;
    const reply = (json: unknown) => route.fulfill({ json });
    if (name === 'profiles') return reply({ id: user.id, full_name: 'مشرف', email: user.email,
      role: central ? 'central_governance' : 'project_manager', tenant_id: central ? rootId : alpha.tenant_id,
      project_id: central ? null : alpha.id, must_change_password: false });
    if (name === 'tenants') return reply(url.searchParams.has('parent_tenant_id')
      ? [alpha,beta].map(p => ({ id: p.tenant_id }))
      : central ? { id: rootId, tenant_type: 'main_tenant' } : { id: alpha.tenant_id, tenant_type: 'sub_tenant' });
    if (name === 'projects') return reply(central ? [alpha,beta] : [alpha]);
    if (name === 'mizan_central_supervisory_report') {
      const { p_period_start: start, p_period_end: end, p_project_id } = request.postDataJSON();
      const days = (Date.parse(end) - Date.parse(start)) / 86400000;
      const closed = mode === 'closed';
      const projects = [alpha,beta].filter(p => !p_project_id || p_project_id === p.id);
      return reply(projects.map(p => ({
        project_id: p.id, project_name: p.name_ar, days, design_capacity_m3_day: p.design_capacity,
        report_source: closed ? 'closed' : 'live', period_closed: closed, observed_at,
        closure_id: closed ? 'closure-' + p.id : null, snapshot_version: closed ? 2 : null, assets: [],
        operation: { project_id: p.id, period_start: start, has_production_measurement: p === alpha || mode === 'zero',
          production_m3: p === alpha ? days * 25 : 0, open_maintenance_count: 1, fault_count: 1,
          period_new_invoiced_amount: 100 },
        portfolio_summary: { project_count: projects.length, production_m3: mode === 'zero' ? days * 25 : null,
          open_maintenance_count: projects.length, period_new_invoiced_amount: projects.length * 100 },
      })));
    }
    if (name === 'mizan_governed_report') {
      const args = request.postDataJSON();
      const invoice = { issue_date: '2026-01-04T08:00:00Z', total_amount: 100 };
      return reply({ project_id: alpha.id, report_source: 'live', closure_id: null, snapshot_version: null,
        period_start: args.p_period_start, period_end_exclusive: args.p_period_end, timezone: 'Asia/Aden',
        observed_at, report_snapshot: {
          identity: { project_id: alpha.id, project_name: alpha.name_ar },
          operation: { project_id: alpha.id, period_new_invoiced_amount: 100 }, maintenance: {},
          details: { customers: 1, meters: 1, readingCount: 1, faultCount: 0, wellCount: 0, pumpCount: 0,
            assetCount: 0, faults: [], workOrders: [], assets: [], interruptions: [], invoices: [
              { ...invoice, invoice_number: 'NRW-A', status: 'unpaid' },
              { ...invoice, invoice_number: 'VOID-A', status: 'void' },
            ] },
        } });
    }
    if (name === 'mizan_operational_report') return reply({ project_id: alpha.id });
    if (name === 'invoices' || name in records) {
      requests.push(url);
      if (mode === 'deny') return route.fulfill({ status: 403, json: { message: 'internal-denial' } });
      const record = records[name as keyof typeof records];
      if (record) return route.fulfill({ json: [{ ...record, project_id: mode === 'foreign' ? beta.id : alpha.id }],
        headers: { 'content-range': '0-0/1', 'access-control-expose-headers': 'content-range' } });
    }
    return reply([]);
  });
  await page.goto('/');
  if (central) await expect(page.getByRole('button', { name: 'فتح ' + alpha.name_ar })).toBeVisible();
  await page.getByRole('button', { name: 'التقارير والتحليلات', exact: true }).click();
  await page.getByLabel('بداية الفترة').fill('2026-01-03');
  await page.getByLabel('نهاية الفترة').fill('2026-01-04');
  if (central) await expect(page.getByRole('region', { name: 'ملخص المحفظة' })).toBeVisible();
  return requests;
}

async function drill(page: Page, label: string) {
  await page.getByRole('button', { name: 'مصادر ' + label, exact: true }).click();
  const panel = page.getByRole('region', { name: 'مصادر المؤشر' });
  await panel.getByRole('button', { name: new RegExp(alpha.name_ar) }).click();
  await expect(panel).toContainText(alpha.id);
  await expect(panel).toContainText('2026-01-03 إلى 2026-01-04');
  return panel;
}

test('P1-06 portfolio to pump, fault and carry-in order keeps project, period and source IDs', async ({ page }) => {
  const requests = await openReports(page, 'zero');
  for (const [label,table,column] of [
    ['إجمالي الإنتاج','pump_operation_cycles','stopped_at'],
    ['الأعطال المبلّغ عنها','faults','reported_at'],
    ['أوامر الصيانة المفتوحة','maintenance_work_orders','created_at'],
  ] as const) {
    const panel = await drill(page,label);
    await expect(panel.getByText(records[table].id, { exact: true })).toBeVisible();
    const params = requests.find(url => url.pathname.endsWith('/' + table))!.searchParams;
    expect(params.get('project_id')).toBe('eq.' + alpha.id);
    expect(params.getAll(column)).toEqual(column === 'created_at' ? ['lt.' + until] : ['gte.' + first,'lt.' + until]);
    if (column === 'stopped_at') expect(params.get('status')).toBe('eq.completed');
    if (column === 'created_at') expect(params.get('status')).toBe('in.(open,in_progress,review_required)');
  }
  await page.getByLabel('نهاية الفترة').fill('2026-01-05');
  await expect(page.getByRole('region', { name: 'مصادر المؤشر' })).toHaveCount(0);
});

for (const mode of ['deny','foreign'] as const) {
  test('P1-06 rejects source disclosure: ' + mode, async ({ page }) => {
    await openReports(page,mode);
    const panel = await drill(page,'الأعطال المبلّغ عنها');
    await expect(panel.getByRole('alert')).toHaveText('تعذر التحقق من السجلات ضمن نطاق صلاحياتك.');
    await expect(panel).not.toContainText(/TRACE-A|fault-A|internal-denial/);
  });
}

test('P1-06 central billing stops at authorized project total', async ({ page }) => {
  const requests = await openReports(page);
  const panel = await drill(page,'صافي الفوترة');
  await expect(panel).toContainText('تفاصيل الفواتير محجوبة');
  await expect(panel.getByRole('button', { name: /مشروع الوادي/ })).toContainText('100');
  expect(requests.some(url => url.pathname.endsWith('/invoices'))).toBe(false);
});

test('P1-06 closed aggregate points to its closure without a live source read', async ({ page }) => {
  const requests = await openReports(page,'closed');
  const panel = await drill(page,'إجمالي الإنتاج');
  await expect(panel).toContainText('closure-' + alpha.id);
  expect(requests.some(url => url.pathname.endsWith('/pump_operation_cycles'))).toBe(false);
});

test('P1-06 manager traces net billing to non-void invoice in scoped project report', async ({ page }) => {
  await openReports(page,'manager');
  const details = page.locator('details').filter({ hasText: 'مصادر الفوترة' });
  await details.locator('summary').click();
  for (const value of [alpha.id,'2026-01-03','2026-01-04','NRW-A']) await expect(details).toContainText(value);
  await expect(details.getByText('NRW-A')).toBeVisible();
  await expect(details).not.toContainText('VOID-A');
});

test('P1-02 design, operational, measured daily output and utilization have distinct provenance', async ({ page }) => {
  await openReports(page);
  const row = page.getByRole('row').filter({ hasText: alpha.name_ar });
  for (const value of ['100 م³/يوم · خط الأساس','80 م³/يوم · المسجلة حالياً',
    '25 م³/يوم · 2026-01-03 إلى 2026-01-04','25%']) {
    await expect(row.getByRole('cell', { name: value, exact: true })).toBeVisible();
  }
  const missing = page.getByRole('row').filter({ hasText: beta.name_ar });
  await expect(missing).toContainText('— · المسجلة حالياً');
  await expect(missing).toContainText('— · 2026-01-03 إلى 2026-01-04');
});

test('P1-02 confirmed zero output and utilization are visible', async ({ page }) => {
  await openReports(page,'zero');
  const row = page.getByRole('row').filter({ hasText: beta.name_ar });
  await expect(row).toContainText('0 م³/يوم · 2026-01-03 إلى 2026-01-04');
  await expect(row.getByRole('cell', { name: '0%', exact: true })).toBeVisible();
});
