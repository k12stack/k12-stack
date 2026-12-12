-- Board and Governance, phase 6 (0172): changes in law from named sources, impact assessments with recorded legal review, and
-- the policy audit (a word search whose answers a person records).
-- Run: core/tests/run.sh stacks/governance/tests/law_watch.test.sql
-- fixture: none
\set DIR '00000000-0000-0000-0000-0000000000c1'
\set SAM '00000000-0000-0000-0000-0000000000c2'
\set CLK '00000000-0000-0000-0000-0000000000c3'
\set MGR '00000000-0000-0000-0000-0000000000c4'
\set OUT '00000000-0000-0000-0000-0000000000c5'
\set LAW '00000000-0000-0000-0000-0000000000c6'
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
select _gov_today() as today \gset
insert into auth.users (id) values (:'DIR'), (:'SAM'), (:'CLK'), (:'MGR'), (:'OUT'), (:'LAW');
insert into people (id, auth_user_id, full_name, title, level, email) values
  (:'DIR', :'DIR', 'Bea Marsh', 'Board Secretary', 3, 'bea@district.example'), (:'SAM', :'SAM', 'Sam Poole', 'Board Services Specialist', 2, 'sam@district.example'),
  (:'CLK', :'CLK', 'Cleo Park', 'Board Services Clerk', 1, 'cleo@district.example'), (:'MGR', :'MGR', 'Max Reed', 'Board Services Manager', 2, 'max@district.example'),
  (:'OUT', :'OUT', 'Otis Vane', 'Bus driver', 1, 'otis@district.example'), (:'LAW', :'LAW', 'Lena Ortiz', 'General Counsel', 3, 'lena@district.example');
insert into org_units (id, name, kind, reports_to, head_person) values ('board_services', 'Board Services and Governance', 'department', 'supt', :'DIR');
insert into role_assignments (person_id, department_id, role) values (:'DIR', 'board_services', 'Director'), (:'SAM', 'board_services', 'Specialist'), (:'CLK', 'board_services', 'Clerk'), (:'MGR', 'board_services', 'Manager');
update authority_rules set department = 'board_services' where action like 'governance.%' and action not like 'governance.hold%' and action not like 'governance.disposition%' and role_min is not null;
insert into legal_role_holders (role, person_id, reference, assigned_by) values ('legal_counsel', :'LAW', 'Board minutes, sample', :'DIR');

-- Three adopted policies with text, one with no text on file, one retired.
insert into board_policies (id, code, kind, title, department, status) values
  ('b1000000-0000-0000-0000-000000000001', 'BE', 'Local', 'Board meetings', 'Board Services', 'In force'),
  ('b1000000-0000-0000-0000-000000000002', 'CH', 'Local', 'Purchasing', 'Purchasing', 'In force'),
  ('b1000000-0000-0000-0000-000000000003', 'DK', 'Local', 'Assignment and schedules', 'Human Resources', 'In force'),
  ('b1000000-0000-0000-0000-000000000004', 'FD', 'Local', 'Admissions', 'Student Services', 'In force'),
  ('b1000000-0000-0000-0000-000000000005', 'XX', 'Local', 'Old notice rule', 'Board Services', 'Retired');
insert into policy_versions (id, policy, version_no, body, adopted_on, status) values
  ('b2000000-0000-0000-0000-000000000001', 'b1000000-0000-0000-0000-000000000001', 1, 'The Board posts notice of each meeting as Government Code 551.043 requires. The Superintendent prepares the agenda with the Board President.', :'today'::date - 400, 'In force'),
  ('b2000000-0000-0000-0000-000000000002', 'b1000000-0000-0000-0000-000000000002', 1, 'Purchases over the threshold follow Education Code 44.031. Notice of a meeting to award follows section 551.043.', :'today'::date - 400, 'In force'),
  ('b2000000-0000-0000-0000-000000000003', 'b1000000-0000-0000-0000-000000000003', 1, 'The Superintendent assigns staff. Nothing here concerns meetings.', :'today'::date - 400, 'In force'),
  ('b2000000-0000-0000-0000-000000000004', 'b1000000-0000-0000-0000-000000000004', 1, null, :'today'::date - 400, 'In force'),
  ('b2000000-0000-0000-0000-000000000005', 'b1000000-0000-0000-0000-000000000005', 1, 'Old text citing 551.043.', :'today'::date - 900, 'In force');

