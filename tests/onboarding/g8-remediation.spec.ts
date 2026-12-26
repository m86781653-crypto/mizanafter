import { execFileSync } from 'node:child_process';
import { expect, test, type Page } from '@playwright/test';
import { readFile } from 'node:fs/promises';

/**
 * pdftotext (poppler) has a known limitation with Arabic lam-alef
 * ligatures: sequences like "لا"/"لإ"/"لأ" extract reversed.
 * DOM visibility is checked separately via toBeVisible.
 * Use explicit variants per known string (no global regex —
 * global ال→لا corrupts definite article in correct forms).
 * See TICKET-17.
 */
const ARABIC_PDF_VARIANTS: Record<string, string[]> = {
  'إصلاح المضخة':        ['إصلاح المضخة', 'إصالح المضخة'],
  'فاتورة استهلاك مياه': ['فاتورة استهلاك مياه', 'فاتورة استهالك مياه'],
  'المشترك وقت الإصدار': ['المشترك وقت الإصدار', 'المشترك وقت اإلصدار'],
};

function containsArabicVariant(text: string, canonical: string): boolean {
  const variants = ARABIC_PDF_VARIANTS[canonical] ?? [canonical];
  return variants.some(v => text.includes(v));
}

const user = {
  id: '00000000-0000-4000-8000-000000008000',
  aud: 'authenticated', role: 'authenticated', email: 'g8-field@example.test',
  app_metadata: {}, user_metadata: {},
};
const project = {
  id: '00000000-0000-4000-8000-000000008001',
  tenant_id: '00000000-0000-4000-8000-000000008002',
  status: 'active', name_ar: 'مشروع تجريبي',
};
const session = {
  access_token: 'browser-test-access-token', refresh_token: 'browser-test-refresh-token',
  expires_in: 3600, expires_at: Math.floor(Date.now() / 1000) + 3600,
  token_type: 'bearer', user,
};
const workOrder = {
  id: 'synthetic-work-order', work_order_number: 'G8-001',
  type: 'corrective', priority: 'medium', status: 'closed', description: 'إصلاح المضخة',
  closed_at: '2026-12-05T20:59:59.000Z', created_at: '2026-11-30T18:00:00.000Z',
};

const completionOnlyOrders = [
  { ...workOrder, id: 'synthetic-completed-in-period', work_order_number: 'G8-COMPLETE-IN',
    status: 'completed', completed_date: '2026-12-05T20:59:59.999Z', closed_at: null,
    assigned_to: '<img src=x data-print-probe>' },
  { ...workOrder, id: 'synthetic-completed-at-end', work_order_number: 'G8-COMPLETE-OUT',
    status: 'completed', completed_date: '2026-12-05T21:00:00.000Z', closed_at: null },
];

