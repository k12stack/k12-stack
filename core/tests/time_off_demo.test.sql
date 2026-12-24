-- Time off approvals in the demo district (supabase/seed/demo_time_off.sql). Every demo login at director level or above
-- (people.level 3 to 5) has a leave request waiting for them in the Leave requests to-do and in My work, from someone
-- whose position reports to theirs, and the real approve_absence and deny_absence decide it as that login. The seed adds
-- nothing when loaded again, dates each request on upcoming weekdays from the district's own day, covers it with leave
-- (no pay docked), and never asks anyone to approve their own request. Synthetic data only.
-- Run from the repo root, on a database with every migration and core/tests/helpers.sql:
--   psql -X -q -t -A -o /dev/null -v ON_ERROR_STOP=1 -d $db -f core/tests/time_off_demo.test.sql
\i supabase/seed/demo.sql
\i supabase/seed/demo_it.sql
\i supabase/seed/demo_it_network.sql
\i supabase/seed/demo_it_cyber.sql
\i supabase/seed/demo_hiring.sql
\i supabase/seed/demo_campus.sql
\i supabase/seed/demo_students.sql
\i supabase/seed/demo_learning.sql
\i supabase/seed/demo_sis.sql
\i supabase/seed/demo_student_record.sql
\i supabase/seed/demo_staff_courses.sql
\i supabase/seed/demo_learning_screens.sql
\i supabase/seed/demo_classroom.sql
\i supabase/seed/demo_everyday_grading.sql
\i supabase/seed/demo_groups_and_behind.sql
\i supabase/seed/demo_comms.sql
\i supabase/seed/demo_payroll.sql
\i supabase/seed/demo_business_screens.sql
\i supabase/seed/demo_energy.sql
\i supabase/seed/demo_governance.sql
\i supabase/seed/demo_public_information.sql
\i supabase/seed/demo_elevate.sql
\i supabase/seed/demo_elevate_screens.sql
\i supabase/seed/demo_planning.sql
\i supabase/seed/demo_signatures.sql
\i supabase/seed/demo_transportation.sql
\i supabase/seed/demo_safety.sql
\i supabase/seed/demo_cleanliness.sql
\i supabase/seed/demo_procedures.sql
\i supabase/seed/demo_tickets.sql
\i supabase/seed/demo_facility_rentals_screens.sql

select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
-- Only the seeds added after it come later: none of them adds leave
\set loader `grep -o "demo[a-z_]*\.sql" scripts/load-demo.sh | sed -n '/^demo_time_off/,$p' | tr '\n' ' '`
select t_ok(:'loader' like 'demo_time_off.sql demo_time_pay.sql demo_leaving.sql demo_architects.sql %', 'The demo loader loads the time off seed after the rest, then time and pay, people leaving and the second System Architect, then the later topics');

create temp table to_before as select id from absences;
\i supabase/seed/demo_time_off.sql
create temp table to_counts as
  select (select count(*) from absences) a, (select count(*) from positions) p, (select count(*) from position_assignments) pa,
         (select count(*) from leave_ledger) l, (select count(*) from people) pe;
create temp table to_new as select a.* from absences a where a.id not in (select id from to_before);
\i supabase/seed/demo_time_off.sql
select t_ok((select a = (select count(*) from absences) and p = (select count(*) from positions) and pa = (select count(*) from position_assignments)
                and l = (select count(*) from leave_ledger) and pe = (select count(*) from people) from to_counts),
            'Loading the seed a second time adds no request, position, assignment, leave or person');

-- ===================================================================== The requests the seed added
select t_ok((select count(*) from to_new) >= 25, 'The seed adds a request for each leader without one: ' || (select count(*) from to_new));
select t_ok((select bool_and(status = 'Requested') from to_new), 'Every one is waiting for a decision');
select t_ok((select bool_and(starts >= _tr_today() and ends >= starts) from to_new),
            'and starts on or after the district''s own day (' || _tr_today() || ')');
