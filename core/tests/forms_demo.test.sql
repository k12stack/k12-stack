-- Forms (0376), as the demo's own people: a department makes a form, a second person approves it, staff and families answer,
-- and only the right people read a name or a private answer.
\i supabase/seed/demo.sql
\i supabase/seed/demo_it.sql
\i supabase/seed/demo_campus.sql
\i supabase/seed/demo_students.sql
\i supabase/seed/demo_learning.sql
\i supabase/seed/demo_sis.sql
\i supabase/seed/demo_forms.sql

select set_config('k12.sis_key', coalesce(nullif(current_setting('k12.sis_key', true), ''), repeat('k', 40)), false);
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
insert into auth.users (id, is_anonymous) select md5('fo' || key)::uuid, true from demo_personas where person is not null;
insert into demo_sessions (auth_user_id, persona) select md5('fo' || key)::uuid, key from demo_personas where person is not null;
create function fo_as(p text) returns void language sql as $$ select set_config('request.jwt.claim.sub', md5('fo' || p)::uuid::text, false) $$;
create function fo_q(p_sql text) returns text language plpgsql security definer as $$ declare n text; begin execute p_sql into n; return n; end $$;
insert into auth.users (id) select md5('fo-' || k)::uuid from unnest(array['maria', 'daniel', 'lily']) k;
insert into org_members (auth_user_id, org_id) select md5('fo-' || k)::uuid, 'a0000000-0000-0000-0000-000000000001' from unnest(array['maria', 'daniel', 'lily']) k;
insert into user_org (auth_user_id, org_id) select md5('fo-' || k)::uuid, 'a0000000-0000-0000-0000-000000000001' from unnest(array['maria', 'daniel', 'lily']) k on conflict do nothing;
update guardians set auth_user_id = md5('fo-maria')::uuid where id = 'd6000000-0000-0000-0000-000000000001';
update guardians set auth_user_id = md5('fo-daniel')::uuid where id = 'd6000000-0000-0000-0000-000000000002';
update guardians set auth_user_id = md5('fo-lily')::uuid where email = 'lily.chen@demo.example';
create function fo_fam(p text) returns void language sql as $$ select set_config('request.jwt.claim.sub', md5('fo-' || p)::uuid::text, false) $$;
create function fo_todo(p_like text) returns int language sql as $$ select count(*)::int from jsonb_array_elements(my_work() -> 'items') i where i ->> 'source' = 'core.forms' and i ->> 'title' like p_like $$;
create function fo_why(j jsonb) returns text language sql as $$ select case when (j ->> 'allowed')::boolean then 'allowed' else j ->> 'reason' end $$;
grant execute on function fo_as(text), fo_q(text), fo_fam(text), fo_todo(text), fo_why(jsonb) to authenticated;
\set MIA 'd5000000-0000-0000-0000-000000000001'
\set TRIP 'f7600000-0000-0000-0000-000000000001'
\set KIT 'f7600000-0000-0000-0000-000000000002'
\set CLUB1 'f7610000-0000-0000-0000-000000000003'
select count(*) as n from form_answers \gset
\i supabase/seed/demo_forms.sql
select t_ok((select count(*) from form_answers) = :n and :n = 10, 'The demo has ten answers, and loading it again adds none');
select t_ok((select bool_and(answers is null and answers_enc is not null and position('inhaler' in encode(answers_enc, 'escape')) = 0) from form_answers where student is not null), 'What families answered is stored encrypted');
select t_ok(_form_refused('Your Social Security number') is not null and _form_refused('Bank account for the refund') is not null and _form_refused('Credit card') is not null and _form_refused('Your network password') is not null
        and _form_refused('Which bank of lockers is yours?') is null and _form_refused('Color of the card stock') is null, 'Numbers and passwords are caught, ordinary words are not');
select t_ok(_form_flag('Any allergies?') = 'Health' and _form_flag('Country of birth') = 'Immigration' and _form_flag('Religious holidays') = 'Beliefs or identity' and _form_flag('What do you need?') is null, 'Private facts are flagged');
set role authenticated;

