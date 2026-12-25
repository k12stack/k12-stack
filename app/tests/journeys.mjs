// The demo as its people use it: one person after another, pressing every link on their own menu, light and dark, on a desk
// and on a phone (390 by 844), and what each of them came for. It fails when a screen doesn't replace the one before, when the
// tab keeps an old name, when a screen says a person's role is wrong because the server was busy, when something waits for
// good, or on any error in the page. Same browser, server and recorded district as app/tests/smoke.mjs; CI job "journeys".
// Run: node app/tests/journeys.mjs   (ONLY=wo_director for one person)
import { createServer } from 'node:http';
import { readFile } from 'node:fs/promises';
import { join, extname, dirname } from 'node:path';
import { fileURLToPath } from 'node:url';
import { createRequire } from 'node:module';
const { chromium } = createRequire(import.meta.url)('playwright');
const root = join(dirname(fileURLToPath(import.meta.url)), '..', '..');
const types = { '.html': 'text/html', '.js': 'text/javascript', '.mjs': 'text/javascript', '.css': 'text/css', '.json': 'application/json', '.wasm': 'application/wasm' };
const CSP = JSON.parse(await readFile(join(root, 'vercel.json'), 'utf8')).headers[0].headers.find(h => h.key === 'Content-Security-Policy').value;
const { rewrites } = JSON.parse(await readFile(join(root, 'vercel.json'), 'utf8'));
const server = createServer(async (req, res) => {
  let p = decodeURIComponent(req.url.split('?')[0]); p = rewrites.find(r => r.source === p)?.destination || p;   // the addresses production has
  if (p === '/app/config.js') { res.writeHead(200, { 'content-type': 'text/javascript' }); return res.end('window.K12_CONFIG={supabaseUrl:"http://mock",supabaseKey:"mock"};'); }
  try { const body = await readFile(join(root, p)); res.writeHead(200, { 'content-type': types[extname(p)] || 'application/octet-stream', 'content-security-policy': CSP }); res.end(body); }
  catch { res.writeHead(404); res.end('not found'); }
}).listen(0);
const base = `http://127.0.0.1:${server.address().port}`;
const { titleFor } = await import('../titles.js');

const PEOPLE = [   // who, their login, their stack
  ['Superintendent', 'supt_business_office', 'business_office'], ['Finance chief', 'bo_finance_chief', 'business_office'], ['Accounts Payable manager', 'bo_ap_manager', 'business_office'],
  ['Director of Maintenance', 'wo_director', 'work_orders'], ['Director of Facility Rentals', 'fr_director', 'facility_rentals'], ['Director of Transportation', 'transportation_director', 'transportation'],
  ['System Architect', 'core', 'core'], ['Teacher', 'learning_teacher', 'learning'], ['Outside renter', 'fr_renter', 'facility_rentals']];
const only = process.env.ONLY;
let checks = 0; const failed = [];
const ok = (cond, msg, more = '') => { if (cond) { checks++; console.log('ok - ' + msg); } else { failed.push(msg); console.error(`FAIL - ${msg}${more ? '\n       ' + more : ''}`); } };

const browser = await chromium.launch();
/** A window of its own for each person, so one person's trouble is not the next one's. */
async function open(name) {
  const page = await (await browser.newContext({ viewport: { width: 1360, height: 900 }, reducedMotion: 'reduce' })).newPage(), wrong = [];
  page.setDefaultTimeout(20000);
  page.on('pageerror', e => wrong.push('error: ' + e.message));
  page.on('console', m => { if (m.type() === 'error' && !/fonts\.g/.test(m.text())) wrong.push('console: ' + m.text()); });
  page.on('response', r => { if (r.status() >= 400 && r.url().startsWith(base)) wrong.push(`${r.status()} ${r.url().slice(base.length)}`); });
  await page.route('**/app/vendor/supabase-js-*.mjs', async route => route.fulfill({ contentType: 'text/javascript', body: await readFile(join(root, 'app/tests/mock-supabase.js'), 'utf8') }));
  await page.route('https://fonts.googleapis.com/**', route => route.fulfill({ contentType: 'text/css', body: '' }));
  return Object.assign(page, { wrong, who: name });
}
const drawn = page => page.waitForFunction(() => document.querySelector('main h1') && !document.querySelector('main .skel') && !/Loading/.test(document.querySelector('main').textContent));
const words = page => page.evaluate(() => document.querySelector('main').innerText);
// What follows a table (its Download, Show all, a folded list, a form's buttons) can be seen whole and pressed at its very top
const covered = page => page.evaluate(() => { document.querySelectorAll('main details').forEach(d => { if (d.querySelector('.tablewrap')) d.open = true; });
  return [...document.querySelectorAll('main :is(button, summary, a[href], input, select)')].filter(b => {
    if (!document.querySelector('main .tablewrap') || !b.checkVisibility({ visibilityProperty: true })) return false;
    b.scrollIntoView({ block: 'center', behavior: 'instant' }); const r = b.getClientRects()[0], over = r && document.elementFromPoint(r.left + r.width / 2, r.top + 2)?.closest('.tablewrap');
    return over && !over.contains(b);
  }).map(b => (b.textContent.trim() || b.getAttribute('aria-label') || b.tagName).slice(0, 30)); });