create function pg_temp.as_user(u uuid, em text default null) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claim.sub', u::text, false);
  perform set_config('request.jwt.claims', jsonb_build_object('sub', u, 'email', em)::text, false);
end $$;
create function pg_temp.attn(k text) returns boolean language sql as $$
  select exists (select 1 from jsonb_array_elements(governance_command_center() -> 'attention') a where a ->> 'kind' = k)
$$;
set role authenticated;

-- ===== sources =====
select pg_temp.as_user(:'CLK');
select t_ok(jsonb_array_length(governance_law_changes() -> 'sources') = 9
        and (select not (s ->> 'official')::boolean from jsonb_array_elements(governance_law_changes() -> 'sources') s where s ->> 'key' = 'tx.tasb')
        and (select bool_and(s ->> 'url' like 'https://%') from jsonb_array_elements(governance_law_changes() -> 'sources') s),
            'Nine named sources; the school boards association is listed as not official');

-- ===== recording a change =====
select t_ok(not t_allowed(save_law_change(null, '{"kind":"Enacted law","reference":"HB 1","title":"A sample act","source":"tx.legislature","source_url":"https://capitol.texas.gov/x","read_on":"2026-01-01"}')), 'A Clerk does not record a change in law');
select pg_temp.as_user(:'SAM');
select t_ok(not t_allowed(save_law_change(null, '{"kind":"Enacted law","reference":"HB 1","title":"A sample act"}')), 'A change needs the address where it was read and the day it was read');
select t_ok(not t_allowed(save_law_change(null, jsonb_build_object('kind', 'Enacted law', 'reference', 'HB 1', 'title', 'A sample act', 'source', 'tx.legislature', 'source_url', 'http://capitol.texas.gov/x', 'read_on', :'today'))), 'The address is https');
select t_ok(not t_allowed(save_law_change(null, jsonb_build_object('kind', 'Enacted law', 'reference', 'HB 1', 'title', 'A sample act', 'source', 'tx.legislature', 'source_url', 'https://capitol.texas.gov/x', 'read_on', :'today'::date + 1))), 'The day it was read is not in the future');
select t_ok(not t_allowed(save_law_change(null, jsonb_build_object('kind', 'Rumor', 'reference', 'HB 1', 'title', 'A sample act', 'source', 'tx.legislature', 'source_url', 'https://capitol.texas.gov/x', 'read_on', :'today'))), 'It has to be one of the six kinds');
select t_ok(not t_allowed(save_law_change(null, jsonb_build_object('kind', 'Enacted law', 'reference', 'HB 1', 'title', 'A sample act', 'source_url', 'https://capitol.texas.gov/x', 'read_on', :'today'))), 'It needs a source, listed or named');
-- C1: an enacted law, effective in 30 days, searching for "551.043"
select save_law_change(null, jsonb_build_object('kind', 'Enacted law', 'reference', 'SB 0000 (sample)', 'title', 'A sample act on meeting notice', 'source', 'tx.legislature',
  'source_url', 'https://capitol.texas.gov/sample', 'read_on', :'today', 'match_terms', jsonb_build_array('551.043', 'xy'), 'topics', jsonb_build_array('Open meetings'))) ->> 'id' as c1 \gset
reset role;
select t_ok((select status = 'Recorded' and match_terms = '{551.043}' and recorded_by = :'SAM' from governance_changes where id = :'c1'), 'Sam records an enacted law; a search term under three letters is dropped');
set role authenticated;
select t_ok(not pg_temp.attn('Change in law'), 'A recorded change that nobody has verified raises nothing');

