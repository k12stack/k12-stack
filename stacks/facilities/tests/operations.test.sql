-- Facilities operations tests (from MWOS): deadlines and escalation, offline retries, preventive maintenance,
-- inspections, campus health and FCI, AI intake drafts. Run: core/tests/run.sh stacks/facilities/tests/operations.test.sql
\set MIKE '00000000-0000-0000-0000-000000000006'
\set TOM  '00000000-0000-0000-0000-000000000011'
\set CARL '00000000-0000-0000-0000-000000000007'
\set TIA  '00000000-0000-0000-0000-000000000009'
\set PAUL '00000000-0000-0000-0000-000000000010'
set role authenticated;

-- ===== Response deadlines and escalation =====
select set_config('request.jwt.claim.sub', :'MIKE', false);
select (create_work_order('Room too cold', 'AC blowing cold all day', 'RBE', null, 'Medium', 'Teacher', 'Web form', :'TOM', 'HVAC', 'Room 205')) ->> 'id' as w1 \gset
select t_ok((select due_at between created_at + interval '71 hours' and created_at + interval '73 hours' from work_orders where id = :'w1'), 'A Medium work order is due in 72 hours');
select t_ok((select sla from work_order_sla where work_order = :'w1') = 'On track', 'Its response status is On track');
do $$ begin
  perform create_work_order('x', null, 'RBE', null, 'Low', null, 'Web form', null, 'Plumbingg');
  raise exception 'FAIL - unknown category accepted';
exception when others then
  if sqlerrm like 'FAIL%' then raise; end if;
  raise notice 'ok - Categories must come from the list';
end $$;

select set_config('request.jwt.claim.sub', :'TOM', false);
select t_ok(not t_allowed(update_work_order(:'w1', null, null, null, 'Emergency')), 'A technician can''t change priority');
select set_config('request.jwt.claim.sub', :'MIKE', false);
select t_ok(t_allowed(update_work_order(:'w1', null, null, null, 'High')), 'A manager raises the priority');
select t_ok((select prev_priority = 'Medium' and due_at between now() + interval '23 hours' and now() + interval '25 hours' from work_orders where id = :'w1'), 'Raising priority resets the deadline to 24 hours from now');

select (create_work_order('Chiller VFD failed', '10-week lead time on the drive', 'RBE', null, 'High', null, 'Web form', :'TOM', 'HVAC')) ->> 'id' as w_hold \gset
select update_work_order(:'w_hold', 'On hold', null, 'Waiting on VFD');
reset role;
update work_orders set due_at = now() - interval '1 hour' where id in (:'w1', :'w_hold');
select set_config('request.jwt.claim.sub', '', false);
select (sweep_all_organizations() -> 'district') as sw \gset
select t_ok((:'sw'::jsonb ->> 'escalated')::int = 1, 'The sweep escalates overdue work');
select t_ok((select priority = 'Emergency' and prev_priority = 'High' and escalated_at is not null from work_orders where id = :'w1'), 'High past its deadline becomes Emergency');
select t_ok((select priority from work_orders where id = :'w_hold') = 'High', 'Work on hold is not escalated');
select t_ok(exists (select 1 from events where name = 'facilities.work_order.escalated' and payload ->> 'work_order' = :'w1'), 'Escalation is announced');
select t_ok(((sweep_all_organizations() -> 'district') ->> 'escalated')::int = 0, 'Escalation resets the deadline, so it doesn''t escalate again at once');
select set_config('request.jwt.claim.sub', :'MIKE', false);
do $$ begin
  perform facilities_sweep();
  raise exception 'FAIL - sweep ran for a signed-in user';
exception when others then
  if sqlerrm like 'FAIL%' then raise; end if;
  raise notice 'ok - Only the server can run the sweep';
end $$;
set role authenticated;
do $$ begin
  perform facilities_sweep();
  raise exception 'FAIL - app called the sweep';
exception when insufficient_privilege then
  raise notice 'ok - The app can''t call the sweep';
end $$;

-- ===== Offline retries don't duplicate =====
select (create_work_order('Leak under sink', null, 'RBE', null, 'High', null, 'Mobile', null, 'Plumbing', 'Restroom B', 'tablet7-0001')) ->> 'id' as w_off \gset
select create_work_order('Leak under sink', null, 'RBE', null, 'High', null, 'Mobile', null, 'Plumbing', 'Restroom B', 'tablet7-0001') as again \gset
select t_ok((:'again'::jsonb ->> 'id') = :'w_off' and (:'again'::jsonb ->> 'repeat')::boolean, 'A retried submission returns the same work order');
select t_ok((select count(*) from work_orders where client_ref = 'tablet7-0001') = 1, 'Only one work order exists');

