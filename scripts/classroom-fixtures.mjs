// Records the answers the class page, grading, quiz and rubric screens read (app/tests/classroom-fixtures.js) from a
// database that has every migration and the demo district, through the real server functions as the demo Teacher.
// Usage: node scripts/classroom-fixtures.mjs <database>     When a function's answer changes shape, run it again.
import { execFileSync } from 'node:child_process';
import { writeFileSync } from 'node:fs';
const db = process.argv[2]; if (!db) { console.error('database name'); process.exit(1); }
const U = 'ee000000-0000-0000-0000-000000000001';
const run = sql => execFileSync('psql', ['-X', '-At', '-q', '-v', 'ON_ERROR_STOP=1', '-d', db], { input: sql, encoding: 'utf8', maxBuffer: 1 << 28 }).trim();
const T = 'a0000000-0000-0000-0000-000000000001';
const id = sql => run(`select set_config('k12.org', '${T}', false) \\g /dev/null\n${sql}`);
const work = id(`select id from assignments where org_id = '${T}' and title like 'Comparing fractions%'`);
const quiz = id(`select id from assignments where org_id = '${T}' and title = 'Fractions check'`);
const cls = id(`select class from assignments where id = '${work}'`);
const kid = id(`select student from grades where assignment = '${work}' and late_percent = 0 limit 1`);
const marked = id(`select student from work_marks where assignment = '${work}' limit 1`);          // the page with the teacher's pen and voice on it
const step = id(`select id from class_items where class = '${cls}' and after_percent is not null limit 1`);
const bank = id(`select id from question_banks where org_id = '${T}' limit 1`);
const tries = id(`select id from quiz_attempts where assignment = '${quiz}' and waiting = 0 order by score desc limit 1`);
// Group work (0685): a group that turned it in, and a student in one
const poster = id(`select id from assignments where org_id = '${T}' and title = 'Fraction poster'`);
const inGroup = id(`select student from submissions where assignment = '${poster}' and state = 'submitted' order by student limit 1`);
const drafting = id(`select student from submissions where assignment = '${poster}' and state = 'draft' order by student limit 1`);
const CALLS = {
  class_page: `class_page('${cls}')`, course_sources: `course_sources('${cls}')`, my_grading_queue: 'my_grading_queue()',
  grading_desk: `grading_desk('${work}')`, student_work: `student_work('${work}', '${kid}')`, my_rubrics: 'my_rubrics()',
  marked_work: `student_work('${work}', '${marked}')`, class_gradebook: `class_gradebook('${cls}')`, who_waits: `who_waits('${step}')`,
  my_quizzes: 'my_quizzes()', quiz_editor: `quiz_editor('${quiz}')`, quiz_results: `quiz_results('${quiz}')`, quiz_attempt: `quiz_attempt('${tries}')`,
  preview_quiz: `preview_quiz('${quiz}')`, my_question_banks: 'my_question_banks()', question_bank: `question_bank('${bank}')`,
  group_desk: `grading_desk('${poster}')`, group_student: `student_work('${poster}', '${inGroup}')`, assignment_groups_of: `assignment_groups_of('${poster}')`, suggest_groups: `suggest_groups('${poster}', 3)`,
  class_copies_state: `class_copies_state('${poster}')`,
};
const ask = call => JSON.parse(run(`
insert into auth.users (id) values ('${U}') on conflict do nothing;
delete from demo_sessions where auth_user_id = '${U}';
insert into demo_sessions (auth_user_id, persona) values ('${U}', 'learning_teacher');
select set_config('request.jwt.claims', '{"sub":"${U}"}', false) \\g /dev/null
select set_config('request.jwt.claim.sub', '${U}', false) \\g /dev/null
set role authenticated;
select ${call};`));
// The same class as two of its students and a parent see it. Nothing here is kept: each call rolls back.
const S = 'ee000000-0000-0000-0000-000000000002';
const askAs = (student, call, before = '') => JSON.parse(run(`begin;
insert into auth.users (id) values ('${S}') on conflict do nothing;
update students set auth_user_id = '${S}', birth_date = current_date - 5200 where id = '${student}';          -- a sign-in of one's own starts at 13
select set_config('request.jwt.claims', '{"sub":"${S}"}', false) \\g /dev/null
select set_config('request.jwt.claim.sub', '${S}', false) \\g /dev/null
set role authenticated;
${before}
select ${call};
rollback;`));
const sentBack = id(`select student from submissions where assignment = '${work}' and redo limit 1`);
const student = {
  class_page: askAs(sentBack, `class_page('${cls}')`), sent_back: askAs(sentBack, `my_work_detail('${work}')`), graded: askAs(kid, `my_work_detail('${work}')`), marked: askAs(marked, `my_work_detail('${work}')`),
  my_quiz: askAs(sentBack, `my_quiz('${quiz}')`), start_quiz: askAs(sentBack, `start_quiz('${quiz}')`), my_quiz_done: askAs(kid, `my_quiz('${quiz}')`), student_home: askAs(sentBack, 'student_home()'),
  group_draft: askAs(drafting, `my_work_detail('${poster}')`),
};
const out = Object.fromEntries(Object.entries(CALLS).map(([fn, call]) => [fn, ask(call)]));
writeFileSync(new URL('../app/tests/classroom-fixtures.js', import.meta.url),
  '// Recorded by scripts/classroom-fixtures.mjs from the demo district. Do not edit by hand.\nexport const CLASSROOM = ' + JSON.stringify(out) + ';\nexport const CLASSROOM_STUDENT = ' + JSON.stringify(student) + ';\n');
console.log(`Wrote app/tests/classroom-fixtures.js (${Object.keys(out).length} functions)`);
