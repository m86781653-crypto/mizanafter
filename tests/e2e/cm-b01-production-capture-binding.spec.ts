import { expect, test, type Page } from '@playwright/test';
import { createServer, type ViteDevServer } from 'vite';

declare global {
  interface Window {
    selectCaptureProject: (id: string) => void;
    pendingCaptureOcr: Array<{ meter: string; finish: (value: number) => void }>;
  }
}

let server: ViteDevServer;
test.use({ serviceWorkers: 'block' });
test.beforeAll(async () => {
  server = await createServer({
    server: { host: '127.0.0.1', port: 0, hmr: false },
    define: {
      'import.meta.env.VITE_SUPABASE_URL': JSON.stringify('https://test.supabase.co'),
      'import.meta.env.VITE_SUPABASE_ANON_KEY': JSON.stringify('cm-b01-test-key'),
    },
    plugins: [{
      name: 'production-capture-test',
      enforce: 'pre',
      transform(_code, id) {
        if (id.endsWith('/src/App.tsx')) {
          return "export { WaterProductionPage as default } from './pages/WaterProductionPage';";
        }
        if (id.endsWith('/src/context/AuthContext.tsx')) {
          return "export const useAuth = () => ({ profile: { role: 'operations_maintenance' }, user: { id: 'capture-test-owner' } });";
        }
        if (id.endsWith('/src/context/ProjectContext.tsx')) {
          return `
            import { useSyncExternalStore } from 'react';
            let project = { id: 'p1', name_ar: 'مشروع الاختبار الأول' };
            const listeners = new Set();
            window.selectCaptureProject = (id) => {
              project = { id, name_ar: id };
              for (const listener of listeners) listener();
            };
            const subscribe = (listener) => {
              listeners.add(listener);
              return () => listeners.delete(listener);
            };
            const getProject = () => project;
            export const useProject = () => ({ currentProject: useSyncExternalStore(subscribe, getProject) });
          `;
        }
        if (id.endsWith('/src/lib/meter-ocr.ts')) {
          return `
            window.pendingCaptureOcr = [];
            export const recognizeMeterImage = (_file, options) => new Promise(resolve => {
              const meter = options.knownMeterNumber;
              window.pendingCaptureOcr.push({
                meter,
                finish: (value) => resolve({
                  readingValue: value,
                  readingAmbiguous: false,
                  detectedMeterSerialNumber: meter,
                  readingConfidence: 93,
                }),
              });
            });
          `;
        }
      },
    }],
  });
  await server.listen();
});
test.afterAll(async () => { await server?.close(); });

async function mount(page: Page, running = false) {
  const origin = new URL(server.resolvedUrls!.local[0]).origin;
  await page.addInitScript(() => {
    Object.defineProperty(navigator.mediaDevices, 'getUserMedia', {
      value: () => Promise.reject(new DOMException('Use test image input', 'NotAllowedError')),
    });
  });
  await page.route('**/*', route => {
    const request = route.request();
    const url = new URL(request.url());
    if (url.origin === origin) return route.continue();
    if (url.origin !== 'https://test.supabase.co' || request.method() !== 'GET') return route.abort();
    const projectId = url.searchParams.get('project_id')?.slice(3);
    if (url.pathname.endsWith('/water_production_meters')) {
      return route.fulfill({ json: ['A', 'B'].map(id => ({
        id, project_id: projectId, meter_number: id, serial_number: 'SERIAL-' + id,
        well_id: 'well', pump_id: 'pump', initial_reading: 0, status: 'active', unit: 'm3',
      })) });
    }
    if (url.pathname.endsWith('/pump_operation_cycles') && running) {
      return route.fulfill({ json: [{
        id: 'cycle', production_meter_id: 'A', pump_id: 'pump',
        started_at: '2026-12-22T10:00:00Z', stopped_at: null, production_m3: null, status: 'running',
      }] });
    }
    return route.fulfill({ json: [] });
  });
  await page.goto(origin);
  await expect(page.getByTestId('water-production-readiness')).toHaveAttribute('data-readiness', 'ready');
}