-- ===================================================================== making one, and the second person
select fo_as('campus_teacher');
select t_ok((forms_home() -> 'build' -> 0 ->> 'id') = 'campus_rbe' and jsonb_array_length(forms_home() -> 'build') = 1, 'A teacher makes forms for their own campus');
select t_ok((form_choices('campus_rbe') ->> 'own_classes_only')::boolean and jsonb_array_length(form_choices('campus_rbe') -> 'classes') = 2, 'and asks only their own classes');
select t_ok(not t_allowed(form_choices('technology')) and not t_allowed(save_form(null, '{"unit": "technology", "title": "x"}')), 'not another department''s');
select t_ok(fo_why(save_form(null, '{"unit": "campus_rbe", "title": "T", "audience": "staff", "staff_to": {"everyone": true}, "sections": [{"questions": [{"id": "a", "kind": "short", "label": "Your SSN"}]}]}')) like '%Social Security number%', 'A question asking for a Social Security number is refused');
select t_ok(fo_why(save_form(null, '{"unit": "campus_rbe", "title": "T", "audience": "staff", "staff_to": {"everyone": true}, "sections": [{"questions": [{"id": "a", "kind": "choice", "label": "Pay with", "choices": ["Cash", "Credit card"]}]}]}')) like '%card number%', 'also when it hides in a choice');
select t_ok(fo_why(save_form(null, '{"unit": "campus_rbe", "title": "T", "audience": "staff", "staff_to": {"everyone": true}, "sections": [{"questions": [{"id": "a", "kind": "short", "label": "A", "show_if": {"q": "b", "is": "Yes"}}, {"id": "b", "kind": "yesno", "label": "B"}]}]}')) like '%comes after it%', 'A question can''t depend on a later one');
select t_ok(fo_why(save_form(null, '{"unit": "campus_rbe", "title": "T", "audience": "families", "family_to": {"campuses": ["campus_rbe"]}, "sections": [{"questions": [{"id": "a", "kind": "short", "label": "A"}]}]}')) like 'Choose which of your classes%', 'A teacher can''t ask the whole campus''s families');
select t_ok(fo_why(save_form(null, '{"unit": "campus_rbe", "title": "T", "audience": "families", "family_to": {"campuses": ["campus_lms"]}, "sections": [{"questions": [{"id": "a", "kind": "short", "label": "A"}]}]}')) = 'A campus asks only its own families.', 'or another campus''s');
select t_ok(fo_why(save_form(null, '{"unit": "campus_rbe", "title": "T", "audience": "families", "family_to": {"campuses": ["campus_rbe"]}, "sections": [{"questions": [{"id": "a", "kind": "file", "label": "A"}]}]}')) like 'A family can''t attach%', 'A family form has no file question yet');
select form_choices('campus_rbe') -> 'classes' -> 0 ->> 'id' as cls \gset
select save_form(null, jsonb_build_object('unit', 'campus_rbe', 'title', 'Garden day', 'audience', 'families', 'consent', 'My student may work in the garden.', 'route', '["principal"]'::jsonb, 'family_to', jsonb_build_object('campuses', '["campus_rbe"]'::jsonb, 'classes', jsonb_build_array(:'cls')),
  'sections', '[{"title": "S", "questions": [{"id": "shoes", "kind": "yesno", "label": "Old shoes at home?", "required": true}, {"id": "which", "kind": "short", "label": "Which size do you need?", "required": true, "show_if": {"q": "shoes", "is": "No"}}, {"id": "allergy", "kind": "long", "label": "Any allergies?"}]}]'::jsonb)) as r \gset
