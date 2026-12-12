-- Elevate Stack, phase 2 (0186): the framework engine. A framework is data with a version; the State's are adopted from a
-- global library; a draft decides nothing; approval needs the governance record and a second person; an approved
-- framework is sealed; a pilot needs the pilot attestation; a proposed rule enforces nothing.
-- Run: core/tests/run.sh stacks/elevate/tests/framework.test.sql
-- fixture: none
-- Dates are the district's (_elv_today, America/Chicago), so the test's own dates are too, whatever the runner's clock zone.
set timezone = 'America/Chicago';
\set DIR '00000000-0000-0000-0000-0000000000a1'
\set SPC '00000000-0000-0000-0000-0000000000a2'
\set CLK '00000000-0000-0000-0000-0000000000a3'
\set OUT '00000000-0000-0000-0000-0000000000a4'
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
insert into auth.users (id) values (:'DIR'), (:'SPC'), (:'CLK'), (:'OUT');
insert into people (id, auth_user_id, full_name, title, level, email) values
  (:'DIR', :'DIR', 'Dee Marsh', 'Director of Educator Effectiveness', 3, 'dee@district.example'), (:'SPC', :'SPC', 'Sy Boone', 'Appraisal Specialist', 2, 'sy@district.example'),
  (:'CLK', :'CLK', 'Cy Lund', 'Appraisal Clerk', 1, 'cy@district.example'), (:'OUT', :'OUT', 'Otis Vane', 'Bus driver', 1, 'otis@district.example');
insert into org_units (id, name, kind, reports_to, head_person) values ('educator_effectiveness', 'Educator Effectiveness', 'department', 'supt', :'DIR');
insert into role_assignments (person_id, department_id, role) values (:'DIR', 'educator_effectiveness', 'Director'), (:'SPC', 'educator_effectiveness', 'Specialist'), (:'CLK', 'educator_effectiveness', 'Clerk');
update authority_rules set department = 'educator_effectiveness' where action like 'elevate.%' and role_min is not null;
insert into documents (id, title, kind, sha256) values ('d0000000-0000-0000-0000-0000000000a1', 'Board minutes: local appraisal system', 'board_minutes', repeat('a', 64));

create function pg_temp.as_user(u uuid) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claim.sub', u::text, false);
  perform set_config('request.jwt.claims', jsonb_build_object('sub', u)::text, false);
end $$;

select t_ok((select status = 'live' and default_chief = 'cao' from stack_catalog where app_id = 'elevate')
        and (select stack_id = 'elevate' from catalog_departments where department_id = 'educator_effectiveness'), 'The stack is in the catalog, suggested under the Chief Academic Officer, with a department and a module of its own');

-- ===== the library: what the State publishes, and what was read =====
select t_ok((select count(*) = 4 from elv_library) and (select jsonb_array_length(structure) = 4 and (select count(*) from jsonb_array_elements(structure) d, jsonb_array_elements(d -> 'dimensions') m) = 16 and jsonb_array_length(levels) = 5 from elv_library where key = 'ttess'),
            'T-TESS is in the library with four domains, sixteen dimensions and five levels');
select t_ok((select status = 'Pilot' and gate = 'pilot' and (select count(*) from jsonb_array_elements(structure) d, jsonb_array_elements(d -> 'dimensions') m) = 11 and note like '%count twelve%' from elv_library where key = 'ttess2-pilot'),
            'T-TESS 2 is in the library as a pilot, with the eleven dimensions found in the rubric as read and a note that others count twelve, behind the pilot gate');
