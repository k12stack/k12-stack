-- The public job board as people really reach it: signed out, with no district set, on the demo district.
-- Setting k12.org first hides the fault this guards against (0083 put the board behind the wall; 0330 opened it),
-- so no check below may set it.
\i supabase/seed/demo.sql
\i supabase/seed/demo_hiring.sql
reset role;
select set_config('k12.org', '', false);
select set_config('request.jwt.claims', '', false);
\set TPL 'a0000000-0000-0000-0000-000000000001'
\set VISITOR '00000000-0000-0000-0000-00000000f001'
\set REAL '00000000-0000-0000-0000-00000000f002'
\set OTHER 'b0000000-0000-0000-0000-00000000f003'

-- A second district with a job, a draft and an internal posting, and one that is closed to the board
insert into organizations (id, name, slug, kind, status) values (:'OTHER', 'Second ISD', 'second', 'district', 'Active');
insert into job_postings (org_id, job_no, title, category, employment_type, visibility, listing, opens_on, status) values
  (:'OTHER', 'J-2026-9001', 'Bus driver', 'Transportation', 'Full time', 'External', 'Global', current_date, 'Open'),
  (:'OTHER', 'J-2026-9002', 'Secret draft', 'Teaching', 'Full time', 'External', 'Global', current_date, 'Draft'),
  (:'OTHER', 'J-2026-9003', 'Employees first', 'Teaching', 'Full time', 'Internal', 'Local', current_date, 'Open');

-- ===== A visitor who isn't signed in =====
set role anon;
select t_ok(current_org() is null, 'A visitor belongs to no district');
select t_ok((public_jobs() ->> 'total')::int >= 4, 'A visitor sees the open jobs: ' || (public_jobs() ->> 'total'));
select t_ok((public_jobs(p_district => 'demo') ->> 'total')::int >= 4, 'and the demo district''s own page lists its jobs');
select t_ok(jsonb_array_length(public_districts()) = 2, 'and the districts that post');
select t_ok((public_job('demo', 'J-2026-0002') ->> 'found')::boolean, 'and one job opens');
select t_ok(not exists (select 1 from jsonb_array_elements(public_jobs() -> 'jobs') j where j ->> 'district_slug' = 'demo' and (j ->> 'sample')::boolean is not true)
        and (public_job('demo', 'J-2026-0002') ->> 'sample')::boolean, 'Every demo job is marked as a sample');
select t_ok((select bool_and((j ->> 'sample')::boolean is false) from jsonb_array_elements(public_jobs(p_district => 'second') -> 'jobs') j), 'and a real district''s job is not');
select t_ok(position('Secret draft' in public_jobs(p_district => 'second')::text) = 0 and position('Employees first' in public_jobs(p_district => 'second')::text) = 0,
            'Drafts and jobs for current employees stay off the board');
select t_ok(not (public_job('second', 'J-2026-9003') ->> 'found')::boolean and not (public_job('demo', 'J-2026-0005') ->> 'found')::boolean, 'and don''t open by number either');
select t_ok(public_job('demo', 'J-2026-0001')::text !~ 'interview_guide|knockout|hiring_manager|requested_by', 'A posting shows no interview guide, screening rule or staff');
select t_ok(position('Raman' in public_jobs()::text) = 0, 'and no applicant');
do $$ begin
  perform 1 from job_postings; if found then raise exception 'FAIL - a visitor read the postings table'; end if;
  raise notice 'ok - A visitor can''t read the postings table itself';
exception when insufficient_privilege then raise notice 'ok - A visitor can''t read the postings table itself'; end $$;
do $$ begin
  perform * from _hire_orgs(null); raise exception 'FAIL - a visitor called the district lookup';
exception when insufficient_privilege then raise notice 'ok - The district lookup itself is closed to visitors'; end $$;

-- ===== Someone signed in with a real account =====
reset role;
insert into auth.users (id, email) values (:'REAL', 'real.person@example.net');
insert into candidates (auth_user_id, email, full_name, phone) values (:'REAL', 'real.person@example.net', 'Real Person', '(555) 010-9999');
set role authenticated;
select set_config('request.jwt.claims', json_build_object('sub', :'REAL', 'email', 'real.person@example.net', 'is_anonymous', false)::text, false);
select t_ok((careers_job('demo', 'J-2026-0002') ->> 'found')::boolean and not (careers_job('demo', 'J-2026-0002') ->> 'can_apply')::boolean, 'A real account can read a sample posting and not apply to it');
select set_config('k12.org', '', false);
create temp table t_real as select submit_application('demo', 'J-2026-0002', '{"cert":"Yes","years":"1 to 3"}', '{}', 'Hello', '[]', '{}') r;
select t_ok(not t_allowed(r) and r ->> 'reason' like 'This is a sample posting, not a real job.%', 'and the server refuses it with the reason') from t_real;
select set_config('k12.org', '', false);
select t_ok((careers_job('second', 'J-2026-9001') ->> 'can_apply')::boolean, 'A real district''s job still takes their application');
select set_config('k12.org', '', false);
select t_ok(submit_application('second', 'J-2026-9001', '{}', '{}', null, '[]', '{}') ->> 'reason' <> 'No such district.', 'and the district is found when they apply');
reset role;
select t_ok(not exists (select 1 from applications a where a.org_id = :'TPL' and a.candidate = :'REAL'), 'Nothing of theirs is in the shared demo district');

