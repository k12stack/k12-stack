-- Contract season, resignations, job descriptions and My job (0572, 0573, 0575): each supervisor recommends, Human Resources reviews, the Board
-- acts, the contract goes out and comes back signed; a notice is given; a resignation becomes a planned last day; a job description
-- keeps every approved version and the employee signs the one for their job.
\i stacks/people/tests/hr_group_setup.sql
select pg_temp.as_(:'DIR');
select save_contract(:'TINA', 'Term', '2026-08-10', '2027-05-28', '2026-05-11', '9.C'), save_contract(:'NED', 'Probationary', '2026-08-10', '2027-05-28', '2026-05-11', '9.C'), save_contract(:'PRIN', 'Term', '2026-08-03', '2027-06-30', '2026-05-11', '9.C'), save_contract(:'OTTO', 'At-will', '2026-08-10', null, null, null);

-- ===== The season opens =====
select pg_temp.as_(:'SPEC');
select t_ok(not t_allowed(open_contract_season('2027-2028', current_date + 30)), 'A specialist does not open a season');
select pg_temp.as_(:'DIR');
select t_ok(not t_allowed(open_contract_season('next year', current_date + 30)), 'It is for a school year');
select set_config('my.s', open_contract_season('2027-2028', current_date + 30, current_date + 60, current_date + 90, current_date + 120) ->> 'id', false) <> '' as made;
select t_ok(look('select count(*) from contract_choices') = '3', 'Everyone whose contract ends is on it, and nobody at will');
select t_ok(not t_allowed(open_contract_season('2027-2028', current_date + 30)), 'and a year has one season');
select set_config('my.tina', look('select id from contract_choices where person = ''' || :'TINA' || ''''), false), set_config('my.ned', look('select id from contract_choices where person = ''' || :'NED' || ''''), false), set_config('my.prin', look('select id from contract_choices where person = ''' || :'PRIN' || ''''), false);

-- ===== The supervisor recommends =====
select pg_temp.as_(:'TINA');
select t_ok(not t_allowed(recommend_contract(current_setting('my.ned')::uuid, 'Renew')) and not t_allowed(recommend_contract(current_setting('my.tina')::uuid, 'Renew')) and not t_allowed(shared_screen('campus', 'Staffing')), 'A teacher recommends nobody');
select pg_temp.as_(:'PRIN');
select t_ok(exists (select 1 from jsonb_array_elements(my_work() -> 'items') x where x::text ~* 'contract') or my_work()::text ~* 'contract', 'The principal''s to-do list says that contracts wait');
select t_ok(not t_allowed(recommend_contract(current_setting('my.prin')::uuid, 'Renew')), 'Nobody recommends their own');
select t_ok(not t_allowed(recommend_contract(current_setting('my.ned')::uuid, 'Do not renew')) and t_allowed(recommend_contract(current_setting('my.ned')::uuid, 'Do not renew', null, 'Fewer sections next year')), 'Not renewing someone takes a reason');
select t_ok(t_allowed(recommend_all_contracts(current_setting('my.s')::uuid)) and look('select choice from contract_choices where id = ''' || current_setting('my.tina') || '''') = 'Renew' and look('select choice from contract_choices where id = ''' || current_setting('my.ned') || '''') = 'Do not renew', 'The rest are renewed in one step, and the one already decided stays');
select t_ok(not t_allowed(review_contracts(current_setting('my.s')::uuid)), 'A supervisor does not do Human Resources'' review');

-- ===== Human Resources reviews, and the Board acts =====
select pg_temp.as_(:'DIR');
select t_ok(shared_screen('hr', 'Contracts')::text ~ 'Fewer sections next year', 'The director reads the reason');
select t_ok(not t_allowed(record_contract_board(current_setting('my.s')::uuid, 'Renew', current_date, '9.C')), 'Nothing goes to the Board before review');
select t_ok(t_allowed(review_contracts(current_setting('my.s')::uuid)) and look('select reviewed_at is null from contract_choices where id = ''' || current_setting('my.ned') || '''') = 'true', 'Renewals are reviewed together; the one not renewed is opened by itself');
select t_ok(t_allowed(review_contracts(null, current_setting('my.ned')::uuid)), 'and reviewed');
select t_ok(contract_board_paper(current_setting('my.s')::uuid) -> 'blocks' <> '[]' and not contract_board_paper(current_setting('my.s')::uuid)::text ~ 'Fewer sections', 'The Board''s list leaves out why');
select t_ok(not t_allowed(record_contract_board(current_setting('my.s')::uuid, 'Renew', current_date + 9, '9.C')) and t_allowed(record_contract_board(current_setting('my.s')::uuid, 'Renew', current_date, '9.C')) and t_allowed(record_contract_board(current_setting('my.s')::uuid, 'Do not renew', current_date, '9.D')), 'The Board''s action is recorded with its day and item');
select pg_temp.as_(:'PRIN');
select t_ok(not t_allowed(recommend_contract(current_setting('my.tina')::uuid, 'Do not renew', null, 'Changed my mind')), 'after which nobody changes a recommendation');

-- ===== Sending, signing, giving notice =====
select pg_temp.as_(:'DIR');
select t_ok(not t_allowed(send_contracts(current_setting('my.s')::uuid)), 'A contract needs the district''s own words');
select t_ok(t_allowed(save_contract_words(current_setting('my.s')::uuid, 'Term', 'The district employs {name} as {position} from {starts} to {ends}.')) and t_allowed(send_contracts(current_setting('my.s')::uuid)), 'then it goes out');
select t_ok(look('select words from contract_choices where id = ''' || current_setting('my.tina') || '''') ~ 'Tina Teacher as Teacher from May 29, 2027 to May 28, 2028', 'with the person''s name, job and dates in it, starting the day after the old one');
select pg_temp.as_(:'TINA');
select t_ok(answer_my_contract(current_setting('my.tina')::uuid, 'Tina Teacher') ->> 'reason' ~ 'on paper', 'Until the district turns it on, contracts are signed on paper');
reset role; update settings set value = 'true' where org_id = :'A' and key in ('hr_contracts_signed_here', 'hr_job_description_signed'); set role authenticated;
select t_ok(not t_allowed(answer_my_contract(current_setting('my.tina')::uuid, 'T Teacher')) and not t_allowed(contract_paper(current_setting('my.ned')::uuid)), 'A signature is the full name, and nobody opens another person''s');
select t_ok(t_allowed(answer_my_contract(current_setting('my.tina')::uuid, 'tina  teacher')) and not t_allowed(answer_my_contract(current_setting('my.tina')::uuid, 'Tina Teacher')), 'It is signed once');
select t_ok(look('select signed_how = ''in K12 Stack'' and length(signed_sha256) = 64 from contract_choices where id = ''' || current_setting('my.tina') || '''') = 'true' and exists (select 1 from employment_contracts where person = :'TINA' and contract_type = 'Term' and starts = '2027-05-29' and ends = '2028-05-28' and board_action = '9.C'), 'The words signed are sealed, and next year''s contract is on file');
select t_ok(t_allowed(shared_screen('campus', 'My job')) and shared_screen('campus', 'My job')::text ~ 'Term', 'My job shows it');
select pg_temp.as_(:'DIR');
select t_ok(not t_allowed(record_contract_notice(current_setting('my.tina')::uuid, current_date, 'By hand')) and t_allowed(record_contract_notice(current_setting('my.ned')::uuid, current_date, 'By hand')), 'A notice is recorded only for someone the Board did not renew');
select pg_temp.as_(:'NED');
select t_ok(not shared_screen('campus', 'My job')::text ~ 'Fewer sections', 'The reason is not on the employee''s screen');

-- ===== A resignation =====
select pg_temp.as_(:'TINA');
select t_ok(not t_allowed(send_resignation(current_date - 30, 'Resignation')) and t_allowed(send_resignation(current_date + 40, 'Resignation', 'Moving away')) and not t_allowed(send_resignation(current_date + 50, 'Resignation')), 'An employee resigns once, from today on');
select t_ok(t_allowed(take_back_resignation()) and t_allowed(send_resignation(current_date + 45, 'Resignation', 'Moving away')), 'and can take it back while nobody has answered');
select t_ok(not t_allowed(answer_resignation(look('select id from resignations where status = ''Sent''')::uuid, true)), 'but does not accept it');
select pg_temp.as_(:'DIR');
select t_ok(t_allowed(answer_resignation(look('select id from resignations where status = ''Sent''')::uuid, true)), 'Human Resources accepts it');
reset role; select t_ok((select last_day = current_date + 45 and status = 'Planned' from staff_departures where person = :'TINA'), 'and the last day is planned, so access ends by itself'); set role authenticated;

