// The family and student pages (0553), as the demo's parent of two and its tenth grader, from Change user. Answers are recorded
// from the demo (app/tests/shared-screen-fixtures.js). Called by smoke.mjs.
export async function lens({ page, base, ok, shot, calls }) {
  const text = s => page.textContent(s), tab = async (t, has) => { await page.click(`.cptabs a:text-matches("^${t}")`); await page.waitForFunction(re => new RegExp(re).test(document.querySelector('#cpage')?.textContent || ''), has); };
  await page.goto(base + '/#/'); await page.waitForSelector('[data-role="family_parent"]');
  ok(/Students and families/.test(await text('main')), 'Change user lists the students and families as a group');
  await page.click('[data-role="family_parent"]'); await page.waitForSelector('.cptabs');
  ok(/#\/d\/demo\/family/.test(page.url()) && /Hello, Maria/.test(await text('.hero h1')) && await page.locator('.kidpick a').count() === 2, 'Families: the demo\'s parent opens on their own page, with both children to choose from');
  await shot('family-home');
  await tab('Grades', 'Lena Ortiz'); await shot('family-grades');
  await tab('Messages', 'Write'); const said = (await calls('write_to_teacher')).length;
  await page.locator('#cpage [data-act]').first().click(); await page.waitForSelector('#dlg form'); await page.fill('#dlg textarea', 'Can we talk about the reading log?');
  { const s = page.locator('#dlg form select'); if (await s.count()) await s.first().selectOption({ index: 1 }); }
  await page.click('#dlg form button.primary'); await page.waitForFunction(n => window.__calls.filter(c => c.fn === 'write_to_teacher').length > n, said);
  { const m = (await calls('write_to_teacher')).pop().params; ok(m.p_student && m.p_person && /reading log/.test(m.p_body) && m.p_mark, 'Families: a message goes to one teacher about one child, once however often it is pressed'); }
  await shot('family-messages');
  await tab('Fees and lunch', 'Lunch'); ok(/practice/i.test(await text('#cpage')) && !/card number/i.test(await text('#cpage')), 'Families: fees and lunch money say they are practice, and never ask for a card'); await shot('family-fees');
  await tab('Calendar', '\\w'); await shot('family-calendar');
  await tab('Books and devices', '\\w');
  await page.locator('.kidpick a').nth(1).click(); await page.waitForFunction(() => document.querySelectorAll('.kidpick a')[1]?.getAttribute('aria-current') === 'true');
  ok(/t=books-and-devices/.test(page.url()), 'Families: choosing the other child stays on the same page');
  for (const t of await page.locator('.cptabs a').allTextContents()) { await page.click(`.cptabs a >> text=${JSON.stringify(t.replace(/\s*\d+$/, '').trim())} >> nth=0`); await page.waitForFunction(() => document.querySelector('#cpage')?.children.length); ok(!/Not recorded|undefined|\[object/.test(await text('#cpage')), `Families: ${t.trim()} draws`); }
  await page.goto(base + '/#/'); await page.waitForSelector('[data-role="student_high"]'); await page.click('[data-role="student_high"]'); await page.waitForSelector('.worktable');
  ok(/#\/d\/demo\/student/.test(page.url()) && await page.locator('.cptabs a').count() === 3, 'Students: the demo\'s tenth grader opens on what is due, with a calendar and books beside it');
  await tab('Calendar', '\\w'); await shot('student-calendar');
  await tab('Books and devices', '\\w'); ok(/due/i.test(await text('#cpage')), 'Students: the library books they still have, and when each is due'); await shot('student-books');
  ok(!/\$\d/.test(await text('#cpage')), 'Students: a student under 18 is shown no amount of money');
}
