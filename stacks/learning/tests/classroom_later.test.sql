-- fixture: none
-- Class work sent late from a phone or a browser, grades sent late from a teacher's phone (0686): once however often it is
-- sent, never over somebody else's work, the time the phone says beside the server's, and who may keep what.
\i stacks/learning/tests/classroom_setup.sql
reset role;
create function pg_temp.set_to(p_key text, p_value jsonb) returns void language sql security definer as $$ update settings set value = p_value where key = p_key $$;
create function pg_temp.n(p text) returns int language plpgsql security definer as $$ declare i int; begin execute p into i; return i; end $$;
set role authenticated;

select who(:'TCH');
select save_assignment(:'cls', 'Essay', 'Write a page', 'Daily work', 10, null, current_date + 2, '{}', true) ->> 'id' as w1 \gset
select save_assignment(:'cls', 'Old one', 'Was due', 'Daily work', 10, null, current_date - 2, '{}', true) ->> 'id' as w2 \gset
select save_assignment(:'cls', 'No late work', 'Was due', 'Daily work', 10, null, current_date - 1, '{}', true) ->> 'id' as w3 \gset
reset role; update assignments set late_allowed = false where id = :'w3'; set role authenticated;

-- ===== What a student's phone may keep =====
select who(:'SA');
select my_work_to_take() as t \gset
select t_ok(t_allowed(:'t'::jsonb) and :'t'::jsonb ->> 'person' = :'AVA' and jsonb_array_length(:'t'::jsonb -> 'work') = 3 and :'t'::jsonb -> 'work' -> 0 -> 'assignment' ->> 'instructions' is not null, 'Ava''s phone keeps what is due, with its directions');
select t_ok(:'t'::text !~ 'Bo |S-1002', 'and nothing about anyone else');
select who(:'TCH');
select t_ok(not t_allowed(my_work_to_take()), 'A teacher has no student work to keep that way');
reset role; select pg_temp.set_to('lms_keep_on_phone', 'false'); set role authenticated;
select who(:'SA');
select t_ok(not t_allowed(my_work_to_take()) and (my_work_to_take() ->> 'off')::boolean, 'A district can turn keeping off');
reset role; select pg_temp.set_to('lms_keep_on_phone', 'true'); set role authenticated;

-- ===== Turned in later, once =====
select t_ok(not t_allowed(submit_work_later(:'w1', null, now(), 'phone', 'My page')) and not t_allowed(submit_work_later(:'w1', 'a b', now(), 'phone', 'My page')), 'Without its mark nothing is taken');
select (now() - interval '3 hours')::text as pressed \gset
select submit_work_later(:'w1', 'mark-0001', :'pressed', 'phone', 'My page') as r1 \gset
select submit_work_later(:'w1', 'mark-0001', :'pressed', 'phone', 'My page') as r2 \gset
select t_ok(t_allowed(:'r1') and t_allowed(:'r2') and (:'r2'::jsonb ->> 'already')::boolean and :'r1'::jsonb ->> 'receipt' = :'r2'::jsonb ->> 'receipt', 'Sent twice, it is turned in once, with the same receipt');
select t_ok(pg_temp.n(format('select count(*) from submission_versions where assignment = %L', :'w1')) = 1, 'and there is one try');
select t_ok((my_work_detail(:'w1') -> 'work' ->> 'said_at')::timestamptz = :'pressed'::timestamptz and (my_work_detail(:'w1') -> 'work' ->> 'submitted_at')::timestamptz > :'pressed'::timestamptz, 'Both times are kept');
select who(:'SB');
select t_ok(not t_allowed(submit_work_later(:'w1', 'mark-0001', now(), 'phone', 'Bo''s')), 'Another student can''t use the same mark');
select t_ok((submit_work_later(:'w1', 'mark-0001', now(), 'phone', 'Bo''s') ->> 'receipt') is null, 'or read what it answered');
select who(:'TCH');
select t_ok((student_work(:'w1', :'AVA') -> 'work' ->> 'said_at')::timestamptz = :'pressed'::timestamptz and student_work(:'w1', :'AVA') -> 'work' ->> 'said_by' = 'phone', 'The teacher sees what the phone said');

