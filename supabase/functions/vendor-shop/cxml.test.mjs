import test from 'node:test';
import assert from 'node:assert/strict';
import { setupRequest, setupResponse, orderMessage, fromForm } from './cxml.js';

const visit = '11111111-1111-4111-8111-111111111111';
test('the request names the district by number, carries the shared word once, and names no person', () => {
  const x = setupRequest({ from_id: '111', to_id: '222', secret: 'a&b<c', visit, returnUrl: `https://x.example/r?visit=${visit}&a=1`, now: new Date('2026-12-24T15:00:00Z'), payload: 'p1' });
  assert.match(x, /<From><Credential domain="DUNS"><Identity>111<\/Identity><\/Credential><\/From>/);
  assert.match(x, /<To><Credential domain="DUNS"><Identity>222<\/Identity><\/Credential><\/To>/);
  assert.equal(x.split('<SharedSecret>a&amp;b&lt;c</SharedSecret>').length, 2);
  assert.match(x, new RegExp(`<BuyerCookie>${visit}</BuyerCookie>`)); assert.match(x, /visit=[0-9a-f-]+&amp;a=1/); assert.match(x, /timestamp="2026-12-24T15:00:00\+00:00"/);
  assert.doesNotMatch(x, /UserEmail|Contact|Extrinsic|ShipTo/);
  for (const t of ['cXML', 'Header', 'From', 'To', 'Sender', 'Credential', 'Request', 'PunchOutSetupRequest']) assert.equal((x.match(new RegExp(`<${t}[ >]`, 'g')) || []).length, (x.match(new RegExp(`</${t}>`, 'g')) || []).length, t);
});
const answer = (code, url) => `<?xml version="1.0"?><cXML><Response><Status code="${code}" text="OK"/><PunchOutSetupResponse><StartPage><URL>${url}</URL></StartPage></PunchOutSetupResponse></Response></cXML>`;
test('only a yes with a secure page opens', () => {
  assert.deepEqual(setupResponse(answer(200, 'https://shop.example/s?a=1&amp;b=2')), { ok: true, url: 'https://shop.example/s?a=1&b=2' });
  assert.deepEqual(setupResponse(answer(200, '<![CDATA[https://shop.example/s?a=1&b=2]]>')), { ok: true, url: 'https://shop.example/s?a=1&b=2' });
  for (const bad of [answer(401, 'https://shop.example'), answer(200, 'http://shop.example'), answer(200, 'javascript:alert(1)'), answer(200, 'https://u:p@shop.example'), 'no', '<!DOCTYPE x [<!ENTITY a "b">]><cXML/>']) assert.equal(setupResponse(bad).ok, false, bad);
});
const cart = `<?xml version="1.0"?><cXML><Message><PunchOutOrderMessage><BuyerCookie>${visit}</BuyerCookie><PunchOutOrderMessageHeader operationAllowed="create"><Total><Money currency="USD">57.5</Money></Total></PunchOutOrderMessageHeader>
 <ItemIn quantity="2"><ItemID><SupplierPartID>AB-1</SupplierPartID></ItemID><ItemDetail><UnitPrice><Money currency="USD">1,023.75</Money></UnitPrice><Description xml:lang="en"><ShortName>Paper</ShortName>Copy paper &amp; more, 8.5&quot;</Description><UnitOfMeasure>CT</UnitOfMeasure></ItemDetail></ItemIn>
 <ItemIn quantity="-1"><ItemID><SupplierPartID>AB-2</SupplierPartID></ItemID><ItemDetail><UnitPrice><Money currency="USD">free</Money></UnitPrice><Description>&lt;script&gt;x&lt;/script&gt;</Description><UnitOfMeasure>EA</UnitOfMeasure></ItemDetail></ItemIn></PunchOutOrderMessage></Message></cXML>`;
test('a cart comes back as plain lines, and a bad figure is empty, never guessed', () => {
  const m = orderMessage(cart);
  assert.equal(m.visit, visit); assert.equal(m.dollars, true);
  assert.deepEqual(m.items[0], { item_no: 'AB-1', description: 'Copy paper & more, 8.5"', qty: '2', unit: 'CT', price: '1023.75' });
  assert.equal(m.items[1].qty, null); assert.equal(m.items[1].price, null);
  assert.equal(orderMessage(cart.replaceAll('USD', 'CAD')).dollars, false);
  assert.equal(orderMessage('<cXML/>'), null); assert.equal(orderMessage('x'.repeat(2_000_001)), null);
});
test('either form field is read', () => {
  const f = new FormData(); f.set('cxml-base64', Buffer.from(cart).toString('base64')); assert.equal(orderMessage(fromForm(f)).items.length, 2);
  const g = new FormData(); g.set('cxml-urlencoded', cart); assert.equal(orderMessage(fromForm(g)).items.length, 2);
  const h = new FormData(); h.set('cxml-base64', '%%'); assert.equal(orderMessage(fromForm(h)), null);
});
test('a price for a hundred becomes the price of one, and a cart too long to hold is refused whole', () => {
  const by = q => orderMessage(cart.replace('<Description xml:lang="en">', q + '<Description xml:lang="en">')).items[0].price;
  assert.equal(by('<PriceBasisQuantity quantity="100" conversionFactor="1"><UnitOfMeasure>EA</UnitOfMeasure></PriceBasisQuantity>'), '10.2375');
  assert.equal(by('<PriceBasisQuantity quantity="x"/>'), null);
  const item = /<ItemIn[\s\S]*?<\/ItemIn>/.exec(cart)[0];
  assert.equal(orderMessage(cart.replace(item, item.repeat(201))), null);
});
