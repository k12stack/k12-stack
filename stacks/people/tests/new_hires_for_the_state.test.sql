-- 0874: who the State has to hear about and by when, that no number shows, and that it is off in a real district. Everyone here is made up.
\i stacks/people/tests/hr_group_setup.sql
reset role;
select set_config('k12.sis_key', repeat('k', 40), false), set_config('k12.numbers_key', repeat('n', 40), false);
update organizations set kind = 'sandbox' where id = :'A';
select (now() at time zone _tz())::date as today \gset
create function pg_temp.scr(r text default null) returns text language sql as $$ select shared_screen('hr', 'New hires', r)::text $$;
delete from onboarding_items; delete from staff_departures;
select _hire_papers(:'TINA', :'today'::date - 3);
select t_ok((select due = :'today'::date - 3 + 20 and not back from hire_reports where person = :'TINA'), 'A new hire is due twenty calendar days after the first day');
insert into staff_departures (person, last_day, ends_at, status) values (:'NED', :'today'::date - 100, now() - interval '100 days', 'Rehired'), (:'OTTO', :'today'::date - 30, now() - interval '30 days', 'Rehired');
select _hire_papers(:'NED', :'today'::date - 1), _hire_papers(:'OTTO', :'today'::date - 1);
select t_ok((select back from hire_reports where person = :'NED') and not exists (select 1 from hire_reports where person = :'OTTO'), 'Someone back after sixty days is reported again, and someone back sooner is not');
select id as r from hire_reports where person = :'TINA' \gset
set role authenticated; select pg_temp.as_(:'CLERK');
select t_ok(pg_temp.scr() ~ 'To report to the State' and pg_temp.scr() ~ 'Not on file yet: their Social Security number' and pg_temp.scr() ~ 'sends nothing', 'The list says who, by when, and what is missing');
select t_ok(not t_allowed(mark_new_hire_reported(:'r', :'today'::date, 'Mail')), 'A clerk reads it');
reset role; insert into locked_numbers (person, kind, cipher, last4, tin_type) values (:'TINA', 'tax', '\x00', '3456', 'ssn'); set role authenticated; select pg_temp.as_(:'SPEC');
select t_ok(pg_temp.scr(:'TINA') !~ '3456' and pg_temp.scr(:'TINA') ~ 'To report to the State', 'No digit of a number shows, only whether one is there');
select t_ok(mark_new_hire_reported(:'r', :'today'::date + 1, 'Mail') ->> 'reason' ~ 'the day' and mark_new_hire_reported(:'r', :'today'::date, 'Pigeon') ->> 'reason' ~ 'how' and mark_new_hire_reported(:'r', :'today'::date, 'Mail', '666-12-3456') ->> 'reason' ~ 'Social Security', 'The day, the way and the State''s own number are checked');
select t_ok(t_allowed(mark_new_hire_reported(:'r', :'today'::date, 'The State''s website', 'FILE-7781')) and mark_new_hire_reported(:'r', :'today'::date, 'Mail') ->> 'reason' ~ 'was reported', 'A specialist writes down that it was reported, once');
select t_ok(pg_temp.scr() ~ 'FILE-7781' and pg_temp.scr() ~ 'Sid Specialist', 'with the State''s number, and who wrote it');
reset role; delete from notifications; update hire_reports set due = :'today'::date + 4 where person = :'NED';
select _daily_newhire_notices(), _daily_newhire_notices();
select t_ok((select count(*) = 1 and bool_and(body ~ 'Ned Newhire') from notifications where person = :'SPEC' and topic = 'people.newhire_report'), 'Human Resources hears five days before one is due, once');
update organizations set kind = 'district' where id = :'A'; delete from hire_reports;
select _hire_papers(:'TINA', :'today'::date - 2);
select t_ok(not exists (select 1 from hire_reports), 'In a real district nothing is listed');
set role authenticated; select pg_temp.as_(:'SPEC'); select t_ok(pg_temp.scr() ~ 'State is off for this district', 'and the page says why');
