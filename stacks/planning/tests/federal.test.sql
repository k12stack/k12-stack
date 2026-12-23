-- Planning and Funding Stack, phase 5 (0221): grants and compliance. The library, a grant, a template turned into
-- requirements, evidence filed once and linked to many, review by a second person, the history, the audit package.
-- Run: core/tests/run.sh stacks/planning/tests/federal.test.sql
\set FDR '00000000-0000-0000-0000-0000000000a1'
\set FSP '00000000-0000-0000-0000-0000000000a2'
\set PRN '00000000-0000-0000-0000-0000000000a3'
\set PR2 '00000000-0000-0000-0000-0000000000a4'
\set TCH '00000000-0000-0000-0000-0000000000a5'
\set CFO '00000000-0000-0000-0000-000000000003'
\set RAY '00000000-0000-0000-0000-000000000014'
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
insert into auth.users (id) values (:'FDR'), (:'FSP'), (:'PRN'), (:'PR2'), (:'TCH');
insert into people (id, auth_user_id, full_name, title, level, email) values
  (:'FDR', :'FDR', 'Fay Dunn', 'Director of Federal Programs', 3, 'fay@district.example'),
  (:'FSP', :'FSP', 'Gil Soto', 'Federal Programs Specialist', 2, 'gil@district.example'),
  (:'PRN', :'PRN', 'Pat Rivers', 'Principal', 2, 'pat@district.example'),
  (:'PR2', :'PR2', 'Quinn Other', 'Principal', 2, 'quinn@district.example'),
  (:'TCH', :'TCH', 'Tam Cho', 'Teacher', 1, 'tam@district.example');
insert into org_units (id, name, kind, reports_to, head_person) values
  ('federal_programs', 'Federal Programs', 'department', 'cfo', :'FDR'), ('campus_t', 'Test Elementary', 'campus', 'supt', :'PRN'), ('campus_u', 'Other Elementary', 'campus', 'supt', :'PR2');
insert into role_assignments (person_id, department_id, role) values (:'FDR', 'federal_programs', 'Director'), (:'FSP', 'federal_programs', 'Specialist');
update authority_rules set department = 'federal_programs' where action like 'federal.%' and role_min is not null;
update settings set value = '"America/Chicago"' where key = 'district_timezone';
select (now() at time zone 'America/Chicago')::date as today \gset

select t_ok((select count(*) from fp_library where template = 'tea-self-check-8.2-title-i-a') = 36 and (select count(*) from fp_library where level = 'Campus') = 10
            and not exists (select 1 from fp_library where standing <> 'Agency guidance'), 'The library holds the guide''s 36 Title I, Part A items, each marked as agency guidance');
select t_ok(not exists (select 1 from fp_library l join pf_sources s on s.id = l.source where s.read_on is null)
            and not exists (select 1 from fp_library l join pf_sources s on s.id = l.law_source where s.read_on is null), 'Every item names a source with the day it was read');

set role authenticated;
select set_config('request.jwt.claim.sub', :'FSP', false);
select t_ok(not t_allowed(fp_save_grant(null, '{"name":"Title I, Part A","program":"Title I, Part A","school_year":"2026-27"}')), 'A Specialist cannot create a grant');
select set_config('request.jwt.claim.sub', :'FDR', false);
select t_ok(not t_allowed(fp_save_grant(null, '{"name":"Title I, Part A","program":"Title I, Part A","school_year":"2026"}')), 'The school year is written like 2026-27');
select fp_save_grant(null, jsonb_build_object('name', 'Title I, Part A', 'program', 'Title I, Part A', 'agency', 'Texas Education Agency', 'school_year', '2026-27', 'award', 480000, 'director', :'FDR')) ->> 'id' as g \gset
select t_ok(:'g' is not null, 'The Director creates the Title I, Part A grant');
select t_ok((fp_save_grant(:'g', '{"grant_ref":"T1A-27"}') ->> 'reason') like 'Business and Finance has no award T1A-27%', 'An award is chosen, not typed: one that Business and Finance never recorded is refused (0357)');
select t_ok(not t_allowed(fp_save_grant(null, '{"name":"title i, part a","program":"Title I, Part A","school_year":"2026-27"}')), 'The same grant is not entered twice for a year');
select t_ok(t_allowed(fp_add_amendment(:'g', :'today'::date - 30, 12500, 'Final allocation')) and t_allowed(fp_set_allocation(:'g', 'campus_t', 150000)) and t_allowed(fp_set_allocation(:'g', 'campus_t', 155000)),
            'An amendment and a campus allocation are entered; setting a campus again replaces its amount');
