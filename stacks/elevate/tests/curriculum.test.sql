-- Elevate Stack (0189): standards and adopted materials, announced by Teaching and Learning and linked by Elevate to
-- professional learning and growth plans. Neither stack reads the other's tables.
-- Run: core/tests/run.sh stacks/elevate/tests/curriculum.test.sql
-- fixture: none
-- Dates are the district's (_elv_today, America/Chicago), so the test's own dates are too, whatever the runner's clock zone.
set timezone = 'America/Chicago';
\set DIR '00000000-0000-0000-0000-0000000000a1'
\set SPC '00000000-0000-0000-0000-0000000000a2'
\set PRN '00000000-0000-0000-0000-0000000000b1'
\set TCH '00000000-0000-0000-0000-0000000000b2'
\set OUT '00000000-0000-0000-0000-0000000000b6'
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
insert into auth.users (id) values (:'DIR'), (:'SPC'), (:'PRN'), (:'TCH'), (:'OUT');
insert into people (id, auth_user_id, full_name, title, level, email) values
  (:'DIR', :'DIR', 'Dee Marsh', 'Director of Educator Effectiveness', 3, 'dee@district.example'), (:'SPC', :'SPC', 'Sy Boone', 'Appraisal Specialist', 2, 'sy@district.example'),
  (:'PRN', :'PRN', 'Paz Ruiz', 'Principal', 3, 'paz@district.example'), (:'TCH', :'TCH', 'Tia Cole', 'Teacher, grade 4', 1, 'tia@district.example'),
  (:'OUT', :'OUT', 'Otis Vane', 'Bus driver', 1, 'otis@district.example');
insert into org_units (id, name, kind, reports_to, head_person) values ('educator_effectiveness', 'Educator Effectiveness', 'department', 'supt', :'DIR'), ('campus_t', 'Test Elementary', 'campus', 'supt', :'PRN');
insert into role_assignments (person_id, department_id, role) values (:'DIR', 'educator_effectiveness', 'Director'), (:'SPC', 'educator_effectiveness', 'Specialist'),
  (:'PRN', 'campus_t', 'Director'), (:'TCH', 'campus_t', 'Clerk');
update authority_rules set department = 'educator_effectiveness' where action like 'elevate.%' and role_min is not null;
create function pg_temp.as_user(u uuid) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claim.sub', u::text, false);
  perform set_config('request.jwt.claims', jsonb_build_object('sub', u)::text, false);
end $$;

-- ===== Teaching and Learning announces =====
insert into standards (id, framework, code, statement, subject, grade) values
  ('5a000000-0000-0000-0000-000000000001', 'TEKS', '4.3A', 'Synthetic standard: represent a fraction as a sum of unit fractions (demo text).', 'Mathematics', '4'),
  ('5a000000-0000-0000-0000-000000000002', 'TEKS', '4.4B', 'Synthetic standard: determine products of a number and 10 or 100 (demo text).', 'Mathematics', '4');
insert into curriculum_items (id, title, kind, tier, status, owner, subject, grade_levels, source, sboe_approved) values
  ('5b000000-0000-0000-0000-000000000001', 'Grade 4 math, adopted program (synthetic)', 'scope_and_sequence', 'district', 'active', :'TCH', 'Mathematics', '{4}', 'adopted', true),
  ('5b000000-0000-0000-0000-000000000002', 'A teacher''s own lesson', 'lesson', 'personal', 'active', :'TCH', 'Mathematics', '{4}', 'teacher_developed', false);
select t_ok((select count(*) = 2 from events where name = 'learning.standard.saved') and (select count(*) = 1 from events where name = 'learning.material.adopted')
        and (select payload ->> 'code' = '4.3A' from events where name = 'learning.standard.saved' order by id limit 1),
            'Teaching and Learning announces each standard it saves, and the material the district adopted, not a teacher''s own lesson');
