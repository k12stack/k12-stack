-- Transfer requests and teams (0374), as the demo's own people: a family asks and answers, Student Services decides, the
-- student moves only after the yes, and a coach sees a checklist and nothing more.
\i supabase/seed/demo.sql
\i supabase/seed/demo_campus.sql
\i supabase/seed/demo_students.sql
\i supabase/seed/demo_learning.sql
\i supabase/seed/demo_sis.sql
\i supabase/seed/demo_rentals_transfers.sql

select set_config('k12.sis_key', coalesce(nullif(current_setting('k12.sis_key', true), ''), repeat('k', 40)), false);
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
insert into auth.users (id, is_anonymous) select md5('ta' || key)::uuid, true from demo_personas where person is not null;
insert into demo_sessions (auth_user_id, persona) select md5('ta' || key)::uuid, key from demo_personas where person is not null;
create function ta_as(p text) returns void language sql as $$ select set_config('request.jwt.claim.sub', md5('ta' || p)::uuid::text, false) $$;
create function ta_text(p_sql text) returns text language plpgsql security definer as $$ declare n text; begin execute p_sql into n; return n; end $$;
create function ta_loc(p text) returns uuid language sql security definer as $$ select id from records where kind = 'location' and key = p $$;
-- Three adults who can sign in: both of Mia Rivera's, and Hugo Wright's
insert into auth.users (id) select md5('ta-' || k)::uuid from unnest(array['maria', 'daniel', 'nina']) k;
insert into org_members (auth_user_id, org_id) select md5('ta-' || k)::uuid, 'a0000000-0000-0000-0000-000000000001' from unnest(array['maria', 'daniel', 'nina']) k;
insert into user_org (auth_user_id, org_id) select md5('ta-' || k)::uuid, 'a0000000-0000-0000-0000-000000000001' from unnest(array['maria', 'daniel', 'nina']) k on conflict do nothing;
update guardians set auth_user_id = md5('ta-maria')::uuid where id = 'd6000000-0000-0000-0000-000000000001';
update guardians set auth_user_id = md5('ta-daniel')::uuid where id = 'd6000000-0000-0000-0000-000000000002';
update guardians set auth_user_id = md5('ta-nina')::uuid where id = 'd6100000-0000-0000-0000-000000000089';
create function ta_fam(p text) returns void language sql as $$ select set_config('request.jwt.claim.sub', md5('ta-' || p)::uuid::text, false) $$;
grant execute on function ta_as(text), ta_text(text), ta_loc(text), ta_fam(text) to authenticated;
\set MIA 'd5000000-0000-0000-0000-000000000001'
\set HUGO 'd5100000-0000-0000-0000-000000000089'
\set NEXT 'da000000-0000-0000-0000-000000000002'
\set NOW 'da000000-0000-0000-0000-000000000001'
select count(*) as reqs from transfer_requests \gset
select count(*) as players from athletic_rosters \gset
\i supabase/seed/demo_rentals_transfers.sql
select t_ok((select count(*) from transfer_requests) = :reqs and :reqs = 4 and (select count(*) from athletic_rosters) = :players and :players = 16, 'The demo has four requests and two rosters, and loading it again adds none');
select t_ok((select bool_and(reason_enc is not null and position('house' in encode(reason_enc, 'escape')) = 0) from transfer_requests), 'What families wrote is stored encrypted');
set role authenticated;

-- ===================================================================== the family asks
select ta_fam('maria');
select t_ok((my_transfers() ->> 'open')::boolean and my_transfers() ->> 'rules' like 'Demo rules%' and jsonb_array_length(my_transfers() -> 'students') = 2, 'A parent sees the district''s own rules and their two children');
select t_ok(jsonb_array_length(my_transfers() -> 'requests') = 0 and my_transfers()::text not like '%seats%', 'and no other family''s request, and no seat counts');
select t_ok(not t_allowed(ask_transfer(:'HUGO', ta_loc('CCE'), :'NEXT', 'x')), 'Nobody asks for someone else''s child');
select t_ok(not t_allowed(ask_transfer(:'MIA', ta_loc('RBE'), :'NEXT', 'x')), 'The campus they are at is not a transfer');
select t_ok(not t_allowed(ask_transfer(:'MIA', ta_loc('WH-MAIN'), :'NEXT', 'x')), 'nor is a warehouse');
select t_ok(not t_allowed(ask_transfer(:'MIA', ta_loc('CCE'), :'NEXT', ' ')), 'A reason is needed');
select ask_transfer(:'MIA', ta_loc('CCE'), :'NOW', 'A private family matter') ->> 'id' as req \gset
select t_ok(:'req' <> '' and my_transfers() -> 'requests' -> 0 ->> 'status' = 'Asked', 'The request is sent');
select t_ok(not t_allowed(ask_transfer(:'MIA', ta_loc('LMS'), :'NOW', 'again')), 'One request at a time');
select t_ok(not t_allowed(transfers_overview()) and not t_allowed(transfer_detail(:'req')), 'A parent does not read the office''s list');
select ta_fam('daniel');
select t_ok(jsonb_array_length(my_transfers() -> 'requests') = 0, 'The other parent is not shown it: it could say where a child is going');
select t_ok(ta_text('select campus::text from students where id = ''d5000000-0000-0000-0000-000000000001''') = ta_loc('RBE')::text, 'Asking moves nobody');

