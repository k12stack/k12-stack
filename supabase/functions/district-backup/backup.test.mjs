// node --test supabase/functions/district-backup/backup.test.mjs
// District backups (0289) with a pretend database and storage, and real keys: the run seals exactly the rows the
// database gave, the file opens with the district's private key, a failure says nothing from a row, the district's
// own copy is signed, old copies are pruned, and the person routes do only what the database allows.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { gunzipSync } from 'node:zlib';
import { makeKeyPair, openSegments, readHeader } from '../_shared/backupcrypto.js';
import { runAll, runRoute, processBackup, download, storageKey, encryptSecret, decryptSecret, checkStorageKey } from './backup.js';

const ORG = 'a0000000-0000-0000-0000-000000000001';
const BID = '6f1d7c2e-9a1b-4c3d-8e4f-0a1b2c3d4e5f';
const TOKEN_KEY = Buffer.alloc(32, 7).toString('base64');

const tables = {
  work_orders: Array.from({ length: 4500 }, (_, i) => ({ id: `WO-${i}`, org_id: ORG, title: `Leak ${i}`, notes: 'x'.repeat(i % 50) })),
  people: [{ id: 'p1', org_id: ORG, full_name: 'Ava Architect' }],
  audit_log: Array.from({ length: 10 }, (_, i) => ({ id: i, org_id: ORG, action: 'test' })),
};
const names = Object.keys(tables);

function fakeDb({ keys, failAt = null, target = null, prune = [] } = {}) {
  const calls = [];
  let claimed = false;
  const serviceRpc = async (name, args) => {
    calls.push([name, args]);
    switch (name) {
      case '_backups_due': return 1;
      case '_backup_claim':
        if (claimed || args.p_org !== ORG) return null;
        claimed = true;
        return { id: BID, org_id: ORG, schema_version: '20261221_0282', tables: names, keys: keys.map((k) => ({ fingerprint: k.fingerprint, public_key: k.publicKey })) };
      case '_backup_chunk': {
        assert.equal(args.p_org, ORG); assert.equal(args.p_backup, BID);
        let t = args.p_table, off = args.p_offset, budget = args.p_limit; const chunks = [];
        if (failAt && calls.filter(([n]) => n === '_backup_chunk').length >= failAt) throw new Error('permission denied: secret value 123-45-6789 in row');
        while (t <= names.length && budget > 0) {
          const rows = tables[names[t - 1]].slice(off, off + budget);
          if (rows.length) chunks.push({ table: names[t - 1], rows });
          if (rows.length === budget) { off += rows.length; budget = 0; } else { budget -= rows.length; t += 1; off = 0; }
        }
        return { chunks, next: t <= names.length ? { table: t, offset: off } : null };
      }
      case '_backup_finish': return true;
      case '_backup_destinations_due': return target ? [{ id: 'd0000000-0000-0000-0000-0000000000d1', kind: 's3', keep_count: 3, secret_enc: target.secret_enc,
        settings: Object.fromEntries(Object.entries({ endpoint: target.endpoint, bucket: target.bucket, region: target.region, prefix: target.prefix }).filter(([, v]) => v)) }] : [];
      case '_backup_destination_result': return true;
      case '_backups_to_prune': return calls.some(([x]) => x === '_backup_pruned') ? [] : prune;   // marked deleted, so not offered again
      case '_backup_pruned': return args.p_ids.length;
      default: throw new Error('unexpected ' + name);
    }
  };
  const stored = new Map(); const removed = [];
  const storage = {
    upload: async (path, bytes) => { if (stored.has(path)) throw new Error('exists'); stored.set(path, bytes); },
    remove: async (paths) => { removed.push(...paths); },
    signedUrl: async (path, s, name) => `https://storage.test/${path}?expires=${s}&name=${name}`,
  };
  return { serviceRpc, storage, calls, stored, removed };
}

async function openFile(bytes, privateKey) {
  const parts = [];
  for await (const p of openSegments(bytes, privateKey)) parts.push(Buffer.from(p));
  return gunzipSync(Buffer.concat(parts)).toString('utf8').trim().split('\n').map((l) => JSON.parse(l));
}

