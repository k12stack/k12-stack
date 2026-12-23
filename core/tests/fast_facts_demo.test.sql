-- Facts remembered for one request (0353): the same answers as before, never an old one, and every table they rest on
-- watched. The sizes that led here are in docs/work-orders/2026-12-22-district-speed.md.

\i supabase/seed/demo.sql
\i supabase/seed/demo_hiring.sql
\i supabase/seed/demo_campus.sql
\i supabase/seed/demo_students.sql
\i supabase/seed/demo_learning.sql
\i supabase/seed/demo_payroll.sql
\i supabase/seed/demo_leaving.sql
\i supabase/seed/demo_leaving.sql

-- ===== Every table a remembered fact reads is watched =====
-- Read from the functions' own words: whatever a fact calls, and every table those name.
create temp table watched as
with recursive f as (select proname, string_agg(prosrc, E'\n') src from pg_proc where pronamespace = 'public'::regnamespace group by 1),
facts(name) as (values ('current_org'), ('_current_person_id_now'), ('_reads_all_now'), ('_has_capability_now'), ('_chief_over_now'),
  ('_person_rank_now'), ('_hr_staff_now'), ('_app_staff_now'), ('_campus_scope_now'), ('_student_campus_scope_now'), ('_hr8_reports'), ('_access_state_now')),
calls as (select f.proname, f.src from f join facts on facts.name = f.proname
          union select g.proname, g.src from calls c join f g on g.proname <> c.proname and c.src ~ ('\m' || g.proname || '\('))
select distinct t.relname, t.oid,
       exists (select 1 from pg_trigger g where g.tgrelid = t.oid and g.tgname = 'a_who_changed' and g.tgenabled = 'A') as has
  from pg_class t join calls c on c.src ~ ('\m' || t.relname || '\M')
 where t.relnamespace = 'public'::regnamespace and t.relkind in ('r', 'p');
select t_ok((select count(*) > 20 from watched), 'The facts rest on more than twenty tables');
select t_ok((select coalesce(string_agg(relname, ', '), 'none') from watched where not has) = 'none',
            'Each one is watched for changes (not watched: ' || (select coalesce(string_agg(relname, ', '), 'none') from watched where not has) || ')');
select t_ok(not exists (select 1 from pg_class v where v.relnamespace = 'public'::regnamespace and v.relkind = 'v'
              and exists (select 1 from pg_proc p where p.proname in ('current_org', '_current_person_id_now', '_has_capability_now', '_person_rank_now')
                            and p.pronamespace = 'public'::regnamespace and p.prosrc ~ ('\m' || v.relname || '\M'))), 'None of them reads through a view');

-- ===== Never an old answer inside one request =====
create temp table who as select p.id, a.department_id dept, a.role, p.org_id from people p join role_assignments a on a.person_id = p.id
  where a.department_id = 'human_resources' and p.active and assignment_active(a) and p.level between 1 and 3 and p.template_id is null order by p.full_name limit 1;
create function pg_temp.one_request() returns text language plpgsql as $$
declare w who; a int; b int; c int; begin
  select * into w from who;
  perform set_config('k12.org', w.org_id::text, true);
  a := person_rank(w.id, w.dept);
  update role_assignments set ends = current_date - 1 where person_id = w.id and department_id = w.dept;
  b := person_rank(w.id, w.dept);
  update role_assignments set ends = null where person_id = w.id and department_id = w.dept;
  c := person_rank(w.id, w.dept);
  return (a > 0)::text || ' ' || b || ' ' || (c = a)::text;
end $$;
select t_ok(pg_temp.one_request() = 'true 0 true', 'A role that ends and comes back is seen each time, inside one request');

create function pg_temp.undone() returns boolean language plpgsql as $$
declare w who; a int; b int; begin
  select * into w from who;
  perform set_config('k12.org', w.org_id::text, true);
  a := person_rank(w.id, w.dept);
  begin
    update role_assignments set ends = current_date - 1 where person_id = w.id and department_id = w.dept;
    b := person_rank(w.id, w.dept);
    raise exception 'undo';
  exception when others then null; end;
  return b = 0 and person_rank(w.id, w.dept) = a;
end $$;
select t_ok(pg_temp.undone(), 'A change that is undone takes its remembered answer with it');

-- Two people in one request: the claims are part of what an answer is tied to
insert into auth.users (id, is_anonymous) values ('30000000-0000-0000-0000-0000000000a1', true), ('30000000-0000-0000-0000-0000000000a2', true);
insert into demo_sessions (auth_user_id, persona) values ('30000000-0000-0000-0000-0000000000a1', 'hr_director'), ('30000000-0000-0000-0000-0000000000a2', 'campus_teacher');
create function pg_temp.claims(p_n text) returns void language sql as $$
  select set_config('request.jwt.claims', format('{"sub":"30000000-0000-0000-0000-0000000000%s","role":"authenticated","is_anonymous":true}', p_n), true) $$;
