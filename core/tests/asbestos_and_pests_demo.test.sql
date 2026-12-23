-- Asbestos and pest registers (0361): places, checks, people, treatments and notices, and what a work order says before anyone
-- drills. A due date is counted only from a rule that was read on its official page.
\i supabase/seed/demo.sql
\i supabase/seed/demo_campus.sql
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
insert into auth.users (id, is_anonymous) values ('d0000000-0000-0000-0000-0000000000fd', true) on conflict do nothing;
create function pg_temp.as_(p text) returns void language plpgsql as $$ begin
  perform set_config('request.jwt.claims', '{"sub": "d0000000-0000-0000-0000-0000000000fd", "role": "authenticated", "is_anonymous": true}', false);
  insert into demo_sessions (auth_user_id, persona) values ('d0000000-0000-0000-0000-0000000000fd', p) on conflict (auth_user_id) do update set persona = excluded.persona; end $$;
create function pg_temp.said(p jsonb) returns text language sql as $$ select coalesce(p ->> 'reason', p::text) $$;
create function pg_temp.who(p text) returns uuid language sql as $$ select person from demo_personas where key = p $$;
create function pg_temp.told(p text, p_topic text) returns bigint language sql as $$ select count(*) from notifications where person = pg_temp.who(p) and topic = p_topic $$;
create function pg_temp.today() returns date language sql as $$ select (now() at time zone _tz())::date $$;
-- ===== The rules =====
select t_ok(not exists (select 1 from building_rules where confirmed and (url !~ '^https://(www\.ecfr\.gov|texasagriculture\.gov)/' or read_on is null)), 'Every confirmed rule has its official page and the day it was read');
select t_ok((select count(*) >= 4 from building_rules where not confirmed) and not exists (select 1 from building_rules where not confirmed and (cite <> 'UNVERIFIED — LEGAL REVIEW REQUIRED' or every_months is not null or words ~ '[0-9]')), 'A rule not read there says so, and carries no number');
do $$ begin insert into building_rules (key, program, words, cite, confirmed, every_months, sort) values ('x', 'Pests', 'x', 'UNVERIFIED — LEGAL REVIEW REQUIRED', false, 3, 1); raise exception 'no';
exception when check_violation then perform t_ok(true, 'and can''t be given one'); end $$;

