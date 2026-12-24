// Payroll (Wave 1, PY-01 to PY-11). HR sets pay and never pays; Payroll pays and never sets. Everything Payroll knows
// about a person came from HR's events, and every line of a run says where its number came from.
// Federal taxes and TRS are figured from the official rates migration 0257 loads (IRS Pub 15-T and Pub 15, SSA, TRS of
// Texas), the same for every district; each rate's publisher, document, dates and last check are in payroll_rate_sources
// and shown here. Withholding orders still wait for P-06 and show "Pause and confirm". Releasing real money is off
// outside a demo (decision 0003, G1).
import { zone } from '../today.js';
import { main, esc, day, sel, rpc, act, head, card, kpis, table, status, pill, bind, decide, formDialog, openDialog, toast, peopleNames, money, stackOn } from '../ui.js';

const toastBad = m => { toast(m, 'bad'); return null; };

const soft = async (p, d) => { try { const v = await p; return v ?? d; } catch { return d; } };
const go = (v, n) => `<a href="#/business_office/${v}">${n}</a>`;
const $ = n => money(n, true);
const RATES = 'id,kind,covers,status,publisher,document,edition,url,where_in,effective_from,effective_to,confirmed_by,checked,next_check,checker,note';
const rateSources = () => soft(sel('payroll_rate_sources', RATES, q => q.order('kind').order('covers')), []);
const KIND = { federal_withholding: 'Federal income tax withholding', fica: 'Social Security and Medicare', additional_medicare: 'Additional Medicare',
  medicare_coverage: 'Medicare for staff hired before April 1986', trs: 'TRS contributions', state_income_tax: 'Texas state income tax' };
// A source as a line of "What this decision rests on": who publishes it, where, and when it was last checked.
const basisOf = s => ({ kind: 'Official source', cite: `${s.publisher}, ${s.document}${s.edition ? ` (${s.edition})` : ''}`, verified: day(s.checked),
  text: s.where_in || KIND[s.kind] || '', note: s.confirmed_by ? `Confirmed against ${s.confirmed_by}.` : '' });
const link = s => s.url ? `<a href="${esc(s.url)}" target="_blank" rel="noopener">${esc(s.document)}</a>` : esc(s.document);

async function openRun(id) {
  // Back to Draft before any money moves (0321): something changed, or the approver found something to fix
  const back = { label: 'Send back to draft', what: 'Something changed, or something needs fixing. It is built, checked and approved again before any money moves.',
    run: () => formDialog(`Send ${id} back to draft`, [{ name: 'n', label: 'What needs fixing', required: true, full: true }], 'Send back', f => act('return_pay_run', { p_run: id, p_reason: f.n }, 'Back in Draft. Build it again, then submit it.')) };
  const { review, person } = await import('../payroll-review.js');
  const [runs, v, P, src] = await Promise.all([
    soft(sel('pay_runs', 'id,pay_group,pay_date,kind,only_person,reissue_of,status,gross,net,drafted_by,approved_by,released_by,entry', q => q.eq('id', id)), []),
    soft(rpc('pay_run_review', { p_run: id, p_show: 'blocked', p_limit: 5 }), null), soft(peopleNames(), {}), rateSources()]);
  const r = runs[0]; if (!r || !v) return;
  const used = src.filter(s => s.status === 'published' && v.sources.includes(s.id));   // the sources this run's tax and TRS lines name
  v.look = v.counts.new + v.counts.missing + v.counts.changed;
  const blocks = v.counts.blocked + v.whole_run.filter(e => e.blocking).length;
  const opts = r.status === 'Draft' ? [{ label: 'Rebuild the draft', what: 'Builds it again from what HR has sent since. Same inputs, same answer.', run: () => r.reissue_of ? act('rebuild_pay_run_person', { p_run: id, p_person: r.only_person }, 'Rebuilt') : act('draft_pay_run', { p_group: r.pay_group, p_pay_date: r.pay_date, p_kind: r.kind || 'regular', p_person: r.only_person || null }, 'Rebuilt') },
                                       { label: 'Submit', primary: !blocks, what: 'Sends it to a Manager in Payroll. You can\'t approve your own run.', run: () => act('submit_pay_run', { p_run: id }, 'Submitted') }]
    : r.status === 'Submitted' ? [{ label: 'Approve', primary: true, what: 'A second person in Payroll approves it. Every exception that says Pause and confirm must be cleared first.', run: () => act('approve_pay_run', { p_run: id }, 'Approved') }, back]
    : r.status === 'Approved' ? [{ label: 'Release', primary: true, what: 'MONEY. Issues the paychecks, files the stubs and posts the entry. Not the drafter, and not whoever hired someone it pays for the first time.', run: () => act('release_pay_run', { p_run: id }, 'Released') }, back] : [];
  decide(`Pay run ${r.id}`, {
    facts: [['Pay group', esc(r.pay_group)], ['Pay date', day(r.pay_date)], ['Status', status(r.status)], ['Gross', $(r.gross)], ['Net', $(r.net)],
            ['Drafted by', esc(P[r.drafted_by] || '')], ['Approved by', esc(P[r.approved_by] || '')], ['Journal entry', esc(r.entry || '')]],
    rec: blocks ? { verdict: 'Pause and confirm', tone: 'warn', summary: [...new Set([...v.whole_run.filter(e => e.blocking).map(e => e.message), ...v.people.flatMap(p => p.list.filter(e => e.blocking).map(e => `${p.name}: ${e.message}`))])].slice(0, 4).join(' ') }
       : { verdict: 'Ready for the next step', tone: 'ok', summary: v.look ? `Nothing blocks this run. ${v.look} ${v.look === 1 ? 'check is' : 'checks are'} new, changed or missing, listed below.` : 'Nothing blocks this run, and every check is the same as last time.' },
    basis: used.map(basisOf), options: opts });
  const host = document.createElement('div');
  const list = document.createElement('div');
  document.querySelector('#dlg dl.facts')?.after(host); document.querySelector('#dlg .dlgbody')?.append(list);
  review(host, list, id, who => person(id, who, () => openRun(id)));
}

