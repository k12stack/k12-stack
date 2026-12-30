-- 0871: the Form I-9. Who may open one, what each part needs, that a signed part stays as it was signed, when a form is looked at again, what is
-- shown and to whom. Everyone here is made up; every number is made up too.
\i stacks/people/tests/hr_group_setup.sql
\set NIA '00000000-0000-0000-0000-000000000041'
reset role;
select set_config('k12.sis_key', repeat('k', 40), false), set_config('k12.numbers_key', repeat('n', 40), false);
update organizations set kind = 'sandbox' where id = :'A';
insert into auth.users (id) values (:'NIA');
insert into people (id, auth_user_id, full_name, title, level, employee_id, email) values (:'NIA', :'NIA', 'Nia Start', 'Teacher', 1, 'E-41', 'nia@example.com');
select (now() at time zone _tz())::date as today \gset
insert into hr_employees (person, hire_date) values (:'NIA', :'today'::date + 2);
create function pg_temp.scr(s text, sc text, r text default null) returns text language sql as $$ select shared_screen(s, sc, r)::text $$;
create function pg_temp.why(r jsonb) returns text language sql as $$ select coalesce(r ->> 'reason', 'went') $$;
create temp table ans (k text primary key, v jsonb); grant all on ans to authenticated;
insert into ans values ('one', '{"last":"Start","first":"Nia","street":"1 Sample St","city":"Sample","state":"TX","zip":"75001","born":"1990-02-03","status":"citizen","helped":"No","read":"Yes"}'),
  ('two', jsonb_build_object('set', 'bc', 'b_doc', 'B1', 'b_issuer', 'Texas', 'b_number', 'TX-00998877', 'b_expires', :'today'::date + 900, 'c_doc', 'C1', 'c_number', '3456', 'saw', 'Yes', 'title', 'HR Specialist', 'read', 'Yes', 'first_day', :'today'::date + 2, 'short', 'No'));
create function pg_temp.a(x text, more jsonb default '{}') returns jsonb language sql as $$ select v || more from ans where k = x $$;

-- ===== Who may =====
set role authenticated; select pg_temp.as_(:'SPEC');
select t_ok(t_allowed(start_hire_papers(:'NIA')), 'Human Resources starts the papers of someone already hired');
select t_ok(not t_allowed(i9_name_person(:'SPEC')), 'A specialist doesn''t name who sees the forms');
select t_ok(pg_temp.scr('hr', 'I-9 forms') ~ 'Only the people named' and pg_temp.scr('hr', 'I-9 forms') !~ 'Nia', 'Until someone is named nobody opens one');
select pg_temp.as_(:'DIR');
select t_ok(i9_name_person(:'TINA') ->> 'reason' ~ 'Human Resources' and i9_name_person('00000000-0000-0000-0000-000000000002') ->> 'reason' ~ 'Human Resources', 'A teacher can''t be named, nor the superintendent');
select t_ok(t_allowed(i9_name_person(:'SPEC')) and i9_name_person(:'SPEC') ->> 'reason' ~ 'already', 'The director names the specialist, once');
select look(format('select id from i9_forms where person = %L', :'NIA')) as f \gset
select t_ok(pg_temp.scr('hr', 'I-9 forms') !~ 'Nia', 'The director is not named, so she sees no form');
select pg_temp.as_('00000000-0000-0000-0000-000000000002');
select t_ok(shared_screen('hr', 'I-9 forms', :'f')::text !~ 'Nia', 'Nor does the superintendent');

