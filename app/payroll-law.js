// What the law does to a check, and the tools Payroll has for it (0860 to 0865): W-4s, withholding orders, what each code does to taxes, the old system's
// register beside our runs, and each employee's own W-2 figures. Opened from Payroll and My HR, so it loads only then. The server holds every rule.
import { main, esc, day, when, rpc, act, table, pill, formDialog, openDialog, money, num, toast, card, head, kpis, bind, redraw, plainError } from './ui.js';
import { paged } from './paged.js';
import { zone } from './today.js';
import { withCode } from './mfa.js';

const $ = n => money(n, true), today = () => new Date().toLocaleDateString('en-CA', { timeZone: zone.tz });
const bad = e => { toast(plainError(e), 'bad'); return null; };
const on = (root, s, f) => root?.querySelectorAll(s).forEach(b => b.addEventListener('click', () => f(b)));
const facts = rows => `<dl class="facts">${rows.filter(([, v]) => v != null && v !== '').map(([k, v]) => `<div><dt>${esc(k)}</dt><dd>${esc(v)}</dd></div>`).join('')}</dl>`;
const o = (value, label = value) => ({ value, label });

// ---------------------------------------------------------------- W-4s
export const STATUS = { single: 'Single', married_separately: 'Married filing separately', married_jointly: 'Married filing jointly', qualifying_surviving_spouse: 'Qualifying surviving spouse', head_of_household: 'Head of household', married: 'Married', married_single_rate: 'Married, withheld at the single rate' };
const HOW = { self: 'Signed by the employee here', paper: 'Typed in from a paper form', irs_letter: 'From an IRS letter', event: 'Sent by HR' };
const yes = v => v === true || v === 'true';
/** A W-4 as rows of what it says. */
export const w4Rows = w => [['Form', w.form_year], ['Filing status', STATUS[w.filing_status]], ['Exempt', w.exempt ? `Yes, through ${day(w.exempt_until)}` : ''], ['Two jobs (Step 2)', yes(w.step2_checkbox) ? 'Yes' : ''],
  ['Children and dependents (Step 3)', +w.step3_amount ? $(w.step3_amount) : ''], ['Other income a year (4a)', +w.step4a_other_income ? $(w.step4a_other_income) : ''], ['Deductions a year (4b)', +w.step4b_deductions ? $(w.step4b_deductions) : ''],
  ['Extra each check (4c)', +w.step4c_extra ? $(w.step4c_extra) : ''], ['Allowances', w.allowances], ['Extra each check', +w.extra_withholding ? $(w.extra_withholding) : ''], ['Signed', w.signed_on ? day(w.signed_on) : ''], ['Used from', day(w.effective)], ['How it came', HOW[w.how]]];

