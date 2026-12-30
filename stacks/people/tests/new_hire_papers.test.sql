-- 0870: one list of papers for each new hire: what starts it, what closes each step, the district's own notices to sign, who sees what, and that
-- a real district's own checklist is left alone. Everyone here is made up, and every number is one that is never given out.
\i stacks/people/tests/hr_group_setup.sql
\set NIA '00000000-0000-0000-0000-000000000041'
\set ABE '00000000-0000-0000-0000-000000000042'
reset role;
select set_config('k12.sis_key', repeat('k', 40), false), set_config('k12.numbers_key', repeat('n', 40), false);
insert into auth.users (id) values (:'NIA'), (:'ABE');
insert into people (id, auth_user_id, full_name, title, level, employee_id, email) values (:'NIA', :'NIA', 'Nia Start', 'Teacher', 1, 'E-41', 'nia@example.com'), (:'ABE', :'ABE', 'Abe Later', 'Custodian', 1, 'E-42', 'abe@example.com');
select (now() at time zone _tz())::date as today \gset
insert into onboarding_templates (id, name, items) values ('new_hire', 'New hire', '[{"key":"i9","label":"Form I-9 on paper","owner":"hr","days":3},{"key":"badge","label":"Pick up your badge","owner":"employee","days":0},{"key":"keys","label":"Give out keys","owner":"hr","days":0}]')
  on conflict (org_id, id) do update set items = excluded.items;
create function pg_temp.scr(s text, sc text, r text default null) returns text language sql as $$ select shared_screen(s, sc, r)::text $$;
-- Payroll's W-4 (0860). Built beside this one: where it isn't here yet, a stand-in with the same names answers, so the step is still tested.
do $$ begin
  if to_regprocedure('public.file_w4(uuid,jsonb,text,text)') is null then
    execute $f$create function _payroll_area_stop(p_area text) returns text language sql stable security definer set search_path = public as $b$ select case when kind = 'district' then 'off here' end from organizations where id = current_org() $b$ $f$;
    execute $f$create function my_w4() returns jsonb language sql stable security definer set search_path = public as $b$ select '{"allowed":true,"may_file":true,"form_years":[2027],"statement":"Under penalties of perjury","exempt_conditions":"Two conditions."}'::jsonb $b$ $f$;
    execute $f$create function file_w4(p_person uuid, p_form jsonb, p_signed_name text, p_how text default 'self') returns jsonb language plpgsql security definer set search_path = public as $b$
      begin insert into tax_elections (person, effective, form, entered_by) values (current_person_id(), current_date, p_form, current_person_id()); return '{"allowed":true,"note":"Kept."}'; end $b$ $f$;
    execute 'grant execute on function file_w4(uuid, jsonb, text, text), my_w4() to authenticated';
  end if;
end $$;
set role authenticated; select pg_temp.as_(:'DIR');
select save_position('T-5', 'Teacher', 'RBE', null, '187SEP', 1, null, null, 'Teacher scale', null, 'P-1'), save_position('X-5', 'Custodian', 'RBE', null, '187SEP', 1, null, null, 'Auxiliary 2'), save_position('T-6', 'Teacher', 'RBE', null, '187SEP', 1, null, null, 'Teacher scale', null, 'P-1');
select pg_temp.as_(:'SPEC');
select record_background_check(p, :'today'::date - 5, 'Cleared') from unnest(array[:'NIA', :'ABE']::uuid[]) p;
select record_registry_check(p, :'today'::date - 5, 'Not listed') from unnest(array[:'NIA', :'ABE']::uuid[]) p;

-- ===== The weekdays =====
reset role;
select t_ok(_weekdays_after('2026-08-03', 3) = '2026-08-06', 'Someone who starts on a Monday has section 2 due that Thursday');
select t_ok(_weekdays_after('2026-08-06', 3) = '2026-08-11' and _weekdays_after('2026-08-07', 1) = '2026-08-10' and _weekdays_after('2026-08-08', 3) = '2026-08-12', 'and a weekend is not counted');

