// Payroll you can check at a glance (0602, 0603): a run beside each person's last check, back pay, pay earned over the summer,
// what was withheld for others, and the figures that must agree. Opened from the Payroll screens, so it loads only then.
import { esc, day, rpc, act, table, pill, formDialog, openDialog, money, num, toast, card, redraw } from './ui.js';
import { partLine } from './parts.js';
import { paged } from './paged.js';
import { fiscalYear, fiscalEnd, zone } from './today.js';

const $ = n => money(n, true), signed = n => +n === 0 ? '' : `${+n > 0 ? '+' : ''}${$(n)}`;
const today = () => new Date().toLocaleDateString('en-CA', { timeZone: zone.tz });
const bad = e => { toast(e.message, 'bad'); return null; };
const on = (root, s, f) => root.querySelectorAll(s).forEach(b => b.addEventListener('click', () => f(b)));
const WHAT = { blocked: ['Blocks', 'bad'], new: ['New', 'warn'], missing: ['Not in this run', 'warn'], gross: ['Pay changed', 'warn'], net: ['Net changed', ''], same: ['Same as last', 'ok'] };
const moves = p => p.what === 'missing' ? `Paid ${$(p.last_net)} on ${day(p.last_date)}, and nothing here.` : p.moves.length ? p.moves.map(m => `${m.name} ${signed(m.change)}`).join(', ') : '';

/** Draws a run's totals into `host` and its people into `list`. `openPerson` shows one person; the caller decides how to come back. */
export async function review(host, list, run, openPerson) {
  let v; try { v = await rpc('pay_run_review', { p_run: run, p_limit: 1 }); } catch (e) { host.innerHTML = e.kind === 'denied' ? `<p class="muted">${esc(e.message)}</p>` : partLine(e); host.querySelector('[data-redo]')?.addEventListener('click', () => review(host, list, run, openPerson)); return null; }
  const c = v.counts;
  host.innerHTML = `<h3 class="dh">This run and the last one${v.prior ? ` (${esc(v.prior.id)}, ${day(v.prior.pay_date)})` : ''}</h3>
    ${table(v.totals, [{ h: 'Total', k: 'name' }, { h: 'This run', num: true, v: t => $(t.now) }, { h: 'Last run', num: true, v: t => v.prior ? $(t.last) : '' }, { h: 'Change', num: true, v: t => v.prior ? signed(t.change) : '' }], { search: false, download: false })}
    ${v.whole_run.length ? `<h3 class="dh">About the whole run</h3><ul class="plain">${v.whole_run.map(e => `<li>${e.blocking ? pill('Blocks', 'bad') : pill('Note')} ${esc(e.message)}</li>`).join('')}</ul>` : ''}`;
  list.innerHTML = '<h3 class="dh">People</h3><div data-prp></div>';
  paged(list.querySelector('[data-prp]'), {
    placeholder: 'Find a person by name or employee number',
    show: [['attention', `Needs a look (${num(v.total)})`], ['blocked', `Blocks (${num(c.blocked)})`], ['new', `New (${num(c.new)})`], ['missing', `Not in this run (${num(c.missing)})`], ['changed', `Changed (${num(c.changed)})`], ['review', `Has a note (${num(c.review)})`], ['all', `Everyone (${num(c.people)})`]]
      .map(([value, label]) => ({ value, label })),
    load: async ({ q, offset, show }) => { const r = await rpc('pay_run_review', { p_run: run, p_show: show, p_q: q || null, p_offset: offset }); return { rows: r.people, total: r.total }; },
    cols: [{ h: 'Person', html: p => `<button type="button" class="ghost sm" data-prperson="${esc(p.person)}">${esc(p.name)}</button><div class="small muted">${esc(p.employee_id || '')}</div>` },
      { h: '', html: p => pill(...WHAT[p.what]) }, { h: 'Gross', num: true, v: p => $(p.gross) }, { h: 'Last gross', num: true, v: p => p.last_gross == null ? '' : $(p.last_gross) },
      { h: 'Net', num: true, v: p => $(p.net) }, { h: 'Why', html: p => `${esc(moves(p))}${p.list.filter(e => e.blocking || p.what === 'same').map(e => `<div class="small">${e.blocking ? pill('Blocks', 'bad') : ''} ${esc(e.message)}</div>`).join('')}` }],
    empty: 'Nobody here. Every other check is the same as last time.',
    ready: box => on(box, '[data-prperson]', b => openPerson(b.dataset.prperson)),
  });
  return v;
}