export async function w4Dialog(id, name) {
  const v = await rpc('person_w4', { p_person: id }).catch(bad); if (!v) return;
  const may = !v.stop && !v.mine, put = (how, f) => act('file_w4', { p_person: id, p_form: f, p_signed_name: null, p_how: how }, r => r.note || 'Kept. It is used from the next run built.');
  openDialog(`${name}: W-4`, `${v.stop ? `<div class="notice">${esc(v.stop)}</div>` : ''}
    ${v.current ? facts(w4Rows(v.current)) : '<p>No W-4 on file. Federal income tax is withheld as Single with no other entries, as the IRS says.</p>'}
    ${v.now?.kind === 'w4_exempt_ended' ? `<p>${pill('Look', 'warn')} ${esc(v.now.note)}</p>` : ''}${v.answers_hidden ? '<p class="small muted">Payroll Managers see the answers on it.</p>' : ''}
    ${v.coming ? `<h3 class="dh">Starts ${day(v.coming.effective)}</h3>${v.answers_hidden ? '' : facts(w4Rows(v.coming))}` : ''}
    ${(v.earlier || []).length ? `<h3 class="dh">Earlier ones</h3>${table(v.earlier, [{ h: 'Form', k: 'form_year' }, { h: 'Used from', v: w => day(w.effective) }, { h: 'Filing status', v: w => w.exempt ? 'Exempt' : STATUS[w.filing_status] }, { h: 'How it came', v: w => HOW[w.how] }], { search: false, download: false })}` : ''}
    ${may ? `<p class="formactions"><button class="primary" data-w4="paper">Enter a paper W-4</button> <button data-w4="old">One from before 2020</button> <button data-w4="irs_letter">An IRS letter</button></p>` : v.mine ? '<p class="small muted">This is yours, so someone else types in a paper one. You can sign your own on your pay page.</p>' : ''}
    <p class="small muted">Employees can sign their own on My papers. Each one is kept, and the newest one in effect is used.</p>`, d => on(d, '[data-w4]', b => form(b.dataset.w4)));
  function form(kind) {
    const y = +today().slice(0, 4), dates = [{ name: 'signed_on', label: kind === 'irs_letter' ? 'Date on the letter' : 'Date they signed it', type: 'date', required: true }, { name: 'effective', label: 'First pay date to use it', type: 'date', value: today() }];
    if (kind === 'old') return formDialog(`${name}: a W-4 from before 2020`, [{ name: 'form_year', label: 'Year on the form', type: 'number', required: true, value: 2019 }, { name: 'filing_status', label: 'Marked', type: 'select', options: ['single', 'married', 'married_single_rate'].map(k => o(k, STATUS[k])) },
      { name: 'allowances', label: 'Allowances, line 5', type: 'number', min: 0, value: 0 }, { name: 'extra_withholding', label: 'Extra each check, line 6', type: 'number', step: '0.01', min: 0 }, ...dates], 'Keep it', f => put('paper', f), 'Only if it is still the one in use. No one has to replace an old form.');
    formDialog(`${name}: ${kind === 'paper' ? 'a paper W-4' : 'an IRS letter'}`, [{ name: 'form_year', label: kind === 'paper' ? 'Year on the form' : 'Year', type: 'number', required: true, value: y }, { name: 'filing_status', label: 'Filing status, Step 1(c)', type: 'select', options: ['single', 'married_separately', 'married_jointly', 'qualifying_surviving_spouse', 'head_of_household'].map(k => o(k, STATUS[k])) },
      { name: 'step2_checkbox', label: 'Box in Step 2(c)', type: 'select', options: [o('false', 'Not checked'), o('true', 'Checked')] }, { name: 'step3_amount', label: 'Step 3, total', type: 'number', step: '0.01', min: 0 },
      { name: 'step4a_other_income', label: 'Step 4(a), other income', type: 'number', step: '0.01', min: 0 }, { name: 'step4b_deductions', label: 'Step 4(b), deductions', type: 'number', step: '0.01', min: 0 }, { name: 'step4c_extra', label: 'Step 4(c), extra each check', type: 'number', step: '0.01', min: 0 },
      ...(kind === 'paper' ? [{ name: 'exempt', label: 'Claims to be exempt', type: 'select', options: [o('false', 'No'), o('true', 'Yes, and Steps 2 to 4 are empty')], help: 'It lasts one year. A new form is due by February 15.' }] : []), ...dates], 'Keep it',
      f => put(kind, Object.fromEntries(Object.entries(f).filter(([, x]) => x !== ''))),
      kind === 'paper' ? 'Copy it as written. Leave out the Social Security number: it has its own locked place. A form that was changed or not signed can\'t be used, so ask for a new one.' : 'The letter says what to use. After this, a form from the employee that lowers the tax is not used.');
  }
}

// ---------------------------------------------------------------- withholding orders
export const ORDER = { support: 'Child or medical support', bankruptcy: 'Bankruptcy', levy: 'Tax levy', student_loan: 'Student loan', other: 'Another court order or debt' };
const each = r => r.kind === 'levy' ? 'Everything over what the IRS says to leave' : r.kind === 'support' ? [[r.amount, 'child support'], [r.medical, 'medical support'], [r.arrears, 'past due']].filter(([n]) => +n).map(([n, w]) => `${$(n)} ${w}`).join(', ')
  : r.amount != null ? $(r.amount) : r.percent != null ? `${+(r.percent * 100).toFixed(2)}%` : 'Up to the limit';
