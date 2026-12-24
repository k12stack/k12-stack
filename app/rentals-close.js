// Closing out a rental after the event, and the deposit's way back through Finance (0373). Loaded when its list or
// Receivables is opened. Rentals closes out and proposes; a second person in Accounts Payable decides; nothing here pays.
import { esc, money, day, act, rpc, bind, pill, status, table, card, formDialog, stackOn, problem } from './ui.js';
import { partFailed } from './parts.js';

const strip = s => String(s || '').replace(' (demo)', '').replace(' (synthetic)', '');
const REFUND = { Waiting: ['Waiting for Finance', 'warn'], Approved: ['Finance approved', 'ok'], 'Sent back': ['Finance sent it back', 'bad'], Paid: ['Paid back', 'ok'] };
const refund = r => REFUND[r.refund_status] ? pill(...REFUND[r.refund_status]) : '';
export const outcome = s => +s.back > 0 ? `${money(s.back, true)} back` : +s.owed > 0 ? `${money(s.owed, true)} owed` : 'Even';

// The two lists on Requests: events that are over and wait, and the ones that are done
export async function closeouts(which) {
  let L; try { L = await rpc('rental_closeouts'); } catch (e) { L = { reason: e.message, failed: e }; }
  if (!L?.allowed) return { html: L?.failed ? problem(L.failed) : `<div class="empty">${esc(L?.reason || 'Nothing to show.')}</div>`, wire() {} };
  const rows = which === 'Closed out' ? L.closed : L.waiting;
  const event = { h: 'Event', html: r => `<b>${esc(r.event)}</b><div class="small muted">${esc(strip(r.org_name))} · ${esc(r.id)}</div>` }, where = { h: 'Venue', v: r => `${r.venue_name}, ${strip(r.campus)}` },
    at = { h: 'When', v: r => r.slot?.when || '' };
  const html = which === 'Closed out'
    ? table(rows, [event, where, at, { h: 'Left', v: r => r.condition || '' }, { h: 'Final amount', num: true, v: r => money(r.sum.final_amount, true) }, { h: 'Paid', num: true, v: r => money(r.sum.paid, true) },
        { h: 'Comes to', v: r => outcome(r.sum) }, { h: 'Deposit', html: refund }, { h: 'Closed', v: r => [r.closed_words, r.closed_by].filter(Boolean).join(', ') }], { empty: 'No event has been closed out yet.' })
    : table(rows, [event, where, at, { h: 'Fees', num: true, v: r => money(r.sum.fees, true) }, { h: 'Deposit', num: true, v: r => money(r.sum.deposit, true) }, { h: 'Paid', num: true, v: r => money(r.sum.paid, true) },
        { h: '', html: r => refund(r) + (L.can_close ? ` <button class="primary sm" data-close="${esc(r.id)}" aria-label="Close out ${esc(r.event)}">Close out</button>` : '') }], { empty: 'Every past event is closed out.' });
  return { html, wire: () => bind('[data-close]', 'click', (e, b) => closeForm(rows.find(r => r.id === b.dataset.close), L.conditions)) };
}

function closeForm(r, conditions) {
  formDialog(`Close out: ${r.event}`, [
    { name: 'c', label: 'How the space was left', type: 'select', options: conditions }, { name: 'h', label: 'Hours past the booking', type: 'number', step: '0.25', min: 0, max: 24, value: '0', help: `${money(r.sum.extra_hour_rate, true)} an hour: this booking’s own rate and the custodian.` },
    { name: 'd', label: 'Damage ($)', type: 'number', step: '0.01', min: 0, value: '0' }, { name: 'n', label: 'What you found', type: 'textarea', full: true, help: 'Needed when there is damage. The renter reads it.' }], 'Close it out',
    f => act('close_out_rental', { p_id: r.id, p_condition: f.c, p_damage: +f.d || 0, p_extra_hours: +f.h || 0, p_note: f.n || null },
      x => +x.back > 0 ? `Closed out. ${money(x.back, true)} back to the renter ${stackOn('business_office') ? 'waits for Finance' : 'is on Work for another program, for your finance office to pay'}.` : +x.owed > 0 ? `Closed out. ${money(x.owed, true)} is still owed.` : 'Closed out. Nothing is owed either way.'),
    `Fees ${money(r.sum.fees, true)}, deposit ${money(r.sum.deposit, true)}, paid ${money(r.sum.paid, true)}. Closing out proposes what goes back. ${stackOn('business_office') ? 'Someone in Accounts Payable approves it' : 'Your finance office pays it'}, and nothing is paid from here.`);
}