-- ===== verifying =====
select t_ok(not t_allowed(verify_law_change(:'c1')), 'A Specialist does not verify');
select pg_temp.as_user(:'MGR');
select t_ok(verify_law_change(:'c1') ->> 'reason' like '%effective date%', 'An enacted law is not verified without its effective date');
select pg_temp.as_user(:'SAM');
select t_ok(t_allowed(save_law_change(:'c1', jsonb_build_object('effective_on', :'today'::date + 30))), 'Sam adds the effective date');
select pg_temp.as_user(:'MGR');
select verify_law_change(:'c1') as v1 \gset
select t_ok((:'v1'::jsonb ->> 'allowed')::boolean and (:'v1'::jsonb ->> 'policies_found')::int = 2, 'Max reads the source and verifies it; the word search finds two adopted policies');
select t_ok(not t_allowed(verify_law_change(:'c1')), 'It is verified once');
reset role;
select t_ok((select count(*) = 2 and bool_and(status = 'Possible' and matched = '551.043' and passage like '%551.043%' and risk is null) from governance_policy_findings where change = :'c1')
        and not exists (select 1 from governance_policy_findings f where f.policy in ('b1000000-0000-0000-0000-000000000003', 'b1000000-0000-0000-0000-000000000004', 'b1000000-0000-0000-0000-000000000005')),
            'Each finding is "possible", quotes the passage and carries no risk; a policy that does not use the words, one with no text and a retired one are not found');
select t_ok(exists (select 1 from events where name = 'governance.change.verified' and payload ->> 'reference' = 'SB 0000 (sample)'), 'The verification is announced');
set role authenticated;
select pg_temp.as_user(:'SAM');
select t_ok(save_law_change(:'c1', '{"title":"Changed after the fact"}') ->> 'reason' like '%not edited%', 'A verified change is not edited');
-- a Manager cannot verify what they recorded
select pg_temp.as_user(:'MGR');
select save_law_change(null, jsonb_build_object('kind', 'Adopted rule', 'reference', '19 TAC 000.0 (sample)', 'title', 'A sample commissioner rule', 'source', 'tx.sos',
  'source_url', 'https://www.sos.state.tx.us/sample', 'read_on', :'today', 'effective_on', :'today'::date + 200, 'match_terms', jsonb_build_array('44.031'))) ->> 'id' as c2 \gset
select t_ok(not t_allowed(verify_law_change(:'c2')), 'Max does not verify a change he recorded');
select pg_temp.as_user(:'DIR');
select t_ok(t_allowed(verify_law_change(:'c2')), 'Bea does');
-- what can never be verified
select pg_temp.as_user(:'SAM');
select save_law_change(null, jsonb_build_object('kind', 'Model policy update', 'reference', 'Update 000 (sample)', 'title', 'A sample model policy update', 'source', 'tx.tasb',
  'source_url', 'https://www.tasb.org/sample', 'read_on', :'today', 'match_terms', jsonb_build_array('551.043'))) ->> 'id' as c3 \gset
select save_law_change(null, jsonb_build_object('kind', 'Enacted law', 'reference', 'A blog post', 'title', 'Something read on a website', 'other_source', 'A law firm newsletter',
  'source_url', 'https://example.com/post', 'read_on', :'today', 'effective_on', :'today'::date + 5)) ->> 'id' as c4 \gset
select save_law_change(null, jsonb_build_object('kind', 'Proposed legislation', 'reference', 'HB 0000 (sample)', 'title', 'A sample bill, as filed', 'source', 'tx.legislature',
  'source_url', 'https://capitol.texas.gov/sample-bill', 'read_on', :'today', 'match_terms', jsonb_build_array('551.043'))) ->> 'id' as c5 \gset
select pg_temp.as_user(:'MGR');
select t_ok(verify_law_change(:'c3') ->> 'reason' like '%official sources%' and not t_allowed(verify_law_change(:'c4')), 'An association''s model policy update and something read on another website are never verified');
select t_ok(t_allowed(verify_law_change(:'c5')), 'A proposed bill can be verified as a proposed bill');
reset role;
select t_ok(not exists (select 1 from governance_policy_findings where change in (:'c3', :'c4')), 'An unverified change raises no finding against any policy');
set role authenticated;

