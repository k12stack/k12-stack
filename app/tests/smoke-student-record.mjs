// The student record in a browser (0404 to 0407): next year, a registration that looks like a student already here,
// semesters, and the check beside the old system. smoke.mjs runs it with the staff screens.
import { SIS } from './sis-fixtures.js';

const Y = SIS.next_year_overview.year.id;
const last = async (calls, fn) => (await calls(fn)).at(-1)?.params;

export async function staff({ page, base, ok, shot, calls, settled }) {
  const go = async h => { await page.goto(base + '/#/student_records/' + h); await settled(); };
  const answer = a => page.evaluate(x => { window.__answers = { ...(window.__answers || {}), ...x }; }, a);
  const called = fn => page.waitForFunction(f => window.__calls.some(c => c.fn === f), fn);

  await go('next-year');
  let t = await page.textContent('main');
  ok(/no campus for their next grade/.test(t) && await page.locator('#rehearse, #approve, #start').count() === 0, 'Next year says what is left to settle, and nothing can be rehearsed or approved until then');
  await shot('next-year');
  await page.click('[data-path] >> nth=0'); await page.selectOption('#dlgform select[name=to]', { index: 1 }); await page.click('#dlgform button.primary'); await called('set_campus_feeder');
  let p = await last(calls, 'set_campus_feeder');
  ok(p.p_year === Y && p.p_grade === '8' && !!p.p_to_campus, 'Choosing where a grade goes sends the year, the campus it leaves and the campus it joins');
  await settled(); await page.click('[data-move] >> nth=0'); await page.selectOption('#dlgform select[name=action]', 'leaving'); await page.fill('#dlgform textarea[name=reason]', 'Moving away'); await page.click('#dlgform button.primary'); await called('set_next_year');
  p = await last(calls, 'set_next_year');
  ok(p.p_action === 'leaving' && p.p_to_campus === null && p.p_reason === 'Moving away', 'A student who is leaving goes to no campus, and the reason is kept');
  await page.selectOption('#ny-show', 'problems'); await settled();
  ok((await last(calls, 'next_year_overview')).p_show === 'problems', 'The list of students follows the choice above it');

  const plan = { ...SIS.next_year_overview, plan: { ...SIS.next_year_overview.plan, problems: [], status: 'Draft', mine: false } };
  await answer({ next_year_overview: plan, rehearse_next_year: { allowed: true, seconds: 0, counts: { students: 70, next: 56, same_grade: 1, finished: 12, leaving: 1, new_campus: 0, by_campus: [{ campus: 'Lakeview Middle', students: 24 }] } } });
  await go('enrollment'); await go('next-year'); await page.click('#rehearse'); await page.waitForSelector('#rehearsed .card, #rehearsed table');
  ok(/It works\. ?70 students, 56 move up, 1 repeats a grade, 12 finish, 1 leaves\. Nothing was saved/.test((await page.textContent('#rehearsed')).replace(/\s+/g, ' ')), 'A rehearsal says what would happen, and that nothing was saved');
  ok(await page.locator('#approve').count() === 1 && await page.locator('#start').count() === 0, 'Someone else approves before a year can start');
  await answer({ next_year_overview: { ...plan, plan: { ...plan.plan, status: 'Approved' }, from: { ...plan.from, over: true } }, start_next_year: { allowed: true, counts: { students: 70, next: 56 } } });
  await go('enrollment'); await go('next-year'); await page.click('#start'); await page.fill('#dlgform input[name=y]', 'yes'); await page.click('#dlgform button.primary');
  ok((await calls('start_next_year')).length === 0, 'Starting the year takes the year\'s name, typed');
  await page.fill('#dlgform input[name=y]', plan.year.name); await page.click('#dlgform button.primary'); await called('start_next_year');
  ok((await last(calls, 'start_next_year')).p_year === Y, 'and then it starts');

  await go('enrollment'); t = await page.textContent('main');
  ok(/Could these be the same student\?/.test(t) && await page.locator('[data-current]').count() === 0, 'Enrollment lists records that could be one student, and a new year starts from Next year');
  await page.click('[data-decide] >> nth=0'); await page.waitForSelector('#dlgform select[name=who]'); await shot('registration-look');
  const before = (await calls('decide_registration')).length;
  await page.click('#dlgform button.primary');
  ok((await calls('decide_registration')).length === before, 'A look-alike has to be answered before the registration is approved');
  await page.selectOption('#dlgform select[name=who]', { index: 1 }); await page.click('#dlgform button.primary'); await called('decide_registration');
  p = await last(calls, 'decide_registration');
  ok(p.p_same === SIS.registration_matches.matches[0].id && p.p_new === false, 'A student who is coming back keeps the record they had');

  await go('scheduling'); t = await page.textContent('main');
  ok(/Fall/.test(t) && /Spring/.test(t) && /Double-booked/.test(t), 'Scheduling shows the terms and what is double-booked');
  await page.click('[data-sec] >> nth=0'); await page.selectOption('#dlgform select[name=term]', { label: 'Spring' }); await page.click('#dlgform button.primary'); await called('save_schedule_section');
  p = await last(calls, 'save_schedule_section');
  ok(p.p_id === SIS.schedule_overview.sections[0].id && p.p_term === SIS.schedule_overview.terms[1].id && p.p_course === SIS.schedule_overview.sections[0].course_id, 'A section changes to a half-year class and keeps the rest');

  // A student who walks in: the courses they asked for are ticked, and only what fits is placed
  const S0 = SIS.schedule_overview, ask = S0.courses[0].id;
  await answer({ student_schedule: { allowed: true, classes: [], requests: [{ course_id: ask, year_id: S0.year.id, course: S0.courses[0].name, priority: 1, alternate: false }, { course_id: S0.courses[1].id, year_id: 'another', course: S0.courses[1].name, priority: 1, alternate: false }] }, suggest_schedule: { allowed: true, student: 'Reyes, Ana', classes: [{ section: 'sec1', course: 'Algebra II', number: '01', period: '1', term: null, teacher: null, room: null, left: 2 }], left_out: [{ course: 'Art I', why: 'Every section is full' }] }, place_student: { allowed: true, classes: 1, sent: 1, waiting: 0 } });
  await settled(); await page.click('#walkin'); await page.selectOption('#wf select[name=student]', { index: 1 }); await page.waitForFunction(id => document.querySelector(`#wf input[value="${id}"]`).checked, ask);
  await page.click('#wf button.primary'); await page.waitForSelector('#wp'); await shot('walk-in');
  ok(await page.locator('#wf input[name=c]:checked').count() === 1, 'Only this year\'s requests are ticked');
  ok(/Art I \(every section is full\)/.test(await page.textContent('#wout')), 'Schedule one student shows what fits, and why a course was left out');
  await page.click('#wp button.primary'); await called('place_student');
  p = await last(calls, 'place_student');
  ok(p.p_sections.length === 1 && p.p_sections[0] === 'sec1' && !!p.p_reason, 'and places exactly the classes shown, with the reason');

  await answer({ compare_students: { allowed: true, checked: 2, same: 1, different: 1, not_here: 0, fields: { Grade: 1 }, lines: [{ number: '12', student: 's1', name: 'Reyes, Ana', what: 'Grade', there: '5', here: '4' }] },
    finish_comparison: { allowed: true, not_there: 1, lines: [{ number: '14', student: 's2', name: 'Okafor, Sam', what: 'Not in the file' }] } });
  await go('compare');
  await page.setInputFiles('#cmpfile', { name: 'students.csv', mimeType: 'text/csv', buffer: Buffer.from('Other ID,First Name,Last Name,DOB,Grade Level,Notes\n12,Ana,Reyes,8/3/2016,5,private\n13,Ben,Lopez,2015-01-09,6,private\n') });
  await page.waitForSelector('#cmpgo');
  ok(await page.inputValue('#cmpgo select[name=student_number]') === 'Other ID' && await page.inputValue('#cmpgo select[name=birth_date]') === 'DOB' && await page.inputValue('#cmpgo select[name=credits_earned]') === '', 'The old system\'s headings are matched, and a column that is missing stays empty');
  await page.click('#cmpgo button.primary'); await called('finish_comparison'); await page.waitForSelector('#cmpout table'); await shot('compare');
  p = await last(calls, 'compare_students');
  ok(p.p_rows.length === 2 && p.p_rows[0].birth_date === '2016-08-03' && !JSON.stringify(p).includes('private'), 'Only the columns being compared are sent, with dates written one way');
  ok(/1 student matches\. 1 differs, 0 not here, 1 not in the file/.test(await page.textContent('#cmpout')) && /Reyes, Ana/.test(await page.textContent('#cmpout')) && /Okafor, Sam/.test(await page.textContent('#cmpout')), 'What differs is listed student by student');
  await page.evaluate(() => { window.__answers = {}; });
}
