-- 0808: after the favorites have had their time a sub job reaches everyone who can take it, a group at a time, and stops when it is taken.
-- Everyone here is made up; no message leaves the database.
\i stacks/people/tests/hr_group_setup.sql
reset role;
insert into org_units (id, name, kind, reports_to, location) values ('campus_rbe', 'Riverbend Elementary', 'campus', 'cao', t_rec('location', 'RBE')) on conflict do nothing;
insert into role_assignments (person_id, department_id, role) values (:'PRIN', 'campus_rbe', 'Principal');
select (now() at time zone _tz())::date as today, t_rec('location', 'RBE') as rbe \gset
update settings set value = '"00:00"' where org_id = :'A' and key in ('subs_quiet_start', 'subs_quiet_end');   -- no quiet hours, whatever time this runs
update settings set value = '2' where org_id = :'A' and key = 'subs_group_size';
-- s1 favorite, s2 worked here before, s3 and s4 can take it, s5 not cleared, s6 not active, s7 takes other jobs, s8 kept away, s9 booked that day, s10 has no sign-in
create function pg_temp.s(n int) returns uuid language sql as $$ select ('00000000-0000-0000-0000-0000000001' || lpad(n::text, 2, '0'))::uuid $$;
insert into auth.users (id) select pg_temp.s(n) from generate_series(1, 9) n;
insert into people (id, auth_user_id, full_name, title, level, employee_id, email) select pg_temp.s(n), case when n < 10 then pg_temp.s(n) end, 'Sub ' || n, 'Substitute', 1, 'S-' || n, 's' || n || '@example.org' from generate_series(1, 10) n;
insert into sub_profiles (person, kinds, status, cleared_on, blocked_campuses, sms_ok)
  select pg_temp.s(n), case when n = 7 then array['Custodian'] else array['Teacher'] end, case when n = 6 then 'Inactive' else 'Active' end, case when n <> 5 then :'today'::date - 100 end,
         case when n = 8 then array[:'rbe'::uuid] else '{}' end, false from generate_series(1, 10) n;
insert into sub_favorites (sub, campus) values (pg_temp.s(1), :'rbe');
insert into sub_jobs (job_no, campus, kind, title, starts, ends, status, assigned_sub) values
  ('OLD', :'rbe', 'Teacher', 'Grade 1', :'today'::date - 30, :'today'::date - 30, 'Filled', pg_temp.s(2)),
  ('BUSY', :'rbe', 'Teacher', 'Grade 2', :'today'::date + 5, :'today'::date + 5, 'Filled', pg_temp.s(9));
insert into push_subscriptions (person, endpoint, p256dh, auth) values (pg_temp.s(3), 'https://push.example.org/3', repeat('k', 87), repeat('a', 22));
insert into sub_jobs (id, job_no, campus, kind, title, starts, ends, status, stage, favorites_until) values
  ('00000000-0000-0000-0000-0000000000c1', 'SJ-1', :'rbe', 'Teacher', 'Grade 3', :'today'::date + 5, :'today'::date + 5, 'Open', 'Favorites', now() + interval '30 minutes');
\set J '00000000-0000-0000-0000-0000000000c1'
create function pg_temp.told() returns text language sql as $$ select coalesce(string_agg(replace(p.full_name, 'Sub ', ''), ',' order by p.employee_id), '') from sub_offers o join people p on p.id = o.sub where o.job = '00000000-0000-0000-0000-0000000000c1' $$;

-- ===== The favorites first =====
select set_config('k12.org', '', false);
select sub_sweep_all();
select set_config('k12.org', :'A', false);
select t_ok(pg_temp.told() = '1', 'The timer finds the district by itself, and only the favorite is told at first');
select sub_sweep_all(); select set_config('k12.org', :'A', false);
select t_ok(pg_temp.told() = '1' and (select count(*) from email_outbox where kind = 'sub_offer') = 1, 'Another run tells nobody new and nobody twice');