export async function ordersDialog(id, name) {
  const v = await rpc('person_orders', { p_person: id }).catch(bad); if (!v) return;
  const list = v.orders || [], again = () => ordersDialog(id, name);
  openDialog(`${name}: withholding orders`, `${v.stop ? `<div class="notice">${esc(v.stop)}</div>` : ''}
    ${v.may_see ? table(list, [{ h: 'Order', html: r => `<b>${esc(r.name)}</b>${r.case_no ? ` <span class="small muted">${esc(r.case_no)}</span>` : ''}<div class="small">To ${esc(r.payee)}</div>${r.note ? `<div class="small muted">${esc(r.note)}</div>` : ''}` },
      { h: 'Each check', html: r => esc(each(r)) }, { h: 'Taken here', html: r => `${esc($(r.taken))}${+r.balance ? `<div class="small muted">of ${esc($(r.balance))}</div>` : ''}` }, { h: 'From', v: r => day(r.starts) },
      { h: '', html: r => r.ended_on ? `${pill('Ended')} <span class="small">${day(r.ended_on)}. ${esc(r.end_reason || '')}</span>` : v.mine ? '' : `<button class="ghost sm" data-end="${esc(r.id)}">End</button>` }], { search: false, download: false, empty: 'No orders on file.' })
      : `<p>${num(v.open)} in effect. Payroll Managers and the chief over Payroll see them.</p>`}
    ${v.mine ? '' : `<h3 class="dh">Add an order</h3><p class="formactions">${Object.entries(ORDER).map(([k, l]) => `<button data-kind="${k}">${esc(l)}</button>`).join(' ')}</p>`}
    <p class="small muted">An order is taken after taxes and TRS, up to the legal limit, and the check says how the amount was worked out. Support comes before the others. One with a balance ends by itself when it is paid. What is withheld goes on the list of what Payroll owes to others.</p>`, d => {
    on(d, '[data-end]', b => { const r = list.find(x => x.id === b.dataset.end); formDialog(`End ${r.name.toLowerCase()} for ${name}`, [{ name: 'why', label: 'Why it ends', required: true, full: true, placeholder: 'The court\'s letter of the 3rd ends it' }], 'End it',
      async f => { const x = await rpc('end_withholding_order', { p_id: r.id, p_reason: f.why }).catch(bad); if (x) { toast(x.note, 'ok'); again(); } }, 'No run built from now on takes it. It stays on file.'); });
    on(d, '[data-kind]', b => add(b.dataset.kind));
  });
  function add(k) {
    const n = (name_, label, more = {}) => ({ name: name_, label, type: 'number', step: '0.01', min: 0, ...more });
    const amounts = { support: [n('amount', 'Child support each check'), n('medical', 'Medical support each check'), n('arrears', 'Past due, each check')],
      levy: [{ name: 'levy_status', label: 'Filing status they stated', type: 'select', options: [o('', 'No statement came'), ...['single', 'married_separately', 'married_jointly', 'head_of_household'].map(x => o(x, STATUS[x]))], help: 'With no statement, the IRS says married filing separately with no dependents.' }, n('levy_dependents', 'Dependents they stated', { step: '1' }), n('levy_extra', 'Extra to leave each check', { help: 'Over 64 or blind, or support ordered before the levy, as the IRS\'s table or notice says.' })],
      student_loan: [n('amount', 'Amount each check'), n('percent', 'Or percent, up to 15', { help: 'Leave both empty to take the most the law allows.' })], bankruptcy: [n('amount', 'Amount each check'), n('percent', 'Or percent')], other: [n('amount', 'Amount each check'), n('percent', 'Or percent')] }[k];
    formDialog(`${ORDER[k]} for ${name}`, [{ name: 'payee', label: 'Paid to, as the order names them', required: true, full: true, placeholder: k === 'support' ? 'Texas Child Support Disbursement Unit' : '' }, { name: 'case_no', label: 'Case or order number', help: 'Never a Social Security number.' }, { name: 'vendor', label: 'Vendor number, if Accounts Payable pays them' },
      ...amounts, ...(k === 'support' ? [] : [n('balance', 'Total owed, if the order names one'), n('taken_before', 'Of that, already taken before')]),
      { name: 'issued_on', label: 'Date on the order', type: 'date' }, { name: 'received_on', label: 'Day the district got it', type: 'date', value: today() }, { name: 'starts', label: 'First pay date', type: 'date', required: true, value: today() }, { name: 'ends', label: 'Last pay date, if it names one', type: 'date' }, { name: 'note', label: 'Note', full: true }], 'Record it',
      async f => { const x = await rpc('save_withholding_order', { p: { ...f, person: id, kind: k, ...(f.percent ? { percent: +f.percent / 100 } : {}) } }).catch(bad); if (x) { toast(x.note, 'ok'); again(); } },
      { support: 'Use the line on the order for how often this person is paid.', other: 'Texas lets very few debts be taken from pay. If the order isn\'t from a court, ask counsel first.', bankruptcy: 'While it runs, levies and other debts are not taken. Support still is.', levy: 'A levy names no amount for each check. It takes everything over what the IRS says to leave.', student_loan: 'At most 15 percent of what is left after taxes and TRS.' }[k]);
  }
}