-- ===== Changed, turned in or closed meanwhile =====
select who(:'SA');
select t_ok(submit_work_later(:'w1', 'mark-0002', now(), 'phone', 'Second page') ->> 'why' = 'already_in' and my_work_detail(:'w1') -> 'work' ->> 'body' = 'My page', 'Turned in elsewhere: said so, and nothing changed');
select unsubmit_work(:'w1');
select save_draft(:'w1', 'From the website') ->> 'saved_at' as seen \gset
select t_ok(submit_work_later(:'w1', 'mark-0003', now(), 'phone', 'From the phone', p_seen => now() - interval '1 day') ->> 'why' = 'changed', 'Written somewhere else since: asked first');
select t_ok(submit_work_later(:'w1', 'mark-0003', now(), 'phone', 'From the phone') ->> 'why' = 'changed' and submit_work_later(:'w1', 'mark-0003', now(), 'phone', 'From the phone') ->> 'theirs' = 'From the website', 'also when the phone never saw it, and the other words are shown');
select t_ok(t_allowed(submit_work_later(:'w1', 'mark-0003', now(), 'phone', 'From the phone', p_seen => :'seen')), 'With what the server last said, it goes in');
select unsubmit_work(:'w1');
select save_draft(:'w1', 'From the website again');
select submit_work_later(:'w1', 'mark-0004', now(), 'phone', 'Mine', p_anyway => true);
select t_ok(my_work_detail(:'w1') -> 'work' ->> 'body' = 'Mine', 'or when the student says to use this one');
select unsubmit_work(:'w1');
select submit_work(:'w1', 'Plain');
select t_ok(my_work_detail(:'w1') -> 'work' ->> 'said_at' is null, 'Turned in with a signal, there is one time and not two');

-- ===== Which time decides =====
select who(:'SB');
select (current_date - 3)::timestamptz::text as early \gset
select t_ok((submit_work_later(:'w2', 'mark-0010', :'early', 'phone', 'On time, I say') ->> 'late')::boolean, 'The server''s time decides, whatever the phone says');
select t_ok(submit_work_later(:'w3', 'mark-0011', :'early', 'phone', 'On time, I say') ->> 'why' = 'late' and submit_work_later(:'w3', 'mark-0011', :'early', 'phone', 'x') ->> 'reason' ~ 'more time', 'No late work means none, and they are told what to do');
select who(:'TCH');
select set_override(:'w3', :'BO', now() + interval '1 day');
select who(:'SB');
select t_ok(t_allowed(submit_work_later(:'w3', 'mark-0011', :'early', 'phone', 'On time, I say')), 'With more time the same copy goes in');
reset role; select pg_temp.set_to('lms_phone_time_counts', 'true'); update assignments set created_at = now() - interval '9 days' where id in (:'w2', :'w3'); set role authenticated;
select who(:'SA');
select t_ok(not (submit_work_later(:'w2', 'mark-0012', :'early', 'phone', 'Pressed in time') ->> 'late')::boolean, 'A district can let the phone''s time decide');
select unsubmit_work(:'w2');
select t_ok((submit_work(:'w2', 'Now') ->> 'late')::boolean, 'and only for what was sent that way');
select unsubmit_work(:'w2');
select t_ok((submit_work_later(:'w2', 'mark-0013', now() + interval '9 days', 'phone', 'Clock ahead', p_anyway => true) ->> 'late')::boolean, 'A clock that runs ahead gains nothing');
reset role; select pg_temp.set_to('lms_phone_time_counts', 'false'); set role authenticated;

