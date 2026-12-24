// node --test supabase/functions/district-backup/places.test.mjs
// Where a district's backups go (0725), with a pretend database and real keys. Every method ends the same way: the copy
// that arrived is opened with the district's own private key and holds the district's records, its sign-in accounts and
// its stored files, and nothing readable left the server. Also: a failing place doesn't stop the others; Google and
// Microsoft sign-in start and finish only through the database's one-use state; a backup computer's fetch key reaches its
// own district's copies and nothing else.
import { test, before, after } from 'node:test';
import assert from 'node:assert/strict';
import { spawn } from 'node:child_process';
import { gunzipSync } from 'node:zlib';
import { createHash } from 'node:crypto';
import { makeKeyPair, openSegments } from '../_shared/backupcrypto.js';
import { processBackup, sendToPlaces, signInStart, signInFinish, fetchNext, fetchDone, readFetchKey, placeKey, encryptSecret, decryptSecret, exportDistrict } from './backup.js';

const ORG = 'a0000000-0000-0000-0000-000000000001';
const OTHER = 'b0000000-0000-0000-0000-00000000000b';
const BID = '6f1d7c2e-9a1b-4c3d-8e4f-0a1b2c3d4e5f';
const TOKEN_KEY = Buffer.alloc(32, 7).toString('base64');
const D = { s3: 'd0000000-0000-0000-0000-0000000000d1', g: 'd0000000-0000-0000-0000-0000000000d2', m: 'd0000000-0000-0000-0000-0000000000d3', pc: 'd0000000-0000-0000-0000-0000000000d4' };
const U1 = 'c0000000-0000-0000-0000-0000000000c1', U2 = 'c0000000-0000-0000-0000-0000000000c2', STRANGER = 'c0000000-0000-0000-0000-0000000000ff';
const rows = {
  people: [{ id: 'p1', org_id: ORG, full_name: 'Ava Architect', auth_user_id: U1 }],
  account_hats: [{ id: 'h1', org_id: ORG, person_id: 'p1', auth_user_id: U2 }],
  work_orders: [{ id: 'WO-1', org_id: ORG, title: 'Leak in room 12' }],
};
const names = Object.keys(rows);

let fake, base;
before(async () => {
  fake = spawn(process.execPath, [new URL('../_shared/fake-clouds.test.mjs', import.meta.url).pathname, '--serve'], { stdio: ['ignore', 'pipe', 'inherit'] });
  base = await new Promise((ok) => fake.stdout.once('data', (d) => ok(String(d).trim())));
});
after(() => fake?.kill());
const cloudUrls = () => ({ google_drive: { token: `${base}/google/token`, api: `${base}/google` }, onedrive: { token: `${base}/ms/token`, api: `${base}/ms` } });
const cloudState = async () => (await fetch(`${base}/__state`)).json();
const oauth = { google_drive: { clientId: 'g-id', clientSecret: 'g-secret', redirectUri: 'https://x.test/functions/v1/district-backup?do=oauth' },
                onedrive: { clientId: 'ms-id', clientSecret: 'ms-secret', redirectUri: 'https://x.test/functions/v1/district-backup?do=oauth' } };

async function open(bytes, privateKey) {
  const parts = []; for await (const p of openSegments(bytes, privateKey)) parts.push(Buffer.from(p));
  return gunzipSync(Buffer.concat(parts)).toString('utf8').trim().split('\n').map((l) => JSON.parse(l));
}
function restoreCheck(lines) {
  assert.equal(lines[0].org, ORG);
  for (const t of names) assert.deepEqual(lines.filter((l) => l.t === t).map((l) => l.r), rows[t], `${t} restored`);
  assert.deepEqual(lines.filter((l) => l.t === '_auth_accounts').map((l) => l.r.id).sort(), [U1, U2], 'only the district\'s own sign-in accounts');
  const acct = lines.find((l) => l.t === '_auth_accounts').r;
  assert.deepEqual(Object.keys(acct).sort(), ['created_at', 'email', 'email_confirmed_at', 'id', 'last_sign_in_at', 'phone', 'providers']);
  const files = lines.filter((l) => l.t === '_stored_files').map((l) => l.r);
  assert.deepEqual(files.map((f) => `${f.bucket}:${f.path}`).sort(), [`work-order-photos:${ORG}/wo/1.jpg`]);
  assert.equal(Buffer.from(files[0].data_b64, 'base64').toString(), 'JPEGBYTES');
  assert.equal(files[0].sha256, createHash('sha256').update('JPEGBYTES').digest('hex'));
  assert.equal(lines.at(-1).end, true);
}