-- ===== A real district: nothing changes =====
update organizations set kind = 'district' where id = :'A';
set role authenticated; select pg_temp.as_(:'DIR');
select t_ok(t_allowed(hire_employee(:'ABE', 'X-5', :'today'::date + 7, 'Full time', 'Hourly', 'Nonexempt')), 'A real district hires someone');
reset role;
select t_ok((select count(*) = 3 and bool_and(paper is null) and bool_or(item_key = 'i9') from onboarding_items where person = :'ABE'), 'and they get its own checklist, the paper I-9 included, and nothing else');
update settings set value = 'true' where org_id = :'A' and key in ('hr_i9_here', 'hr_newhire_report_here');
select t_ok(_newhire_mode('hr_i9_here') = 'off' and _newhire_mode('hr_newhire_report_here') = 'off', 'Its own switch alone turns nothing on');
set role authenticated; select pg_temp.as_(:'SPEC');
select t_ok(pg_temp.scr('hr', 'New hires') ~ 'off for this district' and pg_temp.scr('hr', 'New hires') ~ 'counsel', 'and the page says why');
select t_ok(start_hire_papers(:'ABE') ->> 'reason' ~ 'none are turned on', 'Starting them by hand says so too');

-- ===== A document of the district's own, from a signature template =====
reset role;
update organizations set kind = 'sandbox' where id = :'A';
insert into sig_templates (id, name, title, file_name, file_path, file_sha256, pages, roles, fields, shared, created_by) values
  ('00000000-0000-0000-0000-0000000000e1', 'Handbook receipt', 'Handbook receipt', 'handbook.pdf', :'A' || '/x/' || repeat('a', 64) || '.pdf', repeat('a', 64), '[{"w":612,"h":792}]',
   '[{"key":"r1","name":"Employee","role":"Signer","step":1,"verify":"Sign-in","person":null}]', '[{"role":"r1","kind":"Signature","page":1,"x":0.1,"y":0.6,"w":0.3,"h":0.06,"required":true}]', true, :'DIR'),
  ('00000000-0000-0000-0000-0000000000e2', 'Bus rules', 'Bus rules', 'bus.pdf', :'A' || '/x/' || repeat('b', 64) || '.pdf', repeat('b', 64), '[{"w":612,"h":792}]',
   '[{"key":"r1","name":"Employee","role":"Signer","step":1,"verify":"Sign-in","person":null},{"key":"r2","name":"Principal","role":"Signer","step":2,"verify":"Sign-in","person":null}]', '[]', true, :'DIR'),
  ('00000000-0000-0000-0000-0000000000e3', 'Mine only', 'Mine only', 'm.pdf', :'A' || '/x/' || repeat('c', 64) || '.pdf', repeat('c', 64), '[{"w":612,"h":792}]', '[{"key":"r1","name":"Employee","role":"Signer","step":1,"verify":"Sign-in","person":null}]', '[]', false, :'DIR');
\set HB '00000000-0000-0000-0000-0000000000e1'
set role authenticated; select pg_temp.as_(:'CLERK');
select t_ok(not t_allowed(hire_notice_add(:'HB', 'Everyone')), 'A clerk doesn''t choose what new hires sign');
select pg_temp.as_(:'MONA');
select t_ok(hire_notice_add('00000000-0000-0000-0000-0000000000e2', 'Everyone') ->> 'reason' ~ 'one open signer' and hire_notice_add('00000000-0000-0000-0000-0000000000e3', 'Everyone') ->> 'reason' ~ 'shared' and hire_notice_add(:'HB', 'One job title') ->> 'reason' ~ 'job title', 'A template must be shared, with one open signer, and a job title is typed');
select t_ok(t_allowed(hire_notice_add(:'HB', 'Teachers')) and t_allowed(hire_notice_add(:'HB', 'Hourly staff', null, 'Handbook receipt, hourly', 5)), 'A manager says which new hires sign it');
select t_ok(hire_notice_add(:'HB', 'Teachers') ->> 'reason' ~ 'already', 'once each');

