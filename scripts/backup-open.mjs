#!/usr/bin/env node
// Open a sealed K12 Stack backup with the district's private key (migration 0289, docs/design/backups-and-mfa.md).
//   node scripts/backup-open.mjs FILE.k12b PRIVATE-KEY.json [--out DIR] [--sql FILE.sql]
// A district export: checks every segment (a changed or cut-off file is refused), then writes DIR/<table>.ndjson (one
// row per line) and DIR/manifest.json (district, backup, schema version, rows per table). --sql also writes a psql
// script that loads the rows into a K12 Stack database built from the same migrations.
// A whole-database dump sealed by scripts/district-server-backup.sh (kind pg_dump): writes DIR/<name>.dump, for
// pg_restore.
// The nightly full copy of the hosted database (scripts/full-backup.sh, kind full_backup): writes DIR/<name>.tar.gz;
// unpack it and follow docs/runbooks/restore-full-backup.md.
// The file is read into memory whole; for a dump larger than the computer's memory, open it on a bigger one.
import { readFileSync, writeFileSync, mkdirSync, openSync, writeSync, closeSync } from 'node:fs';
import { join, basename, resolve, dirname } from 'node:path';
import { gunzipSync } from 'node:zlib';
import { randomBytes, createHash } from 'node:crypto';
import { openSegments, readHeader } from '../app/backupcrypto.js';

const argv = process.argv.slice(2);
const opt = (name) => { const i = argv.indexOf(name); return i >= 0 ? argv[i + 1] : undefined; };
const [file, keyFile] = argv.filter((a, i) => !a.startsWith('--') && !['--out', '--sql'].includes(argv[i - 1]));
if (!file || !keyFile) {
  console.error('Usage: node scripts/backup-open.mjs FILE.k12b PRIVATE-KEY.json [--out DIR] [--sql FILE.sql]');
  process.exit(2);
}
const bytes = new Uint8Array(readFileSync(file));
const { header } = readHeader(bytes);
const outDir = resolve(opt('--out') || basename(file).replace(/\.k12b$/, '') + '-opened');
mkdirSync(outDir, { recursive: true, mode: 0o700 });
const parts = [];
for await (const p of openSegments(bytes, readFileSync(keyFile, 'utf8'))) parts.push(Buffer.from(p));
const plain = Buffer.concat(parts);

const EXT = { pg_dump: '.dump', file: '.bin', full_backup: '.tar.gz' };
if (header.kind in EXT) {
  const name = join(outDir, basename(file).replace(/\.k12b$/, '') + EXT[header.kind]);
  writeFileSync(name, plain, { mode: 0o600, flag: 'wx' });
  console.log(`Opened (${header.kind}, sealed ${header.created}): ${name}`);
  if (header.kind === 'pg_dump') console.log('Restore with: pg_restore --dbname=<empty database> --no-owner ' + name);
  if (header.kind === 'full_backup') console.log(`Unpack with: tar -xzf ${name} -C ${outDir}   then: node scripts/full-backup-verify.mjs ${outDir}   and follow docs/runbooks/restore-full-backup.md`);
  process.exit(0);
}