-- ===== Job descriptions =====
select pg_temp.as_(:'SPEC');
select set_config('my.jd', save_job_description(null, '{"code":"JD-T","title":"Teacher","category":"Teaching","duties":"Teach.","qualifications":"A certificate."}') ->> 'id', false) <> '' as made;
select t_ok(not t_allowed(approve_job_description(current_setting('my.jd')::uuid)), 'Its writer does not approve it');
select pg_temp.as_(:'DIR');
select t_ok(t_allowed(approve_job_description(current_setting('my.jd')::uuid)) and t_allowed(link_job_description(current_setting('my.jd')::uuid, 'teacher')) and look('select count(*) from positions where job_description is not null') = '2', 'The director does, and puts it on both teaching positions');
select pg_temp.as_(:'NED');
select t_ok(shared_screen('campus', 'My job')::text ~ 'Teach\.' and not t_allowed(sign_my_job_description(look('select id from job_description_versions where version = 1')::uuid, 'Someone Else')) and t_allowed(sign_my_job_description(look('select id from job_description_versions where version = 1')::uuid, 'Ned Newhire')), 'A teacher reads theirs and signs it in their own name');
select pg_temp.as_(:'DIR');
select t_ok(t_allowed(save_job_description(current_setting('my.jd')::uuid, '{"code":"JD-T","title":"Teacher","category":"Teaching","duties":"Teach, and call home.","qualifications":"A certificate."}')) and t_allowed(comment_job_description(current_setting('my.jd')::uuid, 'Calls are new')), 'A change starts version 2');
select t_ok(not t_allowed(approve_job_description(current_setting('my.jd')::uuid)), 'which its writer does not approve either');
select pg_temp.as_(:'NED');
select t_ok(shared_screen('campus', 'My job')::text ~ 'Teach\.' and not shared_screen('campus', 'My job')::text ~ 'call home', 'The employee keeps reading version 1 until then');
select pg_temp.as_(:'MONA');
select t_ok(t_allowed(approve_job_description(current_setting('my.jd')::uuid)) and look('select string_agg(said ->> ''Essential duties'', ''|'' order by version) from job_description_versions') = 'Teach.|Teach, and call home.', 'and both versions are kept word for word');
select t_ok(look('select count(*) from job_description_signatures') = '1' and shared_screen('hr', 'Job descriptions', current_setting('my.jd'))::text ~ 'call home', 'The signature stays with the version it was for');
