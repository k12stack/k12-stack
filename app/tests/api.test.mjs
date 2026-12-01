// Every server function the app calls is one a browser may run (work order 2026-12-01, task 12).
// core/tests/api_surface.json is the reviewed list (scripts/api-surface.mjs); core/tests/api_surface.test.sql
// checks the database grants match it.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync, readdirSync } from 'node:fs';

const root = new URL('../../', import.meta.url);
const surface = JSON.parse(readFileSync(new URL('core/tests/api_surface.json', root), 'utf8'));
const may = new Set([...surface.anon, ...surface.authenticated].map(s => s.split('(')[0]));
const files = ['app/', 'app/pages/'].flatMap(d => readdirSync(new URL(d, root)).filter(f => f.endsWith('.js')).map(f => d + f));

test('every rpc() and act() in the app names a function a browser may run', () => {
  const missing = [];
  for (const f of files) for (const m of readFileSync(new URL(f, root), 'utf8').matchAll(/\b(?:rpc|act)\(\s*'([a-z_0-9]+)'/g))
    if (!may.has(m[1])) missing.push(`${m[1]} (${f})`);
  assert.deepEqual([...new Set(missing)], [], 'called by the app but not executable by anon or authenticated');
});
