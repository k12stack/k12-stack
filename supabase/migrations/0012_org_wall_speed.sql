-- K12 Stack: make the organization wall fast. Written as org_id = current_org(), the policy can call current_org()
-- once per row, which made larger views (asset_status) time out. Wrapped in a sub-select, Postgres evaluates it once
-- per query (an "initPlan") and compares a constant. Same rule, same protection.
do $$
declare p record;
begin
  for p in select tablename from pg_policies where schemaname = 'public' and policyname = 'org_wall' loop
    execute format('alter policy org_wall on %I using (org_id = (select current_org())) with check (org_id = (select current_org()))', p.tablename);
  end loop;
end $$;
alter policy read_own_org on organizations using (id = (select current_org()));
alter policy read_org_stacks on org_stacks using (org_id = (select current_org()));
alter policy app_read on organizations using (id = (select current_org()));
alter policy app_all on org_stacks using (org_id = (select current_org())) with check (org_id = (select current_org()));
alter policy app_read on org_members using (org_id = (select current_org()));

-- New district tables get the fast form too
create or replace function _org_table(t regclass) returns void
language plpgsql set search_path = public as $$
begin
  if not exists (select 1 from pg_attribute where attrelid = t and attname = 'org_id' and not attisdropped) then
    execute format('alter table %s add column org_id uuid not null default current_org() references organizations(id) on delete cascade', t);
    execute format('create index on %s (org_id)', t);
  end if;
  execute format('alter table %s enable row level security', t);
  if not exists (select 1 from pg_policies where schemaname = 'public' and tablename = t::text and policyname = 'org_wall') then
    execute format('create policy org_wall on %s as restrictive for all to public using (org_id = (select current_org())) with check (org_id = (select current_org()))', t);
    execute format('create policy app_all on %s for all to k12_app using (true) with check (true)', t);
  end if;
  execute format('grant select, insert, update, delete on %s to k12_app', t);
end $$;
revoke all on function _org_table(regclass) from public;

-- The same for every other read policy: current_level(), current_person_id(), current_renter_org() and auth.uid()
-- now look up the organization too, so calling them once per row is slow. Evaluate them once per query instead.
do $$
declare p record; q text;
begin
  for p in select tablename, policyname, qual from pg_policies
            where schemaname = 'public' and qual is not null and with_check is null
              and qual ~ '(current_level|current_person_id|current_renter_org|current_org)\(\)|auth\.uid\(\)'
              and qual !~ '\(\s*SELECT\s+(current_level|current_person_id|current_renter_org|current_org|auth\.uid)\(' loop
    q := regexp_replace(p.qual, '\m(current_level|current_person_id|current_renter_org|current_org)\(\)', '(SELECT \1())', 'g');
    q := regexp_replace(q, '\mauth\.uid\(\)', '(SELECT auth.uid())', 'g');
    execute format('alter policy %I on %I using (%s)', p.policyname, p.tablename, q);
  end loop;
end $$;
