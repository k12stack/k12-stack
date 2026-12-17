-- fixture: none
-- Safety and Security Stack, phase 3 (0263): the year's drills against what the calendar asks, a day proposed
-- and confirmed, the log of a drill, what went wrong and what became of it, and the facts of an exercise.
-- Run: core/tests/run.sh stacks/safety/tests/drills.test.sql
\i stacks/safety/tests/safety_fixture.sql

select t_ok((select bool_and(not has_table_privilege('authenticated', c.oid, 'select')) from pg_class c
              where c.relkind = 'r' and c.relnamespace = 'public'::regnamespace and c.relname in ('ss_drills', 'ss_drill_reviews', 'ss_exercises')),
            'A screen never reads a drill or exercise table');
select t_ok(not exists (select 1 from pg_proc where proname ~ '^_?ss_|safety_' and pg_get_functiondef(oid) ~* '\mcompliant\M|\mcompliance\M'),
            'No function says compliant');
select t_ok(not exists (select 1 from information_schema.columns where table_name in ('ss_drills', 'ss_drill_reviews', 'ss_exercises') and column_name ~ 'student'),
            'A drill record has no place for a student');

set role authenticated;
\set WHO :SPC
:as
select ss_build_calendar() \gset cal_
select t_ok(t_allowed(:'cal_ss_build_calendar'), 'The calendar is built for the year');

