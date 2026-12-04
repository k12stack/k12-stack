// Payroll (Wave 1, PY-01 to PY-11). HR sets pay and never pays; Payroll pays and never sets. Everything Payroll knows
// about a person came from HR's events, and every line of a run says where its number came from.
// Federal taxes, TRS and withholding orders wait for their source files (P-01, P-03, P-06): until then a run shows
// "Pause and confirm" and cannot be approved. Releasing real money is off outside a demo (decision 0003, G1).
import { main, esc, day, sel, rpc, act, head, card, kpis, table, status, pill, bind, decide, formDialog, peopleNames, money } from '../ui.js';

const soft = async (p, d) => { try { const v = await p; return v ?? d; } catch { return d; } };
const go = (v, n) => `<a href="#/business_office/${v}">${n}</a>`;
const $ = n => money(n, true);
const SOURCES = [
  { kind: 'Source not yet supplied', cite: 'P-01: IRS Publication 15-T and 15, federal withholding, Social Security and Medicare', verified: null,
    text: 'Federal taxes are figured only from a loaded table. UNVERIFIED — LEGAL REVIEW REQUIRED.' },
  { kind: 'Source not yet supplied', cite: 'P-03: TRS rates and the TRS reporting layout', verified: null,
    text: 'TRS contributions are figured only from a loaded rate. UNVERIFIED — LEGAL REVIEW REQUIRED.' }];

async function openRun(id) {
  const [runs, lines, ex, P] = await Promise.all([
    soft(sel('pay_runs', 'id,pay_group,pay_date,status,gross,net,drafted_by,approved_by,released_by,entry', q => q.eq('id', id)), []),
    soft(sel('pay_run_lines', 'person,kind,code,amount,hours,rate,explanation', q => q.eq('run', id)), []),
    soft(sel('pay_run_exceptions', 'person,kind,blocking,message', q => q.eq('run', id)), []), soft(peopleNames(), {})]);
  const r = runs[0]; if (!r) return;
  const blocking = ex.filter(e => e.blocking);
  const opts = r.status === 'Draft' ? [{ label: 'Rebuild the draft', what: 'Builds it again from what HR has sent since. Same inputs, same answer.', run: () => act('draft_pay_run', { p_group: r.pay_group, p_pay_date: r.pay_date }, 'Rebuilt') },
                                       { label: 'Submit', primary: !blocking.length, what: 'Sends it to a Manager in Payroll. You can\'t approve your own run.', run: () => act('submit_pay_run', { p_run: id }, 'Submitted') }]
    : r.status === 'Submitted' ? [{ label: 'Approve', primary: true, what: 'A second person in Payroll approves it. Every exception that says Pause and confirm must be cleared first.', run: () => act('approve_pay_run', { p_run: id }, 'Approved') }]
    : r.status === 'Approved' ? [{ label: 'Release', primary: true, what: 'MONEY. Issues the paychecks, files the stubs and posts the entry. Not the drafter, and not whoever hired someone it pays for the first time.', run: () => act('release_pay_run', { p_run: id }, 'Released') }] : [];
  decide(`Pay run ${r.id}`, {
    facts: [['Pay group', esc(r.pay_group)], ['Pay date', day(r.pay_date)], ['Status', status(r.status)], ['Gross', $(r.gross)], ['Net', $(r.net)],
            ['Drafted by', esc(P[r.drafted_by] || '')], ['Approved by', esc(P[r.approved_by] || '')], ['Journal entry', esc(r.entry || '')]],
    rec: blocking.length ? { verdict: 'Pause and confirm', tone: 'warn', summary: blocking.map(e => e.message).filter((m, i, a) => a.indexOf(m) === i).slice(0, 4).join(' ') }
       : { verdict: 'Ready for the next step', tone: 'ok', summary: 'Nothing blocks this run. Check the people listed for review.' },
    basis: blocking.some(e => /tax|fica|trs/.test(e.kind)) ? SOURCES : [], options: opts });
  document.querySelector('#dlg dl.facts')?.insertAdjacentHTML('afterend',
    `<h3 class="dh">Exceptions</h3>${table(ex, [{ h: 'Person', v: e => P[e.person] || 'The whole run' }, { h: '', html: e => e.blocking ? pill('Blocks', 'bad') : pill('Review') }, { h: 'What', k: 'message' }], { search: false, empty: 'None.' })}
     <h3 class="dh">Lines</h3>${table(lines, [{ h: 'Person', v: l => P[l.person] || '' }, { h: 'Code', k: 'code' }, { h: 'Kind', k: 'kind' },
       { h: 'Amount', num: true, v: l => $(l.amount) }, { h: 'Where it came from', k: 'explanation' }], { search: true })}`);
}

