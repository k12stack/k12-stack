// Business and Finance › Old checks (0370): vendor and payroll checks nobody has cashed, what was done about each, and a
// draft list for unclaimed property. Each office sees its own checks; the server decides. No step here moves money.
import { zone } from '../today.js';
import { main, esc, money, num, day, rpc, act, bind, pill, table, kpis, head, card, formDialog, toRows } from '../ui.js';

const STEPS = ['Called', 'Letter sent', 'Owner answered', 'Could not find the owner', 'It was cashed'];
const TONE = { 'Nothing done yet': 'warn', 'Being followed up': '', Voided: '', Reissued: 'ok' };
const steps = c => (c.steps || []).map(s => `<div class="small">${esc(s.step)}, ${esc(day(s.on))}<span class="muted"> · ${esc(s.by || '')}${s.note ? ` · ${esc(s.note)}` : ''}</span></div>`).join('');

export default {
  async 'Old checks'() {
    const [o, u] = await Promise.all([rpc('old_checks'), rpc('unclaimed_property_draft').catch(() => null)]);
    const may = c => (c.kind === 'Payroll' ? o.can_payroll : o.can_vendor);
    const both = o.sees.vendor && o.sees.payroll;
    const cols = [{ h: 'Check', html: c => `<b>${esc(c.number)}</b>${both ? `<div class="small muted">${esc(c.kind)}</div>` : ''}` }, { h: 'Pay to', k: 'payee' }, { h: 'Written', v: c => day(c.written_on) },
      { h: 'Days', num: true, v: c => num(c.age) }, { h: 'Amount', num: true, v: c => money(c.amount, true) },
      { h: 'What was done', html: c => `${pill(c.state, TONE[c.state] || '')}${steps(c)}${c.why ? `<div class="small">${esc(c.why)}</div>` : ''}${c.reissued_in ? `<div class="small muted">Paid again in ${esc(c.reissued_in)}</div>` : ''}` }];
    main().innerHTML = head('Old checks', 'Checks that have not been seen on a bank statement after the number of days the district sets. Call or write, keep what happened here, and void or pay again where those steps already are.') +
      (o.days == null ? `<p class="pad">${pill('Not set', 'warn')} The finance chief sets how many days make a check old, in Settings. Nothing is listed until then.</p>` : '') +
      kpis([{ label: 'Not cashed', value: toRows(num(o.open.length)), sub: o.days == null ? '' : `older than ${num(o.days)} days` }, { label: 'Together', value: toRows(money(o.open_total, true)) },
        { label: 'Nothing done yet', value: toRows(num(o.open.filter(c => !c.steps.length).length)), tone: o.open.some(c => !c.steps.length) ? 'warn' : '' },
        { label: 'Bank statements loaded through', value: o.statements_through ? esc(day(o.statements_through)) : 'None' }]) +
      card('Not cashed', table(o.open, [...cols, { h: '', html: (c) => may(c) ? `<button class="ghost sm" data-note="${esc(c.kind)}|${esc(c.id)}" aria-label="Record what was done about check ${esc(c.number)}">Record</button>` : '' }],
        { empty: o.days == null ? 'Nothing is listed until the number of days is set.' : 'No old checks.', download: o.sees.vendor && !o.sees.payroll }) +
        `<p class="pad small muted">A vendor check clears when its entry is matched on <a href="#/business_office/bank-reconciliation">Bank reconciliation</a>. A payroll check clears when a bank line carries its number and amount.
          To void a vendor check, or pay it again, use <a href="#/business_office/payment-runs">Payment runs</a>; for a paycheck, <a href="#/business_office/pay-runs">Pay runs</a>.</p>`) +
      card('Voided', table(o.done, cols, { empty: 'None voided.', download: false })) + (u ? draft(u, both) : '');
    bind('[data-note]', 'click', (e, b) => { const [kind, id] = b.dataset.note.split('|'), c = o.open.find(x => x.kind === kind && x.id === id);
      formDialog(`Check ${c.number}, ${c.payee}`, [{ name: 's', label: 'What was done', type: 'select', options: STEPS }, { name: 'd', label: 'When', type: 'date', value: new Date().toLocaleDateString('en-CA', { timeZone: zone.tz }), required: true },
        { name: 'n', label: 'Note', type: 'textarea', full: true, help: 'Needed when the owner answered, or when it was cashed: say which statement shows it.' }], 'Save',
      f => act('note_old_check', { p_kind: kind, p_check: id, p_step: f.s, p_on: f.d, p_note: f.n || null }, 'Recorded'), 'Saying it was cashed takes the check off the list, so someone other than the person who released it does that.'); });
  },
};

const draft = (u, both) => card('Unclaimed property, a draft', `<p class="pad">${pill('UNVERIFIED — LEGAL REVIEW REQUIRED', 'bad')} ${esc(u.note.replace(/^UNVERIFIED — LEGAL REVIEW REQUIRED\. /, ''))}</p>` +
  (u.vendor_months == null && u.payroll_months == null ? '<p class="pad">Empty until the finance chief enters the periods counsel confirmed, in Settings.</p>' :
    table(u.rows, [...(both ? [{ h: 'Kind', k: 'kind' }] : []), { h: 'Owner', k: 'owner' }, { h: 'Check', k: 'number' }, { h: 'Written', v: r => day(r.written_on) }, { h: 'Amount', num: true, v: r => money(r.amount, true) },
      { h: 'Last letter', v: r => r.last_letter ? day(r.last_letter) : 'None recorded' }, { h: 'Answered', v: r => r.answered ? 'Yes' : 'No' }], { empty: 'No check is that old.', download: !u.rows.some(r => r.kind === 'Payroll') })));
