-- Who is and isn't being renewed is a manager's to know until the contracts go out (0572, 0575): a specialist reads the same words about
-- everyone, and nobody reads the review of their own. Then the notice, the dates, the words of a continuing contract, and a resignation nobody answered in time.
\i stacks/people/tests/hr_group_setup.sql
select pg_temp.as_(:'DIR');
select save_position('X-1', 'Custodian', 'RBE', null, '187SEP', 1, null, null, 'Auxiliary 2', null, 'P-1');
select save_position('H-1', 'HR Manager', null, 'human_resources', '187SEP', 1, null, null, 'Admin 3', null, 'P-1');
select pg_temp.as_(:'SPEC'); select record_background_check(:'MONA', '2026-07-01', 'Cleared'), record_registry_check(:'MONA', '2026-07-01', 'Not listed');
select pg_temp.as_(:'DIR');
select t_ok(t_allowed(hire_employee(:'MONA', 'H-1', '2026-08-03')), 'The manager works here too');
select save_contract(:'TINA', 'Term', '2026-08-10', '2028-05-28', '2026-05-11', '9.C'), save_contract(:'NED', 'Probationary', '2026-08-10', '2027-05-28', '2026-05-11', '9.C'), save_contract(:'OTTO', 'Term', '2023-08-10', '2024-05-28', '2023-05-11', '9.C'), save_contract(:'PRIN', 'Term', '2026-08-03', '2027-08-15', '2026-05-11', '9.C'), save_contract(:'MONA', 'Term', '2026-08-03', '2027-06-30', '2026-05-11', '9.C');
select set_config('my.s', open_contract_season('2027-2028', current_date + 30, current_date + 60) ->> 'id', false) <> '' as made;
select t_ok(look('select string_agg(p.full_name, '', '' order by p.full_name) from contract_choices c join people p on p.id = c.person') = 'Mona Manager, Ned Newhire, Otto Other, Pat Principal', 'A two-year contract that covers next year stays out, and one that ends a few days into it doesn''t');
create or replace function pg_temp.c_(p uuid) returns uuid language sql as $$ select look(format('select id from contract_choices where person = %L', p))::uuid $$;

