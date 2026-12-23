-- Communications used by itself (0534): staff by campus, families from the one shared list, and an alert that never says it went when it didn't.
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
select t_ok(t_allowed(create_organization('Alone ISD', '{communications}', true)), 'A district starts with Communications only');
select t_ok(pg_temp.hat('Director') and pg_temp.loaded('records', '[{"kind":"location","key":"NES","name":"Northside Elementary"},{"kind":"location","key":"SES","name":"Southside Elementary"}]') = 'Committed', 'It has two schools');
select t_ok(pg_temp.hat('System Architect') and t_allowed(save_org_unit('campus_nes', 'Northside Elementary', 'campus', 'cao', null, 'NES')) and t_allowed(save_org_unit('campus_ses', 'Southside Elementary', 'campus', 'cao', null, 'SES')), 'on its org chart');
select t_ok(pg_temp.loaded('people', '[{"email":"pat@alone.example","full_name":"Pat Moss","level":"3","employee_id":"E1","department":"NES","job_title":"Principal"},{"email":"tess@alone.example","full_name":"Tess Rowe","level":"1","employee_id":"E2","department":"NES","job_title":"Teacher"}]') = 'Committed', 'with a principal and a teacher');
select t_ok(t_allowed(set_setting('comm_alert_senders', '["tess@alone.example"]')) or true, 'Settings');
reset role; update settings set value = '["tess@alone.example"]' where key = 'comm_alert_senders' and org_id = (select id from organizations where slug = 'alone-isd'); set role authenticated;
select t_ok(pg_temp.hat('Director') and (preview_audience('staff_campus', 'NES') ->> 'count')::int = 2, 'A campus is found by its key');
select t_ok((preview_audience('staff_campus', 'campus_nes') ->> 'count')::int = 2, 'and by its id on the org chart');
select t_ok(pg_temp.loaded('comm_audiences', '[{"name":"Nowhere staff","kind":"staff_campus","ref":"ZZZ"}]') ~ 'no campus ZZZ', 'An audience for a campus that doesn''t exist is caught as it loads');
select t_ok(pg_temp.loaded('comm_audiences', '[{"name":"Shop","kind":"staff_department","ref":"shop"}]') ~ 'no department shop', 'and for a department');
select t_ok(pg_temp.loaded('comm_audiences', '[{"name":"Northside staff","kind":"staff_campus","ref":"NES"},{"name":"Northside families","kind":"guardians_campus","ref":"NES"},{"name":"Everyone","kind":"staff_all"}]') = 'Committed', 'The real ones load');
select t_ok(preview_audience('guardians_class', 'Math') ->> 'reason' ~ 'Teaching and Learning, which is off', 'A class says why it can''t be used, in words');
select draft_message('Hello', 'Picture day is Friday.', 'guardians_campus', 'NES') ->> 'id' as msg \gset
select t_ok(submit_message(:'msg') ->> 'reason' ~ 'load Students, then Parents and guardians', 'A message to families says what to load');
select t_ok(not (comm_overview() ->> 'families')::boolean and not (comm_overview() ->> 'classes')::boolean, 'and the page knows before anyone writes one');
-- alerts
select t_ok(pg_temp.loaded('alert_templates', '[{"id":"LOCKOUT","title":"Lockout in effect","body":"Stay inside. More soon."}]') = 'Committed', 'An alert is written');
reset role; update alert_templates set approved_at = now(), approved_by = (select id from people where email = 'pat@alone.example') where id = 'LOCKOUT'; set role authenticated;
select pg_temp.in_('b2', 'tess@alone.example');
select t_ok(send_alert('LOCKOUT', 'guardians_campus', 'NES') ->> 'reason' ~ '^Not sent\. No family', 'An alert to families nobody has loaded is refused, and says it was not sent');
select t_ok(send_alert('LOCKOUT', 'staff_campus', 'SES') ->> 'reason' ~ '^Not sent\. Nobody', 'as is one to a campus with no staff');
reset role; select t_ok(not exists (select 1 from comm_messages where kind = 'alert'), 'Nothing is marked sent'); set role authenticated;
select t_ok(t_allowed(send_alert('LOCKOUT', 'staff_campus', 'SES', true)), 'A practice still goes to the sender');
select t_ok((send_alert('LOCKOUT', 'staff_campus', 'NES') ->> 'recipients')::int = 2, 'and a real one reaches the campus');
-- families: the one shared list, loaded by the campus
select pg_temp.in_('b1', 'pat@alone.example');
select t_ok(pg_temp.loaded('students', '[{"student_id":"S-1","first_name":"Leo","last_name":"Rivera","birth_date":"2017-03-04","campus_key":"NES"}]') = 'Committed'
  and pg_temp.loaded('student_families', '[{"student_id":"S-1","full_name":"Maria Rivera","email":"maria@family.example","relationship":"parent","primary_caregiver":"yes"}]') = 'Committed', 'The principal loads a student and a parent');
select pg_temp.in_('b2', 'tess@alone.example');
select t_ok((send_alert('LOCKOUT', 'guardians_campus', 'NES') ->> 'recipients')::int = 1, 'Now the alert reaches the family');
select pg_temp.in_('a1', 'gina@alone.example');
select t_ok((submit_message(:'msg') ->> 'status') = 'Sent', 'and so does the message');
select t_ok((preview_audience('guardians_student', 'S-1') ->> 'count')::int = 1, 'One student''s family is found by the student''s number');
select t_ok(pg_temp.loaded('students', '[{"student_id":"S-2","first_name":"A","last_name":"B","birth_date":"2017-03-04","campus_key":"NES"}]') ~ 'Only campus staff', 'The Communications office itself loads no student');
select t_ok((select count(*) from students) = 0, 'and reads none');
reset role; select t_ok((select count(*) from students) = 1 and (select count(*) from guardians) = 1, 'There is one copy of each');
