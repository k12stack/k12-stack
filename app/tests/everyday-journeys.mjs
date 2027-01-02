// Five people and what each came for (Dec 24, 2026): a teacher, a custodian, a campus secretary, the Director of
// Transportation on a day the server is down, and what a phone needs of every page they use. Called by journeys.mjs; the
// answers are recorded from the demo (everyday-fixtures.js).
const DESK = { width: 1360, height: 900 }, PHONE = { width: 390, height: 844 };
const TARGETS = '.quick-act, .five a, .me-switch button, .me-tools button, .me-tools a, #asst-form button, .me-todo, .me-reqopen, .me-work a, .me-help a, summary, #dlg button, #dlg input:not([type=checkbox]), #dlg select, .topbar button, #main .btn, #main button';

export async function everydayJourneys({ run, ok, fits, base }) {
  /** Every button a finger has to find is 44 by 44 */
  const small = page => page.evaluate(sel => [...document.querySelectorAll(sel)].filter(e => e.checkVisibility?.({ visibilityProperty: true }) !== false).map(e => [e, e.getBoundingClientRect()])
    .filter(([e, r]) => r.width && r.height && !e.closest('[hidden], details:not([open]) > :not(summary)') && (r.height < 43.5 || r.width < 43.5)).map(([e, r]) => `${(e.id || e.className || e.tagName)}"${(e.innerText || '').trim().slice(0, 20)}" ${Math.round(r.width)}x${Math.round(r.height)}`).slice(0, 6), TARGETS);
  const contrast = page => page.evaluate(() => { const lum = c => { const a = c.map(v => { v /= 255; return v <= 0.03928 ? v / 12.92 : ((v + 0.055) / 1.055) ** 2.4; }); return 0.2126 * a[0] + 0.7152 * a[1] + 0.0722 * a[2]; };
    const cv = document.createElement('canvas').getContext('2d', { willReadFrequently: true }), rgb = c => { cv.clearRect(0, 0, 1, 1); cv.fillStyle = c; cv.fillRect(0, 0, 1, 1); return [...cv.getImageData(0, 0, 1, 1).data]; };
    const back = e => { const over = []; for (let n = e; n; n = n.parentElement) { const c = rgb(getComputedStyle(n).backgroundColor); if (c[3]) over.push(c); if (c[3] === 255) break; } let b = [255, 255, 255]; for (const c of over.reverse()) b = b.map((v, i) => v + (c[i] - v) * c[3] / 255); return b; };
    const low = []; for (const e of document.querySelectorAll('#app *')) { if (![...e.childNodes].some(n => n.nodeType === 3 && n.textContent.trim())) continue; const r = e.getBoundingClientRect(), s = getComputedStyle(e); if (!r.width || r.width < 2 || s.visibility === 'hidden' || e.closest('[hidden], [aria-hidden=true], :disabled, .tsr, .sr')) continue;
      const b = back(e), f = rgb(s.color).slice(0, 3), [x, y] = [lum(f), lum(b)].sort((a, b) => b - a), k = (x + 0.05) / (y + 0.05), big = parseFloat(s.fontSize) >= 24 || parseFloat(s.fontSize) >= 18.66 && +s.fontWeight >= 700; if (k < (big ? 3 : 4.5) - 0.02) low.push(`"${e.textContent.trim().slice(0, 24)}" ${k.toFixed(2)}`); }
    return [...new Set(low)].slice(0, 5); });
  const become = async (page, key) => { await page.goto(`${base}/me`); await page.click(`[data-persona="${key}"]`); await page.waitForSelector('#asst-in'); };
  const go = async (page, id, has) => { await page.click(`.five a[href="#${id}"]`); await page.waitForFunction(([id, has]) => document.querySelector(`.five a[href="#${id}"]`)?.getAttribute('aria-current') === 'page' && new RegExp(has).test(document.querySelector('#main').innerText), [id, has]); };
  const check = async (page, what) => { const over = await fits(page), tiny = page.viewportSize().width < 861 ? await small(page) : [], pale = await contrast(page);
    ok(!over, `${what}: nothing runs off the screen`, over); ok(!tiny.length, `${what}: every button is at least 44 by 44`, tiny.join(', ')); ok(!pale.length, `${what}: every word can be read`, pale.join(', ')); };
  const both = async (page, what, fn) => { for (const [size, name] of [[DESK, 'at a desk'], [PHONE, 'on a phone']]) for (const scheme of ['light', 'dark']) { await page.setViewportSize(size); await page.emulateMedia({ colorScheme: scheme, reducedMotion: 'reduce' }); await fn?.(); await check(page, `${what}, ${name}, ${scheme}`); } };
  const asked = (page, op) => page.evaluate(op => window.__calls.filter(c => c.fn === 'process_step' && c.params.p_op === op).map(c => c.params), op);

  await run('Everyday: teacher', async page => {
    await become(page, 'campus_teacher'); await page.waitForSelector('.quick-act'); await page.waitForSelector('.me-req');
    ok(JSON.stringify(await page.locator('.five a').evaluateAll(a => a.map(x => x.firstChild.textContent))) === JSON.stringify(['Today', 'Requests', 'My time & pay', 'My work', 'Directory & tools']), 'Teacher: five choices, and no org chart');
    ok(JSON.stringify(await page.locator('.quick-act').allInnerTexts()) === JSON.stringify(['Request time off or a sub', 'Fix something in my room', 'Tech help', 'Ask for a bus or trip', 'See my leave and pay stubs']), 'Teacher: what they need is one tap away', (await page.locator('.quick-act').allInnerTexts()).join('|'));
    const said = await page.innerText('#main');
    ok(/Action needed by me/.test(said) && /Waiting on someone else/.test(said) && /Recently completed/.test(said), 'Teacher: what needs them, what waits on someone else, and what is done');
    ok(/Maya Ellison has this now/.test(said) && /Transportation has this now/.test(said) && await page.locator('.me-req .track li[aria-current=step]').count() >= 2, 'Teacher: each request names who has it now and shows its step');
    ok(await page.locator('.me-req[data-state=you]').count() === 0 && /Answer IT on IT-1022/.test(said + await page.evaluate(() => { document.querySelector('#allodos')?.click(); return document.querySelector('#main').innerText; })), 'Teacher: a question from Technology is listed once');
    ok(/^Today/.test(await page.title()), 'Teacher: the tab says Today', await page.title());
    await both(page, 'Teacher, Today');
    { // The ask bar and Scan never cover the last thing on the page
      const hit = await page.evaluate(() => { scrollTo(0, document.body.scrollHeight); const bar = document.querySelector('.me-bar').getBoundingClientRect(), last = [...document.querySelectorAll('#main a, #main button')].filter(e => e.offsetParent).at(-1).getBoundingClientRect(); return last.bottom <= bar.top + 1; }); ok(hit, 'Teacher: the ask bar and Scan cover nothing at the end of the page'); }
    // Time off, with the sub, in one form
    await page.locator('.quick-act').first().click(); await page.waitForSelector('#askform');
    ok(await page.locator('#askform select[name=needs_sub]').count() === 1 && await page.locator('#askform input[type=date]').count() === 2, 'Teacher: asking for a day off asks about a sub on the same form');
    await check(page, 'Teacher, the time off form');
    { // Each question sits above its box and every box starts at the same edge, at a desk as on a phone (live check, Dec 29)
      const was = page.viewportSize(); for (const [size, where] of [[DESK, 'at a desk'], [PHONE, 'on a phone']]) { await page.setViewportSize(size);
        const off = await page.evaluate(() => { const rows = [...document.querySelectorAll('#askform > label')].map(l => { const words = document.createRange(); words.selectNodeContents(l.firstChild); return [l.innerText.split('\n')[0], words.getBoundingClientRect(), l.querySelector('input, select').getBoundingClientRect()]; });
          return rows.filter(([, w, b]) => b.top < w.bottom + 3 || Math.abs(b.left - rows[0][2].left) > 1).map(([t]) => t); });
        ok(!off.length, `Teacher, the time off form ${where}: each question is above its box, and the boxes line up`, off.join(', ')); }
      await page.setViewportSize(was); }
    await page.click('#ask-send'); await page.waitForSelector('#ask-said .notice');
    ok((await asked(page, 'submit')).length === 0 && /Still needed/.test(await page.innerText('#ask-said')), 'Teacher: an empty form says what is still needed and sends nothing');
    await page.evaluate(() => { window.__answers = { ...window.__answers, process_step: { failed: { message: 'upstream' }, status: 503 } }; });
    await page.fill('#askform input[name=starts]', '2027-02-03'); for (const n of ['leave_type', 'needs_sub']) await page.selectOption(`#askform select[name=${n}]`, { index: 1 });
    await page.click('#ask-send'); await page.waitForFunction(() => /What you typed is still here/.test(document.querySelector('#ask-said')?.innerText || ''));
    ok(await page.inputValue('#askform input[name=starts]') === '2027-02-03' && /access hasn.t changed/.test(await page.innerText('#ask-said')), 'Teacher: when the server is down the form keeps what was typed and says their access is the same');
    await page.evaluate(() => { delete window.__answers.process_step; });
    await page.click('#ask-send'); await page.waitForSelector('.me-sent');
    ok((await asked(page, 'submit')).length === 1 && (await asked(page, 'submit'))[0].p_key === 'people.absence', 'Teacher: pressing Send again sends it once'); await page.click('#ask-done');
    // Their own room: on the form, and one short question in the ask bar (0770)
    await page.locator('.quick-act', { hasText: 'Fix something' }).click(); await page.waitForSelector('#askform');
    ok(await page.inputValue('#askform input[name=room]') === 'Room 204' && await page.inputValue('#askform select[name=location_key]') === 'RBE' && /This is your own room/.test(await page.innerText('#askform')), 'Teacher: "Fix something in my room" already has their room, and says so'); await page.click('#ask-no');
    await page.evaluate(() => { window.__calls.length = 0; }); await page.locator('#asst-in').fill("it's cold in my room"); await page.click('#asst-form button[type=submit]'); await page.waitForSelector('#asst-send');
    ok(/I'm sorry it's cold in there\. Would you like me to put in a work order for your room 204\?/.test(await page.innerText('#asst-reply')) && !/Which|Here is what I have/.test(await page.innerText('#asst-reply')), 'Teacher: "it\'s cold in my room" is one short question, with their room in it', (await page.innerText('#asst-reply')).slice(0, 200));
    ok((await asked(page, 'preview'))[0].p_args.mine === true && (await asked(page, 'preview'))[0].p_args.facts.room === 'Room 204' && (await asked(page, 'submit')).length === 0, 'Teacher: and nothing is sent before a yes');
    await check(page, 'Teacher, the one question'); await page.locator('#asst-in').fill('yes'); await page.click('#asst-form button[type=submit]'); await page.waitForFunction(() => /Done\./.test(document.querySelector('#asst-reply')?.innerText || ''));
    ok((await asked(page, 'submit')).length === 1 && (await asked(page, 'submit'))[0].p_args.facts.room === 'Room 204', 'Teacher: one yes sends it, once');
    // A place with no campus: theirs is on file, so it isn't asked, and one they name wins (0770)
    const place = async t => { await page.evaluate(() => { window.__calls.length = 0; }); await page.locator('#asst-in').fill(t); await page.click('#asst-form button[type=submit]'); };
    await place("There's a leak in the library ceiling"); await page.waitForSelector('#asst-send');
    { const f = (await asked(page, 'preview'))[0].p_args; ok(f.facts.location_key === 'RBE' && f.facts.room === 'library' && !f.mine && (await asked(page, 'submit')).length === 0, 'Teacher: "a leak in the library ceiling" goes to their own campus, unasked and unsent', JSON.stringify(f)); }
    await place('cancel'); await place('The toilet is leaking'); await page.waitForFunction(() => /Which room or area/.test(document.querySelector('#asst-reply')?.innerText || ''));
    await place('the gym at Lakeview'); await page.waitForSelector('#asst-send');
    { const f = (await asked(page, 'preview'))[0].p_args.facts; ok(f.location_key === 'LKM' && f.room === 'gym', 'Teacher: a campus they name wins over the one on file', JSON.stringify(f)); } await place('cancel');
    // Search as they type, only what is theirs
    await page.locator('#asst-in').fill('sick days'); await page.waitForSelector('#asst-find [role=option]');
    ok(/Request time off/.test(await page.locator('#asst-find [role=option]').first().innerText()), 'Teacher: "sick days" finds time off');
    await page.locator('#asst-in').fill('payment runs'); await page.waitForTimeout(150);
    ok(!/Payment runs/i.test(await page.locator('#asst-find').innerText().catch(() => '')), 'Teacher: a screen that is closed to them is never offered');
    await page.locator('#asst-in').fill('pay stub'); await page.waitForFunction(() => /leave and pay|time and pay/i.test(document.querySelector('#asst-find [role=option]')?.innerText || '')); await page.keyboard.press('ArrowDown'); await page.keyboard.press('Enter');
    await page.waitForFunction(() => /Pay stubs/.test(document.querySelector('#main').innerText)); ok(/#pay$/.test(page.url()) && /My time and pay/.test(await page.title()), 'Teacher: "pay stub" opens their pay from the keyboard', page.url());
    await both(page, 'Teacher, My time and pay');
    for (const [press, now] of [['role', 'role'], ['file', 'file'], ['role', 'role']]) { await page.click(`[data-side="${press}"]`); await page.waitForFunction(n => document.querySelector(`[data-side="${n}"]`)?.getAttribute('aria-pressed') === 'true', now); }
    await go(page, 'requests', 'Waiting on someone else'); await both(page, 'Teacher, Requests');
    await go(page, 'work', 'Teaching and Learning'); await both(page, 'Teacher, My work');
    ok(/^Teaching and Learning/.test(await page.locator('.me-area h2').first().innerText()), 'Teacher: My work starts with their classes', await page.locator('.me-area h2').first().innerText());
    // Someone with the full menu has no My work page: the address follows, so the choice still opens after switching back
    await page.selectOption('#actas', 'persona:transportation_director'); await page.waitForFunction(() => !document.querySelector('.five') && /^My to-dos/.test(document.title)); ok(!/#work$/.test(page.url()), 'Switching people: the address names the page that is drawn', page.url());
    await page.selectOption('#actas', 'persona:campus_teacher'); await page.waitForSelector('.five'); await go(page, 'work', 'Teaching and Learning'); ok(true, 'Switching people: My work still opens');
    await go(page, 'tools', 'All tools'); await page.click('.me-all > summary'); ok(await page.locator('.me-all a').count() >= 50, 'Teacher: every screen they have is still there, under All tools', String(await page.locator('.me-all a').count())); await both(page, 'Teacher, Directory and tools');
    await page.goBack(); await page.waitForFunction(() => /^My work/.test(document.title)); ok(true, 'Teacher: Back goes to the place before');
    await page.locator('#asst-in').fill('work orders'); await page.waitForSelector('#asst-find [role=option]');
    ok(/Fix something|repair|maintenance/i.test(await page.locator('#asst-find [role=option]').first().innerText()), 'Teacher: "work orders" offers a repair request'); await page.keyboard.press('Escape');
    // Teaching and Learning opens on Demo ISD's own notice (supabase/seed/demo_record_notice.sql), then the screen; Elevate opens too
    const LAW = 'the Family Educational Rights and Privacy Act (FERPA), 20 U.S.C. 1232g, and 34 CFR Part 99';
    await page.goto(`${base}/#/learning`); await page.waitForSelector('#nav a'); if (await page.locator('#role').inputValue() !== 'learning_teacher') { await page.selectOption('#role', 'learning_teacher'); await page.waitForTimeout(100); }
    await page.evaluate(law => { window.__calls.length = 0; window.__answers = { record_notice: { class: 'student', needs_ack: true, hours: 12, title: 'Before you open a student education record', text: `This is a student education record. The district has attached this law to it: ${law}. Open it only for the work your job requires.`, logged: 'Your acknowledgement is logged.' }, acknowledge_record_notice: { acknowledged: true } }; location.hash = '#/learning/gradebook'; }, LAW);
    await page.waitForSelector('#noticeok'); const note = await page.innerText('main');
    ok(/Family Educational Rights and Privacy Act \(FERPA\)/.test(note) && !/not yet named|Pause and confirm/.test(note), 'Teacher: the student record notice names the law, calmly', note.slice(0, 200)); await check(page, 'Teacher, the student record notice');
    await page.evaluate(() => { window.__answers = { ...window.__answers, record_notice: { needs_ack: false } }; }); await page.click('#noticeok'); await page.waitForFunction(() => !document.querySelector('#noticeok') && document.querySelector('main h1') && !document.querySelector('main .skel'));
    ok(await page.evaluate(() => window.__calls.some(c => c.fn === 'acknowledge_record_notice')), 'Teacher: their yes is logged before the gradebook opens');
    await page.evaluate(() => { window.__answers = undefined; }); await page.goto(`${base}/#/elevate`); await page.waitForFunction(() => /elevate/i.test(document.title) || /Elevate/.test(document.querySelector('.crumb')?.textContent || '')); await page.waitForFunction(() => document.querySelector('main h1') && !document.querySelector('main .skel')); await both(page, 'Teacher, Elevate');
  });

  await run('Everyday: custodian', async page => {
    await page.setViewportSize(PHONE); await become(page, 'campus_custodian'); await page.waitForSelector('.quick-act');
    ok(await page.locator('.five a').count() === 5, 'Custodian: the same five choices');
    await page.locator('.quick-act', { hasText: 'Fix something' }).click(); await page.waitForSelector('#askform');
    ok(await page.locator('#askform > label').count() <= 5 && /Photos are off in the demo/.test(await page.innerText('#ask-photo-off')) && await page.locator('#askform input[type=file]').count() === 0, 'Custodian: a repair is a few questions, and the shared demo says photos are off');
    await check(page, 'Custodian, the repair form on a phone');
    await page.fill('#askform input[name=title]', 'Gym lights are out'); await page.selectOption('#askform select[name=location_key]', 'RBE'); await page.fill('#askform input[name=room]', 'Gym');
    await page.click('#ask-send'); await page.waitForSelector('.me-sent'); ok((await asked(page, 'submit')).length === 1, 'Custodian: the request goes once'); await page.click('#ask-done');
    { // In a district of their own a photo goes with it
      await page.evaluate(() => { window.__answers = { ...window.__answers, work_order_photo_path: { allowed: true, bucket: 'work-order-photos', path: 'o/WO-1050/x.jpg' }, add_work_order_photo: { allowed: true, id: 'P-1' } }; });
      await page.evaluate(async () => { const { askForm } = await import('/app/me/ask-form.js'); await askForm({ key: 'facilities.request', title: 'Repair', facts: [{ key: 'title', label: 'What is wrong', kind: 'text' }] }, { photo: 'on' }); });
      await page.fill('#askform input[name=title]', 'Gym lights are out'); ok(await page.locator('#askform input[type=file]').getAttribute('accept') === 'image/*', 'Custodian: in their own district a photo may go with it');
      await page.setInputFiles('#ask-photo', { name: 'lights.png', mimeType: 'image/png', buffer: Buffer.from('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==', 'base64') });
      await page.click('#ask-send'); await page.waitForFunction(() => /Your photo is with it/.test(document.querySelector('#ask-photo-said')?.innerText || ''));
      ok((await page.evaluate(() => window.__uploads)).some(u => u.bucket === 'work-order-photos'), 'Custodian: and it is there when the request is'); await page.click('#ask-done'); }
    await both(page, 'Custodian, Today');
  });

  await run('Everyday: campus secretary', async page => {
    await become(page, 'campus_secretary'); await page.waitForSelector('.quick-act');
    ok(/past due/i.test(await page.innerText('#main')) || await page.locator('.me-todo').count() > 0, 'Secretary: what needs them comes first');
    await go(page, 'requests', 'has this now|Recently completed|Nothing|No requests'); if (await page.locator('.me-req').count()) ok(await page.locator('.me-req .track li').count() >= 2, 'Secretary: a request shows its steps'); await both(page, 'Secretary, Requests');
    await page.click('#scandoc'); await page.waitForSelector('#dlg .docpick'); await page.locator('#dlg [data-sample]').first().click(); await page.waitForSelector('#dlg .doccard, #dlg .docfail:not([hidden])', { timeout: 60000 });
    ok(!await page.locator('#dlg .docwait').isVisible().catch(() => false), 'Secretary: a scanned sample is read or says why, and nothing goes on turning'); await page.evaluate(() => document.querySelector('#dlg').close());
    await go(page, 'work', 'Student Records'); await page.locator('.me-work a', { hasText: 'Attendance' }).first().click();
    await page.waitForFunction(() => /^#\/student_records\/attendance/.test(location.hash) && document.querySelector('main h1'));
    if (await page.locator('#role').inputValue() !== 'student_records_office') { await page.selectOption('#role', 'student_records_office'); await page.waitForSelector('.mine a[href="/me#today"]'); }   // the mock forgets who you are on a new page
    ok(await page.locator('.mine a[href="/me#today"]').count() === 1 && await page.locator('.mine a').evaluateAll(a => a.filter(x => /^\/me#/.test(x.getAttribute('href'))).length) === 5 && await page.locator('.mine details summary').innerText() === 'All tools', 'Secretary: inside a stack, the five choices lead and the rest is under All tools');
    await page.waitForFunction(() => !document.querySelector('main .skel')); await both(page, 'Secretary, Attendance');
    { await page.setViewportSize(PHONE); await page.click('#menu'); await page.waitForSelector('body.navopen .side-close'); await page.keyboard.press('Escape'); ok(await page.locator('body.navopen').count() === 0, 'Secretary: the menu on a phone closes with Escape'); await page.click('#menu'); await page.click('.side-close'); ok(await page.locator('body.navopen').count() === 0, 'and with its own button'); }
    await page.goto(`${base}/#/campus/directory`); await page.waitForFunction(() => /Directory/.test(document.querySelector('main h1')?.textContent || '')); await both(page, 'Secretary, Directory');
  });

  await run('Everyday: Director of Transportation, server down', async page => {
    await page.goto(`${base}/#/transportation`); await page.waitForSelector('#nav a'); await page.selectOption('#role', 'transportation_director').catch(() => {}); await page.waitForTimeout(100);
    ok(await page.locator('.mine a[href="/me"]').count() === 1 && await page.locator('#nav a').count() > 8 && await page.locator('.navmore').count() === 1, 'Director: the full menu, with the daily screens first');
    const names = await page.locator('#nav a').evaluateAll(a => a.map(x => x.getAttribute('href')));
    for (const size of [DESK, PHONE]) { await page.setViewportSize(size); for (const at of names) {
      await page.evaluate(() => { window.__calls.length = 0; const real = window.__answers || {}; window.__answers = new Proxy(real, { get: (t, k) => k in t ? t[k] : /^(whoami|my_capabilities|stack_parts|record_notice|my_notifications)$/.test(String(k)) ? undefined : { failed: { message: 'upstream connect error' }, status: 503 } }); });
      await page.evaluate(h => { location.hash = h; }, at); await page.waitForFunction(() => { const m = document.querySelector('main'); return m?.querySelector('h1') && !m.querySelector('.skel') && !/Loading|Getting/.test(m.textContent); }, null, { timeout: 30000 }).catch(() => {});
      const t = await page.innerText('main'), name = at.split('/')[2];
      ok(!/don't have access|not allowed|isn't open to you|belongs to|contact .* if you need access|ask your/i.test(t), `Director: with the server down, ${name} never says their access is wrong`, t.slice(0, 200).replace(/\n/g, ' '));
      if (/having trouble loading|didn.t load/i.test(t)) ok(/access hasn.t changed/i.test(t), `Director: ${name} says what happened, calmly`, t.slice(0, 200).replace(/\n/g, ' '));
      await page.evaluate(() => { window.__answers = undefined; }); } }
  });
}