// ---------------------------------------------------------------- what a code does
const say = (v, y, n) => v == null ? pill('Not answered', 'warn') : esc(v ? y : n);
const ORD = { health: 'Health cover', required: 'Dues or required', no: 'Neither' }, BOX = { D: '12 D, 401(k)', E: '12 E, 403(b)', F: '12 F, 408(k)(6)', G: '12 G, 457(b)', H: '12 H, 501(c)(18)', W: '12 W, health savings', AA: '12 AA, Roth 401(k)', BB: '12 BB, Roth 403(b)', DD: '12 DD, cost of health cover', 10: '10, dependent care' };
const who = c => c.by ? `<div class="small muted">Set by ${esc(c.by)}, ${esc(day(c.at))}${c.checked ? `. Confirmed by ${esc(c.checked)}` : ''}</div>` : '';
export const codeCards = v => { const btn = { h: '', html: c => v.may_set ? `<button class="ghost sm" data-flags="${esc(c.type)}|${esc(c.code)}">What it does</button>` : '' }, fresh = v.starters.length;
  return (fresh ? card('Starter answers for common codes', `<div class="pad"><p>${pill('Draft', 'warn')} Not checked by counsel or a CPA. K12 Stack wrote these from the IRS's and TRS's own pages. Tick the ones that match how the district runs each plan. Accepting them never changes an answer you already gave.</p></div>` + table(v.starters, [
      { h: '', html: s => v.may_set ? `<input type="checkbox" data-starter="${esc(s.code)}" aria-label="${esc(s.name)}">` : '' }, { h: 'Code', html: s => `<b>${esc(s.code)}</b> ${esc(s.name)}<div class="small muted">${esc(s.about)}</div>` },
      { h: 'Income tax', v: s => s.type === 'earning' ? (s.federal ? 'Taxed' : 'Not taxed') : s.federal ? 'Lowers it' : 'No change' }, { h: 'Social Security and Medicare', v: s => s.type === 'earning' ? (s.federal ? 'Taxed' : 'Not taxed') : s.medicare ? 'Lowers it' : 'No change' },
      { h: 'TRS', v: s => s.type === 'earning' ? (s.trs == null ? 'Ask' : s.trs ? 'Counts' : 'Does not count') : s.trs ? 'Lowers it' : 'No change' }], { search: false, download: false }) + (v.may_set ? '<p class="formactions pad"><button class="primary" id="takestart">Accept the ticked ones</button></p>' : '')) : '') +
  card('Earnings codes', table(v.earnings, [{ h: 'Code', k: 'code' }, { h: 'Name', html: c => esc(c.name) + who(c) }, { h: 'Taxed', html: c => say(c.federal, 'Yes', 'No') }, { h: 'Counts for TRS', html: c => say(c.trs, 'Yes', 'No') }, btn], { search: false })) +
  card('Deduction codes', table(v.deductions, [{ h: 'Code', k: 'code' }, { h: 'Name', html: c => `${esc(c.name)}<div class="small muted">Paid by the ${c.side === 'employer' ? 'district' : 'employee'}${c.limit ? `, up to ${esc($(c.limit))} a year` : ''}</div>${who(c)}` },
    { h: 'Lowers income tax', html: c => say(c.federal, 'Yes', 'No') }, { h: 'Lowers Social Security and Medicare', html: c => say(c.medicare, 'Yes', 'No') }, { h: 'Lowers TRS', html: c => say(c.trs, 'Yes', 'No') },
    { h: 'For orders', html: c => c.orders ? esc(ORD[c.orders]) : pill('Not answered', 'warn') }, { h: 'W-2 box', v: c => BOX[c.w2_box] || '' }, btn], { search: false, empty: 'None yet. Import them, add one, or accept some above.' })); };
