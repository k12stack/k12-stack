// Full Social Security, tax ID and bank numbers (0606): the forms that put one in, check it and verify it, and the files made
// from them (0607, 0608). A number typed here goes to the server once. No answer brings one back, so none is ever drawn.
import { $, sb, plainError, esc, rpc, table, pill, day, toast, formDialog, openDialog, closeDialog, redraw, money, num } from './ui.js';
import { part, partFailed } from './parts.js';
import { withCode } from './mfa.js';

const NAME = { tax: { person: 'Social Security number', vendor: 'Tax ID' }, bank: { person: 'Bank account', vendor: 'Bank account' }, facts: { person: 'Legal name and address', vendor: 'Address for a 1099' } };
export const MADE_UP = 'This is a practice district. It takes made-up numbers only: a Social Security number that starts with 666, an EIN that starts with 00, a routing number like 990000013.';
const STATES = 'AL AK AZ AR CA CO CT DE DC FL GA HI ID IL IN IA KS KY LA ME MD MA MI MN MS MO MT NE NV NH NJ NM NY NC ND OH OK OR PA RI SC SD TN TX UT VT VA WA WV WI WY'.split(' ');
const bad = e => { toast(plainError(e), 'bad'); return null; };
/** Run a call that may need a fresh code, then say what happened. */
export async function step(call, ok) { try { const r = await withCode(call); if (ok) toast(typeof ok === 'function' ? ok(r) : ok, 'ok'); return r; } catch (e) { return bad(e); } }

const fieldsFor = (side, kind, old = {}) => kind === 'tax' ? [
    ...(side === 'vendor' ? [{ name: 'type', label: 'Kind of number', type: 'select', options: [{ value: 'ein', label: 'EIN, for a business' }, { value: 'ssn', label: 'Social Security number' }, { value: 'itin', label: 'ITIN' }] }] : []),
    { name: 'number', label: 'All nine digits', required: true, placeholder: side === 'vendor' ? '00-1234567' : '666-12-3456' },
    ...(side === 'vendor' ? [{ name: 'classification', label: 'Tax classification on the W-9', type: 'select', options: ['Individual or sole proprietor', 'Partnership', 'C corporation', 'S corporation', 'LLC, taxed as a partnership', 'LLC, taxed as a corporation', 'Exempt or government'] }] : [])]
  : kind === 'bank' ? [{ name: 'bank_name', label: 'Bank', required: true }, { name: 'account_type', label: 'Account type', type: 'select', options: [{ value: 'checking', label: 'Checking' }, { value: 'savings', label: 'Savings' }] },
    { name: 'routing', label: 'Routing number', required: true, placeholder: '990000013', help: 'The nine digits at the bottom left of a check.' }, { name: 'account', label: 'Account number', required: true },
    ...(side === 'person' ? [{ name: 'effective', label: 'Use it from', type: 'date' }] : [{ name: 'note', label: 'Where the change came from', full: true }])]
  : [...(side === 'vendor' ? [{ name: 'business', label: 'Business name, if the number is an EIN', full: true }] : []), { name: 'first', label: 'First name', required: side === 'person', value: old.first }, { name: 'middle', label: 'Middle name' }, { name: 'last', label: 'Last name', required: side === 'person', value: old.last }, { name: 'suffix', label: 'Suffix, like Jr' },
    { name: 'street', label: 'Street address', required: true, full: true }, { name: 'street2', label: 'Apartment or suite' }, { name: 'city', label: 'City', required: true }, { name: 'state', label: 'State', type: 'select', options: STATES, value: 'TX' }, { name: 'zip', label: 'ZIP code', required: true },
    ...(side === 'person' ? [{ name: 'born', label: 'Birth date', type: 'date', help: 'TRS asks for it.' }, { name: 'sex', label: 'M or F, as TRS has it', type: 'select', options: [{ value: '', label: 'Not in TRS' }, { value: 'F', label: 'F' }, { value: 'M', label: 'M' }] }] : [])];
// Never let the browser remember one.
const shy = () => document.querySelectorAll('#dlgform input').forEach(i => { i.autocomplete = 'off'; i.spellcheck = false; if (/number|routing|account/.test(i.name)) i.inputMode = 'numeric'; });