-- ===== Asbestos =====
select pg_temp.as_('wo_tech');
select t_ok(not t_allowed(save_asbestos_place(null, 'RBE', '{"area": "Boiler room", "material": "Pipe insulation"}')), 'A technician doesn''t change the register');
select pg_temp.as_('wo_director');
select t_ok(not t_allowed(record_asbestos_check('RBE', 'Six-month check', pg_temp.today(), 'Demo HVAC Technician', null, false, null)), 'A building with none on record has nothing to check');
select t_ok(t_allowed(save_asbestos_place(null, 'RBE', '{"area": "Boiler room", "material": "Pipe insulation", "crumbles": "true", "condition": "Good", "labeled": "true"}')), 'The director adds a place');
select t_ok(t_allowed(save_asbestos_place(null, 'RBE', '{"area": "Hall B", "material": "Floor tile", "assumed": "true"}')), 'and one that is assumed');
select t_ok((select b ->> 'check_state' = 'No date on record' and b ->> 'next_check' is null from jsonb_array_elements(building_registers() -> 'buildings') b), 'With no plan and no check on record there is no due date, and it says so');
select t_ok(t_allowed(save_asbestos_plan('RBE', pg_temp.today() - 400, 'Front office', 'Demo Maintenance Director')), 'The day the plan took effect is recorded');
select t_ok((select (b ->> 'next_check')::date = (pg_temp.today() - 400 + interval '6 months')::date and b ->> 'check_state' = 'Overdue' and (b ->> 'next_reinspection')::date = (pg_temp.today() - 400 + interval '36 months')::date and b ->> 'reinspection_state' = 'Current' from jsonb_array_elements(building_registers() -> 'buildings') b), 'so the six-month check is overdue and the reinspection is not');
select t_ok((select count(*) = 1 from facilities_registers_todo('{}') where title like 'Six-month%'), 'and the check is on the director''s list');
select pg_temp.as_('wo_tech');
select t_ok((select count(*) = 0 from facilities_registers_todo('{}')) and pg_temp.said(record_asbestos_check('RBE', 'Three-year reinspection', pg_temp.today(), 'Someone', null, false, null)) like '%accredited inspector%', 'A reinspection needs the inspector''s accreditation');
select record_asbestos_check('RBE', 'Six-month check', pg_temp.today() - 1, 'Demo HVAC Technician', null, true, 'Insulation torn by the valve') as k \gset
select t_ok((select kind = 'Inspection follow-up' and priority = 'High' and detail like '%Do not disturb it.' and location = t_rec('location', 'RBE') from work_orders where id = :'k'::jsonb ->> 'work_order'), 'A check that found a change opens a work order');
select t_ok((select (b ->> 'next_check')::date = (pg_temp.today() - 1 + interval '6 months')::date and b ->> 'check_state' = 'Current' from jsonb_array_elements(building_registers() -> 'buildings') b), 'and the next one is counted from it');
select t_ok((work_order_job((select id from work_orders where location = t_rec('location', 'RBE') and status <> 'Completed' and kind = 'Corrective' limit 1)) -> 'building_notes' -> 0 ->> 'words') like 'Asbestos is on record at this building: Boiler room (Pipe insulation); Hall B (Floor tile, assumed). Do not cut%', 'A work order at the building says where it is');
select t_ok(jsonb_array_length(_wo_building_notes(t_rec('location', 'FHS'))) = 0, 'and one at another building says nothing');
update school_years set ends_on = ends_on + 3000, starts_on = starts_on + 2000;
select t_ok(building_registers() ->> 'yearly_notice' like 'No school year covers today%', 'With no school year on the calendar the yearly notice isn''t judged');
insert into school_years (name, starts_on, ends_on) values ('A year that covers today', pg_temp.today() - 60, pg_temp.today() + 200);
select t_ok(building_registers() ->> 'yearly_notice' like 'No yearly notice is on record%', 'With one, a missing notice is said');
select t_ok(t_allowed(record_building_notice('Asbestos', 'Yearly notice', null, 'Parent, teacher and employee organizations', 'Letter', pg_temp.today())), 'The notice is recorded');
select t_ok(building_registers() ->> 'yearly_notice' like 'Given %', 'and shows');
select t_ok(jsonb_array_length(building_registers() -> 'untrained') = jsonb_array_length(_maintenance_team()), 'It names who has no awareness training on record');
select pg_temp.as_('wo_director');
select t_ok(t_allowed(save_building_person(null, jsonb_build_object('role', 'Awareness training', 'person', pg_temp.who('wo_tech'), 'hours', 2, 'done_on', pg_temp.today()))), 'Training is recorded');
select t_ok(jsonb_array_length(building_registers() -> 'untrained') = jsonb_array_length(_maintenance_team()) - 1, 'and that person comes off the list');
select t_ok(pg_temp.said(save_asbestos_place((select id from asbestos_places where area = 'Hall B'), 'RBE', '{"area": "Hall B", "material": "Floor tile", "status": "Removed"}')) = 'Enter the day it was removed.', 'Removing it needs the day');

-- ===== Pests =====
select t_ok(pg_temp.said(save_building_person(null, '{"role": "Licensed applicator", "name": "Pat Reyes (synthetic)"}')) = 'Enter the license number.', 'An applicator has a license number');
select t_ok(t_allowed(save_building_person(null, jsonb_build_object('role', 'Licensed applicator', 'name', 'Pat Reyes (synthetic)', 'company', 'Gulf Pest Control (demo)', 'number', 'DEMO-1', 'good_until', pg_temp.today() + 20))), 'The applicator is on file');
select t_ok(t_allowed(save_building_person(null, jsonb_build_object('role', 'IPM coordinator', 'person', pg_temp.who('wo_director'), 'since', '2026-10-01'))), 'and the coordinator');
select t_ok((select p ->> 'state' = 'Course due April 1, 2027' from jsonb_array_elements(building_registers() -> 'people') p where p ->> 'role' = 'IPM coordinator'), 'whose course is due six months after being named');
select id as ap from building_people where role = 'Licensed applicator' \gset
create function pg_temp.plan_(p jsonb) returns jsonb language sql as $$ select plan_pest_treatment('RBE', jsonb_build_object('area', 'Kitchen', 'indoors', true, 'pest', 'Ants', 'method', 'Pesticide', 'product', 'Ant gel', 'class', 'Green', 'applicator', (select id from building_people where role = 'Licensed applicator'),
  'planned_for', now() + interval '3 days', 'keep_out_until', now() + interval '3 days 4 hours') || p) $$;
