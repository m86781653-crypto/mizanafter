const CACHE = 'mizan-offline-v7';
const APP_SHELL = ['/', '/index.html'];

const OCR_ASSETS = {
  '/mizan-ocr/core/tesseract-core.wasm.js': 'https://cdn.jsdelivr.net/npm/tesseract.js-core@7.0.0/tesseract-core.wasm.js',
  '/mizan-ocr/core/tesseract-core-simd.wasm.js': 'https://cdn.jsdelivr.net/npm/tesseract.js-core@7.0.0/tesseract-core-simd.wasm.js',
  '/mizan-ocr/tesseract.min.js': 'https://cdn.jsdelivr.net/npm/tesseract.js@7.0.0/dist/tesseract.min.js',
  '/mizan-ocr/worker.min.js': 'https://cdn.jsdelivr.net/npm/tesseract.js@7.0.0/dist/worker.min.js',
  '/mizan-ocr/core/tesseract-core-lstm.wasm.js': 'https://cdn.jsdelivr.net/npm/tesseract.js-core@7.0.0/tesseract-core-lstm.wasm.js',
  '/mizan-ocr/core/tesseract-core-lstm.wasm': 'https://cdn.jsdelivr.net/npm/tesseract.js-core@7.0.0/tesseract-core-lstm.wasm',
  '/mizan-ocr/core/tesseract-core-simd-lstm.wasm.js': 'https://cdn.jsdelivr.net/npm/tesseract.js-core@7.0.0/tesseract-core-simd-lstm.wasm.js',
  '/mizan-ocr/core/tesseract-core-simd-lstm.wasm': 'https://cdn.jsdelivr.net/npm/tesseract.js-core@7.0.0/tesseract-core-simd-lstm.wasm',
  '/mizan-ocr/core/tesseract-core-relaxedsimd-lstm.wasm.js': 'https://cdn.jsdelivr.net/npm/tesseract.js-core@7.0.0/tesseract-core-relaxedsimd-lstm.wasm.js',
  '/mizan-ocr/core/tesseract-core-relaxedsimd-lstm.wasm': 'https://cdn.jsdelivr.net/npm/tesseract.js-core@7.0.0/tesseract-core-relaxedsimd-lstm.wasm',
  '/mizan-ocr/lang/eng.traineddata.gz': 'https://cdn.jsdelivr.net/npm/@tesseract.js-data/eng@1.0.0/4.0.0_best_int/eng.traineddata.gz',
  '/mizan-ocr/lang/ara.traineddata.gz': 'https://cdn.jsdelivr.net/npm/@tesseract.js-data/ara@1.0.0/4.0.0_best_int/ara.traineddata.gz',
};

async function cacheOcrAssets(cache) {
  // Bound concurrent Wasm/language downloads on constrained connections.
  // Installation still requires every pinned asset. Never publish a partial cache.
  const entries = Object.entries(OCR_ASSETS).values();
  // Stop scheduling assets on the first error. Wait for the other worker
  // before rejecting install so no cache writes outlive the event.
  let failed = false;
  let failure;
  async function download() {
    try {
      for (const [localPath, remoteUrl] of entries) {
        if (failed) return;
        const response = await fetch(remoteUrl, { mode: 'cors', cache: 'no-cache' });
        if (failed) return;
        if (!response.ok) throw new Error('OCR_OFFLINE_ASSETS_INCOMPLETE');
        await cache.put(new Request(new URL(localPath, self.location.origin)), response);
      }
    } catch (error) {
      if (!failed) failure = error;
      failed = true;
    }
  }
  await Promise.all([download(), download()]);
  if (failed) throw failure;
}

self.addEventListener('install', (event) => {
  event.waitUntil(
    caches.open(CACHE)
      .then(async (cache) => {
        await cache.addAll(APP_SHELL);
        await cacheOcrAssets(cache);
      })
      .then(() => self.skipWaiting()),
  );
});

self.addEventListener('activate', (event) => {
  event.waitUntil(
    caches.keys()
      .then((keys) => Promise.all(keys.filter((key) => /^mizan-offline-v\d+$/.test(key) && key !== CACHE).map((key) => caches.delete(key))))
      .then(() => self.clients.claim()),
  );
});

self.addEventListener('fetch', (event) => {
  if (event.request.method !== 'GET') return;

  const url = new URL(event.request.url);

  if (url.origin === self.location.origin) {
    const isNavigation = event.request.mode === 'navigate' || event.request.destination === 'document';

    if (isNavigation) {
      const cacheKey = '/index.html';
      const online = fetch(event.request);
      const canRefreshShell = !url.search && APP_SHELL.includes(url.pathname);
      if (canRefreshShell) {
        // Keep the worker alive through the write without delaying the response.
        event.waitUntil(online.then(async (response) => {
          if (response.status !== 200 || response.redirected ||
              !/^text\/html(?:\s*;|$)/i.test(response.headers.get('content-type') ?? '')) return;
          const copy = response.clone();
          const cache = await caches.open(CACHE);
          await cache.put(cacheKey, copy);
        }).catch(() => {
          // Retain the previous shell if the network or cache write fails.
        }));
      }
      event.respondWith(online.catch(async (error) => {
        const cache = await caches.open(CACHE);
        const shell = await cache.match(cacheKey);
        if (!shell) throw error;
        return shell;
      }));
      return;
    }

    event.respondWith(
      caches.match(event.request).then((cached) => cached || fetch(event.request))
    );
    return;
  }

  // Keep the first-load CDN request working while the app is installing,
  // then serve the pinned OCR runtime from the offline cache.
  if (url.origin === 'https://cdn.jsdelivr.net') {
    event.respondWith(
      caches.match(event.request).then((cached) => cached || fetch(event.request))
    );
  }
});