export function bindCodes(root, v) {
  const by = { name: 'checked_by', label: 'CPA or counsel who confirmed it', required: v.real, full: true, help: v.real ? '' : 'Optional in a practice district.' }, yn = (name, label, val, help) => ({ name, label, type: 'select', value: val == null ? '' : String(val), options: [o('', 'Not answered yet'), o('true', 'Yes'), o('false', 'No')], help });
  on(root, '#takestart', () => { const picked = [...root.querySelectorAll('[data-starter]:checked')].map(x => x.dataset.starter); if (!picked.length) return toast('Tick the ones that match first.', 'bad');
    formDialog(`Accept ${picked.length} starter ${picked.length === 1 ? 'answer' : 'answers'}`, [by], 'Accept', f => act('accept_code_starters', { p_codes: picked, p_checked_by: f.checked_by || null }, r => `${r.accepted} accepted.`), `${esc(picked.join(', '))}. These decide how much tax is withheld and what the W-2 says, and the district is the one that owes it.`); });
  on(root, '[data-flags]', b => { const [type, code] = b.dataset.flags.split('|'), c = (type === 'earning' ? v.earnings : v.deductions).find(x => x.code === code);
    formDialog(`What ${c.name} does`, type === 'earning' ? [yn('federal', 'Taxed: income tax, Social Security and Medicare', c.federal), yn('trs', 'Counts for TRS', c.trs), by]
      : [yn('federal', 'Lowers the pay income tax is on', c.federal), yn('medicare', 'Lowers the pay Social Security and Medicare are on', c.medicare, 'A 403(b) or 457(b) does not. A cafeteria plan does.'), yn('trs', 'Lowers the pay TRS is on', c.trs, 'Health and retirement deductions do not.'),
        { name: 'orders', label: 'When an order is on file, it is', type: 'select', value: c.orders || '', options: [o('', 'Not answered yet'), ...Object.entries(ORD).map(([k, l]) => o(k, l))], help: 'Some deductions come off before the limit on an order is figured.' }, { name: 'w2_box', label: 'Where it goes on the W-2', type: 'select', value: c.w2_box || '', options: [o('', 'Not on the W-2'), ...Object.entries(BOX).map(([k, l]) => o(k, l))] }, by],
      'Save', f => act('set_code_flags', { p: { ...f, type, code } }, r => r.note), 'A code with no answer stops a run that uses it. The IRS and TRS rules behind each answer are for your CPA or counsel to confirm.'); });
}

