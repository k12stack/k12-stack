-- Elevate used by itself (0530, 0531): dates counted, appraisers loaded, and someone to approve the framework.
create function pg_temp.in_(p_n text, p_mail text) returns void language sql as $$
  select set_config('request.jwt.claims', format('{"sub":"20000000-0000-0000-0000-0000000000%s","is_anonymous":false,"app_metadata":{"provider":"google"},"email":"%s","user_metadata":{"full_name":"Gina Ortiz"}}', p_n, p_mail), false) $$;
create function pg_temp.loaded(p_kind text, p_rows text) returns text language plpgsql as $$
declare r jsonb := import_rows(p_kind, p_rows::jsonb, true, p_kind || '.csv'); begin
  return coalesce((select string_agg(x ->> 'message', '; ') from jsonb_array_elements(r -> 'results') x where not (x ->> 'ok')::boolean), r ->> 'status', r::text); end $$;
create function pg_temp.said(p_kind text, p_rows text) returns text language sql as $$
  select string_agg(x ->> 'message', '; ') from jsonb_array_elements(import_rows(p_kind, p_rows::jsonb, true, 'x.csv') -> 'results') x $$;
create function pg_temp.hat(p_label text) returns boolean language sql as $$
  select (switch_hat((select (h ->> 'person')::uuid from jsonb_array_elements(whoami() -> 'hats') h where h ->> 'label' = p_label)) ->> 'allowed')::boolean $$;
insert into auth.users (id, email, email_confirmed_at, is_anonymous) select ('20000000-0000-0000-0000-0000000000' || x.n)::uuid, x.mail, now(), false
  from (values ('a1', 'gina@alone.example'), ('b1', 'pat@alone.example'), ('b2', 'tess@alone.example'), ('b3', 'cass@alone.example'), ('b4', 'dee@alone.example')) x(n, mail);
select set_config('k12.org', '', false);
set role authenticated;
select pg_temp.in_('a1', 'gina@alone.example');
select t_ok(t_allowed(create_organization('Alone ISD', '{elevate}', true)), 'A district starts with Elevate only');
select t_ok(pg_temp.hat('Director') and pg_temp.loaded('records', '[{"kind":"location","key":"NES","name":"Northside Elementary"},{"kind":"location","key":"SES","name":"Southside Elementary"}]') = 'Committed', 'It has two schools');
select t_ok(pg_temp.hat('System Architect') and t_allowed(save_org_unit('campus_nes', 'Northside Elementary', 'campus', 'cao', null, 'NES')) and t_allowed(save_org_unit('campus_ses', 'Southside Elementary', 'campus', 'cao', null, 'SES')), 'on its org chart');
select t_ok(pg_temp.loaded('people', '[{"email":"pat@alone.example","full_name":"Pat Moss","level":"3","employee_id":"E1","department":"NES","job_title":"Principal"},{"email":"tess@alone.example","full_name":"Tess Rowe","level":"1","employee_id":"E2","department":"NES","job_title":"Teacher"}]') = 'Committed', 'with a principal and a teacher');
select t_ok(pg_temp.hat('Director') and t_allowed(elevate_framework_adopt('ttess')), 'The Director makes a draft copy of T-TESS');
select elevate_frameworks() #>> '{frameworks,0,who_approves}' as says, elevate_frameworks() #>> '{frameworks,0,id}' as fw \gset
select t_ok(:'says' ~ '^Nobody can approve this yet' and :'says' ~ 'System Architect', 'and is told plainly that nobody can approve it yet, and what to ask for');
select t_ok(elevate_framework(:'fw') ->> 'who_approves' = :'says', 'on the framework''s own page too');
select t_ok(not t_allowed(elevate_framework_approve(:'fw')), 'The drafter still can''t approve it');
select t_ok(pg_temp.hat('System Architect') and pg_temp.loaded('people', '[{"email":"cass@alone.example","full_name":"Cass Lind","title":"Chief Academic Officer","level":"4","employee_id":"E3"}]') = 'Committed'
  and t_allowed(save_org_unit('cao', 'Chief Academic Officer', 'chief', 'supt', 'cass@alone.example')), 'The architect adds the chief');