// A district export: gzip'd NDJSON. Each row is kept as the text the database wrote, never re-encoded, so numbers keep
// every digit (JSON.parse would round them to about 15).
const text = gunzipSync(plain).toString('utf8').split('\n').filter(Boolean);
const desc = JSON.parse(text[0]), end = JSON.parse(text.at(-1));
if (desc?.k12stack_backup !== 1 || !end?.end) throw new Error('The backup is incomplete: its first or last line is missing.');
if (!/^[0-9a-f-]{36}$/.test(String(desc.org))) throw new Error('The backup names no district.');
const byTable = new Map();
for (const l of text.slice(1, -1)) {
  const m = /^\{"t":("[a-z_][a-z0-9_]*"),"r":/.exec(l);
  if (!m || !l.endsWith('}')) throw new Error('The backup holds a line this tool does not read.');
  const t = JSON.parse(m[1]), r = l.slice(m[0].length, -1);
  if (r[0] !== '{') throw new Error('The backup holds a row this tool does not read.');
  if (!byTable.has(t)) byTable.set(t, []);
  byTable.get(t).push(r);
}
const rows = [...byTable.values()].reduce((n, r) => n + r.length, 0);
if (rows !== end.rows) throw new Error(`The backup says ${end.rows} rows but holds ${rows}.`);
// Not tables (0725): the district's sign-in accounts, its stored files, and a note when its files were too many to send.
const EXTRA = ['_auth_accounts', '_stored_files', '_stored_files_left_out'];
let fileCount = 0;
for (const [t, r] of byTable) {
  if (!/^[a-z_][a-z0-9_]*$/.test(t)) throw new Error('Unexpected table name in the backup: ' + t);
  if (t === '_stored_files') {
    for (const line of r) {
      const f = JSON.parse(line);
      const parts = String(f.path || '').split('/');
      if (!/^[a-z0-9-]{3,63}$/.test(String(f.bucket)) || parts[0] !== desc.org || parts.some((x) => !x || x === '.' || x === '..' || x.includes('\\')))
        throw new Error('The backup holds a stored file with a name this tool does not trust.');
      const bytes = Buffer.from(String(f.data_b64 || ''), 'base64');
      if (bytes.length !== f.bytes || createHash('sha256').update(bytes).digest('hex') !== f.sha256) throw new Error(`The stored file ${f.bucket}/${f.path} does not match its fingerprint.`);
      const to = join(outDir, 'files', f.bucket, ...parts);
      mkdirSync(dirname(to), { recursive: true, mode: 0o700 });
      writeFileSync(to, bytes, { mode: 0o600, flag: 'wx' });
      fileCount += 1;
    }
    continue;
  }
  writeFileSync(join(outDir, `${t === '_auth_accounts' ? 'sign-in-accounts' : t === '_stored_files_left_out' ? 'stored-files-left-out' : t}.ndjson`), r.join('\n') + '\n', { mode: 0o600 });
}
if (fileCount) console.log(`Stored files: ${fileCount}, in ${join(outDir, 'files')} (one folder for each storage bucket).`);
if (byTable.has('_auth_accounts')) console.log(`Sign-in accounts: ${byTable.get('_auth_accounts').length}, in sign-in-accounts.ndjson (no passwords or authenticator secrets; see docs/runbooks/district-backups.md).`);
if (byTable.has('_stored_files_left_out')) console.log('Some stored files were too many to send in this backup: see stored-files-left-out.ndjson.');
const manifest = { district: desc.org, backup: desc.backup, schema: desc.schema, created: desc.created,
  sealed_for: header.recipients.map((r) => r.fp), rows, tables: Object.fromEntries([...byTable].filter(([t]) => !EXTRA.includes(t)).map(([t, r]) => [t, r.length])),
  sign_in_accounts: byTable.get('_auth_accounts')?.length ?? 0, stored_files: fileCount };
writeFileSync(join(outDir, 'manifest.json'), JSON.stringify(manifest, null, 1) + '\n', { mode: 0o600 });
console.log(`Opened: ${rows} lines, ${Object.keys(manifest.tables).length} tables, district ${desc.org}, schema ${desc.schema}, into ${outDir}`);

const sqlFile = opt('--sql');
if (sqlFile) {
  const fd = openSync(sqlFile, 'wx', 0o600);
  const w = (s) => writeSync(fd, s);
  const D = '$';
  w(`-- K12 Stack district backup, as a psql script. Made by scripts/backup-open.mjs from ${basename(file)}.
-- District ${desc.org}, backup ${desc.backup}, made ${desc.created}, schema ${desc.schema}.
--
-- Load it only into a K12 Stack database built from the same migrations (the schema above), on a district server or
-- an empty database, as a superuser: it turns off triggers and foreign-key checks while it loads
-- (session_replication_role = replica), and runs in one transaction. A batch that can't load is skipped with a
-- warning (NOT LOADED, and the count shows -1) and the rest goes on; read the warnings before you rely on the result.
-- A row already there with the same primary key (made by a migration, such as a setting) takes the backup's values;
-- the count after each table says how many rows this script added or replaced.
-- Not in a backup, by design: sign-in secrets and device enrolments (AI keys, connection tokens, PIN, code and token
-- hashes, push subscriptions, the seal key, release keys); their credential columns are blank. Enrol those again.
-- Fields sealed with the district's encryption key stay sealed: put the district's key (Vault k12_sis_key) back first.
-- The district's stored files are in the files folder beside this script, and its sign-in accounts in
-- sign-in-accounts.ndjson: neither is loaded by this script (docs/runbooks/district-backups.md, Restoring).
\\set ON_ERROR_STOP on
begin;
set local session_replication_role = replica;
create function pg_temp.k12_load(t regclass, rows jsonb) returns bigint language plpgsql as ${D}f${D}
declare cols text; vals text; pk text; upd text; n bigint;
begin
  -- Columns in the backup (a credential column was left out on purpose, so its default applies). A json or jsonb
  -- column takes the value as it is (a JSON null stays a JSON null where the column can't be empty).
  select string_agg(quote_ident(a.attname), ', ' order by a.attnum),
         string_agg(case when a.atttypid = 'jsonb'::regtype then
                      format('case when r -> %L = ''null''::jsonb and not %L::boolean then null else r -> %L end', a.attname, a.attnotnull, a.attname)
                    when a.atttypid = 'json'::regtype then format('(r -> %L)::json', a.attname)
                    else 'p.' || quote_ident(a.attname) end, ', ' order by a.attnum)
    into cols, vals
    from pg_attribute a
   where a.attrelid = t and a.attnum > 0 and not a.attisdropped and a.attgenerated = ''
     and (rows -> 0) ? a.attname::text;
  -- A required credential column the backup left out (a link's token hash, a time clock's key hash) gets a fresh random
  -- value nobody knows, so the record comes back and the old link or device no longer works: enrol it again.
  select cols || coalesce(', ' || string_agg(quote_ident(a.attname), ', ' order by a.attnum), ''),
         vals || coalesce(', ' || string_agg('encode(sha256(convert_to(gen_random_uuid()::text || clock_timestamp()::text, ''UTF8'')), ''hex'')', ', ' order by a.attnum), '')
    into cols, vals
    from pg_attribute a
   where a.attrelid = t and a.attnum > 0 and not a.attisdropped and a.attgenerated = '' and a.attnotnull and not a.atthasdef
     and a.atttypid = 'text'::regtype and a.attname ~ '(hash|token|sha256)'
     and not (rows -> 0) ? a.attname::text;
  -- A row that is already there with the same primary key (one a migration made, such as a setting) takes the
  -- backup's values: the district's own choices win over the defaults.
  select string_agg(quote_ident(a.attname), ', ' order by a.attnum) into pk
    from pg_index i join pg_attribute a on a.attrelid = i.indrelid and a.attnum = any (i.indkey)
   where i.indrelid = t and i.indisprimary;
  select string_agg(format('%1$s = excluded.%1$s', x), ', ') into upd
    from unnest(string_to_array(cols, ', ')) x
   where pk is null or not (x = any (string_to_array(pk, ', ')));
  execute format('insert into %s (%s) overriding system value select %s from jsonb_array_elements(${D}1) r, lateral jsonb_populate_record(null::%s, r) p %s',
                 t, cols, vals, t,
                 case when pk is not null and upd is not null then format('on conflict (%s) do update set %s', pk, upd)
                      else 'on conflict do nothing' end) using rows;
  get diagnostics n = row_count;
  return n;
exception when others then
  raise warning 'NOT LOADED: % (%)', t, sqlerrm;
  return -1;
end ${D}f${D};
insert into public.organizations (id, name, slug)
  values ('${desc.org}', 'Restored district', 'restored-${String(desc.org).slice(0, 8)}') on conflict do nothing;
`);
  for (const [t, r] of byTable) {
    if (EXTRA.includes(t)) continue;
    for (let i = 0; i < r.length; i += 1000) {
      const json = '[' + r.slice(i, i + 1000).join(',') + ']';
      let tag; do { tag = 'k12_' + randomBytes(6).toString('hex'); } while (json.includes(D + tag + D));
      w(`select '${t}' as "table", pg_temp.k12_load('public.${t}', ${D}${tag}${D}${json}${D}${tag}${D}::jsonb) as added;\n`);
    }
  }
  w('commit;\n');
  closeSync(fd);
  console.log(`Load script: ${sqlFile}`);
}
