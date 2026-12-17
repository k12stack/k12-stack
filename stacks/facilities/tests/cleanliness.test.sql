-- Cleanliness inspections (0255): five levels, a level for each area on a campus walk, supervisors and above only,
-- follow-up work, and the numbers behind "how clean are my schools".
-- Run: core/tests/run.sh stacks/facilities/tests/cleanliness.test.sql
\set SAM  '00000000-0000-0000-0000-000000000002'
\set OWEN '00000000-0000-0000-0000-000000000004'
\set DANA '00000000-0000-0000-0000-000000000005'
\set MIKE '00000000-0000-0000-0000-000000000006'
\set CARL '00000000-0000-0000-0000-000000000007'
\set PAUL '00000000-0000-0000-0000-000000000010'
\set TOM  '00000000-0000-0000-0000-000000000011'
\set AVA  '00000000-0000-0000-0000-000000000001'

-- ===== The district's starting choices =====
select t_ok((select jsonb_array_length(value) from settings where key = 'cleanliness_levels') = 5
        and (select jsonb_array_length(value) from settings where key = 'cleanliness_level_meanings') = 5,
  'A district starts with five levels and what each looks like');
select t_ok((select value ->> 'Restrooms' from settings where key = 'cleanliness_areas') = '2'
        and (select value ->> 'Classrooms' from settings where key = 'cleanliness_areas') = '3',
  'Restrooms start at a target of 2 and classrooms at 3');
select t_ok((select count(*) from settings where key like 'cleanliness%' and category = 'Facilities' and owner = 'department:facilities' and basis <> '') = 5,
  'All five choices are Facilities settings with the reason behind each');
select t_ok((select count(*) from authority_rules where action in ('facilities.cleanliness.view', 'facilities.cleanliness.inspect') and role_min = 'Manager' and department is null) = 2,
  'Seeing and recording both start at the Manager base, where supervisors sit');

set role authenticated;

-- ===== Who may record =====
select set_config('request.jwt.claim.sub', :'TOM', false);
select t_ok(not t_allowed(record_cleanliness_inspection('RBE', '[{"area":"Restrooms","level":2}]')), 'A technician can''t record a cleanliness inspection');
select t_ok(not t_allowed(cleanliness_scorecard()) and not t_allowed(cleanliness_walks()), 'A technician can''t read them either');
select set_config('request.jwt.claim.sub', :'CARL', false);
select t_ok(not t_allowed(cleanliness_scorecard()), 'Nor can a clerk');
select set_config('request.jwt.claim.sub', :'PAUL', false);
select t_ok(not t_allowed(record_cleanliness_inspection('RBE', '[{"area":"Restrooms","level":2}]')) and not t_allowed(cleanliness_scorecard()),
  'A manager in another department can''t record or read');
select set_config('request.jwt.claim.sub', :'AVA', false);
select t_ok(not t_allowed(cleanliness_scorecard()), 'The System Architect doesn''t read district inspections');

-- ===== A supervisor records a walk =====
select set_config('request.jwt.claim.sub', :'MIKE', false);
select t_ok(t_allowed(cleanliness_scorecard()), 'A Maintenance manager reads the scorecard');
select t_ok((cleanliness_scorecard() ->> 'can_inspect')::boolean and not (cleanliness_scorecard() ->> 'can_setup')::boolean,
  'A manager may inspect; the levels and areas belong to the director');
select t_ok(jsonb_array_length(cleanliness_scorecard() -> 'levels') = 5 and cleanliness_scorecard() #>> '{levels,0,name}' = 'Orderly spotlessness'
        and cleanliness_scorecard() #>> '{levels,4,name}' = 'Unkempt neglect', 'The form offers the five levels, cleanest first');
select t_ok(jsonb_array_length(cleanliness_scorecard() -> 'areas') = 10, 'And the district''s ten areas');

select t_ok(not t_allowed(record_cleanliness_inspection('NOPE', '[{"area":"Restrooms","level":2}]')), 'The campus must be one of the district''s locations');
select t_ok(not t_allowed(record_cleanliness_inspection('RBE', '[]')), 'At least one area is rated');
select t_ok(not t_allowed(record_cleanliness_inspection('RBE', '[{"area":"Boiler room","level":2}]')), 'An area must be on the district''s list');
select t_ok(not t_allowed(record_cleanliness_inspection('RBE', '[{"area":"Restrooms","level":6}]'))
        and not t_allowed(record_cleanliness_inspection('RBE', '[{"area":"Restrooms"}]')), 'A level is 1 to 5');
select t_ok(not t_allowed(record_cleanliness_inspection('RBE', '[{"area":"Restrooms","level":2},{"area":"Restrooms","level":3}]')),
  'An area rated twice needs a place for each');
select t_ok(not t_allowed(record_cleanliness_inspection('RBE', '[{"area":"Restrooms","level":2}]', current_date + 2)), 'A walk can''t be dated in the future');

select record_cleanliness_inspection('RBE', '[{"area":"Classrooms","level":3},{"area":"Hallways and stairs","level":2},
  {"area":"Restrooms","level":2,"place":"First floor"},{"area":"Restrooms","level":3,"place":"Second floor","note":"Soap empty"}]',
  current_date - 40, 'October walk', 'phone-1') as w1 \gset