async function routeFieldApi(page: Page, beforeProfile?: Promise<void>, role: 'project_manager' | 'platform_admin' | 'operations_maintenance' | 'central_governance' = 'project_manager') {
  await page.route('https://test.supabase.co/**', async route => {
    const url = new URL(route.request().url());
    const resource = url.pathname.split('/').pop();
    if (resource === 'token') return route.fulfill({ json: session });
    if (resource === 'profiles') {
      await beforeProfile;
      return route.fulfill({ json: {
        id: user.id, email: user.email, full_name: 'مدير الاختبار',
        role, tenant_id: project.tenant_id, project_id: project.id,
        must_change_password: false,
      } });
    }
    if (resource === 'tenants') return route.fulfill({json: role === 'central_governance'
      ? (url.searchParams.has('parent_tenant_id') ? [{id:project.tenant_id}] : {id:project.tenant_id,tenant_type:'main_tenant'})
      : {id:project.tenant_id,tenant_type:'sub_tenant'} });
    if (resource === 'mizan_central_supervisory_report') return route.fulfill({json:[{
      project_id:project.id, project_name:project.name_ar, design_capacity_m3_day:30, days:1,
      district:'المسراخ', billed_consumption_m3:10, mttr_hours:null, period_closed:false,
      report_source:'live',closure_id:null,snapshot_version:null,observed_at:'2026-12-15T10:00:00Z',
      operation:{production_m3:25,system_input_m3:20,nrw_m3:10,nrw_percent:50,tank_storage_delta_m3:5,tank_storage_adjusted:true,water_balance_has_production:true,
        recorded_consumption_m3:10,data_quality:{water_balance_is_comparable:true}},
      assets:[{active:0,down:0,total:0},{active:0,down:0,total:0},{active:0,down:0,total:0}],
    }]});
    if (resource === 'projects') {
      if (role === 'central_governance') {
        expect(url.searchParams.get('directory_tenant.parent_tenant_id')).toBe('eq.' + project.tenant_id);
        expect(url.searchParams.get('directory_tenant.tenant_type')).toBe('eq.sub_tenant');
      }
      return route.fulfill({ json: url.searchParams.get('id') === 'gt.' + project.id ? [] : [project] });
    }
    if (resource === 'tanks') return route.fulfill({ json: [{
      id: 'tank-pr-b', project_id: project.id, code: 'T-01', name_ar: 'الخزان الأول',
      capacity_m3: 100, current_level_m3: 40, full_water_height_m: 5, status: 'operational',
    }] });
    if (resource === 'mizan_operations_dashboard') return route.fulfill({ json: {
      water_balance_has_production:true, production_m3:45, tank_storage_delta_m3:5,
      open_fault_count:1,open_service_interruption_count:1,open_maintenance_count:0,
    } });
    if (resource === 'mizan_list_tank_level_readings') return route.fulfill({ json: [
      { id: 'reading-pr-b', observed_at: '2026-12-04T16:00:00Z', volume_m3: 40 },
    ] });
    if (resource === 'mizan_list_reporting_cycles') return route.fulfill({json:[{closure_id:'cycle-test',period_start:'2026-12-01',period_end_exclusive:'2026-12-08',snapshot_version:2,production_m3:null,recorded_consumption_m3:0,water_balance_adjusted_gap_m3:null,tank_storage_delta_m3:null,water_balance_is_comparable:false}]});
    if (resource === 'mizan_water_balance') return route.fulfill({ json: [
      { project_id: project.id, period_date: '2026-12-05', production_m3: 0,
        recorded_consumption_m3: 0, unaccounted_gap_m3: 0, has_production: false, has_consumption: true },
    ] });
    if (resource === 'mizan_governed_report') {
      const args = route.request().postDataJSON();
      const start = Date.parse(args.p_period_start+'T00:00:00+03:00');
      const end = Date.parse(args.p_period_end+'T00:00:00+03:00');
      const orders = [workOrder,...completionOnlyOrders].filter(order =>
        ['created_at','completed_date','closed_at'].some(key => {
          const value = order[key as keyof typeof order];
          return typeof value==='string' && Date.parse(value)>=start && Date.parse(value)<end;
        }));
      return route.fulfill({json:{
        project_id:project.id,report_source:'live',closure_id:null,snapshot_version:null,observed_at:'2026-12-15T10:00:00Z',
        period_start:args.p_period_start,period_end_exclusive:args.p_period_end,timezone:'Asia/Aden',
        report_snapshot:{
          identity:{project_id:project.id,project_name:project.name_ar},
          operation:{project_id:project.id,current_outstanding_amount:1284.5,service_interruption_count:1,coverage_equivalent_person_days:42,
            invoiced_amount:1800,period_new_invoiced_amount:1250,production_m3:200,recorded_consumption_m3:100,water_balance_gap_m3:100,
            water_balance_has_production:true,water_balance_has_consumption:true,data_quality:{water_balance_is_comparable:false},
            reading_coverage_percent:50},
          maintenance:{total_maintenance_cost:null,average_resolution_hours:null,in_period_interruption_hours:24},
          details:{customers:1,meters:2,readingCount:1,faultCount:0,wellCount:0,pumpCount:0,assetCount:0,invoices:[],faults:[],
            workOrders:orders,assets:[],interruptions:[{interruption_number:'INT-001',started_at:'2026-12-05T17:00:00Z',coverage_equivalent_person_days:42}]},
        },
      }});
    }
    if (resource === 'mizan_operational_report') return route.fulfill({ json: {
      current_outstanding_amount: 1284.5, service_interruption_count: 1, coverage_equivalent_person_days: 42,
      invoiced_amount: 1800, period_new_invoiced_amount: 1250,
      production_m3: 200, recorded_consumption_m3: 100, water_balance_gap_m3: 100,
      water_balance_has_production: true, water_balance_has_consumption: true,
      data_quality: { water_balance_is_comparable: false },
    } });
    if (resource === 'invoices' && url.searchParams.get('select') === '*') return route.fulfill({ json: [{ id: 'invoice', invoice_number: 'INV-001', balance: 15, status: 'overdue' }] });
    if (resource === 'service_interruptions') return route.fulfill({ json: [{
      interruption_number: 'INT-001', started_at: '2026-12-05T17:00:00Z', coverage_equivalent_person_days: 42,
    }], headers: { 'content-range': '0-0/1', 'access-control-expose-headers': 'content-range' } });
    if (url.pathname.includes('/rpc/')) return route.fulfill({ json: {} });
    if (route.request().method() === 'HEAD') {
      return route.fulfill({ status: 200, headers: { 'content-range': '*/0' } });
    }
    const filter = url.searchParams.get('or');
    const rows = resource === 'maintenance_work_orders'
      ? !filter ? [workOrder] : [workOrder, ...completionOnlyOrders].filter(order =>
        ['created_at', 'completed_date', 'closed_at'].some(column => {
          const bounds = filter.match(new RegExp(column + '\\.gte\\.([^,]+),' + column + '\\.(lt|lte)\\.([^)]+)'));
          const value = order[column as keyof typeof order];
          if (!bounds || typeof value !== 'string') return false;
          const timestamp = Date.parse(value);
          return Date.parse(bounds[1]) <= timestamp &&
            (bounds[2] === 'lt' ? timestamp < Date.parse(bounds[3]) : timestamp <= Date.parse(bounds[3]));
        }))
      : [];
    return route.fulfill({ json: rows, headers: { 'content-range': rows.length ? '0-0/1' : '*/0', 'access-control-expose-headers': 'content-range' } });
  });
}