function enter(title, side, kind, mode, save, after) {
  formDialog(title, fieldsFor(side, kind), 'Save', async f => { const r = await step(() => save(f), x => x.next || 'Saved.'); if (r) { closeDialog(); after?.(r); } },
    `${mode === 'made-up' ? `${esc(MADE_UP)} ` : ''}${kind === 'facts' ? 'As it is on the Social Security card or the W-9.' : 'It is sealed when you save. No one can look it up here, only check it by typing it again.'}`);
  shy();
}

/** One person's or vendor's numbers: what is on file, and the steps. */
export async function numbersDialog(side, owner, name) {
  const v = await rpc('numbers_for', { p_side: side, p_owner: owner }).catch(bad); if (!v) return;
  if (v.allowed === false) return toast(v.reason, 'bad');
  const again = () => numbersDialog(side, owner, name), kinds = ['tax', 'bank', 'facts'], of = k => v.numbers.filter(n => n.kind === k), args = { p_side: side, p_owner: owner };
  openDialog(`${name}: numbers for files`, v.stop ? `<div class="notice">${esc(v.stop)}</div>` : `${v.mode === 'made-up' ? `<p class="small muted">${esc(MADE_UP)}</p>` : ''}
    ${table(kinds.flatMap(k => of(k).length ? of(k).map(n => ({ k, n })) : [{ k }]), [{ h: '', html: x => `<b>${esc(NAME[x.k][side])}</b>${x.n?.note ? `<div class="small">${pill('Look', 'warn')} ${esc(x.n.note)}</div>` : ''}` },
      { h: 'On file', html: x => !x.n ? '<span class="muted">Not entered</span>' : x.k === 'facts' ? 'Yes' : `${x.n.bank ? `${esc(x.n.bank)}, ${esc(x.n.account_type)}, ` : ''}ending ${esc(x.n.last4)}${x.n.starts ? `<div class="small muted">Used from ${day(x.n.starts)}</div>` : ''}` },
      { h: 'Status', html: x => !x.n ? '' : x.k === 'facts' ? pill('Saved', 'ok') : pill(x.n.status === 'Entered' ? 'Needs a second person' : x.n.status, x.n.status === 'Verified' ? 'ok' : 'warn') },
      { h: 'Who', html: x => x.n ? `<span class="small">Entered by ${esc(x.n.entered_by || '')}, ${day(x.n.entered_at)}${x.n.verified_at ? `<br>Verified by ${esc(x.n.verified_by || '')}, ${day(x.n.verified_at)}` : ''}</span>` : '' },
      { h: '', html: x => `<button class="ghost sm" data-in="${x.k}">${x.n ? 'Change' : 'Enter'}</button>${x.k !== 'facts' && x.n?.status === 'Entered' && !x.n.mine ? ` <button class="primary sm" data-ok="${x.k}">Verify</button>` : ''}${x.k !== 'facts' && x.n ? ` <button class="ghost sm" data-ck="${x.k}">Check</button>` : ''}` }], { search: false, download: false })}
    <p class="small muted">Whoever entered a number can't verify it. A new one takes over when it is verified, or on its start date if that is later, and the old one is erased then.</p>`);
  const d = $('#dlg'), each = (q, f) => d.querySelectorAll(q).forEach(b => b.addEventListener('click', () => f(b)));
  each('[data-in]', b => enter(`${name}: ${NAME[b.dataset.in][side].toLowerCase()}`, side, b.dataset.in, v.mode, f => rpc('save_number_for', { ...args, p_kind: b.dataset.in, p_data: f }), again));
  const typed = k => fieldsFor(side, k).filter(f => ['number', 'routing', 'account'].includes(f.name)).map(f => ({ ...f, required: false }));
  each('[data-ok]', b => { const k = b.dataset.ok;
    formDialog(`${name}: verify the ${NAME[k][side].toLowerCase()}`, [...typed(k), ...(k === 'bank' ? [{ name: 'how', label: 'Or say how you confirmed it', full: true, placeholder: 'Called the number already in the file and spoke to them' }] : [])], 'Verify',
      async f => { if (await step(() => rpc('verify_number_for', { ...args, p_kind: k, p_data: f, p_how: f.how || null }), 'Verified.')) again(); },
      k === 'bank' ? 'Type it again from the voided check, or call them on a number already on file, never one from the message that asked for the change.' : 'Type it again from the card or the W-9. It has to match.'); shy(); });
  each('[data-ck]', b => { const k = b.dataset.ck; formDialog(`Is this the ${NAME[k][side].toLowerCase()} on file?`, typed(k).map(f => ({ ...f, required: true })), 'Check',
      async f => { const r = await step(() => rpc('check_number', { ...args, p_kind: k, p_data: f })); if (r) { toast(r.matches ? 'Yes, it matches.' : 'No, that is not the number on file.', r.matches ? 'ok' : 'bad'); again(); } },
      'The answer is yes or no. Five that do not match in an hour close this for you.'); shy(); });
}

