// The classroom in a browser (0400 to 0403): the class page, grading on the work, rubrics, quizzes and banks, a course
// file brought in, and what a student and a family open. smoke.mjs runs both parts, each at its own place in the walk.
import { CLASSROOM as C, CLASSROOM_STUDENT as S } from './classroom-fixtures.js';
import { SCREENS } from './shared-screen-fixtures.js';

const CLS = C.class_page.class.id, WORK = C.grading_desk.assignment.id, QUIZ = C.quiz_editor.id, BANK = C.question_bank.bank.id;
// The unit that waits for its day is always two weeks off, whenever this runs
for (const u of C.class_page.units) if (u.publish_at) u.publish_at = new Date(Date.now() + 12096e5).toISOString();
const last = async (calls, fn) => (await calls(fn)).at(-1)?.params;

/** A zip with nothing squeezed, small enough to write by hand. */
function zip(parts) {
  const out = [], dir = []; let at = 0;
  const w = (...v) => { const b = Buffer.alloc(v.reduce((n, [s]) => n + s, 0)); let i = 0; for (const [s, x] of v) { b.writeUIntLE(x, i, s); i += s; } return b; };
  for (const [name, body] of Object.entries(parts)) {
    const raw = Buffer.from(body), n = Buffer.from(name), head = [[2, 20], [2, 0], [2, 0], [4, 0], [4, 0], [4, raw.length], [4, raw.length], [2, n.length], [2, 0]];
    out.push(w([4, 0x04034b50], ...head), n, raw); dir.push(Buffer.concat([w([4, 0x02014b50], [2, 20], ...head, [2, 0], [2, 0], [2, 0], [4, 0], [4, at]), n])); at += 30 + n.length + raw.length;
  }
  const d = Buffer.concat(dir); return Buffer.concat([...out, d, w([4, 0x06054b50], [2, 0], [2, 0], [2, dir.length], [2, dir.length], [4, d.length], [4, at], [2, 0])]);
}
const COURSE = zip({
  'imsmanifest.xml': `<?xml version="1.0"?><manifest><metadata><lom><general><title><string>Last year's math</string></title></general></lom></metadata><organizations><organization><item identifier="r"><item identifier="u1"><title>Week 1</title><item identifier="i1" identifierref="p1"><title>Read this first</title></item></item></item></organization></organizations>
    <resources><resource identifier="p1" type="webcontent" href="page.html"><file href="page.html"/></resource></resources></manifest>`,
  'page.html': '<html><head><title>x</title><script>window.__ran = 1</script></head><body onload="window.__ran = 1"><h2>Welcome</h2><p>Bring a <strong>ruler</strong> and <a href="https://demo.example/a">read this</a>.</p><ul><li>One</li><li>Two</li></ul><img src="x" onerror="window.__ran = 1"></body></html>' });

