-- 0875: one applicant on the phone. Who reads what, and that every step it offers is taken by the function it names, by the person it is offered to.
\i stacks/people/tests/hr_group_setup.sql
\set J '00000000-0000-0000-0000-0000000000e1'
\set AP '00000000-0000-0000-0000-0000000000e2'
\set RF '00000000-0000-0000-0000-0000000000e3'
reset role;
insert into job_postings (id, org_id, job_no, title, category, status, hiring_manager, openings, interview_guide, questions) values (:'J', :'A', 'J-T4', 'Teacher, Grade 4', 'Teaching', 'Open', :'PRIN', 1,
  '[{"q":"Tell us about a lesson."},{"q":"How do you check for understanding?"}]', '[{"q":"Do you hold a certificate?","id":"cert","type":"choice"}]');
insert into applications (id, org_id, app_no, posting, snapshot, answers, letter, files, status, meets_minimum, assigned_to) values (:'AP', :'A', 'A-1', :'J',
  '{"full_name":"Rae Applicant (synthetic)","email":"rae@example.com","experience":[{"title":"Teacher","employer":"Pine Hollow","from":"2020-08","reason_left":"Moved"}],"education":[{"degree":"B.A.","school":"Sample State"}]}', '{"cert":"Yes"}', 'I would like this job.',
  '[{"kind":"Resume","name":"rae.pdf","path":"aaaaaaaa-0000-0000-0000-000000000001/aaaaaaaa-0000-0000-0000-000000000002-rae.pdf"},{"kind":"Other","name":"old.pdf","path":"demo/old.pdf"}]', 'Manager review', true, :'PRIN');
insert into application_affidavits (org_id, application, answers, signed_name, any_yes, facts) values (:'A', :'AP', '{"q5":true}', 'Rae Applicant', true, 'A private matter');
insert into application_references (id, org_id, application, name, email, relationship) values (:'RF', :'A', :'AP', 'Pat Reference', 'pat.reference@example.com', 'Supervisor');
insert into application_references (org_id, application, name, phone) values (:'A', :'AP', 'Lee Phoneonly', '(555) 010-1111');
create function pg_temp.scr(r text) returns jsonb language sql as $$ select hr_app_application('Applicant', r) $$;
create function pg_temp.said(r jsonb) returns text language sql as $$ select coalesce(r ->> 'reason', 'went') $$;
-- every step on the screen: its id and call
create function pg_temp.steps(j jsonb) returns text language sql as $$ select string_agg(x ->> 'id' || '=' || (x ->> 'call'), ' ' order by x ->> 'id') from jsonb_path_query(j, 'strict $.**.actions[*]') x $$;
grant execute on function look(text) to authenticated;

set role authenticated; select pg_temp.as_(:'TINA');
select t_ok(not t_allowed(pg_temp.scr(:'AP')) and pg_temp.scr(:'AP')::text !~ 'Rae', 'Someone with no part in the hiring sees nothing');
select t_ok(not t_allowed(pg_temp.scr(null)) and not t_allowed(pg_temp.scr('no')) and not t_allowed(pg_temp.scr('00000000-0000-0000-0000-0000000000ff')), 'and no application, or one that isn''t there, says the same');