select t_ok((fp_grant(:'g') ->> 'current')::numeric = 492500 and (fp_grant(:'g') -> 'allocations' -> 0 ->> 'amount')::numeric = 155000, 'The grant shows the award with its amendments and the campus allocation');

-- the template becomes requirements
select fp_activate_template(:'g', 'tea-self-check-8.2-title-i-a', array['campus_t', 'campus_u'], :'today'::date + 30) as act \gset
select t_ok((:'act'::jsonb ->> 'made')::int = 26 + 10 * 2, 'Turning on the template makes 46 requirements: 26 for the district and 10 for each of two campuses');
select t_ok((fp_activate_template(:'g', 'tea-self-check-8.2-title-i-a', array['campus_t', 'campus_u']) ->> 'made')::int = 0, 'Turning it on again makes nothing twice');
select (select r ->> 'id' from jsonb_array_elements(fp_grant(:'g') -> 'requirements') r where r ->> 'name' = 'Annual Title I meeting' and r ->> 'unit' = 'campus_t') as mtg \gset
select (select r ->> 'id' from jsonb_array_elements(fp_grant(:'g') -> 'requirements') r where r ->> 'name' = 'School-parent compact' and r ->> 'unit' = 'campus_t') as cmp \gset
select (select r ->> 'id' from jsonb_array_elements(fp_grant(:'g') -> 'requirements') r where r ->> 'name' = 'Written district engagement policy') as pol \gset
select t_ok((fp_requirement(:'mtg') ->> 'responsible') = :'PRN' and (fp_requirement(:'pol') ->> 'responsible') = :'FDR', 'A campus requirement goes to the campus''s leader, a district one to the grant''s administrator');
select t_ok((fp_requirement(:'mtg') -> 'library_item' ->> 'standing') = 'Agency guidance' and (fp_requirement(:'mtg') -> 'library_item' ->> 'note') like '%more than one day%'
            and (fp_requirement(:'mtg') -> 'library_item' -> 'law' ->> 'citation') like '20 U.S.C. 6318%',
            'A requirement shows it comes from guidance, where the guide adds to the statute, and the statute it cites');
do $$ begin
  begin update fp_library set name = 'Changed' where item = 'CI.4'; raise exception 'FAIL - the library changed';
  exception when insufficient_privilege then raise notice 'ok - The library cannot be changed by the application'; end;
end $$;
reset role;
set role k12_app;
do $$ begin
  begin update fp_library set name = 'Changed' where item = 'CI.4'; raise exception 'FAIL - the library changed';
  exception when insufficient_privilege then raise notice 'ok - nor by a server function'; end;
end $$;
reset role;
-- three documents on record (Core documents; in the app a file is uploaded and filed by file_document)
insert into documents (id, title, kind, sha256, created_by) values
  ('d0c00000-0000-0000-0000-000000000001', 'Title I annual meeting sign-in, Sept 12', 'compliance_evidence', repeat('a', 64), :'PRN'),
  ('d0c00000-0000-0000-0000-000000000002', 'Parent and family engagement policy and compact', 'compliance_evidence', repeat('b', 64), :'PRN'),
  ('d0c00000-0000-0000-0000-000000000003', 'Corrected sign-in sheets, both sessions', 'compliance_evidence', repeat('c', 64), :'PRN');
set role authenticated;

