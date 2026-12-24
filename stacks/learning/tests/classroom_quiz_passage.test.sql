-- fixture: none
-- Something to read in front of several questions (0594): it has no points, no number and no answer, it stays with its
-- questions when they are mixed, and it never waits for a mark. Synthetic.
\i stacks/learning/tests/classroom_setup.sql
reset role;
create function one(p_sql text) returns text language plpgsql security definer as $$ declare r text; begin execute p_sql into r; return r; end $$;
grant execute on function one(text) to authenticated;
set role authenticated;
select who(:'TCH');
\set P1 '{"id": "q2", "kind": "passage", "prompt": "Rain fell all night. By morning the creek was high.", "points": 9, "answer": "x", "feedback": "secret"}'
\set A1 '{"id": "q3", "kind": "true_false", "prompt": "It rained.", "answer": true, "points": 2}'
\set A2 '{"id": "q4", "kind": "blank", "prompt": "The [[1]] was high.", "answer": ["creek"], "points": 2}'
\set P2 '{"id": "q5", "kind": "passage", "prompt": "The mill stood by the road."}'
\set B1 '{"id": "q6", "kind": "essay", "prompt": "What stood by the road?", "points": 3}'
\set Z0 '{"id": "q1", "kind": "number", "prompt": "2 + 2", "answer": {"value": "4"}, "points": 1}'
select jsonb_build_array(:'Z0'::jsonb, :'P1'::jsonb, :'A1'::jsonb, :'A2'::jsonb, :'P2'::jsonb, :'B1'::jsonb) as items \gset
select t_ok(not t_allowed(save_quiz(:'cls', 'Only words', jsonb_build_array(:'P1'::jsonb))), 'Something to read alone is not a quiz');
select t_ok(save_quiz(:'cls', 'Empty', jsonb_build_array(:'A1'::jsonb, '{"kind": "passage", "prompt": " "}'::jsonb)) ->> 'reason' ~ 'Question 2', 'and it needs its words');
select save_quiz(:'cls', 'Reading check', :'items', '{"attempts": null, "shuffle_questions": true, "show": "answers"}', p_publish => true) as made \gset
select :'made'::jsonb ->> 'id' as quiz \gset
select t_ok((:'made'::jsonb ->> 'points')::numeric = 8, 'Its points are its questions'' alone');
select t_ok(quiz_editor(:'quiz') -> 'items' -> 1 = '{"id": "q2", "kind": "passage", "prompt": "Rain fell all night. By morning the creek was high.", "points": 0, "answer": null, "standards": [], "files": [], "feedback": ""}', 'Points, an answer or a note on it are dropped');
select t_ok((select q ->> 'questions' from jsonb_array_elements(my_quizzes() -> 'quizzes') q where q ->> 'id' = :'quiz') = '4', 'The list counts four questions');
select t_ok((check_quiz_preview(:'quiz', '{"q1": "4", "q3": true, "q4": ["creek"], "q6": "A mill"}') ->> 'waiting')::int = 1 and (check_quiz_preview(:'quiz', '{"q1": "4", "q3": true, "q4": ["creek"], "q6": "A mill"}') ->> 'score')::numeric = 5, 'Trying it out marks only the questions');
select save_question_bank('Reading', p_shared => false) ->> 'id' as bank \gset
select t_ok(save_questions(:'bank', jsonb_build_array(:'P1'::jsonb), false)::text ~ 'stays with its quiz', 'A bank keeps questions, not what they are about');

select who(:'SA');
select t_ok((my_quiz(:'quiz') ->> 'questions')::int = 4, 'Ava is told of four questions');
create function pg_temp.sit(p_quiz uuid) returns text language plpgsql as $$
declare st jsonb; o text; begin
  st := start_quiz(p_quiz, null);
  o := (select string_agg(q ->> 'id', ' ' order by n) from jsonb_array_elements(st -> 'attempt' -> 'questions') with ordinality x(q, n));
  if st::text ~ 'secret' then return 'leak'; end if;
  perform hand_in_quiz((st -> 'attempt' ->> 'id')::uuid, '{"q1": "4", "q3": true, "q4": ["creek"], "q2": "scribble", "q6": "The mill"}');
  return o; end $$;
select array_agg(pg_temp.sit(:'quiz')) as orders from generate_series(1, 24) \gset
select t_ok((select bool_and(o ~ 'q2 q3 q4' and o ~ 'q5 q6' and length(o) = 17) from unnest(:'orders'::text[]) o), 'Mixed, each passage keeps its own questions after it, in order');
select t_ok((select count(distinct o) from unnest(:'orders'::text[]) o) > 1, 'and the sets do change places');
select t_ok(one(format($$select bool_and(possible = 8 and waiting = 1 and marks -> 'q2' ->> 'points' = '0.00') from quiz_attempts where assignment = %L$$, :'quiz')) = 'true', 'Only the written answer waits for a mark');
select who(:'TCH');
select t_ok(quiz_results(:'quiz') -> 'questions' @> '[{"id": "q1", "number": 1}, {"id": "q3", "number": 2}, {"id": "q4", "number": 3}, {"id": "q6", "number": 4}]' and jsonb_array_length(quiz_results(:'quiz') -> 'questions') = 4, 'Results number the four questions and leave the reading out');
select t_ok(not exists (select 1 from jsonb_array_elements(quiz_results(:'quiz') -> 'to_mark') m where m ->> 'question' in ('q2', 'q5')), 'and there is nothing on it to mark');
