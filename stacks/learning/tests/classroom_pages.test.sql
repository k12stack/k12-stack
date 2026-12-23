-- fixture: none
-- A class's page: units, pages, work and materials, posted when ready; updates to the whole class; what students and
-- families see (0401).
\i stacks/learning/tests/classroom_setup.sql
select save_unit(:'cls', 'Unit 1: Fractions', 'Weeks 1 to 3') ->> 'id' as u1 \gset
select save_unit(:'cls', 'Unit 2: Measurement') ->> 'id' as u2 \gset
select put_file('notes.pdf', 'notes', 4000, null, :'cls') as f1 \gset
select save_class_item(:'cls', 'page', 'Read this first', :'u1', E'# Halves\n\nA **half** is one of two equal parts.', ids(:'f1'), '[{"url": "https://example.org/video", "label": "Watch"}]') ->> 'id' as i1 \gset
select save_assignment(:'cls', 'Fractions poster', 'Draw it', 'Daily work', 20, null, current_date + 3, '{}') ->> 'id' as a1 \gset
select save_class_item(:'cls', 'work', '', :'u1', null, '[]', '[]', :'a1') ->> 'id' as i2 \gset
select t_ok(not t_allowed(save_class_item(:'cls', 'work', '', :'u2', null, '[]', '[]', :'a1')), 'An assignment is on the page once');
select t_ok(not t_allowed(save_class_item(:'cls', 'page', 'x', :'u1', null, '[]', '[{"url": "ftp://x"}]')) and not t_allowed(save_class_item(:'cls', 'page', '', :'u1')) and not t_allowed(save_unit(:'cls', ' ')), 'A page needs a title and web links that are links');
select t_ok(not t_allowed(save_class_item(:'cls', 'page', 'x', :'u1', null, jsonb_build_array(jsonb_build_object('id', gen_random_uuid())))), 'and files that are there');
select who(:'TCH2');
select t_ok(not t_allowed(save_unit(:'cls', 'Mine')) and not t_allowed(save_class_item(:'cls', 'page', 'x')) and not t_allowed(remove_unit(:'u1')) and not t_allowed(class_page(:'cls')) and not t_allowed(post_class_update(array[:'cls']::uuid[], 'Hi')), 'Another teacher can''t open or change it');

-- Drafts
select concat_ws('/', :'ORG', :'cls', 'shared', encode(sha256('notes'::bytea), 'hex') || '.pdf') as notes \gset
select who(:'SA');
select t_ok(not learning_file_access(:'notes', false), 'A file on a page nobody has posted can''t be opened by a student');
select class_page(:'cls') as p \gset
select t_ok(:'p'::jsonb ->> 'viewer' = 'student' and :'p'::jsonb -> 'units' = '[]' and :'p'::jsonb -> 'other_work' = '[]', 'Students see nothing of a draft unit');
select who(:'TCH');
select t_ok((post_unit(:'u1') ->> 'work_waiting')::int = 1, 'Posting a unit says work in it is still a draft');
select who(:'SA');
select class_page(:'cls') as p \gset
select t_ok(jsonb_array_length(:'p'::jsonb -> 'units') = 1 and jsonb_array_length(:'p'::jsonb -> 'units' -> 0 -> 'items') = 1 and :'p'::jsonb -> 'units' -> 0 -> 'items' -> 0 -> 'files' -> 0 ->> 'name' = 'notes.pdf', 'Students see the posted unit and its page, and not the draft work');
select t_ok(learning_file_access(:'p'::jsonb -> 'units' -> 0 -> 'items' -> 0 -> 'files' -> 0 ->> 'path', false), 'and can open its file');
select who(:'TCH');
select t_ok((post_unit(:'u1', true) ->> 'work_posted')::int = 1, 'With its work when asked');
select who(:'SA');
select t_ok(class_page(:'cls') -> 'units' -> 0 -> 'items' -> 1 -> 'work' ->> 'state' = 'not_started', 'and then the work shows with where it stands');
select who(:'TCH');
select save_class_item(:'cls', 'page', 'Next week', :'u1', 'Later', '[]', '[]', null, null, true, now() + interval '5 days') ->> 'id' as i3 \gset
select save_assignment(:'cls', 'Pop quiz on paper', null, 'Daily work', 10, null, current_date, '{}', true, null, null, 'in_class') ->> 'id' as a2 \gset
select who(:'SA');
select t_ok(jsonb_array_length(class_page(:'cls') -> 'units' -> 0 -> 'items') = 2, 'A page set for a later day waits for it');
select t_ok(class_page(:'cls') -> 'other_work' -> 0 ->> 'title' = 'Pop quiz on paper', 'Work posted from the gradebook still shows on the page');

