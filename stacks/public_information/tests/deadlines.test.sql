-- Public Information Stack, phase 3 (0175, with its rules in the legal baseline TX-2026.12.0, 0176): the rules, the business-day calendar of Gov't Code §552.0031, the
-- dates counted from the rules, the steps a person records, the legal administrator's readings, and who may do what.
-- Every expected date below was worked out by hand from the calendar, not by the function under test.
-- Run: core/tests/run.sh stacks/public_information/tests/deadlines.test.sql
-- fixture: none
\set DIR '00000000-0000-0000-0000-0000000000e1'
\set SPC '00000000-0000-0000-0000-0000000000e2'
\set CLK '00000000-0000-0000-0000-0000000000e3'
\set MGR '00000000-0000-0000-0000-0000000000e4'
\set OUT '00000000-0000-0000-0000-0000000000e5'
\set LAW '00000000-0000-0000-0000-0000000000e6'
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
insert into auth.users (id) values (:'DIR'), (:'SPC'), (:'CLK'), (:'MGR'), (:'OUT'), (:'LAW');
insert into people (id, auth_user_id, full_name, title, level, email) values
  (:'DIR', :'DIR', 'Pia Okafor', 'Public Information Officer', 3, 'pia@district.example'), (:'SPC', :'SPC', 'Sol Reyes', 'Records Specialist', 2, 'sol@district.example'),
  (:'CLK', :'CLK', 'Cam Ito', 'Records Clerk', 1, 'cam@district.example'), (:'MGR', :'MGR', 'Mae Dunn', 'Records Manager', 2, 'mae@district.example'),
  (:'OUT', :'OUT', 'Otis Vane', 'Bus driver', 1, 'otis@district.example'), (:'LAW', :'LAW', 'Lena Cho', 'General Counsel', 3, 'lena@district.example');
insert into org_units (id, name, kind, reports_to, head_person) values ('public_information_office', 'Public Information Office', 'department', 'supt', :'DIR');
insert into role_assignments (person_id, department_id, role) values (:'DIR', 'public_information_office', 'Director'), (:'SPC', 'public_information_office', 'Specialist'),
  (:'CLK', 'public_information_office', 'Clerk'), (:'MGR', 'public_information_office', 'Manager');
update authority_rules set department = 'public_information_office' where action like 'pir.%' and role_min is not null;
insert into legal_role_holders (role, person_id, reference, assigned_by) values ('legal_counsel', :'LAW', 'Board minutes, engagement of counsel', :'DIR');

create function pg_temp.as_user(u uuid) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claim.sub', u::text, false);
  perform set_config('request.jwt.claims', jsonb_build_object('sub', u)::text, false);
end $$;
-- A request received at noon Central on a given day, entered late with a reason.
create function pg_temp.mk(p_day date, extra jsonb default '{}') returns uuid language sql as $$
  select (pir_intake(jsonb_build_object('request_text', 'All invoices paid to the roofing contractor for the gym roof.', 'channel', 'Mail',
     'received_at', (p_day + time '12:00') at time zone 'America/Chicago', 'late_entry_reason', 'Entered for the test') || extra) ->> 'id')::uuid
$$;
create function pg_temp.d(p_id uuid, p_key text) returns jsonb language sql as $$
  select e from jsonb_array_elements(pir_request(p_id) -> 'dates') e where e ->> 'key' = p_key limit 1
