#!/usr/bin/env bash
# A sealed copy of the WHOLE hosted database (and its stored files), for the founder to keep. Free: it runs in GitHub
# Actions (.github/workflows/nightly-full-backup.yml) and needs no paid Supabase plan. docs/runbooks/restore-full-backup.md
# says how to restore it; docs/security.md › Backups says why it exists (founder, 2026-12-21: no paid plan until revenue,
# "Add the full copy").
#
# What is in it (one gzip-compressed tar, sealed with scripts/backup-seal.mjs to the backup public keys):
#   roles.sql, schema.sql, data.sql   the database, as Supabase's own backup-and-restore guide makes them
#                                     (supabase db dump; https://supabase.com/docs/guides/platform/migrating-within-supabase/backup-restore,
#                                     read 2026-12-21): every schema K12 Stack uses, sign-in accounts (auth) and all rows
#   history_schema.sql, history_data.sql   the migration history (supabase_migrations), so a restore knows its version
#   files/<bucket>/<path>             every stored file, except the district-backups bucket (already sealed copies)
#   MANIFEST.json                     what is inside: sizes and SHA-256 of every part, file counts, when it was made
# What is not: Vault's root key (sealed Vault secrets such as the district encryption key need it; see the runbook),
# the JWT signing keys, Auth provider settings, Edge Function secrets, and Vercel settings.
#
# Settings (environment):
#   OUT                 the sealed file to write (required; must not exist)
#   BACKUP_KEYS_FILE    a file with one or more backup public keys (k12bk1:...), one per line (required)
#   DB_URL              the database connection string (required). Its password never reaches the log.
#   DUMP_TOOL           supabase (default: the Supabase CLI, which runs pg_dump in Docker) or pg_dump (plain pg_dump;
#                       for a plain Postgres such as a district server)
#   SUPABASE_BIN        the Supabase CLI to run (default: supabase on the PATH; the workflow pins 3.7.0)
#   SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY   to include stored files (optional; without them, files are left out)
#   WORK                an empty folder for the unsealed parts while they are made (default: a new one under TMPDIR).
#                       It is emptied and removed before this ends, also on failure.
#
# The log says only sizes, counts and fingerprints: never a row, a file name or a secret (the repository is public).
set -euo pipefail
umask 077

here="$(cd "$(dirname "$0")" && pwd)"
: "${OUT:?Set OUT to the sealed file to write}"
: "${BACKUP_KEYS_FILE:?Set BACKUP_KEYS_FILE to a file of backup public keys}"
: "${DB_URL:?Set DB_URL to the database connection string}"
DUMP_TOOL="${DUMP_TOOL:-supabase}"
grep -q '^k12bk1:' "$BACKUP_KEYS_FILE" || { echo "No backup public key (k12bk1:...) in BACKUP_KEYS_FILE" >&2; exit 2; }
[ ! -e "$OUT" ] || { echo "OUT already exists" >&2; exit 2; }
case "$DUMP_TOOL" in supabase|pg_dump) ;; *) echo "DUMP_TOOL is supabase or pg_dump" >&2; exit 2 ;; esac

WORK="${WORK:-$(mktemp -d "${TMPDIR:-/tmp}/k12-full-backup.XXXXXX")}"
[ -d "$WORK" ] && [ -z "$(ls -A "$WORK")" ] || { echo "WORK must be an empty folder" >&2; exit 2; }
out_abs="$(cd "$(dirname "$OUT")" && pwd)/$(basename "$OUT")"
cd "$WORK"
# Empty and remove the work folder however this ends. It is the current folder, so the delete names "." only.
tidy() { cd "$WORK" 2>/dev/null && find . -mindepth 1 -delete; cd / && rmdir "$WORK" 2>/dev/null || true; }
trap tidy EXIT

started="$(date -u +%FT%TZ)"
if [ "$DUMP_TOOL" = supabase ]; then
  sb="${SUPABASE_BIN:-supabase}"
  # A failed dump's message, with any connection string taken out, then stop.
  fail() { sed -E 's#postgres(ql)?://[^ "]*#<db>#g' dump.err >&2; exit 1; }
  dump() { "$sb" db dump --remote="$DB_URL" "$@" >/dev/null 2>dump.err; }
  dump -f roles.sql --role-only || fail
  dump -f schema.sql || fail
  dump -f data.sql --use-copy --data-only -x "storage.buckets_vectors" -x "storage.vector_indexes" || fail
  # The migration history is in its own schema; an empty pair is fine where there is none.
  dump -f history_schema.sql --schema supabase_migrations || : > history_schema.sql
  dump -f history_data.sql --use-copy --data-only --schema supabase_migrations || : > history_data.sql
else
  # Plain Postgres: the same three parts from pg_dump/pg_dumpall.
  pg_dumpall --dbname="$DB_URL" --roles-only --no-role-passwords > roles.sql
  pg_dump --dbname="$DB_URL" --schema-only --no-owner --no-privileges > schema.sql
  pg_dump --dbname="$DB_URL" --data-only --no-owner --disable-triggers > data.sql
  : > history_schema.sql; : > history_data.sql
fi
rm -f dump.err

if [ -n "${SUPABASE_URL:-}" ] && [ -n "${SUPABASE_SERVICE_ROLE_KEY:-}" ]; then
  node "$here/full-backup-files.mjs" files > files.json
else
  mkdir files; echo '{"included": false, "reason": "SUPABASE_URL or SUPABASE_SERVICE_ROLE_KEY not set"}' > files.json
fi

node "$here/full-backup-manifest.mjs" "$started" "$DUMP_TOOL" > MANIFEST.json
tar -czf - MANIFEST.json roles.sql schema.sql data.sql history_schema.sql history_data.sql files.json files \
  | node "$here/backup-seal.mjs" --stdin --kind full_backup --label "K12 Stack full copy $started" --key-file "$BACKUP_KEYS_FILE" --out "$out_abs"
node -e "const m=require('./MANIFEST.json');console.log('Sealed full copy: '+m.data_rows+' rows in '+m.tables+' tables, '+m.files+' stored files, '+require('fs').statSync(process.argv[1]).size+' bytes sealed')" "$out_abs"
