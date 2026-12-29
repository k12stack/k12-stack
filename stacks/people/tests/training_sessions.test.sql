-- 0835: training sessions: sign-up, the wait list, sign-in on the day, credit hours, what they count for, and the transcript. Everyone here is made up.
\i stacks/people/tests/hr_group_setup.sql
reset role;
select set_config('k12.org', :'A', false);
select (now() at time zone _tz())::date as today \gset
delete from training_records; delete from training_requirements;
update hr_employees set hire_date = :'today'::date - 400;
insert into training_requirements (id, title, audience, due_month, due_day, renews) values ('BUS', 'Bus safety', 'All staff', extract(month from :'today'::date - 40)::int, 1, 'Yearly');
create function pg_temp.scr(r text default null, q text default null) returns text language sql as $$ select shared_screen('campus', 'Training', r, q)::text $$;
create function pg_temp.st(s uuid, p uuid) returns text language sql security definer as $$ select state from training_signups where session = s and person = p $$;
create function pg_temp.told(p uuid, t text) returns text language sql security definer as $$ select coalesce(string_agg(title || ' | ' || body, ' || '), '') from notifications where person = p and topic = t $$;
grant execute on function pg_temp.st(uuid, uuid), pg_temp.told(uuid, text) to authenticated;
set role authenticated;

-- ===== Who offers one =====
select pg_temp.as_(:'TINA');
select t_ok(not t_allowed(training_session_save(null, 'My own session', now() + interval '3 days', 60, 'Room 1')) and pg_temp.scr() !~ 'Offer a session', 'A teacher who leads nobody doesn''t offer a session');
select pg_temp.as_(:'PRIN');
select t_ok(t_allowed(training_session_save(null, 'Reading groups', now() + interval '3 days', 90, 'Library', 1, 1.5)), 'A principal, who leads staff, does');
select t_ok(not t_allowed(training_session_save(null, 'Bus practice', now() + interval '3 days', 90, 'Lot', null, 1, null, 'BUS')), 'and doesn''t say what counts for a required training');
select t_ok(not t_allowed(training_session_save(null, 'Late', now() - interval '3 days', 90, 'Lot')) and not t_allowed(training_session_save(null, 'No time', now() + interval '1 day', 0, 'Lot')) and not t_allowed(training_session_save(null, 'No place', now() + interval '1 day', 30, '')), 'A session is still to come, lasts a while and is somewhere');
select look($$select id from training_sessions where title = 'Reading groups'$$) as r \gset

-- ===== Seats and the wait list =====
select pg_temp.as_(:'TINA');
select t_ok(pg_temp.scr() ~ 'Reading groups' and pg_temp.scr() ~ '1 seat left' and pg_temp.scr(:'r') !~ 'Sign-in code', 'Everyone sees it and how many seats are left, and not its code');
select t_ok(training_sign_up(:'r') ->> 'state' = 'In' and training_sign_up(:'r') ->> 'say' = 'You have a seat already.', 'The first to ask has the seat, once');
select pg_temp.as_(:'NED');
select t_ok(training_sign_up(:'r') ->> 'state' = 'Waiting', 'The next waits');
select pg_temp.as_(:'OTTO');
select t_ok(training_sign_up(:'r') ->> 'state' = 'Waiting' and pg_temp.scr() ~ 'On the wait list', 'and so does the one after');
select pg_temp.as_(:'TINA');
select t_ok(t_allowed(training_give_up(:'r')) and not t_allowed(training_give_up(:'r')), 'Tina gives up the seat');
select t_ok(pg_temp.st(:'r', :'NED') = 'In' and pg_temp.st(:'r', :'OTTO') = 'Waiting', 'and it goes to whoever waited longest');
select t_ok(pg_temp.told(:'NED', 'people.training_seat') ~ '^You have a seat: Reading groups' and pg_temp.told(:'OTTO', 'people.training_seat') = '', 'who is told, and nobody else');
select t_ok(training_sign_up(:'r') ->> 'state' = 'Waiting', 'Asking again goes to the end of the line');
select t_ok(not t_allowed(training_session_save(:'r', 'Mine now', now() + interval '3 days', 90, 'Library')) and not t_allowed(training_session_cancel(:'r')) and not t_allowed(training_mark_here(:'r', :'TINA', true)) and not t_allowed(training_session_finish(:'r')) and not t_allowed(training_roster_paper(:'r')), 'Someone going to it doesn''t run it');
select pg_temp.as_(:'PRIN');
select t_ok(pg_temp.scr(:'r') ~ 'Sign-in code' and pg_temp.scr(:'r') ~ 'Otto Other' and training_roster_paper(:'r')::text ~ 'Ned Newhire' and training_roster_paper(:'r')::text !~ 'Otto Other', 'Whoever runs it sees the code, the line, and prints a sheet of those with a seat');
select t_ok(not t_allowed(training_mark_here(:'r', :'NED', true)) and not t_allowed(training_session_finish(:'r')), 'Nobody is signed in days ahead');
select t_ok(t_allowed(training_session_save(:'r', 'Reading groups', now() + interval '4 days', 90, 'Room 12', 2, 1.5)) and pg_temp.st(:'r', :'OTTO') = 'In' and pg_temp.told(:'NED', 'people.training_change') ~ 'Changed: Reading groups' and pg_temp.told(:'NED', 'people.training_change') ~ 'Room 12', 'A new time and place is told to everyone on it, and a new seat goes to the next in line');

