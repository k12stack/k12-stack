// Business and Finance › Reports (0604): build one from any list, keep it, share it. A report is a question; each reader gets the
// rows they could already open, and nothing else.
import { $, main, esc, rpc, bind, table, head, card, pill, day, toast, act } from '../ui.js';
import { reportList, sources } from '../report-list.js';

// Questions a business office asks every month, ready to open. "this_year" and the like are worked out on the day it is run.
const f = (k, op, v) => ({ k, op, v });
const READY = [
  ['Spent by vendor this year', 'Who the district paid, and how much', { source: 'payments', group: ['vendor'], columns: ['amount'], filters: [f('paid_on', 'in', 'this_year'), f('status', 'is', 'Issued')], sort: { k: 'amount', desc: true } }],
  ['Accounts over 90 percent used', 'What is close to running out', { source: 'budget', columns: ['account', 'account_name', 'budget', 'encumbered', 'spent', 'available', 'percent_used'], filters: [f('percent_used', 'from', '90'), f('fiscal_year', 'is', 'now')], sort: { k: 'available', desc: false } }],
  ['Budget by fund', 'Budget, on order, spent and left', { source: 'budget', group: ['fund'], columns: ['budget', 'encumbered', 'spent', 'available'], filters: [f('fiscal_year', 'is', 'now')] }],
  ['Orders still open', 'Issued and not received', { source: 'orders', columns: ['id', 'issued', 'vendor', 'title', 'department', 'amount'], filters: [f('status', 'is', 'Issued')], sort: { k: 'issued', desc: false } }],
  ['Bills not paid', 'Oldest first', { source: 'invoices', columns: ['id', 'vendor', 'invoice_no', 'invoice_date', 'amount', 'status', 'note'], filters: [f('status', 'not', 'Paid')], sort: { k: 'invoice_date', desc: false } }],
  ['Requests by department this year', 'How many, and how much', { source: 'requests', group: ['department', 'status'], columns: ['amount'], filters: [f('asked', 'in', 'this_year')] }],
  ['Entries written by hand this month', 'For the month-end review', { source: 'entries', columns: ['id', 'entry_date', 'description', 'amount', 'written_by', 'posted_by', 'status'], filters: [f('source', 'is', 'Manual'), f('entry_date', 'in', 'this_month')], sort: { k: 'entry_date', desc: true } }],
  ['Vendors with papers missing', 'Before the next payment run', { source: 'vendors', columns: ['name', 'key', 'missing', 'bank', 'ordered_12_months'], filters: [f('missing', 'from', '1')], sort: { k: 'ordered_12_months', desc: true } }],
  ['Pay by account, this month', 'What each account paid staff', { source: 'pay', group: ['account', 'account_name'], columns: ['amount'], filters: [f('kind', 'is', 'earning'), f('pay_date', 'in', 'this_month')] }],
];
let on = null;   // the report on the screen: { id, name, note, spec, mine }

const pages = {
  async Reports() {
    const [src, mine] = await Promise.all([sources(), rpc('my_reports').then(r => r.reports).catch(() => [])]);
    const fyNow = (d => d.getMonth() >= 6 ? d.getFullYear() + 1 : d.getFullYear())(new Date());
    const now = spec => ({ ...spec, filters: (spec.filters || []).map(x => x.v === 'now' ? { ...x, v: String(fyNow) } : x) });
    const names = Object.fromEntries(src.map(s => [s.source, s.name])), ready = READY.filter(r => names[r[2].source]);
    main().innerHTML = head('Reports', 'Pick a list, choose the columns, filter it, and add it up. Save it to run again, or share it: each person sees only the rows they could already open.',
        `<label class="small">New report from <select id="rnew"><option value="">Choose a list</option>${src.map(s => `<option value="${esc(s.source)}">${esc(s.name)}</option>`).join('')}</select></label>`) +
      (on ? card(on.name || `New report: ${names[on.spec.source] || ''}`, '<div class="pad" id="rout"></div>', `${on.mine ? '<button class="ghost sm" id="rdel">Delete</button> ' : ''}<button class="ghost sm" id="rclose">Close</button>`) : '') +
      card('Saved reports', table(mine.filter(r => !r.screen), [{ h: 'Report', html: r => `<button type="button" class="linkbtn" data-r="${esc(r.id)}">${esc(r.name)}</button>${r.note ? `<div class="muted small">${esc(r.note)}</div>` : ''}` }, { h: 'From', k: 'source' }, { h: 'By', html: r => r.mine ? 'You' : esc(r.by) }, { h: '', html: r => r.shared ? pill('Shared') : '' }, { h: 'Changed', v: r => day(r.updated_at) }], { empty: 'None yet. Open one below, change it, and save it.', download: false })) +
      card('Ready to open', table(ready, [{ h: 'Report', html: r => `<button type="button" class="linkbtn" data-ready="${ready.indexOf(r)}">${esc(r[0])}</button>` }, { h: 'What it answers', v: r => r[1] }, { h: 'From', v: r => names[r[2].source] }], { search: false, download: false }));
    const open = r => { on = r; return pages.Reports(); };
    bind('#rnew', 'change', e => e.target.value && open({ spec: { source: e.target.value } }));
    bind('[data-r]', 'click', (e, b) => open(mine.find(r => r.id === b.dataset.r)));
    bind('[data-ready]', 'click', (e, b) => { const r = ready[+b.dataset.ready]; open({ name: r[0], spec: now(r[2]) }); });
    bind('#rclose', 'click', () => open(null));
    bind('#rdel', 'click', () => { const id = on.id; on = null; return act('delete_report', { p_id: id }, 'Deleted'); });
    if (on) await reportList($('#rout'), { spec: on.spec, id: on.mine ? on.id : null, builder: !on.name, name: on.name || 'Report', empty: 'No rows match.', saved: async id => { const r = (await rpc('my_reports')).reports.find(x => x.id === id); if (r) open(r); } }).catch(e => toast(e.message, 'bad'));
  },
};
export default pages;
