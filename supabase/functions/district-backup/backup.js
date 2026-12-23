// The work behind district backups (migration 0289, docs/design/backups-and-mfa.md). Plain JavaScript and WebCrypto,
// so Node tests it as Deno runs it; index.ts only wires it to Supabase.
//
//   serviceRpc(name, args)  with the service key: _backups_due, _backup_claim, _backup_chunk, _backup_finish,
//                           _backup_storage_target, _backup_copied, _backups_to_prune, _backup_pruned
//   rpc(name, args)         as the signed-in person: request_backup, backup_download, backup_storage_secret_save
//   storage                 the private district-backups bucket: upload(path, blob), remove(paths), signedUrl(path, s, name)
//
// What leaves: the sealed file to the bucket and, when the district chose it, to the district's own storage. Nothing
// in an error message comes from a row: a failure says which step and which table, never a value.

import { sealer, SEGMENT, sha256hex } from '../_shared/backupcrypto.js';
import { putObject } from '../_shared/s3.js';
import { kickAllowed } from '../_shared/kick.js';
import { exportCopy } from './copy.js';

const enc = new TextEncoder();
const dec = new TextDecoder();
const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/;
const b64 = (bytes) => { let s = ''; const b = new Uint8Array(bytes); for (let i = 0; i < b.length; i += 0x8000) s += String.fromCharCode(...b.subarray(i, i + 0x8000)); return btoa(s); };
const unb64 = (text) => Uint8Array.from(atob(text), (c) => c.charCodeAt(0));

// ------------------------------------------------------------------ the storage access key, encrypted
// Same key as canva.js and the roster pulls (TOKEN_ENCRYPTION_KEY: 32 random bytes, base64) and the same AES-256-GCM;
// written as v1:<iv>:<ciphertext> in standard base64, the shape backup_storage_secret_save accepts.
async function aesKey(secret) {
  let raw; try { raw = unb64(String(secret || '')); } catch { raw = new Uint8Array(); }
  if (raw.length !== 32) throw new Error('TOKEN_ENCRYPTION_KEY must be 32 random bytes, base64');
  return crypto.subtle.importKey('raw', raw, 'AES-GCM', false, ['encrypt', 'decrypt']);
}
export async function encryptSecret(plain, secret) {
  const iv = crypto.getRandomValues(new Uint8Array(12));
  const ct = await crypto.subtle.encrypt({ name: 'AES-GCM', iv }, await aesKey(secret), enc.encode(plain));
  return `v1:${b64(iv)}:${b64(ct)}`;
}
export async function decryptSecret(box, secret) {
  const [v, iv, ct] = String(box || '').split(':');
  if (v !== 'v1' || !iv || !ct) throw new Error('not an encrypted value');
  return dec.decode(await crypto.subtle.decrypt({ name: 'AES-GCM', iv: unb64(iv) }, await aesKey(secret), unb64(ct)));
}

/** The access key a person types for the district's storage, or a reason it can't be used. */
export function checkStorageKey(body) {
  const id = typeof body?.access_key_id === 'string' ? body.access_key_id.trim() : '';
  const secret = typeof body?.secret_access_key === 'string' ? body.secret_access_key.trim() : '';
  if (!/^[A-Za-z0-9._-]{3,128}$/.test(id)) return { ok: false, reason: 'The access key id is 3 to 128 letters, numbers, dots, dashes or underscores.' };
  if (!/^[A-Za-z0-9+/=._-]{8,256}$/.test(secret)) return { ok: false, reason: 'The secret access key is 8 to 256 letters, numbers and + / = . _ - characters.' };
  return { ok: true, value: { access_key_id: id, secret_access_key: secret } };
}

// ------------------------------------------------------------------ one district's export, sealed
/**
 * Read every row of the claimed backup through _backup_chunk, write it as gzip'd NDJSON, seal it in SEGMENT pieces to
 * the district's keys. Returns {bytes (one Uint8Array), sha256, rows, tables, fingerprints}.
 * Memory: the sealed file is held in memory until it is uploaded (about the gzip size of the district's records, plus
 * one segment). Very large districts belong on a district server, where scripts/district-server-backup.sh streams.
 */
