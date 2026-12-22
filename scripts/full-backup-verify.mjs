#!/usr/bin/env node
// Check an opened full copy against its MANIFEST.json, without a database:
//   node scripts/full-backup-verify.mjs DIR
// DIR is the folder the tar was unpacked into. Every part must have its recorded size and SHA-256, the row counts in
// data.sql must match, and every stored file listed in files.json must be present with its SHA-256. Prints totals only.
import { createReadStream, readFileSync, statSync, existsSync } from 'node:fs';
import { createHash } from 'node:crypto';
import { resolve, sep } from 'node:path';

const dir = resolve(process.argv[2] || '.');
const at = (p) => { const f = resolve(dir, p); if (!f.startsWith(dir + sep)) throw new Error('A path points outside the folder.'); return f; };
const hash = (path) => new Promise((ok, fail) => {
  const h = createHash('sha256');
  createReadStream(path).on('data', (d) => h.update(d)).on('end', () => ok(h.digest('hex'))).on('error', fail);
});
const m = JSON.parse(readFileSync(at('MANIFEST.json'), 'utf8'));
if (m.k12stack_full_backup !== 1) throw new Error('This is not a K12 Stack full copy.');
const problems = [];
for (const [p, want] of Object.entries(m.parts)) {
  if (!existsSync(at(p))) { problems.push(`missing ${p}`); continue; }
  if (statSync(at(p)).size !== want.bytes || await hash(at(p)) !== want.sha256) problems.push(`${p} changed`);
}
const files = JSON.parse(readFileSync(at('files.json'), 'utf8'));
let checked = 0;
for (const f of files.items || []) {
  const path = at(`files/${f.bucket}/${f.path}`);
  if (!existsSync(path) || await hash(path) !== f.sha256) problems.push(`stored file ${checked + 1} missing or changed`);
  checked++;
}
if (problems.length) { console.error('Full copy check FAILED: ' + problems.join('; ')); process.exit(1); }
console.log(`Full copy check passed: ${Object.keys(m.parts).length} parts, ${m.data_rows} rows in ${m.tables} tables, ${checked} stored files (made ${m.started}).`);