const pages = {
  async 'Payroll'() {
    const o = await soft(rpc('payroll_overview'), null);
    if (!o) { main().innerHTML = head('Payroll', 'Payroll staff and the chief over Payroll see this.'); return; }
    const [adj, src, P] = await Promise.all([soft(sel('pay_adjustments', 'id,person,amount,note,entered_by,approved_by,status,paid_run'), []), rateSources(), soft(peopleNames(), {})]);
    const loaded = ok => ok ? pill('Loaded', 'ok') : pill('Pause and confirm', 'warn');
    const order = { Pending: 0, Approved: 1, Paid: 2 }, waiting = adj.filter(a => a.status === 'Pending');
    main().innerHTML = head('Payroll', 'Pays what HR approved: check amounts, hours and unpaid days arrive as HR\'s events, each with its trace. Payroll never sets pay, and HR never pays.',
      '<button class="primary" id="draft">Draft a pay run</button> <button id="adj">Add an adjustment</button>') +
      kpis([{ label: 'People paid', value: go('payroll-setup', +o.people || 0) },
            { label: 'Not in a pay group', value: go('payroll-setup', +o.no_group || 0), tone: +o.no_group ? 'warn' : 'ok' },
            { label: 'Open runs', value: go('pay-runs', +o.runs_open || 0) },
            { label: 'Blocking exceptions', value: go('pay-runs', +o.blocking || 0), tone: +o.blocking ? 'warn' : 'ok' }]) +
      card('Before money moves', `<ul class="plain">
        <li>${loaded(o.tax_loaded)} Federal withholding, Social Security and Medicare for this year (IRS Publications 15-T and 15).</li>
        <li>${loaded(o.trs_loaded)} TRS rates for this school year (TRS of Texas).</li>
        <li>${o.social_security === 'unknown' ? pill('Not set', 'warn') : pill('Set', 'ok')} Whether the district takes part in Social Security (a CFO setting).</li>
        <li>${o.cutover?.signed_at ? pill('Signed', 'ok') + ' on run ' + esc(o.cutover.run) : pill('Not signed', 'warn')} The cut-over: a parallel run with no differences from the old system.${o.cutover?.signed_at ? '' : ' <button class="sm" id="cosign">Sign the cut-over</button>'}</li>
        <li>${o.demo ? pill('Demo', '') + ' Releases run here on synthetic data only.' : o.release_enabled ? pill('On', 'ok') + ' Real releases are on.' : pill('Off', 'warn') + ' Real releases are off (decision 0003). The chief over Payroll turns them on after the cut-over.'}</li>
        <li>Pay goes by deposit once a person's bank account is verified, and by numbered check until then: ${go('bank-and-tax-files', 'Bank and tax files')}. Withholding orders are recorded, not deducted (P-06).</li></ul>`) +
      card('Where the rates come from', table(src, [{ h: 'Rate', v: s => `${KIND[s.kind] || s.kind}, ${s.covers}` },
        { h: 'Source', html: s => `${esc(s.publisher)}: ${link(s)}` },
        { h: 'In effect', v: s => s.status === 'published' ? `${day(s.effective_from)}${s.effective_to ? ` to ${day(s.effective_to)}` : ' on'}` : '' },
        { h: 'Status', html: s => s.status === 'published' ? pill('Published', 'ok') : pill('Not published yet', 'warn') },
        { h: 'Checked', v: s => day(s.checked) }, { h: 'Next check', v: s => s.next_check ? `${day(s.next_check)}, ${s.checker}` : '' }],
        { search: false, empty: 'No rate sources are loaded.' }) +
        '<p class="muted small">The same official rates for every district, loaded by migration and never typed in here. Texas Education Agency sets none of them. Updating them each year: docs/knowledge-base/business-finance-sources/payroll-rates-update.md.</p>') +
      card('One-time adjustments', (waiting.length > 1 ? `<p class="pad"><button class="primary sm" id="okall">Approve all ${waiting.length} waiting, ${$(waiting.reduce((t, a) => t + +a.amount, 0))}</button></p>` : '') + table([...adj].sort((a, b) => order[a.status] - order[b.status]), [{ h: 'Person', v: a => P[a.person] || '' }, { h: 'Amount', num: true, v: a => $(a.amount) }, { h: 'Why', k: 'note' },
        { h: 'Entered by', v: a => P[a.entered_by] || '' }, { h: 'Status', html: a => status(a.status) + (a.paid_run ? ` in ${esc(a.paid_run)}` : '') },
        { h: '', html: a => a.status === 'Pending' ? `<button class="sm" data-approve="${esc(a.id)}">Approve</button>` : esc(P[a.approved_by] ? `Approved by ${P[a.approved_by]}` : '') }],
        { search: false, empty: 'None. An adjustment is a one-time amount added to or taken from a person\'s next check.' }) +
        '<p class="muted small">Whoever entered an adjustment can\'t approve it, and no one approves their own. An approved adjustment is paid in the next run drafted for that person.</p>');
    bind('#draft', 'click', draftDialog);
    // The chief over Payroll signs the cut-over here; it waits in their to-do list until then (0299). The server checks
    // who signs and that the run matches the old system's register.
    bind('#cosign', 'click', () => formDialog('Sign the payroll cut-over', [{ name: 'run', label: 'Parallel run', required: true,
        value: new URLSearchParams(location.hash.split('?')[1] || '').get('run') || '', help: 'The run compared with the old system, like PR-101.' }], 'Sign',
      f => act('sign_payroll_cutover', { p_run: f.run.trim() }, 'Signed. Real pay releases can now be turned on.'),
      'Sign only when the parallel run matches the old system\'s register line for line.'));
    bind('#adj', 'click', async () => { const people = await soft(sel('payroll_people', 'person,employee_id,status'), []);
      formDialog('Add an adjustment', [{ name: 'p', label: 'Person', type: 'select', options: people.filter(x => x.status === 'Active').map(x => ({ value: x.person, label: P[x.person] || x.employee_id })).sort((a, b) => a.label.localeCompare(b.label)) },
        { name: 'amount', label: 'Amount', type: 'number', step: '0.01', required: true, help: 'A minus sign takes money back.' }, { name: 'note', label: 'Why', type: 'textarea', required: true, full: true }], 'Add',
        f => act('add_pay_adjustment', { p_person: f.p, p_amount: +f.amount, p_note: f.note }, 'Added. It waits for a Manager in Payroll.'), 'A second person in Payroll approves it before it is paid.'); });
    bind('#okall', 'click', () => decide(`Approve ${waiting.length} adjustments`, { facts: [['Total', $(waiting.reduce((t, a) => t + +a.amount, 0))], ['Largest', $(waiting.reduce((t, a) => Math.abs(a.amount) > Math.abs(t) ? +a.amount : t, 0))], ['Entered by', esc([...new Set(waiting.map(a => P[a.entered_by] || ''))].join(', '))]],
      rec: { verdict: 'Look down the list first', tone: 'warn', summary: 'Each one is checked as if you approved it alone. Any you entered, or that pays you, stays waiting for someone else.' },
      options: [{ label: 'Approve them', primary: true, what: 'They are paid in the next run drafted for each person.', run: () => act('approve_pay_adjustments', { p_ids: waiting.map(a => a.id) }, r => `${r.approved} approved.${r.refused.length ? ` ${r.refused.length} left: ${r.refused[0].reason}` : ''}`) }] }));
    bind('[data-approve]', 'click', (e, b) => act('approve_pay_adjustment', { p_id: b.dataset.approve }, 'Approved. It is paid in the next run drafted for that person.'));
  },

  async 'Pay runs'() {
    const [page, more, pg] = await Promise.all([soft(rpc('pay_runs_page'), null), import('../payroll-review.js'), import('../paged.js')]);
    if (!page) { main().innerHTML = head('Pay runs', 'Payroll staff and the chief over Payroll see this.'); return; }
    main().innerHTML = head('Pay runs', 'Draft, submit, approve, release. Three people at least, and each step is checked on the server.',
      '<button class="primary" id="draft">Draft a pay run</button> <button id="back">Back pay</button> <button id="summer">Summer pay owed</button> <button id="totals">Totals for a period</button> <button id="figures">Check figures</button>') +
      card('', table(page.runs, [{ h: 'Run', html: r => `<a href="#/business_office/pay-runs" data-run="${esc(r.id)}">${esc(r.id)}</a>` }, { h: 'Group', k: 'pay_group' },
        { h: 'Pay date', v: r => day(r.pay_date) }, { h: 'Status', html: r => status(r.status) }, { h: 'Gross', num: true, v: r => $(r.gross) }, { h: 'Net', num: true, v: r => $(r.net) },
        { h: 'Blocking', num: true, html: r => +r.blocking ? `<a href="#/business_office/pay-runs" data-run="${esc(r.id)}">${r.blocking}</a>` : '0' }, { h: 'Still owed to others', num: true, v: r => +r.owed ? $(r.owed) : '' }],
        { empty: 'No pay runs yet.' })) + await more.owedCard() +
      card('Paychecks', '<div class="pad" id="checks"></div><p class="muted small pad">Whoever released a paycheck can\'t void it. A voided paycheck is paid again by a run for that person alone, drafted, approved and released like any other.</p>');
    more.bindOwed(main());
    bind('#back', 'click', more.backPay); bind('#summer', 'click', () => more.summerPay());
    bind('#figures', 'click', () => periodDialog('Check figures', 'Show the figures', f => more.checkFigures(f.from, f.to), true));
    pg.paged(document.querySelector('#checks'), { placeholder: 'Find a paycheck by person, run or check number', show: [{ value: 'all', label: 'All' }, { value: 'Issued', label: 'Issued' }, { value: 'Voided', label: 'Voided' }],
      load: ({ q, offset, show }) => rpc('find_paychecks', { p_q: q || null, p_offset: offset, p_show: show }), empty: 'None yet. Releasing a run issues its paychecks.', ready: bindChecks,
      cols: [{ h: 'Paycheck', k: 'id' }, { h: 'Run', html: c => `<a href="#/business_office/pay-runs" data-run="${esc(c.run)}">${esc(c.run)}</a>` }, { h: 'Person', k: 'name' },
        { h: 'Pay date', v: c => day(c.pay_date) }, { h: 'Check no.', k: 'number' }, { h: 'Gross', num: true, v: c => $(c.gross) }, { h: 'Net', num: true, v: c => $(c.net) },
        { h: 'Status', html: c => status(c.status) + (c.void_reason ? ` <span class="muted small">${esc(c.void_reason)}</span>` : '') },
        { h: '', html: c => c.status === 'Issued' ? `<button class="sm" data-void="${esc(c.id)}">Void</button>`
            : c.reissued_as ? `Reissued in <a href="#/business_office/pay-runs" data-run="${esc(c.reissued_as)}">${esc(c.reissued_as)}</a>` : `<button class="sm" data-reissue="${esc(c.id)}">Reissue</button>` }] });
    bind('#draft', 'click', draftDialog);
    bind('#totals', 'click', totalsDialog);
    bind('[data-run]', 'click', (e, a) => { e.preventDefault(); openRun(a.dataset.run); });
  },

  async 'Payroll setup'() {
    const [groups, codes, ded, sent] = await Promise.all([
      soft(sel('pay_groups', 'id,name,frequency,pay_type'), []), soft(sel('earning_codes', 'code,name,federal_taxable,trs_creditable'), []),
      soft(sel('deduction_codes', 'code,name,side,annual_limit,reduces_federal,reduces_trs'), []), soft(rpc('payroll_people_files'), null)]);
    const hr = !sent?.here;   // people and pay come from HR's events, or from the People and pay sheet when Human Resource is off (0524)
    const flag = v => v == null ? pill('Pause and confirm', 'warn') : v ? 'Yes' : 'No';
    main().innerHTML = head('Payroll setup', 'Pay groups, codes and who is paid. A code\'s tax and TRS meaning is set only from P-01 and P-03.',
      '<button class="primary" id="grp">New pay group</button> <button id="ded">New deduction code</button>') +
      ((sent?.files || []).length ? card('People and pay waiting for a second person', table(sent.files, [
        { h: 'File', html: f => `<b>${esc(f.filename || 'People and pay')}</b><div class="small muted">Sent by ${esc(f.by || '')}, ${esc(day(f.when))}</div>` },
        { h: 'People', num: true, html: f => `${esc(f.waiting)}<div class="small muted">${esc(f.salaried)} salaried, ${esc(f.hourly)} hourly</div>` },
        { h: 'Salaried pay in one payday', num: true, v: f => f.a_payday ? $(f.a_payday) : '' },
        { h: '', html: f => `<button class="ghost sm" data-look="${esc(f.file)}">Look at each person</button>${f.no ? `<div class="small muted">${esc(f.no)}</div>` : ` <button class="primary sm" data-okpeople="${esc(f.file)}">Approve</button> <button class="ghost sm" data-nopeople="${esc(f.file)}">Return</button>`}` }], { search: false }) +
        '<p class="small muted">Nobody here is paid until a second person approves the file. Whoever sent it can\'t release the first check of anyone in it.</p>') : '') +
      card(hr ? 'Who is paid (from HR\'s events)' : 'Who is paid (from the People and pay sheet)', '<div class="pad" id="who"></div>') +
      card('Pay groups', table(groups, [{ h: 'Id', k: 'id' }, { h: 'Name', k: 'name' }, { h: 'How often', k: 'frequency' }, { h: 'Pay type', k: 'pay_type' }], { search: false })) +
      card('Earnings codes', table(codes, [{ h: 'Code', k: 'code' }, { h: 'Name', k: 'name' }, { h: 'Federally taxable', html: c => flag(c.federal_taxable) }, { h: 'TRS creditable', html: c => flag(c.trs_creditable) }], { search: false })) +
      card('Deduction codes', table(ded, [{ h: 'Code', k: 'code' }, { h: 'Name', k: 'name' }, { h: 'Paid by', k: 'side' }, { h: 'Yearly limit', num: true, v: d => d.annual_limit ? $(d.annual_limit) : '' },
        { h: 'Reduces taxable wages', html: d => flag(d.reduces_federal) }, { h: 'Reduces TRS wages', html: d => flag(d.reduces_trs) }], { search: false, empty: 'None yet. Import them, or add one.' }));
    const file = b => sent.files.find(x => x.file === (b.dataset.look || b.dataset.okpeople || b.dataset.nopeople));
    bind('[data-look]', 'click', (e, b) => { const f = file(b); openDialog(f.filename || 'People and pay', table(f.people || [], [{ h: 'Person', k: 'name' }, { h: 'Group', k: 'group' }, { h: 'Pay', num: true, k: 'pay' }, { h: 'Before', num: true, v: x => x.before || 'New' },
      { h: 'Last day', v: x => x.last_day ? day(x.last_day) : '' }], { search: (f.people || []).length > 12 }) + (f.waiting > 200 ? '<p class="small muted">The first 200 people.</p>' : '')); });
    const decideFile = async (f, ok, note) => {   // 200 at a time
      let done = 0, r;
      try { do { r = await rpc('decide_payroll_people', { p_file: f.file, p_approve: ok, p_note: note || null }); if (r.allowed === false) throw new Error(r.reason); done += r.decided; } while (r.left > 0 && r.decided > 0); }
      catch (err) { toast(err.message, 'bad'); }
      if (done) toast(`${done} ${done === 1 ? 'person' : 'people'} ${ok ? 'approved. Payroll can pay them now.' : 'returned.'}${r?.own ? ' Yours waits for someone else.' : ''}`, 'ok');
      await pages['Payroll setup'](); };
    bind('[data-okpeople]', 'click', (e, b) => { const f = file(b); if (confirm(`Approve ${f.waiting} ${f.waiting === 1 ? 'person' : 'people'} and their pay? Payroll pays them from the next run.`)) decideFile(f, true); });
    bind('[data-nopeople]', 'click', (e, b) => formDialog('Return this file', [{ name: 'n', label: 'What needs to change', required: true, full: true }], 'Return', f => { const x = file(b); document.querySelector('dialog[open]')?.close(); return decideFile(x, false, f.n); }));
    bind('#grp', 'click', () => formDialog('New pay group', [{ name: 'id', label: 'Id', required: true, help: 'Capitals, e.g. MONTHLY' }, { name: 'name', label: 'Name', required: true },
      { name: 'frequency', label: 'How often', type: 'select', options: ['monthly', 'semimonthly', 'biweekly', 'weekly'].map(v => ({ value: v, label: v })) },
      { name: 'pay_type', label: 'Pay type', type: 'select', options: ['Salaried', 'Hourly'].map(v => ({ value: v, label: v })) }], 'Save',
      f => act('save_pay_group', { p_id: f.id, p_name: f.name, p_frequency: f.frequency, p_pay_type: f.pay_type }, 'Saved')));
    bind('#ded', 'click', () => formDialog('New deduction code', [{ name: 'code', label: 'Code', required: true }, { name: 'name', label: 'Name', required: true },
      { name: 'side', label: 'Paid by', type: 'select', options: [{ value: 'employee', label: 'The employee' }, { value: 'employer', label: 'The district' }] },
      { name: 'limit', label: 'Yearly limit (optional)', type: 'number' }, { name: 'payee', label: 'Paid to (vendor number, optional)' }], 'Save',
      f => act('save_deduction_code', { p_code: f.code, p_name: f.name, p_side: f.side, p_annual_limit: f.limit ? +f.limit : null, p_payee_key: f.payee || null }, 'Saved'),
      'Whether it reduces taxable or TRS wages is left unset until P-01 and P-03 are supplied.'));
    const { paged } = await import('../paged.js');
    const assign = id => formDialog('Assign a pay group', [{ name: 'g', label: 'Pay group', type: 'select', options: groups.map(g => ({ value: g.id, label: g.name })) }], 'Assign',
      f => act('assign_pay_group', { p_person: id, p_group: f.g }, 'Assigned'));
    paged(document.querySelector('#who'), { placeholder: 'Find a person, an employee ID or a pay group', show: [{ value: 'all', label: 'All' }, { value: 'no_group', label: 'No pay group' }, { value: 'trs', label: 'TRS details missing' }, { value: 'check', label: 'Paid by check' }, { value: 'ended', label: 'Ended' }],
      load: async ({ q, offset, show }) => { const r = await rpc('payroll_people_page', { p_q: q || null, p_show: show, p_offset: offset }); if (r.allowed === false) throw new Error(r.reason); return r; },
      empty: hr ? 'Nothing from HR yet. Payroll fills in as HR hires people and approves pay.' : 'Nobody yet. Load Pay groups, then the People and pay sheet, on Import. A second person approves it here.',
      cols: [{ h: 'Person', html: p => `<button type="button" class="linkbtn" data-person="${esc(p.person)}">${esc(p.name)}</button> <span class="small muted">${esc(p.code || '')}</span>` },
        { h: 'Group', html: p => p.pay_group ? esc(p.pay_group) : `<button class="sm" data-assign="${esc(p.person)}">Assign</button>` },
        { h: 'Pay', v: p => p.pay_type === 'Hourly' ? `${$(p.hourly_rate)} an hour` : p.check_amount ? `${$(p.check_amount)} × ${p.checks}` : '' }, { h: 'TRS member', html: p => flag(p.trs_eligible) }, { h: 'Deductions', v: p => p.deductions || '' },
        { h: 'Paid by', v: p => p.deposit ? 'Deposit' : 'Check' }, { h: 'Status', html: p => status(p.status) }, { h: 'Event', k: 'trace' }],
      ready: (box, r) => { box.querySelectorAll('[data-assign]').forEach(b => b.addEventListener('click', () => assign(b.dataset.assign)));
        box.querySelectorAll('[data-person]').forEach(b => b.addEventListener('click', () => manage({ ...r.rows.find(x => x.person === b.dataset.person), mode: r.mode }))); } });
    // One person: TRS membership, deductions, bank and tax numbers, withholding orders. Pay itself is HR's to set.
    const manage = async p => { if (!p) return; const id = p.person, P = { [id]: p.name }, own = q => q.eq('person', id);
      const [pd, dep, orders] = await Promise.all([soft(sel('person_deductions', 'person,code,amount,percent,starts,ends', own), []), soft(sel('deposit_elections', 'person,effective,bank_name,last4', q => own(q).order('effective', { ascending: false })), []),
        soft(sel('withholding_orders', 'person,kind,payee,amount,percent,starts,ends', own), [])]);
      const today = new Date().toLocaleDateString('en-CA', { timeZone: zone.tz }), mine = pd.filter(d => d.person === id), bank = dep.find(d => d.person === id), ord = orders.filter(o => o.person === id);
      const trs = on => () => act('set_trs_membership', { p_person: id, p_member: on }, 'Recorded');
      decide(P[id] || p.employee_id, {
        facts: [['Pay group', esc(p.pay_group || 'None yet')], ['TRS member', flag(p.trs_eligible)],
                ['Deductions', mine.length ? mine.map(d => `${esc(d.code)} ${d.amount != null ? $(d.amount) : `${+(d.percent * 100).toFixed(2)}%`} from ${day(d.starts)}${d.ends ? ` to ${day(d.ends)}` : ''}`).join('<br>') : 'None'],
                ['Deposit election', bank ? `${esc(bank.bank_name)}, account ending ${esc(bank.last4)} (from ${day(bank.effective)})` : 'None on file'],
                ['Orders on file', ord.length ? ord.map(o => `${esc(o.kind)} to ${esc(o.payee)}`).join('<br>') : 'None you can see']],
        rec: { verdict: 'Payroll\'s part of this person', tone: 'ok', summary: hr ? 'Pay rates, hours and unpaid days come from HR and can\'t be changed here. You can\'t change your own.' : 'Pay and hours come from the sheets you load. To change someone\'s pay, send a new row; a second person approves it. You can\'t change your own.' },
        options: [
          { label: 'TRS member', what: 'Records that this person is a TRS member, so the member and district contributions are figured. Who must be a member comes only from P-03.', run: trs(true) },
          { label: 'Not a TRS member', what: 'Records that no TRS contribution is taken for this person.', run: trs(false) },
          { label: 'Add a deduction', what: 'A fixed amount or a percent of gross pay, each check, from a start date.', run: () => formDialog(`Add a deduction for ${P[id] || p.employee_id}`,
              [{ name: 'code', label: 'Deduction code', type: 'select', options: ded.map(d => ({ value: d.code, label: `${d.code}: ${d.name}` })) },
               { name: 'amount', label: 'Amount each check', type: 'number', step: '0.01', min: 0, help: 'Fill in the amount or the percent, not both.' },
               { name: 'percent', label: 'Or percent of gross pay', type: 'number', step: '0.01', min: 0 },
               { name: 'starts', label: 'Starts', type: 'date', required: true, value: today }, { name: 'ends', label: 'Ends (optional)', type: 'date' }], 'Add',
              f => (f.amount ? 1 : 0) + (f.percent ? 1 : 0) !== 1 ? toastBad('Fill in the amount or the percent, one of them.')
                 : act('save_person_deduction', { p_person: id, p_code: f.code, p_amount: f.amount ? +f.amount : null, p_percent: f.percent ? +f.percent / 100 : null, p_starts: f.starts, p_ends: f.ends || null }, 'Added'),
              ded.length ? '' : 'There is no deduction code yet. Add one first.') },
          p.mode === 'off' ? { label: 'Deposit election', what: 'From a paper form: the bank\'s name and the last four digits of the account. Nothing more is kept.', run: () => formDialog(`Deposit election for ${P[id] || p.employee_id}`,
              [{ name: 'bank', label: 'Bank name', required: true }, { name: 'last4', label: 'Last four digits of the account', required: true, placeholder: '0000' },
               { name: 'effective', label: 'Effective', type: 'date', required: true, value: today }], 'Save',
              f => act('enter_election_for', { p_person: id, p_kind: 'deposit', p_effective: f.effective, p_data: { bank_name: f.bank, last4: f.last4 } }, 'Saved'),
              'Never type the whole account number here.') }
            : { label: 'Bank, Social Security and address', what: 'What direct deposit, the W-2 and TRS need. One person enters a number, another verifies it, and no one can look it up again.', run: async () => (await import('../numbers.js')).numbersDialog('person', id, p.name) },
          { label: 'Record a withholding order', what: 'Recorded, not deducted. While an order is in effect, every run that pays this person says Pause and confirm until P-06 is supplied.', run: () => formDialog(`Withholding order for ${P[id] || p.employee_id}`,
              [{ name: 'kind', label: 'Kind of order', required: true, placeholder: 'Child support' }, { name: 'payee', label: 'Paid to', required: true },
               { name: 'amount', label: 'Amount each check', type: 'number', step: '0.01', min: 0 }, { name: 'percent', label: 'Or percent', type: 'number', step: '0.01', min: 0 },
               { name: 'starts', label: 'Starts', type: 'date', required: true, value: today }, { name: 'ends', label: 'Ends (optional)', type: 'date' }], 'Record',
              f => act('record_withholding_order', { p_person: id, p_kind: f.kind, p_amount: f.amount ? +f.amount : null, p_percent: f.percent ? +f.percent / 100 : null, p_payee: f.payee, p_starts: f.starts, p_ends: f.ends || null },
                       'Recorded. Not deducted: its limits and priority come only from P-06.'),
              'UNVERIFIED — LEGAL REVIEW REQUIRED. Its limits and priority come only from P-06, which is not supplied. Only Managers in Payroll read orders.') }] }); };
  },
};

