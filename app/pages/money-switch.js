// Business and Finance: switching over from the district's current system (Phase 9: MG-01, MG-02, MG-03).
// The guided setup checklist (UX-09) is on the Overview, in money.js. The server decides who may do what.
import '../decide.js';
import { zone } from '../today.js';
import { main, esc, money, day, sel, act, rpc, bind, pill, status, table, kpis, head, card, peopleNames, formDialog, decide } from '../ui.js';
import { SOURCES } from '../sources.js';
import { soft, reason, link } from './money.js';

const month = () => (location.hash.split('?m=')[1] || new Date().toLocaleDateString('en-CA', { timeZone: zone.tz }).slice(0, 7)).slice(0, 7);

const pages = {
  async 'Switching over'() {
    const m = month();
    const [ob, carried, inv, diff, plans, steps, P] = await Promise.all([
      soft(rpc('opening_balance_status'), []), soft(sel('carried_over', '*', q => q.order('imported_at', { ascending: false })), []),
      soft(sel('invoices', 'id,invoice_no,amount,status,vendor'), []), soft(rpc('parallel_run_diff', { p_month: `${m}-01` }), []),
      soft(sel('cutover_plans', 'id,cutover_on,status,signed_by,signed_at,sha256', q => q.order('created_at', { ascending: false })), []),
      soft(sel('cutover_steps', '*', q => q.order('n')), []), peopleNames()]);
    const rows = Array.isArray(ob) ? ob : [], d = Array.isArray(diff) ? diff : [];
    const invs = Object.fromEntries((inv || []).map(i => [i.id, i]));
    const onHold = carried.filter(c => c.kind === 'invoice' && !c.confirmed_by && invs[c.ref]?.status === 'On hold');
    const plan = plans.find(p => p.status === 'Open') || plans[0];
    const mine = plan ? steps.filter(s => s.plan === plan.id) : [];
    main().innerHTML = head('Switching over', 'Bring the district\'s open orders, open invoices and opening balances over from its current system, run both side by side, and sign off the switch. Load files on Import with K12 Stack\'s own templates; a template for another system\'s export is added only from a real sample file.') +
      kpis([{ label: 'Funds with an opening balance', value: link('switching-over', rows.length), sub: `${rows.filter(r => r.status === 'Posted').length} posted` },
            { label: 'Orders brought over', value: link('purchase-orders', carried.filter(c => c.kind === 'purchase_order').length) },
            { label: 'Invoices waiting for a second person', value: link('accounts-payable', onHold.length), tone: onHold.length ? 'warn' : '' },
            { label: `Differences, ${m}`, value: link(`switching-over?m=${m}`, d.length), tone: d.length ? 'bad' : 'ok' }]) +
      card('Opening balances', table(rows, [
        { h: 'Fund', html: r => `<b>${esc(r.fund)}</b>` }, { h: 'As of', v: r => day(r.as_of) },
        { h: 'Entry', html: r => link('journal', esc(r.entry)) }, { h: 'Lines', num: true, v: r => r.lines },
        { h: 'Debits', num: true, v: r => money(r.debits, true) }, { h: 'Credits', num: true, v: r => money(r.credits, true) },
        { h: '', html: r => +r.difference ? pill(`Out by ${money(Math.abs(r.difference), true)}`, 'bad') : status(r.status) },
        { h: '', html: r => r.status === 'Draft' ? `<button class="ghost sm" data-post="${esc(r.fund)}">Post</button>` : '' }],
        { search: false, empty: 'None loaded yet. Use the Opening balances template on Import: one line per account, debits and credits. Each fund becomes one entry.' })) +
      card('Carried-over invoices on hold', table(onHold, [
        { h: 'Invoice', html: c => link('accounts-payable', esc(c.ref)) }, { h: 'Old number', k: 'external_no' },
        { h: 'Amount', num: true, v: c => money(invs[c.ref]?.amount, true) }, { h: 'Imported by', v: c => P[c.imported_by] || '' },
        { h: '', html: c => `<button class="ghost sm" data-confirm="${esc(c.ref)}">Confirm</button>` }],
        { search: false, empty: 'Nothing waiting. Carried-over invoices arrive on hold and post nothing: their liability is in the opening balance.' })) +
      card(`Parallel run: ${m}`, `<p class="pad"><input type="month" id="mon" value="${m}" aria-label="Month"></p>` +
        table(d, [{ h: 'Account', html: x => `<b>${esc(x.account_key)}</b> <span class="muted">${esc(x.account_name)}</span>` },
          { h: 'Here', num: true, html: x => link('general-ledger', money(x.ours, true)) }, { h: 'Old system', num: true, v: x => money(x.theirs, true) },
          { h: 'Difference', num: true, v: x => money(x.difference, true) }, { h: 'Budget difference', num: true, v: x => x.budget_difference == null ? '' : money(x.budget_difference, true) },
          { h: 'Entries this month', html: x => (x.entries || []).slice(0, 6).map(e => link('journal', esc(e))).join(', ') || '<span class="muted small">none</span>' }],
          { search: false, empty: 'No differences. Load the old system\'s trial balance for the month with the Old system trial balance template; until then every account with a balance shows here.' })) +
      card('Switch-over checklist', plan ? `<p class="pad">${status(plan.status)} Switching on <b>${day(plan.cutover_on)}</b> (${esc(plan.id)})${plan.sha256 ? ` · <span class="small muted" style="word-break:break-all">Fingerprint ${esc(plan.sha256)}</span>` : ''}</p>` +
          table(mine, [{ h: 'Step', html: s => `<b>${esc(s.step)}</b>${s.note ? `<div class="muted small">${esc(s.note)}</div>` : ''}` }, { h: 'Due', v: s => day(s.due_on) },
            { h: 'Done', html: s => s.done_at ? `${day(s.done_at)} · ${esc(P[s.done_by] || '')}` : (plan.status === 'Open' ? `<button class="ghost sm" data-step="${s.n}">${s.n === 4 ? 'Sign off' : 'Mark done'}</button>` : '') }], { search: false })
        : '<p class="pad muted">No switch planned yet.</p>') +
      (plan?.status === 'Open' ? '' : '<p class="pad"><button class="primary" id="startco">Start a switch-over checklist</button></p>');

    bind('#mon', 'change', (e, el) => { location.hash = `#/business_office/switching-over?m=${el.value}`; });
    bind('#startco', 'click', () => formDialog('Start a switch-over checklist', [{ name: 'on', label: 'Switch-over date', type: 'date', required: true }], 'Start',
      x => act('start_cutover', { p_on: x.on }, 'Checklist started')));
    bind('[data-post]', 'click', (e, b) => { const r = rows.find(x => x.fund === b.dataset.post);
      decide(`Fund ${r.fund}: post the opening balance`, { facts: [['Debits', money(r.debits, true)], ['Credits', money(r.credits, true)], ['As of', day(r.as_of)], ['Loaded by', esc(P[r.saved_by] || '')]],
        rec: +r.difference ? { verdict: 'Do not post', tone: 'bad', summary: `The fund is out by ${money(Math.abs(r.difference), true)}. Posting is refused until every fund balances on its own.` }
          : { verdict: 'Post', tone: 'ok', summary: 'The fund balances. Check the totals against the old system\'s trial balance before posting.' },
        basis: [{ kind: 'Built-in control', cite: 'Checked by K12 Stack every time', verified: 'built-in', text: 'Each fund balances on its own, and the person who loaded it cannot post it.' }, SOURCES.ownwork],
        options: [{ label: 'Post', primary: true, what: 'Posts the fund\'s opening balance. Its cash becomes the starting book balance in the bank reconciliation.', when: 'the totals match the old system.',
          run: () => act('post_opening_balance', { p_fund: r.fund }, 'Posted') }] }); });
    bind('[data-confirm]', 'click', (e, b) => { const c = onHold.find(x => x.ref === b.dataset.confirm), i = invs[c.ref];
      decide(`${c.ref}: confirm for payment`, { facts: [['Old number', esc(c.external_no)], ['Amount', money(i?.amount, true)], ['Imported by', esc(P[c.imported_by] || '')]],
        rec: { verdict: 'Pause and confirm', tone: 'warn', summary: 'Check it against the old system\'s open payables list. Confirming posts nothing; it lets the invoice be paid.' },
        basis: [SOURCES.ownwork],
        options: [{ label: 'Confirm', primary: true, what: 'Moves it to Ready to pay.', when: 'it is on the old system\'s open payables list and still owed.',
          run: () => act('confirm_carried_invoice', { p_invoice: c.ref }, 'Confirmed') }] }); });
    bind('[data-step]', 'click', (e, b) => { const n = +b.dataset.step;
      if (n === 1) return reason('Freeze entry in the old system', 'How entry was frozen, and from when', why => act('complete_cutover_step', { p_plan: plan.id, p_n: 1, p_note: why }, 'Done'));
      if (n < 4) return act('complete_cutover_step', { p_plan: plan.id, p_n: n }, 'Done');
      decide(`${plan.id}: sign off the switch-over`, { facts: mine.filter(s => s.n < 4).map(s => [s.step, s.done_at ? `Done ${day(s.done_at)}` : 'Not done']),
        rec: mine.some(s => s.n < 4 && !s.done_at) ? { verdict: 'Not ready', tone: 'bad', summary: 'Freeze, final import and tie-out all have to be done first.' }
          : { verdict: 'Sign off', tone: 'ok', summary: 'Every step is done. Signing archives the checklist as a sealed document.' },
        basis: [{ kind: 'Built-in control', cite: 'Checked by K12 Stack every time', verified: 'built-in', text: 'Only the chief over finance signs off the switch.' }],
        options: [{ label: 'Sign off', primary: true, what: 'Files the checklist and seals it, so nobody can change it. The district now works in this system.', when: 'the parallel run shows no differences.',
          run: () => act('sign_cutover', { p_plan: plan.id }, 'Signed off') }] }); });
  },
};
export default pages;