test('a run seals exactly the rows the database gave, and the district\'s private key opens it', async () => {
  const k = await makeKeyPair('test');
  const db = fakeDb({ keys: [k] });
  const out = await runAll([ORG], { ...db, tokenKey: TOKEN_KEY });
  assert.deepEqual(out, { queued: 1, ran: 1, ok: 1, failed: 0 });
  const path = `${ORG}/${BID}.k12b`;
  const file = db.stored.get(path);
  assert.ok(file, 'stored in the district\'s own folder');
  assert.ok(!Buffer.from(file).includes(Buffer.from('Leak 1')), 'nothing readable in the stored file');
  const lines = await openFile(file, k.privateKey);
  assert.equal(lines[0].k12stack_backup, 1); assert.equal(lines[0].org, ORG); assert.deepEqual(lines[0].tables, names);
  const end = lines.at(-1);
  const body = lines.slice(1, -1);
  assert.equal(end.end, true); assert.equal(end.rows, 4511); assert.equal(end.tables, 3);
  for (const t of names) assert.deepEqual(body.filter((l) => l.t === t).map((l) => l.r), tables[t], `${t} rows match`);
  const finish = db.calls.find(([n]) => n === '_backup_finish')[1];
  assert.equal(finish.p_ok, true); assert.equal(finish.p_path, path); assert.equal(finish.p_rows, 4511);
  assert.equal(finish.p_bytes, file.length); assert.match(finish.p_sha256, /^[0-9a-f]{64}$/);
  assert.deepEqual(finish.p_fingerprints, [k.fingerprint]);
  assert.equal(readHeader(file).header.kind, 'district_export');
  // pages of at most 2000 rows
  assert.ok(db.calls.filter(([n]) => n === '_backup_chunk').every(([, a]) => a.p_limit === 2000));
});

test('a failure is recorded without anything from a row', async () => {
  const k = await makeKeyPair();
  const db = fakeDb({ keys: [k], failAt: 2 });
  const out = await runAll([ORG], { ...db, tokenKey: TOKEN_KEY });
  assert.equal(out.failed, 1);
  const finish = db.calls.find(([n]) => n === '_backup_finish')[1];
  assert.equal(finish.p_ok, false);
  assert.match(finish.p_error, /^Stopped while reading the records/);
  assert.ok(!/123-45-6789|secret|permission/.test(finish.p_error), 'no value from the database error');
  assert.equal(db.stored.size, 0, 'nothing stored');
});

test('no key, no backup: a claim without keys fails cleanly', async () => {
  const db = fakeDb({ keys: [] });
  const out = await runAll([ORG], { ...db, tokenKey: TOKEN_KEY });
  assert.equal(out.failed, 1);
  assert.equal(db.calls.find(([n]) => n === '_backup_finish')[1].p_error, 'Stopped while sealing: the district has no approved backup key.');
});

