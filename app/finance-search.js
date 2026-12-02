// UX-05: the Business and Finance search box. finance_search decides who finds what; this only shows it.
import { esc, money, day, rpc, pill, table, openDialog } from './ui.js';

const PAGE = { 'requisitions': 'Requisitions', 'purchase-orders': 'Purchase orders', 'accounts-payable': 'Accounts payable', 'payment-runs': 'Payment runs',
               'vendors': 'Vendors', 'chart-of-accounts': 'Chart of accounts', 'receipts': 'Receipts' };
const go = r => `<a href="#/business_office/${esc(r.link)}">Open ${esc(PAGE[r.link] || r.link)}</a>`;

function open(r) {
  const facts = [['What', esc(r.kind)], ['Number', esc(r.id)], ['', esc(r.sublabel || '')], ['Amount', r.amount == null ? '' : money(r.amount, true)],
                 ['Date', day(r.on_date)], ['Status', esc(r.status || '')]].filter(([, v]) => v);
  openDialog(r.label, `<dl class="facts">${facts.map(([k, v]) => `<div><dt>${esc(k)}</dt><dd>${v}</dd></div>`).join('')}</dl><p class="pad">${go(r)}</p>`);
}

export async function financeSearch(q) {
  const rows = ((await rpc('finance_search', { p_q: q }).catch(() => [])) || []).map((r, i) => ({ ...r, _i: i }));
  openDialog(`Search: ${q}`, table(rows, [
    { h: '', html: r => pill(r.kind) },
    { h: 'Found', html: r => `<button class="linkbtn" data-hit="${r._i}"><b>${esc(r.label)}</b></button><div class="muted small">${esc(r.id)} · ${esc(r.sublabel || '')}</div>` },
    { h: 'Amount', num: true, v: r => r.amount == null ? '' : money(r.amount, true) }, { h: 'Date', v: r => day(r.on_date) }, { h: 'Status', k: 'status' }],
    { search: false, empty: 'Nothing found. Try a vendor name, an order, invoice or check number, an account, or an exact amount such as 1,250.00.' }),
    d => d.querySelectorAll('[data-hit]').forEach(b => b.addEventListener('click', () => open(rows[+b.dataset.hit]))));
}
