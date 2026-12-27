// One page for an account (0605): its budget, each month against last year, and every entry, order and bill behind it.
import './lists-style.js';
import { esc, money, day, rpc, openDialog, table, toast, pill, bar, explainBtn } from './ui.js';
import { reportList } from './report-list.js';
import { todayIso } from './today.js';

const mon = d => new Date(d + 'T12:00:00').toLocaleDateString('en-US', { month: 'short', year: 'numeric' });
/** Opens the page for an account number. year: the fiscal year it ends in. */
export async function openAccount(key, year = null) {
  let a; try { a = await rpc('account_page', { p_account: key, p_year: year }); } catch (e) { return toast(e.message, 'bad'); }
  if (!a) return toast('That account belongs to the Business and Finance office. Ask them if you need it.', 'bad');
  const credit = ['revenue', 'other_source', 'liability', 'fund_balance'].includes(a.class), net = m => (credit ? -1 : 1) * (+m.debit - +m.credit);
  const before = Object.fromEntries(a.months_before.map(m => [m.month.slice(5, 7), net(m)])), b = a.budget, s = a.segments || {};
  let run = 0, runB = 0;
  const months = [...Array(12).keys()].map(i => { const [y0, m0] = a.starts.split('-').map(Number), d = new Date(y0, m0 - 1 + i, 1), k = `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}-01`, m = a.months.find(x => x.month === k), n = m ? net(m) : 0, was = before[k.slice(5, 7)] || 0;
    run += n; runB += was; return { k, n, was, run, runB, has: !!m || was !== 0 }; }).filter(x => x.has || x.k <= todayIso());
  openDialog(`${a.key} ${a.name}`, `<p class="pad"><label>Fiscal year <select id="acyear">${[1, 0, -1, -2].map(n => a.year + n).map(y => `<option ${y === a.year ? 'selected' : ''}>${y}</option>`).join('')}</select></label>
      <span class="muted small">${s.fund ? `Fund ${esc(s.fund)} · function ${esc(s.function)} · object ${esc(s.object)}.${esc(s.sub)} · organization ${esc(s.org)} · program ${esc(s.pic)}` : ''}</span></p>
    ${b ? `<dl class="facts">${[['Budget', money(b.budget, true)], ['On order', money(b.encumbered, true) + explainBtn('encumbrance', a.key)], ['Spent', money(b.spent, true)], ['Left', `<b>${money(b.available, true)}</b>${explainBtn('budget_available', a.key)}`], ...(a.before ? [['Last year', `${money(a.before.spent, true)} spent of ${money(a.before.budget, true)}`]] : [])].map(([k, v]) => `<div><dt>${k}</dt><dd>${v}</dd></div>`).join('')}</dl>${bar(+b.encumbered + +b.spent, b.budget)}${b.grant ? pill('Grant') : ''}` : '<p class="muted pad">No budget is set for this account this year.</p>'}
    <h3 class="dh">Month by month</h3>${table(months, [{ h: 'Month', v: m => mon(m.k) }, { h: 'This year', num: true, v: m => money(m.n, true) }, { h: 'Same month last year', num: true, v: m => money(m.was, true) }, { h: 'So far', num: true, v: m => money(m.run, true) }, { h: 'By then last year', num: true, v: m => money(m.runB, true) }], { search: false, empty: 'Nothing is posted yet.' })}
    <div class="tabs" role="tablist">${[['journal', 'Entries'], ['order_accounts', 'Orders'], ['invoice_accounts', 'Bills']].map(([k, l], i) => `<button type="button" role="tab" data-ac="${k}" aria-selected="${!i}" class="${i ? '' : 'on'}">${l}</button>`).join('')}</div><div id="aclist"></div>`, d => {
    const show = k => { d.querySelectorAll('[data-ac]').forEach(x => { x.classList.toggle('on', x.dataset.ac === k); x.setAttribute('aria-selected', x.dataset.ac === k); });
      const when = { journal: 'entry_date', order_accounts: 'issued', invoice_accounts: 'invoice_date' }[k];
      reportList(d.querySelector('#aclist'), { source: k, name: `${a.key} ${{ journal: 'entries', order_accounts: 'orders', invoice_accounts: 'bills' }[k]}`,
        // a draft is not in the months above, so it is not in the entries either
        base: [{ k: 'account', op: 'is', v: a.key }, { k: when, op: 'from', v: a.starts }, { k: when, op: 'to', v: a.ends }, ...(k === 'journal' ? [{ k: 'status', op: 'one_of', v: ['Posted', 'Reversed'] }] : [])], sort: { k: when, desc: true },
        columns: { journal: ['entry', 'entry_date', 'description', 'debit', 'credit', 'memo'], order_accounts: ['id', 'issued', 'vendor', 'title', 'amount', 'status'], invoice_accounts: ['id', 'invoice_date', 'vendor', 'invoice_no', 'amount', 'status'] }[k], empty: 'Nothing for this account in this year.', open: { account: () => {}, ...(k === 'journal' ? { entry: x => import('./journal-editor.js').then(m => m.openEntry(x.entry)) } : {}) } }); };
    d.querySelectorAll('[data-ac]').forEach(x => x.addEventListener('click', () => show(x.dataset.ac)));
    d.querySelector('#acyear').addEventListener('change', e => openAccount(key, +e.target.value));
    show('journal');
  });
}
