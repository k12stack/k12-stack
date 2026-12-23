-- Limits to confirm (0375): counsel confirms what Student Services entered, on the website and the phone alike. The rules
-- of a limit are tested in discipline_limits.test.sql and attendance_follow_up.test.sql.
\i supabase/seed/demo.sql
\i supabase/seed/demo_it.sql
\i supabase/seed/demo_campus.sql
\i supabase/seed/demo_students.sql
\i supabase/seed/demo_learning.sql
\i supabase/seed/demo_sis.sql
\i supabase/seed/demo_governance.sql
\i supabase/seed/demo_public_information.sql
\i supabase/seed/demo_attendance_follow_up.sql
\i supabase/seed/demo_counsel.sql
\i supabase/seed/demo_counsel.sql
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
insert into auth.users (id, is_anonymous) values ('d0000000-0000-0000-0000-0000000000fb', true) on conflict do nothing;
create function pg_temp.as_(p text) returns void language plpgsql as $$ begin
  perform set_config('request.jwt.claims', '{"sub": "d0000000-0000-0000-0000-0000000000fb", "role": "authenticated", "is_anonymous": true}', false);
  insert into demo_sessions (auth_user_id, persona) values ('d0000000-0000-0000-0000-0000000000fb', p) on conflict (auth_user_id) do update set persona = excluded.persona; end $$;
create function pg_temp.menu() returns boolean language sql as $$
  select exists (select 1 from jsonb_array_elements(my_app_areas()) a, jsonb_array_elements(a -> 'screens') s where s ->> 'stack' = 'governance' and s ->> 'screen' = 'Limits to confirm') $$;
create function pg_temp.sec(n int) returns jsonb language sql as $$ select governance_app_screen('Limits to confirm') -> 'sections' -> n -> 'rows' $$;
create function pg_temp.step(p_row jsonb, p_id text) returns jsonb language sql as $$ select a from jsonb_array_elements(p_row -> 'actions') a where a ->> 'id' = p_id $$;
\set COUNSEL 'd0000000-0000-0000-0000-000000000040'

select t_ok((select count(*) from demo_personas where stack = 'governance' and person = :'COUNSEL' and not is_default) = 1, 'The demo has one login for counsel in the Board stack, however often the file is loaded');

-- ===== who sees it =====
select pg_temp.as_('student_records_counsel');
select t_ok(pg_temp.menu(), 'Counsel has Limits to confirm on the menu');
select t_ok(not (attendance_follow_up() ->> 'allowed')::boolean, 'and still can''t open the attendance list, which names students');
select t_ok((governance_app_screen('Limits to confirm') ->> 'allowed')::boolean and jsonb_array_length(pg_temp.sec(0)) = 2 and jsonb_array_length(pg_temp.sec(1)) = 7, 'Two of the demo''s limits wait and seven are in force');
select t_ok((select count(*) from students s where governance_app_screen('Limits to confirm')::text like '%' || s.last_name || '%') = 0, 'No student is named on it');
select t_ok((select title from student_limits_todo('{}')) = 'Attendance and discipline limits waiting for you: 2' and (select link from student_limits_todo('{}')) = '#/governance/limits-to-confirm', 'and it is on their to-do list');
select pg_temp.as_('board_secretary');
select t_ok(not pg_temp.menu() and not (governance_app_screen('Limits to confirm') ->> 'allowed')::boolean, 'The records officer holds a legal role and is not a lawyer: no screen');
select t_ok(not exists (select 1 from student_limits_todo('{}')), 'and no to-do');
select pg_temp.as_('campus_teacher');
select t_ok(not pg_temp.menu() and not (governance_app_screen('Limits to confirm') ->> 'allowed')::boolean, 'Nor for a teacher');
select pg_temp.as_('supt_governance');
select t_ok(pg_temp.menu() and jsonb_array_length(pg_temp.sec(0)) = 2 and governance_app_screen('Limits to confirm')::text not like '%decide_student_limit%', 'The superintendent reads it and has no button');

-- ===== confirming, by the step the screen itself sends =====
select pg_temp.as_('student_records_counsel');
select pg_temp.sec(0) -> 0 as r \gset
select pg_temp.step(:'r'::jsonb, 'ok') as ok \gset
select t_ok(:'ok'::jsonb ->> 'call' = 'decide_student_limit' and :'ok'::jsonb #>> '{fields,0,arg}' = 'p_counsel', 'Each waiting limit has Confirm');
select decide_student_limit((:'ok'::jsonb -> 'args' ->> 'p_id')::uuid, :'ok'::jsonb -> 'args' ->> 'p_decision', null) as done \gset
select t_ok((:'done'::jsonb ->> 'allowed')::boolean and (select status = 'Confirmed' and confirmed_by = :'COUNSEL' and counsel like '%Counsel%' from student_limits where id = (:'r'::jsonb ->> 'id')::uuid), 'Counsel confirms it, and their name and the day are kept');
select t_ok(jsonb_array_length(pg_temp.sec(0)) = 1 and jsonb_array_length(pg_temp.sec(1)) = 8, 'It moves to the ones in force');
select t_ok((select title from student_limits_todo('{}')) like '%: 1', 'and the to-do counts one fewer');

-- ===== never your own =====
update student_limits set entered_by = :'COUNSEL' where status = 'Not confirmed';
select t_ok(pg_temp.step(pg_temp.sec(0) -> 0, 'ok') is null and pg_temp.sec(0) -> 0 ->> 'status' = 'You entered it. Someone else confirms it', 'A limit counsel entered has no Confirm');
select t_ok(not (decide_student_limit((pg_temp.sec(0) -> 0 ->> 'id')::uuid, 'Confirmed', 'Memo of today') ->> 'allowed')::boolean, 'and the server refuses it too');
select t_ok(not exists (select 1 from student_limits_todo('{}')), 'It isn''t on their to-do list');

-- ===== two people take one out =====
select pg_temp.sec(1) -> 0 ->> 'id' as x \gset
select t_ok(decide_student_limit(:'x', 'Retired') ->> 'status' = 'Confirmed', 'Asking to take one out leaves it in force');
select t_ok((select pg_temp.step(v, 'out') is null and pg_temp.step(v, 'keep') is not null from jsonb_array_elements(pg_temp.sec(1)) v where v ->> 'id' = :'x'), 'Whoever asked can keep it and can''t agree with themselves');
update student_limits set retire_by = entered_by where id = :'x';
select t_ok((select title from student_limits_todo('{}')) like '%: 1', 'One that Student Services wants out waits for counsel');
select t_ok(decide_student_limit(:'x', 'Retired') ->> 'status' = 'Retired', 'and comes out when counsel agrees');

-- ===== what a limit from the law shows =====
insert into student_limits (area, kind, label, source, basis, url, read_on, days, per, effect, entered_by)
  select 'discipline', 'longest', 'Test limit', 'Law', 'A section to be read (test)', 'https://statutes.capitol.texas.gov/test', current_date, 3, 'year', 'refuse', entered_by from student_limits where id = :'x';
select t_ok((select v ->> 'link' = 'https://statutes.capitol.texas.gov/test' and v::text like '%UNVERIFIED — LEGAL REVIEW REQUIRED%' from jsonb_array_elements(pg_temp.sec(0)) v where v::text like '%Test limit%'), 'A limit from the law links its official page and says UNVERIFIED until counsel answers');
