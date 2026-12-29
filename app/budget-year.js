// Next year's budget (0840): a line with everything that happened to it (where it started, the ask, finance's recommendation, the
// decision), and positions going into the lines after the person has seen what would change. Loaded by money.js when it is opened.
import { $, esc, money, num, day, pill, table, card, bind, act, rpc, toast, formDialog, openDialog, closeDialog } from './ui.js';

/** An ask nobody has decided since it was made. */
export const waiting = l => l.asked != null && (!l.decided_at || l.decided_at < l.requested_at);
const who = (P, id, at) => id ? `<div class="muted small">${esc(P[id] || '')} ${day(at)}</div>` : '';
const cellOf = (n, note, P, id, at) => n == null ? '' : `${money(n, true)}${note ? `<div class="small">${esc(note)}</div>` : ''}${who(P, id, at)}`;

export const linesCard = ({ v, lines, orgs, acct, P, may }) => { const open = v.status === 'Open';
  return card('Lines', table(lines, [
    { h: 'Account', html: l => `<b>${esc(acct(l.account).key || '')}</b> <span class="muted">${esc(acct(l.account).name || '')}</span>${l.includes ? `<div class="muted small">${esc(l.includes)}</div>` : ''}` },
    { h: 'Organization', v: l => orgs.find(o => o.code === l.organization)?.name || l.organization || '' },
    { h: 'Started at', num: true, v: l => l.starting == null ? 'Not kept' : money(l.starting, true) },
    { h: 'Asked for', html: l => cellOf(l.asked, l.justification, P, l.requested_by, l.requested_at) },
    { h: 'Recommended', html: l => cellOf(l.recommended, l.recommend_note, P, l.recommended_by, l.recommended_at) },
    { h: 'Decided', html: l => waiting(l) ? pill('Waiting', 'warn') : cellOf(l.decided, l.decide_note, P, l.decided_by, l.decided_at) },
    { h: 'In the budget', num: true, html: l => `<b>${money(l.amount, true)}</b>` },
    { h: '', html: l => { const k = esc(acct(l.account).key); return !open ? '' : `<button class="ghost sm" data-ask="${k}">Ask</button>${may.prepare ? ` <button class="ghost sm" data-rec="${k}">Recommend</button>` : ''}${may.decide && ![l.requested_by, l.recommended_by].includes(may.me) ? ` <button class="ghost sm" data-dec="${k}">Decide</button>` : ''}`; } }],
    { empty: 'No lines you can see. A campus or department sees only its own organization\'s lines.' }) +
    '<p class="muted small pad">An ask or a recommendation does not change the budget. The decision does, and nobody decides a line they asked for or recommended.</p>' +
    (open && may.decide && lines.some(l => waiting(l) && l.recommended != null) ? '<p class="pad"><button class="ghost sm" id="decall">Decide every waiting line as recommended</button></p>' : '')); };

export const positionSteps = (p, may) => p.status === 'Vacant' && p.rate_source !== 'approved pay rate' ? `<button class="ghost sm" data-est="${esc(p.position)}">Estimate</button>`
  : p.status === 'Proposed' && may.decide && p.updated_by !== may.me && !p.decided ? `<button class="ghost sm" data-posok="${esc(p.position)}">Approve it</button> <button class="ghost sm" data-posno="${esc(p.position)}">Not approved</button>`
  : p.status === 'Proposed' && may.prepare ? `<button class="ghost sm" data-posdone="${esc(p.position)}">Human Resources has it now</button>` : '';
export const runLine = (run, P) => run ? `<p class="small pad">Positions went into this version on ${day(run.done_at)}${P[run.done_by] ? `, by ${esc(P[run.done_by])}` : ''}: ${num(run.people.filled)} filled, ${num(run.people.vacant)} vacant, ${num(run.people.new)} new. Those lines went from ${money(run.before_total, true)} to ${money(run.after_total, true)}.${+run.not_placed ? ` ${money(run.not_placed, true)} has no account yet, so it is not in the budget.` : ''}</p>` : '';

