// The source pack rule (docs/knowledge-base/business-finance-sources/README.md): a legal or state fact is
// verified by reading a supplied file, not by searching for it.
import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync, existsSync } from 'node:fs';
import { SOURCES } from '../../app/sources.js';

const PACK = 'docs/knowledge-base/business-finance-sources';
const READ_LIVE_UNTIL = '2026-12-01';   // sources verified up to this day were read at the primary source directly
const rows = readFileSync(`${PACK}/SOURCES.md`, 'utf8').split('\n').filter(l => l.startsWith('| ') && !/^\| (Id|---)/.test(l))
  .map(l => l.split('|').map(c => c.trim())).map(c => ({ ids: c[1].split(',').map(x => x.trim()), status: c[4] }));
const ids = rows.flatMap(r => r.ids);

test('a source verified after the source pack began names a file that exists', () => {
  for (const [key, s] of Object.entries(SOURCES)) {
    if (!/^\d{4}-\d{2}-\d{2}$/.test(s.verified || '') || s.verified <= READ_LIVE_UNTIL) continue;
    assert.ok(s.file, `${key} is marked verified ${s.verified} and names no file`);
    assert.ok(s.file.startsWith('docs/knowledge-base/') && existsSync(s.file), `${key}: ${s.file} is not in the knowledge base`);
  }
});

test('a document marked supplied is in its folder with a SOURCE.md', () => {
  for (const r of rows) {
    if (r.status === 'not supplied') continue;
    assert.match(r.status, /^\d{4}-\d{2}-\d{2}$/, `${r.ids.join(', ')}: status is a date or "not supplied"`);
    const folder = `${PACK}/${r.ids.join(', ')}`;
    assert.ok(existsSync(`${folder}/SOURCE.md`), `${folder}/SOURCE.md is missing`);
  }
});

test('every source the work order names is a row in SOURCES.md', () => {
  const order = readFileSync('docs/work-orders/2026-12-01-business-and-finance.md', 'utf8');
  const named = new Set([...order.matchAll(/\*\*SOURCE:\*\*([^.\n]*)/g)].flatMap(m => [...m[1].matchAll(/`([^`]+)\/`/g)].map(x => x[1])));
  assert.ok(named.size > 10, 'the work order names its sources');
  for (const n of named) assert.ok(n.split(',').every(x => ids.includes(x.trim())), `${n} is not in SOURCES.md`);
});
