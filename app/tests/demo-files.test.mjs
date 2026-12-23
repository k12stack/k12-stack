// The demo takes our made-up files only (0548, app/demo-files.js).
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync, readdirSync, existsSync } from 'node:fs';
import { createHash } from 'node:crypto';
import { fits, called } from '../demo-files.js';

const root = new URL('../../', import.meta.url), read = p => readFileSync(new URL(p, root));
const files = readdirSync(new URL('app/samples/', root)).filter(f => !f.startsWith('.')).sort();
const js = (d = 'app/', out = []) => { for (const e of readdirSync(new URL(d, root), { withFileTypes: true })) { if (['vendor', 'tests', 'samples'].includes(e.name)) continue; if (e.isDirectory()) js(d + e.name + '/', out); else if (e.name.endsWith('.js')) out.push(d + e.name); } return out; };

test('the server knows every made-up paper by its fingerprint, and no other', () => {
  // A new paper needs a line in a new migration: insert into made_up_files
  const known = {};
  for (const m of readdirSync(new URL('supabase/migrations/', root)).filter(f => f >= '0548')) for (const [, sha, f] of String(read('supabase/migrations/' + m)).matchAll(/\('([0-9a-f]{64})', '([^']+)'\)/g)) known[f] = sha;
  assert.deepEqual(known, Object.fromEntries(files.map(f => [f, createHash('sha256').update(read('app/samples/' + f)).digest('hex')])));
});
test('only what is read on the device and never sent keeps its own file box', () => {
  const local = js().filter(f => /data-local\b/.test(String(read(f))) && f !== 'app/demo-files.js');
  assert.deepEqual(local.sort(), ['app/pages/governance-recordings.js', 'app/setup.js', 'app/sign.js']);
  assert.match(String(read('app/setup.js')), /\$\{practice \? 'data-local' : ''\}/);
});
test('files are stored through the one client the guard stands in front of', () => {
  for (const f of js()) { const s = String(read(f)); assert.ok(!/\/storage\/v1\//.test(s), f); if (f !== 'app/oauth-consent.js' && f !== 'app/ui.js') assert.ok(!/createClient\(/.test(s), f); }
  assert.match(String(read('app/ui.js')), /demo-files\.js'\)\.then\(m => m\.guard\(sb, \(\) => visitor\)\)/);
});
test('a file box offers the papers it would take, the ones made for it first', () => {
  assert.deepEqual(fits(files, '.csv'), []);
  assert.ok(fits(files, 'image/*').every(f => /\.(jpg|png)$/.test(f)));
  assert.equal(fits(files, '.pdf')[0], 'sample-contract.pdf');
  assert.equal(called('sample-invoice.pdf'), 'Invoice (PDF)');
  assert.equal(called('a-101-2.pdf'), 'Drawing A-101, sheet 2 (PDF)');
});