async function openFieldHome(page: Page, role: Parameters<typeof routeFieldApi>[2] = 'project_manager') {
  await page.addInitScript(value => {
    localStorage.setItem('sb-test-auth-token', JSON.stringify(value));
  }, session);
  await routeFieldApi(page,undefined,role);
  await page.goto('/');
  await expect(page.getByRole('button', { name: 'لوحة القيادة', exact: true })).toBeVisible();
}

test('G8 Realtime waits for authenticated bootstrap and unsubscribes on sign out', async ({ page }) => {
  let releaseProfile!: () => void;
  const profilePending = new Promise<void>(resolve => { releaseProfile = resolve; });
  const changes = new Map<string, () => void>();
  const joins: string[] = [];
  const leaves: string[] = [];
  await page.routeWebSocket('wss://test.supabase.co/**', socket => {
    socket.onMessage(message => {
      const { join_ref, ref, topic, event, payload } = JSON.parse(String(message));
      // RealtimeChannel routes postgres_changes only to truthy binding IDs.
      const response = event === 'phx_join'
        ? { postgres_changes: payload.config.postgres_changes.map((change: object, id: number) => ({ ...change, id: id + 1 })) }
        : {};
      if (event === 'phx_join') {
        joins.push(payload.access_token);
        for (const change of response.postgres_changes ?? []) {
          if (change.filter !== 'project_id=eq.' + project.id) continue;
          changes.set(change.table, () => socket.send(JSON.stringify({
            join_ref, ref: null, topic, event: 'postgres_changes',
            payload: { ids: [change.id], data: {
              schema:'public', table:change.table, type:'INSERT', columns:[],
              commit_timestamp:new Date().toISOString(), record:{project_id:project.id}, old_record:{},
            } },
          })));
        }
      }
      if (event === 'phx_leave') leaves.push(topic);
      socket.send(JSON.stringify({
        join_ref, ref, topic, event: 'phx_reply', payload: { status: 'ok', response },
      }));
    });
  });
  await page.addInitScript(value => {
    localStorage.setItem('sb-test-auth-token', JSON.stringify(value));
  }, session);
  await routeFieldApi(page, profilePending);
  const profileRequested = page.waitForRequest(request => request.url().includes('/rest/v1/profiles'));
  try {
    await page.goto('/');
    await profileRequested;
    expect(joins).toEqual([]);
  } finally {
    releaseProfile();
  }
  await expect(page.getByRole('heading', { name: `لوحة قيادة ${project.name_ar}` })).toBeVisible();
  await expect.poll(() => joins[0]).toBe(session.access_token);
  await expect.poll(() => [...changes.keys()].sort()).toEqual(['invoices','meter_readings','payments']);
  let invoiceTotal = 1800;
  await page.route('**/rpc/mizan_operational_report', route => route.fulfill({
    json: {invoiced_amount:invoiceTotal, period_new_invoiced_amount:1250},
  }));
  const card = page.getByText('إجمالي الفواتير شاملاً المتأخرات',{exact:true}).locator('..');
  for (const table of ['invoices','meter_readings','payments']) {
    invoiceTotal++;
    changes.get(table)!();
    await expect(card).toContainText(invoiceTotal.toLocaleString('en-US'));
  }
  await page.getByRole('button', { name: 'قائمة المستخدم' }).click();
  await page.getByRole('button', { name: 'تسجيل الخروج' }).click();
  await expect(page.locator('input[type=email]')).toBeVisible();
  await expect.poll(() => leaves.length).toBeGreaterThan(0);
});