// The buttons of one page of paychecks, set each time a page is drawn
function bindChecks(box) {
  const each = (q, f) => box.querySelectorAll(q).forEach(b => b.addEventListener('click', e => { e.preventDefault(); f(b); }));
  each('[data-run]', a => openRun(a.dataset.run));
  each('[data-void]', b => formDialog(`Void paycheck ${b.dataset.void}`, [{ name: 'reason', label: 'Why it is being voided', type: 'textarea', required: true, full: true },
      { name: 'back', label: 'If it was in a bank file, where is the money?', type: 'select', full: true, options: [{ value: '', label: 'It was not in a bank file' }, { value: 'Came back', label: 'The bank sent it back' }, { value: 'Never uploaded', label: 'The file was never uploaded' }], help: 'If the person has the money, don\'t void it. They would be paid again.' }], 'Void it',
      f => act('void_paycheck', { p_paycheck: b.dataset.void, p_reason: f.reason, p_returned: f.back || null }, 'Voided'),
      'MONEY. Reverses its entry, and what it paid waits for a run again. The reason stays on the record. Not whoever released it.'));
  each('[data-reissue]', b => formDialog(`Reissue paycheck ${b.dataset.reissue}`, [{ name: 'd', label: 'Pay date', type: 'date', required: true, value: new Date().toLocaleDateString('en-CA', { timeZone: zone.tz }) }], 'Draft the run',
      async f => { const r = await act('reissue_paycheck', { p_paycheck: b.dataset.reissue, p_pay_date: f.d }, x => `${x.id} drafted`); if (r?.allowed) openRun(r.id); },
      'Drafts a run for this person alone. Someone else approves and releases it.'));
}