-- ===================================================================== the office reads and decides
select ta_as('campus_teacher');
select t_ok(not t_allowed(transfers_overview()), 'A teacher sees no transfers');
select ta_as('student_records_principal');
select t_ok((select count(*) from jsonb_array_elements(transfers_overview() -> 'requests') r where r ->> 'id' = :'req') = 1, 'The campus the student is leaving sees the request');
select t_ok(transfers_overview()::text not like '%private family matter%', 'without the reason');
select t_ok(not t_allowed(transfer_detail(:'req')), 'A principal who covers one of the two campuses does not open the reason');
select t_ok(not t_allowed(decide_transfer(:'req', true, 'ok', current_date + 10)), 'and does not decide it');
select t_ok(not t_allowed(save_transfer_seats(ta_loc('CCE'), :'NOW', '3', 2)) and t_allowed(save_transfer_seats(ta_loc('RBE'), :'NOW', '3', 2)), 'A campus sets its own seats and no other''s');
select ta_as('student_records_director');
select t_ok((select r ->> 'can_decide' = 'true' and (r -> 'room' ->> 'left')::int = 0 from jsonb_array_elements(transfers_overview() -> 'requests') r where r ->> 'id' = :'req'), 'Student Services can decide it, and sees that the one seat entered is promised');
select t_ok(t_allowed(save_transfer_seats(ta_loc('CCE'), :'NOW', '3', 2)), 'The seats are entered');
select t_ok(t_allowed(import_rows('transfer_seats', '[{"location_key": "CCE", "school_year": "2026-27", "grade": "3", "seats": "4"}]', true)), 'or loaded from a sheet');
select transfer_detail(:'req') as d \gset
select t_ok(:'d'::jsonb ->> 'reason' = 'A private family matter' and (:'d'::jsonb -> 'room' ->> 'left')::int = 3, 'The reason opens for the person who decides, with the seats left');
select t_ok((:'d'::jsonb ->> 'check_orders')::boolean, 'and says a court order is on file to read first');
select t_ok(ta_text(format('select count(*) from sensitive_access_log where student = %L and field = ''transfer_requests.reason_enc''', :'MIA'))::int = 1, 'The opening is logged');
select t_ok(not t_allowed(decide_transfer(:'req', true, '', current_date + 1)), 'A decision needs a reason');
select t_ok(not t_allowed(decide_transfer(:'req', true, 'There is a seat.', date '2030-01-01')), 'and a first day in that school year');
select t_ok(t_allowed(decide_transfer(:'req', true, 'There is a seat.', current_date, 'Counselor told')), 'Offered');
select t_ok(not t_allowed(decide_transfer(:'req', false, 'No', null)), 'It is decided once');
select t_ok(ta_text('select campus::text from students where id = ''d5000000-0000-0000-0000-000000000001''') = ta_loc('RBE')::text, 'An offer moves nobody');
select t_ok(ta_text('select body || subject from email_outbox where kind = ''family:transfer'' limit 1') !~ 'Mia|Cypress|Riverbend', 'The email to the parent names no student and no campus');

-- ===================================================================== the family answers
select ta_fam('daniel');
select t_ok(not t_allowed(answer_transfer(:'req', true)), 'Only the adult who asked answers');
select ta_fam('maria');
select t_ok(my_transfers() -> 'requests' -> 0 ->> 'decision' = 'There is a seat.' and my_transfers()::text not like '%Counselor told%', 'The parent reads the reason, and never the office''s note');
select ta_text('select count(*) from class_enrollments where student = ''d5000000-0000-0000-0000-000000000001'' and ends_on is null') as open_before \gset
select t_ok(answer_transfer(:'req', true) ->> 'status' = 'Moved', 'She says yes and the student moves');
select t_ok(ta_text('select campus::text from students where id = ''d5000000-0000-0000-0000-000000000001''') = ta_loc('CCE')::text, 'The enrollment is at the new campus');
select t_ok(:open_before > 0 and ta_text('select count(*) from class_enrollments e join classes c on c.id = e.class where e.student = ''d5000000-0000-0000-0000-000000000001'' and c.campus = ta_loc(''RBE'') and (e.ends_on is null or e.ends_on >= current_date)') = '0', 'and the classes at the old campus are closed');
select t_ok(not t_allowed(answer_transfer(:'req', false)), 'It is answered once');