-- ===== Preventive maintenance =====
select t_ok(t_allowed(save_asset('AHU-C3', 'AHU C-3, 20 hp', 'RBE', 64000, current_date - 2000, 20, 'Imported', 'HVAC', 'Trane', 'M-Series', 'SN123', 90, current_date + 3, 120000)), 'An asset gets a 90-day PM schedule');
reset role;
select set_config('request.jwt.claim.sub', '', false);
select t_ok(((sweep_all_organizations() -> 'district') ->> 'preventive_opened')::int = 1, 'The sweep opens PM work coming due');
select id as pm from work_orders where kind = 'Preventive' \gset
select t_ok((select priority = 'Low' and title like 'PM: AHU C-3%' and asset = t_rec('asset','AHU-C3') from work_orders where id = :'pm'), 'The PM work order is Low priority and tied to the asset');
select t_ok(((sweep_all_organizations() -> 'district') ->> 'preventive_opened')::int = 0, 'No second PM while one is open');
set role authenticated;
select set_config('request.jwt.claim.sub', :'MIKE', false);
select t_ok((select sla from work_order_sla where work_order = :'pm') = 'Not tracked', 'PM work is not counted against response deadlines');
select update_work_order(:'pm', null, :'TOM');
select set_config('request.jwt.claim.sub', :'TOM', false);
select t_ok(t_allowed(update_work_order(:'pm', 'Completed', null, 'Filters, belts, coil cleaned')), 'The technician completes the PM');
select t_ok((select next_pm = current_date + 90 and last_pm = current_date from asset_details where asset = t_rec('asset','AHU-C3')), 'Completing PM schedules the next one');
select t_ok(not t_allowed(update_work_order(:'pm', 'In progress')), 'A completed work order can''t be reopened by editing');

-- ===== Inspections =====
select t_ok(not t_allowed(save_inspection_point('fire_extinguisher', 'RBE', 'B-hall by room 204')), 'Only managers decide what gets inspected');
select set_config('request.jwt.claim.sub', :'MIKE', false);
select (save_inspection_point('fire_extinguisher', 'RBE', 'B-hall by room 204')) ->> 'id' as fe \gset
select t_ok((select state from inspections_due where point = :'fe') = 'Never inspected', 'A new point shows as never inspected');
select set_config('request.jwt.claim.sub', :'PAUL', false);
select t_ok(not t_allowed(record_inspection(:'fe', '{"fe1":"pass"}')), 'Only Facilities staff record inspections');
select set_config('request.jwt.claim.sub', :'TOM', false);
select record_inspection(:'fe', '{"fe1":"pass","fe2":"pass"}') as r \gset
select t_ok(not t_allowed(:'r'::jsonb) and (:'r'::jsonb ->> 'reason') like 'Answer pass or fail for: Safety pin%', 'Every checklist item must be answered');
do $$ begin
  perform record_inspection((select id from inspection_points limit 1), '{"fe1":"pass","zz9":"pass"}');
  raise exception 'FAIL - unknown item accepted';
exception when others then
  if sqlerrm like 'FAIL%' then raise; end if;
  raise notice 'ok - Unknown checklist items are refused';
end $$;
select t_ok((record_inspection(:'fe', '{"fe1":"pass","fe2":"pass","fe3":"pass","fe4":"pass","fe5":"pass","fe6":"pass","fe7":"All good"}')) ->> 'status' = 'Pass', 'A clean inspection passes');
select t_ok((select state from inspections_due where point = :'fe') = 'Current', 'The point is current');
select record_inspection(:'fe', '{"fe1":"pass","fe2":"fail","fe3":"pass","fe4":"pass","fe5":"pass","fe6":"pass"}', 'Gauge in red') as r \gset
select t_ok((:'r'::jsonb ->> 'status') = 'Fail' and (:'r'::jsonb ->> 'follow_up') is not null, 'A failed item fails the inspection and opens follow-up work');
select (:'r'::jsonb ->> 'follow_up') as fu \gset
select t_ok((select kind = 'Inspection follow-up' and priority = 'High' and category = 'Life safety' and detail like 'Failed: Pressure gauge%' from work_orders where id = :'fu'), 'Life-safety follow-up is High priority and lists what failed');
select t_ok((select string_agg(name, ' > ' order by depth desc) from event_trace((select trace from work_orders where id = :'fu'))) = 'facilities.inspection.failed > facilities.work_order.opened', 'The follow-up traces to the failed inspection');

