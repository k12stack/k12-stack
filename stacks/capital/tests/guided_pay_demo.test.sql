-- Guided contractor pay (0237), on the demo district: Time to pay contractors says, for each open contract, the step
-- its pay application is on and who may take it; Decide opens the stack's own card when the step is the asker's;
-- Nudge asks the owner inside K12 Stack; and the to-dos follow the step as it moves.
-- Run: core/tests/run.sh stacks/capital/tests/guided_pay_demo.test.sql
\i supabase/seed/demo.sql

select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
insert into auth.users (id, is_anonymous) select md5('gp' || key)::uuid, true from demo_personas where person is not null;
insert into demo_sessions (auth_user_id, persona) select md5('gp' || key)::uuid, key from demo_personas where person is not null;
create function gp_as(p_persona text) returns void language sql as $$
  select set_config('request.jwt.claim.sub', md5('gp' || p_persona)::uuid::text, false) $$;
create function gp_ans() returns jsonb language sql as $$
  select answer_step('capital.contractor_pay', 'answer', '{"facts":{}}') -> 'answer' $$;
create function gp_step(p_like text) returns jsonb language sql as $$
  select s from jsonb_array_elements(gp_ans() -> 'steps') s where s ->> 'title' like p_like limit 1 $$;
create function gp_todo(p_source text) returns text[] language sql as $$
  select coalesce(array_agg(x ->> 'key' order by x ->> 'key'), '{}') from jsonb_array_elements(my_work() -> 'items') x where x ->> 'source' = p_source $$;
create function gp_name(p_persona text) returns text language sql as $$
  select p.full_name from demo_personas d join people p on p.id = d.person where d.key = p_persona $$;

select (select c.id from construction_contracts c join records v on v.id = c.vendor where c.kind = 'Construction' and c.project = 'CP-DEMO1' limit 1) as cmar,
       (select c.id from construction_contracts c where c.kind = 'Professional services' and c.project = 'CP-DEMO2' limit 1) as ae \gset
set role authenticated;

-- ===== Who is on first =====
select gp_as('pm_director');
select t_ok(jsonb_array_length(gp_ans() -> 'steps') >= 2, 'Time to pay contractors now walks through each open contract');
select t_ok(gp_step('Riverbend%') is not null, 'Each step names the project and the contractor');
select t_ok((select bool_and(not s ? 'ids' and not s ? 'code') from jsonb_array_elements(gp_ans() -> 'steps') s),
  'People ids and step codes stay on the server');
select t_ok(exists (select 1 from jsonb_array_elements(gp_ans() -> 'steps') s
                     where s ->> 'step' like 'Accounts Payable approves the invoice for pay application #3 (%'
                       and s ->> 'who' like gp_name('bo_ap_manager') || '%' and not (s ->> 'mine')::boolean
                       and s -> 'nudge' ->> 'ref' = :'cmar' and s -> 'decide' = 'null'::jsonb),
  'The third CMAR pay application waits on Accounts Payable, and names who may approve it');
select t_ok(exists (select 1 from jsonb_array_elements(gp_ans() -> 'steps') s
                     where s ->> 'step' like format('The project manager enters the %s pay application from %%', to_char(date_trunc('month', current_date) - interval '1 day', 'FMMonth'))
                       and s ->> 'who' like gp_name('pm_manager') || '%' and s -> 'nudge' ->> 'ref' = :'ae'),
  'The architect is paid through an earlier month, so the project manager owes last month''s entry (Thomas''s example)');
select t_ok(gp_ans() ->> 'say' like (gp_ans() -> 'steps' -> 0 ->> 'title') || ': ' || (gp_ans() -> 'steps' -> 0 ->> 'step') || ' Waiting on %. 1 more contract has a step waiting. %',
  'The sentence leads with who is on first, so Siri says it too');

-- ===== Nudge: inside K12 Stack only =====
select t_ok((nudge_step('capital.contractor_pay', :'ae')) ->> 'say' = format('I asked %s. It is on their list and their phone.', gp_name('pm_manager')),
  'Nudging the step asks its owner');
select t_ok((nudge_step('capital.contractor_pay', :'ae')) ->> 'say' = format('%s was already asked today.', gp_name('pm_manager')),
  'and asking again the same day sends nothing more');
select t_ok(not t_allowed(nudge_step('anything.else', 'x')), 'Only listed sources can be nudged');
reset role;
select t_ok((select count(*) from notifications n join demo_personas d on d.person = n.person
              where d.key = 'pm_manager' and n.topic = 'capital.pay_app_nudge') = 1, 'One notice reached the project manager');
select t_ok(_push_words('capital.pay_app_nudge') ->> 'body' = 'A pay application is waiting on you'
        and position('$' in (select string_agg(body, '') from push_outbox where topic = 'capital.pay_app_nudge')) is null,
  'A phone shows only the kind of ask, never the contract or the amount');
