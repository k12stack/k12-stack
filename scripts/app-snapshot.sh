#!/usr/bin/env bash
# Rebuilds app/tests/snapshot.json (the data the app smoke test serves) from a local database that has every migration
# and the demo district loaded (scripts/load-demo.sh). Build that database with PGTZ=America/Chicago on a weekday or Saturday so
# last week's timesheets are waiting for approval. Usage: scripts/app-snapshot.sh <database>   (run as a user that can read it)
set -euo pipefail
db="${1:?database name}"
root="$(cd "$(dirname "$0")/.." && pwd)"
tables=$(grep -oh "sel('[a-z_]*'" "$root"/app/*.js "$root"/app/pages/*.js | sed "s/sel('//;s/'//" | sort -u)
q="select jsonb_build_object('__public', public_bond_dashboard())"
for t in $tables; do q="$q || jsonb_build_object('$t', (select coalesce(jsonb_agg(x), '[]') from $t x))"; done
psql -X -At -d "$db" -c "$q" > "$root/app/tests/snapshot.json"
echo "Wrote app/tests/snapshot.json ($(wc -c < "$root/app/tests/snapshot.json") bytes)"
