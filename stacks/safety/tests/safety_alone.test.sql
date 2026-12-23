-- Safety and Security by itself (0514): a repair that closes with no Work Order, and this year's paper brought in.
\i stacks/tests/alone.sql
set role authenticated;
-- ----- Before any campus is on the org chart -----
select pg_temp.in_('first@smalltown-isd.example');
select create_organization('Empty ISD', '{safety}', true);
select pg_temp.hat('Director');
select t_ok(ss_no_campus(), 'With no campus, the screens can say what to load instead of that they are closed');
select set_config('k12.org', '', false);

select pg_temp.district('safety');
select t_ok(not ss_no_campus(), 'With one, they open');
select t_ok(pg_temp.loaded('safety_campuses', '[{"campus":"Northside Elementary","railroad_within_1000_yards":"no","polling_place":"yes"}]') = 'Committed', 'What the rules need to know about a campus');
select t_ok(pg_temp.loaded('safety_doors', '[{"campus":"NES","number":"1","kind":"Exterior","location":"Front"},{"campus":"Northside Elementary","number":"2","location":"Gym"}]') = 'Committed', 'Its doors, by key or by name');
select t_ok(pg_temp.loaded('safety_doors', '[{"campus":"Southside","number":"1"}]') like 'There is no school or building called "Southside"%', 'An unknown campus is named');
select c ->> 'campus' as nes from jsonb_array_elements(ss_campuses() -> 'campuses') c \gset
select t_ok(jsonb_array_length(ss_door_weeks(:'nes') -> 'weeks') = 1, 'The list of weeks starts the week the campus did, with no missed weeks from before');

-- ----- A door that does not latch, to its end -----
select ss_report_deficiency(:'nes', 'Does not latch', 'Swings open', null, (select (d ->> 'id')::uuid from jsonb_array_elements(ss_doors(:'nes') -> 'doors') d where d ->> 'number' = '2')) ->> 'id' as rep \gset
select t_ok((select d ->> 'status' = 'Reported' and d ->> 'work_order' is null from jsonb_array_elements(ss_deficiencies() -> 'reports') d), 'A broken door is Reported, with no hidden work order');
reset role; select t_ok(not exists (select 1 from work_orders where org_id = (select id from organizations where slug = 'smalltown-isd')), 'and none was opened'); set role authenticated;
select pg_temp.in_('sam@smalltown-isd.example');
select t_ok(t_allowed(ss_mark_fixed(:'rep', 'New latch fitted by the locksmith')), 'A Specialist marks it fixed');
select t_ok(pg_temp.no(ss_recheck_deficiency(:'rep', true)) is not null, 'and may not re-check their own fix');
select pg_temp.in_('mia@smalltown-isd.example');
select t_ok(ss_recheck_deficiency(:'rep', false, 'It still sticks when it is cold') ->> 'status' = 'Reported', 'A failed re-check goes back to Reported, not to a work order');
select t_ok(t_allowed(ss_mark_fixed(:'rep', 'Closer adjusted and tested ten times')), 'It is fixed again');
select pg_temp.in_('sam@smalltown-isd.example');
select t_ok(ss_recheck_deficiency(:'rep', true) ->> 'status' = 'Closed', 'and someone else closes it');
-- one already stuck behind a work order from before
reset role; update ss_deficiencies set status = 'Repair opened', work_order = 'WO-1', rechecked_by = null, fixed_by = null, closed_reason = null where id = :'rep'; set role authenticated;
select t_ok(t_allowed(ss_mark_fixed(:'rep', 'Fixed before Work Order was turned off')), 'A report stuck behind an old work order is freed');

-- ----- Equipment -----
select t_ok(pg_temp.loaded('safety_equipment', '[{"campus":"NES","kind":"aed","location":"Front office","tag":"A-1","test_days":"30"},{"campus":"NES","kind":"Megaphone","location":"Front office"}]') = 'Committed', 'Equipment loads');
select t_ok(pg_temp.loaded('safety_equipment', '[{"campus":"NES","kind":"AED","location":"Gym lobby","tag":"a-1"}]') = 'Committed', 'and the same tag again');
select t_ok((select count(*) = 2 and bool_or(i ->> 'location' = 'Gym lobby') and bool_or(i ->> 'kind' = 'Other' and i ->> 'label' = 'Megaphone') from jsonb_array_elements(ss_equipment() #> '{campuses,0,items}') i), 'moves it; a word that is not ours is kept');

-- ----- Drills held before the campus started here -----
select to_char(greatest(_ss_year_start_, current_date - 45), 'YYYY-MM-DD') as old, to_char(current_date - 3, 'YYYY-MM-DD') as recent from (select case when current_date >= make_date(extract(year from current_date)::int, 8, 1) then make_date(extract(year from current_date)::int, 8, 1) else make_date(extract(year from current_date)::int - 1, 8, 1) end as _ss_year_start_) y \gset
select t_ok(pg_temp.loaded('safety_drills', format('[{"campus":"NES","kind":"Fire","day":"%s","minutes":"9"}]', to_char(current_date - 45, 'YYYY-MM-DD'))::jsonb) like '%within 30 days%', 'A Specialist loads no old drill');
select pg_temp.in_('mia@smalltown-isd.example');
select t_ok(pg_temp.no(ss_log_drill(null, :'nes', 'Fire', format('{"day":"%s","minutes":9}', to_char(current_date - 45, 'YYYY-MM-DD'))::jsonb)) like '%within 30 days%', 'nor does a Manager type one in');
select t_ok(pg_temp.loaded('safety_drills', format('[{"campus":"NES","kind":"fire drill","day":"%s","started_at":"09:30","minutes":"9","participants":"540","kept_at":"Safety office"},{"campus":"NES","kind":"Lockdown","day":"%s","minutes":"15"}]', :'old', :'recent')::jsonb) = 'Committed', 'A Manager loads this year''s from the district''s own records');
select t_ok(pg_temp.said('safety_drills', format('[{"campus":"NES","kind":"Fire","day":"%s","minutes":"9"}]', :'old')::jsonb) ~ 'already on file', 'once');
select t_ok(ss_drills(:'nes')::text ~ 'own records, kept at Safety office', 'and each says where it came from');