-- ===== Campus health and FCI =====
select set_config('request.jwt.claim.sub', :'MIKE', false);
select save_record('location', 'LMS', 'Lakeview Middle School', '{"condition":80,"zone":"2","aliases":["Lakeview","LMS"]}');
select save_asset('CH-1', 'Chiller CH-1', 'LMS', 90000, current_date - 365, 20, 'Imported', 'HVAC', null, null, null, 180, current_date - 5, 100000);
select save_asset('B-2', 'Boiler B-2', 'LMS', 15000, current_date - 365 * 30, 20, 'Imported', 'HVAC', null, null, null, null, null, 20000);
select (create_work_order('Boilers down', null, 'LMS', null, 'Emergency', null, 'Phone', null, 'HVAC', 'Boiler room', null, 5000)) ->> 'id' as e1 \gset
select (create_work_order('Ceiling tile stained', null, 'LMS', null, 'Medium', null, 'Web form', null, 'General', 'Room 112')) ->> 'id' as m1 \gset
select (save_inspection_point('aed', 'LMS', 'Front office')) ->> 'id' as aed \gset
select set_config('request.jwt.claim.sub', :'TOM', false);
select record_inspection(:'aed', '{"aed1":"pass","aed2":"pass","aed3":"fail","aed4":"pass","aed5":"pass","aed6":"pass"}', 'Pads expired');
reset role;
update work_orders set due_at = now() - interval '1 hour' where id = :'m1';
set role authenticated;
select set_config('request.jwt.claim.sub', :'MIKE', false);
-- 80 - 10 (emergency) - 4 (high: AED follow-up) - 1.5 (medium) - 6 (failing AED) - 3 (overdue PM) - 5 (breach) = 50.5
select t_ok((select health from campus_health where key = 'LMS') = 51, 'Campus health uses the MWOS weights');
select t_ok((select open_emergency = 1 and open_high = 1 and open_medium = 1 and failing_inspections = 1 and pm_overdue = 1 and breached = 1 from campus_health where key = 'LMS'), 'Each factor clicks through to its count');
select t_ok((select fci from campus_health where key = 'LMS') = round((5000 + 20000) / 120000.0, 4), 'FCI = (open repair estimates + assets past useful life) / replacement value');
select set_config('request.jwt.claim.sub', :'TIA', false);
select t_ok((select count(*) from campus_health where key = 'LMS' and health is not null and fci is not null) = 0, 'A trustee sees no campus detail');
reset role;
select set_config('request.jwt.claim.sub', '', false);
select (sweep_all_organizations() -> 'district');
select t_ok(exists (select 1 from campus_health_history where location = t_rec('location','LMS') and taken_on = current_date), 'The sweep saves a daily health snapshot');

-- ===== AI intake: drafts only, a person decides =====
set role authenticated;
select set_config('request.jwt.claim.sub', :'MIKE', false);
select t_ok((select jsonb_path_exists(intake_context(), '$.locations[*] ? (@.key == "LMS" && @.aliases[0] == "Lakeview")')), 'Intake gets locations with their nicknames');
select set_config('request.jwt.claim.sub', :'TIA', false);
do $$ begin
  perform intake_context();
  raise exception 'FAIL - trustee used intake';
exception when others then
  if sqlerrm like 'FAIL%' then raise; end if;
  raise notice 'ok - Only staff can use intake';
end $$;

select set_config('request.jwt.claim.sub', :'MIKE', false);
select save_wo_draft('the ac is broken at lakeview room 205, it is freezing',
  '{"location_key":"LMS","title":"AC not working, room too cold","room":"Room 205","category":"HVAC","priority":"Urgent","assign_to":"00000000-0000-0000-0000-000000000006","confidence":{"location":96}}', 'test-model') as d \gset
select (:'d'::jsonb ->> 'id') as draft \gset
select t_ok((:'d'::jsonb -> 'suggestion') ? 'location_key' and not ((:'d'::jsonb -> 'suggestion') ? 'priority'), 'An invalid priority from the model is dropped');
select t_ok(not ((:'d'::jsonb -> 'suggestion') ? 'assign_to'), 'Fields the model isn''t allowed to set are dropped');
select t_ok((select count(*) from work_orders where channel = 'Voice') = 0, 'A draft is not a work order');
select save_wo_draft('broken window somewhere', '{"location_key":"XYZ","title":"Broken window"}') as d2 \gset
select t_ok((:'d2'::jsonb -> 'missing') ? 'location', 'An unknown location is reported missing, not guessed');
select set_config('request.jwt.claim.sub', :'TOM', false);
select t_ok((select count(*) from wo_drafts) = 0, 'Drafts are private to the person who spoke them');
select t_ok(not t_allowed(confirm_wo_draft(:'draft')), 'Only the author confirms a draft');
select set_config('request.jwt.claim.sub', :'MIKE', false);
select t_ok(not t_allowed(confirm_wo_draft((:'d2'::jsonb ->> 'id')::uuid)), 'A draft without a location can''t become a work order');
select confirm_wo_draft(:'draft', '{"priority":"High"}', 'voice-0001') as c \gset
select t_ok(t_allowed(:'c'::jsonb), 'The person confirms with an edit');
select t_ok((select channel = 'Voice' and priority = 'High' and category = 'HVAC' and room = 'Room 205' and location = t_rec('location','LMS') from work_orders where id = :'c'::jsonb ->> 'id'), 'The work order carries the confirmed fields');
select t_ok((select changed_fields = '{priority}' from wo_drafts where id = :'draft'), 'What the person changed is recorded to measure AI accuracy');
select t_ok(not t_allowed(confirm_wo_draft(:'draft')), 'A draft is confirmed once');

reset role;
update settings set value = '2' where key = 'intake_drafts_per_hour';
set role authenticated;
select set_config('request.jwt.claim.sub', :'TOM', false);
select save_wo_draft('a', '{}'); select save_wo_draft('b', '{}');
select t_ok(not t_allowed(save_wo_draft('c', '{}')), 'Intake drafts are rate-limited per person');