select pg_temp.as_('campus_teacher');
select t_ok(not t_allowed(pg_temp.plan_('{}')) and not t_allowed(building_registers()), 'A teacher neither plans a treatment nor opens the register');
select pg_temp.as_('wo_tech');
select t_ok(pg_temp.said(pg_temp.plan_(jsonb_build_object('planned_for', now() + interval '30 days', 'keep_out_until', now() + interval '31 days'))) like 'Pat Reyes%license on file ends%', 'A license that ends before the treatment stops it');
select t_ok(pg_temp.said(pg_temp.plan_('{"class": "Red"}')) like 'A Yellow or Red product needs%' and pg_temp.said(pg_temp.plan_('{"keep_out_until": ""}')) like 'Enter how long people stay out%', 'A Red product needs its approval, and every pesticide a time to stay out');
select t_ok(t_allowed(pg_temp.plan_('{}')) and pg_temp.told('campus_principal', 'facilities.treatment_planned') = 1, 'The treatment is planned, and the principal hears');
select t_ok(t_allowed(plan_pest_treatment('RBE', jsonb_build_object('area', 'Gym', 'indoors', true, 'pest', 'Mice', 'method', 'No pesticide', 'planned_for', now() + interval '1 hour'))), 'Traps need no product, license or sign');
select id as pt from pest_treatments where area = 'Kitchen' \gset
select t_ok((select t ->> 'sign_state' = 'To give' and (t ->> 'sign_by')::timestamptz = (t ->> 'planned_for')::timestamptz - interval '48 hours' from jsonb_array_elements(building_registers() -> 'treatments') t where t ->> 'id' = :'pt'), 'The sign is due 48 hours before');
select t_ok((select string_agg(n ->> 'words', '|') like '%Keep out of Kitchen until%' from jsonb_array_elements(_wo_building_notes(t_rec('location', 'RBE'))) n), 'and a work order at the building says to keep out');
update pest_treatments set planned_for = now() where id = :'pt';
select t_ok(pg_temp.said(close_pest_treatment(:'pt', true, '2 oz')) like 'Record the pest control sign first%', 'It can''t be recorded as done with no sign');
select t_ok((pest_sign_given(:'pt') ->> 'late')::boolean, 'A sign given late is recorded, and called late');
select t_ok(not t_allowed(close_pest_treatment(:'pt', true, null)) and t_allowed(close_pest_treatment(:'pt', true, '2 oz')), 'Done needs the amount used');
select t_ok((select t ->> 'sign_state' = 'Given late' and t ->> 'status' = 'Done' and t ->> 'license' = 'DEMO-1' from jsonb_array_elements(building_registers() -> 'treatments') t where t ->> 'id' = :'pt'), 'and the record keeps who, what, how much and that the sign was late');
select pg_temp.as_('wo_director');
select id as wv from work_orders where location = t_rec('location', 'RBE') and status <> 'Completed' and kind = 'Corrective' limit 1 \gset
select t_ok(t_allowed(send_work_to_vendor(:'wv', 'PO-2304', null, 'Look at the unit')), 'Work at the building goes to a vendor');
select t_ok((select j ->> 'sheet' like '%Asbestos is on record%' from jsonb_array_elements(work_order_job(:'wv') -> 'vendor_jobs') j), 'and the job sheet says where the asbestos is');