-- ===== What each person reads =====
select recommend_contract(pg_temp.c_(:'NED'), 'Do not renew', null, 'Fewer sections next year'), recommend_contract(pg_temp.c_(:'OTTO'), 'Renew', 'Continuing'), recommend_contract(pg_temp.c_(:'MONA'), 'Do not renew', null, 'The office is smaller'), recommend_contract(pg_temp.c_(:'PRIN'), 'Renew');
create or replace function pg_temp.row_(p_q text) returns jsonb language sql as $$ select (shared_screen('hr', 'Contracts', null, p_q) #> '{sections}') -> -1 #> '{rows,0}' $$;
select pg_temp.as_(:'SPEC');
select t_ok(pg_temp.row_('ned') ->> 'status' = 'With a manager' and pg_temp.row_('otto') ->> 'status' = 'With a manager' and jsonb_array_length(pg_temp.row_('ned') -> 'facts') = jsonb_array_length(pg_temp.row_('otto') -> 'facts'), 'A specialist reads the same about someone renewed and someone who isn''t');
select t_ok((select string_agg(x ->> 'label', ',') from jsonb_array_elements(shared_screen('hr', 'Contracts') -> 'tiles') x) = 'With a manager' and not t_allowed(contract_board_paper(current_setting('my.s')::uuid)), 'The counts and the Board''s list don''t tell either');
select pg_temp.as_(:'MONA');
select t_ok(shared_screen('hr', 'Contracts', null, 'ned')::text ~ 'Fewer sections' and pg_temp.row_('mona') ->> 'status' = 'With a manager' and not pg_temp.row_('mona')::text ~ 'smaller|Not renewing|renew', 'A manager reads the reasons, and only that theirs is with a manager');
select t_ok(not (shared_screen('hr', 'Contracts', current_setting('my.s') || '|To review') -> 'sections')::text ~ 'Mona', 'on every list');
select pg_temp.as_(:'PRIN');
select t_ok(shared_screen('campus', 'Staffing')::text ~ 'Ned' and not shared_screen('campus', 'Staffing')::text ~ 'Fewer sections', 'The principal doesn''t read a reason Human Resources wrote');
select pg_temp.as_(:'DIR');
select review_contracts(null, pg_temp.c_(x)) from unnest(array[:'NED', :'OTTO', :'MONA', :'PRIN']::uuid[]) x;
select t_ok(look('select count(*) from contract_choices where reviewed_at is not null') = '0', 'Whoever recommended them doesn''t review them');
select pg_temp.as_(:'CHRO'); select t_ok(bool_and(t_allowed(review_contracts(null, pg_temp.c_(x)))), 'The chief does') from unnest(array[:'NED', :'OTTO', :'MONA', :'PRIN']::uuid[]) x;
select pg_temp.as_(:'DIR');
select t_ok(t_allowed(record_contract_board(current_setting('my.s')::uuid, 'Renew', current_date - 3, '9.C')) and t_allowed(record_contract_board(current_setting('my.s')::uuid, 'Do not renew', current_date - 3, '9.D')), 'The Board acts');
select pg_temp.as_(:'MONA');
select t_ok(pg_temp.row_('mona') ->> 'status' = 'With a manager' and not coalesce(my_work()::text, '') ~ '2 nonrenewals' and my_work()::text ~ '1 nonrenewal', 'Her to-do list doesn''t count her own notice');
select pg_temp.as_(:'SPEC'); select t_ok(pg_temp.row_('ned') ->> 'status' = pg_temp.row_('otto') ->> 'status', 'and after the Board acts, the specialist still reads the same for both');

-- ===== Dates and words =====
select pg_temp.as_(:'DIR');
select t_ok(look(format('select starts || '' '' || ends from contract_choices where person = %L', :'PRIN')) = '2027-08-16 2028-08-15', 'A new contract starts the day after the old one');
select t_ok(look(format('select starts = ''2027-07-01'' and ends is null from contract_choices where person = %L', :'OTTO')) = 'true', 'unless that was years ago, and a continuing one has no end');
select t_ok(t_allowed(save_contract_words(current_setting('my.s')::uuid, 'Term', 'Term words for {name}.')) and send_contracts(current_setting('my.s')::uuid) ->> 'reason' ~ 'Continuing', 'A continuing contract doesn''t go out in another kind''s words');
select t_ok(t_allowed(save_contract_words(current_setting('my.s')::uuid, 'Continuing', 'Continuing words for {name}.')) and t_allowed(send_contracts(current_setting('my.s')::uuid)) and look(format('select words from contract_choices where person = %L', :'OTTO')) = 'Continuing words for Otto Other.', 'It waits for its own');

-- ===== The notice =====
select t_ok(not t_allowed(record_contract_notice(pg_temp.c_(:'NED'), current_date - 9, 'By hand')) and t_allowed(record_contract_notice(pg_temp.c_(:'NED'), current_date - 2, 'By hand')), 'A notice isn''t given before the Board acts');
select t_ok(not t_allowed(record_contract_notice(pg_temp.c_(:'NED'), current_date, 'By mail')) and t_allowed(record_contract_notice(pg_temp.c_(:'NED'), current_date - 1, 'By mail', 'The receipt says Tuesday')), 'and changing one says why');
select t_ok(look(format('select notice_on = current_date - 1 and (notice_was -> 0 ->> ''on'')::date = current_date - 2 and notice_was -> 0 ->> ''how'' = ''By hand'' from contract_choices where person = %L', :'NED')) = 'true', 'with the first one kept');

-- ===== A resignation nobody answered in time =====
select pg_temp.as_(:'TINA'); select send_resignation(current_date + 5, 'Resignation');
select pg_temp.as_(:'PRIN'); select send_resignation(current_date + 5, 'Retirement');
reset role; update resignations set last_day = current_date - 4 where person = :'TINA'; set role authenticated;
select pg_temp.as_(:'DIR');
select t_ok(t_allowed(answer_resignation(look(format('select id from resignations where person = %L', :'TINA'))::uuid, true)) and look(format('select h.status || r.status from hr_employees h join resignations r on r.person = h.person where h.person = %L', :'TINA')) = 'TerminatedAccepted', 'It is still accepted, and access ends now');
select t_ok(t_allowed(record_departure_notice(:'PRIN', current_date, current_date + 20, 'Retirement')) and look(format('select status from resignations where person = %L', :'PRIN')) = 'Closed' and not shared_screen('hr', 'Contracts')::text ~ 'answer_resignation', 'A last day recorded another way leaves nothing to answer');