-- ===== Section 1, by the new hire =====
select pg_temp.as_(:'TINA');
select t_ok(not t_allowed(i9_section1(:'f', pg_temp.a('one'), 'Tina Teacher')), 'No one signs somebody else''s form');
select pg_temp.as_(:'NIA');
select t_ok(pg_temp.scr('campus', 'My papers') ~ 'You choose' and pg_temp.scr('campus', 'My papers') ~ 'List A' and pg_temp.scr('campus', 'My papers') ~ 'Merchant Mariner' and pg_temp.scr('campus', 'My papers') ~ 'Form I-179', 'She reads the whole of each list and is told the choice is hers');
select t_ok(look('select count(*) filter (where list = ''A'') || ''/'' || count(*) filter (where list = ''B'') || ''/'' || count(*) filter (where list = ''C'') from _i9_docs()') = '6/12/7', 'Six papers on List A, twelve on List B with the three for under 18, seven on List C');
select t_ok(pg_temp.why(i9_section1(:'f', pg_temp.a('one', '{"first":""}'), 'Nia Start')) ~ 'legal first' and pg_temp.why(i9_section1(:'f', pg_temp.a('one', '{"zip":"7"}'), 'Nia Start')) ~ 'ZIP' and pg_temp.why(i9_section1(:'f', pg_temp.a('one', '{"status":"other"}'), 'Nia Start')) ~ 'true for you', 'What is missing is said in words');
select t_ok(pg_temp.why(i9_section1(:'f', pg_temp.a('one', '{"other":"666-12-3456"}'), 'Nia Start')) ~ 'Social Security', 'A whole Social Security number is turned away, whatever box it is in');
select t_ok(pg_temp.why(i9_section1(:'f', pg_temp.a('one', '{"read":"No"}'), 'Nia Start')) ~ 'Read the statement' and pg_temp.why(i9_section1(:'f', pg_temp.a('one'), 'N. Start')) ~ 'full name', 'The statement is read, and the name is hers');
select t_ok(pg_temp.why(i9_section1(:'f', pg_temp.a('one', '{"status":"resident"}'), 'Nia Start')) ~ 'number that goes' and pg_temp.why(i9_section1(:'f', pg_temp.a('one', '{"status":"resident","number":"12"}'), 'Nia Start')) ~ 'seven to nine'
  and pg_temp.why(i9_section1(:'f', pg_temp.a('one', '{"status":"authorized","number_kind":"Foreign passport number","number":"X1234567","ends":"No"}'), 'Nia Start')) ~ 'country', 'Each choice asks for what the handbook says goes with it, and no more');
select t_ok(t_allowed(i9_section1(:'f', pg_temp.a('one'), 'Nia Start', 'phone')), 'She signs before her first day');
select t_ok(pg_temp.why(i9_section1(:'f', pg_temp.a('one'), 'Nia Start')) ~ 'signed this part already', 'once');
select t_ok(look(format('select done_at is not null and done_by = %L from onboarding_items where person = %L and paper = %L', :'NIA', :'NIA', 'i9_1')) = 'true', 'and that step of her list is done');
select t_ok(pg_temp.scr('campus', 'My papers') ~ 'A citizen of the United States' and pg_temp.scr('campus', 'My papers') ~ 'Feb 3, 1990', 'She can read what she signed');
select pg_temp.as_(:'CLERK');
select t_ok(pg_temp.scr('hr', 'New hires', :'NIA') !~ 'citizen|1990|Sample St' and pg_temp.scr('hr', 'Onboarding') is not null, 'Nobody else in Human Resources reads it on her list');
select t_ok(not t_allowed(i9_section2(:'f', pg_temp.a('two'), 'Cal Clerk')), 'or fills in section 2 without being named');
reset role;
select t_ok((select position('Sample St' in encode(said_enc, 'escape')) = 0 and position('1990' in encode(said_enc, 'escape')) = 0 and how = 'phone' from i9_parts where form = :'f'), 'What she wrote is sealed');
select t_ok(not has_table_privilege('authenticated', 'i9_parts', 'select') and not has_table_privilege('authenticated', 'i9_forms', 'select') and not has_table_privilege('authenticated', 'hr_file_opens', 'select'), 'and no screen reads the tables');

