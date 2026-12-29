// A purchase order as the vendor sees it (0805), loaded by app/portal.js for #/d/<district>/vendor/order/<token>.
// The link in the district's email is the way in: no sign-in. The page shows what the printed order shows, as the order stands today.
import { sb, esc, day, money, bind, problem } from './ui.js';

const each = n => `$${(+n).toLocaleString('en-US', { minimumFractionDigits: 2, maximumFractionDigits: 4 })}`;
const STATE = { cancelled: 'The district cancelled this order. Do not ship it.', closed: 'This order is closed. Ship nothing more against it.', received: 'The district has marked this order as received.' };

export async function orderPage(d, { shell, token }) {
  let o; try { const { data, error } = await sb.rpc('public_order_open', { p_token: token }); o = error ? null : data; } catch { o = null; }
  if (!o) return shell(d, `<section class="hero"><h1>Purchase order</h1>${problem({ told: true, kind: 'busy' })}</section>`);
  if (!o.allowed) return shell(d, `<section class="hero"><h1>This link can't be opened</h1><p>${esc(o.reason)}</p></section>`);
  const lines = o.lines || [], deliver = lines.some(l => l.deliver_to);
  const head = `<tr><th scope="col">Line</th><th scope="col">What</th>${deliver ? '<th scope="col">Deliver to</th>' : ''}<th scope="col" class="num">Quantity</th><th scope="col" class="num">Each</th><th scope="col" class="num">Amount</th></tr>`;
  const row = l => `<tr><td>${esc(l.line_no)}</td><td>${esc(l.name)}</td>${deliver ? `<td>${esc(l.deliver_to || '')}</td>` : ''}<td class="num">${+l.qty} ${esc(l.unit)}</td><td class="num">${each(l.unit_price)}</td><td class="num">${money(l.amount, true)}</td></tr>`;
  shell(d, `<style>@media print { .lnav, .lfoot, #oprint { display: none !important; } .hero { padding: 0; } }</style>
    <section class="hero"><div class="eyebrow">${esc(o.district)}</div><h1>Purchase order ${esc(o.id)}</h1>
      <p>Issued ${esc(day(o.issued))}${o.issued_by ? ` by ${esc(o.issued_by)}` : ''}${o.contract ? ` · Contract ${esc(o.contract)}` : ''}</p></section>
    ${STATE[o.state] ? `<div class="notice" role="status"><b>${STATE[o.state]}</b></div>` : ''}${o.changed ? `<div class="notice">The district changed this order on ${esc(day(o.changed))}. This is the order as it stands now.</div>` : ''}
    <section class="card pad"><p><b>To:</b> ${esc(o.vendor)} <span class="muted">${esc(o.vendor_key)}</span><br><b>For:</b> ${esc(o.department)}${o.title ? `, ${esc(o.title)}` : ''}${o.until ? `<br><b>Open order through:</b> ${esc(day(o.until))}` : ''}</p>
      ${lines.length ? `<div class="tablewrap"><table class="tbl"><thead>${head}</thead><tbody>${lines.map(row).join('')}</tbody></table></div>` : ''}
      <p><b>Total ${money(o.amount, true)}</b></p>
      <p>Put ${esc(o.id)} on the packing slip and the invoice. The district is exempt from sales tax. If something is wrong, call the district before you ship.</p></section>
    <p id="oprint"><button type="button" class="primary big">Print or save as PDF</button> <span class="small muted">This link works until ${esc(day(o.works_until))}.</span></p>`);
  bind('#oprint button', 'click', () => window.print());
}
