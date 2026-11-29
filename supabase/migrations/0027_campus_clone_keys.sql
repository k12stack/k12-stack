-- 0027: campus columns follow the campus record when the demo district is copied into a sandbox.
-- _clone_org renumbers a column only when it has a foreign key, so these columns kept the template's campus
-- ids and every campus screen in a sandbox came up empty. Lists of campuses (uuid[]) are renumbered too.

-- 1. Foreign keys to the campus record
do $$ begin
  if not exists (select 1 from pg_constraint where conname = 'org_units_location_fkey') then
    alter table org_units add constraint org_units_location_fkey foreign key (location) references records(id) deferrable; end if;
  if not exists (select 1 from pg_constraint where conname = 'absences_campus_fkey') then
    alter table absences add constraint absences_campus_fkey foreign key (campus) references records(id) deferrable; end if;
  if not exists (select 1 from pg_constraint where conname = 'sub_jobs_campus_fkey') then
    alter table sub_jobs add constraint sub_jobs_campus_fkey foreign key (campus) references records(id) deferrable; end if;
  if not exists (select 1 from pg_constraint where conname = 'sub_favorites_campus_fkey') then
    alter table sub_favorites add constraint sub_favorites_campus_fkey foreign key (campus) references records(id) deferrable; end if;
end $$;

-- 2. _clone_org: renumber each id inside a uuid[] column (e.g. sub_profiles.campuses) when it was renumbered anywhere
do $$
declare src text; anchor text := $a$        elsif a.typ = 'date' then$a$;
begin
  src := pg_get_functiondef('_clone_org(uuid, uuid, interval)'::regprocedure);
  if position('uuid[] lists' in src) = 0 then
    if position(anchor in src) = 0 then raise exception '_clone_org changed: anchor not found'; end if;
    src := replace(src, anchor,
      $b$        elsif a.typ = 'uuid[]' then
          -- uuid[] lists: renumber each id that was renumbered in any table
          expr := format('coalesce((select array_agg(coalesce((select m.new from _clone_map m where m.old = u.e::text limit 1)::uuid, u.e) order by u.o) from unnest(t.%I) with ordinality u(e, o)), t.%I)', a.attname, a.attname);
$b$ || anchor);
    execute src;
  end if;
end $$;

-- 3. Sandboxes made before this fix: point their campus columns at their own campus records (matched by kind and key)
drop table if exists _campus_fix;
create temporary table _campus_fix as
  select s.org_id, t.id as old, s.id as new
    from records t join records s on s.kind = t.kind and s.key = t.key and s.org_id <> t.org_id
    join organizations o on o.id = s.org_id and o.kind = 'sandbox'
   where t.org_id = 'a0000000-0000-0000-0000-000000000001' and t.key is not null
     and t.id in (select location from org_units where org_id = t.org_id and location is not null);
update org_units u set location = f.new from _campus_fix f where u.org_id = f.org_id and u.location = f.old;
update absences a set campus = f.new from _campus_fix f where a.org_id = f.org_id and a.campus = f.old;
update sub_jobs j set campus = f.new from _campus_fix f where j.org_id = f.org_id and j.campus = f.old;
update sub_favorites v set campus = f.new from _campus_fix f where v.org_id = f.org_id and v.campus = f.old;
update sub_profiles p set
  campuses = coalesce((select array_agg(coalesce((select f.new from _campus_fix f where f.org_id = p.org_id and f.old = e), e) order by o)
                         from unnest(p.campuses) with ordinality x(e, o)), p.campuses),
  blocked_campuses = coalesce((select array_agg(coalesce((select f.new from _campus_fix f where f.org_id = p.org_id and f.old = e), e) order by o)
                         from unnest(p.blocked_campuses) with ordinality x(e, o)), p.blocked_campuses)
 where exists (select 1 from organizations o where o.id = p.org_id and o.kind = 'sandbox');

drop table _campus_fix;

-- 4. Demo logins for people who existed before the campus stack
update people set demo = true where id in ('d1000000-0000-0000-0000-000000000001', 'd1000000-0000-0000-0000-000000000015')
   or template_id in ('d1000000-0000-0000-0000-000000000001', 'd1000000-0000-0000-0000-000000000015');

select _hand_functions_to_app();