function world({ keys, places = [], fetchKey } = {}) {
  const calls = []; const stored = new Map();
  const results = [];
  const serviceRpc = async (name, a) => {
    calls.push([name, a]);
    switch (name) {
      case '_backup_chunk': {
        const t = a.p_table; if (t > names.length) return { chunks: [], next: null };
        return { chunks: [{ table: names[t - 1], rows_text: rows[names[t - 1]].map((r) => JSON.stringify(r)) }], next: t < names.length ? { table: t + 1, offset: 0 } : null };
      }
      case '_backup_finish': return true;
      case '_backups_to_prune': return [];
      case '_backup_destinations_due': return a.p_org === ORG ? places : [];
      case '_backup_destination_result': results.push(a); return true;
      case '_backup_fetch_next': {
        if (a.p_org !== ORG || a.p_dest !== D.pc || a.p_key_sha256 !== fetchKey?.sha) return { allowed: false, reason: 'That fetch key is not valid for this place.' };
        const done = calls.some(([n, x]) => n === '_backup_fetch_done' && x.p_ok);
        return done ? { allowed: true, backup: null, keep_count: 5 }
          : { allowed: true, backup: BID, path: `${ORG}/${BID}.k12b`, name: `k12stack-backup-20261224-0817-${BID.slice(0, 8)}.k12b`,
              sha256: createHash('sha256').update(stored.get(`${ORG}/${BID}.k12b`)).digest('hex'), bytes: stored.get(`${ORG}/${BID}.k12b`).length, keep_count: 5 };
      }
      case '_backup_fetch_log': return true;
      case '_backup_fetch_done': return a.p_org === ORG && a.p_dest === D.pc && a.p_key_sha256 === fetchKey?.sha;
      default: throw new Error('unexpected ' + name);
    }
  };
  const storage = {
    upload: async (p, b) => { stored.set(p, b); },
    remove: async () => {},
    signedUrl: async (p, s, n) => `https://storage.test/${p}?expires=${s}&name=${n}`,
  };
  const accounts = async () => [
    { id: U1, email: 'ava@district.example', created_at: '2026-01-01', encrypted_password: '$2a$10$secret', factors: [{ secret: 'TOTPSECRET' }], app_metadata: { providers: ['email'] } },
    { id: U2, email: 'ava.hat@district.example', app_metadata: {} },
    { id: STRANGER, email: 'someone@other.example' },          // not the district's: must be left out
  ];
  const files = {
    list: async (org) => [
      { bucket: 'work-order-photos', path: `${org}/wo/1.jpg`, size: 9, type: 'image/jpeg' },
      { bucket: 'sealed-bids', path: `${org}/bid/1.pdf`, size: 5 },                // left out until opened
      { bucket: 'work-order-photos', path: `${OTHER}/wo/9.jpg`, size: 5 },          // another district's: left out
    ],
    read: async (bucket, path) => { assert.ok(path.startsWith(ORG + '/') && bucket === 'work-order-photos', 'read only what goes in'); return Buffer.from('JPEGBYTES'); },
  };
  const claim = { id: BID, org_id: ORG, kind: 'backup', schema_version: '20261224_0725', tables: names, keys: keys.map((k) => ({ fingerprint: k.fingerprint, public_key: k.publicKey })) };
  return { serviceRpc, storage, calls, stored, results, accounts, files, claim };
}