test('G8 loss analysis uses measurement flags even when both numbers are zero', async ({ page }) => {
  await openFieldHome(page);
  await page.getByRole('button', { name: 'تحليل الفاقد وميزان المياه', exact: true }).click();
  await expect(page.getByText('بيانات قياس ناقصة', { exact: true })).toBeVisible();
  await expect(page.getByText('متطابقة', { exact: true })).toHaveCount(0);
});

test('G8 report details include the last second of the selected Aden business day', async ({ page }) => {
  await openFieldHome(page);
  await page.getByRole('button', { name: 'التقارير والتحليلات', exact: true }).click();
  await expect(page.getByLabel('بداية الفترة')).toHaveAttribute('dir', 'ltr');
  await page.getByLabel('بداية الفترة').fill('2026-12-01');
  const details = page.waitForRequest(request => request.url().endsWith('/rpc/mizan_governed_report') &&
    request.postDataJSON().p_period_end==='2026-12-06');
  await page.getByLabel('نهاية الفترة').fill('2026-12-05');
  const args=(await details).postDataJSON();
  expect(args.p_period_start).toBe('2026-12-01');
  expect(args.p_period_end).toBe('2026-12-06');
  const afterLoad = page.getByRole('button', { name: /PDF.*الصيانة|الصيانة.*PDF/ });
  const popupPromise = page.waitForEvent('popup');
  await afterLoad.click();
  const popup = await popupPromise;
  await expect(popup.getByText(workOrder.work_order_number)).toBeVisible();
  await expect(popup.getByText('G8-COMPLETE-IN', { exact: true })).toBeVisible();
  await expect(popup.getByText('G8-COMPLETE-OUT', { exact: true })).toHaveCount(0);
  await expect(popup.getByText('<img src=x data-print-probe>', { exact: true })).toBeVisible();
  await expect(popup.locator('[data-print-probe]')).toHaveCount(0);
  await expect(popup.locator('html')).toHaveAttribute('dir', 'rtl');
  await expect(popup.locator('.meta').getByText('بيانات حية — ليست لقطة إغلاق معتمدة', { exact: true })).toBeVisible();
  await expect(popup.locator('div.footer')).toHaveText('تم إنشاء التقرير من MIZAN AI — بيانات حية — ليست لقطة إغلاق معتمدة');
});

async function extractArabicPdf(popup: Page, path: string) {
  await popup.emulateMedia({ media: 'print' });
  await expect(popup.locator('html')).toHaveAttribute('dir', 'rtl');
  await expect(popup.locator('html')).toHaveAttribute('lang', 'ar');
  await popup.evaluate(async () => { await document.fonts.ready; });
  const pdf = await popup.pdf({ preferCSSPageSize: true, path });
  const text = execFileSync('pdftotext', ['-layout', '-', '-'], { input: pdf, encoding: 'utf8' });
  // Poppler inserts bidirectional layout controls and column padding.
  return text.normalize('NFKC').replace(/[\u061c\u200e\u200f\u202a-\u202e\u2066-\u2069]/g, '').replace(/\s+/g, ' ');
}

test('G8 maintenance cards and printed memos display Arabic enum labels', async ({ page }, testInfo) => {
  await openFieldHome(page);
  await page.getByRole('button', { name: 'التشغيل والصيانة', exact: true }).click();
  await page.getByRole('button', { name: 'أوامر الصيانة', exact: true }).click();
  await expect(page.getByText('أولوية متوسطة')).toBeVisible();
  const popupPromise = page.waitForEvent('popup');
  await page.evaluate(() => {
    const open = window.open.bind(window);
    window.open = (...args) => {
      const popup = open(...args);
      if (popup) popup.print = () => {};
      return popup;
    };
  });
  await page.getByRole('button', { name: 'مذكرة صيانة' }).click();
  const popup = await popupPromise;
  await expect(popup.getByRole('row', { name: /النوع.*تصحيحي/ })).toBeVisible();
  await expect(popup.getByRole('row', { name: /الأولوية.*متوسطة/ })).toBeVisible();
  await expect(popup.getByText('مشرف التشغيل والصيانة', { exact: true })).toBeVisible();
  await expect(popup.locator('body')).not.toContainText(/corrective|medium/);
  const text = await extractArabicPdf(popup, testInfo.outputPath('work-order-memo-rtl.pdf'));
  expect.soft(text).toContain('مذكرة أمر صيانة ميداني');
  expect.soft(containsArabicVariant(text, workOrder.description)).toBe(true);
  expect.soft(text).toContain('مشرف التشغيل والصيانة');
  expect.soft(text).toContain(workOrder.work_order_number);
  expect.soft(text).not.toMatch(/corrective|medium/);
  await popup.close();
});