-- ===== The day =====
select look(format('select code from training_sessions where id = %L', :'r')) as code \gset
select pg_temp.as_(:'NED');
select t_ok(not t_allowed(training_sign_in(:'code')), 'The code doesn''t work before the day');
reset role; update training_sessions set starts_at = now() - interval '10 minutes', ends_at = now() + interval '80 minutes' where id = :'r'; set role authenticated;
select t_ok(pg_temp.scr() ~ 'Sign in with the code' and not t_allowed(training_sign_in('12')) and t_allowed(training_sign_in(substr(:'code', 1, 3) || ' ' || substr(:'code', 4))), 'On the day the code signs him in, with a space or without');
select t_ok(not t_allowed(training_sign_up(:'r')) or training_sign_up(:'r') ->> 'say' = 'You have a seat already.', 'Sign-up is over once it begins');
select pg_temp.as_(:'PRIN');
select t_ok(pg_temp.scr(:'r', 'mona') ~ 'Came without signing up' and t_allowed(training_mark_here(:'r', :'MONA', true)), 'Whoever leads it signs in someone who walked in');
select t_ok(t_allowed(training_mark_here(:'r', :'MONA', true, 0.5)) and not t_allowed(training_mark_here(:'r', :'MONA', true, 400)), 'and gives fewer hours to someone who left early');
select t_ok(training_transcript_paper(:'NED')::text !~ 'Reading groups', 'Nothing counts until it is finished');
select t_ok(training_session_finish(:'r') ->> 'say' = 'Finished. 2 people have credit for it.' and not t_allowed(training_session_finish(:'r')), 'Finishing it gives credit, once');
select t_ok(pg_temp.scr(:'r') ~ 'Did not come', 'and says who didn''t come');
select pg_temp.as_(:'NED');
select t_ok((select r::text ~ 'Reading groups' and r::text ~ '1\.5 hours' from training_transcript_paper() r) and pg_temp.scr() ~ 'What you have finished', 'It is on his transcript with its hours');
select pg_temp.as_(:'OTTO');
select t_ok(training_transcript_paper()::text !~ 'Reading groups', 'and not on Otto''s, who had a seat and didn''t come');
select t_ok(not t_allowed(training_transcript_paper(:'NED')), 'A transcript isn''t for a colleague');
select pg_temp.as_(:'PRIN');
select t_ok(t_allowed(training_transcript_paper(:'NED')) and not t_allowed(training_transcript_paper(:'MONA')), 'It is for the person''s own supervisor');
select t_ok(pg_temp.scr() ~ 'Your staff who still owe a training' and pg_temp.scr() ~ 'Ned Newhire' and pg_temp.scr() ~ 'Bus safety', 'who sees which of their staff still owe a required training');

-- ===== One that counts for a required training =====
select pg_temp.as_(:'SPEC');
select t_ok(t_allowed(training_session_save(null, 'Bus practice', now() + interval '1 day', 60, 'Bus lot', null, 1, 'Evacuation drill', 'BUS')), 'Human Resources says it counts for a required training');
select look($$select id from training_sessions where title = 'Bus practice'$$) as b \gset
reset role; update training_sessions set starts_at = now() - interval '2 hours', ends_at = now() - interval '1 hour' where id = :'b'; set role authenticated;
select training_mark_here(:'b', :'TINA', true); select training_mark_here(:'b', :'OTTO', true); select training_session_finish(:'b');
select pg_temp.as_(:'TINA');
select t_ok((select x ->> 'status' = 'Complete' and x ->> 'source' = 'Session: Bus practice' from jsonb_array_elements(my_training()) x where x ->> 'id' = 'BUS'), 'Finishing it clears the required training of those who came');
select t_ok((select count(*) = 1 from regexp_matches(training_transcript_paper()::text, 'Bus practice', 'g')), 'and the transcript lists it once');
select pg_temp.as_(:'SPEC');
select t_ok(t_allowed(training_mark_here(:'b', :'OTTO', false)), 'A mistake is put right after it is finished');
select pg_temp.as_(:'OTTO');
select t_ok((select x ->> 'status' <> 'Complete' from jsonb_array_elements(my_training()) x where x ->> 'id' = 'BUS') and training_transcript_paper()::text !~ 'Bus practice', 'and the credit goes with it');
select pg_temp.as_(:'SPEC');
select training_mark_here(:'b', :'OTTO', true);
select t_ok(shared_screen('hr', 'Required training', null, 'otto')::text ~ 'Print their transcript', 'Human Resources prints anyone''s transcript');

-- ===== Called off =====
select training_session_save(null, 'Winter workshop', now() + interval '9 days', 60, 'Annex');
select look($$select id from training_sessions where title = 'Winter workshop'$$) as w \gset
select pg_temp.as_(:'TINA'); select training_sign_up(:'w');
select pg_temp.as_(:'SPEC');
select t_ok(training_session_cancel(:'w', 'The heat is out.') ->> 'say' = 'Called off. 1 person was told.' and pg_temp.told(:'TINA', 'people.training_change') ~ 'Called off: Winter workshop.*The heat is out', 'Calling it off tells everyone on it why');
select t_ok(not t_allowed(training_sign_up(:'w')), 'and nobody signs up for it');
-- ===== Guessing =====
select pg_temp.as_(:'TINA');
select training_sign_in('00000' || n) from generate_series(1, 9) n; select training_sign_in('nope'); select training_sign_in('nope');
select t_ok(training_sign_in('nope') ->> 'reason' ~ 'Too many wrong codes', 'After ten wrong codes in an hour it waits');
reset role;
select t_ok(not has_table_privilege('authenticated', 'training_sessions', 'select') and not has_table_privilege('authenticated', 'training_signups', 'select'), 'The tables are read only through the screen');