test('the district\'s own copy goes to its S3 storage, signed, with the saved key, and only its own old copies go', async () => {
  const k = await makeKeyPair();
  const secret_enc = await encryptSecret(JSON.stringify({ access_key_id: 'TESTKEYID', secret_access_key: 'test-secret-value-123' }), TOKEN_KEY);
  assert.match(secret_enc, /^v1:[A-Za-z0-9+/=]+:[A-Za-z0-9+/=]+$/, 'the shape backup_destination_secret_save accepts');
  const db = fakeDb({ keys: [k], target: { endpoint: 'https://nas.district.example', bucket: 'k12-backups', region: 'us-east-1', prefix: 'k12stack', secret_enc } });
  const sent = [];
  const listed = ['k12stack/k12stack-backup-20261101-0800-aaaaaaaa.k12b', 'k12stack/k12stack-backup-20261108-0800-bbbbbbbb.k12b',
    'k12stack/k12stack-backup-20261115-0800-cccccccc.k12b', 'k12stack/k12stack-backup-20261122-0800-dddddddd.k12b', 'k12stack/payroll-2026.xlsx'];
  const fetchFn = async (url, init) => {
    sent.push({ url, init });
    if (init.method === 'GET') return { ok: true, status: 200, text: async () => `<ListBucketResult>${listed.map((n) => `<Key>${n}</Key>`).join('')}<IsTruncated>false</IsTruncated></ListBucketResult>` };
    return { ok: true, status: init.method === 'DELETE' ? 204 : 200 };
  };
  await runAll([ORG], { ...db, tokenKey: TOKEN_KEY, fetchFn });
  const put = sent.filter((x) => x.init.method === 'PUT');
  assert.equal(put.length, 1);
  assert.match(put[0].url, /^https:\/\/nas\.district\.example\/k12-backups\/k12stack\/k12stack-backup-\d{8}-\d{4}-6f1d7c2e\.k12b$/);
  assert.match(put[0].init.headers.authorization, /^AWS4-HMAC-SHA256 Credential=TESTKEYID\/\d{8}\/us-east-1\/s3\/aws4_request/);
  assert.notEqual(put[0].init.headers['x-amz-content-sha256'], 'UNSIGNED-PAYLOAD');
  assert.deepEqual(Buffer.from(put[0].init.body), Buffer.from(db.stored.get(`${ORG}/${BID}.k12b`)), 'the same sealed file');
  const list = sent.find((x) => x.init.method === 'GET');
  assert.match(list.url, /\?list-type=2&prefix=k12stack%2F$/);
  // keep 3: the four listed copies (the new one isn't listed by this pretend storage) leave the three newest; the spreadsheet stays
  assert.deepEqual(sent.filter((x) => x.init.method === 'DELETE').map((x) => x.url.split('/').pop()), ['k12stack-backup-20261101-0800-aaaaaaaa.k12b']);
  const r = db.calls.find(([n]) => n === '_backup_destination_result')[1];
  assert.equal(r.p_ok, true); assert.equal(r.p_dest, 'd0000000-0000-0000-0000-0000000000d1'); assert.equal(r.p_new_secret_enc, null);
});

test('a refused copy is recorded with the storage\'s status only', async () => {
  const k = await makeKeyPair();
  const secret_enc = await encryptSecret(JSON.stringify({ access_key_id: 'TESTKEYID', secret_access_key: 'test-secret-value-123' }), TOKEN_KEY);
  const db = fakeDb({ keys: [k], target: { endpoint: 'https://nas.district.example', bucket: 'k12-backups', secret_enc } });
  await runAll([ORG], { ...db, tokenKey: TOKEN_KEY, fetchFn: async () => ({ ok: false, status: 403 }) });
  const c = db.calls.find(([n]) => n === '_backup_destination_result')[1];
  assert.equal(c.p_ok, false); assert.equal(c.p_error, "The district's storage answered 403.");
  assert.doesNotMatch(JSON.stringify(c), /test-secret-value|TESTKEYID/);
  // a private address is refused unless K12 Stack runs on the district's own server
  const db2 = fakeDb({ keys: [k], target: { endpoint: 'https://10.0.0.5', bucket: 'k12-backups', secret_enc } });
  await runAll([ORG], { ...db2, tokenKey: TOKEN_KEY, fetchFn: async () => ({ ok: true, status: 200 }) });
  assert.match(db2.calls.find(([n]) => n === '_backup_destination_result')[1].p_error, /refused/);
});

test('copies past the limit are removed from the district\'s folder only', async () => {
  const k = await makeKeyPair();
  const db = fakeDb({ keys: [k], prune: [{ id: 'old1', path: `${ORG}/old1.k12b` }, { id: 'old2', path: 'b0000000-0000-0000-0000-00000000000b/x.k12b' }] });
  await runAll([ORG], { ...db, tokenKey: TOKEN_KEY });
  assert.deepEqual(db.removed, [`${ORG}/old1.k12b`]);
  assert.deepEqual(db.calls.find(([n]) => n === '_backup_pruned')[1], { p_org: ORG, p_ids: ['old1', 'old2'] });
});

test('only the database starts the scheduled run', async () => {
  const db = fakeDb({ keys: [] });
  const list = async () => [ORG];
  assert.equal((await runRoute(new Headers(), 'kick-secret', list, db)).status, 401);
  assert.equal((await runRoute(new Headers({ 'x-k12-kick': 'wrong-secret' }), 'kick-secret', list, db)).status, 401);
  assert.equal(db.calls.length, 0, 'nothing ran');
  assert.equal((await runRoute(new Headers({ 'x-k12-kick': 'kick-secret' }), 'kick-secret', list, { ...db, tokenKey: TOKEN_KEY })).status, 200);
});