$$;
-- The counting helpers are closed to a signed-in person; the test reads them through the server's own role.
create function pg_temp.bd(d date, n int) returns date language sql as $$ select _pir_add_business_days(d, n) $$;
create function pg_temp.isbd(d date) returns boolean language sql as $$ select _pir_business_day(d) $$;
create function pg_temp.hol(d date) returns text language sql as $$ select _pir_holiday_on(d) $$;
alter function pg_temp.bd(date, int) owner to k12_app; alter function pg_temp.isbd(date) owner to k12_app; alter function pg_temp.hol(date) owner to k12_app;
alter function pg_temp.bd(date, int) security definer; alter function pg_temp.isbd(date) security definer; alter function pg_temp.hol(date) security definer;
-- A read function sees the data as of the start of the statement that calls it. These wrappers are volatile, so a check
-- written in the same statement as the write it follows reads what the write left.
create function pg_temp.rq(p_id uuid) returns jsonb language plpgsql as $$ begin return pir_request(p_id); end $$;   -- plpgsql: a one-line SQL function would be inlined and lose its own snapshot
create function pg_temp.ev_id(r uuid, k text) returns bigint language sql as $$ select max(id) from pir_events where request = r and kind = k $$;
create function pg_temp.ev_count(r uuid, k text) returns int language sql as $$ select count(*)::int from pir_events where request = r and kind = k $$;
create function pg_temp.ev_detail(r uuid, k text) returns text language sql as $$ select detail from pir_events where request = r and kind = k order by id desc limit 1 $$;
alter function pg_temp.ev_id(uuid, text) owner to k12_app; alter function pg_temp.ev_count(uuid, text) owner to k12_app; alter function pg_temp.ev_detail(uuid, text) owner to k12_app;
alter function pg_temp.ev_id(uuid, text) security definer; alter function pg_temp.ev_count(uuid, text) security definer; alter function pg_temp.ev_detail(uuid, text) security definer;
create function pg_temp.rd_count() returns int language sql as $$ select count(*)::int from pir_readings $$;
create function pg_temp.nb_count() returns int language sql as $$ select count(*)::int from pir_nonbusiness_days $$;
alter function pg_temp.rd_count() owner to k12_app; alter function pg_temp.nb_count() owner to k12_app;
alter function pg_temp.rd_count() security definer; alter function pg_temp.nb_count() security definer;
create temp table ids (name text primary key, id uuid);
grant all on ids to authenticated;

-- ===== the register =====
select t_ok((select count(*) = 0 from pir_rules where status = 'VERIFIED' and (citation is null or source_url !~ '^https://statutes\.capitol\.texas\.gov/' or read_on is null or in_force_since is null)),
            'Every verified rule names its subsection, the Legislature''s own page, the day it was read and the day its section last changed');
select t_ok((select count(*) = 0 from pir_rules where counted and status <> 'VERIFIED') and (select count(*) = 0 from pir_rules where status <> 'VERIFIED' and (citation is not null or params <> '{}')),
            'Only a verified rule is counted, and a rule that was not read carries no citation and no number');
select t_ok((select bool_and(says ~ 'UNVERIFIED — LEGAL REVIEW REQUIRED') and count(*) >= 4 from pir_rules where status = 'UNVERIFIED'),
            'What was not read is listed and labelled: the exceptions, the cost rules, case law, and what a clarification does to the district''s clock');
select t_ok((select count(*) = 9 from pir_holidays where class = 'national') and (select count(*) = 8 from pir_holidays where class = 'state'),
            'The holiday list is the nine national and eight state holidays of §662.003(a) and (b)');
select t_ok(not exists (select 1 from pg_proc p join pg_namespace n on n.oid = p.pronamespace where n.nspname = 'public' and p.proname like '\_pir\_%' escape '\'
                          and p.prosrc ~ '\m(10|15|20|30|45|60|61)\M'),
            'No counting function holds a day count of its own: the numbers are in the register');

-- ===== the calendar: §552.0031 and §662.003 =====
select t_ok(pg_temp.isbd('2026-12-07') and not pg_temp.isbd('2026-12-05') and not pg_temp.isbd('2026-12-06'), 'A weekday is a business day; a Saturday and a Sunday are not');
select t_ok(pg_temp.hol('2026-01-19') is not null and pg_temp.hol('2026-02-16') = 'Presidents'' Day' and pg_temp.hol('2026-05-25') = 'Memorial Day' and pg_temp.hol('2026-09-07') = 'Labor Day'
        and pg_temp.hol('2026-11-26') = 'Thanksgiving Day' and pg_temp.hol('2026-11-27') = 'The Friday after Thanksgiving Day' and pg_temp.hol('2025-11-27') = 'Thanksgiving Day',
            'Holidays named by weekday land on the right date: the third Monday, the last Monday, the first Monday, the fourth Thursday and the Friday after it');