export async function exportDistrict(serviceRpc, claim, { pageRows = 2000, now = new Date() } = {}) {
  const meta = { kind: 'district_export', org: claim.org_id, backup: claim.id, schema: claim.schema_version ?? 'unknown' };
  let s;
  try { s = await sealer((claim.keys || []).map((k) => k.public_key), meta); }
  catch { throw new Error('Stopped while sealing: the district has no approved backup key.'); }
  const parts = [s.head];
  let pending = new Uint8Array(0);
  const take = async (chunk) => {                      // keep at least one piece back, so the last one can be marked
    const merged = new Uint8Array(pending.length + chunk.length);
    merged.set(pending); merged.set(chunk, pending.length);
    pending = merged;
    while (pending.length > SEGMENT) {
      parts.push(await s.seal(pending.subarray(0, SEGMENT), false));
      pending = pending.slice(SEGMENT);
    }
  };
  const gzip = new CompressionStream('gzip');
  const writer = gzip.writable.getWriter();
  const reader = gzip.readable.getReader();
  const drained = (async () => { for (;;) { const { done, value } = await reader.read(); if (done) return; await take(value); } })();
  let buffered = '';
  const raw = async (text) => {
    buffered += text + '\n';
    if (buffered.length >= 256 * 1024) { await writer.write(enc.encode(buffered)); buffered = ''; }
  };
  const line = (obj) => raw(JSON.stringify(obj));

  let rows = 0; const seen = new Set();
  let step = 'reading the records';
  try {
    await line({ k12stack_backup: 1, org: claim.org_id, backup: claim.id, schema: meta.schema, created: now.toISOString(), tables: claim.tables || [] });
    let next = { table: 1, offset: 0 };
    let guard = 0;
    while (next) {
      if (++guard > 1_000_000) throw new Error('too many pieces');
      const got = await serviceRpc('_backup_chunk', { p_org: claim.org_id, p_backup: claim.id, p_table: next.table, p_offset: next.offset, p_limit: pageRows });
      for (const c of got?.chunks || []) {
        seen.add(c.table);
        // rows_text: each row as the database wrote it, so a number keeps every digit (JavaScript numbers hold about
        // 15). rows: parsed rows, for an older database.
        if (Array.isArray(c.rows_text)) {
          for (const r of c.rows_text) {
            if (typeof r !== 'string' || r[0] !== '{') throw new Error('unexpected row');
            await raw(`{"t":${JSON.stringify(c.table)},"r":${r}}`); rows += 1;
          }
        } else {
          for (const r of c.rows || []) { await line({ t: c.table, r }); rows += 1; }
        }
      }
      next = got?.next && typeof got.next === 'object' ? got.next : null;
    }
    await line({ end: true, rows, tables: seen.size });
    step = 'compressing';
    if (buffered) await writer.write(enc.encode(buffered));
    await writer.close();
    await drained;
    step = 'sealing';
    parts.push(await s.seal(pending, true));
  } catch (e) {
    drained.catch(() => {});
    try { await writer.abort(); } catch { /* already closed */ }
    const err = new Error(`Stopped while ${step}${step === 'reading the records' && seen.size ? ` (after ${seen.size} tables)` : ''}.`);
    err.cause = e;
    throw err;
  }
  const total = parts.reduce((n, p) => n + p.length, 0);
  const bytes = new Uint8Array(total);
  let o = 0; for (const p of parts) { bytes.set(p, o); o += p.length; }
  return { bytes, sha256: await sha256hex(bytes), rows, tables: seen.size, fingerprints: s.fingerprints };
}

/** Run one claimed backup to the end: export, store, finish, copy to the district, prune. Returns a short summary. */
export async function processBackup(claim, deps) {
  const { serviceRpc, storage, tokenKey, fetchFn, allowPrivate = false, log = () => {} } = deps;
  const copy = claim.kind === 'copy';                    // a full copy someone approved (0368): one sealed file for each table
  const path = `${claim.org_id}/${claim.id}.${copy ? 'tar' : 'k12b'}`;
  let made;
  try {
    made = await (copy ? exportCopy : exportDistrict)(serviceRpc, claim, deps);
    await storage.upload(path, made.bytes);
  } catch (e) {
    const msg = String(e?.message || '').startsWith('Stopped while') ? e.message : 'Stopped while storing the file.';
    log('backup failed', msg);
    await serviceRpc('_backup_finish', { p_org: claim.org_id, p_backup: claim.id, p_ok: false, p_error: msg });
    return { id: claim.id, ok: false, error: msg };
  }
  await serviceRpc('_backup_finish', { p_org: claim.org_id, p_backup: claim.id, p_ok: true, p_path: path, p_sha256: made.sha256,
    p_bytes: made.bytes.length, p_tables: made.tables, p_rows: made.rows, p_fingerprints: made.fingerprints });
  const out = { id: claim.id, ok: true, bytes: made.bytes.length, rows: made.rows, tables: made.tables, copied: null };

  // The district's own copy, when it chose its own storage and a second person approved it. A full copy goes to its
  // receiver only.
  const target = copy ? null : await serviceRpc('_backup_storage_target', { p_org: claim.org_id });
  if (target && target.endpoint) {
    try {
      const creds = JSON.parse(await decryptSecret(target.secret_enc, tokenKey));
      const name = `k12stack-backup-${new Date().toISOString().slice(0, 16).replace(/[-:T]/g, '')}-${claim.id.slice(0, 8)}.k12b`;
      const key = [target.prefix, name].filter(Boolean).join('/');
      await putObject({ ...target, ...creds }, key, made.bytes, { fetchFn, allowPrivate });
      await serviceRpc('_backup_copied', { p_org: claim.org_id, p_backup: claim.id, p_ok: true });
      out.copied = true;
    } catch (e) {
      const msg = /answered \d+/.test(String(e?.message)) ? e.message
        : /encrypted|TOKEN_ENCRYPTION_KEY|decrypt|JSON/i.test(String(e?.message)) ? 'The saved access key could not be read. Save it again.'
        : /private network|https|address/i.test(String(e?.message)) ? 'The storage address was refused: ' + e.message
        : 'The district\'s storage could not be reached.';
      await serviceRpc('_backup_copied', { p_org: claim.org_id, p_backup: claim.id, p_ok: false, p_error: msg });
      out.copied = false;
    }
  }
  await prune(claim.org_id, deps);
  return out;
}

