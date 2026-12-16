#!/usr/bin/env bash
# Runs SQL tests, each file in its own throwaway Postgres database.
# Usage:
#   core/tests/run.sh                                   # every test file
#   core/tests/run.sh stacks/finance/tests/*.test.sql   # just the stack you touched
# Needs psql, createdb and dropdb pointed at a Postgres 16 server (set PGHOST/PGUSER etc. as needed).
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
root="$(cd "$here/../.." && pwd)"
cd "$root"
if [ "$#" -gt 0 ]; then files=("$@"); else
  shopt -s nullglob
  files=(core/tests/*.test.sql stacks/*/tests/*.test.sql)
fi

# Fails on any ERROR, even when psql itself kept going, so a broken migration can't pass quietly. Fails on psql's own
# errors too (a \gset that found no row stops the file): a test that stopped early is not a test that passed.
run() { local out
        out=$(psql -X -q -t -A -o /dev/null -v ON_ERROR_STOP=1 -d "$db" -f "$1" 2>&1 \
              | sed -E 's/^psql:[^ ]+ (NOTICE|ERROR):  /\1: /' \
              | grep -v -e 'already exists, skipping' -e 'does not exist, skipping' -e 'has already been granted membership')
        [ -n "$out" ] && printf '%s\n' "$out"
        ! printf '%s\n' "$out" | grep -q -e '^ERROR' -e '^psql:[^ ]* error: '; }

failed=0
for f in "${files[@]}"; do
  db="k12_test_$$_$RANDOM"
  createdb "$db"
  echo "== $f"
  if ( set -o pipefail
       run core/tests/supabase_stub.sql
       for m in supabase/migrations/*.sql; do run "$m"; done
       # The demo district is loaded alone, as on a demo project; every other test gets the test district
       case "$f" in *demo.test.sql) run core/tests/helpers.sql ;; *) run core/tests/seed.sql ;; esac
       # Stack tests get the shared fixture, unless the file runs on the demo district or opts out with a
       # "-- fixture: none" line (tests written against core/tests/seed.sql alone).
       case "$f" in *demo.test.sql) ;; stacks/*) grep -q '^-- fixture: none' "$f" || run stacks/tests/fixture.sql ;; esac
       run "$f" ); then :; else failed=1; fi
  dropdb --if-exists "$db" >/dev/null 2>&1 || true
  [ "$failed" = 0 ] || { echo "FAILED: $f"; exit 1; }
done
echo "All SQL tests passed (${#files[@]} files)."