select t_ok((select bool_and(extract(isodow from starts) < 6 and extract(isodow from ends) < 6) from to_new),
            'on a weekday, and ends on one');
select t_ok((select bool_and(workdays between 1 and 2 and unpaid_days = 0 and dock_amount = 0 and charged <> '{}'
                             and (select sum(v::numeric) from jsonb_each_text(charged) j(k, v)) = workdays) from to_new),
            'Each is a day or two, covered by the person''s own leave: no pay is docked');
select t_ok((select bool_and((p ->> 'workdays')::numeric = n.workdays and (p ->> 'calendar_days')::int = n.calendar_days
                             and p -> 'charged' = n.charged and (p ->> 'unpaid_days')::numeric = n.unpaid_days)
               from to_new n, lateral (select _hr_absence_plan(n.person, n.leave_type, n.starts, n.ends, n.partial_days, n.use_order, n.id) p) x),
            'Each is counted exactly as request_absence counts it (_hr_absence_plan)');
select t_ok((select bool_and(note ~ '^(Doctor''s appointment|Dentist appointment|Family event|Personal day) \(demo\)$') from to_new),
            'for an ordinary reason, marked demo');
select t_ok((select bool_and(hr_supervisor(person) is not null and hr_supervisor(person) <> person and requested_by = person) from to_new),
            'Each person asked for their own, and each has a supervisor who is someone else');
select t_ok(not exists (select 1 from people p where p.id in (select person from to_new) and p.full_name !~ '\S+ \S+'),
            'Every person asking has an ordinary made-up name');
select t_ok((select count(*) from people where id::text like 'e4000000-%' and full_name like '% (synthetic)') = 4
              and not exists (select 1 from people where id::text like 'e4000000-%' and (demo or auth_user_id is not null)),
            'Four made-up staff fill departments that had no one, marked synthetic, with no login');

-- ===================================================================== Every leader's login
create temp table to_logins as
  select d.key, d.person, p.level, row_number() over (order by d.key collate "C") n
    from demo_personas d join people p on p.id = d.person where p.level between 3 and 5;
select t_ok((select count(*) from to_logins) >= 50 and (select count(distinct person) from to_logins) >= 29,
            'The demo has ' || (select count(*) from to_logins) || ' logins at director level or above, '
            || (select count(distinct person) from to_logins) || ' people');
select t_ok((select bool_and(exists (select 1 from position_assignments a where a.person = l.person and a.ends is null)) from to_logins l),
            'Every one of those people holds a position');
select t_ok((select bool_and(exists (select 1 from position_assignments a join positions s on s.id = a.position
                                        join position_assignments b on b.position = s.reports_to and b.ends is null
                                       where b.person = l.person and a.ends is null and a.person <> l.person)) from to_logins l),
            'and someone holds a position that reports to theirs');
select t_ok((select bool_and(exists (select 1 from absences a where a.status = 'Requested' and a.starts >= _tr_today()
                                       and hr_supervisor(a.person) = l.person)) from to_logins l),
            'and a request from someone who reports to them waits for them');
select t_ok((select bool_and(hr_supervisor(c.holder) = s.holder)
               from (select a.person holder, p.reports_to from position_assignments a join positions p on p.id = a.position
                      where a.ends is null and p.code like 'D-%' and p.code <> 'D-SUPT-001') c
               join (select a.person holder, a.position from position_assignments a where a.ends is null) s on s.position = c.reports_to),
            'Chiefs report to the superintendent and directors to the chief over their department');
select t_ok((select (select person from position_assignments a join positions p on p.id = a.position where p.code = 'D-SUPT-001' and a.ends is null)
                    = 'd0000000-0000-0000-0000-0000000000f5'
                and hr_supervisor('d0000000-0000-0000-0000-00000000000e') = 'd0000000-0000-0000-0000-0000000000f5'),
            'The superintendent holds the district''s top position, and the CHRO reports to it');
select t_ok((select level from people p join demo_personas d on d.person = p.id where d.key = 'core') = 6
              and not exists (select 1 from to_logins where key = 'core'),
            'The System Architect login (core, level 6) is not a district leader and has no request');