test('G8 platform administrator can inspect projects without entering operational screens', async ({ page }) => {
  await page.addInitScript(value => {
    localStorage.setItem('sb-test-auth-token', JSON.stringify(value));
  }, session);
  await routeFieldApi(page, undefined, 'platform_admin');
  await page.goto('/');
  await expect(page.getByRole('heading', { name: 'إدارة المشاريع', exact: true })).toBeVisible();
  await expect(page.getByRole('button', { name: 'الإعدادات', exact: true })).toBeVisible();
  for (const name of ['لوحة القيادة', 'الفوترة والتحصيل', 'إنتاج المياه', 'التشغيل والصيانة', 'قراءة العدادات', 'مستخدمو المشروع']) {
    await expect(page.getByRole('button', { name, exact: true })).toHaveCount(0);
  }
});

test('G8 dashboard uses the operational report balance instead of the invoice sample', async ({ page }) => {
  await openFieldHome(page);
  const balance = page.getByText('الرصيد المستحق الحالي', { exact: true }).locator('..');
  await expect(balance).toContainText(new Intl.NumberFormat('en-US', { minimumFractionDigits: 0, maximumFractionDigits: 0 }).format(1284.5));
  await expect(page.getByText('INV-001')).toBeVisible();
});

test('G8 reports distinguish overlapping interruptions and display theoretical coverage', async ({ page }) => {
  await openFieldHome(page);
  await page.getByRole('button', { name: 'التقارير والتحليلات', exact: true }).click();
  await expect(page.getByText('الانقطاعات التي بدأت خلال الفترة', { exact: true })).toBeVisible();
  await expect(page.getByRole('heading', { name: 'الانقطاعات النشطة أو المتداخلة مع الفترة' })).toBeVisible();
  await expect(page.getByText('التغطية النظرية للانقطاعات التي بدأت خلال الفترة')).toBeVisible();
  await expect(page.getByRole('row', { name: /INT-001/ })).toBeVisible();
});


test('G8 dashboard and reports suppress unsynchronized gaps and separate gross and net billings', async ({ page }) => {
  await openFieldHome(page);
  for (const destination of ['لوحة القيادة', 'التقارير والتحليلات']) {
    await page.getByRole('button', { name: destination, exact: true }).click();
    const activeRoute = page.locator('nav button[aria-current="page"]');
    await expect(activeRoute).toHaveCount(1);
    await expect(activeRoute).toHaveText(destination);
    await expect(page.getByText(/تعذرت المقارنة لعدم تزامن أيام قياس الإنتاج والاستهلاك/)).toBeVisible();
    await expect(page.getByText('إجمالي الفواتير شاملاً المتأخرات', { exact: true }).locator('..')).toContainText('1,800');
    await expect(page.getByText('صافي الاستحقاقات الجديدة للفترة', { exact: true }).locator('..')).toContainText('1,250');
  }
});


test('G8 records a calibrated tank height and displays the governed history', async ({ page }) => {
  await openFieldHome(page);
  await page.getByRole('button', { name: 'البنية التحتية', exact: true }).click();
  await page.getByRole('button', { name: /الخزانات/ }).click();
  await page.getByRole('button', { name: 'سجل قياسات الخزان' }).click();
  await expect(page.getByText(/40 م³ ·/)).toBeVisible();
  await page.getByLabel('طريقة القياس').selectOption('height');
  await page.getByLabel('قيمة القياس').fill('2');
  await page.getByLabel('وقت القياس المحلي').fill('2026-12-04T19:00');
  const request = page.waitForRequest(req => req.url().endsWith('/rpc/mizan_record_tank_level_reading'));
  await page.getByRole('button', { name: 'حفظ قياس الخزان' }).click();
  expect((await request).postDataJSON()).toMatchObject({
    p_project_id: project.id, p_tank_id: 'tank-pr-b', p_level_height_m: 2, p_volume_m3: null,
  });
});

