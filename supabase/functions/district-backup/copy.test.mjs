// node --test supabase/functions/district-backup/copy.test.mjs
// A full copy (0368) with a pretend database and storage, and real keys: one sealed file for each table, a manifest that
// says what is in it and never a value, opened again by scripts/copy-open.mjs; and only its receiver gets a link.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { execFileSync } from 'node:child_process';
import { mkdtempSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { makeKeyPair } from '../_shared/backupcrypto.js';
import { processBackup, prune, runAll } from './backup.js';
import { exportCopy, downloadCopy } from './copy.js';
import { openCopy, readTar, linesToCsv } from '../../../scripts/copy-open.mjs';
import { csvText, safeCell } from '../../../app/csv.js';

const ORG = 'a0000000-0000-0000-0000-000000000001', ID = '6f1d7c2e-9a1b-4c3d-8e4f-0a1b2c3d4e5f';
const people = Array.from({ length: 30 }, (_, i) => `{"id": "p${i}", "name": "Made Up ${i}", "amount": 1495.00}`);
const big = Array.from({ length: 2500 }, (_, i) => `{"id": 12345678901234567${i % 10}, "note": "${'x'.repeat(900)}${i}"}`);
const db = (finish = []) => async (name, a) => {
  if (name === '_backup_finish') { finish.push(a); return true; }
  if (name === '_backups_to_prune') return [];
  if (name === '_backup_storage_target') throw new Error('a full copy is not sent to storage');
  assert.equal(name, '_backup_chunk'); assert.equal(a.p_org, ORG);
  // people, then a table that comes in two pieces
  if (a.p_table === 1) return { chunks: [{ table: 'people', rows_text: people }, { table: 'work_orders', rows_text: big.slice(0, 2000) }], next: { table: 2, offset: 2000 } };
  return { chunks: [{ table: 'work_orders', rows_text: big.slice(2000) }], next: null };
};
const claim = (keys) => ({ id: ID, org_id: ORG, kind: 'copy', schema_version: '0368', keys: keys.map((k) => ({ public_key: k.publicKey })) });

test('each table is its own sealed file, and the key opens every row back as it was', async () => {
  const k = await makeKeyPair('Test');
  const made = await exportCopy(db(), claim([k]));
  assert.equal(made.tables, 2); assert.equal(made.rows, 2530);
  assert.ok(!Buffer.from(made.bytes).includes('Made Up'), 'no row is readable in the file');
  const seen = {};
  for await (const t of openCopy(made.bytes, k.privateKey)) seen[t.table] = t.lines;
  assert.deepEqual(seen, { people, work_orders: big });
  const csv = linesToCsv(seen.work_orders.slice(0, 1));
  assert.match(csv, /"123456789012345670"/, 'a long number keeps every digit');
  assert.match(linesToCsv(people.slice(0, 1)), /"1495\.00"/);
});

test('the manifest says what is in it and holds no value from a row', async () => {
  const k = await makeKeyPair('Test');
  const { bytes } = await exportCopy(db(), claim([k]));
  const text = new TextDecoder().decode(readTar(bytes).get('manifest.json')), m = JSON.parse(text);
  assert.deepEqual(m.files.map((f) => [f.table, f.rows]), [['people', 30], ['work_orders', 2500]]);
  assert.deepEqual(m.sealed_for, [k.fingerprint]);
  assert.doesNotMatch(text, /Made Up|1495/);
});

test('an ordinary tar opens it too', async () => {
  const k = await makeKeyPair('Test'), dir = mkdtempSync(join(tmpdir(), 'k12copy-'));
  writeFileSync(join(dir, 'c.tar'), (await exportCopy(db(), claim([k]))).bytes);
  assert.deepEqual(execFileSync('tar', ['-tf', join(dir, 'c.tar')]).toString().trim().split('\n'), ['manifest.json', 'tables/people.k12b', 'tables/work_orders.k12b']);
});

test('a changed file, a cut-off file and the wrong key are refused', async () => {
  const k = await makeKeyPair('Test'), other = await makeKeyPair('Other');
  const { bytes } = await exportCopy(db(), claim([k]));
  const drain = async (b, key) => { for await (const t of openCopy(b, key)) void t; };
  const changed = bytes.slice(); changed[changed.length - 2000] ^= 1;
  await assert.rejects(drain(changed, k.privateKey), /not the file the manifest lists/);
  await assert.rejects(drain(bytes.slice(0, bytes.length - 5000), k.privateKey), /cut off or damaged/);
  await assert.rejects(drain(bytes, other.privateKey), /was not sealed for key/);
});

test('a run stores it as one .tar, never in the district\'s own storage, and a failure says nothing from a row', async () => {
  const k = await makeKeyPair('Test'), finish = [], stored = new Map();
  const storage = { upload: async (p, b) => stored.set(p, b), remove: async () => {} };
  assert.equal((await processBackup(claim([k]), { serviceRpc: db(finish), storage })).ok, true);
  assert.deepEqual([...stored.keys()], [`${ORG}/${ID}.tar`]);
  assert.equal(finish[0].p_path, `${ORG}/${ID}.tar`); assert.equal(finish[0].p_rows, 2530);
  const bad = async (n, a) => { if (n === '_backup_chunk') throw new Error('secret 123-45-6789'); return db(finish)(n, a); };
  const r = await processBackup(claim([k]), { serviceRpc: bad, storage });
  assert.equal(r.ok, false); assert.doesNotMatch(r.error, /123-45/);
  await assert.rejects(exportCopy(db(), claim([])), /no approved backup key/);
});

test('an expired copy\'s file is removed', async () => {
  const removed = [];
  await prune(ORG, { serviceRpc: async (n) => (n === '_backups_to_prune' ? [{ id: ID, path: `${ORG}/${ID}.tar` }, { id: 'x', path: 'elsewhere/x.tar' }] : 2), storage: { remove: async (p) => removed.push(...p) } });
  assert.deepEqual(removed, [`${ORG}/${ID}.tar`]);
});

test('and it goes on the hour in a district that makes no backups, with one district\'s trouble not stopping the next', async () => {
  const removed = [], B = ORG.replace(/.$/, '2');
  await runAll([ORG, B], { serviceRpc: async (n, a) => { if (n === '_backups_to_prune') { if (a.p_org === ORG) throw new Error('down'); return [{ id: ID, path: `${B}/${ID}.tar` }]; } return n === '_backups_due' ? 0 : null; }, storage: { remove: async (p) => removed.push(...p) } });
  assert.deepEqual(removed, [`${B}/${ID}.tar`]);
});

test('the link lasts a minute and only follows the database\'s yes', async () => {
  const storage = { signedUrl: async (p, s, n) => `https://storage.test/${p}?${s}&${n}` };
  const yes = await downloadCopy(async (n, a) => { assert.equal(n, 'district_copy_download'); assert.equal(a.p_copy, ID); return { allowed: true, path: `${ORG}/${ID}.tar`, name: 'c.tar', sha256: 'a', bytes: 1 }; }, storage, { copy: ID });
  assert.equal(yes.status, 200); assert.match(yes.out.url, /\?60&c\.tar$/);
  assert.equal((await downloadCopy(async () => ({ allowed: false, reason: 'No' }), storage, { copy: ID })).status, 403);
  assert.equal((await downloadCopy(async () => ({ allowed: true, path: '../x.tar' }), storage, { copy: ID })).status, 500);
  assert.equal((await downloadCopy(async () => assert.fail(), storage, { copy: 'x' })).status, 400);
});

test('a cell a spreadsheet would run is made plain text; a number stays a number', () => {
  for (const s of ['=1+1', '+SUM(A1)', '-2+3', '@cmd', ' =1', '\t=1', '\r=1', '\uFF1D1+1']) assert.equal(safeCell(s), `'${s}`);
  for (const s of ['-12.50', '100', 'Oak = shade', 'A-1', '']) assert.equal(safeCell(s), s);
  assert.equal(csvText(['A', 'B'], [['say "hi"', '=x']]), '\uFEFF"A","B"\r\n"say ""hi""","\'=x"\r\n');
});