select pg_temp.as_(:'PRIN');
select pg_temp.scr(:'AP') as s \gset
select t_ok(:'s'::jsonb ->> 'title' = 'Rae Applicant' and :'s' ~ 'Teacher, Grade 4' and :'s' ~ 'Pine Hollow' and :'s' ~ 'I would like this job' and :'s' ~ 'Do you hold a certificate', 'The hiring manager reads the application, the letter and the answers');
select t_ok(:'s' !~ 'A private matter' and :'s' !~* 'affidavit', 'and nothing of the affidavit, which is for Human Resources');
select t_ok(pg_temp.steps(:'s'::jsonb) = 'ask=request_reference ask=request_reference called=record_reference called=record_reference close=move_application interview=schedule_interview move=move_application note=add_application_note open=hr_app_application_file rate=screen_application ref=add_reference', 'The steps are the website''s own; a sample file name has nothing to open');
select t_ok((select bool_or(x ->> 'disabled' ~ 'Call them') from jsonb_path_query(:'s'::jsonb, 'strict $.**.actions[*]') x where x ->> 'id' = 'ask'), 'A reference with no email is called, not emailed');
select t_ok(jsonb_path_query_array(:'s'::jsonb, '$.actions[*] ? (@.id == "move").fields[0].options') = '[["Interview", "References", "Recommended"]]', 'The manager moves to the steps that are theirs');
select t_ok(jsonb_path_query_first(:'s'::jsonb, '$.actions[*] ? (@.id == "interview").fields[*] ? (@.name == "one").value') = to_jsonb(:'PRIN'::text) and jsonb_path_query_first(:'s'::jsonb, '$.actions[*] ? (@.id == "interview").args.p_panel') = '[]', 'An interview opens with the hiring manager on the panel');
select t_ok(hr_app_application_file(:'AP', 'aaaaaaaa-0000-0000-0000-000000000001/aaaaaaaa-0000-0000-0000-000000000002-rae.pdf') ->> 'bucket' = 'candidate-files' and not t_allowed(hr_app_application_file(:'AP', 'aaaaaaaa-0000-0000-0000-000000000009/other.pdf')), 'A file opens only when it is with this application');
select t_ok(t_allowed(add_application_note(:'AP', 'Strong letter.')), 'She adds a note');
select t_ok(pg_temp.scr(:'AP')::text ~ 'Strong letter', 'and it is on the record');
select t_ok(t_allowed(schedule_interview(:'AP', now() + interval '1 hour', 30, 'Phone', null, null, array[:'PRIN', :'TINA']::uuid[])), 'She schedules an interview with a teacher on the panel');
select look(format('select id from interviews where application = %L', :'AP')) as iv \gset
select t_ok(pg_temp.scr(:'AP')::text ~ 'Score this interview' and pg_temp.steps(pg_temp.scr(:'AP')) ~ 'cancel=update_interview .*held=update_interview .*missed=update_interview .*score=score_interview', 'and can score it, mark it or cancel it');
select t_ok(t_allowed(score_interview(:'iv', '{"0":"5","1":"4"}', 'Recommend', 'Clear and calm.')), 'Scores go as the phone sends them');
select t_ok(jsonb_path_query_first(pg_temp.scr(:'AP'), 'strict $.**.actions[*] ? (@.id == "score").fields[1].value') = '"4"' and pg_temp.scr(:'AP')::text ~ 'Change my scores', 'and are there to change');
select t_ok(t_allowed(request_reference(:'RF')), 'She asks for the reference');
select t_ok(pg_temp.scr(:'AP')::text ~ 'Ask again', 'and can ask again');

select pg_temp.as_(:'TINA');
select t_ok(hr_app_my_hiring() #>> '{interviews,0,application}' = :'AP', 'My hiring says which application her interview is for');
select pg_temp.scr(:'AP') as s \gset
select t_ok(:'s'::jsonb ->> 'title' = 'Rae Applicant' and pg_temp.steps(:'s'::jsonb) = 'note=add_application_note open=hr_app_application_file score=score_interview', 'A panel member reads the application, scores and adds a note, and that is all');
select t_ok(:'s' !~ 'Pat Reference' and :'s' !~ 'Clear and calm' and :'s' !~ 'Average score', 'She sees no references, and nobody else''s scores');

select pg_temp.as_(:'SPEC');
select t_ok(pg_temp.scr(:'AP')::text ~ 'affidavit waits' and pg_temp.scr(:'AP')::text !~ 'A private matter' and pg_temp.scr(:'AP')::text ~ 'HR screening', 'Human Resources is told the affidavit waits, and may screen');
select t_ok(t_allowed(move_application(:'AP', 'Not selected', 'Another finalist.')), 'It is closed with a reason');
select t_ok(pg_temp.steps(pg_temp.scr(:'AP')) !~ 'interview=|move=|rate=|ask=|ref=', 'and nothing more is asked of a closed one but a note');
reset role;
select t_ok(not has_function_privilege('anon', 'hr_app_application(text,text,text)', 'execute'), 'Nobody reads one without signing in');