test('G8 invoice print uses issuance identity and not the current customer projection', async ({ page }, testInfo) => {
  await openFieldHome(page);
  await page.route('https://test.supabase.co/rest/v1/invoices?*', route => route.fulfill({
    headers: { 'content-range': '0-0/1', 'access-control-expose-headers': 'content-range' },
    json: [{
    id: 'invoice-pr-b', customer_id: 'customer-pr-b', project_id: project.id, invoice_number: 'HIST-001', issue_date: '2026-12-04T10:00:00Z',
    due_date: '2027-01-03', billing_period_start: '2026-11-04', billing_period_end: '2026-12-04',
    customers: { name_ar: 'اسم المشترك الحالي' }, status: 'unpaid', previous_balance: 5, total_amount: 10,
    grand_total: 15, amount_paid: 0, balance: 15, fixed_fee: 1, consumption_fee: 9, consumption_m3: 10, billing_days: 30,
    print_identity_snapshot: {
      issuer_snapshot: { authority: 'الهيئة وقت الإصدار', project: 'المشروع وقت الإصدار' },
      customer_snapshot: { name: 'المشترك وقت الإصدار', number: 'C-HIST', classification: 'residential', household_members: 3 },
      meter_snapshot: { operational_number: 'M-HIST', physical_serial: 'SERIAL-HIST' },
      tariff_snapshot: [{
        tariff_name: 'التعرفة وقت الإصدار', tariff_version: 2,
        start_date: '2026-11-04', end_date: '2026-12-03', included_m3: 4, base_price_per_m3: 1,
        base_fee: 4, tiered_fee: 5, fixed_fee: 1,
        tier_lines: [{ from_m3: 4, to_m3: null, quantity_m3: 5, price_per_m3: 1, amount: 5 }],
      }],
      due_date: '2027-01-03',
    },
  }] }));
  await page.evaluate(() => {
    const open = window.open.bind(window);
    window.open = (...args) => {
      const popup = open(...args);
      if (popup) popup.print = () => {};
      return popup;
    };
  });
  await page.getByRole('button', { name: 'الفوترة والتحصيل', exact: true }).click();
  await expect(page.getByText('اسم المشترك الحالي')).toBeVisible();
  const opened = page.waitForEvent('popup');
  await page.getByRole('button', { name: 'طباعة / PDF' }).click();
  const printed = await opened;
  await expect(printed.getByText('المشترك وقت الإصدار')).toBeVisible();
  await expect(printed.getByText('اسم المشترك الحالي')).toHaveCount(0);
  await expect(printed.getByText('SERIAL-HIST')).toBeVisible();
  await expect(printed.getByText('القيمة قبل التقريب (ر.ي)')).toBeVisible();
  const text = await extractArabicPdf(printed, testInfo.outputPath('invoice-rtl.pdf'));
  expect.soft(containsArabicVariant(text, 'فاتورة استهلاك مياه')).toBe(true);
  expect.soft(containsArabicVariant(text, 'المشترك وقت الإصدار')).toBe(true);
  expect.soft(text).toContain('إجمالي الفاتورة');
  expect.soft(text).toContain('SERIAL-HIST');
  expect.soft(text).not.toContain('اسم المشترك الحالي');
  await printed.close();
});


test('Wave 2 unifies the five infrastructure tabs and removes standalone production', async ({ page }) => {
  await openFieldHome(page);
  const navigation = page.getByRole('navigation');
  await expect(navigation.getByRole('button', { name: 'إنتاج المياه', exact: true })).toHaveCount(0);
  await navigation.getByRole('button', { name: 'البنية التحتية', exact: true }).click();
  for (const label of ['الآبار', 'المضخات', 'الخزانات', 'عدادات الإنتاج والضخ', 'الأصول المساندة']) {
    await expect(page.getByRole('button', { name: new RegExp(label) })).toBeVisible();
  }
  await page.getByRole('button', { name: 'عدادات الإنتاج والضخ', exact: true }).click();
  await page.getByRole('button', { name: 'تسجيل عداد إنتاج', exact: true }).click();
  await expect(page.getByLabel('رقم عداد الإنتاج', { exact: true })).toHaveAttribute('readonly', '');
  await expect(page.getByLabel('تاريخ التركيب *', { exact: true })).toHaveAttribute('dir', 'ltr');
});

