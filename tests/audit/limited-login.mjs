// Build with the local test URL, then run: node tests/audit/limited-login.mjs dist
// Cold sign-in only. Disable service workers to measure the entry route independently.
import assert from 'node:assert/strict';
import { resolve } from 'node:path';
import { chromium } from '@playwright/test';
import { preview } from 'vite';

const server = await preview({
  build: { outDir: resolve(process.argv[2] ?? 'dist') },
  preview: { host: '127.0.0.1', port: 4196, strictPort: true },
});
const origin = 'http://127.0.0.1:4196';
let browser;
try {
  browser = await chromium.launch();
  const samples = [];
  for (let i = 0; i < 3; i++) {
    const context = await browser.newContext({ viewport: { width: 360, height: 720 }, serviceWorkers: 'block' });
    await context.route('**/*', route => new URL(route.request().url()).origin === origin
      ? route.continue() : route.abort());
    const page = await context.newPage();
    const cdp = await context.newCDPSession(page);
    await cdp.send('Network.enable');
    await cdp.send('Network.emulateNetworkConditions', {
      offline: false, latency: 150, downloadThroughput: 128000, uploadThroughput: 64000,
    });
    await cdp.send('Emulation.setCPUThrottlingRate', { rate: 4 });
    await page.goto(origin, { waitUntil: 'commit' });
    await page.getByRole('button', { name: 'تسجيل الدخول', exact: true }).waitFor();
    const sample = await page.evaluate(() => {
      const scripts = performance.getEntriesByType('resource').filter(r => r.name.endsWith('.js'));
      return { loginMs: Math.round(performance.now()),
        jsBytes: scripts.reduce((n, r) => n + r.decodedBodySize, 0),
        assets: scripts.map(r => new URL(r.name).pathname) };
    });
    assert.ok(sample.jsBytes > 0);
    assert.ok(sample.assets.every(path => !/ReportsPage|ProjectsPage|CopilotPage|UsersPage/.test(path)));
    console.log(JSON.stringify(sample));
    samples.push(sample.loginMs);
    await context.close();
  }
  console.log('medianLoginMs=' + samples.sort((a, b) => a - b)[1]);
} finally {
  await browser?.close();
  await new Promise(resolve => server.httpServer.close(resolve));
}