-- ===== Section 2, by someone named =====
set role authenticated; select pg_temp.as_(:'SPEC');
select t_ok(pg_temp.scr('hr', 'I-9 forms') ~ 'Ready for section 2' and pg_temp.scr('hr', 'I-9 forms') !~ 'citizen', 'The list says what is next, and nothing about her');
select t_ok(pg_temp.scr('hr', 'I-9 forms', :'f') ~ 'A citizen of the United States' and pg_temp.scr('hr', 'I-9 forms', :'f') ~ 'Who opened this form' and pg_temp.scr('hr', 'I-9 forms', :'f') ~ 'Sid Specialist', 'Opening it shows section 1, and writes down who opened it');
select t_ok(look(format('select count(*) from hr_file_opens where ref = %L and did = %L', :'f', 'Opened')) = '1', 'once for the same person in ten minutes');
select t_ok(pg_temp.why(i9_section2(:'f', pg_temp.a('two', '{"c_doc":""}'), 'Sid Specialist')) ~ 'List C' and pg_temp.why(i9_section2(:'f', pg_temp.a('two', '{"b_doc":"A1"}'), 'Sid Specialist')) ~ 'List B', 'A List B paper goes with a List C paper');
select t_ok(pg_temp.why(i9_section2(:'f', pg_temp.a('two', '{"saw":"No"}'), 'Sid Specialist')) ~ 'saw the papers themselves' and pg_temp.why(i9_section2(:'f', pg_temp.a('two', '{"c_number":"666-12-3456"}'), 'Sid Specialist')) ~ 'last four', 'by the person who saw them, with no whole Social Security number');
select t_ok(pg_temp.why(i9_section2(:'f', pg_temp.a('two', '{"short":"Yes","receipt":"lost"}'), 'Sid Specialist')) ~ 'less than three business days', 'No receipt for a job of a day or two');
select t_ok(t_allowed(i9_section2(:'f', pg_temp.a('two', '{"receipt":"lost"}'), 'Sid Specialist')), 'A receipt is taken for a lost paper');
select t_ok(look(format('select receipt_by = first_day + 90 and look_again_by is null from i9_forms where id = %L', :'f')) = 'true' and pg_temp.scr('hr', 'I-9 forms') ~ 'On a receipt', 'for ninety days');
select t_ok(t_allowed(i9_section2(:'f', pg_temp.a('two'), 'Sid Specialist')) and look(format('select receipt_by is null from i9_forms where id = %L', :'f')) = 'true', 'Then the paper itself is written down');
select t_ok(pg_temp.scr('hr', 'I-9 forms', :'f') ~ 'ending 8877' and pg_temp.scr('hr', 'I-9 forms', :'f') !~ '00998877', 'A document''s number shows by its last four');
select t_ok(pg_temp.scr('hr', 'I-9 forms', :'f') ~ 'as signed before', 'What was signed before is kept beside it');
select t_ok(pg_temp.why(i9_section2(:'f', pg_temp.a('two'), 'Sid Specialist')) ~ 'is signed', 'A finished section isn''t signed over');

-- ===== Never judged, never edited =====
select t_ok(pg_temp.why(i9_supplement_b(:'f', '{"kind":"Permission to work","n_doc":"C1","read":"Yes"}', 'Sid Specialist')) ~ 'never done for someone who marked citizen', 'A citizen''s form is never looked at again');
reset role;
do $$ begin update i9_parts set signed_name = 'Someone else'; raise exception 'it changed'; exception when others then perform t_ok(sqlerrm ~ 'never changed', 'A signed part can''t be edited, not even by the server'); end $$;
set role authenticated; select pg_temp.as_(:'SPEC');
select t_ok(pg_temp.why(i9_reopen(:'f', 'Section 1', 'x')) ~ 'what is wrong' and t_allowed(i9_reopen(:'f', 'Section 1', 'The middle initial is missing')), 'A part is opened again with a reason');
select pg_temp.as_(:'NIA');
select t_ok(pg_temp.scr('campus', 'My papers') ~ 'The middle initial is missing' and t_allowed(i9_section1(:'f', pg_temp.a('one', jsonb_build_object('status', 'authorized', 'number_kind', 'USCIS or A-Number', 'number', 'A001234567', 'ends', 'Yes', 'expires', :'today'::date + 60)), 'Nia Start')), 'and she signs it again');
reset role; select t_ok((select count(*) = 2 and count(*) filter (where why ~ 'middle initial') = 1 from i9_parts where form = :'f' and part = 'Section 1'), 'with the first one, and the reason, kept');
select t_ok((select look_again_by = :'today'::date + 60 from i9_forms where id = :'f'), 'A form with an end date is looked at again by then');

