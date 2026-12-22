#!/usr/bin/env node
// Describe the parts of a full copy (scripts/full-backup.sh), run in its work folder:
//   node scripts/full-backup-manifest.mjs STARTED DUMP_TOOL > MANIFEST.json
// Records the size and SHA-256 of every part, rows per table read from the COPY blocks of data.sql, and the stored-file
// count from files.json. A restore checks the parts against it (scripts/full-backup-verify.mjs). Table names stay in
// the manifest, which is sealed with the rest; the log line printed by full-backup.sh gives only totals.
import { createReadStream, readFileSync, statSync, existsSync } from 'node:fs';
import { createHash } from 'node:crypto';
import { createInterface } from 'node:readline';

const [started, tool] = process.argv.slice(2);
const PARTS = ['roles.sql', 'schema.sql', 'data.sql', 'history_schema.sql', 'history_data.sql', 'files.json'];

const hash = (path) => new Promise((ok, fail) => {
  const h = createHash('sha256');
  createReadStream(path).on('data', (d) => h.update(d)).on('end', () => ok(h.digest('hex'))).on('error', fail);
});

/** Rows per table: the lines between "COPY schema.table (...) FROM stdin;" and "\." */
async function copyCounts(path) {
  const counts = {};
  let table = null;
  for await (const line of createInterface({ input: createReadStream(path), crlfDelay: Infinity })) {
    if (table === null) {
      const m = /^COPY ("?[^ (]+"?\.)?("?[^ (]+"?) .*FROM stdin;$/.exec(line);
      if (m) { table = ((m[1] || '') + m[2]).replaceAll('"', ''); counts[table] = counts[table] ?? 0; }
    } else if (line === '\\.') table = null;
    else counts[table]++;
  }
  if (table !== null) throw new Error('data.sql ends inside a COPY block: the dump is cut off.');
  return counts;
}

const parts = {};
for (const p of PARTS) {
  if (!existsSync(p)) throw new Error(`Missing part: ${p}`);
  parts[p] = { bytes: statSync(p).size, sha256: await hash(p) };
}
const rows = await copyCounts('data.sql');
const files = JSON.parse(readFileSync('files.json', 'utf8'));
if (parts['schema.sql'].bytes === 0 || parts['data.sql'].bytes === 0) throw new Error('The schema or data dump is empty.');
process.stdout.write(JSON.stringify({
  k12stack_full_backup: 1, started, finished: new Date().toISOString(), dump_tool: tool,
  tables: Object.keys(rows).length, data_rows: Object.values(rows).reduce((a, b) => a + b, 0),
  files: files.included ? files.files : 0, files_included: !!files.included,
  parts, rows,
}, null, 1) + '\n');