-- ===== Hiring starts the list =====
select pg_temp.as_(:'DIR');
select t_ok(t_allowed(hire_employee(:'NIA', 'T-5', :'today'::date + 7)), 'A teacher is hired for next week');
reset role;
select t_ok((select array_agg(coalesce(paper, item_key) order by coalesce(paper, item_key)) = array['badge', 'deposit', 'i9_1', 'i9_2', 'keys', 'notice', 'numbers', 'w4'] from onboarding_items where person = :'NIA'), 'Her list holds the federal papers and the notice for teachers beside the district''s own steps, and not the paper I-9');
select t_ok((select due = _weekdays_after(:'today'::date + 7, 3) and owner = 'hr' from onboarding_items where person = :'NIA' and paper = 'i9_2') and (select due = :'today'::date + 7 from onboarding_items where person = :'NIA' and paper = 'i9_1'), 'Section 1 is due the first day and section 2 three weekdays after it');
select t_ok(_hire_papers(:'NIA', :'today'::date + 7) = 0, 'Asking twice adds nothing');
select id as hb from onboarding_items where person = :'NIA' and paper = 'notice' \gset
select envelope as env from onboarding_items where id = :'hb' \gset
select t_ok((select status = 'Sent' and template = :'HB' from sig_envelopes where id = :'env') and (select person = :'NIA' and status = 'Notified' from sig_recipients where envelope = :'env'), 'The notice went to her to sign, as an envelope of its own');

-- ===== What she sees =====
set role authenticated; select pg_temp.as_(:'NIA');
select t_ok(pg_temp.scr('campus', 'My papers') ~ 'Read and sign: Handbook receipt' and pg_temp.scr('campus', 'My papers') ~ '"screen": "Sign"' and pg_temp.scr('campus', 'My papers') ~ 'First day', 'She finds them on My papers, before the first day');
select t_ok(jsonb_path_exists(my_hr(), '$.onboarding[*] ? (@.paper == "i9_1")'), 'and on My HR');
select look(format('select id from onboarding_items where person = %L and paper = %L', :'NIA', 'deposit')) as dep, look(format('select id from onboarding_items where person = %L and paper = %L', :'NIA', 'i9_1')) as one, look(format('select id from onboarding_items where person = %L and paper = %L', :'NIA', 'i9_2')) as two \gset
select t_ok(complete_onboarding_item(:'one') ->> 'reason' ~ 'closes itself' and complete_onboarding_item(:'hb') ->> 'reason' ~ 'when it is signed', 'She can''t tick off a paper she hasn''t signed');
select t_ok(t_allowed(complete_onboarding_item(:'dep', 'Asked for a paycheck')), 'She may choose a paycheck');
select pg_temp.as_(:'SPEC');
select t_ok(complete_onboarding_item(:'two') ->> 'reason' ~ 'section 2', 'and Human Resources can''t tick off section 2');
select pg_temp.as_(:'TINA');
select t_ok(not pg_temp.scr('campus', 'My papers') ~ 'Handbook' and not t_allowed(shared_screen('hr', 'New hires')), 'Another teacher sees none of it');

-- ===== Signing the notice closes its step =====
reset role;
update sig_envelopes set status = 'Completed', completed_at = now() where id = :'env';
select t_ok((select done_at is not null and done_by = :'NIA' from onboarding_items where id = :'hb'), 'Once it is signed the step is done, by her');

-- ===== The W-4 goes in by Payroll's own door =====
set role authenticated; select pg_temp.as_(:'NIA');
select t_ok(jsonb_path_exists(shared_screen('campus', 'My papers'), '$.sections[*].rows[*].actions[*] ? (@.call == "file_w4" && @.args.p_how == "self").fields[*] ? (@.arg == "p_form.filing_status")'), 'The W-4 is filled in on her list and goes to Payroll''s own function');
select t_ok(t_allowed(file_w4(null, jsonb_build_object('form_year', extract(year from current_date)::int, 'exempt', 'No', 'filing_status', 'single', 'step2_checkbox', 'No'), 'Nia Start', 'self')), 'She signs it');
reset role; select t_ok((select done_at is not null and done_by = :'NIA' from onboarding_items where person = :'NIA' and paper = 'w4'), 'and the step is done');
set role authenticated; select pg_temp.as_(:'NIA');
select t_ok(jsonb_path_exists(shared_screen('campus', 'My papers'), '$.sections[*] ? (@.title == "Your federal Form W-4").rows[*].actions[*] ? (@.call == "file_w4")'), 'She can sign a new one any time');
select pg_temp.as_(:'TINA');
select t_ok(jsonb_path_exists(shared_screen('campus', 'My papers'), '$.sections[*] ? (@.title == "Your federal Form W-4").rows[*].actions[*] ? (@.call == "file_w4")') and shared_screen('campus', 'My papers')::text ~ 'No Form W-4 on file', 'and so can someone hired long ago, with no list of papers at all');
reset role;

