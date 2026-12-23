import { expect, test, type Page } from '@playwright/test';
import { createServer, type ViteDevServer } from 'vite';

declare global {
  interface Window {
    subscriberOcr: Array<{ serial: string; resolve: (value: number) => void }>;
    subscriberGps: Array<{ success: PositionCallback; error: PositionErrorCallback }>;
    changeSubscriberScope: (id: string) => void;
  }
}

let server: ViteDevServer;
test.use({ serviceWorkers: 'block' });
test.beforeAll(async () => {
  server = await createServer({
    server: { host: '127.0.0.1', port: 0, hmr: false },
    define: {
      'import.meta.env.VITE_SUPABASE_URL': JSON.stringify('https://test.supabase.co'),
      'import.meta.env.VITE_SUPABASE_ANON_KEY': JSON.stringify('cm-b02-test-key'),
    },
    plugins: [{
      name: 'subscriber-capture-test',
      enforce: 'pre',
      transform(_code, id) {
        if (id.endsWith('/src/App.tsx')) {
          return "export { ReadingsPage as default } from './pages/ReadingsPage';";
        }
        if (id.endsWith('/src/context/ProjectContext.tsx')) {
          return `
            const currentProject = { id: 'subscriber-p1', name_ar: 'مشروع الاختبار' };
            export const useProject = () => ({ currentProject });
          `;
        }
        if (id.endsWith('/src/context/AuthContext.tsx')) {
          return `
            import { useSyncExternalStore } from 'react';
            const listeners = new Set();
            const profile = { role: 'meter_reader' };
            let user = { id: 'subscriber-u1' };
            const subscribe = (listener) => {
              listeners.add(listener);
              return () => listeners.delete(listener);
            };
            window.changeSubscriberScope = (id) => {
              user = { id };
              for (const listener of listeners) listener();
            };
            export const useAuth = () => ({
              user: useSyncExternalStore(subscribe, () => user), profile, loading: false,
            });
          `;
        }
        if (id.endsWith('/src/lib/meter-ocr.ts')) {
          return `
            export const recognizeMeterImage = (_file, { knownMeterNumber: serial }) => new Promise(resolve => {
              window.subscriberOcr.push({
                serial,
                resolve: (value) => resolve({
                  readingValue: value,
                  readingAmbiguous: false,
                  readingConfidence: 93,
                  meterNumberMatch: serial,
                  detectedMeterSerialNumber: serial,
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

async function mount(page: Page) {
  const origin = new URL(server.resolvedUrls!.local[0]).origin;
  await page.addInitScript(() => {
    const now = Math.floor(Date.now() / 1000);
    const user = { id: 'subscriber-u1', role: 'authenticated', aud: 'authenticated' };
    localStorage.setItem('sb-test-auth-token', JSON.stringify({
      user, access_token: 'local-test-token', refresh_token: 'local-test-refresh',
      token_type: 'bearer', expires_in: 3600, expires_at: now + 3600,
    }));
    window.subscriberOcr = [];
    window.subscriberGps = [];
    Object.defineProperty(navigator.geolocation, 'getCurrentPosition', {
      value: (success: PositionCallback, error: PositionErrorCallback) => window.subscriberGps.push({ success, error }),
    });
    Object.defineProperty(navigator.mediaDevices, 'getUserMedia', {
      value: () => Promise.reject(new DOMException('Use the test image', 'NotAllowedError')),
    });
  });
  await page.route('**/*', route => {
    const request = route.request();
    const url = new URL(request.url());
    if (url.origin === origin) return route.continue();
    if (url.origin !== 'https://test.supabase.co' || request.method() !== 'GET') return route.abort();
    if (url.pathname === '/rest/v1/meters') {
      return route.fulfill({ json: ['ألف', 'باء'].map((name, index) => ({
        id: 'meter-' + index, meter_number: 'M-' + index, serial_number: 'SERIAL-' + index,
        project_id: 'subscriber-p1', customer_id: 'customer-' + index, last_reading: 0,
        customers: { name_ar: 'مشترك ' + name, phone: '' },
      })) });
    }
    if (url.pathname === '/rest/v1/meter_readings') return route.fulfill({ json: [] });
    return route.abort();
  });
  await page.goto(origin);
  await chooseMeter(page, 'مشترك ألف');
}

async function chooseMeter(page: Page, name: string) {
  await page.getByPlaceholder(/ابحث باسم المشترك/).fill(name);
  await page.getByRole('button', { name: new RegExp(name) }).click();
}

const preview = (page: Page) => page.getByRole('img', { name: 'معاينة صورة العداد' });
const value = (page: Page) => page.getByLabel('القراءة الحالية', { exact: true });
const save = (page: Page) => page.getByRole('button', { name: 'حفظ القراءة', exact: true });
const retake = (page: Page) => page.getByRole('button', { name: 'إعادة الالتقاط' });

async function takePhoto(page: Page, count: number, serial = 'SERIAL-0') {
  await page.locator('input[type=file]').setInputFiles('tests/fixtures/production-meter-start.png');
  await expect(preview(page)).toBeVisible();
  await expect.poll(() => page.evaluate(() => ({
    ocr: window.subscriberOcr.length, gps: window.subscriberGps.length, serial: window.subscriberOcr.at(-1)?.serial,
  }))).toEqual({ ocr: count, gps: count, serial });
}

async function finishOcr(page: Page, index: number, reading: number) {
  await page.evaluate(async ({ index, reading }) => {
    window.subscriberOcr[index].resolve(reading);
    await new Promise<void>(resolve => requestAnimationFrame(() => requestAnimationFrame(() => resolve())));
  }, { index, reading });
}

async function deliverGps(page: Page, index: number) {
  await page.evaluate(async index => {
    window.subscriberGps[index].success({
      coords: { latitude: 12.8, longitude: 45.0, accuracy: 8, altitude: null, altitudeAccuracy: null, heading: null, speed: null },
      timestamp: Date.now(),
    } as GeolocationPosition);
    await new Promise<void>(resolve => requestAnimationFrame(() => requestAnimationFrame(() => resolve())));
  }, index);
}

async function queuedReadings(page: Page) {
  return page.evaluate(async (modulePath) => (await import(modulePath)).getPendingReadings(), '/src/lib/mirrorSync.ts');
}

test('CM-T02 subscriber OCR ignores cleared, replaced, and previous-user captures', async ({ page }) => {
  await mount(page);
  await takePhoto(page, 1);
  await retake(page).click();
  await finishOcr(page, 0, 111);
  await expect(preview(page)).toHaveCount(0);
  await expect(value(page)).toHaveValue('');
  await expect(save(page)).toBeDisabled();

  await takePhoto(page, 2);
  await chooseMeter(page, 'مشترك باء');
  await expect(preview(page)).toHaveCount(0);
  await takePhoto(page, 3, 'SERIAL-1');
  await finishOcr(page, 2, 222);
  await finishOcr(page, 1, 111);
  await expect(value(page)).toHaveValue('222');
  await expect(save(page)).toBeEnabled();

  await retake(page).click();
  await takePhoto(page, 4, 'SERIAL-1');
  await page.evaluate(() => window.changeSubscriberScope('subscriber-u2'));
  await expect(preview(page)).toHaveCount(0);
  await chooseMeter(page, 'مشترك باء');
  await finishOcr(page, 3, 333);
  await expect(value(page)).toHaveValue('');
  await expect(save(page)).toBeDisabled();
});

test('CM-T03 clears old coordinates, ignores late GPS, and saves a capture without location', async ({ page, context }) => {
  await mount(page);
  await takePhoto(page, 1);
  await deliverGps(page, 0);
  await retake(page).click();
  await takePhoto(page, 2);
  await retake(page).click();
  await takePhoto(page, 3);
  await page.evaluate(() => window.subscriberGps[2].error({
    code: 1, message: 'Permission denied', PERMISSION_DENIED: 1, POSITION_UNAVAILABLE: 2, TIMEOUT: 3,
  }));
  await deliverGps(page, 1);
  await finishOcr(page, 2, 123);
  await context.setOffline(true);
  await save(page).click();
  await expect.poll(() => queuedReadings(page)).toMatchObject([{
    meterId: 'meter-0', projectId: 'subscriber-p1', ownerUserId: 'subscriber-u1',
    current: 123, latitude: null, longitude: null, accuracy: null, hasPhoto: true, status: 'pending',
  }]);
  await expect(preview(page)).toHaveCount(0);
});

test('CMP-11 rejects a blank reading before it can be coerced to an OCR value of zero', async ({ page, context }) => {
  await mount(page);
  await takePhoto(page, 1);
  await finishOcr(page, 0, 0);
  await expect(value(page)).toHaveValue('0');
  await expect(save(page)).toBeEnabled();
  await value(page).fill('');
  await expect(save(page)).toBeDisabled();
  await value(page).fill('   ');
  await context.setOffline(true);
  await save(page).click();
  await expect(page.getByText('القراءة الحالية غير صحيحة.', { exact: true })).toBeVisible();
  expect(await queuedReadings(page)).toEqual([]);
});