async function draftDialog() {
  const [groups, people, P] = await Promise.all([soft(sel('pay_groups', 'id,name'), []), soft(sel('payroll_people', 'person,pay_group,employee_id,status'), []), soft(peopleNames(), {})]);
  const who = people.filter(p => p.status === 'Active' && p.pay_group).map(p => ({ value: p.person, label: `${P[p.person] || p.employee_id} (${p.pay_group})` })).sort((a, b) => a.label.localeCompare(b.label));
  formDialog('Draft a pay run', [{ name: 'g', label: 'Pay group', type: 'select', options: groups.map(g => ({ value: g.id, label: g.name })) },
    { name: 'd', label: 'Pay date', type: 'date', required: true },
    { name: 'k', label: 'What it pays', type: 'select', options: [{ value: 'regular', label: 'The regular payday' }, { value: 'off_cycle', label: 'Off-cycle: only what is approved and waiting' }], full: true, help: 'Off-cycle pays adjustments, approved hours, extra duty and last checks. It never pays a regular check, or takes a set deduction, a second time.' },
    { name: 'w', label: 'Only one person a payday left out', type: 'select', full: true, options: [{ value: '', label: 'Everyone in the group' }, ...who], help: 'Pays that person their regular check for the date above. Their own group is used.' }], 'Draft',
    async f => { const r = await act('draft_pay_run', { p_group: f.w ? people.find(p => p.person === f.w).pay_group : f.g, p_pay_date: f.d, p_kind: f.w ? 'regular' : f.k, p_person: f.w || null }, x => `${x.id}: ${x.blocking} blocking of ${x.exceptions} exceptions`); if (r?.allowed) openRun(r.id); });
}

