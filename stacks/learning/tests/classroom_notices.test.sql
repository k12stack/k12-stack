-- fixture: none
-- Notices about classes (0680): who is told what, one at a time, never in quiet hours, by each person's own choice, and never a
-- name, a grade or an amount in what leaves the district.
\i stacks/learning/tests/classroom_setup.sql
reset role;
create function pg_temp.set_to(p_key text, p_value jsonb) returns void language sql security definer as $$ update settings set value = p_value where key = p_key $$;
create function pg_temp.n(p text) returns int language plpgsql security definer as $$ declare i int; begin execute p into i; return i; end $$;
-- A time of day in the district, some days from today. Everything below happens on fixed days, whatever today is.
create function pg_temp.at_(p_days int, p_time text) returns timestamptz language sql as $$ select ((date_trunc('week', now() at time zone _tz())::date - 7 + p_days) + p_time::time) at time zone _tz() $$;
create function pg_temp.counts(p_who uuid) returns jsonb language sql security definer as $$ select counts from class_notices where coalesce(student, guardian, person) = p_who order by changed_at desc limit 1 $$;
grant execute on function pg_temp.at_(int, text) to authenticated;
-- Monday of last week is day 0
set role authenticated;
select who(:'TCH');
select save_assignment(:'cls', 'Essay on rivers', 'Write a page', 'Daily work', 10, null, current_date + 5, '{}', true) ->> 'id' as w1 \gset
select save_assignment(:'cls', 'Due soon', 'Six problems', 'Daily work', 10, null, current_date + 5, '{}', true) ->> 'id' as w2 \gset
select who(:'SA'); select submit_work(:'w1', 'My page');
select who(:'TCH'); select return_work(:'w1', :'AVA', 'Add a map, Ava');
reset role;
update events set created_at = pg_temp.at_(-20, '10:00') where name = 'learning.assignment.published';
update assignments set due_at = pg_temp.at_(2, '16:00') where id = :'w2';
update submissions set returned_at = pg_temp.at_(1, '21:30') where assignment = :'w1' and student = :'AVA';

-- ===== Quiet hours, then one notice =====
select t_ok(class_notices_run(pg_temp.at_(1, '22:00')) = 0, 'Nobody is told anything at ten at night');
select t_ok(class_notices_run(pg_temp.at_(2, '05:45')) = 0, 'or before six');
select class_notices_run(pg_temp.at_(2, '06:15')) as n \gset
select t_ok(:n = 1 and pg_temp.counts(:'AVA') = '{"sent_back": 1}', 'What happened in the night is told in the morning');
select t_ok(class_notices_run(pg_temp.at_(2, '06:30')) = 0, 'and only once');
select t_ok((select count(*) from email_outbox) = 0, 'A student gets no email they did not ask for');

-- ===== Due tomorrow =====
update assignments set due_at = pg_temp.at_(3, '16:00') where id = :'w2';
update class_notices set read_at = now();
select t_ok(class_notices_run(pg_temp.at_(2, '15:45')) = 0, 'Due tomorrow waits for the afternoon');
select class_notices_run(pg_temp.at_(2, '16:00')) as n \gset
select t_ok(:n = 2 and pg_temp.counts(:'AVA') = '{"due_tomorrow": 1}' and pg_temp.counts(:'BO') = '{"due_tomorrow": 1}', 'then both students hear about it');
select t_ok(class_notices_run(pg_temp.at_(2, '16:15')) = 0, 'once');
-- More of it while the first is unread: the same notice grows and nothing new is sent
update submissions set returned_at = pg_temp.at_(2, '17:00') where assignment = :'w1' and student = :'AVA';
insert into push_subscriptions (student, endpoint, p256dh, auth) values (:'AVA', 'https://fcm.googleapis.com/fcm/send/ava', repeat('k', 87), repeat('a', 22));
select class_notices_run(pg_temp.at_(2, '17:15')) as n \gset
select t_ok(:n = 1 and pg_temp.counts(:'AVA') = '{"sent_back": 1, "due_tomorrow": 1}' and (select count(*) from class_notices where student = :'AVA' and read_at is null) = 1 and (select count(*) from push_outbox) = 0,
  'A notice not read yet takes the new thing in, and nothing rings again');
