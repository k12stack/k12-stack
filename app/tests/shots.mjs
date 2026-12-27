import { createServer } from 'node:http'; import { readFile, mkdir } from 'node:fs/promises'; import { join, extname, dirname } from 'node:path'; import { fileURLToPath } from 'node:url'; import { createRequire } from 'node:module';
const { chromium } = createRequire(import.meta.url)('playwright'); const root = join(dirname(fileURLToPath(import.meta.url)), '..', '..');
const types = { '.html': 'text/html', '.js': 'text/javascript', '.mjs': 'text/javascript', '.css': 'text/css', '.json': 'application/json', '.woff2': 'font/woff2', '.svg': 'image/svg+xml' };
const { rewrites } = JSON.parse(await readFile(join(root, 'vercel.json'), 'utf8'));
const server = createServer(async (req, res) => { let p = decodeURIComponent(req.url.split('?')[0]); p = rewrites.find(r => r.source === p)?.destination || p; if (p === '/app/config.js') { res.writeHead(200, { 'content-type': 'text/javascript' }); return res.end('window.K12_CONFIG={supabaseUrl:"http://mock",supabaseKey:"mock"};'); }
  try { const b = await readFile(join(root, p)); res.writeHead(200, { 'content-type': types[extname(p)] || 'application/octet-stream' }); res.end(b); } catch { res.writeHead(404); res.end(); } }).listen(0);
const base = `http://127.0.0.1:${server.address().port}`; await mkdir('shots', { recursive: true });
const b = await chromium.launch();
const P = { width: 390, height: 844 }, D = { width: 1360, height: 900 };
async function on(size, scheme, fn) { const page = await (await b.newContext({ viewport: size, colorScheme: scheme, reducedMotion: 'reduce' })).newPage(); page.setDefaultTimeout(15000); if (scheme === 'dark') await page.addInitScript(() => { try { localStorage.setItem('theme', 'dark'); } catch {} });
  await page.route('**/app/vendor/supabase-js-*.mjs', async r => r.fulfill({ contentType: 'text/javascript', body: await readFile(join(root, 'app/tests/mock-supabase.js'), 'utf8') }));
  const n = `${size.width < 500 ? 'phone' : 'desk'}-${scheme}`; const shot = (name, full = false) => page.screenshot({ path: `shots/${name}-${n}.jpg`, type: 'jpeg', quality: 60, fullPage: full });
  try { await fn(page, shot); } catch (e) { console.log('shot failed', n, e.message.split('\n')[0]); } await page.context().close(); }
for (const [s, c] of [[P, 'light'], [P, 'dark'], [D, 'light'], [D, 'dark']]) await on(s, c, async (page, shot) => {
  await page.goto(`${base}/me`); await page.click('[data-persona="campus_teacher"]'); await page.waitForSelector('.me-req'); await page.waitForTimeout(300); await shot('teacher-today'); await shot('teacher-today-full', true);
  { await page.locator('.quick-act').first().click(); await page.waitForSelector('#askform'); await shot('teacher-ask'); await page.click('#ask-no');
    await page.locator('#asst-in').click(); await page.locator('#asst-in').fill('sick'); await page.waitForSelector('#asst-find [role=option]'); await shot('teacher-search'); await page.keyboard.press('Escape'); await page.locator('#asst-in').fill('');
    for (const id of ['requests', 'pay', 'work', 'tools']) { await page.click(`.five a[href="#${id}"]`); await page.waitForTimeout(500); await shot(`teacher-${id}`); }
    await page.goto(`${base}/#/transportation`); await page.waitForSelector('#nav a'); await page.waitForTimeout(500); await shot('director-transport'); if (s === P) { await page.click('#menu'); await page.waitForTimeout(300); await shot('director-menu'); }
    await page.goto(`${base}/me`); await page.click('[data-persona="wo_director"]'); await page.waitForSelector('.me-todo'); await page.waitForTimeout(300); await shot('director-maint-today');
    await page.goto(`${base}/#/technology/purchasing`); await page.waitForSelector('.reqcard'); await shot('it-purchasing'); }
});
await b.close(); server.close();
