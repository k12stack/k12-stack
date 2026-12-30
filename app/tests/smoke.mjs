// Drives the launcher, every stack, every screen and the main forms in Chromium against the mock (real demo data, recorded writes).
// Run: node app/tests/smoke.mjs   (SHOTS=dir to save screenshots)
import { createServer } from 'node:http';
import { readFile, mkdir } from 'node:fs/promises';
import { join, extname, dirname } from 'node:path';
import { fileURLToPath } from 'node:url';
import { createRequire } from 'node:module';
const require = createRequire(import.meta.url);
const { chromium } = require('playwright');
import { check as a11y } from './a11y.mjs';
import * as classroom from './smoke-classroom.mjs';
import { lens } from './smoke-family.mjs';
import * as studentRecord from './smoke-student-record.mjs';
import * as staffCourses from './smoke-staff-courses.mjs';
const access = {};   // what a machine can find of WCAG 2.1 AA, on every screen, light and dark

const root = join(dirname(fileURLToPath(import.meta.url)), '..', '..');
const types = { '.html': 'text/html', '.js': 'text/javascript', '.mjs': 'text/javascript', '.css': 'text/css', '.json': 'application/json', '.wasm': 'application/wasm' };
// The production browser policy from vercel.json, so a blocked script or inline handler fails here (task 14)
const CSP = JSON.parse(await readFile(join(root, 'vercel.json'), 'utf8')).headers[0].headers.find(h => h.key === 'Content-Security-Policy').value;
const csp = { 'content-security-policy': CSP };
const server = createServer(async (req, res) => {
  let p = decodeURIComponent(req.url.split('?')[0]);
  if (p === '/') p = '/app/index.html';
  if (p === '/class') p = '/app/class/index.html';   // as vercel.json has it
  if (p === '/app/config.js') { res.writeHead(200, { 'content-type': 'text/javascript', ...csp }); return res.end('window.K12_CONFIG={supabaseUrl:"http://mock",supabaseKey:"mock"};'); }
  try { const body = await readFile(join(root, p)); res.writeHead(200, { 'content-type': types[extname(p)] || 'application/octet-stream', ...csp }); res.end(body); }
  catch { res.writeHead(404); res.end('not found'); }
}).listen(0);
const base = `http://127.0.0.1:${server.address().port}`;
const SHOTS = process.env.SHOTS;
if (SHOTS) await mkdir(SHOTS, { recursive: true });

// Each live stack's menu, from stacks/manifest.js, so every live stack is walked (the demo login sees every
// permission-gated screen). Work order task 5: the stack contract test checks this file reads the manifest.
const { default: MANIFEST } = await import(new URL('../../stacks/manifest.js', import.meta.url));
const MENUS = Object.fromEntries([['core', MANIFEST.core.menus.default],
  ...MANIFEST.stacks.filter(s => s.status === 'live').map(s => [s.id, s.menus.default])]);
const slug = s => s.toLowerCase().replace(/[^a-z0-9]+/g, '-');
const browser = await chromium.launch();
const page = await browser.newPage({ viewport: { width: 1360, height: 900 } });
const errors = [];
page.on('pageerror', e => errors.push(e.message));
page.on('console', m => { if (m.type() === 'error' && !/fonts\.g/.test(m.text())) errors.push(m.text()); });
await page.route('**/app/vendor/supabase-js-*.mjs', async route => route.fulfill({ contentType: 'text/javascript', body: await readFile(join(root, 'app/tests/mock-supabase.js'), 'utf8') }));
await page.route('https://fonts.googleapis.com/**', route => route.fulfill({ contentType: 'text/css', body: '' }));
let checks = 0;
// When a step can't go on, say what was on the screen and what the page complained of, not only that it timed out
process.on('uncaughtException', async e => {
  console.error('FAIL - stopped: ' + e.message.split('\n').slice(0, 3).join(' ') + '\n' + (e.stack.match(/smoke\.mjs:\d+/) || [''])[0] + '\nat ' + page.url() + '\nerrors: ' + errors.slice(-4).join(' | '));
  console.error('screen: ' + await page.evaluate(() => (document.querySelector('#dlg[open]')?.innerText || '') + '\n' + (document.querySelector('main') || document.body).innerText).then(t => t.slice(0, 1500)).catch(() => ''));
  process.exit(1);
});
const ok = (cond, msg) => { if (!cond) { console.error('FAIL - ' + msg); process.exitCode = 1; } else { checks++; console.log('ok - ' + msg); } };
// Every screen and dialog that is pictured is also read for accessibility
const shot = async name => { await a11y(page, name, access); if (SHOTS) await page.screenshot({ path: join(SHOTS, name + '.png'), fullPage: true }); };
const settled = () => page.waitForFunction(() => document.querySelector('main h1') && !document.querySelector('main .skel') && !/Loading/.test(document.querySelector('main').textContent));
const calls = fn => page.evaluate(f => window.__calls.filter(c => c.fn === f), fn);

// The Stackverse against the catalog. The launcher in app/stacks.js is hand-written and the catalog
// (stack_catalog) is what the database and the setup wizard go by, so the two can drift -- a stack renamed in one
// and not the other, or shown live on k12stack.org while the wizard still refuses to turn it on. This compares
// them so that cannot happen quietly.
{
  const { OPERATIONS } = await import('file://' + join(root, 'app/stacks.js'));
  const snap = JSON.parse(await readFile(join(root, 'app/tests/snapshot.json'), 'utf8'));
  const cat = new Map(snap.stack_catalog.map(s => [s.app_id, s]));
  const offices = new Set((snap.chief_defaults || []).map(c => c.id));
  // `assistant` is Core's AI assistant, not a stack, so it is not in the catalog.
  const stacks = OPERATIONS.filter(s => cat.has(s.id));
  ok(OPERATIONS.filter(s => !cat.has(s.id)).every(s => s.id === 'assistant'),
     'Every entry in the Stackverse is a stack in the catalog, bar Core\'s assistant');
  ok(stacks.length === snap.stack_catalog.length, 'The Stackverse shows every stack the catalog has');
  for (const s of stacks) {
    ok(s.name === cat.get(s.id).name, `${s.id}: the Stackverse name matches the catalog (${cat.get(s.id).name})`);
    ok(!!s.live === (cat.get(s.id).status === 'live'),
       `${s.id}: shown ${s.live ? 'live' : 'coming soon'} to match its catalog status`);
    // Deliberately NOT asserting which chief: a district assigns its own (0098). What must hold is that the
    // launcher's suggestion names an office the default tier actually offers, so a fresh signup can place it.
    ok(!s.defaultChief || offices.has(s.defaultChief),
       `${s.id}: its suggested office is one the default tier offers (${s.defaultChief || 'none'})`);
  }
}