select :'r'::jsonb ->> 'version' as gv, :'r'::jsonb ->> 'form' as gf \gset
select t_ok(jsonb_array_length(:'r'::jsonb -> 'flags') = 1 and :'r'::jsonb -> 'flags' -> 0 ->> 'why' = 'Health', 'The allergy question is flagged for the approver');
select t_ok((submit_form(:'gv') ->> 'told')::int > 0 and (submit_form(:'gv') ->> 'reason') like '%already been sent%', 'The teacher sends it for approval, once, and someone is told');
select t_ok(fo_why(decide_form(:'gv', true, null, true)) like 'You wrote this form%', 'and can''t approve it');
select fo_as('campus_counselor');
select t_ok(not t_allowed(decide_form(:'gv', true, null, true)), 'A counselor isn''t a second person');
select fo_as('it_director');
select t_ok(not t_allowed(decide_form(:'gv', true, null, true)) and not t_allowed(form_version(:'gv')), 'nor is another department''s Director, who can''t read the draft');
select fo_as('campus_principal');
select t_ok(fo_todo('Approve a form: Garden day') = 1 and fo_todo('Approve a form: Helping%') = 1, 'It is on the principal''s to-do list');
select t_ok(fo_why(decide_form(:'gv', true)) like 'Some questions ask for private facts%', 'The approver has to say they read the flagged question');
select t_ok(fo_why(decide_form(:'gv', false)) = 'Say what to change.', 'and says what to change when sending back');
select t_ok(t_allowed(decide_form(:'gv', true, null, true)), 'The principal approves');
select t_ok(form_version(:'gv') ->> 'status' = 'Approved' and length(form_version(:'gv') ->> 'sha256') = 64, 'Approved and sealed');
reset role;
do $$ begin update form_versions set title = 'changed' where title = 'Garden day'; raise exception 'edited'; exception when others then if sqlerrm not like 'An approved form is sealed%' then raise; end if; end $$;
select t_ok(true, 'The database refuses to edit an approved version');
select t_ok((select count(*) from email_outbox where kind = 'family:form' and (subject || body) ~ '(Garden|Mia|Rivera|garden)') = 0 and (select count(*) from email_outbox where kind = 'family:form') > 0, 'Families are told, with no title and no name in the mail');
set role authenticated;

-- ===================================================================== the family answers
select fo_fam('maria');
select t_ok((select count(*) from jsonb_array_elements(my_family_forms() -> 'forms') x where x ->> 'title' = 'Garden day' and x ->> 'student' = :'MIA' and (x ->> 'open')::boolean) = 1, 'Mia''s mother sees the form for Mia');
select t_ok(not t_allowed(forms_home()) and not t_allowed(form_answers_list(:'gf')), 'and nothing on the staff side');
select t_ok(fo_why(send_family_form(:'gf', :'MIA', '{"shoes": "Yes"}')) = 'Say yes or no first.', 'She says yes or no');
select t_ok(fo_why(send_family_form(:'gf', :'MIA', '{}', true)) like 'Answer "Old shoes%', 'and answers what is required');
select t_ok(fo_why(send_family_form(:'gf', :'MIA', '{"shoes": "No"}', true)) like 'Answer "Which size%', 'and what her answer opened');
select t_ok(fo_why(send_family_form(:'gf', :'MIA', '{"shoes": "Yes", "allergy": "her number is 123-45-6789"}', true)) like 'Take the Social Security%', 'A Social Security number typed into an answer is refused');
select t_ok(fo_why(send_family_form(:'gf', 'd5100000-0000-0000-0000-000000000082', '{"shoes": "Yes"}', true)) like 'This can''t be done online%', 'She can''t answer for someone else''s child');
select send_family_form(:'gf', :'MIA', '{"shoes": "Yes", "which": "hidden", "allergy": "Bee stings"}', true) as r \gset
select t_ok(:'r'::jsonb ->> 'status' = 'Waiting' and :'r'::jsonb ->> 'goes_to' is null, 'Sent. It waits for the principal, and the family isn''t told a staff name');
select :'r'::jsonb ->> 'id' as ans \gset
select t_ok(not t_allowed(form_answer(:'ans')) and not t_allowed(decide_form_answer(:'ans', true)), 'A parent opens no staff view and approves nothing');
select fo_fam('daniel');
select t_ok((select x -> 'last' from jsonb_array_elements(my_family_forms() -> 'forms') x where x ->> 'title' = 'Garden day' and x ->> 'student' = :'MIA') = 'null'::jsonb, 'The other parent isn''t shown her answer');
select t_ok(t_allowed(send_family_form(:'gf', :'MIA', '{}', false)), 'and says no, with no more questions');