select t_ok(not pg_temp.isbd('2026-03-02') and not pg_temp.isbd('2026-04-21') and not pg_temp.isbd('2026-06-19') and not pg_temp.isbd('2026-08-27')
        and not pg_temp.isbd('2026-11-11') and not pg_temp.isbd('2026-12-24') and not pg_temp.isbd('2026-12-25'),
            'State and national holidays named by date are not business days');
select t_ok(pg_temp.isbd('2026-10-12') and pg_temp.isbd('2026-03-31') and pg_temp.isbd('2026-04-03'),
            'Columbus Day, Cesar Chavez Day and Good Friday are business days: none is in §662.003(a) or (b)');
select t_ok(pg_temp.hol('2026-07-04') = 'Independence Day' and pg_temp.isbd('2026-07-03') and pg_temp.isbd('2026-07-06'),
            'A holiday on a Saturday moves no other day by itself (§552.0031(e) needs the district to observe it)');
select t_ok(pg_temp.bd('2025-11-14', 10) = '2025-12-02' and pg_temp.bd('2025-11-14', 15) = '2025-12-09',
            'From Friday, November 14, 2025 the 10th business day is December 2 and the 15th is December 9: Thanksgiving and the Friday after are skipped');
select t_ok(pg_temp.bd('2025-12-12', 10) = '2025-12-31' and pg_temp.bd('2025-12-31', 1) = '2026-01-02',
            'From December 12, 2025 the 10th business day is December 31: December 24, 25 and 26 are skipped, and January 1 after it');
select t_ok(pg_temp.bd('2026-12-04', 1) = '2026-12-07' and pg_temp.bd('2026-12-05', 1) = '2026-12-07', 'Counting starts the day after; a Friday''s and a Saturday''s first business day are both the Monday');

-- ===== the district's own days =====
set role authenticated;
select pg_temp.as_user(:'SPC');
select t_ok(not t_allowed(pir_save_nonbusiness_day('2025-12-29', 'designated', 'Winter break', 'Board, June 16, 2025, item 9')), 'A Specialist does not enter the district''s nonbusiness days');
select pg_temp.as_user(:'MGR');
select t_ok(not t_allowed(pir_save_nonbusiness_day('2025-12-29', 'designated', 'Winter break', null)), 'A designated day needs the board action behind it (§552.0031(f): the board of trustees designates)');
select t_ok(t_allowed(pir_save_nonbusiness_day('2025-12-29', 'designated', 'Winter break', 'Board, June 16, 2025, item 9')) and t_allowed(pir_save_nonbusiness_day('2025-12-30', 'designated', 'Winter break', 'Board, June 16, 2025, item 9')),
            'A Manager enters a day the board designated');
select t_ok(pg_temp.bd('2025-12-12', 10) = '2026-01-05', 'With December 29 and 30 designated, the 10th business day from December 12 moves to January 5');
select t_ok(not t_allowed(pir_save_nonbusiness_day('2025-12-27', 'designated', 'Saturday', 'Board')) and not t_allowed(pir_save_nonbusiness_day('2025-12-25', 'designated', 'Christmas', 'Board'))
        and not t_allowed(pir_save_nonbusiness_day('2025-12-29', 'designated', 'Again', 'Board')), 'A weekend, a holiday and a day already entered are refused');
select t_ok((select bool_and(t_allowed(pir_save_nonbusiness_day(d::date, 'designated', 'Closed', 'Board, June 16, 2025, item 9'))) from generate_series('2025-03-10'::date, '2025-03-19', '1 day') d where extract(isodow from d) < 6),
            'Eight more days in 2025 bring the year to ten');
select t_ok(not t_allowed(pir_save_nonbusiness_day('2025-03-20', 'designated', 'An eleventh', 'Board')) and t_allowed(pir_save_nonbusiness_day('2026-03-20', 'designated', 'Next year', 'Board, June 16, 2025, item 9')),
            'An eleventh designated day in one calendar year is refused; the next year starts its own count');
select t_ok(not t_allowed(pir_save_nonbusiness_day('2026-04-03', 'optional holiday', 'Spring holiday')) and t_allowed(pir_save_nonbusiness_day('2026-04-03', 'optional holiday', 'Good Friday'))
        and not pg_temp.isbd('2026-04-03'), 'An optional holiday must be one §662.003(c) names, and is a nonbusiness day once the district enters it');
