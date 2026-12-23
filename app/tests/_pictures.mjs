// Pictures only (this branch is never merged): the App's Dashboard for three demo people, from the demo database's own answers.
import { readFileSync, writeFileSync } from 'node:fs';
const s = readFileSync('app/tests/smoke.mjs', 'utf8'), head = s.slice(0, s.indexOf('// The Stackverse against the catalog'));
const main = async () => {
  const people = readFileSync('app/tests/_people.json', 'utf8').trim().split('\n').map(l => JSON.parse(l));
  for (const p of people) for (const [size, w] of [['phone', 390], ['wide', 1200]]) for (const look of ['light', 'dark']) {
    if (look === 'dark' && size === 'wide') continue;
    const c = await browser.newContext({ viewport: { width: w, height: 860 }, colorScheme: look, deviceScaleFactor: 2 }), g = await c.newPage();
    g.on('pageerror', e => console.log('ERR', e.message));
    await g.route('**/app/vendor/supabase-js-*.mjs', async r => r.fulfill({ contentType: 'text/javascript', body: await readFile(join(root, 'app/tests/mock-supabase.js'), 'utf8') }));
    await g.route('**/app/tests/rpc-fixtures.js', async r => r.fulfill({ contentType: 'text/javascript', body: (await readFile(join(root, 'app/tests/rpc-fixtures.js'), 'utf8')) + `\nRPC.my_measures=${JSON.stringify(p.m)};RPC.my_measure=${JSON.stringify(p.d)};${p.g ? `RPC.goals_board=${JSON.stringify(p.g)};` : ''}` }));
    await g.goto(base + '/app/me/index.html'); await g.waitForSelector('[data-persona], [data-tab]'); if (await g.locator('[data-persona]').count()) await g.locator('[data-persona]').first().click();
    await g.waitForSelector('[data-tab="dash"]'); if (look === 'dark') await g.locator('[id*=theme], [aria-label*=ark]').first().click().catch(() => {}); await g.locator('[data-tab="dash"]').click(); await g.waitForSelector('.me-tile'); await g.waitForTimeout(300);
    const n = `/tmp/shots/${p.n}-${size}-${look}`; await g.screenshot({ path: n + '.png', fullPage: true });
    await g.locator('.me-tile').first().click(); await g.waitForSelector('#dlg .me-big'); await g.waitForTimeout(200); await g.screenshot({ path: n + '-detail.png' }); await g.locator('#dlg .x').click();
    if (p.g && look === 'light') { await g.locator('#goals').click(); await g.waitForSelector('.me-gcard'); await g.screenshot({ path: n + '-goals.png' }); await g.locator('[data-target]').first().click(); await g.waitForTimeout(200); await g.screenshot({ path: n + '-target.png' }); }
    await c.close();
  }
  await browser.close(); server.close();
};
writeFileSync('app/tests/_run.mjs', "import { readFileSync } from 'node:fs';\n" + head.replace('if (SHOTS)', "await mkdir('/tmp/shots', { recursive: true });\nif (SHOTS)") + `\nawait (${main.toString()})();\n`);
