import { expect, test } from '@playwright/test';
import { mockProject, project } from '../../playwright.p0-21-reproduce.config';

const labels = ['قراءات مستخرجة من الصور', 'قراءات غير اعتيادية', 'قراءات آلية تحتاج تحققاً'];

test('F02: isolate unavailable meter counts from confirmed empty results', async ({ page }) => {
  await mockProject(page, 'tenant_manager');
  let failed = -1;
  let counts = [9, 1, 2];
  const seen = new Map<number, number>();
  await page.route('https://test.supabase.co/rest/v1/meter_readings**', route => {
    if (route.request().method() !== 'HEAD') return route.fallback();
    const params = new URL(route.request().url()).searchParams;
    if (params.get('project_id') !== 'eq.' + project.id) return route.abort();
    const i = params.has('anomaly_flag') ? 1 : params.has('ai_confidence') || params.has('or') ? 2 : 0;
    seen.set(i, i === failed ? 500 : 200);
    if (i === failed) return route.fulfill({ status: 500, json: { message: 'Isolated failure' } });
    return route.fulfill({ headers: {
      'content-range': '*/' + counts[i], 'access-control-expose-headers': 'content-range',
    } });
  });
  const main = page.locator('main');
  const panel = (i: number) => main.getByText(labels[i], { exact: true }).locator('..');
  const signal = main.getByText(/لا توجد إشارة حرجة/);
  const load = async () => {
    seen.clear();
    await page.goto('/');
    await expect(main.getByRole('heading', { name: 'متابعة جودة القراءات ودعم القرار' })).toBeVisible();
    await expect(main.getByRole('status').filter({ hasText: 'جارٍ تحميل' })).toHaveCount(0);
    expect(labels.map((_, i) => seen.get(i))).toEqual(labels.map((_, i) => i === failed ? 500 : 200));
    await expect(main).not.toContainText('Isolated failure');
  };
  await load();
  for (const [i, value] of counts.entries()) await expect(panel(i)).toContainText(String(value));
  counts = [0, 0, 0];
  await load();
  for (const i of counts.keys()) await expect(panel(i).getByText('0', { exact: true })).toBeVisible();
  await expect(signal).toBeVisible();
  console.log('F02 baseline=[9,1,2] empty=[0,0,0] emptyAllClear=true');

  for (const i of counts.keys()) {
    failed = i;
    await load();
    for (const j of counts.keys()) {
      if (i !== j) await expect(panel(j).getByText('0', { exact: true })).toBeVisible();
    }
    const result = {
      indicator: labels[i], http: seen.get(i),
      zero: await panel(i).getByText('0', { exact: true }).isVisible(),
      error: await panel(i).getByRole('alert').isVisible(),
      allClear: await signal.isVisible(),
    };
    console.log('F02', JSON.stringify(result));
    expect(result).toMatchObject({ http: 500, zero: false, error: true, allClear: false });
    await expect(panel(i).getByText('—', { exact: true })).toBeVisible();
    await expect(panel(i).getByRole('alert')).toContainText('تعذر تحميل ' + labels[i]);
    await expect(main.getByText(/تعذر تقييم جميع مؤشرات القراءات/)).toBeVisible();

    failed = -1;
    seen.clear();
    await panel(i).getByRole('button', { name: 'إعادة المحاولة' }).click();
    await expect(panel(i).getByText('0', { exact: true })).toBeVisible();
    await expect(signal).toBeVisible();
    expect([...seen]).toEqual([[i, 200]]);
  }
});