select t_ok(t_allowed(pir_save_nonbusiness_day('2026-07-03', 'observed holiday', null)) and not pg_temp.isbd('2026-07-03')
        and t_allowed(pir_save_nonbusiness_day('2027-07-05', 'observed holiday', null)) and not t_allowed(pir_save_nonbusiness_day('2026-07-06', 'observed holiday', null))
        and not t_allowed(pir_save_nonbusiness_day('2026-07-10', 'observed holiday', null)),
            'An observed holiday is only the Friday before a Saturday holiday or the Monday after a Sunday one');
select t_ok(not t_allowed(pir_remove_nonbusiness_day('2026-03-20', '')) and t_allowed(pir_remove_nonbusiness_day('2026-03-20', 'Entered in error')), 'A day is removed only with a reason');
select t_ok(pg_temp.isbd('2026-03-20') and not exists (select 1 from jsonb_array_elements(pir_legal() -> 'days') x where x ->> 'day' = '2026-03-20'), 'A removed day is a business day again and leaves the list');

-- ===== the dates on a request =====
select pg_temp.as_user(:'CLK');
insert into ids select 'a', pg_temp.mk('2025-11-14');
select pg_temp.as_user(:'SPC');
select t_ok((select pg_temp.d(id, 'tx.pia.ten_day_certify') ->> 'due' = '2025-12-02' and pg_temp.d(id, 'tx.pia.ten_day_certify') ->> 'state' = 'passed'
               and pg_temp.d(id, 'tx.pia.ten_day_certify') ->> 'citation' ~ '552\.221\(d\)' and jsonb_array_length(pg_temp.d(id, 'tx.pia.ten_day_certify') -> 'ways') = 5 from ids where name = 'a'),
            'A request received November 14, 2025 shows December 2 as its 10th business day, passed with nothing recorded, with the five ways to meet it and the law behind each');
select t_ok((select pg_temp.d(id, 'tx.pia.ruling_submission') is null and pg_temp.d(id, 'tx.pia.clarification') is null from ids where name = 'a'), 'Dates that depend on a step are not shown until the step is recorded');
select t_ok((select not t_allowed(pir_record_event(id, 'Ruling requested', (now() + interval '2 days')::date)) and not t_allowed(pir_record_event(id, 'Ruling requested', '2025-11-13'))
               and not t_allowed(pir_record_event(id, 'Ruling requested', null)) and not t_allowed(pir_record_event(id, 'Sent a carrier pigeon', '2025-11-20')) from ids where name = 'a'),
            'A step needs a known kind and the day it happened: not in the future, not before the request arrived');
select pg_temp.as_user(:'CLK');
select t_ok((select not t_allowed(pir_record_event(id, 'Ruling requested', '2025-12-01')) from ids where name = 'a'), 'A Clerk does not record a step on the clock');
select pg_temp.as_user(:'SPC');
select t_ok((select t_allowed(pir_record_event(id, 'Ruling requested', '2025-12-01', '{"reference": "PIR-A"}')) from ids where name = 'a'), 'A Specialist records that a decision was asked for on December 1');
select t_ok((select pg_temp.d(id, 'tx.pia.ten_day_certify') ->> 'state' = 'met' and pg_temp.d(id, 'tx.pia.ten_day_certify') ->> 'met_by' = 'Ruling requested' and (pg_temp.d(id, 'tx.pia.ten_day_certify') ->> 'late')::boolean = false
               and pg_temp.d(id, 'tx.pia.ruling_request') ->> 'due' = '2025-12-02' and pg_temp.d(id, 'tx.pia.ruling_tell_requestor') ->> 'state' = 'passed'
               and pg_temp.d(id, 'tx.pia.ruling_submission') ->> 'due' = '2025-12-09' and pg_temp.d(id, 'tx.pia.ruling_comments_copy') ->> 'due' = '2025-12-09' from ids where name = 'a'),
            'Asking on December 1 meets the 10th day; telling the requestor is still owed by December 2, and the submission and the copy of the comments by December 9 (§552.301(b), (d), (e), (e-1))');
