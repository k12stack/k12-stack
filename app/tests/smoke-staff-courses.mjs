// Courses for staff in a browser (0409): Human Resources writes one, a teacher takes it. smoke.mjs runs it with the staff screens.
import { STAFF_COURSES as F } from './staff-courses-fixtures.js';

const last = async (calls, fn) => (await calls(fn)).at(-1)?.params;

export async function staff({ page, base, ok, shot, calls, settled }) {
  const go = async h => { await page.goto(base + '/#/' + h); await settled(); };
  const answer = a => page.evaluate(x => { window.__answers = { ...(window.__answers || {}), ...x }; }, a);
  const called = (fn, n = 1) => page.waitForFunction(([f, k]) => window.__calls.filter(c => c.fn === f).length >= k, [fn, n]);
  const C = F.staff_course.id, text = () => page.textContent('main');

  // Taking one: what is done, then the one thing to do now
  await go('campus/my-courses');
  ok(/1 required course to finish/.test(await text()) && /Lifting and ladders/.test(await text()), 'My courses says what is required');
  await shot('my-courses');
  await page.click('main a[href*="/my-courses/"] >> nth=0'); await page.waitForSelector('#go');
  ok(await page.locator('.qbox').count() === 0 && /You need 75%/.test(await text()), 'A course says what it takes before it starts');
  const at = (done, more = {}) => ({ ...F.staff_course, started: true, ...more, steps: F.staff_course.steps.map((s, i) => i < done ? { ...s, done: true, ...(s.kind === 'check' ? { chose: 1, right: i !== 1, answer: i === 1 ? 2 : 1, why: 'Because.' } : {}) } : s) });
  await answer({ start_staff_course: at(0) }); await page.click('#go'); await page.waitForSelector('#now');
  ok(await page.locator('.qbox').count() === 1 && !/What comes first/.test(await text()), 'One step at a time');
  await answer({ do_course_step: at(1) }); await page.click('[data-read]'); await page.waitForSelector('form#now');
  ok((await last(calls, 'do_course_step')).p_choice === null && await page.evaluate(() => document.activeElement?.id) === 'now', 'A page read sends no answer, and the next step takes the focus');
  await answer({ do_course_step: at(2) }); await page.check('#now input[value="1"]'); await page.click('#now button.primary'); await called('do_course_step', 2);
  await page.waitForFunction(() => /The right answer/.test(document.querySelector('main').textContent));
  ok((await last(calls, 'do_course_step')).p_choice === 1 && /Not right/.test(await text()) && /Because\./.test(await text()), 'A wrong answer shows the right one and why');
  await shot('my-course');
  await answer({ do_course_step: at(6, { finished: true, passed: true, score: 75, finished_at: '2026-12-22T15:00:00Z' }) }); await page.check('#now input[value="1"]'); await page.click('#now button.primary'); await page.waitForSelector('#said.ok');
  ok(/with 75%/.test(await text()) && await page.locator('#now').count() === 0, 'The last step says the course is finished');

  // Writing one
  await go('hr/staff-courses'); ok(await page.locator('main tbody tr').count() === 3, 'Staff courses lists every course, drafts too');
  await shot('staff-courses');
  await page.click('[data-people] >> nth=0'); await page.waitForSelector('dialog[open] table'); ok(/Below the pass mark/.test(await page.textContent('dialog[open]')), 'and who has taken one'); await page.keyboard.press('Escape');
  await page.click('main a[href$="/edit"] >> nth=0'); await page.waitForSelector('.qedit');
  ok(await page.locator('.qedit').count() === 6, 'The editor opens every page and question'); await shot('staff-course-edit');
  await page.click('[data-move="1|-1"]'); await page.click('[data-add="check"]');
  const q = page.locator('.qedit').last(); await q.locator('[data-f="title"]').fill('Who do you ask for a cart?');
  await q.locator('[data-c]').nth(1).fill('The custodian'); await q.locator('[data-c]').nth(3).fill('Nobody'); await q.locator('input[type=radio]').nth(3).check();
  await page.click('#cf button.primary'); await called('save_staff_course');
  const p = await last(calls, 'save_staff_course'), new_ = p.p.steps.at(-1);
  ok(p.p_id === C && p.p.steps.length === 7 && p.p.steps[0].id === F.staff_course_edit.steps[1].id && p.p.steps[1].id === F.staff_course_edit.steps[0].id, 'Saving sends the steps in their new order, with their ids');
  ok(new_.choices.join() === 'The custodian,Nobody' && new_.answer === 2, 'A choice left empty is dropped, and the marked answer stays on its words');
  await page.evaluate(() => { window.__answers = undefined; });
}
