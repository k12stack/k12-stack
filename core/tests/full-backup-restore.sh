#!/usr/bin/env bash
# The restore test for the nightly full copy (scripts/full-backup.sh). On plain Postgres, with no network:
#   1. builds a source database: the Supabase stand-in (supabase_stub.sql) and made-up rows with awkward values
#      (sign-in accounts, Unicode, big numbers, bytes, JSON, nulls); with --full, every migration and the whole demo
#      district (scripts/load-demo.sh)
#   2. makes a sealed full copy of it (DUMP_TOOL=pg_dump), with stored files from a stand-in Storage server
#   3. opens the copy with the private key, checks it against its manifest, and restores it into an empty database
#      the way docs/runbooks/restore-full-backup.md says
#   4. compares every table, row for row (a checksum of each table's rows), and every stored file byte for byte
#   5. checks that a changed byte or the wrong key is refused, and that nothing unsealed was left behind
# Needs psql, createdb, dropdb and node 22, and either pg_dump/pg_dumpall of the server's major version
# (DUMP_TOOL=pg_dump, the default here) or the Supabase CLI with Docker (DUMP_TOOL=supabase, the nightly's own path;
# the restore then goes into a database that already has the Supabase stand-in, as a new Supabase project would).
#   bash core/tests/full-backup-restore.sh [--full]
set -euo pipefail
root="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$root"
full=0; [ "${1:-}" = --full ] && full=1
tool="${DUMP_TOOL:-pg_dump}"
src="k12_fullsrc_$$_$RANDOM"; dst="k12_fulldst_$$_$RANDOM"
tmp="$(mktemp -d "${TMPDIR:-/tmp}/k12-full-test.XXXXXX")"
fake_pid=""
cleanup() {
  [ -n "$fake_pid" ] && kill "$fake_pid" 2>/dev/null || true
  dropdb --if-exists "$src" >/dev/null 2>&1 || true
  dropdb --if-exists "$dst" >/dev/null 2>&1 || true
  cd "$tmp" 2>/dev/null && find . -mindepth 1 -delete; cd / && rmdir "$tmp" 2>/dev/null || true
}
trap cleanup EXIT
q() { psql -X -q -v ON_ERROR_STOP=1 "$@"; }