-- ===== Then everyone who can take it, in groups =====
update sub_jobs set favorites_until = now() - interval '1 minute', next_offers_at = now() - interval '1 minute' where id = :'J';
select sub_sweep_all(); select set_config('k12.org', :'A', false);
select t_ok((select count(*) from sub_offers where job = :'J') = 3 and pg_temp.told() like '%2%', 'When their time is up the job goes to the next two, first the one who has worked there');
select t_ok((select next_offers_at between now() + interval '14 minutes' and now() + interval '16 minutes' and not all_told from sub_jobs where id = :'J'), 'The next group waits the minutes Human Resources set');
select sub_sweep_all(); select set_config('k12.org', :'A', false);
select t_ok((select count(*) from sub_offers where job = :'J') = 3, 'and nothing goes out before that');
set role authenticated; select pg_temp.as_(:'PRIN');
select t_ok(jsonb_path_exists(campus_fill_board(:'today'::date, :'today'::date + 10), '$.jobs[*] ? (@.job_no == "SJ-1" && @.next_group like_regex "M$" && @.all_told == false)'), 'The office sees when the next group is told');
reset role;
update sub_jobs set next_offers_at = now() - interval '1 minute' where id = :'J';
select sub_sweep_all(); select set_config('k12.org', :'A', false);
update sub_jobs set next_offers_at = now() - interval '1 minute' where id = :'J';
select sub_sweep_all(); select set_config('k12.org', :'A', false);
select t_ok(pg_temp.told() = '1,10,2,3,4', 'In the end everyone who can take it is told, and nobody else: not cleared, not active, another kind of job, kept away, already booked');
select t_ok((select all_told and next_offers_at > now() + interval '55 minutes' from sub_jobs where id = :'J'), 'The timer then leaves the job alone for an hour');

-- ===== What they are told, and how =====
select t_ok((select count(*) = 1 and min(title) = 'Sub job: Grade 3, ' || to_char(:'today'::date + 5, 'Dy Mon FMDD') and min(body) like 'Riverbend Elementary, %The first substitute to accept gets it.' and min(link) = '#/campus/sub-jobs' from notifications where person = pg_temp.s(3) and topic = 'people.sub_offer'), 'A sub with a sign-in has it in the app once, in plain words');
select t_ok((select count(*) = 1 and min(o.body) = 'A sub job is open for you' from push_outbox o join push_subscriptions s on s.id = o.subscription where s.person = pg_temp.s(3)), 'and on the phone, with no names or places on the locked screen');
select t_ok((select channels = '{Email,App,Phone}' from sub_offers where job = :'J' and sub = pg_temp.s(3)) and (select channels = '{Email,App}' from sub_offers where job = :'J' and sub = pg_temp.s(4)), 'The record says which ways it went');
begin;
update organizations set kind = 'district' where id = :'A';
select t_ok(_sub_notice(pg_temp.s(10), 'people.sub_offer', '{}') = '{}' and _sub_notice(pg_temp.s(4), 'people.sub_offer', '{}') = '{App}', 'In a real district a sub who has never signed in gets the email only');
rollback;

-- ===== Someone takes it =====
set role authenticated; select pg_temp.as_(pg_temp.s(3));
select t_ok(t_allowed(sub_accept(:'J')), 'A sub from a later group accepts');
reset role;
update sub_jobs set next_offers_at = now() - interval '1 minute' where id = :'J';
select count(*) as before from sub_offers \gset
select sub_sweep_all(); select set_config('k12.org', :'A', false);
select t_ok((select count(*) from sub_offers) = :before, 'Once it is taken nobody else is told');
select t_ok((select count(*) = 1 from notifications where person = pg_temp.s(3) and topic = 'people.sub_change' and title like 'You have the job: Grade 3,%'), 'The sub who has it is told so');

-- ===== It opens again =====
set role authenticated; select pg_temp.as_(pg_temp.s(3));
select t_ok(t_allowed(sub_drop(:'J', 'Sick child')), 'The sub cancels in time');
reset role;
select t_ok(not exists (select 1 from sub_offers where job = :'J' and response = 'Taken') and (select count(*) from sub_offers where job = :'J' and response is null) = 2, 'and the first group hears that it is open again');
select t_ok((select count(*) = 1 from sub_offers where job = :'J' and sub = pg_temp.s(2) and response is null), 'starting again with the one who has worked there');