-- filing, submitting, reviewing
select set_config('request.jwt.claim.sub', :'PR2', false);
select t_ok(fp_requirement(:'mtg') is null and not t_allowed(fp_attach_evidence(:'mtg', 'd0c00000-0000-0000-0000-000000000001')), 'Another campus''s principal can neither read nor file against this campus''s requirement');
select set_config('request.jwt.claim.sub', :'PRN', false);
select t_ok(not t_allowed(fp_submit(:'mtg')), 'Nothing is submitted without a file');
select t_ok(t_allowed(fp_attach_evidence(:'mtg', 'd0c00000-0000-0000-0000-000000000001', null, 'Evening session', :'today'::date - 80)), 'The principal files the sign-in sheet');
select t_ok((fp_requirement(:'mtg') ->> 'status') = 'In progress' and not t_allowed(fp_attach_evidence(:'mtg', 'd0c00000-0000-0000-0000-000000000001')), 'The requirement is in progress; the same file is not filed twice against it');
select fp_attach_evidence(:'mtg', 'd0c00000-0000-0000-0000-000000000002') \g /dev/null
select t_ok((fp_attach_evidence(:'cmp', 'd0c00000-0000-0000-0000-000000000002') ->> 'also_answers')::int = 1, 'One document answers a second requirement without a second copy');
select t_ok((fp_requirement(:'cmp') -> 'evidence' -> 0 -> 'also_answers' -> 0 ->> 'name') = 'Annual Title I meeting' and (select count(*) from jsonb_array_elements(fp_requirement(:'cmp') -> 'my_files')) = 1,
            'Each requirement shows what else its file answers, and offers the grant''s other files for reuse');
select t_ok(t_allowed(fp_submit(:'mtg', 'Both sessions')) and not t_allowed(fp_attach_evidence(:'mtg', 'd0c00000-0000-0000-0000-000000000003')), 'Submitted; nothing more is filed while it is with the reviewer');
select t_ok(not t_allowed(fp_review(:'mtg', true)), 'A principal cannot review');
select set_config('request.jwt.claim.sub', :'FSP', false);
select t_ok(not t_allowed(fp_review(:'mtg', false, '')), 'Returning documentation needs a reason');
select t_ok(t_allowed(fp_review(:'mtg', false, 'The morning session sign-in is missing.')), 'The Specialist returns it with a reason');
select t_ok((fp_requirement(:'mtg') ->> 'status') = 'Returned', 'It shows as returned');
select set_config('request.jwt.claim.sub', :'PRN', false);
select fp_attach_evidence(:'mtg', 'd0c00000-0000-0000-0000-000000000003') \g /dev/null
select t_ok(t_allowed(fp_submit(:'mtg')), 'The principal adds the corrected file and resubmits');
select t_ok((fp_requirement(:'mtg') ->> 'status') = 'Resubmitted' and jsonb_array_length(fp_requirement(:'mtg') -> 'evidence') = 3, 'Resubmitted, with the first files still there beside the new one');
select set_config('request.jwt.claim.sub', :'FSP', false);
select t_ok(t_allowed(fp_review(:'mtg', true, 'Complete.')), 'The Specialist accepts it');
select t_ok((select string_agg(h ->> 'became', ' > ' order by ord) from jsonb_array_elements(fp_requirement(:'mtg') -> 'history') with ordinality x(h, ord))
            = 'Assigned > In progress > Submitted > Returned > Resubmitted > Accepted', 'The history keeps every step in order, with who and why');
select t_ok(not t_allowed(fp_attach_evidence(:'mtg', 'd0c00000-0000-0000-0000-000000000003')) and not t_allowed(fp_save_requirement(null, :'mtg', '{"due_on":"2027-01-01"}')), 'An accepted requirement takes no more files and is not reassigned');
-- no one reviews their own submission
select t_ok(t_allowed(fp_save_requirement(null, :'pol', jsonb_build_object('responsible', :'FSP', 'due_on', :'today'::date - 2))), 'The Specialist is assigned the district policy, due two days ago');
reset role; insert into documents (id, title, kind, sha256, created_by) values ('d0c00000-0000-0000-0000-000000000004', 'District engagement policy', 'compliance_evidence', repeat('d', 64), :'FSP'); set role authenticated;
select set_config('request.jwt.claim.sub', :'FSP', false);
select t_ok((select r ->> 'flag' from jsonb_array_elements(fp_my_evidence() -> 'mine') r where r ->> 'id' = :'pol') = 'Overdue', 'A requirement past its date shows as overdue on its owner''s list');
select fp_attach_evidence(:'pol', 'd0c00000-0000-0000-0000-000000000004') \g /dev/null
select fp_submit(:'pol') \g /dev/null
select t_ok(not t_allowed(fp_review(:'pol', true)), 'No one accepts documentation they submitted');
select set_config('request.jwt.claim.sub', :'FDR', false);
select t_ok(t_allowed(fp_review(:'pol', null)) and t_allowed(fp_review(:'pol', true)), 'The Director takes it under review, then accepts it');