-- ===== the command center =====
select pg_temp.as_user(:'DIR');
select t_ok((select count(*) = 1 from jsonb_array_elements(governance_command_center() -> 'attention') a where a ->> 'kind' = 'Change in law' and a ->> 'title' like 'SB 0000 (sample) takes effect%'),
            'The enacted law taking effect in 30 days is on the attention list; the rule 200 days out, the proposed bill, the model update and the blog post are not');
select t_ok(pg_temp.attn('Policy audit') and (governance_command_center() -> 'watch' ->> 'to_verify')::int = 2, 'The possible findings are on the list, and two changes wait to be verified');

-- ===== the impact assessment =====
select pg_temp.as_user(:'CLK');
select t_ok(not t_allowed(save_impact(:'c1', '{"assessment":"x"}')), 'A Clerk does not write the assessment');
select pg_temp.as_user(:'MGR');
select t_ok(t_allowed(save_impact(:'c1', '{"board_action":"Yes","departments":["Board Services","Purchasing"]}')), 'Max starts the assessment');
select t_ok(jsonb_array_length(governance_law_change(:'c1') -> 'impact' -> 'policies') = 2
        and (select bool_and(p ->> 'how' = 'Matched on words') from jsonb_array_elements(governance_law_change(:'c1') -> 'impact' -> 'policies') p), 'It starts with the two policies the word search found, labelled as a word match');
select t_ok(t_allowed(set_impact_policy(:'c1', 'b1000000-0000-0000-0000-000000000003', true)) and t_allowed(set_impact_policy(:'c1', 'b1000000-0000-0000-0000-000000000002', false)), 'A person adds a policy the search missed and removes one it should not have found');
select t_ok((select count(*) = 2 and bool_or(p ->> 'how' = 'Chosen by a person') and not bool_or(p ->> 'code' = 'CH') from jsonb_array_elements(governance_law_change(:'c1') -> 'impact' -> 'policies') p), 'The list shows which were matched on words and which a person chose');
select t_ok(move_impact(:'c1', 'Legal review') ->> 'reason' like '%Write the assessment%', 'It does not go to legal review with nothing written');
select t_ok(not t_allowed(add_impact_obligation(:'c1', 'Update the notice procedure', :'today'::date + 20)), 'No calendar entry before legal review');
select t_ok(t_allowed(save_impact(:'c1', '{"assessment":"Notice of each meeting will have to be posted earlier than the district does today.","recommended":"Revise BE (Local) and the posting checklist."}'))
        and t_allowed(move_impact(:'c1', 'Legal review')), 'With the assessment written, it goes to legal review');
reset role;
select t_ok((select t.kind = 'legal_review' and t.title like 'Legal review: SB 0000%' and t.due = :'today'::date + 30 and t.details like '%does not perform one%'
               and exists (select 1 from task_assignments x where x.task_id = t.id and x.assignee = :'LAW')
               from tasks t where t.id = (select legal_task from governance_impacts where change = :'c1')), 'A legal review task goes to the district''s counsel, due on the effective date');
set role authenticated;
select t_ok(save_impact(:'c1', '{"assessment":"Changed while under review, which is not allowed."}') ->> 'reason' like '%legal review%', 'The assessment is not changed while it is with legal review');
select t_ok(not t_allowed(move_impact(:'c1', 'Reviewed', 'Counsel agrees.')), 'Max does not record the legal review of an assessment he wrote');
select pg_temp.as_user(:'DIR');
select t_ok(not t_allowed(move_impact(:'c1', 'Reviewed', '')), 'The review is recorded with who reviewed it and what they concluded');
select t_ok(t_allowed(move_impact(:'c1', 'Reviewed', 'Lena Ortiz, general counsel: agrees; revise BE (Local) before the effective date.')), 'Bea records counsel''s review');
select t_ok(not pg_temp.attn('Change in law'), 'With a reviewed assessment the line leaves the attention list');
reset role;
select t_ok((select status = 'Complete' from tasks where id = (select legal_task from governance_impacts where change = :'c1'))
        and exists (select 1 from events where name = 'governance.impact.reviewed' and payload ->> 'board_action' = 'Yes'), 'The task is closed and the review is announced');