const WRONG = /You don't have access|having trouble loading|took too long to answer|can't be reached|Something went wrong|isn't ready yet|undefined|\[object Object\]|\bNaN\b/;
const fits = page => page.evaluate(() => { const over = document.documentElement.scrollWidth - innerWidth; if (over <= 1) return ''; const el = [...document.querySelectorAll('main *')].filter(e => e.getBoundingClientRect().right > innerWidth + 1 && !e.closest('.tablewrap')).at(0) || [...document.querySelectorAll('main .tablewrap *')].find(e => getComputedStyle(e).position === 'absolute'); return `${over}px too wide${el ? ` at ${el.tagName.toLowerCase()}.${String(el.className).split(' ')[0]}` : ''}`; });
async function run(name, fn) {
  if (only && !name.includes(only)) return;
  const page = await open(name);
  try { await fn(page); } catch (e) { ok(false, `${name}: went to the end`, `${e.message.split('\n')[0]} at ${page.url()}\n       ${(await words(page).catch(() => '')).slice(0, 300).replace(/\n/g, ' ')}`); }
  ok(!page.wrong.length, `${name}: no error, and nothing missing, in the page`, [...new Set(page.wrong)].slice(0, 6).join('\n       '));
  await page.context().close();
}
const as = async (page, key, stack) => { await page.goto(`${base}/#/${stack}`); await page.waitForSelector('#nav a'); await drawn(page); if (await page.locator('#role').count()) { await page.selectOption('#role', key); await page.waitForTimeout(50); await drawn(page); } };

// ---------------------------------------------------------------- every person's own menu
const walk = ([who, key, stack]) => run(`${who} (${key})`, async page => {
  await as(page, key, stack);
  const menu = await page.locator('#nav a').evaluateAll(as => as.map(a => ({ name: a.textContent.trim(), href: a.getAttribute('href') })));
  const stuck = [], tabs = [], said = [], wide = [], slow = [], under = [];
  for (const v of [...menu.slice(1), menu[0]]) {   // the first is open already
    const was = await words(page);
    await page.click(`#nav a[href="${v.href}"]`);
    // The screen before is gone at once: the menu marks the new one and its shape or its words are there
    if (!await page.evaluate(async h => { await new Promise(r => setTimeout(r, 50)); return document.querySelector('#nav [aria-current]')?.getAttribute('href') === h; }, v.href)) slow.push(v.name);
    await drawn(page); await page.waitForTimeout(20);   // the tab is named once the screen is drawn
    const now = await words(page), title = await page.title(), h1 = (await page.textContent('main h1')).trim(), part = titleFor(v.href).split(' · ');
    if (now === was) stuck.push(v.name);
    if (![part[0], h1].includes(title.split(` · ${part[1]} · `)[0]) || !title.endsWith(' · K12 Stack')) tabs.push(`${v.name}: "${title}"`);
    if (WRONG.test(now)) said.push(`${v.name}: ${now.match(WRONG)[0]}`);
    const c = await covered(page); if (c.length) under.push(`${v.name}: ${c.join(', ')}`);
  }
  await page.emulateMedia({ colorScheme: 'dark' }); await page.setViewportSize({ width: 390, height: 844 });
  for (const v of menu) { await page.evaluate(h => { location.hash = h; }, v.href); await page.waitForTimeout(20); await drawn(page); const w = await fits(page); if (w) wide.push(`${v.name}: ${w}`); }
  ok(menu.length > 0 && !stuck.length, `${who}: each of ${menu.length} links on the menu replaces the screen before`, stuck.join(', '));
  ok(!slow.length, `${who}: the menu marks what was pressed at once`, slow.join(', '));
  ok(!tabs.length, `${who}: the tab is named for the screen`, tabs.slice(0, 8).join('; '));
  ok(!said.length, `${who}: no screen says the role is wrong, that something broke, or a word no person wrote`, said.slice(0, 8).join('; '));
  ok(!under.length, `${who}: no button is covered by the table above it`, under.slice(0, 10).join('; '));
  ok(!wide.length, `${who}: every screen fits a phone 390 wide, in dark`, wide.slice(0, 40).join('; '));
});
// Three at a time
const queue = [...PEOPLE], next = async () => { while (queue.length) await walk(queue.shift()); };
await Promise.all([next(), next(), next()]);