select t_ok((select not adoptable and jsonb_array_length(structure) = 5 from elv_library where key = 'tpess'), 'The first T-PESS entry, loaded before its levels were read, stays unadoptable; T-PESS is adopted from tpess-150 (0193)');
select t_ok((select status = 'Proposed' and kind = 'Proposed rule' from elv_sources where id = 'texreg-2026-12-04') and (select status = 'Guidance' and read_on is not null from elv_sources where id = 'taa-2026-11-12')
        and (select count(*) = 7 from elv_sources where kind = 'Statute' and read_on = date '2026-12-09') and not exists (select 1 from elv_sources where kind = 'Statute' and read_on is null),
            'The December 2026 rules are recorded as proposed, TEA''s November 12 letter as guidance, and the seven sections of the Education Code were read on 2026-12-09 (0191)');
do $$ begin
  set local role authenticated;
  begin update elv_library set adoptable = true where key = 'tpess'; raise exception 'the library was edited';
  exception when insufficient_privilege then null; end;
end $$;
select t_ok(true, 'Staff cannot write the library');
set role authenticated;

-- ===== who may draft =====
select pg_temp.as_user(:'OUT');
select t_ok(not t_allowed(elevate_framework_adopt('ttess')) and elevate_frameworks() is null and elevate_office() is null and elevate_rules() is not null, 'Staff outside the office neither draft nor read frameworks; anyone signed in may read the sources');
select pg_temp.as_user(:'CLK');
select t_ok(not t_allowed(elevate_framework_adopt('ttess')) and elevate_frameworks() is not null, 'A clerk reads frameworks and does not draft them');
select pg_temp.as_user(:'SPC');
select t_ok(elevate_framework_adopt('tpess') ->> 'reason' like 'Pause and confirm.%' and not t_allowed(elevate_framework_adopt('nope')), 'A framework whose levels were not read is not adopted');
select elevate_framework_adopt('ttess') ->> 'id' as f1 \gset
reset role;
select t_ok((select status = 'Draft' and origin = 'State library' and version = '2016' from elv_frameworks where id = :'f1')
        and (select count(*) filter (where kind = 'domain') = 4 and count(*) filter (where kind = 'dimension') = 16 from elv_framework_items where framework = :'f1')
        and (select count(*) = 5 from elv_framework_levels where framework = :'f1'), 'Adopting T-TESS makes a draft copy of the district''s own');
set role authenticated;
select t_ok(not t_allowed(elevate_framework_adopt('ttess')), 'The same version is not adopted twice');
select t_ok(elevate_framework_item(:'f1', '{"code":"2.3","name":"Something else"}') ->> 'reason' like '%the State''s%' and not t_allowed(elevate_framework_item(:'f1', '{"code":"9.9","kind":"dimension","parent":"2","name":"A district extra"}'))
        and not t_allowed(elevate_framework_levels(:'f1', array['Low', 'High'])), 'A State framework''s names, parts and levels are not the district''s to change');
select t_ok(t_allowed(elevate_framework_item(:'f1', '{"code":"2.3","descriptors":{"3":"Entered by the district from the published rubric."}}'))
        and not t_allowed(elevate_framework_item(:'f1', '{"code":"2.3","descriptors":{"8":"No such level."}}')), 'Its descriptor text is entered per level, from the published rubric');

-- ===== approval needs the governance record and a second person =====
select t_ok(elevate_framework_approve(:'f1') ->> 'reason' like '%approve%' or not t_allowed(elevate_framework_approve(:'f1')), 'A specialist does not approve');
select pg_temp.as_user(:'DIR');
select t_ok(elevate_framework_approve(:'f1') ->> 'reason' like 'Not ready to approve.%takes effect%adopted policy%board action%', 'A draft with no effective date, policy or board action is not approved');
select pg_temp.as_user(:'SPC');
select t_ok(t_allowed(elevate_framework_save(:'f1', '{"effective_from":"2016-08-01","policy_reference":"DNA(LOCAL)","board_action":"MIN-2016-06-14 item 9"}')), 'The specialist enters the governance record');
select t_ok((elevate_framework(:'f1') -> 'gaps') = '[]'::jsonb, 'The screen shows nothing left before approval');
select pg_temp.as_user(:'DIR');
select elevate_framework_approve(:'f1') as ap1 \gset
select t_ok((:'ap1'::jsonb ->> 'allowed')::boolean and :'ap1'::jsonb ->> 'fingerprint' ~ '^[0-9a-f]{64}$', 'The Director approves what the specialist drafted, and it is sealed with a fingerprint');
reset role;
select t_ok(exists (select 1 from events where name = 'elevate.framework.approved' and payload ->> 'short' = 'T-TESS'), 'The approval is announced');

