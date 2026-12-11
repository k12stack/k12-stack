-- The App, phase 4 (0206): the card behind a to-do.
-- Run: core/tests/run.sh core/tests/my_work_review.test.sql
\set MIKE '00000000-0000-0000-0000-000000000006'
\set CARL '00000000-0000-0000-0000-000000000007'
\set TESS '00000000-0000-0000-0000-000000000013'
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
insert into org_stacks (org_id, stack_id) values ('a0000000-0000-0000-0000-000000000001', 'facilities'), ('a0000000-0000-0000-0000-000000000001', 'people')
  on conflict do nothing;
create function t_check(r jsonb, p_name text) returns jsonb language sql as $$
  select x from jsonb_array_elements(r -> 'review' -> 'rec' -> 'reasons') x where x ->> 'name' = p_name $$;

-- ===== The verdict follows the checks =====
select t_ok(_review_rec('[{"ok":true},{"ok":true}]', 'Ready', 'Review', 'Stop') ->> 'verdict' = 'Ready'
        and _review_rec('[{"ok":true},{"ok":null}]', 'Ready', 'Review', 'Stop') ->> 'tone' = 'warn'
        and _review_rec('[{"ok":null},{"ok":false}]', 'Ready', 'Review', 'Stop') ->> 'verdict' = 'Stop', 'Any stop wins, then any review, then ready');

-- ===== Work Order: a late work order with no location =====
insert into work_orders (id, title, priority, status, kind, due_at) values ('WO-R1', 'Room 204 is too cold', 'High', 'Open', 'Corrective', now() - interval '2 hours');
set role authenticated;
select set_config('request.jwt.claim.sub', :'MIKE', false);
select t_ok(t_allowed(my_work_review('facilities.assign', 'WO-R1')), 'The manager can open the card for a work order on his list');
select t_ok(t_check(my_work_review('facilities.assign', 'WO-R1'), 'Response deadline') ->> 'ok' = 'false'
        and t_check(my_work_review('facilities.assign', 'WO-R1'), 'Response deadline') ->> 'fix' is not null, 'Past its deadline is a stop, and says what to do');
select t_ok(t_check(my_work_review('facilities.assign', 'WO-R1'), 'Location') -> 'ok' = 'null'::jsonb, 'No location is a check for the person to review');
select t_ok(my_work_review('facilities.assign', 'WO-R1') -> 'review' -> 'rec' ->> 'verdict' = 'Assign now'
        and my_work_review('facilities.assign', 'WO-R1') -> 'review' -> 'rec' ->> 'tone' = 'bad', 'so the recommendation is to assign now');
select t_ok(not exists (select 1 from jsonb_array_elements(my_work_review('facilities.assign', 'WO-R1') -> 'review' -> 'rec' -> 'reasons') x
                         where coalesce(x ->> 'text', '') = '' or (x ->> 'ok' is distinct from 'true' and coalesce(x ->> 'fix', '') = '')),
            'Every check says why, and every check that did not pass says how to correct it');

-- ===== Only for an ask on your own list =====
select set_config('request.jwt.claim.sub', :'TESS', false);
select t_ok(not t_allowed(my_work_review('facilities.assign', 'WO-R1')), 'Someone it is not waiting on cannot open its card');
select set_config('request.jwt.claim.sub', :'MIKE', false);
select t_ok(not t_allowed(my_work_review('facilities.assign', 'WO-NOPE')), 'Nor a work order that is not on the list');
reset role;

-- ===== The card decides nothing =====
select t_ok((select status = 'Open' and assigned_to is null from work_orders where id = 'WO-R1'), 'Opening the card changed nothing on the work order');

-- ===== Human Resource: a leave request =====
select _hr_ensure_leave_types();
insert into positions (id, code, title, status) values ('0b000000-0000-0000-0000-000000000001', 'MGR-1', 'Maintenance Manager', 'Filled');
insert into positions (id, code, title, status, reports_to) values ('0b000000-0000-0000-0000-000000000002', 'CLK-1', 'Maintenance Clerk', 'Filled', '0b000000-0000-0000-0000-000000000001');
insert into position_assignments (position, person, starts) values ('0b000000-0000-0000-0000-000000000001', :'MIKE', current_date - 400),
                                                                   ('0b000000-0000-0000-0000-000000000002', :'CARL', current_date - 400);
insert into absences (id, person, leave_type, starts, ends, workdays, calendar_days)
values ('0c000000-0000-0000-0000-000000000001', :'CARL', (select id from leave_types where balance order by sort limit 1), current_date + 7, current_date + 7, 1, 1);
set role authenticated;
select set_config('request.jwt.claim.sub', :'MIKE', false);
select t_ok(t_allowed(my_work_review('people.absences', '0c000000-0000-0000-0000-000000000001')), 'His supervisor can open the card for the leave request');
select t_ok(jsonb_array_length(my_work_review('people.absences', '0c000000-0000-0000-0000-000000000001') -> 'review' -> 'rec' -> 'reasons') = 3
        and t_check(my_work_review('people.absences', '0c000000-0000-0000-0000-000000000001'), 'Coverage') ->> 'ok' = 'true',
            'It runs three checks: leave rules, leave available, coverage');
select t_ok(my_work_review('people.absences', '0c000000-0000-0000-0000-000000000001') -> 'review' -> 'rec' ->> 'verdict'
            in ('Ready to approve', 'Review before approving', 'Do not approve yet'), 'and ends in a recommendation');
reset role;
select t_ok((select status = 'Requested' from absences where id = '0c000000-0000-0000-0000-000000000001'), 'Opening the card did not decide the request');

-- ===== A to-do with no review still has a card; the providers cannot be called from a browser =====
do $$ declare t uuid; begin
  insert into tasks (kind, title, details, due) values ('other', 'Send the gym key log', 'For the facilities audit.', current_date + 3) returning id into t;
  insert into task_assignments (id, task_id, assignee) values ('0d000000-0000-0000-0000-000000000001', t, '00000000-0000-0000-0000-000000000006');
end $$;
set role authenticated;
select set_config('request.jwt.claim.sub', :'MIKE', false);
select t_ok(t_allowed(my_work_review('core.tasks', '0d000000-0000-0000-0000-000000000001'))
        and my_work_review('core.tasks', '0d000000-0000-0000-0000-000000000001') -> 'review' = 'null'::jsonb, 'A Core task has a card with no checks');
reset role;
select t_ok(not has_function_privilege('authenticated', 'facilities_assign_review(jsonb)', 'execute')
        and not has_function_privilege('authenticated', 'people_absence_review(jsonb)', 'execute')
        and not has_function_privilege('authenticated', 'call_provider(text, text, jsonb)', 'execute')
        and not has_function_privilege('anon', 'my_work_review(text, text)', 'execute'), 'Only my_work_review() is callable, and only when signed in');