test('every method: the copy that arrives opens with the district\'s key and holds its records, accounts and files', async () => {
  const k = await makeKeyPair('district');
  const s3secret = await encryptSecret(JSON.stringify({ access_key_id: 'KEYID', secret_access_key: 'S3-SECRET-VALUE' }), TOKEN_KEY);
  const gsecret = await encryptSecret(JSON.stringify({ refresh_token: 'good-refresh' }), TOKEN_KEY);
  const msecret = await encryptSecret(JSON.stringify({ refresh_token: (await cloudState()).msRefresh }), TOKEN_KEY);
  const places = [
    { id: D.s3, kind: 's3', keep_count: 4, secret_enc: s3secret, settings: { endpoint: 'https://nas.district.example', bucket: 'k12', prefix: 'k12stack' } },
    { id: D.g, kind: 'google_drive', keep_count: 4, secret_enc: gsecret, settings: {} },
    { id: D.m, kind: 'onedrive', keep_count: 4, secret_enc: msecret, settings: {} },
  ];
  const fetchKeyText = `k12bf1.${ORG}.${D.pc}.${'ab'.repeat(32)}`;
  const w = world({ keys: [k], places, fetchKey: await readFetchKey(fetchKeyText) });
  const s3put = [];
  const fetchFn = async (url, init) => {
    if (url.startsWith('https://nas.district.example')) {
      if (init.method === 'PUT') s3put.push(Buffer.from(init.body));
      return init.method === 'GET' ? { ok: true, status: 200, text: async () => '<ListBucketResult><IsTruncated>false</IsTruncated></ListBucketResult>' } : { ok: true, status: 200 };
    }
    return fetch(url, init);
  };
  const out = await processBackup(w.claim, { ...w, tokenKey: TOKEN_KEY, fetchFn, oauth, cloudUrls: cloudUrls(), now: () => new Date('2026-12-24T14:17:00Z') /* 8:17 AM Central */ });
  assert.equal(out.error, undefined); assert.equal(out.ok, true); assert.equal(out.copied, true);
  const sealed = w.stored.get(`${ORG}/${BID}.k12b`);
  for (const secret of ['Leak in room 12', 'ava@district.example', 'JPEGBYTES', 'TOTPSECRET', '$2a$10$secret', 'someone@other.example'])
    assert.ok(!Buffer.from(sealed).includes(Buffer.from(secret)), `nothing readable leaves: ${secret}`);

  // 1. S3 or a NAS
  assert.equal(s3put.length, 1); restoreCheck(await open(s3put[0], k.privateKey));
  // 2 and 3. Google Drive, OneDrive: read back what the stand-ins hold
  const st = await (await fetch(`${base}/__state?bytes=1`)).json();
  const gfile = st.google.find((f) => f.name === 'k12stack-backup-20261224-0817-6f1d7c2e.k12b');
  const mfile = st.ms.find((f) => f.name === 'k12stack-backup-20261224-0817-6f1d7c2e.k12b');
  assert.ok(gfile && mfile, 'in both drives');
  restoreCheck(await open(Buffer.from(gfile.b64, 'base64'), k.privateKey));
  restoreCheck(await open(Buffer.from(mfile.b64, 'base64'), k.privateKey));
  // Microsoft handed back a new sign-in: it is saved encrypted, never in the clear
  const mres = w.results.find((r) => r.p_dest === D.m);
  assert.equal(mres.p_ok, true); assert.match(mres.p_new_secret_enc, /^v1:/);
  assert.match(JSON.parse(await decryptSecret(mres.p_new_secret_enc, TOKEN_KEY)).refresh_token, /^ms-refresh-/);
  assert.equal(w.results.find((r) => r.p_dest === D.g).p_new_secret_enc, null);
  assert.ok(w.results.every((r) => r.p_ok && r.p_bytes === sealed.length));

  // 4. A backup computer: asks with its fetch key, gets a five-minute link and the checksum, says it saved the copy
  const f = await fetchNext(fetchKeyText, w);
  assert.equal(f.status, 200); assert.equal(f.out.backup, BID);
  assert.match(f.out.url, /expires=300/); assert.equal(f.out.sha256, createHash('sha256').update(sealed).digest('hex'));
  assert.ok(w.calls.some(([n, a]) => n === '_backup_fetch_log' && a.p_backup === BID), 'the download is logged');
  restoreCheck(await open(sealed, k.privateKey));        // what the link serves is this file
  assert.equal((await fetchDone(fetchKeyText, { backup: BID, ok: true }, w)).status, 200);
  assert.equal((await fetchNext(fetchKeyText, w)).out.backup, null, 'nothing new to fetch');
  // 5. Download by hand is the existing download route (backup.test.mjs): the same sealed file.
});

test('one failing place doesn\'t stop the others, and its error carries no secret', async () => {
  const k = await makeKeyPair();
  const places = [
    { id: D.g, kind: 'google_drive', keep_count: 2, secret_enc: await encryptSecret(JSON.stringify({ refresh_token: 'revoked' }), TOKEN_KEY), settings: {} },
    { id: D.s3, kind: 's3', keep_count: 2, secret_enc: await encryptSecret(JSON.stringify({ access_key_id: 'K', secret_access_key: 'S3-SECRET-VALUE' }), TOKEN_KEY), settings: { endpoint: 'https://nas.district.example', bucket: 'k12' } },
    { id: D.m, kind: 'onedrive', keep_count: 2, secret_enc: 'v1:AAAA:BBBB', settings: {} },
  ];
  const w = world({ keys: [k], places });
  const fetchFn = async (url, init) => url.startsWith('https://nas') ? (init.method === 'GET' ? { ok: true, status: 200, text: async () => '<IsTruncated>false</IsTruncated>' } : { ok: true, status: 200 }) : fetch(url, init);
  const copied = await sendToPlaces(w.claim, Buffer.from('sealed'), { ...w, tokenKey: TOKEN_KEY, fetchFn, oauth, cloudUrls: cloudUrls() });
  assert.equal(copied, false);
  const by = Object.fromEntries(w.results.map((r) => [r.p_dest, r]));
  assert.equal(by[D.s3].p_ok, true);
  assert.equal(by[D.g].p_ok, false); assert.match(by[D.g].p_error, /Google Drive sign-in has expired or was turned off/);
  assert.equal(by[D.m].p_ok, false); assert.match(by[D.m].p_error, /could not be read\. Set it again/);
  assert.doesNotMatch(JSON.stringify(w.results), /revoked|S3-SECRET-VALUE|good-refresh/);
  assert.equal(await sendToPlaces(w.claim, Buffer.from('x'), { ...world({ keys: [k] }), tokenKey: TOKEN_KEY }), null, 'no places: nothing to say');
});