const pages = {
  async 'Payroll'() {
    const o = await soft(rpc('payroll_overview'), null);
    if (!o) { main().innerHTML = head('Payroll', 'Payroll staff and the chief over Payroll see this.'); return; }
    main().innerHTML = head('Payroll', 'Pays what HR approved: check amounts, hours and unpaid days arrive as HR\'s events, each with its trace. Payroll never sets pay, and HR never pays.',
      '<button class="primary" id="draft">Draft a pay run</button>') +
      kpis([{ label: 'People paid', value: go('payroll-setup', +o.people || 0) },
            { label: 'Not in a pay group', value: go('payroll-setup', +o.no_group || 0), tone: +o.no_group ? 'warn' : 'ok' },
            { label: 'Open runs', value: go('pay-runs', +o.runs_open || 0) },
            { label: 'Blocking exceptions', value: go('pay-runs', +o.blocking || 0), tone: +o.blocking ? 'warn' : 'ok' }]) +
      card('Before money moves', `<ul class="plain">
        <li>${o.tax_loaded ? pill('Loaded', 'ok') : pill('Pause and confirm', 'warn')} Federal withholding, Social Security and Medicare tables (P-01).</li>
        <li>${o.trs_loaded ? pill('Loaded', 'ok') : pill('Pause and confirm', 'warn')} TRS rates (P-03).</li>
        <li>${o.social_security === 'unknown' ? pill('Not set', 'warn') : pill('Set', 'ok')} Whether the district takes part in Social Security (a CFO setting).</li>
        <li>${o.cutover?.signed_at ? pill('Signed', 'ok') + ' on run ' + esc(o.cutover.run) : pill('Not signed', 'warn')} The cut-over: a parallel run with no differences from the old system.</li>
        <li>${o.demo ? pill('Demo', '') + ' Releases run here on synthetic data only.' : o.release_enabled ? pill('On', 'ok') + ' Real releases are on.' : pill('Off', 'warn') + ' Real releases are off (decision 0003). The chief over Payroll turns them on after the cut-over.'}</li>
        <li>Direct deposit waits for the bank's file layout (V-19): every paycheck is a numbered check. Withholding orders are recorded, not deducted (P-06).</li></ul>`);
    bind('#draft', 'click', draftDialog);
  },

  async 'Pay runs'() {
    const [runs, ex] = await Promise.all([soft(sel('pay_runs', 'id,pay_group,pay_date,kind,status,gross,net,drafted_at', q => q.order('pay_date', { ascending: false })), []),
                                          soft(sel('pay_run_exceptions', 'run,blocking'), [])]);
    main().innerHTML = head('Pay runs', 'Draft, submit, approve, release. Three people at least, and each step is checked on the server.', '<button class="primary" id="draft">Draft a pay run</button>') +
      card('', table(runs, [{ h: 'Run', html: r => `<a href="#/business_office/pay-runs" data-run="${esc(r.id)}">${esc(r.id)}</a>` }, { h: 'Group', k: 'pay_group' },
        { h: 'Pay date', v: r => day(r.pay_date) }, { h: 'Status', html: r => status(r.status) }, { h: 'Gross', num: true, v: r => $(r.gross) }, { h: 'Net', num: true, v: r => $(r.net) },
        { h: 'Blocking', num: true, html: r => { const n = ex.filter(e => e.run === r.id && e.blocking).length; return n ? `<a href="#/business_office/pay-runs" data-run="${esc(r.id)}">${n}</a>` : '0'; } }],
        { empty: 'No pay runs yet.' }));
    bind('#draft', 'click', draftDialog);
    bind('[data-run]', 'click', (e, a) => { e.preventDefault(); openRun(a.dataset.run); });
  },

  async 'Payroll setup'() {
    const [people, groups, codes, ded, P] = await Promise.all([
      soft(sel('payroll_people', 'person,employee_id,pay_group,pay_type,check_amount,checks,hourly_rate,status,trs_eligible,trace'), []),
      soft(sel('pay_groups', 'id,name,frequency,pay_type'), []), soft(sel('earning_codes', 'code,name,federal_taxable,trs_creditable'), []),
      soft(sel('deduction_codes', 'code,name,side,annual_limit,reduces_federal,reduces_trs'), []), soft(peopleNames(), {})]);
    const flag = v => v == null ? pill('Pause and confirm', 'warn') : v ? 'Yes' : 'No';
    main().innerHTML = head('Payroll setup', 'Pay groups, codes and who is paid. A code\'s tax and TRS meaning is set only from P-01 and P-03.',
      '<button class="primary" id="grp">New pay group</button> <button id="ded">New deduction code</button>') +
      card('Who is paid (from HR\'s events)', table(people, [{ h: 'Person', v: p => P[p.person] || p.employee_id }, { h: 'Group', html: p => p.pay_group ? esc(p.pay_group) : `<button class="sm" data-assign="${esc(p.person)}">Assign</button>` },
        { h: 'Pay', v: p => p.pay_type === 'Hourly' ? `${$(p.hourly_rate)} an hour` : p.check_amount ? `${$(p.check_amount)} × ${p.checks}` : '' }, { h: 'TRS member', html: p => flag(p.trs_eligible) },
        { h: 'Status', html: p => status(p.status) }, { h: 'Event', k: 'trace' }], { empty: 'Nothing from HR yet. Payroll fills in as HR hires people and approves pay.' })) +
      card('Pay groups', table(groups, [{ h: 'Id', k: 'id' }, { h: 'Name', k: 'name' }, { h: 'How often', k: 'frequency' }, { h: 'Pay type', k: 'pay_type' }], { search: false })) +
      card('Earnings codes', table(codes, [{ h: 'Code', k: 'code' }, { h: 'Name', k: 'name' }, { h: 'Federally taxable', html: c => flag(c.federal_taxable) }, { h: 'TRS creditable', html: c => flag(c.trs_creditable) }], { search: false })) +
      card('Deduction codes', table(ded, [{ h: 'Code', k: 'code' }, { h: 'Name', k: 'name' }, { h: 'Paid by', k: 'side' }, { h: 'Yearly limit', num: true, v: d => d.annual_limit ? $(d.annual_limit) : '' },
        { h: 'Reduces taxable wages', html: d => flag(d.reduces_federal) }, { h: 'Reduces TRS wages', html: d => flag(d.reduces_trs) }], { search: false, empty: 'None yet. Import them, or add one.' }));
    bind('#grp', 'click', () => formDialog('New pay group', [{ name: 'id', label: 'Id', required: true, help: 'Capitals, e.g. MONTHLY' }, { name: 'name', label: 'Name', required: true },
      { name: 'frequency', label: 'How often', type: 'select', options: ['monthly', 'semimonthly', 'biweekly', 'weekly'].map(v => ({ value: v, label: v })) },
      { name: 'pay_type', label: 'Pay type', type: 'select', options: ['Salaried', 'Hourly'].map(v => ({ value: v, label: v })) }], 'Save',
      f => act('save_pay_group', { p_id: f.id, p_name: f.name, p_frequency: f.frequency, p_pay_type: f.pay_type }, 'Saved')));
    bind('#ded', 'click', () => formDialog('New deduction code', [{ name: 'code', label: 'Code', required: true }, { name: 'name', label: 'Name', required: true },
      { name: 'side', label: 'Paid by', type: 'select', options: [{ value: 'employee', label: 'The employee' }, { value: 'employer', label: 'The district' }] },
      { name: 'limit', label: 'Yearly limit (optional)', type: 'number' }, { name: 'payee', label: 'Paid to (vendor number, optional)' }], 'Save',
      f => act('save_deduction_code', { p_code: f.code, p_name: f.name, p_side: f.side, p_annual_limit: f.limit ? +f.limit : null, p_payee_key: f.payee || null }, 'Saved'),
      'Whether it reduces taxable or TRS wages is left unset until P-01 and P-03 are supplied.'));
    bind('[data-assign]', 'click', (e, b) => formDialog('Assign a pay group', [{ name: 'g', label: 'Pay group', type: 'select', options: groups.map(g => ({ value: g.id, label: g.name })) }], 'Assign',
      f => act('assign_pay_group', { p_person: b.dataset.assign, p_group: f.g }, 'Assigned')));
  },
};

async function draftDialog() {
  const groups = await soft(sel('pay_groups', 'id,name'), []);
  formDialog('Draft a pay run', [{ name: 'g', label: 'Pay group', type: 'select', options: groups.map(g => ({ value: g.id, label: g.name })) },
    { name: 'd', label: 'Pay date', type: 'date', required: true }], 'Draft',
    async f => { const r = await act('draft_pay_run', { p_group: f.g, p_pay_date: f.d }, x => `${x.id}: ${x.blocking} blocking of ${x.exceptions} exceptions`); if (r?.allowed) openRun(r.id); });
}

export default pages;
