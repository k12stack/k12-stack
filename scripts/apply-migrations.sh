#!/usr/bin/env bash
# Applies the repo's numbered migrations that a database doesn't have yet, in order, one transaction each.
# Used by .github/workflows/apply-migrations.yml for production (audit T-07, docs/audits/2026-11-schema-drift.md step 6).
#
# Usage: DATABASE_URL=... scripts/apply-migrations.sh [--apply] [--through 0082] [--rerun 0083,0084]
#   without --apply   lists what would run and changes nothing
#   --through N       stops after migration N (default: every file in supabase/migrations)
#   --rerun A,B       after the pending ones, runs these again (for migrations that sweep every function, when
#                     earlier-numbered migrations were applied after them)
#
# What counts as applied: a row in supabase_migrations.schema_migrations whose name starts with the file's four digits,
# or a number at or below the baseline. Production's structure was verified equal to repo 0001-0066 on 2026-11-29
# (drift report section 2), so the baseline is 0066. Each applied file is recorded in the same transaction as its SQL:
# a failure leaves neither the change nor the record, and the run stops there.
set -euo pipefail
: "${DATABASE_URL:?Set DATABASE_URL to the database connection string}"
baseline="${BASELINE:-0066}"; apply=0; through=9999; rerun=""
while [ "$#" -gt 0 ]; do case "$1" in
  --apply) apply=1 ;; --through) through="$2"; shift ;; --rerun) rerun="$2"; shift ;;
  *) echo "Unknown option $1" >&2; exit 2 ;; esac; shift; done
[[ "$through" =~ ^[0-9]{4}$ ]] || { echo "--through takes four digits, for example 0082" >&2; exit 2; }
[[ -z "$rerun" || "$rerun" =~ ^[0-9]{4}(,[0-9]{4})*$ ]] || { echo "--rerun takes four-digit numbers separated by commas" >&2; exit 2; }
root="$(cd "$(dirname "$0")/.." && pwd)"
q() { psql -X -q -At -v ON_ERROR_STOP=1 -d "$DATABASE_URL" "$@"; }

applied=$(q -c "select distinct left(name, 4) from supabase_migrations.schema_migrations where name ~ '^[0-9]{4}_'")
record="insert into supabase_migrations.schema_migrations (version, name, created_by)
  select greatest(to_char(clock_timestamp() at time zone 'utc', 'YYYYMMDDHH24MISS'), ((select max(version) from supabase_migrations.schema_migrations)::bigint + 1)::text), :'name', 'scripts/apply-migrations.sh'"

run_file() {   # file, name to record
  echo "== applying $(basename "$1")"
  printf '%s\n' "$record" | q --single-transaction -v name="$2" -f "$1" -f - >/dev/null
}
find_file() { ls "$root"/supabase/migrations/"$1"_*.sql 2>/dev/null | head -1; }

pending=()
for f in "$root"/supabase/migrations/[0-9][0-9][0-9][0-9]_*.sql; do
  n="$(basename "$f" | cut -c1-4)"
  [ "$((10#$n))" -le "$((10#$baseline))" ] && continue
  [ "$((10#$n))" -gt "$((10#$through))" ] && continue
  grep -qx "$n" <<<"$applied" && continue
  pending+=("$f")
done

echo "Baseline $baseline. Already recorded: $(tr '\n' ' ' <<<"$applied")"
echo "Pending (${#pending[@]}):"; for f in "${pending[@]}"; do echo "  $(basename "$f")"; done
[ -n "$rerun" ] && echo "Then run again: $rerun"
if [ "$apply" = 0 ]; then echo "Dry run: nothing was changed. Run again with --apply."; exit 0; fi

for f in "${pending[@]}"; do run_file "$f" "$(basename "$f" .sql)"; done
IFS=, read -ra again <<<"$rerun"
for n in "${again[@]}"; do
  f="$(find_file "$n")"; [ -n "$f" ] || { echo "No migration numbered $n" >&2; exit 1; }
  run_file "$f" "$(basename "$f" .sql) (run again)"
done
echo "Done. $(q -c "select count(*) || ' migration records; last: ' || max(name) from supabase_migrations.schema_migrations where name ~ '^[0-9]{4}_'")"