select t_ok(t_allowed(:'w1'::jsonb) and (:'w1'::jsonb ->> 'rated')::int = 4 and (:'w1'::jsonb ->> 'at_target')::int = 3
        and (:'w1'::jsonb ->> 'average')::numeric = 2.5, 'A walk is saved with its average and how many areas met their target');
select t_ok(:'w1'::jsonb ->> 'follow_up' is null, 'Nothing at level 4 or worse opens no work order');
select record_cleanliness_inspection('RBE', '[{"area":"Classrooms","level":1}]', current_date - 40, null, 'phone-1') as again \gset
select t_ok((:'again'::jsonb ->> 'id') = (:'w1'::jsonb ->> 'id') and (:'again'::jsonb ->> 'repeat')::boolean, 'A retried submission from a phone is the same inspection');
reset role;
select t_ok((select count(*) from cleanliness_inspections) = 1 and (select count(*) from cleanliness_ratings) = 4, 'One inspection and four ratings exist');
select t_ok((select target from cleanliness_ratings where area = 'Restrooms' limit 1) = 2 and (select target from cleanliness_ratings where area = 'Classrooms') = 3,
  'Each rating keeps the target that stood that day');
select t_ok(exists (select 1 from events where name = 'facilities.cleanliness.inspected' and payload ->> 'inspection' = (:'w1'::jsonb ->> 'id')), 'The walk is announced');
select t_ok(exists (select 1 from audit_log where action = 'facilities.cleanliness.inspect' and outcome = 'Allowed')
        and exists (select 1 from audit_log where action = 'facilities.cleanliness.inspect' and outcome = 'Denied'), 'Allowed and refused attempts are both in the audit log');
set role authenticated;

-- ===== Follow-up work =====
select record_cleanliness_inspection('RBE', '[{"area":"Classrooms","level":3},{"area":"Restrooms","level":4,"place":"Gym","note":"Floor sticky"},
  {"area":"Cafeteria and kitchen","level":3}]', current_date - 3) as w2 \gset
select t_ok(:'w2'::jsonb ->> 'follow_up' is not null, 'An area at level 4 opens follow-up work');
select (:'w2'::jsonb ->> 'follow_up') as wo2 \gset
select t_ok((select kind = 'Inspection follow-up' and category = 'Custodial' and priority = 'Medium' and detail like '%Restrooms (Gym): level 4, Moderate dinginess. Floor sticky%'
               and detail not like '%Classrooms%' from work_orders where id = :'wo2'),
  'It is a Medium custodial work order that lists only the areas at level 4 or worse');
reset role;
select t_ok((select caused_by = (select trace from cleanliness_inspections where id = (:'w2'::jsonb ->> 'id')::uuid) from events
              where id = (select trace from work_orders where id = :'wo2')), 'The work order traces back to the inspection');
set role authenticated;
select record_cleanliness_inspection('WH-MAIN', '[{"area":"Offices","level":5},{"area":"Restrooms","level":4}]') as w3 \gset
select t_ok((select priority = 'High' from work_orders where id = (:'w3'::jsonb ->> 'follow_up')), 'Level 5 makes it High');
select t_ok((select count(*) from work_orders where client_ref like 'cleanliness:%') = 2, 'One work order a walk, however many areas are low');

