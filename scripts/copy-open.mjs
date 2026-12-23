#!/usr/bin/env node
// Open a full copy of a district's records (migration 0368) with one of the district's backup key files.
//   node scripts/copy-open.mjs COPY.tar PRIVATE-KEY.json --out DIR
// Checks each sealed file against the manifest, then writes DIR/<table>.csv, a spreadsheet file, and DIR/<table>.ndjson,
// the rows exactly as the database wrote them (load another system from this one: a spreadsheet may round a long number,
// and a cell that starts like a formula has an apostrophe in front in the .csv).
import { readFileSync, writeFileSync, mkdirSync } from 'node:fs';
import { join, resolve } from 'node:path';
import { gunzipSync } from 'node:zlib';
import { createHash } from 'node:crypto';
import { pathToFileURL } from 'node:url';
import { openSegments } from '../app/backupcrypto.js';
import { csvText } from '../app/csv.js';

/** The files in a .tar this tool made: Map of name to bytes. */
export function readTar(bytes) {
  const files = new Map(), dec = new TextDecoder();
  for (let at = 0; at + 512 <= bytes.length && bytes[at];) {
    const text = (o, n) => dec.decode(bytes.subarray(at + o, at + o + n)).replace(/\0.*$/s, '').trim();
    const size = parseInt(text(124, 12), 8);
    if (!Number.isFinite(size) || at + 512 + size > bytes.length) throw new Error('The copy is cut off or damaged.');
    files.set(text(0, 100), bytes.subarray(at + 512, at + 512 + size));
    at += 512 + Math.ceil(size / 512) * 512;
  }
  return files;
}

/** Every table of a copy, checked and opened: yields {table, lines}. */
export async function* openCopy(bytes, keyText) {
  const files = readTar(bytes), m = files.get('manifest.json');
  if (!m) throw new Error('This is not a full copy: it has no manifest.');
  const manifest = JSON.parse(new TextDecoder().decode(m));
  if (manifest.k12stack_copy !== 1) throw new Error('This copy uses a format this tool does not know.');
  for (const f of manifest.files) {
    if (!/^[a-z_][a-z0-9_]*$/.test(f.table)) throw new Error('Unexpected table name in the copy.');
    const sealed = files.get(f.file);
    if (!sealed) throw new Error(`${f.file} is missing from the copy.`);
    if (createHash('sha256').update(sealed).digest('hex') !== f.sha256) throw new Error(`${f.file} is not the file the manifest lists.`);
    const parts = [];
    for await (const p of openSegments(sealed, keyText)) parts.push(Buffer.from(p));
    const lines = gunzipSync(Buffer.concat(parts)).toString('utf8').split('\n').filter(Boolean);
    if (lines.length !== f.rows) throw new Error(`${f.table} should hold ${f.rows} rows and holds ${lines.length}.`);
    yield { table: f.table, lines, manifest };
  }
}

/** A table's rows as a spreadsheet file. Numbers keep the digits the database wrote. */
export function linesToCsv(lines) {
  const rows = lines.map((l) => JSON.parse(l, (k, v, c) => (typeof v === 'number' && c?.source ? c.source : v)));
  const cols = [...new Set(rows.flatMap(Object.keys))];
  return csvText(cols, rows.map((r) => cols.map((c) => (r[c] == null ? '' : typeof r[c] === 'object' ? JSON.stringify(r[c]) : String(r[c])))));
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  const argv = process.argv.slice(2), i = argv.indexOf('--out');
  const out = i >= 0 ? argv[i + 1] : null, [file, key] = argv.filter((a, n) => i < 0 || (n !== i && n !== i + 1));
  if (!file || !key || !out) { console.error('Usage: node scripts/copy-open.mjs COPY.tar PRIVATE-KEY.json --out DIR'); process.exit(2); }
  const dir = resolve(out);
  mkdirSync(dir, { recursive: true, mode: 0o700 });
  let n = 0, rows = 0;
  for await (const t of openCopy(new Uint8Array(readFileSync(file)), readFileSync(key, 'utf8'))) {
    writeFileSync(join(dir, `${t.table}.ndjson`), t.lines.join('\n') + '\n', { mode: 0o600, flag: 'wx' });
    writeFileSync(join(dir, `${t.table}.csv`), linesToCsv(t.lines), { mode: 0o600, flag: 'wx' });
    n += 1; rows += t.lines.length;
  }
  console.log(`Opened: ${rows} rows in ${n} tables, into ${dir}. These files are not sealed: keep them where the district keeps its records.`);
}