-- ===================================================================== who reads what
select fo_as('campus_teacher');
select t_ok((select x ->> 'state' from jsonb_array_elements(form_answers_list(:'gf') -> 'students') x where x ->> 'id' = :'MIA') = 'Two answers', 'Two adults who disagree show as two answers; nothing decides between them');
select t_ok((form_answers_list(:'gf') ->> 'asked')::int = 12 and (form_answers_list(:'gf') ->> 'answered')::int = 1 and jsonb_array_length(form_answers_list(:'gf') -> 'students') = 12, 'The teacher sees their class: 12 asked, 1 answered');
select t_ok(form_answers_list(:'gf')::text not like '%Bee stings%', 'The list holds no answers');
select t_ok(form_answer(:'ans')::text like '%Bee stings%' and form_answer(:'ans')::text not like '%hidden%', 'The teacher who wrote it opens one; a question that never showed isn''t kept');
select t_ok(fo_q('select count(*) from sensitive_access_log where field = ''form_answers.answers_enc''')::int > 0, 'and the opening is logged');
select t_ok(not t_allowed(decide_form_answer(:'ans', true)), 'The teacher doesn''t approve it');
select fo_as('campus_counselor');
select t_ok(form_answer(:'ans')::text not like '%Bee stings%' and form_answer(:'ans')::text like '%Kept private%', 'A counselor sees the answer without the private part');
select fo_as('it_director');
select t_ok(not t_allowed(form_answers_list(:'gf')) and not t_allowed(form_answer(:'ans')), 'Another department sees neither');
select fo_as('campus_principal');
select t_ok(fo_todo('Approve: Garden day') = 1 and t_allowed(decide_form_answer(:'ans', true)), 'The principal approves it from the to-do list');
select t_ok(fo_todo('Approve: Garden day') = 0, 'and it leaves the list');
-- A change of mind
select fo_fam('maria');
select t_ok(t_allowed(send_family_form(:'gf', :'MIA', '{}', false)), 'She changes her mind');
select fo_as('campus_principal');
select t_ok((select x ->> 'state' from jsonb_array_elements(form_answers_list(:'gf') -> 'students') x where x ->> 'id' = :'MIA') = 'No'
        and (select jsonb_array_length(x -> 'said') from jsonb_array_elements(form_answers_list(:'gf') -> 'students') x where x ->> 'id' = :'MIA') = 3, 'The answer is now no, and all three answers are still there');
