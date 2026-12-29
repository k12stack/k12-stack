// The page a vendor's link opens (0805), drawn from a recorded answer without a browser: what it shows, and that a dead link or a lost
// connection says so plainly. app/tests/smoke.mjs drives it in a real one.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { ORDER_LINES as R } from './order-lines-fixtures.js';

const esc = s => String(s ?? '').replace(/&/g, '&amp;').replace(/</g, '&lt;');
const src = readFileSync(new URL('../portal-order.js', import.meta.url), 'utf8').replace(/^import .*$/gm, '');
let n = 0;
async function open(answer) {
  const asked = [];
  globalThis.__order = { esc, day: d => String(d ?? '').slice(0, 10), money: x => '$' + (+x).toFixed(2), bind() {}, problem: () => 'We’re having trouble loading this right now.',
    sb: { rpc: async (fn, p) => { asked.push([fn, p]); return answer ? { data: structuredClone(answer), error: null } : { data: null, error: { message: 'secret detail' } }; } } };
  const page = await import('data:text/javascript,' + encodeURIComponent(`/* ${++n} */\nconst { sb, esc, day, money, bind, problem } = globalThis.__order;\n${src}`));
  let html = ''; await page.orderPage({ slug: 'demo' }, { shell: (d, h) => { html = h; }, token: 'a.b' });
  assert.doesNotMatch(html, /undefined|\[object|NaN|null/);
  return { html, asked, text: html.replace(/<style>.*?<\/style>/s, '').replace(/<[^>]+>/g, ' ').replace(/\s+/g, ' ') };
}

test('the order, its lines and its total, with a way to print', async () => {
  const p = await open(R.public_order_open);
  assert.deepEqual(p.asked, [['public_order_open', { p_token: 'a.b' }]]);
  assert.match(p.text, /Purchase order PO-9001/); assert.match(p.text, /Air filter 20 x 25 x 2/); assert.match(p.text, /24 each/); assert.match(p.text, /\$4\.25/); assert.match(p.text, /Total \$192\.50/);
  assert.match(p.text, /Deliver to/); assert.match(p.text, /changed this order on 2026-12-20/); assert.match(p.text, /Put PO-9001 on the packing slip/); assert.match(p.text, /Print or save as PDF/);
});
test('an order of one amount has no empty table, and a cancelled one says not to ship', async () => {
  const { lines, title, changed, ...rest } = R.public_order_open, p = await open({ ...rest, state: 'cancelled' });
  assert.doesNotMatch(p.html, /<table/); assert.match(p.text, /cancelled this order\. Do not ship it/);
});
test('a dead link says why, and a lost connection is not a dead link', async () => {
  assert.match((await open({ allowed: false, reason: 'This link has expired. Ask the district to send the order again.' })).text, /can't be opened This link has expired/);
  const lost = await open(null); assert.match(lost.text, /having trouble/); assert.doesNotMatch(lost.text, /can't be opened|secret detail/);
});
test('the address in the email reaches the page whether or not the vendor sign-in is open', () => {
  const portal = readFileSync(new URL('../portal.js', import.meta.url), 'utf8');
  const route = new RegExp(portal.match(/location\.hash\.match\(\/(.+)\/\);/)[1]);
  const m = `#/d/demo/vendor/order/a0000000-0000-0000-0000-000000000001.${'f'.repeat(64)}`.match(route);
  assert.equal(m[2], 'vendor'); assert.equal(m[3], 'order'); assert.match(m[4], /\.f{64}$/);
  assert.ok(portal.indexOf("portal === 'vendor' && action === 'order'") < portal.indexOf('if (!open(portal)) return'), 'the page opens before the portal is asked whether it is on');
});