-- 45 business days from December 1, 2025: December has 17 left after the 1st (less the 24th, 25th, 26th, 29th, 30th), January 20 (less the 1st and 19th), and 8 into February
select t_ok((select pg_temp.d(id, 'tx.pia.ag_decision') ->> 'due' = '2026-02-11' and pg_temp.d(id, 'tx.pia.ag_decision') ->> 'who' = 'attorney general' from ids where name = 'a'),
            'The Attorney General''s 45th business day is shown as the Attorney General''s date (§552.306(a))');
select t_ok((select t_allowed(pir_record_event(id, 'Requestor told of ruling request', '2025-12-03')) and (pg_temp.d(id, 'tx.pia.ruling_tell_requestor') ->> 'late')::boolean
               and pg_temp.d(id, 'tx.pia.ruling_tell_requestor') ->> 'state' = 'met' from ids where name = 'a'), 'A step recorded a day after its date is shown as met, and late');
select t_ok((select t_allowed(pir_record_event(id, 'AG asked for more', '2025-12-15')) and pg_temp.d(id, 'tx.pia.ag_more_info') ->> 'due' = '2025-12-22' and pg_temp.d(id, 'tx.pia.ag_more_info') ->> 'unit' = 'calendar_day' from ids where name = 'a'),
            'The Attorney General''s request for more is answered by the seventh calendar day (§552.303(d))');
select t_ok((select t_allowed(pir_record_event(id, 'AG decision received', '2026-02-09', '{"decision": "OR2026-00001", "issued_on": "2026-02-06"}'))
               and pg_temp.d(id, 'tx.pia.after_decision') ->> 'due' = '2026-03-08' and pg_temp.d(id, 'tx.pia.suit') ->> 'due' = '2026-03-11' and pg_temp.d(id, 'tx.pia.suit_defense') ->> 'due' = '2026-02-19'
               and (pg_temp.d(id, 'tx.pia.suit') ->> 'optional')::boolean from ids where name = 'a'),
            'After a decision: 30 days from the day it was issued to act, 30 calendar days from receipt to sue, 10 to keep the officer''s defense (§552.306(d), §552.324(b), §552.353(b)(3))');
select t_ok((select t_allowed(pir_record_event(id, 'Third party involved', '2025-11-17', '{"party": "Apex Roofing (demo)"}')) and pg_temp.d(id, 'tx.pia.third_party_notice') ->> 'due' = '2025-12-02'
               and not t_allowed(pir_record_event(id, 'Third party involved', '2025-11-17')) from ids where name = 'a'), 'A third party''s notice is owed by the 10th business day once someone records that one is involved, and the step needs to say who');

-- an entry made by mistake
select t_ok((select not t_allowed(pir_correct_event(pg_temp.ev_id(ids.id, 'AG asked for more'), 'Wrong request')) from ids where name = 'a'), 'A Specialist does not correct an entry');
select pg_temp.as_user(:'MGR');
select t_ok((select t_allowed(pir_correct_event(pg_temp.ev_id(ids.id, 'AG asked for more'), 'Entered on the wrong request')) and pg_temp.d(id, 'tx.pia.ag_more_info') is null
               and pg_temp.ev_count(ids.id, 'AG asked for more') = 1
               and not t_allowed(pir_correct_event(pg_temp.ev_id(ids.id, 'AG asked for more'), 'Again')) from ids where name = 'a'),
            'A Manager corrects it with a reason: the entry stays in the history, stops counting, and cannot be corrected twice');

-- ===== the requestor's periods =====
select pg_temp.as_user(:'CLK');
insert into ids select 'b', pg_temp.mk('2025-12-12', '{"requestor_address": "PO Box 12, Demo, TX"}');
insert into ids select 'c', pg_temp.mk('2025-12-12', '{"channel": "Email", "requestor_email": "pat@example.org"}');
select pg_temp.as_user(:'SPC');
select t_ok((select pg_temp.d(id, 'tx.pia.ten_day_certify') ->> 'due' = '2026-01-05' from ids where name = 'b'), 'A request''s dates use the district''s designated days');
select t_ok((select not t_allowed(pir_record_event(id, 'Clarification sent', '2025-12-15')) from ids where name = 'b'), 'A request to clarify must say how it was sent and whether it stated the consequences');
select t_ok((select t_allowed(pir_record_event(id, 'Clarification sent', '2025-12-15', '{"method": "Email to another address the requestor gave", "consequences_stated": "Yes"}'))
               and pg_temp.d(id, 'tx.pia.clarification') ->> 'due' = '2026-02-14' and pg_temp.d(id, 'tx.pia.clarification') ->> 'who' = 'requestor'
               and (pg_temp.rq(id) ->> 'status') = 'Awaiting requestor' and pg_temp.d(id, 'tx.pia.ten_day_certify') ->> 'due' = '2026-01-05' from ids where name = 'b'),
            'A request to clarify sent December 15 gives the requestor until the 61st day, February 14; the district''s own 10th day does not move, because the statute read does not say it does');