reset role;
do $$ begin update form_answers set says = true where says = false; raise exception 'edited'; exception when others then if sqlerrm not like 'An answer is never changed%' then raise; end if; end $$;
select t_ok(true, 'The database refuses to change an answer');
set role authenticated;
-- Closed: a yes can still be taken back, a new yes can't be given
select fo_fam('maria'); select send_family_form(:'gf', :'MIA', '{"shoes": "Yes"}', true) as r \gset
select fo_as('campus_teacher'); select t_ok(t_allowed(close_form(:'gf')), 'The teacher closes it');
select fo_fam('maria');
select t_ok(t_allowed(send_family_form(:'gf', :'MIA', '{}', false)) and fo_why(send_family_form(:'gf', :'MIA', '{"shoes": "Yes"}', true)) like 'The form is closed%', 'After it closes a yes can be taken back, and not given');
-- Paper
select fo_as('campus_secretary');
select t_ok(form_adults(:'TRIP', 'd5100000-0000-0000-0000-000000000090') -> 'adults' -> 0 ->> 'id' = 'd6100000-0000-0000-0000-000000000090', 'The office picks from the adults who may answer');
select t_ok(fo_why(record_paper_answer(:'TRIP', 'd5100000-0000-0000-0000-000000000090', 'd6100000-0000-0000-0000-000000000090', true, ' ')) like 'Say how it came in%', 'A paper answer says how it came in');
select t_ok(t_allowed(record_paper_answer(:'TRIP', 'd5100000-0000-0000-0000-000000000090', 'd6100000-0000-0000-0000-000000000090', true, 'Signed slip')), 'and is recorded with who entered it');
select t_ok(not t_allowed(record_paper_answer(:'TRIP', 'd5100000-0000-0000-0000-000000000090', 'd6000000-0000-0000-0000-000000000001', true, 'Signed slip')), 'never for an adult who isn''t the student''s');
select fo_as('it_helpdesk');
select t_ok(not t_allowed(record_paper_answer(:'TRIP', 'd5100000-0000-0000-0000-000000000090', 'd6100000-0000-0000-0000-000000000090', true, 'Signed slip')), 'and never by someone who may not see the student');
-- A department asks families: it reads counts, not names
select save_form(null, '{"unit": "technology", "title": "Internet at home", "audience": "families", "consent": "We would like to borrow a hotspot.", "family_to": {"campuses": ["campus_rbe"], "grades": ["3"]}}') as r \gset
select :'r'::jsonb ->> 'version' as tv, :'r'::jsonb ->> 'form' as tf \gset
select t_ok(t_allowed(submit_form(:'tv')), 'Technology asks grade 3 families one yes or no, with no other question');
select fo_as('it_director'); select t_ok(t_allowed(decide_form(:'tv', true)), 'its Director approves');
select fo_fam('maria'); select t_ok(t_allowed(send_family_form(:'tf', :'MIA', '{}', true)), 'one family answers');
select fo_as('it_helpdesk');
select t_ok(jsonb_array_length(form_answers_list(:'tf') -> 'students') = 0 and (form_answers_list(:'tf') ->> 'answered')::int = 1 and form_answers_list(:'tf') -> 'yes' = 'null'::jsonb and form_answers_list(:'tf')::text not like '%Rivera%', 'Technology sees that one answered, not who, and not what one family chose');
select fo_as('campus_secretary');
select t_ok((form_answers_list(:'tf') ->> 'yes')::int = 1 and form_answers_list(:'tf')::text like '%Rivera%', 'The campus office sees its own students');
-- A court order
select fo_fam('lily');
select t_ok(jsonb_array_length(my_family_forms() -> 'forms') = 0, 'An adult whose order takes school decisions away is asked nothing');

