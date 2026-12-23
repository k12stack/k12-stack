-- The Human Resource Stack used by itself (0520, 0521): work calendars, the new hire checklist, registry checks and the
-- substitute list all load from sheets, and the substitutes get their sign-in role when the Employee Stack is turned on.
insert into auth.users (id, email, email_confirmed_at, is_anonymous) values
  ('21000000-0000-0000-0000-0000000000a1', 'owner@onlyhr-isd.example', now(), false), ('21000000-0000-0000-0000-0000000000b2', 'teacher@onlyhr-isd.example', now(), false);
create function pg_temp.in_(p_n text, p_mail text) returns void language sql as $$
  select set_config('request.jwt.claims', format('{"sub":"21000000-0000-0000-0000-0000000000%s","is_anonymous":false,"app_metadata":{"provider":"google"},"email":"%s","user_metadata":{"full_name":"Hana Owner"}}', p_n, p_mail), false) $$;
create function pg_temp.loaded(p_kind text, p_rows jsonb) returns text language plpgsql as $$
declare r jsonb := import_rows(p_kind, p_rows, true, p_kind || '.csv'); begin
  return coalesce((select string_agg(x ->> 'message', '; ') from jsonb_array_elements(r -> 'results') x where not (x ->> 'ok')::boolean), r ->> 'status', r::text); end $$;
create function pg_temp.hat(p_label text) returns boolean language sql as $$
  select (switch_hat((select (h ->> 'person')::uuid from jsonb_array_elements(whoami() -> 'hats') h where h ->> 'label' = p_label)) ->> 'allowed')::boolean $$;
create function pg_temp.copied() returns void language plpgsql security definer as $$   -- what a new district is given from 0500 on
declare o uuid := (select id from public.organizations where slug = 'onlyhr-isd'); begin
  insert into public.role_capabilities (org_id, base, capability) select o, base, capability from public.role_capabilities where org_id = (select id from public.organizations where kind = 'demo' limit 1) on conflict do nothing;
  perform public._campus_setup(o); perform set_config('k12.org', '', false); end $$;
select set_config('k12.org', '', false);
set role authenticated;
select pg_temp.in_('a1', 'owner@onlyhr-isd.example');
select t_ok(t_allowed(create_organization('OnlyHR ISD', '{hr}', true)), 'A district signs up for Human Resource and nothing else');
reset role; select pg_temp.copied(); set role authenticated;
select pg_temp.hat('Director');
select t_ok(not my_capabilities('campus') ? 'campus.desk.manage', 'The Employee Stack''s permission does nothing here');
select t_ok(pg_temp.loaded('records', '[{"kind":"location","key":"NES","name":"Northside Elementary"}]') = 'Committed', 'It has a school');
select t_ok(pg_temp.loaded('work_calendars', '[{"calendar_code":"187","school_year":"2026-2027","name":"Teachers","first_day":"2026-08-05","last_day":"2027-05-28","holidays":"2026-09-07, 2026-11-23..2026-11-27","pay_frequency":"Monthly","first_pay_date":"2026-08-31"}]') = 'Committed', 'HR loads a work calendar');
select t_ok((select contract_days from calendar_summary where code = '187') = 213 - 6 and (select checks from calendar_summary where code = '187') = 12, 'with its holidays out and twelve paydays');
select t_ok(import_rows('work_calendars', '[{"calendar_code":"187","school_year":"2026-2027","name":"Teachers","first_day":"2027-08-05","last_day":"2027-05-28"}]', false)::text ~ 'last day must be after', 'A calendar that ends before it starts is refused');
select t_ok(pg_temp.hat('System Architect') and pg_temp.loaded('people', '[{"email":"teacher@onlyhr-isd.example","full_name":"Tia Reed","level":"1","employee_id":"E2"}]') = 'Committed', 'A teacher has an account');

-- ===== The new hire checklist =====
select pg_temp.hat('Director');
reset role; delete from onboarding_templates where org_id = (select id from organizations where slug = 'onlyhr-isd'); set role authenticated;   -- as a district that was given none
select t_ok(start_onboarding((select id from people where email = 'teacher@onlyhr-isd.example')) ->> 'reason' ~ 'New hire checklist sheet', 'With no checklist, starting one says what to load');
select t_ok(pg_temp.loaded('onboarding_steps', '[{"step":"registry","title":"Registry checked","due_days_from_start":"-1"},{"step":"handbook","title":"Read the handbook","who_does_it":"Employee","due_days_from_start":"5"},{"step":"badge","title":"Badge made"}]') = 'Committed', 'The checklist loads from a sheet');
select t_ok(jsonb_array_length(onboarding_checklist() -> 'steps') = 3 and onboarding_checklist() #>> '{steps,0,key}' = 'registry' and (onboarding_checklist() ->> 'can_change')::boolean, 'and is read back in the order it is due');
select t_ok(t_allowed(save_onboarding_step(null, 'Order a laptop', 'HR', 2)) and t_allowed(save_onboarding_step('badge', null, null, 0, true)) and jsonb_array_length(onboarding_checklist() -> 'steps') = 3, 'A step is added and one is taken away');
select t_ok((start_onboarding((select id from people where email = 'teacher@onlyhr-isd.example')) ->> 'items')::int = 3, 'A new hire gets the three steps');
select t_ok(pg_temp.loaded('registry_checks', '[{"employee_id":"E2","checked_on":"2026-07-15","result":"Not listed"}]') = 'Committed', 'A registry check loads');
select t_ok((select done_at is not null from onboarding_items where item_key = 'registry'), 'and closes its step');
select t_ok(pg_temp.loaded('registry_checks', '[{"employee_id":"E2","checked_on":"2026-07-15","result":"Maybe"}]') ~ 'Not listed or Listed', 'Any other result is refused');

-- ===== Substitutes without the Employee Stack =====
select t_ok(pg_temp.loaded('substitutes', '[{"email":"sub@onlyhr-isd.example","full_name":"Sal Ives","phone":"281-555-0142","job_types":"Teacher"}]') = 'Committed', 'The Substitutes sheet loads');
select t_ok(jsonb_array_length(hr_subs() -> 'subs') = 1, 'and HR sees the pool');
select t_ok(not exists (select 1 from role_assignments a join people p on p.id = a.person_id where p.email = 'sub@onlyhr-isd.example'), 'A substitute is given no HR role');
select t_ok(pg_temp.hat('System Architect') and t_allowed(add_stacks('{campus}')), 'The district adds the Employee Stack');
select t_ok((select count(*) = 1 from role_assignments a join people p on p.id = a.person_id where p.email = 'sub@onlyhr-isd.example' and a.department_id = 'campus_services' and a.role = 'Substitute'), 'and the substitute can sign in to take jobs');

-- ===== Who may not =====
select pg_temp.in_('b2', 'teacher@onlyhr-isd.example');
select t_ok(not t_allowed(onboarding_checklist()) and not t_allowed(save_onboarding_step(null, 'x', 'HR', 0)), 'A teacher neither reads nor changes the checklist');
select t_ok(pg_temp.loaded('work_calendars', '[{"calendar_code":"9","school_year":"2026-2027","name":"x","first_day":"2026-08-05","last_day":"2027-05-28"}]') <> 'Committed', 'nor loads a calendar');