update class_notices set read_at = now();
update submissions set returned_at = pg_temp.at_(2, '18:00') where assignment = :'w1' and student = :'AVA';
select class_notices_run(pg_temp.at_(2, '18:15')) as n \gset
select t_ok(:n = 1 and (select body = 'There''s something new in your classes. Open K12 Stack.' and path = '/#/d/' || (select slug from organizations where id = current_org()) || '/student' from push_outbox), 'Once read, the next one goes to the browser she turned on');

-- ===== A student's own choices =====
set role authenticated; select who(:'SA');
select t_ok(student_screen('Class notices')::text ~ 'Sent back to fix: 1' and student_app()::text ~ 'Class notices', 'Ava sees what is new, and her choices');
select t_ok(student_screen('Class notices')::text !~ '"status": "New"', 'and looking at it marks it read');
select t_ok(not t_allowed(save_class_notices('student', p_missing => 'daily')) and not t_allowed(save_class_notices('student', p_graded => 'hourly')) and not t_allowed(save_class_notices('family', p_missing => 'daily')) and not t_allowed(save_class_notices('staff', p_waiting => 'daily')) and not t_allowed(save_class_notices('nobody')),
  'She can''t choose for families or teachers, or make up a way');
select t_ok(not t_allowed(save_class_notices('student', p_quiet_from => '15:00', p_quiet_to => '06:00')) and not t_allowed(save_class_notices('student', p_quiet_from => '21:00')) and not t_allowed(save_class_notices('student', p_quiet_from => 'late', p_quiet_to => '06:00')), 'Quiet hours leave some of the evening open, and have two ends');
select t_ok(t_allowed(save_class_notices('student', p_sent_back => 'off', p_graded => 'now', p_email => true, p_push => false, p_quiet_from => '20:00', p_quiet_to => '07:00')), 'She turns one off and one on');
select who(:'TCH'); select t_ok(t_allowed(grade_work(:'w1', :'AVA', 9, 'Lovely map')), 'Terry grades it');
reset role;
update grades set released_at = pg_temp.at_(3, '10:00'); update submissions set returned_at = pg_temp.at_(3, '10:00'), redo = true, state = 'returned' where student = :'AVA' and assignment = :'w1';
select class_notices_run(pg_temp.at_(3, '10:15')) as n \gset
select t_ok(:n = 1 and pg_temp.counts(:'AVA') = '{"graded": 1}', 'She hears about the grade and not the other');
select t_ok((select count(*) from push_outbox) = 1 and (select count(*) from email_outbox where to_email is not null) = 0, 'not on the browser, and there is no email without an address');
set role authenticated; select who(:'SA'); select t_ok(not (family_news(now() - interval '1 day') ->> 'news')::boolean, 'nor on the phone, which follows the same choice'); reset role;

-- ===== Families: once a week =====
update submissions set redo = false; update assignments set due_at = pg_temp.at_(3, '16:00') where id = :'w2';
select class_notices_run(pg_temp.at_(3, '18:00')) as n \gset
select t_ok(:n = 0 and pg_temp.counts(:'GA') is null, 'A parent hears nothing in the week');
select class_notices_run(pg_temp.at_(4, '16:15')) as n \gset
select t_ok(:n >= 2 and pg_temp.counts(:'GA') = '{"missing": 1, "grade_in": 1}' and pg_temp.counts(:'GB') = '{"missing": 1}', 'On Friday each hears about their own child');
select t_ok((select count(*) from email_outbox where kind = 'class_notice') = 2 and (select bool_and(replace(subject || body, 'K12', '') !~ 'Ava|Bo|Sample|Essay|Due soon|[0-9]|missing|grade') from email_outbox where kind = 'class_notice'), 'by one email with no name, title, number or grade in it');
select t_ok(class_notices_run(pg_temp.at_(4, '17:00')) = 0 and class_notices_run(pg_temp.at_(5, '17:00')) = 0, 'and not again that weekend');
set role authenticated; select who(:'GA');
select t_ok(family_screen(null, 'Class notices')::text ~ 'Missing work: 1. New grades: 1.' and family_screen(null, 'Class notices')::text !~ 'Ava|Essay|Lovely', 'The screen says how many of each, and no more');
select t_ok(t_allowed(save_class_notices('family', p_missing => 'off', p_grade_in => 'off')), 'A parent can turn it all off');
reset role;
-- A parent the court or the campus has cut off from grades hears nothing
update student_guardians set identity_verified = false where guardian = :'GB'; delete from class_notice_choices where guardian = :'GB'; delete from class_notices;
select class_notices_run(pg_temp.at_(4, '18:00')) as n \gset
select t_ok(:n >= 0 and pg_temp.counts(:'GB') is null and pg_temp.counts(:'GA') is null, 'A parent who may not see grades is told nothing, and neither is one who said no');

