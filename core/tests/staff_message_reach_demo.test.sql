-- Who may message staff (migration 0560, the owner's "Limit staff too"), on the demo district.
-- A principal reaches their own campus's staff and is refused another campus's, another department's and all staff; a
-- department head reaches their department's staff and is refused other departments', any campus's and all staff; a
-- chief reaches the union of the departments and campuses they are over; Communications reaches all staff, as before;
-- Human Resources' Managers and the chief over it reach all staff and any campus's or department's (2026-12-23).
-- The count is the same number for everyone who may still reach an audience (a campus by its key or its org unit); a
-- scheduled send obeys the same rule when it is scheduled and again at its time; the New message form (website and
-- phone) offers exactly the staff audiences the server then allows; emergency alerts are unchanged. Each refusal is two
-- plain sentences, in the audit log.
-- Fixture: the demo district with campuses, departments, chiefs and Communications.
-- Run from the repo root, on a database with 0560 and core/tests/helpers.sql:
--   psql -X -q -t -A -v ON_ERROR_STOP=1 -d $db -f core/tests/staff_message_reach_demo.test.sql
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
\i supabase/seed/demo_transportation.sql

select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
insert into auth.users (id, is_anonymous) select md5('sm9' || key)::uuid, true from demo_personas where person is not null;
insert into demo_sessions (auth_user_id, persona) select md5('sm9' || key)::uuid, key from demo_personas where person is not null;
create function sm9_as(p_persona text) returns void language sql as $$
  select set_config('request.jwt.claim.sub', md5('sm9' || p_persona)::uuid::text, false) $$;
create function sm9_one(p_sql text) returns text language plpgsql security definer as $$
declare v text;
begin
  execute p_sql into v;
  return v;
end $$;
-- A refusal in the district's words: not allowed, and two plain sentences.
create function sm9_no(r jsonb) returns boolean language sql as $$
  select coalesce((r ->> 'allowed')::boolean, true) = false
     and r ->> 'reason' = 'You can message staff of your own campus or department. Ask the Communications department to send to other staff.'
     and array_length(regexp_split_to_array(trim(r ->> 'reason'), '(?<=\.)\s+'), 1) = 2 $$;
create function sm9_count(p_kind text, p_ref text default null) returns int language sql as $$
  select (preview_audience(p_kind, p_ref) ->> 'count')::int $$;
create function sm9_msg(p_title text) returns text language sql security definer as $$
  select id from comm_messages where title = p_title order by drafted_at desc limit 1 $$;
-- Whether every audience the form offers is one the server then allows (and counts).
create function sm9_offers_match() returns boolean language plpgsql security definer as $$
declare c jsonb := comm_audience_choices(); k text; o jsonb; r jsonb;
begin
  for k, o in select key, x from jsonb_each(c -> 'lists') e, jsonb_array_elements(e.value) x loop
    if _comm_reach(k, o ->> 'value') is not null then raise notice 'offered but refused: % %', k, o; return false; end if;
    r := preview_audience(k, o ->> 'value');
    if not coalesce((r ->> 'allowed')::boolean, false) then raise notice 'offered but not counted: % % %', k, o, r; return false; end if;
  end loop;
  if c -> 'kinds' @> '[{"value": "staff_all"}]' and _comm_reach('staff_all', null) is not null and not (c ->> 'everyone')::boolean then
    raise notice 'all staff offered but refused'; return false;
  end if;
  return true;
end $$;
create function sm9_kinds() returns text[] language sql as $$
  select coalesce(array_agg(k ->> 'value' order by o), '{}') from jsonb_array_elements(comm_audience_choices() -> 'kinds') with ordinality y(k, o) $$;
create function sm9_staff_kinds() returns text[] language sql as $$
  select coalesce(array_agg(x order by x collate "C"), '{}') from unnest(sm9_kinds()) x where x like 'staff%' $$;
create function sm9_refs(p_kind text) returns text[] language sql as $$
  select coalesce(array_agg(x ->> 'value' order by x ->> 'value' collate "C"), '{}') from jsonb_array_elements(comm_audience_choices() -> 'lists' -> p_kind) x $$;
grant execute on function sm9_as(text), sm9_one(text), sm9_no(jsonb), sm9_count(text, text), sm9_msg(text), sm9_offers_match(), sm9_kinds(),
  sm9_staff_kinds(), sm9_refs(text) to authenticated;
create temp table sm9_v (k text primary key, v text);
grant select, insert, update on sm9_v to authenticated;

select t_ok(sm9_one($$select count(*) from demo_personas where key in ('campus_principal', 'campus_ap', 'wo_director', 'hr_director', 'it_director', 'wo_chief',
                                                                         'learning_cao', 'comm_director', 'comm_specialist', 'supt_communications') and person is not null$$)::int = 10
              and sm9_one($$select count(*) from org_units where kind = 'campus' and location is not null$$)::int = 3,
            'The demo has three campuses, departments with their directors and chiefs, Communications and the Superintendent');

-- ===================================================================== the counts, as Communications sees them
set role authenticated;
select sm9_as('comm_director');
insert into sm9_v values
  ('n_all', sm9_count('staff_all')::text), ('n_rbe', sm9_count('staff_campus', 'RBE')::text), ('n_lms', sm9_count('staff_campus', 'LMS')::text),
  ('n_rbe_unit', sm9_count('staff_campus', 'campus_rbe')::text), ('n_maint', sm9_count('staff_department', 'maintenance')::text),
  ('n_trans', sm9_count('staff_department', 'transportation')::text), ('n_constr', sm9_count('staff_department', 'construction')::text),
  ('n_rent', sm9_count('staff_department', 'facility_rentals')::text), ('n_hr', sm9_count('staff_department', 'human_resources')::text);
select t_ok((select bool_and(v::int > 0) from sm9_v where k like 'n\_%'),
            'Communications counts all staff, each campus''s staff and each department''s');
select t_ok((select v from sm9_v where k = 'n_rbe') = (select v from sm9_v where k = 'n_rbe_unit')
              and (select v::int from sm9_v where k = 'n_rbe') = sm9_one($$select count(distinct a.person_id) from role_assignments a join people p on p.id = a.person_id
                                                                        where a.department_id = 'campus_rbe' and assignment_active(a) and p.active and p.level between 1 and 5$$)::int
              and (select v::int from sm9_v where k = 'n_all') = sm9_one($$select count(*) from people where active and level between 1 and 5$$)::int,
            'A campus''s staff is found by its key (RBE), the way the forms offer it, as by its org unit: the people with a role there');
select t_ok(sm9_staff_kinds() = array['staff_all', 'staff_campus', 'staff_department']
              and sm9_refs('staff_campus') = array['FHS', 'LMS', 'RBE']
              and cardinality(sm9_refs('staff_department')) = sm9_one($$select count(*) from org_units where kind = 'department'$$)::int
              and (comm_audience_choices() ->> 'everyone')::boolean,
            'The Director of Communications is offered all staff, every campus''s staff and every department''s');
select t_ok((draft_message('Staff holiday hours (demo)', 'Offices close at noon (demo).', 'staff_all') ->> 'allowed')::boolean
              and (draft_message('Lakeview staff (demo)', 'Hello (demo).', 'staff_campus', 'LMS') ->> 'allowed')::boolean
              and (draft_message('Maintenance staff (demo)', 'Hello (demo).', 'staff_department', 'maintenance') ->> 'allowed')::boolean,
            'and drafts to all staff, any campus''s and any department''s, as before');
select t_ok((submit_message(sm9_msg('Lakeview staff (demo)')) ->> 'status') = 'Sent'
              and sm9_one(format('select recipients from comm_messages where id = %L', sm9_msg('Lakeview staff (demo)')))::int = (select v::int from sm9_v where k = 'n_lms'),
            'and sends to Lakeview''s staff, reaching every one of them');
select sm9_as('comm_specialist');
select t_ok(sm9_count('staff_all') = (select v::int from sm9_v where k = 'n_all') and sm9_count('staff_campus', 'RBE') = (select v::int from sm9_v where k = 'n_rbe')
              and (draft_message('All staff reminder (demo)', 'Hello (demo).', 'staff_all') ->> 'allowed')::boolean
              and sm9_staff_kinds() = array['staff_all', 'staff_campus', 'staff_department'],
            'The Communications Specialist counts and drafts to all staff, as before (a Manager there sends it)');

-- ===================================================================== a principal: their own campus's staff
select sm9_as('campus_principal');
select t_ok(sm9_count('staff_campus', 'RBE') = (select v::int from sm9_v where k = 'n_rbe') and sm9_count('staff_campus', 'campus_rbe') = (select v::int from sm9_v where k = 'n_rbe'),
            'The principal of Riverbend counts Riverbend''s staff: the same number');
select t_ok(sm9_no(preview_audience('staff_campus', 'LMS')) and sm9_no(preview_audience('staff_all')) and sm9_no(preview_audience('staff_department', 'maintenance')),
            'but not Lakeview''s staff, all staff or a department''s, and is told why in two sentences');
select t_ok((draft_message('Riverbend staff meeting (demo)', 'Staff meeting Tuesday at 3:30 (demo).', 'staff_campus', 'RBE') ->> 'allowed')::boolean
              and sm9_no(draft_message('Lakeview staff (demo)', 'Hello (demo).', 'staff_campus', 'LMS'))
              and sm9_no(draft_message('Everyone (demo)', 'Hello (demo).', 'staff_all'))
              and sm9_no(draft_message('Maintenance (demo)', 'Hello (demo).', 'staff_department', 'maintenance')),
            'The principal drafts to Riverbend''s staff, and is refused Lakeview''s, all staff and Maintenance''s');
select t_ok((submit_message(sm9_msg('Riverbend staff meeting (demo)'), now() + interval '2 days') ->> 'status') = 'Scheduled',
            'and schedules the Riverbend staff message');
select t_ok(sm9_staff_kinds() = array['staff_campus'] and sm9_refs('staff_campus') = array['RBE'] and sm9_offers_match(),
            'The New message form offers the principal Riverbend''s staff only, and every offer is allowed');
select sm9_as('campus_ap');
select t_ok(sm9_count('staff_campus', 'RBE') = (select v::int from sm9_v where k = 'n_rbe') and sm9_no(preview_audience('staff_campus', 'FHS'))
              and sm9_refs('staff_campus') = array['RBE'] and sm9_offers_match(),
            'An assistant principal reaches their own campus''s staff too, and no other campus''s');

-- A Lakeview staff draft made before the rule can't be sent or scheduled now
reset role;
insert into comm_messages (title, body, audience, ref, drafted_by)
  values ('Old Lakeview staff draft (demo)', 'Written before the rule (demo).', 'staff_campus', 'LMS', (select person from demo_personas where key = 'campus_principal'));
insert into comm_messages (title, body, audience, ref, status, send_at, drafted_by)
  values ('Old Lakeview staff schedule (demo)', 'Scheduled before the rule (demo).', 'staff_campus', 'LMS', 'Scheduled', now() - interval '1 minute',
          (select person from demo_personas where key = 'campus_principal'));
insert into comm_message_versions (message, language, title, body)
  select id, 'en', title, body from comm_messages where title in ('Old Lakeview staff draft (demo)', 'Old Lakeview staff schedule (demo)');
set role authenticated;
select sm9_as('campus_principal');
select t_ok(sm9_no(submit_message(sm9_msg('Old Lakeview staff draft (demo)'), now() + interval '1 day'))
              and sm9_no(submit_message(sm9_msg('Old Lakeview staff draft (demo)'))),
            'A Lakeview staff draft made before the rule can be neither scheduled nor sent by the Riverbend principal');
reset role;
select comm_send_due();
select t_ok(sm9_one($$select status from comm_messages where title = 'Old Lakeview staff schedule (demo)'$$) = 'Draft'
              and sm9_one($$select count(*) from comm_deliveries d join comm_messages m on m.id = d.message where m.title = 'Old Lakeview staff schedule (demo)'$$)::int = 0,
            'and one scheduled before the rule is held back at its time: back to a draft, nobody reached');
update comm_messages set send_at = now() - interval '1 minute' where title = 'Riverbend staff meeting (demo)' and status = 'Scheduled';
select comm_send_due();
select t_ok(sm9_one($$select status from comm_messages where title = 'Riverbend staff meeting (demo)'$$) = 'Sent'
              and sm9_one($$select recipients from comm_messages where title = 'Riverbend staff meeting (demo)'$$)::int = (select v::int from sm9_v where k = 'n_rbe'),
            'while the principal''s scheduled Riverbend staff message goes at its time, to all of Riverbend''s staff');

-- ===================================================================== a department head: their own department's staff
set role authenticated;
select sm9_as('wo_director');
select t_ok(sm9_count('staff_department', 'maintenance') = (select v::int from sm9_v where k = 'n_maint'),
            'The Director of Maintenance counts Maintenance''s staff: the same number');
select t_ok(sm9_no(preview_audience('staff_department', 'transportation')) and sm9_no(preview_audience('staff_campus', 'RBE')) and sm9_no(preview_audience('staff_all'))
              and sm9_no(draft_message('Buses (demo)', 'Hello (demo).', 'staff_department', 'transportation'))
              and sm9_no(draft_message('Water off at Riverbend (demo)', 'Water is off Friday (demo).', 'staff_campus', 'RBE'))
              and sm9_no(draft_message('Everyone (demo)', 'Hello (demo).', 'staff_all')),
            'but not Transportation''s, a campus''s or all staff, counted or drafted');
select t_ok((draft_message('Shop safety (demo)', 'Safety meeting Monday (demo).', 'staff_department', 'maintenance') ->> 'allowed')::boolean
              and (submit_message(sm9_msg('Shop safety (demo)')) ->> 'status') = 'Sent',
            'and drafts and sends to Maintenance''s staff, as before');
select t_ok(sm9_staff_kinds() = array['staff_department'] and sm9_refs('staff_department') = array['maintenance'] and sm9_offers_match(),
            'The form offers them Maintenance''s staff only');
-- A department under Maintenance (the org chart allows one): its Director and chief reach it too, nobody else does
reset role;
insert into org_units (id, name, kind, reports_to) values ('maintenance_hvac', 'HVAC shop (demo)', 'department', 'maintenance');
insert into role_assignments (person_id, department_id, role) values ((select person from demo_personas where key = 'wo_tech'), 'maintenance_hvac', 'Clerk');
set role authenticated;
select sm9_as('wo_director');
select t_ok(sm9_count('staff_department', 'maintenance_hvac') = 1 and 'maintenance_hvac' = any (sm9_refs('staff_department'))
              and (draft_message('HVAC shop (demo)', 'Hello (demo).', 'staff_department', 'maintenance_hvac') ->> 'allowed')::boolean
              and (submit_message(sm9_msg('HVAC shop (demo)')) ->> 'status') = 'Sent' and sm9_offers_match(),
            'A department''s Director also reaches a department under theirs, and sends to it');
select sm9_as('wo_chief');
select t_ok(sm9_count('staff_department', 'maintenance_hvac') = 1, 'and so does the chief over it');
select sm9_as('it_director');
select t_ok(sm9_no(preview_audience('staff_department', 'maintenance_hvac')), 'but not another department''s Director');
reset role;
delete from role_assignments where department_id = 'maintenance_hvac';
delete from org_units where id = 'maintenance_hvac';
set role authenticated;
-- Human Resources: all staff, any campus's, any department's (the owner's "Let HR reach all staff", 2026-12-23).
select sm9_as('hr_director');
select t_ok(sm9_count('staff_all') = (select v::int from sm9_v where k = 'n_all') and sm9_count('staff_campus', 'RBE') = (select v::int from sm9_v where k = 'n_rbe')
              and sm9_count('staff_department', 'maintenance') = (select v::int from sm9_v where k = 'n_maint')
              and sm9_count('staff_department', 'human_resources') = (select v::int from sm9_v where k = 'n_hr')
              and sm9_staff_kinds() = array['staff_all', 'staff_campus', 'staff_department'] and sm9_refs('staff_campus') = array['FHS', 'LMS', 'RBE']
              and sm9_refs('staff_department') = (select array_agg(id order by id collate "C") from org_units where kind = 'department') and sm9_offers_match(),
            'The Director of Human Resources reaches all staff, every campus''s and every department''s, and the form offers all of them');
select t_ok((draft_message('Open enrollment (demo)', 'Benefits open enrollment starts Monday (demo).', 'staff_all') ->> 'allowed')::boolean
              and (submit_message(sm9_msg('Open enrollment (demo)')) ->> 'status') = 'Awaiting approval'
              and (draft_message('Campus benefits visit (demo)', 'Benefits visit on Friday (demo).', 'staff_campus', 'LMS') ->> 'allowed')::boolean
              and (submit_message(sm9_msg('Campus benefits visit (demo)')) ->> 'status') in ('Sent', 'Awaiting approval'),
            'and sends to all staff, which waits for Communications to approve it like any large message, and to one campus''s staff');
select t_ok(sm9_one($$select count(*) from comm_messages where title = 'Open enrollment (demo)' and status = 'Awaiting approval'$$)::int = 1
              and not exists (select 1 from jsonb_array_elements(comm_audience_choices() -> 'kinds') k where k ->> 'value' like 'guardians%'),
            'HR''s families stay as they were: no family audience of its own');
select sm9_as('hr_chief');
select t_ok(sm9_count('staff_all') = (select v::int from sm9_v where k = 'n_all') and sm9_count('staff_campus', 'LMS') = (select v::int from sm9_v where k = 'n_lms')
              and 'staff_all' = any (sm9_staff_kinds()) and sm9_offers_match(),
            'so does the chief over Human Resources');
select sm9_as('hr_specialist');
select t_ok(sm9_no(preview_audience('staff_campus', 'RBE')) and coalesce(sm9_count('staff_all'), -1) = -1
              and not ('staff_all' = any (sm9_staff_kinds())) and not ('staff_campus' = any (sm9_staff_kinds())),
            'but not an HR Specialist, below Manager, who asks their Director or Communications');
reset role;
select t_ok(exists (select 1 from authority_rules where action = 'communications.message.district' and department = 'human_resources' and role_min = 'Manager')
              and exists (select 1 from authority_rules where action = 'communications.message.district' and department = 'communications'),
            'HR''s reach is a row in the district''s approver list, beside Communications''');
delete from authority_rules where action = 'communications.message.district' and department = 'human_resources';
set role authenticated;
select sm9_as('hr_director');
select t_ok(sm9_count('staff_department', 'human_resources') = (select v::int from sm9_v where k = 'n_hr')
              and sm9_no(preview_audience('staff_all')) and sm9_no(preview_audience('staff_campus', 'RBE')) and sm9_no(preview_audience('staff_department', 'maintenance'))
              and sm9_staff_kinds() = array['staff_department'] and sm9_refs('staff_department') = array['human_resources'] and sm9_offers_match(),
            'and a district that takes that row away leaves the Director of Human Resources with Human Resources'' own staff');
reset role;
insert into authority_rules (action, role_min, note, department)
values ('communications.message.district', 'Manager', 'Human Resources: Manager and above send to all staff', 'human_resources');
set role authenticated;
select sm9_as('it_director');
select t_ok(sm9_refs('staff_department') = array['technology'] and sm9_no(preview_audience('staff_campus', 'LMS')) and sm9_no(preview_audience('staff_all')),
            'The Director of Technology reaches Technology''s staff, not a campus''s or all staff');

-- ===================================================================== chiefs: the union of what they are over
select sm9_as('wo_chief');
select t_ok(sm9_count('staff_department', 'maintenance') = (select v::int from sm9_v where k = 'n_maint')
              and sm9_count('staff_department', 'transportation') = (select v::int from sm9_v where k = 'n_trans')
              and sm9_count('staff_department', 'construction') = (select v::int from sm9_v where k = 'n_constr')
              and sm9_count('staff_department', 'facility_rentals') = (select v::int from sm9_v where k = 'n_rent')
              and sm9_no(preview_audience('staff_department', 'human_resources')) and sm9_no(preview_audience('staff_campus', 'RBE')) and sm9_no(preview_audience('staff_all')),
            'The Operations Chief reaches the staff of each department under them, and no other department''s, campus''s or all staff');
select t_ok(sm9_staff_kinds() = array['staff_department']
              and sm9_refs('staff_department') = array['construction', 'facility_rentals', 'maintenance', 'transportation'] and sm9_offers_match(),
            'and the form offers exactly those four departments');
select sm9_as('learning_cao');
select t_ok(sm9_count('staff_campus', 'RBE') = (select v::int from sm9_v where k = 'n_rbe') and sm9_count('staff_campus', 'LMS') = (select v::int from sm9_v where k = 'n_lms')
              and sm9_refs('staff_campus') = array['FHS', 'LMS', 'RBE'] and sm9_refs('staff_department') = array['curriculum_instruction', 'student_services']
              and sm9_no(preview_audience('staff_department', 'maintenance')) and sm9_no(preview_audience('staff_all')) and sm9_offers_match(),
            'The Chief Academic Officer reaches every campus''s staff and their two departments'', not Maintenance''s or all staff');

-- ===================================================================== the Superintendent: no staff audience of their own, as before
select sm9_as('supt_communications');
select t_ok(cardinality(sm9_staff_kinds()) = 0 and sm9_count('staff_all') is null and sm9_count('staff_department', 'maintenance') is null
              and not (draft_message('Superintendent''s letter (demo)', 'Hello (demo).', 'staff_all') ->> 'allowed')::boolean,
            'The Superintendent is offered no staff audience and drafts none (as before: they sent none from this stack); Communications sends for them');

-- ===================================================================== the phone's New message form
-- (The phone's Communications screens are the department's and the cabinet's; a principal writes on the website.)
select sm9_as('learning_cao');
create temp view sm9_fields as select f from jsonb_array_elements(communications_app_screen('Compose') -> 'actions' -> 0 -> 'fields') f;
select t_ok((select array_agg(o ->> 'value' order by o ->> 'value' collate "C") from jsonb_array_elements((select f -> 'options' from sm9_fields where f ->> 'name' = 'kind')) o)
              = (select array_agg(x order by x collate "C") from unnest(sm9_kinds()) x)
              and (select array_agg(o ->> 'value' order by o ->> 'value' collate "C") from jsonb_array_elements((select f -> 'options' from sm9_fields where f ->> 'name' = 'to_staff_campus')) o)
                  = array['FHS', 'LMS', 'RBE']
              and (select array_agg(o ->> 'value' order by o ->> 'value' collate "C") from jsonb_array_elements((select f -> 'options' from sm9_fields where f ->> 'name' = 'to_staff_department')) o)
                  = array['curriculum_instruction', 'student_services']
              and not ('staff_all' = any (sm9_kinds())),
            'On the phone, the Chief Academic Officer''s New message offers the same kinds as the server allows: their campuses'' and departments'' staff, not all staff');

-- ===================================================================== emergency alerts: unchanged
reset role;
update settings set value = jsonb_build_array('morgan.ellis@demo.example', (select email from people where id = (select person from demo_personas where key = 'wo_director')))
 where key = 'comm_alert_senders';
set role authenticated;
select sm9_as('wo_director');
select t_ok(sm9_count('staff_all') = (select v::int from sm9_v where k = 'n_all') and sm9_count('staff_campus', 'LMS') = (select v::int from sm9_v where k = 'n_lms'),
            'A person the district names to send emergency alerts still counts any audience before sending one');
select t_ok((send_alert('LOCKOUT', 'staff_campus', 'LMS') ->> 'recipients')::int = (select v::int from sm9_v where k = 'n_lms')
              and (send_alert('LOCKOUT', 'staff_all', null, true) ->> 'recipients')::int = 1,
            'and sends an approved alert to another campus''s staff (all of them, found by its key), or a practice to themselves, as before');

reset role;
select t_ok(sm9_one($$select count(*) from audit_log where outcome = 'Denied' and action in ('communications.message.reach', 'communications.message.draft')
                        and detail like 'You can message staff of your own campus or department.%'$$)::int >= 20,
            'Each refusal is in the audit log');
select t_ok(sm9_one($$select count(*) from email_outbox where status <> 'Skipped'$$)::int = 0
              and sm9_one($$select kind from organizations where id = current_org()$$) <> 'district',
            'On the demo district every email was logged and skipped: nothing reached anyone real');
