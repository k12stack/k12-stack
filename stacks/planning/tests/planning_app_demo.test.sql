-- Planning, federal programs and governance on the phone (0255), on the demo district: a plan, an action step,
-- federal documentation and a Board directive are decided on the decision card through each stack's own function;
-- an objective's review is written and filed, and federal documentation filed and submitted, on screens of their own.
-- Every card says who is on first; people the work isn't theirs get nothing, and no detail leaks.
-- Run: core/tests/run.sh stacks/planning/tests/planning_app_demo.test.sql
\i supabase/seed/demo.sql
\i supabase/seed/demo_it.sql
\i supabase/seed/demo_it_network.sql
\i supabase/seed/demo_it_cyber.sql
\i supabase/seed/demo_hiring.sql
\i supabase/seed/demo_campus.sql
\i supabase/seed/demo_students.sql
\i supabase/seed/demo_learning.sql
\i supabase/seed/demo_sis.sql
\i supabase/seed/demo_comms.sql
\i supabase/seed/demo_payroll.sql
\i supabase/seed/demo_energy.sql
\i supabase/seed/demo_governance.sql
\i supabase/seed/demo_public_information.sql
\i supabase/seed/demo_elevate.sql
\i supabase/seed/demo_planning.sql
\i supabase/seed/demo_signatures.sql
\i supabase/seed/demo_transportation.sql

select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
insert into auth.users (id, is_anonymous) select md5('pl' || key)::uuid, true from demo_personas where person is not null;
insert into demo_sessions (auth_user_id, persona) select md5('pl' || key)::uuid, key from demo_personas where person is not null;
create function pl_as(p_persona text) returns void language sql as $$
  select set_config('request.jwt.claim.sub', md5('pl' || p_persona)::uuid::text, false) $$;
create function pl_item(p_source text) returns text language sql as $$
  select i ->> 'key' from jsonb_array_elements(my_work() -> 'items') i where i ->> 'source' = p_source order by i ->> 'key' limit 1 $$;