-- ===== Teachers =====
update submissions set state = 'submitted', submitted_at = pg_temp.at_(-9, '10:00'), late = true where assignment = :'w1' and student = :'AVA'; update assignments set due_at = pg_temp.at_(-12, '16:00') where id = :'w1';
delete from class_notice_choices where person is not null; delete from class_notices; delete from notifications;
select class_notices_run(pg_temp.at_(4, '18:15')) as n \gset
select t_ok(:n = 1 and (select body = 'Waiting too long for a grade: 1.' from notifications where person = :'TCH' and topic = 'learning.class_notice'), 'Terry''s bell says what waits, with no name');
select t_ok(not exists (select 1 from notifications where person = :'TCH2'), 'and nobody else''s does');
set role authenticated; select who(:'TCH');
select t_ok(shared_screen('learning', 'Class notices')::text ~ 'Waiting too long for a grade: 1' and t_allowed(save_class_notices('staff', p_waiting => 'off', p_late_in => 'now', p_email => true)), 'He has the same screen and changes it');
select t_ok(my_notifications() ->> 'prefs' ~ 'learning.class_notice', 'and his bell shows the same choice for email');
select who(:'PRIN'); select t_ok(not t_allowed(shared_screen('learning', 'Class notices')) and not t_allowed(save_class_notices('staff', p_waiting => 'off')), 'A principal who teaches nothing has none');
reset role;
update submissions set submitted_at = pg_temp.at_(5, '09:00') where assignment = :'w1' and student = :'AVA'; delete from notifications;
select class_notices_run(pg_temp.at_(5, '09:15')) as n \gset
select t_ok(:n = 1 and (select body from notifications where person = :'TCH') = 'Turned in late: 1.', 'Late work is told soon after, because he asked');

-- ===== A browser that is shared =====
set role authenticated; select who(:'SB');
select t_ok(not t_allowed(save_class_push('student', 'https://evil.example/x', repeat('k', 87), repeat('a', 22))) and not t_allowed(save_class_push('staff', 'https://fcm.googleapis.com/fcm/send/ava', repeat('k', 87), repeat('a', 22))), 'Only a browser maker''s address, and staff use their own door');
select t_ok(t_allowed(save_class_push('student', 'https://fcm.googleapis.com/fcm/send/ava', repeat('k', 87), repeat('a', 22))), 'Bo turns it on in the browser Ava used');
select who(:'SA'); select t_ok((remove_class_push('student', 'https://fcm.googleapis.com/fcm/send/ava') ->> 'removed')::int = 0, 'and it is his now');
reset role; select t_ok((select student = :'BO' and count(*) over () = 1 from push_subscriptions), 'alone');
set role authenticated; select who(:'TCH'); select save_push_subscription('https://fcm.googleapis.com/fcm/send/ava', repeat('k', 87), repeat('a', 22)); reset role;
select t_ok((select person = :'TCH' and student is null from push_subscriptions), 'A teacher who turns it on after him takes it over');

-- ===== Off for everyone, and behind the wall =====
select pg_temp.set_to('lms_class_notices', 'false');
select t_ok(class_notices_run(pg_temp.at_(5, '09:30')) = 0, 'A district can turn notices off');
select t_ok(not has_table_privilege('authenticated', 'class_notices', 'select') and not has_table_privilege('authenticated', 'class_notice_choices', 'select') and not has_function_privilege('authenticated', 'class_notices_run(timestamptz)', 'execute') and not has_function_privilege('authenticated', '_cn_screen(text,uuid)', 'execute'), 'and nobody reads the tables or starts a run');