// ---------------------------------------------------------------- the old system's register beside our runs
export async function compareScreen(run) {
  const v = await rpc('register_compare', { p_run: run || null }), back = '<a class="btn ghost" href="#/business_office/payroll">Back to Payroll</a>', load = '<a class="btn" href="#/business_office/import">Load a register on Import</a>';
  const h = head('Compare with the old system', 'Run payroll here for a pay date the old system already paid, load its register, and see every person and line that differs. Real pay stays off until a run matches and the chief over Payroll signs it.', `${load} ${back}`);
  if (!v.run) return void (main().innerHTML = h + card('No register yet', `<div class="pad"><ol class="plain"><li>Draft a pay run here for a pay date the old system paid.</li><li>On Import, choose Old payroll register and load the old system's lines for that pay date.</li><li>Come back here.</li></ol><p class="small muted">K12 Stack reads its own simple layout: one row for each employee and code. Use the same codes in both places.</p></div>`));
  const same = !+v.lines_differ, r = v.run, L = v.loaded, signed = v.signed?.run === r.id;
  main().innerHTML = h + `<p class="formactions"><label class="small">Run <select id="cmp">${v.runs.map(x => `<option value="${esc(x.id)}" ${x.id === r.id ? 'selected' : ''}>${esc(x.id)}, ${esc(day(x.pay_date))}, ${esc(x.group)}</option>`).join('')}</select></label></p>` +
    kpis([{ label: 'People paid here', value: num(v.paid_here) }, { label: 'People in the register', value: num(L.people) }, { label: 'People who differ', value: num(v.differ), tone: +v.differ ? 'bad' : 'ok' }, { label: 'Lines that differ', value: num(v.lines_differ), tone: same ? 'ok' : 'bad' }]) +
    `<p class="small muted">${num(L.lines)} lines loaded by ${esc(L.by || '')}, ${esc(when(L.at))}.${v.together.length > 1 ? ` The old system paid everyone together, so all of that day's regular runs are compared: ${esc(v.together.join(', '))}.` : ''}</p>` +
    (+L.twice ? `<div class="notice">${num(L.twice)} lines look like they were loaded twice.</div>` : '') +
    card('Each person who differs', '<div class="pad" id="cmprows"></div>') +
    card('Sign it', `<div class="pad">${v.signed ? `<p>${pill('Signed', 'ok')} ${esc(v.signed.by || '')} signed run ${esc(v.signed.run)} on ${esc(day(v.signed.at))}.</p>` : ''}${signed ? '' : !same ? '<p>It can be signed when nothing differs. Fix the cause here or in the old system\'s sheet, build the run again, and look again.</p>' : v.chief ? '<p>Every line matches. Signing says you looked at it and the new system pays people the same.</p><p class="formactions"><button class="primary" id="sign">Sign that it matches</button></p>' : '<p>Every line matches. The chief over Payroll signs it.</p>'}</div>`) +
    card('Real pay', `<div class="pad"><p>${!v.real ? pill('Practice district') : v.enabled ? pill('On', 'ok') : pill('Off', 'warn')} ${esc(v.why_not || (v.enabled ? 'Releasing a run here issues real paychecks.' : 'You can turn it on now.'))}</p>${v.cautions.length ? `<ul class="plain">${v.cautions.map(c => `<li>${pill('Know first', 'warn')} ${esc(c)}</li>`).join('')}</ul>` : ''}
      ${v.real && v.chief && (v.signed || v.enabled) ? `<p class="formactions"><button class="${v.enabled ? '' : 'primary'}" id="real">${v.enabled ? 'Turn real pay off' : 'Turn real pay on'}</button></p>` : ''}</div>`);
  bind('#cmp', 'change', e => compareScreen(e.target.value));
  bind('#sign', 'click', () => formDialog(`Sign run ${r.id}`, [{ name: 'ok', label: 'I looked at this run and every line matches the old system\'s register', type: 'select', required: true, options: [o('', 'Choose'), o('yes', 'Yes, I sign it')] }], 'Sign', f => act('sign_payroll_cutover', { p_run: r.id }, 'Signed.')));
  bind('#real', 'click', () => v.enabled ? act('set_payroll_release', { p_on: false }, 'Real pay is off.') : formDialog('Turn real pay on', [{ name: 'ok', label: 'From now on, releasing a run here issues real paychecks', type: 'select', required: true, options: [o('', 'Choose'), o('yes', 'I understand. Turn it on')] }], 'Turn it on', () => act('set_payroll_release', { p_on: true }, 'Real pay is on.'), v.cautions.map(esc).join(' ')));
  paged(document.querySelector('#cmprows'), { placeholder: 'Find a person', empty: 'Every line matches.', load: async ({ q, offset }) => { const x = await rpc('register_compare', { p_run: r.id, p_q: q || null, p_offset: offset }); return { rows: x.rows, total: x.total }; },
    cols: [{ h: 'Person', html: p => `<b>${esc(p.name || 'Not in K12 Stack')}</b> <span class="small muted">${esc(p.employee_id)}</span>${p.only_ours ? `<div>${pill('Not in the register', 'warn')}</div>` : p.only_theirs ? `<div>${pill('Not paid here', 'warn')}</div>` : ''}` },
      { h: 'What differs', html: p => `<table class="tbl"><thead><tr><th>Line</th><th class="n">Here</th><th class="n">Old system</th><th class="n">Difference</th></tr></thead><tbody>${p.lines.map(l => `<tr><td>${esc(l.name)}${l.name === l.code ? '' : ` <span class="small muted">${esc(l.code)}</span>`}</td><td class="n">${l.ours == null ? 'None' : esc($(l.ours))}</td><td class="n">${l.theirs == null ? 'None' : esc($(l.theirs))}</td><td class="n">${esc($(l.difference))}</td></tr>`).join('')}</tbody></table>` }] });
}