-- ===== The numbers close theirs, through the existing way in =====
insert into payroll_people (person, employee_id, status) values (:'NIA', 'E-41', 'Active') on conflict do nothing; update payroll_people set status = 'Active' where person = :'NIA';
set role authenticated; select pg_temp.as_(:'NIA');
select set_config('request.jwt.claims', jsonb_build_object('sub', :'NIA', 'aal', 'aal2', 'amr', jsonb_build_array(jsonb_build_object('method', 'totp', 'timestamp', extract(epoch from now())::bigint)))::text, false);
select t_ok(t_allowed(save_my_number('tax', '{"number":"666-12-3456"}')), 'She types a made-up number where numbers are locked');
select t_ok(look(format('select done_at is null from onboarding_items where person = %L and paper = %L', :'NIA', 'numbers')) = 'true', 'The step waits for her legal name and address too');
select t_ok(t_allowed(save_my_number('facts', '{"first":"Nia","last":"Start","street":"1 Sample St","city":"Sample","state":"TX","zip":"75001"}')) and look(format('select done_at is not null from onboarding_items where person = %L and paper = %L', :'NIA', 'numbers')) = 'true', 'and then it is done');
select t_ok(pg_temp.scr('campus', 'My papers') !~ '666|3456', 'No number shows on the list');

-- ===== What Human Resources sees =====
select set_config('request.jwt.claims', '{}', false); select pg_temp.as_(:'SPEC');
select t_ok(pg_temp.scr('hr', 'New hires') ~ 'Nia Start' and pg_temp.scr('hr', 'New hires', :'NIA') ~ 'Done by' and pg_temp.scr('hr', 'New hires', :'NIA') ~ 'Handbook receipt', 'Human Resources sees what is done and by whom');
reset role; update onboarding_items set due = :'today'::date - 1 where id = :'two'; set role authenticated;
select t_ok(pg_temp.scr('hr', 'New hires') ~ '1 late, all ours', 'and what is late, and whose turn it is');
select pg_temp.as_(:'PRIN');
select t_ok(not t_allowed(shared_screen('hr', 'New hires')), 'A principal doesn''t open it');

-- ===== A document taken off, and one that couldn't go =====
select pg_temp.as_(:'MONA');
select look('select id from hire_notices where who = ''Hourly staff''') as hn \gset
select t_ok(t_allowed(hire_notice_end(:'hn')) and not t_allowed(hire_notice_end(:'hn')), 'A document comes off the list once');
reset role; update sig_templates set taken_out_at = now() where id = :'HB'; insert into people (id, full_name, title, level, active) values ('00000000-0000-0000-0000-000000000043', 'Una Newer', 'Teacher', 1, true);
insert into hr_employees (person, hire_date) values ('00000000-0000-0000-0000-000000000043', :'today'); update people set title = 'Teacher' where id = '00000000-0000-0000-0000-000000000043';
insert into position_assignments (position, person, starts) select id, '00000000-0000-0000-0000-000000000043', :'today' from positions where code = 'T-6';
select _hire_papers('00000000-0000-0000-0000-000000000043', :'today');
select t_ok((select note ~ 'Not sent' and done_at is null and envelope is null from onboarding_items where person = '00000000-0000-0000-0000-000000000043' and paper = 'notice'), 'A document whose template is gone says it was not sent, and nothing half made is left');
select t_ok((select count(*) = 0 from onboarding_items where org_id is null), 'Every step belongs to a district');
