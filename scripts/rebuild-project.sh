#!/usr/bin/env bash
# Rebuilds a demo project from empty: drops the application schema, applies every migration from 0001, loads the
# demo district. The result is identical to a database built for the first time.
# Demo projects only. Usage: scripts/rebuild-project.sh <database or connection string>
#
# Why this exists rather than scripts/load-demo.sh. The demo district's contents are produced by migrations AND
# seed files together: migrations insert the role catalog, authority rules, settings defaults, legal baselines and
# the reference catalogs into the district, and the seed files assume all of it is already there. So emptying just
# the district and re-running the seed does not work -- demo.sql fails on role_assignments_role_fkey, because
# `roles` is seeded by a migration. The only way to a pristine district is to rebuild the schema with it.
#
# It also fixes what a re-run cannot: rows that exist only as a side effect of a server function. The journal
# entries the ledger needs exist because approve_invoice and release_payment_run fired the posting rules. A district
# seeded before BF-02 has approved invoices, released payments and an empty ledger, and the seed guards skip the
# work as already done. Starting from empty runs those flows again in the right order.
#
# What it does NOT touch: the auth schema and its users, the extensions schema, the cron schema, or the k12_app
# role (0011 creates it only if missing). Anonymous demo visitors keep their logins; their sandboxes are gone, and
# start_demo gives each a fresh one on the next click.
set -euo pipefail
db="${1:?database name or connection string}"
root="$(cd "$(dirname "$0")/.." && pwd)"
q() { psql -X -q -At -v ON_ERROR_STOP=1 -d "$db" "$@"; }

# The gate, checked against the database itself and before anything is dropped.
#
# Not "is there an org of kind district", which is what I tried first and which is wrong here. A build from empty
# always passes through that state: 0011 creates the district with its kind taken from settings.demo_mode, which is
# false until demo.sql sets it, so the org is 'district' until the seed reaches its 16th line. Gating on kind alone
# means a rebuild that fails anywhere in between can never be retried -- which is exactly what happened to me.
#
# A real district always has staff; an org that 0011 has just created has none. So the test is whether any
# district-kind organization has a person in it. That refuses a live district and lets a half-finished rebuild be
# run again.
real=$(q -c "select count(*) from organizations o where o.kind = 'district'
               and exists (select 1 from people p where p.org_id = o.id)" 2>/dev/null || echo 0)
if [ "$real" != "0" ]; then
  echo "Refusing: this database holds $real staffed organization(s) of kind 'district'." >&2
  echo "This drops every table and rebuilds. It is for demo projects only." >&2
  exit 1
fi
echo "No staffed district on this database."

# Dropped table by table, not with one `drop schema public cascade`. That takes a lock on every object in the
# schema inside a single transaction -- 238 tables plus their indexes, policies and triggers -- and Postgres gives
# up with "out of shared memory / you might need to increase max_locks_per_transaction", which is not a setting
# this script can change. One statement per table lets each commit and release its locks. By the time the schema
# itself is dropped there is almost nothing left in it.
echo "== dropping the application schema, table by table"
tables=$(q -c "select count(*) from pg_tables where schemaname = 'public'")
echo "   $tables tables to drop"
q -c "select 'drop table if exists public.' || quote_ident(tablename) || ' cascade;' from pg_tables where schemaname = 'public'" \
  | psql -X -q -v ON_ERROR_STOP=1 -d "$db" -f -
left=$(q -c "select count(*) from pg_tables where schemaname = 'public'")
[ "$left" = "0" ] || { echo "Refusing to continue: $left table(s) still in public." >&2; exit 1; }

q <<'SQL'
-- Near-empty now: views, functions, types and sequences go with the schema in one go, well under the lock ceiling.
drop schema if exists public cascade;
create schema public;
-- Supabase's own defaults for a fresh public schema
grant usage on schema public to public;
grant all on schema public to postgres;
do $$ begin
  if exists (select 1 from pg_roles where rolname = 'anon') then
    execute 'grant usage on schema public to anon, authenticated, service_role';
  end if;
end $$;
-- 0045 lives here; its pg_cron job is unscheduled and rescheduled by that migration, so it needs no care
drop schema if exists ops cascade;
-- so apply-migrations.sh treats every numbered file as pending
truncate supabase_migrations.schema_migrations;
SQL

echo "== applying every migration from 0001"
BASELINE=0000 DATABASE_URL="$db" bash "$root/scripts/apply-migrations.sh" --apply | tail -3

echo "== loading the demo district"
PGTZ="${PGTZ:-America/Chicago}" bash "$root/scripts/load-demo.sh" "$db"

echo "== what is there now"
q -c "select 'migrations     = ' || count(*) from supabase_migrations.schema_migrations
      union all select 'journal entries = ' || count(*) from journal_entries
      union all select 'bank lines      = ' || count(*) from bank_lines
      union all select 'classes         = ' || count(*) from classes
      union all select 'students        = ' || count(*) from students
      union all select 'demo logins     = ' || count(*) from demo_personas
      union all select 'sandboxes       = ' || count(*) from organizations where kind = 'sandbox'"

# A sandbox clone is what every stack does on the first click, and it is what kept breaking. Prove it here rather
# than finding out by clicking: clone the district, count what landed, then abandon the whole thing.
echo "== proving a sandbox clone works"
q -c "
create or replace function pg_temp.probe() returns text language plpgsql as \$\$
declare tpl organizations; o uuid; n int;
begin
  begin
    select * into tpl from organizations where kind = 'demo' limit 1;
    insert into organizations (name, slug, kind, expires_at, terms_accepted_at, public_slug_dashboard, seeded_at)
      values (tpl.name, 'probe-' || substr(md5(gen_random_uuid()::text), 1, 12), 'sandbox',
              now() + interval '1 hour', now(), true, now()) returning id into o;
    insert into org_stacks (org_id, stack_id) select o, stack_id from org_stacks where org_id = tpl.id;
    perform _clone_org(tpl.id, o, make_interval(days => (current_date - tpl.seeded_at::date)));
    select count(*) into n from records where org_id = o;
    raise exception 'PROBE a sandbox clone copied % records', n;
  exception when others then
    if sqlerrm like 'PROBE%' then return sqlerrm; end if;
    return 'SANDBOX CLONE FAILED: ' || sqlerrm;
  end;
end \$\$;
select pg_temp.probe();"
echo "Done."
