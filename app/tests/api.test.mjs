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

// The arguments too: a call that names one the function doesn't take is answered 404, as New envelope was from Dec 10 to 22, 2026.
const takes = {};   // a function kept in two forms takes the names of both
for (const s of [...surface.anon, ...surface.authenticated])
  (takes[s.split('(')[0]] ??= new Set()), [...s.slice(s.indexOf('(')).matchAll(/[(,] ?([a-z][a-z0-9_]*) /g)].forEach(m => takes[s.split('(')[0]].add(m[1]));
/** The names given at the top level of the object literal that starts at `at`; null if it can't be read. */
function given(src, at) {
  const names = []; let depth = 0, quote = null, fresh = true;
  for (let i = at; i < src.length; i++) {
    const c = src[i];
    if (quote) { if (c === '\\') i++; else if (c === quote) quote = null; continue; }
    if (depth === 1 && fresh && /\S/.test(c) && c !== '}') {
      const m = src.slice(i).match(/^(?:([A-Za-z_$][\w$]*)\s*[:,}]|\.\.\.)/); fresh = false;
      if (m?.[1]) names.push(m[1]);
    }
    if (c === "'" || c === '"' || c === '`') quote = c;
    else if ('{[('.includes(c)) depth++;
    else if ('}])'.includes(c)) { if (!--depth) return names; }
    if (depth === 1 && (c === ',' || (c === '{' && i === at))) fresh = true;
  }
  return null;
}

test('every rpc() and act() in the app names arguments the function takes', () => {
  const wrong = [], WHOLE = { cleanliness_walks: 'params, built by its callers as p_ arguments' };
  let read = 0;
  for (const f of files) { const src = readFileSync(new URL(f, root), 'utf8');
    for (const m of src.matchAll(/\b(?:rpc|act)\(\s*'([a-z_0-9]+)'\s*,\s*(?=(\{)|([A-Za-z_$][\w$]*)\s*[,)])/g)) {
      if (m[3]) { if (!WHOLE[m[1]] && !['undefined', 'null'].includes(m[3])) wrong.push(`${m[1]}(${m[3]}): name its arguments (${f})`); continue; }
      const names = given(src, m.index + m[0].length); read++;
      for (const n of names ?? ['?']) if (takes[m[1]] && !takes[m[1]].has(n)) wrong.push(`${m[1]} has no ${n} (${f})`);
    } }
  assert.ok(read > 500, `read ${read} calls`);
  assert.deepEqual(wrong, []);
});