create function pg_temp.two_people() returns boolean language plpgsql as $$
declare a uuid; b uuid; c uuid; x boolean; y boolean; begin
  perform set_config('k12.org', '', true);
  perform pg_temp.claims('a1'); a := current_person_id(); x := hr_staff();
  perform pg_temp.claims('a2'); b := current_person_id(); y := hr_staff();
  perform pg_temp.claims('a1'); c := current_person_id();
  return a is not null and b is not null and a <> b and a = c and x and not y;
end $$;
select t_ok(pg_temp.two_people(), 'Two people in one request each get their own answers');
create function pg_temp.nobody() returns boolean language plpgsql as $$
begin
  perform set_config('k12.org', '', true);
  perform pg_temp.claims('a1'); perform current_person_id();
  perform set_config('request.jwt.claims', '', true);
  return current_person_id() is null and current_org() is null and not coalesce(hr_staff(), false);
end $$;
select t_ok(pg_temp.nobody(), 'and with no one signed in, nobody''s');

create function pg_temp.sent_home() returns boolean language plpgsql as $$
declare a uuid; b uuid; begin
  perform set_config('k12.org', '', true);
  perform pg_temp.claims('a1'); a := current_person_id();
  update people set active = false where id = a;
  b := current_person_id();
  update people set active = true where id = a;
  return a is not null and b is null and current_person_id() = a;
end $$;
select t_ok(pg_temp.sent_home(), 'An account turned off is off for the rest of the same request');

-- ===== The same answers as asking one at a time =====
create function pg_temp.reports_match(p_n text) returns text language plpgsql as $$
declare me uuid; bad int; n int; begin
  perform set_config('k12.org', '', true); perform pg_temp.claims(p_n); me := current_person_id();
  select count(*) filter (where x.fast is distinct from x.slow), count(*) filter (where x.slow) into bad, n
    from (select hr_reports_to(p.id, me) fast, _hr_reports_to_now(p.id, me) slow from people p where p.id <> me) x;
  return bad || ' ' || (n > 0);
end $$;
insert into auth.users (id, is_anonymous) values ('30000000-0000-0000-0000-0000000000a3', true), ('30000000-0000-0000-0000-0000000000a4', true);
insert into demo_sessions (auth_user_id, persona) values ('30000000-0000-0000-0000-0000000000a3', 'campus_principal'), ('30000000-0000-0000-0000-0000000000a4', 'hr_chief');
select t_ok(pg_temp.reports_match('a3') = '0 true', 'A principal''s reports are the people who climb to them, no more and no fewer');
select t_ok(pg_temp.reports_match('a4') = '0 true', 'and a chief''s');
select t_ok(pg_temp.reports_match('a2') like '0 %', 'and a teacher''s');

create function pg_temp.approvers_match() returns text language plpgsql as $$
declare a record; d text; n int := 0; bad int := 0; x uuid[]; y uuid[]; begin
  perform set_config('k12.org', (select org_id::text from who), true);
  for a in select distinct action, department from authority_rules loop
    foreach d in array array[a.department, null, 'human_resources', 'campus_rbe'] loop
      x := array(select p.id from people p where p.active and p.org_id = current_org() and p.level between 1 and 5 and check_authority(p.id, a.action, d) is null order by p.id);
      y := array(select w.id from _who_may(a.action, d) w order by w.id);
      n := n + cardinality(x); if x is distinct from y then bad := bad + 1; end if;
    end loop;
  end loop;
  return bad || ' ' || (n > 100);
end $$;
select t_ok(pg_temp.approvers_match() = '0 true', 'Who may approve each action is the list check_authority() gives person by person');

-- ===== A long-lived connection doesn't fill up =====
create function pg_temp.slots() returns int language plpgsql as $$
begin
  perform set_config('k12.org', (select org_id::text from who), true);
  perform person_rank(p.id, u.id) from (select id from people order by id limit 60) p, (select id from org_units order by id limit 20) u;
  return (select count(distinct _fact_slot('rank/' || p.id || '/' || u.id)) from (select id from people order by id limit 60) p, (select id from org_units order by id limit 20) u);
end $$;
select t_ok(pg_temp.slots() <= 128, 'Twelve hundred questions share 128 places');
select t_ok(not has_function_privilege('authenticated', '_fact_put(text, text)', 'execute') and not has_function_privilege('anon', '_fact_put(text, text)', 'execute')
        and not has_function_privilege('authenticated', '_fact_get(text)', 'execute') and not has_function_privilege('authenticated', '_hr8_reports()', 'execute'),
            'Nothing outside the database can set or read a remembered answer');
