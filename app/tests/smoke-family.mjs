// The family and student pages (0553), as the demo's parent of two and its tenth grader, from Change user. Answers are recorded
// from the demo (app/tests/shared-screen-fixtures.js). Called by smoke.mjs.
import { readFile } from 'node:fs/promises';

export async function lens({ page, base, ok, shot, calls }) {
  const text = s => page.textContent(s);
  const tab = async (t, has) => {
    await page.click(`.cptabs a:text-matches("^${t}")`);   // the page is drawn once its own tab is marked
    await page.waitForFunction(([t, re]) => document.querySelector('.cptabs a[aria-current]')?.textContent.startsWith(t) && new RegExp(re).test(document.querySelector('#cpage')?.textContent || ''), [t, has]);
  };
  const ask = (fn, args = {}) => page.evaluate(async ([fn, args]) => (await import(new URL('ui.js', document.querySelector('script[type=module]').src).href)).rpc(fn, args), [fn, args]);
  await page.evaluate(() => { window.__signedIn = false; });   // a visitor to the demo, not the district signed in before
  const was = (await ask('whoami')).persona;
  await page.goto(base + '/#/'); await page.waitForSelector('[data-role="family_parent"]');
  ok(/Students and families/.test(await text('#app')), 'Change user lists the students and families as a group');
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
  for (const t of (await page.locator('.cptabs a').allTextContents()).map(t => t.replace(/\s*\d+$/, '').trim())) {
    await tab(t, '\\w'); ok(!/Not recorded|undefined|\[object/.test(await text('#cpage')), `Families: ${t} draws`);
  }
  await page.goto(base + '/#/'); await page.waitForSelector('[data-role="student_high"]'); await page.click('[data-role="student_high"]'); await page.waitForSelector('.worktable');
  ok(/#\/d\/demo\/student/.test(page.url()) && await page.locator('.cptabs a').count() === 4, 'Students: the demo\'s tenth grader opens on what is due, with a calendar, books and their class notices beside it');
  await tab('Calendar', '\\w'); await shot('student-calendar');
  await tab('Books and devices', '\\w'); ok(/due/i.test(await text('#cpage')), 'Students: the library books they still have, and when each is due'); await shot('student-books');
  await tab('Class notices', 'What we tell you'); await shot('student-notices');
  await page.click('#cpage [data-act] >> nth=0'); await page.waitForSelector('#dlg form'); await page.selectOption('#dlg select[name=p_graded]', 'daily'); await page.click('#dlg form button.primary');
  await page.waitForFunction(() => window.__calls.some(c => c.fn === 'save_class_notices'));
  { const c = (await calls('save_class_notices')).pop().params; ok(c.p_as === 'student' && c.p_graded === 'daily' && c.p_quiet_from, 'Students: they choose what they are told, and the quiet hours go with it'); }
  ok(/Not connected in this demo/.test(await text('#app')), 'Students: the demo says this browser can\'t be told anything');
  await tab('Books and devices', '\\w');
  ok(!/\$\d/.test(await text('#cpage')), 'Students: a student under 18 is shown no amount of money');
  await ask(was ? 'start_demo' : 'end_demo', was ? { p_persona: was } : {});   // as the rest of the run found it
  await page.evaluate(() => { window.__signedIn = true; });
  await spanish({ page, base, ok });
}

// Español (0683): one press on a family's page, and the whole page is in Spanish. In a window of its own, because the choice opens the page
// again and the rest of the run goes on from where the other window is.
async function spanish({ page, base, ok }) {
  const es = await (await page.context().browser().newContext({ viewport: { width: 1360, height: 900 } })).newPage(), wrong = [];
  es.on('pageerror', e => wrong.push(e.message));
  await es.route('**/app/vendor/supabase-js-*.mjs', async route => route.fulfill({ contentType: 'text/javascript', body: await readFile(new URL('./mock-supabase.js', import.meta.url), 'utf8') }));
  await es.route('https://fonts.googleapis.com/**', route => route.fulfill({ contentType: 'text/css', body: '' }));
  const parent = async () => { await es.goto(base + '/#/'); await es.waitForSelector('[data-role="family_parent"]'); await es.click('[data-role="family_parent"]'); await es.waitForSelector('.cptabs'); };
  const pick = async lang => { const again = es.waitForEvent('load'); await es.click(`.lnav [data-lang="${lang}"]`); await again; };
  await parent(); await pick('es');
  await parent(); await es.waitForFunction(() => document.documentElement.lang === 'es' && /Calificaciones/.test(document.querySelector('.cptabs')?.textContent || ''));
  ok(/^Hola, Maria/.test(await es.textContent('.hero h1')) && !/\b(?:Home|Grades|Messages|Notices)\b/.test(await es.textContent('.cptabs')), 'Español: a family\'s page is in Spanish after one press');
  await es.locator('.cptabs a').nth(1).click(); await es.waitForFunction(() => /Las clases de/.test(document.querySelector('#cpage')?.textContent || ''));
  ok(/Math, Grade 3|Kindergarten \(period/.test(await es.textContent('#cpage')), 'Español: the name the school gave a class stays as it is');
  await pick('en');
  ok(await es.evaluate(() => document.documentElement.lang) === 'en' && !wrong.length, `Español: and back to English, with no page errors${wrong.length ? ': ' + wrong[0] : ''}`);
  await es.context().close();
}