test('Wave 3 tariff tiers show contiguous ranges and Western digits', async ({ page }) => {
  await openFieldHome(page);
  await page.route('https://test.supabase.co/rest/v1/tariffs?*', route => route.fulfill({ json: [{
    id: 'wave3-tariff', name_ar: 'تعرفة الاختبار', customer_type: 'residential', is_active: true,
  }] }));
  await page.route('https://test.supabase.co/rest/v1/tariff_tiers?*', route => route.fulfill({ json: [{
    id: 'wave3-open-tier', tariff_id: 'wave3-tariff', from_m3: 0, to_m3: null, price_per_m3: 80,
  }] }));
  await page.getByRole('button', { name: 'الفوترة والتحصيل', exact: true }).click();
  await page.getByRole('button', { name: 'التعريفات' }).click();
  await expect(page.getByText('أكثر من 0 م³')).toBeVisible();
  await page.getByRole('button', { name: 'تعرفة جديدة' }).click();
  for (const heading of ['من (م³)', 'إلى (م³)', 'السعر (ر.ي/م³)']) {
    await expect(page.getByText(heading, { exact: true })).toBeVisible();
  }
  const add = page.getByRole('button', { name: 'شريحة', exact: true });
  const end = page.getByLabel('إلى (م³) - الشريحة 1', { exact: true });
  await expect(add).toBeDisabled();
  await end.fill('12.5');
  await add.click();
  const start = page.getByLabel('من (م³) - الشريحة 2', { exact: true });
  await expect(start).toHaveValue('12.5');
  await end.fill('15');
  await expect(start).toHaveValue('15');
  await expect(add).toBeDisabled();
});


test('Wave 4 operations receives exactly three sidebar destinations and no financial dashboard data', async ({ page }) => {
  const requests: string[] = [];
  page.on('request', request => requests.push(new URL(request.url()).pathname));
  await openFieldHome(page,'operations_maintenance');
  const nav = page.getByRole('navigation');
  await expect(nav.getByRole('button')).toHaveText(['لوحة القيادة','البنية التحتية','التشغيل والصيانة']);
  await nav.getByRole('button',{ name:'لوحة القيادة' }).click();
  await expect(page.getByRole('heading', { name: 'الإنتاج المقاس (P)', level: 2, exact: true })).toBeVisible();
  await expect(page.getByText('حالة الخزانات')).toBeVisible();
  await expect(page.getByText('أحدث الفواتير')).toHaveCount(0);
  expect(requests).not.toContain('/rest/v1/invoices');
  expect(requests).not.toContain('/rest/v1/payments');
  await nav.getByRole('button',{ name:'البنية التحتية' }).click();
  await page.getByRole('button',{name:/الأصول المساندة/}).click();
  await expect(page.getByRole('button',{name:/إضافة أصل/})).toHaveCount(0);
  await page.getByRole('button',{name:'قائمة المستخدم'}).click();
  await page.getByRole('button',{name:'الإعدادات',exact:true}).click();
  await expect(page.getByRole('button',{name:'معلومات الحساب'})).toBeVisible();
  await expect(page.getByRole('button',{name:'سجل التدقيق'})).toHaveCount(0);
  await expect(page.getByRole('button',{name:'حالة النظام'})).toHaveCount(0);
});


test('Wave 4 central governance compares only project rows and prints the scoped water balance', async ({page}) => {
  await openFieldHome(page,'central_governance');
  await expect(page.getByRole('heading',{name:'إدارة المشاريع'})).toBeVisible();
  await expect(page.getByRole('button',{name:'فتح مشروع تجريبي'})).toBeVisible();
  await page.getByRole('button',{name:'التقارير والتحليلات',exact:true}).click();
  await expect(page.getByText('استغلال الطاقة %')).toBeVisible();
  await page.getByRole('button',{name:'ميزان المياه (IWA)',exact:true}).click();
  const row = page.getByRole('row',{name:/مشروع تجريبي المسراخ/});
  await expect(row).toContainText('متطابقة');
  await expect(row.getByRole('cell',{name:'20',exact:true})).toBeVisible();
  await expect(page.getByRole('button',{name:'طباعة / PDF'})).toBeEnabled();
  await expect(row).toContainText('2026-12-15 13:00');
  const pdf = await page.pdf({ preferCSSPageSize: true });
  await expect(page.locator('#supervisory-print time')).toHaveAttribute('datetime', /T.*Z$/);
  expect(execFileSync('pdftotext', ['-layout', '-', '-'], { input: pdf, encoding: 'utf8' })).toContain('2026-12-15');
});