-- ===== A demo visitor sends the sample application =====
reset role;
select set_config('k12.org', '', false);
insert into auth.users (id, is_anonymous) values (:'VISITOR', true);
set role authenticated;
select set_config('request.jwt.claims', json_build_object('sub', :'VISITOR', 'is_anonymous', true)::text, false);
select start_demo('hr_director') as opened \gset
select t_ok((:'opened'::jsonb ->> 'shared')::boolean, 'A visitor opens the demo everybody shares');
select set_config('k12.org', '', false);
select t_ok(not (careers_job('demo', 'J-2026-0002') ->> 'needs_sandbox')::boolean, 'where the sample posting takes the made-up application');
select set_config('k12.org', '', false);
select t_ok(t_allowed(start_demo('hr_director')), 'They can choose the person again');
select set_config('k12.org', '', false);
create temp table t_job as select careers_job('demo', 'J-2026-0002') r;
select t_ok((r ->> 'can_apply')::boolean and (r ->> 'sample')::boolean and r -> 'sample_application' -> 'profile' ->> 'full_name' = 'Sam Sample (synthetic)',
            'The page gets the made-up application to show') from t_job;
select set_config('k12.org', '', false);
-- a visitor who types real details anyway, straight at the server
create temp table t_sent as select submit_application('demo', 'J-2026-0002', '{"cert":"Yes","years":"1 to 3","why":"Jane Realname"}', '{}', 'Call Jane Realname',
  '[{"name":"Realname Reference","email":"ref@realmail.test","supervisor":true}]', '{"signed_name":"Jane Realname","facts":"Realname","answers":{}}') r;
select t_ok(t_allowed(r), 'The sample application sends: ' || coalesce(r ->> 'app_no', r ->> 'reason')) from t_sent;
select set_config('k12.org', '', false);
select t_ok(jsonb_array_length(my_applications() -> 'applications') = 1 and (my_applications() -> 'applications' -> 0 ->> 'sample')::boolean, 'and shows under My applications as a sample');
reset role;
select t_ok(not exists (select 1 from applications a where a.id = (r ->> 'id')::uuid and (a.snapshot::text || a.answers || coalesce(a.letter, '')) ~ 'Realname')
        and not exists (select 1 from application_references x where x.application = (r ->> 'id')::uuid and (x.name || coalesce(x.email, '')) ~ 'Realname|realmail')
        and not exists (select 1 from application_affidavits x where x.application = (r ->> 'id')::uuid and (x.signed_name || coalesce(x.facts, '')) ~ 'Realname'),
            'What the visitor typed is kept nowhere on it') from t_sent;
select t_ok((select count(*) from application_references x where x.application = (r ->> 'id')::uuid and x.email like '%@example.com') = 3, 'Its references are made up too') from t_sent;
select t_ok(not exists (select 1 from candidates where auth_user_id = :'VISITOR'), 'and no candidate profile is made for a demo visitor');

-- every sample posting can be sent, whatever it asks for
select set_config('k12.org', '', false);
set role authenticated;
do $$ declare j text; r jsonb; begin
  foreach j in array array['J-2026-0003', 'J-2026-0004', 'J-2026-0005', 'J-2026-0006'] loop
    perform set_config('k12.org', '', false);
    r := submit_application('demo', j, null, null, null, null, null);
    if not (r ->> 'allowed')::boolean then raise exception 'FAIL - sample application for %: %', j, r ->> 'reason'; end if;
  end loop;
  raise notice 'ok - Every open sample posting takes the sample application';
end $$;
reset role;

-- ===== Structure: the reviewed job board functions stay outside the wall, whatever migration runs last =====
select _hand_functions_to_app();
select t_ok((select count(*) from pg_proc p where p.pronamespace = 'public'::regnamespace and p.prosecdef and pg_get_userbyid(p.proowner) = 'postgres'
   and p.proname in ('_hire_orgs', 'public_jobs', 'public_job', 'public_districts', 'my_applications', 'public_reference_form', 'public_submit_reference')) = 7,
  'The seven job board functions the owner approved keep their owner');