// ---------------------------------------------------------------- W-2 figures
/** On the W-2 tab: give everyone their copy, and print one for someone who has left. */
export async function w2Copies(host, year) {
  const v = await rpc('w2_copies_status', { p_year: +year }).catch(() => null); if (!host || !v) return;
  host.innerHTML = card('Copies for employees', `<div class="pad"><p>${+v.given ? `${pill('Given', 'ok')} ${num(v.given)} ${+v.given === 1 ? 'person has' : 'people have'} their ${esc(String(year))} figures in My HR, last on ${esc(day(v.at))}.${+v.corrected ? ` ${num(v.corrected)} corrected.` : ''}` : `Nobody has their ${esc(String(year))} figures yet.`}</p>
    <p class="formactions"><button ${+v.given ? '' : 'class="primary"'} id="give" ${v.stop ? 'disabled' : ''}>${+v.given ? 'Give corrected copies' : `Give everyone their ${esc(String(year))} figures`}</button></p>
    <p class="small muted">Each person sees and prints their own, with the last four digits only. The form itself still goes to them on paper by the end of January, unless they agreed to get it only on screen. K12 Stack doesn't take that agreement yet.</p></div>` +
    (v.people.length ? table(v.people, [{ h: 'No longer works here', k: 'name' }, { h: '', html: p => `<button class="ghost sm" data-w2p="${esc(p.person)}">Print theirs</button>` }], { search: false, download: false }) : ''));
  const give = async why => { let r; try { r = await withCode(async () => { try { return await rpc('give_w2_copies', { p_year: +year, p_reason: why || null }); } catch (e) { if (/have changed since/.test(e.message)) return { again: e.message }; throw e; } }); } catch (e) { return bad(e); }
    if (r.again) return formDialog('Give corrected copies', [{ name: 'why', label: 'What changed', required: true, full: true }], 'Give them', f => give(f.why), esc(r.again));
    openDialog('Copies given', `<p>${pill('Done', 'ok')} ${num(r.given)} given, ${num(r.corrected)} corrected. Each person was told.</p>${r.left_out.length ? `<h3 class="dh">${num(r.left_out.length)} left out</h3>${table(r.left_out, [{ h: 'Name', k: 'name' }, { h: 'Why', k: 'why' }], { search: false, download: false })}` : ''}`); w2Copies(host, year); };
  on(host, '#give', () => give());
  on(host, '[data-w2p]', b => withCode(() => rpc('w2_paper', { p_person: b.dataset.w2p, p_year: +year })).then(() => openPaper(b.dataset.w2p, year)).catch(bad));
}
const openPaper = async (person, year) => { await (await import('./paper.js')).paperScreen('w2_paper', { p_person: person || null, p_year: +year }, '<button class="ghost" id="ppback">Back</button>'); document.querySelector('#ppback')?.addEventListener('click', () => redraw()); };
/** In My HR: the years I have a copy for. */
export async function myW2(host) {
  const v = await rpc('my_w2s').catch(() => null); if (!host || !v?.years?.length) return;
  host.innerHTML = card('My W-2', table(v.years, [{ h: 'Year', html: y => `<b>${esc(String(y.year))}</b>${y.corrected ? ` ${pill('Corrected', 'warn')}` : ''}` }, { h: 'Ready since', v: y => day(y.given_at) }, { h: '', html: y => `<button class="ghost sm" data-myw2="${esc(String(y.year))}">View or print</button>` }], { search: false, download: false }));
  on(host, '[data-myw2]', b => openPaper(null, b.dataset.myw2));
}