/** Remove copies past the district's keep_count from the bucket, then mark them deleted. */
export async function prune(org, { serviceRpc, storage }) {
  const old = await serviceRpc('_backups_to_prune', { p_org: org });
  if (!Array.isArray(old) || !old.length) return 0;
  const ours = old.filter((b) => typeof b.path === 'string' && b.path.startsWith(org + '/') && /\.(k12b|tar)$/.test(b.path));
  if (ours.length) await storage.remove(ours.map((b) => b.path));
  // A row whose path isn't in the district's folder is marked too; it never had a file of its own.
  await serviceRpc('_backup_pruned', { p_org: org, p_ids: old.map((b) => b.id) });
  return old.length;
}

/**
 * The scheduled run: queue what is due in every district, then run what is queued. `orgs` are the district ids the
 * service key listed. `onlyOrg` limits the run to one district (a person's Run now). At most `most` backups per call.
 */
export async function runAll(orgs, deps, { onlyOrg = null, most = 5 } = {}) {
  const { serviceRpc } = deps;
  const list = (onlyOrg ? [onlyOrg] : orgs).filter((o) => UUID.test(String(o)));
  let queued = 0;
  if (!onlyOrg) for (const org of list) queued += Number(await serviceRpc('_backups_due', { p_org: org })) || 0;
  const done = [];
  // A full copy past its days goes on the hour, even in a district that has made no backup since (0368)
  if (!onlyOrg) for (const org of list) await prune(org, deps).catch(() => deps.log?.('could not delete old copies', org));
  for (const org of list) {
    while (done.length < most) {
      const claim = await serviceRpc('_backup_claim', { p_org: org });
      if (!claim || !claim.id) break;
      done.push(await processBackup(claim, deps));
    }
  }
  return { queued, ran: done.length, ok: done.filter((d) => d.ok).length, failed: done.filter((d) => !d.ok).length };
}

// ------------------------------------------------------------------ what a person asks for
/** Run now: request_backup as the person. The caller starts runAll for the person's district afterwards. */
export async function request(rpc) {
  return (await rpc('request_backup', {})) ?? { allowed: false, reason: 'No answer.' };
}

/** A one-minute link to a backup the person may download. */
export async function download(rpc, storage, body) {
  const id = String(body?.backup || '');
  if (!UUID.test(id)) return { status: 400, out: { allowed: false, reason: 'Which backup?' } };
  const ok = await rpc('backup_download', { p_backup: id });
  if (!ok?.allowed) return { status: 403, out: { allowed: false, reason: ok?.reason || 'Not allowed.' } };
  if (typeof ok.path !== 'string' || !/^[0-9a-f-]{36}\/[0-9a-f-]{36}\.k12b$/.test(ok.path)) {
    return { status: 500, out: { allowed: false, reason: 'That backup has no file.' } };
  }
  const url = await storage.signedUrl(ok.path, 60, ok.name);
  return { status: 200, out: { allowed: true, url, name: ok.name, sha256: ok.sha256, bytes: ok.bytes } };
}

/** Save the access key for the district's storage, encrypted before the database sees it. */
export async function storageKey(rpc, body, tokenKey) {
  const c = checkStorageKey(body);
  if (!c.ok) return { status: 400, out: { allowed: false, reason: c.reason } };
  const box = await encryptSecret(JSON.stringify(c.value), tokenKey);
  const r = await rpc('backup_storage_secret_save', { p_secret_enc: box });
  return { status: r?.allowed ? 200 : 403, out: r ?? { allowed: false, reason: 'No answer.' } };
}

/** ?do=run: only the database (x-k12-kick) starts the scheduled run. */
export async function runRoute(headers, kickSecret, listDistricts, deps) {
  if (!kickAllowed(headers, kickSecret)) return { status: 401, out: { error: 'Only the database starts a backup run.' } };
  return { status: 200, out: await runAll(await listDistricts(), deps) };
}