select t_ok((select count(*) = 2 from elv_standard_refs) and (select count(*) = 1 from elv_material_refs where adopted and sboe_approved)
        and (select bool_and(status = 'Handled') from event_inbox where stack = 'elevate'),
            'Elevate keeps a reference to each, from the event alone');
update standards set statement = 'Synthetic standard: represent a fraction as a sum of unit fractions, with models (demo text).' where code = '4.3A';
update standards set subject = 'Mathematics' where code = '4.4B';
select t_ok((select statement like '%with models%' from elv_standard_refs where code = '4.3A') and (select count(*) = 3 from events where name = 'learning.standard.saved'),
            'A changed standard is announced again; an update that changes nothing is not');

-- ===== links =====
set role authenticated;
select pg_temp.as_user(:'SPC');
select elevate_resource_save(null, jsonb_build_object('title', 'Fractions with number lines', 'kind', 'Workshop', 'source', 'District math team')) ->> 'id' as r1 \gset
select (elevate_curriculum('4.3') -> 'standards' -> 0 ->> 'id') as st \gset
select (elevate_curriculum('adopted program') -> 'materials' -> 0 ->> 'id') as mt \gset
select t_ok(:'st' is not null and :'mt' is not null and jsonb_array_length(elevate_curriculum('4.4B') -> 'standards') = 1, 'The picker finds a standard by its code and a material by its title');
select t_ok(t_allowed(elevate_resource_curriculum(:'r1', 'standard', :'st')) and t_allowed(elevate_resource_curriculum(:'r1', 'material', :'mt'))
        and not t_allowed(elevate_resource_curriculum(:'r1', 'standard', gen_random_uuid())) and not t_allowed(elevate_resource_curriculum(:'r1', 'lesson', :'st')),
            'The library''s keepers link a resource to a standard and an adopted material, and nothing else');
select t_ok((select r -> 'standards' -> 0 ->> 'code' = '4.3A' and r -> 'materials' -> 0 ->> 'title' like 'Grade 4 math%' from jsonb_array_elements(elevate_resources(null, null) -> 'resources') r where r ->> 'id' = :'r1')
        and jsonb_array_length(elevate_resources('4.3A', null) -> 'resources') = 1,
            'The library shows each resource''s standards and materials, and finds it by a standard''s code');
select pg_temp.as_user(:'TCH');
select t_ok(not t_allowed(elevate_resource_curriculum(:'r1', 'standard', :'st')), 'A teacher does not change the library');
select elevate_plan_item_save(null, jsonb_build_object('need', 'Help students see fractions as sums of unit fractions.', 'standard', :'st')) ->> 'id' as pi \gset
select t_ok((select i -> 'standard' ->> 'code' = '4.3A' and (i -> 'suggested' -> 0 ->> 'why') = 'Names standard 4.3A' from jsonb_array_elements(elevate_plan() -> 'items') i where i ->> 'id' = :'pi'),
            'A plan line names a standard, and resources linked to it are suggested beside it');
select t_ok(not t_allowed(elevate_plan_item_save(null, jsonb_build_object('need', 'A need with a standard that is not there.', 'standard', gen_random_uuid()))), 'Only a standard Teaching and Learning announced');
select pg_temp.as_user(:'OUT');
select t_ok(jsonb_array_length(elevate_curriculum(null) -> 'standards') = 2, 'Any staff member may read the district''s standards and adopted materials');

-- ===== a material the district stops using =====
reset role;
update curriculum_items set status = 'retired' where id = '5b000000-0000-0000-0000-000000000001';
select t_ok((select count(*) = 1 from events where name = 'learning.material.retired') and (select not adopted from elv_material_refs) and jsonb_array_length(elevate_curriculum(null) -> 'materials') = 0,
            'When the district stops using a material, Elevate marks it and offers it for no new link');
select t_ok(not exists (select 1 from pg_proc p where p.proname like 'elevate%' and pg_get_functiondef(p.oid) ~ '\m(from|join) (standards|curriculum_items)\M'),
            'No Elevate function reads Teaching and Learning''s tables');