-- a later first day waits for the day
select ta_fam('nina');
select my_transfers() -> 'requests' -> 0 ->> 'id' as hreq \gset
select t_ok(answer_transfer(:'hreq', true) ->> 'status' = 'Accepted' and ta_text('select campus::text from students where id = ''d5100000-0000-0000-0000-000000000089''') = ta_loc('RBE')::text, 'A yes to a later day waits for that day');
reset role;
update transfer_requests set starts_on = current_date where id = :'hreq';
select transfer_sweep() as swept \gset
select t_ok(:swept = 1 and (select campus from students where id = :'HUGO') = ta_loc('CCE'), 'and the hourly check moves the student when it comes');
select t_ok(transfer_sweep() = 0, 'once');
set role authenticated;

-- nobody decides for their own child
reset role;
select id as own from transfer_requests where student = 'd5100000-0000-0000-0000-000000000082' \gset
create function ta_parent(p_on boolean) returns void language sql security definer as $$
  update guardians set email = case when p_on then (select email from people where id = 'd0000000-0000-0000-0000-000000000041') else 'family82@demo.example' end where id = 'd6100000-0000-0000-0000-000000000082' $$;
update people set email = coalesce(email, 'director41@demo.example') where id = 'd0000000-0000-0000-0000-000000000041';
grant execute on function ta_parent(boolean) to authenticated;
select ta_parent(true);
set role authenticated;
select ta_as('student_records_director');
select t_ok(not t_allowed(decide_transfer(:'own', true, 'A seat for my own child', date '2027-08-12')), 'A director who is the student''s own parent can''t decide it');
select ta_parent(false);
reset role;
set role authenticated;

-- a paper request, and the switch
select ta_as('student_records_office');
select enter_transfer('d5100000-0000-0000-0000-000000000091', ta_loc('CCE'), :'NEXT', 'Paper form') ->> 'id' as preq \gset
select t_ok(:'preq' <> '' and transfer_detail(:'preq') ->> 'reason' = 'Paper form', 'The campus office enters a paper request, and can read what it typed');
select t_ok(not t_allowed(decide_transfer(:'preq', false, 'No', null)), 'and does not decide it');
select ta_as('student_records_director');
select t_ok(t_allowed(decide_transfer(:'preq', true, 'There is a seat.', date '2027-08-12')), 'Student Services offers a place for next year');
select t_ok(not t_allowed(answer_transfer(:'preq', false)), 'An answer given on paper needs how it was given');
select t_ok(answer_transfer(:'preq', false, 'Signed form, December 20') ->> 'status' = 'Declined', 'and is recorded with it');
reset role;
update settings set value = '""' where key = 'transfer_rules_text';
set role authenticated;
select ta_fam('maria');
select t_ok(not (my_transfers() ->> 'open')::boolean and not t_allowed(ask_transfer('d5000000-0000-0000-0000-000000000002', ta_loc('CCE'), :'NEXT', 'x')), 'With no rules written, families can''t ask online');

-- ===================================================================== teams
select ta_as('campus_teacher');
select athletics_overview() as o \gset
select t_ok(t_allowed(:'o'::jsonb) and jsonb_array_length(:'o'::jsonb -> 'teams') = 1 and not (:'o'::jsonb ->> 'can_manage')::boolean, 'A coach sees their own team and no other');
select :'o'::jsonb -> 'teams' -> 0 ->> 'id' as team \gset
select athletic_team(:'team') as c \gset
select t_ok(jsonb_array_length(:'c'::jsonb -> 'roster') = 7 and :'c'::text !~ '"dated"|"ends"' and jsonb_array_length(:'c'::jsonb -> 'students') = 0, 'with a checklist, no dates and no list of other students; the student who moved is off the team');
select t_ok((select count(*) from jsonb_array_elements(:'c'::jsonb -> 'roster') r, jsonb_array_elements(r -> 'items') i where i ->> 'item' = 'physical' and i ->> 'state' = 'Expired') = 1
        and (select count(*) from jsonb_array_elements(:'c'::jsonb -> 'roster') r, jsonb_array_elements(r -> 'items') i where i ->> 'item' = 'physical' and i ->> 'state' = 'Missing') >= 2, 'Expired and missing physicals are said in words');
