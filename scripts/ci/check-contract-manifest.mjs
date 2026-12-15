// Run after npm ci, using the repository lockfile's js-yaml parser.
import { readFileSync, readdirSync, writeFileSync } from 'node:fs';
import { strict as assert } from 'node:assert';
import yaml from 'js-yaml';

const read = path => readFileSync(path, 'utf8');
const manifest = 'docs/g8/CANONICAL_TEST_MANIFEST.md';
const files = readdirSync('supabase/tests', { recursive: true }).filter(f => f.endsWith('.test.sql')).sort();
const historical = '067_a3_rls_policy_catalog_contract.test.sql';
const compatibility = '068_a3_rls_compatibility_contract.test.sql';
const active = files.filter(f => f !== historical);
assert(files.includes(historical) && active.includes(compatibility), 'The protected A3 pair is required');

const workflow = name => yaml.load(read('.github/workflows/' + name + '.yml')).jobs;
const jobs = workflow('database-contract');
const ready = "always() && steps.local_supabase.outcome == 'success'";
const core = [];
for (const step of jobs['postgres-contract'].steps) {
  if (!step.run?.includes('supabase test db ')) continue;
  const match = step.run.match(/^bash scripts\/ci\/record-check\.sh pgtap supabase test db supabase\/tests\/([\w.-]+\.test\.sql)$/);
  assert(match && (!step.if || step.if === ready), 'Unexpected contract command or condition: ' + step.name);
  core.push(match[1]);
}
assert.deepEqual(core.sort(), active, 'Each active file must have exactly one required core step');
const independent = Object.values(workflow('a3-rls-independent-contract')).flatMap(job => job.steps);
assert(independent.some(step => step.run === 'supabase test db supabase/tests/' + compatibility &&
  step.if === ready), 'Independent 068 gate missing');
assert(jobs['g8-production-baseline'].steps.some(step =>
  step.run?.includes('pgtap-baseline bash "$repository/scripts/ci/test-g8-production-baseline.sh"')),
  'Missing G8 replay step');
const replay = read('scripts/ci/test-g8-production-baseline.sh');
const baseline = replay.match(/^contracts=\(\n([^)]*)\n\)$/m)[1].trim().split(/\s+/).map(name => name + '.test.sql');
assert(baseline.length && new Set(baseline).size === baseline.length && baseline.every(f => active.includes(f)),
  'Unknown or duplicate baseline contract');

const rows = files.map(file => {
  const lanes = [file === historical ? 'Historical 067' : 'Core'];
  if (baseline.includes(file)) lanes.push('G8');
  if (file === compatibility) lanes.push('Independent A3');
  return '| `' + file + '` | ' + lanes.join(' + ') + ' |';
});
assert(active.includes('089_wp_sec_01_security_hardening_contract.test.sql'), 'Missing WP-SEC-01 contract');
assert(active.includes('090_wp_closure_and_baseline_contract.test.sql'), 'Missing closure and baseline contract');
assert(active.includes('091_wp_metrics_offline_and_acceptance_contract.test.sql'), 'Missing final acceptance contract');
const security = read('supabase/tests/089_wp_sec_01_security_hardening_contract.test.sql');
const dependencies = [...security.matchAll(/'(private\.[^']+)'::regprocedure/g)].map(match => match[1]);
assert.equal(dependencies.length, 15, 'DEC-RM-10 is a closed list');
assert.equal(new Set(dependencies).size, 15, 'Duplicate private dependency');
const gaps = Array.from({ length: 93 }, (_, i) => String(i + 1).padStart(3, '0'))
  .filter(id => !files.some(file => file.startsWith(id + '_')));
const content = [
  '# Canonical test manifest — WP-ACCEPTANCE-01A / WP-SYNC-01 / WP-SEC-01 / WP-CLOSURE-01 / WP-BASELINE-01 / WP-METRICS-01 / WP-OFFLINE-01 / WP-ACCEPTANCE-01',
  '',
  'Run `node scripts/ci/check-contract-manifest.mjs` after `npm ci`. Use `--write` to regenerate after review.',
  'Each full filename identifies a separate contract under `supabase/tests/`, including repeated numbers and the unnumbered ACL suite.',
  'Inventory 001–093 contains ' + files.length + ' files, with ' + active.length + ' active core contracts.',
  'No matching numbered file exists for ' + gaps.join(', ') + '. These gaps carry no PASS result.',
  '',
  '## Execution paths',
  '',
  '- **Core** runs in `.github/workflows/database-contract.yml` → `postgres-contract` via `supabase test db supabase/tests/<filename>`. The runtime interruption fixture provisions the project used by 066 numbering.',
  '- **G8** also runs in `database-contract.yml` → `g8-production-baseline` via `scripts/ci/test-g8-production-baseline.sh` after the historical checks and successor replay.',
  '- **Independent A3** also runs in `.github/workflows/a3-rls-independent-contract.yml`.',
  '- **Historical 067** remains protected and unchanged. Run `supabase test db supabase/tests/067_a3_rls_policy_catalog_contract.test.sql` for historical diagnostics. The active replacement is `068_a3_rls_compatibility_contract.test.sql`. Preserve historical failures separately from the active gate.',
  '',
  '## DEC-RM-09 — interruption evidence cleanup',
  '',
  'Keep `mizan-interruption-evidence-cleanup` disabled in production. Do not deploy, enable, schedule or invoke it in production. The local `supabase functions serve` integration in `postgres-contract` is isolated. A new owner decision is required to change this exception.',
  '',
  '## DEC-RM-10 — BLK-05 closed by owner decision',
  '',
  'WP-SEC-01 is closed (100%). Contracts 022, 068 and 089 preserve exactly these 15 authenticated helper signatures for RLS and its existing invoker dependencies. No direct frontend calls to private functions. No additional private grants to application roles. See [local definer inventory](WP_SEC_01_DEFINER_AUDIT.md).',
  '',
  ...dependencies.map(signature => '- `' + signature + '`'),
  '',
  '## Contract inventory',
  '',
  '| File under `supabase/tests/` | Required execution path or protected status |',
  '|---|---|',
  ...rows, '',
].join('\n');
if (process.argv[2] === '--write') writeFileSync(manifest, content);
else assert.equal(read(manifest), content, 'Canonical manifest drift');
console.log(`Verified ${files.length} contracts: ${active.length} core, ${baseline.length} G8, independent 068 and historical 067.`);