-- ===== an approved framework is never edited =====
do $$ declare f uuid := (select id from elv_frameworks where short = 'T-TESS'); begin
  begin update elv_framework_items set name = 'Reworded' where framework = f and code = '2.3'; raise exception 'a part was edited';
  exception when check_violation then null; end;
  begin delete from elv_framework_levels where framework = f; raise exception 'a level was removed';
  exception when check_violation then null; end;
  begin insert into elv_framework_items (framework, kind, code, parent, name) values (f, 'dimension', '2.6', '2', 'Added later'); raise exception 'a part was added';
  exception when check_violation then null; end;
  begin update elv_frameworks set version = '2017' where id = f; raise exception 'the version was changed';
  exception when check_violation then null; end;
end $$;
select t_ok((select name = 'Communication' from elv_framework_items where framework = :'f1' and code = '2.3'), 'Not even the database owner edits an approved framework');
set role authenticated;
select pg_temp.as_user(:'SPC');
select t_ok(elevate_framework_item(:'f1', '{"code":"2.3","descriptors":{"3":"Changed."}}') ->> 'reason' like '%never edited%' and elevate_framework_save(:'f1', '{"board_action":"Something else"}') ->> 'reason' like '%never edited%'
        and elevate_framework_new_version(:'f1', '2') ->> 'reason' like '%State publishes%', 'The functions refuse too, and a State framework has no district-made version');

-- ===== the pilot gate =====
select elevate_framework_adopt('ttess2-pilot') ->> 'id' as f2 \gset
select t_ok(t_allowed(elevate_framework_save(:'f2', '{"effective_from":"2026-08-01","policy_reference":"DNA(LOCAL)","board_action":"MIN-2026-06-09 item 4"}')), 'T-TESS 2 can be drafted, to prepare');
select pg_temp.as_user(:'DIR');
select t_ok(elevate_framework_approve(:'f2') ->> 'reason' like '%pilot framework%proposed, not adopted%', 'It is not approved without the pilot attestation: the rules that would open it are only proposed');
select pg_temp.as_user(:'SPC');
select t_ok(t_allowed(elevate_framework_save(:'f2', '{"pilot_participant":"TEA letter of June 2, 2026 naming the district a T-TESS 2 pilot system (synthetic)."}')), 'A pilot district records how TEA named it');
select pg_temp.as_user(:'DIR');
select t_ok(t_allowed(elevate_framework_approve(:'f2')), 'Then the pilot framework is approved, beside T-TESS, as its own version');
reset role;
select t_ok((select count(*) = 2 from elv_frameworks where status = 'Active' and kind = 'Teacher') and (select applies_note is not null from elv_framework_items where framework = :'f2' and code = 'D1.A')
        and (select count(*) = 37 from elv_framework_items where framework = :'f2' and kind = 'indicator'), 'Both versions stand side by side; the pilot carries its indicators and the dimension that applies to some teachers only');
set role authenticated;

-- ===== a local framework: more than uploading a rubric =====
select pg_temp.as_user(:'DIR');
select t_ok(elevate_framework_save(null, '{"name":"Our own","short":"T-TESS Local","version":"1","kind":"Teacher"}') ->> 'reason' like '%not named T-TESS%'
        and not t_allowed(elevate_framework_save(null, '{"name":"Counselor appraisal","short":"CNS","version":"1","kind":"Wizard"}')), 'A local framework is not called T-TESS or T-PESS, and says who it is for');
