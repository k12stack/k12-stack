// Business and Finance: receivables, activity funds and investments (Phase 6). Split from money.js so no screen file grows past the size budget (app/tests/budget.test.mjs).
import { $, main, esc, money, num, day, when, sel, act, rpc, bind, toast, pill, status, table, kpis, head, card, records, peopleNames, formDialog, decide, openDialog, toRows } from '../ui.js';
import { addPapers } from '../papers.js';
import { SOURCES } from '../sources.js';
import { soft, reason } from './money.js';

const pages = {
  // BF-22: what outside parties owe. Finance's bills post receivable and revenue; a receipt coded to the receivable
  // account clears them. Rental charges arrive from Facility Rental and are cleared by the payments it records.
  async Receivables() {
    const [rows, aged, apps, R, P] = await Promise.all([soft(sel('receivables', '*', q => q.order('billed_on', { ascending: false })), []),
      soft(rpc('receivables_aging'), []), soft(sel('receivable_applications', '*'), []), records(['account_code']), peopleNames()]);
    const aging = Array.isArray(aged) ? aged : [];
    const B = ['Not yet due', '1 to 30 days', '31 to 60 days', '61 to 90 days', 'Over 90 days'];
    const bal = r => +r.amount - +r.reported_paid - apps.filter(a => a.receivable === r.id).reduce((t, a) => t + +a.amount, 0);
    const accts = cls => R.$list('account_code').filter(a => String(a.data?.fasrg?.object || '').startsWith(cls)).map(a => ({ value: a.key, label: `${a.key} ${a.name}` }));
    main().innerHTML = head('Receivables', 'Money outside parties owe the district. A bill posts the receivable and the revenue; a receipt coded to the receivable account clears it. Rental charges come from Facility Rental and are cleared by the payments it records.',
        '<button class="primary" id="bill">Bill someone</button>') +
      kpis(B.map(b => ({ label: b, value: money(aging.filter(x => x.bucket === b).reduce((t, x) => t + +x.balance, 0)), tone: b === 'Over 90 days' && aging.some(x => x.bucket === b) ? 'bad' : '' }))) +
      table(rows, [{ h: 'Receivable', html: r => `<b>${esc(r.id)}</b> ${esc(r.customer)}<div class="muted small">${esc(r.description)}${r.source === 'facility_rental' ? ` · Facility Rental ${esc(r.source_ref)}` : ''}</div>` },
        { h: 'Billed', v: r => day(r.billed_on) }, { h: 'Due', v: r => day(r.due_on) }, { h: 'Amount', num: true, v: r => money(r.amount, true) },
        { h: 'Balance', num: true, v: r => money(r.status === 'Open' ? bal(r) : 0, true) },
        { h: '', html: r => status(r.status) + (r.write_off_basis ? `<div class="muted small">${esc(r.write_off_basis)}</div>` : '') },
        { h: '', html: r => r.status === 'Open' ? `${r.ar_account ? `<button class="ghost sm" data-apply="${esc(r.id)}">Apply a receipt</button> ` : ''}<button class="ghost sm" data-wo="${esc(r.id)}">Write off</button> <button class="ghost sm" data-stmt="${esc(r.customer)}">Statement</button>` : '' }],
        { empty: 'Nothing owed to the district.' });
    bind('#bill', 'click', () => formDialog('Bill someone', [{ name: 'c', label: 'Who owes it', required: true }, { name: 'w', label: 'What for', required: true, full: true },
      { name: 'a', label: 'Amount', type: 'number', step: '0.01', min: 0.01, required: true }, { name: 'd', label: 'Due', type: 'date', required: true },
      { name: 'ar', label: 'Receivable account (1xxx)', type: 'select', options: accts('1') }, { name: 'rv', label: 'Revenue account (5xxx)', type: 'select', options: accts('5') }], 'Bill',
      d => act('bill_receivable', { p_customer: d.c, p_description: d.w, p_amount: +d.a, p_due_on: d.d, p_ar_key: d.ar, p_revenue_key: d.rv }, x => `${x.id} billed`),
      'Both accounts are in the same fund. Collect it with a receipt coded to the receivable account.'));
    bind('[data-apply]', 'click', (e, b) => formDialog(`${b.dataset.apply}: apply a receipt`, [{ name: 'r', label: 'Receipt number', required: true, placeholder: 'RC-00012' },
      { name: 'a', label: 'Amount (blank for all that fits)', type: 'number', step: '0.01' }], 'Apply',
      d => act('apply_receipt_to_receivable', { p_receivable: b.dataset.apply, p_receipt: d.r.trim(), p_amount: d.a ? +d.a : null }, x => `Applied ${money(x.applied, true)}; ${money(x.balance, true)} left`)));
    bind('[data-wo]', 'click', (e, b) => { const r = rows.find(x => x.id === b.dataset.wo);
      decide(`${r.id}: write off`, { facts: [['Who', esc(r.customer)], ['Balance', money(bal(r), true)], ['Billed by', esc(P[r.billed_by] || 'Facility Rental')], ['Due', day(r.due_on)]],
        rec: { verdict: 'Pause and confirm', tone: 'warn', summary: 'Write it off only under the district\'s own rule or a board action. Someone other than the person who billed it does it.', reasons: [{ ok: null, text: 'The basis you enter is kept with the write-off.' }] },
        basis: [SOURCES.ownwork],
        options: [{ label: 'Write off', primary: true, what: 'Closes it and reverses the revenue it posted.', when: 'it cannot be collected and the district\'s rule allows it.',
          run: () => reason(`${r.id}: write off`, 'The basis: the district rule or board action', why => act('write_off_receivable', { p_id: r.id, p_basis: why }, 'Written off')) }] }); });
    bind('[data-stmt]', 'click', (e, b) => { const mine = rows.filter(r => r.customer === b.dataset.stmt && r.status === 'Open');
      openDialog(`Statement: ${b.dataset.stmt}`, `<p class="muted small">As of ${day(new Date().toISOString().slice(0, 10))}</p>` +
        table(mine, [{ h: 'Receivable', k: 'id' }, { h: 'For', k: 'description' }, { h: 'Due', v: r => day(r.due_on) }, { h: 'Balance', num: true, v: r => money(bal(r), true) }], { search: false }) +
        `<p><b>Total due: ${money(mine.reduce((t, r) => t + bal(r), 0), true)}</b></p><p class="formactions"><button class="ghost" onclick="window.print()">Print</button></p>`); });
  },
};
export default pages;
