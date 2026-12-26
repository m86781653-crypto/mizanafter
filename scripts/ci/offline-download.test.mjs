import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import test from 'node:test';
import { runInNewContext } from 'node:vm';

const source = readFileSync('public/mizan-offline.js', 'utf8');

for (const fault of ['http', 'network', 'quota', 'none']) {
  test(`OCR installation with ${fault} fault`, async () => {
    let install, completion, published = false;
    let attemptedWrites = 0, requests = 0, writes = 0, active = 0, peak = 0;
    const cache = {
      async addAll() {},
      async put() {
        if (fault === 'quota' && ++attemptedWrites === 1) throw new Error('quota');
        writes++;
        active--;
      },
    };
    const assetCount = runInNewContext(source + '\nObject.keys(OCR_ASSETS).length', {
      URL, Request,
      self: {
        location: { origin: 'https://fixture.invalid' },
        addEventListener(type, handler) { if (type === 'install') install = handler; },
        skipWaiting() { published = true; },
      },
      caches: { open: async () => cache },
      async fetch() {
        peak = Math.max(peak, ++active);
        const first = ++requests === 1;
        if (first && fault === 'network') throw new Error('network');
        return { ok: !(first && fault === 'http') };
      },
    });
    install({ waitUntil(job) { completion = job; } });
    if (fault === 'none') await completion;
    else await assert.rejects(completion, fault === 'http' ? /OCR_OFFLINE_ASSETS_INCOMPLETE/ : new RegExp(fault));
    // Drain both workers, including any detached work after a rejection.
    await new Promise(resolve => setImmediate(resolve));
    console.log({ fault, requests, writes, peak, published });
    assert.equal(published, fault === 'none');
    assert.equal(requests, fault === 'none' ? assetCount : 2);
    assert.ok(peak <= 2);
    if (published) assert.equal(writes, assetCount);
  });
}

test('navigation keeps a valid canonical shell across server and storage failures', async () => {
  let onFetch;
  const html = body => new Response(body, { headers: { 'Content-Type': 'text/html; charset=utf-8' } });
  let shell = html('installed shell');
  let onlineResponse, denyCacheWrite = false;
  const cache = {
    async put(key, response) {
      assert.equal(key, '/index.html');
      if (denyCacheWrite) throw new Error('quota');
      shell = response;
    },
    async match() { return shell.clone(); },
  };
  runInNewContext(source, {
    URL, Request, Response,
    self: {
      location: { origin: 'https://fixture.invalid' },
      addEventListener(type, handler) { if (type === 'fetch') onFetch = handler; },
    },
    caches: { open: async () => cache, match: cache.match },
    async fetch() {
      if (!onlineResponse) throw new Error('offline');
      return onlineResponse;
    },
  });
  async function navigate(path, response) {
    onlineResponse = response;
    let result;
    const lifetime = [];
    onFetch({
      request: { method: 'GET', mode: 'navigate', url: 'https://fixture.invalid' + path },
      respondWith(promise) { result = promise; },
      waitUntil(promise) { lifetime.push(promise); },
    });
    const received = await result;
    const body = await received.text();
    await Promise.all(lifetime);
    return [received.status, body];
  }

  assert.deepEqual(await navigate('/', html('updated shell')), [200, 'updated shell']);
  assert.deepEqual(await navigate('/missing', html('other document')), [200, 'other document']);
  assert.deepEqual(await navigate('/?transient=1', html('query-specific document')), [200, 'query-specific document']);
  assert.deepEqual(await navigate('/index.html', new Response('upstream failure', { status: 503 })), [503, 'upstream failure']);
  assert.deepEqual(await navigate('/', new Response('invalid shell MIME')), [200, 'invalid shell MIME']);
  assert.deepEqual(await navigate('/'), [200, 'updated shell']);
  denyCacheWrite = true;
  assert.deepEqual(await navigate('/', html('online shell')), [200, 'online shell']);
  assert.deepEqual(await navigate('/'), [200, 'updated shell']);
});