test('Run now for one district does not queue others', async () => {
  const k = await makeKeyPair();
  const db = fakeDb({ keys: [k] });
  await runAll([], { ...db, tokenKey: TOKEN_KEY }, { onlyOrg: ORG, most: 1 });
  assert.ok(!db.calls.some(([n]) => n === '_backups_due'));
  assert.equal(db.calls.filter(([n]) => n === '_backup_claim').length, 1);
});

test('download: the database decides, the link lasts a minute', async () => {
  const storage = { signedUrl: async (path, s, name) => `https://storage.test/${path}?e=${s}&n=${name}` };
  const refuse = async () => ({ allowed: false, reason: 'Enter a code from your authenticator app again, then download.' });
  assert.deepEqual((await download(refuse, storage, { backup: BID })).out, { allowed: false, reason: 'Enter a code from your authenticator app again, then download.' });
  assert.equal((await download(refuse, storage, { backup: 'not-an-id' })).status, 400);
  const allow = async (name, args) => { assert.equal(name, 'backup_download'); assert.equal(args.p_backup, BID);
    return { allowed: true, path: `${ORG}/${BID}.k12b`, sha256: 'a'.repeat(64), bytes: 10, name: 'k12stack-backup-2026-12-21-0800.k12b' }; };
  const r = await download(allow, storage, { backup: BID });
  assert.equal(r.status, 200); assert.match(r.out.url, /e=60/); assert.equal(r.out.sha256, 'a'.repeat(64));
  const odd = async () => ({ allowed: true, path: '../../etc/passwd' });
  assert.equal((await download(odd, storage, { backup: BID })).status, 500, 'only a path in the backup layout is signed');
});

test('the storage access key is checked, encrypted, and saved as the person', async () => {
  assert.equal(checkStorageKey({ access_key_id: 'ab', secret_access_key: 'longenough' }).ok, false);
  assert.equal(checkStorageKey({ access_key_id: 'TESTKEYID', secret_access_key: 'short' }).ok, false);
  assert.equal(checkStorageKey({ access_key_id: 'TEST KEY', secret_access_key: 'longenough' }).ok, false);
  assert.equal(checkStorageKey({ access_key_id: 'TESTKEYID', secret_access_key: 'has spaces in it' }).ok, false);
  assert.equal(checkStorageKey({ access_key_id: 'TESTKEYID', secret_access_key: 'test-secret/value+123=' }).ok, true);
  let saved = null;
  const rpc = async (name, args) => { assert.equal(name, 'backup_storage_secret_save'); saved = args.p_secret_enc; return { allowed: true, storage_needs_approval: true }; };
  const r = await storageKey(rpc, { access_key_id: 'TESTKEYID', secret_access_key: 'test-secret-value-123' }, TOKEN_KEY);
  assert.equal(r.status, 200);
  assert.ok(!saved.includes('test-secret'), 'the database never sees the key');
  assert.deepEqual(JSON.parse(await decryptSecret(saved, TOKEN_KEY)), { access_key_id: 'TESTKEYID', secret_access_key: 'test-secret-value-123' });
  const bad = await storageKey(rpc, { access_key_id: 'x' }, TOKEN_KEY);
  assert.equal(bad.status, 400);
  await assert.rejects(storageKey(rpc, { access_key_id: 'TESTKEYID', secret_access_key: 'test-secret-value-123' }, 'short'), /32 random bytes/);
});

test('a claim with a stored file already there fails without overwriting', async () => {
  const k = await makeKeyPair();
  const db = fakeDb({ keys: [k] });
  db.stored.set(`${ORG}/${BID}.k12b`, new Uint8Array([1]));
  const r = await processBackup({ id: BID, org_id: ORG, tables: names, keys: [{ public_key: k.publicKey }] }, { ...db, tokenKey: TOKEN_KEY });
  assert.equal(r.ok, false); assert.equal(r.error, 'Stopped while storing the file.');
  assert.deepEqual([...db.stored.get(`${ORG}/${BID}.k12b`)], [1]);
});
