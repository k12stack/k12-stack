#!/usr/bin/env node
// Seal a file (or standard input) to one or more district backup public keys (migration 0289).
//   node scripts/backup-seal.mjs --out FILE.k12b (--in FILE | --stdin) --key k12bk1:... [--key ...] [--key-file F]
//        [--kind pg_dump] [--label TEXT]
// --key-file holds one public key per line. Used by scripts/district-server-backup.sh to seal a pg_dump as it is made,
// so the dump never touches the disk unsealed. Open with scripts/backup-open.mjs. The output is written to
// FILE.k12b with mode 600 and is complete only when this exits 0 (a cut-off input leaves a file that fails to open).
import { openSync, closeSync, writeSync, readFileSync, createReadStream } from 'node:fs';
import { sealer, SEGMENT } from '../app/backupcrypto.js';

const argv = process.argv.slice(2);
const many = (name) => argv.flatMap((a, i) => (a === name && argv[i + 1] ? [argv[i + 1]] : []));
const one = (name) => many(name)[0];
const keys = [...many('--key'), ...many('--key-file').flatMap((f) => readFileSync(f, 'utf8').split(/\s+/).filter((l) => l.startsWith('k12bk1:')))];
const out = one('--out');
if (!out || !keys.length || (!one('--in') && !argv.includes('--stdin'))) {
  console.error('Usage: node scripts/backup-seal.mjs --out FILE.k12b (--in FILE | --stdin) --key k12bk1:... [--key ...] [--key-file F] [--kind pg_dump]');
  process.exit(2);
}
const s = await sealer(keys, { kind: one('--kind') || 'file', label: one('--label') || undefined });
const fd = openSync(out, 'wx', 0o600);
const write = (bytes) => { let o = 0; while (o < bytes.length) o += writeSync(fd, bytes, o, bytes.length - o); };
write(s.head);
let pending = Buffer.alloc(0);
const take = async (chunk) => {
  pending = pending.length ? Buffer.concat([pending, chunk]) : Buffer.from(chunk);
  while (pending.length > SEGMENT) { write(await s.seal(pending.subarray(0, SEGMENT), false)); pending = pending.subarray(SEGMENT); }
};
const input = argv.includes('--stdin') ? process.stdin : createReadStream(one('--in'), { highWaterMark: SEGMENT });
for await (const chunk of input) await take(chunk);
write(await s.seal(pending, true));
closeSync(fd);
console.error(`Sealed to ${s.fingerprints.join(', ')}: ${out}`);
