import { expect, test } from '@playwright/test';
import { mockProject, project } from '../../playwright.p0-21-reproduce.config';

test('F03: source attribution for missing, invalid and valid Copilot responses', async ({ page }) => {
  await mockProject(page, 'project_manager');
  const valid = {
    period_start: '2026-01-01', period_end: '2026-12-22', timezone: 'Asia/Aden',
    generated_at: '2026-12-22T08:00:00Z', sources: ['meter_readings'],
    water_balance_comparable: true, report_source: 'live', snapshot_version: null, closure_id: null,
  };
  const cases = [
    { mode: 'missing', answer: 'قراءات العداد 701', data_context: undefined },
    { mode: 'invalid', answer: 'قراءات العداد 702', data_context: { ...valid, sources: ['unknown'] } },
    { mode: 'wrong timezone', answer: 'قراءات العداد 704', data_context: { ...valid, timezone: 'UTC' } },
    { mode: 'valid', answer: 'قراءات العداد 703', data_context: valid },
  ];
  const requests: unknown[] = [];
  await page.route('https://test.supabase.co/functions/v1/mizan-copilot', route => {
    if (route.request().method() !== 'POST') return route.fallback();
    requests.push(route.request().postDataJSON());
    return route.fulfill({ json: cases[requests.length - 1] });
  });
  await page.goto('/');
  const main = page.locator('main');
  await expect(main.getByText('لوحة قيادة مشروع تجريبي')).toBeVisible();
  await page.getByRole('navigation').getByRole('button', { name: 'مساعد ميزان' }).click();
  const input = main.getByPlaceholder('اكتب سؤالك...');
  const sources = main.getByText(/^مصادر البيانات:/);
  for (const [i, item] of cases.entries()) {
    const question = 'كم عدد القراءات؟ ' + i;
    await input.fill(question);
    await input.press('Enter');
    await expect(main.getByText(question, { exact: true })).toBeVisible();
    await expect(input).toBeEnabled();
    expect(requests[i]).toEqual({ project_id: project.id, question });
    const answer = main.getByText(item.answer, { exact: true });
    const warnings = main.getByText(/تعذر التحقق من مصدر|المصدر غير متاح|مصدر الإجابة غير متوفر/);
    console.log('F03', JSON.stringify({ mode: item.mode, answer: await answer.isVisible(),
      source: await sources.isVisible(), warnings: await warnings.count() }));
    if (item.mode === 'valid') {
      await expect(answer).toBeVisible();
      await expect(sources).toContainText('سجلات قراءات العدادات');
      await expect(main).toContainText('من 2026-01-01 إلى 2026-12-22 بتوقيت عدن');
      await expect(main).not.toContainText('Asia/Aden');
    } else {
      await expect(sources).toHaveCount(0);
      await expect(answer).toHaveCount(0);
      await expect(warnings).toHaveCount(i + 1);
      await expect(main.getByRole('alert').last()).toContainText('تعذر التحقق من مصدر الإجابة');
    }
  }
});
