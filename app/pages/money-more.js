// Business and Finance: receivables, activity funds and investments (Phase 6). Split from money.js so no screen file grows past the size budget (app/tests/budget.test.mjs).
import { $, main, esc, money, num, day, when, sel, act, rpc, bind, toast, pill, status, table, kpis, head, card, records, peopleNames, formDialog, decide, openDialog, toRows, fileDocument } from '../ui.js';
import { addPapers } from '../papers.js';
import { SOURCES } from '../sources.js';
import { soft, reason } from './money.js';

// Inline onclick is blocked by the content security policy, so print buttons use one delegated listener.
if (typeof document !== 'undefined' && !globalThis.__k12print) { globalThis.__k12print = true; document.addEventListener('click', e => { if (e.target.closest?.('[data-print]')) window.print(); }); }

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
        { empty: 'Nothing owed to the district.' }) + '<div id="rentalrefunds"></div>';
    import('../rentals-close.js').then(m => m.refundCard($('#rentalrefunds')));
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
        `<p><b>Total due: ${money(mine.reduce((t, r) => t + bal(r), 0), true)}</b></p><p class="formactions"><button class="ghost" data-print>Print</button></p>`); });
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
        <div><dt>Money out</dt><dd>${money(st.out, true)}</dd></div><div><dt>Closing balance</dt><dd><b>${money(st.closing, true)}</b></dd></div></dl><p class="formactions"><button class="ghost" data-print>Print</button></p>`); });
  },

  // BF-24: investments. The district's adopted policy is loaded first and is what the checks enforce. The statute
  // text has not been supplied, so eligibility under state law is a person's call, shown as "Review" on every trade.
  async Investments() {
    const [pols, offs, cps, invs, reps, sigs, tie, R, P, people] = await Promise.all([soft(sel('investment_policies', '*', q => q.order('attested_at', { ascending: false })), []),
      soft(sel('investment_officers', '*'), []), soft(sel('investment_counterparties', '*', q => q.order('id')), []),
      soft(sel('investments', '*', q => q.order('purchase_date', { ascending: false })), []), soft(sel('investment_reports', '*', q => q.order('period_end', { ascending: false })), []),
      soft(sel('investment_report_signatures', '*'), []), soft(rpc('investments_tie'), []), records(['account_code']), peopleNames(),
      soft(sel('people', 'id,full_name', q => q.eq('active', true).order('full_name')), [])]);
    const pol = pols.find(p => p.status === 'Attested'), held = invs.filter(i => i.status === 'Held'), ties = Array.isArray(tie) ? tie : [];
    const today = new Date().toISOString().slice(0, 10), days = d => Math.round((new Date(d) - new Date(today)) / 864e5);
    const ladder = [['0 to 30 days', 0, 30], ['31 to 90', 31, 90], ['91 to 180', 91, 180], ['181 to 365', 181, 365], ['Over a year', 366, 1e6], ['No maturity', null, null]]
      .map(([l, a, b]) => ({ label: l, value: money(held.filter(i => a === null ? !i.maturity_date : i.maturity_date && days(i.maturity_date) >= a && days(i.maturity_date) <= b).reduce((t, i) => t + +i.principal, 0)) }));
    const sev = s => pill(s, s === 'BLOCK' || s === 'HIGH' ? 'bad' : s === 'REVIEW' || s === 'WARNING' ? 'warn' : '');
    main().innerHTML = head('Investments', 'Holdings, earnings and the periodic report. Every trade is checked against the district\'s own adopted investment policy, which is loaded first; whether an instrument is eligible under state law is confirmed by the approver.',
        '<button class="ghost" id="int">Post earnings</button> <button class="ghost" id="rep">Prepare the report</button> <button class="primary" id="buy">Record an investment</button>') +
      (pol ? `<p class="pad">${pill('Policy loaded')} Version ${esc(pol.version)}, adopted ${day(pol.adopted_on)} (${esc(pol.board_action)}). Allows: ${pol.allowed_types.map(esc).join('; ')}${pol.max_maturity_days ? `; at most ${num(pol.max_maturity_days)} days` : ''}.
          Next review ${day(pol.next_review_on)}${pol.next_review_on < today ? ' ' + pill('Overdue', 'bad') : ''}.</p>`
        : `<p class="pad">${pill('No policy loaded', 'bad')} Nothing can be invested until the chief over finance uploads the district's adopted investment policy and attests it.</p>`) +
      kpis(ladder) +
      table(held, [{ h: 'Investment', html: i => `<b>${esc(i.identifier)}</b> ${esc(i.instrument)}<div class="muted small">${esc(i.counterparty)} · fund ${esc(i.fund)}</div>` },
        { h: 'Book', num: true, v: i => money(i.principal, true) }, { h: 'Market', num: true, html: i => `${money(i.market_value ?? i.principal, true)}<div class="muted small">${i.market_as_of ? day(i.market_as_of) : ''}</div>` },
        { h: 'Purchased', v: i => day(i.purchase_date) }, { h: 'Matures', v: i => i.maturity_date ? day(i.maturity_date) : 'None' },
        { h: '', html: i => `<button class="ghost sm" data-inv="${esc(i.id)}">Open</button>` }], { empty: 'Nothing held.' }) +
      card('Waiting for a second person', table(invs.filter(i => i.status === 'Pending approval'), [{ h: 'Investment', html: i => `<b>${esc(i.identifier)}</b> ${esc(i.instrument)} ${money(i.principal, true)}` },
        { h: 'Recorded by', v: i => P[i.recorded_by] || '' }, { h: 'Findings', html: i => (i.findings || []).map(f => `<div class="small">${sev(f.severity)} ${esc(f.rule)}</div>`).join('') },
        { h: '', html: i => `<button class="ghost sm" data-ok="${esc(i.id)}">Approve</button>` }], { search: false, empty: 'Nothing waiting.' })) +
      card('Holdings against the ledger', table(ties, [{ h: 'Fund', k: 'fund' }, { h: 'Held', num: true, v: t => money(t.held, true) }, { h: 'Ledger', num: true, v: t => money(t.ledger, true) },
        { h: 'Difference', num: true, html: t => +t.difference ? `<b>${money(t.difference, true)}</b>` : money(0, true) }], { search: false, empty: 'Nothing held.' })) +
      card('Reports', table(reps, [{ h: 'Period', v: r => `${day(r.period_start)} to ${day(r.period_end)}` }, { h: '', html: r => status(r.status) },
        { h: 'Signed by', v: r => sigs.filter(s => s.report === r.id).map(s => P[s.person]).join(', ') },
        { h: '', html: r => `<button class="ghost sm" data-view="${esc(r.id)}">Open</button>` }], { search: false, empty: 'No reports yet.' }) +
        `<p class="pad muted small">${pill('Unverified', 'warn')} The report's required contents come from the PFIA specification the owner supplied on 2026-12-03, not from the statute, which has not been supplied. Have counsel confirm them.</p>`) +
      card('Officers and counterparties', `<p class="pad small">${offs.map(o => `${esc(P[o.person] || '')}: from ${day(o.starts)}${o.ends ? ` to ${day(o.ends)}` : ''} (${esc(o.board_action)})${o.delegated_limit ? `, up to ${money(o.delegated_limit)}` : ''}`).join('<br>') || 'No investment officers designated.'}</p>` +
        table(cps, [{ h: 'Counterparty', html: c => `<b>${esc(c.id)}</b> ${esc(c.name)}<div class="muted small">${esc(c.kind)}</div>` }, { h: 'Approved', v: c => c.approved_on ? `${day(c.approved_on)} (${c.approved_action})` : 'Not approved' },
          { h: 'Until', html: c => c.expires_on ? (c.expires_on < today ? pill('Expired', 'bad') : day(c.expires_on)) : '' }, { h: 'Acknowledgment', html: c => c.acknowledgment ? pill('On file') : pill('Missing', 'warn') }], { search: false }) +
        `<p class="pad"><button class="ghost sm" id="policy">Load the adopted policy</button> <button class="ghost sm" id="officer">Designate an officer</button> <button class="ghost sm" id="cp">Approve a counterparty</button></p>`);
    const fundAccts = cls => R.$list('account_code').filter(a => String(a.data?.fasrg?.object || '').startsWith(cls)).map(a => ({ value: a.key, label: `${a.key} ${a.name}` }));
    bind('#policy', 'click', () => formDialog('Load the adopted investment policy', [{ name: 'f', label: 'The adopted policy (PDF)', type: 'file', accept: 'application/pdf', required: true, full: true },
      { name: 'v', label: 'Version', required: true }, { name: 'a', label: 'Adopted on', type: 'date', required: true }, { name: 'b', label: 'Board action', required: true },
      { name: 'n', label: 'Next annual review', type: 'date', required: true }, { name: 't', label: 'Investment types it allows, one per line, as the policy names them', type: 'textarea', required: true, full: true },
      { name: 'm', label: 'Longest maturity in days, if the policy sets one', type: 'number' }], 'Attest',
      async d => { try { const doc = await fileDocument(d.f, { title: `Investment policy ${d.v}`, kind: 'policy' });
        await act('attest_investment_policy', { p_version: d.v, p_adopted_on: d.a, p_board_action: d.b, p_document: doc.id, p_next_review_on: d.n,
          p_allowed_types: d.t.split('\n').map(x => x.trim()).filter(Boolean), p_max_maturity_days: d.m ? +d.m : null }, 'Policy attested'); } catch (e) { toast(e.message, 'bad'); } },
      'Only the chief over finance attests it. A new version replaces the one in force.'));
    bind('#officer', 'click', () => formDialog('Designate an investment officer', [{ name: 'p', label: 'Person', type: 'select', options: people.map(p => ({ value: p.id, label: p.full_name })) },
      { name: 'b', label: 'Board action', required: true }, { name: 's', label: 'From', type: 'date', required: true }, { name: 'e', label: 'Until', type: 'date' }, { name: 'l', label: 'Delegated limit', type: 'number' }], 'Save',
      d => act('designate_investment_officer', { p_person: d.p, p_board_action: d.b, p_starts: d.s, p_ends: d.e || null, p_limit: d.l ? +d.l : null }, 'Designated')));
    bind('#cp', 'click', () => formDialog('Approve a counterparty', [{ name: 'i', label: 'Code', required: true }, { name: 'n', label: 'Legal name', required: true },
      { name: 'k', label: 'Kind', type: 'select', options: ['Broker or dealer', 'Bank', 'Investment pool', 'Issuer', 'Custodian', 'Investment manager'] },
      { name: 'b', label: 'Approved by (board or committee action)' }, { name: 'o', label: 'Approved on', type: 'date' }, { name: 'e', label: 'Approved until', type: 'date' },
      { name: 'f', label: 'Their signed acknowledgment of the policy', type: 'file', accept: 'application/pdf,image/*', full: true }], 'Save',
      async d => { try { const doc = d.f && d.f.size ? await fileDocument(d.f, { title: `Policy acknowledgment, ${d.n}`, kind: 'acknowledgment' }) : null;
        await act('save_investment_counterparty', { p_id: d.i, p_name: d.n, p_kind: d.k, p_approved_action: d.b || null, p_approved_on: d.o || null, p_expires_on: d.e || null, p_acknowledgment: doc?.id || null }, 'Saved'); } catch (e) { toast(e.message, 'bad'); } }));
    bind('#buy', 'click', () => formDialog('Record an investment', [{ name: 'i', label: 'Identifier (CUSIP, certificate or account)', required: true },
      { name: 't', label: 'Instrument', type: 'select', options: pol ? pol.allowed_types : [] }, { name: 'c', label: 'Counterparty', type: 'select', options: cps.map(c => ({ value: c.id, label: c.name })) },
      { name: 'g', label: 'Investment account (1xxx, sets the fund)', type: 'select', options: fundAccts('1') }, { name: 'a', label: 'Principal', type: 'number', step: '0.01', required: true },
      { name: 'p', label: 'Purchase date', type: 'date', required: true }, { name: 'm', label: 'Maturity', type: 'date' }, { name: 'r', label: 'Rate (decimal)', type: 'number', step: '0.000001' }, { name: 'q', label: 'Rating' }], 'Run the checks and record',
      d => act('record_investment', { p_identifier: d.i, p_instrument: d.t, p_counterparty: d.c, p_gl_key: d.g, p_principal: +d.a, p_purchase_date: d.p, p_maturity_date: d.m || null, p_rate: d.r ? +d.r : null, p_rating: d.q || null },
        x => `${x.id} recorded. ${x.next}`), 'The checks run against the district\'s policy. A blocked trade is not recorded; the reason says what fixes it.'));
    bind('[data-ok]', 'click', (e, b) => { const i = invs.find(x => x.id === b.dataset.ok);
      decide(`${i.identifier}: approve`, { facts: [['Instrument', esc(i.instrument)], ['Principal', money(i.principal, true)], ['Counterparty', esc(i.counterparty)], ['Recorded by', esc(P[i.recorded_by] || '')]],
        rec: { verdict: 'Pause and confirm', tone: 'warn', summary: 'The district\'s policy checks passed. Whether the instrument is eligible under state law is your call: the statute is not encoded here.',
          reasons: (i.findings || []).map(f => ({ ok: f.severity === 'REVIEW' ? null : f.severity === 'INFO', text: `${f.rule}: ${f.actual ?? ''} (expected ${f.expected})` })) },
        basis: [SOURCES.ownwork],
        options: [{ label: 'Approve and post', primary: true, what: 'Posts the investment account and the fund\'s cash.', when: 'you have confirmed it is eligible under state law.',
          run: () => act('approve_investment', { p_id: i.id, p_eligibility_confirmed: true }, 'Approved and posted') }] }); });
    bind('[data-inv]', 'click', (e, b) => { const i = invs.find(x => x.id === b.dataset.inv);
      formDialog(`${i.identifier}`, [{ name: 'w', label: 'What happened', type: 'select', options: [{ value: 'mv', label: 'Market value' }, { value: 'mat', label: 'It matured' }] },
        { name: 'v', label: 'Market value', type: 'number', step: '0.01' }, { name: 'd', label: 'As of, or matured on', type: 'date', required: true }], 'Save',
        d => d.w === 'mat' ? act('mature_investment', { p_id: i.id, p_on: d.d }, 'Matured; the cash is back in the fund') : act('save_market_value', { p_id: i.id, p_value: +d.v, p_as_of: d.d }, 'Saved')); });
    bind('#int', 'click', () => formDialog('Post earnings', [{ name: 'i', label: 'Investment', type: 'select', options: held.map(i => ({ value: i.id, label: `${i.identifier} (fund ${i.fund})` })) },
      { name: 'a', label: 'Amount', type: 'number', step: '0.01', required: true }, { name: 'd', label: 'Received on', type: 'date', required: true },
      { name: 'r', label: 'Earnings account (5xxx, same fund)', type: 'select', options: fundAccts('5') }], 'Post',
      d => act('post_investment_interest', { p_id: d.i, p_amount: +d.a, p_on: d.d, p_revenue_key: d.r }, 'Posted to the fund\'s cash')));
    bind('#rep', 'click', () => formDialog('Prepare the investment report', [{ name: 's', label: 'Period start', type: 'date', required: true }, { name: 'e', label: 'Period end (the report date)', type: 'date', required: true }], 'Prepare',
      d => act('prepare_investment_report', { p_start: d.s, p_end: d.e }, x => `${x.id} prepared. Every investment officer signs it.`)));
    bind('[data-view]', 'click', (e, b) => { const r = reps.find(x => x.id === b.dataset.view), sn = r.snapshot || {};
      openDialog(`Investment report: ${day(r.period_start)} to ${day(r.period_end)}`, `<p class="muted small">${esc(sn.contents_basis || '')}</p>` +
        table(sn.by_fund || [], [{ h: 'Fund', k: 'fund' }, { h: 'Beginning book', num: true, v: x => money(x.beginning_book || 0, true) }, { h: 'Ending book', num: true, v: x => money(x.ending_book || 0, true) },
          { h: 'Ending market', num: true, v: x => money(x.ending_market || 0, true) }, { h: 'Earnings in the period', num: true, v: x => money(x.earnings || 0, true) }], { search: false }) +
        table(sn.holdings || [], [{ h: 'Holding', html: x => `${esc(x.identifier)} ${esc(x.instrument)}<div class="muted small">${esc(x.counterparty)} · fund ${esc(x.fund)}</div>` },
          { h: 'Book', num: true, v: x => money(x.book, true) }, { h: 'Market', num: true, v: x => money(x.market ?? x.book, true) }, { h: 'Matures', v: x => x.matures ? day(x.matures) : 'None' },
          { h: 'Open findings', num: true, v: x => num(x.findings) }], { search: false }) +
        `<p>Signed by ${sigs.filter(s => s.report === r.id).map(s => esc(P[s.person])).join(', ') || 'nobody yet'}. ${r.board_on ? `Delivered to the board ${day(r.board_on)} and the superintendent ${day(r.ceo_on)}.` : ''}</p>
        <p class="formactions">${r.status === 'Prepared' ? '<button class="ghost" id="sign">Sign</button>' : ''}${r.status === 'Signed' ? '<button class="primary" id="deliv">Record delivery</button>' : ''} <button class="ghost" data-print>Print</button></p>`, dlg => {
        dlg.querySelector('#sign')?.addEventListener('click', () => act('sign_investment_report', { p_id: r.id }, x => x.signatures_missing ? `Signed; ${x.signatures_missing} still to sign` : 'Signed by every officer'));
        dlg.querySelector('#deliv')?.addEventListener('click', () => formDialog('Delivered', [{ name: 'b', label: 'To the board on', type: 'date', required: true }, { name: 'c', label: 'To the superintendent on', type: 'date', required: true }], 'Save',
          d => act('deliver_investment_report', { p_id: r.id, p_board_on: d.b, p_ceo_on: d.c }, 'Delivered and sealed')));
      }); });
  },
};
export default pages;
