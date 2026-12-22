-- Who may message families (migration 0303, the owner's "Limit to their campus or department"), on the demo district.
-- A principal reaches their own campus's families, classes and students and is refused another campus's; Transportation
-- reaches bus riders' families (every route, or one) and no campus's; Maintenance, which serves no families, is refused
-- every family audience; a chief reaches the union of what they are over; Communications reaches everyone. The count is
-- the same number for everyone who may still reach an audience; a scheduled send obeys the same rule when it is
-- scheduled and again at its time; approving checks the approver; and the New message form (website and phone) offers
-- exactly the audiences that the server then allows. Each refusal is two plain sentences, in the audit log.
-- Staff audiences have their own file (staff_message_reach_demo.test.sql).
-- Fixture: the demo district with campuses, students, classes, special programs, Communications and Transportation.
-- Run from the repo root, on a database with 0303 and core/tests/helpers.sql:
--   psql -X -q -t -A -v ON_ERROR_STOP=1 -d $db -f core/tests/family_message_reach_demo.test.sql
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
insert into auth.users (id, is_anonymous) select md5('fm9' || key)::uuid, true from demo_personas where person is not null;
insert into demo_sessions (auth_user_id, persona) select md5('fm9' || key)::uuid, key from demo_personas where person is not null;
create function fm9_as(p_persona text) returns void language sql as $$
  select set_config('request.jwt.claim.sub', md5('fm9' || p_persona)::uuid::text, false) $$;
create function fm9_one(p_sql text) returns text language plpgsql security definer as $$
declare v text;
begin
  execute p_sql into v;
  return v;
end $$;
-- A refusal in the district's words: not allowed, and two plain sentences.
create function fm9_no(r jsonb) returns boolean language sql as $$
  select coalesce((r ->> 'allowed')::boolean, true) = false
     and r ->> 'reason' = 'You can message families of your own campus or department. Ask the Communications department to send to other families.'
     and array_length(regexp_split_to_array(trim(r ->> 'reason'), '(?<=\.)\s+'), 1) = 2 $$;
create function fm9_count(p_kind text, p_ref text default null) returns int language sql as $$
  select (preview_audience(p_kind, p_ref) ->> 'count')::int $$;
create function fm9_msg(p_title text) returns text language sql security definer as $$
  select id from comm_messages where title = p_title order by drafted_at desc limit 1 $$;
-- Whether every audience the form offers is one the server then allows (a draft tried and taken back, and a count).
create function fm9_offers_match() returns boolean language plpgsql security definer as $$
declare c jsonb := comm_audience_choices(); k text; o jsonb; r jsonb;
begin
  for k, o in select key, x from jsonb_each(c -> 'lists') e, jsonb_array_elements(e.value) x loop
    if _comm_reach(k, o ->> 'value') is not null then raise notice 'offered but refused: % %', k, o; return false; end if;
    r := preview_audience(k, o ->> 'value');
    if not coalesce((r ->> 'allowed')::boolean, false) then raise notice 'offered but not counted: % % %', k, o, r; return false; end if;
  end loop;
  return true;
end $$;
create function fm9_kinds() returns text[] language sql as $$
  select coalesce(array_agg(k ->> 'value' order by o), '{}') from jsonb_array_elements(comm_audience_choices() -> 'kinds') with ordinality y(k, o) $$;
create function fm9_refs(p_kind text) returns text[] language sql as $$
  select coalesce(array_agg(x ->> 'value' order by x ->> 'value' collate "C"), '{}') from jsonb_array_elements(comm_audience_choices() -> 'lists' -> p_kind) x $$;
grant execute on function fm9_as(text), fm9_one(text), fm9_no(jsonb), fm9_count(text, text), fm9_msg(text), fm9_offers_match(), fm9_kinds(), fm9_refs(text) to authenticated;
create temp table fm9_v (k text primary key, v text);
grant select, insert, update on fm9_v to authenticated;

-- What the district holds, read as the test's owner: two campuses, a class and a student at each, a route and its riders.
insert into fm9_v values
  ('rbe_class', fm9_one($$select c.id from classes c join records r on r.id = c.campus where r.key = 'RBE' and c.status = 'active'
                          and exists (select 1 from class_enrollments e where e.class = c.id) order by c.name limit 1$$)),
  ('lms_class', fm9_one($$select c.id from classes c join records r on r.id = c.campus where r.key <> 'RBE' and c.status = 'active' order by c.name limit 1$$)),
  ('rbe_kid', fm9_one($$select s.id from students s join records r on r.id = s.campus where r.key = 'RBE' and s.status = 'enrolled'
                        and exists (select 1 from student_guardians g where g.student = s.id and g.active and g.identity_verified) order by s.local_id limit 1$$)),
  ('lms_kid', fm9_one($$select s.id from students s join records r on r.id = s.campus where r.key = 'LMS' and s.status = 'enrolled'
                        and exists (select 1 from student_guardians g where g.student = s.id and g.active and g.identity_verified) order by s.local_id limit 1$$)),
  ('route', fm9_one($$select ro.id from tr_routes ro where ro.active and exists (select 1 from tr_runs x join tr_assignments a on a.run = x.id where x.route = ro.id and a.ends_on is null) order by ro.name limit 1$$)),
  ('rider', fm9_one($$select r.student from tr_riders r join tr_assignments a on a.rider = r.id join students s on s.id = r.student join records l on l.id = s.campus
                      where r.enrolled and a.ends_on is null and l.key = 'LMS' order by s.local_id limit 1$$)),
  ('case_kid', fm9_one($$select pc.student from program_cases pc join students s on s.id = pc.student join records l on l.id = s.campus
                         where pc.status not in ('Not eligible', 'Exited', 'Closed')
                           and exists (select 1 from student_guardians g where g.student = s.id and g.active and g.identity_verified) order by s.local_id limit 1$$));
select t_ok((select count(*) from fm9_v where v is not null) = 7
              and fm9_one($$select count(*) from demo_personas where key in ('campus_principal', 'transportation_director', 'wo_director', 'wo_chief', 'learning_cao',
                                                                               'student_records_director', 'comm_director', 'comm_specialist', 'supt_communications') and person is not null$$)::int = 9,
            'The demo has two campuses with a class and families, a bus route with riders, a special program case, and the people to try');

-- ===================================================================== the counts, as Communications sees them
set role authenticated;
select fm9_as('comm_director');
insert into fm9_v values
  ('n_rbe', fm9_count('guardians_campus', 'RBE')::text), ('n_lms', fm9_count('guardians_campus', 'LMS')::text),
  ('n_riders', fm9_count('guardians_riders')::text), ('n_route', fm9_count('guardians_riders', (select v from fm9_v where k = 'route'))::text),
  ('n_class', fm9_count('guardians_class', (select v from fm9_v where k = 'rbe_class'))::text),
  ('n_kid', fm9_count('guardians_student', (select v from fm9_v where k = 'rbe_kid'))::text),
  ('n_rider', fm9_count('guardians_student', (select v from fm9_v where k = 'rider'))::text),
  ('n_maint', fm9_count('staff_department', 'maintenance')::text);
select t_ok((select bool_and(v::int > 0) from fm9_v where k like 'n\_%'),
            'Communications counts every campus''s families, every bus rider''s, one route''s, a class''s and one student''s');
select t_ok((select v::int from fm9_v where k = 'n_route') < (select v::int from fm9_v where k = 'n_riders')
              and (select v::int from fm9_v where k = 'n_riders') = fm9_one($$select count(distinct g.id) from tr_riders r
                    join tr_assignments a on a.rider = r.id and a.starts_on <= current_date and (a.ends_on is null or a.ends_on >= current_date)
                    join students s on s.id = r.student and s.status = 'enrolled'
                    join student_guardians sg on sg.student = s.id and sg.active and sg.identity_verified join guardians g on g.id = sg.guardian
                   where r.enrolled and coalesce(g.email, '') <> ''
                     and coalesce((_parent_permissions(s.id, g.id) -> 'permissions' -> 'receive_information' ->> 'access')::boolean, false)
                     and not exists (select 1 from student_restricted_contacts c where c.student = s.id and c.active and lower(c.email) = lower(g.email))$$)::int,
            'Bus riders'' families are the riders'' guardians, with parent rights applied as for a campus; one route''s are fewer');
select t_ok(fm9_kinds() = array['staff_all', 'staff_department', 'staff_campus', 'guardians_campus', 'guardians_class', 'guardians_student', 'guardians_riders']
              and fm9_refs('guardians_campus') = array['FHS', 'LMS', 'RBE'] and comm_audience_choices() -> 'typed' ? 'guardians_student'
              and (comm_audience_choices() ->> 'everyone')::boolean,
            'The Director of Communications is offered every kind and every campus');

-- ===================================================================== a principal: their own campus
select fm9_as('campus_principal');
select t_ok(fm9_count('guardians_campus', 'RBE') = (select v::int from fm9_v where k = 'n_rbe')
              and fm9_count('guardians_class', (select v from fm9_v where k = 'rbe_class')) = (select v::int from fm9_v where k = 'n_class')
              and fm9_count('guardians_student', (select v from fm9_v where k = 'rbe_kid')) = (select v::int from fm9_v where k = 'n_kid'),
            'The principal of Riverbend counts Riverbend''s families, a Riverbend class''s and a Riverbend student''s: the same numbers');
select t_ok(fm9_no(preview_audience('guardians_campus', 'LMS')) and fm9_no(preview_audience('guardians_class', (select v from fm9_v where k = 'lms_class')))
              and fm9_no(preview_audience('guardians_student', (select v from fm9_v where k = 'lms_kid'))) and fm9_no(preview_audience('guardians_riders')),
            'but not Lakeview''s, a class or student at another campus, or the bus riders'', and is told why in two sentences');
select t_ok((draft_message('Riverbend open house (demo)', 'Open house Thursday at 6 (demo).', 'guardians_campus', 'RBE') ->> 'allowed')::boolean
              and fm9_no(draft_message('Lakeview open house (demo)', 'Open house (demo).', 'guardians_campus', 'LMS'))
              and fm9_no(draft_message('Lakeview class (demo)', 'Hello (demo).', 'guardians_class', (select v from fm9_v where k = 'lms_class'))),
            'The principal drafts to Riverbend''s families, and is refused Lakeview''s families or class');
select t_ok((submit_message(fm9_msg('Riverbend open house (demo)'), now() + interval '2 days') ->> 'status') in ('Scheduled', 'Awaiting approval'),
            'and sends (or schedules) the Riverbend message');
select t_ok((draft_message('Staff at Riverbend (demo)', 'Hello (demo).', 'staff_campus', 'RBE') ->> 'allowed')::boolean
              and not (draft_message('Staff at Lakeview (demo)', 'Hello (demo).', 'staff_campus', 'LMS') ->> 'allowed')::boolean,
            'A campus''s staff follows the same line: Riverbend''s, not Lakeview''s (the owner''s "Limit staff too"; staff_message_reach_demo)');
select t_ok(fm9_refs('guardians_campus') = array['RBE'] and 'guardians_class' = any (fm9_kinds()) and not ('guardians_riders' = any (fm9_kinds()))
              and fm9_offers_match(),
            'The New message form offers the principal Riverbend''s families and classes only, and every offer is allowed');
-- A Lakeview draft made before 0303 can't be sent or scheduled now
reset role;
insert into comm_messages (title, body, audience, ref, drafted_by)
  values ('Old Lakeview draft (demo)', 'Written before the rule (demo).', 'guardians_campus', 'LMS', (select person from demo_personas where key = 'campus_principal'));
insert into comm_messages (title, body, audience, ref, status, send_at, drafted_by)
  values ('Old Lakeview schedule (demo)', 'Scheduled before the rule (demo).', 'guardians_campus', 'LMS', 'Scheduled', now() - interval '1 minute',
          (select person from demo_personas where key = 'campus_principal'));
insert into comm_message_versions (message, language, title, body)
  select id, 'en', title, body from comm_messages where title in ('Old Lakeview draft (demo)', 'Old Lakeview schedule (demo)');
set role authenticated;
select fm9_as('campus_principal');
select t_ok(fm9_no(submit_message(fm9_msg('Old Lakeview draft (demo)'), now() + interval '1 day'))
              and fm9_no(submit_message(fm9_msg('Old Lakeview draft (demo)'))),
            'A Lakeview draft made before the rule can be neither scheduled nor sent by the Riverbend principal');
reset role;
select comm_send_due();
select t_ok(fm9_one($$select status from comm_messages where title = 'Old Lakeview schedule (demo)'$$) = 'Draft'
              and fm9_one($$select count(*) from comm_deliveries d join comm_messages m on m.id = d.message where m.title = 'Old Lakeview schedule (demo)'$$)::int = 0
              and fm9_one($$select status from comm_messages where title = 'Old Lakeview draft (demo)'$$) = 'Draft',
            'and one scheduled before the rule is held back at its time: back to a draft, nobody reached');
update comm_messages set send_at = now() - interval '1 minute' where title = 'Riverbend open house (demo)' and status = 'Scheduled';
select comm_send_due();
select t_ok(fm9_one($$select status from comm_messages where title = 'Riverbend open house (demo)'$$) in ('Sent', 'Awaiting approval'),
            'while the principal''s scheduled Riverbend message goes at its time');

-- ===================================================================== Transportation: bus riders' families
set role authenticated;
select fm9_as('transportation_director');
select t_ok(fm9_count('guardians_riders') = (select v::int from fm9_v where k = 'n_riders')
              and fm9_count('guardians_riders', (select v from fm9_v where k = 'route')) = (select v::int from fm9_v where k = 'n_route')
              and fm9_count('guardians_student', (select v from fm9_v where k = 'rider')) = (select v::int from fm9_v where k = 'n_rider'),
            'The Director of Transportation counts every bus rider''s family, one route''s and one rider''s: the same numbers');
select t_ok(fm9_no(preview_audience('guardians_campus', 'RBE')) and fm9_no(preview_audience('guardians_class', (select v from fm9_v where k = 'rbe_class')))
              and fm9_no(draft_message('Riverbend families (demo)', 'Hello (demo).', 'guardians_campus', 'RBE')),
            'but no campus''s or class''s families');
select t_ok((draft_message('Buses late tomorrow (demo)', 'Buses run 20 minutes late tomorrow (demo).', 'guardians_riders') ->> 'allowed')::boolean
              and (draft_message('Route change (demo)', 'Your route changes Monday (demo).', 'guardians_riders', (select v from fm9_v where k = 'route')) ->> 'allowed')::boolean
              and (draft_message('Your child''s stop (demo)', 'The stop moves (demo).', 'guardians_student', (select v from fm9_v where k = 'rider')) ->> 'allowed')::boolean,
            'and drafts to every rider''s family, one route''s, and one rider''s');
select t_ok((submit_message(fm9_msg('Buses late tomorrow (demo)')) ->> 'status') = 'Awaiting approval',
            'A message to every rider''s family waits for Communications to approve it (over the approval size), as any large message');
select t_ok(fm9_kinds() @> array['guardians_riders', 'guardians_student'] and not (fm9_kinds() && array['guardians_campus', 'guardians_class'])
              and cardinality(fm9_refs('guardians_riders')) = fm9_one($$select count(*) from tr_routes where active$$)::int and fm9_offers_match(),
            'The form offers Transportation the bus riders (every route, or one) and no campus, and every offer is allowed');
select fm9_as('comm_director');
select t_ok((approve_message(fm9_msg('Buses late tomorrow (demo)')) ->> 'status') = 'Sent'
              and fm9_one(format('select recipients from comm_messages where id = %L', fm9_msg('Buses late tomorrow (demo)')))::int = (select v::int from fm9_v where k = 'n_riders'),
            'The Director of Communications approves it, and it reaches every rider''s family');

-- ===================================================================== Maintenance: no families of its own
select fm9_as('wo_director');
select t_ok(fm9_no(preview_audience('guardians_campus', 'RBE')) and fm9_no(preview_audience('guardians_riders'))
              and fm9_no(preview_audience('guardians_class', (select v from fm9_v where k = 'rbe_class')))
              and fm9_no(preview_audience('guardians_student', (select v from fm9_v where k = 'rbe_kid')))
              and fm9_no(draft_message('Water off (demo)', 'Water is off Friday (demo).', 'guardians_campus', 'RBE'))
              and fm9_no(draft_message('Water off (demo)', 'Water is off Friday (demo).', 'guardians_riders')),
            'The Director of Maintenance, whose department serves no families, is refused every family audience, counted or drafted');
select t_ok(fm9_count('staff_department', 'maintenance') = (select v::int from fm9_v where k = 'n_maint')
              and (draft_message('Shop closed (demo)', 'The shop closes at noon (demo).', 'staff_department', 'maintenance') ->> 'allowed')::boolean,
            'and still counts and messages their own staff, as before');
select t_ok(not (fm9_kinds() && array['guardians_campus', 'guardians_class', 'guardians_student', 'guardians_riders']) and fm9_offers_match(),
            'The form offers them no family audience');

-- ===================================================================== chiefs: the union of what they are over
select fm9_as('wo_chief');
select t_ok(fm9_count('guardians_riders') = (select v::int from fm9_v where k = 'n_riders') and fm9_no(preview_audience('guardians_campus', 'RBE'))
              and fm9_kinds() @> array['guardians_riders'] and not ('guardians_campus' = any (fm9_kinds())) and fm9_offers_match(),
            'The Operations Chief (over Transportation and Maintenance) reaches the bus riders'' families and no campus''s');
select fm9_as('learning_cao');
select t_ok(fm9_count('guardians_campus', 'RBE') = (select v::int from fm9_v where k = 'n_rbe') and fm9_count('guardians_campus', 'LMS') = (select v::int from fm9_v where k = 'n_lms')
              and fm9_count('guardians_student', (select v from fm9_v where k = 'case_kid')) > 0
              and fm9_no(preview_audience('guardians_riders'))
              and fm9_refs('guardians_campus') = array['FHS', 'LMS', 'RBE'] and fm9_offers_match(),
            'The Chief Academic Officer (over every campus and Student Services) reaches every campus''s families, not the bus riders''');
select fm9_as('student_records_director');
select t_ok(fm9_count('guardians_student', (select v from fm9_v where k = 'case_kid')) > 0
              and fm9_no(preview_audience('guardians_campus', 'RBE')) and fm9_no(preview_audience('guardians_riders'))
              and fm9_no(preview_audience('guardians_student', fm9_one($$select s.id from students s where s.status = 'enrolled'
                    and not exists (select 1 from program_cases pc where pc.student = s.id) order by s.local_id limit 1$$))),
            'The Director of Student Services reaches the family of a student with an open special program case, and no other');

-- ===================================================================== Communications: everyone, as before
select fm9_as('comm_specialist');
select t_ok(fm9_count('guardians_campus', 'LMS') = (select v::int from fm9_v where k = 'n_lms') and fm9_count('guardians_riders') = (select v::int from fm9_v where k = 'n_riders')
              and (draft_message('Lakeview book fair (demo)', 'Book fair Friday (demo).', 'guardians_campus', 'LMS') ->> 'allowed')::boolean
              and (draft_message('All riders (demo)', 'Hello (demo).', 'guardians_riders') ->> 'allowed')::boolean
              and fm9_kinds() @> array['guardians_campus', 'guardians_riders', 'guardians_class', 'guardians_student'],
            'The Communications Specialist counts and drafts to any campus''s families and every bus rider''s, as before');
select fm9_as('comm_director');
select t_ok(fm9_count('guardians_class', (select v from fm9_v where k = 'lms_class')) >= 0
              and fm9_count('guardians_class', (select v from fm9_v where k = 'rbe_class')) = (select v::int from fm9_v where k = 'n_class'),
            'and Communications counts a class''s families (Teaching and Learning now gives them the class list)');

-- The Superintendent reads everything but sends no message here, as before: the count of families (or staff) is not theirs.
select fm9_as('supt_communications');
select t_ok(fm9_no(preview_audience('guardians_campus', 'RBE')) and fm9_count('staff_department', 'maintenance') is null
              and cardinality(fm9_kinds()) = 0,
            'The Superintendent counts no family audience (they send none from this stack), and since "Limit staff too" no staff audience either');

-- ===================================================================== the phone's New message form
select fm9_as('wo_chief');
select t_ok((select array_agg(o ->> 'value' order by o ->> 'value' collate "C") from jsonb_array_elements(
               (select f -> 'options' from jsonb_array_elements(communications_app_screen('Compose') -> 'actions' -> 0 -> 'fields') f where f ->> 'name' = 'kind')) o)
              = (select array_agg(x order by x collate "C") from unnest(fm9_kinds()) x)
              and exists (select 1 from jsonb_array_elements(communications_app_screen('Compose') -> 'actions' -> 0 -> 'fields') f
                           where f ->> 'name' = 'to_guardians_riders' and f -> 'when' ->> 'is' = 'guardians_riders' and f ->> 'arg' = 'p_ref' and f ->> 'blank' = 'omit')
              and not exists (select 1 from jsonb_array_elements(communications_app_screen('Compose') -> 'actions' -> 0 -> 'fields') f where f ->> 'name' = 'to_guardians_campus'),
            'On the phone, the Operations Chief''s New message offers the same kinds as the server allows, with a route to pick, and no campus''s families');

reset role;
select t_ok(fm9_one($$select count(*) from audit_log where outcome = 'Denied' and action in ('communications.message.reach', 'communications.message.draft')
                        and detail like 'You can message families of your own campus or department.%'$$)::int >= 20,
            'Each refusal is in the audit log');
select t_ok(fm9_one($$select count(*) from email_outbox where status <> 'Skipped'$$)::int = 0
              and fm9_one($$select kind from organizations where id = current_org()$$) <> 'district',
            'On the demo district every email was logged and skipped: nothing reached anyone real');