// Finance's side, on Receivables
export async function refundCard(el) {
  if (!el) return;
  let L; try { L = await rpc('rental_refund_list'); } catch (e) { return partFailed(el, e, () => refundCard(el), 'Rental deposits'); }
  if (!L?.allowed || !L.rows?.length) return;
  el.innerHTML = card('Rental deposits', table(L.rows, [{ h: 'Renter', html: f => `<b>${esc(strip(f.customer))}</b><div class="small muted">${esc(f.description)} · ${esc(f.reservation)}</div>` },
    { h: 'What', v: f => f.kind === 'Return' ? 'Deposit back to the renter' : 'Credit: a deposit billed and never paid' }, { h: 'Amount', num: true, v: f => money(f.amount, true) },
    { h: 'Proposed by', v: f => [f.proposed_by, day(f.proposed_at)].filter(Boolean).join(', ') },
    { h: 'Status', html: f => status(f.status) + (f.decided_by ? `<div class="small muted">${esc(f.decided_by)}, ${esc(day(f.decided_at))}</div>` : '') + (f.note ? `<div class="small muted">${esc(f.note)}</div>` : '') + (f.paid_ref ? `<div class="small muted">${esc(f.paid_how)} ${esc(f.paid_ref)}</div>` : '') },
    { h: '', html: f => f.can_decide ? `<button class="primary sm" data-rfok="${esc(f.id)}" aria-label="Approve ${esc(f.reservation)}">Approve</button> <button class="ghost sm" data-rfno="${esc(f.id)}" aria-label="Send back ${esc(f.reservation)}">Send back</button>`
        : f.can_pay ? `<button class="ghost sm" data-rfpay="${esc(f.id)}" aria-label="Record the payment for ${esc(f.reservation)}">Record the payment</button>` : f.status === 'Waiting' ? '<span class="small muted">Someone else decides</span>' : '' }], { search: false }));
  const of = id => L.rows.find(f => f.id === id);
  bind('[data-rfok]', 'click', (e, b) => { const f = of(b.dataset.rfok);
    formDialog(`Approve ${f.id}`, [], 'Approve', () => act('decide_rental_refund', { p_id: f.id, p_approve: true }, f.kind === 'Return' ? 'Approved. It can be paid now.' : 'Approved. The bill is lower by that much.'),
      f.kind === 'Return' ? `Posts ${esc(money(f.amount, true))} back out of rental revenue for ${esc(strip(f.customer))}. Paying it is a separate step for another person.` : `Takes ${esc(money(f.amount, true))} off what ${esc(strip(f.customer))} owes.`); });
  bind('[data-rfno]', 'click', (e, b) => formDialog(`Send ${b.dataset.rfno} back`, [{ name: 'n', label: 'Why, for Facility Rentals', type: 'textarea', required: true, full: true }], 'Send back',
    f => act('decide_rental_refund', { p_id: b.dataset.rfno, p_approve: false, p_note: f.n }, 'Sent back. Facility Rentals closes it out again.')));
  bind('[data-rfpay]', 'click', (e, b) => formDialog(`Record the payment of ${b.dataset.rfpay}`, [{ name: 'h', label: 'How it was paid', type: 'select', options: ['Check', 'ACH', 'Card (processor)', 'Cash'] },
    { name: 'r', label: 'Check or receipt number', required: true }], 'Record', f => act('pay_rental_refund', { p_id: b.dataset.rfpay, p_how: f.h, p_reference: f.r }, 'Recorded. Facility Rentals is told.'),
    'This records a payment the district already made. It sends no money.'));
}