export async function staff({ page, base, ok, shot, calls, settled }) {
  // The classes behind these screens, under the ids their pages have
  const mine = { my_classes: { allowed: true, campus: null, teaching: [CLS, C.course_sources.sources[0].id].map((id, i) => ({ id, name: ['Math, Grade 3 (period 1)', 'Reading, Grade 3 (period 2)'][i], campus: 'Riverbend Elementary (demo)', period: String(i + 1), students: 12, to_grade: 4 })) } };
  await page.evaluate(a => { window.__answers = a; }, mine);
  const go = async h => { await page.goto(base + '/#/learning/' + h); await settled(); };

  // Course pages
  await go(`course-pages/${CLS}`);
  let t = await page.textContent('main');
  ok(/Unit 4: Fractions/.test(t) && /Bring your folded paper strips/.test(t) && /Opens [A-Z][a-z]{2} \d/.test(t), 'A class page shows its units, its updates, and when a hidden unit opens');
  ok(await page.locator('main .rich b', { hasText: 'fractions' }).count() > 0, 'and its words keep their bold');
  await page.click('main details summary >> nth=0'); await shot('classroom-page');
  await page.click('#upd'); await page.fill('#cform textarea[name=b]', 'Quiz on Friday'); await page.check('#cform input[name=p]'); await page.click('#cform button.primary');
  await page.waitForFunction(() => window.__calls.some(c => c.fn === 'post_class_update'));
  let p = await last(calls, 'post_class_update');
  ok(p.p_classes.length === 1 && p.p_body === 'Quiz on Friday' && p.p_pinned === true, 'An update goes to the class that is open, pinned when asked');
  await settled(); await page.click('[data-move] >> nth=0'); await page.waitForFunction(() => window.__calls.some(c => c.fn === 'arrange_class_page'));
  ok(new Set((await last(calls, 'arrange_class_page')).p_items.map(i => i.id)).size === C.class_page.units[0].items.length, 'Moving an item sends the whole unit in its new order, nothing lost');
  // Advice beside Save (0682): what would help some students, and never in the way of saving
  await page.evaluate(() => { window.__answers = { ...window.__answers, save_file_words: { allowed: true }, check_class_words: { allowed: true, fixed: '# One\n## Two', findings: [
    { rule: 'heading', at: 'Two', say: 'The heading "Two" skips a level.', how: 'In order.' }, { rule: 'picture', file: 'f1', name: 'Map.jpg', say: '"Map.jpg" has no words saying what it shows.', how: 'A sentence is enough.' }] } }; });
  await settled(); await page.click('#additem'); await page.fill('#cform input[name=t]', 'A map'); await page.fill('#cform textarea[name=b]', '# One\n# Zero\n### Two');
  await page.waitForSelector('.ckbox details'); await page.click('.ckbox summary');
  ok(/2 things here would help/.test(await page.textContent('.ckbox')) && await page.isEnabled('#cform button.primary'), 'Advice shows beside Save, and Save still works');
  let checks_ = (await calls('check_class_words')).length; await page.click('.ckbox [data-fix]'); await page.waitForFunction(n => window.__calls.filter(c => c.fn === 'check_class_words').length > n, checks_); await settled();
  ok(await page.inputValue('#cform textarea[name=b]') === '# One\n## Two', 'One press puts the headings right, in the box, before anything is saved');
  await page.fill('.ckbox [data-words]', 'A map of Texas'); await page.click('.ckbox [data-keep]'); await page.waitForFunction(() => window.__calls.some(c => c.fn === 'save_file_words'));
  ok((await last(calls, 'save_file_words')).p_words === 'A map of Texas', 'and a picture gets its words without leaving the form');
  await page.keyboard.press('Escape');
  await settled(); await page.click('#addunit'); await page.fill('#cform input[name=t]', 'Unit 6'); await page.selectOption('#cform select[name=open]', 'on'); await page.fill('#cform input[name=on]', '2031-01-06'); await page.click('#cform button.primary');
  await page.waitForFunction(() => window.__calls.some(c => c.fn === 'save_unit'));
  p = await last(calls, 'save_unit');
  ok(p.p_published === true && /^2031-01-06T/.test(p.p_publish_at), 'A unit set to open on a date is sent so that it opens by itself');
  await settled(); await page.click('#as'); await settled();
  t = await page.textContent('main');
  ok(/This is what your students see/.test(t) && !/Unit 5: Area/.test(t) && await page.locator('[data-edit]').count() === 0, 'See it as a student hides what students can\'t see, and every button that changes it');
  await page.click('#as'); await settled();

  // A course file from another system, read in the browser
  await page.click('#bring'); await page.waitForSelector('#cc'); await shot('classroom-bring');
  await page.setInputFiles('#cc', { name: 'course.imscc', mimeType: 'application/zip', buffer: COURSE }); await page.waitForSelector('#ccgo');
  ok(/1 unit, 1 page/.test(await page.textContent('#ccbox')), 'A course file is read on the computer, and says what is in it before anything is saved');
  ok((await calls('start_course_import')).length === 0, 'and nothing is sent yet');
  await page.evaluate(() => { window.__answers = { ...window.__answers, start_course_import: { allowed: true, import: 'imp1' }, add_import_unit: { allowed: true }, finish_course_import: { allowed: true, counts: { units: 1, pages: 1 } } }; });
  await page.click('#ccgo'); await page.waitForSelector('#ccsee');
  const it = (await last(calls, 'add_import_unit')).p_unit.items[0];
  ok(/# Welcome/.test(it.body) && /\*\*ruler\*\*/.test(it.body) && /\[read this\]\(https:\/\/demo\.example\/a\)/.test(it.body) && /- One\n- Two/.test(it.body), 'The page comes across as words with its heading, bold, link and list');
  ok(!(await page.evaluate(() => window.__ran)) && !/script|onerror/.test(it.body), 'and nothing in the file runs');
  await page.keyboard.press('Escape');

  // Grade work
  await go('grade-work');
  ok(/Comparing fractions/.test(await page.textContent('main')) && /3|5/.test(await page.textContent('main table')), 'Grade work lists what waits, oldest first');
  await go(`grade-work/${WORK}/${C.student_work.student.id}`); await page.waitForSelector('.pageframe .pin'); await shot('classroom-desk');
  ok(await page.locator('.pageframe').count() === 2 && await page.locator('.pageframe .pin').count() === 2, 'The student\'s photos open on the page with the teacher\'s comments where they point');
  await page.click('.pageframe >> nth=0', { position: { x: 60, y: 60 } }); await page.fill('#cf textarea[name=b]', 'Check this one'); await page.click('#cf button.primary, #cf button:not([type=button])');
  await page.waitForFunction(() => window.__calls.some(c => c.fn === 'add_work_comment'));
  p = await last(calls, 'add_work_comment');
  ok(p.p_file && p.p_page === 1 && p.p_x > 0 && p.p_x < 1 && p.p_y > 0 && p.p_y < 1, 'Pressing a spot puts the comment there');
  await page.click('#gf .rublevels label >> nth=1'); await page.click('#gf button.primary');
  await page.waitForFunction(() => window.__calls.some(c => c.fn === 'grade_work' && c.params.p_rubric));
  p = await last(calls, 'grade_work');
  ok(p.p_score === null && p.p_rubric.r101.points === 3, 'A tap on a rubric level scores the row, and the server adds it up');
  await go(`grade-work/${WORK}/${C.student_work.student.id}`); await page.click('#scores'); await page.fill('.scorecol >> nth=1', '17'); await page.click('#cform button.primary');
  await page.waitForFunction(() => window.__calls.some(c => c.fn === 'enter_scores'));
  ok((await last(calls, 'enter_scores')).p_rows.length === 1, 'A column of scores sends only the ones typed');

  // A score typed over the rubric comes back in its box, so the next save keeps it
  const over = structuredClone(C.student_work); Object.assign(over.grade, { score: 19.5, rubric: Object.fromEntries(over.assignment.rubric.map(c => [c.id, { points: +c.levels[0].points }])) });
  await page.evaluate(w => { window.__answers = { ...window.__answers, student_work: w }; }, over);
  await go('grade-work'); await go(`grade-work/${WORK}/${C.student_work.student.id}`); await page.waitForSelector('#gf');
  ok(await page.inputValue('#gf input[name=sc]') === '19.5' && /counts instead/.test(await page.textContent('#rsum')), 'A score typed over the rubric is still there when the work opens again');
  await page.evaluate(w => { window.__answers = { ...window.__answers, student_work: w }; }, C.student_work);

  // Rubrics
  await go('rubrics'); await page.click('#new'); await page.waitForSelector('.rubedit'); await shot('classroom-rubric');
  await page.fill('#cform input[name=t]', 'Lab report'); await page.fill('.rubedit [data-t]', 'Clear steps'); await page.click('#addrow'); await page.fill('.rubedit >> nth=1 >> [data-t]', 'Data table'); await page.click('#cform button.primary:not(.sm)');
  await page.waitForFunction(() => window.__calls.some(c => c.fn === 'save_rubric'));
  p = await last(calls, 'save_rubric');
  ok(p.p_criteria.map(c => c.title).join() === 'Clear steps,Data table' && p.p_criteria[1].levels.length === 4, 'A new row starts with the levels of the one above it');

  // Quizzes
  await go(`quizzes/${QUIZ}`); await shot('classroom-quiz-results');
  ok(await page.locator('[data-mark]').count() === C.quiz_results.to_mark.length && /denominater/.test(await page.textContent('main')), 'Quiz results put written answers first, and show the common wrong ones');
  await page.fill('[data-mark="0"] input[name=p]', '1.5'); await page.click('[data-mark="0"] button.primary'); await page.waitForFunction(() => window.__calls.some(c => c.fn === 'score_quiz_answer'));
  ok((await last(calls, 'score_quiz_answer')).p_points === 1.5, 'and a mark goes to that answer alone');
  await settled(); await page.click('[data-try] >> nth=0'); await page.waitForSelector('.qbox.marked'); await shot('classroom-quiz-try'); await page.keyboard.press('Escape');
  await page.click('#try'); await page.waitForSelector('#pv .qbox'); await shot('classroom-quiz-preview');
  ok(!/Right answer/.test(await page.textContent('#pv')), 'Trying a quiz shows no key');
  await page.keyboard.press('Escape');
  await go(`quizzes/${QUIZ}/edit`); await page.waitForSelector('.qedit'); await shot('classroom-quiz-edit');
  ok(await page.locator('.qedit').count() === 8 && await page.locator('#kind').count() === 0, 'A quiz that students started keeps its questions: each can be fixed, none added or taken out');
  await page.fill('.qedit >> nth=0 >> [data-p]', 'How much pie is left?'); await page.click('#qf .formactions button.primary');
  await page.waitForFunction(() => window.__calls.some(c => c.fn === 'save_quiz'));
  p = await last(calls, 'save_quiz');
  const same = (a, b) => JSON.stringify(a) === JSON.stringify(b), key = q => [q.id, q.kind, q.kind === 'number' ? [q.answer.value, +q.answer.within] : q.answer, (q.choices || []).map(c => c.text), (q.options || []).map(c => c.text).sort()];
  ok(p.p_items[0].prompt === 'How much pie is left?' && p.p_items.every((q, i) => same(key(q), key(C.quiz_editor.items[i]))), 'Saving changes the words and leaves every key as it was');
  await go(`quizzes/new/${CLS}`); await page.selectOption('#kind', 'choice'); await page.waitForSelector('.qedit');
  await page.fill('#qf input[name=t]', 'Warm up'); await page.fill('.qedit [data-p]', '2 + 2?'); await page.fill('.qedit [data-c] >> nth=0', '4'); await page.fill('.qedit [data-c] >> nth=1', '5'); await page.click('.qedit [data-noc] >> nth=2'); await page.check('.qedit input[type=radio] >> nth=0');
  await page.click('#qf .formactions button.primary'); await page.waitForFunction(() => window.__calls.filter(c => c.fn === 'save_quiz').length > 1);
  p = await last(calls, 'save_quiz');
  ok(p.p_publish === true && p.p_items[0].answer === p.p_items[0].choices[0].id && p.p_items[0].choices.length === 2, 'A new quiz posts with the choice that was marked right');
  await go(`quizzes/banks/${BANK}`); await shot('classroom-bank');
  ok(await page.locator('main .qbox').count() === 8, 'A question bank opens with its questions and their keys');

  // Something to read before its questions, and what the district writes for every class (0680, 0681)
  const answers = x => page.evaluate(a => { window.__answers = { ...window.__answers, ...a }; }, x);
  const reading = { id: 'q90', kind: 'passage', prompt: 'Rain fell all night.', points: 0, answer: null, standards: [], files: [], feedback: '' }, asked = { id: 'q91', kind: 'number', prompt: '2 + 2', points: 1, files: [] };
  await answers({ quiz_editor: { ...C.quiz_editor, begun: 0, items: [reading], district: { role: 'test', test: 'dt1', classes: 3 } } });
  await go(`quizzes/${QUIZ}/edit`); await page.waitForSelector('.qedit'); await shot('classroom-district-test-edit');
  ok(/^0 questions/.test(await page.textContent('#qsum')) && await page.locator('#qf [name=c]').count() === 0 && await page.locator('#qf [data-save]').count() === 1, 'A district test is written in the same editor, with no category or posting of its own, and something to read is not a question');
  await page.selectOption('#kind', 'passage'); await page.waitForSelector('.qedit >> nth=1'); await page.fill('.qedit >> nth=1 >> [data-p]', 'The creek was high.');
  await page.click('#qf .formactions button.primary'); await page.waitForFunction(() => window.__calls.filter(c => c.fn === 'save_quiz').length > 2);
  p = await last(calls, 'save_quiz');
  ok(p.p_items.length === 2 && p.p_items[1].kind === 'passage' && p.p_items[1].prompt === 'The creek was high.' && p.p_items[1].points === 0, 'What students read is saved with its place, and no points');
  await settled(); await go('quizzes');
  await answers({ quiz_editor: C.quiz_editor, preview_quiz: { allowed: true, title: 'Reading', questions: [reading, asked] },
    quiz_results: { ...C.quiz_results, district: { role: 'copy', reason: 'This is a district test, written by Curriculum and Instruction.', released: false } } });
  await go(`quizzes/${QUIZ}`); await shot('classroom-district-test-copy');
  ok(/This is a district test/.test(await page.textContent('main')) && await page.locator('#edit').count() === 0 && await page.locator('#more').count() === 1, 'A class\'s copy says why it can\'t be changed, and the teacher can still give extra time');
  await page.click('#try'); await page.waitForSelector('#pv .qbox');
  ok(await page.locator('#pv .qbox').count() === 2 && await page.locator('#pv fieldset legend').count() === 1 && /1\./.test(await page.textContent('#pv legend')), 'What is read has no number: the question after it is the first');
  await page.keyboard.press('Escape');
  await answers({ quiz_results: C.quiz_results, preview_quiz: C.preview_quiz, class_page: { ...C.class_page, class: { ...C.class_page.class, master: true } } });
  await go(`course-pages/${CLS}`); await shot('classroom-master-course');
  ok(/This is a master course/.test(await page.textContent('main')) && await page.locator('#upd, [data-who]').count() === 0, 'A master course\'s page says where it goes, and has no updates or students to choose');
  await answers({ class_page: C.class_page }); await go('quizzes');

  // Everyday grading (0590 to 0593): what waits, who gets it, ink and a voice on a page, lateness, and the lowest scores
  await page.evaluate(a => { window.__answers = { ...window.__answers, ...a }; }, { student_work: C.marked_work, class_gradebook: C.class_gradebook, who_waits: C.who_waits, set_next_step: { allowed: true }, set_assignment_students: { allowed: true, only_some: true, students: 1 },
    save_work_marks: { allowed: true }, set_drop_lowest: { allowed: true }, waive_late: { allowed: true, late_percent: 0, counts: 16 }, grade_work: { allowed: true, score: 16, counts: 14, late_percent: 10 } });
  await go(`course-pages/${CLS}`);
  ok(/Opens after Fractions check, with at least 70%/.test(await page.textContent('main')) && /Some students/.test(await page.textContent('main')), 'A page says what it opens after, and work for some students says so');
  const waits = C.class_page.units[0].items.find(i => i.after?.percent);
  await page.click(`[data-step="${waits.id}"]`); await page.waitForSelector('#stepf'); await shot('classroom-step');
  ok(await page.inputValue('#stepf select') === waits.after.item && await page.inputValue('#stepf input[name=p]') === '70' && await page.locator('[data-let]').count() === C.who_waits.waiting.length, 'The step opens with what is set, and lists who still waits');
  await page.fill('#stepf input[name=p]', '80'); await page.click('#stepf button.primary'); await page.waitForFunction(() => window.__calls.some(c => c.fn === 'set_next_step'));
  p = await last(calls, 'set_next_step'); ok(p.p_item === waits.id && p.p_unit === null && p.p_after === waits.after.item && p.p_percent === 80, 'A score to reach is sent with the step before it');
  await settled(); await page.click('[data-who] >> nth=0'); await page.waitForSelector('#whof'); await page.check('#whof input[value=some]'); await shot('classroom-who');
  await page.locator('#whof [name=s]:checked').evaluateAll(all => all.forEach(x => x.click())); await page.check('#whof [name=s] >> nth=1'); await page.click('#whof button.primary');
  await page.waitForFunction(() => window.__calls.some(c => c.fn === 'set_assignment_students'));
  ok(JSON.stringify((await last(calls, 'set_assignment_students')).p_students) === JSON.stringify([C.class_gradebook.students[1].id]), 'Work goes to the students ticked, and no one else');
  await go(`grade-work/${WORK}/${C.marked_work.student.id}`); await page.waitForSelector('.pageframe svg.ink'); await shot('classroom-ink');
  ok(await page.locator('.pageframe svg.ink polyline').count() === C.marked_work.marks[0].strokes.length && /Listen, 0:10/.test(await page.textContent('main .comments')), 'What the teacher drew is on the page, and the comment can be heard');
  await page.click('[data-tool=pen]'); await page.click('[data-color=blue]'); const box = await page.locator('.pageframe >> nth=0').boundingBox();
  await page.mouse.move(box.x + 40, box.y + 40); await page.mouse.down(); await page.mouse.move(box.x + 120, box.y + 60, { steps: 6 }); await page.mouse.up();
  await page.waitForFunction(() => window.__calls.some(c => c.fn === 'save_work_marks'));
  p = await last(calls, 'save_work_marks'); const line = p.p_strokes.at(-1);
  ok(p.p_strokes.length === C.marked_work.marks[0].strokes.length + 1 && line.t === 'pen' && line.c === 'blue' && line.p.length >= 4 && line.p.every(v => v >= 0 && v <= 1) && await page.locator('#cf').evaluate(f => !f.where.value), 'A line drawn saves as parts of the page, beside the lines already there, and starts no comment');
  await page.click('[data-undo]'); await page.waitForFunction(n => window.__calls.filter(c => c.fn === 'save_work_marks').at(-1).params.p_strokes.length === n, C.marked_work.marks[0].strokes.length);
  ok(/takes 10% of the points off/.test(await page.textContent('#gf')), 'Late work says what the district\'s rule takes');
  await page.check('#gf input[name=lw]'); await page.click('#gf button.primary'); await page.waitForFunction(() => window.__calls.some(c => c.fn === 'waive_late'));
  ok((await last(calls, 'waive_late')).p_waive === true, 'and the teacher can take nothing off');
  await page.goto(base + `/#/learning/gradebook`); await settled(); await shot("classroom-gradebook");
  ok(/Left out/.test(await page.textContent('main table')) && /10% off/.test(await page.textContent('main table')) && /Letters: A 90/.test(await page.textContent('main')), 'The gradebook shows what is left out, what lateness took, and the letters');
  await page.click('#drops'); await page.fill('.dlgbody input[type=number] >> nth=0', '2'); await page.click('.dlgbody button.primary'); await page.waitForFunction(() => window.__calls.some(c => c.fn === 'set_drop_lowest'));
  ok((await calls('set_drop_lowest')).length === 1 && (await last(calls, 'set_drop_lowest')).p_drop === 2, 'Only the category that changed is saved');
  await page.keyboard.press('Escape'); await page.evaluate(w => { window.__answers = { ...window.__answers, student_work: w }; }, C.student_work);

  // Group work (0685): one grade for the group or for one student, and making the groups
  const POSTER = C.assignment_groups_of.id, GK = C.group_student.student.id, crew = C.group_student.group;
  await page.evaluate(a => { window.__answers = { ...window.__answers, ...a }; }, { grading_desk: C.group_desk, student_work: C.group_student, assignment_groups_of: C.assignment_groups_of, suggest_groups: C.suggest_groups,
    set_assignment_groups: { allowed: true, groups: 4, alone: 0 }, grade_group: { allowed: true, score: 18, counts: 18, late_percent: 0, students: crew.members.length, kept: [] }, grade_work: { allowed: true, score: 15, counts: 15, late_percent: 0 } });
  const poster = async () => { await go('grade-work'); await go(`grade-work/${POSTER}/${GK}`); await page.waitForSelector('.groupbox'); };
  await poster(); await shot('classroom-group-desk');
  ok(await page.locator('.groupbox [data-mate]').count() === crew.members.length && /Everyone in the group gets each comment/.test(await page.textContent('main')) && /Added by/.test(await page.textContent('main')), 'Group work shows who is in the group, who added each file, and who gets a comment');
  await page.fill('#gf input[name=sc]', '18'); await page.click('#gf button.primary'); await page.waitForFunction(() => window.__calls.some(c => c.fn === 'grade_group'));
  p = await last(calls, 'grade_group'); ok(p.p_student === GK && p.p_score === 18 && p.p_everyone === false, 'One grade goes to the whole group');
  const alone = (await calls('grade_work')).length; await settled(); await poster(); await page.check('#gf input[name=forwho][value=one]'); await page.fill('#gf input[name=sc]', '15'); await page.click('#gf button.primary');
  await page.waitForFunction(n => window.__calls.filter(c => c.fn === 'grade_work').length > n, alone); p = await last(calls, 'grade_work');
  ok(p.p_student === GK && p.p_score === 15 && !('p_everyone' in p) && (await calls('grade_group')).length === 1, 'and one student can have a different score');
  await settled(); await poster(); await page.click('#groups4'); await page.waitForSelector('#groupf'); await shot('classroom-groups');
  ok(await page.locator('.gkid select').count() === C.assignment_groups_of.students.length && /is in no group/.test(await page.textContent('#gsay')), 'Making groups lists every student, and says who is in none');
  await page.click('#gmix'); await page.waitForFunction(() => window.__calls.some(c => c.fn === 'suggest_groups') && /Everyone is in a group/.test(document.querySelector('#gsay').textContent));
  await page.click('#groupf button.primary'); await page.waitForFunction(() => window.__calls.some(c => c.fn === 'set_assignment_groups')); p = await last(calls, 'set_assignment_groups');
  ok(p.p_assignment === POSTER && new Set(p.p_groups.flatMap(x => x.students)).size === C.assignment_groups_of.students.length, 'A shuffle puts everyone in a group, once, and is saved as the teacher left it');
  await page.keyboard.press('Escape'); await page.setViewportSize({ width: 390, height: 844 }); await poster();
  ok(await page.evaluate(() => document.documentElement.scrollWidth <= innerWidth + 1), 'The group on the desk fits 390 px');
  await page.click('#groups4'); await page.waitForSelector('#groupf'); await shot('classroom-groups-phone');
  ok(await page.evaluate(() => document.documentElement.scrollWidth <= innerWidth + 1), 'and so does making the groups'); await page.keyboard.press('Escape');

  // A copy of a Google or Microsoft file for each student (0688): not connected in the demo, and what a district that has it on sees
  await poster(); await page.click('#copies4'); await page.waitForSelector('#cpy p'); await shot('classroom-copies-off-phone'); t = await page.textContent('#cpy');
  ok((t.match(/Not connected in this demo\./g) || []).length === 2 && await page.locator('#cpy [data-in]').count() === 0, 'Copies say they are not connected in the demo, and offer nothing to press'); await page.keyboard.press('Escape');
  const KID = { id: 'k1', name: 'Rivera, Mia', access: 'edit', want: 'edit', why: null }, SET = { ...C.class_copies_state, copies: { id: 'c1', provider: 'google_files', source: 'Story planner', kind: 'doc', mine: true, owner: 'Demo Teacher', folder_url: 'https://drive.google.com/drive/folders/f1', paused: false, why: null, sign_in: false, total: 2, made: 2, left: 0,
    items: [{ number: 1, group: null, state: 'made', url: 'https://docs.google.com/document/d/f1/edit', why: null, stuck: false, students: [KID] }, { number: 2, group: null, state: 'made', url: 'https://docs.google.com/document/d/f2/edit', why: null, stuck: false, students: [{ ...KID, id: 'k2', name: 'Lopez, Ben', access: 'edit', want: 'view', why: 'Google didn\'t answer. It is tried again by itself.' }] }] } };
  await page.evaluate(a => { window.__answers = { ...window.__answers, ...a }; }, { class_copies_state: SET, class_copies_set: { allowed: true }, student_work: { ...C.group_student, copy: { service: 'Google', name: 'Story planner', behind: true, said: 'Mia can still change this file. Turning that off has not worked yet. It is tried again by itself.', url: 'https://docs.google.com/document/d/f1/edit' } } });
  await poster(); ok(/can still change this file/.test(await page.textContent('main')) && await page.locator('main a[href="https://docs.google.com/document/d/f1/edit"][rel~=noopener]').count() >= 1, 'The desk says a copy is still open when it is, and opens it');
  await page.click('#copies4'); await page.waitForSelector('#cfar'); await shot('classroom-copies-phone'); t = await page.textContent('#cpy');
  ok(/All 2 made and shared/.test(t) && /Can still change it/.test(t) && /Google didn't answer/.test(t) && await page.evaluate(() => document.documentElement.scrollWidth <= innerWidth + 1), 'The list says who can do what, says what did not work, and fits a phone');
  await page.click('#cstop'); await page.click('#ckeep'); ok((await calls('class_copies_set')).length === 0, 'Stopping asks first');
  await page.keyboard.press('Escape'); await page.evaluate(a => { window.__answers = { ...window.__answers, class_copies_state: undefined, student_work: a }; }, C.group_student);

  // Falling behind (0684): reasons in words, and the rule on the page
  await page.evaluate(a => { window.__answers = { ...window.__answers, shared_screen: a }; }, SCREENS['learning/Falling behind']);
  await go('falling-behind'); await page.waitForFunction(() => /How this list is made/.test(document.querySelector('main').textContent)); await shot('falling-behind-phone'); t = await page.textContent('main');
  ok(/Rivera, Mia/.test(t) && /missing/.test(t) && /not a prediction/.test(t) && await page.evaluate(() => document.documentElement.scrollWidth <= innerWidth + 1), 'Falling behind says why in words, says how the list is made, and fits a phone');

  // Class lists and grades (0690): what would go, what is left out, and the file kept on this computer
  await page.evaluate(a => { window.__answers = { ...window.__answers, ...a }; }, { shared_screen: SCREENS['learning/Class lists and grades#'], grade_file: { allowed: true, name: 'grades-math-2026-12-24.csv', text: 'Student number,Average\r\nDEMO-1,88.5\r\n' } });
  await go('class-lists-and-grades'); await page.waitForFunction(() => /What goes in the file/.test(document.querySelector('main').textContent)); await shot('class-lists-and-grades-phone'); t = await page.textContent('main');
  ok(/Not connected in this demo/.test(t) && /no names/.test(t) && await page.evaluate(() => document.documentElement.scrollWidth <= innerWidth + 1), 'Class lists and grades says what goes, that nothing is connected, and fits a phone');
  const [kept] = await Promise.all([page.waitForEvent('download'), page.locator('main button', { hasText: 'Get the file' }).first().click()]);
  ok(kept.suggestedFilename() === 'grades-math-2026-12-24.csv' && (await last(calls, 'grade_file')).p_part === 'grades', 'The file is saved on this computer under its own name');

  // Outside tools and live class (0694, 0695): what each tool gets, why nothing opens here, and a meeting without its address
  await page.evaluate(a => { window.__answers = { ...window.__answers, shared_screen: a }; }, SCREENS['learning/Outside tools']);
  await go('outside-tools'); await page.waitForFunction(() => /Asked for by teachers/.test(document.querySelector('main').textContent)); await shot('outside-tools-phone'); t = await page.textContent('main');
  ok(/Not connected in this demo/.test(t) && /Contract ended/.test(t) && /Waiting for approval/.test(t) && await page.evaluate(() => document.documentElement.scrollWidth <= innerWidth + 1), 'Outside tools says that nothing is connected and which contract has run out, and fits a phone');
  await page.evaluate(a => { window.__answers = { ...window.__answers, shared_screen: a }; }, SCREENS['learning/Live class']);
  await go('live-class'); await page.waitForFunction(() => /Math help by video/.test(document.querySelector('main').textContent)); t = await page.textContent('main');
  ok(/Every week until/.test(t) && !/zoom\.us/i.test(await page.content()) && !/Open it/.test(t), 'Live class shows when the class meets, and neither its address nor a way in while nothing is connected');
  await page.setViewportSize({ width: 1360, height: 900 });
  await page.evaluate(a => { window.__answers = { ...window.__answers, ...a, shared_screen: undefined }; }, { grading_desk: C.grading_desk, student_work: C.student_work });

  // A first draft with AI (0687): why it isn't there, then questions, feedback and a rubric that have to be read first
  await page.evaluate(() => { window.__answers = { ...window.__answers, teacher_draft_ready: { allowed: true, on: false, why: 'Not connected in this demo.' } }; });
  await go(`quizzes/new/${CLS}`); await page.click('#ai'); await page.waitForSelector('#dlg[open]');
  ok(/Not connected in this demo/.test(await page.textContent('#dlg')) && await page.locator('#aiq').count() === 0, 'Without a model the teacher reads why, and nothing is asked');
  await page.keyboard.press('Escape');
  const sentAsk = []; let answer;
  // The page's own policy lets it ask a district's project and nowhere else, so for this part the stand-in has an address like one
  const address = await page.evaluate(() => { const was = window.K12_CONFIG.supabaseUrl; window.K12_CONFIG.supabaseUrl = 'https://mock.supabase.co'; return was; });
  await page.route('**/functions/v1/teacher-draft', route => { if (route.request().method() === 'POST') sentAsk.push(route.request().postDataJSON());
    return route.fulfill({ status: 200, contentType: 'application/json', headers: { 'access-control-allow-origin': '*', 'access-control-allow-headers': '*' }, body: JSON.stringify(answer || {}) }); });
  await page.evaluate(() => { window.__answers = { ...window.__answers, teacher_draft_ready: { allowed: true, on: true, why: '' } }; });
  const saves = (await calls('save_quiz')).length;
  answer = { allowed: true, by: 'ai', kind: 'quiz', draft: { questions: [{ id: 'q1', kind: 'choice', prompt: 'Which is greater?', points: 1, feedback: '', standards: [], files: [], choices: [{ id: 'c1', text: '3/8' }, { id: 'c2', text: '5/8' }], answer: 'c2', ai: true }] } };
  await go(`quizzes/new/${CLS}`); await page.click('#ai'); await page.waitForSelector('#aiq'); await page.fill('#aiq input[name=topic]', 'Comparing fractions'); await shot('classroom-ai-ask'); await page.click('#aiq button.primary');
  await page.waitForSelector('.qedit.ai'); await shot('classroom-ai-quiz');
  ok(sentAsk.length === 1 && sentAsk[0].kind === 'quiz' && sentAsk[0].ask.class === CLS && /Draft by AI/.test(await page.textContent('.qedit.ai')) && await page.locator('#airead:not([hidden])').count() === 1, 'Drafted questions open in the ordinary editor, marked, and ask to be read');
  await page.fill('#qf input[name=t]', 'Warm up'); await page.click('#qf .formactions button.primary');
  ok((await calls('save_quiz')).length === saves, 'They can\'t be posted before the teacher says they read them');
  await page.check('#airead input'); await page.click('#qf .formactions button.primary'); await page.waitForFunction(n => window.__calls.filter(c => c.fn === 'save_quiz').length > n, saves);
  p = await last(calls, 'save_quiz'); ok(p.p_settings.ai_drafted === true && p.p_items.at(-1).prompt === 'Which is greater?' && !('ai' in p.p_items.at(-1)), 'and then they save as ordinary questions, with a line in the record that AI drafted some');
  answer = { allowed: true, by: 'ai', kind: 'feedback', draft: { feedback: 'You showed equal parts. Next, say why.' } };
  await go(`grade-work/${WORK}/${C.student_work.student.id}`); await page.waitForSelector('#gf'); await page.fill('#gf textarea[name=fb]', 'good strips'); await page.click('#aifb'); await page.waitForSelector('#aifbsay .pill');
  ok(await page.inputValue('#gf textarea[name=fb]') === 'You showed equal parts. Next, say why.' && JSON.stringify(Object.keys(sentAsk.at(-1).ask)) === '["assignment","student","marks","words"]', 'Feedback is drafted from the marks and the teacher\'s words, and the work is not sent');
  await page.click('#aifbsay [data-undo]'); ok(await page.inputValue('#gf textarea[name=fb]') === 'good strips', 'and the teacher\'s own words can be put back');
  answer = { allowed: true, by: 'ai', kind: 'rubric', draft: { title: 'Comparing', criteria: [{ title: 'Equal parts', about: '', standard: null, levels: [{ points: 4, label: 'Masters', about: 'All' }, { points: 3, label: 'Meets', about: 'Most' }] }] } };
  await page.click('#setup'); await page.click('#airub'); await page.waitForSelector('.rubedit');
  ok(/Draft by AI/.test(await page.textContent('#dlg')) && await page.locator('#cform input[name=read][required]').count() === 1, 'A drafted rubric opens in the rubric editor and has to be read before it is saved');
  await page.keyboard.press('Escape'); await page.unroute('**/functions/v1/teacher-draft'); await page.evaluate(a => { window.K12_CONFIG.supabaseUrl = a; }, address);

  // Work that waited for a signal shows both times (0686)
  await page.evaluate(w => { w.work = { ...w.work, said_at: '2026-12-23T20:00:00Z', said_by: 'phone' }; window.__answers = { ...window.__answers, student_work: w }; }, structuredClone(C.student_work));
  await go('grade-work'); await go(`grade-work/${WORK}/${C.student_work.student.id}`); await page.waitForSelector('#gf');
  ok(/as said by the phone. It waited for a signal/.test(await page.textContent('main')), 'The teacher sees when the student pressed it, as said by the phone');
  await page.evaluate(w => { window.__answers = { ...window.__answers, student_work: w }; }, C.student_work);

  // The same screens at the width of a phone
  await page.setViewportSize({ width: 390, height: 844 });
  for (const h of [`course-pages/${CLS}`, `grade-work/${WORK}/${C.student_work.student.id}`, `quizzes/${QUIZ}/edit`]) {
    await go(h); ok(await page.evaluate(() => document.documentElement.scrollWidth <= innerWidth + 1), `Nothing runs off the side at 390 px: ${h.split('/')[0]}`);
  }
  await page.setViewportSize({ width: 1360, height: 900 }); await page.evaluate(() => { window.__answers = null; });
}

export async function portal({ page, base, ok, shot, calls }) {
  const at = base + '/#/d/demo/student', open = async (h, sel) => { await page.goto(at + h); await page.waitForSelector(sel); };
  const later = q => ({ ...q, attempt: { ...q.attempt, closes_at: new Date(Date.now() + 15e5).toISOString(), seconds_left: 1500 } });
  await page.evaluate(a => { window.__answers = a; }, { my_work_detail: S.sent_back, class_page: S.class_page, my_quiz: S.my_quiz, start_quiz: later(S.start_quiz), family_work_detail: S.graded, family_class_page: S.class_page,
    submit_work: { allowed: true, submitted_at: new Date().toISOString(), late: false, receipt: 'abc123', files: [], links: [] }, save_draft: { allowed: true }, mark_item_done: { allowed: true, done: true }, save_quiz_answers: { allowed: true, seconds_left: 1490 }, hand_in_quiz: { allowed: true, receipt: 'q1w2' } });
  await open(`/work/${WORK}`, '#ti'); await shot('student-work');
  ok(/Your teacher sent this back/.test(await page.textContent('#app')), 'Work that was sent back says what to fix, above the student\'s own work');
  await page.fill('#ti textarea[name=body]', 'My answer'); await page.waitForFunction(() => window.__calls.some(c => c.fn === 'save_draft'));
  ok(/Not turned in yet/.test(await page.textContent('#saved')), 'What a student writes saves by itself, and says it isn\'t turned in yet');
  await page.click('#ti button.primary'); await page.waitForSelector('.okbox');
  ok((await last(calls, 'submit_work')).p_body === 'My answer' && /receipt abc123/.test(await page.textContent('.okbox')), 'Turning in work sends it to submit_work and gives a receipt');
  // No signal: the words are kept, the page says so, and they go in once when there is one again (0686)
  await open(`/class/${CLS}`, '.unit');
  await page.evaluate(() => { const no = { noSignal: true }; window.__kept = window.__answers; window.__answers = { ...window.__answers, save_draft: no, submit_work: no, submit_work_later: no }; });
  await open(`/work/${WORK}`, '#ti'); await page.fill('#ti textarea[name=body]', 'Written on the bus'); await page.click('#ti button.primary'); await page.waitForSelector('#kept');
  ok(/Kept on this computer. Not turned in yet/.test(await page.textContent('#kept')) && /Written on the bus/.test(await page.textContent('#kept')), 'With no signal the work is kept, and the page says it is not turned in');
  await page.waitForFunction(() => window.__calls.some(c => c.fn === 'submit_work_later')); await shot('student-kept');
  const mark = (await last(calls, 'submit_work_later')).p_mark;
  await page.evaluate(() => { window.__answers = { ...window.__kept, submit_work_later: { allowed: true, receipt: 'later1', submitted_at: new Date().toISOString() } }; });
  await page.click('#kept [data-send]'); await page.waitForFunction(() => !document.querySelector('#kept'));
  const sent = await last(calls, 'submit_work_later');
  ok(sent.p_mark === mark && sent.p_said_at && sent.p_body === 'Written on the bus' && await page.evaluate(() => !Object.keys(localStorage).some(k => k.startsWith('k12.later.'))), 'It goes in with the same mark and the time it was pressed, and the copy here is gone');
  // Leaving right after typing still saves
  await open(`/class/${CLS}`, '.unit'); await open(`/work/${WORK}`, '#ti'); await page.fill('#ti textarea[name=body]', 'Typed and left'); await page.evaluate(c => { location.hash = `#/d/demo/student/class/${c}`; }, CLS);
  await page.waitForFunction(() => window.__calls.some(c => c.fn === 'save_draft' && c.params.p_body === 'Typed and left'));
  ok(true, 'Leaving the page right after typing still saves the work');
  await open(`/quiz/${QUIZ}`, '#go'); await page.click('#go button.primary'); await page.waitForSelector('#quiz .qbox'); await shot('student-quiz');
  // Every question can be read aloud (0682). This browser has no voice of its own, or a made-up one, so nothing is played here
  ok(!(await page.evaluate(() => !!window.speechSynthesis)) || await page.locator('#quiz .qbox [data-aloud]').count() === await page.locator('#quiz .qbox').count(), 'Each question has its own Read aloud');
  ok(!/Right answer|feedback/.test(await page.textContent('#quiz')) && /^\d+:\d\d$/.test(await page.textContent('#left')), 'A quiz opens with its clock and no key');
  await page.check('#quiz input[type=radio] >> nth=2'); await page.waitForFunction(() => window.__calls.some(c => c.fn === 'save_quiz_answers' && c.params.p_answers.q1));
  const third = S.start_quiz.attempt.questions[0].choices[2].id;
  await page.locator('#quiz input[type=text]').first().press('Enter');
  ok(await page.locator('#empty[hidden]').count() === 1 && (await calls('hand_in_quiz')).length === 0, 'Enter in a box does not turn the quiz in');
  await page.click('#quiz button.primary'); await page.waitForSelector('#empty:not([hidden])');
  ok((await calls('hand_in_quiz')).length === 0 && /haven't answered questions/.test(await page.textContent('#empty')), 'Turning in a quiz with empty questions asks once first');
  await page.click('#quiz button.primary'); await page.waitForFunction(() => window.__calls.some(c => c.fn === 'hand_in_quiz'));
  ok((await last(calls, 'hand_in_quiz')).p_answers.q1 === third && !/^[a-z]\d?$/.test(third), 'and then it goes with every answer on the page, under this paper\'s own codes');
  await open(`/class/${CLS}`, '.unit'); await shot('student-class');
  ok(/Unit 4: Fractions/.test(await page.textContent('#app')) && await page.locator(`#app a[href$="/work/${WORK}"]`).count() > 0, 'A student opens the class page, and their work from it');
  // What waits, and a page marked as done
  ok(/Opens when you score at least 70%/.test(await page.textContent('#app')) && /Not open yet/.test(await page.textContent('#app')), 'A step that waits says what opens it');
  await page.click('[data-done] >> nth=0'); await page.waitForFunction(() => window.__calls.some(c => c.fn === 'mark_item_done')); ok((await last(calls, 'mark_item_done')).p_done === true, 'and a student marks a page as done');
  await page.evaluate(w => { window.__answers = { ...window.__answers, my_work_detail: w }; }, S.marked);
  await open(`/class/${CLS}`, '.unit'); await open(`/work/${WORK}`, '.pageframe svg.ink'); await shot('student-marked');
  let mt = await page.textContent('#app'), p;
  ok(/It came in late/.test(mt) && /left out of the average/.test(mt) && /Listen, 0:10/.test(mt), 'A student sees the drawing, hears the comment, and reads what lateness took and what is left out');
  // Group work: it goes with the number it came with, and a groupmate's change is never written over
  const G = S.group_draft, GW = G.assignment.id, theirs = { ...G.work, body: 'Bo wrote this first', edits: G.group.edits + 1 };
  await page.evaluate(a => { window.__answers = { ...window.__answers, ...a }; }, { my_work_detail: G, save_group_work: { allowed: true, saved: false, changed: true, turned_in: false, by: G.group.members[0], work: theirs } });
  await open(`/class/${CLS}`, '.unit'); await open(`/work/${GW}`, '#ti'); await shot('student-group');
  mt = await page.textContent('#app'); ok(G.group.members.every(m => mt.includes(m)) && /Turn it in for the group/.test(mt), 'A student sees who shares the work, by first name and last initial');
  await page.fill('#ti textarea[name=body]', 'What I typed'); await page.waitForSelector('#clash'); await shot('student-group-changed'); p = await last(calls, 'save_group_work');
  ok(p.p_edits === G.group.edits && await page.inputValue('#ti textarea[name=body]') === 'Bo wrote this first' && await page.inputValue('#clash textarea') === 'What I typed', 'When a groupmate saved first, their work comes in and the words typed here stay to copy');
  await page.evaluate(() => { window.__answers = { ...window.__answers, save_group_work: { allowed: true, saved: true, changed: false, edits: 9, submitted_at: new Date().toISOString(), late: false, receipt: 'grp123', files: [], links: [] } }; });
  await page.click('#ti button.primary'); await page.waitForSelector('.okbox'); p = await last(calls, 'save_group_work');
  ok(p.p_turn_in === true && p.p_edits === theirs.edits && /Turned in for the group/.test(await page.textContent('.okbox')), 'and turning it in sends the new number, for the whole group');
  // Doors to outside tools and a live class (0694, 0695): a press asks the server, and only its answer holds an address
  const DOORS = [{ id: 'm1', title: 'Math help', meeting: true, line: 'Mon, Jan 4, 9:00 AM, 45 minutes.', label: 'Join', call: 'join_class_meeting', args: { p_id: 'm1' } },
    { id: 'l1', title: 'Fluency check', line: 'Opens in Fluency Lab.', label: 'Open it', call: 'lti_begin_launch', args: { p_link: 'l1' }, why: 'Not connected in this demo.' }];
  await page.evaluate(a => { window.__answers = { ...window.__answers, ...a }; }, { class_page: { ...S.class_page, doors: DOORS }, join_class_meeting: { allowed: true, url: 'https://meet.example.org/abc', away: true } });
  await open(`/class/${CLS}`, '[data-door]'); await shot('student-doors');
  ok(await page.locator('[data-door]').count() === 1 && /Not connected in this demo/.test(await page.textContent('#app')), 'A student gets a button for what is open, and the reason for what is not');
  await page.evaluate(() => { window.__opened = []; window.open = u => { window.__opened.push(String(u)); return {}; }; });
  await page.click('[data-door]'); await page.waitForFunction(() => window.__opened.length > 0);
  ok((await last(calls, 'join_class_meeting')).p_id === 'm1' && (await page.evaluate(() => window.__opened[0])) === 'https://meet.example.org/abc', 'Join asks the server first, and opens the address in its answer');
  await page.evaluate(a => { window.__answers = { ...window.__answers, ...a }; }, { class_page: S.class_page });
  await page.evaluate(w => { window.__answers = { ...window.__answers, my_work_detail: w }; }, S.sent_back); await open(`/class/${CLS}`, '.unit');
  await page.setViewportSize({ width: 390, height: 844 }); await open(`/work/${WORK}`, '#ti');
  ok(await page.evaluate(() => document.documentElement.scrollWidth <= innerWidth + 1), 'A student\'s work fits a phone');
  await page.setViewportSize({ width: 1360, height: 900 }); await page.evaluate(() => { window.__answers = null; });
}

/** Young children (0692): the teacher's page, a class opened on the device, and the picture view with no one signed in. */
export async function children({ page, base, ok, shot, settled }) {
  await page.goto(base + '/#/learning/picture-sign-in'); await settled(); await shot('picture-sign-in');
  let t = await page.textContent('main');
  ok(/Print the badges/.test(t) && /show no names, so keep this list/.test(t) && /of 3 in/.test(t), 'Picture sign-in: the teacher sees each child\'s picture and who turned in what');

  // The children's own calls go straight to the server, so they are answered here and kept to look at
  const asked = [], DEV = 'd'.repeat(96), SES = 'e'.repeat(96), icon = (key, i, en, es) => ({ key, icon: i, en, es });
  const today = { allowed: true, made_up: true, me: icon('dog', '🐶', 'Dog', 'Perro'), photo: true, voice: true, items: [
    { id: 'w1', title: 'Draw an animal', words: 'Any animal you like.', quiz: false, pictures: [], done: false },
    { id: 'w2', title: 'Count the apples', quiz: true, pictures: [], done: false }] };
  const answers = { faces: { allowed: true, tap: true, faces: [icon('dog', '🐶', 'Dog', 'Perro'), icon('cat', '🐱', 'Cat', 'Gato')] }, today, add: { allowed: true, id: 'f1' }, turn_in: { allowed: true }, quiz_in: { allowed: true }, bye: { allowed: true },
    badge: { allowed: false, reason: 'This badge is for another class. Ask your teacher.' },
    quiz: { allowed: true, questions: [{ id: 'q1', kind: 'choice', words: 'How many apples?', pictures: [{ id: 'p1', words: 'Five red apples', url: '/app/samples/class-five-apples.png' }], choices: [{ id: 'x', words: '4' }, { id: 'y', words: '5' }] }, { id: 'q2', kind: 'true_false', words: 'Apples grow on trees.', pictures: [] }] } };
  const cfg = '**/app/config.js', api = 'https://mock.supabase.co/**', cors = { 'access-control-allow-origin': '*', 'access-control-allow-headers': '*', 'access-control-allow-methods': '*' };
  await page.route(cfg, r => r.fulfill({ contentType: 'text/javascript', body: 'window.K12_CONFIG={supabaseUrl:"https://mock.supabase.co",supabaseKey:"public-key"};' }));
  await page.route(api, r => { const q = r.request(); if (q.method() === 'OPTIONS') return r.fulfill({ status: 204, headers: cors });
    const fn = new URL(q.url()).pathname.split('public_picture_')[1] || q.url(), args = q.postDataJSON() || {}; asked.push({ fn, args, auth: q.headers().authorization });
    const a = fn === 'tap' ? args.p_password ? { allowed: true, session: SES } : { allowed: true, needs: true, pictures: [icon('sun', '☀️', 'Sun', 'Sol'), icon('car', '🚗', 'Car', 'Carro'), icon('key', '🔑', 'Key', 'Llave')] } : answers[fn] || { allowed: false, reason: 'no such door' };
    return r.fulfill({ json: a, headers: cors }); });
  await page.evaluate(d => { window.__visitor = true; window.__answers = { ...window.__answers, open_picture_device: { allowed: true, device: d, made_up: true } }; }, DEV);
  await page.locator('main button', { hasText: 'Open the class on this device' }).first().click(); await page.waitForSelector('#dlg [data-yes]');
  ok(/You are signed out on this device/.test(await page.locator('#dlg').innerText()), 'Opening the class says first what it does to this device');
  await page.click('#dlg [data-yes]'); await page.waitForURL('**/class'); await page.waitForSelector('[data-face]');
  ok(await page.locator('[data-face]').count() === 2 && await page.locator('a[href*="#/learning"], nav').count() === 0, 'The device shows the class\'s pictures and nothing of the teacher\'s'); await shot('class-faces');
  await page.click('[data-lang]'); await page.waitForFunction(() => /Toca tu dibujo/.test(document.querySelector('h1')?.textContent)); ok(await page.evaluate(() => document.documentElement.lang) === 'es', 'One press puts it in Spanish');
  await page.click('[data-lang]'); await page.waitForFunction(() => /Tap your picture/.test(document.querySelector('h1')?.textContent));
  await page.click('[data-face=dog]'); await page.waitForSelector('[data-pic]');
  ok(await page.isDisabled('[data-go]'), 'Two secret pictures come next'); await page.click('[data-pic=sun]'); await page.click('[data-pic=key]'); await shot('class-two'); await page.click('[data-go]');
  await page.waitForSelector('[data-way=draw]'); await shot('class-work');
  t = await page.textContent('main'); ok(/Draw an animal/.test(t) && !/Count the apples/.test(t), 'One thing at a time');
  ok(await page.evaluate(s => !JSON.stringify({ ...localStorage, ...sessionStorage }).includes(s), SES), 'The child\'s word is kept in memory alone');
  // Drawn with the keyboard: Space puts the pen down, the arrows move it
  await page.click('[data-way=draw]'); await page.waitForSelector('canvas'); await page.focus('canvas'); for (const k of ['Space', 'ArrowRight', 'ArrowRight', 'ArrowDown', 'Space']) await page.keyboard.press(k);
  await shot('class-draw'); await page.click('[data-go]'); await page.waitForSelector('.pics img[src^="blob:"]'); await page.click('[data-go]'); await page.waitForSelector('[data-next]');
  const add = asked.find(a => a.fn === 'add').args;
  ok(add.p_kind === 'drawing' && /^[0-9a-f]{64}$/.test(add.p_sha256) && !('data' in add) && !asked.some(a => /picture-files/.test(a.fn)), 'The demo keeps our own drawing, and nothing a visitor drew is sent');
  ok(asked.find(a => a.fn === 'turn_in').args.p_files[0] === 'f1', 'and it goes to the teacher');
  // The next piece is a quiz of taps
  await page.click('[data-next]'); await page.waitForSelector('[data-quiz]'); await page.click('[data-quiz]'); await page.waitForSelector('[data-pick]'); await shot('class-quiz');
  ok(await page.getAttribute('.pics img', 'alt') === 'Five red apples', 'A question\'s picture has its words'); await page.click('[data-pick="1"]'); await page.click('[data-on]');
  await page.waitForFunction(() => /grow on trees/.test(document.querySelector('h1')?.textContent)); await page.click('[data-pick="0"]'); await page.click('[data-on]');
  await page.waitForFunction(() => /All done for today/.test(document.querySelector('main').textContent));
  ok(JSON.stringify(asked.find(a => a.fn === 'quiz_in').args.p_answers) === '{"q1":"y","q2":true}' && !/\d ?%|points|score/i.test(await page.textContent('main')), 'The taps go in, and no score comes back');
  ok(asked.every(a => !a.auth), 'No call carries a sign-in');
  await page.setViewportSize({ width: 390, height: 844 }); await page.click('[data-bye]'); await page.waitForSelector('[data-face]');
  ok(asked.at(-2).fn === 'bye' && asked.at(-2).args.p_session === SES && await page.evaluate(() => document.documentElement.scrollWidth <= innerWidth + 1), 'Bye ends it on the server, the next child starts at the pictures, and it fits a phone');
  // A scanner types a badge from another class: the server says no, and its words are shown
  await page.evaluate(() => { for (const key of [...'K12P' + '0A'.repeat(16) + 'Z9'.repeat(16), 'Enter']) dispatchEvent(new KeyboardEvent('keydown', { key })); });
  await page.waitForSelector('.note'); const scan = asked.find(a => a.fn === 'badge')?.args;
  ok(scan.p_device === DEV && scan.p_code.length === 68 && /another class/.test(await page.textContent('.note')), 'A badge read by a scanner is tried, and a no is said in plain words');
  await page.click('[data-teachers]'); await page.click('[data-close]'); await page.waitForURL(u => u.pathname === '/');
  ok(asked.at(-1).fn === 'bye' && asked.at(-1).args.p_session === DEV && await page.evaluate(() => localStorage.getItem('k12.class.device')) === null, 'Closing the class forgets it here and on the server');
  await page.unroute(cfg); await page.unroute(api); await page.evaluate(() => localStorage.removeItem('k12.class.lang')); await page.setViewportSize({ width: 1360, height: 900 });
  await page.goto(base + '/#/learning/gradebook'); await settled(); await page.evaluate(() => { window.__answers = null; });
}

/** What a family opens from their student's grades. The family page is already open, with its grades showing. */
export async function family({ page, ok, shot }) {
  await page.evaluate(a => { window.__answers = a; }, { family_work_detail: S.graded, family_class_page: S.class_page });
  await page.click('[data-fwork] >> nth=0'); await page.waitForSelector('.dlgbody .comments'); await shot('family-work');
  ok(/Comments on the work/.test(await page.textContent('.dlgbody')) && await page.locator('.dlgbody #ti').count() === 0, 'A parent opens a graded piece of work, with the teacher\'s comments and nothing to change');
  await page.keyboard.press('Escape'); await page.click('[data-fclass] >> nth=0'); await page.waitForSelector('.dlgbody .updates');
  ok(/Bring your folded paper strips/.test(await page.textContent('.dlgbody')), 'and reads the class updates');
  await page.keyboard.press('Escape'); await page.evaluate(() => { window.__answers = null; });
}