/** An employee's own, drawn into their pay page. */
export async function myNumbers(host) {
  const { v, e } = await part(rpc('my_numbers')); if (e) return partFailed(host, e, () => myNumbers(host), 'Where my pay goes'); if (!host || !v || v.mode === 'off') return;
  const of = k => (v.numbers || []).find(n => n.kind === k && n.status === 'Entered') || (v.numbers || []).find(n => n.kind === k);
  const say = { bank: n => n ? `${n.bank}, ${n.account_type}, ending ${n.last4}${n.status === 'Entered' ? '. Payroll still has to confirm it with you.' : ''}` : 'Paid by check. Add an account to be paid by deposit.', tax: n => n ? `Ending ${n.last4}${n.status === 'Entered' ? '. Payroll still has to check it against your card.' : ''}` : 'Not entered', facts: n => n ? 'On file' : 'Not entered' };
  host.innerHTML = `<section class="card"><div class="cardhead"><h2>Where my pay goes</h2></div><div class="pad">${v.mode === 'made-up' ? `<p class="small muted">${esc(MADE_UP)}</p>` : ''}<dl class="facts">${['bank', 'tax', 'facts'].map(k =>
    `<div><dt>${esc(NAME[k].person)}</dt><dd>${esc(say[k](of(k)))} <button type="button" class="ghost sm" data-my="${k}">${of(k) ? 'Change' : 'Add'}</button></dd></div>`).join('')}</dl></div></section>`;
  host.querySelectorAll('[data-my]').forEach(b => b.addEventListener('click', () => enter(NAME[b.dataset.my].person, 'person', b.dataset.my, v.mode, f => rpc('save_my_number', { p_kind: b.dataset.my, p_data: f }), () => myNumbers(host))));
}

// ---------------------------------------------------------------- files
function hand(name, text) {
  const url = URL.createObjectURL(new Blob([text], { type: 'text/plain;charset=utf-8' })), a = Object.assign(document.createElement('a'), { href: url, download: name });
  document.body.append(a); a.click(); a.remove(); setTimeout(() => URL.revokeObjectURL(url), 5000);
}
/** Make it; then, if some were left out of it, a file for only them. The whole one again is a separate button and asks why. */
export const bankButtons = (r, k) => !+r.deposits ? '' : !r.made ? `<button class="primary sm" data-${k}="${esc(r.id)}">Make the bank file</button>`
  : `${+r.unsent ? `<button class="primary sm" data-${k}="${esc(r.id)}">Make a file for ${+r.unsent === 1 ? 'the one' : `the ${num(r.unsent)}`} left</button> ` : ''}<button class="ghost sm" data-${k}all="${esc(r.id)}">Make it all again</button>`;
/** The whole file over again: only with a reason, because the bank or agency may have the first one. */
export const makeAgain = (fn, params, what, note = 'It holds everyone, those already sent included. If the bank has the earlier file, uploading this one pays them twice.') =>
  formDialog(`Make ${what} again?`, [{ name: 'why', label: 'Why another is needed', required: true, full: true }], 'Make the whole file again', f => makeFile(fn, { ...params, p_again: f.why }, what), esc(note));
