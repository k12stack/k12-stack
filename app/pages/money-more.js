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

  // BF-23: campus activity sub-accounts. MONEY. The FASRG activity fund section has not been supplied, so the
  // sub-accounts sit in accounts the district already has and the screen says the fund treatment is unverified.
  async 'Activity funds'() {
    const [accts, counts, rcpts, disb, R, P, people] = await Promise.all([soft(sel('activity_accounts', '*', q => q.order('id')), []),
      soft(sel('activity_cash_counts', '*', q => q.order('counted_at', { ascending: false })), []), soft(sel('activity_receipts', '*'), []),
      soft(sel('activity_disbursements', '*', q => q.order('requested_at', { ascending: false })), []), records(['vendor', 'account_code', 'location']), peopleNames(),
      soft(sel('people', 'id,full_name', q => q.eq('active', true).order('full_name')), [])]);
    const bal = id => rcpts.filter(r => r.account === id).reduce((t, r) => t + +r.amount, 0) - disb.filter(d => d.account === id && d.status === 'Approved').reduce((t, d) => t + +d.amount, 0);
    const pick = accts.map(a => ({ value: a.id, label: `${a.id} ${a.name}` }));
    main().innerHTML = head('Activity funds', 'Campus sub-accounts. Cash is counted by two people before it is receipted; spending is approved by someone other than the person asking, and paid as an invoice in a payment run. Bookkeepers see only their campus.',
        '<button class="ghost" id="count">Count cash</button> <button class="ghost" id="chk">Record a check</button> <button class="primary" id="spend">Ask to spend</button>') +
      `<p class="pad muted small">${pill('Unverified', 'warn')} The FASRG activity fund section has not been supplied, so this screen supplies no fund code: each sub-account sits in an account from the district's own chart. Have the auditor confirm the fund treatment.</p>` +
      table(accts, [{ h: 'Sub-account', html: a => `<b>${esc(a.id)}</b> ${esc(a.name)}<div class="muted small">${esc(R.$name(a.campus))} · ${esc(R.$key(a.gl_account))}</div>` },
        { h: 'Sponsor', v: a => P[a.sponsor] || '' }, { h: 'Balance', num: true, v: a => money(bal(a.id), true) },
        { h: '', html: a => `<button class="ghost sm" data-st="${esc(a.id)}">Statement</button>` }], { empty: 'No sub-accounts yet. Finance opens them.' }) +
      card('Waiting', table([...counts.filter(c => !c.confirmed_by).map(c => ({ kind: 'Second count', id: c.id, account: c.account, amount: c.first_count, who: c.counted_by, what: c.collected_for })),
          ...disb.filter(d => d.status === 'Requested').map(d => ({ kind: 'Spending', id: d.id, account: d.account, amount: d.amount, who: d.requested_by, what: `${R.$name(d.vendor)}: ${d.purpose}` }))],
        [{ h: '', k: 'kind' }, { h: 'Id', k: 'id' }, { h: 'Sub-account', k: 'account' }, { h: 'Amount', num: true, v: x => money(x.amount, true) }, { h: 'By', v: x => P[x.who] || '' }, { h: 'For', k: 'what' },
         { h: '', html: x => x.kind === 'Second count' ? `<button class="ghost sm" data-cc="${esc(x.id)}">Count again</button>` : `<button class="ghost sm" data-dd="${esc(x.id)}">Decide</button>` }],
        { search: false, empty: 'Nothing waiting.' })) +
      `<p class="pad"><button class="ghost sm" id="open">Open a sub-account</button></p>`;
    bind('#open', 'click', () => formDialog('Open a sub-account', [{ name: 'i', label: 'Code', required: true, placeholder: 'OAK-BAND' }, { name: 'n', label: 'Name', required: true },
      { name: 'c', label: 'Campus', type: 'select', options: R.$list('location').map(l => ({ value: l.key, label: l.name })) },
      { name: 's', label: 'Sponsor', type: 'select', options: [{ value: '', label: 'None' }, ...people.map(p => ({ value: p.id, label: p.full_name }))] },
      { name: 'g', label: 'The district\'s account it sits in', type: 'select', options: R.$list('account_code').map(a => ({ value: a.key, label: `${a.key} ${a.name}` })) }], 'Open',
      d => act('save_activity_account', { p_id: d.i, p_campus_key: d.c, p_name: d.n, p_sponsor: d.s || null, p_gl_key: d.g }, 'Opened')));
    bind('#count', 'click', () => formDialog('Count cash', [{ name: 'a', label: 'Sub-account', type: 'select', options: pick }, { name: 'm', label: 'Amount counted', type: 'number', step: '0.01', min: 0.01, required: true },
      { name: 'f', label: 'Collected for', required: true }], 'Save the first count',
      d => act('count_activity_cash', { p_account: d.a, p_amount: +d.m, p_collected_for: d.f }, x => `${x.id}: ${x.next}`), 'A second person counts it again before it is receipted.'));
    bind('#chk', 'click', () => formDialog('Record a check', [{ name: 'a', label: 'Sub-account', type: 'select', options: pick }, { name: 'm', label: 'Amount', type: 'number', step: '0.01', min: 0.01, required: true },
      { name: 'f', label: 'What it was for', required: true }], 'Record', d => act('record_activity_receipt', { p_account: d.a, p_amount: +d.m, p_description: d.f, p_method: 'Check' }, x => `${x.id} recorded`)));
    bind('#spend', 'click', () => formDialog('Ask to spend', [{ name: 'a', label: 'Sub-account', type: 'select', options: pick }, { name: 'v', label: 'Pay', type: 'select', options: R.$list('vendor').map(v => ({ value: v.key, label: v.name })) },
      { name: 'm', label: 'Amount', type: 'number', step: '0.01', min: 0.01, required: true }, { name: 'p', label: 'What for', required: true, full: true }], 'Ask',
      d => act('request_activity_disbursement', { p_account: d.a, p_vendor_key: d.v, p_amount: +d.m, p_purpose: d.p }, x => `${x.id} asked`), 'Someone else at the campus, or finance, approves it.'));
    bind('[data-cc]', 'click', (e, b) => formDialog(`${b.dataset.cc}: count again`, [{ name: 'm', label: 'Your count', type: 'number', step: '0.01', required: true }], 'Confirm',
      d => act('confirm_activity_count', { p_count: b.dataset.cc, p_amount: +d.m }, x => `Receipted as ${x.receipt}`), 'Count it yourself. If it does not match the first count, count it again together.'));
    bind('[data-dd]', 'click', (e, b) => formDialog(`${b.dataset.dd}: decide`, [{ name: 'a', label: 'Decision', type: 'select', options: [{ value: 'yes', label: 'Approve' }, { value: 'no', label: 'Deny' }] },
      { name: 'n', label: 'Note (required to deny)', full: true }], 'Save', d => act('decide_activity_disbursement', { p_id: b.dataset.dd, p_approve: d.a === 'yes', p_note: d.n || null }, x => x.status)));
    bind('[data-st]', 'click', async (e, b) => { const st = await rpc('activity_statement', { p_account: b.dataset.st, p_month: new Date().toISOString().slice(0, 10) });
      if (!st?.allowed) return toast(st?.reason || 'Not available', 'bad');
      openDialog(`${st.account} ${st.name}: ${day(st.month)}`, `<dl class="facts"><div><dt>Opening balance</dt><dd>${money(st.opening, true)}</dd></div><div><dt>Money in</dt><dd>${money(st.in, true)}</dd></div>
        <div><dt>Money out</dt><dd>${money(st.out, true)}</dd></div><div><dt>Closing balance</dt><dd><b>${money(st.closing, true)}</b></dd></div></dl><p class="formactions"><button class="ghost" onclick="window.print()">Print</button></p>`); });
  },
};
export default pages;
