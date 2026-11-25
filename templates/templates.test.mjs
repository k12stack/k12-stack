// Run: node --test templates/*.test.mjs
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync, readdirSync } from 'node:fs';
import { join, dirname } from 'node:path';
import { fileURLToPath } from 'node:url';

const here = dirname(fileURLToPath(import.meta.url));
const spec = JSON.parse(readFileSync(join(here, 'import-spec.json'), 'utf8'));
// Import kinds are added by migrations (0008 for Core, later ones for each stack's own kinds)
const migrations = join(here, '..', 'supabase', 'migrations');
const migration = readdirSync(migrations).filter(f => f.endsWith('.sql')).sort().map(f => readFileSync(join(migrations, f), 'utf8')).join('\n');

test('every kind has a CSV template whose header matches the spec', () => {
  const files = readdirSync(join(here, 'csv')).filter(f => f.endsWith('.csv')).sort();
  assert.deepEqual(files, spec.map(k => k.kind + '.csv').sort());
  for (const k of spec) {
    const header = readFileSync(join(here, 'csv', k.kind + '.csv'), 'utf8').split(/\r?\n/)[0];
    assert.equal(header, k.columns.map(c => c.name).join(','), k.kind);
  }
});

test('the database knows every kind in the spec', () => {
  for (const k of spec) assert.ok(migration.includes(`('${k.kind}', `), `import_kinds is missing ${k.kind}`);
});

test('every kind has at least one required column and help text for the reader', () => {
  for (const k of spec) {
    assert.ok(k.columns.some(c => c.required), k.kind);
    assert.ok(k.description.length > 20, k.kind);
  }
});