-- A date to open on, sent the way the first screens did (not posted, with a date) and the way they do now
select who(:'TCH');
select save_unit(:'cls', 'Unit 9: Opens by itself', null, false, now() + interval '3 days') ->> 'id' as u9 \gset
select put_file('later.pdf', 'later', 4000, null, :'cls') as f9 \gset
select save_class_item(:'cls', 'page', 'Opens with it', :'u9', 'Soon', ids(:'f9'), '[]', null, null, true);
select concat_ws('/', :'ORG', :'cls', 'shared', encode(sha256('later'::bytea), 'hex') || '.pdf') as later \gset
select who(:'SA');
select t_ok(class_page(:'cls')::text not like '%Opens by itself%' and not learning_file_access(:'later', false), 'A unit with a later date waits, and so do its files');
reset role; update class_units set publish_at = now() - interval '1 minute' where id = :'u9'; set role authenticated;
select t_ok(class_page(:'cls')::text like '%Opens with it%' and learning_file_access(:'later', false), 'When the day comes it opens with nobody pressing anything');
select who(:'TCH'); select remove_unit(:'u9');

-- Order
select who(:'TCH');
select t_ok(t_allowed(arrange_class_page(:'cls', array[:'u2', :'u1']::uuid[], jsonb_build_array(jsonb_build_object('id', :'i2', 'unit', :'u1'), jsonb_build_object('id', :'i1', 'unit', null)))), 'The whole order saves at once');
select class_page(:'cls') as p \gset
select t_ok(:'p'::jsonb -> 'units' -> 0 ->> 'title' = 'Unit 2: Measurement' and :'p'::jsonb -> 'top' -> 0 ->> 'title' = 'Read this first', 'and a page can move to the top');
select t_ok((remove_class_item(:'i2') ->> 'work_kept')::boolean, 'Taking work off the page');
select t_ok((select count(*) from assignments where id = :'a1') = 1, 'keeps the assignment');
select t_ok((remove_unit(:'u1') ->> 'items')::int = 1, 'Removing a unit removes what was in it');

-- Updates and families
select t_ok(t_allowed(post_class_update(array[:'cls']::uuid[], 'Field day is Friday. Wear sneakers.', '[]', '[]', true)), 'Terry posts an update to the class');
select t_ok(not t_allowed(post_class_update(array[:'cls']::uuid[], ' ')), 'with something in it');
select who(:'GA');
select family_class_page(:'AVA', :'cls') as p \gset
select t_ok(:'p'::jsonb -> 'updates' -> 0 ->> 'body' like 'Field day%' and :'p'::jsonb -> 'top' = '[]' and (:'p'::jsonb ->> 'page_shared')::boolean = false, 'Ava''s parent sees the update, and not the page until the teacher shares it');
select t_ok(not learning_file_access((select concat_ws('/', :'ORG', :'cls', 'shared', encode(sha256('notes'::bytea), 'hex') || '.pdf')), false), 'nor its files');
select who(:'TCH');
select put_file('form.pdf', 'form', 4000, null, :'cls') as ff \gset
select put_file('hand.pdf', 'hand', 4000, null, :'cls') as fh \gset
select post_class_update(array[:'cls']::uuid[], 'The form is here', '[]', ids(:'ff'));
select set_assignment_files(:'a1', ids(:'fh'));
select who(:'GA');
select t_ok(learning_file_access((select concat_ws('/', :'ORG', :'cls', 'shared', encode(sha256('form'::bytea), 'hex') || '.pdf')), false)
  and learning_file_access((select concat_ws('/', :'ORG', :'cls', 'shared', encode(sha256('hand'::bytea), 'hex') || '.pdf')), false), 'but a file on an update or handed out with her child''s work opens');
select who(:'TCH');
select remove_class_update(id) from (select (x ->> 'id')::uuid id from jsonb_array_elements(class_page(:'cls') -> 'updates') x where x ->> 'body' = 'The form is here') y;
select who(:'GA');
select t_ok(not learning_file_access((select concat_ws('/', :'ORG', :'cls', 'shared', encode(sha256('form'::bytea), 'hex') || '.pdf')), false), 'until the update is taken down');
select t_ok(not t_allowed(family_class_page(:'BO', :'cls')), 'nor another child''s class through that child');
select who(:'TCH');
select save_class_page(:'cls', 'Welcome to Room 12', true);
select who(:'GA');
select t_ok(family_class_page(:'AVA', :'cls') -> 'top' -> 0 ->> 'title' = 'Read this first' and family_class_page(:'AVA', :'cls') -> 'class' ->> 'intro' = 'Welcome to Room 12', 'Then she sees what students see');
select t_ok(learning_file_access((select concat_ws('/', :'ORG', :'cls', 'shared', encode(sha256('notes'::bytea), 'hex') || '.pdf')), false), 'and opens its files');
select who(:'PRIN');
select class_page(:'cls') as p \gset
select t_ok(:'p'::jsonb ->> 'viewer' = 'campus' and t_allowed(remove_class_update((:'p'::jsonb -> 'updates' -> 0 ->> 'id')::uuid)), 'The principal reads the page and can take an update down');
select who(:'SA');
select t_ok(class_page(:'cls') -> 'updates' = '[]', 'It is gone for the class');
reset role;
select t_ok((select count(*) from class_updates where removed_by = :'PRIN') = 1, 'and kept, with who took it down');