-- ===== Looking again, a rehire, a name =====
set role authenticated; select pg_temp.as_(:'SPEC');
select t_ok(pg_temp.scr('hr', 'I-9 forms') ~ 'Look again soon', 'The people named see it coming');
select pg_temp.as_(:'CLERK');
select t_ok(pg_temp.scr('hr', 'New hires', :'NIA') !~* 'look again|permission' and hr_app_onboarding()::text !~* 'permission|look again', 'and nobody else sees anything of it');
select pg_temp.as_(:'SPEC');
select t_ok(pg_temp.why(i9_supplement_b(:'f', '{"kind":"Permission to work","read":"Yes"}', 'Sid Specialist')) ~ 'They choose which one' and pg_temp.why(i9_supplement_b(:'f', '{"kind":"Permission to work","n_doc":"B1","read":"Yes"}', 'Sid Specialist')) ~ 'List A or C', 'They show one from List A or List C');
select t_ok(t_allowed(i9_supplement_b(:'f', '{"kind":"Permission to work","n_doc":"C1","n_number":"3456","read":"Yes"}', 'Sid Specialist')) and look(format('select look_again_by is null from i9_forms where id = %L', :'f')) = 'true', 'A paper with no end date ends the looking');
select t_ok(pg_temp.why(i9_supplement_b(:'f', '{"kind":"Permission to work","n_doc":"C1","read":"Yes"}', 'Sid Specialist')) ~ 'not allowed', 'and papers aren''t asked for again without a date');
reset role; update hr_employees set status = 'Terminated', last_day = :'today'::date + 400 where person = :'NIA';
select t_ok((select _i9_keep_until(x) = (x.first_day + interval '3 years')::date from i9_forms x where id = :'f'), 'After a year''s work a form is kept three years from the hire');
update hr_employees set last_day = :'today'::date + 1200 where person = :'NIA';
select t_ok((select _i9_keep_until(x) = (:'today'::date + 1200 + interval '1 year')::date from i9_forms x where id = :'f'), 'and after longer, a year from the last day');
update hr_employees set status = 'Active', last_day = null where person = :'NIA';
select _hire_papers(:'NIA', :'today'::date + 300);
set role authenticated; select pg_temp.as_(:'SPEC');
select t_ok(pg_temp.why(i9_supplement_b(:'f', jsonb_build_object('kind', 'Hired again', 'rehired', :'today'::date + 1500, 'read', 'Yes'), 'Sid Specialist')) ~ 'Type the day|three years', 'Hired again after three years, it is a new form');
select t_ok(t_allowed(i9_supplement_b(:'f', jsonb_build_object('kind', 'Hired again', 'rehired', :'today'::date + 300, 'read', 'Yes'), 'Sid Specialist')), 'Hired again sooner, Supplement B will do');
select t_ok(look(format('select count(*) from i9_forms where person = %L and set_aside_at is null', :'NIA')) = '1' and look(format('select count(*) from onboarding_items where person = %L and paper like %L and done_at is null', :'NIA', 'i9%')) = '0', 'and the new form isn''t needed');

-- ===== Your own, a key that is missing, a name taken off =====
reset role; insert into hr_employees (person, hire_date) values (:'SPEC', :'today') on conflict do nothing; select _hire_papers(:'SPEC', :'today');
select id as own from i9_forms where person = :'SPEC' \gset
set role authenticated; select pg_temp.as_(:'SPEC');
select t_ok(not t_allowed(i9_section2(:'own', pg_temp.a('two'), 'Sid Specialist')) and shared_screen('hr', 'I-9 forms', :'own') ->> 'title' is null and not t_allowed(i9_reopen(:'own', 'Section 1', 'My own form')), 'Nobody works on their own form there');
select set_config('k12.sis_key', '', false);
select t_ok(pg_temp.why(i9_section1(:'own', pg_temp.a('one'), 'Sid Specialist')) ~ 'key', 'Without the key nothing is kept');
select set_config('k12.sis_key', repeat('k', 40), false);
select pg_temp.as_(:'DIR'); select i9_name_person(:'SPEC', false); select pg_temp.as_(:'SPEC');
select t_ok(shared_screen('hr', 'I-9 forms', :'f')::text !~ 'Nia', 'Taken off the list, the forms close');
reset role; update organizations set kind = 'district' where id = :'A'; set role authenticated; select pg_temp.as_(:'DIR');
select t_ok(pg_temp.scr('hr', 'I-9 forms') ~ 'off for this district', 'In a real district the page says it is off, and why');
select pg_temp.as_(:'SPEC');
select t_ok(pg_temp.why(i9_section1(:'own', pg_temp.a('one'), 'Sid Specialist')) ~ 'off for this district', 'and nothing is kept there');