test('a large district\'s files are listed, not sent, and the backup says so', async () => {
  const k = await makeKeyPair();
  const w = world({ keys: [k] });
  const big = { list: async () => [{ bucket: 'work-order-photos', path: `${ORG}/a.mp4`, size: 200 * 1024 * 1024 }], read: async () => { throw new Error('must not read'); } };
  const made = await exportDistrict(w.serviceRpc, w.claim, { ...w, files: big });
  const lines = await open(made.bytes, k.privateKey);
  const note = lines.find((l) => l.t === '_stored_files_left_out');
  assert.equal(note.r.files, 1); assert.match(note.r.reason, /More than this server sends/);
});

test('Google and Microsoft sign-in: the database holds a one-use state; the finish needs it, the code and the verifier', async () => {
  const begun = []; let used = false;
  const rpc = async (name, a) => {
    if (name === 'current_org') return ORG;
    if (name === 'backup_oauth_begin') { begun.push(a); return { allowed: true, kind: a.p_id === D.m ? 'onedrive' : 'google_drive' }; }
    throw new Error(name);
  };
  const start = await signInStart(rpc, { place: D.g }, { tokenKey: TOKEN_KEY, oauth });
  assert.equal(start.status, 200);
  const url = new URL(start.out.url);
  assert.equal(url.searchParams.get('scope'), 'https://www.googleapis.com/auth/drive.file');
  const state = url.searchParams.get('state');
  assert.ok(state.startsWith(ORG + '.'));
  assert.equal(begun[0].p_state_sha256, createHash('sha256').update(state).digest('hex'), 'only the state\'s hash is stored');
  assert.match(begun[0].p_verifier_enc, /^v1:/);
  const off = await signInStart(rpc, { place: D.m }, { tokenKey: TOKEN_KEY, oauth: {} });
  assert.equal(off.status, 409); assert.match(off.out.reason, /OneDrive is not switched on for this K12 Stack server yet/);

  const connected = [];
  const serviceRpc = async (name, a) => {
    if (name === '_backup_oauth_finish') {
      if (used || a.p_org !== ORG || a.p_state_sha256 !== begun[0].p_state_sha256) return null;
      used = true; return { destination: D.g, kind: 'google_drive', person: 'p1', verifier_enc: begun[0].p_verifier_enc };
    }
    if (name === '_backup_destination_connected') { connected.push(a); return true; }
    throw new Error(name);
  };
  const deps = { serviceRpc, tokenKey: TOKEN_KEY, oauth, appUrl: 'https://app.test', cloudUrls: cloudUrls() };
  const forged = await signInFinish(new URLSearchParams({ state: `${OTHER}.${state.split('.')[1]}`, code: 'good-code' }), deps);
  assert.match(forged, /sign_in_failed=That%20sign-in%20had%20expired/, 'another district\'s id in the state finds nothing');
  const ok = await signInFinish(new URLSearchParams({ state, code: 'good-code' }), deps);
  assert.equal(ok, 'https://app.test/#/core/backups?signed_in=1');
  assert.equal(connected.length, 1); assert.equal(connected[0].p_org, ORG); assert.equal(connected[0].p_dest, D.g);
  assert.equal(JSON.parse(await decryptSecret(connected[0].p_secret_enc, TOKEN_KEY)).refresh_token, 'good-refresh');
  assert.match(await signInFinish(new URLSearchParams({ state, code: 'good-code' }), deps), /already%20used/, 'a state works once');
  assert.match(await signInFinish(new URLSearchParams({ error: 'access_denied', state }), deps), /cancelled%20or%20refused/);
});