-- ===== Everyone in a group passes =====
select t_ok((select next_offers_at > now() + interval '10 minutes' from sub_jobs where id = :'J'), 'The next group is set for later');
update sub_offers set token_hash = encode(sha256(convert_to(:'A' || '.' || repeat('x', 50) || row_no, 'UTF8')), 'hex') from (select id as oid, row_number() over (order by id) as row_no from sub_offers where job = :'J' and response is null) z where z.oid = sub_offers.id;
select sub_offer_respond(:'A' || '.' || repeat('x', 50) || '1', 'decline');
select t_ok((select next_offers_at > now() from sub_jobs where id = :'J'), 'One of two passes: the other still has their time');
select sub_offer_respond(:'A' || '.' || repeat('x', 50) || '2', 'decline');
select t_ok((select next_offers_at <= now() from sub_jobs where id = :'J'), 'Both pass: the next group goes on the next run');

-- ===== The office cancels a booked job =====
select _sub_take(:'J', pg_temp.s(4), 'Office');
select _sub_cancel(:'J', 'School closed');
select t_ok((select count(*) = 1 from notifications where person = pg_temp.s(4) and title like 'Job cancelled:%' and body like '%You don''t need to come in.'), 'A booked sub is told when the office cancels');

-- ===== Today's job, quiet hours, the switch, and one nobody took =====
insert into sub_jobs (id, job_no, campus, kind, title, starts, ends, start_time, end_time, status) values
  ('00000000-0000-0000-0000-0000000000c2', 'SJ-2', :'rbe', 'Teacher', 'Grade 4', :'today'::date, :'today'::date, '00:00', '23:59', 'Open'),
  ('00000000-0000-0000-0000-0000000000c3', 'SJ-3', :'rbe', 'Teacher', 'Grade 5', :'today'::date + 9, :'today'::date + 9, '07:30', '15:30', 'Open'),
  ('00000000-0000-0000-0000-0000000000c4', 'SJ-4', :'rbe', 'Teacher', 'Grade 6', :'today'::date - 1, :'today'::date - 1, '07:30', '15:30', 'Open');
select t_ok(_sub_dispatch('00000000-0000-0000-0000-0000000000c2') > 2, 'A job that starts today goes to everyone at once');
update settings set value = to_jsonb(to_char((now() at time zone _tz()) - interval '1 hour', 'HH24:MI')) where org_id = :'A' and key = 'subs_quiet_start';
update settings set value = to_jsonb(to_char((now() at time zone _tz()) + interval '3 hours', 'HH24:MI')) where org_id = :'A' and key = 'subs_quiet_end';
delete from push_outbox;
select _sub_offer((select j from sub_jobs j where job_no = 'SJ-3'), pg_temp.s(3), 'Everyone');
select t_ok((select bool_and(next_try_at > now() + interval '2 hours') and count(*) = 1 from push_outbox), 'In quiet hours the phone waits, as the email does');
select t_ok((select next_try_at > now() + interval '2 hours' from email_outbox where kind = 'sub_offer' and to_email = 's3@example.org' order by created_at desc, next_try_at desc limit 1), 'and the email still does');
update settings set value = 'false' where org_id = :'A' and key = 'subs_notices_on';
delete from notifications;
select _sub_offer((select j from sub_jobs j where job_no = 'SJ-3'), pg_temp.s(4), 'Everyone');
select t_ok(not exists (select 1 from notifications) and (select channels = '{Email}' from sub_offers where job = '00000000-0000-0000-0000-0000000000c3' and sub = pg_temp.s(4)), 'With the notices off only the email goes');
select sub_sweep_all(); select set_config('k12.org', :'A', false);
select t_ok((select status = 'Unfilled' from sub_jobs where job_no = 'SJ-4'), 'A job nobody took is marked Unfilled, so the missed count is true');
select t_ok(not has_function_privilege('authenticated', 'sub_sweep_all()', 'execute') and not has_function_privilege('authenticated', '_sub_notice(uuid,text,jsonb,timestamptz)', 'execute'), 'Nobody signed in can run the timer');
insert into sub_jobs (id, job_no, campus, kind, title, starts, ends, status, stage, favorites_until) values
  ('00000000-0000-0000-0000-0000000000c5', 'SJ-5', :'rbe', 'Teacher', 'Grade 1', :'today'::date + 12, :'today'::date + 12, 'Open', 'Favorites', now() + interval '30 minutes');
select _sub_dispatch('00000000-0000-0000-0000-0000000000c5');
set role authenticated; select pg_temp.as_(:'PRIN');
select t_ok((campus_job_action('00000000-0000-0000-0000-0000000000c5', 'resend') ->> 'offered')::int = 2, 'The office can tell the next group without waiting for the favorites');