/** One person's check beside their last one. In a draft, their check can be built again by itself. */
export async function person(run, id, back) {
  const v = await rpc('pay_run_person', { p_run: run, p_person: id }).catch(bad); if (!v) return;
  const KIND = { earning: 'Earned', tax: 'Tax or TRS', deduction: 'Deduction', employer: 'Paid by the district' };
  const sum = (k, f) => v.lines.filter(l => k.includes(l.kind)).reduce((a, l) => a + +l[f], 0), net = f => sum(['earning'], f) - sum(['tax', 'deduction'], f);
  openDialog(`${v.name}, ${v.run}`, `<dl class="facts"><div><dt>Net now</dt><dd><b>${$(net('now'))}</b></dd></div><div><dt>Last check</dt><dd>${v.last ? `${$(v.last.net)} on ${day(v.last.pay_date)} (${esc(v.last.run)})` : 'None yet'}</dd></div></dl>
    ${v.exceptions.length ? `<ul class="plain">${v.exceptions.map(e => `<li>${e.blocking ? pill('Blocks', 'bad') : pill('Note')} ${esc(e.message)}</li>`).join('')}</ul>` : ''}
    ${table(v.lines, [{ h: 'Kind', v: l => KIND[l.kind] }, { h: 'Line', k: 'name' }, { h: 'Hours', num: true, v: l => l.hours == null ? '' : +l.hours }, { h: 'Now', num: true, v: l => $(l.now) }, { h: 'Last', num: true, v: l => $(l.last) },
      { h: 'Change', num: true, v: l => signed(l.change) }, { h: 'Where it came from', html: l => `<span class="small">${esc(l.why || 'Not in this run.')}</span>` }], { search: false, download: false, empty: 'Nothing for this person in this run.' })}
    <p class="formactions"><button type="button" class="ghost" data-back>Back to the run</button>${v.may_rebuild ? ` <button type="button" class="primary" data-again>Build this person again</button>` : ''}</p>
    ${v.may_rebuild ? '<p class="small muted">Use it after HR or Payroll fixes something for this person. Nobody else\'s check is touched.</p>' : ''}`, d => {
    on(d, '[data-back]', back);
    on(d, '[data-again]', async b => { b.disabled = true; const r = await rpc('rebuild_pay_run_person', { p_run: run, p_person: id }).catch(bad); if (r) toast(+r.blocking ? 'Built again. Something still blocks it.' : 'Built again.', 'ok'); person(run, id, back); });
  });
}