analyze;   -- fresh tables: plan the per-login reads below on real row counts
insert into auth.users (id, is_anonymous) select md5('to9' || key)::uuid, true from demo_personas where person is not null;
insert into demo_sessions (auth_user_id, persona) select md5('to9' || key)::uuid, key from demo_personas where person is not null;
create function to9_as(p_persona text) returns void language sql as $$
  select set_config('request.jwt.claim.sub', md5('to9' || p_persona)::uuid::text, false) $$;

-- The Leave requests to-do (the provider My work calls), read for each login. It is read only through my_work() by a
-- signed-in person, so it is read here as the test's owner on that person's session.
-- ours: a request this seed added. A principal also has the campus seed's requests, some dated in a school break, which
-- the calendar rightly refuses to approve, so each login decides one of this seed's requests.
create temp table to_todo (key text, me uuid, absence uuid, person uuid, direct boolean, ours boolean);
do $$
declare l record;
begin
  for l in select * from to_logins loop
    perform to9_as(l.key);
    insert into to_todo select l.key, current_person_id(), x.key::uuid, a.person, hr_supervisor(a.person) = current_person_id(),
                                 a.note like '%(demo)'
      from people_absence_todo('{}') x join absences a on a.id = x.key::uuid;
    if not exists (select 1 from to_todo where key = l.key) then insert into to_todo values (l.key, current_person_id(), null, null, null, null); end if;
  end loop;
end $$;
select t_ok((select bool_and(me = l.person) from to_todo t join to_logins l using (key)), 'Each login signs in as its own person');
select t_ok(not exists (select 1 from to_logins l where not exists (select 1 from to_todo t where t.key = l.key and t.absence is not null)),
            'Every login at director level or above has a leave request in its to-do'
            || coalesce(' (missing: ' || (select string_agg(key, ', ') from to_logins l
                 where not exists (select 1 from to_todo t where t.key = l.key and t.absence is not null)) || ')', ''));
select t_ok(not exists (select 1 from to_todo where person = me), 'Nobody is asked to approve their own request');

-- My work, the phone's and the website's to-do list, as each login
create temp table to_work (key text, n int, allowed boolean);
create temp table to_decided (key text, absence uuid, decision text, result jsonb, status_after text, uses numeric, error text);
grant select on to_todo, to_logins to authenticated;
grant insert, select on to_work, to_decided to authenticated;
-- The row as it stands, read as the test's owner (inside the decision, before it is rolled back)
create function to9_row(p_id uuid) returns jsonb language sql security definer as $$
  select jsonb_build_object('status', a.status, 'unpaid', a.unpaid_days, 'dock', a.dock_amount,
                            'uses', (select -sum(days) from leave_ledger l where l.absence = a.id and l.kind = 'Use'))
    from absences a where a.id = p_id $$;
