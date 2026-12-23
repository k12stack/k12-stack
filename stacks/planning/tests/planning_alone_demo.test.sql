-- The Planning and Funding Stack used by itself (0523): a plan already written, its money and its results load from sheets, a
-- second person approves it, and an account code is kept as typed when there is no chart of accounts to check it against.
insert into auth.users (id, email, email_confirmed_at, is_anonymous) values
  ('23000000-0000-0000-0000-0000000000a1', 'owner@onlyplan-isd.example', now(), false), ('23000000-0000-0000-0000-0000000000b1', 'principal@onlyplan-isd.example', now(), false),
  ('23000000-0000-0000-0000-0000000000b2', 'teacher@onlyplan-isd.example', now(), false);
create function pg_temp.in_(p_n text, p_mail text) returns void language sql as $$
  select set_config('request.jwt.claims', format('{"sub":"23000000-0000-0000-0000-0000000000%s","is_anonymous":false,"app_metadata":{"provider":"google"},"email":"%s","user_metadata":{"full_name":"Pia Owner"}}', p_n, p_mail), false) $$;
create function pg_temp.loaded(p_kind text, p_rows jsonb) returns text language plpgsql as $$
declare r jsonb := import_rows(p_kind, p_rows, true, p_kind || '.csv'); begin
  return coalesce((select string_agg(x ->> 'message', '; ') from jsonb_array_elements(r -> 'results') x where not (x ->> 'ok')::boolean), r ->> 'status', r::text); end $$;
create function pg_temp.hat(p_label text) returns boolean language sql as $$
  select (switch_hat((select (h ->> 'person')::uuid from jsonb_array_elements(whoami() -> 'hats') h where h ->> 'label' = p_label)) ->> 'allowed')::boolean $$;
select set_config('k12.org', '', false);
set role authenticated;
select pg_temp.in_('a1', 'owner@onlyplan-isd.example');
select t_ok(t_allowed(create_organization('OnlyPlan ISD', '{planning_funding}', true)), 'A district signs up for Planning and Funding and nothing else');
select t_ok(pg_temp.hat('Director') and pg_temp.loaded('records', '[{"kind":"location","key":"NES","name":"Northside Elementary"}]') = 'Committed', 'with a school');
select t_ok(pg_temp.hat('System Architect') and t_allowed(save_org_unit('campus_nes', 'Northside Elementary', 'campus', 'supt', null, 'NES')), 'on the org chart');
select t_ok(pg_temp.loaded('people', '[{"email":"principal@onlyplan-isd.example","full_name":"Pat Moss","level":"3","department":"campus_nes","job_title":"Principal"},{"email":"teacher@onlyplan-isd.example","full_name":"Tia Reed","level":"1","department":"campus_nes","job_title":"Teacher"}]') = 'Committed', 'and its staff');