set role authenticated;
select t_ok(t_allowed(add_impact_obligation(:'c1', 'Update the notice procedure', :'today'::date + 20)) and not t_allowed(add_impact_obligation(:'c1', 'A second one', :'today'::date + 21)),
            'A reviewed assessment of a verified law puts one date on the governance calendar');
reset role;
select t_ok((select category = 'Change in law' and due_on = :'today'::date + 20 and note like '%SB 0000 (sample)%https://capitol.texas.gov/sample%' from governance_obligations where title = 'Update the notice procedure'), 'The calendar entry names the law and its source');
set role authenticated;
-- a proposed bill can be assessed for planning, and never puts a date on the calendar
select pg_temp.as_user(:'MGR');
select t_ok(t_allowed(save_impact(:'c5', '{"assessment":"If this passes, posting rules would change. Nothing to do yet."}')) and t_allowed(move_impact(:'c5', 'Legal review')), 'A proposed bill can be assessed');
select pg_temp.as_user(:'DIR');
select t_ok(t_allowed(move_impact(:'c5', 'Reviewed', 'Counsel: watch only.')) and add_impact_obligation(:'c5', 'Act on the bill', :'today'::date + 20) ->> 'reason' like '%Proposed legislation%', 'Its reviewed assessment still puts nothing on the calendar');

-- ===== the policy audit =====
select pg_temp.as_user(:'CLK');
select t_ok(not t_allowed(run_policy_audit()), 'A Clerk does not run the audit');
select pg_temp.as_user(:'SAM');
select t_ok((run_policy_audit() ->> 'new_findings')::int = 0, 'Run again, the audit finds nothing new: each policy and change is raised once');
select t_ok((governance_policy_audit() ->> 'policies_searched')::int = 3 and jsonb_array_length(governance_policy_audit() -> 'not_searchable') = 1 and (governance_policy_audit() ->> 'changes_searched')::int = 2,
            'It says what it searched: three policies with text, two verified changes with terms, and one policy it could not search');
select t_ok((select count(*) = 3 from jsonb_array_elements(governance_policy_audit() -> 'findings')) and (select count(*) = 1 from jsonb_array_elements(governance_policy_audit() -> 'findings') f where f -> 'change' ->> 'reference' like '19 TAC%'),
            'Three possible findings: two for the act, one for the rule. The proposed bill is not searched');
select (select f ->> 'id' from jsonb_array_elements(governance_policy_audit() -> 'findings') f where f ->> 'code' = 'BE') as f_be,
       (select f ->> 'id' from jsonb_array_elements(governance_policy_audit() -> 'findings') f where f ->> 'code' = 'CH' and f -> 'change' ->> 'reference' like 'SB%') as f_ch \gset
select t_ok(not t_allowed(decide_policy_finding(:'f_be', 'Confirmed', 'Looks wrong to me.', 'High')), 'A Specialist does not record counsel''s answer');
select t_ok(t_allowed(decide_policy_finding(:'f_be', 'Legal review')), 'Sam sends a finding to legal review');
select pg_temp.as_user(:'MGR');
select t_ok(not t_allowed(decide_policy_finding(:'f_be', 'Confirmed', 'Counsel: the policy repeats the old period.')) and not t_allowed(decide_policy_finding(:'f_be', 'Confirmed', '', 'High')), 'Confirming needs the reviewer''s conclusion and the risk as they see it');
select t_ok(t_allowed(decide_policy_finding(:'f_be', 'Confirmed', 'Counsel: the policy repeats the old period.', 'High')), 'Max records that counsel confirmed it');
select t_ok(t_allowed(decide_policy_finding(:'f_ch', 'Dismissed', 'Counsel: the reference is general; no change needed.')), 'and that counsel dismissed the other');
select pg_temp.as_user(:'SAM');
select t_ok((run_policy_audit() ->> 'new_findings')::int = 0, 'A dismissed finding does not come back when the audit runs again');
-- a new policy that uses the words is found on the next run
reset role;
insert into board_policies (id, code, kind, title, status) values ('b1000000-0000-0000-0000-000000000006', 'BEC', 'Local', 'Closed meetings', 'In force');
insert into policy_versions (policy, version_no, body, adopted_on, status) values ('b1000000-0000-0000-0000-000000000006', 1, 'Notice under 551.043 names each closed session.', :'today'::date - 10, 'In force');
insert into policy_revisions (id, policy, base_version, proposed_body, reason, drafted_by) values
  ('b3000000-0000-0000-0000-000000000001', 'b1000000-0000-0000-0000-000000000001', 'b2000000-0000-0000-0000-000000000001', 'The Board posts notice as the law requires.', 'Change in law', :'SAM'),
  ('b3000000-0000-0000-0000-000000000002', 'b1000000-0000-0000-0000-000000000002', 'b2000000-0000-0000-0000-000000000002', 'Purchasing text.', 'Other', :'SAM');