-- Each login decides one request in its to-do with the real function, then the decision is undone, so every login
-- sharing a person (all the superintendent's logins) decides one too. Half approve, half decline.
create function to9_decide(p_key text, p_approve boolean) returns void language plpgsql as $$
declare id uuid; r jsonb; row_ jsonb; err text;
begin
  select t.absence into id from to_todo t
   where t.key = p_key and t.absence is not null
   order by t.ours desc, t.direct desc, t.absence limit 1;
  begin
    r := case when p_approve then approve_absence(id, 'Approved (demo)') else deny_absence(id, 'Please pick another week (demo)') end;
    row_ := to9_row(id);
    raise exception 'undo' using errcode = 'P0099';
  exception
    when sqlstate 'P0099' then null;
    when others then err := sqlerrm;
  end;
  insert into to_decided values (p_key, id, case when p_approve then 'approve' else 'deny' end, r, row_ ->> 'status',
    (row_ ->> 'uses')::numeric, err);
end $$;
grant execute on function to9_as(text), to9_row(uuid), to9_decide(text, boolean) to authenticated;

set role authenticated;
do $$
declare l record;
begin
  for l in select * from to_logins order by n loop
    perform to9_as(l.key);
    insert into to_work select l.key, (select count(*) from jsonb_array_elements(w -> 'items') x where x ->> 'source' = 'people.absences'),
                               (w ->> 'allowed')::boolean
      from (select my_work() w) z;
    perform to9_decide(l.key, l.n % 2 = 1);
  end loop;
end $$;
select to9_as('core');
select t_ok(not t_allowed(my_work()), 'The System Architect gets no to-do list at all');
reset role;

select t_ok((select count(*) from to_work) = (select count(*) from to_logins) and (select bool_and(allowed and n >= 1) from to_work),
            'Every login at director level or above sees a leave request in My work'
            || coalesce(' (missing: ' || (select string_agg(key, ', ') from to_work where not allowed or n < 1) || ')', ''));
select t_ok((select bool_and(w.n = (select count(*) from to_todo t where t.key = w.key and t.absence is not null)) from to_work w),
            'and My work lists the same requests as the Leave requests to-do');
select t_ok((select count(*) from to_decided where decision = 'approve') >= 25 and (select count(*) from to_decided where decision = 'deny') >= 25,
            'Half the logins approve a request and half decline one');
select t_ok(not exists (select 1 from to_decided where error is not null or not coalesce(t_allowed(result), false)),
            'Every decision is allowed' || coalesce(': ' || (select string_agg(key || ' ' || coalesce(error, result::text), '; ')
              from to_decided where error is not null or not coalesce(t_allowed(result), false)), ''));
select t_ok((select bool_and(status_after = 'Approved' and uses = (select workdays from absences a where a.id = d.absence)
                             and (result ->> 'unpaid_days')::numeric = 0 and (result ->> 'dock_amount')::numeric = 0)
               from to_decided d where decision = 'approve'),
            'Approving one marks it approved and draws the days from the person''s leave, with no pay docked');
select t_ok((select bool_and(status_after = 'Denied' and uses is null) from to_decided where decision = 'deny'),
            'Declining one marks it denied and draws nothing');
select t_ok((select count(*) from absences where id in (select absence from to_decided) and status = 'Requested')
              = (select count(distinct absence) from to_decided),
            'Each decision was undone, so the requests still wait in the demo');

-- 0296: the leave to-do works out the viewer's campus check once per call. Each login gets the same to-dos as the
-- 0208 definition gives, row for row.
create function to_leave_todo_0208(p_args jsonb) returns table(key text, title text, detail text, due date, link text)
language sql stable security definer set search_path = public as $$
  select a.id::text, 'Decide ' || p.full_name || '''s leave request',
         t.name || ' · ' || to_char(a.starts, 'FMMon FMDD') || case when a.ends > a.starts then ' to ' || to_char(a.ends, 'FMMon FMDD') else '' end,
         a.starts, '#/campus/absences'
    from absences a join people p on p.id = a.person
    join leave_types t on t.org_id = a.org_id and t.id = a.leave_type
   where a.status = 'Requested' and a.person <> current_person_id()
     and (hr_supervisor(a.person) = current_person_id() or campus_may('campus.absence.approve', a.person)) $$;
create temp table to_todo_diff (persona text);
do $$
declare p text; a jsonb; b jsonb;
begin
  for p in select key from demo_personas where person is not null order by key loop
    perform set_config('request.jwt.claim.sub', md5('to9' || p)::uuid::text, false);
    select coalesce(jsonb_agg(x order by x.key), '[]') into a from to_leave_todo_0208('{}') x;
    select coalesce(jsonb_agg(x order by x.key), '[]') into b from people_absence_todo('{}') x;
    if a is distinct from b then insert into to_todo_diff values (p); end if;
  end loop;
end $$;
select t_ok(not exists (select 1 from to_todo_diff), 'Every demo login gets the same leave to-dos as before 0296: '
            || coalesce((select string_agg(persona, ', ') from to_todo_diff), 'none differ'));