-- ===== The principal loads the plan =====
select pg_temp.in_('b1', 'principal@onlyplan-isd.example');
select t_ok(pg_temp.loaded('planning_lines', '[
  {"school_year":"2026-2027","plan_for":"NES","goal":"Every student reads on grade level","objective":"Raise grade 3 reading at Meets from 41 to 50 percent","measure":"STAAR Reading","population":"Grade 3","unit":"percent","baseline":"41","target":"50","due_on":"2027-05-28","strategy":"Add a small group reading block each day","owner_email":"principal@onlyplan-isd.example","starts_on":"2026-09-08","ends_on":"2027-05-14"},
  {"school_year":"2026-27","plan_for":"northside elementary","goal":"every student reads on grade level","objective":"Raise grade 3 reading at Meets from 41 to 50 percent","strategy":"Train every teacher in the reading program","owner_email":"principal@onlyplan-isd.example"}]') = 'Committed', 'A plan already written loads, one row for each strategy');
select (select (g -> 'objectives' -> 0) from jsonb_array_elements(pf_plan(p.id) -> 'goals') g limit 1) as o, p.id as plan from (select (x ->> 'id')::uuid id from jsonb_array_elements(pf_plan_list() -> 'plans') x limit 1) p \gset
select t_ok(jsonb_array_length(pf_plan(:'plan') -> 'goals') = 1 and jsonb_array_length(:'o'::jsonb -> 'strategies') = 2, 'Rows that repeat a goal and an objective add to them: one goal, one objective, two strategies');
select t_ok(pf_plan(:'plan') ->> 'status' = 'Draft', 'It is a draft');
select t_ok(pg_temp.loaded('planning_money', '[{"school_year":"2026-27","plan_for":"NES","strategy":"Add a small group reading block each day","source":"Title I, Part A","fiscal_year":"2027","planned":"18500","account_key":"211-11-6119","note":"Two aides"}]') = 'Committed', 'The money behind it loads');
select t_ok(pf_plan(:'plan')::text ~ 'Account 211-11-6119, as typed, not checked. Two aides', 'with its account code kept as typed and marked not checked');
select t_ok(pg_temp.loaded('planning_money', '[{"school_year":"2026-27","plan_for":"NES","strategy":"Something else entirely","source":"General Fund","fiscal_year":"2027","planned":"5"}]') ~ 'no strategy worded', 'Money for a strategy that is not in the plan is refused');
select t_ok(pg_temp.loaded('planning_lines', '[{"school_year":"2026-27","plan_for":"District","goal":"A district goal","objective":"A district objective in a sentence"}]') ~ 'Planning and Accountability', 'A principal loads only the campus''s own plan');
select t_ok(pg_temp.loaded('planning_needs', '[{"school_year":"2026-27","plan_for":"NES","category":"Student achievement","statement":"Two in five grade 3 students read at Meets","data_source":"STAAR Reading, spring 2026","priority":"yes"}]') = 'Committed', 'What the data review found loads too');
select pf_submit_plan(:'plan') as sent \gset
select t_ok(jsonb_array_length(pf_plan(:'plan') -> 'needs') = 1 and t_allowed(:'sent'::jsonb) and not t_allowed(pf_decide_plan(:'plan', true)), 'The principal submits it and can''t approve it');
select pg_temp.in_('a1', 'owner@onlyplan-isd.example'); select pg_temp.hat('Director');
select t_ok(t_allowed(pf_decide_plan(:'plan', true)), 'A second person approves it');
select t_ok(pg_temp.loaded('planning_money', '[{"school_year":"2026-27","plan_for":"NES","strategy":"Add a small group reading block each day","source":"General Fund","fiscal_year":"2027","planned":"5"}]') ~ 'sealed', 'and after that no sheet changes it');

-- ===== Results =====
select pg_temp.in_('b1', 'principal@onlyplan-isd.example');
select t_ok(pg_temp.loaded('planning_results', '[{"school_year":"2026-27","plan_for":"NES","objective":"Raise grade 3 reading at Meets from 41 to 50 percent","measured_on":"2026-12-11","value":"44%","note":"Middle of year"}]') = 'Committed', 'A result loads');
select t_ok(import_rows('planning_results', '[{"school_year":"2026-27","plan_for":"NES","objective":"Raise grade 3 reading at Meets from 41 to 50 percent","measured_on":"2026-12-11","value":"44"}]', true)::text ~ 'Already recorded', 'once');
select t_ok((pf_plan(:'plan') #>> '{goals,0,objectives,0,standing,latest}')::numeric = 44, 'and shows on the plan');
select pg_temp.in_('b2', 'teacher@onlyplan-isd.example');
select t_ok(pg_temp.loaded('planning_results', '[{"school_year":"2026-27","plan_for":"NES","objective":"Raise grade 3 reading at Meets from 41 to 50 percent","measured_on":"2026-12-12","value":"90"}]') <> 'Committed', 'Someone with no part in the plan records nothing');
