// The two messages of cXML connected shopping ("punchout"): the request that opens a vendor's site, and the cart that comes back. Pure text
// in and out, so cxml.test.mjs can check it. No parser library: the few elements this reads are found by name, entity definitions are
// refused, and whatever comes back is only ever a description, a number and a price on a line a person reads before they send it (0620).
const esc = s => String(s ?? '').replace(/[&<>"']/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&apos;' })[c]);
const unesc = s => String(s ?? '').replace(/<!\[CDATA\[([\s\S]*?)\]\]>/g, (_, t) => esc(t)).replace(/<[^>]*>/g, ' ')
  .replace(/&#(x[0-9a-f]+|\d+);/gi, (_, n) => { const c = n[0].toLowerCase() === 'x' ? parseInt(n.slice(1), 16) : +n; return c > 31 && c < 0x110000 ? String.fromCodePoint(c) : ' '; })
  .replace(/&(lt|gt|quot|apos|amp);/g, (_, n) => ({ lt: '<', gt: '>', quot: '"', apos: "'", amp: '&' })[n]).replace(/\s+/g, ' ').trim();
const open = t => `<${t}(?:\\s[^>]*)?>`;
const inside = (xml, tag) => new RegExp(`${open(tag)}([\\s\\S]*?)</${tag}>`).exec(xml)?.[1] ?? '';
const attr = (xml, tag, name) => unesc(new RegExp(`<${tag}\\s[^>]*?\\b${name}\\s*=\\s*["']([^"']*)["']`).exec(xml)?.[1] ?? '');
export const readable = xml => typeof xml === 'string' && xml.length <= 2_000_000 && !/<!ENTITY/i.test(xml) && /<cXML[\s>]/.test(xml);

/** What opens the vendor's site. It names the district by the number the vendor gave it, and names no person. */
export function setupRequest({ from_id, to_id, id_kind = 'DUNS', secret, visit, returnUrl, now = new Date(), payload = crypto.randomUUID() }) {
  const id = (tag, v, more = '') => `<${tag}><Credential domain="${esc(id_kind)}"><Identity>${esc(v)}</Identity>${more}</Credential>`;
  return `<?xml version="1.0" encoding="UTF-8"?>\n<!DOCTYPE cXML SYSTEM "http://xml.cxml.org/schemas/cXML/1.2.014/cXML.dtd">\n` +
    `<cXML payloadID="${esc(payload)}@k12stack" timestamp="${now.toISOString().replace(/\.\d+Z$/, '+00:00')}" xml:lang="en-US"><Header>${id('From', from_id)}</From>${id('To', to_id)}</To>` +
    `${id('Sender', from_id, `<SharedSecret>${esc(secret)}</SharedSecret>`)}<UserAgent>K12 Stack</UserAgent></Sender></Header>` +
    `<Request><PunchOutSetupRequest operation="create"><BuyerCookie>${esc(visit)}</BuyerCookie><BrowserFormPost><URL>${esc(returnUrl)}</URL></BrowserFormPost></PunchOutSetupRequest></Request></cXML>`;
}

/** The page the vendor says to open, or why it said no. */
export function setupResponse(xml) {
  if (!readable(xml)) return { ok: false, reason: 'The vendor\'s site sent something this page cannot read.' };
  const code = attr(xml, 'Status', 'code');
  if (!/^2\d\d$/.test(code)) return { ok: false, reason: `The vendor's site said no${code ? ` (${code.slice(0, 5)})` : ''}. Ask Purchasing to check the numbers and the shared word.` };
  const url = unesc(inside(inside(xml, 'StartPage'), 'URL'));
  try { const u = new URL(url); if (u.protocol === 'https:' && !u.username && !u.password) return { ok: true, url: u.href }; } catch { /* not an address */ }
  return { ok: false, reason: 'The vendor\'s site did not say which page to open.' };
}

const figure = (s, places) => { const t = unesc(s).replace(/,/g, ''); return /^\d{1,7}(\.\d+)?$/.test(t) ? String(+(+t).toFixed(places)) : null; };
// Some vendors price by the hundred: the price of one is what goes on a line. A basis that isn't a plain number leaves the price empty.
const each = (price, body) => { if (!/<PriceBasisQuantity[\s>]/.test(body)) return price;
  const by = +(/<PriceBasisQuantity\s[^>]*?\bquantity\s*=\s*["']([\d.]+)["']/.exec(body)?.[1] ?? NaN), times = +(attr(body, 'PriceBasisQuantity', 'conversionFactor') || 1);
  return price != null && by > 0 && times > 0 ? String(+(price * times / by).toFixed(4)) : null; };

/** The cart that came back, or null for one this cannot hold (over 200 lines): { visit, dollars, items: [{ item_no, description, qty, unit, price }] } */
export function orderMessage(xml) {
  if (!readable(xml)) return null;
  const m = inside(xml, 'PunchOutOrderMessage'); if (!m) return null;
  const items = [], currencies = new Set();
  for (const [, head, body] of m.matchAll(/<ItemIn\s([^>]*)>([\s\S]*?)<\/ItemIn>/g)) {
    if (items.length >= 200) return null;
    const price = inside(body, 'UnitPrice'); currencies.add(attr(price, 'Money', 'currency') || 'USD');
    items.push({ item_no: unesc(inside(body, 'SupplierPartID')).slice(0, 60), description: unesc(inside(body, 'Description').replace(/<ShortName>[\s\S]*?<\/ShortName>/, '')).slice(0, 230) || unesc(inside(body, 'ShortName')).slice(0, 230),
      qty: figure(/quantity\s*=\s*["']([^"']*)["']/.exec(head)?.[1], 2), unit: unesc(inside(body, 'UnitOfMeasure')).slice(0, 20), price: each(figure(inside(price, 'Money'), 4), body) });
  }
  return { visit: unesc(inside(m, 'BuyerCookie')), dollars: [...currencies].every(c => c === 'USD'), items };
}

/** A vendor posts its cart from the person's own browser, as one form field in either of two spellings. */
export function fromForm(form) {
  const b64 = form.get('cxml-base64'), plain = form.get('cxml-urlencoded') ?? form.get('cXML-urlencoded');
  if (b64) { try { return new TextDecoder().decode(Uint8Array.from(atob(String(b64)), c => c.charCodeAt(0))); } catch { return ''; } }
  return plain ? String(plain) : '';
}
