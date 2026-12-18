import assert from 'node:assert/strict';
import { readFileSync, readdirSync } from 'node:fs';
import { join, relative } from 'node:path';
import { fileURLToPath } from 'node:url';
import { test } from 'node:test';

const src = new URL('../../src/', import.meta.url);
const read = file => readFileSync(new URL(file, src), 'utf8');
const comment = /^\s*(?:\/\/|\/\*|\*)/;
const code = file => read(file).split(/\r?\n/).filter(line => !comment.test(line)).join('\n');

const patterns = {
  'font-family:': /\bfont-family\s*:/i,
  'font:': /\bfont\s*:/i,
  'fontFamily:': /\bfontFamily\s*:/,
  '<style>': /<style\b/i,
  "createElement('style')": /\bcreateElement\s*\(\s*(['"])style\1\s*\)/,
  'style={{': /\bstyle\s*=\s*\{\s*\{/,
  '.style.font': /\.style\.font\b/,
  '.style.fontFamily': /\.style\.fontFamily\b/,
  '.cssText': /\.cssText\b/,
  'window.open(': /\bwindow\.open\s*\(/,
  '<iframe': /<iframe\b/i,
};

test('TICKET-12 inventories font, style and document contexts under src/', t => {
  const files = readdirSync(src, { recursive: true, withFileTypes: true })
    .filter(entry => entry.isFile())
    .map(entry => relative(fileURLToPath(src), join(entry.parentPath, entry.name)))
    .sort();
  const hits = new Map(Object.keys(patterns).map(name => [name, []]));
  const skipped = [];
  for (const file of files) {
    read(file).split(/\r?\n/).forEach((line, i) => {
      for (const [name, pattern] of Object.entries(patterns)) {
        if (!pattern.test(line)) continue;
        const location = 'src/' + file + ':' + (i + 1);
        if (comment.test(line)) skipped.push(location + ' ' + name + ' ' + line.trim());
        else hits.get(name).push(location);
      }
    });
  }
  t.diagnostic('Source files scanned: ' + files.length);
  for (const [name, lines] of hits) {
    t.diagnostic(name + ' [' + lines.length + '] ' + (lines.join(', ') || 'none'));
  }
  t.diagnostic('Skipped comment matches: ' + skipped.length);
  for (const line of skipped) t.diagnostic(line);
  assert.ok(files.length > 0, 'No source files scanned');
});

test('TICKET-11 html font-family matches ARABIC_FONT_STACK in order', () => {
  const match = code('lib/fonts.ts').match(/ARABIC_FONT_STACK\s*=\s*\[(.*?)\]/s);
  assert.ok(match, 'Cannot extract ARABIC_FONT_STACK from src/lib/fonts.ts');
  const quoted = /(['"])(.*?)\1/g;
  const stack = Array.from(match[1].matchAll(quoted), item => item[2]);
  assert.ok(stack.length && stack.every(Boolean), 'Expected non-empty quoted font names');
  assert.match(match[1].replace(quoted, ''), /^[,\s]*$/, 'Unexpected font stack expression');

  const htmlRules = code('index.css').matchAll(/^\s*html\s*\{([^{}]*)\}/gm);
  const families = Array.from(htmlRules).flatMap(rule =>
    Array.from(rule[1].matchAll(/\bfont-family\s*:\s*([^;]+)/gi), m => m[1].trim())
  );
  const expected = stack.map(name => name.includes(' ') ? "'" + name + "'" : name).join(', ');
  assert.deepEqual(families, [expected], 'Keep src/index.css html in sync with src/lib/fonts.ts');
});

for (const template of ['report', 'invoice', 'maintenance']) {
  const file = 'lib/' + template + '-print.ts';
  test('TICKET-12 src/' + file + ' uses the shared stack in its body style', () => {
    const source = code(file);
    const reference = /\bARABIC_FONT_STACK(?:_CSS)?\b/;
    assert.match(source, reference);
    const declaration = template === 'report'
      ? /\bbody\s*\{[^{}]*?\bfont-family:\s*([^;\r\n]+)/
      : /\bbody\s*\{[^{}]*?\bfont:12px[ \t]+([^;\r\n]+)/;
    const match = source.match(declaration);
    assert.ok(match, file + ' requires ' + (template === 'report' ? 'font-family:' : 'font:12px'));
    assert.match(match[1], /\$\{[^}\r\n]*\bARABIC_FONT_STACK(?:_CSS)?\b[^}\r\n]*\}/, file + ' must use the shared stack in the same declaration');
  });
}