const HOW = [['replace', 'Take the place of what was carried over'], ['beside', 'Add beside what was carried over'], ['leave', 'Leave this line as it is']];
const BASIS = [['flat', 'Flat amounts, from the plans in Human Resources'], ['both', 'Flat amounts, and the district\'s percent'], ['percent', 'The district\'s percent of pay'], ['none', 'No benefits']];
/** The window that shows every line before and after. Tested in app/tests/budget-year.test.mjs. */
export function lookBody(j, accounts) {
  const b = j.benefits, moved = j.rows.filter(r => +r.now !== +r.after), na = j.no_account;
  return `<p><b>${moved.length ? `${moved.length} ${moved.length === 1 ? 'line changes' : 'lines change'}: ${money(j.before, true)} now, ${money(j.after, true)} after.` : 'The budget already matches the positions.'}</b> Nothing moves until you accept.</p>
    ${b && ['flat', 'both'].includes(j.basis) ? `<p class="small">Benefits: ${b.plans.map(p => `${esc(p.name)}, ${num(p.people)} ${p.people === 1 ? 'person' : 'people'} at ${money(p.each, true)} a year`).join('; ')}. ${num(b.guessed)} full-time ${b.guessed === 1 ? 'employee who has' : 'employees who have'} not chosen, and each empty full-time position, ${b.guessed === 1 ? 'is' : 'are'} counted at the average, ${money(b.each, true)}.</p>` : j.basis === 'none' ? '<p class="small">Human Resources has no benefit plans to price and the district\'s percent is not set, so benefits are left out.</p>' : ''}
    ${j.retirement_rate == null ? '<p class="small">Retirement is left out until the district sets its percent in Settings.</p>' : ''}
    ${na?.positions ? `<p class="notice">${num(na.positions)} ${na.positions === 1 ? 'position has' : 'positions have'} no account, so ${money(+na.pay + +na.benefits, true)} is not in these lines. Set the account in Human Resources.</p>` : ''}
    ${na && +na.benefits && !na.positions ? `<p class="notice">${money(na.benefits, true)} of benefits and retirement has no benefit account beside the pay. Name one below.</p>` : ''}
    ${j.new_waiting ? `<p class="small">${num(j.new_waiting)} proposed ${j.new_waiting === 1 ? 'position waits' : 'positions wait'} for a decision and ${j.new_waiting === 1 ? 'is' : 'are'} not counted.</p>` : ''}
    <div class="grid2"><label>Benefits<select id="pbasis">${BASIS.map(([k, t]) => `<option value="${k}" ${k === j.basis ? 'selected' : ''}>${esc(t)}</option>`).join('')}</select></label>
      <label>Account for benefits that have none<select id="prest"><option value="">None</option>${accounts.map(a => `<option value="${esc(a.key)}" ${a.key === j.rest_account ? 'selected' : ''}>${esc(a.key)} ${esc(a.name)}</option>`).join('')}</select></label></div>` +
    table(j.rows, [{ h: 'Account', html: r => `<b>${esc(r.account)}</b> <span class="muted">${esc(r.name)}</span>${r.note ? `<div class="small">${esc(r.note)}</div>` : ''}` },
      { h: 'Positions', html: r => r.filled + r.vacant + r.new ? `${num(r.filled)} filled, ${num(r.vacant)} vacant, ${num(r.new)} new` : 'Benefits and retirement' },
      { h: 'Now', num: true, v: r => money(r.now, true) }, { h: 'After', num: true, html: r => `<b>${money(r.after, true)}</b>` },
      { h: 'Change', num: true, v: r => +r.after === +r.now ? 'None' : (r.after > r.now ? '+' : '') + money(r.after - r.now, true) },
      { h: 'What to do', html: r => `<select data-how="${esc(r.account)}" aria-label="What to do with ${esc(r.account)}">${HOW.map(([k, t]) => `<option value="${k}" ${k === r.how ? 'selected' : ''}>${esc(t)}</option>`).join('')}</select>` }], { limit: 1000 }) +
    `<div class="formactions"><button type="button" class="ghost" id="pcancel">Cancel</button> <button type="button" class="primary" id="paccept"${j.rows.some(r => r.how !== 'leave') ? '' : ' disabled'}>Put these amounts in the budget</button></div>`;
}
async function look(v, accounts, basis = null, rest = null, how = {}, ask = true) {
  let j; try { j = await rpc('look_at_positions_in_budget', { p_version: v.id, p_basis: basis, p_rest_account: rest, p_how: how, p_ask: ask }); } catch (e) { return toast(e.message, 'bad'); }
  openDialog('What positions would change', lookBody(j, accounts), d => {
    const again = () => look(v, accounts, $('#pbasis').value, $('#prest').value || null, Object.fromEntries([...d.querySelectorAll('[data-how]')].map(s => [s.dataset.how, s.value])), false);
    bind('#pbasis, #prest, [data-how]', 'change', again, d);
    bind('#pcancel', 'click', closeDialog, d);
    bind('#paccept', 'click', () => act('put_positions_in_budget', { p_version: v.id, p_basis: j.basis, p_rest_account: j.rest_account, p_how: Object.fromEntries(j.rows.map(r => [r.account, r.how])), p_mark: j.mark }, x => x.say), d);
  });
}