-- ===== The numbers =====
select cleanliness_scorecard() as sc \gset
select t_ok((select count(*) from jsonb_array_elements(:'sc'::jsonb -> 'campuses') c where c ->> 'key' = 'RBE' and (c ->> 'walks')::int = 2
               and (c ->> 'average')::numeric = 3.33 and (c ->> 'prior_average')::numeric = 2.5 and (c ->> 'met')::int = 1 and (c ->> 'rated')::int = 3
               and c ->> 'tone' = 'bad' and c #>> '{worst,area}' = 'Restrooms' and not (c ->> 'due')::boolean and c ->> 'level_name' = 'Casual inattention') = 1,
  'A campus shows its latest walk, the one before, its lowest area and whether it is due');
select t_ok((select (c ->> 'average')::numeric = 4.5 from jsonb_array_elements(:'sc'::jsonb -> 'campuses') c where c ->> 'key' = 'WH-MAIN'),
  'A building that isn''t a campus shows once it has been inspected');
select t_ok((:'sc'::jsonb -> 'campuses' -> 0 ->> 'key') = 'WH-MAIN', 'The lowest comes first');
select t_ok((select (a ->> 'average')::numeric = 4 and (a ->> 'target')::int = 2 and (a ->> 'rated')::int = 2 and (a ->> 'met')::int = 0
               from jsonb_array_elements(:'sc'::jsonb -> 'by_area') a where a ->> 'area' = 'Restrooms'), 'Each kind of area is averaged across the latest walks');
select t_ok(jsonb_array_length(:'sc'::jsonb -> 'months') = 6 and jsonb_array_length(:'sc'::jsonb -> 'trend') >= 2, 'Six months of trend, a row for each campus and month');
select t_ok((:'sc'::jsonb #>> '{district,walked}')::int = 2, 'The district line counts the buildings inspected');

select t_ok(jsonb_array_length(cleanliness_walks() -> 'walks') = 3, 'Every inspection can be opened');
select t_ok(jsonb_array_length(cleanliness_walks((select id from records where kind = 'location' and key = 'RBE')) -> 'walks') = 2, 'By campus');
select t_ok(jsonb_array_length(cleanliness_walks(null, to_char(current_date - 40, 'YYYY-MM')) -> 'walks') >= 1, 'By month');
select t_ok((select count(*) = 3 and bool_and(jsonb_array_length(w -> 'ratings') >= 1 and not exists (select 1 from jsonb_array_elements(w -> 'ratings') r where r ->> 'area' <> 'Restrooms'))
               from jsonb_array_elements(cleanliness_walks(null, null, 'Restrooms') -> 'walks') w), 'By area, showing only that area''s ratings');
select t_ok((cleanliness_walks(null, null, null, (:'w2'::jsonb ->> 'id')::uuid) #>> '{walks,0,inspector}') = 'Mike Lowe'
        and (cleanliness_walks(null, null, null, (:'w2'::jsonb ->> 'id')::uuid) #>> '{walks,0,follow_up}') = :'wo2', 'One inspection opens with who walked it and its work order');

-- ===== The chief, the director and the superintendent =====
select set_config('request.jwt.claim.sub', :'OWEN', false);
select t_ok(t_allowed(cleanliness_scorecard()) and (cleanliness_scorecard() ->> 'can_setup')::boolean, 'The chief over Maintenance reads, and may change the levels and areas');
select set_config('request.jwt.claim.sub', :'SAM', false);
select t_ok(not t_allowed(cleanliness_scorecard()), 'Where something could be changed, the superintendent is not a Maintenance supervisor');
begin read only;
select t_ok(t_allowed(cleanliness_scorecard()) and not (cleanliness_scorecard() ->> 'can_inspect')::boolean and jsonb_array_length(cleanliness_walks() -> 'walks') = 3,
  'Reading only, the superintendent sees every inspection and can''t record one');
commit;
select t_ok(not t_allowed(record_cleanliness_inspection('RBE', '[{"area":"Restrooms","level":2}]')), 'The superintendent can''t record an inspection');

-- ===== The district renames levels and changes its areas =====
select set_config('request.jwt.claim.sub', :'MIKE', false);
select t_ok(not t_allowed(set_setting('cleanliness_followup_level', '5')), 'A manager can''t change the settings');
select set_config('request.jwt.claim.sub', :'DANA', false);
select t_ok(t_allowed(set_setting('cleanliness_levels', '["Spotless", "Tidy", "", "Dingy"]')), 'The director renames the levels');
select t_ok(cleanliness_scorecard() #>> '{levels,0,name}' = 'Spotless' and cleanliness_scorecard() #>> '{levels,2,name}' = 'Casual inattention'
        and cleanliness_scorecard() #>> '{levels,4,name}' = 'Unkempt neglect' and jsonb_array_length(cleanliness_scorecard() -> 'levels') = 5,
  'There are still five: a blank or missing name keeps the standard one');
select t_ok(t_allowed(set_setting('cleanliness_areas', '{"Restrooms": 1, "Band hall": 9, "Classrooms": "clean"}')), 'The director sets the district''s own areas');
select t_ok(cleanliness_scorecard() -> 'areas' = '[{"area": "Band hall", "target": 5}, {"area": "Classrooms", "target": 3}, {"area": "Restrooms", "target": 1}]'::jsonb,
  'A target outside 1 to 5 is held to the scale');
select t_ok(not t_allowed(record_cleanliness_inspection('RBE', '[{"area":"Library","level":2}]')), 'An area taken off the list can''t be rated');
select t_ok(t_allowed(set_setting('cleanliness_followup_level', '0')), 'Follow-up work can be turned off');
select record_cleanliness_inspection('RBE', '[{"area":"Band hall","level":5},{"area":"Restrooms","level":2}]') as w4 \gset
select t_ok(t_allowed(:'w4'::jsonb) and :'w4'::jsonb ->> 'follow_up' is null and (:'w4'::jsonb ->> 'at_target')::int = 1, 'With it off, a low area opens nothing');
reset role;
select t_ok((select count(*) from cleanliness_ratings where area = 'Restrooms' and target = 2) = 4 and (select count(*) from cleanliness_ratings where area = 'Restrooms' and target = 1) = 1,
  'Earlier ratings keep the target they were judged against');
set role authenticated;

-- ===== To-dos and dashboard numbers =====
select set_config('request.jwt.claim.sub', :'MIKE', false);
reset role;
update records set data = data || '{"zone": "1"}' where kind = 'location' and key = 'RBE';
set role authenticated;
select t_ok(not exists (select 1 from jsonb_array_elements(my_work() -> 'items') x where x ->> 'source' = 'facilities.cleanliness'), 'A campus inspected today is not due');
reset role;
update cleanliness_inspections set day = day - 60;
set role authenticated;
select t_ok((select count(*) from jsonb_array_elements(my_work() -> 'items') x where x ->> 'title' = 'Inspect Riverbend Elementary for cleanliness'
               and x ->> 'link' = '#/work_orders/cleanliness' and (x ->> 'due')::date < current_date) = 1,
  'A campus past its interval is a to-do for a supervisor');
select t_ok((select count(*) from jsonb_array_elements(my_work() -> 'items') x where x ->> 'source' = 'facilities.cleanliness') = 2,
  'So is any other building the district has inspected before');
select set_config('request.jwt.claim.sub', :'TOM', false);
select t_ok(not exists (select 1 from jsonb_array_elements(my_work() -> 'items') x where x ->> 'source' = 'facilities.cleanliness'), 'It is not a to-do for a technician');
select t_ok(not exists (select 1 from jsonb_array_elements(my_measures() -> 'items') x where x ->> 'id' like 'facilities.cleanliness:%'), 'Nor is cleanliness among a technician''s numbers');
select set_config('request.jwt.claim.sub', :'DANA', false);
select t_ok((select count(*) from jsonb_array_elements(my_measures() -> 'items') x where x ->> 'id' like 'facilities.cleanliness:%' and not (x ->> 'shown')::boolean
               and x ->> 'link' = '#/work_orders/cleanliness') = 2,
  'A director can add the two cleanliness numbers to their dashboard; nobody''s dashboard changes until they do');

-- ===== "How clean are our campuses" =====
select set_config('request.jwt.claim.sub', :'MIKE', false);
select answer_step('facilities.cleanliness', 'answer', '{"facts":{}}') -> 'answer' as ans \gset
select t_ok(:'ans'::jsonb ->> 'say' like 'On their latest cleanliness inspections the campuses average level %. Level 1 is the cleanest and 5 the worst. The lowest is Central warehouse at 4.5, %. 2 buildings are due an inspection.'
        and :'ans'::jsonb ->> 'link' = '#/work_orders/cleanliness' and jsonb_array_length(:'ans'::jsonb -> 'rows') = 2,
  'A supervisor who asks hears the levels, the lowest building and what is due');
select set_config('request.jwt.claim.sub', :'TOM', false);
select t_ok((answer_step('facilities.cleanliness', 'answer', '{"facts":{}}') -> 'answer' ->> 'say') not like '%cleanliness inspections%',
  'A technician still hears the pass or fail walkthrough answer, never the levels');
reset role;
delete from cleanliness_inspections;
set role authenticated;
select set_config('request.jwt.claim.sub', :'MIKE', false);
select t_ok((answer_step('facilities.cleanliness', 'answer', '{"facts":{}}') -> 'answer' ->> 'link') <> '#/work_orders/cleanliness',
  'A district with no cleanliness inspections hears the walkthrough answer, as before');
select t_ok(not exists (select 1 from jsonb_array_elements(my_work() -> 'items') x where x ->> 'source' = 'facilities.cleanliness'), 'And gets no to-dos until it records its first');
