// app/paper.js: a paper drawn from the server's blocks, one zip that any computer opens, and the public page of plans.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync, writeFileSync, mkdtempSync } from 'node:fs';
import { execFileSync } from 'node:child_process';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { unzip } from '../doc-read.js';
import { PLANNING } from './planning-fixtures.js';

const esc = s => String(s ?? '').replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;').replace(/"/g, '&quot;');
const src = readFileSync(new URL('../paper.js', import.meta.url), 'utf8').replace(/^import .*$/gm, '');
globalThis.__paper = { esc, day: String, main: () => ({}), toast: (...a) => globalThis.__said.push(a), rpc: async (fn, p) => globalThis.__rpc(fn, p), sb: { storage: { from: () => ({ download: async p => globalThis.__file(p) }) } } };
globalThis.__said = [];
const P = await import('data:text/javascript,' + encodeURIComponent('const { main, esc, rpc, sb, day, toast } = globalThis.__paper;\n' + src));

test('a paper keeps its order, names its facts and runs no markup from a plan', () => {
  const html = P.paper([{ k: 'h1', x: 'Plan <b>' }, { k: 'facts', x: [['Measure', 'a & b']] }, { k: 'list', x: ['<img src=x onerror=alert(1)>'] }, { k: 'note', x: 'n' }, { k: 'script', x: 'p' }]);
  assert.equal(html, '<h1>Plan &lt;b&gt;</h1><table class="pp-facts"><tbody><tr><th scope="row">Measure</th><td>a &amp; b</td></tr></tbody></table><ul><li>&lt;img src=x onerror=alert(1)&gt;</li></ul><p class="pp-note">n</p><p>p</p>');
});
test('the demo plan prints whole, and in public it shows no name', () => {
  const staff = P.paper(PLANNING.pf_plan_paper.blocks), seen = P.paper(PLANNING.public_plans.plan.blocks);
  for (const h of [staff, seen]) { assert.equal((h.match(/<h1>/g) || []).length, 1); assert.match(h, /<h2>Goal 1\. /); assert.match(h, /<h4>Strategy 1\.1\.1</); assert.doesNotMatch(h, /undefined|null|\bcompliant\b/i); }
  assert.match(staff, /Fingerprint/); assert.match(staff, /Action steps on the day this was printed/);
  assert.doesNotMatch(seen, /Action steps|Approved by|Imani Brooks/);
});
test('the zip opens with its names, sizes and checksums right', async () => {
  const te = new TextEncoder(), files = [{ name: 'A/00 list.html', bytes: te.encode('<p>hi</p>') }, { name: 'A/01 Folletos y reunión.txt', bytes: te.encode('año') }, { name: 'A/empty.txt', bytes: new Uint8Array(0) }, { name: 'A/big.bin', bytes: new Uint8Array(70000).map((_, i) => i * 7) }];
  const b = new Uint8Array(await P.zip(files, new Date(2026, 11, 23, 14, 5, 8)).arrayBuffer()), z = unzip(b);
  assert.deepEqual(z.names, files.map(f => f.name));
  for (const f of files) assert.deepEqual(await z.part(f.name), f.bytes);
  assert.equal(P.crc32(te.encode('123456789')), 0xCBF43926);
  const at = join(mkdtempSync(join(tmpdir(), 'k12-zip-')), 't.zip'); writeFileSync(at, b);
  let py; try { py = execFileSync('python3', ['-c', 'import sys,zipfile; z=zipfile.ZipFile(sys.argv[1]); print(z.testzip(), z.infolist()[0].date_time)', at], { encoding: 'utf8' }); } catch (e) { if (e.code === 'ENOENT') return; throw e; }
  assert.equal(py.trim(), 'None (2026, 12, 23, 14, 5, 8)');
});
test('one download: a missing file and a changed one are said in the list, never skipped quietly', async () => {
  const good = new TextEncoder().encode('minutes'), sha = async b => [...new Uint8Array(await crypto.subtle.digest('SHA-256', b))].map(x => x.toString(16).padStart(2, '0')).join('');
  let blob, name; globalThis.document = { createElement: () => ({ set href(v) { }, get href() { return 'blob:1'; }, set download(v) { name = v; }, click() { } }) };
  const was = URL.createObjectURL; URL.createObjectURL = b => { blob = b; return 'blob:1'; };
  globalThis.__rpc = async () => ({ allowed: true, title: 'Requirement list', name: 'Title I 2026-27', blocks: [{ k: 'h1', x: 'Title I' }], files: [
    { name: '01 Meeting/01 Minutes.txt', document: 'a', path: 'o/a', sha256: await sha(good) }, { name: '02 Policy/01 Minutes.txt', document: 'a', path: 'o/a', sha256: await sha(good) },
    { name: '02 Policy/02 Changed.txt', document: 'b', path: 'o/b', sha256: 'f'.repeat(64) }, { name: '03 Notice/01 Sample.pdf', document: 'c', path: null, sha256: '0'.repeat(64) }, { name: '03 Notice/02 Gone.pdf', document: 'd', path: 'o/d', sha256: '1'.repeat(64) }] });
  let asked = 0; globalThis.__file = async p => { asked++; return p === 'o/d' ? { data: null, error: { message: 'not found' } } : { data: new Blob([p === 'o/a' ? good : 'other']), error: null }; };
  const r = await P.downloadPackage('g', null); URL.createObjectURL = was;
  const z = unzip(new Uint8Array(await blob.arrayBuffer()));
  assert.equal(name, 'Title I 2026-27.zip'); assert.equal(asked, 3, 'a file that answers two requirements is fetched once');
  assert.deepEqual(z.names, ['Title I 2026-27/00 Requirement list.html', 'Title I 2026-27/01 Meeting/01 Minutes.txt', 'Title I 2026-27/02 Policy/01 Minutes.txt', 'Title I 2026-27/02 Policy/02 Changed.txt']);
  const list = new TextDecoder().decode(await z.part('Title I 2026-27/00 Requirement list.html'));
  assert.match(list, /Files to look at/); assert.match(list, /02 Changed\.txt: what is stored does not match its fingerprint/); assert.match(list, /01 Sample\.pdf: no file is stored for it/); assert.match(list, /02 Gone\.pdf: it could not be opened/);
  assert.equal(r.files, 3); assert.match(globalThis.__said.at(-1)[0], /3 need a look/);
});
test('the public page lists plans, opens one, and says so when one is gone', async () => {
  let html; const shell = (_, inner) => { html = inner; }; globalThis.document = { querySelector: () => null };
  globalThis.__rpc = async (fn, p) => { assert.equal(fn, 'public_plans'); return { ...PLANNING.public_plans, plan: p.p_plan === 'x' ? null : p.p_plan ? PLANNING.public_plans.plan : null }; };
  await P.plansPortal({ slug: 'demo', district: 'Demo ISD' }, null, shell); assert.match(html, /href="#\/d\/demo\/plans\/plan\/[0-9a-f-]{36}"/);
  await P.plansPortal({ slug: 'demo', district: 'Demo ISD' }, 'y', shell); assert.match(html, /<h2>Goal 1\. /); assert.match(html, /The plan's fingerprint is [0-9a-f]{64}/);
  await P.plansPortal({ slug: 'demo', district: 'Demo ISD' }, 'x', shell); assert.match(html, /This plan isn't on the page/);
});