grant execute on function pl_as(text), pl_item(text) to authenticated;
-- As on Supabase, signed-in people can read storage.objects (0125's policies decide which rows).
grant select on storage.objects to authenticated;
set role authenticated;

-- ===== Approving a plan, on the card =====
select pl_as('learning_cao');
select pl_item('planning.approve') as plan \gset
select t_ok(:'plan' is not null, 'A submitted plan waits on the chief academic officer');
select t_ok((my_work_review('planning.approve', :'plan') ->> 'allowed')::boolean, 'The plan opens on the decision card');
select t_ok(my_work_review('planning.approve', :'plan') -> 'review' -> 'rec' ->> 'recommend' = 'approve', 'A complete plan is recommended for approval');
select t_ok(my_work_review('planning.approve', :'plan') -> 'review' -> 'rec' -> 'reasons' @> '[{"name": "Complete", "ok": true}]', 'The card says it is complete');
select t_ok((my_work_review('planning.approve', :'plan') -> 'review' -> 'next' ->> 'mine')::boolean, 'The card says the decision is theirs');
select t_ok(not (pf_decide_plan(:'plan'::uuid, false, 'no') ->> 'allowed')::boolean, 'Returning it needs a reason');
select t_ok(pf_decide_plan(:'plan'::uuid, false, 'Add a measure for the second strategy.') ->> 'status' = 'Returned', 'Return it with a reason');
select t_ok(not (my_work_review('planning.approve', :'plan') ->> 'allowed')::boolean, 'Once returned, it is off their list');

-- ===== An action step, on the card =====
select pl_as('learning_teacher');
select pl_item('planning.action') as step \gset
select t_ok((my_work_review('planning.action', :'step') ->> 'allowed')::boolean, 'The teacher''s action step opens on the card');
select t_ok(my_work_review('planning.action', :'step') -> 'review' -> 'facts' -> 0 ->> 0 = 'Step', 'The card names the step');
select t_ok((pf_complete_action(:'step'::uuid, 'Regrouped all three grades.') ->> 'allowed')::boolean, 'Mark it done with a note');
reset role;
select t_ok((select status from pf_actions where id = :'step'::uuid) = 'Done', 'The step is done on the plan');
set role authenticated;

-- ===== An objective's review, on its own screen =====
select pl_as('planning_director');
select pl_item('planning.review') as rv \gset
select split_part(:'rv', ':', 1) as obj, split_part(:'rv', ':', 2) as win \gset
select t_ok((planning_review_form(:'obj'::uuid, :'win'::uuid) ->> 'allowed')::boolean, 'The review opens on the phone');
select t_ok((planning_review_form(:'obj'::uuid, :'win'::uuid) ->> 'may_write')::boolean, 'It can still be written');
select t_ok(planning_review_form(:'obj'::uuid, :'win'::uuid) ? 'expected' and planning_review_form(:'obj'::uuid, :'win'::uuid) ? 'baseline',
            'It shows where the objective should be by now');
select t_ok((planning_review_form(:'obj'::uuid, :'win'::uuid) -> 'next' ->> 'mine')::boolean, 'It says filing is theirs');
select t_ok(not (pf_save_review(:'obj'::uuid, :'win'::uuid, '{"implementation": "Under way", "evidence": ""}', true) ->> 'allowed')::boolean,
            'Filing needs the evidence');
select t_ok(pf_save_review(:'obj'::uuid, :'win'::uuid, '{"implementation": "Under way", "evidence": "Six-weeks attendance report (sample)"}', true) ->> 'status' = 'Filed',
            'File the review');
select t_ok(not (planning_review_form(:'obj'::uuid, :'win'::uuid) ->> 'may_write')::boolean
            and planning_review_form(:'obj'::uuid, :'win'::uuid) -> 'next' ->> 'who' = 'Planning and Accountability', 'Once filed, it is not edited');

-- ===== Reviewing federal documentation, on the card =====
select pl_as('bo_finance_chief');
select pl_item('federal_programs.review') as fr \gset
select t_ok((my_work_review('federal_programs.review', :'fr') ->> 'allowed')::boolean, 'Submitted documentation opens on the card');
select t_ok(jsonb_array_length(my_work_review('federal_programs.review', :'fr') -> 'review' -> 'files') >= 1, 'The card lists the files to open');
select t_ok(my_work_review('federal_programs.review', :'fr') -> 'review' -> 'rec' ->> 'recommend' = 'hold', 'It recommends opening the files first');
select t_ok(fp_review(:'fr'::uuid, null) ->> 'status' = 'Under review', 'Take it under review');
select t_ok(not (fp_review(:'fr'::uuid, false, 'no') ->> 'allowed')::boolean, 'Returning it needs what is missing');
select t_ok(fp_review(:'fr'::uuid, false, 'The sign-in sheet is missing.') ->> 'status' = 'Returned', 'Return it with what is missing');

-- ===== Filing federal documentation, on its own screen =====
select pl_as('campus_principal');
-- One with nothing filed yet. The requirement returned above is on this list too, with its file, and keys are random,
-- so the first key alone would sometimes pick it.
select i ->> 'key' as req from jsonb_array_elements(my_work() -> 'items') i
 where i ->> 'source' = 'federal_programs.evidence' and federal_requirement_card((i ->> 'key')::uuid) ->> 'status' = 'Assigned'
 order by i ->> 'key' limit 1 \gset
select t_ok((federal_requirement_card(:'req'::uuid) ->> 'allowed')::boolean, 'The requirement opens on the phone');
select t_ok((federal_requirement_card(:'req'::uuid) ->> 'may_attach')::boolean and not (federal_requirement_card(:'req'::uuid) ->> 'may_submit')::boolean,
            'Files can be added; there is nothing to submit yet');
select t_ok(federal_requirement_card(:'req'::uuid) -> 'next' ->> 'text' like 'File the documentation%', 'It says what to do first');
select t_ok(not (fp_attach_upload(:'req'::uuid, null) ->> 'allowed')::boolean, 'Sending nothing files nothing');
select t_ok(not (fp_attach_upload(:'req'::uuid, jsonb_build_object('sha256', repeat('ab', 32), 'ext', 'pdf')) ->> 'allowed')::boolean,
            'A file that never arrived is not filed');
select federal_requirement_card(:'req'::uuid) -> 'my_files' -> 0 ->> 'document' as mine \gset
select t_ok((fp_attach_evidence(:'req'::uuid, :'mine'::uuid, 'Reused file') ->> 'allowed')::boolean, 'Reuse a file they filed for this grant');
select t_ok((federal_requirement_card(:'req'::uuid) ->> 'may_submit')::boolean
            and federal_requirement_card(:'req'::uuid) -> 'next' ->> 'text' like 'Submit it%', 'Now it can be submitted');
select t_ok((fp_submit(:'req'::uuid, null) ->> 'allowed')::boolean, 'Submit it for review');
select t_ok(federal_requirement_card(:'req'::uuid) -> 'next' ->> 'who' = 'Federal Programs'
            and not (federal_requirement_card(:'req'::uuid) -> 'next' ->> 'mine')::boolean, 'It is with the reviewer now');

-- ===== A Board directive, on the card =====
select pl_as('board_secretary');
select i ->> 'key' as dir from jsonb_array_elements(my_work() -> 'items') i where i ->> 'source' = 'governance.owned' and i ->> 'key' like 'directive:%' limit 1 \gset
select i ->> 'key' as pri from jsonb_array_elements(my_work() -> 'items') i where i ->> 'source' = 'governance.owned' and i ->> 'key' like 'priority:%' limit 1 \gset
select t_ok((my_work_review('governance.owned', :'dir') ->> 'allowed')::boolean, 'A directive opens on the card');
select t_ok(my_work_review('governance.owned', :'dir') -> 'review' -> 'rec' ->> 'recommend' = 'hold', 'It is kept open until reported back');
select t_ok((my_work_review('governance.owned', :'pri') ->> 'allowed')::boolean, 'A priority opens on the card');
select t_ok(not (save_directive(substr(:'dir', 11)::uuid, '{"status": "Done", "note": ""}') ->> 'allowed')::boolean, 'Closing it needs a note');
select t_ok((save_directive(substr(:'dir', 11)::uuid, '{"status": "Done", "note": "Reported at the December meeting."}') ->> 'allowed')::boolean, 'Close it with a note');
reset role;
select t_ok((select status from board_directives where id = substr(:'dir', 11)::uuid) = 'Done', 'The directive is done');
set role authenticated;

-- ===== People it isn't theirs =====
select pl_as('hr_employee');
select t_ok(not (federal_requirement_card(:'req'::uuid) ->> 'allowed')::boolean
            and federal_requirement_card(:'req'::uuid) ->> 'name' is null, 'Someone else gets no requirement and no detail');
select t_ok(not (fp_attach_upload(:'req'::uuid, jsonb_build_object('sha256', repeat('ab', 32), 'ext', 'pdf')) ->> 'allowed')::boolean,
            'Nor can they file against it');
select t_ok(not (planning_review_form(:'obj'::uuid, :'win'::uuid) ->> 'allowed')::boolean
            and planning_review_form(:'obj'::uuid, :'win'::uuid) ->> 'statement' is null, 'Nor read the objective''s review');
select t_ok(not (my_work_review('federal_programs.review', :'fr') ->> 'allowed')::boolean, 'Nor the reviewer''s card');

-- ===== Grants =====
reset role;
select t_ok(not has_function_privilege('anon', 'federal_requirement_card(uuid)', 'execute')
            and not has_function_privilege('anon', 'planning_review_form(uuid, uuid)', 'execute')
            and not has_function_privilege('anon', 'fp_attach_upload(uuid, jsonb, text)', 'execute'), 'Nothing here is open to the public');
select t_ok(not has_function_privilege('authenticated', 'federal_review_review(jsonb)', 'execute')
            and not has_function_privilege('authenticated', 'governance_owned_review(jsonb)', 'execute'), 'The review providers are read only through my_work_review');