test('DEEP-T21/T22 governed coverage and provenance match UI, print and CSV',async ({page})=>{
  await openFieldHome(page);
  await page.getByRole('button',{name:'التقارير والتحليلات',exact:true}).click();
  await expect(page.getByText('تغطية القراءات',{exact:true}).locator('..')).toContainText('50%');
  await page.evaluate(()=>{
    const open=window.open.bind(window);
    window.open=(...args)=>{const popup=open(...args);if(popup)popup.print=()=>{};return popup;};
  });
  const popupPromise=page.waitForEvent('popup');
  await page.getByRole('button',{name:'PDF للفترة',exact:true}).click();
  const popup=await popupPromise;
  await expect(popup.locator('html')).toHaveAttribute('dir','rtl');
  await expect(popup.getByText('تغطية القراءات',{exact:true}).locator('..')).toContainText('50%');
  await expect(popup.locator('.meta').getByText('بيانات حية — ليست لقطة إغلاق معتمدة', { exact: true })).toBeVisible();
  await expect(popup.locator('div.footer')).toHaveText('تم إنشاء التقرير من MIZAN AI — بيانات حية — ليست لقطة إغلاق معتمدة');
  const css=await popup.locator('style').allTextContents();
  expect(css.join('')).toContain('table-header-group');
  expect(css.join('')).toContain('break-inside:avoid');
  await popup.close();
  const downloading=page.waitForEvent('download');
  await page.getByRole('button',{name:'تصدير تقرير جودة البيانات بصيغة CSV'}).click();
  const download=await downloading;
  const csv=await readFile((await download.path())!,'utf8');
  expect(csv).toContain('تغطية القراءات (%)');
  expect(csv).toContain('"50","بيانات حية — ليست لقطة إغلاق معتمدة"');
});

test('DEEP-T21/T22 Arabic maintenance PDF paginates without dropping rows or executing field text', async ({ page }, testInfo) => {
  await openFieldHome(page);
  const numbers = Array.from({ length: 125 }, (_, i) => 'WO' + String(i + 1000));
  const hostile = '<img src=x data-print-probe onerror="window.printProbe=true">';
  await page.route('**/rpc/mizan_governed_report', async route => {
    const { p_project_id, p_period_start, p_period_end } = route.request().postDataJSON();
    const orders = numbers.map(work_order_number => ({
      ...workOrder, work_order_number, assigned_to: 'فريق الصيانة',
      closed_at: p_period_start + 'T12:00:00+03:00',
    }));
    orders[0].assigned_to = hostile;
    await route.fulfill({ json: {
      project_id: p_project_id, report_source: 'closed', snapshot_version: 2,
      closure_id: 'DEEP-CLOSED-002', observed_at: '2026-12-15T10:00:00Z',
      period_start: p_period_start, period_end_exclusive: p_period_end, timezone: 'Asia/Aden',
      report_snapshot: {
        identity: { project_id: p_project_id, project_name: 'مشروع اختبار الطباعة' },
        operation: { project_id: p_project_id }, maintenance: { work_orders_closed: orders.length },
        details: { customers: 1, meters: 1, readingCount: 0, faultCount: 0, wellCount: 0, pumpCount: 0,
          assetCount: 0, invoices: [], faults: [], assets: [], interruptions: [], workOrders: orders },
      },
    } });
  });
  await page.evaluate(() => {
    const open = window.open.bind(window);
    window.open = (...args) => {
      const popup = open(...args);
      if (popup) popup.print = () => {};
      return popup;
    };
  });
  await page.getByRole('button', { name: 'التقارير والتحليلات', exact: true }).click();
  const opened = page.waitForEvent('popup');
  await page.getByRole('button', { name: /PDF.*الصيانة|الصيانة.*PDF/ }).click();
  const popup = await opened;
  await popup.emulateMedia({ media: 'print' });
  await expect(popup.locator('html')).toHaveAttribute('dir', 'rtl');
  await expect(popup.locator('html')).toHaveAttribute('lang', 'ar');
  await expect(popup.locator('.meta')).toContainText('DEEP-CLOSED-002');
  await expect(popup.locator('.meta')).toContainText('نتيجة دورة تشغيل مغلقة ومعتمدة (v2)');
  await expect(popup.locator('thead')).toHaveCSS('display', 'table-header-group');
  await expect(popup.locator('tbody tr')).toHaveCount(numbers.length);
  await expect(popup.getByText(hostile, { exact: true })).toBeVisible();
  await expect(popup.locator('[data-print-probe]')).toHaveCount(0);
  expect(await popup.evaluate(() => Reflect.has(window, 'printProbe'))).toBe(false);
  const pdf = await popup.pdf({ preferCSSPageSize: true, path: testInfo.outputPath('maintenance-rtl.pdf') });
  const text = execFileSync('pdftotext', ['-layout', '-', '-'], { input: pdf, encoding: 'utf8' });
  const pages = text.split('\f').filter(p => p.trim());
  expect(pages.length).toBeGreaterThan(1);
  expect(text.match(/WO\d{4}/g)).toEqual(numbers);
  for (const printPage of pages.filter(p => /WO\d{4}/.test(p))) {
    expect(printPage).toMatch(/[\u0600-\u06ff]/);
    const normalized = printPage.normalize('NFKC').replace(/[\u202a-\u202e]/g, '');
    expect(normalized).toContain('المسؤول');
    expect(normalized).toContain('رقم');
  }
  await popup.close();
});