select elevate_framework_save(null, '{"name":"Riverbend local teacher appraisal","short":"RLTA","version":"2026","kind":"Teacher"}') ->> 'id' as f3 \gset
select t_ok(not t_allowed(elevate_framework_item(:'f3', '{"code":"A1","kind":"dimension","parent":"A","name":"No domain yet"}')), 'A dimension needs its domain first');
select t_ok(t_allowed(elevate_framework_levels(:'f3', array['Beginning', 'Developing', 'Effective', 'Highly effective'])) and not t_allowed(elevate_framework_levels(:'f3', array['Only one']))
        and t_allowed(elevate_framework_item(:'f3', '{"code":"A","kind":"domain","name":"Instruction"}')) and t_allowed(elevate_framework_item(:'f3', '{"code":"A1","kind":"dimension","parent":"A","name":"Clear instruction","guiding":"Do students know what they are learning?"}'))
        and t_allowed(elevate_framework_item(:'f3', '{"code":"A1.1","kind":"indicator","parent":"A1","name":"States the objective"}')) and t_allowed(elevate_framework_item(:'f3', '{"code":"B","kind":"domain","name":"Environment"}')),
            'Levels, domains, dimensions and indicators are entered as data');
select t_ok(t_allowed(elevate_framework_save(:'f3', '{"effective_from":"2026-08-01","policy_reference":"DNA(LOCAL)","board_action":"MIN-2026-05-12 item 7"}')), 'The Director enters what a State framework needs');
select pg_temp.as_user(:'SPC');
select t_ok(not t_allowed(elevate_framework_approve(:'f3')), 'A specialist still does not approve');
reset role;
update elv_frameworks set drafted_by = :'SPC' where id = :'f3';
set role authenticated;
select pg_temp.as_user(:'DIR');
select t_ok(elevate_framework_approve(:'f3') ->> 'reason' like '%domain has no dimensions%district-level planning%campus-level planning%criteria cover%adopted document is not attached%',
            'A local framework is not approved without its committees, its criteria statement, the board''s document and a whole structure');
select t_ok(t_allowed(elevate_framework_item(:'f3', '{"code":"B1","kind":"dimension","parent":"B","name":"Managing behavior"}'))
        and t_allowed(elevate_framework_save(:'f3', '{"district_committee":"District committee reviewed drafts on March 3 and April 7, 2026.","campus_committees":"Each campus committee reviewed the draft in April 2026.","criteria_statement":"Covers discipline management (B1) and the performance of the teacher''s students (student growth goal).","board_document":"d0000000-0000-0000-0000-0000000000a1"}'))
        and t_allowed(elevate_framework_approve(:'f3')), 'With the record whole, the Director approves it');
select elevate_framework_new_version(:'f3', '2027') ->> 'id' as f4 \gset
reset role;
select t_ok((select status = 'Draft' and replaces = :'f3' from elv_frameworks where id = :'f4') and (select count(*) = 5 from elv_framework_items where framework = :'f4') and (select status = 'Active' from elv_frameworks where id = :'f3'),
            'A change is a new draft version; the approved one is untouched');
set role authenticated;
select pg_temp.as_user(:'DIR');
select t_ok(elevate_framework_approve(:'f4') ->> 'reason' like '%own work%' or not t_allowed(elevate_framework_approve(:'f4')), 'No one approves the version they drafted');
select t_ok(not t_allowed(elevate_framework_retire(:'f3', '2020-01-01')) and t_allowed(elevate_framework_retire(:'f3', (current_date + 200))), 'Retiring sets the last day it is used for new appraisals');
select t_ok((select count(*) = 4 from jsonb_array_elements(elevate_frameworks() -> 'frameworks')) and (select count(*) = 4 from jsonb_array_elements(elevate_frameworks() -> 'library'))
        and (elevate_rules() -> 'timeline' -> 1 ->> 'status') like '%proposed%', 'The Frameworks screen lists the district''s frameworks and the library; the Rules screen says the 2027-28 year rests on a proposed rule');