const preview = (page: Page) => page.getByRole('img', { name: 'معاينة صورة العداد' });
const reading = (page: Page) => page.getByRole('textbox');
const retake = (page: Page) => page.getByRole('button', { name: 'إعادة الالتقاط' });

async function capture(page: Page, expectedMeters: string[]) {
  await page.getByTestId('meter-camera-mounted').locator('input[type=file]')
    .setInputFiles('tests/fixtures/production-meter-start.png');
  await expect(preview(page)).toBeVisible();
  await expect.poll(() => page.evaluate(() => window.pendingCaptureOcr?.map(call => call.meter)))
    .toEqual(expectedMeters);
}

async function finishOcr(page: Page, index: number, value: number) {
  await page.evaluate(async ({ index, value }) => {
    window.pendingCaptureOcr[index].finish(value);
    // Let the resolved OCR continuation and the resulting React render complete.
    await new Promise<void>(resolve => requestAnimationFrame(() => requestAnimationFrame(() => resolve())));
  }, { index, value });
}

test('CM-T01 meter and project changes invalidate the photo, reading and pending OCR', async ({ page }) => {
  await mount(page);
  const meter = page.getByRole('combobox');
  const submit = page.getByRole('button', { name: 'بدء دورة التشغيل', exact: true });
  await expect(meter).toHaveValue('A');
  await capture(page, ['SERIAL-A']);
  await finishOcr(page, 0, 1000);
  await expect(reading(page)).toHaveValue('1000');
  await expect(submit).toBeEnabled();

  await meter.selectOption('B');
  await expect(preview(page)).toHaveCount(0);
  await expect(reading(page)).toHaveValue('');
  await expect(submit).toBeDisabled();
  await reading(page).fill('1000');
  await expect(submit).toBeDisabled();

  await capture(page, ['SERIAL-A', 'SERIAL-B']);
  await page.evaluate(() => window.selectCaptureProject('p2'));
  await expect(page.getByText('p2 · توثيق الإنتاج من عداد المضخة')).toBeVisible();
  await expect(page.getByTestId('water-production-readiness')).toHaveAttribute('data-readiness', 'ready');
  await meter.selectOption('B');
  await finishOcr(page, 1, 2000);
  await expect(preview(page)).toHaveCount(0);
  await expect(reading(page)).toHaveValue('');
  await expect(submit).toBeDisabled();
});

test('CM-T02 retaking a stop photo invalidates OCR before it can overwrite the replacement', async ({ page }) => {
  await mount(page, true);
  const submit = page.getByRole('button', { name: 'تسجيل إيقاف المضخة وحساب الإنتاج' });
  await capture(page, ['SERIAL-A']);
  await expect(page.getByText('جارٍ استخراج القراءة...')).toBeVisible();
  await retake(page).click();
  await expect(preview(page)).toHaveCount(0);
  await expect(reading(page)).toHaveValue('');
  await expect(page.getByText('جارٍ استخراج القراءة...')).toHaveCount(0);
  await expect(submit).toBeDisabled();
  await finishOcr(page, 0, 999);
  await expect(reading(page)).toHaveValue('');
  await expect(preview(page)).toHaveCount(0);
  await expect(submit).toBeDisabled();

  await capture(page, ['SERIAL-A', 'SERIAL-A']);
  await retake(page).click();
  await capture(page, ['SERIAL-A', 'SERIAL-A', 'SERIAL-A']);
  await finishOcr(page, 2, 1125);
  await expect(reading(page)).toHaveValue('1125');
  const replacement = await preview(page).getAttribute('src');
  await finishOcr(page, 1, 1000);
  await expect(reading(page)).toHaveValue('1125');
  await expect(preview(page)).toHaveAttribute('src', replacement!);
  await expect(submit).toBeEnabled();

  await retake(page).click();
  await expect(reading(page)).toHaveValue('');
  await expect(submit).toBeDisabled();
});