-- not applicable, district-added requirements, the plan link
select (select r ->> 'id' from jsonb_array_elements(fp_grant(:'g') -> 'requirements') r where r ->> 'name' = 'Eligible children identified') as ta \gset
select t_ok(not t_allowed(fp_mark_not_applicable(:'ta', 'n/a')) and t_allowed(fp_mark_not_applicable(:'ta', 'The district only operates Schoolwide campuses.')), 'Not applicable needs its reason');
select fp_save_requirement(:'g', null, jsonb_build_object('name', 'Time and effort certifications', 'topic', 'Fiscal', 'citation', '2 CFR 200.430(g)', 'responsible', :'FSP', 'due_on', :'today'::date + 5)) ->> 'id' as own \gset
select t_ok(:'own' is not null and (fp_requirement(:'own') ->> 'library') is null and (fp_requirement(:'own') ->> 'flag') = 'Due soon', 'The district adds a requirement of its own, with its own citation, due soon');
select t_ok((fp_overview() ->> 'total')::int = 46 and (fp_overview() ->> 'accepted')::int = 2 and (fp_overview() ->> 'not_applicable')::int = 1 and jsonb_array_length(fp_overview() -> 'by_campus') = 3,
            'The dashboard counts 46 live requirements, 2 accepted and 1 not applicable, by district and campus');
select t_ok((fp_audit_package(:'g', 'campus_t') ->> 'unit_name') = 'Test Elementary' and (select count(*) from jsonb_array_elements(fp_audit_package(:'g', 'campus_t') -> 'requirements') r where r ->> 'unit_name' = 'Other Elementary') = 0
            and (select jsonb_array_length(r -> 'files') = 3 and jsonb_array_length(r -> 'history') = 6 and length(r -> 'files' -> 0 ->> 'sha256') = 64
                   from jsonb_array_elements(fp_audit_package(:'g', 'campus_t') -> 'requirements') r where r ->> 'name' = 'Annual Title I meeting'),
            'The audit package for one campus lists its requirements with their files, fingerprints and full history, and nothing of another campus');
-- who sees what
select set_config('request.jwt.claim.sub', :'PRN', false);
select t_ok(fp_audit_package(:'g') is null and jsonb_array_length(fp_grant(:'g') -> 'requirements') = 10 and jsonb_array_length(fp_grant(:'g') -> 'amendments') = 0 and (fp_overview() ->> 'total')::int = 10,
            'A principal sees the ten requirements of their own campus, not the award''s amendments or the audit package');
select set_config('request.jwt.claim.sub', :'TCH', false);
select t_ok(jsonb_array_length(fp_grant_list() -> 'grants') = 0 and fp_grant(:'g') is null, 'Staff with nothing assigned see no grant');
select set_config('request.jwt.claim.sub', :'CFO', false);
select t_ok((fp_overview() ->> 'total')::int = 46 and fp_audit_package(:'g') is not null, 'A chief reads everything');
reset role;
select t_ok(exists (select 1 from events where name = 'federal_programs.requirement.accepted') and exists (select 1 from events where name = 'federal_programs.requirement.returned')
            and exists (select 1 from events where name = 'federal_programs.template.activated'), 'Activating, returning and accepting are announced');
select t_ok(exists (select 1 from notifications where person = :'PRN' and topic = 'federal_programs.decided') and exists (select 1 from audit_log where action like 'federal.%' and outcome = 'Denied'),
            'The person who submitted is told the decision, and refusals are logged');
select t_ok(not has_table_privilege('authenticated', 'fp_requirements', 'select') and not has_table_privilege('authenticated', 'fp_evidence', 'select'), 'Staff have no direct read on compliance tables');