echo "== build the source database"
createdb "$src"
q -d "$src" -f core/tests/supabase_stub.sql >/dev/null
if [ "$full" = 1 ]; then
  for m in supabase/migrations/*.sql; do q -d "$src" -f "$m" >/dev/null 2>&1 || { echo "migration failed: $m"; exit 1; }; done
  q -d "$src" -f core/tests/helpers.sql >/dev/null 2>&1
  bash scripts/load-demo.sh "$src" >/dev/null
fi
q -d "$src" >/dev/null <<'SQL'
insert into auth.users (id, email, raw_user_meta_data) values
  ('00000000-0000-4000-8000-000000000001', 'made.up.one@example.test', '{"name":"Zoë Ñúñez 漢字"}'),
  ('00000000-0000-4000-8000-000000000002', 'made.up.two@example.test', '{}');
create schema if not exists fbtest;
create table fbtest.awkward (id bigint generated always as identity primary key, n numeric, big bigint, b bytea,
  j jsonb, t text, ts timestamptz, arr text[], who uuid references auth.users(id));
insert into fbtest.awkward (n, big, b, j, t, ts, arr, who) values
  (123456789012345678901234567890.123456789, 9223372036854775807, '\x00ff10', '{"a":[1,2,{"b":null}]}', E'tab\there\nnew line, \\ backslash', '2026-12-21 08:30:00+00', '{"x","y z"}', '00000000-0000-4000-8000-000000000001'),
  (null, -1, null, 'null', '', null, '{}', null);
insert into fbtest.awkward (n, t) select g, 'row ' || g from generate_series(1, 2500) g;
create table fbtest.child (id int primary key, parent bigint references fbtest.awkward(id) on delete cascade);
insert into fbtest.child values (1, 1), (2, 2);
insert into storage.buckets (id, name) values ('documents', 'documents');
insert into storage.objects (bucket_id, name, metadata) values ('documents', 'readme.txt', '{"size": 32}');
SQL

echo "== make a key pair and the sealed full copy"
mkdir -p "$tmp/keys" "$tmp/out"
node scripts/backup-keys.mjs --label "restore test" --dir "$tmp/keys" | grep '^k12bk1:' > "$tmp/keys/public.txt"
key="$(ls "$tmp"/keys/k12stack-backup-key-*.json)"
node core/tests/fake-storage.mjs test-service-key > "$tmp/fake.addr" & fake_pid=$!
for _ in $(seq 50); do [ -s "$tmp/fake.addr" ] && break; sleep 0.1; done
dburl="postgresql://${PGUSER:-$USER}${PGPASSWORD:+:$PGPASSWORD}@${PGHOST:-localhost}:${PGPORT:-5432}/$src"
log="$(OUT="$tmp/out/copy.k12b" BACKUP_KEYS_FILE="$tmp/keys/public.txt" DB_URL="$dburl" DUMP_TOOL="$tool" \
  SUPABASE_URL="$(cat "$tmp/fake.addr")" SUPABASE_SERVICE_ROLE_KEY=test-service-key bash scripts/full-backup.sh 2>&1)"
echo "$log"
if [ -n "${PGPASSWORD:-}" ] && grep -qF "$PGPASSWORD@" <<<"$log"; then echo "FAIL: the log shows the database password"; exit 1; fi
grep -q 'made.up\|Zoë\|readme' <<<"$log" && { echo "FAIL: the log shows data or a file name"; exit 1; }
if ls "${TMPDIR:-/tmp}"/k12-full-backup.* >/dev/null 2>&1; then echo "FAIL: an unsealed work folder was left behind"; exit 1; fi
grep -qa 'made.up.one@example.test' "$tmp/out/copy.k12b" && { echo "FAIL: the sealed file holds plain text"; exit 1; }

echo "== a changed byte and the wrong key are refused"
cp "$tmp/out/copy.k12b" "$tmp/out/bad.k12b"
size=$(stat -c %s "$tmp/out/bad.k12b")
printf '\x01' | dd of="$tmp/out/bad.k12b" bs=1 seek=$((size - 40)) conv=notrunc status=none
if node scripts/backup-open.mjs "$tmp/out/bad.k12b" "$key" --out "$tmp/bad" >/dev/null 2>&1; then echo "FAIL: a changed file opened"; exit 1; fi
node scripts/backup-keys.mjs --dir "$tmp/keys" >/dev/null
other="$(ls "$tmp"/keys/k12stack-backup-key-*.json | grep -v "$key")"
if node scripts/backup-open.mjs "$tmp/out/copy.k12b" "$other" --out "$tmp/wrong" >/dev/null 2>&1; then echo "FAIL: the wrong key opened it"; exit 1; fi

echo "== open, check, restore (docs/runbooks/restore-full-backup.md)"
node scripts/backup-open.mjs "$tmp/out/copy.k12b" "$key" --out "$tmp/open" >/dev/null
tar -xzf "$tmp/open/copy.tar.gz" -C "$tmp/open"
node scripts/full-backup-verify.mjs "$tmp/open"
createdb "$dst"
if [ "$tool" = supabase ]; then
  # As on a new Supabase project: its own schemas (auth, storage) and roles are there before the restore. Roles are
  # shared by the whole test server (another test may have made k12_app), so they load on their own here; on a new
  # project the runbook loads them in the same transaction.
  q -d "$dst" -f core/tests/supabase_stub.sql >/dev/null
  # The Supabase CLI dumps with Postgres 17, whose dumps set transaction_timeout; a Postgres 16 test server lacks it.
  if [ "$(psql -X -t -A -d "$dst" -c 'show server_version_num')" -lt 170000 ]; then
    sed -i '/^SET transaction_timeout = /d' "$tmp/open/schema.sql" "$tmp/open/data.sql" "$tmp/open/roles.sql"
  fi
  psql -X -q -d "$dst" -f "$tmp/open/roles.sql" >/dev/null 2>&1 || true
  q --single-transaction -d "$dst" -f "$tmp/open/schema.sql" -c 'set session_replication_role = replica' -f "$tmp/open/data.sql" >/dev/null
else
  # Roles live in the whole server and already exist here, so "already exists" is expected; everything else must load.
  psql -X -q -d "$dst" -f "$tmp/open/roles.sql" >/dev/null 2>&1 || true
  q --single-transaction -d "$dst" -f "$tmp/open/schema.sql" -c 'set session_replication_role = replica' -f "$tmp/open/data.sql" >/dev/null
fi

echo "== compare every table"
sums="select n.nspname || '.' || c.relname, (xpath('/row/c/text()', query_to_xml(format('select count(*) as c from %I.%I', n.nspname, c.relname), false, true, '')))[1]::text,
        (xpath('/row/m/text()', query_to_xml(format('select md5(coalesce(string_agg(x::text, %L order by x::text), %L)) as m from %I.%I x', E'\n', '', n.nspname, c.relname), false, true, '')))[1]::text
   from pg_class c join pg_namespace n on n.oid = c.relnamespace
  where c.relkind in ('r', 'p') and n.nspname not in ('pg_catalog', 'information_schema') and n.nspname not like 'pg_toast%'
  order by 1"
q -t -A -d "$src" -c "$sums" > "$tmp/src.txt"
q -t -A -d "$dst" -c "$sums" > "$tmp/dst.txt"
if ! diff -q "$tmp/src.txt" "$tmp/dst.txt" >/dev/null; then echo "FAIL: the restored database differs:"; diff "$tmp/src.txt" "$tmp/dst.txt" | head -20; exit 1; fi
tables=$(wc -l < "$tmp/src.txt"); rows=$(awk -F'|' '{s+=$2} END {print s}' "$tmp/src.txt")
# Identity columns carry on from where they were (the next id must not clash with a restored row).
q -d "$dst" -c "insert into fbtest.awkward (t) values ('after restore')" >/dev/null

echo "== compare the stored files"
[ -f "$tmp/open/files/documents/campus/12/plan ü.pdf" ] || { echo "FAIL: a stored file in a nested folder is missing"; exit 1; }
[ "$(stat -c %s "$tmp/open/files/documents/campus/12/deep/one.bin")" = 70000 ] || { echo "FAIL: a stored file changed size"; exit 1; }
[ ! -e "$tmp/open/files/district-backups" ] || { echo "FAIL: the district-backups bucket was copied"; exit 1; }
nfiles=$(find "$tmp/open/files" -type f | wc -l)
[ "$nfiles" = 4 ] || { echo "FAIL: expected 4 stored files, found $nfiles"; exit 1; }
# Put them back (the stand-in takes the uploads) and check each arrived with its bytes and type.
SUPABASE_URL="$(cat "$tmp/fake.addr")" SUPABASE_SERVICE_ROLE_KEY=test-service-key node scripts/full-backup-restore-files.mjs "$tmp/open"
node -e '
  const files = JSON.parse(require("fs").readFileSync(process.argv[1] + "/files.json", "utf8")).items;
  fetch(process.argv[2] + "/__uploaded", { headers: { apikey: "test-service-key", authorization: "Bearer test-service-key" } })
    .then((r) => r.json()).then((up) => {
      const bad = files.filter((f) => up[f.bucket + "/" + f.path]?.sha256 !== f.sha256 || up[f.bucket + "/" + f.path]?.type !== f.type);
      if (bad.length || Object.keys(up).length !== files.length) { console.error("FAIL: stored files did not go back as they were"); process.exit(1); }
    });' "$tmp/open" "$(cat "$tmp/fake.addr")"

echo "ok: restored $tables tables and $rows rows identically, 4 stored files out and back, tampering and the wrong key refused"