// The front of the demo: its people, each once, grouped by their work (app/front.js, owner 2026-12-22)
await page.goto(base + '/');
await page.waitForSelector('.role');
{
  const { roleGroups } = await import('file://' + join(root, 'app/roles.js'));
  const people = roleGroups(JSON.parse(await readFile(join(root, 'app/tests/snapshot.json'), 'utf8')).demo_personas).flatMap(g => g.list);
  ok(await page.locator('.role').count() === people.length, `The first page shows each demo person once (${people.length})`);
  ok(await page.locator('.role b:text-is("Superintendent")').count() === 1, 'The superintendent, with a login in every stack, is one choice');
  ok(await page.locator('.stack, input[type=password]').count() === 0, 'No list of stacks and no password on the first page');
  await shot('00-roles');
  await page.fill('#rolefind', 'bus driver');
  ok(await page.locator('.role:visible').count() === 1 && await page.locator('.rolegroup:visible').count() === 1, 'Find a role narrows the list to the one asked for');
  await page.fill('#rolefind', 'zzz');
  ok(await page.locator('.role:visible').count() === 0 && await page.locator('#norole').isVisible(), 'and says so when nothing matches');
  await page.fill('#rolefind', '');
  // An outside renter has no to-dos, so the renter opens on the rental screens; everyone on staff opens on the App
  await page.click('[data-role="fr_renter"]'); await page.waitForSelector('#nav a'); await settled();
  ok((await calls('start_demo')).at(-1)?.params.p_persona === 'fr_renter' && await page.locator('.mine').count() === 0, 'The renter opens the rental screens, with no to-do list');
  await page.click('.side .back'); await page.waitForSelector('.role');
  ok(/Continue as Outside renter/.test(await page.textContent('.hero')), 'Going back offers to continue as the same person');
  // Settings, on every stack's screens: Change user opens the same list of people (Thomas, Dec 22)
  await page.locator('.hero [data-role]').click(); await page.waitForSelector('#settings'); await settled();
  await page.click('#settings'); await page.waitForSelector('#dlg[open] #changeuser');
  ok(/Outside renter/.test(await page.textContent('#dlg')) && await page.locator('#dlg #signout').innerText() === 'Leave the demo', 'Settings says who you are in the demo'); await shot('00-settings');
  await page.click('#changeuser'); await page.waitForSelector('.role');
  ok(await page.locator('#dlg[open]').count() === 0 && await page.locator('.role').count() === people.length, 'Change user in Settings opens the list of people');
  await page.route('**/me', route => route.fulfill({ contentType: 'text/html', body: '<title>App</title>' }));
  // The superintendent is the third System Architect, from Settings (0354)
  await page.goto(base + '/#/hr'); await page.waitForSelector('#role'); await settled();
  await page.click('#settings'); await page.waitForSelector('#dlg[open] #changeuser'); await page.waitForTimeout(150);
  ok(await page.locator('#archform').count() === 0, 'Settings offers System Architect access to no one else'); await page.click('#dlg .x');
  await page.selectOption('#role', 'supt_hr'); await settled();
  await page.click('#settings'); await page.waitForSelector('#archform');
  ok(/backup when neither System Architect can be reached/.test(await page.textContent('#archform')), 'The superintendent finds it in Settings, with what it does'); await shot('00-settings-architect');
  await page.fill('#archform [name=why]', 'Both are out'); await page.click('#archform button'); await page.waitForSelector('#archband'); await settled();
  ok((await calls('start_architect')).at(-1)?.params.p_reason === 'Both are out' && /#\/core/.test(page.url()), 'With a reason, it opens Core');
  ok(await page.locator('#role').count() === 0 && /working as System Architect until/.test(await page.textContent('#archband')), 'Every screen says so, with the way back');
  ok(/Demo IT Director/.test(await page.textContent('#main')) && await page.locator('[data-endarch]').count() === 2, 'Overview lists the two System Architects'); await shot('00-core-architects');
  await page.click('[data-endarch]'); await page.waitForSelector('#dlgform'); await page.click('#dlgform .primary'); await settled();
  ok((await calls('end_architect')).at(-1)?.params.p_architect === 'd0000000-0000-0000-0000-0000000000a6', 'One is ended by name');
  await page.goto(base + '/#/hr/people'); await page.waitForFunction(() => location.hash === '#/core');
  ok(true, 'No other stack opens while it is on');
  await page.click('#archstop'); await page.waitForURL('**/me'); ok(true, 'and the way back goes to their own work');
  await page.goto(base + '/#/'); await page.waitForSelector('.role');
  await page.click('.role[data-role="campus_principal"]'); await page.waitForURL('**/me');
  ok(true, 'Choosing the principal opens their to-dos (/me)');
  await page.unroute('**/me');
}

// Browse by stack (#/all)
await page.goto(base + '/#/all');
await page.waitForSelector('.stack');
const liveN = await page.locator('.stack.live').count(), soonN = await page.locator('.stack.soon').count();
ok(liveN === 18, `The first page shows the Core Stack and seventeen live stacks (saw ${liveN})`);
ok(soonN === 1 && await page.locator('.stack.soon[disabled]').count() === soonN, `Coming-soon stacks show but do not open (saw ${soonN})`);
ok(await page.locator('.layer').count() === 2 && await page.locator('.layer .stack.core').count() === 1,
   'The launcher shows Core as Layer 1 and the operations stacks as Layer 2');
{
  const { GROUPS, OPERATIONS } = await import('file://' + join(root, 'app/stacks.js'));
  const want = GROUPS.filter(g => OPERATIONS.some(s => s.group === g.id)).map(g => g.name);
  const got = await page.locator('.stackgroup .grouphead').allTextContents();
  ok(JSON.stringify(got) === JSON.stringify(want), `Layer 2 groups the stacks the way k12stack.org does (${got.join(', ')})`);
  ok(await page.locator('.stackgroup[data-group="business"] .stack[data-s="business_office"]').count() === 1
     && await page.locator('.stackgroup[data-group="operations"] .stack').count() === OPERATIONS.filter(s => s.group === 'operations').length,
     'Each stack sits under its own group, not all under Operations');
}
ok(await page.locator('.stack[data-s="business_office"]').count() === 1
   && await page.locator('.stack[data-s="purchasing"]').count() === 0, 'Purchasing is inside the Business and Finance Stack');
const text = await page.textContent('#app');
ok(!/AP Manager|Director of Maintenance|Acting as/.test(text), 'The list of stacks has no job-title logins');
ok(await page.locator('input[type=password]').count() === 0, 'There is no password login');
await shot('00-launcher');

for (const [stack, menu] of Object.entries(MENUS)) {
  await page.click(`.stack[data-s="${stack}"]`);
  await page.waitForSelector('#nav a');
  await settled();
  const start = (await calls('start_demo')).at(-1);
  ok(start?.params.p_persona && (await page.locator('#role option').count()) >= 1, `${stack}: opens as its default role, with a role switcher`);
  ok(await page.locator('#nav a').count() === menu.length, `${stack}: menu has ${menu.length} screens`);
  const H1 = { transportation: 'Transportation overview', safety: 'Safety and Security today', planning_funding: 'Planning and funding overview', elevate: /^Elevate/, core: 'Core overview', business_office: 'Business and Finance overview', work_orders: 'Maintenance overview', facility_rentals: 'Facility rentals overview', projects: 'Bond program', hr: 'Human resources overview', technology: 'Technology overview', campus: /^Good (morning|afternoon|evening), Demo$/, learning: 'My classes', student_records: 'Students', communications: 'Communications', energy: 'Energy command center', governance: 'Governance command center', public_information: 'Public information requests' };
  const h1 = await page.textContent('main h1');
  ok(H1[stack] instanceof RegExp ? H1[stack].test(h1) : h1 === H1[stack], `${stack}: opens on its own overview`);
  for (const v of menu) {
    if (!await page.locator(`#nav a:text-is("${v}")`).count()) { ok(false, `${stack}: ${v} is on the menu`); continue; }   // the rest still get their look
    await page.evaluate(() => { document.querySelector('main').dataset.stale = '1'; });
    await page.click(`#nav a:text-is("${v}")`);
    await page.waitForFunction(h => location.hash.endsWith(h) && !document.querySelector('main[data-stale]'), '/' + slug(v));
    await settled();
    const notices = await page.locator('main .notice').allTextContents();
    ok(notices.length === 0 && (v === "Stacks" || !/Coming soon/.test(await page.textContent("main"))) && !(await page.textContent("main")).includes("undefined"), `${stack}: ${v} renders${notices.length ? ' — ' + notices.join(' | ') : ''}`);
    await shot(`${stack}-${slug(v)}`);
  }
  await page.click('.side .back');
  await page.waitForSelector('.role');
  await page.click('.browse a');
  await page.waitForSelector('.stack');
}

// One person, several stacks: the menu lists every stack they use, and moving between them never changes who they are
await page.goto(base + '/#/campus'); await page.waitForSelector('#role');
await page.selectOption('#role', 'campus_principal'); await page.waitForFunction(() => /Maya Ellison/.test(document.querySelector('.actas')?.textContent || '')); await settled();
{ const links = await page.locator('.mine a[href^="#/"]').evaluateAll(as => as.map(a => a.getAttribute('href')));
  ok(links.length >= 5 && links.includes('#/safety') && await page.locator('.mine a[href="/me"]').count() === 1, `The principal's menu lists their stacks and their to-dos (${links.length})`);
  await page.click('.mine a[href="#/safety"]'); await page.waitForFunction(() => /^#\/safety/.test(location.hash) && document.querySelector('#role')?.value === 'safety_principal');
  ok(/Maya Ellison/.test(await page.textContent('.actas')), 'and opening another keeps the same person'); await settled(); }
await page.goto(base + '/#/work_orders'); await page.waitForSelector('#role'); await page.selectOption('#role', 'supt_work_orders'); await page.waitForSelector('.mine details');
ok(await page.locator('.mine details[open]').count() === 0 && await page.locator('.mine details a').count() > 10, 'The superintendent\'s stacks are folded, so the menu stays short'); await settled();
await page.goto(base + '/#/work_orders/settings'); await page.waitForSelector('#demoline');
ok(await page.locator('#demoline a[href="/#/"]:text-is("Change user")').count() === 1, 'A stack\'s own Settings screen has Change user too'); await settled();

// Each stack's own settings (work order task 8): Business and Finance shows only its own, with the law behind them
await page.goto(base + '/#/business_office/settings'); await settled();
{ const t = await page.textContent('main');
  ok(/Business and Finance settings/.test(t) && /State competitive procurement threshold/.test(t) && /Tex\. Educ\. Code § 44\.031\(a\)/.test(t),
     'Business and Finance › Settings shows the competitive threshold and the law behind it');
  ok(!/Rental minimum notice|lms_|Teaching and Learning/.test(t), 'and no other stack\'s settings'); }

// Public Information: the overview, the requests list, one request and the intake form
await page.goto(base + '/#/public_information/overview'); await settled();
{ const t = await page.textContent('main');
  ok(await page.locator('main .kpi').count() >= 4 && /PIR-\d{4}-\d{4}/.test(t) && /Sample/.test(t), 'Public Information: the overview counts what is open and lists the oldest requests, labelled as sample data');
  ok(/No coordinator/i.test(t) && await page.locator('main a[href*="requests?r="]').count() >= 1, 'Public Information: a request nobody is coordinating is called out, and every row opens its request');
  ok(/10th business day/.test(t) && /552\.221\(d\)/.test(t) && /not legal advice/.test(t) && await page.locator('main .kpi a[href*="s=passed"]').count() === 1 && await page.locator('main .kpi a[href*="s=soon"]').count() === 1 && await page.locator('main .kpi a[href*="department-work?scope=all"]').count() === 1,
     'Public Information: the overview shows each open request\'s 10th business day with the law behind it, says it is not legal advice, and each count opens its requests'); }
await page.goto(base + '/#/public_information/requests'); await settled();
{ const t = await page.textContent('main');
  ok(await page.locator('main table tbody tr').count() === 5 && /10th business day/.test(t) && await page.locator('main .tabs button').count() === 5 && await page.locator('main .tabs button.on').count() === 1 && await page.locator('main #find input[name=q]').count() === 1, 'Public Information: five open requests, with open, closed and all, and a search');
  await page.click('main #new'); await page.waitForSelector('#dlg[open]');
  const d = await page.locator('#dlg').innerText();
  ok(/exactly as written/.test(d) && /does not have to give a name/.test(d) && /Do not ask why the records are wanted/.test(d), 'Public Information: intake keeps the request as written, a name is optional, and nobody is asked why');
  await page.keyboard.press('Escape'); }
{ const { PUBLIC_INFORMATION: PI } = await import(new URL('./public-information-fixtures.js', import.meta.url)); const id = PI.pir_request.id;
  await page.goto(base + '/#/public_information/requests?r=' + id); await settled();
  const t = await page.textContent('main');
  ok(/PIR-\d{4}-\d{4}/.test(await page.textContent('main h1')) && /The request, as it arrived/.test(t) && /No one can edit it/.test(t) && /SHA-256/.test(t), 'Public Information: a request opens on its original words, which no one can edit, with their fingerprint');
  ok(/The history only grows/.test(t) && /Received by/.test(t) && /Legal hold: H-\d+ active/.test(t) && /never from a status/.test(t), 'Public Information: the request shows its history and its legal hold, and no date is counted from a status');
  ok(/Dates under chapter 552/.test(t) && /The 10th business day/.test(t) && /552\.301\(e\)/.test(t) && /The Attorney General's date/.test(t) && /Notify a third party/.test(t) && /not legal advice/.test(t),
     'Public Information: a request a decision was asked for on shows the 10th and 15th business days, the third party\'s notice and the Attorney General\'s own date, each with its subsection');
  ok(/confirmed by the district's counsel/.test(t) && /not yet confirmed by the district's counsel/.test(t) && await page.locator('main #step').count() === 1, 'Public Information: each date says whether counsel has confirmed its rule, and a person records each step');
  await page.click('main #step'); await page.waitForSelector('#dlg[open]');
  ok(await page.locator('#dlg select[name=kind] option').count() >= 20 && /The dates above are counted from these entries/.test(await page.locator('#dlg').innerText()), 'Public Information: the steps a person can record come from the server');
  await page.keyboard.press('Escape');
  ok(/The search is not complete/.test(t) && /1 of 2 asked have certified/.test(t) && /Not searched:/.test(t) && await page.locator('main .pill:text-is("Past due")').count() >= 1 && await page.locator('main #ask').count() === 1
     && await page.locator('main [data-back]').count() === 1, 'Public Information: a request shows what each department was asked and certified, what one did not search, and that the search is not complete');
  await shot('public-information-request'); }
await page.goto(base + '/#/public_information/department-work'); await settled();
{ const t = await page.textContent('main');
  ok(await page.textContent('main h1') === 'Department work' && await page.locator('main table').first().locator('tbody tr').count() === 1 && /552\.223/.test(t) && !/Raman|Priya|parents\.example/.test(t),
     'Public Information: a department head sees the one search asked of their department, and not who asked');
  const { PUBLIC_INFORMATION: PI4 } = await import(new URL('./public-information-fixtures.js', import.meta.url));
  await page.goto(base + '/#/public_information/department-work?a=' + PI4.pir_assignment.id); await settled();
  const d = await page.textContent('main');
  ok(/What is asked/.test(d) && /salary schedule/.test(d) && await page.locator('main #cf textarea[name=not_searched]').count() === 1 && /I have listed anything I know of that may hold records and that I did not search/.test(d)
     && /on legal hold/.test(d) && !/Raman|Priya/.test(d), 'Public Information: the department certifies where it searched, how, what it found and what it did not search, under a statement it agrees to');
  await shot('public-information-certify'); }
await page.goto(base + '/#/public_information/discovery'); await settled();
{ const t = await page.textContent('main');
  ok(await page.textContent('main h1') === 'Discovery' && /does not collect them and it does not decide what is responsive/.test(t) && await page.locator('main .kpi a[href*="f=unexplained"]').count() === 1
     && await page.locator('main a[href*="discovery?r="]').count() >= 5 && await page.locator('main .pill:text-is("Simulator")').count() >= 2,
     'Public Information: Discovery lists each open request with how many of its sources are accounted for, and every count opens the requests behind it');
  const { PUBLIC_INFORMATION: PI5 } = await import(new URL('./public-information-fixtures.js', import.meta.url));
  await page.goto(base + '/#/public_information/discovery?r=' + PI5.pir_discovery.request.id); await settled();
  const d = await page.textContent('main');
  ok(/Coverage report/.test(d) && /does not say that everything was found/.test(d) && await page.locator('main .pill:text-is("Search failed")').count() === 1 && /403 ErrorAccessDenied/.test(d)
     && await page.locator('main .pill:text-is("Searched")').count() === 2 && await page.locator('main .pill:text-is("Open")').count() === 3 && await page.locator('main [data-k12]').count() === 1,
     'Public Information: a request\'s coverage report shows each source as searched, failed with the reason, or open');
  ok(await page.locator('main .pill:text-is("Copy of another item")').count() === 2 && await page.locator('main .pill:text-is("1 copy elsewhere")').count() === 2 && /\(sample\)/.test(d) && /Simulator/.test(d)
     && /A duplicate is marked, not removed/.test(d) && /2 mailboxes/.test(d), 'Public Information: found items say where they are held, duplicates are marked and kept, and simulator results are labelled');
  await shot('public-information-discovery'); }
await page.goto(base + '/#/public_information/review'); await settled();
{ const { PUBLIC_INFORMATION: PI6 } = await import(new URL('./public-information-fixtures.js', import.meta.url));
  const t = await page.textContent('main');
  ok(await page.textContent('main h1') === 'Review' && /Suggestions are drafts; none decides anything/.test(t) && await page.locator('main .kpi a[href*="f=waiting"]').count() === 1
     && await page.locator('main a[href*="review?r="]').count() >= 2 && /How the suggestions have held up/.test(t) && /Keyword rules/.test(t) && /It measures the suggestions, not the people/.test(t),
     'Public Information: Review lists each request with found items and how many wait for a decision, and counts how the suggestions held up');
  await page.goto(base + '/#/public_information/review?r=' + PI6.pir_review.request.id + '&f=all'); await settled();
  const d = await page.textContent('main');
  ok(/A person decides each item/.test(d) && await page.locator('main .pill:text-is("Keyword rules")').count() === 5 && await page.locator('main .pill:text-is("Waiting")').count() === 3
     && await page.locator('main .pill:text-is("Responsive")').count() === 1 && await page.locator('main .pill:text-is("Not responsive")').count() === 1 && await page.locator('main [data-decide]').count() === 5
     && /words from the request/.test(d) && /low confidence|medium confidence/.test(d), 'Public Information: each found item shows a suggestion with who made it, why and how sure, beside the person\'s own decision');
  ok(/It names no exception and withholds nothing/.test(d) && /An item that raises a flag is not shown to a model/.test(d) && /May hold student information/.test(d) && /after the period the request covers/.test(d),
     'Public Information: the flags are explained as reasons to look, and a decision to set an item aside shows its reason');
  await page.click('main [data-decide] >> nth=0'); await settled();
  ok(/The decision is yours and is kept under your name/.test(await page.textContent('#dlg')) && await page.locator('#dlg select').count() === 5, 'Public Information: deciding an item asks the person, with the flags set where the suggestion put them');
  await page.keyboard.press('Escape');
  await shot('public-information-review');
  await page.goto(base + '/#/public_information/discovery?r=' + PI6.pir_review.request.id); await settled();
  const r = await page.textContent('main');
  ok(/A suggested reading of the request/.test(r) && /Nothing here has been searched/.test(r) && /Used with changes/.test(r) && await page.locator('main [data-term]').count() >= 2 && await page.locator('main #rdask').count() === 1,
     'Public Information: Discovery shows the suggested reading as a draft, with words a person can choose to search for'); }
// Release (0371): the list, one set, the page marker, and a redacted copy made and read back in a real browser
await page.goto(base + '/#/public_information/release'); await settled();
{ const { RELEASE: RE } = await import(new URL('./public-information-release-fixtures.js', import.meta.url)); const id = RE.pir_release.request.id, file = RE.pir_release.sets[0].files[0].id;
  const t = await page.textContent('main');
  ok(await page.textContent('main h1') === 'Release' && await page.locator('main .kpi a').count() === 4 && await page.locator('main a[href*="release?r="]').count() >= 3 && /You can approve it/.test(t) && /552\.114/.test(t) && /none is offered/.test(t),
     'Public Information: Release lists each request with records on their way out, says which the person can approve, and offers only the reason the legal baseline holds');
  await shot('public-information-release');
  await page.goto(base + '/#/public_information/release?f=ledger'); await settled();
  ok(/1 part on page 1: Education record/.test(await page.textContent('main')) && /1 time, 1 download/.test(await page.textContent('main')), 'Public Information: the ledger says what was given, what was withheld under what, and how often it was opened');
  await page.goto(base + '/#/public_information/release?r=' + id); await page.waitForSelector('main a:text-is("Read and mark")'); await settled();
  ok(await page.locator('main a:text-is("Read and mark")').count() === 1 && await page.locator('main #submit[disabled]').count() === 1 && /Say how each file goes out/.test(await page.textContent('main')), 'Public Information: a draft set says what is missing before it can be approved');
  await page.goto(base + '/#/public_information/release?r=' + id + '&file=' + file); await settled(); await page.waitForSelector('main [data-yes]');
  const m = await page.textContent('main');
  ok(await page.locator('main .pirpage canvas').count() === 2 && await page.locator('main .pirbox.hint').count() >= 4 && /Jamal Whitaker/.test(m) && /nothing was sent anywhere/.test(m) && /Read every page yourself/.test(m), 'Public Information: the marker draws each page and suggests likely personal details, found in the browser');
  await page.click('main [data-yes] >> nth=0'); await page.waitForFunction(() => window.__calls.some(c => c.fn === 'pir_mark_add'));
  ok((await calls('pir_mark_add')).at(-1).params.p_marks[0].reason === 'baseline:R-TX-PIA-005', 'Public Information: a person accepts a suggestion, and the mark carries its reason');
  await page.fill('main #find input', 'renewal'); await page.click('main #find button'); await page.waitForSelector('main li:has-text("Words you looked for")');
  ok(true, 'Public Information: words a person types are found on every page, with no pointer needed to mark them');
  await shot('public-information-marker');
  const made = await page.evaluate(async () => {
    const [k, P, c] = await Promise.all([import('/app/pir-kit.js'), import('/app/pii-find.js'), import('/app/picture-pdf.js')]);
    const bytes = new Uint8Array(await (await fetch('/app/samples/pir-routing-email.pdf')).arrayBuffer()), doc = await k.openPdf(bytes.slice(0)), marks = [];
    for (let i = 1; i <= doc.numPages; i++) { const p = await doc.getPage(i), v = p.getViewport({ scale: 1 }); marks.push(...P.personalBoxes((await p.getTextContent()).items, { width: v.width, height: v.height, transform: v.transform }).map(b => ({ ...b, page: i }))); }
    const out = await k.redactedCopy(bytes, marks), open = await k.redactedCopy(bytes, []), again = await k.openPdf(out.slice(0));
    let words = 0; for (let i = 1; i <= again.numPages; i++) words += (await (await again.getPage(i)).getTextContent()).items.length;
    return { marks: marks.length, pages: c.checkPicturePdf(out).pages, words, whole: bytes.length === (await (await fetch('/app/samples/pir-routing-email.pdf')).arrayBuffer()).byteLength,
      caught: await k.proveClean(open, marks).then(() => false, e => /not black/.test(e.message)), original: await k.proveClean(bytes, []).then(() => false, () => true) };
  });
  ok(made.marks >= 4 && made.pages === 2 && made.words === 0 && made.whole, `Public Information: a redacted copy holds only pictures of its pages, and no words (${JSON.stringify(made)})`);
  ok(made.caught && made.original, 'Public Information: a copy with a mark not painted, or with words left in it, is refused');
  await page.click('main #make'); await page.waitForFunction(() => window.__calls.some(c => c.fn === 'pir_released_copy'), null, { timeout: 60000 });
  ok((await page.evaluate(() => window.__uploads.at(-1))).bucket === 'public-records' && /^[0-9a-f]{64}$/.test((await calls('pir_released_copy')).at(-1).params.p_fields.sha256), 'Public Information: the checked copy goes to the district\'s private store with its fingerprint'); }
await page.goto(base + '/#/public_information/connectors'); await settled();
{ const t = await page.textContent('main');
  ok(await page.textContent('main h1') === 'Connectors' && /Simulator: sample data/.test(t) && /Not built/.test(t) && /Mail\.Read/.test(t) && /Files\.Read\.All/.test(t) && /Nothing is written to the tenant/.test(t)
     && /microsoft_365_discovery/.test(t) && await page.locator('main [data-check]').count() === 1,
     'Public Information: Connectors shows Microsoft 365 on the simulator with what it may read and the policy that lists it, and Google Workspace as not built');
  ok(/Filed documents \(titles, not contents\)/.test(t) && /Personnel files, HR vault/.test(t) && /Bus camera system/.test(t) && await page.locator('main [data-set]').count() === 0 && !/client secret/i.test(t),
     'Public Information: it lists what is searched inside K12 Stack and the places a person searches; only the Architect is offered the switch');
  await shot('public-information-connectors'); }
await page.goto(base + '/#/public_information/legal'); await settled();
{ const t = await page.textContent('main');
  ok(await page.textContent('main h1') === 'Legal' && /read from Government Code chapter 552 and section 662\.003 at statutes\.capitol\.texas\.gov/.test(t) && /not legal advice/.test(t),
     'Public Information: the Legal screen says what was read, where and when, and that it is not legal advice');
  ok(/552\.0031\(f\)/.test(t) && /Thanksgiving Day/.test(t) && /The Friday after Thanksgiving Day/.test(t) && /Winter break/.test(t) && /Sample data/.test(t), 'Public Information: the calendar lists the holidays the section names and the days the board designated, labelled sample');
  ok(/UNVERIFIED — LEGAL REVIEW REQUIRED/.test(t) && await page.locator('main .pill:text-is("Not read")').count() >= 4 && await page.locator('main .pill:text-is("Paused")').count() === 1 && await page.locator('main .pill:text-is("Confirmed")').count() === 3,
     'Public Information: what was not read says so, and each rule shows the district\'s reading: three confirmed, one paused with counsel\'s reason');
  ok(await page.locator('main [data-rd]').count() >= 20 && await page.locator('main a[href^="https://statutes.capitol.texas.gov/"]').count() >= 30, 'Public Information: counsel confirms or pauses each reading, and every rule links to the statute');
  await shot('public-information-legal'); }

// Elevate: the employee's appraisal, the appraiser's command center and a draft visit, district trends, frameworks and rules
await page.goto(base + '/#/elevate/overview'); await settled();
{ const t = await page.textContent('main');
  ok(/What is mine to do/.test(t) && /Do next/.test(t) && /Coaching stays between you and the teacher/.test(t) && /Campus leader/.test(t) && /Educator Effectiveness office/.test(t) && /not its content/.test(t)
     && await page.locator('main .kpi a').count() >= 8, 'Elevate: the home screen has a section for each part a person plays, each led by what needs them, and every count opens');
  await shot('elevate-home'); }
await page.goto(base + '/#/elevate/my-appraisal'); await settled();
{ const t = await page.textContent('main');
  ok(/My appraisal, \d{4}-\d{2}/.test(t) && /version 2016/.test(t) && /Fingerprint of the approved framework/.test(t) && /Sample data/.test(t), 'Elevate: an employee sees their appraisal, their appraiser and the framework version it keeps, labelled as sample data');
  ok(/Where it stands/.test(t) && /Acknowledging is not agreeing/.test(t) && /Shown when the summative is shared/.test(t) && !/overall (score|rating)/i.test(t.replace(/There is no overall (score|number)[^.]*\./g, '')), 'Elevate: the steps are listed, ratings wait for the summative, and there is no overall score');
  ok(/District context/.test(t) && /Coaching only/.test(t) && await page.locator('main #evidence').count() === 1 && await page.locator('main #answer').count() === 1 && await page.locator('main [data-rate]').count() === 0,
     'Elevate: evidence sits under dimensions with the district\'s priorities as context; the employee can add evidence and answer, and cannot rate');
  ok(/Dates the rules set/.test(t) && /working days/.test(t) && /19 TAC §150\.1003/.test(t) && /Student performance/.test(t) && /met expected growth/.test(t) && /never refused/.test(t),
     'Elevate: the appraisal shows the dates the rules set, each with its rule, and student performance beside its results');
  await shot('elevate-my-appraisal'); }
await page.goto(base + '/#/elevate/command-center'); await settled();
{ const t = await page.textContent('main');
  ok(await page.locator('main .kpi a').count() >= 6 && /Feedback past the target/.test(t) && /Share feedback: a visit is past the district/.test(t) && await page.locator('main a[href*="command-center?e="]').count() >= 1,
     'Elevate: the command center puts a visit past the district\'s target first, and every count and person opens');
  await shot('elevate-command-center'); }
{ const { ELEVATE: EL } = await import(new URL('./elevate-fixtures.js', import.meta.url));
  await page.goto(base + '/#/elevate/visits?o=' + EL.elevate_observation.id); await settled();
  const t = await page.textContent('main');
  ok(/Draft, only you can see it/.test(t) && /Formative coaching/.test(t) && await page.locator('main #quick textarea').count() === 1 && await page.locator('main #fb textarea').count() === 7 && /Do not name students/.test(t),
     'Elevate: a draft visit has a quick note box and the seven parts of feedback, and asks that students are not named');
  ok(/Before you share/.test(t) && /not a model/.test(t) && /blocks nothing/.test(t) && /district target, not a statutory date/.test(t), 'Elevate: the feedback check is plain tests that block nothing, and the target is the district\'s own');
  ok(/Files and voice notes/.test(t) && await page.locator('main #elv-attach').count() === 1 && await page.locator('main #elv-rec').count() === 1 && /Do not record or photograph students/.test(t),
     'Elevate: the observer can attach a file or record a voice note on the visit, and is asked not to record students');
  ok(/Students are never named in an evaluation/.test(t) && /Never name a student/.test(t), 'Elevate: the visit says students are never named in an evaluation');
  await page.waitForSelector('main #elv-key', { timeout: 5000 }).catch(() => null);
  ok(await page.locator('main #elv-key').count() === 1 && /your own AI key/i.test(await page.textContent('main')), 'Elevate: drafting help offers the observer their own AI key');
  await shot('elevate-visit'); }
await page.goto(base + '/#/elevate/instruction'); await settled();
{ const t = await page.textContent('main');
  ok(/Not shown\./.test(t) && /They do not rank campuses/.test(t) && /never an appraisal criterion/.test(t) && !/Demo Teacher/.test(t), 'Elevate: trends are for groups, small groups are hidden, campuses are not ranked, priorities are not criteria, and no one is named');
  await shot('elevate-instruction'); }
await page.goto(base + '/#/elevate/frameworks'); await settled();
{ const t = await page.textContent('main');
  ok(/T-TESS 2 pilot/.test(t) && /Pause and confirm/.test(t) && /not a legal certification/.test(t) && /This is not a mapping/.test(t) && await page.locator('main a[href*="frameworks?f="]').count() >= 2,
     'Elevate: the district\'s frameworks, the State library with what was read, and the two rubrics side by side without an invented mapping');
  const { ELEVATE: EL } = await import(new URL('./elevate-fixtures.js', import.meta.url));
  await page.goto(base + '/#/elevate/frameworks?f=' + EL.elevate_framework.id); await settled();
  const d = await page.textContent('main');
  ok(/Before it can be approved/.test(d) && /pilot framework/.test(d) && /proposed, not adopted/.test(d) && /A draft decides no rating/.test(d), 'Elevate: the pilot rubric cannot be approved without the pilot record, because the rules that would open it are only proposed');
  await shot('elevate-framework'); }
await page.goto(base + '/#/elevate/rules'); await settled();
{ const t = await page.textContent('main');
  ok(/2027-28/.test(t) && /Proposed/.test(t) && /November 12, 2026/.test(t) && /not legal advice/.test(t) && /R-TX-APR-101/.test(t) && /TX-2026\.12\.1/.test(t) && /never from code/.test(t)
     && await page.locator('main a[href*="ch150aa.pdf"]').count() >= 10, 'Elevate: the rules screen shows TEA\'s three years, what is only proposed, and the appraisal rules of the legal baseline, each linked to its source');
  await shot('elevate-rules'); }
await page.goto(base + '/#/elevate/growth-plan'); await settled();
{ const t = await page.textContent('main');
  ok(/My growth plan/.test(t) && /From feedback on a visit/.test(t) && /From a goal/.test(t) && /Filed under 2\.5/.test(t) && /Filed under a district priority beside 2\.5/.test(t),
     'Elevate: the growth plan says where each need came from and suggests resources filed under the same dimension or a priority beside it');
  ok(/not evidence that practice changed/.test(t) && /does not count as evidence/.test(t) && await page.locator('main .kpi a').count() >= 3 && /Hollis Grant/.test(t),
     'Elevate: learning is recorded and said plainly not to be evidence of better practice; the coach is named');
  await page.click('main #need'); await page.waitForSelector('#dlg[open]');
  ok(/Nothing in a plan is a rating/.test(await page.locator('#dlg').innerText()), 'Elevate: adding a need says a plan holds no rating');
  await page.keyboard.press('Escape');
  await shot('elevate-growth-plan'); }
await page.goto(base + '/#/elevate/resources'); await settled();
{ const t = await page.textContent('main');
  ok(/holds no copy/.test(t) && /Needs and the library, by dimension/.test(t) && /Not shown\./.test(t) && /Review due/.test(t) && await page.locator('main a[href*="resources?d="]').count() >= 1,
     'Elevate: the library links to work and says its limits; needs by dimension hide small groups; every count opens its resources');
  await shot('elevate-resources'); }
await page.goto(base + '/#/elevate/assignments'); await settled();
{ const t = await page.textContent('main');
  ok(/Instructional coaching/.test(t) && /between the coach and the teacher/.test(t) && await page.locator('main #coach').count() === 1, 'Elevate: the office assigns coaches, and is told that coaching stays between coach and teacher');
  await shot('elevate-assignments-coaching'); }

await page.goto(base + '/#/elevate/calendar'); await settled();
{ const t = await page.textContent('main');
  ok(/What is due/.test(t) && /Cycle calendars/.test(t) && /Instructional calendar/.test(t) && /Administrators not appraised in 15 months/.test(t) && /21\.354\(d\)/.test(t) && await page.locator('main a[href*="command-center?e="]').count() >= 1,
     'Elevate: the calendar lists what is due with its rule, each cycle\'s days of instruction, and administrators not appraised in 15 months');
  await shot('elevate-calendar'); }
await page.goto(base + '/#/elevate/student-growth'); await settled();
{ const t = await page.textContent('main');
  ok(/Grade-level unit assessments/.test(t) && /At expectations/.test(t) && /150\.1002\(g\)/.test(t) && /no student is named/i.test(t), 'Elevate: growth measures say how growth is determined; the terms come from the rule; no student is named');
  await shot('elevate-student-growth'); }
await page.goto(base + '/#/elevate/calibration'); await settled();
{ const t = await page.textContent('main');
  ok(/Grade 4 fractions lesson/.test(t) && /not a score of you/.test(t) && /no one is ranked/.test(t), 'Elevate: a calibration set, said plainly not to score or rank anyone');
  await shot('elevate-calibration'); }
await page.goto(base + '/#/elevate/incentive-allotment'); await settled();
{ const t = await page.textContent('main');
  ok(/no local designation system/.test(t), 'Elevate: with no local designation system, the Teacher Incentive Allotment workspace says so and shows nothing');
  await shot('elevate-incentive-allotment'); }
await page.goto(base + '/#/elevate/reports'); await settled();
{ const t = await page.textContent('main');
  ok(/How the records are kept/.test(t) && /SD3575-05a/.test(t) && /PERMANENT/.test(t) && /Default rules for an unscheduled record/.test(t) && /Summary for the service center/.test(t) && /Pause and confirm/.test(t) && !/average/i.test(t.replace(/No total, average or ranking[^.]*\./g, '')),
     'Elevate: reports show how each record is kept from the verified series, a service center draft to check, and no average');
  await shot('elevate-reports'); }

// Planning and Funding: one record from priority to outcome; a sealed plan; planned is not spent; a reading aid, not a verdict
await page.goto(base + '/#/planning_funding/overview'); await settled();
{ const t = await page.textContent('main');
  ok(/Sample data/.test(await page.textContent('main .pagehead')) && await page.locator('main .pf-chain b').count() === 8, 'Planning: the overview is labelled as sample data and shows the chain from priority to outcome');
  ok(await page.locator('main .kpi').count() === 7 && await page.locator('main .kpi a').count() === 7 && /planned, not spent/.test(t), 'Planning: every number on the strip opens its records, and planned money is called planned'); }
await page.goto(base + '/#/planning_funding/plans?plan=demo'); await settled();
{ const t = await page.textContent('main');
  ok(/^District improvement plan/.test(await page.textContent('main h1')) && /Approved by .* and sealed\. Fingerprint [0-9a-f]{12}/.test(t), 'Planning: an approved plan says who approved it and shows its fingerprint');
  ok(await page.locator('main [data-edit-goal], main [data-edit-obj], main [data-fund], main #addgoal, main #addneed').count() === 0, 'Planning: a sealed plan offers no edit to its goals, objectives, needs or funding');
  ok(await page.locator('main [data-act]').count() >= 1 && await page.locator('main [data-measure]').count() >= 1, 'Planning: the work carries on after approval: action steps and measurements');
  ok(/\$85,000/.test(t) && /\$25,000/.test(t) && /\$10,000/.test(t) && /\$120,000\s*planned in all/.test(t), 'Planning: one strategy shows its three funding sources and their total');
  ok(await page.locator('main .pf-obj .pf-meter').count() >= 2 && /of the way from baseline to target/.test(t), 'Planning: an objective shows where it stands with the numbers behind the label');
  ok(await page.locator('main .pf-law').count() === 10 && /It does not say the plan meets the law/.test(t) && !/\bcompliant\b/i.test(t), 'Planning: the plan lists the ten items of Educ. Code 11.252(a) and never calls itself compliant');
  ok(await page.locator('main .pf-need').count() >= 3 && (await page.locator('main .pf-need').allTextContents()).every(x => /Source: /.test(x)), 'Planning: every finding in the needs assessment names its data source');
  await shot('planning-plan'); }
await page.goto(base + '/#/planning_funding/funding'); await settled();
ok(/Actual spending, encumbrances and balances stay in Business and Finance/.test(await page.textContent('main')) && await page.locator('main table').count() >= 3, 'Planning: Funding shows planned amounts and says actual spending is not connected');
await page.goto(base + '/#/planning_funding/progress'); await settled();
{ await page.locator('main [data-m]').first().click(); await page.waitForSelector('#dlg[open]');
  ok(/Measurements are added, never changed/.test(await page.locator('#dlg').innerText()), 'Planning: recording a measurement shows the baseline and target, and that measurements only grow');
  await page.keyboard.press('Escape'); }
await page.goto(base + '/#/planning_funding/plans?plan=demo'); await settled();
{ const t = await page.textContent('main');
  ok(/A change is a new version\./.test(t) && await page.locator('main #revise').count() === 1 && await page.locator('main #forward').count() === 1, 'Planning: the plan in force offers a new version and a copy to next year');
  ok(await page.locator('main [data-rev]').count() >= 1, 'Planning: an objective links to its filed review');
  await page.locator('main [data-rev]').first().click(); await page.waitForSelector('#dlg[open]');
  ok(/A filed review is not edited/.test(await page.locator('#dlg').innerText()) && /arithmetic, not a judgment/.test(await page.locator('#dlg').innerText()), 'Planning: a filed review shows its numbers and says the expected value is arithmetic');
  await page.keyboard.press('Escape'); }
await page.goto(base + '/#/planning_funding/reviews'); await settled();
{ const t = await page.textContent('main');
  ok(await page.locator('main .kpi').count() === 3 && /Neither sets dates: these are the district's own/.test(t), 'Planning: Reviews says the review dates are the district\'s choice, not the law\'s');
  ok(await page.locator('main [data-write]').count() >= 1 && await page.locator('main [data-read]').count() >= 1 && /Nothing is reassigned by the system/.test(t), 'Planning: open reviews can be written, filed ones read, and overdue work is shown, not reassigned');
  await page.locator('main [data-write]').first().click(); await page.waitForSelector('#dlg[open]');
  ok(/records the latest measurement on file as its actual value/.test(await page.locator('#dlg').innerText()) && await page.locator('#dlg #pfrevdraft').count() === 1, 'Planning: writing a review shows the measurement on file and offers a draft before filing');
  await shot('planning-review'); await page.keyboard.press('Escape'); }
await page.goto(base + '/#/planning_funding/committees?committee=demo'); await settled();
{ const t = await page.textContent('main');
  ok(await page.locator('main .checks li').count() === 8 && /It does not say the committee meets the law, and it blocks nothing/.test(t), 'Planning: a committee shows eight checks beside the statute and says they are a reading aid');
  ok(await page.locator('main .checks li.warn').count() >= 1 && /11\.251\(c\)\(4\)/.test(t), 'Planning: a community member whose residence is not recorded is something to confirm, with its subsection');
  ok(/No address, phone or email is kept here/.test(t) && await page.locator('main [data-minutes]').count() === 2 && await page.locator('main [data-record]').count() === 1, 'Planning: held meetings open their minutes, a planned one can be recorded, and no contact details are kept');
  await page.locator('main [data-record]').first().click(); await page.waitForSelector('#dlg[open]');
  ok(await page.locator('#dlg input[name=p]').count() >= 10 && /Approved the staff development portions/.test(await page.locator('#dlg').innerHTML()), 'Planning: recording a meeting takes attendance and what the committee did about its plan');
  await shot('planning-committee'); await page.keyboard.press('Escape'); }
// Grants and compliance: the requirement is the record; accepted is not compliant; guidance is not law
await page.goto(base + '/#/planning_funding/compliance'); await settled();
{ const t = await page.textContent('main');
  ok(await page.locator('main .kpi').count() === 6 && await page.locator('main .kpi a').count() === 6 && /Sample data/.test(t), 'Grants: every number on the compliance strip opens its records, and the demo is labelled as sample data');
  ok(/That is administrative completion\. Whether the district met the law is for the agency or an auditor to decide/.test(t) && !/\bcompliant\b/i.test(t), 'Grants: the dashboard says what accepted means and never says compliant');
  ok(await page.locator('main .pf-meter').count() >= 3 && /Riverbend/.test(t), 'Grants: progress is shown by grant and by campus'); }
await page.goto(base + '/#/planning_funding/grants?grant=demo'); await settled();
{ const t = await page.textContent('main');
  ok(/^Title I, Part A/.test(await page.textContent('main h1')) && await page.locator('main .card').count() >= 8 && /Parent and Family Engagement/.test(t), 'Grants: a grant lists its requirements by area');
  ok(/Business and Finance has not set this award up, or this record is not linked to it yet/.test(t) && /as entered/.test(t) && await page.locator('main #linkaward').count() === 1, 'Grants: a record with no award says so, and offers to link the one Business and Finance has');
  await page.locator('main #linkaward').click(); await page.waitForSelector('#dlg[open]');
  ok(await page.locator('#dlg select[name=grant_ref] option').count() >= 2, 'Grants: linking chooses an award from a list; no id is typed');
  await page.keyboard.press('Escape');
  ok(await page.locator('main #files').count() === 1, 'Grants: the office can take the list and its files in one download');
  ok(await page.locator('main #tmpl').count() === 1 && await page.locator('main #pack').count() === 1, 'Grants: the office can turn on a template and open the audit package');
  await page.locator('main #tmpl').click(); await page.waitForSelector('#dlg[open]');
  ok(/agency's guidance, not the statute/.test(await page.locator('#dlg').innerText()) && await page.locator('#dlg input[name=u]').count() >= 2, 'Grants: a template says it is guidance and asks which campuses the grant serves');
  await page.keyboard.press('Escape');
  await page.locator('main #pack').click(); await page.waitForSelector('#dlg[open]');
  ok(/It is not a finding of compliance/.test(await page.locator('#dlg').innerText()) && /SHA-256 [0-9a-f]{64}/.test(await page.locator('#dlg').innerText()) && /are outstanding/.test(await page.locator('#dlg').innerText()),
     'Grants: the audit package lists files with their fingerprints and what is outstanding, and is not a finding');
  await shot('planning-grant'); await page.keyboard.press('Escape'); }
await page.goto(base + '/#/planning_funding/grants'); await settled();
ok(await page.locator('main [data-start]').count() >= 1 && /Awards with no grant record yet/.test(await page.textContent('main')), 'Grants: an award Business and Finance recorded is offered as a grant record, filled in');
// A plan on paper and in public
await page.goto(base + '/#/planning_funding/plans?plan=demo&paper=1'); await settled();
{ const t = await page.textContent('main');
  ok(await page.locator('main .paper h2').count() >= 3 && await page.locator('main #ppprint').count() === 1 && /Fingerprint/.test(t) && !/\bcompliant\b/i.test(t), 'Planning: an approved plan has a page to print or save as a PDF');
  await shot('planning-paper'); }
await page.goto(base + '/#/planning_funding/plans?plan=demo'); await settled();
ok(await page.locator('main #unpublish').count() === 1 && /On the district's public page/.test(await page.textContent('main')), 'Planning: a plan in public says where it is, and can be taken off');
await page.goto(base + '/#/planning_funding/evidence?requirement=demo'); await settled();
{ const t = await page.textContent('main');
  ok(/Agency guidance/.test(t) && /It is not the statute/.test(t) && /20 U\.S\.C\. 6318/.test(t) && /Where the guide and the statute differ/.test(t), 'Grants: a requirement shows it comes from guidance, the statute it cites, and where the two differ');
  ok(/Returned/.test(t) && /Resubmitted/.test(t) && /nothing filed is removed/.test(t) && /Do not name a student/.test(t), 'Grants: a requirement keeps its whole history, and files are only ever added');
  await shot('planning-requirement'); }
await page.goto(base + '/#/planning_funding/requirement-library'); await settled();
ok(await page.locator('main .pf-law').count() === 36 && /A district cannot change them/.test(await page.textContent('main')) && /Not read, so nothing is built on them/.test(await page.textContent('main')), 'Grants: the library lists the guide\'s 36 items with their sources, and names what was not read');
await page.goto(base + '/#/planning_funding/what-the-law-asks'); await settled();
{ const t = await page.textContent('main');
  ok(await page.locator('main .pf-law').count() === 20 && await page.locator('main a[href*="statutes.capitol.texas.gov"]').count() === 3, 'Planning: what the law asks lists twenty items, with the three statute sections linked to the State\'s page');
  ok(/not legal advice/.test(t) && /Agency guidance/.test(t) && /Guidance, not law/.test(t), 'Planning: guidance is labelled as guidance, and the screen says no attorney has reviewed the readings'); }

// Transportation: who rides which run; a home and stop open one rider at a time, with a reason; the rules as read, never a verdict
await page.goto(base + '/#/transportation/overview'); await settled();
{ const t = await page.textContent('main');
  ok(/Sample data/.test(await page.textContent('main .pagehead')) && await page.locator('main .kpi').count() === 10 && await page.locator('main .kpi a').count() === 10,
     'Transportation: the overview is labelled as sample data, and every number on the strip opens its records');
  ok(/more riders assigned than the vehicle has seats/.test(t) && /545\.426/.test(t) && /nothing here decides state funding/.test(t),
     'Transportation: a run over its seats is a warning beside what the statute says, and the overview says what is not built'); }
await page.goto(base + '/#/transportation/riders'); await settled();
{ const t = await page.textContent('main');
  ok(await page.locator('main table tbody tr').count() >= 10 && await page.locator('main [data-reveal]').count() >= 10 && !/Sample (Oak|Creek|Prairie|Depot|Orchard|Quarry|Ridge)/.test(t) && !/\b31\.0\d{4}\b/.test(t),
     'Transportation: the riders list shows names and runs, and no home, stop or point');
  ok(/Pause and confirm/.test(t) && /A Manager or above confirms it/.test(t) && !/\b(compliant|eligible for funding)\b/i.test(t), 'Transportation: a category waits for a person to confirm it, and the list never says a rider counts for funding');
  await page.locator('main [data-reveal]').first().click(); await page.waitForSelector('#dlg[open]');
  ok(/Why are you opening it\?/.test(await page.locator('#dlg').innerText()) && /restricted/.test(await page.locator('#dlg').innerText()), 'Transportation: opening a rider\'s home and stop asks for a reason first');
  await page.locator('#dlg textarea').fill('Checking the stop for a parent phone call'); await page.locator('#dlgform button.primary').click();
  await page.waitForSelector('#dlg #trclose');
  ok(/This opening is on record/.test(await page.locator('#dlg').innerText()) && (await page.evaluate(() => window.__calls)).some(c => c.fn === 'tr_rider_reveal' && /parent phone call/.test(c.params.p_reason)),
     'Transportation: the reason goes to the server with the opening, and the screen says it is on record');
  // the home point is drawn on a small map only here, after the opening is on record; where no map can be drawn the dialog says so
  await page.waitForFunction(() => document.querySelector('#dlg #trhomemap canvas') || !document.querySelector('#dlg #trhomemap'), null, { timeout: 20000 }).catch(() => {});
  ok(await page.locator('#dlg #trhomemap canvas').count() === 1 || /without it/.test(await page.textContent('#dlg #trhomenote')),
     'Transportation: the opened rider\'s home point is on a small map, or the dialog says the map could not be drawn');
  await shot('transportation-rider'); await page.locator('#dlg #trclose').click(); }
// The check card (phase 4): what the record shows beside what was read, an estimate labelled as one, no point, and never a verdict.
{ await page.locator('main [data-check]').first().click(); await page.waitForSelector('#dlg #trclose');
  const d = await page.locator('#dlg').innerText();
  ok(await page.locator('#dlg .checks li').count() >= 6 && /Built-in estimate/.test(d) && /never enough to confirm/.test(d) && /does not decide anything/.test(d),
     'Transportation: a rider\'s check card lists its checks and shows the estimate as an estimate that decides nothing');
  ok(!/qualif|eligible for funding|compliant/i.test(d) && !/-9[67]\.\d{2}/.test(d) && (await calls('tr_eligibility_check')).some(c => c.params.p_rider),
     'Transportation: the card never says a rider qualifies and carries no point');
  await shot('transportation-check');
  await page.locator('#dlg #trrec').click(); await page.waitForSelector('#dlg[open] #dlgform');
  ok(await page.locator('#dlgform [name=area] option').count() >= 2 && !/routing engine/i.test(await page.locator('#dlgform [name=how]').innerText()),
     'Transportation: recording offers the areas in the board\'s policy, and a routing engine\'s answer cannot be typed');
  await page.locator('#dlgform [name=how]').selectOption('Built-in estimate'); await page.locator('#dlgform [name=distance]').fill('3'); await page.locator('#dlgform button.primary').click();
  await page.waitForFunction(() => window.__calls.some(c => c.fn === 'tr_record_eligibility')); await settled();
  ok((await calls('tr_record_eligibility')).some(c => c.params.p_measured_how === 'Built-in estimate' && c.params.p_distance === null),
     'Transportation: with the built-in estimate no typed distance goes to the server, which works it out itself'); }
await page.goto(base + '/#/transportation/stops-and-routes'); await settled();
{ const t = await page.textContent('main');
  ok(/Route 1, Riverbend north/.test(t) && /drawn on the Map/.test(t) && await page.locator('main [data-board]').count() >= 4, 'Transportation: routes list their runs, each run opens who boards, and the screen points to the map');
  await shot('transportation-routes'); }
// Scenarios (phase 5): a tab of this screen. The sample scenario is in its dry run; one changed run has not been driven,
// so the check card stops the publish and offers no Publish button. Nothing is published by looking.
{ await page.click('main .tabs button[data-tab="Scenarios"]'); await page.waitForSelector('main [data-sopen]');
  ok(/Ease the Riverbend north run/.test(await page.textContent('main')), 'Transportation: the Scenarios tab lists the scenarios, kept apart from what is in force');
  await page.click('main [data-sopen] >> nth=0'); await page.waitForSelector('main #scnback');
  const t = await page.textContent('main');
  ok(/Beside what is in force/.test(t) && /not road miles/.test(t) && /Not driven yet/.test(t) && /Works/.test(t) && /Riders moved/.test(t),
     'Transportation: an open scenario stands beside what is in force, labels its miles an estimate, and shows which changed runs a driver has driven');
  const { TRANSPORTATION: TR } = await import(new URL('./transportation-fixtures.js', import.meta.url));
  ok(TR.tr_riders.riders.length > 0 && !TR.tr_riders.riders.some(r => t.includes(r.name)), 'Transportation: a scenario shows how many board at a stop and names no rider');
  ok(/Road routing/.test(t) && /points and counts/.test(t) && /No routing worker yet/.test(t) && (await calls('tr_create_worker_enrollment')).length === 0,
     'Transportation: an open scenario shows road routing, says a job holds points and counts, and with no worker in the demo creates no setup code by looking');
  await shot('transportation-scenario');
  await page.click('main [data-scheck] >> nth=0'); await page.waitForSelector('#dlg[open]');
  const d = await page.textContent('#dlg');
  ok(/stops the publish/.test(d) && await page.locator('#dlg #scnpublish').count() === 0, 'Transportation: the check card stops a publish while a changed run has not been driven, and offers no Publish');
  ok((await calls('tr_publish')).length === 0, 'Transportation: opening a check card publishes nothing');
  await shot('transportation-publish-check');
  await page.click('#dlg .x'); await page.click('main #scnback'); await page.waitForSelector('main [data-sopen]');
  await page.click('main .tabs button[data-tab="In force"]'); await settled(); }
// The map (phase 3): stops and runs, no rider; a stop moves by dragging or by typing, every move is kept and can be undone;
// and with no district map file the screen asks nothing of any other site.
{ const outside = [], watch = r => { const u = r.url(); if (!u.startsWith(base) && !/^(data|blob):/.test(u) && !/fonts\.g/.test(u)) outside.push(u); };
  page.on('request', watch);
  await page.goto(base + '/#/transportation/map'); await settled();
  const t = await page.textContent('main');
  ok(/No rider is on this map/.test(t) && /not the road the bus takes/.test(t) && await page.locator('main [data-show]').count() === 9 && !/\b30\.95\d{2}\b/.test(t),
     'Transportation: the map screen lists every stop beside the map, says its lines are not the road, and carries no rider\'s point');
  ok(/Moved Sample Ridge Court/.test(t) && /Sam Whitfield/.test(t) && await page.locator('main [data-undo]').count() >= 1, 'Transportation: recent changes name who moved what, and the newest can be undone');
  await page.waitForFunction(() => document.querySelector('#trmap canvas') || !document.querySelector('#trmap'), null, { timeout: 20000 }).catch(() => {});
  const drawn = await page.locator('#trmap canvas').count() === 1;
  ok(drawn || /without it/.test(await page.textContent('#trmapnote')), `Transportation: the map draws, or the screen says it could not and carries on (${drawn ? 'drawn' : 'not drawn here'})`);
  if (drawn) { await page.waitForTimeout(1500);
    ok((await page.textContent('#trmapnote')).trim() === '', `Transportation: the drawn map reports no problem (${(await page.textContent('#trmapnote')).trim() || 'none'})`); }
  await page.locator('main [data-show]').first().click();
  ok(/Sample Creek Road at Mill/.test(await page.textContent('#trstop')) && await page.locator('#trstop #trtype').count() === 1, 'Transportation: picking a stop in the list shows it, with a way to move it by typing');
  if (drawn) { await page.locator('#trstop #trmove').click();
    ok(await page.locator('#trmap .maplibregl-marker').count() === 1 && /Drag the pin/.test(await page.textContent('#trstop')), 'Transportation: moving a stop on the map puts one pin down to drag, and nothing is saved yet');
    ok((await calls('tr_move_stop')).length === 0, 'Transportation: a pin on the map is not a move until the person saves it');
    await shot('transportation-map');
    await page.locator('#trstop #trcancel').click();
    ok(await page.locator('#trmap .maplibregl-marker').count() === 0, 'Transportation: cancelling takes the pin away'); }
  await page.locator('#trstop #trtype').click(); await page.waitForSelector('#dlg[open] #dlgform');
  await page.locator('#dlgform [name=lat]').fill('30.9712'); await page.locator('#dlgform [name=lng]').fill('-96.9588'); await page.locator('#dlgform button.primary').click();
  await page.waitForFunction(() => window.__calls.some(c => c.fn === 'tr_move_stop')); await settled();
  ok((await calls('tr_move_stop')).some(c => c.params.p_lat === 30.9712 && c.params.p_lng === -96.9588 && c.params.p_stop), 'Transportation: a move typed as a point goes to the server as numbers, for that stop');
  await page.locator('main [data-undo]').first().click();
  await page.waitForFunction(() => window.__calls.some(c => c.fn === 'tr_undo')); await settled();
  ok((await calls('tr_undo')).some(c => c.params.p_version), 'Transportation: undo names the change to put back and goes to the server');
  // Hazardous areas and the campus points distance is measured to (phase 4).
  { const m = await page.textContent('main');
    ok(/Sample Depot Street crossing/.test(m) && /Confirmed, in use/.test(m) && /Hazardous traffic areas \(sample data\)/.test(m) && /confirmed by Lena Okafor/.test(m),
       'Transportation: the map screen lists the board\'s policy, who confirmed it, and its area as counting today');
    ok(await page.locator('main [data-camp]').count() === 3 && /Set by Transportation/.test(m) && /made up for the demo/.test(m), 'Transportation: each campus shows the point distance is measured to and where it came from');
    await page.locator('main #trarea').click(); await page.waitForSelector('#dlg[open] #dlgform');
    await page.locator('#dlgform [name=name]').fill('Sample Mill Lane curve'); await page.locator('#dlgform [name=conditions]').fill('No shoulder on a blind curve');
    await page.locator('#dlgform [name=corners]').fill('30.99, -97.01\n30.99, -97.00'); await page.locator('#dlgform button.primary').click();
    await page.waitForTimeout(300);
    ok((await calls('tr_save_hazard_area')).length === 0 && await page.locator('#dlg[open] #dlgform').count() === 1, 'Transportation: an area with two corners is not sent, and the form stays open to fix');
    await page.locator('#dlgform [name=corners]').fill('30.99, -97.01\n30.99, -97.00\n31.00, -97.00'); await page.locator('#dlgform button.primary').click();
    await page.waitForFunction(() => window.__calls.some(c => c.fn === 'tr_save_hazard_area')); await settled();
    ok((await calls('tr_save_hazard_area')).some(c => Array.isArray(c.params.p_shape) && c.params.p_shape.length === 3 && c.params.p_shape[0][0] === 30.99 && c.params.p_shape[0][1] === -97.01 && c.params.p_policy),
       'Transportation: an area goes to the server as its corners, latitude first, under the policy that names it'); }
  await page.waitForTimeout(500); page.off('request', watch);
  ok(outside.length === 0, `Transportation: with no district map file the map screen asks nothing of any other site (${outside.slice(0, 3).join(', ') || 'none'})`); }
// The live buses (phase 6): every run of the morning with its state, a run's stops one run at a time, and no rider.
await page.goto(base + '/#/transportation/map'); await settled();
await page.locator('main .tabs button[data-tab="Live buses"]').click(); await page.waitForSelector('#trlivebox table');
{ const t = await page.textContent('#trlivebox');
  ok(/simulated/.test(t) && /not real/.test(t) && /Founders north, morning/.test(t) && !/Sample Quarry Road/.test(t) && !/Maria|Rivera/.test(t),
     'Transportation: the live buses tab says the buses are simulated, lists each run of the morning, and names no stop and no rider');
  ok((await calls('tr_simulate_now')).length >= 1, 'Transportation: opening the live buses tab moves the simulated buses up to now');
  await page.locator('#trlivebox [data-actual]').first().click(); await page.waitForSelector('#dlg[open]');
  ok(/Sample Quarry Road at Farm Road 7/.test(await page.textContent('#dlg')) && /6:40 AM/.test(await page.textContent('#dlg')), 'Transportation: planned and actual opens one run, with each stop\'s planned time');
  await shot('transportation-live');
  await page.locator('#dlg .x').first().click().catch(() => {});
  await page.locator('main .tabs button[data-tab="Map"]').click(); await settled(); }
await page.goto(base + '/#/transportation/settings'); await settled();
{ const t = await page.textContent('main');
  ok(/Transportation settings/.test(t) && /Map background/.test(t) && /Address of the district map file/.test(t) && !/competitive procurement/.test(t),
     'Transportation › Settings shows the map background and the map file, and no other stack\'s settings'); }
await page.goto(base + '/#/transportation/fleet'); await settled();
ok(/Not recorded/.test(await page.textContent('main')) && await page.locator('main [data-vehicle]').count() >= 5, 'Transportation: a vehicle with no answer on three-point belts says Not recorded, never a guess');
await page.goto(base + '/#/transportation/what-the-rules-ask'); await settled();
{ const t = await page.textContent('main');
  ok(/never says the district meets a rule/.test(t) && !/\bcompliant\b/i.test(t) && /could not be read/.test(t), 'Transportation: what the rules ask shows what was read and what could not be, and never calls the district compliant'); }

// Energy: the command center is a ranked list, labelled as sample data, and each item opens its evidence
await page.goto(base + '/#/energy/command-center'); await settled();
{ const scores = (await page.locator('main .excscore').allTextContents()).map(Number);
  ok(scores.length >= 4 && scores.every((v, i) => i === 0 || scores[i - 1] >= v), 'Energy: the command center lists what needs attention, highest priority first');
  ok(/Sample data/.test(await page.textContent('main .pagehead')) && await page.locator('main .exc .pill:text-is("Sample data")').count() === scores.length, 'Energy: simulated data is labelled as sample data, on the page and on every item');
  ok((await page.locator('main .exc').allTextContents()).filter(t => /\$/.test(t)).every(t => /\(estimate\)| billed/.test(t)), 'Energy: every dollar figure on an item says whether it is an estimate or was billed');
  ok(await page.locator('main .tiles .tile').count() === 6 && await page.locator('main .kpi a').count() >= 6, 'Energy: one tile per campus, and every number on the strip opens its records');
  await page.locator('main .exc', { hasText: 'Overnight electricity' }).first().locator('[data-ev]').click();
  await page.waitForSelector('#dlg svg path');
  ok(/Likely cause/.test(await page.locator('#dlg').innerText()) && /nothing is changed at the building/.test(await page.locator('#dlg').innerText()), 'Energy: the evidence shows the load chart, the likely cause, and that nothing is controlled from here');
  if (process.env.SHOTS) await page.screenshot({ path: process.env.SHOTS + '/energy-evidence.png' });
  await page.click('#dlg .x'); }
await page.goto(base + '/#/energy/accounts-and-meters'); await settled();
ok(/A real district never does/.test(await page.textContent('main')) && /Simulated, demo only/i.test(await page.textContent('main')), 'Energy: Accounts and meters counts real numbers apart from simulated ones, and says a real district never shows those (0373)');
await page.goto(base + '/#/energy/bills'); await settled();
{ const t = await page.textContent('main');
  ok(/Nothing is paid from here/.test(t) && await page.locator('main #intake tbody tr').count() === 1 && await page.locator('main #expected .pill.bad').count() === 4, 'Energy: Bills shows the document waiting to be keyed and the four bills that have not come');
  ok(await page.locator('main [data-find]').count() >= 1 && await page.locator('main [data-pay]').count() >= 1, 'Energy: a checked bill shows its findings, and a clean one can be sent for payment by a person');
  await page.click('main [data-pay]');
  ok(/Someone else approves it there/.test(await page.locator('#dlg').innerText()), 'Energy: sending for payment says it files a requisition someone else approves');
  await page.click('#dlgcancel'); }
await page.goto(base + '/#/energy/equipment'); await settled();
{ const t = await page.textContent('main');
  ok(/Read only/.test(t) && /can change a setpoint, a schedule or a switch/.test(t), 'Energy: Equipment says plainly that it is read only');
  ok(await page.locator('main #eq tbody tr').count() === 3 && await page.locator('main #un tbody tr').count() === 2 && await page.locator('main #conn .pill:text-is("Simulated")').count() === 1,
     'Energy: three pieces of equipment, two points waiting to be named, and the simulator connection marked simulated');
  ok(!(await page.locator('main button').allTextContents()).some(b => /set|write|override|command|turn (on|off)/i.test(b)), 'Energy: no button on the Equipment screen changes anything in a building'); }
await page.goto(base + '/#/energy/budget-and-forecast'); await settled();
{ const t = await page.textContent('main');
  ok(/A forecast, not a bill/.test(t) && /Likely between/.test(t) && await page.locator('main #bud tbody tr').count() === 6 && await page.locator('main #bud .pill.bad, main #bud .pill.warn').count() >= 1,
     'Energy: each building against its budget, and a forecast that carries its range and says it is a forecast');
  ok(/How it was worked out/.test(t) && /times how the last three bills compare/.test(t), 'Energy: every forecast shows how it was worked out'); }

// Governance: the command center, the agenda builder and the calendar
await page.goto(base + '/#/governance/command-center'); await settled();
{ const t = await page.textContent('main');
  ok(/Next meeting/.test(t) && /551\.043/.test(t) && await page.locator('main .govnext svg').count() === 1, 'Governance: the command center opens on the next meeting, its readiness and its posting deadline with the law behind it');
  ok(await page.locator('main .govattn').count() >= 10 && /Directive/.test(t) && /has no owner/.test(t) && /was due/.test(t), 'Governance: the attention list names the overdue report, the obligation nobody owns, and the items that are not ready');
  ok(/No record is on file for the closed section/.test(t) && await page.locator('main .govattn[href$="closed-sessions"]').count() >= 1 && await page.locator('main .kpi:has-text("Closed meetings, no record")').count() === 1, 'Governance: a closed section with no record is on the attention list and counted, with the law behind it');
  ok(await page.locator('main .govitem').count() === 5 && /Purchase REQ-1005/.test(t) && /Why it is here/.test(t) && /on no agenda/i.test(t), 'Governance: the pipeline holds four seeded purchasing items and one the handler proposed from the demo\'s own $52,000 requisition, each with why, on no agenda');
  ok(/not legal advice/i.test(t) && /Sample data/.test(t), 'Governance: it says it is not legal advice, and the demo is labelled sample data'); }
await page.goto(base + '/#/governance/agendas'); await settled();
{ const t = await page.textContent('main');
  ok(/Before this can be published/.test(t) && await page.locator('main #pub[disabled]').count() === 1, 'Governance: the agenda cannot be published while items are not ready, and it says which');
  ok(/Awaiting legal review/.test(t) && /Attach the supporting documents/.test(t) && /Name the funding source/.test(t), 'Governance: each item that is not ready says what it is missing');
  await page.click('main #pv');
  ok(/A draft\. It is not published/.test(await page.locator('#dlg').innerText()) && /Consent agenda/.test(await page.locator('#dlg').innerText()), 'Governance: the preview shows the agenda and says it is a draft');
  await page.click('#dlg .x'); }
await page.goto(base + '/#/governance/meetings'); await settled();
{ const t = await page.textContent('main');
  ok(/DRAFT/.test(t) && /not official minutes until the Board approves them/.test(t) && /Assembled from the record\. Nothing was added/.test(t), 'Governance: draft minutes say they are a draft, assembled from the record');
  ok(/Moved by Marcus Oyelaran \(demo\); seconded by Renata Solis \(demo\)/.test(t) && /Absent: Imani Delacroix/.test(t) && /No: Elena Whitfield/.test(t), 'Governance: the minutes name who moved, who seconded, who was absent and who voted no');
  ok(await page.locator('main [data-motion]').count() >= 1 && await page.locator('main #mr').count() === 1, 'Governance: a person records motions and sends the minutes for review'); }
await page.goto(base + '/#/governance/directives'); await settled();
{ const t = await page.textContent('main');
  ok(await page.locator('main table').first().locator('tbody tr').count() === 3 && /days late/.test(t) && await page.locator('main .pill:text-is("No owner")').count() === 1, 'Governance: three open directives, one late and one nobody owns');
  ok(/Table the routing software contract/.test(t) && /5 aye, 1 no/.test(t), 'Governance: the decisions list shows each motion and its vote'); }
await page.goto(base + '/#/governance/policies'); await settled();
{ const t = await page.textContent('main');
  ok(await page.locator('main table tbody tr').count() === 7 && /Section B/.test(t) && /Section G/.test(t) && /No text on file/.test(t) && /Revision: legal review/.test(t), 'Governance: seven policies by section, one with no text, one with a revision in legal review');
  ok(/An adopted text is never edited/.test(t) && await page.locator('main input[type=search]').count() === 1 && await page.locator('main #pf').count() === 1, 'Governance: the library says adopted text is not edited, and can be searched'); }
await page.goto(base + '/#/governance/policies?p=d9100000-0000-0000-0000-000000000001'); await settled();
{ const t = await page.textContent('main');
  ok(/Not adopted\./.test(t) && /The policy in force is the adopted text/.test(t) && await page.locator('main ins.govins').count() >= 1 && await page.locator('main del.govdel').count() >= 1, 'Governance: a proposed revision is shown against the adopted text and says it is not adopted');
  ok(await page.locator('main [data-legal]').count() === 1 && await page.locator('main #pr').count() === 0 && /does not make it binding/.test(t), 'Governance: a person records the legal review; a second revision cannot start; an origin is not binding');
  ok(/Filed as already adopted/.test(t) && /Version 1 in force/.test(t), 'Governance: the versions list says how each version came to be'); 
  await shot('governance-policy'); }
await page.goto(base + '/#/governance/recordings'); await settled();
{ const t = await page.textContent('main');
  ok(/not the official record/.test(t) && /No provider connected/.test(t) && /Closed-session material is never sent to a provider/.test(t) && await page.locator('main button:text-is("Transcribe")').count() === 0,
     'Governance: recordings say a transcript is not the official record, that no provider is connected, and offer no transcribe button');
  ok(/Online archive rule/.test(t) && /Applies/.test(t) && /seven days/.test(t) && /Online [A-Z][a-z]{2} \d/.test(t) && await page.locator('main a[href*="recordings?r="]').count() >= 1, 'Governance: the archive rule says it applies, and the held meeting shows the day its recording went online');
  ok(await page.locator('main input[type=search][name=q]').count() === 1 && await page.locator('main #nr').count() === 1, 'Governance: the captions can be searched, and a person files a recording'); }
await page.goto(base + '/#/governance/recordings?q=bond'); await settled();
{ const t = await page.textContent('main');
  ok(await page.locator('main .govhit').count() === 3 && await page.locator('main .govhit mark').count() >= 3 && /Item: Bond program update/.test(t), 'Governance: a search finds the three captions that say bond, each marked, with the agenda item it was said under');
  ok(await page.locator('main .govhit a[href*="&t="]').count() === 3 && /Closed sessions are not searched/.test(t) === false, 'Governance: each hit opens the recording at that moment'); }
await page.goto(base + '/#/governance/recordings?r=d9300000-0000-0000-0000-000000000001&t=4260'); await settled();
{ const t = await page.textContent('main');
  ok(await page.locator('main .govcue').count() === 24 && await page.locator('main .govcue.on').count() === 1 && /3 captions left out inside a closed session/.test(t), 'Governance: a transcript shows 24 captions, marks the one the link points at, and says 3 inside a closed session were left out');
  ok(await page.locator('main table tbody tr').count() === 6 && /1:30:00 to 1:55:00/.test(t) && /Closed session/.test(t), 'Governance: the timestamps show each item, each motion and the closed range');
  ok(/It is not the official record: the minutes, approved by the Board, are\./.test(t) && /Not the official record/.test(t), 'Governance: the transcript says again it is not the official record');
  ok(await page.locator('main #lc').count() === 1 && await page.locator('main #am').count() === 1 && await page.locator('main [data-fix]').count() === 24 && await page.locator('main [data-strike]').count() === 6, 'Governance: a person loads captions, adds timestamps, corrects a caption and strikes a mark');
  await page.fill('main #tf', 'tax rate');
  ok(await page.locator('main .govcue:visible').count() === 2 && /2 captions match/.test(await page.textContent('main')), 'Governance: the transcript can be filtered by words, and says how many captions match');
  await page.click('main #lc');
  ok(/read in your browser/.test(await page.locator('#dlg').innerText()) && await page.locator('#dlg #lgo[disabled]').count() === 1, 'Governance: loading a caption file reads it in the browser, and waits for a file with captions in it');
  await page.click('#dlg .x'); }
await page.goto(base + '/#/governance/closed-sessions'); await settled();
{ const t = await page.textContent('main');
  ok(await page.locator('main table').first().locator('tbody tr').count() === 3 && /Held under Tex\. Gov't Code 551\.074/.test(t) && await page.locator('main .pill:text-is("No record on file")').count() === 1 && await page.locator('main .pill:text-is("No record required")').count() === 1 && await page.locator('main .pill:text-is("Certified agenda")').count() === 1,
     'Governance: three closed sections: the attorney consultation needs no record, one has its certified agenda, one has none');
  ok(/never holds a closed-session recording or certified agenda/.test(t) && /question this screen does not answer: ask counsel/.test(t) && /551\.103/.test(t) && /551\.104/.test(t), 'Governance: closed sessions say K12 Stack holds only a fingerprint, leave who may see a record to counsel, and cite the law');
  ok(await page.locator('main [data-file]').count() === 3 && await page.locator('main [data-open]').count() === 1 && /Confirm the kept-until date with counsel/.test(t), 'Governance: a person files and changes records, opens one with a reason, and the log shows who looked and why');
  await page.click('main [data-open]');
  ok(/The reason is logged with your name/.test(await page.locator('#dlg').innerText()), 'Governance: opening a closed-session record asks for the reason first');
  await page.click('#dlg .x');
  await page.click('main [data-file] >> nth=2');
  ok(/Its fingerprint is worked out in your browser\. The file is not uploaded/.test(await page.locator('#dlg').innerText()) && /two years after the meeting/.test(await page.locator('#dlg').innerText()), 'Governance: filing a record works out the fingerprint in the browser and says the file is not uploaded');
  await page.click('#dlg .x');
  await shot('governance-closed-sessions'); }
// Board and Governance phase 5 (0171): packets, trustee questions, the training tracker and the public page.
await page.goto(base + '/#/governance/packets'); await settled();
{ const t = await page.textContent('main');
  ok(/Board packets/.test(await page.textContent('main h1')) && await page.locator('main .pill:text-is("Published")').count() === 1 && /counted, not named/.test(t) && /never in it/.test(t),
     'Governance: packets lists a published packet, says closed-session items are never in it, and that opening is counted, not named');
  ok(await page.locator('main [data-build]').count() === 1 && await page.locator('main [data-wd]').count() === 1 && await page.locator('main [data-pub]').count() === 0, 'Governance: a person builds a packet, withdraws a published one, and publishes only a draft');
  await page.click('main [data-build]');
  ok(/only from its open items/.test(await page.locator('#dlg').innerText()), 'Governance: building a packet says it comes from the published agenda and its open items');
  await page.click('#dlg .x');
  await page.click('main [data-wd]');
  ok(/Why it is withdrawn/.test(await page.locator('#dlg').innerText()), 'Governance: withdrawing a packet asks why');
  await page.click('#dlg .x');
  await page.click('main a:has-text("Version 1")'); await page.waitForSelector('main h1:has-text("Packet 1")'); await settled();
  ok(await page.locator('main table').first().locator('tbody tr').count() === 3 && /Fingerprint/.test(await page.textContent('main')) && /Sample packet|Built from agenda version/.test(await page.textContent('main')), 'Governance: a packet shows its items and its fingerprint');
  ok(await page.locator('main [data-paper]').count() === 1 && /Opened 3 times by trustees/.test(await page.textContent('main')) && /trustees see the title only/.test(await page.textContent('main')), 'Governance: a paper in the packet opens, with how many times it was opened and never by whom');
  await shot('governance-packets'); }
// 0362 to 0364: closed-session papers, grievances, records and legal holds, drawn from the answers the iPhone draws too
await page.goto(base + '/#/governance/closed-papers'); await settled();
ok(/counsel/.test(await page.textContent('main .govnote')) && await page.locator('main button:has-text("File a paper")').count() === 1, 'Governance: closed-session papers say who may see one is for counsel, and take a paper for a closed item');
await page.goto(base + '/#/governance/grievances'); await settled();
{ ok(/No one a grievance names can hear it/.test(await page.textContent('main')), 'Governance: grievances say no one a grievance names hears it');
  await page.click('main button:has-text("Enter one filed on paper")');
  ok(await page.locator('#dlg label:has-text("What they ask for")').count() === 1, 'Governance: a paper grievance is typed in');
  await page.click('#dlg .x'); }
await page.goto(base + '/#/governance/records'); await settled();
{ await page.click('main .kpi a >> nth=0'); await page.waitForFunction(() => /Being on this list/.test(document.querySelector('main').textContent)); await settled();
  ok(/Being on this list is not permission/.test(await page.textContent('main')), 'Governance: the due list says being due is not permission');
  await page.click('main button:has-text("Ask to destroy these") >> nth=0');
  await page.selectOption('#govstep [name=cat]', 'routine_administrative');
  await page.click('#govstep .primary'); await page.waitForFunction(() => window.__calls.some(c => c.fn === 'request_destruction'));
  const sent = (await calls('request_destruction'))[0].params;
  ok(sent.p_items.length >= 1 && sent.p_items.every(x => x.table && x.id) && !!sent.p_reason, 'Governance: asking to destroy records names each record and why'); }
await page.goto(base + '/#/governance/legal-holds'); await settled();
ok(/can't be destroyed by anyone/.test(await page.textContent('main')), 'Governance: legal holds say a hold stops everyone');
await page.goto(base + '/#/governance/limits-to-confirm'); await settled();
{ ok(/counts nothing until someone other than the person who entered it confirms it/.test(await page.textContent('main')), 'Governance: limits to confirm says a limit counts nothing until someone else confirms it');
  await page.click('main button:has-text("Confirm") >> nth=0');
  ok(/Read it at its source first/.test(await page.textContent('#dlg')), 'Governance: confirming a limit asks counsel to read it first');
  await page.click('#govstep .primary'); await page.waitForFunction(() => window.__calls.some(c => c.fn === 'decide_student_limit' && c.params.p_decision === 'Confirmed')); }
await page.goto(base + '/#/governance/trustee-questions'); await settled();
{ const t = await page.textContent('main');
  ok(await page.locator('main table tbody tr').count() === 2 && await page.locator('main [data-ans]').count() === 1 && /goes to every trustee|every trustee/.test(t), 'Governance: trustee questions lists a waiting question and an answered one, and says every trustee sees the answer');
  await page.click('main [data-ans]');
  ok(/Every trustee will see it/.test(await page.locator('#dlg').innerText()), 'Governance: answering a question says every trustee will see it');
  await page.click('#dlg .x'); }
await page.goto(base + '/#/governance/training'); await settled();
{ const t = await page.textContent('main');
  ok(/Open meetings training for trustees/.test(t) && /UNVERIFIED — LEGAL REVIEW REQUIRED/.test(t) && /551\.005|statutes\.capitol/.test(await page.innerHTML('main')), 'Governance: training names the law it counts and says the Education Code training was not read');
  ok(await page.locator('main table').first().locator('tbody tr').count() === 7 && await page.locator('main [data-rec]').count() === 7 && await page.locator('main .pill:text-is("Overdue")').count() === 2, 'Governance: seven trustees, each with a way to record training, two with something overdue');
  await page.click('main [data-rec] >> nth=0');
  ok(/Date completed/.test(await page.locator('#dlg').innerText()), 'Governance: recording training asks for the date, the hours and the provider');
  await page.click('#dlg .x');
  await page.click('main [data-acc] >> nth=0');
  ok(/90 days for the open meetings course count from this date/.test(await page.locator('#dlg').innerText()), 'Governance: the oath date is what the 90 days count from');
  await page.click('#dlg .x');
  await shot('governance-training'); }
await page.goto(base + '/#/governance/public-page'); await settled();
{ const t = await page.textContent('main');
  ok(await page.locator('main .pill:text-is("On the K12 Stack page")').count() === 1 && await page.locator('main a[href="#/d/demo/board"]').count() === 1 && await page.locator('main a[href="#/d/demo/trustee"]').count() === 1, 'Governance: the public page says where it lives and links the public page and the trustee portal');
  ok(/never see/.test(t) && /closed-session item/.test(t) && /Not approved yet/.test(t), 'Governance: it says what visitors never see, and the preview shows minutes as not approved yet');
  await shot('governance-public-page'); }
// Board and Governance phase 6 (0172): changes in law, impact assessments and the policy audit.
await page.goto(base + '/#/governance/law-changes'); await settled();
{ const t = await page.textContent('main');
  ok(/Changes in law/.test(await page.textContent('main h1')) && /Nothing here watches the internet/.test(t) && await page.locator('main table').first().locator('tbody tr').count() === 3,
     'Governance: changes in law lists three recorded changes and says nothing watches the internet');
  ok(/Not law\. It may change or fail\./.test(t) && /An association's suggestion\. Not law\./.test(t) && await page.locator('main .pill:text-is("Not official: a suggestion, not law")').count() === 1,
     'Governance: a proposed bill and a model policy update are labelled as not law, and the association is listed as not official');
  ok(await page.locator('main table').nth(1).locator('tbody tr').count() === 9 && await page.locator('main table').nth(1).locator('a[rel~=noopener]').count() === 9, 'Governance: nine named sources, each a link');
  await page.click('#new');
  ok(/not what a newsletter or a website says/.test(await page.locator('#dlg').innerText()) && /Day you read it/.test(await page.locator('#dlg').innerText()), 'Governance: recording a change asks where and when it was read at the source');
  await page.click('#dlg .x');
  await page.click('main a:has-text("SB 0000 (sample)")'); await page.waitForSelector('main h1:has-text("SB 0000")'); await settled();
  const c = await page.textContent('main');
  ok(/K12 Stack does not say what it requires/.test(c) && /Verified at the source by/.test(c) && /With legal review/.test(c) && await page.locator('main .pill:text-is("Matched on words")').count() === 2,
     'Governance: a verified change shows who verified it, its assessment with legal review, and the policies matched on words');
  ok(await page.locator('#reviewed').count() === 1 && await page.locator('#edit').count() === 0 && await page.locator('#cal').count() === 0, 'Governance: someone other than the author can record the legal review; a verified record has no edit; no calendar entry before review');
  await page.click('#reviewed');
  ok(/records the review; it does not perform one/.test(await page.locator('#dlg').innerText()), 'Governance: recording a legal review says the system does not perform one');
  await page.click('#dlg .x');
  await shot('governance-law-change'); }
await page.goto(base + '/#/governance/policy-audit'); await settled();
{ const t = await page.textContent('main');
  ok(/Policy audit/.test(await page.textContent('main h1')) && /word search/.test(t) && /does not mean a policy is lawful/.test(t) && await page.locator('main .pill:text-is("Possible")').count() === 2,
     'Governance: the policy audit says it is a word search, that finding nothing proves nothing, and lists two possible findings');
  ok(/Matched on the words “budgeted purchases”/.test(t) && await page.locator('main [data-answer]').count() === 2 && await page.locator('main [data-legal]').count() === 2, 'Governance: each finding quotes the passage and the words matched, and waits for a person');
  await page.click('main [data-answer] >> nth=0');
  ok(/records the answer; it does not give one/.test(await page.locator('#dlg').innerText()), 'Governance: recording counsel\'s answer says the system does not give one');
  await page.click('#dlg .x');
  await shot('governance-policy-audit'); }
// Board and Governance phase 7 (0173): the Chief of Staff workspace, the briefing before a meeting, and packet checks.
await page.goto(base + '/#/governance/workspace'); await settled();
{ const t = await page.textContent('main');
  ok(/Workspace/.test(await page.textContent('main h1')) && /No model wrote any of it/.test(t) && /not a prediction/.test(t), 'Governance: the workspace says it is assembled from records, by no model, and predicts nothing');
  ok(await page.locator('main .govitem details').count() === 8 && await page.locator('main .govitem .pill.bad:text-is("High")').count() === 2 && (await page.locator('main .govitem details').first().innerHTML()).includes('Rule:'),
     'Governance: eight risks on the radar, two high, each opening to the records and the rule behind it');
  ok(/The next meeting/.test(t) && /Dates in the next two weeks/.test(t) && /Since this time yesterday/.test(t) && /Departments that still owe something/.test(t) && /Work already scheduled/.test(t),
     'Governance: the morning briefing has the next meeting, the dates, what changed, the departments and the scheduled work');
  ok(await page.locator('main [data-pr]').count() === 3 && await page.locator('#npr').count() === 1, 'Governance: three priorities, each changeable, and a way to add one');
  await page.click('#npr');
  ok(/Strategic plan commitment/.test(await page.locator('#dlg').innerHTML()) && /Board meeting it is headed for/.test(await page.locator('#dlg').innerText()), 'Governance: a priority has a kind, an owner, a date and the meeting it is headed for');
  await page.click('#dlg .x');
  await shot('governance-workspace'); }
await page.goto(base + '/#/governance/meeting-briefing'); await settled();
{ const t = await page.textContent('main');
  ok(/^Briefing: /.test(await page.textContent('main h1')) && /counted, never described here/.test(t) && /Decisions expected/.test(t) && await page.locator('#pick option').count() === 2,
     'Governance: the meeting briefing opens on the next meeting, counts closed items without describing them, and can switch meetings');
  ok(/Nothing here guesses what anyone will ask or how anyone will vote/.test(t) && /Each line is a fixed rule and a fact from the record/.test(t), 'Governance: it says the questions are the ones asked, and that each flag is a rule and a fact');
  await shot('governance-meeting-briefing'); }
await page.goto(base + '/#/governance/packets'); await settled();
await page.click('main a:has-text("Version 1")'); await page.waitForSelector('main h1:has-text("Packet 1")'); await settled();
ok(/Checks: 5 of 7 pass/.test(await page.textContent('main')) && /A person decides whether to publish/.test(await page.textContent('main')) && await page.locator('main .pill:text-is("Look again")').count() === 2,
   'Governance: a packet shows its seven checks, the two to look at again, and says a person decides');
await page.goto(base + '/#/governance/calendar'); await settled();
{ const t = await page.textContent('main');
  ok(/Requirements register/.test(t) && await page.locator('main .pill:text-is("Verified")').count() === 14 && await page.locator('main a[href*="statutes.capitol.texas.gov"]').count() === 14,
     'Governance: fourteen verified requirements, each linked to its source');
  ok(await page.locator('main .pill:text-is("Needs legal review")').count() >= 12 && /three-business-day/.test(t), 'Governance: unread requirements say they need legal review; the calendar carries the district\'s obligations'); }

// Payroll: each of the Payroll Manager's steps has a screen, and the screen names where each tax and TRS rate comes from.
// The rows are made up here in the shape the server sends (stacks/payroll/tests/payroll_demo.test.sql walks the server).
await page.evaluate(async () => { const T = await (await fetch('/app/tests/snapshot.json')).json(); const pp = T.payroll_people;
  window.__extra = { payroll_rate_sources: [
      { id: 'IRS-15T-2026', kind: 'federal_withholding', covers: '2026', status: 'published', publisher: 'Internal Revenue Service', document: 'Publication 15-T (2026)',
        edition: null, url: 'https://www.irs.gov/pub/irs-prior/p15t--2026.pdf', where_in: 'Worksheet 1A', effective_from: '2026-01-01', effective_to: '2026-12-31',
        confirmed_by: 'IR-2025-103', checked: '2026-12-17', next_check: null, checker: 'Director of Payroll', note: null },
      { id: 'TRS-2027-28', kind: 'trs', covers: '2027-28', status: 'not_published', publisher: 'Teacher Retirement System of Texas', document: 'Contribution rates',
        edition: null, url: 'https://www.trs.texas.gov/employers/contribution-resources/rates', where_in: null, effective_from: null, effective_to: null,
        confirmed_by: null, checked: '2026-12-17', next_check: '2027-07-01', checker: 'Director of Payroll', note: null }],
    pay_adjustments: [{ id: 'adj-1', person: pp[0].person, amount: 150, note: 'Stipend missed on the last check', entered_by: pp[1].person, approved_by: null, status: 'Pending', paid_run: null }],
    paychecks: [{ id: 'PC-1001', run: 'PR-101', person: pp[0].person, gross: 5000, net: 4100, number: 20001, pay_date: '2026-12-31', status: 'Issued', void_reason: null, reissued_as: null },
                { id: 'PC-1002', run: 'PR-101', person: pp[1].person, gross: 4000, net: 3300, number: 20002, pay_date: '2026-12-31', status: 'Voided', void_reason: 'Wrong address', reissued_as: null }] }; });
await page.goto(base + '/#/business_office/payroll'); await settled();
{ const t = await page.innerText('main');
  ok(/Where the rates come from/.test(t) && /Internal Revenue Service/.test(t) && await page.locator('main a[href="https://www.irs.gov/pub/irs-prior/p15t--2026.pdf"]').count() === 1
     && /Not published yet/.test(t) && /Loaded/.test(t) && !/Practice figures/.test(t),
     'Payroll: each rate names its publisher and document, links to it, and a year not yet published says so');
  ok(/One-time adjustments/.test(t) && await page.locator('main [data-approve]').count() === 1, 'Payroll: an adjustment waiting for approval has its Approve button');
  await page.click('main [data-approve]'); await settled();
  ok((await calls('approve_pay_adjustment')).at(-1)?.params.p_id === 'adj-1', 'Payroll: approving sends that adjustment');
  await page.click('#adj'); await page.fill('#dlg [name=amount]', '75.50'); await page.fill('#dlg [name=note]', 'Uniform allowance'); await page.click('#dlg button.primary'); await settled();
  const a = (await calls('add_pay_adjustment')).at(-1)?.params;
  ok(a?.p_amount === 75.5 && a.p_note === 'Uniform allowance' && !!a.p_person, 'Payroll: an adjustment is entered for a person, with its amount and reason'); }
await page.goto(base + '/#/business_office/pay-runs'); await settled();
{ ok(/Paychecks/.test(await page.innerText('main')) && await page.locator('main [data-void]').count() === 1 && await page.locator('main [data-reissue]').count() === 1,
     'Pay runs: an issued paycheck can be voided, and a voided one reissued');
  await page.click('main [data-void]');
  ok(/MONEY/.test(await page.innerText('#dlg')) && /Not whoever released it/.test(await page.innerText('#dlg')), 'Pay runs: the void dialog says it moves money and who may not do it');
  await page.fill('#dlg [name=reason]', 'Printed with the wrong address'); await page.click('#dlg button.primary'); await settled();
  const v = (await calls('void_paycheck')).at(-1)?.params;
  ok(v?.p_paycheck === 'PC-1001' && v.p_reason === 'Printed with the wrong address', 'Pay runs: a void sends the paycheck and its reason');
  await page.click('main [data-reissue]'); await page.click('#dlg button.primary');
  await page.waitForFunction(() => /Pay run PR-101/.test(document.querySelector('#dlg')?.innerText || ''));
  ok((await calls('reissue_paycheck')).at(-1)?.params.p_paycheck === 'PC-1002', 'Pay runs: a reissue drafts a run for that paycheck and opens it');
  await page.click('#dlgcancel');
  await page.click('#totals'); await page.click('#dlg button.primary');
  await page.waitForFunction(() => /This is not a filing/.test(document.querySelector('#dlg')?.innerText || ''));
  ok(/Taxes and TRS withheld/.test(await page.innerText('#dlg')) && /Bank and tax files/.test(await page.innerText('#dlg')), 'Pay runs: period totals say they are not a filing, and where the files are');
  await page.keyboard.press('Escape'); }
await page.goto(base + '/#/business_office/payroll-setup'); await settled();
{ await page.click('main [data-person]');
  ok(await page.locator('#dlg .choices [data-opt]').count() === 6 && /Pay rates, hours and unpaid days come from HR/.test(await page.innerText('#dlg')), 'Payroll setup: one person opens with Payroll\'s six choices, and says pay is HR\'s to set');
  await page.click('#dlg [data-opt="0"]'); await settled();
  ok((await calls('set_trs_membership')).at(-1)?.params.p_member === true, 'Payroll setup: TRS membership is recorded');
  await page.click('main [data-person]'); await page.click('#dlg [data-opt="2"]');
  await page.fill('#dlg [name=percent]', '2.5'); await page.click('#dlg button.primary'); await settled();
  const d = (await calls('save_person_deduction')).at(-1)?.params;
  ok(d?.p_code === 'DENTAL' && d.p_amount === null && d.p_percent === 0.025 && !!d.p_starts, 'Payroll setup: a deduction is a fixed amount or a percent, sent as one of them');
  // With full numbers on (made up, in the demo), the choice opens what is on file; no screen shows more than the last four (0606)
  await page.click('main [data-person]'); await page.click('#dlg [data-opt="3"]'); await page.waitForSelector('#dlg [data-in="bank"]');
  { const t = await page.innerText('#dlg'); ok(/Social Security number/.test(t) && /ending \d{4}/.test(t) && !/\d{9}/.test(t.replace(/990000013/g, '')) && /can't verify it/.test(t), 'Payroll setup: full numbers show as their last four, and a second person verifies'); }
  await page.click('#dlg [data-in="bank"]'); await page.fill('#dlg [name=bank_name]', 'Demo Community Bank'); await page.fill('#dlg [name=routing]', '990000013'); await page.fill('#dlg [name=account]', '55000042'); await page.click('#dlg button.primary'); await settled();
  const n = (await calls('save_number_for')).at(-1)?.params;
  ok(n?.p_kind === 'bank' && n.p_side === 'person' && n.p_data.account === '55000042', 'Payroll setup: a bank account goes to the server to be sealed');
  await page.evaluate(() => { document.querySelector('#dlg').close(); window.__numbers = 'off'; });
  // With them off, as in every real district, Payroll keeps the bank's name and four digits as before
  await page.goto(base + '/#/business_office/payroll'); await settled(); await page.goto(base + '/#/business_office/payroll-setup'); await settled();
  await page.click('main [data-person]'); await page.click('#dlg [data-opt="3"]');
  await page.fill('#dlg [name=bank]', 'Demo Community Bank'); await page.fill('#dlg [name=last4]', '0042'); await page.click('#dlg button.primary'); await settled();
  const e = (await calls('enter_election_for')).at(-1)?.params;
  ok(e?.p_kind === 'deposit' && e.p_data.last4 === '0042' && Object.keys(e.p_data).length === 2, 'Payroll setup: a deposit election keeps the bank\'s name and four digits, nothing more');
  // A W-4 from a paper form, and a withholding order added and ended (0860, 0861)
  await page.click('main [data-person]'); await page.click('#dlg [data-opt="4"]'); await page.waitForSelector('#dlg [data-w4]');
  ok(/Head of household/.test(await page.innerText('#dlg')), 'Payroll setup: a person\'s W-4 shows what is on file');
  await page.click('#dlg [data-w4="paper"]'); await page.fill('#dlg [name=signed_on]', '2026-12-20'); await page.click('#dlg button.primary'); await settled();
  { const w = (await calls('file_w4')).at(-1)?.params; ok(w?.p_how === 'paper' && w.p_form.signed_on === '2026-12-20' && !('step4c_extra' in w.p_form), 'Payroll setup: a paper W-4 sends only what was written on it'); }
  await page.click('main [data-person]'); await page.click('#dlg [data-opt="5"]'); await page.waitForSelector('#dlg [data-kind]');
  ok(/DEMO-0117/.test(await page.innerText('#dlg')) && await page.locator('#dlg [data-kind]').count() === 5 && await page.locator('#dlg [data-end]').count() === 1, 'Payroll setup: a person\'s orders, with End and the five kinds to add');
  await page.click('#dlg [data-kind="support"]'); await page.fill('#dlg [name=payee]', 'Texas Child Support Disbursement Unit'); await page.fill('#dlg [name=amount]', '300'); await page.click('#dlg button.primary'); await page.waitForSelector('#dlg [data-kind]');
  { const o = (await calls('save_withholding_order')).at(-1)?.params.p; ok(o?.kind === 'support' && o.amount === '300' && !!o.person, 'Payroll setup: a support order goes in with its amount for each check'); }
  await page.keyboard.press('Escape');
  // What a code does (0863), and the old register beside our run (0864)
  await page.goto(base + '/#/business_office/payroll-setup'); await settled();
  ok(/Not checked by counsel or a CPA/.test(await page.innerText('main')), 'Payroll setup: starter answers are a draft, and say so');
  await page.click('main [data-flags="deduction|DENTAL"]'); await page.selectOption('#dlg [name=medicare]', 'true'); await page.click('#dlg button.primary'); await settled();
  ok((await calls('set_code_flags')).at(-1)?.params.p.medicare === 'true', 'Payroll setup: a code\'s Medicare answer is its own');
  await page.goto(base + '/#/business_office/payroll?compare=1'); await settled(); await page.waitForSelector('#cmprows table');
  { const t = await page.innerText('main'); ok(/Federal income tax/.test(t) && /\$1,082\.70/.test(t) && await page.locator('#sign').count() === 0, 'Payroll: the old register shows each line that differs, and can\'t be signed while one does'); } }
if (SHOTS) { await page.goto(base + '/#/business_office/payroll'); await settled(); await shot('payroll');
  await page.goto(base + '/#/business_office/pay-runs'); await settled(); await shot('pay-runs');
  await page.goto(base + '/#/business_office/payroll-setup'); await settled(); await shot('payroll-setup');
  await page.click('main [data-person]'); await page.screenshot({ path: join(SHOTS, 'payroll-person.png') }); await page.click('#dlgcancel'); }
await page.evaluate(() => { window.__extra = undefined; window.__numbers = undefined; });

// Files for the bank, Social Security and TRS (0607 to 0609): what each one comes to and who would be left out
await page.goto(base + '/#/business_office/bank-and-tax-files'); await settled(); await page.waitForSelector('main [data-bank]');
{ const file = async n => { await page.click(`main [data-tab]:text-is("${n}")`); await settled(); await page.waitForFunction(() => !document.querySelector('#files [aria-busy="true"]')); return page.innerText('main'); };
  ok(/K12 Stack never sends them/.test(await page.innerText('main')) && /number here is made up/.test(await page.innerText('main')), 'Bank and tax files: says the district uploads each file itself, and that the demo is made up');
  await page.evaluate(() => { window.__answers = { make_bank_file: { allowed: true, name: 'direct-deposit.ach', text: '101', lines: 12, total: 32197.44, left_out: [{ name: 'Demo Teacher', why: 'No verified bank account.' }] } }; });
  await page.click('main [data-bank]'); await page.waitForSelector('#dlg[open]');
  ok(/12 records/.test(await page.innerText('#dlg')) && /1 left out/.test(await page.innerText('#dlg')) && /No verified bank account/.test(await page.innerText('#dlg')), 'Bank and tax files: a file says how many records it holds, and who was left out and why');
  await page.evaluate(() => { document.querySelector('#dlg').close(); window.__answers = undefined; });
  ok(/Owed to TRS/.test(await file('TRS')) && /Missing something/.test(await page.innerText('main')), 'Bank and tax files: the TRS month shows what is owed and who is missing something');
  ok(/Box 1, wages/.test(await file('W-2')) && /AccuWage/.test(await page.innerText('main')), 'Bank and tax files: W-2 totals show before the file is made');
  ok(/Schedule B/.test(await file('941')), 'Bank and tax files: the Form 941 lines and the tax owed each pay day');
  ok(/Who still needs one/.test(await file('Numbers')) && !/\b\d{9}\b/.test(await page.innerText('main')), 'Bank and tax files: who still needs a number, and never a whole number');
  ok(/Wages paid/.test(await file('State wages')) && /How the district files it/.test(await page.innerText('main')) && await page.locator('#wp [data-off]').count() > 0, 'Bank and tax files: the state wage report shows each person, and how the district files it');
  ok(/28/.test(await file('1095-C')) && /No verified Social Security number/.test(await page.innerText('main')) && !(await page.isDisabled('#mk')), 'Bank and tax files: the 1095-C file says how many forms, and who has no number');
  if (SHOTS) await shot('bank-and-tax-files'); }

// Business Office: enter an invoice through the dialog
await page.goto(base + '/#/business_office/accounts-payable'); await settled();
ok((await page.locator('main tbody tr').count()) > 0, 'Accounts payable lists the demo invoices waiting for action');
// Finance decisions open with the facts, a recommendation, the sources behind it and each choice explained
await page.click('main [data-ap], main [data-res]');
ok(await page.locator('#dlg .basis li').count() >= 2 && (await page.locator('#dlg').innerText()).includes('Tex. Gov\'t Code § 2251.021'), 'An invoice decision shows what it rests on, with the prompt-payment law');
ok(await page.locator('#dlg .choices [data-opt]').count() >= 1 && (await page.locator('#dlg .rec').count()) === 1, 'It shows a recommendation and says what each choice does');
ok(!(await page.locator('#dlg').innerText()).includes('Not yet checked'), 'Every source it cites has been checked against the primary text');
if (process.env.SHOT) await page.screenshot({ path: process.env.SHOT + '-ap.png' });
await page.click('#dlgcancel');
await page.goto(base + '/#/business_office/requisitions'); await settled();
await page.click('main [data-ok]'); await page.waitForSelector('#dlg[open] .choices');
ok((await page.locator('#dlg').innerText()).includes('Tex. Educ. Code § 44.031(a)') && (await page.locator('#dlg').innerText()).includes('$100,000'), 'A requisition decision cites the state competitive threshold at $100,000');
if (process.env.SHOT) await page.screenshot({ path: process.env.SHOT + '-req.png' });
ok(/Vendor paperwork/.test(await page.locator('#dlg').innerText()) && /Insurance certificate expired/.test(await page.locator('#dlg').innerText()),
   'A requisition decision shows the vendor\'s missing paperwork, from the district\'s own list (BF-11)');
ok(/Gov't Code § 2252.908/.test(await page.locator('#dlg').innerText()), 'and cites the law behind it as not yet checked');
// A requisition can go back to the requester or be denied, and a returned one can be fixed and sent again
ok(/Return to requester/.test(await page.locator('#dlg .choices').innerText()) && /Deny/.test(await page.locator('#dlg .choices').innerText()), 'A requisition can be approved, returned to the requester or denied');
await page.click('#dlg .choices [data-opt] >> text=Return to requester');
await page.fill('#dlgform textarea[name=r]', 'Wrong vendor'); await page.click('#dlgform button.primary'); await settled();
ok(await page.evaluate(() => window.__calls.some(c => c.fn === 'decide_requisition' && c.params.p_decision === 'Returned' && c.params.p_reason === 'Wrong vendor')), 'Returning sends the reason to the server');
await page.evaluate(() => { const q = n => JSON.parse(JSON.stringify(n));
  window.__extra = { requisitions: [], invoices: [], budget_transfers: [] }; });
await page.evaluate(async () => { const T = await (await fetch('/app/tests/snapshot.json')).json();
  const acct = k => T.records.find(r => r.kind === 'account_code' && r.key === k).id;
  window.__extra.requisitions.push({ ...T.requisitions[0], id: 'REQ-9001', status: 'Returned', note: 'Wrong vendor', title: 'Filters (returned)' });
  window.__extra.invoices.push({ ...T.invoices[0], id: 'AP-9001', status: 'On hold', note: 'Waiting on a credit memo' });
  window.__extra.budget_transfers.push({ id: 'BT-1', fiscal_year: 2027, from_account: acct('SUP'), to_account: acct('HVACP'), amount: 5000, reason: 'Chiller parts', status: 'Requested', requested_by: T.people[0].id, created_at: '2026-11-20T10:00:00Z' }); });
// BF-21: money coming in. The demo has three receipts written and not banked -- one of them older than the district's
// own three-day rule -- and one deposit the manager took to the bank, posted as a single entry.
await page.goto(base + '/#/business_office/receipts'); await settled();
const rcTxt = () => page.locator('main').innerText();
ok(/Riverbend Booster Club/.test(await rcTxt()), 'The Receipts screen lists money waiting to be banked');
ok(/Waiting to be banked/.test(await rcTxt()), 'and totals it, because cash in a drawer is the risk');
ok(/Held more than 3 days/.test(await rcTxt()), 'It counts what is held past the district’s own rule');
ok(/own rule, not a state one/.test(await rcTxt()), 'and says the rule is the district’s, since no state rule is verified');
await page.click('main details.settled summary');   // a banked deposit is settled, so it is collapsed (UX-03)
ok(/DEP-0001/.test(await rcTxt()), 'The deposit that went to the bank is listed');
ok(/JE-11/.test(await rcTxt()), 'with the journal entry it posted, so the number clicks through to the ledger');
await page.click('[data-dep]'); await settled();
ok(/Saturday gym rental/.test(await rcTxt()), 'Opening a deposit shows the receipts it was made of');
ok(/A refund of an expenditure/.test(await rcTxt()),
   'and names a vendor refund as reducing an expenditure rather than calling it revenue');
ok(/correct it with a reversing entry/.test(await rcTxt()), 'A banked deposit says it is settled');
// 0105's two reports. The demo has nothing in either, and both cards are meant to stay off the screen when
// there is nothing to show rather than sit there empty.
ok(/Held up by a closed month/.test(await rcTxt()), 'The screen counts cash a closed month is holding out of the ledger');
ok(/Nothing waiting on a closed month/.test(await rcTxt()), 'and says so plainly when there is none');
ok(!/holding out of the ledger<\/h/.test(await page.locator('main').innerHTML()),
   'with no stranded-cash card when nothing is stranded');
ok(!/Parked in a clearing account/.test(await rcTxt()), 'and no clearing-account card when nothing is parked');
await page.click('#newrc'); await settled();
ok(/not always revenue/.test(await page.locator('dialog').innerText()),
   'Writing a receipt says the code decides what the ledger calls it');
await page.locator('dialog button, dialog [value="cancel"]').last().click().catch(() => {});

// BF-06: reconciliation by exception. The demo statement has five lines. Three matched themselves. Two need a person:
// a bank fee, and a vendor payment the bank took twice. Together they are exactly the difference between bank and
// books. One payment has not reached the bank yet, and the ledger works that out as an outstanding check.
await page.goto(base + '/#/business_office/bank-reconciliation'); await settled();
const recTxt = () => page.locator('main').innerText();
ok(/ACCOUNT ANALYSIS SERVICE CHARGE/.test(await recTxt()), 'The reconciliation screen shows the line nobody accounted for');
ok(/2 lines need a person/.test(await recTxt()), 'and says how many need a person');
ok(/appears to have taken it twice/.test(await recTxt()), 'The payment the bank took twice says why it is unmatched');
ok(/1 outstanding check, from the ledger/.test(await recTxt()), 'The payment still on its way to the bank is worked out, not typed in');
ok(/Collapsed on purpose/.test(await recTxt()), 'The three that matched themselves are collapsed, not listed');
ok(/matched themselves/.test(await recTxt()), 'and are described as having matched without a person');
ok(/So the bank should agree with/.test(await recTxt()), 'It shows the reconciliation arithmetic, not just a difference');
ok(/usually the same thing/.test(await recTxt()),
   'and points out that the unexplained lines add up to exactly the difference');
ok(await page.locator('#signrec').isDisabled(), 'Signing is refused while a line is unaccounted for');
ok(/every line has to be accounted for/.test(await recTxt()), 'and says why it is refused');
await page.click('[data-match]');
ok(await page.evaluate(() => window.__calls.some(c => c.fn === 'match_bank_line')), 'Matching a line by hand goes to the server');

// BF-09: payments carry a method and a number from their bank account; a void asks why and who may do it.
await page.goto(base + '/#/business_office/payment-runs'); await settled();
const prTxt = () => page.locator('main').innerText();
await page.evaluate(() => document.querySelectorAll('main details.settled').forEach(d => { d.open = true; }));   // issued payments are settled, so collapsed (UX-03)
ok(/Payments/.test(await prTxt()) && /10418/.test(await prTxt()) && /ACH/.test(await prTxt()), 'Payment runs lists each payment with its number and how it was sent');
ok(/2201/.test(await prTxt()) && /2023 bond construction account/.test(await prTxt()), 'and which bank account it came from, numbered within that account');
ok(/never used again/.test(await prTxt()), 'and says a voided number is never reused');
await page.click('[data-check]');   // BF-10a
ok(/Pay to the order of/.test(await page.locator('#dlg').innerText()) && /and 00\/100 dollars/.test(await page.locator('#dlg').innerText()) && /Memo: Invoice/.test(await page.locator('#dlg').innerText()),
   'A check payment prints with the payee, the amount in words and the invoice it pays');
await page.evaluate(() => document.querySelector('#dlg').close());
await page.click('[data-void]');
ok(/Void only if the payment did not reach the vendor/.test(await page.locator('#dlg').innerText()), 'Voiding a payment is a decision with a recommendation');
ok(/signed reconciliation/.test(await page.locator('#dlg').innerText()), 'and says a payment cleared on a signed reconciliation is corrected, not voided');
await page.evaluate(() => document.querySelector('#dlg').close());
await page.goto(base + '/#/business_office/vendors'); await settled();
await page.waitForFunction(() => /Paid by/.test(document.querySelector('main').innerText), null, { timeout: 10000 }).catch(() => {});
ok(/Paid by/.test(await page.locator('main').innerText()) && /ACH/.test(await page.locator('main').innerText()), 'Vendors shows how each vendor is paid');
ok(/Papers missing/.test(await page.locator('main').innerText()) && await page.locator('main [data-open="missing"]').count() >= 5, 'and which vendors are missing paperwork the district requires');
await page.click('main tr:has-text("V-BRIGHT") [data-open="missing"]'); await page.waitForSelector('#dlg[open]');
ok(/Expired/.test(await page.locator('#dlg').innerText()) && /required by the district/.test(await page.locator('#dlg').innerText()), 'A vendor\'s file shows each item, what the district requires and what has expired');
ok(/Pause and confirm/.test(await page.locator('#dlg').innerText()) && /Record an item/.test(await page.locator('#dlg').innerText()), 'and says the law behind it has not been checked');
await page.evaluate(() => document.querySelector('#dlg').close());
await page.click('main tr:has-text("V-COASTAL") [data-open="payment_method"]'); await page.waitForSelector('#dlg[open]');
ok(/Remittance email/.test(await page.locator('#dlg').innerText()), 'and where its remittance goes');
await page.evaluate(() => document.querySelector('#dlg').close());
// BF-10a: bank details. Prairie Roofing emailed new details nobody has verified, so its payments are held.
ok(/Held/.test(await page.locator('main').innerText()) && /Verified/.test(await page.locator('main').innerText()), 'Vendors shows whose bank details are verified and whose payments are held');
await page.click('main tr:has-text("V-ROOF") [data-open="bank"]'); await page.waitForSelector('#dlg[open]');
ok(/Payments are held/.test(await page.locator('#dlg').innerText()) && /ending 5520/.test(await page.locator('#dlg').innerText()) && /Verify/.test(await page.locator('#dlg').innerText()),
   'A vendor\'s bank details show the hold and can be verified by a second person');
await page.evaluate(() => document.querySelector('#dlg').close());

// UX-08: papers where the decision is made; sealed on approval; reachable from the journal entry.
await page.goto(base + '/#/business_office/accounts-payable'); await settled();
await page.click('main [data-ap]'); await page.waitForSelector('#dlg .papers table');
ok(/Papers/.test(await page.locator('#dlg .papers').innerText()) && /Sealed at approved/.test(await page.locator('#dlg .papers').innerText())
   && await page.locator('#dlg .papers input[type=file]').count() === 1, 'An invoice decision shows its papers, sealed or not, and takes a new one');
await page.evaluate(() => document.querySelector('#dlg').close());
await page.goto(base + '/#/business_office/purchase-orders'); await settled();
ok(/Board item/.test(await page.locator('main').innerText()), 'A purchase order under a board-approved contract shows the board item');
await page.goto(base + '/#/business_office/journal'); await settled();
await page.click('main [data-open="id"]'); await page.waitForSelector('#dlg [data-a="papers"]'); await page.click('#dlg [data-a="papers"]'); await page.waitForFunction(() => /the papers behind it/.test(document.querySelector('#dlg h2')?.innerText || '') && document.querySelector('#dlg table'));
ok(/the papers behind it/.test(await page.locator('#dlg h2').innerText()) && /Invoice CH-88310 as received/.test(await page.locator('#dlg').innerText()),
   'A journal entry opens the papers behind it');
await page.evaluate(() => document.querySelector('#dlg').close());

// BF-16: next year's budget, in versions, with each request's reason and a roll-up that equals the lines.
await page.goto(base + "/#/business_office/next-year-s-budget"); await settled();
ok(/Working, open/.test(await page.locator('main').innerText()) && /rooftop units at Lakeview/.test(await page.locator('main').innerText()),
   "Next year's budget shows the working version and a request with its reason");
const bvTotal = await page.locator('main .kpi').nth(2).locator('.kv').innerText();
ok(/By fund/.test(await page.locator('main').innerText()) && (await page.locator('main').innerText()).split(bvTotal.trim()).length >= 3, 'and rolls the lines up by fund, function and organization to the same total');
ok(await page.locator('#propose').count() === 1 && /44\.002/.test(await page.locator('main').innerText()),
   'A working version offers to become the proposed budget, citing the law (BF-18)');

// A slow screen shows a friendly line after a blink; a fast one never flickers.
const line = await page.evaluate(async () => {
  const { loading } = await import(new URL('ui.js', document.querySelector('script[type=module]')?.src || location.href).href);
  loading('business_office'); const early = document.querySelector('#main .loadline').textContent;
  await new Promise(r => setTimeout(r, 450)); return [early, document.querySelector('#main .loadline')?.textContent || ''];
});
ok(line[0] === '' && /…$/.test(line[1]) && line[1].length > 5, 'Loading shows a friendly line only after a blink: ' + line[1]);
await page.goto(base + '/#/business_office/overview'); await settled();
ok(!(await page.locator('#main .loadline').count()), 'and the screen replaces it when it is ready');

// BF-17: positions by account, from Human Resource's announcements; no rate supplied by this stack.
await page.goto(base + "/#/business_office/next-year-s-budget"); await settled();
ok(/Positions/.test(await page.locator('main').innerText()) && /Rate not set/.test(await page.locator('main').innerText()),
   "Next year's budget shows positions by account, and says when the district's benefit rate is not set");

// UX-03: close by exception. What needs a person is expanded and counted; what is settled collapses to one line.
for (const [pg, label] of [['accounts-payable', 'Accounts payable'], ['payment-runs', 'Payment runs'], ['receipts', 'Receipts']]) {
  await page.goto(base + '/#/business_office/' + pg); await settled();
  const exc = await page.locator('main .byexc').evaluateAll(ws => ws.map(w => [+w.dataset.excCount, w.querySelectorAll('tbody tr').length]));
  ok(exc.length >= 1 && exc.every(([n, rows]) => n === rows), `${label}: the exception count equals the rows expanded`);
  if (pg === 'accounts-payable') ok(await page.locator('main .tabs button:text-is("All bills")').count() === 1 && !await page.locator('main .byexc td:text-is("Paid")').count(), `${label}: paid bills are on their own tab, not in the way`);   // 0604
  else ok(await page.locator('main details.settled').count() >= 1 && await page.locator('main details.settled[open]').count() === 0, `${label}: settled items are collapsed to a count`);
}

// UX-05: one search box; a check number opens the payment.
await page.goto(base + '/#/business_office/overview'); await settled();
await page.fill('#fq', '10418'); await page.press('#fq', 'Enter'); await page.waitForSelector('#dlg[open] [data-hit]');
ok(/Check 10418/.test(await page.locator('#dlg').innerText()), 'Searching a check number finds the payment');
await page.click('#dlg [data-hit]');
ok(/Check 10418/.test(await page.locator('#dlg h2').innerText()) && /\$1,240\.00/.test(await page.locator('#dlg').innerText()) && /Open Payment runs/.test(await page.locator('#dlg').innerText()),
   'and opens it: amount, status and the screen it lives on');
await page.evaluate(() => document.querySelector('#dlg').close());
await page.goto(base + '/#/business_office/journal'); await settled();
ok(await page.locator('.kpis [data-torows]').count() >= 4, 'Totals on the Journal click through to the entries behind them');

// UX-06: a number explains itself: formula in words, inputs that add up, and the records behind it.
await page.goto(base + '/#/business_office/budget'); await settled();
await page.click('main [data-open="account"]'); await page.waitForSelector('#dlg [data-explain]');   // the account's own page (0605)
ok(/Month by month/.test(await page.innerText('#dlg')) && await page.locator('#dlg [data-ac]').count() === 3, 'An account on the Budget screen opens its months, entries, orders and bills');
ok(await page.locator('[data-explain="budget_available"]').count() > 0 && await page.locator('[data-explain="encumbrance"]').count() > 0, 'Budget shows how Available and Encumbered were calculated');
ok(await page.locator('#amend').count() === 1 && /44\.006/.test(await page.locator('main').innerText()) && /CE\(LOCAL\)/.test(await page.locator('main').innerText()),
   'Budget offers amendments, citing § 44.006 and saying the district policy decides when the board must act (BF-19)');
await page.click('[data-explain="budget_available"]'); await page.waitForFunction(() => /How this was calculated/.test(document.querySelector('#dlg')?.innerText || ''));
ok(/How this was calculated/.test(await page.locator('#dlg').innerText()) && /\$41,250\.00/.test(await page.locator('#dlg').innerText()) && /PO-2301/.test(await page.locator('#dlg').innerText()),
   'The explanation gives the formula, the inputs and their total, and the records behind it');
await page.evaluate(() => document.querySelector('#dlg').close());
await page.goto(base + '/#/business_office/procurements'); await settled();
ok(await page.locator('#newsol').count() === 1 && /44\.031/.test(await page.locator('main').innerText()) && /UNVERIFIED/.test(await page.locator('main').innerText()),
   'Procurements starts from a held requisition, shows the state threshold, and labels the federal figures unverified (BF-13)');
await page.goto(base + '/#/business_office/purchase-orders'); await settled();
ok(await page.locator('[data-chg]').count() > 0 && await page.locator('[data-blk]').count() > 0, 'An issued order can take a change order or become a blanket (BF-14)');
await page.click('[data-chg]'); await page.waitForSelector('#dlg[open]');
ok(/44\.0411/.test(await page.locator('#dlg').innerText()), 'The change order cites § 44.0411');
await page.evaluate(() => document.querySelector('#dlg').close());
// 0379: orders made of lines. Their rows are added here; what the server answers was recorded from the demo district.
await page.evaluate(async () => { const T = await (await fetch('/app/tests/snapshot.json')).json(), had = window.__extra || {}; window.__hadExtra = window.__extra;
  const id = (kind, key) => T.records.find(r => r.kind === kind && r.key === key).id, req = T.requisitions[0], base = { department: 'maintenance', vendor: id('vendor', 'V-CLEANCO'), account: id('account_code', 'CUST'), lined: true };
  window.__extra = { ...had, purchase_orders: [...(had.purchase_orders || []), { ...T.purchase_orders[0], ...base, id: 'PO-9001', requisition: 'REQ-9000', amount: 3285, status: 'Issued', contract: null, blanket: false }],
    requisitions: [...(had.requisitions || []), { ...req, ...base, id: 'REQ-9002', title: 'Floor machines for three campuses', amount: 21864, status: 'Pending approval' }, { ...req, ...base, id: 'REQ-9003', title: 'Shop vacuum and filters', amount: 523, status: 'Needs coding' }] }; });
await page.goto(base + '/#/business_office/requisitions'); await settled(); await page.goto(base + '/#/business_office/purchase-orders'); await settled();
await page.click('main [data-lines="PO-9001"]'); await page.waitForSelector('#dlg[open] [data-do]');
ok(/Circulating pump/.test(await page.locator('#dlg').innerText()) && /Sent back/i.test(await page.locator('#dlg').innerText()) && /What each account pays/i.test(await page.locator('#dlg').innerText()), 'An order opens its lines, what came in and went back, and what each account pays (0379)');
await page.click('#dlg [data-do="receive"]'); await page.waitForSelector('#dlg #olform [data-line]');
ok(await page.locator('#dlg #olform [data-line]:not([aria-label])').count() === 0, 'Every count has a name a screen reader can say');
await page.locator('#dlg #olform [data-line]').first().fill('1'); await page.click('#dlg #olform button.primary'); await settled();
ok(await page.evaluate(() => window.__calls.some(c => c.fn === 'record_delivery' && c.params.p_po === 'PO-9001' && c.params.p_lines.length === 1 && c.params.p_lines[0].qty === '1')), 'Part of an order is received, by line');
await page.click('main [data-chg="PO-9001"]'); await page.waitForSelector('#dlg [data-qty]');
ok(/44\.0411/.test(await page.locator('#dlg').innerText()), 'An order with lines is changed by its lines, with the same law beside it');
await page.click('#dlgcancel');
await page.goto(base + '/#/business_office/requisitions'); await settled();
await page.click('main [data-ok="REQ-9002"]'); await page.waitForSelector('#dlg .choices');
{ const said = await page.locator('#dlg').innerText();
  ok(/Walk-behind floor scrubber/.test(said) && /Other orders to this vendor in the last 90 days/i.test(said) && /does not stop the request/.test(said), 'The approver reads the lines and the other orders to that vendor, as information only'); }
await page.click('#dlgcancel');
await page.click('main [data-coding="REQ-9003"]'); await page.waitForSelector('#dlg #olform select[data-line]');
ok(await page.locator('#dlg select[data-line]').count() === 2, 'Accounts Payable gives each line its account');
await page.click('#dlgcancel');
await page.click('#newlines'); await page.waitForSelector('#dlg .oline');
await page.click('#dlg [data-add]'); await page.click('#dlg [data-split="0"]');
ok(await page.locator('#dlg .oline').count() === 2 && await page.locator('#dlg [data-s]').count() === 2, 'A request takes more lines, and a line is split between accounts');
await page.fill('#dlg .oline:nth-child(1) [data-f=qty]', '4'); await page.fill('#dlg .oline:nth-child(1) [data-f=unit_price]', '12.5');
ok(/Total \$50\.00/.test(await page.locator('#dlg [data-sum]').innerText()), 'and the total follows the lines');
await page.click('#dlgcancel');
await page.evaluate(() => { window.__extra = window.__hadExtra; });
await page.goto(base + '/#/business_office/contracts'); await settled();
ok(await page.locator('#coop').count() === 1, 'Contracts can be recorded as cooperative contracts (BF-14)');
await page.goto(base + '/#/business_office/cards-and-travel'); await settled();
ok(await page.locator('#imp').count() === 1 && await page.locator('#trip').count() === 1 && /mileage (not set|\$\d[\d.,]*) a mile/.test(await page.locator('main').innerText()),
   'Cards and travel imports statements, requests travel, and shows the district\'s mileage rate or that it is not set (BF-15)');
await page.goto(base + '/#/business_office/receivables'); await settled();
ok(await page.locator('#bill').count() === 1 && /Over 90 days/.test(await page.locator('main').innerText()), 'Receivables bills outside parties and shows them by age (BF-22)');
await page.waitForSelector('#rentalrefunds [data-rfok]');
await page.click('[data-rfok]');
ok(/separate step for another person/.test(await page.locator('#dlg').innerText()), 'Receivables: a rental deposit waits for a second person, and approving it is not paying it (0373)');
await page.click('#dlgcancel');
await page.goto(base + '/#/business_office/activity-funds'); await settled();
ok(await page.locator('#count').count() === 1 && /Unverified/.test(await page.locator('main').innerText()), 'Activity funds counts cash and labels the fund treatment unverified (BF-23)');
await page.goto(base + '/#/business_office/investments'); await settled();
ok(/Policy loaded/.test(await page.locator('main').innerText()) && /\(demo\)/.test(await page.locator('main').innerText()) && await page.locator('#policy').count() === 1,
   'Investments shows the demo district\'s attested policy, and the button to load a new one (BF-24)');
await page.goto(base + '/#/business_office/grants'); await settled();
ok(await page.locator('#newg').count() === 1 && /never enforced/.test(await page.locator('main').innerText()), 'Grants shows dates of availability without enforcing them (BF-25)');
ok(/Recorded by Planning and Funding, no award yet/.test(await page.locator('main').innerText()) && await page.locator('main [data-from]').count() >= 1, 'and offers the grant record Planning and Funding started, filled in (0357)');
await page.locator('main [data-from]').first().click(); await page.waitForSelector('#dlg[open]');
ok(await page.locator('#dlg input[name=n]').inputValue() === 'Title I, Part A' && await page.locator('#dlg input[name=y]').count() === 1, 'The award starts from what was entered there, and may say which award year its accounts carry');
await shot('finance-award'); await page.keyboard.press('Escape');
await page.goto(base + '/#/business_office/capital-assets'); await settled();
ok(await page.locator('#cnt').count() === 1 && /under Depreciation/.test(await page.locator('main').innerText()), 'Capital assets keeps the register, and points to Depreciation (BF-26, 0369)');
await page.goto(base + '/#/business_office/capital-assets?view=depreciation'); await settled();
{ const t = await page.locator('main').innerText();
  ok(/LEGAL REVIEW REQUIRED/.test(t) && /\$14,713\.10/.test(t) && /K12 Stack supplies none/.test(t) && await page.locator('#prop').count() === 1 && await page.locator('[data-edit]').count() === 4,
     'Depreciation shows the year\'s schedule and the district\'s own classes, marked for review (0369)'); }
await page.goto(base + '/#/business_office/capital-assets?view=every-list'); await settled(); await page.waitForSelector('#afq');
ok(await page.locator('[data-link]').count() === 1 && await page.locator('[data-settle]').count() === 4 && /Technology/.test(await page.locator('#afind').innerText()),
   'Every list: what the three lists disagree on, and one search over them (0369)');
await page.goto(base + '/#/business_office/old-checks'); await settled();
{ const t = await page.locator('main').innerText();
  ok(/Nothing done yet/.test(t) && /Letter sent/.test(t) && /Empty until the finance chief enters the periods/.test(t), 'Old checks: what was done about each, and an unclaimed property draft that waits for counsel (0370)'); }
await page.locator('[data-note]').first().click(); await page.waitForSelector('#dlgform');
await page.click('#dlgform button.primary'); await settled();
ok((await calls('note_old_check')).length === 1, 'Old checks: a call or a letter is recorded'); 
// A list is downloaded from what is on the screen, after the server says yes (0368)
await page.goto(base + '/#/business_office/vendors'); await settled();
{ const [file] = await Promise.all([page.waitForEvent('download'), page.locator('main [data-rdl]').first().click()]);
  const text = (await import('node:fs')).readFileSync(await file.path(), 'utf8'), asked = (await calls('log_list_download')).at(-1)?.params;
  ok(/^vendors-\d{4}-\d\d-\d\d\.csv$/.test(file.suggestedFilename()) && asked?.p_screen === 'Vendors' && text.trim().split('\r\n').length === asked.p_rows + 1 && !/Edit|<\w/.test(text.split('\r\n')[0]),
     'A list downloads as a spreadsheet file with the rows on the screen, and the server is told how many'); }
await page.goto(base + '/#/business_office/payroll'); await settled();
ok(await page.locator('main [data-tdl]').count() === 0, 'Payroll\'s lists have no download');
await page.goto(base + '/#/business_office/leases'); await settled();
ok(/LEGAL REVIEW REQUIRED/.test(await page.locator('main').innerText()), 'Leases shows the schedule only, labelled LEGAL REVIEW REQUIRED (BF-27)');
await page.goto(base + '/#/business_office/debt'); await settled();
ok(await page.locator('#adddebt').count() === 1 && /Outstanding principal/.test(await page.locator('main').innerText()), 'Debt shows what is still owed (BF-28)');
await page.goto(base + '/#/business_office/board-report'); await settled();
ok(await page.locator('#savebr').count() === 1 && /Budget to actual by fund/.test(await page.locator('main').innerText()), 'The monthly board report shows budget to actual and cash (BF-33)');
await page.goto(base + '/#/business_office/switching-over'); await settled();
ok(await page.locator('[data-post]').count() === 1 && /Out by/.test(await page.locator('main').innerText()) && await page.locator('#startco').count() === 1,
  'Switching over shows a fund that does not balance, the parallel run and the cut-over checklist (MG-01 to MG-03)');
await page.goto(base + '/#/business_office/overview'); await settled();
ok(/Set up Business and Finance/.test(await page.locator('main').innerText()) && /investment policy/.test(await page.locator('main').innerText()),
  'The Overview shows the setup checklist, with loading the district\'s investment policy as a step (UX-09)');
await page.goto(base + '/#/business_office/accounts-payable'); await settled();
ok(await page.locator('[data-explain="payables_aging"]').count() === 4, 'Accounts payable shows unpaid invoices by age, each explained');
await page.goto(base + '/#/business_office/receipts'); await settled();
ok(await page.locator('[data-explain="undeposited"]').count() === 1, 'Receipts explains the money waiting to be banked');
await page.goto(base + '/#/business_office/overview'); await settled();
ok(await page.locator('[data-explain="cash"]').count() > 0, 'Overview explains each fund\'s cash');
ok(/What needs you today \(3\)/.test(await page.locator('main').innerText()) && /Budget by account/.test(await page.locator('main').innerText()),
   'A finance chief keeps the tiles, with what needs them above (UX-02)');

// BF-12: payments to vendors by calendar year. A worksheet, labelled unverified; every total clicks through.
await page.goto(base + '/#/business_office/payments-by-year'); await settled();
ok(/Payments to vendors by calendar year/.test(await page.locator('main').innerText()) && /Gulf Coast Builders/.test(await page.locator('main').innerText()) && /Corporation/.test(await page.locator('main').innerText()),
   'Payments by year lists each vendor\'s total with its tax classification');
ok(/Reported from \$2,000 a year/.test(await page.locator('main').innerText()) && /for your accountant to confirm/.test(await page.locator('main').innerText()), 'and names the IRS amount, its source and what an accountant still confirms (0607)');
await page.click('[data-pays]'); await settled();
ok(/payments in \d{4}/.test(await page.locator('#dlg').innerText()), 'A vendor\'s total opens the payments behind it');
await page.evaluate(() => document.querySelector('#dlg').close());

// BF-20: year end. The screen shows what a close would post before anyone decides, and what is in the way.
await page.goto(base + '/#/business_office/year-end'); await settled();
const yeTxt = () => page.locator('main').innerText();
ok(await page.evaluate(() => window.__calls.some(c => c.fn === 'close_fiscal_year' && c.params.p_dry_run === true)), 'Year end asks the server for a preview, never a close, when it opens');
ok(/What closing fiscal year \d{4} would post/.test(await yeTxt()), 'It shows what closing the year would post');
ok(/to fund balance/.test(await yeTxt()) && /199-3600|616-3600/.test(await yeTxt()), 'one entry per fund, to that fund\'s fund balance account');
ok(/Nothing here is posted/.test(await yeTxt()), 'and says nothing is posted by looking');
ok(/in the way/.test(await yeTxt()) && /still open/.test(await yeTxt()), 'A year with months still open says what is in the way');
ok(/FASRG Version 20/.test(await yeTxt()), 'It cites the state guide\'s closing entries');
ok(/Before the close/.test(await yeTxt()) && /Audit adjustments/.test(await yeTxt()), 'Year end lists what comes before the close: audit adjustments,');
ok(/Received, not invoiced/.test(await yeTxt()) && /1 order, \$5,120\.00/.test(await yeTxt()), 'goods received and not invoiced, with how many and how much,');
ok(/Purchase orders still open/.test(await yeTxt()) && /carries open encumbrances into the new year/.test(await yeTxt()), 'and purchase orders still open, with the district\'s own rule');
ok(await page.evaluate(() => window.__calls.filter(c => /accrue_received|roll_open/.test(c.fn)).every(c => c.params.p_dry_run === true)), 'Both are asked for as previews only');
await page.click('#yeaccrue');
ok(/Not yet/.test(await page.locator('#dlg').innerText()) && /adjusting period/.test(await page.locator('#dlg').innerText()), 'The accrual says not yet until the adjusting period is open');
await page.evaluate(() => document.querySelector('#dlg').close());
await page.click('#yeroll');
ok(/C\.2\.2 Outstanding Encumbrances at Year-End/.test(await page.locator('#dlg').innerText()), 'Carrying orders forward cites the state guide\'s section on encumbrances at year end');
await page.evaluate(() => document.querySelector('#dlg').close());
await page.click('#yeclose');
ok(/Not yet/.test(await page.locator('#dlg').innerText()), 'The close decision says not yet while anything is in the way');
ok(!(await page.locator('#dlg button', { hasText: 'Close fiscal year' }).count()), 'and offers no button to close');
await page.evaluate(() => document.querySelector('#dlg').close());
await shot('year-end');

// BF-08: recurring entries live on the Journal screen and only ever draft.
await page.goto(base + '/#/business_office/journal'); await settled(); await page.waitForSelector('#newtpl').catch(() => {});   // its own list comes after the rest
ok(/Recurring entries/.test(await page.locator('main').innerText()), 'The Journal screen has a section for entries that repeat every month');
ok(/nothing is posted until someone other than the drafter posts/.test(await page.locator('main').innerText()), 'and says drafting posts nothing');
await page.click('#drafttpl');
ok(await page.evaluate(() => window.__calls.some(c => c.fn === 'draft_recurring_entries' && /^\d{4}-\d{2}-01$/.test(c.params.p_month))), 'Drafting this month\'s recurring entries goes to the server');
await page.goto(base + '/#/business_office/journal'); await settled();
await page.click('#newtpl');
ok(/Day of the month/.test(await page.locator('#dlg').innerText()), 'A new recurring entry asks for its day of the month');
await page.evaluate(() => document.querySelector('#dlg').close());

// BF-07: the fund statements. Every number is the sum of journal lines, and opens them.
await page.goto(base + '/#/business_office/financial-statements'); await settled();
const fsTxt = () => page.locator('main').innerText();
ok(/Balance sheet as of/.test(await fsTxt()), 'Financial statements opens on the balance sheet for a fund');
await shot('financial-statements');
ok(/They agree/.test(await fsTxt()), 'Assets equal liabilities plus fund balance, and the screen says so');
ok(/not yet closed to fund balance/.test(await fsTxt()), 'The year\'s result that no close has moved yet is on its own line');
ok(/Feeds exhibit C-1/.test(await fsTxt()) && /column layout or data control codes, which have not been checked/.test(await fsTxt()),
   'It names the annual report exhibit it feeds (FASRG v20), and says the exhibit\'s own layout was not checked');
await page.click('[data-lines]');
ok(await page.evaluate(() => window.__calls.some(c => c.fn === 'statement_lines')), 'A number opens the journal lines behind it');
ok(/Riverbend Education Foundation/.test(await page.locator('#dlg').innerText()), 'and the lines name what happened');
await page.evaluate(() => document.querySelector('#dlg').close());
await page.click('[data-tab="Revenues and expenditures"]'); await settled();
ok(/Net change in fund balance/.test(await fsTxt()), 'Revenues and expenditures ends in the net change');
await page.click('[data-tab="Budget to actual"]'); await settled();
ok(/Remaining/.test(await fsTxt()) && /2,084,300/.test(await fsTxt()), 'Budget to actual shows what is left by function');

await page.goto(base + '/#/business_office/overview'); await settled();
await page.goto(base + '/#/business_office/requisitions'); await settled();
await page.click('main [data-again="REQ-9001"]');
ok((await page.locator('#dlg').innerText()).includes('Wrong vendor'), 'A returned requisition shows why and can be fixed and sent again');
await page.click('#dlgform button.primary'); await settled();
ok(await page.evaluate(() => window.__calls.some(c => c.fn === 'resubmit_requisition' && c.params.p_req === 'REQ-9001')), 'Sending it again goes to the server');
// UX-01: a requester buys without typing an account code; the review step shows the account and the rule's reason.
await page.goto(base + '/#/business_office/requisitions'); await settled();
await page.click('#new'); await page.waitForSelector('#dlgform');
ok(await page.locator('#dlgform [name=a]').count() === 0 && await page.locator('#dlgform [name=c]').count() === 1, 'The requisition form asks what is being bought, with no account field');
await page.fill('#dlgform input[name=t]', 'Fan motors for RTU-4'); await page.selectOption('#dlgform select[name=c]', 'HVAC parts');
await page.fill('#dlgform input[name=m]', '640'); await page.click('#dlgform button.primary'); await page.waitForSelector('#dlg .choices');
ok(/HVAC repair parts/.test(await page.locator('#dlg').innerText()) && /Rule CR-2/.test(await page.locator('#dlg').innerHTML()), 'The review step shows the account the rule chose, and why');
await page.click('#dlg .choices [data-opt]'); await settled();
ok(await page.evaluate(() => window.__calls.some(c => c.fn === 'submit_purchase_request' && c.params.p_category === 'HVAC parts' && !('p_account_key' in c.params))),
   'and sends the category, never an account code');
await page.click('[data-tab="Needs coding"]'); await settled();
ok(await page.locator('main [data-coding]').count() >= 1, 'A request no rule covers waits for Accounts Payable to code it');
await page.click('main [data-coding]');
ok(/Make this the rule/.test(await page.locator('#dlg').innerText()), 'and coding it offers to make that the rule');
await page.click('#dlgcancel');
await page.goto(base + '/#/business_office/accounts-payable'); await settled();
await page.click('main [data-rel="AP-9001"]');
ok((await page.locator('#dlg').innerText()).includes('Waiting on a credit memo'), 'An invoice on hold shows why it was held');
await page.click('#dlg .choices [data-opt]'); await settled();
ok(await page.evaluate(() => window.__calls.some(c => c.fn === 'release_invoice_hold' && c.params.p_invoice === 'AP-9001')), 'An invoice on hold can be released back into the queue');
await page.goto(base + '/#/business_office/budget'); await settled();
ok((await page.locator('main').innerText()).includes('199-51-6319.01-999-799'), 'The budget shows the full state account code');
ok(!(await page.locator('main').innerText()).includes('6249 HVAC'), 'Repair parts the district buys are coded to supplies (6319), not contracted repair (6249)');
if (process.env.SHOT) await page.screenshot({ path: process.env.SHOT + '-budget.png', fullPage: true });
await page.click('main [data-bt="BT-1"]');
ok(/Approve/.test(await page.locator('#dlg .rec').innerText()) && !(await page.locator('#dlg').innerText()).includes('Not yet checked'), 'A transfer inside one function is recommended without an unchecked source');
if (process.env.SHOT) await page.screenshot({ path: process.env.SHOT + '-transfer.png' });
await page.click('#dlg .choices [data-opt]'); await settled();
ok(await page.evaluate(() => window.__calls.some(c => c.fn === 'decide_budget_transfer' && c.params.p_id === 'BT-1' && c.params.p_approve === true)), 'Approving a transfer goes to the server');
// BF-01: the chart of accounts, its search, and what it says it has not checked
await page.goto(base + '/#/business_office/chart-of-accounts'); await settled();
ok((await page.locator('main').innerText()).includes('199-51-6319.00-999-799'), 'The chart of accounts shows each account\'s full state account code');
ok((await page.locator('main').innerText()).includes('Facilities Maintenance and Operations'), 'Each function code is shown with the state\'s own name for it');
ok(/616-81-6629/.test(await page.locator('main').innerText()), 'The bond accounts carry real capital projects funds, not a placeholder');
ok(/Not a cost/.test(await page.locator('main').innerText()), 'An account that is not a cost says so instead of showing a function');
ok(/Appendix B account code matrices[\s\S]*Pause and confirm/.test(await page.locator('main').innerHTML().then(h => h.replace(/<[^>]+>/g, ' '))),
   'The screen says the combination of segments has not been checked');
const coa = async (q, n) => { await page.fill('#coalist [data-rq]', q); await page.waitForFunction(x => document.querySelector('#coalist [data-rn]').textContent.endsWith(x), n).catch(() => {}); return page.locator('#coalist [data-rn]').innerText(); };
ok((await coa('6629', 'of 2')).endsWith('of 2'), 'Search by object code narrows the chart of accounts');
ok((await coa('Instructional', 'of 1')).endsWith('of 1'), 'Search by name narrows it too');
await coa('', 'of 24');
await page.click('#newacct');
ok((await page.locator('#dlg').innerText()).includes('pause and confirm'), 'The new-account form says which part has not been checked');
await page.fill('#dlg [name="k"]', 'SMOKE'); await page.fill('#dlg [name="n"]', 'Smoke test account');
await page.fill('#dlg [name="fund"]', '199'); await page.fill('#dlg [name="fn"]', '11');
await page.fill('#dlg [name="obj"]', '6399'); await page.fill('#dlg [name="org"]', '101'); await page.fill('#dlg [name="pic"]', '11');
await page.click('#dlg #dlgform button.primary'); await settled();
ok(await page.evaluate(() => window.__calls.some(c => c.fn === 'save_account_code' && c.params.p_key === 'SMOKE' && c.params.p_object === '6399')),
   'A new account goes to the server with its segments');
// BF-02: the general ledger, what posts itself, and what a posted entry can and cannot be
await page.goto(base + '/#/business_office/journal'); await settled();
ok(/Trial balance by fund/.test(await page.locator('main').innerText()), 'The journal leads with the trial balance by fund');
ok(/In balance/.test(await page.locator('main').innerText()), 'and every fund in the demo is in balance');
ok(/that fund's cash/.test(await page.locator('main').innerText()), 'The posting rules are shown in plain words, not as code');
ok(/rows in a table, not code/.test(await page.locator('main').innerText()), 'and the screen says they are data');
ok(/Pause and confirm/.test(await page.locator('main').innerText()), 'The unchecked Appendix B matrices are flagged on the journal too');
// BF-05: cash, both ways, and the number that is deliberately not stored
await page.goto(base + '/#/business_office/overview'); await settled();
ok(/Gulf Coast State Bank/.test(await page.locator('main').innerText()), 'The overview shows cash by bank account');
ok(/ending 4417/.test(await page.locator('main').innerText()), 'identifying the account by its last four digits only');
ok(/General Fund/.test(await page.locator('main').innerText()), 'and cash by fund beside it');
ok(!/Cash reads negative/.test(await page.locator('main').innerText()),
   'No fund reads negative: the general fund has banked its receipts and the bond fund its bond sale');
ok(!/Not in a bank account/.test(await page.locator('main').innerText()), 'Every fund in the demo is in a bank account');
await page.goto(base + '/#/business_office/bank-accounts'); await settled();
ok(/2023 bond construction account/.test(await page.locator('main').innerText()), 'The bank accounts screen lists them');
ok(/July 1, 2025 to June 30, 2027/.test(await page.locator('main').innerText()) || /2025 to .*2027/.test(await page.locator('main').innerText()),
   'with the two-year depository term');
ok(/last four digits are the only part/.test(await page.locator('main').innerText()),
   'and says plainly that the full account number is stored nowhere');
ok(/Pause and confirm/.test(await page.locator('main').innerText()),
   'The two depository points that are not settled are flagged rather than stated');
ok(/45.205/.test(await page.locator('main').innerText()), 'Each depository field cites the law behind it');

// BF-03: what a closed month stops, and what the checklist now has to be straight about
ok(!/This month is closed/.test(await page.locator('main').innerText()), 'The journal says nothing about a closed month when none is closed');
await page.goto(base + '/#/business_office/general-ledger'); await settled();
ok(/Journal entries left as drafts/.test(await page.locator('main').innerText()), 'Month-end close counts journal entries left as drafts');
ok(/Bank accounts not reconciled/.test(await page.locator('main').innerText()), 'and bank accounts nobody has reconciled for the month (BF-08)');
ok(/Payables against approved invoices\s*Agree/.test(await page.locator('main').innerText()), 'and whether payables agree with the invoices behind them');
ok(/Nothing in the way/.test(await page.locator('main').innerText()), 'and says when everything on the district\'s month-end list is clear');
ok(/Funds out of balance/.test(await page.locator('main').innerText()), 'and funds that do not balance');
ok(/budget side of the books/.test(await page.locator('main').innerText()), 'The budget ledger still says which side of the books it is');
ok(/Cash is checked against the bank/.test(await page.locator('main').innerText()), 'and points at the reconciliation screen now that it exists');
await page.click('#close');
ok(/Close the month/.test(await page.locator('#dlg .rec').innerText()), 'Month-end close shows a checklist and a recommendation');
if (process.env.SHOT) await page.screenshot({ path: process.env.SHOT + '-close.png' });
await page.click('#dlg .choices [data-opt]'); await settled();
ok(await page.evaluate(() => window.__calls.some(c => c.fn === 'close_period' && c.params.p_month === '2026-10-01')), 'Closing the month goes to the server');
await page.goto(base + '/#/business_office/overview'); await settled();
ok((await page.locator('main').innerText()).includes('Construction pay applications needing action'), 'The overview keeps bond-funded pay applications apart from the operating budget');
if (process.env.SHOT) await page.screenshot({ path: process.env.SHOT + '-overview.png' });
await page.goto(base + '/#/business_office/accounts-payable'); await settled();
await page.click('#enter');
await page.waitForSelector('#ebf');   // the bill form of 0605: an order, or a kind of bill and one account or several
await page.fill('#ebf input[name=n]', 'INV-42'); await page.fill('#ebf input[name=m]', '1234.50');
await page.selectOption('#ebf select[name=v]', 'V-COASTAL'); await page.selectOption('#ebf select[name=po]', { index: 1 }); await page.selectOption('#ebf select[name=whole]', 'yes');
await page.click('#ebf button.primary');
await page.waitForFunction(() => window.__calls.some(c => c.fn === 'enter_invoice'));
const inv = (await calls('enter_invoice'))[0].params;
ok(inv.p_invoice_no === 'INV-42' && inv.p_amount === 1234.5, 'Entering an invoice sends it to enter_invoice');
await page.click('[data-tab="All bills"]'); await page.waitForSelector('#aplist tbody tr');
ok((await page.locator('main tbody tr').count()) >= 7, 'The All tab shows every invoice');

// Business Office: the role switcher changes who is acting
await page.selectOption('#role', { label: 'AP Clerk' });
await page.waitForFunction(() => window.__calls.filter(c => c.fn === 'start_demo').at(-1).params.p_persona === 'bo_ap_clerk');
await settled();
ok(/Demo AP Clerk/.test(await page.textContent('.actas')), 'Switching role signs in as the clerk');
// UX-02: anyone but a finance chief opens Business and Finance on what needs them; each tile counts the list behind it.
await page.goto(base + '/#/business_office/overview'); await settled();
ok(/What needs you today/.test(await page.locator('main').innerText()) && !/Budget by account/.test(await page.locator('main').innerText()),
   'The clerk sees what needs them instead of the tiles');
const needTiles = await page.locator('main .needs .kpi').evaluateAll(ks => ks.map(k => [k.querySelector('.kl').textContent, +k.querySelector('.kv').textContent]));
const needRows = await page.locator('main tbody tr').evaluateAll(rs => rs.map(r => r.querySelector('td').textContent));
ok(needTiles.length === 2 && needTiles.every(([k, n]) => needRows.filter(x => x === k).length === n), 'Each tile\'s count equals the rows of that kind in the list');
ok(/3 days left/.test(await page.locator('main').innerText()), 'An invoice counts down to its prompt-payment day');
await page.click('#fullov'); await settled();
ok(/Budget by account/.test(await page.locator('main').innerText()), 'and the whole overview is one click away');

// Work orders: create one, open one, update it
await page.goto(base + '/#/work_orders/work-orders'); await settled();
ok((await page.locator('main tbody tr').count()) >= 10, 'Work orders lists the demo work');
await page.click('#new'); await page.fill('#dlgform input[name=t]', 'Broken window'); await page.click('#dlgform button.primary');
await page.waitForFunction(() => window.__calls.some(c => c.fn === 'create_work_order'));
ok((await calls('create_work_order'))[0].params.p_title === 'Broken window', 'New work order goes to create_work_order');
await page.click('main [data-wo]');
await page.waitForSelector('#upd');
await shot('work-order-detail');
await page.selectOption('#upd select[name=s]', 'Completed'); await page.fill('#upd input[name=n]', 'Fixed');
await page.click('#upd button.primary');
await page.waitForFunction(() => window.__calls.some(c => c.fn === 'update_work_order'));
ok((await calls('update_work_order'))[0].params.p_status === 'Completed', 'Updating a work order sends the new status');

// One work order for a whole district (0360): the list pages on the server, and labor, vendor work and messages are on the order
await page.goto(base + '/#/work_orders/overview'); await settled();
await page.locator('[data-only]').first().click(); await page.waitForSelector('#wofind'); await settled();
await page.fill('#wofind input[name=q]', 'light'); await page.click('#wofind button');
await page.waitForFunction(() => window.__calls.some(c => c.fn === 'work_orders_list' && c.params.p_filter.q === 'light'));
ok(true, 'The work order list asks the server to filter'); await settled();
await page.click('main [data-wo]'); await page.waitForSelector('#labor'); await shot('work-order-labor-vendor');
ok(/pay comes from the time clock/.test(await page.textContent('#dlg')), 'The work order says its hours are not a timesheet');
await page.fill('#labor input[name=h]', '1:30'); await page.click('#labor button.ghost:has-text("Add hours")');
await page.waitForFunction(() => window.__calls.some(c => c.fn === 'log_work_order_labor'));
ok((await calls('log_work_order_labor'))[0].params.p_minutes === 90, 'Hours go in as minutes'); await settled();
await page.click('main [data-wo]'); await page.waitForSelector('#tovendor'); await page.click('#tovendor'); await page.waitForSelector('#dlgform select[name=u]'); await page.click('#dlgform button.primary');
await page.waitForFunction(() => window.__calls.some(c => c.fn === 'send_work_to_vendor'));
{ const v = (await calls('send_work_to_vendor'))[0].params; ok(!!v.p_po !== !!v.p_contract_key, 'Vendor work goes under one order or one contract'); } await settled();
await page.goto(base + '/#/work_orders/parts'); await settled(); await shot('parts-places');
ok(/Truck 7/.test(await page.textContent('main')), 'Parts lists the truck as a place');
await page.click('[data-yes]'); await page.waitForFunction(() => window.__calls.some(c => c.fn === 'decide_stock_count')); ok(true, 'A second person approves a count'); await settled();
await page.goto(base + '/#/work_orders/asbestos-and-pests'); await settled(); await shot('asbestos-register');
ok(/Boiler room/.test(await page.textContent('main')), 'The register says where asbestos is');
await page.click('.tabs button:has-text("Pests")'); await page.waitForSelector('[data-sign]'); await shot('pest-register');
await page.click('.tabs button:has-text("Rules")'); await page.waitForFunction(() => /UNVERIFIED — LEGAL REVIEW REQUIRED/.test(document.querySelector('main').textContent)); ok(true, 'A rule that was not confirmed says so');

// Inspections: record one
await page.goto(base + '/#/work_orders/inspections'); await settled();
await page.click('[data-ins]'); await page.waitForSelector('#insp');
for (const i of await page.locator('#insp input[value="pass"]').all()) await i.check();   // every item starts unanswered (0821)
for (const i of await page.locator('#insp input[required]:not([type="radio"])').all()) await i.fill('20x25x2');
await page.click('#insp button.primary');
await page.waitForFunction(() => window.__calls.some(c => c.fn === 'record_inspection'));
ok(Object.keys((await calls('record_inspection'))[0].params.p_results).length > 0, 'Recording an inspection sends each checklist answer');

// Rentals: close out an event that is over (0373), approve a request; the renter sees the portal only
await page.goto(base + '/#/facility_rentals/requests'); await settled();
await page.click('[data-tab="To close out"]'); await page.waitForSelector('main [data-close]');
await page.click('[data-close]');
ok(/nothing is paid from here/.test(await page.locator('#dlg').innerText()) && await page.locator('#dlgform label').count() === 4, 'Closing out asks how the space was left, extra hours and damage, and says nothing is paid from here');
await page.fill('#dlgform input[name=h]', '1'); await page.click('#dlgform button.primary');
await page.waitForFunction(() => window.__calls.some(c => c.fn === 'close_out_rental'));
ok((await calls('close_out_rental'))[0].params.p_extra_hours === 1, 'Closing out sends the extra hours');
await page.click('[data-tab="Closed out"]'); await page.waitForFunction(() => /Waiting for Finance/.test(document.querySelector('main').innerText));
ok(true, 'A closed event says its deposit is waiting for Finance');
await page.click('[data-tab="Requested"]'); await page.waitForSelector('main [data-ok]');
await page.click('[data-ok]');
await page.waitForFunction(() => window.__calls.some(c => c.fn === 'approve_reservation'));
ok(true, 'Approving a booking calls approve_reservation');
await page.selectOption('#role', { label: 'Outside renter' });
await page.waitForFunction(() => document.querySelectorAll('#nav a').length === 2);
await settled();
ok(await page.locator('#nav a').allTextContents().then(t => t.join() === 'Book a venue,My bookings'), 'The renter sees only the renter portal');
await page.click('#new'); await page.fill('#dlgform input[name=e]', 'Practice'); await page.click('#dlgform button.primary');
await page.waitForFunction(() => window.__calls.some(c => c.fn === 'request_reservation'));
ok(!('p_org' in (await calls('request_reservation'))[0].params), 'A renter request does not choose the organization');

// Forms (0376): what waits, who answered, one answer, a flagged version, and making one
await page.goto(base + '/#/campus/forms'); await settled();
ok(/Approve an answer: Classroom equipment request/.test(await page.textContent('main')) && /Asks for private facts/.test(await page.textContent('main')), 'Forms: what waits for you comes first, and a form with private questions says so'); await shot('forms');
await page.goto(base + '/#/campus/forms?r=f7600000-0000-0000-0000-000000000001'); await page.waitForSelector('main [data-paper]');
{ const t = await page.textContent('main'); ok(/No answer/.test(t) && /changed since/.test(t) && !/inhaler/i.test(t), 'Forms: the list shows who answered, who has not and a change of mind, and holds no answer'); }
ok(await page.locator('main [data-tdl]').count() === 0, 'Forms: student answers have no download'); await shot('forms-answers');
await page.click('main .kpis a[href$="s=No%20answer"]'); await page.waitForFunction(() => /s=No/.test(location.hash) && !/changed since/.test(document.querySelector('main').textContent)); await settled();
ok(!/changed since/.test(await page.textContent('main')), 'Forms: a number opens the students behind it');
await page.goto(base + '/#/campus/forms?a=x'); await page.waitForSelector('#dec'); await page.fill('#dec textarea[name=n]', 'How many students?'); await page.click('#no');
await page.waitForFunction(() => window.__calls.some(c => c.fn === 'decide_form_answer'));
ok((await calls('decide_form_answer'))[0].params.p_approve === false, 'Forms: an answer is sent back with a note');
await page.goto(base + '/#/campus/forms?v=x'); await page.waitForSelector('#dec input[name=r]');
ok(/Private: health/.test(await page.textContent('main')) && /Shows only when/.test(await page.textContent('main')), 'Forms: the approver sees which questions are private and when a question shows');
await page.check('#dec input[name=r]'); await page.click('#dec button.primary'); await page.waitForFunction(() => window.__calls.some(c => c.fn === 'decide_form'));
ok((await calls('decide_form'))[0].params.p_read_flags === true, 'Forms: approving says the private questions were read');
await page.goto(base + '/#/campus/forms?f=x'); await page.waitForSelector('#fill');
await page.check('#fill input[value="Something else"]');
ok(await page.locator('[data-ask=other]').isVisible(), 'Forms: a question shows once the answer it depends on is given');
await page.goto(base + '/#/campus/forms'); await page.waitForSelector('#new'); await page.click('#new'); await page.waitForSelector('#build');
await page.fill('[name=title]', 'Lost keys'); await page.fill('[name=s0q0l]', 'Which door?'); await page.selectOption('[name=s0q0k]', 'choice'); await page.waitForSelector('[name=s0q0c]');
await page.fill('[name=s0q0c]', 'Front\nBack'); await page.click('#build button.primary'); await page.waitForFunction(() => window.__calls.some(c => c.fn === 'save_form'));
ok((await calls('save_form'))[0].params.p.sections[0].questions[0].choices.length === 2, 'Forms: a new form is saved with its question and choices');

// Student Records: transfers and teams (0374)
await page.goto(base + '/#/student_records/transfers'); await settled();
ok(/moves only after the family says yes/.test(await page.textContent('main')) && !/dual language/.test(await page.textContent('main')), 'Transfers: the list never shows why a family asked');
await page.click('main [data-decide]'); await page.waitForSelector('#tdec');
ok(/dual language/.test(await page.locator('#dlg').innerText()) && /Opening this was logged/.test(await page.locator('#dlg').innerText()), 'Transfers: the reason opens for the person who decides, and says the opening was logged');
await page.fill('#tdec input[name=on]', '2027-08-12'); await page.fill('#tdec textarea[name=why]', 'There is a seat.'); await page.click('#tdec button.primary');
await page.waitForFunction(() => window.__calls.some(c => c.fn === 'decide_transfer'));
ok((await calls('decide_transfer'))[0].params.p_approve === true, 'Transfers: an offer is sent with its reason and first day');
await page.goto(base + '/#/student_records/athletics'); await settled();
await page.click('main [data-team]'); await page.waitForSelector('#back');
{ const t = await page.textContent('main');
  ok(/Expired/.test(t) && /Missing/.test(t) && /UNVERIFIED/.test(t) && /No grade is shown here/.test(t), 'Athletics: a team shows what is on file, says the state rules are unverified, and shows no grade'); }

// Check-out (0378): who has what, a cart out and in, the count, and the district's lists. Student Records and Technology share it
await page.goto(base + '/#/student_records/check-out'); await settled();
{ const t = await page.textContent('main'); ok(/Theo Marsh/.test(t) && /Was due/.test(t) && /Nothing is charged here/.test(t), 'Check-out: students who left come first, late items are marked, and nothing is charged'); }
await page.click('#out'); await page.waitForSelector('#cls');
await page.selectOption('#cls', { index: 1 }); await page.waitForFunction(() => /Next scan goes to/.test(document.querySelector('main').textContent));
await page.fill('#tag', 'CB-RBE-0514'); await page.press('#tag', 'Enter'); await page.waitForSelector('main [data-rm]');
await page.click('#go'); await page.waitForFunction(() => window.__calls.some(c => c.fn === 'check_out'));
{ const p = (await calls('check_out'))[0].params; ok(p.p_lines.length === 1 && p.p_lines[0].code === 'CB-RBE-0514' && p.p_lines[0].accessories.includes('Charger') && p.p_due === null, 'Check-out: a scan and Enter gives the item to the next student in the class'); }
await page.click('#cback'); await page.waitForSelector('#in'); await page.click('#in'); await page.waitForSelector('#tag');
await page.fill('#tag', 'CB-RBE-0501'); await page.press('#tag', 'Enter'); await page.waitForSelector('main [data-cond]');
await page.selectOption('main [data-cond]', 'Damaged'); await page.uncheck('main [data-back]'); await page.click('#go'); await page.waitForSelector('main [data-dam]');
ok((await calls('check_in'))[0].params.p_lines[0].condition === 'Damaged' && /Not back: Charger/.test(await page.textContent('main')), 'Check-in: the condition and what did not come back are sent, and damage can be recorded next');
await page.click('#cback'); await page.waitForSelector('main [data-count]'); await page.click('main [data-count]'); await page.waitForSelector('#close');
ok(/Belongs somewhere else/.test(await page.textContent('main')) && /Missing/.test(await page.textContent('main')), 'Count: what is missing and what belongs somewhere else, with a person who didn’t count to close it');
await page.goto(base + '/#/technology/check-out'); await settled(); await page.click('#lists'); await page.waitForSelector('#ntitle');
ok(/Who in Technology covers which campus/.test(await page.textContent('main')) && /UNVERIFIED/.test(await page.textContent('main')), 'Lists: titles, prices, and the campuses each person in Technology covers');

// Projects: open a project
await page.goto(base + '/#/projects/projects'); await settled();
await page.click('[data-p="CP-DEMO1"]');
await page.waitForFunction(() => /CP-DEMO1/.test(document.querySelector('main h1').textContent));
ok((await page.locator('main .phases span.on').textContent()) === 'Construction', 'Project detail shows phase, budget lines and commitments');
await shot('project-detail');
for (const t of ['Contracts', 'Change orders', 'Pay applications', 'RFIs and submittals']) {
  await page.click(`[data-tab="${t}"]`);
  await page.waitForFunction(x => document.querySelector('.tabs button.on')?.textContent === x, t);
  ok((await page.locator('main .notice').count()) === 0 && (await page.locator('main tbody tr').count()) > 0, `Project detail: ${t} tab shows records`);
}
await shot('project-contracts');
await page.click('[data-tab="Contracts"]'); await page.click('main [data-cc]'); await page.waitForSelector('#dlg h3');
ok(/Schedule of values/.test(await page.textContent('#dlg')) && /25% cap/.test(await page.textContent('#dlg')), 'A contract shows its schedule of values and the 25 percent rule');
await shot('contract-dialog');
await page.click('#dlg .x');

// Change orders: one that needs the Board asks for the board action
await page.goto(base + '/#/projects/change-orders'); await settled();
await page.click('[data-coa]');
await page.waitForFunction(() => window.__calls.some(c => c.fn === 'approve_change_order'));
ok((await calls('approve_change_order'))[0].params.p_id, 'Approving a change order calls approve_change_order');
// Pay applications: enter one against the schedule of values
await page.goto(base + '/#/projects/pay-applications'); await settled();
await shot('pay-applications');
await page.click('#new'); await page.waitForSelector('#pa');
await page.fill('#pa input[name^="t_"] >> nth=0', '125000');
await page.click('#pa button.primary');
await page.waitForFunction(() => window.__calls.some(c => c.fn === 'submit_pay_app'));
const pa = (await calls('submit_pay_app'))[0].params;
ok(pa.p_lines.length === 1 && pa.p_lines[0].this_period === 125000, 'A pay application sends only the lines billed this period');
await page.goto(base + '/#/projects/board-report'); await settled();
ok((await page.locator('main .report tbody tr').count()) > 0, 'The board report lists the month’s change orders and budget adjustments');
await shot('board-report');

// Screens the server describes once for the website and the phone (0450 on): figures, steps, a drawing, a schedule, a map, and the
// contractor's own page. The answers are recorded from the demo (app/tests/shared-screen-fixtures.js).
{ const last = async fn => (await calls(fn)).at(-1)?.params, dlg = () => page.textContent('#dlg');
  await page.goto(base + '/#/business_office/forecast'); await settled();
  ok(await page.locator('main .sschart svg path.s').count() >= 1 && await page.locator('main .kpi, main .kpis > *').count() >= 2, 'Forecast: the screen draws its lines and its figures');
  await shot('forecast');
  await page.goto(base + '/#/projects/site-items'); await settled();
  await page.click('main button.primary[data-act]'); await page.waitForSelector('#dlg form');
  await page.click('#dlg form button.primary');
  ok((await calls('save_field_item')).length === 0 && await page.locator('#dlg[open] form').count() === 1, 'Site items: a step with something missing is not sent');
  await page.fill('#dlg [name="p_title"]', 'Loose handrail'); await page.click('#dlg form button.primary');
  await page.waitForFunction(() => window.__calls.some(c => c.fn === 'save_field_item'));
  { const i = await last('save_field_item'); ok(i.p_title === 'Loose handrail' && /^[0-9a-f-]{36}$/.test(i.p_client || ''), 'Site items: an item is sent once, under its own reference'); }
  await page.goto(base + '/#/projects/drawings?ref=sheet%3Aone'); await page.waitForSelector('main .dwpin', { state: 'attached', timeout: 30000 });
  ok(await page.locator('main .dw canvas').count() === 1 && await page.locator('main .dwpin').count() >= 1, 'Drawings: a sheet opens with its pins over it');
  await page.click('main [data-tool="pin"]'); { const b = await page.locator('main .dwpage svg').boundingBox(); await page.mouse.click(b.x + b.width / 2, b.y + Math.min(120, b.height / 2)); }
  await page.waitForSelector('#dlg form'); await page.evaluate(() => { for (const f of document.querySelectorAll('#dlg [required]')) { f.value = f.tagName === 'SELECT' ? [...f.options].map(o => o.value).find(Boolean) : 'Which way does the door swing?'; } });
  await page.click('#dlg form button.primary'); await page.waitForFunction(() => window.__calls.some(c => c.fn === 'add_drawing_mark'));
  { const m = await last('add_drawing_mark'); ok(m.p_kind === 'pin' && Math.abs(m.p_points[0][0] - .5) < .02 && m.p_points[0][1] > 0 && m.p_points[0][1] < 1, 'Drawings: a pin keeps its place as a share of the page'); }
  await shot('drawing');
  await page.goto(base + '/#/projects/schedule'); await settled();
  ok(await page.locator('main .sstime .was').count() >= 1 && await page.locator('main .sstime .today').count() === 1, 'Schedule: the dates that matter are drawn, with today and the day each was first set for');
  await shot('schedule');
  await page.click('main button.primary[data-act]'); await page.waitForSelector('#dlg input[type=file]');
  await page.setInputFiles('#dlg input[type=file]', { name: 'roof.xer', mimeType: 'text/plain', buffer: Buffer.from('ERMHDR\t19.12\n%T\tTASK\n') });
  await page.click('#dlg form button.primary'); await page.waitForFunction(() => window.__calls.some(c => c.fn === 'load_schedule'));
  { const l = await last('load_schedule'); ok(l.p_file === 'roof.xer' && l.p_text.startsWith('ERMHDR') && /^\d{4}-\d\d-\d\d$/.test(l.p_as_of), 'Schedule: the file is read here and its words go to the server'); }
  await page.goto(base + '/#/projects/capital-plan'); await settled();
  ok(/Left out/.test(await page.textContent('main')) && /does not fit the money/.test(await page.textContent('main')), 'Capital plan: what the money does not cover is on the screen');
  await shot('capital-plan');
  await page.goto(base + '/#/projects/facility-plan'); await settled();
  ok(/does not say whether a plan meets the rule/.test(await page.textContent('main')) && !/\bcompli(es|ant)\b/i.test(await page.textContent('main')), 'Facility plan: it lists what is missing and never says a plan complies');
  await page.goto(base + '/#/student_records/attendance-areas?ref=AM-101'); await settled();
  await page.waitForSelector('[data-areas] .smhint', { state: 'attached' });
  await page.waitForFunction(() => document.querySelector('[data-areas] canvas') || !document.querySelector('.smmap'), null, { timeout: 20000 }).catch(() => {});
  ok(/moves no student/.test(await page.textContent('main')) && /Who would change campus/.test(await page.textContent('main')), 'Attendance areas: a what-if says that it moves no student, and who would change campus');
  if (await page.locator('[data-areas] canvas').count()) {
    ok(!await page.locator('[data-areas] [data-done]').isVisible(), 'Attendance areas: finishing an area is not offered before one is begun');
    await page.waitForTimeout(1500); await page.click('[data-areas] [data-go]'); await page.locator('.smmap').scrollIntoViewIfNeeded(); await page.waitForTimeout(300); const b = await page.locator('[data-areas] canvas').boundingBox();
    for (const [x, y] of [[.3, .3], [.6, .3], [.6, .6]]) { await page.mouse.click(b.x + b.width * x, b.y + b.height * y); await page.waitForTimeout(400); }
    ok(/3 corners/.test(await page.textContent('.smhint')), 'Attendance areas: each press on the map adds a corner'); await shot('attendance-areas');
    await page.click('[data-areas] [data-done]'); await page.waitForSelector('#dlg form'); await page.selectOption('#dlg [name="p_campus"]', { index: 1 }); await page.click('#dlg form button.primary');
    await page.waitForFunction(() => window.__calls.some(c => c.fn === 'save_attendance_area'));
    { const m = await last('save_attendance_area'); ok(m.p_shape.length === 3 && m.p_shape.every(([la, lo]) => la > 30 && la < 32 && lo < -96 && lo > -98), 'Attendance areas: a drawn area goes to the server as its corners, latitude first'); }
  } else ok(/without it|could not/.test(await page.textContent('.smhint')), 'Attendance areas: with no map the screen says so and carries on');
  await page.goto(base + '/#/d/demo/contractor'); await page.waitForSelector('.cptabs');
  ok(/Riverbend Elementary renovation/.test(await page.textContent('.hero h1')) && await page.locator('.cptabs a').count() === 9, 'Contractors: a firm\'s page opens on its own contract');
  await page.click('.cptabs a:text-is("Closeout")'); await page.waitForFunction(() => /still owes the district/.test(document.querySelector('#cpage')?.textContent || ''));
  ok(!/Accept it|Hand the equipment/.test(await page.textContent('#cpage')) && await page.locator('#cpage [data-act]').count() >= 1, 'Contractors: it can send what it owes and decide none of it');
  await shot('contractor');
  // Vendors, agreed prices and a cart (0619, 0620)
  await page.goto(base + '/#/d/demo/vendor'); await page.waitForSelector('.cptabs');
  ok(/Coastal HVAC Supply/.test(await page.textContent('.hero h1')) && /PO-2304/.test(await page.textContent('#vpage')), 'Vendors: a firm\'s page opens on its own orders'); await shot('vendor');
  await page.click('.cptabs a:text-is("Invoices and payments")'); await page.waitForFunction(() => /With Accounts Payable/.test(document.querySelector('#vpage')?.textContent || ''));
  ok(/CH-20418/.test(await page.textContent('#vpage')) && await page.locator('#vpage .cphead [data-act]').count() === 1, 'Vendors: it sees where each invoice is, and can send one');
  await page.goto(base + '/#/campus/shop'); await settled();
  ok(/Air filter/.test(await page.textContent('main')) && /Send the cart/.test(await page.textContent('main')), 'Shop: a cart with agreed prices, ready to send'); await shot('shop');
  await page.locator('main button:text-is("Send the cart")').first().click(); await page.waitForSelector('#dlg form [name="p_title"]'); await page.fill('#dlg [name="p_title"]', 'Spring filters');
  ok(!!(await page.inputValue('#dlg [name="p_department"]')), 'Shop: the person\'s own department is filled in');
  await page.click('#dlg form button.primary'); await page.waitForFunction(() => window.__calls.some(c => c.fn === 'send_cart')); await settled();
  await page.goto(base + '/#/business_office/accounts-payable'); await page.waitForSelector('#inbox'); await page.click('#inbox'); await page.waitForSelector('#dlg [data-pick]');
  ok(await page.locator('#dlg [data-pick]').count() === 1 && /1 more needs a look/.test(await page.textContent('#dlg')), 'Accounts payable: bills that agree with their order are entered in a stack, and the odd one is named');
  await page.click('#dlg [data-all]'); await page.click('#dlg [data-go]'); await page.waitForFunction(() => window.__calls.some(c => c.fn === 'enter_inbox_invoices')); await settled();
  await page.goto(base + '/#/business_office/purchase-orders'); await page.waitForSelector('#rcvstack'); ok(true, 'Purchase orders: orders that came in whole are received in a stack');
  // The order goes to the vendor, and the vendor's page needs no sign-in (0805)
  await page.locator('[data-send]').first().click(); await page.waitForSelector('#dlg form [name="e"]');
  ok(await page.inputValue('#dlg [name="e"]') === 'orders@coastal.example' && /Opened Dec 21, 2026/.test(await page.textContent('#dlg')), 'Purchase orders: the vendor\'s order contact is filled in, and each time it was sent is shown');
  await page.click('#dlg form button.primary'); await page.waitForFunction(() => window.__calls.some(c => c.fn === 'send_order_to_vendor')); await page.waitForSelector('#dlg a[href^="/#/d/demo/vendor/order/"]');
  await page.goto(base + '/#/d/demo/vendor/order/a0000000-0000-0000-0000-000000000001.' + 'f'.repeat(64)); await page.waitForSelector('#oprint');
  ok(/PO-9001/.test(await page.textContent('.hero h1')) && /Air filter 20 x 25 x 2/.test(await page.textContent('#app')) && /Total \$192\.50/.test(await page.textContent('#app')), 'A vendor\'s link opens the order, ready to print'); await shot('vendor-order');
  await page.goto(base + '/#/business_office/price-lists'); await settled();
  ok(/Lone Star School Supply/.test(await page.textContent('main')) && /Vendors' own sites/.test(await page.textContent('main')), 'Price lists: each vendor\'s list, and its own site switched off'); await shot('price-lists');
  await page.goto(base + '/#/business_office/vendor-sign-ins'); await settled();
  ok(/Call first/.test(await page.textContent('main')) && /Renata Solis/.test(await page.textContent('main')), 'Vendor sign-ins: a change of bank says to call first'); await shot('vendor-sign-ins');
  await page.goto(base + '/#/d/demo/bids'); await page.waitForFunction(() => /Stadium lighting/.test(document.querySelector('#cpage')?.textContent || ''));
  ok(/Brightline Electrical/.test(await page.textContent('.hero h1')) && /Stadium lighting/.test(await page.textContent('#cpage')), 'Bids: a firm sees what is out for bid');
  await page.goto(base + '/#/d/demo/bids?ref=SOL-DEMO-2'); await page.waitForFunction(() => /What to send/.test(document.querySelector('#cpage')?.textContent || ''));
  ok(/Get the addendum/.test(await page.textContent('#cpage')) && !/Seal and send your bid/.test(await page.textContent('.cphead')) && !/398,?400|Pecan/.test(await page.textContent('#cpage')), 'Bids: a firm takes the addendum before it can send, and sees no other firm');
  await shot('bids-firm');
  await page.goto(base + '/#/business_office/sealed-bids?ref=SOL-DEMO-4'); await settled();
  ok(/Bids, lowest first/.test(await page.textContent('main')) && /88,750/.test(await page.textContent('main')), 'Sealed bids: once two people open them, they show lowest first');
  await shot('sealed-bids');
  // Hiring at volume, contracts, pay plans, and every employee's My job (0570 to 0575)
  await page.goto(base + '/#/hr/hiring-desk'); await settled();
  ok(/Nadia Farrow/.test(await page.textContent('main')) && /34 to screen/.test(await page.textContent('main')), 'Hiring desk: the offer that waits and the applicants to screen are on it');
  await shot('hiring-desk');
  await page.goto(base + '/#/hr/contracts'); await settled();
  ok(/Waiting for a signature/.test(await page.textContent('main')), 'Contracts: the season shows each stage'); await shot('contracts-season');
  await page.goto(base + '/#/hr/pay-plans'); await settled();
  ok(/Compared with now/.test(await page.textContent('main')), 'Pay plans: a plan says what it costs beside now'); await shot('pay-plans');
  // Raise options, benefits and the 1095-C (0616 to 0618)
  await page.goto(base + '/#/hr/raise-options'); await settled();
  ok(/Side by side/.test(await page.textContent('main')) && /3 percent/.test(await page.textContent('main')) && /What a person would earn/.test(await page.textContent('main')), 'Raise options: three ways to raise pay side by side'); await shot('raise-options');
  await page.goto(base + '/#/hr/benefits'); await settled();
  ok(/Paper needed/.test(await page.textContent('main')), 'Benefits: a new baby comes first, with the paper still to see'); await shot('benefits');
  await page.goto(base + '/#/hr/health-coverage-forms'); await settled();
  ok(/For Form 1094-C/.test(await page.textContent('main')) && /Turned it down/.test(await page.textContent('main')), '1095-C: the months that do not add up are named'); await shot('health-coverage-forms');
  await page.goto(base + '/#/business_office/benefit-deductions'); await settled();
  ok(/took too little/.test(await page.textContent('main')) && /no pay group yet/.test(await page.textContent('main')), 'Benefit deductions: what Payroll settles by hand is listed'); await shot('benefit-deductions');
  await page.goto(base + '/#/campus/my-benefits'); await settled(); await shot('my-benefits');
  ok(/Robin Teacher/.test(await page.textContent('main')) && /Not chosen yet/.test(await page.textContent('main')), 'My benefits: what is chosen, who it covers and what is left');
  await page.locator('main button:text-is("Choose")').first().click(); await page.waitForSelector('#dlg form [name="pick"]'); await page.selectOption('#dlg [name="pick"]', 'none|'); await page.click('#dlg form button.primary'); await page.waitForFunction(() => window.__calls.some(c => c.fn === 'choose_my_benefit'));
  ok((await last('choose_my_benefit')).p_plan === 'none' && (await last('choose_my_benefit')).p_kind === 'Dental', 'My benefits: turning a plan down is one choice on the list'); await settled();
  await page.goto(base + '/#/campus/my-job'); await settled(); await shot('my-job');
  await page.click('main button:has-text("Sign my contract")'); await page.waitForSelector('#dlg form'); await page.click('#dlg form button.primary');
  ok((await calls('answer_my_contract')).length === 0, 'My job: a contract is not signed without a name');
  await page.fill('#dlg [name="p_name"]', 'Demo Teacher'); await page.click('#dlg form button.primary'); await page.waitForFunction(() => window.__calls.some(c => c.fn === 'answer_my_contract'));
  ok((await last('answer_my_contract')).p_name === 'Demo Teacher', 'My job: it is signed with the name they typed'); await settled();
  await page.evaluate(() => { window.__answers = { contract_paper: { allowed: true, title: 'Contract', blocks: [{ k: 'h1', x: 'Employment contract' }, { k: 'p', x: 'Demo wording only.' }], files: [] } }; });
  await page.click('main button:has-text("Print my contract")'); await page.waitForSelector('#ppback');
  ok(/Demo wording only/.test(await page.textContent('body')), 'My job: the contract opens as a paper to print');
  await page.click('#ppback'); await page.waitForSelector('main button:has-text("Sign my job description")'); await page.evaluate(() => { window.__answers = undefined; });
}

// HR leave: approve a request from the queue; an absence explains how it was counted
await page.goto(base + '/#/hr/leave'); await settled();
ok((await page.locator('main tbody tr').count()) > 0, 'Leave lists the requests waiting for a decision');
await page.click('main [data-yes]');
await page.waitForFunction(() => window.__calls.some(c => c.fn === 'approve_absence'));
ok(!!(await calls('approve_absence'))[0].params.p_id, 'Approving an absence calls approve_absence');
await page.click('[data-tab="Balances"]'); await settled();
ok((await page.locator('main tbody tr').count()) > 10, 'The Balances tab shows each employee\'s leave');
await shot('hr-leave');

// HR time: approve last week's timesheet; the kiosk punches with the clock key, an employee ID and a PIN
await page.goto(base + '/#/hr/time'); await settled();
ok((await page.locator('main tbody tr').count()) > 0, 'Time lists last week\'s timesheets waiting for approval');
await page.click('main [data-ok]');
await page.waitForFunction(() => window.__calls.some(c => c.fn === 'approve_timesheet'));
ok(!!(await calls('approve_timesheet'))[0].params.p_id, 'Approving a week calls approve_timesheet');
await page.goto(base + '/#/hr/kiosk'); await settled();
await page.fill('#kset input', 'DEMO-KIOSK'); await page.fill('#kpunch input[name=e]', 'DEMO-0019'); await page.fill('#kpunch input[name=p]', '2580');
await page.click('#kpunch button');
await page.waitForFunction(() => window.__calls.some(c => c.fn === 'kiosk_punch'));
const kp = (await calls('kiosk_punch'))[0].params;
ok(kp.p_employee_id === 'DEMO-0019' && kp.p_pin === '2580' && kp.p_key === 'DEMO-KIOSK', 'The kiosk sends the clock key, employee ID and PIN');
await shot('hr-kiosk');
await page.waitForSelector('#kask button');
await shot('hr-kiosk-jobs');
await page.click('#kask button:has-text("Saturday tutoring")');
await page.waitForFunction(() => window.__calls.filter(c => c.fn === 'kiosk_punch').length === 2);
ok((await calls('kiosk_punch'))[1].params.p_kind === 'In' && !!(await calls('kiosk_punch'))[1].params.p_job, 'Someone with a second job picks which one they are clocking in to');
await page.click('#kask button:has-text("Cancel")');
await page.fill('#kpunch input[name=e]', '23456789abcdef'); await page.click('#kpunch button');
await page.waitForFunction(() => window.__calls.filter(c => c.fn === 'kiosk_punch').length === 3);
ok((await calls('kiosk_punch'))[2].params.p_badge === '23456789ABCDEF' && !(await calls('kiosk_punch'))[2].params.p_employee_id, 'A scanned badge clocks in with no PIN typed');
// With no connection the kiosk asks in or out, keeps the punch encrypted, and sends it when the connection is back
await page.click('#kask button:has-text("Cancel")');
await page.evaluate(() => { window.__dropPunch = true; });
await page.fill('#kpunch input[name=e]', 'DEMO-0019'); await page.fill('#kpunch input[name=p]', '2580'); await page.click('#kpunch button');
await page.waitForSelector('#kask button:has-text("Clock in")'); await page.click('#kask button:has-text("Clock in")');
await page.waitForFunction(() => /1 punch kept/.test(document.querySelector('#kkept').textContent));
const keptRaw = await page.evaluate(() => new Promise(done => { const r = indexedDB.open('k12-kiosk'); r.onsuccess = () => { const q = r.result.transaction('punches').objectStore('punches').getAll(); q.onsuccess = () => { r.result.close(); done(JSON.stringify(q.result.map(x => ({ ...x, box: new TextDecoder().decode(x.box) })))); }; }; }));
ok(!/2580|DEMO-0019/.test(keptRaw), 'A kept punch holds no readable employee ID or PIN');
await shot('hr-kiosk-offline');
await page.evaluate(() => { window.__dropPunch = false; });
await page.goto(base + '/#/hr/time'); await settled(); await page.goto(base + '/#/hr/kiosk');
await page.waitForFunction(() => window.__calls.some(c => c.fn === 'kiosk_sync'));
const ks = (await calls('kiosk_sync'))[0].params;
ok(ks.p_punches.length === 1 && ks.p_punches[0].kind === 'In' && ks.p_punches[0].ref.length > 8 && !!ks.p_sent_at, 'When the connection is back the kiosk sends what it kept, with its own time');
await page.waitForFunction(() => document.querySelector('#kkept') && !document.querySelector('#kkept').textContent);

// Jobs and shifts: every tab, a request approved, a badge printed once
await page.goto(base + '/#/hr/jobs-and-shifts'); await settled();
ok(/Saturday tutoring/.test(await page.textContent('main')), 'Jobs and shifts lists extra duty');
await shot('hr-jobs');
for (const t of ['Accounts', 'Shifts', 'Places and badges', 'Comp time', 'Grant time']) { await page.click(`[data-tab="${t}"]`); await settled(); ok((await page.locator('main tbody tr').count()) > 0, `Jobs and shifts › ${t} shows its records`); await shot('hr-jobs-' + slug(t)); }
await page.click('[data-tab="Accounts"]'); await settled(); await page.click('#adds'); await page.waitForSelector('#dlgform');
await page.fill('#dlgform [name=acct]', 'SAL-AUX 60, T1-STAFF 40'); await page.click('#dlgform button.primary');
await page.waitForFunction(() => window.__calls.some(c => c.fn === 'save_pay_split'));
ok(JSON.stringify((await calls('save_pay_split'))[0].params.p_splits) === '[{"account":"SAL-AUX","percent":60},{"account":"T1-STAFF","percent":40}]', 'A split typed on one line is sent as accounts and percents');

// People leaving (0350): who is on notice, the notice form, and the two buttons that work at once
await page.goto(base + '/#/hr/positions'); await settled();
{ const t = await page.locator('main').innerText();
  ok(/People leaving/.test(t) && /Marcus Webb/.test(t) && /Name someone else/.test(t) && /Access paused/.test(t) && /People who left/.test(t), 'Positions shows who is leaving, paused and gone');
  ok(/Leaving Feb 2, 2027/.test(t), 'and the position they hold says so'); }
await shot('hr-leaving');
await page.click('[data-end="d1000000-0000-0000-0000-000000000005"]'); await page.waitForSelector('#dlgform');
ok(/Access ends at midnight at the end of that day/.test(await page.textContent('#dlgform')), 'The form says when access ends');
if (SHOTS) await page.screenshot({ path: join(SHOTS, 'hr-leaving-form.png') });
await page.fill('#dlgform [name=d]', '2027-01-29'); await page.click('#dlgform button.primary');
await page.waitForFunction(() => window.__calls.some(c => c.fn === 'record_departure_notice'));
ok((await calls('record_departure_notice'))[0].params.p_last_day === '2027-01-29', 'Notice is sent with the last day');
await settled(); await page.click('[data-end="d1000000-0000-0000-0000-000000000005"]'); await page.waitForSelector('#lv-now'); await page.click('#lv-now');
await page.waitForFunction(() => /End access now/.test(document.querySelector('dialog h2, dialog h3, #dlgform')?.closest('dialog')?.textContent || ''));
await page.click('#dlgform button.primary');
await page.waitForFunction(() => window.__calls.some(c => c.fn === 'end_access_now'));
ok((await calls('end_access_now'))[0].params.p_reason === 'Termination', 'End access now asks once more, then sends it');

// Attendance follow-up (0366): who reached a count, a step, a letter someone else approves, and the file nobody files for them.
// Switches the person and waits for that part of the screen to be drawn again
const sisAs = async (role, part, sel) => {
  if (await page.inputValue('#role') !== role) { await page.evaluate(p => document.querySelector(p)?.setAttribute('data-old', '1'), part); await page.selectOption('#role', role); }
  await page.waitForSelector(`${part}:not([data-old]) ${sel}`); await settled(); };
await page.goto(base + '/#/student_records/attendance'); await page.waitForSelector('#role'); await settled(); await sisAs('student_records_principal', '#followup', '[data-letter]');
{ const t = await page.locator('#followup').innerText();
  ok(/Walsh, Silas/.test(t) && /Nothing yet/.test(t) && /4 unexcused absences in 30 days: notice within 5 school days/.test(t) && /Made up for the demo/.test(t) && /UNVERIFIED — LEGAL REVIEW REQUIRED/.test(t),
     'Attendance lists who reached one of the district\'s counts, what was done and what is next, and marks what nobody confirmed'); }
await shot('student-records-attendance-follow-up');
await page.click('#followup tr:has-text("Meyer, Abel") button[data-kid]'); await page.waitForSelector('#dlg[open] #fstep');
ok(/a neighbor brings the student/.test(await page.textContent('#dlg')) && /this opening was logged/.test(await page.textContent('#dlg')), 'One student opens with every step and its note, and the opening is logged');
await page.click('#fstep'); await page.waitForSelector('#dlgform [name=note]'); await page.selectOption('#dlgform [name=kind]', 'Meeting'); await page.fill('#dlgform [name=note]', 'Met with the parent.'); await page.click('#dlgform button.primary');
await page.waitForFunction(() => window.__calls.some(c => c.fn === 'record_attendance_step'));
{ const c = (await calls('record_attendance_step'))[0].params; ok(c.p_kind === 'Meeting' && c.p_note === 'Met with the parent.' && c.p_next_on === null, 'A step is sent with what happened'); }
await page.waitForSelector('#dlg[open] #fstep'); await page.click('#dlg .x');
await page.click('#followup [data-letter]'); await page.waitForSelector('#dlg[open] #lok');
ok(/Dear Finn Morales/.test(await page.textContent('#dlg')) && /This wording: UNVERIFIED — LEGAL REVIEW REQUIRED/.test(await page.textContent('#dlg')) && await page.locator('#lprint, #lsent, #lmail').count() === 0, 'A draft letter says counsel hasn\'t read it, and can\'t be printed or sent before someone approves it');
if (SHOTS) await page.screenshot({ path: join(SHOTS, 'attendance-letter.png') });
await page.click('#lok'); await page.waitForFunction(() => window.__calls.some(c => c.fn === 'decide_attendance_letter'));
ok((await calls('decide_attendance_letter'))[0].params.p_decision === 'Approved', 'The principal approves it');
await page.waitForSelector('#dlg[open] #lok'); await page.click('#dlg .x');
await page.click('#followup [data-packet]'); await page.waitForSelector('#dlg[open] #pok');
ok(/K12 Stack does not file this/.test(await page.textContent('#dlg')) && /Attendance record printed by the campus: missing/.test(await page.textContent('#dlg')), 'The referral file names the paper it lacks and says a person files it');
await page.click('#dlg .x');
// The district's own counts: entered by one person, for someone else to confirm
await sisAs('student_records_director', '#followup', '#newlimit'); await page.click('#followup #newlimit'); await page.waitForSelector('#limform');
await page.fill('#limform [name=absences]', '3'); await page.fill('#limform [name=basis]', 'Board policy, adopted this year'); await page.click('#limform button.primary');
await page.waitForFunction(() => window.__calls.some(c => c.fn === 'save_student_limit'));
{ const p = (await calls('save_student_limit'))[0].params.p; ok(p.area === 'attendance' && p.kind === 'mark' && p.absences === '3' && p.step === 'Notice' && !('day_kind' in p), 'A count is entered with where it was read'); }
// Discipline limits (0367): what waits, what is due, and the paper asked for on the form that decides
await page.goto(base + '/#/student_records/discipline'); await settled(); await page.waitForSelector('#dlimits [data-ans]');
ok(/Removals waiting for an answer/.test(await page.textContent('#dlimits')) && /no more than 5 days for one incident/.test(await page.textContent('#dlimits')), 'Discipline shows the removal that waits and the limits in force');
await shot('student-records-discipline-limits');
await page.click('#dlimits [data-ans]'); await page.waitForSelector('#dlgform [name=n]'); await page.fill('#dlgform [name=n]', 'Use the lunch plan first.'); await page.click('#dlgform button.primary');
await page.waitForFunction(() => window.__calls.some(c => c.fn === 'decide_discipline_request'));
ok((await calls('decide_discipline_request'))[0].params.p_decision === 'Refused', 'The answer starts at no, and goes with its reason');
await sisAs('student_records_principal', '#dlimits', '[data-opn]');
await page.click('#dlimits [data-opn]'); await page.waitForSelector('#dlg[open] #iact');
ok(/Waiting: Reid Pham, Out-of-school suspension, 1 day\./.test((await page.textContent('#dlg')).replace(/\s+/g, ' ')), 'The incident says a removal is waiting');
await page.click('#iact'); await page.waitForSelector('#dlgform [name=pd0]'); await page.selectOption('#dlgform [name=action]', 'A04'); await page.fill('#dlgform [name=days]', '1');
await page.fill('#dlgform [name=pd0]', '2026-12-21'); await page.fill('#dlgform [name=pk0]', 'Front office file'); await page.click('#dlgform button.primary');
await page.waitForFunction(() => window.__calls.some(c => c.fn === 'assign_discipline_action'));
ok((await calls('assign_discipline_action'))[0].params.p_papers?.[0]?.kept_at === 'Front office file', 'The paper that must exist first is asked for and sent with the decision');
await settled();

// A district's bond page asks for that district, never whichever the server picks (0352)
await page.goto(base + '/#/public/smalltown-isd'); await page.waitForFunction(() => window.__calls.some(c => c.fn === 'public_bond_dashboard'));
ok((await calls('public_bond_dashboard')).at(-1).params.p_org === 'smalltown-isd', 'The bond page names its district');
// Campus roles (0351): a campus in the org chart, and a role given and ended on People
await page.goto(base + '/#/core/people'); await settled(); await page.click('#staff'); await page.waitForSelector('#dlgform');
{ const at = await page.$$eval('#dlgform [name=d] option', o => o.map(x => x.value));
  ok(at[0].startsWith('campus_') && at.includes('maintenance'), 'Give a role offers the campuses and the departments');
  await page.selectOption('#dlgform [name=d]', 'campus_rbe');
  const t = await page.$$eval('#dlgform [name=r] option', o => o.map(x => x.value));
  ok(t.includes('Teacher') && !t.includes('Director'), 'and a campus offers campus titles');
  await page.selectOption('#dlgform [name=d]', 'maintenance');
  ok((await page.$$eval('#dlgform [name=r] option', o => o.map(x => x.value))).includes('Director'), 'and a department its own'); }
if (SHOTS) await page.screenshot({ path: join(SHOTS, 'core-give-role.png') });
await page.selectOption('#dlgform [name=d]', 'campus_rbe'); await page.selectOption('#dlgform [name=r]', 'Teacher'); await page.click('#dlgform button.primary');
await page.waitForFunction(() => window.__calls.some(c => c.fn === 'staff_department'));
ok((await calls('staff_department'))[0].params.p_department === 'campus_rbe', 'A campus role is sent like a department\'s'); await settled();
await page.click('main [data-endrole]'); await page.waitForSelector('#dlgform'); await page.click('#dlgform button.primary');
await page.waitForFunction(() => window.__calls.some(c => c.fn === 'end_staff_role')); ok(true, 'and a role is ended from the same screen');
await page.goto(base + '/#/core/org-chart'); await settled(); await page.click('#campus'); await page.waitForSelector('#dlgform');
ok((await page.locator('#dlgform [name=loc] option').count()) > 0, 'Add campus offers the places on Shared records'); await page.click('#dlgcancel');

// HR relations: assign an investigation like a work order
await page.goto(base + '/#/hr/relations'); await settled();
ok((await page.locator('main tbody tr').count()) > 0, 'Relations lists discipline on its first tab');
await page.click('[data-tab="Investigations"]'); await settled();
await page.click('main [data-assign]'); await page.waitForSelector('#dlgform');
await page.click('#dlgform button.primary');
await page.waitForFunction(() => window.__calls.some(c => c.fn === 'assign_investigation'));
ok(!!(await calls('assign_investigation'))[0].params.p_investigator, 'Assigning an investigation sends the investigator');
await shot('hr-relations');

// My team: a supervisor approves the week, decides extra duty and confirms a time record; My HR signs one
await page.goto(base + '/#/campus/my-day'); await settled();
await page.selectOption('#role', 'campus_principal'); await settled();
await page.goto(base + '/#/campus/my-team'); await settled();
ok(/Weeks to approve/.test(await page.textContent('main')) && (await page.locator('main [data-jok]').count()) === 1, 'My team lists the weeks to approve and the extra duty to decide');
await shot('campus-my-team');
await page.click('main [data-jok]'); await page.waitForFunction(() => window.__calls.some(c => c.fn === 'decide_extra_duty'));
ok((await calls('decide_extra_duty'))[0].params.p_approve === true, 'Approving extra duty calls decide_extra_duty');
await page.click('main [data-gok]'); await page.waitForFunction(() => window.__calls.some(c => c.fn === 'confirm_grant_time'));
await page.goto(base + '/#/campus/subs'); await settled();
ok(/Days to confirm for pay/.test(await page.textContent('main')), 'Subs lists the substitutes\u2019 days to confirm for pay');
await shot('campus-sub-days');
await page.goto(base + '/#/campus/my-day'); await settled();
await page.selectOption('#role', 'campus_custodian'); await settled();
ok((await page.locator('#pjob option').count()) === 2, 'The time clock on My day asks which job');
await page.selectOption('#pjob', { index: 1 }); await page.click('#punch');
await page.waitForFunction(() => window.__calls.some(c => c.fn === 'punch' && c.params.p_job));
await shot('campus-clock');
await page.selectOption('#role', 'campus_teacher'); await settled();
await page.goto(base + '/#/campus/my-hr'); await settled();
await page.click('main [data-gsign]'); await page.waitForSelector('#dlgform'); await shot('campus-sign-time');
await page.click('#dlgform button.primary'); await page.waitForFunction(() => window.__calls.some(c => c.fn === 'sign_grant_time'));
ok(Object.keys((await calls('sign_grant_time'))[0].params.p_percents).length === 2, 'Signing a time record sends the percent for each account');

// Employee Stack: following "How my pay is figured" keeps the teacher in her own stack and role. It used to open the
// Human Resource Stack signed in as its default role, the Director of Human Resources.
await page.goto(base + '/#/campus/my-day'); await settled();
await page.selectOption('#role', 'campus_teacher'); await settled();
const before = (await calls('start_demo')).length;
await page.click('main a[href="#/campus/my-hr"]');
await page.waitForFunction(() => /#\/campus\/my-hr$/.test(location.href) && /My HR/.test(document.querySelector('main h1')?.textContent || ''));
ok(/My HR/.test(await page.textContent('main h1')), 'How my pay is figured opens My HR inside the Employee Stack');
ok(await page.inputValue('#role') === 'campus_teacher', 'Opening My HR keeps the teacher signed in as the teacher');
ok(!(await calls('start_demo')).slice(before).some(c => c.params.p_persona === 'hr_director'), 'Nothing on the teacher\'s pages signs her in as the Director of Human Resources');
ok(!/Pay rates|Positions|People/.test(await page.textContent('#nav')), 'The teacher\'s menu shows only her own screens');
// A link into a stack the person has no role in stays put instead of handing out that stack's default role
await page.evaluate(() => { const a = document.createElement('a'); a.href = '#/work_orders/requests'; a.textContent = 'x'; document.querySelector('main').append(a); a.click(); });
await page.waitForFunction(() => /#\/campus$/.test(location.href)); await settled();
ok(await page.inputValue('#role') === 'campus_teacher', 'A link into another stack never changes who you are');

// The teacher asks for work and follows it (0360)
await page.goto(base + '/#/campus/my-requests'); await settled(); await shot('campus-my-requests');
await page.click('[data-req]'); await page.waitForSelector('#reopen'); await page.fill('#reopen input[name=r]', 'It still rattles'); await page.click('#reopen button');
await page.waitForFunction(() => window.__calls.some(c => c.fn === 'reopen_work_order')); ok(true, 'The person who asked can reopen a finished request'); await settled();
await page.click('#newreq'); await page.waitForSelector('#dlgform select[name=p]');
ok((await page.locator('#dlgform select[name=p] option').allTextContents()).join() === 'Low,Medium,High,Emergency', 'The campus form offers Emergency, which the database takes');
await page.click('#dlgform #dlgcancel');

// Campus: a principal approves an absence, the office posts a sub job, and a sub accepts by link
await page.goto(base + '/#/campus/my-day'); await settled();
await page.selectOption('#role', 'campus_principal'); await page.waitForFunction(() => /Maya Ellison/.test(document.querySelector('.actas')?.textContent || ''));
await page.goto(base + '/#/campus/absences'); await settled();
ok(/Waiting for your approval \(1\)/.test(await page.textContent('main')) && /5 of 6/.test(await page.textContent('main')), 'The principal sees requests to approve and absences next to a weekend');
ok((await page.locator('main [data-yes]').count()) > 0, 'Campus absences lists requests waiting for approval');
await page.click('main [data-yes] >> nth=0');
await page.waitForFunction(() => window.__calls.some(c => c.fn === 'approve_absence'));
ok(!!(await calls('approve_absence'))[0].params.p_id, 'Approving a campus absence calls approve_absence');
await page.goto(base + '/#/campus/subs'); await settled();
ok((await page.locator('main .jobrow').count()) > 0 || /SUB-1007/.test(await page.textContent('main')), 'The fill board lists open and filled sub jobs');
await page.click('#post');
await page.fill('#dlgform textarea[name=n]', 'Front office coverage.');
await page.click('#dlgform button.primary');
await page.waitForFunction(() => window.__calls.some(c => c.fn === 'campus_post_job'));
const posted = (await calls('campus_post_job'))[0].params;
ok(posted.p_position && posted.p_reason === 'Vacancy' && ![0, 6].includes(new Date(posted.p_starts + 'T12:00').getDay()), 'Posting a sub job sends the position, the reason and a weekday');
await shot('campus-post-job');

// Help for every employee (0358, 0359): my tickets, guides offered before a ticket is sent, the directory, and Technology's links
await page.goto(base + '/#/campus/my-day'); await settled();
await page.selectOption('#role', 'campus_teacher'); await settled();
await page.goto(base + '/#/campus/my-tickets'); await page.waitForSelector('main [data-tk]');
ok(/IT is waiting on your answer/.test(await page.textContent('main')), 'My tickets lists what a teacher sent and says when IT waits on them'); await shot('campus-my-tickets');
await page.click('main [data-tk] >> nth=0'); await page.waitForSelector('#reply'); await shot('campus-ticket');
await page.fill('#reply textarea[name=b]', 'Only over wireless.'); await page.click('#reply button.primary');
await page.waitForFunction(() => window.__calls.some(c => c.fn === 'reply_it_ticket'));
ok((await calls('reply_it_ticket'))[0].params.p_body === 'Only over wireless.' && (await calls('reply_it_ticket'))[0].params.p_then === null, 'A reply goes to IT in the person\'s own words');
await page.waitForSelector('#reply'); await page.click('#dlg .x');
await page.click('#newtk'); await page.waitForSelector('#dlgform'); await page.fill('#dlgform input[name=t]', 'Projector has no picture'); await page.waitForSelector('[data-solved]', { state: 'attached' });
await page.click('#dlgform details summary'); await shot('campus-ticket-guides'); await page.click('[data-solved]');
await page.waitForFunction(() => window.__calls.some(c => c.fn === 'mark_guide' && c.params.p_before_ticket === true));
ok((await calls('create_it_ticket')).every(c => c.params.p_title !== 'Projector has no picture'), 'A guide that helped is counted, and no ticket is sent');
await page.goto(base + '/#/campus/how-to-guides'); await page.waitForSelector('main [data-g]'); await shot('campus-guides');
await page.click('main [data-g] >> nth=0'); await page.waitForSelector('#yes');
ok(await page.locator('#dlg .guide ol li').count() > 2, 'A guide opens as numbered steps'); await shot('campus-guide'); await page.click('#dlg .x');
await page.goto(base + '/#/campus/directory'); await page.waitForSelector('#hits tbody tr');
ok(await page.locator('#hits a[href^="tel:"]').count() > 0 && await page.locator('[data-edit]').count() === 0, 'The directory shows work phones, and a teacher changes nothing in it'); await shot('campus-directory');
await page.goto(base + '/#/technology/tickets'); await settled(); await page.selectOption('#role', 'it_director'); await settled();
await page.goto(base + '/#/technology/links'); await page.waitForSelector('main [data-l]'); await shot('it-links');
await page.click('#add'); await page.waitForSelector('#lf'); await page.fill('#lf input[name=n]', 'Bus lookup'); await page.fill('#lf input[name=a]', 'https://bus.example/'); await page.check('#lf input[name=c] >> nth=0'); await shot('it-link');
await page.click('#lf button.primary'); await page.waitForFunction(() => window.__calls.some(c => c.fn === 'save_link'));
ok((await calls('save_link'))[0].params.p_campuses.length === 1 && (await calls('save_link'))[0].params.p_jobs.length === 0, 'A link is saved for the campus that was ticked');
await page.goto(base + '/#/accept/demo-org.secret'); await page.waitForSelector('.acceptwrap h1');
ok(/want this job/.test(await page.textContent('h1')) && !(await page.locator('.side').count()), 'A sub job link opens without signing in');
await page.click('#yes');
await page.waitForFunction(() => /It's yours/.test(document.querySelector('h1')?.textContent || ''));
ok((await calls('sub_offer_respond'))[0].params.p_action === 'accept' && /C49C5C/.test(await page.textContent('.okbox')), 'Accepting shows the confirmation code');
await shot('campus-accept');

// Public bond dashboard: no sign-in, totals only
await page.goto(base + '/#/public'); await page.waitForSelector('.pubhead');
ok((await page.locator('tbody tr').count()) >= 4 && !(await page.locator('.side').count()), 'The public bond dashboard opens without a stack or sign-in');
await shot('public-dashboard');

// Core: import a CSV, check then load
await page.goto(base + '/#/core/import'); await settled();
await page.selectOption('#kind', 'roles'); await settled();
await page.setInputFiles('#file', { name: 'roles.csv', mimeType: 'text/csv', buffer: Buffer.from('title,base_role\nGrounds Lead,Manager\n') });
await page.waitForSelector('#check:not([disabled])');
await page.click('#check'); await page.waitForSelector('#result table');
await page.click('#load'); await page.waitForFunction(() => /Committed/.test(document.querySelector('#result').textContent));
const imp = await calls('import_rows');
ok(imp.length === 2 && imp[0].params.p_commit === false && imp[1].params.p_commit === true && imp[1].params.p_rows[0].title === 'Grounds Lead', 'Import: Check first, then Load sends the same rows');

// A large file (0356) is sent in parts, from Technology's own Import screen, and a second person approves a file of pay rates
await page.goto(base + '/#/technology/import'); await page.waitForFunction(() => /asset_tag/.test(document.querySelector('main').textContent)); await settled();
await page.setInputFiles('#file', { name: 'devices.csv', mimeType: 'text/csv', buffer: Buffer.from('asset_tag,name,location_key\n' + Array.from({ length: 5200 }, (_, i) => `T${i},Chromebook,RBE`).join('\n') + '\n') });
await page.waitForSelector('#tonight');
ok(await page.locator('#load').isDisabled() && /5,200 rows is a large file/.test(await page.textContent('#result')), 'Import: a file over 5,000 rows is offered as a large file, not loaded at once');
await page.click('#now'); await page.waitForFunction(() => /Sent\./.test(document.querySelector('#sent')?.textContent || '')); await page.waitForSelector('#loads table');
{ const p = (await calls('add_load_rows')).map(c => [c.params.p_from, c.params.p_rows.length]);
  ok(JSON.stringify(p) === '[[1,2000],[2001,2000],[4001,1200]]', 'It goes in three parts, every row once'); }
ok(/4,000 of 5,200/.test(await page.textContent('#loads')) && await page.locator('#loads [data-bad]').count() === 1, 'and its progress and the rows with a problem show under it');
await shot('import-large');
await page.goto(base + '/#/hr/pay-rates'); await page.waitForSelector('[data-okfile]'); await page.click('[data-okfile]'); await page.waitForSelector('#dlgform');
await shot('hr-approve-file');
await page.click('#dlgform button.primary'); await page.waitForFunction(() => window.__calls.filter(c => c.fn === 'approve_pay_rate_file').length === 2);
ok(true, 'Pay rates: a second person approves a whole file, 200 at a time');

// One shared demo (0730): the top bar says so, a page left open while it starts over opens again as the same person, and
// only its owner, signed in with their own account, is offered the button that starts it over
ok(/Shared demo · starts over at 3 AM Central/.test(await page.textContent('.topbar')) && await page.locator('#resetbox').count() === 0, 'The top bar says everybody shares this demo, with nothing to throw away');
{ const at = page.url();
  await page.evaluate(() => { sessionStorage.setItem('mock.demo', 'dede-2'); Date.now = (n => () => n() + 120e3)(Date.now); document.dispatchEvent(new Event('visibilitychange')); });
  await page.waitForFunction(() => /The demo started over\. You are the same person/.test(document.body.textContent)); await settled();
  ok(page.url() === at && /Shared demo/.test(await page.textContent('.topbar')), 'When the demo has started over, the page opens again as the same person and says so');
  await page.evaluate(() => sessionStorage.removeItem('mock.demo')); }
await page.goto(base + '/'); await page.reload(); await page.waitForSelector('.role');
ok(/Everybody shares this one demo/.test(await page.textContent('.hero')) && await page.locator('#demoover').count() === 0, 'The list of people says so too, and no visitor has the button');
await page.evaluate(async () => { window.__owner = true; await (await import('/app/shared-demo.js')).ownerPanel(document.querySelector('.hero')); });
await page.waitForSelector('#demoover'); await shot('shared-demo-owner');
{ page.once('dialog', d => d.dismiss()); await page.click('#demoover');
  ok((await calls('start_demo_over')).length === 0, 'Its owner is asked first, and Cancel starts nothing');
  page.once('dialog', d => d.accept()); await page.click('#demoover'); await page.waitForFunction(() => /It is ready to show/.test(document.body.textContent));
  ok((await calls('start_demo_over')).length === 1 && await page.isEnabled('#demoover'), 'and a yes starts it over and says when it is ready');
  await page.evaluate(() => { delete window.__owner; delete window.__demo; }); }

// Phone width: no sideways scroll on the launcher
await page.setViewportSize({ width: 390, height: 844 });
// Change user is in Settings, because a phone's top bar has no room for it (Thomas, Dec 22)
await page.goto(base + '/#/work_orders'); await page.waitForSelector('#settings'); await settled();
await page.click('#settings'); await page.waitForSelector('#dlg[open] #changeuser'); await shot('phone-settings');
ok(/Everybody shares this one demo/.test(await page.textContent('#dlg')) && await page.locator('#dlg #startover').count() === 0, 'Settings says everybody shares the demo, and has no Start over');
await page.goto(base + '/'); await page.waitForSelector('.role');
ok(await page.evaluate(() => document.documentElement.scrollWidth <= window.innerWidth + 1), 'The roles fit a phone screen');
await shot('phone-launcher');
await page.goto(base + '/#/work_orders/overview'); await settled();
ok(await page.evaluate(() => document.documentElement.scrollWidth <= window.innerWidth + 1), 'A stack screen fits a phone screen');

// The network map: 3D overview on by default, a switch to turn it off, and the map still answers clicks and zoom
await page.goto(base + '/#/technology/network'); await page.waitForSelector('.noc canvas');
await page.click('.noc-tabs button:has-text("Map")'); await page.waitForSelector('#bigmap canvas'); await page.waitForTimeout(400);
ok(await page.isChecked('#m3d'), 'The network map opens in the 3D view');
ok(await page.evaluate(() => { const c = document.querySelector('#bigmap canvas'); const d = c.getContext('2d').getImageData(0, 0, c.width, c.height).data; for (let i = 3; i < d.length; i += 4) if (d[i]) return true; return false; }), 'The 3D map draws');
await page.uncheck('#m3d'); await page.waitForTimeout(200);
ok(await page.evaluate(() => localStorage.getItem('k12.net3d')) === '0', 'Turning 3D off is remembered');
await page.check('#m3d');
if (SHOTS) await shot('network-map-3d');

// Old Purchasing links open the Business and Finance Stack
await page.goto(base + '/#/purchasing/contracts'); await page.waitForSelector('#nav a'); await settled();
ok(/Business and Finance Stack/.test(await page.textContent('.stackname')) && /Contract/.test(await page.textContent('main h1')),
   'An old Purchasing link opens Contracts in the Business and Finance Stack');
// Core › Stacks: who owns what, and how stacks work together
await page.goto(base + '/#/core/stacks'); await page.waitForSelector('main h1'); await settled();
const own = await page.textContent('main');
ok(/Who owns what/.test(own) && /Chief of Staff/.test(own) && /Board and Governance Stack/.test(own) && /Purchasing, Accounts Payable/.test(own),
   'Core › Stacks lists each stack with its one chief and its departments');
ok(/How the stacks work together/.test(own) && /rentals\.reservation\.approved/.test(own), 'Core › Stacks shows the events that connect stacks');

// CM-01: the bell in a stack's top bar, its count, and the list behind it
await page.goto(base + '/#/business_office'); await settled();
ok(await page.locator('#bell .bellcount:not([hidden])').textContent() === '2', 'The bell shows the unread count (CM-01)');
await page.click('#bell'); await page.waitForSelector('#dlg .notes');
ok(/Board packet posted/.test(await page.textContent('#dlg')), 'and clicks through to the notifications');
await page.click('#dlg #nprefs'); await page.waitForSelector('#dlg #nform');
ok(await page.locator('#dlg input[name="payroll.pay_stub"][value=inapp][disabled]').count() === 1, 'A required notification stays in the app whatever the person chooses');
await page.keyboard.press('Escape');

// The second sign-in step and district backups (0288, 0289): Core › Security, Core › Backups, a fresh code before a
// sensitive step, and the person's own Sign-in security page
await page.goto(base + '/#/core/security'); await settled();
{ const t = await page.textContent('main');
  ok(await page.locator('main input[name=group][value=admin][disabled]:checked').count() === 1 && await page.locator('main input[name=group]').count() === 6,
     'Core › Security: the district picks the groups that must use a second sign-in step, and administrators are always on');
  ok(/Dana Reyes/.test(t) && await page.locator('main [data-approve]').count() === 1 && await page.locator('main [data-decline]').count() === 1 && /lost their phone/.test(t),
     'Core › Security: a reset for a lost phone waits for a second administrator, who approves or declines it'); }
await page.evaluate(() => { window.__calls.length = 0;
  window.__answers = { save_mfa_rules: { seq: [{ allowed: false, reason: 'Enter a code from your authenticator app again before changing these rules.' }, { allowed: true }] } }; });
await page.check('main input[name=group][value=hr]');
await page.click('#mfarules button[type=submit]');
await page.waitForSelector('#mfastep');
await page.fill('#mfastep input[name=code]', '123456');
await page.click('#mfastep button[type=submit]');
await page.waitForFunction(() => window.__calls.filter(c => c.fn === 'save_mfa_rules').length === 2);
{ const saves = await calls('save_mfa_rules');
  ok(saves[1].params.p_groups.includes('hr') && (await calls('auth.mfa.verify')).length === 1 && (await calls('mfa_verified')).length === 1,
     'A step the server refuses for an old code asks for a new code, then tries once more'); }
await page.evaluate(() => { window.__answers = undefined; });
await page.goto(base + '/#/core/backups'); await settled();
{ const t = await page.textContent('main');
  ok(/Only the district can open these backups/.test(t) && /A1B2-C3D4-E5F6-0718/.test(t) && await page.locator('main [data-approvekey]').count() === 1 && await page.locator('main [data-place-approve]').count() === 1,
     'Core › Backups: a new key and a new place for copies each wait for a second person');
  ok(await page.locator('main [data-download]').count() === 1 && /Stopped while reading the records/.test(t) && /Sunday/.test(t) && /Central/.test(t),
     'Core › Backups: the history shows what failed and offers the ready copy, and the schedule is in Central time');
  ok(/Last copy failed: District Google Drive/.test(t) && /sign-in has expired or was turned off/.test(t) && /Library server, USB drive/.test(t) && /Working/.test(t)
     && /fetched by the backup computer when it is on/.test(t) && /automatic after each backup/.test(t) && await page.locator('main [data-place-signin]').count() === 1
     && await page.locator('main [data-place-fetchkey]').count() === 1 && await page.locator('main [data-place-key]').count() === 1,
     'Core › Backups: each place says whether it works, its last good copy, a failure in plain words, and what is automatic');
  ok(/Not in a backup/.test(t) && /sealed bids/.test(t) && /can't save to a USB drive on a schedule/.test(t),
     'Core › Backups: what a backup leaves out, and why a USB drive needs a backup computer'); }
await page.waitForSelector('#copies [data-yes]');
{ const t = await page.locator('#copies').innerText();
  ok(/a third receives it/.test(t) && /Needs a backup key/.test(t) && await page.locator('#copies [data-get]').count() === 0 && await page.locator('#copies [data-view]').count() === 10 && /Off/.test(t),
     'Core › Backups: a full copy waits for a second person, and the reporting copy is off (0368)'); }
await page.click('#copies [data-what]'); await page.waitForSelector('#dlg table');
ok(/Points at a student/.test(await page.locator('#dlg').innerText()), 'and the list of what would be in it marks the student tables'); await page.click('#dlg .x');
await page.evaluate(() => { window.__calls.length = 0; });
await page.click('main #makekey'); await page.waitForSelector('#dlgform');
await page.click('#dlgform button.primary');
await page.waitForSelector('#mkadd');
{ const d = await page.locator('#dlg').innerText();
  ok(/can open every backup/.test(d) && /two copies offline/.test(d) && /^k12bk1:/.test(await page.inputValue('#mkadd textarea[name=key]')),
     'Make a backup key: the key is made in the browser, with a plain warning about the private key file'); }
await page.check('#mkadd input[name=kept]');
await page.click('#mkadd button.primary');
await page.waitForFunction(() => window.__calls.some(c => c.fn === 'add_backup_key'));
ok(/^k12bk1:/.test((await calls('add_backup_key'))[0].params.p_public_key)
   && !(await page.evaluate(() => JSON.stringify(window.__calls))).includes('mlkem768_secret'),
   'Only the public key is sent; the private key never leaves the browser');
await page.goto(base + '/#/me/security'); await page.waitForSelector('#mfamine');
{ const t = await page.textContent('#mfamine');
  ok(/My phone/.test(t) && /Administrators/.test(t) && await page.locator('#mfaagain').count() === 1 && /Add a spare in case you lose your phone/.test(t),
     'Sign-in security: a person sees their own apps and why their role needs the step, and is asked to add a spare'); }
await page.evaluate(() => { window.__calls.length = 0;
  window.__answers = { mfa_turn_off: { allowed: false, reason: 'Your role needs a second sign-in step, so it stays on. You can replace the app, but keep at least one.' } }; });
page.once('dialog', d => d.accept());
await page.click('#mfamine [data-remove]');
await page.waitForFunction(() => window.__calls.some(c => c.fn === 'mfa_turn_off'));
await page.waitForFunction(() => /stays on/.test(document.querySelector('#toast')?.textContent || ''));
ok((await calls('auth.mfa.unenroll')).length === 0, 'Removing the last app asks the server first, and stops with its reason when the role needs it');
await page.evaluate(() => { window.__answers = undefined; });

// Sign up: the start page, the wizard, your organization, and hats
await page.setViewportSize({ width: 1280, height: 900 });
// New districts can't sign up unless the deployment says so (DISTRICT_SIGNUP): off here, as on the public demo
await page.goto(base + '/#/'); await page.waitForSelector('.launch-wrap .hero');
ok(/k12stack\.org\/community/.test(await page.locator('.browse a:text-is("Tell us how your district works")').getAttribute('href')),
   'With sign-up off, the front page asks how a district works and links the community page');
ok(await page.locator('a[href="#/setup/new"], button:has-text("Start your district")').count() >= 1, 'Start your district opens a practice district (0500)');
ok(!/pilot/i.test(await page.textContent('#app')) && await page.locator('.lfoot a[href="#/start"]').textContent() === 'Account sign-in', 'and offers no pilot, only a sign-in link at the foot');
ok(await page.locator('.lfoot a[href$="/k12-stack/wiki"]').count() === 1, 'The front page links the guide');
await page.goto(base + '/#/start'); await page.waitForSelector('.signin-box [data-provider=google]');
ok(/Sign in to your district/.test(await page.textContent('h1')) && /once it's ready for real data/.test(await page.textContent('#signup-paused')), 'People whose district exists can still sign in, and new sign-ups say they are paused');
await page.evaluate(() => { window.__signedIn = true; location.hash = '#/start?paused'; });
await page.waitForFunction(() => /No district is linked/.test(document.querySelector('h1')?.textContent || ''));
ok(await page.locator('#wizard').count() === 0 && await page.locator('#signup-paused').count() === 1, 'and a signed-in person gets no setup wizard');
await page.evaluate(() => { window.__signedIn = false; window.K12_CONFIG.districtSignup = true; location.hash = '#/start'; });
await page.waitForSelector('.signin-box [data-provider=google]');
ok(/Start your district/.test(await page.textContent('h1')) && /Terms of Service/.test(await page.textContent('.signin-box')), 'Signed out, the start page offers Google sign-in and links the terms');
ok(await page.locator('.signin-box [data-provider=azure]').count() === 1 && /Microsoft/.test(await page.textContent('.signin-box [data-provider=azure]')),
   'and a Microsoft button beside it (ID-01)');
ok(await page.locator('.signin-box [data-provider=azure][disabled]').count() === 1 && /not connected in this demo/.test(await page.textContent('.signin-box [data-provider=azure]')),
   'which says "not connected in this demo" while the project has not turned Microsoft on');
await page.evaluate(() => { window.__signedIn = true; });
await page.evaluate(() => { location.hash = '#/start?x'; });
await page.waitForSelector('#wizard');
ok(await page.locator('#wizard input[name=stack]:not([disabled])').count() === 17 && await page.locator('#wizard input[name=stack][disabled]').count() === 0,
   'Signed in, the wizard offers the seventeen live stacks, and none is coming soon');
ok(await page.locator('#wizard .pick').count() === 17, 'The wizard lists every stack in the catalog');
await page.fill('#wizard input[name=name]', 'Smalltown ISD');
ok(await page.locator('.cfonote').isHidden(), 'Nothing is said of a CFO before Business and Finance is picked');
await page.check('#wizard input[name=stack][value=business_office]');
ok(await page.locator('.cfonote').isVisible(), 'then the form says the CFO is named next');
await page.check('#wizard input[name=terms]');
await page.click('#wizard button[type=submit]');
await page.waitForFunction(() => window.__calls.some(c => c.fn === 'create_organization'));
const made = (await calls('create_organization'))[0].params;
ok(made.p_name === 'Smalltown ISD' && made.p_stacks.join() === 'work_orders,business_office' && made.p_accept_terms === true, 'Creating sends the name, the stacks and the terms');
await page.waitForFunction(() => location.hash === '#/setup');
await page.waitForSelector('#cfoform');
ok(/Business and Finance turns on when your CFO is named/.test(await page.textContent('#cfo')), 'Picking Business and Finance leads to naming the CFO first');
await page.fill('#cfoform input[name=name]', 'Rae Ortiz'); await page.fill('#cfoform input[name=email]', 'rae@smalltown.example'); await page.click('#cfoform button.primary');
await page.waitForFunction(() => window.__calls.some(c => c.fn === 'name_cfo'));
ok((await calls('name_cfo'))[0].params.p_name === 'Rae Ortiz', 'and sends who it is');
await page.evaluate(() => { location.hash = '#/'; });
await page.waitForSelector('.stack[data-s="work_orders"]');
ok(/Smalltown ISD/.test(await page.textContent('.hero h1')) && await page.locator('.stackgrid .stack').count() === 2, 'Your organization opens with the stacks you picked');
ok(await page.locator('.stack.core').count() === 1, 'Core is always on in your organization');
await page.click('.stack[data-s="work_orders"]'); await page.waitForSelector('#nav a'); await settled();
ok((await calls('switch_hat')).at(-1)?.params.p_person === 'dir' && /Director/.test(await page.textContent('#role')), 'A stack opens with your Director hat');
ok(/no student records/i.test(await page.textContent('.topbar')), 'The pilot reminds you not to load student records');

// The second sign-in step at sign-in (0288): check_sign_in asks for a code or a set-up screen, never a sign-out
await page.evaluate(() => { window.__calls.length = 0;
  window.__answers = { check_sign_in: { allowed: false, mfa: 'verify', reason: 'Enter the code from your authenticator app.' } }; location.hash = '#/?mfa'; });
await page.waitForSelector('#mfacode');
ok(/Enter your code/.test(await page.textContent('h1')) && (await calls('auth.signOut')).length === 0, 'A sign-in that owes the second step gets a code screen, not a sign-out');
await page.fill('#mfacode input[name=code]', '000000'); await page.click('#mfacode button[type=submit]');
await page.waitForFunction(() => /did not work/.test(document.querySelector('#mfacode .mfaerr')?.textContent || ''));
ok((await calls('mfa_verified')).length === 0, 'A wrong code says so, and the server is told nothing');
await page.evaluate(() => { window.__answers = {}; });
await page.fill('#mfacode input[name=code]', '123456'); await page.click('#mfacode button[type=submit]');
await page.waitForSelector('.stack.core');
ok((await calls('auth.mfa.verify')).at(-1)?.params.code === '123456' && (await calls('mfa_verified')).length === 1, 'The right code is checked, the server is told, and the district opens');
await page.evaluate(() => { window.__calls.length = 0; window.__factors = [];
  window.__answers = { check_sign_in: { allowed: false, mfa: 'enroll', reason: 'Your role needs a second sign-in step. Set up an authenticator app to continue.' } }; location.hash = '#/?enroll'; });
await page.waitForSelector('#mfaname');
await page.click('#mfaname button[type=submit]');
await page.waitForSelector('#mfaqr img');
ok(/^data:image\/svg\+xml/.test(await page.getAttribute('#mfaqr img', 'src')) && /JBSWY3DPEHPK3PXP/.test(await page.textContent('#mfaqr'))
   && (await calls('auth.mfa.enroll'))[0]?.params.factorType === 'totp',
   'Setting up shows the code to scan as a picture and the key to type, for an authenticator app');
await page.fill('#mfaenroll input[name=code]', '123456'); await page.click('#mfaenroll button[type=submit]');
await page.waitForSelector('#mfaspare');
ok(/Add a spare in case you lose your phone/.test(await page.textContent('#mfaspare')) && (await calls('mfa_verified')).length === 1,
   'Right after the first app, a spare on another device is offered');
await page.evaluate(() => { window.__answers = {}; window.__factors = undefined; });
await page.click('#mfaspare [data-skip]');
await page.waitForSelector('.stack.core');
ok((await calls('auth.signOut')).length === 0, 'and it can be skipped');
await page.evaluate(() => { window.__answers = { check_sign_in: { allowed: true, mfa: 'soon', enroll_by: '2027-01-04T06:00:00Z' } }; location.hash = '#/?soon'; });
await page.waitForSelector('#mfasoon'); await page.waitForSelector('.stack.core');
ok(/January 4, 2027/.test(await page.textContent('#mfasoon')) && await page.locator('#mfasoon [data-setup]').count() === 1,
   'Before the date, the person keeps working and sees when to set it up, with Set up now');
await page.click('#mfasoon [data-later]');
ok(await page.locator('#mfasoon').count() === 0, 'and can put it off');
await page.evaluate(() => { window.__answers = undefined; });

// District portals: the links a district puts on its website
await page.goto(base + '/#/d/demo'); await page.waitForSelector('.portalcard');
ok(await page.locator('.portalcard').count() === 16 && /Demo ISD/.test(await page.textContent('.hero h1')), 'A district\'s portal page lists its open portals under its own name');
ok(/Teachers/.test(await page.textContent('.portalgrid')), 'including the teacher portal, open because Teaching and Learning is on (0097)');
ok(await page.locator('.portalcard h2').allTextContents().then(x => x.slice(0, 3).join(',') === 'Students,Teachers,Family portal'),
   'and the three portals a family or a teacher uses lead the directory as one set (0097)');
await page.goto(base + '/#/d/demo/plans'); await page.waitForSelector('.tbl');
await page.locator('.tbl a').first().click(); await page.waitForSelector('.paper h2');
ok(/Goal 1\./.test(await page.textContent('.paper')) && !/Approved by|Action steps/.test(await page.textContent('.paper')), 'Anyone can read a plan the district put in public, with no staff name and no action step');
await shot('portal-plan');
await page.goto(base + '/#/d/demo'); await page.waitForSelector('.portalcard');
await page.click('.portalcard:has-text("Family portal")'); await page.waitForSelector('.stucard');
ok(/Hello, Maria/.test(await page.textContent('.hero h1')) && await page.locator('.stucard').count() === 2, 'The family portal shows the parent\'s students');
ok(await page.locator('.stucard .area.on').count() > 0 && /Rosa Rivera/.test(await page.textContent('#app')), 'with what the parent can see and the family members they invited');
await page.locator('[data-bus]').first().click(); await page.waitForFunction(() => window.__calls.some(c => c.fn === 'tr_family_bus'));
await page.waitForSelector('#formscard summary');
await page.locator('#formscard summary').first().click(); await page.locator('#formscard [data-form] input[value=no]').first().check(); await page.locator('#formscard [data-form] button.primary').first().click();
await page.waitForFunction(() => window.__calls.some(c => c.fn === 'send_family_form'));
ok((await calls('send_family_form'))[0].params.p_says === false, 'Family portal: a parent answers a form with a no, and nothing else is asked (0376)');
await page.waitForSelector('#transfercard [data-yes]');
ok(/place is offered/.test(await page.textContent('#transfercard')) && /First day at the new campus/.test(await page.textContent('#transfercard')), 'Family portal: an offer of another campus shows its reason and first day, and waits for a yes (0374)');
ok(/Chromebook 0506/.test(await page.textContent('#itemscard')) && !/\$/.test(await page.textContent('#itemscard')), 'Family portal: what the student has from school, with no amount (0378)');
await page.click('#transfercard [data-yes]');
await page.waitForFunction(() => window.__calls.some(c => c.fn === 'answer_transfer'));
ok((await calls('answer_transfer'))[0].params.p_accept === true, 'Family portal: saying yes sends the answer');
{ const b = await page.textContent('#sisfamily');
  ok(/Bus 101 at Sample Ridge Court/.test(b) && /about 11 minutes late/.test(b) && /near your stop/.test(b) && !/30\.95/.test(b), 'The family portal shows the bus for the parent\'s child, late or not and whether it is near, with no point written out'); }
await page.click('[data-invite]'); await page.fill('#sf input[name=email]', 'tutor@example.org'); await page.fill('#sf input[name=rel]', 'Tutor');
await page.click('#sf button.primary');
await page.waitForFunction(() => window.__calls.some(c => c.fn === 'invite_family'));
const invite = (await calls('invite_family'))[0].params;
ok(invite.p_email === 'tutor@example.org' && invite.p_scopes.join() === 'grades,attendance', 'Inviting a family member sends the address and what they may see');
await page.goto(base + '/#/d/demo/family/welcome/a0000000-0000-0000-0000-000000000001.' + 'f'.repeat(64)); await page.waitForSelector('.stucard');
ok((await calls('claim_family_account')).length === 1 && !/welcome/.test(await page.evaluate(() => location.hash)), 'A welcome link registers the account, then drops the token from the address');
await page.click('[data-grades]'); await page.waitForSelector('.gradeclass');
ok(/Not graded yet/.test(await page.textContent('.gradepanel')) && /waiting \d+ days for the teacher/.test(await page.textContent('.gradepanel')),
   'Family grades show work not graded yet, with how long it has waited, never as a zero');
await classroom.family({ page, ok, shot });
await page.click('[data-notices] >> nth=0'); await page.waitForSelector('.noticebox');
ok(/46\.4/.test(await page.textContent('.noticebox')) && /TEC §28\.022/.test(await page.textContent('.gradepanel[id^=n-]')), 'A parent sees the progress notice with the average and the law behind it');
await page.click('[data-sign]'); await page.fill('#sg input[name=nm]', 'Carmen Lopez'); await page.check('#sg input[name=conf]'); await page.click('#sg button.primary');
await page.waitForFunction(() => window.__calls.some(c => c.fn === 'acknowledge_progress_notice'));
const sig = (await calls('acknowledge_progress_notice'))[0].params;
ok(sig.p_typed_name === 'Carmen Lopez' && sig.p_conference === true && sig.p_client.user_agent, 'Signing sends the typed name, the conference request and a verifying record (TEC §28.022(e))');
ok(await page.locator('[data-print]').count() > 0, 'A printable handwritten option is always offered (TEC §28.022(e))');
await page.click('[data-materials] >> nth=0'); await page.waitForSelector('.matlist');
ok(/Cells and life processes/.test(await page.textContent('.gradepanel[id^=m-]')) && /TEC §26\.006/.test(await page.textContent('.gradepanel[id^=m-]')),
   'A parent reviews the teaching materials for their student\'s classes (TEC §26.006)');
await page.click('[data-askreview]'); await page.fill('#rv textarea', 'Please review the cells unit.'); await page.click('#rv button.primary');
await page.waitForFunction(() => window.__calls.some(c => c.fn === 'request_material_review'));
ok((await calls('request_material_review'))[0].params.p_subject === 'Science', 'A parent can ask the board for a review of a subject the student takes (TEC §26.0061)');
await page.goto(base + '/#/d/demo/student'); await page.waitForSelector('.worktable');
ok(/Hi, Mia/.test(await page.textContent('.hero h1')) && await page.locator('.worktable a[href*="/student/work/"]').count() > 0, 'The student portal shows Mia\'s to-do list, and each piece of work opens');
await classroom.portal({ page, base, ok, shot, calls });
await lens({ page, base, ok, shot, calls });

// The public's own request page and the released records (0371, 0372)
await page.goto(base + '/#/d/demo/records'); await page.waitForSelector('#ask');
ok(/don't have to say why/.test(await page.textContent('.hero')) && /Sample address/.test(await page.textContent('#app')), 'The public request page asks for no account and no reason, and gives the other ways to ask');
await shot('portal-records');
await page.fill('#ask textarea', 'The adopted budget for this year.'); await page.click('#ask button[type=submit]'); await page.waitForSelector('#filed');
ok(/PIR-2026-0042/.test(await page.textContent('#app')) && /AB12-CD34-EF56/.test(await page.textContent('#app')) && await page.locator('#see input[name=no]').inputValue() === 'PIR-2026-0042', 'A filed request gets its number and a follow code');
await page.goto(base + '/#/d/demo/records/delivery/a0000000-0000-0000-0000-000000000001.' + 'f'.repeat(64)); await page.waitForSelector('#sendcode');
ok(/n•••@families\.example/.test(await page.textContent('#app')) && await page.locator('[data-get]').count() === 0, 'A link to released records shows no file until a code is given');
await page.click('#sendcode'); await page.waitForSelector('#prove:not([hidden])');
ok(/the code is 123456/.test(await page.textContent('#codemsg')), 'and sends the code to the requestor\'s own address');
await shot('portal-records-delivery');
// The teacher portal (0097): a front door, not a second gradebook.
await page.goto(base + '/#/d/demo/teacher'); await page.waitForSelector('.worktable');
ok(/Hi, Demo Teacher/.test(await page.textContent('.hero h1')), 'The teacher portal opens for a teacher');
ok(/2 classes/.test(await page.textContent('.hero')), 'and says how many classes they have');
ok(/2 pieces of work waiting to be graded/.test(await page.textContent('.hero')),
   'and how much work is waiting, which is the number a teacher opens it for');
ok(/Math, Grade 3/.test(await page.textContent('.worktable')) && await page.locator('.worktable .pill.warn').count() === 2,
   'Each class shows what it has waiting');
ok(/\/#\/learning\/gradebook/.test(await page.getAttribute('.hero a.primary', 'href')),
   'and it hands off to the gradebook in the app rather than grading here');

// Teaching and Learning: the gradebook never shows a zero for ungraded work, and grading opens from a cell
await page.evaluate(() => { window.__signedIn = false; });
await page.goto(base + '/#/learning/gradebook'); await settled();
ok(/Not graded yet/.test(await page.textContent('main table.gb')) && await page.locator('main .alertbar.high').count() === 1,
   'The gradebook shows "Not graded yet" and a high alert for grading past the window');
await page.click('main td.gbc.edit >> nth=0'); await page.waitForSelector('#dlgform');
ok(await page.locator('#dlgform select[name=st] option[value=missing]').count() === 1, 'A cell opens the grade dialog with score, missing and excused');
await page.keyboard.press('Escape');
await classroom.staff({ page, base, ok, shot, calls, settled });
await classroom.children({ page, base, ok, shot, settled });
await studentRecord.staff({ page, base, ok, shot, calls, settled });
await staffCourses.staff({ page, base, ok, shot, calls, settled });
await page.goto(base + '/#/learning/campus'); await settled();
ok(/Demo Teacher/.test(await page.textContent('main')) && await page.locator('main [data-t]').count() >= 1, 'The campus view lists teachers with overdue grading, and each count opens the work');
await page.goto(base + '/#/learning/progress-notices'); await settled();
ok(/Lopez, Ben/.test(await page.textContent('main')) && /Signature overdue/.test(await page.textContent('main')), 'A teacher sees notices waiting for a parent signature, flagged when overdue');
await page.click('main [data-paper]'); await page.fill('#dlgform input[name=s]', 'Carmen Lopez'); await page.click('#dlgform button.primary');
await page.waitForFunction(() => window.__calls.some(c => c.fn === 'record_handwritten_notice'));
ok((await calls('record_handwritten_notice'))[0].params.p_signer === 'Carmen Lopez', 'A returned paper notice is recorded with the signer');
await page.goto(base + '/#/learning/notice-tracker'); await settled();
ok(/Hannah Lee/.test(await page.textContent('main')) && await page.locator('main [data-t]').count() >= 1, 'The notice tracker lists teachers, and each count opens the notices');
await page.goto(base + '/#/learning/eligibility'); await settled();
ok(/Lopez, Ben/.test(await page.textContent('main')) && /TEC §33\.081/.test(await page.textContent('main')) && await page.locator('main [data-dec]').count() === 0,
   'The eligibility watch lists students below 70 and holds decisions until the period ends');
await page.goto(base + '/#/learning/library'); await settled();
ok(await page.locator('main .libcard').count() === 5 && /District Approved/.test(await page.textContent('main .libgrid')) && /Campus Shared/.test(await page.textContent('main .libgrid')),
   'The library shows District Approved, Campus Shared and personal materials');
ok(/TEC §21\.4045/.test(await page.textContent('main')) && await page.locator('main [data-sign]').count() === 1, 'A teacher sees a supplemental agreement to sign, with the law behind it');
ok(await page.locator('main [data-approve]').count() === 1, 'Approvers see what is waiting for them');
await page.click('main [data-sign]'); await page.fill('#dlgform input[name=n]', 'Demo Teacher'); await page.click('#dlgform button.primary');
await page.waitForFunction(() => window.__calls.some(c => c.fn === 'respond_supplemental_agreement'));
ok((await calls('respond_supplemental_agreement'))[0].params.p_typed_name === 'Demo Teacher', 'Signing an agreement sends the typed name');
await page.click('main .libcard >> nth=0'); await page.waitForSelector('#dlg #fork');
ok(/Sealed/.test(await page.textContent('#dlg')) && await page.locator('#dlg #use').count() === 1, 'An item opens with its seal, lineage, history, fork and use in class');
await page.click('#dlg #fork'); await page.waitForFunction(() => window.__calls.some(c => c.fn === 'fork_curriculum_item'));
ok((await calls('fork_curriculum_item')).length === 1, 'Fork copies it into the teacher\'s library');
await page.click('#newitem'); await page.waitForSelector('#dlgform');
await page.fill('#dlgform input[name=t]', 'Place value war'); await page.fill('#dlgform input[name=x]', 'DM3.1, DM3.2'); await page.click('#dlgform button.primary');
await page.waitForFunction(() => window.__calls.some(c => c.fn === 'save_curriculum_item'));
const saved = (await calls('save_curriculum_item'))[0].params;
ok(saved.p_title === 'Place value war' && saved.p_teks.join() === 'DM3.1,DM3.2' && saved.p_parent_visible === false,
   'New material saves with its TEKS and stays private by default (TEC §31.154(c))');
await page.goto(base + '/#/learning/teks-coverage'); await settled();
ok(/1 of 2/.test(await page.textContent('main table')) && /TEC §31\.1011/.test(await page.textContent('main')), 'TEKS coverage counts District Approved materials per course');
await page.click('main [data-cov] >> nth=0'); await page.waitForSelector('#dlg table, #dlg p');
ok(/not covered/.test(await page.textContent('#dlg h2')), 'and each count opens the standards behind it');
await page.keyboard.press('Escape');
await page.goto(base + '/#/learning/material-reviews'); await settled();
ok(/Waiting for the board/.test(await page.textContent('main')) && /TEC §26\.0061/.test(await page.textContent('main')), 'Material reviews lists a parent\'s request waiting for the board');
// TEKS from TEA's machine-readable files (CASE). Synthetic package: real structure, invented text.
const casePkg = { CFDocument: { title: 'Synthetic Mathematics TEKS', subject: ['Mathematics'], statusStartDate: '2020-08-01' },
  CFItems: [{ identifier: 'c', humanCodingScheme: '111.99', CFItemType: 'Course', fullStatement: '§111.99. Grade 7, Adopted 2099.', educationLevel: ['07'] },
    { identifier: 'k', humanCodingScheme: '111.99.b.3', CFItemType: 'Knowledge and Skills', fullStatement: 'Synthetic knowledge and skills.' },
    { identifier: 'a', humanCodingScheme: '111.99.b.3.A', CFItemType: 'Student Expectation', fullStatement: 'Synthetic expectation A.' }],
  CFAssociations: [{ associationType: 'isChildOf', originNodeURI: { identifier: 'k' }, destinationNodeURI: { identifier: 'c' } },
    { associationType: 'isChildOf', originNodeURI: { identifier: 'a' }, destinationNodeURI: { identifier: 'k' } }] };
await page.goto(base + '/#/learning/teks'); await settled();
await page.click('#teaload'); await page.waitForSelector('#teaf');
await page.setInputFiles('#teaf', { name: 'teks.json', mimeType: 'application/json', buffer: Buffer.from(JSON.stringify(casePkg)) });
await page.waitForSelector('#teachk');
ok(/1 knowledge and skills statements · 1 student expectations/.test(await page.textContent('#teasum')) && /§111\.99\(3\)\(A\)/.test(await page.textContent('#teasum')),
   'TEA\'s CASE file is read with each standard\'s 19 TAC place');
await page.click('#teachk'); await page.waitForFunction(() => window.__calls.some(c => c.fn === 'import_rows' && c.params.p_kind === 'standards'));
await page.waitForSelector('#teago:not([disabled])'); await page.click('#teago');
await page.waitForFunction(() => window.__calls.filter(c => c.fn === 'import_rows' && c.params.p_kind === 'standards').length === 2);
const teaRows = (await calls('import_rows')).filter(c => c.params.p_kind === 'standards');
ok(teaRows[0].params.p_commit === false && teaRows[1].params.p_commit === true && teaRows[1].params.p_rows.find(r => r.case_id === 'a').statement === 'Synthetic expectation A.',
   'The TEKS are checked, then loaded through the standards import with TEA\'s text unchanged');
await page.keyboard.press('Escape');
// Connections (0080)
await page.evaluate(() => { window.__opened = []; window.open = u => { window.__opened.push(String(u)); return {}; }; });
await page.goto(base + '/#/learning/class-tools'); await settled();
ok(/Scores waiting for you \(1\)/.test(await page.textContent('main')) && /18 of 20/.test(await page.textContent('main')),
   'A tool\'s score waits for the teacher, shown as it would enter the gradebook');
await page.evaluate(() => { window.open = u => { (window.__opened ||= []).push(String(u)); return {}; }; });
await page.click('main [data-open]'); await page.waitForFunction(() => (window.__opened || []).length > 0);
const launch = new URL((await page.evaluate(() => window.__opened[0])));
ok(launch.origin === 'https://fluency.demo.example' && launch.searchParams.get('login_hint') && launch.searchParams.get('lti_message_hint') && !launch.searchParams.get('name'),
   'Opening a tool starts the LTI 1.3 login at the tool with the platform\'s hints, and no names');
await page.click('#acceptall'); await page.waitForFunction(() => window.__calls.some(c => c.fn === 'decide_lti_scores'));
ok((await calls('decide_lti_scores'))[0].params.p_accept === true, 'Accepting sends the teacher\'s decision');
await page.goto(base + '/#/learning/rosters'); await settled();
await page.setInputFiles('#orf', [{ name: 'classes.csv', mimeType: 'text/csv', buffer: Buffer.from('sourcedId,title,courseSourcedId,classCode,schoolSourcedId,termSourcedIds\nk1,Science 7,c1,02,o1,t1\n') },
  { name: 'notes.txt', mimeType: 'text/plain', buffer: Buffer.from('ignore me') }]);
await page.waitForSelector('#prev'); await page.click('#prev'); await page.waitForSelector('main h2:has-text("Preview")');
const orc = (await calls('oneroster_import'))[0].params;
ok(orc.p_dry_run === true && orc.p_files['classes.csv'][0].sourcedId === 'k1' && !orc.p_files['notes.txt'], 'OneRoster files are read in the browser and previewed first');
ok(/S-9999/.test(await page.textContent('main')), 'The preview names what didn\'t match');
await page.goto(base + '/#/learning/connections'); await settled();
ok(/functions\/v1\/mcp/.test(await page.textContent('main')) && /never sees student names/.test(await page.textContent('main')), 'Teachers see how to add the Claude connector and what it can do');
await page.goto(base + '/#/learning/library'); await settled();
await page.click('main .libcard:has-text("Fraction strips")'); await page.waitForSelector('#dlg [data-paste="google_files"]');
ok(/Fraction strips \(Drive\)/.test(await page.textContent('#dlg')) && await page.locator('#dlg #canva').count() === 1, 'A teacher\'s own material shows its Drive file and offers Drive and Canva');
page.once('dialog', d => d.accept('https://docs.google.com/document/d/demo-notes'));
await page.click('#dlg [data-paste="google_files"]');
page.once('dialog', d => d.accept('Teacher notes'));
await page.waitForFunction(() => window.__calls.some(c => c.fn === 'attach_cloud_file'));
const att = (await calls('attach_cloud_file'))[0].params;
ok(att.p_provider === 'google_files' && att.p_file.url === 'https://docs.google.com/document/d/demo-notes', 'A pasted Drive link goes to the server to be checked and attached');
await page.goto(base + '/#/core/connections'); await settled();
ok(await page.locator('main table').first().locator('tbody tr').count() === 5 && /Fluency Lab/.test(await page.textContent('main')) && /fluency\.demo\.example|\/jwks/.test(await page.textContent('main')),
   'Core › Connections shows both keys for each connection and the LTI platform values');
await page.goto(base + '/#/d/demo/jobs'); await page.waitForSelector('.joblist');
ok(/Jobs/.test(await page.textContent('.hero h1')), 'The jobs portal opens for the district');
{ const cards = await page.locator('.joblist .jobcard').count();
  ok(cards === 4 && await page.locator('.joblist .jobcard:has-text("Sample posting")').count() === cards && /jobs aren’t real and nobody is hiring/.test(await page.textContent('#samplejobs')),
     'and lists the demo jobs, each marked as a sample posting'); }
// After a visitor opens the demo, the server answers with the name of today's demo. Links and lookups keep "demo"
await page.evaluate(async () => { const { RPC } = await import('/app/tests/rpc-fixtures.js');
  window.__answers = { ...window.__answers, district_portals: { ...RPC.district_portals, slug: 'sandbox-0123456789ab' } }; });
await page.goto(base + '/#/d/demo'); await page.waitForSelector('.portalcard');
await page.click('.portalcard[href="#/d/demo/jobs"]'); await page.waitForSelector('.joblist .jobcard');
ok((await calls('public_jobs')).at(-1).params.p_district === 'demo' && await page.locator('#app a[href*="sandbox-"]').count() === 0, 'and still does for someone who has already opened the demo');
await page.evaluate(() => { delete window.__answers.district_portals; });
// The sample application (0330): filled in with a made-up person, with nothing to type or upload
await page.click('.joblist .jobcard:has-text("Teacher, Grade 5")'); await page.waitForSelector('#sampleform');
{ const t = await page.textContent('#app');
  ok(/Sample posting\./.test(t) && /This job isn’t real/.test(t) && /Sam Sample \(synthetic\)/.test(t), 'A sample job says it isn’t real and shows a made-up applicant');
  ok(await page.locator('#sampleform input, #sampleform textarea, #sampleform select').count() === 0, 'and has nothing to type into or upload');
  await page.click('#sampleform button[type=submit]'); await page.waitForSelector('h1:has-text("Sample application sent")');
  const sent = (await calls('submit_application')).at(-1).params;
  ok(sent.p_job_no === 'J-2026-0002' && sent.p_refs === null && sent.p_affidavit === null && (await calls('save_candidate_profile')).length === 0, 'Sending it sends no personal details and saves no profile');
  await shot('sample-application'); }

// Board and Governance phase 5 (0171): the Board's public page, and the trustee portal.
await page.goto(base + '/#/d/demo/board'); await page.waitForSelector('#app details');
{ const t = await page.textContent('#app');
  ok(/Board meetings/.test(await page.textContent('.hero h1')) && await page.locator('#app details').count() >= 1 && /Agenda, version 1/.test(t) && /Minutes are posted after the Board approves them/.test(t),
     'The Board page shows a published agenda, and says minutes are posted once the Board approves them');
  ok(await page.locator('#app a[href="https://example.com/demo/board-meeting-video"][rel~=noopener]').count() === 1 && !/packet|question|Draft minutes/i.test(t), 'and a recording the district put online, with no packet, question or draft minutes on it'); }
await page.goto(base + '/#/d/demo/policies'); await page.waitForSelector('#govq');
ok(/Adopted/.test(await page.textContent('#app')) && await page.locator('#app table a').count() >= 4, 'The public reads the policies marked public, with a search and the date adopted');
await page.goto(base + '/#/d/demo/grievance'); await page.waitForSelector('#app [data-step]');
{ await page.click('#app button:has-text("File a grievance")');
  ok(await page.locator('#dlg [data-field=told]').isHidden(), 'Filing a grievance asks only what applies');
  await page.selectOption('#dlg [name=inf]', 'Yes');
  ok(await page.locator('#dlg [data-field=told]').isVisible(), 'and one more question when the person first tried to settle it');
  await page.fill('#dlg [name=name]', 'Lee Hollis'); await page.fill('#dlg [name=knew]', '2026-12-01'); await page.fill('#dlg [name=title]', 'Seat plan');
  await page.fill('#dlg [name=summary]', 'The seat plan changed with no call home.'); await page.fill('#dlg [name=relief]', 'Put it back');
  await page.click('#govstep .primary'); await page.waitForFunction(() => window.__calls.some(c => c.fn === 'file_public_grievance'));
  const f = (await calls('file_public_grievance'))[0].params;
  ok(f.p_district === 'demo' && f.p_fields.informal === true && f.p_fields.title === 'Seat plan' && !('told_on' in f.p_fields), 'A grievance is sent with the district and what was written'); }
await page.goto(base + '/#/d/demo/trustee'); await page.waitForSelector('form.ask', { state: 'attached' });
{ const t = await page.textContent('#app');
  ok(/Trustee portal/.test(await page.textContent('.hero h1')) && /Thomas Bergstrom/.test(t) && await page.locator('form.ask').count() === 2, 'The trustee portal opens for a trustee, with the upcoming meetings and a way to ask about each');
  ok(/the answer goes to every trustee/.test(t) && await page.locator('[data-wd]').count() === 1 && /Your training/.test(t) && /Overdue/.test(t), 'It says the answer goes to every trustee, lets the trustee withdraw their waiting question, and shows their own training');
  await page.click('#app details >> nth=0 >> summary');
  await page.fill('form.ask >> nth=0 >> textarea', 'Can staff share the bid tabulation before the meeting?');
  await page.click('form.ask >> nth=0 >> button.primary');
  await page.waitForFunction(() => window.__calls.some(c => c.fn === 'ask_trustee_question'));
  const ask = (await calls('ask_trustee_question'))[0].params;
  ok(ask.p_district === 'demo' && ask.p_item === null && /bid tabulation/.test(ask.p_question) && !!ask.p_meeting, 'Asking sends the district, the meeting and the question');
  await shot('trustee-portal');
  // A packet has its own address, so the back link and the browser's back button both work
  await page.goto(base + '/#/d/demo/trustee/packet/00000000-0000-0000-0000-000000000001'); await page.waitForSelector('.hero h1:has-text("Packet for the")');
  ok(/counted, not named/.test(await page.textContent('#app')) && (await calls('trustee_packet')).some(c => c.params.p_packet === '00000000-0000-0000-0000-000000000001'), 'A packet opens at its own address and says opening is counted, not named');
  ok(await page.locator('#app [data-paper]').count() === 1 && /No file is stored for this one/.test(await page.textContent('#app')), 'The papers in a packet open, and one with no file says so');
  await page.click('#app a:has-text("Back to the trustee portal")'); await page.waitForSelector('form.ask', { state: 'attached' });
  ok(/Trustee portal/.test(await page.textContent('.hero h1')), 'and the back link returns to the trustee portal'); }

// UX-07: on a phone (380 by 800): the list of what needs you, one approval and one receipt with a photo of the slip.
await page.setViewportSize({ width: 380, height: 800 });
await page.goto(base + '/#/business_office/overview'); await settled();
await page.selectOption('#role', { label: 'AP Clerk' }); await settled();
await page.goto(base + '/#/business_office/overview'); await settled();
const fits = () => page.evaluate(() => document.documentElement.scrollWidth <= 381);
ok(/What needs you today/.test(await page.locator('main').innerText()) && await fits(), 'Phone: what needs you fits the screen');
const small = sel => page.locator(sel).evaluateAll(els => els.filter(e => e.offsetParent && e.getBoundingClientRect().height < 44).map(e => e.outerHTML.slice(0, 60)));
const tiny = await small('main .needs a, main tbody a, main tbody button'); ok(tiny.length === 0, 'Phone: every target in the list is at least 44 pixels tall' + (tiny.length ? ': ' + tiny.join(' | ') : ''));
await page.selectOption('#role', { label: 'AP Manager' }); await settled();
await page.goto(base + '/#/business_office/accounts-payable'); await settled();
await page.click('main [data-ap]'); await page.waitForSelector('#dlg .choices');
ok(await page.evaluate(() => document.querySelector('#dlg').getBoundingClientRect().width <= 381) && (await small('#dlg button')).length === 0,
   'Phone: an approval fills the screen and every choice is at least 44 pixels tall');
await page.evaluate(() => document.querySelector('#dlg').close());
await page.goto(base + '/#/business_office/purchase-orders'); await settled();
await page.click('main [data-rcv]'); await page.waitForSelector('#dlgform input[type=file]');
ok(await page.getAttribute('#dlgform input[type=file]', 'capture') === 'environment', 'Phone: receiving opens the camera for the packing slip');
await page.setInputFiles('#dlgform input[type=file]', { name: 'slip.jpg', mimeType: 'image/jpeg', buffer: Buffer.from('packing slip photo') });
// The phone dialog can still be animating when the file lands; submit the form directly rather than waiting on a click target.
await page.locator('#dlgform button.primary').evaluate(b => b.click());
await page.waitForFunction(() => window.__calls.some(c => c.fn === 'receive_po'), null, { timeout: 5000 }).catch(() => {});
ok(await page.evaluate(() => window.__uploads.some(u => u.bucket === 'district-documents')
     && window.__calls.some(c => c.fn === 'file_document' && /^[0-9a-f]{64}$/.test(c.params.p_sha256) && c.params.p_links?.[0]?.kind === 'purchase_order')
     && window.__calls.some(c => c.fn === 'receive_po')), 'Phone: the photo is hashed, stored, filed with the order, and the order received');
await page.setViewportSize({ width: 1280, height: 900 });

// Core › Signatures (0204): a signer opens a link with no account, adopts a signature and finishes; Verify checks a file
await page.goto(base + '/#/sign/a0000000-0000-0000-0000-000000000001.' + 'x'.repeat(64));
await page.waitForSelector('.sigfield.mine', { timeout: 15000 });
ok(await page.locator('.sigfield.mine').count() === 2 && await page.locator('.sigfield.locked img').count() === 1,
   'Signing link: the signer sees their two fields and the earlier signature, locked');
await page.locator('.sigfield.mine:not([disabled])').first().click();
await page.fill('#sigtext', 'Demo Operations Chief'); await page.click('#sigok');
await page.waitForFunction(() => !document.querySelector('#finish').disabled);
await page.click('#finish');
await page.waitForFunction(() => window.__calls.some(c => c.fn === 'public_signature_submit'), null, { timeout: 5000 }).catch(() => {});
ok(await page.evaluate(() => window.__calls.some(c => c.fn === 'public_signature_submit' && /^data:image\/png;base64,/.test(c.params.p_values.signature_png) && c.params.p_values.method === 'typed')),
   'Signing link: a typed signature is adopted and submitted as an image');
// An uploaded PDF (not a demo paper) comes from the signatures function, which lets a staff signer's link open only for them
await page.evaluate(async () => {
  const real = window.fetch, v = (await import('/app/tests/rpc-fixtures.js')).RPC.public_signature_open;
  window.__answers = { ...window.__answers, public_signature_open: { ...v, file: { name: 'agreement.pdf', pages: v.file.pages } } };
  window.__unfetch = () => { window.fetch = real; delete window.__answers.public_signature_open; };
  window.fetch = (url, o) => /\/functions\/v1\/signatures\?do=file&t=/.test(String(url))
    ? (window.__sigfile = o?.headers, real('/app/samples/vendor-agreement.pdf')) : real(url, o);
});
await page.goto(base + '/#/sign/a0000000-0000-0000-0000-000000000001.' + 'y'.repeat(64));
await page.waitForFunction(() => window.__sigfile && document.querySelector('.sigfield.mine'), null, { timeout: 15000 }).catch(() => {});
ok(await page.evaluate(() => window.__sigfile?.Authorization === 'Bearer mock-sign-in') && await page.locator('.sigfield.mine').count() === 2,
   'Signing link: an uploaded PDF is asked for with the signer\'s own sign-in, and opens with their fields');
await page.evaluate(() => window.__unfetch());
await page.goto(base + '/#/verify/demo'); await page.waitForSelector('#pick');
await page.setInputFiles('#pick', join(root, 'app/samples/permission-slip.pdf'));
await page.waitForSelector('.okbox', { timeout: 5000 }).catch(() => {});
ok(await page.evaluate(() => window.__calls.some(c => c.fn === 'public_signature_verify' && c.params.p_sha256 === '93cd3341384778ffecc47fe6532023859c0a9a3ec34e27adc3169a96d2f81877')),
   'Verify: the file\'s fingerprint is computed in the browser and only the fingerprint is sent');

// Send for signature from a record (0205): a contract's Signatures button shows its envelopes and opens one
await page.goto(base + '/#/business_office/contracts'); await settled();
await page.locator('[data-sigrec]').first().click();
await page.waitForSelector('#dlg .sigstrip a', { timeout: 5000 }).catch(() => {});
ok(await page.locator('#dlg .sigstrip a').count() === 1 && await page.evaluate(() => window.__calls.some(c => c.fn === 'signatures_for_record' && c.params.p_stack === 'procurement' && c.params.p_kind === 'contract')),
   'Contracts: Signatures on a contract lists its envelopes, asked by stack, kind and record');
await page.click('#dlg .x');
// ===== Scan a document (0310) and Contract review (0311): read under the production browser policy, with the made-up
// papers in app/samples. The answers were recorded from the demo district (document-fixtures.js). =====
await page.selectOption('#role', { label: 'AP Manager' }).catch(() => {}); await settled();
await page.goto(base + '/#/business_office/overview'); await settled();
const scanned = async file => {
  await page.evaluate(() => document.querySelector('#dlg').close());
  await page.click('#scandoc'); await page.waitForSelector('#dlg[open] #docfile', { state: 'attached' });
  await page.setInputFiles('#docfile', join(root, 'app/samples', file));
  await page.waitForSelector('#dlg .doccard', { timeout: 60000 }).catch(() => {});
  return { sent: (await calls('recognize_document')).at(-1)?.params, card: await page.locator('#dlg').innerText() };
};
await page.click('#scandoc'); await page.waitForSelector('#dlg .docpick');
ok(await page.locator('#dlg [data-sample]').count() === 6 && /Nothing is sent until you say so/.test(await page.locator('#dlg').innerText()), 'Scan a document: the demo offers six made-up papers, and says nothing is sent until you say so');
{ const { sent, card } = await scanned('sample-invoice.pdf');
  ok(/CH-90001/.test(sent?.p_text) && /invoice/i.test(card) && /Would you like to add this invoice to PO-2304\?/.test(card) && /Why K12 Stack thinks so/.test(card), 'Scan a document: a PDF invoice is read here, recognized, and offered to its order, with why');
  ok(!(await calls('upload_invoice')).length && await page.locator('#dlg #dockind option').count() === 15, 'Scan a document: nothing is sent on recognition alone, and the kind can be corrected');
  if (SHOTS) await shot('scan-invoice');
  await page.locator('#dlg .docacts button.primary').first().click(); await page.waitForSelector('#dlgform');
  ok(await page.inputValue('#dlgform [name=n]') === 'CH-90001' && await page.inputValue('#dlgform [name=p]') === 'PO-2304', 'Scan a document: the invoice form opens filled in, for a person to check'); }
{ const { sent, card } = await scanned('sample-packing-slip.xlsx');
  ok(/PO-2305|PO-/.test(sent?.p_text) && /packing slip/i.test(card), 'Scan a document: an Excel packing slip is read here and recognized');
  await page.locator('#dlg .docacts button.primary').first().click(); await page.waitForSelector('#delform');
  const boxes = page.locator('#delform input[type=number]:not([disabled])'); ok(await boxes.count() >= 1, 'Scan a document: a packing slip opens the count, line by line');
  await boxes.first().fill('1'); await page.locator('#delform button.primary').click(); await page.waitForSelector('#dlg .docdone', { timeout: 5000 }).catch(() => {});
  ok((await calls('record_delivery')).at(-1)?.params.p_lines.length >= 1 && /^[0-9a-f]{64}$/.test((await calls('record_delivery')).at(-1)?.params.p_doc.sha256), 'Scan a document: the person\'s count is what is recorded, with the slip'); }
{ const { sent, card } = await scanned('sample-receipt.png');
  ok(/36\.24/.test(sent?.p_text) && /hardware/i.test(sent?.p_text), 'Scan a document: a photo of a receipt is read on this device under the browser policy' + (sent ? '' : ': ' + card.slice(0, 200)));
  ok(/Would you like to/.test(card) && /reimburse/i.test(card), 'Scan a document: a receipt offers reimbursement'); }
{ const { sent, card } = await scanned('sample-contract-draft.docx');
  ok(/contract|agreement/i.test(sent?.p_text) && /contract/i.test(card), 'Scan a document: a Word contract is read here and recognized'); }
{ await scanned('sample-contract.pdf');
  await page.locator('#dlg .docacts button.primary').first().click(); await page.waitForSelector('#dlgform [name=method]');
  ok(/does not replace/.test(await page.locator('#dlg').innerText()), 'Contract review: the form says it does not replace counsel or Purchasing');
  if (SHOTS) await shot('contract-form');
  await page.evaluate(() => document.querySelector('#dlg').close()); }
await page.goto(base + '/#/business_office/contract-review?r=CR-1'); await settled();
{ const t = await page.textContent('main');
  ok(await page.locator('main .crf').count() >= 3 && /read /.test(t) && await page.locator('main .crf a[href^="https://"]').count() >= 1, 'Contract review: every open check shows what it found, its source and the day it was read');
  ok(await page.locator('#clear[disabled]').count() === 1, 'Contract review: it cannot be cleared while something is open');
  await page.locator('main [data-ans]').first().click(); await page.waitForSelector('#dlgform [name=a]');
  await page.selectOption('#dlgform [name=a]', 'Ask counsel'); await page.locator('#dlgform button.primary').click();
  await page.waitForFunction(() => window.__calls.some(c => c.fn === 'answer_contract_finding'), null, { timeout: 5000 }).catch(() => {});
  ok((await calls('answer_contract_finding')).at(-1)?.params.p_id === 'CR-1', 'Contract review: an answer is saved against its check'); await shot('contract-review-one'); }
await page.goto(base + '/#/business_office/contract-review'); await settled();
await page.click('main .tabs button:text-is("What it checks")'); await settled();
{ const t = await page.textContent('main'); ok(/Your district's rules/.test(t) && /Texas law/.test(t) && /were not read/.test(t), 'Contract review: what it checks lists every rule and what it does not cover'); }

// Signatures wait in the to-do list (0299): no stack's menu has a Signatures screen, and the page still opens by its link
await page.goto(base + '/#/business_office/signatures'); await settled();
ok(await page.locator('main h1').first().innerText() === 'Signatures' && await page.locator('#nav a', { hasText: 'Signatures' }).count() === 0,
   'Signatures: no stack\'s menu has it, and its page still opens from a link');
await page.click('#new'); await page.fill('#dlgform [name=title]', 'Bus lease (demo)');
await page.click('#dlgform button.primary');
await page.waitForFunction(() => window.__calls.some(c => c.fn === 'signature_envelope_save'), null, { timeout: 5000 }).catch(() => {});
ok((await calls('signature_envelope_save')).at(-1)?.params?.p_fields?.title === 'Bus lease (demo)' && /signatures\?e=X-1$/.test(page.url()),
   'Signatures: New envelope creates the draft and opens it');
// ===== The App (app/me/): only an interface over my_work() and my_day() (docs/design/app.md) =====
await page.setViewportSize({ width: 390, height: 844 });
await page.goto(base + '/app/me/index.html');
await page.waitForSelector('[data-persona]');
ok(await page.locator('.me-signin h1').innerText() === 'Sign in to your work', 'App: without a person it opens on sign-in, with the demo district\'s people to try');
ok(await page.locator('.me-signin[data-theme="dark"] .me-orbit[aria-hidden="true"] i').count() === 4 && await page.evaluate(() => getComputedStyle(document.querySelector('.me-signin')).backgroundColor) === 'rgb(0, 0, 0)',
   'App: the sign-in screen carries the Orbit, a core with four rings, on black in either theme');
await page.evaluate(() => { window.__calls.length = 0; });
await page.locator('[data-persona="wo_director"]').click();
await page.waitForSelector('.me-todo');
ok((await calls('start_demo'))[0]?.params.p_persona === 'wo_director', 'App: choosing a person is the demo\'s own start_demo');
ok(await page.locator('.me-count').innerText() === '3' && await page.locator('.me-todo').count() === 3, 'App: the to-dos and the red count come from my_work()');
ok(await page.locator('.me-work a').count() === 1 && await page.locator('.me-work a').getAttribute('href') === '/#/work_orders', 'App: under the to-dos, the stacks this person works in');
ok(await page.locator('.me-workhead').innerText() === 'Stacks' && await page.locator('.me-stacks').count() === 0, 'App: they are called Stacks, and a short list is not folded');
ok(await page.locator('#actas option').count() === new Set(await page.locator('#actas option').evaluateAll(o => o.map(x => x.value))).size && await page.locator('#actas option:text-is("Superintendent")').count() === 1, 'App: Working as lists each person once');
ok(await page.locator('a.me-todo').first().getAttribute('href') === '/#/work_orders/work-orders', 'App: a to-do points at its stack\'s own screen');
{ const b = await page.locator('#scandoc').boundingBox();
  ok(b && b.y + b.height <= 844 && b.height >= 44, 'App: Scan a document is in reach at the bottom of the list'); }
// Due colors (Thomas, Dec 22): the two to-dos past their due day have the red edge and say so; the undated one is plain.
ok(await page.locator('a.me-todo.due-past').count() === 2 && await page.locator('a.me-todo:not(.due)').count() === 1
   && /Past due · Dec 17/.test(await page.locator('a.me-todo.due-past').first().innerText())
   && await page.locator('a.me-todo.due-past').first().evaluate(e => getComputedStyle(e).borderLeftWidth) === '4px',
   'App: a to-do past its due day has a red left edge and the words "Past due"; one with no due date is plain');
ok(await page.locator('#sentdocs').getAttribute('href') === '/#/signatures', 'App: the documents a person sent or signed are one link under the to-dos');
ok(await page.locator('.me-list input').count() === 0 && await page.locator('.me-list button').count() === 0,
   'App: nothing on the list can be ticked off or decided there');
{ // Everything above the first to-do stays within a fifth of a phone screen, and the switch sits side by side
  const top = await page.locator('.me-todo').first().evaluate(e => e.getBoundingClientRect().top);
  ok(top <= 844 * 0.2 + 1, `App: the first to-do starts within 20% of a phone screen (${Math.round(top)}px of 844)`);
  const [a, b] = await page.locator('.me-switch button').evaluateAll(bs => bs.map(x => x.getBoundingClientRect()));
  ok(Math.abs(a.top - b.top) < 1 && b.left > a.left, 'App: My role and My employee file sit side by side on a phone'); }
// Opening a to-do: a card that walks through the stack's checks, then recommends; it decides nothing
await page.locator('a.me-todo').first().click();
await page.waitForSelector('#dlg[open] .checks li');
ok((await calls('my_work_review'))[0]?.params.p_key === 'WO-1042', 'App: opening a to-do asks the stack for its checks (my_work_review)');
ok(await page.locator('#dlg .checks li').count() === 3 && await page.locator('#dlg .checks li.ok').count() === 1
   && await page.locator('#dlg .checks li.bad').count() === 1 && await page.locator('#dlg .checks li.warn').count() === 1,
   'App: the card shows each check as passed, needs review or stop');
ok(await page.locator('#dlg .checks li.bad .ck-fix').innerText() === 'To correct it: Assign it now so work can start.', 'App: a check that did not pass says how to correct it');
ok(await page.locator('#dlg .checks li.ok .ck-fix').count() === 0 && /Assign now/.test(await page.locator('#dlg .rechead').innerText()), 'App: the recommendation follows the checks');
ok(await page.locator('#dlg button:not(.x):not(#notnow), #dlg input').count() === 0, 'App: the card has no decision on it, only the way into the stack');
{ // The checks resolve one after another (the website's movement), and all of them are shown once it settles.
  // Their styles load with the first card (app/checks.css, ui.js needCheckCss), so wait for the file before reading a
  // delay: read too early, every delay is 0 and this check fails on a slow runner (it did, 2026-12-11).
  await page.waitForFunction(() => { const e = document.querySelectorAll('#dlg .checks .ck-ico svg')[1]; return e && parseFloat(getComputedStyle(e).animationDelay) > 0; }, null, { timeout: 10000 }).catch(() => {});
  const delays = await page.locator('#dlg .checks .ck-ico svg').evaluateAll(els => els.map(e => parseFloat(getComputedStyle(e).animationDelay)));
  ok(delays.length === 3 && delays[0] < delays[1] && delays[1] < delays[2], `App: each check resolves after the one before it (${delays.join(', ')}s)`);
  await page.waitForFunction(() => getComputedStyle(document.querySelector('#dlg .rechead')).opacity === '1', null, { timeout: 6000 });
  ok(true, 'App: the recommendation appears after the last check'); }
if (SHOTS) await shot('app-me-card');
await page.locator('#dlg .me-go').click();
await page.waitForFunction(() => /^#\/work_orders/.test(location.hash) && document.querySelector('main h1'));
ok(await page.evaluate(() => !window.__calls.some(c => c.fn === 'start_demo' && c.params.p_persona !== 'wo_director')), 'App: opening a to-do keeps the same person in the demo');
await page.goto(base + '/app/me/index.html');
await page.waitForSelector('[data-persona]');   // the mock forgets who you are on a new page; a real session does not
await page.locator('[data-persona="wo_director"]').click();
await page.waitForSelector('.me-todo');
await page.locator('[data-side="file"]').click();
await page.waitForSelector('.me-cols');
ok(/Pay stubs/.test(await page.locator('.me-main').innerText()) && /State personal leave/.test(await page.locator('.me-nums').innerText()),
   'App: the employee file is the Employee Stack\'s my_day(): pay stubs and leave balances');
ok(await page.locator('.me-band.file').count() === 1, 'App: a band says which side you are on');
if (SHOTS) await shot('app-me-file');
await page.locator('[data-side="role"]').click();
await page.waitForSelector('.me-todo');
if (SHOTS) await shot('app-me-todos');
{ // The tabs and their buttons still fit a phone, and Settings holds Change user and the way out
  ok(await page.evaluate(() => document.documentElement.scrollWidth <= innerWidth), 'App: nothing runs off a phone\'s screen');
  await page.click('#settings'); await page.waitForSelector('#dlg[open] #changeuser');
  ok(await page.locator('#dlg #signout').innerText() === 'Leave the demo' && await page.locator('#dlg a[href="/#/me/security"]').count() === 0, 'App: Settings has Change user in the demo'); await shot('app-me-settings');
  await page.click('#dlg .x');
  // Someone with many stacks: one folded line, and every stack inside it
  await page.selectOption('#actas', { label: 'Superintendent' }); await page.waitForSelector('.me-stacks');
  ok(await page.locator('.me-stacks[open]').count() === 0 && await page.locator('.me-stacks a').count() > 10, 'App: the superintendent\'s stacks are folded into one line'); await shot('app-me-stacks');
  await page.click('.me-stacks summary'); ok(await page.locator('.me-stacks a').first().isVisible(), 'and open with a tap');
  await page.selectOption('#actas', { label: 'Director of Maintenance' }); await page.waitForSelector('.me-workhead'); await page.waitForSelector('#links a');
  // Help for every employee, and the district's other systems (0358, 0359)
  ok(await page.locator('nav[aria-label="Help and people"] a').count() === 4 && await page.locator('#links a[href^="https://"][rel="noopener noreferrer"][target="_blank"]').count() === await page.locator('#links a').count(),
     'App: my tickets, guides and the directory are one tap away, and links to other systems open their own page'); await shot('app-me-links'); }
// Dashboard: the stacks' own measures; the App computes nothing and saves only the person's choice
await page.locator('[data-tab="dash"]').click();
await page.waitForSelector('.me-tile');
ok(await page.locator('.me-tile').count() === 2 && await page.locator('.me-tile b').first().innerText() === '37', 'App: the dashboard shows the measures my_measures() marks as shown');
ok(/Buildings are safe, clean and ready/.test(await page.locator('.me-goal h3').first().innerText()) && /Every day counts/.test(await page.locator('.me-goal').first().innerText()), 'App: the measures sit under the goal they serve and the district priority it carries out');
ok(/better than the four weeks before/.test(await page.locator('.me-lead h2').innerText()) && /WO-1047/.test(await page.locator('.me-focus').innerText()), 'App: it opens on what went well and one good next step');
ok(/Needs attention/.test(await page.locator('.me-tile').nth(1).innerText()), 'App: a color is always beside the word that says it');
ok(await page.locator('.me-count').innerText() === '3', 'App: the to-do count stays on its tab while the dashboard is open');
await shot('app-me-dashboard');
await page.locator('.me-tile').first().click(); await page.waitForSelector('#dlg .me-big');
ok(await page.locator('#dlg a.me-go').getAttribute('href') === '/#/work_orders/work-orders', 'App: every number opens the records behind it');
ok(await page.locator('#dlg .me-bars path').count() === 2 && await page.locator('#dlg .me-bars td').count() === 6 && await page.locator('#dlg .me-bars th[scope=row]').count() === 6 && /How it is counted/.test(await page.locator('#dlg').innerText()), 'App: a measure opens to its four-week periods, the numbers in a table, and how it is counted');
await shot('app-me-measure'); await page.locator('#dlg .x').click();
await page.evaluate(() => { window.__calls.length = 0; });
await page.locator('#customize').click();
await page.waitForSelector('[data-pick]');
await page.locator('[data-pick="facilities.work:urgent"]').click();
await page.waitForFunction(() => window.__calls.some(c => c.fn === 'save_my_measures'));
ok(JSON.stringify((await calls('save_my_measures'))[0].params.p_ids) === JSON.stringify(['facilities.work:open', 'facilities.work:past', 'facilities.work:urgent']),
   'App: Customize saves the person\'s choice through save_my_measures()');
await page.waitForSelector('#customize'); await page.locator('#customize').click();
await page.waitForSelector('#goals'); await page.locator('#goals').click(); await page.waitForSelector('[data-target]');
ok(await page.locator('[data-goal]').count() === 1 && await page.locator('.me-gcard').count() === 2, 'App: a leader sees every goal and can change only the ones they lead');
await shot('app-me-goals');
await page.locator('[data-target="facilities.work:on_time"]').click(); await page.locator('#tn').fill('90'); await shot('app-me-target'); await page.locator('#tform button[type=submit]').click();
await page.waitForFunction(() => window.__calls.some(c => c.fn === 'save_measure_target'));
{ const p = (await calls('save_measure_target'))[0].params; ok(p.p_measure === 'facilities.work:on_time' && p.p_target === 90 && p.p_used === true, 'App: a target is saved through save_measure_target(), with the reason people see'); }
await page.waitForSelector('#back'); await page.locator('#back').click(); await page.waitForSelector('.me-tile');
ok(/gym leak fixed/.test(await page.locator('.me-thanks').first().innerText()) && /Dana Whitfield, Director/.test(await page.locator('.me-thanks').first().innerText()), 'App: a thank-you shows with the name of the person who sent it');
await page.locator('#thank').click(); await page.locator('#thp').selectOption('p7'); await page.locator('#tha').fill('You had the cooler running before lunch.'); await shot('app-me-thank'); await page.locator('#thform button[type=submit]').click();
await page.waitForFunction(() => window.__calls.some(c => c.fn === 'send_thanks'));
{ const p = (await calls('send_thanks'))[0].params; ok(p.p_person === 'p7' && /cooler/.test(p.p_about), 'App: a leader thanks one person in their own words, through send_thanks()'); }
await page.locator('[data-tab="todo"]').click();
await page.waitForSelector('.me-todo');
await page.waitForFunction(() => /Phone notifications are not connected in this demo|Notify this device|iPhone/.test(document.querySelector('#phone')?.innerText || '') || document.querySelector('#phone')?.innerHTML === '');
ok(await page.locator('link[rel=manifest]').count() === 1 && await page.locator('#phone #push-on').count() === 0, 'App: it can be added to a phone, and with no push keys set it offers nothing it cannot do');
// The assistant: "it's cold in here" is walked through, checked by the stack, and sent only on the person's yes
const ask = async text => { await page.locator('#asst-in').fill(text); await page.locator('#asst-form button[type=submit]').click(); };
await page.evaluate(() => { window.__calls.length = 0; });
await ask("it's cold in here");
await page.waitForFunction(() => /Which campus or building/.test(document.querySelector('#asst-reply')?.innerText || ''));
ok(/sorry it's cold/.test(await page.locator('#asst-reply').innerText()), 'App: the assistant answers kindly, knows it is a maintenance problem, and asks for the campus first');
ok(!(await calls('process_step')).some(c => c.params.p_op === 'submit'), 'App: nothing is sent while it is still asking');
await page.locator('#asst-reply [data-say="Riverbend Elementary"]').click();
await page.waitForFunction(() => /Which room or area/.test(document.querySelector('#asst-reply')?.innerText || ''));
ok(true, 'App: it asks only for what is still missing, one question at a time');
await ask('204');
await page.waitForSelector('#asst-reply .checks li');
{ const pv = (await calls('process_step')).find(c => c.params.p_op === 'preview');
  ok(pv && pv.params.p_args.facts.location_key === 'RBE' && pv.params.p_args.facts.room === '204' && pv.params.p_args.facts.category === 'HVAC' && pv.params.p_args.facts.title === 'Room is too cold',
     'App: it worked out the problem and the kind of work itself, and took the campus and room from the answers'); }
ok(await page.locator('#asst-reply .checks li').count() === 3 && await page.locator('#asst-send').count() === 1, 'App: the stack\'s own checks run as a check card before anything is sent');
ok(!(await calls('process_step')).some(c => c.params.p_op === 'submit'), 'App: still nothing sent');
if (SHOTS) await shot('app-me-assistant');
await page.locator('#asst-send').click();
await page.waitForFunction(() => /Done\./.test(document.querySelector('#asst-reply')?.innerText || ''));
{ const sb = (await calls('process_step')).filter(c => c.params.p_op === 'submit');
  ok(sb.length === 1 && sb[0].params.p_args.said === "it's cold in here" && /WO-1050/.test(await page.locator('#asst-reply').innerText()), 'App: pressing Send it submits once, through the stack, and says what was opened'); }
await ask('how many work orders are past deadline');
await page.waitForFunction(() => /From your dashboard/.test(document.querySelector('#asst-reply')?.innerText || ''));
ok(await page.locator('#asst-reply dl.facts dd').count() === 1 && await page.locator('#asst-reply dl.facts dd').innerText() === '4' && /Past deadline/.test(await page.locator('#asst-reply dl.facts dt').innerText())
   && await page.locator('.me-tile').count() === 0 && (await calls('process_step')).filter(c => c.params.p_op === 'submit').length === 1,
   'App: a "how many" question is answered in words with the number my_measures() publishes, where the person is, and sends nothing');
await ask('show my dashboard');
await page.waitForSelector('.me-tile');
ok(true, 'App: the assistant also takes a person where they ask to go');
await page.locator('[data-tab="todo"]').click();
await page.waitForSelector('.me-todo');
// Voice: the microphone asks first, types what it hears, replies aloud, and sends on a spoken yes only after the request is read back
await page.addInitScript(() => {
  window.__spoken = [];
  window.SpeechRecognition = class { start() { window.__rec = this; } stop() { this.onend?.(); } };
  window.SpeechSynthesisUtterance = class { constructor(t) { this.text = t; } };
  Object.defineProperty(window, 'speechSynthesis', { configurable: true, value: { cancel() {}, getVoices: () => [{ localService: true, lang: 'en-US' }], speak: u => window.__spoken.push(u.text) } });
});
await page.goto(base + '/app/me/index.html'); await page.waitForSelector('[data-persona]');
await page.locator('[data-persona="wo_director"]').click(); await page.waitForSelector('#asst-mic');
const hearSay = text => page.evaluate(t => { const r = window.__rec; r.onresult({ results: [Object.assign([{ transcript: t }], { isFinal: true })] }); r.onend(); }, text);
await page.locator('#asst-mic').click();
ok(/may send the sound to the browser's maker/.test(await page.locator('#asst-reply').innerText()) && await page.evaluate(() => !window.__rec), 'App: the microphone says where the sound may go before it listens');
await page.locator('#asst-mic-ok').click();
await page.waitForFunction(() => document.querySelector('#asst-mic')?.getAttribute('aria-pressed') === 'true');
await page.evaluate(() => { window.__calls.length = 0; });
await hearSay("it's cold in here");
await page.waitForFunction(() => /Which campus or building/.test(document.querySelector('#asst-reply')?.innerText || ''));
ok(/You: it's cold in here/.test(await page.locator('#asst-reply').innerText()) && (await page.evaluate(() => window.__spoken)).some(t => /Which campus or building/.test(t) && !/Riverbend/.test(t)),
   'App: what was heard is asked as if typed, and the question is spoken without reading out the buttons');
await page.locator('#asst-reply [data-say="Riverbend Elementary"]').click();
await page.waitForFunction(() => /Which room or area/.test(document.querySelector('#asst-reply')?.innerText || ''));
await page.locator('#asst-mic').click(); await hearSay('room 204');
await page.waitForSelector('#asst-send');
ok((await page.evaluate(() => window.__spoken)).some(t => /Here is what I have/.test(t)) && (await calls('process_step')).every(c => c.params.p_op !== 'submit'),
   'App: a spoken request is read back, and nothing is sent before a yes');
await page.locator('#asst-mic').click(); await hearSay('yes send it');
await page.waitForFunction(() => /Done\./.test(document.querySelector('#asst-reply')?.innerText || ''));
ok((await calls('process_step')).filter(c => c.params.p_op === 'submit').length === 1, 'App: a spoken yes after the read-back sends the request once, as Siri does');
await page.locator('#asst-mic').click(); await hearSay("it's cold in here");
await page.waitForFunction(() => /Which campus or building/.test(document.querySelector('#asst-reply')?.innerText || ''));
await page.locator('#asst-mic').click(); await hearSay('cancel');
await page.waitForFunction(() => /Nothing was sent/.test(document.querySelector('#asst-reply')?.innerText || ''));
ok((await calls('process_step')).filter(c => c.params.p_op === 'submit').length === 1, 'App: a spoken cancel sends nothing');

// The seven screens school staff open most, on a phone (390 by 844): nothing runs off the side, and what a thumb presses is 44 pixels
await page.setViewportSize({ width: 390, height: 844 });
{ const thumbs = sel => page.locator(sel).evaluateAll(els => els.filter(e => e.checkVisibility() && e.getBoundingClientRect().height > 0).map(e => [e.getBoundingClientRect(), e])
    .filter(([r, e]) => r.height < 43.5 || (e.matches('.topbar button, .themebtn, .side-close') && r.width < 43.5)).map(([r, e]) => `${Math.round(r.width)}x${Math.round(r.height)} ${e.outerHTML.slice(0, 70)}`));
  const phone = async (name, press) => {
    const wide = await page.evaluate(() => [document.documentElement.scrollWidth, innerWidth]);
    ok(wide[0] <= wide[1], `Phone: ${name} fits the screen (${wide.join(' of ')})`);
    const low = await thumbs(press); ok(!low.length, `Phone: ${name}, every main button and menu link is at least 44 pixels${low.length ? ': ' + low.slice(0, 6).join(' | ') : ''}`);
    const zoom = await page.locator('main input:not([type=checkbox]):not([type=radio]):not([type=hidden]), main select, main textarea').evaluateAll(els => els.filter(e => e.checkVisibility() && parseFloat(getComputedStyle(e).fontSize) < 16).map(e => e.outerHTML.slice(0, 60)));
    ok(!zoom.length, `Phone: ${name}, no field makes an iPhone zoom in${zoom.length ? ': ' + zoom.slice(0, 4).join(' | ') : ''}`); };
  await page.goto(base + '/app/me/index.html'); await page.waitForSelector('[data-persona]');
  await page.locator('[data-persona="wo_director"]').click(); await page.waitForSelector('.me-todo');
  await phone('/me', '.me-head button, .me-band select, .me-tabs button, .me-main button, .me-bar button, .me-work a, .me-help a');
  { const bar = await page.locator('.me-bar').boundingBox(); await page.evaluate(() => { const t = document.querySelector('#toast'); t.textContent = 'Saved'; t.className = 'ok'; t.style.display = 'block'; });
    const t = await page.locator('#toast').boundingBox(); ok(t.y + t.height <= bar.y + 1 && Math.abs(bar.y + bar.height - 844) <= 1, 'Phone: the ask bar stays at the bottom, and a message shows above it'); }
  for (const [name, hash] of [['Requests', '#/campus/my-requests'], ['Work orders', '#/work_orders/work-orders'], ['IT tickets', '#/technology/tickets'], ['Attendance', '#/student_records/attendance'], ['My time and pay', '#/campus/my-hr'], ['Elevate', '#/elevate/overview']]) {
    await page.goto(`${base}/${hash}`); await page.waitForSelector('#nav a'); await settled();
    await phone(name, '.topbar button, .side a, .side button, .side select, .side summary, main button.primary, main a.primary, main .btn, main .tabs button, main .chip');
    await shot('phone-' + name.toLowerCase().replace(/ /g, '-')); }
  // The menu slides over the screen, with room beside it to tap
  await page.click('#menu'); await page.waitForFunction(() => document.querySelector('.side').getBoundingClientRect().left === 0);
  ok(await page.evaluate(() => innerWidth - document.querySelector('.side').getBoundingClientRect().right >= 44 && getComputedStyle(document.documentElement).scrollPaddingTop === '72px'), 'Phone: the menu leaves a strip of the screen beside it');
  await page.evaluate(() => document.body.classList.remove('navopen')); }
await page.setViewportSize({ width: 1280, height: 900 });

{ const found = Object.entries(access).sort((a, b) => b[1].length - a[1].length);
  console.log(`Accessibility: ${found.length} problems`); for (const [what, at] of found) console.log(`  ${what} | ${at.length} | ${at[0]}`);
  ok(found.length === 0, 'WCAG 2.1 AA: nothing a machine can find on any screen, light or dark (app/tests/a11y.mjs)'); }
ok(errors.length === 0, 'No script errors' + (errors.length ? ': ' + errors.join(' | ') : ''));
console.log(`${checks} checks`);
await browser.close();
server.close();
