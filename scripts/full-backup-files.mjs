#!/usr/bin/env node
// Download every stored file of the hosted project into DIR/<bucket>/<path>, for the full copy (scripts/full-backup.sh).
//   SUPABASE_URL=... SUPABASE_SERVICE_ROLE_KEY=... node scripts/full-backup-files.mjs DIR > files.json
// Uses Supabase Storage's REST API with the service key (list buckets, list objects page by page, download each).
// Leaves out the district-backups bucket: its files are already sealed district copies (migration 0289).
// Prints {included, buckets, files, bytes, items:[{bucket, path, type, bytes, sha256}]} to standard output. The log (standard
// error) says only counts, never a file name, because the workflow's log is public.
import { mkdirSync, writeFileSync } from 'node:fs';
import { dirname, resolve, sep } from 'node:path';
import { createHash } from 'node:crypto';

const dir = resolve(process.argv[2] || 'files');
const base = (process.env.SUPABASE_URL || '').replace(/\/+$/, '');
const key = process.env.SUPABASE_SERVICE_ROLE_KEY || '';
// https only; plain http only to this computer (the restore test's stand-in for Storage).
if (!(/^https:\/\/[a-z0-9.-]+$/.test(base) || /^http:\/\/127\.0\.0\.1:\d+$/.test(base)) || !key) {
  console.error('Set SUPABASE_URL (https://...) and SUPABASE_SERVICE_ROLE_KEY.'); process.exit(2);
}
const SKIP = new Set(['district-backups']);
const headers = { apikey: key, Authorization: `Bearer ${key}` };

const call = async (path, init = {}) => {
  for (let attempt = 1; ; attempt++) {
    const r = await fetch(base + path, { ...init, headers: { ...headers, ...(init.headers || {}) } });
    if (r.ok) return r;
    if (attempt >= 3 || r.status < 500) throw new Error(`Storage answered ${r.status} for a ${init.method || 'GET'} request`);
    await new Promise((ok) => setTimeout(ok, 1000 * attempt));
  }
};
const enc = (p) => p.split('/').map(encodeURIComponent).join('/');

/** Every object in a bucket, walking folders (Storage lists one level at a time). */
async function* objects(bucket, prefix = '') {
  for (let offset = 0; ; offset += 1000) {
    const r = await call(`/storage/v1/object/list/${encodeURIComponent(bucket)}`, {
      method: 'POST', headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ prefix, limit: 1000, offset, sortBy: { column: 'name', order: 'asc' } }),
    });
    const page = await r.json();
    for (const item of page) {
      const path = prefix ? `${prefix}/${item.name}` : item.name;
      if (item.id === null || !item.metadata) yield* objects(bucket, path);   // a folder
      else yield { path, size: Number(item.metadata?.size ?? 0), type: String(item.metadata?.mimetype || 'application/octet-stream') };
    }
    if (page.length < 1000) return;
  }
}

mkdirSync(dir, { recursive: true, mode: 0o700 });
const buckets = (await (await call('/storage/v1/bucket')).json()).map((b) => b.id ?? b.name).filter((b) => !SKIP.has(b));
const items = [];
let bytes = 0;
for (const bucket of buckets) {
  for await (const o of objects(bucket)) {
    const target = resolve(dir, bucket, o.path);
    if (!target.startsWith(dir + sep)) throw new Error('A stored file name points outside the backup folder; stopping.');
    const body = Buffer.from(await (await call(`/storage/v1/object/${encodeURIComponent(bucket)}/${enc(o.path)}`)).arrayBuffer());
    mkdirSync(dirname(target), { recursive: true, mode: 0o700 });
    writeFileSync(target, body, { mode: 0o600, flag: 'wx' });
    items.push({ bucket, path: o.path, type: o.type, bytes: body.length, sha256: createHash('sha256').update(body).digest('hex') });
    bytes += body.length;
  }
}
console.error(`Stored files: ${items.length} in ${buckets.length} buckets, ${bytes} bytes`);
process.stdout.write(JSON.stringify({ included: true, buckets: buckets.length, files: items.length, bytes, items }) + '\n');