/** Make a file, hand it over, and say what is in it and what is not. If it was made before, ask why another is needed. */
export async function makeFile(fn, params, what) {
  let r;
  // asked straight, because a "no" from here can still say who is missing what
  try { r = await withCode(async () => { const { data: x, error } = await sb.rpc(fn, params); if (error) throw new Error(plainError(error)); return x?.again ? { ...x, allowed: true, stop: x.reason } : x?.allowed === false && x.parts ? { ...x, allowed: true, pick: true } : x?.left_out && x.allowed === false ? { ...x, allowed: true, none: x.reason } : x; }); } catch (e) { return bad(e); }
  if (r.pick) return r;
  if (r.stop) return makeAgain(fn, r.part ? { ...params, p_part: r.part } : params, what, r.stop);
  const left = r.left_out || [];
  if (r.text) hand(r.name, r.text);
  openDialog(r.none ? 'No file was made' : `${what} is ready`, `${r.none ? `<p>${esc(r.none)}</p>` : `<p>${pill('Downloaded', 'ok')} <b>${esc(r.name)}</b>, ${num(r.lines)} ${+r.lines === 1 ? 'record' : 'records'}${r.total != null ? `, ${money(r.total, true)}` : ''}.</p>
      ${r.note ? `<p>${esc(r.note)}</p>` : ''}<p class="small muted">It holds full numbers. Upload it, then delete it from this computer. K12 Stack keeps only its totals.</p>`}
    ${left.length ? `<h3 class="dh">${pill(`${num(left.length)} left out`, 'warn')}</h3>${table(left, [{ h: 'Name', k: 'name' }, ...(left.some(x => x.amount != null) ? [{ h: 'Amount', num: true, v: x => x.amount == null ? '' : money(x.amount, true) }] : []), { h: 'Why', k: 'why' }, ...(left.some(x => x.returned) ? [{ h: '', html: x => x.returned ? `<button class="ghost sm" data-back="${esc(x.returned)}" data-what="Came back">The money came back</button> <button class="ghost sm" data-back="${esc(x.returned)}" data-what="Never uploaded">The file was never uploaded</button>` : '' }] : [])], { search: left.length > 12, download: false })}` : r.none ? '' : '<p class="small muted">No one was left out.</p>'}`);
  document.querySelectorAll('#dlg [data-back]').forEach(b => b.addEventListener('click', async () => { if (await step(() => rpc('say_deposit_returned', { p_paycheck: b.dataset.back, p_what: b.dataset.what }), 'Noted. They can go in a file now.')) makeFile(fn, params, what); }));
  if (!r.none) await redraw();
  return r;
}

const F = [['legal_name', 'Legal name', 1], ['ein', 'EIN', 1], ['street', 'Street address', 1], ['street2', 'Suite'], ['city', 'City', 1], ['state', 'State', 1], ['zip', 'ZIP code', 1], ['contact_name', 'Who agencies can call', 1], ['contact_phone', 'Their phone', 1], ['contact_email', 'Their email', 1],
  ['bank_name', 'Bank that sends the money'], ['bank_routing', 'Its routing number'], ['bank_origin', 'Origin ID the bank gave you', 0, 'Left empty, it is a 1 and the EIN.'], ['bank_company_id', 'Company ID the bank gave you', 0, 'Left empty, it is a 1 and the EIN.'], ['bank_company', 'Name people see on their bank statement', 0, 'Up to 16 letters.'], ['ssa_user_id', 'Social Security BSO User ID'], ['trs_number', 'TRS employer number']];
/** The district's own details: the chief over Finance or Payroll changes them, everyone else in the office reads them. */
export function filingDialog(x = {}, mode) {
  formDialog('The district\'s details for files', F.map(([name, label, req, help]) => ({ name, label, required: !!req, help, value: x?.[name] ?? '' })), 'Save', async f => { if (await step(() => rpc('save_district_filing', { p: f }), 'Saved.')) { closeDialog(); await redraw(); } },
    mode === 'made-up' ? 'Practice district: use an EIN that starts with 00 and a routing number like 990000013.' : 'Copy them from the district\'s own papers and the bank\'s set-up letter.');
}
export const filingFacts = x => x ? `<dl class="facts">${F.filter(([k]) => x[k]).map(([k, l]) => `<div><dt>${esc(l)}</dt><dd>${esc(x[k])}</dd></div>`).join('')}</dl>` : '<p class="muted">Not set yet.</p>';
