// Today is the day where the person is (0611). In the evening in Texas it is already tomorrow in London, which is what toISOString gives.
import test from 'node:test';
import assert from 'node:assert/strict';
import { readdirSync, readFileSync } from 'node:fs';
import { execFileSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';

const app = fileURLToPath(new URL('..', import.meta.url));
const at = (zone, iso) => execFileSync(process.execPath, ['--input-type=module', '-e',
  `const R = Date; globalThis.Date = class extends R { constructor(...a) { super(...(a.length ? a : ['${iso}'])); } };
   const { todayIso } = await import('file://${app}today.js'); console.log(todayIso(), todayIso(1), todayIso(-31));`], { env: { ...process.env, TZ: zone }, encoding: 'utf8' }).trim();

test('7:30 PM on December 31 in Texas is still December 31', () => {
  assert.equal(at('America/Chicago', '2027-01-01T01:30:00Z'), '2026-12-31 2027-01-01 2026-11-30');
  assert.equal(at('America/Denver', '2027-01-01T06:30:00Z'), '2026-12-31 2027-01-01 2026-11-30');
});
test('no screen asks London for today', () => {
  const files = readdirSync(app, { recursive: true }).filter(f => f.endsWith('.js') && !/^(vendor|tests|node_modules)/.test(f));
  assert.deepEqual(files.filter(f => /new Date\(\)\.toISOString\(\)\.slice\(0, ?10\)|new Date\(Date\.now\(\)[^)]*\)\.toISOString\(\)\.slice\(0, ?10\)/.test(readFileSync(app + f, 'utf8'))), []);
});