select pg_temp.hat('Director');
select t_ok(elevate_framework(:'fw') ->> 'who_approves' ~ '^Can approve it: Cass Lind', 'and the draft names them');
select t_ok(t_allowed(elevate_framework_save(:'fw', jsonb_build_object('policy_reference', 'DNA(LOCAL)', 'board_action', 'July 2026, item 4', 'effective_from', current_date - 90))), 'Its governance record is entered');
select pg_temp.in_('b3', 'cass@alone.example');
select elevate_framework(:'fw') -> 'gaps' as gaps \gset
select t_ok(t_allowed(elevate_framework_approve(:'fw')), 'The chief approves it ' || :'gaps');
select pg_temp.in_('a1', 'gina@alone.example');
select t_ok(elevate_framework(:'fw') ->> 'who_approves' is null, 'An approved framework asks for nobody');
-- the calendar its dates are counted on
select t_ok(pg_temp.loaded('school_years', '[{"school_year":"This year","first_day":"' || (current_date - 60) || '","last_day":"' || (current_date + 200) || '"}]') = 'Committed'
  and pg_temp.loaded('school_calendar', '[{"school_year":"This year","day":"' || (current_date + 3) || '","kind":"holiday","note":"Break"}]') = 'Committed', 'With Student Records off, Elevate loads the school year itself');
reset role;
select t_ok(calendar_add_working_days(current_date, 5) is not null, 'and working days can be counted');
select t_ok(not exists (select 1 from capabilities c where c.key like 'sis.%' and has_capability(current_person_id(), c.key)), 'It gets the calendar and nothing else of Student Records');
set role authenticated;
select t_ok(pg_temp.loaded('elevate_cycles', '[{"name":"This year","starts":"' || (current_date - 60) || '","ends":"' || (current_date + 200) || '"}]') = 'Committed', 'A cycle is open');
-- authorizations and assignments, both from sheets
select t_ok(pg_temp.loaded('elevate_assignments', '[{"cycle":"This year","employee_email":"tess@alone.example","appraiser_email":"pat@alone.example","framework":"T-TESS","version":"' || (elevate_framework(:'fw') ->> 'version') || '"}]') ~* 'authoriz', 'Without an authorization the assignment is refused');
select t_ok(pg_temp.loaded('elevate_appraisers', '[{"appraiser_email":"nobody@alone.example","framework":"T-TESS","credential":"T-TESS certification","certified_on":"2026-07-01"}]') ~ 'no active person', 'An email nobody has is caught');
select t_ok(pg_temp.loaded('elevate_appraisers', '[{"appraiser_email":"pat@alone.example","framework":"T-TESS","credential":"T-TESS certification","certified_on":"' || (current_date - 100) || '","expires_on":"' || (current_date + 200) || '"}]') = 'Committed', 'The sheet of who may appraise loads');
select t_ok(pg_temp.said('elevate_appraisers', '[{"appraiser_email":"pat@alone.example","framework":"T-TESS","credential":"T-TESS certification","certified_on":"' || (current_date - 100) || '","expires_on":"' || (current_date + 200) || '"}]') = 'Already on file' and jsonb_array_length(elevate_office() -> 'appraisers') = 1, 'and loading it twice adds nothing');
select t_ok(pg_temp.loaded('elevate_assignments', '[{"cycle":"This year","employee_email":"tess@alone.example","appraiser_email":"pat@alone.example","framework":"T-TESS","version":"' || (elevate_framework(:'fw') ->> 'version') || '"}]') = 'Committed', 'Then the assignment loads');
select t_ok(jsonb_array_length(elevate_calendar() -> 'orientation') = 1, 'A teacher with no history here is new to T-TESS');
select t_ok(pg_temp.loaded('elevate_past_appraisals', '[{"employee_email":"tess@alone.example","framework":"T-TESS","cycle":"Last year","closed_on":"' || (current_date - 200) || '","appraiser":"Kim Ode"}]') = 'Committed', 'Last year''s appraisal is recorded, with no rating');
select t_ok(jsonb_array_length(elevate_calendar() -> 'orientation') = 0, 'and the teacher is no longer counted as new');
select t_ok(not exists (select 1 from jsonb_array_elements(elevate_calendar() -> 'due') d where d ->> 'status' = 'Not counted' and d ->> 'what' !~* 'conference|summative|response'), 'The dates the rules set are counted');
select pg_temp.in_('b1', 'pat@alone.example');
select t_ok(pg_temp.loaded('elevate_appraisers', '[{"appraiser_email":"pat@alone.example","framework":"T-TESS","credential":"T-TESS certification","certified_on":"2026-07-02"}]') !~ 'Committed', 'A principal can''t enter an authorization');
select t_ok(not t_allowed(save_school_year('Mine', current_date, current_date + 10)), 'or a school year');
reset role;
select t_ok((select count(*) from students) = 0 and jsonb_array_length((select columns from import_kinds where kind = 'elevate_past_appraisals')) = 6 and (select columns::text !~* 'rating|score' from import_kinds where kind = 'elevate_past_appraisals'), 'No rating has a place in that sheet');