-- ------------------------------------------------------------------ what the year asks
\set WHO :PRIN
:as
select ss_drills(:'RBE') as dr \gset
select t_ok((:'dr'::jsonb ->> 'calendar_built')::boolean and jsonb_array_length(:'dr'::jsonb -> 'asks') = 5 and (:'dr'::jsonb #>> '{can,record}')::boolean
            and not (:'dr'::jsonb #>> '{can,take_back}')::boolean,
            'The principal sees the five kinds of drill their campus is asked for, and can record them');
select t_ok((select (a ->> 'asked')::int from jsonb_array_elements(:'dr'::jsonb -> 'asks') a where a ->> 'kind' = 'Lockdown') = 2
            and (select (a ->> 'asked')::int from jsonb_array_elements(:'dr'::jsonb -> 'asks') a where a ->> 'kind' = 'Fire') = 4
            and (select (a ->> 'asked')::int from jsonb_array_elements(:'dr'::jsonb -> 'asks') a where a ->> 'kind' = 'Secure') = 1,
            'A lockdown drill each semester, two fire drills each semester, one secure drill a year');
select t_ok((select bool_and(a #>> '{rule,cite}' is not null and a #>> '{rule,read_on}' is not null) from jsonb_array_elements(:'dr'::jsonb -> 'asks') a),
            'Each kind shows the rule it comes from and the day that rule was read');
select t_ok((select bool_and((i ->> 'proposed')::date between (i ->> 'starts_on')::date and (i ->> 'due_on')::date and extract(isodow from (i ->> 'proposed')::date) in (2, 3, 4)
                              and (i ->> 'proposed')::date > current_date)
               from jsonb_array_elements(:'dr'::jsonb -> 'asks') a, jsonb_array_elements(a -> 'items') i where i ->> 'period' = 'Fall'),
            'Each drill still open this semester has a day proposed inside its window, midweek and ahead of today');
select t_ok((:'dr'::jsonb #>> '{accommodations,records}') = 'Counts only' and (:'dr'::jsonb #>> '{accommodations,counsel}') like '%C7%',
            'Accommodations are a count, and the screen says counsel has not confirmed that');
select t_ok((select count(*) from jsonb_array_elements(:'dr'::jsonb -> 'retention') r where r ->> 'period' = '3 years.') = 1
            and (select count(*) from jsonb_array_elements(:'dr'::jsonb -> 'retention') r where r ->> 'period' like 'UNVERIFIED%') = 1,
            'Fire drill records show their state schedule period. Other drills show no invented period');
select t_ok(ss_drills(:'OAK') is null and ss_exercises(:'OAK') is null, 'The principal cannot read another campus''s drills or exercises');
select t_ok(not t_allowed(ss_plan_drill(null, :'OAK', 'Lockdown', current_date + 14)) and not t_allowed(ss_log_drill(null, :'OAK', 'Fire', ('{"day": "' || current_date || '", "minutes": "4"}')::jsonb)),
            'or plan or log a drill there');
\set WHO :TCH
:as
select t_ok(ss_drills(:'RBE') is null and not t_allowed(ss_plan_drill(null, :'RBE', 'Lockdown', current_date + 14)), 'A teacher does not see the drill record or plan a drill');

-- ------------------------------------------------------------------ plan
\set WHO :PRIN
:as
select t_ok(not t_allowed(ss_plan_drill(null, :'RBE', 'Tornado', current_date + 14)) and not t_allowed(ss_plan_drill(null, :'RBE', 'Lockdown', current_date - 1))
            and not t_allowed(ss_plan_drill(null, :'RBE', 'Lockdown', null)), 'A planned drill has a kind from the list and a day from today on');
select ss_plan_drill(null, :'RBE', 'Lockdown', current_date + 14, :'AP') \gset p1_
select t_ok(t_allowed(:'p1_ss_plan_drill'), 'The principal confirms a day for the lockdown drill and names the assistant principal to lead it');
select (:'p1_ss_plan_drill'::jsonb ->> 'id') as p1 \gset
reset role;
select t_ok((select count(*) from notifications n where n.person = :'AP' and n.topic = 'safety.drill_planned') = 1, 'The person leading it is told');
set role authenticated;
select t_ok((select (i #>> '{planned,id}') = :'p1' from jsonb_array_elements(ss_drills(:'RBE') -> 'asks') a, jsonb_array_elements(a -> 'items') i
              where a ->> 'kind' = 'Lockdown' and i ->> 'period' = 'Fall'), 'The planned drill shows against the semester it answers');
select t_ok((ss_today() #>> '{campuses,0,drills,next,kind}') = 'Lockdown', 'Today shows the next drill planned');
select t_ok(t_allowed(ss_plan_drill(:'p1', null, null, current_date + 16, :'AP')), 'The day can be moved');
select ss_plan_drill(null, :'RBE', 'Shelter', current_date + 20) \gset p2_
select (:'p2_ss_plan_drill'::jsonb ->> 'id') as p2 \gset
select t_ok(not t_allowed(ss_cancel_drill(:'p2', '')) and t_allowed(ss_cancel_drill(:'p2', 'Moved to spring: gym floor work')), 'A planned drill is cancelled with a reason');
select t_ok(not t_allowed(ss_plan_drill(:'p2', null, null, current_date + 22)), 'A cancelled drill is not planned again');

-- ------------------------------------------------------------------ log
select t_ok(not t_allowed(ss_log_drill(:'p1', null, null, ('{"day": "' || (current_date + 1) || '", "minutes": "9"}')::jsonb)), 'A drill cannot be logged for a day that has not come');
select t_ok(not t_allowed(ss_log_drill(null, :'RBE', 'Fire', ('{"day": "' || (current_date - 31) || '", "minutes": "4"}')::jsonb)), 'A drill is entered within 30 days');
select t_ok(not t_allowed(ss_log_drill(:'p1', null, null, ('{"day": "' || current_date || '"}')::jsonb)), 'A drill needs how long it took');
select t_ok(not t_allowed(ss_log_drill(:'p1', null, null, ('{"day": "' || current_date || '", "minutes": "9", "issues": [{"kind": "Building", "issue": "PA could not be heard in the gym"}]}')::jsonb)),
            'A building problem needs what it is');
select t_ok(not t_allowed(ss_log_drill(:'p1', null, null, ('{"day": "' || current_date || '", "minutes": "9", "issues": [{"kind": "Gossip", "issue": "Something happened"}]}')::jsonb)),
            'A follow-up has a kind from the list');
select ss_log_drill(:'p1', null, null, jsonb_build_object('day', current_date, 'started_at', '09:40', 'minutes', '9', 'announced', 'yes', 'participants', '612',
  'notes', 'Hall C slow to clear.', 'accommodations_reviewed', 'true', 'accommodations_count', '7',
  'issues', jsonb_build_array(jsonb_build_object('kind', 'Building', 'issue', 'PA could not be heard in the gym', 'item', 'public address speaker', 'where', 'Gym'),
                              jsonb_build_object('kind', 'Training', 'issue', 'Two substitutes did not know the lockdown steps')))) \gset l1_
select t_ok(t_allowed(:'l1_ss_log_drill') and (:'l1_ss_log_drill'::jsonb ->> 'counted')::boolean and (:'l1_ss_log_drill'::jsonb ->> 'issues')::int = 2,
            'The lockdown drill is logged in one step and counts for the semester');
select ss_drills(:'RBE') as dr \gset
select t_ok((select (a ->> 'held')::int = 1 and (a ->> 'asked')::int = 2 from jsonb_array_elements(:'dr'::jsonb -> 'asks') a where a ->> 'kind' = 'Lockdown'),
            'The record shows one of two lockdown drills held');
select t_ok((select d ->> 'started_at' = '09:40' and (d ->> 'minutes')::int = 9 and (d ->> 'participants')::int = 612 and (d ->> 'accommodations_count')::int = 7
                    and d ->> 'counted_for' is not null and jsonb_array_length(d -> 'followups') = 2
               from jsonb_array_elements(:'dr'::jsonb -> 'drills') d where d ->> 'id' = :'p1'),
            'with its time, length, counts and what went wrong');
reset role;
select t_ok((select status = 'Done' and source_kind = 'Drill' and source_id = :'p1' and done_on = current_date and evidence like 'Lockdown drill held%'
               from ss_calendar_items where campus = :'RBE' and requirement = 'drill.lockdown' and period = 'Fall'), 'Its calendar item closed, with the drill as what proves it');
select t_ok((select count(*) from ss_deficiencies f where f.campus = :'RBE' and f.source = 'Drill' and f.item = 'Public address speaker' and f.status = 'Repair opened'
               and f.work_order is not null) = 1, 'The building problem became a deficiency, and Work Order opened the repair');
select t_ok((select count(*) from ss_drill_reviews r where r.drill = :'p1' and r.deficiency is not null) = 1, 'and the drill points to that report');
set role authenticated;
select t_ok(not t_allowed(ss_log_drill(:'p1', null, null, ('{"day": "' || current_date || '", "minutes": "9"}')::jsonb)), 'A drill is logged once');
select t_ok((ss_today() #>> '{campuses,0,drills,followups}')::int = 1 and (ss_today() #>> '{campuses,0,doors,open_reports}')::int = 1,
            'Today shows one follow-up open and one report open');

-- follow-ups
select (select r ->> 'id' from jsonb_array_elements(:'dr'::jsonb -> 'drills') d, jsonb_array_elements(d -> 'followups') r where r ->> 'kind' = 'Training') as f_train,
       (select r ->> 'id' from jsonb_array_elements(:'dr'::jsonb -> 'drills') d, jsonb_array_elements(d -> 'followups') r where r ->> 'kind' = 'Building') as f_build \gset
select t_ok(not t_allowed(ss_close_followup(:'f_build', 'Speaker replaced and tested')), 'A building follow-up closes through its repair and re-check, not here');
select t_ok(not t_allowed(ss_close_followup(:'f_train', 'ok')), 'Closing a follow-up says what was done');
\set WHO :AP
:as
select t_ok(t_allowed(ss_close_followup(:'f_train', 'Substitute folder now holds the one-page lockdown steps')), 'The assistant principal closes the training follow-up');
select t_ok(not t_allowed(ss_close_followup(:'f_train', 'Closing it a second time')), 'once');
select t_ok((ss_today() #>> '{campuses,0,drills,followups}')::int = 0, 'Today shows no follow-up open');

-- an unplanned drill, and one that closes nothing
select ss_log_drill(null, :'RBE', 'Fire', jsonb_build_object('day', current_date - 3, 'minutes', '4', 'participants', '640')) \gset l2_
select ss_log_drill(null, :'RBE', 'Fire', jsonb_build_object('day', current_date - 2, 'minutes', '5')) \gset l3_
select ss_log_drill(null, :'RBE', 'Fire', jsonb_build_object('day', current_date - 1, 'minutes', '5')) \gset l4_
select t_ok((:'l2_ss_log_drill'::jsonb ->> 'counted')::boolean and (:'l3_ss_log_drill'::jsonb ->> 'counted')::boolean, 'Two fire drills are logged without planning and count for the semester');
select t_ok(t_allowed(:'l4_ss_log_drill') and not (:'l4_ss_log_drill'::jsonb ->> 'counted')::boolean, 'A third is logged and closes nothing: the semester asked for two');
select t_ok((select (a ->> 'held')::int = 2 from jsonb_array_elements(ss_drills(:'RBE') -> 'asks') a where a ->> 'kind' = 'Fire'), 'The record shows two of four fire drills held');

-- counsel's setting decides whether the count is kept
reset role;
update settings set value = '"Not recorded"' where key = 'safety_drill_accommodations';
set role authenticated;
select ss_log_drill(null, :'RBE', 'Secure', jsonb_build_object('day', current_date, 'minutes', '6', 'accommodations_reviewed', 'true', 'accommodations_count', '5')) \gset l5_
reset role;
select t_ok((select accommodations_count is null and accommodations_reviewed from ss_drills where id = (:'l5_ss_log_drill'::jsonb ->> 'id')::uuid),
            'When the setting is not "Counts only", no accommodation count is kept');
update settings set value = '"Counts only"' where key = 'safety_drill_accommodations';
set role authenticated;

-- taking a drill back
select t_ok(not t_allowed(ss_void_drill((:'l2_ss_log_drill'::jsonb ->> 'id')::uuid, 'Entered for the wrong campus')), 'An assistant principal cannot take back a logged drill');
\set WHO :SPC
:as
select t_ok(not t_allowed(ss_void_drill((:'l2_ss_log_drill'::jsonb ->> 'id')::uuid, 'oops')), 'Taking a drill back needs the reason');
select t_ok(t_allowed(ss_void_drill((:'l2_ss_log_drill'::jsonb ->> 'id')::uuid, 'Entered for the wrong campus')), 'The department takes back a drill logged in error');
select t_ok((select (a ->> 'held')::int = 1 from jsonb_array_elements(ss_drills(:'RBE') -> 'asks') a where a ->> 'kind' = 'Fire'), 'and its calendar item opens again');
select t_ok(t_allowed(ss_log_drill(null, :'OAK', 'Evacuation', jsonb_build_object('day', current_date, 'minutes', '11'))), 'Safety staff log a drill at any campus');

-- ------------------------------------------------------------------ exercises
select t_ok(not t_allowed(ss_save_exercise(null, :'RBE', jsonb_build_object('planned_on', current_date + 30))), 'A specialist does not record an active threat exercise');
\set WHO :PRIN
:as
select t_ok(not t_allowed(ss_save_exercise(null, :'RBE', jsonb_build_object('planned_on', current_date + 30))), 'nor does a principal');
\set WHO :MGR
:as
select t_ok(not t_allowed(ss_save_exercise(null, :'RBE', '{}')) and not t_allowed(ss_save_exercise(null, :'RBE', jsonb_build_object('planned_on', current_date + 30, 'held_on', current_date + 30))),
            'An exercise needs its planned day, and nothing is recorded as done on a day that has not come');
select ss_save_exercise(null, :'RBE', jsonb_build_object('planned_on', current_date + 10, 'notice_sent_on', current_date - 2, 'notice_how', 'Letter home and staff email')) \gset e1_
select t_ok(t_allowed(:'e1_ss_save_exercise'), 'The manager records a planned exercise and the day notice went out');
select (:'e1_ss_save_exercise'::jsonb ->> 'id') as e1 \gset
select ss_exercises(:'RBE') as ex \gset
select t_ok((:'ex'::jsonb #>> '{exercises,0,state}') = 'Planned' and (:'ex'::jsonb #>> '{exercises,0,checks,0,ok}')::boolean = false
            and (:'ex'::jsonb #>> '{exercises,0,checks,0,shows}') = 'Sent 12 days before' and (:'ex'::jsonb #>> '{exercises,0,checks,1,shows}') = 'Not recorded',
            'The record shows notice went 12 days before, short of the two weeks the rule asks, and what is not recorded yet');
select t_ok((:'ex'::jsonb #>> '{rule,cite}') is not null and (:'ex'::jsonb ->> 'notices') like '%C8%', 'with the rule it comes from, and that the stack sends no notice until counsel approves wording');
select t_ok(t_allowed(ss_save_exercise(:'e1', null, jsonb_build_object('planned_on', current_date - 1, 'notice_sent_on', current_date - 20, 'opt_in', 'yes', 'announced', 'yes',
              'held_on', current_date - 1, 'review_done_on', current_date))), 'After it is held, the facts are saved');
select t_ok((ss_exercises(:'RBE') #>> '{exercises,0,state}') = 'Held, steps open' and (ss_exercises(:'RBE') #>> '{exercises,0,checks,0,ok}')::boolean
            and (ss_exercises(:'RBE') #>> '{exercises,0,checks,4,ok}')::boolean = false, 'and the record shows the data has not gone to the Texas School Safety Center');
\set WHO :PRIN
:as
select t_ok(jsonb_array_length(ss_exercises() -> 'exercises') = 1 and not (ss_exercises() #>> '{can,manage}')::boolean, 'The principal reads their campus''s exercise');

-- ------------------------------------------------------------------ reads are logged, and districts are apart
\set WHO :SUPT
:as
select t_ok(ss_drills(:'OAK') is not null, 'The superintendent reads any campus''s drills');
reset role;
select t_ok((select count(*) from ss_access_log l where l.person = :'SUPT' and l.what = 'Drills' and l.campus = :'OAK') = 1, 'and that read is logged');
select t_ok(not exists (select 1 from ss_drills d where d.notes ~* 'student') , 'No drill note names a student');

insert into organizations (name, slug) values ('Second ISD', 'second') returning id as "B" \gset
select set_config('k12.org', :'B', false) \g /dev/null
set role k12_app;
select t_ok((select count(*) from ss_drills) = 0 and (select count(*) from ss_drill_reviews) = 0 and (select count(*) from ss_exercises) = 0,
            'Another district sees none of these drills, follow-ups or exercises');
reset role;
