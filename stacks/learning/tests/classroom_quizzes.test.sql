-- fixture: none
-- Quizzes: the key marks, an essay waits, nothing leaks the key, time limits and extra time, tries, fixing a key, banks,
-- draws, results by question and by standard (0402).
\i stacks/learning/tests/classroom_setup.sql
reset role;
-- ===== Marking, kind by kind =====
create function mk(q jsonb, a jsonb) returns numeric language sql as $$ select round(_mark_answer(_question_read(q) -> 'question', a), 3) $$;
\set QC '{"kind": "choice", "prompt": "Which is one half?", "choices": [{"id": "a", "text": "1/3"}, {"id": "b", "text": "1/2"}, {"id": "c", "text": "2/3"}], "answer": "b"}'
select t_ok(mk(:'QC', '"b"') = 1 and mk(:'QC', '"a"') = 0 and mk(:'QC', null) = 0, 'One choice');
\set QM '{"kind": "multi", "prompt": "Pick the even ones", "choices": [{"id": "a", "text": "2"}, {"id": "b", "text": "3"}, {"id": "c", "text": "4"}], "answer": ["a", "c"]}'
select t_ok(mk(:'QM', '["c", "a"]') = 1 and mk(:'QM', '["a"]') = 0.5 and mk(:'QM', '["a", "b"]') = 0 and mk(:'QM', '["a", "b", "c"]') = 0.5, 'Several choices, a wrong one taking back a right one');
select t_ok(mk(:'QM'::jsonb || '{"partial": false}', '["a"]') = 0, 'or all or nothing');
\set QB '{"kind": "blank", "prompt": "Water is [[1]] and [[2]]", "answer": [["hydrogen", "H"], "oxygen"]}'
select t_ok(mk(:'QB', '["Hydrogen ", "oxygen."]') = 1 and mk(:'QB', '["h", "iron"]') = 0.5 and mk(:'QB', '["", "oxygen"]') = 0.5, 'Fill in: capitals, spaces and a last period don''t matter');
select t_ok(mk(:'QB'::jsonb || '{"exact_case": true}', '["hydrogen", "Oxygen"]') = 0.5, 'unless the teacher says capitals count');
\set QN '{"kind": "number", "prompt": "3 divided by 4", "answer": {"value": "3/4", "within": "0.01"}}'
select t_ok(mk(:'QN', '"0.75"') = 1 and mk(:'QN', '".745"') = 1 and mk(:'QN', '"6/8"') = 1 and mk(:'QN', '"0.7"') = 0 and mk(:'QN', '"three"') = 0, 'A number: 3/4, 6/8 and 0.75 are the same answer');
select t_ok(_as_number('1 1/2') = 1.5 and _as_number('-$1,200') = -1200 and _as_number('1/0') is null, 'Mixed numbers, money and nonsense');
\set QX '{"kind": "match", "prompt": "Match", "choices": [{"id": "l1", "text": "Cat"}, {"id": "l2", "text": "Dog"}], "options": [{"id": "r1", "text": "Meow"}, {"id": "r2", "text": "Woof"}, {"id": "r3", "text": "Moo"}], "answer": {"l1": "r1", "l2": "r2"}}'
select t_ok(mk(:'QX', '{"l1": "r1", "l2": "r3"}') = 0.5, 'Matching');
\set QO '{"kind": "order", "prompt": "Smallest first", "choices": [{"id": "x", "text": "1"}, {"id": "y", "text": "2"}, {"id": "z", "text": "3"}]}'
select t_ok(mk(:'QO', '["x", "y", "z"]') = 1 and mk(:'QO', '["x", "z", "y"]') = 0.333, 'Putting in order');
\set QE '{"kind": "essay", "prompt": "Explain your thinking", "points": "4", "feedback": "Look for equal parts"}'
select t_ok(mk(:'QE', '"Because"') is null and mk(:'QE', '""') = 0, 'An essay waits for a teacher; an empty one is a zero');
select t_ok((select bool_and(_question_read(x) ? 'reason') from jsonb_array_elements('[{"kind": "choice", "prompt": "x", "choices": [{"id": "a", "text": "1"}, {"id": "b", "text": "2"}]}, {"kind": "number", "prompt": "x", "answer": {"value": "abc"}},
  {"kind": "match", "prompt": "x", "choices": [{"id": "a", "text": "1"}, {"id": "b", "text": "2"}], "options": [{"id": "r", "text": "1"}, {"id": "s", "text": "1"}], "answer": {"a": "r"}}, {"kind": "blank", "prompt": "x", "answer": [""]}, {"kind": "true_false", "prompt": "x"}, {"kind": "essay", "prompt": " "}, {"kind": "poem", "prompt": "x"}, 5]') x),
  'A question without its key isn''t a question');
-- What a student picks, found by its words, since a paper's choices carry codes
create function pick(p_attempt jsonb, p_q text, p_text text) returns text language sql as $$
  select c ->> 'id' from jsonb_array_elements(coalesce(p_attempt -> 'attempt', p_attempt) -> 'questions') q, jsonb_array_elements(coalesce(q -> 'choices', '[]') || coalesce(q -> 'options', '[]')) c where q ->> 'id' = p_q and c ->> 'text' = p_text $$;
grant execute on function pick(jsonb, text, text) to authenticated;
set role authenticated;

-- ===== Banks =====
select save_question_bank('Fractions', 'MATH3') ->> 'id' as bank \gset
select t_ok((save_questions(:'bank', jsonb_build_array(:'QC'::jsonb, '{"kind": "choice", "prompt": "broken"}'::jsonb), true) ->> 'ready')::int = 1, 'Checking a file of questions says which can''t be used');
select t_ok(not t_allowed(save_questions(:'bank', jsonb_build_array(:'QC'::jsonb, '{"kind": "choice", "prompt": "broken"}'::jsonb))) and (question_bank(:'bank') -> 'questions') = '[]', 'and nothing is saved until all can');
select t_ok((save_questions(:'bank', jsonb_build_array(:'QC'::jsonb || jsonb_build_object('standards', jsonb_build_array(:'s1')), :'QN'::jsonb, :'QM'::jsonb)) ->> 'saved')::int = 3, 'Three questions go in');
select who(:'TCH2');
select t_ok(not t_allowed(question_bank(:'bank')) and my_question_banks() -> 'banks' = '[]' and not t_allowed(save_questions(:'bank', jsonb_build_array(:'QC'::jsonb))), 'Another teacher doesn''t see a bank that isn''t shared');
select who(:'SA');
select t_ok(not t_allowed(question_bank(:'bank')) and not t_allowed(my_question_banks()), 'and a student never sees one');
select who(:'TCH');

-- ===== Making a quiz =====
select t_ok(not t_allowed(save_quiz(:'cls', 'Empty', '[]')) and not t_allowed(save_quiz(:'cls', 'Bad', '[{"kind": "choice", "prompt": "x"}]')), 'A quiz has questions with keys');
select t_ok(not t_allowed(save_quiz(:'cls', 'Draw', jsonb_build_array(jsonb_build_object('draw', jsonb_build_object('bank', :'bank', 'count', 9, 'points', 1))))), 'and draws no more than a bank holds');
select save_quiz(:'cls', 'Fractions quiz', jsonb_build_array(:'QC'::jsonb || jsonb_build_object('id', 'q1', 'points', 2, 'standards', jsonb_build_array(:'s1')), :'QN'::jsonb || '{"id": "q2", "points": 2}', :'QE'::jsonb || jsonb_build_object('id', 'q3', 'standards', jsonb_build_array(:'s2'))),
  '{"minutes": 20, "attempts": 1, "show": "answers"}', 'Show your best', 'Assessments', 100, current_date + 2, true) as z \gset
select (:'z'::jsonb ->> 'id') as z1 \gset
select t_ok((:'z'::jsonb ->> 'allowed')::boolean and (select kind || ' ' || points || ' ' || cardinality(standards) from assignments where id = :'z1') = 'quiz 100.00 2', 'The quiz is an assignment in the gradebook, with its questions'' TEKS');
select preview_quiz(:'z1') as pv \gset
select t_ok(:'pv' not like '%"answer"%' and jsonb_array_length(:'pv'::jsonb -> 'questions') = 3, 'The teacher previews it as a student sees it');
select t_ok(check_quiz_preview(:'z1', '{"q1": "b", "q2": "0.75"}') ->> 'score' = '4.00', 'and checks it without saving anything');

-- ===== Taking it =====
select who(:'SA');
select t_ok(not t_allowed(submit_work(:'z1', 'hello')) and not t_allowed(save_draft(:'z1', 'x')), 'A quiz isn''t turned in as words');
select t_ok(my_quiz(:'z1') ->> 'minutes' = '20' and (my_quiz(:'z1') ->> 'may_start')::boolean and my_quiz(:'z1') ->> 'questions' = '3', 'Ava sees the rules first');
select start_quiz(:'z1') as st \gset
select (:'st'::jsonb -> 'attempt' ->> 'id') as t1 \gset
select t_ok(:'st' not like '%"answer":%' and :'st' not like '%Look for equal parts%' and :'st' not like '%feedback%', 'The paper never has the key or the marking notes');
select t_ok(my_quiz(:'z1')::text not like '%Look for equal parts%', 'nor does her quiz page');
select t_ok((start_quiz(:'z1') ->> 'resumed')::boolean and start_quiz(:'z1') -> 'attempt' ->> 'id' = :'t1', 'Coming back opens the same try');
select t_ok((save_quiz_answers(:'t1', jsonb_build_object('q1', pick(:'st', 'q1', '1/2'), 'nope', 1)) ->> 'seconds_left')::int between 1100 and 1200, 'Answers save as she goes');
select t_ok(start_quiz(:'z1') -> 'attempt' -> 'answers' ->> 'q1' = pick(:'st', 'q1', '1/2'), 'and are there when she comes back');
select who(:'SB');
select t_ok(not t_allowed(save_quiz_answers(:'t1', '{"q1": "a"}')) and not t_allowed(hand_in_quiz(:'t1')), 'Bo can''t touch her try');
select who(:'SA');
select hand_in_quiz(:'t1', '{"q2": "6/8", "q3": "Two equal parts"}') as h \gset
select t_ok((:'h'::jsonb ->> 'waiting')::int = 1 and :'h'::jsonb ->> 'score' is null, 'Turned in: the essay waits, so there is no score yet');
select t_ok(not t_allowed(start_quiz(:'z1')) and not t_allowed(save_quiz_answers(:'t1', '{"q1": "a"}')), 'One try is one try');
select t_ok(my_quiz(:'z1')::text not like '%"answer":%', 'and the key stays hidden until it is graded');
select who(:'TCH');
select t_ok((class_gradebook(:'cls') -> 'students' -> 0 -> 'work' -> :'z1' ->> 'state') = 'submitted' and class_gradebook(:'cls') -> 'students' -> 0 -> 'average' = 'null', 'A half-marked quiz counts for nothing');
select quiz_results(:'z1') as r \gset
select t_ok(jsonb_array_length(:'r'::jsonb -> 'to_mark') = 1 and :'r'::jsonb -> 'to_mark' -> 0 ->> 'answer' = 'Two equal parts' and :'r'::jsonb -> 'to_mark' -> 0 ->> 'guide' = 'Look for equal parts', 'The teacher gets the essay with the marking notes');
select t_ok(not t_allowed(score_quiz_answer(:'t1', 'q3', 5)) and not t_allowed(score_quiz_answer(:'t1', 'q9', 1)), 'Marks fit the question');
select who(:'TCH2');
select t_ok(not t_allowed(quiz_results(:'z1')) and not t_allowed(score_quiz_answer(:'t1', 'q3', 4)) and not t_allowed(quiz_attempt(:'t1')) and not t_allowed(quiz_editor(:'z1')) and not t_allowed(preview_quiz(:'z1')), 'Another teacher sees and marks nothing');
select who(:'TCH');
select t_ok((score_quiz_answer(:'t1', 'q3', 3, 'Say equal to what') ->> 'waiting')::int = 0, 'Terry marks it');
select t_ok((student_work(:'z1', :'AVA') -> 'grade' ->> 'score')::numeric = 87.5, 'Then 7 of 8 is 87.5 of 100 in the gradebook');
select t_ok(student_work(:'z1', :'AVA') -> 'grade' -> 'levels' = jsonb_build_object(:'s1', 4, :'s2', 3), 'with a level on each TEKS from its questions');
select who(:'SA');
select t_ok(my_quiz(:'z1') -> 'attempts' -> 0 -> 'questions' -> 0 ->> 'answer' = 'b' and my_quiz(:'z1') -> 'attempts' -> 0 -> 'questions' -> 2 -> 'mark' ->> 'note' = 'Say equal to what', 'This quiz shows answers once graded, so Ava sees them and the note');

-- ===== Fixing the key =====
select who(:'TCH');
select quiz_editor(:'z1') as e \gset
select t_ok(not t_allowed(save_quiz(:'cls', 'Fractions quiz', (:'e'::jsonb -> 'items') - 0, :'e'::jsonb -> 'settings', null, 'Assessments', 100, current_date + 2, true, :'z1')), 'Once started, a question can''t be taken out');
select save_quiz(:'cls', 'Fractions quiz', jsonb_set(:'e'::jsonb -> 'items', '{0,answer}', '"c"'), :'e'::jsonb -> 'settings', null, 'Assessments', 100, current_date + 2, true, :'z1') as fx \gset
select t_ok((:'fx'::jsonb ->> 'marked_again')::int = 1 and (student_work(:'z1', :'AVA') -> 'grade' ->> 'score')::numeric = 62.5, 'A fixed key marks every try again, and keeps the teacher''s own marks');
select save_quiz(:'cls', 'Fractions quiz', :'e'::jsonb -> 'items', :'e'::jsonb -> 'settings', null, 'Assessments', 100, current_date + 2, true, :'z1');
select grade_work(:'z1', :'AVA', 90, 'Good explaining');
select score_quiz_answer(:'t1', 'q3', 1);
select t_ok((student_work(:'z1', :'AVA') -> 'grade' ->> 'score')::numeric = 90, 'A score the teacher types is never written over by the key');

-- ===== Time =====
select t_ok(t_allowed(set_extra_time(:'cls', :'BO', 50)) and not t_allowed(set_extra_time(:'cls', :'BO', 900)), 'Bo gets half again as long, with no reason stored');
select who(:'SB');
select t_ok(my_quiz(:'z1') ->> 'minutes' = '30', 'and sees 30 minutes');
select start_quiz(:'z1') as st \gset
select (:'st'::jsonb -> 'attempt' ->> 'id') as t2 \gset
select save_quiz_answers(:'t2', jsonb_build_object('q1', pick(:'st', 'q1', '1/2')));
reset role; update quiz_attempts set started_at = now() - interval '40 minutes', closes_at = now() - interval '5 minutes' where id = :'t2'; set role authenticated;
select t_ok((save_quiz_answers(:'t2', '{"q1": "a", "q2": "0.75"}') ->> 'closed')::boolean, 'After time is up nothing more saves');
select t_ok((my_quiz(:'z1') -> 'attempts' -> 0 ->> 'ran_out')::boolean, 'and what was saved is turned in');
select who(:'TCH');
select t_ok((quiz_attempt(:'t2') -> 'attempt' ->> 'score')::numeric = 2 and quiz_attempt(:'t2') -> 'attempt' ->> 'waiting' = '0', 'marked on what was saved: an empty essay is a zero, not a wait');
select t_ok((allow_quiz_try(:'z1', :'BO') ->> 'tries')::int = 2, 'Terry gives Bo another try');
select who(:'SB');
select start_quiz(:'z1') -> 'attempt' ->> 'id' as t3 \gset
select t_ok(:'t3' <> :'t2', 'which he starts');
select t_ok(my_quiz(:'z1')::text not like '%"answer":%', 'With a try open, the answers to his last one are put away again');
reset role; update quiz_attempts set closes_at = now() - interval '5 minutes' where id = :'t3';
select t_ok(quiz_time_sweep_all() = 1, 'Left open, it is turned in by itself'); set role authenticated;
select set_config('k12.org', :'ORG', false);
select who(:'TCH');
select t_ok((student_work(:'z1', :'BO') -> 'grade' ->> 'score')::numeric = 25, 'and the better try counts (2 of 8)');
select t_ok((select x ->> 'percent' from jsonb_array_elements(quiz_results(:'z1') -> 'questions') x where x ->> 'id' = 'q1') = '100', 'Results by question');
select t_ok((select c ->> 'count' from jsonb_array_elements(quiz_results(:'z1') -> 'questions' -> 0 -> 'choices') c where (c ->> 'right')::boolean) = '2', 'with how many chose each answer');
select t_ok((select x ->> 'code' from jsonb_array_elements(quiz_results(:'z1') -> 'teks') x limit 1) = 'T3.1', 'and by TEKS');

-- ===== A code, a draw, mixed order, any number of tries =====
select save_quiz(:'cls', 'Warm-up', jsonb_build_array(jsonb_build_object('draw', jsonb_build_object('bank', :'bank', 'count', 2, 'points', 5)), :'QO'::jsonb || '{"points": 5}', '{"kind": "true_false", "prompt": "0 is even", "answer": true, "points": 5}'::jsonb),
  '{"code": "Owl", "shuffle_choices": true, "shuffle_questions": true, "keep": "latest"}', null, 'Daily work', null, null, true) ->> 'id' as z2 \gset
select t_ok((select points from assignments where id = :'z2') = 20, 'Points come from the questions when none are typed');
select who(:'SB');
select t_ok((start_quiz(:'z2') ->> 'needs_code')::boolean and not t_allowed(start_quiz(:'z2', 'cat')), 'A quiz with a code waits for it');
select start_quiz(:'z2', ' owl ') as st \gset
select t_ok(jsonb_array_length(:'st'::jsonb -> 'attempt' -> 'questions') = 4 and :'st' not like '%"answer":%', 'Two drawn questions and two of its own, without keys');
select hand_in_quiz((:'st'::jsonb -> 'attempt' ->> 'id')::uuid);
select t_ok((my_quiz(:'z2') ->> 'may_start')::boolean, 'and he may try again');
select t_ok(my_quiz(:'z2')::text not like '%"answer":%' and my_quiz(:'z2') -> 'attempts' -> 0 ->> 'score' = '0.00', 'This quiz shows the score only');
select t_ok(t_error('select * from quizzes') is not null and t_error('select * from quiz_attempts') is not null and t_error('select * from questions') is not null, 'Nobody reads quizzes or keys from the tables');
select t_ok(t_error(format('select _question_read(%L)', '{}')) is not null and t_error(format('select _attempt_close(%L, true)', :'t2')) is not null, 'or runs the marking by hand');

-- ===== The paper gives nothing away =====
select who(:'TCH');
select save_quiz(:'cls', 'Order and match', jsonb_build_array(
    '{"id": "o", "kind": "order", "prompt": "Smallest first", "points": 3, "choices": [{"id": "c1", "text": "one"}, {"id": "c2", "text": "two"}, {"id": "c3", "text": "three"}]}'::jsonb,
    '{"id": "m", "kind": "match", "prompt": "Match", "points": 2, "choices": [{"id": "c1", "text": "Cat"}, {"id": "c2", "text": "Dog"}], "options": [{"id": "m1", "text": "Meow"}, {"id": "m2", "text": "Woof"}, {"id": "m3", "text": "Moo"}], "answer": {"c1": "m1", "c2": "m2"}}'::jsonb),
  '{"attempts": 2, "show": "answers"}', null, 'Daily work', null, null, true) ->> 'id' as z3 \gset
select who(:'SA');
select start_quiz(:'z3') as st \gset
select (:'st'::jsonb -> 'attempt' ->> 'id') as t4 \gset
select t_ok(:'st' not like '%"c1"%' and :'st' not like '%"m1"%' and :'st' not like '%salt%', 'Choices to put in order or match come under codes, not in the key''s order');
select save_quiz_answers(:'t4', '{"q1001": ["c1", "c2", "c3"], "q1002": {"c1": "m1", "c2": "m2"}}');
select t_ok(start_quiz(:'z3') -> 'attempt' ->> 'answers' not like '%c1%', 'and guessing at the old names earns nothing');
select hand_in_quiz(:'t4', jsonb_build_object('q1001', jsonb_build_array(pick(:'st', 'q1001', 'one'), pick(:'st', 'q1001', 'three'), pick(:'st', 'q1001', 'two')), 'q1002', jsonb_build_object(pick(:'st', 'q1002', 'Cat'), pick(:'st', 'q1002', 'Meow'), pick(:'st', 'q1002', 'Dog'), pick(:'st', 'q1002', 'Moo')))) as h \gset
select t_ok((:'h'::jsonb ->> 'score')::numeric = 2 and (:'h'::jsonb ->> 'possible')::numeric = 5, 'Her own answers are marked right: one of three places, one of two pairs');
select t_ok(my_quiz(:'z3')::text not like '%"answer":%' and my_quiz(:'z3') -> 'attempts' -> 0 ->> 'score' = '2.00', 'With a try left she gets her score and not the answers');
select who(:'TCH');
select t_ok(quiz_attempt(:'t4') -> 'attempt' -> 'answers' -> 'q1002' = '{"c1": "m1", "c2": "m3"}' and quiz_attempt(:'t4')::text not like '%salt%', 'The teacher reads what she chose');
select quiz_editor(:'z3') as e \gset
select save_quiz(:'cls', 'Order and match', jsonb_set(:'e'::jsonb -> 'items', '{1,answer}', '{"c1": "m1", "c2": "m3"}'), :'e'::jsonb -> 'settings', null, 'Daily work', null, null, true, :'z3');
select t_ok((quiz_attempt(:'t4') -> 'attempt' ->> 'score')::numeric = 3, 'and a fixed key still finds it');
select who(:'SA'); select start_quiz(:'z3') as st \gset
select hand_in_quiz((:'st'::jsonb -> 'attempt' ->> 'id')::uuid);
select t_ok(my_quiz(:'z3') -> 'attempts' -> 1 -> 'questions' -> 1 -> 'answer' = '{"c1": "m1", "c2": "m3"}', 'Every try used, she sees the answers');