set role authenticated;
select t_ok((run_policy_audit() ->> 'new_findings')::int = 1, 'A policy filed later that uses the words is found on the next run');
-- a confirmed finding is tied to a revision a person drafted
select t_ok(not t_allowed(link_finding_revision(:'f_be', 'b3000000-0000-0000-0000-000000000002')) and not t_allowed(link_finding_revision(:'f_ch', 'b3000000-0000-0000-0000-000000000002')),
            'A finding is tied only to a revision of its own policy, and only once confirmed');
select t_ok(t_allowed(link_finding_revision(:'f_be', 'b3000000-0000-0000-0000-000000000001')), 'A confirmed finding is tied to the revision a person drafted');
select t_ok((select f -> 'revision' ->> 'status' = 'Draft' from jsonb_array_elements(governance_policy_audit() -> 'findings') f where f ->> 'id' = :'f_be'), 'The finding points at the draft revision');
reset role;
select t_ok((select body like 'The Board posts notice of each meeting as Government Code 551.043 requires.%' from policy_versions where id = 'b2000000-0000-0000-0000-000000000001'), 'Nothing in this phase changes an adopted policy');
set role authenticated;
-- a concern a person raises; the person who raised it does not record the answer
select pg_temp.as_user(:'MGR');
select raise_policy_finding('b1000000-0000-0000-0000-000000000003', 'DK (Local) still names an office the district no longer has.') ->> 'id' as f_dk \gset
select t_ok(:'f_dk' is not null and not t_allowed(decide_policy_finding(:'f_dk', 'Confirmed', 'I think so.', 'Low')), 'Max raises a concern and cannot confirm his own');
select pg_temp.as_user(:'DIR');
select t_ok(t_allowed(decide_policy_finding(:'f_dk', 'Confirmed', 'Counsel agrees.', 'Low')) and t_allowed(decide_policy_finding(:'f_dk', 'Closed', 'Fixed in the next revision.')), 'Bea records the answer and later closes it');

-- ===== setting a change aside =====
select pg_temp.as_user(:'MGR');
select t_ok(not t_allowed(set_aside_law_change(:'c2', '')), 'Setting a change aside needs a reason');
select t_ok(t_allowed(set_aside_law_change(:'c2', 'The rule was withdrawn before adoption.')), 'Max sets the rule aside');
reset role;
select t_ok((select bool_and(status = 'Closed' and note like 'The change was set aside%') from governance_policy_findings where change = :'c2'), 'Its open findings are closed with the reason');
set role authenticated;
select t_ok(not t_allowed(save_impact(:'c2', '{"assessment":"Too late for this one, it was set aside."}')), 'A change that was set aside is not assessed');

-- ===== who can read =====
select pg_temp.as_user(:'OUT');
select t_ok(current_org() is not null and governance_law_changes() is null and governance_law_change(:'c1') is null and governance_policy_audit() is null, 'Staff outside Board Services read none of it');
select pg_temp.as_user(:'CLK');
select t_ok(jsonb_array_length(governance_law_changes() -> 'changes') = 5 and governance_law_change(:'c1') ->> 'status' = 'Verified' and not (governance_law_change(gen_random_uuid()) ->> 'allowed')::boolean, 'A Board Services Clerk can');
reset role;
select t_ok(not exists (select 1 from information_schema.columns where table_schema = 'public' and table_name like 'governance_%' and column_name ~ '(ai_|model_|prompt|confidence)'), 'No table in this phase holds anything a model wrote');
