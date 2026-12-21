#!/usr/bin/env node
// Put the stored files of an opened full copy back into a Supabase project (docs/runbooks/restore-full-backup.md):
//   SUPABASE_URL=https://<new>.supabase.co SUPABASE_SERVICE_ROLE_KEY=... node scripts/full-backup-restore-files.mjs DIR
// DIR is the unpacked copy. Run it after the database restore: the buckets and the files' records came back with the
// data, and this uploads each file's bytes to its own bucket and path (replacing what is there), checking its SHA-256
// first. Prints counts only.
import { readFileSync } from 'node:fs';
import { createHash } from 'node:crypto';
import { resolve, sep } from 'node:path';

const dir = resolve(process.argv[2] || '.');
const base = (process.env.SUPABASE_URL || '').replace(/\/+$/, '');
const key = process.env.SUPABASE_SERVICE_ROLE_KEY || '';
if (!(/^https:\/\/[a-z0-9.-]+$/.test(base) || /^http:\/\/127\.0\.0\.1:\d+$/.test(base)) || !key) {
  console.error('Set SUPABASE_URL (https://...) and SUPABASE_SERVICE_ROLE_KEY for the project you are restoring into.'); process.exit(2);
}
const list = JSON.parse(readFileSync(resolve(dir, 'files.json'), 'utf8'));
if (!list.included) { console.log('This copy holds no stored files.'); process.exit(0); }
const headers = { apikey: key, Authorization: `Bearer ${key}` };
const enc = (p) => p.split('/').map(encodeURIComponent).join('/');
const have = new Set((await (await fetch(`${base}/storage/v1/bucket`, { headers })).json()).map((b) => b.id ?? b.name));
let done = 0, made = 0;
for (const f of list.items) {
  const path = resolve(dir, 'files', f.bucket, f.path);
  if (!path.startsWith(resolve(dir, 'files') + sep)) throw new Error('A stored file name points outside the copy; stopping.');
  const body = readFileSync(path);
  if (createHash('sha256').update(body).digest('hex') !== f.sha256) throw new Error(`Stored file ${done + 1} does not match the copy's record; stopping.`);
  if (!have.has(f.bucket)) {   // only if the database restore did not bring the bucket back
    const r = await fetch(`${base}/storage/v1/bucket`, { method: 'POST', headers: { ...headers, 'Content-Type': 'application/json' },
      body: JSON.stringify({ id: f.bucket, name: f.bucket, public: false }) });
    if (!r.ok) throw new Error(`Could not make a bucket (${r.status}).`);
    have.add(f.bucket); made++;
  }
  for (let attempt = 1; ; attempt++) {
    const r = await fetch(`${base}/storage/v1/object/${encodeURIComponent(f.bucket)}/${enc(f.path)}`, {
      method: 'POST', headers: { ...headers, 'Content-Type': f.type || 'application/octet-stream', 'x-upsert': 'true' }, body });
    if (r.ok) break;
    if (attempt >= 3 || r.status < 500) throw new Error(`Upload ${done + 1} was refused (${r.status}).`);
    await new Promise((ok) => setTimeout(ok, 1000 * attempt));
  }
  done++;
}
console.log(`Restored ${done} stored files${made ? ` (made ${made} buckets, made private: check their settings)` : ''}.`);