select pg_temp.as_user(:'MGR');
select t_ok((select not t_allowed(pir_withdraw_by_rule(id, 'tx.pia.clarification')) and (pg_temp.rq(id) ->> 'status') = 'Awaiting requestor' from ids where name = 'b'),
            'The request gave a mailing address and the clarification did not go there by certified mail, so it is not withdrawn by rule (§552.222(f))');
select pg_temp.as_user(:'SPC');
select t_ok((select t_allowed(pir_record_event(id, 'Clarification sent', '2025-12-15', '{"method": "Email to the address the request came from", "consequences_stated": "No"}')) from ids where name = 'c'), 'A clarification is sent by email on an emailed request');
select pg_temp.as_user(:'MGR');
select t_ok((select not t_allowed(pir_withdraw_by_rule(id, 'tx.pia.clarification')) from ids where name = 'c'), 'It did not state the consequences, so it is not withdrawn by rule (§552.222(e))');
select pg_temp.as_user(:'SPC');
select t_ok((select t_allowed(pir_record_event(id, 'Clarification sent', '2025-12-16', '{"method": "Email to the address the request came from", "consequences_stated": "Yes"}'))
               and pg_temp.d(id, 'tx.pia.clarification') ->> 'due' = '2026-02-15' from ids where name = 'c'), 'A second clarification, sent properly, counts from its own day');
select pg_temp.as_user(:'MGR');
select t_ok((select not t_allowed(pir_withdraw_by_rule(id, 'tx.pia.ten_day_certify')) and t_allowed(pir_withdraw_by_rule(id, 'tx.pia.clarification', 'No reply was received.'))
               and pg_temp.rq(id) ->> 'status' = 'Withdrawn' and pg_temp.rq(id) ->> 'close_reason' = 'Considered withdrawn: no answer to a request to clarify'
               and pg_temp.ev_detail(ids.id, 'Withdrawn') ~ '552\.222' from ids where name = 'c'),
            'With the date passed and every condition on record, a Manager records the withdrawal, with the subsection in the history; no other rule withdraws a request');

select pg_temp.as_user(:'CLK');
insert into ids select 'e', pg_temp.mk('2025-11-14');
select pg_temp.as_user(:'SPC');
select t_ok((select not t_allowed(pir_record_event(id, 'Deposit required', '2025-11-18', '{"amount": "250"}')) and not t_allowed(pir_record_event(id, 'Deposit received', '2025-11-25')) from ids where name = 'e'),
            'A deposit is not recorded as required before the itemized statement, nor as received before it was required (§552.263(a)(1))');
select t_ok((select t_allowed(pir_record_event(id, 'Cost estimate sent', '2025-11-17', '{"amount": "250"}')) and pg_temp.d(id, 'tx.pia.estimate_response') ->> 'due' = '2025-12-03'
               and t_allowed(pir_record_event(id, 'Cost estimate answered', '2025-11-18', '{"answer": "Accepted the charges"}')) and pg_temp.d(id, 'tx.pia.estimate_response') ->> 'state' = 'met' from ids where name = 'e'),
            'A cost estimate sent November 17 is answered within 10 business days, by December 3 (§552.2615(b))');
select t_ok((select t_allowed(pir_record_event(id, 'Deposit required', '2025-11-18', '{"amount": "250"}')) and pg_temp.d(id, 'tx.pia.deposit') ->> 'due' = '2025-12-04' and pg_temp.d(id, 'tx.pia.deposit') ->> 'wording' = 'before'
               and pg_temp.d(id, 'tx.pia.ten_day_certify') ->> 'due' = '2025-12-02' from ids where name = 'e'), 'A deposit required November 18 shows December 4 with the statute''s own word, "before"');