-- ===== A teacher's phone =====
select who(:'TCH');
select grading_to_take(:'w1') as g1 \gset
select t_ok(t_allowed(:'g1'::jsonb) and jsonb_array_length(:'g1'::jsonb -> 'work') = 1 and :'g1'::jsonb -> 'desk' -> 'assignment' ->> 'title' = 'Essay', 'Terry keeps the one piece turned in, and its list');
select t_ok(pg_temp.n('select count(*) from audit_log where action = ''learning.work.keep'' and outcome = ''Allowed''') = 1, 'and it is logged');
select who(:'TCH2'); select t_ok(not t_allowed(grading_to_take(:'w1')), 'Another teacher can''t');
select who(:'PRIN'); select t_ok(not t_allowed(grading_to_take(:'w1')), 'A principal reads on the screen, not on a phone');
select who(:'SA'); select t_ok(not t_allowed(grading_to_take(:'w1')) and not t_allowed(grade_work_later(:'w1', :'AVA', 'mark-0099', now(), now(), 10)), 'A student neither keeps nor grades');
select who(:'TCH');
select :'g1'::jsonb ->> 'taken_at' as took \gset
select grade_work_later(:'w1', :'AVA', 'grade-0001', now(), :'took', 8, 'Good') as gr \gset
select t_ok(t_allowed(:'gr') and (grade_work_later(:'w1', :'AVA', 'grade-0001', now(), :'took', 8, 'Good') ->> 'already')::boolean, 'A score sent late is saved once');
select t_ok(grade_work_later(:'w1', :'AVA', 'grade-0002', now(), :'took', 5) ->> 'why' = 'changed' and (grade_work_later(:'w1', :'AVA', 'grade-0002', now(), :'took', 5) -> 'now' ->> 'score')::numeric = 8, 'A grade given since is shown');
select t_ok((student_work(:'w1', :'AVA') -> 'grade' ->> 'score')::numeric = 8, 'and never written over');
select grade_work_later(:'w1', :'AVA', 'grade-0002', now(), :'took', 5, p_anyway => true);
select t_ok((student_work(:'w1', :'AVA') -> 'grade' ->> 'score')::numeric = 5, 'unless the teacher says so');
select clock_timestamp()::text as took2 \gset
select t_ok(t_allowed(return_work(:'w1', :'AVA', 'Fix the end')), 'Sent back on the website');
select t_ok(grade_work_later(:'w1', :'AVA', 'grade-0003', now(), :'took2', 9) ->> 'why' = 'newer_work', 'A grade from before that doesn''t take the work out of the student''s hands');
select add_work_comment_later(:'w1', :'AVA', 'note-00001', now(), 'Nice start') ->> 'id' as c1 \gset
select t_ok(add_work_comment_later(:'w1', :'AVA', 'note-00001', now(), 'Nice start') ->> 'id' = :'c1' and jsonb_array_length(student_work(:'w1', :'AVA') -> 'comments') = 1, 'A comment sent twice is there once');
select who(:'TCH2'); select t_ok(not t_allowed(grade_work_later(:'w1', :'AVA', 'grade-0001', now(), now(), 1)) and not t_allowed(add_work_comment_later(:'w1', :'AVA', 'note-00001', now(), 'x')), 'Another teacher can''t send, or read what a mark answered');
reset role;
select t_ok(not has_table_privilege('authenticated', 'work_sent_later', 'select') and not has_function_privilege('authenticated', '_sent_before(text,text,uuid,uuid,uuid)', 'execute') and not has_function_privilege('anon', 'submit_work_later(uuid,text,timestamptz,text,text,jsonb,jsonb,text,timestamptz,boolean)', 'execute'), 'Nobody reads the list of marks');

-- ===== Work is "already here" only when it is the same work =====
set role authenticated; select who(:'TCH');
select save_assignment(:'cls', 'Two files', 'x', 'Daily work', 10, null, current_date + 3, '{}', true) ->> 'id' as w9 \gset
select who(:'SA');
select put_file('rough.pdf', 'rough', 100, :'w9', null) as f1 \gset
select put_file('final.pdf', 'final', 100, :'w9', null) as f2 \gset
select submit_work(:'w9', null, ids(:'f1'), null, 'from me');
select t_ok(submit_work_later(:'w9', 'work-same-1', now(), 'phone', null, ids(:'f2'), null, null, now()) ->> 'why' = 'already_in', 'Another file isn''t taken for the one that is there, so the phone keeps it');
select t_ok(submit_work_later(:'w9', 'work-same-2', now(), 'phone', null, ids(:'f1'), '[{"label": "Mine", "url": "https://example.org/a"}]', null, now()) ->> 'why' = 'already_in', 'nor another link');
select t_ok(submit_work_later(:'w9', 'work-same-3', now(), 'phone', null, ids(:'f1'), null, 'something else', now()) ->> 'why' = 'already_in', 'nor another note');
select t_ok((submit_work_later(:'w9', 'work-same-4', now(), 'phone', null, ids(:'f1'), '[]', 'from me', now()) ->> 'already')::boolean, 'The same work is, and the phone can let its copy go');