-- ===================================================================== staff
select fo_as('campus_teacher');
select t_ok(fo_todo('Fill in:%') = 0, 'A form people fill in when they need it is on nobody''s to-do list');
select t_ok(fo_why(send_form_answer(:'KIT', '{"item": "Something else", "how_many": "2", "why": "x"}')) like 'Answer "What is it?"%', 'Something else asks what');
select t_ok(fo_why(send_form_answer(:'KIT', '{"item": "Headphones", "how_many": "two", "why": "x"}')) like 'Enter a number%', 'A number is a number');
select send_form_answer(:'KIT', '{"item": "Headphones", "how_many": "2", "why": "Reading corner"}') as r \gset
select t_ok(:'r'::jsonb ->> 'goes_to' = 'Maya Ellison (synthetic)', 'It goes to the principal first');
select :'r'::jsonb ->> 'id' as kans \gset
select t_ok(not t_allowed(decide_form_answer(:'kans', true)), 'Nobody approves their own answer');
select fo_as('it_director');
select t_ok(fo_todo('Approve: Classroom%') = 0 and not t_allowed(decide_form_answer(:'kans', true)), 'Technology waits for the principal');
select fo_as('campus_principal');
select t_ok(fo_why(decide_form_answer(:'kans', false)) = 'Say what to change.' and t_allowed(decide_form_answer(:'kans', false, 'How many students?')), 'The principal sends it back with a note');
select fo_as('campus_teacher');
select t_ok(fo_todo('Fill in: Classroom%') = 1, 'It is back on the teacher''s list');
select send_form_answer(:'KIT', '{"item": "Headphones", "how_many": "2", "why": "Reading corner, four students a day"}', null, :'kans') as r \gset
select :'r'::jsonb ->> 'id' as kans2 \gset
select t_ok(t_allowed(:'r'::jsonb) and not t_allowed(send_form_answer(:'KIT', '{"item": "Headphones", "how_many": "2", "why": "x"}', null, :'kans')), 'and is sent again, once');
select fo_as('campus_principal'); select t_ok(decide_form_answer(:'kans2', true) ->> 'next' = 'Demo IT Director', 'The principal approves; it goes to Technology');
select fo_as('it_director'); select t_ok(t_allowed(decide_form_answer(:'kans2', true)), 'Technology approves');
select t_ok(form_answer(:'kans2') ->> 'status' = 'Approved' and jsonb_array_length(form_answer(:'kans2') -> 'before') = 1, 'and the first answer is still on file');
-- The approver's own request goes up, not to themselves
select fo_as('campus_principal'); select send_form_answer(:'KIT', '{"item": "Headphones", "how_many": "1", "why": "Office"}') as r \gset
select t_ok(t_allowed(:'r'::jsonb) and :'r'::jsonb ->> 'goes_to' <> 'Maya Ellison (synthetic)', 'A principal''s own request goes to someone above them');
select fo_as('wo_director');
select t_ok(not t_allowed(form_answer(:'kans2')) and not t_allowed(form_answers_list(:'KIT')), 'Another department''s Director reads no answers');
select t_ok(jsonb_array_length(form_answers_list(:'TRIP') -> 'students') is null, 'nor the trip');
-- Versions
select fo_as('it_helpdesk');
select save_form('f7610000-0000-0000-0000-000000000002', '{"title": "Classroom equipment request", "audience": "staff", "many": true, "staff_to": {"units": ["campus_rbe"], "jobs": ["Teacher"]}, "sections": [{"questions": [{"id": "item", "kind": "short", "label": "What do you need?", "required": true}]}]}') as r \gset
select t_ok((:'r'::jsonb ->> 'no')::int = 2, 'Changing an approved form starts version 2');
select t_ok(t_allowed(submit_form((:'r'::jsonb ->> 'version')::uuid)) and form_version('f7610000-0000-0000-0000-000000000002') ->> 'status' = 'Approved', 'and version 1 stays in use until it is approved');
select fo_as('it_director'); select t_ok(t_allowed(decide_form((:'r'::jsonb ->> 'version')::uuid, true)), 'Version 2 is approved');
select t_ok((form_answer(:'kans2') ->> 'no')::int = 1 and form_answer(:'kans2')::text like '%Reading corner, four%', 'An answer keeps the version it answered');
-- New words ask again; new dates don't
select fo_as('campus_teacher');
select form_version('f7610000-0000-0000-0000-000000000001') as tv \gset
select save_form('f7610000-0000-0000-0000-000000000001', :'tv'::jsonb || jsonb_build_object('consent', :'tv'::jsonb -> 'consent_text', 'closes_on', current_date + 20)) as r \gset
select t_ok(t_allowed(:'r'::jsonb) and t_allowed(submit_form((:'r'::jsonb ->> 'version')::uuid)), 'The teacher moves the last day of the trip form');
select fo_as('campus_secretary'); select (form_answers_list(:'TRIP') ->> 'answered')::int as had \gset
select fo_as('campus_principal'); select t_ok(t_allowed(decide_form((:'r'::jsonb ->> 'version')::uuid, true, null, true)), 'The principal approves');
select t_ok((form_answers_list(:'TRIP') ->> 'answered')::int = :had and :had = 7, 'and the seven answers still count');
select fo_as('campus_teacher');
select save_form((:'r'::jsonb ->> 'version')::uuid, :'tv'::jsonb || '{"consent": "My student may go, and may swim.", "closes_on": null}') as r \gset
select t_ok(t_allowed(submit_form((:'r'::jsonb ->> 'version')::uuid)), 'Then the teacher changes the sentence');
select fo_as('campus_principal'); select t_ok(t_allowed(decide_form((:'r'::jsonb ->> 'version')::uuid, true, null, true)), 'It is approved');
select t_ok((form_answers_list(:'TRIP') ->> 'answered')::int = 0 and form_answers_list(:'TRIP')::text like '%"says": true%', 'A yes to the old sentence is not a yes to the new one: everyone is asked again, and the old answers are still there to read');
-- Someone else's form
select fo_as('it_helpdesk'); select t_ok(not t_allowed(close_form(:'TRIP')) and not t_allowed(remind_form(:'TRIP')), 'Another department can''t close or send it again');
select fo_as('campus_attendance'); select t_ok(not t_allowed(close_form(:'TRIP')) and not t_allowed(save_form((:'r'::jsonb ->> 'version')::uuid, '{"title": "x"}')), 'nor can a coworker who didn''t write it');
select fo_as('campus_counselor'); select t_ok(not t_allowed(form_to_answer(:'KIT')), 'Version 2 is for teachers at one campus: a counselor there is no longer asked');
select fo_as('hr_hourly'); select t_ok(not t_allowed(form_to_answer(:'KIT')) and jsonb_array_length(forms_home() -> 'build') = 0, 'nor is an aide, who makes no forms');
select fo_as('campus_teacher'); select t_ok(t_allowed(form_to_answer(:'KIT')), 'a teacher is');
-- Reminders, the list download, and the app's menu
reset role; update forms set told_at = now() - interval '2 days' where id = :'TRIP'; set role authenticated; select fo_as('campus_teacher');
select t_ok(fo_why(remind_form(:'TRIP')) = 'allowed', 'A reminder goes');
select t_ok(fo_why(remind_form(:'TRIP')) like 'People were told less than a day ago%', 'once a day');
select t_ok(not t_allowed(log_list_download('campus', 'Forms', array['Student', 'Answer'], 12)), 'Student answers never leave through a list download');
select t_ok(exists (select 1 from jsonb_path_query(my_app_areas(), '$.**.screen') x where x #>> '{}' = 'Forms'), 'Forms is on the phone''s menu');
select fo_as('campus_sub'); select t_ok(jsonb_array_length(forms_home() -> 'build') = 0, 'A substitute makes no forms');
-- The superintendent reads, and decides nothing here
select fo_as('supt_campus');
select t_ok(not t_allowed(save_form(null, '{"unit": "technology", "title": "x"}')), 'The superintendent makes no form');
begin read only;
select t_ok(jsonb_array_length(form_answers_list(:'KIT') -> 'staff') > 3, 'and reads the staff answers');
select t_ok(jsonb_array_length(form_answers_list(:'TRIP') -> 'students') = 0, 'but no student''s name before the notice about student records');
commit;
select acknowledge_record_notice('student') is not null;
begin read only;
select t_ok(jsonb_array_length(form_answers_list(:'TRIP') -> 'students') = 12, 'and every one after it, which is logged');
commit;
select fo_as('core');
select t_ok(not t_allowed(form_answers_list(:'KIT')) and not t_allowed(form_answer(:'kans2')) and jsonb_array_length(forms_home() -> 'forms') = 0, 'The System Architect reads none');
-- Turned off
reset role; update settings set value = 'false' where key = 'forms_to_families'; set role authenticated;
select fo_fam('maria'); select t_ok(jsonb_array_length(my_family_forms() -> 'forms') = 0 and not t_allowed(send_family_form(:'TRIP', :'MIA', '{}', false)), 'With families turned off the portal shows and takes nothing');