select t_ok((select t_allowed(pir_record_event(id, 'Deposit received', '2025-11-25')) and pg_temp.rq(id) -> 'start' ->> 'day' = '2025-11-25' and pg_temp.rq(id) -> 'start' ->> 'citation' ~ '552\.263\(e\)'
               and pg_temp.d(id, 'tx.pia.ten_day_certify') ->> 'due' = '2025-12-11' from ids where name = 'e'),
            'When the required deposit arrives November 25 the request is considered received that day, and the 10th business day becomes December 11 (§552.263(e))');

select pg_temp.as_user(:'CLK');
insert into ids select 'f', pg_temp.mk('2025-11-14');
select pg_temp.as_user(:'SPC');
select t_ok((select t_allowed(pir_record_event(id, 'Programming or manipulation needed', '2025-11-17')) and pg_temp.d(id, 'tx.pia.programming_statement') ->> 'due' = '2025-12-04'
               and pg_temp.d(id, 'tx.pia.programming_statement') ->> 'unit' = 'calendar_day' from ids where name = 'f'), 'A request that needs programming gets its written statement within 20 days, counted as calendar days (§552.231(c))');
select t_ok((select t_allowed(pir_record_event(id, 'Programming extension noticed', '2025-12-01')) and pg_temp.d(id, 'tx.pia.programming_statement') ->> 'due' = '2025-12-14'
               and t_allowed(pir_record_event(id, 'Programming statement sent', '2025-12-10')) and pg_temp.d(id, 'tx.pia.programming_statement') ->> 'state' = 'met'
               and pg_temp.d(id, 'tx.pia.programming_response') ->> 'due' = '2026-01-09' from ids where name = 'f'),
            'Written notice inside the 20 days adds 10; the requestor then has 30 days to say how to proceed (§552.231(c), (d))');

-- ===== rules not in force, paused, and unconfirmed =====
select pg_temp.as_user(:'CLK');
insert into ids select 'g', pg_temp.mk('2025-08-20');
select pg_temp.as_user(:'SPC');
select t_ok((select pg_temp.d(id, 'tx.pia.ten_day_certify') ->> 'due' is null and pg_temp.d(id, 'tx.pia.ten_day_certify') ->> 'state' = 'not counted'
               and pg_temp.d(id, 'tx.pia.ten_day_certify') ->> 'why' ~ 'Pause and confirm' and pg_temp.d(id, 'tx.pia.ten_day_certify') ->> 'why' ~ 'September 1, 2025' from ids where name = 'g'),
            'A request received before the section last changed gets no date: the earlier wording was not read');
select t_ok(not t_allowed(pir_set_reading('tx.pia.deposit', 'paused', 'Counsel is reviewing the word "before".')) and pg_temp.rd_count() = 0, 'The Public Information Office does not confirm or pause a reading');
select pg_temp.as_user(:'DIR');
select t_ok(not t_allowed(pir_set_reading('tx.pia.ten_day_certify', 'confirmed')), 'Not even its Director: only the district''s legal counsel');
select pg_temp.as_user(:'LAW');
select t_ok(not t_allowed(pir_set_reading('tx.pia.deposit', 'paused', '  ')) and not t_allowed(pir_set_reading('tx.pia.exceptions', 'confirmed')) and not t_allowed(pir_set_reading('tx.pia.nothing', 'confirmed')),
            'A pause needs its reason, and a rule that was never read cannot be confirmed');
select t_ok(t_allowed(pir_set_reading('tx.pia.deposit', 'paused', 'Counsel is reviewing the word "before".')) and t_allowed(pir_set_reading('tx.pia.ten_day_certify', 'confirmed')),
            'Counsel pauses one rule and confirms another');
select t_ok((select pg_temp.d(id, 'tx.pia.deposit') ->> 'due' is null and pg_temp.d(id, 'tx.pia.deposit') ->> 'why' ~ 'Counsel is reviewing' and pg_temp.d(id, 'tx.pia.ten_day_certify') ->> 'reading' = 'confirmed'
               and pg_temp.d(id, 'tx.pia.estimate_response') ->> 'reading' = 'unconfirmed' from ids where name = 'e'),
            'A paused rule counts nothing and shows counsel''s reason; a confirmed rule says so; the rest say they are not yet confirmed');