select t_ok((select bool_and(r ->> 'grades' in ('Yes', 'No', 'Not known')) from jsonb_array_elements(:'c'::jsonb -> 'roster') r), 'The grades check is yes, no or not known');
select t_ok(not t_allowed(record_athletic_item((:'c'::jsonb -> 'roster' -> 0 ->> 'student')::uuid, 'physical', current_date)) and not t_allowed(set_team_player(:'team', :'MIA', true)), 'A coach records nothing and changes no roster');
select ta_text('select id from athletic_teams where name = ''Founders varsity track''') as other \gset
select t_ok(not t_allowed(athletic_team(:'other')), 'and opens no other team');
select ta_as('campus_counselor');
select t_ok(not t_allowed(athletics_overview()), 'A counselor who coaches nothing gets no teams');
select ta_as('student_records_principal');
select t_ok(not t_allowed(athletic_team(:'other')) and (athletic_team(:'team') ->> 'can_manage')::boolean, 'A principal manages teams at their own campus only');
select t_ok(athletic_team(:'team')::text ~ '"dated"' and athletic_team(:'team')::text ~ '"ends"', 'and sees the date of a physical and the day it runs out');
select r ->> 'student' as kid from jsonb_array_elements(athletic_team(:'team') -> 'roster') r, jsonb_array_elements(r -> 'items') i where i ->> 'item' = 'physical' and i ->> 'state' = 'Missing' limit 1 \gset
select t_ok(not t_allowed(record_athletic_item(:'kid', 'physical', current_date + 1)) and not t_allowed(record_athletic_item(:'kid', 'xray', current_date)), 'No future date and nothing off the list');
select t_ok(t_allowed(record_athletic_item(:'kid', 'physical', current_date)), 'A physical is recorded by its date');
select t_ok((select i ->> 'state' = 'On file' from jsonb_array_elements(athletic_team(:'team') -> 'roster') r, jsonb_array_elements(r -> 'items') i where r ->> 'student' = :'kid' and i ->> 'item' = 'physical'), 'and shows as on file');
select t_ok(not t_allowed(save_athletic_form(null, 'Travel card')), 'The list of forms is the district''s, not one campus''s');
select t_ok(t_allowed(set_team_coach(:'team', 'd2000000-0000-0000-0000-000000000002', true)), 'The counselor is named a coach');
select ta_as('campus_counselor');
select t_ok(jsonb_array_length(athletics_overview() -> 'teams') = 1, 'and sees that team');
select ta_as('student_records_principal');
select t_ok(t_allowed(set_team_coach(:'team', 'd2000000-0000-0000-0000-000000000002', false)), 'Taken off the team');
select ta_as('campus_counselor');
select t_ok(not t_allowed(athletics_overview()), 'they see none again');
select ta_as('student_records_director');
select t_ok(t_allowed(save_athletic_form(null, 'Travel card', 0)) and jsonb_array_length(athletics_overview() -> 'teams') = 2, 'Student Services adds a form and sees every team');
-- 0785: the screens can rename and close a team, and change or retire a form
select t ->> 'id' as cteam, t ->> 'campus_id' as cc, t ->> 'year_id' as cy, t ->> 'sport' as cs from jsonb_array_elements(athletics_overview() -> 'teams') t limit 1 \gset
select t_ok(t_allowed(save_athletic_team(:'cteam', :'cc', :'cy', :'cs', 'Renamed team', 'Closed')), 'A team is renamed and closed');
select t_ok(exists (select 1 from jsonb_array_elements(athletics_overview() -> 'teams') t where t ->> 'name' = 'Renamed team' and t ->> 'status' = 'Closed'), 'and stays on the list as closed');
select t_ok(t_allowed(save_athletic_form('travel_card', 'Travel form', 30, false)), 'A form is renamed and no longer asked for');
select t_ok((select count(*) from jsonb_array_elements(athletics_overview() -> 'forms') f where f ->> 'key' = 'travel_card' and f ->> 'label' = 'Travel form' and f ->> 'active' = 'false') = 1
  and athletic_team(:'cteam')::text not like '%Travel form%', 'It stays on the district''s list and comes off the checklists');
reset role;
select t_ok((select count(*) from information_schema.columns where table_name = 'athletic_on_file') = 6, 'A physical has no column for a finding');
select t_ok(true, 'Transfers and teams: done');