export function wire({ v, lines, acct, run, accounts }) {
  const of = k => lines.find(x => acct(x.account).key === k);
  bind('[data-ask]', 'click', (e, b) => { const k = b.dataset.ask, l = of(k);
    formDialog(`Ask for ${k}`, [{ name: 'a', label: 'Amount for the year', type: 'number', step: '0.01', min: 0, required: true, value: l?.asked ?? l?.amount },
      { name: 'j', label: 'Why', required: true, full: true, value: l?.justification || '', placeholder: 'What the money is for, so finance and the board can weigh it' }], 'Send the ask',
      d => act('save_budget_request', { p_version: v.id, p_account_key: k, p_amount: +d.a, p_justification: d.j }, 'Sent. The budget changes when it is decided.'), `The line is at ${money(l?.amount || 0, true)} now.`); });
  bind('[data-rec]', 'click', (e, b) => { const k = b.dataset.rec, l = of(k);
    formDialog(`Recommend an amount for ${k}`, [{ name: 'a', label: 'Amount for the year', type: 'number', step: '0.01', min: 0, required: true, value: l.recommended ?? l.asked ?? l.amount }, { name: 'n', label: 'What finance says about it', full: true, value: l.recommend_note || '' }], 'Save',
      d => act('recommend_budget_line', { p_version: v.id, p_account_key: k, p_amount: +d.a, p_note: d.n || null }, 'Saved'), `Started at ${money(l.starting || 0, true)}${l.asked != null ? `, asked for ${money(l.asked, true)}` : ''}.`); });
  bind('[data-dec]', 'click', (e, b) => { const k = b.dataset.dec, l = of(k), o = [['recommended', 'As recommended', l.recommended], ['asked', 'As asked', l.asked], ['starting', 'As it started', l.starting]].filter(x => x[2] != null);
    formDialog(`Decide ${k}`, [{ name: 'w', label: 'Decision', type: 'select', options: [...o.map(([x, t, n]) => ({ value: x, label: `${t}, ${money(n, true)}` })), { value: 'amount', label: 'Another amount' }] }, { name: 'a', label: 'The amount, if it is another one', type: 'number', step: '0.01', min: 0 }, { name: 'n', label: 'A note', full: true }], 'Decide',
      d => act('decide_budget_lines', { p_version: v.id, p_lines: [{ account: k, as: d.w, amount: d.a || null, note: d.n || null }] }, x => x.say), `The line is at ${money(l.amount, true)} now.`); });
  bind('#decall', 'click', () => { const ls = lines.filter(l => waiting(l) && l.recommended != null), sum = f => ls.reduce((t, l) => t + +l[f], 0);
    formDialog('Decide as recommended', [], `Decide ${ls.length} ${ls.length === 1 ? 'line' : 'lines'}`, () => act('decide_budget_lines', { p_version: v.id, p_lines: ls.slice(0, 500).map(l => ({ account: acct(l.account).key, as: 'recommended' })) }, x => x.say),
      `${ls.length === 1 ? 'This line goes' : 'These lines go'} from ${money(sum('amount'), true)} to ${money(sum('recommended'), true)}.`); });
  bind('#putpos', 'click', () => look(v, accounts, run?.basis || null, accounts.find(a => a.id === run?.rest_account)?.key || null));
  bind('#takepos', 'click', () => formDialog('Take the positions out', [], 'Take them out', () => act('take_positions_out_of_budget', { p_version: v.id }, x => x.say), 'Each line goes back to what it would be without them. What was changed by hand stays.'));
  bind('[data-posok]', 'click', (e, b) => act('decide_position_proposal', { p_position: b.dataset.posok, p_ok: true }, 'Approved. It counts the next time positions go into the budget.'));
  bind('[data-posno]', 'click', (e, b) => formDialog('Not approved', [{ name: 'w', label: 'Why', required: true, full: true }], 'Save', d => act('decide_position_proposal', { p_position: b.dataset.posno, p_ok: false, p_why: d.w }, 'Saved')));
  bind('[data-posdone]', 'click', (e, b) => formDialog('Human Resources has this position', [], 'Close the proposal', () => act('close_position_proposal', { p_position: b.dataset.posdone }, 'Closed'), 'Once Human Resources creates the position it counts as a vacancy, so the proposal steps aside and nobody is paid for twice.'));
}