select t_ok(exists (select 1 from audit_log where action = 'capital.pay_app.nudge'), 'The nudge is audited');
set role authenticated;

select gp_as('pm_manager');
select t_ok(gp_todo('capital.pay_apps') = array['Nudge:' || :'ae' || ':enter'], 'The nudged entry is on the project manager''s list');
select t_ok((gp_step('%' || (select name from records r join construction_contracts c on c.vendor = r.id where c.id = :'ae')) ->> 'mine')::boolean
        and gp_step('%' || (select name from records r join construction_contracts c on c.vendor = r.id where c.id = :'ae')) ->> 'who' = 'You',
  'and the step says it is theirs');
select t_ok(not t_allowed(nudge_step('capital.contractor_pay', :'ae')), 'Nobody nudges their own step');

-- ===== The project manager enters it; it moves to certify =====
select (submit_pay_app(:'ae', (date_trunc('month', current_date) - interval '1 day')::date,
          (select jsonb_agg(jsonb_build_object('sov_line', s.id, 'this_period', 40000)) from sov_lines s where s.cc = :'ae' and s.line_no = 2))) ->> 'id' as pa \gset
select t_ok(gp_todo('capital.pay_apps') = '{}', 'Entering it takes the nudge off the list');
select gp_as('pm_chief');
select t_ok(gp_todo('capital.pay_apps') = array['Certify:' || :'pa'], 'A construction manager now has Certify on their list');
select t_ok(my_work_review('capital.pay_apps', 'Certify:' || :'pa') #>> '{review,rec,verdict}' = 'Certify once the work matches'
        and my_work_review('capital.pay_apps', 'Certify:' || :'pa') #>> '{review,rec,recommend}' = 'approve'
        and exists (select 1 from jsonb_array_elements(my_work_review('capital.pay_apps', 'Certify:' || :'pa') #> '{review,rec,reasons}') r
                     where r ->> 'name' = 'Work in place' and r -> 'ok' = 'null'::jsonb),
  'The card runs the checks and leaves what only a site visit can confirm to the person');
select t_ok(gp_step('Riverbend%') is not null and exists (select 1 from jsonb_array_elements(gp_ans() -> 'steps') s
              where (s ->> 'mine')::boolean and s -> 'decide' ->> 'key' = 'Certify:' || :'pa' and s -> 'decide' ->> 'source' = 'capital.pay_apps'),
  'Their own step comes with Decide, which opens that card');
select t_ok((gp_ans() -> 'steps' -> 0 ->> 'mine')::boolean, 'and comes first');
select gp_as('pm_manager');
select t_ok(my_work_review('capital.pay_apps', 'Certify:' || :'pa') ->> 'allowed' = 'false',
  'Whoever entered it gets no card to certify it');

select gp_as('pm_chief');
select t_ok(t_allowed(certify_pay_app(:'pa')), 'Certifying from the phone runs the stack''s own function');
select gp_as('pm_director');
select t_ok(gp_todo('capital.pay_apps') = array['Approve:' || :'pa'], 'The director now has Approve on their list');
select t_ok(my_work_review('capital.pay_apps', 'Approve:' || :'pa') #>> '{review,rec,recommend}' = 'approve', 'and the card recommends approving it');
select t_ok(t_allowed(approve_pay_app(:'pa')), 'Approving sends it on to Accounts Payable');
select t_ok(gp_todo('capital.pay_apps') = '{}', 'and leaves the director''s list');
select gp_as('bo_ap_manager');
select t_ok(exists (select 1 from jsonb_array_elements(gp_ans() -> 'steps') s
                     where (s ->> 'mine')::boolean and s -> 'decide' ->> 'source' = 'finance.needs_me' and s -> 'decide' ->> 'key' like 'Approve an invoice:%'),
  'Accounts Payable''s step opens the invoice card they already decide on the phone');

-- ===== Return =====
select gp_as('pm_manager');
select (submit_pay_app(:'cmar', current_date, (select jsonb_agg(jsonb_build_object('sov_line', s.id, 'this_period', 1000)) from sov_lines s where s.cc = :'cmar' and s.line_no = 1))) ->> 'id' as pa2 \gset
select gp_as('pm_chief');
select t_ok(not t_allowed(return_pay_app(:'pa2', '')), 'Returning needs a reason');
select t_ok(t_allowed(return_pay_app(:'pa2', 'Stored materials need invoices')), 'Returning from the phone runs the stack''s own function');
select gp_as('pm_director');
select t_ok(exists (select 1 from jsonb_array_elements(gp_ans() -> 'steps') s where s ->> 'step' like 'The project manager enters pay application #% again. It was sent back.'),
  'A returned pay application goes back to the project manager');

-- ===== Who reads it =====
select gp_as('campus_teacher');
select t_ok(not t_allowed(nudge_step('capital.contractor_pay', :'cmar')), 'Someone outside Construction and Finance can''t nudge');
