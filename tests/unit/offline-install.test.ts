/// <reference types="vitest/globals" />
import ts from 'typescript';
import { readFileSync } from 'node:fs';
import { runInNewContext } from 'node:vm';

type InstallListener = (event: { waitUntil(job: Promise<void>): void }) => void;

async function install(failure: boolean) {
  const handlers: Record<string, InstallListener> = {};
  let active = 0, peak = 0, published = false;
  const saved = new Set<string>();
  const cache = { addAll: async () => {}, put: async (request: Request) => {
    await new Promise(resolve => setTimeout(resolve, 1));
    saved.add(request.url);
    active--;
  } };
  runInNewContext(readFileSync('public/mizan-offline.js','utf8'), {
    Request, URL,
    self: { location: { origin: 'https://fixture.invalid' },
      addEventListener: (event: string, fn: InstallListener) => { handlers[event] = fn; },
      skipWaiting: () => { published = true; } },
    caches: { open: async () => cache },
    fetch: async (url: string) => {
      peak = Math.max(peak, ++active);
      return { ok: !(failure && url.endsWith('worker.min.js')) };
    },
  });
  let completion: Promise<void> | undefined;
  handlers.install({waitUntil(job: Promise<void>) { completion = job; }});
  if (failure) await expect(completion).rejects.toThrow('OCR_OFFLINE_ASSETS_INCOMPLETE');
  else await completion;
  return { peak, saved, published };
}
test('P1-09 OCR installation bounds in-flight downloads including cache writes', async () => {
  const {peak,saved,published} = await install(false);
  expect(peak).toBeLessThanOrEqual(2);
  const queue = readFileSync('src/lib/mrxOfflineQueue.ts','utf8');
  // Only the readiness manifest contains files. Worker configuration also contains directories.
  const source = ts.createSourceFile('queue.ts', queue, ts.ScriptTarget.Latest);
  const manifest = source.statements.filter(ts.isVariableStatement)
    .flatMap(stmt => [...stmt.declarationList.declarations])
    .find(d => ts.isIdentifier(d.name) && d.name.text === 'OCR_RUNTIME_PATHS')?.initializer;
  if (!manifest || !ts.isArrayLiteralExpression(manifest)) throw new Error('Missing OCR runtime manifest');
  const paths = manifest.elements.map(element => {
    if (!ts.isStringLiteral(element)) throw new Error('Expected a literal OCR asset');
    return new URL(element.text, 'https://fixture.invalid').href;
  });
  expect(paths.length).toBeGreaterThan(0);
  expect(saved).toEqual(new Set(paths));
  expect(published).toBe(true);
});
test('P1-09 refuses activation after an incomplete OCR download', async () => {
  expect((await install(true)).published).toBe(false);
});