// PY-10: what was paid between two dates, by code. A worksheet on the screen; no report file is produced.
function totalsDialog() {
  periodDialog('Totals for a period', 'Show totals',
    async f => { const x = await soft(rpc('payroll_period_totals', { p_from: f.from, p_to: f.to }), null);
      if (!x) return toastBad('Payroll staff and the chief over Payroll see this.');
      const KIND = { earning: 'Earnings', deduction: 'Deductions', tax: 'Taxes and TRS withheld', employer: 'Paid by the district' };
      openDialog(`Totals, ${day(x.from)} to ${day(x.to)}`, `<p class="muted">${esc(x.label)}</p>` +
        table(x.totals || [], [{ h: 'Kind', v: r => KIND[r.kind] || r.kind }, { h: 'Code', k: 'code' }, { h: 'People', num: true, k: 'people' }, { h: 'Amount', num: true, v: r => $(r.amount) }],
          { search: false, empty: 'No released pay in this period. Voided paychecks are left out.' })); });
}

// Two dates, starting with this month or this quarter
function periodDialog(title, go, run, quarter) {
  const t = new Date(), m = quarter ? t.getMonth() - t.getMonth() % 3 : t.getMonth(), iso = d => d.toLocaleDateString('en-CA', { timeZone: zone.tz });
  formDialog(title, [{ name: 'from', label: 'From', type: 'date', required: true, value: iso(new Date(t.getFullYear(), m, 1)) }, { name: 'to', label: 'To', type: 'date', required: true, value: iso(new Date(t.getFullYear(), m + (quarter ? 3 : 1), 0)) }],
    go, run, 'Released runs only, with voided paychecks left out.');
}

export default pages;
