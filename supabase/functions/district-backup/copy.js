// A full copy of one district's records (migration 0368, docs/work-orders/2026-12-23-downloads-and-assets.md): one sealed
// file for each table and a manifest, together in one .tar. It reads through the same _backup_chunk as a backup, behind the
// district's wall, and seals to the same backup keys (_shared/backupcrypto.js), so only the district can open it.
//
//   manifest.json          the district, when, the keys it is sealed for, and for each table its file, rows and SHA-256.
//                          Names of tables and counts only, never a value from a row.
//   tables/<table>.k12b    gzip of one JSON row per line, as the database wrote it, sealed
//
// scripts/copy-open.mjs opens it and writes a spreadsheet file for each table.

import { sealer, SEGMENT, sha256hex } from '../_shared/backupcrypto.js';

const enc = new TextEncoder();
const NAME = /^[a-z_][a-z0-9_]*$/;

/** One ustar entry: a 512-byte header, the bytes, and padding to 512. */
export function tarEntry(name, bytes, seconds) {
  if (enc.encode(name).length > 100) throw new Error('A file name in the copy is too long.');
  const h = new Uint8Array(512);
  const put = (text, at) => h.set(enc.encode(text), at);
  const oct = (n, len) => n.toString(8).padStart(len - 1, '0') + '\0';
  put(name, 0); put(oct(0o600, 8), 100); put(oct(0, 8), 108); put(oct(0, 8), 116);
  put(oct(bytes.length, 12), 124); put(oct(seconds, 12), 136); put('        ', 148); put('0', 156); put('ustar\u000000', 257);
  put(h.reduce((n, b) => n + b, 0).toString(8).padStart(6, '0') + '\0 ', 148);
  return [h, bytes, new Uint8Array((512 - (bytes.length % 512)) % 512)];
}

async function gzip(text) {
  const s = new Blob([text]).stream().pipeThrough(new CompressionStream('gzip'));
  return new Uint8Array(await new Response(s).arrayBuffer());
}

async function sealWhole(keys, meta, plain) {
  const s = await sealer(keys, meta), parts = [s.head];
  let at = 0;
  do { const end = Math.min(at + SEGMENT, plain.length); parts.push(await s.seal(plain.subarray(at, end), end === plain.length)); at = end; } while (at < plain.length);
  return { bytes: join(parts), fingerprints: s.fingerprints };
}
const join = (parts) => { const out = new Uint8Array(parts.reduce((n, p) => n + p.length, 0)); let o = 0; for (const p of parts) { out.set(p, o); o += p.length; } return out; };

/** Returns {bytes (the .tar), sha256, rows, tables, fingerprints}. An error says which step, never a value. */
export async function exportCopy(serviceRpc, claim, { pageRows = 2000, now = new Date() } = {}) {
  const keys = (claim.keys || []).map((k) => k.public_key);
  if (!keys.length) throw new Error('Stopped while sealing: the district has no approved backup key.');
  const seconds = Math.floor(now.getTime() / 1000);
  const files = [], out = [];
  let open = null, rows = 0, fingerprints = [];
  const finish = async () => {
    if (!open) return;
    const sealed = await sealWhole(keys, { kind: 'district_copy', org: claim.org_id, backup: claim.id, schema: claim.schema_version ?? 'unknown', table: open.table }, await gzip(open.lines.join('\n') + '\n'));
    const file = `tables/${open.table}.k12b`;
    files.push({ table: open.table, file, rows: open.lines.length, bytes: sealed.bytes.length, sha256: await sha256hex(sealed.bytes) });
    out.push(...tarEntry(file, sealed.bytes, seconds));
    rows += open.lines.length; fingerprints = sealed.fingerprints; open = null;
  };
  try {
    let next = { table: 1, offset: 0 }, guard = 0;
    while (next) {
      if (++guard > 1_000_000) throw new Error('too many pieces');
      const got = await serviceRpc('_backup_chunk', { p_org: claim.org_id, p_backup: claim.id, p_table: next.table, p_offset: next.offset, p_limit: pageRows });
      for (const c of got?.chunks || []) {
        if (!NAME.test(String(c.table)) || !Array.isArray(c.rows_text)) throw new Error('unexpected piece');
        if (open?.table !== c.table) { await finish(); open = { table: c.table, lines: [] }; }
        for (const r of c.rows_text) { if (typeof r !== 'string' || r[0] !== '{') throw new Error('unexpected row'); open.lines.push(r); }
      }
      next = got?.next && typeof got.next === 'object' ? got.next : null;
    }
    await finish();
  } catch (e) {
    const err = new Error(`Stopped while reading the records${files.length ? ` (after ${files.length} tables)` : ''}.`);
    err.cause = e;
    throw err;
  }
  const manifest = { k12stack_copy: 1, district: claim.org_id, copy: claim.id, schema: claim.schema_version ?? 'unknown', made: now.toISOString(),
    sealed_for: fingerprints, rows, files,
    not_in_it: 'Passwords, sign-in secrets and device enrolments, saved keys, backup keys and uploaded files. Fields sealed with the district\'s encryption key stay sealed.' };
  const all = join([...tarEntry('manifest.json', enc.encode(JSON.stringify(manifest, null, 1) + '\n'), seconds), ...out, new Uint8Array(1024)]);
  return { bytes: all, sha256: await sha256hex(all), rows, tables: files.length, fingerprints };
}

/** A one-minute link for the person named on the request. The database decides who that is. */
export async function downloadCopy(rpc, storage, body) {
  const id = String(body?.copy || '');
  if (!/^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$/.test(id)) return { status: 400, out: { allowed: false, reason: 'Which copy?' } };
  const ok = await rpc('district_copy_download', { p_copy: id });
  if (!ok?.allowed) return { status: 403, out: { allowed: false, reason: ok?.reason || 'Not allowed.' } };
  if (typeof ok.path !== 'string' || !/^[0-9a-f-]{36}\/[0-9a-f-]{36}\.tar$/.test(ok.path)) return { status: 500, out: { allowed: false, reason: 'That copy has no file.' } };
  return { status: 200, out: { allowed: true, url: await storage.signedUrl(ok.path, 60, ok.name), name: ok.name, sha256: ok.sha256, bytes: ok.bytes } };
}