/** Back pay: worked out from the rate HR approved and what was paid since it took effect. */
export async function backPay() {
  const v = await rpc('back_pay_owed').catch(bad); if (!v) return;
  const owed = v.people.filter(p => +p.owed > 0), over = v.people.filter(p => +p.owed < 0);
  openDialog('Back pay', `<p class="muted">When HR approves a raise that started earlier, this is the difference on every check already paid. When a rate changes during the year, it is also what the earlier pay earned and never paid. Nobody types an amount.</p>
    ${table(owed, [{ h: '', html: p => v.may_add ? `<input type="checkbox" checked data-bp="${esc(p.person)}" aria-label="${esc(p.name)}">` : '' }, { h: 'Person', k: 'name' }, { h: 'How it was worked out', html: p => `<span class="small">${esc(p.words)}${+p.already ? `, and ${$(p.already)} was already added` : ''}</span>` },
      { h: 'Owed', num: true, v: p => $(p.owed) }], { search: false, download: false, empty: 'Nobody is owed back pay.' })}
    ${over.length ? `<h3 class="dh">Paid too much</h3>${table(over, [{ h: 'Person', k: 'name' }, { h: 'How it was worked out', k: 'words' }, { h: 'Over by', num: true, v: p => $(-p.owed) }], { search: false, download: false })}<p class="small muted">Shown only. Taking pay back is the district's decision.</p>` : ''}
    ${owed.length && v.may_add ? `<p class="formactions"><button type="button" class="primary" data-bpadd>Add back pay to the next check</button></p><p class="small muted">Each one waits for a second person in Payroll, then the next run pays it.</p>` : ''}`, d =>
    on(d, '[data-bpadd]', () => act('add_back_pay', { p_people: [...d.querySelectorAll('[data-bp]:checked')].map(x => x.dataset.bp) }, r => `Back pay added for ${r.added}: ${$(r.total)}. A second person approves it.`)));
}

/** What runs withheld for others, and recording it once it has been sent. */
export async function owedCard() {
  const v = await rpc('payroll_owed').catch(() => null); if (!v) return '';
  return card('What payroll owes to others', table(v.open, [
      { h: '', html: o => v.may_record ? `<input type="checkbox" data-ow="${esc(o.run)}" data-payee="${esc(o.payee)}" aria-label="${esc(`${o.payee}, ${o.run}`)}">` : '' },
      { h: 'Pay to', html: o => `<b>${esc(o.payee)}</b>${+o.amount < 0 ? ` ${pill('Credit', 'warn')}` : ''}<div class="small muted">${o.codes.map(c => `${esc(c.code)} ${$(c.amount)}`).join(', ')}</div>` }, { h: 'Run', html: o => `<a href="#/business_office/pay-runs" data-run="${esc(o.run)}">${esc(o.run)}</a>` },
      { h: 'Pay date', v: o => day(o.pay_date) }, { h: 'Due', html: o => `${o.due ? esc(day(o.due)) : ''}${o.orders?.length ? ` <button type="button" class="ghost sm" data-owlist="${esc(o.run)}|${esc(o.payee)}">What to send with it</button>` : ''}` }, { h: 'Amount', num: true, v: o => $(o.amount) }], { search: false, download: false, empty: 'Nothing is owed. Taxes, TRS and deductions show up here when a run is released.' }) +
    (v.open.some(o => +o.amount < 0) ? '<p class="small muted pad">A credit is money already sent for a check that was voided since. Tick it with the next run for the same payee, and it comes off what you send.</p>' : '') +
    (v.open.length && v.may_record ? '<p class="formactions pad">' + (v.payables ? '<button type="button" class="primary" data-owsend>Send to Accounts Payable</button> ' : '') + `<button type="button" class="${v.payables ? '' : 'primary'}" data-owrec>Record a payment already made</button></p>` : '') +
    (v.paid.length ? `<h3 class="dh pad">Recorded</h3>${table(v.paid, [{ h: 'Payment', html: m => `<b>${esc(m.id)}</b> ${esc(m.payee)}<div class="small muted">${esc(m.runs.join(', '))}</div>` }, { h: 'Paid on', html: m => m.status === 'Sent' ? `${pill('Waiting', 'warn')} <span class="small">due ${esc(day(m.due))}</span>` : esc(day(m.paid_on)) }, { h: 'How', v: m => m.bills ? `Accounts Payable, ${m.bills.join(', ')}` : `${m.method} ${m.reference}` },
      { h: 'Amount', num: true, v: m => $(m.amount) }, { h: 'Entry', k: 'entry' }, { h: 'By', k: 'by' }, { h: '', html: m => m.status === 'Undone' ? `${pill('Undone', 'warn')} <span class="small">${esc(m.undone_reason)}</span>` : v.may_record ? `<button type="button" class="ghost sm" data-owundo="${esc(m.id)}">${m.status === 'Sent' ? 'Take it back' : 'Undo'}</button>` : '' }], { search: false, download: false })}` : '') +
    '<p class="small muted pad">Recording says the money has already gone, like the federal deposit or the TRS payment. It sends nothing. Finance clears it from accounts payable. Sending makes a bill that someone in Finance approves and pays like any other.</p>');
}
export function bindOwed(root) {
  const one = () => { const picked = [...root.querySelectorAll('[data-ow]:checked')], payees = [...new Set(picked.map(x => x.dataset.payee))];
    if (!picked.length) return toast('Tick what to send first.', 'bad'), null; if (payees.length > 1) return toast('One bill goes to one payee. Tick runs for the same payee.', 'bad'), null; return { p_runs: picked.map(x => x.dataset.ow), p_payee: payees[0] }; };
  on(root, '[data-owsend]', async () => { const p = one(); if (!p) return;
    const send = f => rpc('send_owed_to_payables', { ...p, p_vendor_key: f?.v || null }), done = async r => { document.querySelector('#dlg')?.close(); toast(`${r.id}: ${$(r.amount)} sent to Accounts Payable, due ${day(r.due)}. Someone there approves and pays it.`, 'ok'); await redraw(); };
    if (!confirm(`Send ${p.p_payee} for ${p.p_runs.join(', ')} to Accounts Payable as a bill?`)) return;
    try { await done(await send()); } catch (e) { if (!/is not matched to one/.test(e.message)) return bad(e);
      formDialog(`Which vendor is ${p.p_payee}?`, [{ name: 'v', label: 'Vendor number', required: true, help: 'It is on the vendor\'s page in Purchasing.' }], 'Send it', async f => { try { await done(await send(f)); } catch (x) { bad(x); } }, esc(e.message)); } });
  on(root, '[data-owlist]', async b => { const [run, payee] = b.dataset.owlist.split('|'), v = await rpc('payroll_owed').catch(bad), o = v?.open.find(x => x.run === run && x.payee === payee); if (!o) return;
    openDialog(`To send with ${payee}`, `<p>Run ${esc(run)}, withheld ${esc(day(o.pay_date))}, due ${esc(day(o.due))}. The payment has to say who each amount is for.</p>` + table(o.orders, [{ h: 'Case or order', v: x => x.case_no || 'Not entered' }, { h: 'Employee', k: 'person' }, { h: 'Withheld on', v: x => day(x.withheld_on) }, { h: 'Amount', num: true, v: x => $(x.amount) }], { search: false })); });
  on(root, '[data-owrec]', () => {
    const picked = [...root.querySelectorAll('[data-ow]:checked')], payees = [...new Set(picked.map(x => x.dataset.payee))];
    if (!picked.length) return toast('Tick what was paid first.', 'bad');
    if (payees.length > 1) return toast('One payment goes to one payee. Tick runs for the same payee.', 'bad');
    formDialog(`Paid ${payees[0]}`, [{ name: 'on', label: 'Paid on', type: 'date', required: true, value: today() }, { name: 'how', label: 'How', type: 'select', options: ['Electronic', 'Wire', 'Check'] },
      { name: 'ref', label: 'Confirmation or check number', required: true, full: true, help: 'Never an account number.' }], 'Record it',
      f => act('record_payroll_owed', { p_runs: picked.map(x => x.dataset.ow), p_payee: payees[0], p_paid_on: f.on, p_method: f.how, p_reference: f.ref }, r => `${r.id} recorded: ${$(r.amount)}.`), `For ${esc(picked.map(x => x.dataset.ow).join(', '))}. This records money that has already gone.`);
  });
  on(root, '[data-owundo]', b => formDialog(`Undo ${b.dataset.owundo}`, [{ name: 'r', label: 'What was wrong', required: true, full: true }], 'Undo it', f => act('undo_payroll_owed', { p_id: b.dataset.owundo, p_reason: f.r }, 'Undone. It is owed again.'), 'The record stays, and its entry is taken back.'));
}

/** Pay earned by a day and not yet paid, for staff whose contract is paid over more months than it works. */
export async function summerPay(asOf) {
  const d0 = asOf || fiscalEnd(fiscalYear());
  const v = await rpc('summer_pay_owed', { p_as_of: d0 }).catch(bad); if (!v) return;
  openDialog('Pay earned and not yet paid', `<p class="muted">Staff paid over twelve months have worked for checks they get in the summer. At the end of a fiscal year that pay belongs to the year it was earned in.</p>
    <p><label>Worked out for the end of <input type="date" value="${esc(d0)}" data-spd></label></p>
    <dl class="facts"><div><dt>People</dt><dd>${num(v.people)}</dd></div><div><dt>Pay owed</dt><dd>${$(v.pay)}</dd></div><div><dt>District's share, estimated</dt><dd>${$(v.share)}</dd></div></dl>
    ${+v.ahead.people ? `<p class="small muted">${num(v.ahead.people)} have been paid ahead of what they worked, ${$(v.ahead.amount)} in all. They are left out.</p>` : ''}${+v.no_calendar ? `<p>${pill('Check', 'warn')} ${num(v.no_calendar)} on salary have no work calendar here, so they are not counted.</p>` : ''}
    ${table(v.accounts, [{ h: 'Account', html: a => `<b>${esc(a.key || 'No account')}</b> <span class="muted">${esc(a.name || '')}</span>` }, { h: 'People', num: true, k: 'people' }, { h: 'Pay', num: true, v: a => $(a.pay) }, { h: "District's share", num: true, v: a => $(a.share) }], { search: false, download: false, empty: 'Nobody has earned more than they were paid by that day.' })}
    ${v.entries.length ? `<p>${pill('Drafted', 'ok')} ${v.entries.map(e => esc(e.id)).join(', ')}. ${'It is on the Journal screen.'}</p>` : v.may_draft && +v.people ? `<p class="formactions"><button type="button" class="primary" data-spgo>Draft the entry</button></p><p class="small muted">Two drafts: one for that day, and one the next day that takes it back, because the summer checks charge the accounts again. Someone else posts them.</p>` : ''}
    ${v.names ? '<h3 class="dh">Each person</h3><div data-spp></div>' : ''}`, dlg => {
    dlg.querySelector('[data-spd]').addEventListener('change', e => e.target.value && summerPay(e.target.value));
    on(dlg, '[data-spgo]', () => act('draft_summer_pay', { p_as_of: d0 }, r => `${r.id} and ${r.back} drafted. Someone else posts them.`));
    if (v.names) paged(dlg.querySelector('[data-spp]'), { placeholder: 'Find a person', load: async ({ q, offset }) => { const r = await rpc('summer_pay_owed', { p_as_of: d0, p_q: q || null, p_offset: offset }); return { rows: r.staff, total: r.total }; },
      cols: [{ h: 'Person', k: 'name' }, { h: 'Days worked', v: p => `${p.days} of ${p.of_days}` }, { h: 'Contract', num: true, v: p => $(p.contract) }, { h: 'Earned', num: true, v: p => $(p.earned) }, { h: 'Paid', num: true, v: p => $(p.paid) }, { h: 'Owed', num: true, v: p => $(p.owed) }] });
  });
}

/** Payroll, what it owes and the books side by side, then the figures a quarterly return or a W-2 is checked against. */
export async function checkFigures(from, to) {
  const v = await rpc('payroll_check_figures', { p_from: from, p_to: to }).catch(bad); if (!v) return;
  const off = v.ties.filter(t => +t.difference !== 0), year = +String(to).slice(0, 4);
  openDialog(`Check figures, ${day(from)} to ${day(to)}`, `<p>${off.length ? `${pill(`${off.length} do not agree`, 'bad')} Find the difference before filing anything.` : `${pill('Everything agrees', 'ok')} ${num(v.runs)} ${+v.runs === 1 ? 'run' : 'runs'}, ${num(v.people)} people.`}</p>
    ${table(v.ties, [{ h: '', html: t => `<b>${esc(t.name)}</b><div class="small muted">${esc(t.why)}</div>` }, { h: 'Payroll', num: true, v: t => $(t.payroll) }, { h: 'Books or list', num: true, v: t => $(t.books) }, { h: 'Difference', num: true, html: t => +t.difference === 0 ? pill('Agrees', 'ok') : `<b>${$(t.difference)}</b>` }], { search: false, download: false })}
    <h3 class="dh">Federal, for a quarterly return</h3>${table(v.federal, [{ h: 'Tax', k: 'name' }, { h: 'Wages', num: true, v: f => $(f.wage) }, { h: 'Tax', num: true, v: f => $(f.tax) }, { h: 'Wages times the rate', num: true, v: f => f.expected == null ? '' : $(f.expected) }], { search: false, download: false })}
    <h3 class="dh">TRS</h3><dl class="facts">${[['TRS pay', v.trs.wage], ['Member', v.trs.member], ['Member, TRS-Care', v.trs.member_care], ['District', v.trs.employer], ['District, TRS-Care', v.trs.employer_care]].map(([k, n]) => `<div><dt>${k}</dt><dd>${$(n)}</dd></div>`).join('')}</dl>
    <p class="small muted">${esc(v.note)}${v.before ? ' Pay from before K12 Stack is not in these figures.' : ''}</p>
    <h3 class="dh">Each person in ${year}, for the W-2</h3><div data-w2></div>`, d =>
    paged(d.querySelector('[data-w2]'), { placeholder: 'Find a person', load: async ({ q, offset }) => { const r = await rpc('w2_check', { p_year: year, p_q: q || null, p_offset: offset }); return { rows: r.people, total: r.total }; },
      cols: [{ h: 'Person', html: p => `${esc(p.name)}${p.before ? ' <span class="small muted">has pay from before</span>' : ''}` }, { h: 'Wages', num: true, v: p => $(p.wages) }, { h: 'Federal tax', num: true, v: p => $(p.fit) }, { h: 'Social Security wages', num: true, v: p => $(p.ss_wages) },
        { h: 'Social Security', num: true, v: p => $(p.ss) }, { h: 'Medicare wages', num: true, v: p => $(p.med_wages) }, { h: 'Medicare', num: true, v: p => $(p.med) }], empty: 'No released pay this year.' }));
}