test('a fetch key reaches its own district\'s place only, and a wrong or malformed key gets nothing', async () => {
  const k = await makeKeyPair();
  const good = `k12bf1.${ORG}.${D.pc}.${'cd'.repeat(32)}`;
  const w = world({ keys: [k], fetchKey: await readFetchKey(good) });
  w.stored.set(`${ORG}/${BID}.k12b`, Buffer.from('sealed'));
  for (const bad of [`k12bf1.${OTHER}.${D.pc}.${'cd'.repeat(32)}`, `k12bf1.${ORG}.${D.s3}.${'cd'.repeat(32)}`, `k12bf1.${ORG}.${D.pc}.${'ce'.repeat(32)}`]) {
    const r = await fetchNext(bad, w);
    assert.equal(r.status, 403); assert.equal(r.out.url, undefined);
  }
  for (const junk of ['', 'Bearer x', `k12bf1.${ORG}.${D.pc}`, `k12bf1.${ORG}.${D.pc}.${'cd'.repeat(32)}.extra`]) assert.equal((await fetchNext(junk, w)).status, 401);
  assert.ok(!w.calls.some(([n]) => n === '_backup_fetch_log'), 'nothing logged as downloaded');
  assert.equal((await fetchDone(`k12bf1.${OTHER}.${D.pc}.${'cd'.repeat(32)}`, { backup: BID, ok: true }, w)).status, 403);
  assert.equal((await fetchNext(good, w)).status, 200);
});

test('an S3 place\'s access key is checked and encrypted before the database sees it', async () => {
  const saved = [];
  const rpc = async (name, a) => { saved.push([name, a]); return { allowed: true }; };
  assert.equal((await placeKey(rpc, { place: 'nope', access_key_id: 'AKIAEXAMPLE', secret_access_key: 'x'.repeat(30) }, TOKEN_KEY)).status, 400);
  const r = await placeKey(rpc, { place: D.s3, access_key_id: 'AKIAEXAMPLE', secret_access_key: 'wJalrXUtnFEMI/K7MDENG/bPxRfiCYEXAMPLEKEY' }, TOKEN_KEY);
  assert.equal(r.status, 200);
  assert.equal(saved[0][0], 'backup_destination_secret_save');
  assert.doesNotMatch(JSON.stringify(saved), /wJalrXUtnFEMI/);
  assert.equal(JSON.parse(await decryptSecret(saved[0][1].p_secret_enc, TOKEN_KEY)).secret_access_key, 'wJalrXUtnFEMI/K7MDENG/bPxRfiCYEXAMPLEKEY');
});

test('restore: backup-open writes the records, the stored files (checked against their fingerprints) and the sign-in accounts', async () => {
  const { mkdtempSync, writeFileSync, readFileSync, existsSync } = await import('node:fs');
  const { tmpdir } = await import('node:os');
  const { join } = await import('node:path');
  const { execFileSync } = await import('node:child_process');
  const k = await makeKeyPair('district');
  const w = world({ keys: [k] });
  const made = await exportDistrict(w.serviceRpc, w.claim, w);
  const dir = mkdtempSync(join(tmpdir(), 'k12-open-'));
  writeFileSync(join(dir, 'b.k12b'), made.bytes); writeFileSync(join(dir, 'key.json'), k.privateKey);
  const script = new URL('../../../scripts/backup-open.mjs', import.meta.url).pathname;
  execFileSync(process.execPath, [script, join(dir, 'b.k12b'), join(dir, 'key.json'), '--out', join(dir, 'out'), '--sql', join(dir, 'load.sql')], { stdio: 'pipe' });
  assert.equal(readFileSync(join(dir, 'out', 'files', 'work-order-photos', ORG, 'wo', '1.jpg'), 'utf8'), 'JPEGBYTES');
  assert.equal(readFileSync(join(dir, 'out', 'sign-in-accounts.ndjson'), 'utf8').trim().split('\n').length, 2);
  const m = JSON.parse(readFileSync(join(dir, 'out', 'manifest.json'), 'utf8'));
  assert.deepEqual(m.tables, { people: 1, account_hats: 1, work_orders: 1 }); assert.equal(m.sign_in_accounts, 2); assert.equal(m.stored_files, 1);
  assert.ok(!existsSync(join(dir, 'out', '_stored_files.ndjson')), 'file contents are not left in a text file');
  const sql = readFileSync(join(dir, 'load.sql'), 'utf8');
  assert.match(sql, /public\.work_orders/); assert.doesNotMatch(sql, /_auth_accounts|_stored_files|JPEGBYTES/);
});