// ---------------------------------------------------------------- what they came for
await run('New work order', async page => {
  await as(page, 'wo_director', 'work_orders'); await page.click('#new'); await page.waitForSelector('#dlg[open] #dlgform [name=t]');
  ok(true, 'New work order: the button opens the form');
});
await run('Server busy', async page => {
  await as(page, 'wo_director', 'work_orders');
  const busy = { failed: { code: 'PGRST002', message: 'Could not query the database for the schema cache. Retrying.' }, status: 503 };
  await page.evaluate(b => { window.__answers = { wo_app_overview: b }; }, busy);
  await page.click('#nav a >> nth=1'); await drawn(page); await page.click('#nav a >> nth=0'); await page.waitForSelector('main [data-retry]');
  const t = await words(page);
  ok(/We're having trouble loading this right now\. Your access hasn't changed\./.test(t) && !/belongs to the|don't have access|your role/i.test(t), 'Server busy: a screen says it is having trouble, never that the role is wrong');
  ok(await page.locator('#nav a').count() > 3 && await page.locator('#role').count() === 1, 'Server busy: the person and their menu stay');
  await page.evaluate(() => { window.__answers = {}; }); await page.click('main [data-retry]'); await page.waitForSelector('#new');
  ok(true, 'Server busy: Try again draws the screen');
  await page.evaluate(b => { window.__answers = { whoami: b }; }, busy); await page.click('#nav a >> nth=1'); await page.waitForSelector('main [data-retry]');
  ok(/#\/work_orders\//.test(page.url()) && /still/.test(await words(page)) && await page.locator('.role').count() === 0, 'Server busy: nobody is sent back to choose a role');
  await page.evaluate(() => { window.__answers = {}; }); await page.click('main [data-retry]'); await drawn(page);
  await page.evaluate(() => { window.__answers = { wo_app_overview: { failed: { code: '42501', message: 'permission denied for function wo_app_overview' }, status: 403 } }; });
  await page.click('#nav a >> nth=0'); await page.waitForFunction(() => /This screen belongs to the Maintenance office\. Contact Maintenance if you need access\./.test(document.querySelector('main').textContent));
  ok(await page.locator('main [data-retry]').count() === 0, 'A refusal says so, and offers no second try');
  page.wrong.length = 0;
});
await run('Scan a document', async page => {
  await as(page, 'bo_ap_manager', 'business_office');
  await page.click('#scandoc'); await page.waitForSelector('#dlg .docpick'); const papers = await page.locator('#dlg [data-sample]').evaluateAll(b => b.map(x => x.dataset.sample)); const bad = [];
  for (const f of papers) { await page.evaluate(() => document.querySelector('#dlg').close()); await page.click('#scandoc'); await page.click(`#dlg [data-sample="${f}"]`); await page.waitForSelector('#dlg .doccard, #dlg .docfail:not([hidden])', { timeout: 60000 }); if (!await page.locator('#dlg .doccard').count()) bad.push(f); }
  ok(papers.length === 6 && !bad.length, 'Scan a document: each of the six made-up papers is read and recognized', bad.join(', '));
  await page.evaluate(() => { document.querySelector('#dlg').close(); window.__answers = { recognize_document: { failed: { code: 'XX000', message: 'boom' }, status: 500 } }; });
  await page.click('#scandoc'); await page.click('#dlg [data-sample="sample-invoice.pdf"]'); await page.waitForSelector('#dlg [data-again-read]', { timeout: 60000 });
  ok(/Couldn't read that file automatically\. Try again or attach it manually\./.test(await page.locator('#dlg').innerText()) && !await page.locator('#dlg .docwait').isVisible(), 'Scan a document: a failure is said in the window, and nothing goes on turning');
  await page.evaluate(() => { window.__answers = {}; }); await page.click('#dlg [data-byhand]'); await page.waitForSelector('#dlg .doccard'); ok(/Choose what this is/.test(await page.locator('#dlg').innerText()) && await page.locator('#dlg #dockind').count() === 1, 'Scan a document: attaching it by hand asks what it is');
  await page.evaluate(() => { document.querySelector('#dlg').close(); window.__answers = { recognize_document: { failed: { code: 'XX000', message: 'boom' }, status: 500 } }; }); await page.click('#scandoc'); await page.click('#dlg [data-sample="sample-invoice.pdf"]'); await page.waitForSelector('#dlg [data-again-read]', { timeout: 60000 });
  await page.click('#dlg [data-other]'); ok(await page.locator('#dlg .docpick').isVisible(), 'Scan a document: another file can be chosen');
  await page.click('#dlg [data-sample="sample-invoice.pdf"]'); await page.waitForSelector('#dlg [data-again-read]', { timeout: 60000 }); await page.evaluate(() => { window.__answers = {}; });
  await page.click('#dlg [data-again-read]'); await page.waitForSelector('#dlg .doccard', { timeout: 60000 }); ok(true, 'Scan a document: Try again reads the same file');
  await page.evaluate(() => { document.querySelector('#dlg').close(); window.__answers = { recognize_document: { never: true } }; });
  await page.clock.install(); await page.click('#scandoc'); await page.click('#dlg [data-sample="sample-invoice.pdf"]');
  await page.waitForFunction(() => /Working out what it is/.test(document.querySelector('#dlg .docwait')?.textContent || ''), null, { timeout: 60000 });
  await page.clock.fastForward(50000); await page.waitForSelector('#dlg [data-again-read]');
  ok(/Couldn't read that file automatically/.test(await page.locator('#dlg').innerText()), 'Scan a document: with no answer at all, it stops waiting and says so');
});
await run('Scan a document in a visitor\'s copy', async page => {   // its orders have numbers of their own; the papers name the demo district's
  await page.route('**/app/tests/snapshot.json', async route => { const t = JSON.parse(await readFile(join(root, 'app/tests/snapshot.json'), 'utf8')); t.purchase_orders.forEach(o => { o.id = o.id.replace('PO-23', 'PO-30'); }); await route.fulfill({ json: t }); });
  await as(page, 'bo_ap_manager', 'business_office');
  for (const [f, amount] of [['sample-invoice.pdf', '3004'], ['sample-packing-slip.xlsx', '3005']]) {
    await page.click('#scandoc'); await page.click(`#dlg [data-sample="${f}"]`); await page.waitForSelector('#dlg .doccard', { timeout: 60000 });
    const said = await page.evaluate(() => window.__calls.filter(c => c.fn === 'recognize_document').at(-1).params.p_text);
    ok(said.includes('PO-' + amount) && !said.includes('PO-23'), `Scan a document: ${f} names the order as this copy numbers it`, said.match(/PO-\d+/g)?.join(', ')); await page.evaluate(() => document.querySelector('#dlg').close());
  }
});
await run('Slow to leave a front page', async page => {
  for (const [from, grid] of [['#/', '.rolegrid'], ['#/all', '.stackgrid']]) {
    await page.goto(`${base}/${from}`); await page.waitForSelector(grid);
    await page.evaluate(() => { window.__answers = { whoami: { never: true } }; location.hash = '#/work_orders'; });
    const soon = await page.waitForSelector('main .skel', { timeout: 2000 }).then(() => true, () => false);
    ok(soon && await page.locator(grid).count() === 0, `Slow to leave a front page: ${from} gives way to a page that says it is coming`);
    await page.reload();
  }
});
await run('Start your district', async page => {
  await page.goto(`${base}/#/setup/new`); await page.waitForFunction(() => /district/i.test(document.querySelector('#app')?.innerText || ''));
  await page.evaluate(() => { location.hash = '#/'; }); await page.waitForSelector('.role'); ok(true, 'Start your district: #/ goes back to the people');
  await page.goto(`${base}/#/setup/new`); await page.waitForTimeout(100); await page.goBack(); await page.waitForSelector('.role'); ok(true, 'Start your district: so does Back');
});
await run('Every page in front', async page => {
  const all = [];
  for (const h of ['#/', '#/all', '#/setup/new', '#/start']) for (const scheme of ['light', 'dark']) for (const width of [1360, 390]) {
    await page.emulateMedia({ colorScheme: scheme }); await page.setViewportSize({ width, height: 844 }); await page.goto(`${base}/${h}`); await page.waitForFunction(() => (document.querySelector('#app')?.innerText || '').length > 80);
    const w = await fits(page); if (w) all.push(`${h} ${scheme} ${width}: ${w}`);
    const loose = await page.evaluate(() => [...document.querySelectorAll('header,footer,p,span,div')].filter(e => !e.children.length || e.matches('.lnav-r,.lfoot')).map(e => e.innerText?.trim() || '').find(t => /(^·|·$|·\s*·)/.test(t))); if (loose) all.push(`${h}: a dot with nothing beside it in "${loose.slice(-40)}"`);
    if (await page.title() !== titleFor(h)) all.push(`${h}: the tab says "${await page.title()}"`);
  }
  ok(!all.length, 'The pages in front fit, in light and dark, at a desk and on a phone, with a name of their own', all.slice(0, 8).join('; '));
  await page.goto(`${base}/#/`); await page.waitForSelector('.lfoot'); const gone = [];
  for (const h of await page.locator('a[href^="/"]').evaluateAll(as => [...new Set(as.map(a => a.getAttribute('href').split(/[?#]/)[0]))])) if ((await page.request.get(base + h)).status() >= 400) gone.push(h);
  ok(!gone.length, 'Every link to this site opens a page', gone.join(', '));
});
await run('The App', async page => {
  await page.setViewportSize({ width: 390, height: 844 }); await page.goto(`${base}/me`); await page.click('[data-persona="wo_director"]'); await page.waitForSelector('.me-todo');
  for (const [press, now] of [['file', 'file'], ['role', 'role'], ['file', 'file'], ['role', 'role']]) { await page.click(`[data-side="${press}"]`); await page.waitForFunction(n => document.querySelector(`[data-side="${n}"]`)?.getAttribute('aria-pressed') === 'true', now); }
  ok(await page.locator('.me-todo').count() > 0, 'The App: My role and My employee file answer each time they are pressed');
  await page.click('#settings'); await page.waitForSelector('dialog[open]'); ok(true, 'The App: Settings opens'); await page.locator('dialog[open] .x').first().click();
  const under = await page.evaluate(() => { scrollTo(0, document.body.scrollHeight); const last = [...document.querySelectorAll('.me-todo')].at(-1).getBoundingClientRect(), ask = document.querySelector('.me-ask').getBoundingClientRect(); return last.bottom <= ask.top + 1 || getComputedStyle(document.querySelector('.me-ask')).position === 'static'; });
  ok(under, 'The App: the ask bar never covers the last to-do');
});
await (await import('./everyday-journeys.mjs')).everydayJourneys({ run, ok, fits, base });
await run('Parent of two', async page => {
  await page.goto(`${base}/#/`); await page.click('[data-role="family_parent"]'); await page.waitForSelector('.kidpick a');
  const at = i => page.waitForFunction(i => { const k = [...document.querySelectorAll('.kidpick a')]; return k.length === 2 && k[i].getAttribute('aria-current') === 'true' && k[1 - i].getAttribute('aria-current') !== 'true'; }, i), names = [];
  for (const i of [1, 0, 1, 0]) { await page.locator('.kidpick a').nth(i).click(); await at(i); await page.waitForFunction(() => (document.querySelector('#cpage')?.innerText || '').length > 20); names.push(await page.locator('.cptabs').getAttribute('aria-label')); }
  ok(names[0] !== names[1] && names[0] === names[2] && names[1] === names[3], 'Parent of two: the child marked is the child shown', names.join(', '));
  const [on, off] = await page.locator('.kidpick a').evaluateAll(as => as.map(a => getComputedStyle(a).backgroundColor)); ok(on !== off, 'Parent of two: and it is the one that looks chosen', `${on} ${off}`);
  const c = await covered(page); ok(!c.length, 'Parent of two: no button is covered by the table above it', c.join(', '));
});
await run('Student in grade 10', async page => {
  await page.goto(`${base}/#/`); await page.click('[data-role="student_high"]'); await page.waitForSelector('.cptabs a'); const seen = new Set();
  for (const t of await page.locator('.cptabs a').allTextContents()) { const name = t.replace(/\s*\d+$/, '').trim(); await page.click(`.cptabs a:text-matches("^${name}")`); await page.waitForFunction(n => document.querySelector('.cptabs a[aria-current]')?.textContent.startsWith(n), name); seen.add(await page.evaluate(() => document.querySelector('#app').innerText)); }
  ok(seen.size === await page.locator('.cptabs a').count(), 'Student in grade 10: each page is its own');
});

await browser.close(); server.close();
console.log(`\n${checks} checks passed${failed.length ? `, ${failed.length} failed:\n  ${failed.join('\n  ')}` : '.'}`);
process.exit(failed.length ? 1 : 0);