select t_ok((select (params ->> 'count')::int = 10 from pir_rules where key = 'tx.pia.deposit') and pir_legal() is not null and (select bool_or(r ->> 'reading' = 'paused') from jsonb_array_elements(pir_legal() -> 'rules') r),
            'Pausing changes nothing in the register, and counsel sees the Legal screen without a role in the office');
select t_ok(t_allowed(pir_set_reading('tx.pia.deposit', 'unconfirmed')) and pg_temp.rd_count() = 3, 'A reading is changed by adding another; the earlier ones stay');
reset role;
do $$ begin
  begin update pir_readings set decision = 'confirmed'; raise exception 'edited';
  exception when check_violation then null; end;
  begin delete from pir_readings; raise exception 'deleted';
  exception when check_violation then null; end;
end $$;
select t_ok(true, 'A reading is never edited or removed, even by the database owner');
select t_ok((select count(*) = 1 from pir_nonbusiness_days where day = '2026-03-20' and removed_at is not null and removed_reason = 'Entered in error'), 'A removed day keeps its row, with who removed it and why');
set role authenticated;

-- ===== the lists, and who reads =====
select pg_temp.as_user(:'CLK');
insert into ids select 'h', (pir_intake(jsonb_build_object('request_text', 'The current bell schedule for every campus.', 'channel', 'In person', 'received_at', now() - interval '1 hour')) ->> 'id')::uuid;
select t_ok((select r -> 'tenth' ->> 'state' = 'open' and (r -> 'tenth' ->> 'left')::int = 10 from jsonb_array_elements(pir_request_list('open') -> 'requests') r, ids where name = 'h' and r ->> 'id' = ids.id::text),
            'A request received today has ten business days left');
select t_ok((pir_overview() -> 'counts' ->> 'tenth_passed')::int = (select count(*) from jsonb_array_elements(pir_request_list('passed') -> 'requests'))
        and (pir_overview() -> 'counts' ->> 'tenth_passed')::int >= 1 and (pir_overview() -> 'counts' ->> 'tenth_not_counted')::int = 1
        and (select count(*) = 0 from jsonb_array_elements(pir_request_list('soon') -> 'requests')),
            'The overview counts the open requests whose 10th business day passed with nothing recorded, and the count opens the same requests');
select t_ok((pir_postmark_received('2025-11-25') ->> 'due') = '2025-12-02', 'A mailed request with no provable receipt date: the third business day after a November 25 postmark is December 2 (§552.301(a-1))');
select t_ok((select jsonb_array_length(pir_legal() -> 'holidays') = 34 and (pir_legal() -> 'designated' ->> 'max')::int = 10 and jsonb_array_length(pir_legal() -> 'legal_admins') = 1), 'The Legal screen lists this year''s and next year''s holidays, the district''s days and who its counsel is');
select pg_temp.as_user(:'OUT');
select t_ok(pir_legal() is null and pir_overview() is null and pir_postmark_received('2025-11-25') is null and not t_allowed(pir_save_nonbusiness_day('2026-05-01', 'designated', 'x', 'Board'))
        and (select not t_allowed(pir_record_event(id, 'Made available', current_date)) from ids where name = 'h'), 'Staff outside the office read none of it and record nothing');

-- ===== the wall =====
reset role;
select t_ok((select count(*) >= 5 from audit_log where action like 'pir.%' and outcome = 'Denied'), 'Refusals are logged');
select t_ok(pg_temp.nb_count() >= 13 and pg_temp.rd_count() = 3, 'This district has its days and its readings');
insert into organizations (id, name, slug) values ('b0000000-0000-0000-0000-00000000000b', 'Other ISD (synthetic)', 'other-pir');
select set_config('k12.org', 'b0000000-0000-0000-0000-00000000000b', false);
select t_ok(_pir_add_business_days('2025-12-12', 10) = '2025-12-31' and pg_temp.nb_count() = 0 and pg_temp.rd_count() = 0,
            'Another district has its own calendar and readings: the same law, none of this district''s days');
