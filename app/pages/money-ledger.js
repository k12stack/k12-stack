// Business and Finance: the ledger, receipts and the bank. Split from money.js so no screen file grows past the size budget (app/tests/budget.test.mjs).
import { $, main, esc, money, num, day, when, sel, act, rpc, bind, toast, pill, status, table, kpis, head, card, records, peopleNames, formDialog, sb, decide, opts, tabs, openDialog, explainBtn, toRows, byException } from '../ui.js';
import { entryPapers } from '../papers.js';
import { SOURCES, fromSetting } from '../sources.js';
import { LOOK, rules, link, soft, reason, exact, CALLS, fy } from './money.js';

let recStmt = null, depShown = null;   // which bank statement, and which deposit, each screen is showing
const YE = { fy: null };   // which fiscal year the Year end screen is showing
const STMT = { fund: null, tab: 'Balance sheet', from: null, to: null };   // what the Financial statements screen is showing

const pages = {
  async 'General ledger'() {
    const last = new Date(new Date().getFullYear(), new Date().getMonth() - 1, 1), lastIso = `${last.getFullYear()}-${String(last.getMonth() + 1).padStart(2, '0')}-01`;
    const [rows, R, periods, chk, P, blockers, closeRule] = await Promise.all([sel('ledger', '*', q => q.order('id', { ascending: false }).limit(300)), records(['account_code']),
      soft(sel('fiscal_periods', '*', q => q.order('month_start', { ascending: false })), null), soft(rpc('period_checklist', { p_month: lastIso }), null), peopleNames(),
      soft(rpc('period_blockers', { p_month: lastIso }), []), soft(sel('settings', 'key,value,basis,label', q => q.eq('key', 'month_close_blockers')), [])]);
    const inWay = Array.isArray(blockers) ? blockers : [];   // BF-08: what the district's own list says must be clear first
    const monthName = d => new Date(d + 'T12:00:00').toLocaleDateString('en-US', { month: 'long', year: 'numeric' });
    const c = chk && chk.month ? chk : null;
    main().innerHTML = head('Budget ledger', `Every encumbrance, liquidation and expense by budget account, posted by events from Purchasing and Accounts payable. Nothing here is typed in by hand. This is the budget side of the books; the double-entry side, with cash and payables, is in ${link('journal', 'Journal')}. Cash is checked against the bank on ${link('bank-reconciliation', 'Bank reconciliation')}.`) +
      (periods ? card('Month-end close', (c ? `<dl class="facts" style="padding:12px 16px 0">${[['Month', monthName(c.month)], ['Status', c.closed ? 'Closed' : 'Open'], ['Draft payment runs', c.draft_runs], ['Budget transfers waiting', c.transfers_waiting],
          ['Invoices still open', c.invoices_open], ['Ready but unpaid', c.ready_unpaid], ['Orders not received', c.pos_not_received], ['Expenses posted', money(c.expense_total, true)],
          ['Journal entries left as drafts', c.journal_drafts ?? '—'], ['Funds out of balance', c.funds_out_of_balance ?? '—'],
          ['Bank accounts not reconciled', c.bank_accounts_unreconciled ?? '—'], ['Payables against approved invoices', c.payables_out_of_tie == null ? '—' : +c.payables_out_of_tie === 0 ? 'Agree' : `Differ by ${money(c.payables_out_of_tie, true)}`],
          ['Encumbrances against open orders', c.encumbrance_out_of_tie == null ? '—' : +c.encumbrance_out_of_tie === 0 ? 'Agree' : `Differ by ${money(c.encumbrance_out_of_tie, true)}`]].map(([k, v]) => `<div><dt>${esc(k)}</dt><dd>${esc(String(v))}</dd></div>`).join('')}</dl>
          ${c.closed ? '' : inWay.length ? `<div class="pad"><p class="small">${pill(`${inWay.length} in the way`, 'bad')} ${esc(monthName(c.month))} cannot close until ${inWay.length === 1 ? 'this is' : 'these are'} clear:</p>
            <ul class="small">${inWay.map(b => `<li>${esc(b.sentence)} ${link(b.link, 'Open')}</li>`).join('')}</ul></div>` : `<p class="small pad">${pill('Nothing in the way', 'ok')} Everything on the district's month-end list is clear.</p>`}
          <p style="padding:0 16px 12px">${c.closed ? '' : `<button class="primary" id="close">Review and close ${esc(monthName(c.month))}</button>`}</p>` : '') +
        table(periods, [{ h: 'Month', v: p => monthName(p.month_start) }, { h: 'Status', html: p => status(p.status) }, { h: 'Closed by', v: p => P[p.closed_by] || '' }, { h: 'When', v: p => when(p.closed_at) }, { h: 'Note', v: p => p.reopen_reason || p.note || '' },
          { h: '', html: p => p.status === 'Closed' ? `<button class="ghost sm" data-reopen="${p.month_start}">Reopen</button>` : '' }], { empty: 'No month has been closed yet.' })) : '') +
      table(rows, [{ h: '#', k: 'id', num: true }, { h: 'When', v: r => when(r.created_at) }, { h: 'Account', v: r => R.$name(r.account) }, { h: 'FY', k: 'fiscal_year' },
        { h: 'Kind', html: r => pill(r.kind, r.kind === 'expense' ? 'ok' : r.kind === 'encumbrance' ? 'warn' : '') }, { h: 'Amount', num: true, v: r => money(r.amount, true) }, { h: 'Source', k: 'source' }]);
    bind('#close', 'click', () => { const waiting = +c.draft_runs > 0 || +c.transfers_waiting > 0, blocked = waiting || inWay.length > 0;
      decide(`Close ${monthName(c.month)}`, {
        facts: [['Draft payment runs', String(c.draft_runs)], ['Budget transfers waiting', String(c.transfers_waiting)], ['Invoices still open', String(c.invoices_open)], ['Ready but unpaid', String(c.ready_unpaid)], ['Orders not received', String(c.pos_not_received)], ['Ledger entries', String(c.ledger_entries)], ['Journal entries left as drafts', String(c.journal_drafts ?? 0)], ['Funds out of balance', String(c.funds_out_of_balance ?? 0)], ['Bank accounts not reconciled', String(c.bank_accounts_unreconciled ?? 0)]],
        rec: blocked ? { verdict: 'Not yet', tone: 'bad', summary: waiting ? 'Release or cancel the draft payment runs and decide the waiting transfers first.' : inWay[0].sentence,
            reasons: [{ ok: +c.draft_runs === 0, text: `${c.draft_runs} draft payment runs.` }, { ok: +c.transfers_waiting === 0, text: `${c.transfers_waiting} budget transfers waiting.` }, ...inWay.map(b => ({ ok: false, text: b.sentence }))] }
          : { verdict: 'Close the month', tone: 'ok', summary: 'Nothing is blocking. What is still open is carried forward and recorded with the close.',
              reasons: [{ ok: true, text: 'No draft payment runs and no transfers waiting.' },
                        { ok: null, text: `${c.invoices_open} open invoices and ${c.pos_not_received} orders not yet received carry into next month.` },
                        { ok: +(c.journal_drafts ?? 0) === 0, text: +(c.journal_drafts ?? 0) === 0 ? 'No journal entries are sitting as drafts in this month.' : `${c.journal_drafts} journal entries are still drafts, so they are not in the trial balance.` },
                        { ok: +(c.funds_out_of_balance ?? 0) === 0, text: +(c.funds_out_of_balance ?? 0) === 0 ? 'Every fund balances.' : `${c.funds_out_of_balance} funds do not balance.` },
                        { ok: null, text: 'Once it is closed, nothing posts into it and the budget ledger will not take a new row. Anything that happens afterwards is dated into the next open month and says so.' }] },
        basis: [fromSetting(closeRule?.[0], 'What must be clear before a month can close') || { kind: 'District procedure', cite: 'Month-end close checklist', verified: 'built-in', text: 'This checklist is K12 Stack\'s starting point. A district replaces it with its own close procedure.' }, SOURCES.ownwork],
        options: blocked ? [] : [{ label: 'Close the month', primary: true, what: 'Records the close, who did it, and what was carried forward. It can be reopened with a reason.', when: 'the numbers above are what you expect.', run: () => act('close_period', { p_month: c.month }, `${monthName(c.month)} closed`) }] }); });
    bind('[data-reopen]', 'click', (e, b) => reason(`Reopen ${monthName(b.dataset.reopen)}`, 'Why it is being reopened', why => act('reopen_period', { p_month: b.dataset.reopen, p_reason: why }, 'Reopened')));
  },

  async Journal() {
    const [entries, lines, accts, chk, ps, rules, P] = await Promise.all([
      soft(sel('journal_entries', '*', q => q.order('id', { ascending: false }).limit(200)), []),
      soft(sel('journal_lines', 'entry,account,fund,debit,credit,memo'), []),
      soft(sel('records', 'id,key,name,data', q => q.eq('kind', 'account_code')), []),
      soft(rpc('trial_balance_check', {}), []),
      soft(rpc('period_status', {}), null),
      soft(sel('posting_rules', 'event,line_no,side,account_rule,active,note', q => q.order('event').order('line_no')), []),
      peopleNames()]);
    const shut = ps && ps.closed ? ps : null;
    const A = Object.fromEntries(accts.map(a => [a.id, a]));
    const byEntry = lines.reduce((m, l) => ((m[l.entry] ??= []).push(l), m), {});
    const sum = (ls, k) => (ls || []).reduce((a, l) => a + +l[k], 0);
    const off = (chk || []).filter(f => +f.difference !== 0);
    const drafts = entries.filter(e => e.status === 'Draft');

    main().innerHTML = head('Journal',
        `Every debit and credit the district has posted. Most of it is posted automatically by the rules below, from an approved invoice or a released payment; nothing is keyed twice. A posted entry is never edited — it is corrected by a reversing entry, and both stay here.`,
        '<button class="primary" id="newje">New entry</button>') +
      kpis([{ label: 'Posted entries', value: toRows(entries.filter(e => e.status === 'Posted').length) },
            { label: 'Drafts waiting to post', value: toRows(drafts.length), tone: drafts.length ? 'warn' : '' },
            { label: 'Funds in balance', value: toRows(`${(chk || []).length - off.length} of ${(chk || []).length}`), tone: off.length ? 'bad' : 'ok' },
            { label: 'Reversed', value: toRows(entries.filter(e => e.status === 'Reversed').length) }]) +
      (shut ? card('This month is closed', `<p style="padding:0 16px">${esc(day(shut.month))} is closed${shut.closed_by_name ? `, by ${esc(shut.closed_by_name)}` : ''}${shut.closed_at ? ` on ${esc(day(shut.closed_at))}` : ''}.
          Nothing new posts into it, and the budget ledger will not take a new row either. Reopen the month on ${link('general-ledger', 'the budget ledger screen')} if something has to go in.</p>
          <p class="muted small" style="padding:0 16px 12px">An invoice or payment that happens while a month is closed is still recorded: it is dated into the earliest open month and says so on its face, because the money moved whatever the calendar says.</p>`) : '') +
      card('Trial balance by fund', table(chk || [], [
        { h: 'Fund', k: 'fund' }, { h: 'Debits', num: true, v: f => money(f.debits, true) },
        { h: 'Credits', num: true, v: f => money(f.credits, true) },
        { h: 'Difference', num: true, html: f => +f.difference === 0 ? pill('In balance', 'ok') : `<b>${money(f.difference, true)}</b>` }],
        { empty: 'Nothing has been posted yet.' }) +
        `<p class="muted small" style="padding:0 16px 12px">Every fund has to balance on its own, not just the ledger as a whole: a fund statement is per fund. Revenue and expenditure are not yet closed to fund balance — that is year-end close.</p>`) +
      table(entries, [
        { h: 'Entry', html: e => `<b>${esc(e.id)}</b>${e.reverses ? ` <span class="muted small">reverses ${esc(e.reverses)}</span>` : ''}${e.reversed_by ? ` <span class="muted small">reversed by ${esc(e.reversed_by)}</span>` : ''}` },
        { h: 'Date', v: e => day(e.entry_date) },
        { h: 'What', html: e => `${esc(e.description)}${e.source ? ` <span class="muted small">${esc(e.source)}</span>` : ''}`
            + (/was already closed/.test(e.description) ? ` ${pill('Redated', 'warn')}` : '')
            + (/Waiting:/.test(e.description) ? ` ${pill('Nowhere open to post', 'bad')}` : '') },
        { h: 'Debits', num: true, v: e => money(sum(byEntry[e.id], 'debit'), true) },
        { h: 'Status', html: e => status(e.status) },
        { h: 'Posted by', v: e => P[e.posted_by] || (e.trace ? 'Automatically' : '') },
        { h: '', html: e => (e.source ? `<button class="ghost sm" data-papers="${esc(e.id)}">Papers</button> ` : '') + (e.status === 'Draft' ? `<button class="ghost sm" data-post="${e.id}">Post</button>`
            : e.status === 'Posted' ? `<button class="ghost sm" data-rev="${e.id}">Reverse</button>` : '') }],
        { empty: 'No entries yet. Approving an invoice posts the first one.' }) +
      card('Entry detail', (entries[0] ? `<p class="muted small" style="padding:8px 16px 0">${esc(entries[0].id)}, the most recent entry.</p>` +
        table(byEntry[entries[0].id] || [], [
          { h: 'Account', html: l => `<b>${esc(A[l.account]?.key || '')}</b> <span class="muted">${esc(A[l.account]?.name || '')}</span>` },
          { h: 'Fund', k: 'fund' },
          { h: 'Debit', num: true, v: l => +l.debit ? money(l.debit, true) : '' },
          { h: 'Credit', num: true, v: l => +l.credit ? money(l.credit, true) : '' },
          { h: 'Memo', k: 'memo' }]) : '<p class="muted" style="padding:12px 16px">Nothing posted yet.</p>')) +
      card('What posts automatically', table(rules, [
        { h: 'When this happens', k: 'event' },
        { h: 'Side', html: r => pill(r.side, r.side === 'debit' ? '' : 'warn') },
        { h: 'Account', v: r => ({ source: 'the account the document is coded to', 'control:ap': 'that fund\'s accounts payable',
                                   'control:cash': 'that fund\'s cash', 'control:accrual': 'that fund\'s accrued expenditures' })[r.account_rule] || r.account_rule },
        { h: '', html: r => r.active ? pill('On', 'ok') : pill('Off') },
        { h: 'Why', v: r => r.note || '' }], { empty: 'No posting rules are set up.' }) +
        `<p class="muted small" style="padding:0 16px 12px">These are rows in a table, not code. Turning one off stops that posting with no change to the system.
          ${esc(SOURCES.fasrgObjects.cite)} for the control object codes; checked ${SOURCES.fasrgObjects.verified}.
          Whether a combination of segments is allowed comes from ${esc(SOURCES.fasrgCombination.cite)}, which has not been checked — ${pill('Pause and confirm', 'warn')}</p>`);

    // BF-08: entries that repeat every month. The system drafts them; someone else posts them, like any other entry.
    const tpls = await soft(sel('journal_templates', '*', q => q.order('name')), []);
    const thisMonth = `${new Date().getFullYear()}-${String(new Date().getMonth() + 1).padStart(2, '0')}-01`;
    main().insertAdjacentHTML('beforeend', card('Recurring entries',
      `<p class="muted small pad">Entries that are the same every month. Drafting writes this month's as drafts; nothing is posted until someone other than the drafter posts each one. The month-end checklist counts any that have not been posted.</p>` +
      table(tpls, [
        { h: 'Entry', html: t => `<b>${esc(t.name)}</b>${t.description ? ` <span class="muted">${esc(t.description)}</span>` : ''}` },
        { h: 'Day of month', num: true, k: 'day_of_month' },
        { h: 'Lines', num: true, v: t => (t.lines || []).length },
        { h: 'Amount', num: true, v: t => money((t.lines || []).reduce((n, l) => n + Number(l.debit || 0), 0), true) },
        { h: 'Status', html: t => t.active ? pill('On', 'ok') : pill('Off') },
        { h: '', html: t => `<button class="ghost sm" data-tpl="${esc(t.id)}" data-on="${t.active ? '' : '1'}">${t.active ? 'Switch off' : 'Switch on'}</button>` }],
        { search: false, empty: 'No recurring entries yet.' }),
      `<span><button class="ghost sm" id="drafttpl">Draft this month's</button> <button class="ghost sm" id="newtpl">New recurring entry</button></span>`));
    bind('#drafttpl', 'click', () => act('draft_recurring_entries', { p_month: thisMonth },
      r => Number(r.drafted) ? `${r.drafted} drafted. Someone else posts ${Number(r.drafted) === 1 ? 'it' : 'them'}.` : 'Nothing to draft: every recurring entry already has one for this month.'));
    bind('[data-tpl]', 'click', (e, b) => act('set_journal_template_active', { p_template: b.dataset.tpl, p_active: !!b.dataset.on }, 'Saved'));
    bind('#newtpl', 'click', () => formDialog('New recurring entry', [
      { name: 'n', label: 'Name', required: true, full: true, placeholder: 'Monthly copier lease' },
      { name: 'w', label: 'What it is for', full: true },
      { name: 'day', label: 'Day of the month', type: 'number', min: 1, max: 31, step: 1, value: 1, required: true },
      { name: 'a1', label: 'Debit this account', type: 'select', options: accts.map(a => ({ value: a.key, label: `${a.key} · ${a.name}` })) },
      { name: 'a2', label: 'Credit this account', type: 'select', options: accts.map(a => ({ value: a.key, label: `${a.key} · ${a.name}` })) },
      { name: 'm', label: 'Amount', type: 'number', step: '0.01', min: 0.01, required: true }],
      'Save',
      d => act('save_journal_template', { p_name: d.n, p_description: d.w, p_day_of_month: +d.day,
                 p_lines: [{ account: d.a1, debit: +d.m }, { account: d.a2, credit: +d.m }] },
               r => r.balanced ? `${d.n} saved.` : `${d.n} saved, but it does not balance yet: ${r.reason_unbalanced}`),
      'Entries with more than two lines can be loaded from a file on Import. In a shorter month, day 31 means the last day.'));

    bind('#newje', 'click', () => formDialog('New journal entry', [
      { name: 'd', label: 'Date', type: 'date', required: true, value: new Date().toISOString().slice(0, 10) },
      { name: 'w', label: 'What it is for', required: true, full: true, placeholder: 'Reclassify legal fees coded to supplies' },
      { name: 'a1', label: 'Debit this account', type: 'select', options: accts.map(a => ({ value: a.key, label: `${a.key} · ${a.name}` })) },
      { name: 'm1', label: 'Amount to debit', type: 'number', step: '0.01', min: 0.01, required: true },
      { name: 'a2', label: 'Credit this account', type: 'select', options: accts.map(a => ({ value: a.key, label: `${a.key} · ${a.name}` })) },
      { name: 'm2', label: 'Amount to credit', type: 'number', step: '0.01', min: 0.01, required: true }],
      'Save draft',
      d => act('create_journal_entry', { p_date: d.d, p_description: d.w,
                 p_lines: [{ account: d.a1, debit: +d.m1 }, { account: d.a2, credit: +d.m2 }] },
               r => r.balanced ? `${r.id} saved. Someone else posts it.` : `${r.id} saved, but it does not balance yet: ${r.reason_unbalanced}`),
      'It saves as a draft. Someone other than you posts it, and every fund in it has to balance on its own.'));

    bind('[data-papers]', 'click', (e, b) => entryPapers(b.dataset.papers));   // UX-08
    bind('[data-post]', 'click', (e, b) => {
      const je = entries.find(x => x.id === b.dataset.post), ls = byEntry[je.id] || [];
      const funds = [...new Set(ls.map(l => l.fund))];
      const bad = funds.filter(f => sum(ls.filter(l => l.fund === f), 'debit') !== sum(ls.filter(l => l.fund === f), 'credit'));
      decide(`Post ${je.id}`, {
        facts: [['What', je.description], ['Date', day(je.entry_date)], ['Lines', String(ls.length)],
                ['Funds', funds.join(', ') || '—'],
                ['Debits', money(sum(ls, 'debit'), true)], ['Credits', money(sum(ls, 'credit'), true)],
                ['Written by', P[je.created_by] || 'the system']],
        rec: bad.length ? { verdict: 'Not yet', tone: 'bad',
              summary: `Fund ${bad.join(' and ')} does not balance. Fix the draft first — every fund has to balance on its own.`,
              reasons: bad.map(f => ({ ok: false, text: `Fund ${f}: ${money(sum(ls.filter(l => l.fund === f), 'debit'), true)} debited, ${money(sum(ls.filter(l => l.fund === f), 'credit'), true)} credited.` })) }
          : { verdict: 'Post it', tone: 'ok', summary: 'Every fund balances. Once posted it cannot be edited, only reversed.',
              reasons: funds.map(f => ({ ok: true, text: `Fund ${f} balances.` })) },
        basis: [SOURCES.fasrgCode, SOURCES.ownwork,
                { kind: 'Built-in control', cite: 'Checked on the server', verified: 'built-in',
                  text: 'A posted entry is never edited or deleted. A correction is a reversing entry, and both stay in the ledger.' }],
        options: bad.length ? [] : [{ label: 'Post it', primary: true,
          what: 'Writes it into the general ledger for good. It can be corrected later by a reversing entry.',
          when: 'the lines and the funds above are what you expect.',
          run: () => act('post_journal_entry', { p_entry: je.id }, `${je.id} posted`) }] });
    });

    bind('[data-rev]', 'click', (e, b) => reason(`Reverse ${b.dataset.rev}`, 'Why it is being reversed',
      why => act('reverse_journal_entry', { p_entry: b.dataset.rev, p_reason: why },
                 r => `${b.dataset.rev} reversed by ${r.id}`)));
  },

  // BF-05. The bank accounts, the depository contract behind each one, and which fund cash they hold.
  async ['Bank accounts']() {
    const [banks, cashAccts, mapped, unbanked] = await Promise.all([
      soft(sel('records', 'id,key,name,data', q => q.eq('kind', 'bank_account').order('key')), []),
      soft(sel('cash_by_fund', '*', q => q.order('fund')), []),
      soft(sel('bank_cash_accounts', 'bank_account,account'), []),
      soft(rpc('cash_not_in_a_bank_account', {}), [])]);
    const held = b => cashAccts.filter(c => mapped.some(m => m.bank_account === b.id && m.account === c.account));

    main().innerHTML = head('Bank accounts',
        `Where the district's cash actually sits. A bank account holds the cash of as many funds as the district pools in it, so the ledger can show cash by fund for reporting and by bank account for reconciling. Balances always come from posted journal lines.`,
        '<button class="primary" id="newbank">Record a bank account</button>') +
      (unbanked && unbanked.length ? card('Cash no bank account claims', table(unbanked, [
          { h: 'Fund', k: 'fund' }, { h: 'Cash account', k: 'account_key' },
          { h: 'Cash', num: true, html: u => link('journal', money(u.balance, true)) }]) +
          `<p class="small" style="padding:0 16px 12px">This money is in the ledger but nobody has said which bank it is in, so it cannot be reconciled. Add it to a bank account below.</p>`) : '') +
      table(banks, [
        { h: 'Account', html: b => `<b>${esc(b.key)}</b> <span class="muted">${esc(b.name)}</span>` },
        { h: 'Bank', v: b => b.data?.bank || '' },
        { h: 'Purpose', v: b => b.data?.purpose || '' },
        { h: 'Number', html: b => b.data?.last4 ? `<span class="muted">ending ${esc(b.data.last4)}</span>` : '<span class="muted small">not recorded</span>' },
        { h: 'Funds in it', num: true, html: b => link('journal', String(held(b).length)) },
        { h: 'Cash', num: true, html: b => link('journal', money(held(b).reduce((a, c) => a + +c.balance, 0), true)) },
        { h: 'Depository term', html: b => b.data?.depository_term_start
            ? `${day(b.data.depository_term_start)} to ${day(b.data.depository_term_end)}` : '<span class="muted small">not recorded</span>' }],
        { empty: 'No bank accounts recorded yet. Record one, or load them from Import.' }) +
      card('What the depository fields rest on', `<ul class="basis" style="padding:0 16px 12px">
          ${[SOURCES.depository, SOURCES.depositoryTerm, SOURCES.depositorySelection, SOURCES.depositoryBond,
             SOURCES.depositoryCollateral, SOURCES.depositoryFiling]
            .map(b => `<li><div><b>${esc(b.kind)}</b> · ${esc(b.cite)}
            ${b.verified === null ? pill('Pause and confirm', 'warn') : `<span class="muted small">Checked ${esc(b.verified)}</span>`}</div>
            <div class="small">${esc(b.text)}</div></li>`).join('')}</ul>
        <p class="muted small" style="padding:0 16px 12px">Nothing here is enforced: these fields record what the district did and cite the law behind each one. No date is worked out from them.</p>`) +
      card('Why the full account number is not here', `<p style="padding:0 16px 12px">
          The last four digits are the only part of a bank account number this system stores, anywhere, in any form. There is no encrypted copy and no hidden column.
          A record that is given anything longer is refused. Bank files (BF-10) are where a real need for the whole number would be decided, and that will be its own reviewed change.</p>`);

    bind('#newbank', 'click', () => formDialog('Record a bank account', [
      { name: 'k', label: 'Short key', required: true, placeholder: 'OPER' },
      { name: 'n', label: 'What it is', required: true, full: true, placeholder: 'Operating account' },
      { name: 'b', label: 'Bank', required: true, placeholder: 'First National Bank' },
      { name: 'p', label: 'Purpose', type: 'select', options: ['Operating', 'Payroll', 'Bond and construction', 'Activity funds', 'Investment', 'Other'] },
      { name: 'l4', label: 'Last four digits', placeholder: '4417', help: 'The last four only. Anything longer is refused.' },
      { name: 'ca', label: 'Fund cash accounts it holds', full: true, placeholder: '199-1110,101-1110',
        help: 'Keys separated by commas. A cash account belongs to one bank account.' },
      { name: 'ts', label: 'Depository term starts', type: 'date', help: 'The term coincides with the fiscal year and runs two years (TEC 45.205).' },
      { name: 'te', label: 'Depository term ends', type: 'date' },
      { name: 'sb', label: 'Selected by', type: 'select', options: ['', 'Bid', 'Request for proposals'],
        help: 'On the uniform form the State Board prescribes (TEC 45.206; 19 TAC 109.51).' },
      { name: 'ba', label: 'Board selected it on', type: 'date' },
      { name: 'cm', label: 'Collateral method elected', full: true, help: 'Free text: the list of methods is not verified in this system (Gov\'t Code ch. 2257).' }],
      'Record it',
      d => act('save_bank_account', { p_key: d.k, p_name: d.n, p_bank: d.b, p_purpose: d.p, p_last4: d.l4 || null,
                 p_cash_accounts: d.ca ? d.ca.split(',').map(s => s.trim()).filter(Boolean) : null,
                 p_depository_term_start: d.ts || null, p_depository_term_end: d.te || null,
                 p_selected_by: d.sb || null, p_board_action: d.ba || null, p_collateral_method: d.cm || null },
               r => r.accounts_not_cash ? `${d.k} recorded, but these are not cash accounts and were skipped: ${r.accounts_not_cash.join(', ')}`
                      : `${d.k} recorded, holding ${r.cash_accounts} fund cash ${r.cash_accounts === 1 ? 'account' : 'accounts'}`),
      'The board selects the depository (TEC ch. 45, subch. G). This records what it decided; it does not approve anything.'));
  },


  // BF-21. Money coming in. A receipt is one payment arriving; a deposit is the trip to the bank carrying many
  // of them, and the bank shows it as one credit. So the deposit is what posts to the ledger, which is what
  // makes a reconciliation possible at all. Nothing here is typed in twice.
  async Receipts() {
    const [open, deps, R, P, S, stranded, clearing] = await Promise.all([
      soft(rpc('undeposited_receipts'), []),
      soft(sel('deposits', '*', q => q.order('deposit_date', { ascending: false })), []),
      records(LOOK), peopleNames(),
      soft(sel('settings', 'key,value,basis,label', q => q.eq('key', 'deposit_within_days')), []),
      soft(rpc('stranded_deposits'), []), soft(rpc('clearing_receipts'), [])]);
    const rule = Number(S[0]?.value ?? 3);
    const waiting = open.reduce((a, r) => a + +r.amount, 0);
    const late = open.filter(r => r.past_district_rule);
    const drafts = deps.filter(d => d.status === 'Draft');
    const banked = deps.filter(d => d.status === 'Recorded');
    const d = deps.find(x => x.id === depShown) || null;

    main().innerHTML = head('Receipts and deposits',
      `Write a receipt for every payment that arrives, then bank them together. The deposit is what posts to the ledger — one entry for one bank credit — so it can be matched on ${link('bank-reconciliation', 'Bank reconciliation')} without anyone entering the money twice. Where each receipt is coded decides what the ledger calls it, and ${link('chart-of-accounts', 'Chart of accounts')} holds the codes.`,
      `<button class="primary" id="newrc">Write a receipt</button> <button class="ghost" id="newdep">New deposit</button>`) +
      kpis([
        { label: 'Waiting to be banked', value: exact(waiting) + explainBtn('undeposited'), sub: `${open.length} receipt${open.length === 1 ? '' : 's'}` },
        { label: `Held more than ${rule} day${rule === 1 ? '' : 's'}`, value: late.length, tone: late.length ? 'warn' : '',
          sub: late.length ? 'The district’s own rule, not a state one' : 'None past the district’s rule' },
        { label: 'Deposits being built', value: toRows(drafts.length) },
        { label: 'Held up by a closed month', value: toRows(stranded.length ? exact(stranded.reduce((a, x) => a + +x.amount, 0)) : 0),
          tone: stranded.length ? 'bad' : '',
          sub: stranded.length ? `${stranded.length} deposit${stranded.length === 1 ? '' : 's'} cannot post until the month is reopened` : 'Nothing waiting on a closed month' },
        { label: 'Banked and posted', value: toRows(banked.length), sub: banked.filter(x => !x.entry).length ? 'One posted nothing \u2014 see below' : banked.length ? 'All on the ledger' : '' }]) +
      card('Money waiting to be banked',
        table(open, [
          { h: 'Receipt', k: 'id' },
          { h: 'Received', v: r => day(r.received_on) },
          { h: 'Held', num: true, html: r => r.past_district_rule
              ? `${pill(r.days_held + ' days', 'warn')}` : `<span class="small muted">${r.days_held} days</span>` },
          { h: 'From', k: 'payer' },
          { h: 'How', k: 'method' },
          { h: 'Amount', num: true, v: r => money(r.amount, true) },
          { h: 'Coded to', html: r => `<span title="${esc(r.account || '')}">${esc(r.account || '')}</span>` },
          { h: 'Fund', k: 'fund' },
          { h: 'What for', k: 'description' },
          { h: 'Deposit', html: r => r.deposit ? `<button class="ghost sm" data-dep="${esc(r.deposit)}">${esc(r.deposit)}</button>` : '<span class="small muted">Not in one yet</span>' },
          { h: '', html: r => `<button class="ghost sm" data-void="${esc(r.id)}">Void</button>` }],
          { empty: 'Nothing is waiting. Every receipt written has reached the bank.' }),
        late.length ? `<span class="small">${pill(late.length + ' past the district’s rule', 'warn')}</span>` : '') +
      (stranded.length ? card('Money a closed month is holding out of the ledger',
        `<p class="pad small">This cash is at the bank, or on its way, and the ledger cannot see it because the month it belongs to is closed. That means the closed month’s trial balance is wrong. Reopen the month on ${link('general-ledger', 'General ledger')} and record these, rather than dating them into an open one — the month they belong in would then be wrong instead.</p>` +
        table(stranded, [
          { h: 'Deposit', html: x => `<button class="ghost sm" data-dep="${esc(x.id)}">${esc(x.id)}</button>` },
          { h: 'To the bank', v: x => day(x.deposit_date) },
          { h: 'Month', v: x => day(x.period) },
          { h: 'Receipts', num: true, k: 'receipts' },
          { h: 'Amount', num: true, v: x => money(x.amount, true) },
          { h: 'Why it is closed', k: 'period_reason' }], { search: false }),
        pill(exact(stranded.reduce((a, x) => a + +x.amount, 0)) + ' stranded', 'bad')) : '') +
      (clearing.length ? card('Parked in a clearing account',
        `<p class="pad small">Money coded to a clearing account is money nobody has sorted yet. It should not stay there — an unexplained balance in a clearing account at year end is an audit finding — so it is listed here with how long it has sat.</p>` +
        table(clearing, [
          { h: 'Receipt', k: 'id' },
          { h: 'Received', v: r => day(r.received_on) },
          { h: 'Parked', num: true, v: r => `${r.days_held} days` },
          { h: 'From', k: 'payer' },
          { h: 'Amount', num: true, v: r => money(r.amount, true) },
          { h: 'Coded to', k: 'account' },
          { h: 'Fund', k: 'fund' },
          { h: 'What for', k: 'description' }], { search: false })) : '') +
      card('Deposits',
        byException(deps, x => x.status !== 'Recorded' || !x.entry, [
          { h: 'Deposit', html: x => `<button class="ghost sm" data-dep="${esc(x.id)}">${esc(x.id)}</button>` },
          { h: 'To the bank', v: x => day(x.deposit_date) },
          { h: 'Bank account', v: x => R.$name(x.bank_account) },
          { h: 'Slip', v: x => x.slip_reference || '' },
          { h: 'Receipts', num: true, html: x => String(open.filter(r => r.deposit === x.id).length || (x.status === 'Recorded' ? '' : 0)) },
          { h: 'Status', html: x => status(x.status) },
          { h: 'Posted as', html: x => x.entry ? link('journal', esc(x.entry)) : x.status === 'Recorded' ? pill('Nothing posted', 'warn') : '' },
          { h: 'Banked by', v: x => P[x.recorded_by] || '' }],
          { settledLabel: 'deposits banked and posted', empty: 'No deposit is being built. Write receipts, then open a deposit to take them to the bank.' })) +
      (d ? card(`${esc(d.id)}`, '<div class="pad" id="depbody">Loading…</div>') : '');

    if (d) {
      const st = await soft(rpc('deposit_state', { p_deposit: d.id }), null);
      const rcs = st?.receipts || [];
      const missing = st?.funds_not_in_this_bank_account || [];
      $('#depbody').innerHTML =
        `<dl class="facts">
          <div><dt>To the bank</dt><dd>${day(st?.deposit_date)}</dd></div>
          <div><dt>Bank account</dt><dd>${esc(st?.bank_account || '')}</dd></div>
          <div><dt>Deposit slip</dt><dd>${esc(st?.slip_reference || 'Not recorded')}</dd></div>
          <div><dt>Total</dt><dd>${money(st?.total, true)} in ${st?.count ?? 0} receipt${st?.count === 1 ? '' : 's'}</dd></div>
          <div><dt>Status</dt><dd>${status(st?.status || '')}</dd></div>
          <div><dt>Posted as</dt><dd>${st?.entry ? link('journal', esc(st.entry)) : 'Not posted yet'}</dd></div>
        </dl>` +
        (missing.length ? `<p class="warn pad">${esc(st.bank_account_key)} does not hold the cash account for fund ${esc(missing.join(', '))}. Money banked there could never be reconciled against this account, so this deposit cannot be recorded until the cash account is linked on <a href="#/business_office/bank-accounts">Bank accounts</a>.</p>` : '') +
        (st?.period_closed ? `<p class="warn pad">${esc(st.period_reason || 'That month is closed.')} Reopen the month before recording this deposit — it is not dated into an open one instead, because the month it belongs in would then be wrong.</p>` : '') +
        table(rcs, [
          { h: 'Receipt', k: 'id' }, { h: 'Received', v: r => day(r.received_on) }, { h: 'From', k: 'payer' },
          { h: 'How', k: 'method' }, { h: 'Reference', v: r => r.reference || '' },
          { h: 'Amount', num: true, v: r => money(r.amount, true) },
          { h: 'Coded to', v: r => r.account }, { h: 'Fund', k: 'fund' },
          { h: 'The ledger calls it', v: r => CALLS[r.class] || r.class || '' },
          { h: 'What for', k: 'description' },
          { h: '', html: r => st?.status === 'Draft' ? `<button class="ghost sm" data-out="${esc(r.id)}">Take out</button>` : '' }],
          { empty: 'Nothing in this deposit yet. Put a receipt in it from the list above.', search: false }) +
        (st?.status === 'Draft'
          ? `<div class="pad"><button class="primary" id="record" ${st?.count ? '' : 'disabled'}>Record it as banked</button>
             <span class="small muted">Recording it posts the ledger entry. It cannot be changed afterwards — a correction is a reversing entry.</span></div>`
          : `<p class="pad small muted">Banked by ${esc(P[d.recorded_by] || 'someone')}. A recorded deposit is settled: correct it with a reversing entry on Journal, not by changing the receipts.</p>`);

      bind('[data-out]', 'click', (e, b) => act('remove_from_deposit', { p_receipt: b.dataset.out }, 'Taken out of the deposit'));
      bind('#record', 'click', () => decide(`Record ${d.id} as banked`, {
        facts: [['Deposit', esc(d.id)], ['To the bank', day(st?.deposit_date)], ['Bank account', esc(st?.bank_account || '')],
                ['Total', money(st?.total, true)], ['Receipts', String(st?.count ?? 0)],
                ['Funds in it', esc([...new Set(rcs.map(r => r.fund))].join(', '))]],
        rec: { verdict: 'Ready to record', tone: 'ok',
               summary: 'The bank will show this as one credit, and the ledger will show one entry for it, so the two can be matched.' },
        basis: [{ kind: 'Posting rule', cite: 'posting_rules, finance.deposit.recorded', verified: 'built-in',
                  text: 'Cash is debited and each receipt’s own account is credited, inside that receipt’s fund. Turning this off is a data change, not a code change.' },
                { kind: 'District setting', cite: 'deposit_within_days', verified: 'district',
                  text: `The district expects money banked within ${rule} day${rule === 1 ? '' : 's'}. No state rule has been verified.` }],
        options: [{ label: 'Record it', primary: true, what: 'Posts one balanced entry and closes the deposit.',
                    when: 'the money is actually at the bank',
                    run: () => act('record_deposit', { p_deposit: d.id }, 'Banked and posted') }]
      }));
    }

    bind('[data-dep]', 'click', (e, b) => { depShown = b.dataset.dep; pages.Receipts(); });
    bind('[data-void]', 'click', (e, b) => reason('Void this receipt', 'Why is it being voided?',
      r => act('void_receipt', { p_receipt: b.dataset.void, p_reason: r }, 'Voided; the receipt number stays on file')));
    bind('#newdep', 'click', async () => {
      const banks = R.$list('bank_account');
      if (!banks.length) { toast('Record a bank account first, on Bank accounts.'); return; }
      formDialog('New deposit', [
        { name: 'b', label: 'Bank account', type: 'select', options: banks.map(x => ({ value: x.key, label: x.name })) },
        { name: 'd', label: 'Date it goes to the bank', type: 'date', value: new Date().toISOString().slice(0, 10), required: true },
        { name: 's', label: 'Deposit slip number', help: 'The bank usually shows this as the credit’s reference, which is what matches it automatically.' },
        { name: 'n', label: 'Note', full: true }],
        'Open it', async f => { const r = await act('open_deposit', { p_bank_account: f.b, p_deposit_date: f.d, p_slip_reference: f.s, p_note: f.n }, 'Deposit opened');
          if (r) { depShown = r.id; pages.Receipts(); } },
        'A clerk opens a deposit and puts receipts in it. A manager records it once the money is at the bank.');
    });
    bind('#newrc', 'click', () => {
      const accts = R.$list('account_code');
      formDialog('Write a receipt', [
        { name: 'd', label: 'Received on', type: 'date', value: new Date().toISOString().slice(0, 10), required: true },
        { name: 'p', label: 'From whom', required: true, placeholder: 'Riverbend Booster Club' },
        { name: 'm', label: 'How it arrived', type: 'select', options: ['Cash', 'Check', 'Money order', 'ACH', 'Wire', 'Card', 'Other'], value: 'Check' },
        { name: 'r', label: 'Reference', help: 'Check number, confirmation number or terminal batch.' },
        { name: 'a', label: 'Amount', type: 'number', step: '0.01', min: 0.01, required: true },
        { name: 'c', label: 'Coded to', type: 'select', options: accts.map(x => ({ value: x.key, label: `${x.key} — ${x.name}` })) },
        { name: 'w', label: 'What it was for', required: true, full: true, placeholder: 'Gate receipts, October 18 game' },
        { name: 'l', label: 'Collected at', type: 'select', blank: 'Not at a campus', options: R.$list('location').map(x => ({ value: x.key, label: x.name })) }],
        'Write it', async f => { const r = await act('save_receipt', { p_received_on: f.d, p_payer: f.p, p_method: f.m, p_amount: +f.a,
            p_account_code: f.c, p_description: f.w, p_reference: f.r, p_campus_key: f.l || null }, 'Receipt written');
          if (r?.confirm) toast(r.confirm, 'warn'); else if (r?.note) toast(r.note);
          pages.Receipts(); },
        'Money arriving is not always revenue. The code you pick decides what the ledger calls it, and the answer says which.');
    });
  },

  // BF-06. Reconciliation by exception: the matched lines collapse to a count, and only what did not match asks
  // for a person, with its likeliest matches and the reason each one is a candidate.
  async ['Bank reconciliation']() {
    const [stmts, banks, who] = await Promise.all([
      soft(sel('bank_statements', '*', q => q.order('statement_date', { ascending: false }).order('id')), []),
      soft(sel('records', 'id,key,name,data', q => q.eq('kind', 'bank_account')), []),
      peopleNames()]);
    const B = Object.fromEntries(banks.map(b => [b.id, b]));
    const s = stmts.find(x => x.id === recStmt) || stmts[0];
    if (!s) {
      main().innerHTML = head('Bank reconciliation',
        'Load the statement your bank already gives you and the system matches what it can. Only what it could not match asks for a person.') +
        card('No statement yet', `<p class="pad">Load one from ${link('import', 'Import')} \u2014 the bank statement lines kind \u2014 or record a bank account first on ${link('bank-accounts', 'Bank accounts')}.</p>`);
      return;
    }

    const [lines, st, recs, oc, dt] = await Promise.all([
      soft(sel('bank_lines', '*', q => q.eq('statement', s.id).order('id')), []),
      soft(rpc('reconciliation_state', { p_statement: s.id }), null),
      soft(sel('reconciliations', '*', q => q.eq('statement', s.id)), []),
      soft(rpc('outstanding_checks', { p_bank_account: s.bank_account, p_as_of: s.statement_date }), []),
      soft(rpc('deposits_in_transit', { p_bank_account: s.bank_account, p_as_of: s.statement_date }), [])]);
    const unmatched = lines.filter(l => !l.matched_entry), matched = lines.filter(l => l.matched_entry);
    const auto = matched.filter(l => l.match_kind === 'Automatic').length;
    const signed = recs[0];
    const diff = Number(st?.difference ?? 0);
    // Each unmatched line gets its own shortlist, with the strongest marked so the screen can lead with it.
    const cands = Object.fromEntries(await Promise.all(unmatched.map(async l =>
      [l.id, (await soft(rpc('bank_line_candidates', { p_line: l.id }), [])).map((c, i) => ({ ...c, top: i === 0 }))])));
    const owed = r => [{ h: 'Entry', html: c => link('journal', esc(c.entry)) }, { h: 'Date', v: c => day(c.entry_date) },
      { h: 'What', k: 'description' }, { h: 'Amount', num: true, v: c => money(c.amount, true) }];

    main().innerHTML = head(`Bank reconciliation \u2014 ${esc(B[s.bank_account]?.name || '')}`,
        `Statement to ${day(s.statement_date)}. The system matched what it could be sure of; the rest is below. Outstanding checks and deposits in transit are worked out from the ledger, not typed in.`,
        stmts.length > 1 ? `<select id="pickstmt" aria-label="Statement">${opts(stmts, s.id,
          x => `${B[x.bank_account]?.key || ''} \u00b7 ${day(x.statement_date)}`, x => x.id)}</select>` : '') +
      kpis([{ label: 'Lines on the statement', value: toRows(lines.length), sub: esc(s.filename || '') },
            { label: 'Matched without a person', value: toRows(auto), tone: 'ok' },
            { label: 'Needing a person', value: toRows(unmatched.length), tone: unmatched.length ? 'warn' : 'ok' },
            { label: 'Bank against books', value: toRows(money(diff, true)), tone: diff === 0 ? 'ok' : 'bad',
              sub: diff === 0 ? 'in balance' : 'has to be nothing to sign' }]) +
      (signed ? card('Signed', `<p class="pad">${esc(day(signed.signed_at))}, by ${esc(who[signed.signed_by] || 'someone')}. The difference was ${money(signed.difference, true)}.
          ${signed.small_office ? `${pill('Separation of duties waived', 'warn')} This district has the small-office setting on, so the person who released the payments signed the reconciliation. It is recorded on the reconciliation for good.` : ''}</p>`) : '') +
      card('How the bank and the books tie together', table([
          { what: 'What the bank says it holds', amount: st?.statement_balance, note: `closing balance on ${day(s.statement_date)}` },
          { what: 'Less payments the bank has not made yet', amount: st?.outstanding_checks, note: `${st?.outstanding_check_count ?? 0} outstanding ${Number(st?.outstanding_check_count) === 1 ? 'check' : 'checks'}, from the ledger` },
          { what: 'Plus money it has not received yet', amount: st?.deposits_in_transit, note: `${st?.deposits_in_transit_count ?? 0} in transit, from the ledger` },
          { what: 'So the bank should agree with', amount: st?.adjusted_balance, note: 'the adjusted bank balance' },
          { what: 'And the books say', amount: st?.book_balance, note: 'posted cash in the ledger for this bank account' },
          { what: 'Difference', amount: diff, note: diff === 0 ? 'nothing left to explain' : 'this is what has to be explained' }],
        [{ h: '', html: r => r.what === 'Difference' ? `<b>${esc(r.what)}</b>` : esc(r.what) },
         { h: 'Amount', num: true, html: r => r.what === 'Difference' ? `<b>${money(r.amount, true)}</b>` : money(r.amount, true) },
         { h: '', v: r => r.note }], { search: false }) +
        (diff !== 0 && unmatched.length && Math.round(unmatched.reduce((t, l) => t + Number(l.amount), 0) * 100) === Math.round(diff * 100)
          ? `<p class="pad small">${pill('Worth noticing', 'warn')}
            The difference is ${money(diff, true)} and ${unmatched.length === 1 ? 'there is exactly one line nobody has accounted for' : `the ${unmatched.length} lines nobody has accounted for add up to exactly that`}. That is usually the same thing.</p>` : '')) +
      (unmatched.length ? card(`${unmatched.length} ${unmatched.length === 1 ? 'line needs' : 'lines need'} a person`,
        unmatched.map(l => `<div class="exception">
            <div><b>${money(l.amount, true)}</b> \u00b7 ${day(l.posted_date)} \u00b7 ${esc(l.description || '')}${l.reference ? ` <span class="muted small">ref ${esc(l.reference)}</span>` : ''}</div>
            ${l.note ? `<div class="muted small">Unmatched because: ${esc(l.note)}</div>` : ''}
            ${cands[l.id].length
              ? `<div class="small">Most likely ${cands[l.id].length === 1 ? 'match' : 'matches'}:</div>` +
                table(cands[l.id], [
                  { h: 'Entry', html: c => `<b>${esc(c.entry)}</b> <span class="muted">${esc(c.description || '')}</span>` },
                  { h: 'Amount', num: true, v: c => money(c.amount, true) },
                  { h: 'Why it is a candidate', k: 'reason' },
                  { h: '', html: c => `<button class="${c.top ? 'primary' : 'ghost'} sm" data-match="${l.id}" data-entry="${esc(c.entry)}">${c.top ? 'Match this one' : 'Match'}</button>` }],
                  { search: false }) +
                (cands[l.id].length > 1 ? `<p class="muted small">Two candidates at the same amount usually means the district paid twice, or paid the same amount twice on one day. The system will not choose between them.</p>` : '')
              : `<p class="muted small">Nothing in the ledger looks like this. If it is a bank charge or interest, record it in ${link('journal', 'the journal')} first \u2014 the ledger is where it belongs \u2014 and it will match.</p>`}
          </div>`).join('')) : card('Nothing left to match', '<p class="pad">Every line on the statement is accounted for.</p>')) +
      (matched.length ? card(`${matched.length} matched ${matched.length === 1 ? 'line' : 'lines'}`,
        `<p class="muted small pad">Collapsed on purpose. ${auto} matched ${auto === 1 ? 'itself' : 'themselves'}; ${matched.length - auto} matched by hand.</p>
         <details class="pad"><summary class="small">Show them</summary>` +
        table(matched, [{ h: 'Amount', num: true, v: l => money(l.amount, true) }, { h: 'Posted', v: l => day(l.posted_date) },
          { h: 'What the bank printed', k: 'description' },
          { h: 'Ledger entry', html: l => link('journal', esc(l.matched_entry)) },
          { h: 'How', html: l => pill(l.match_kind, l.match_kind === 'Automatic' ? 'ok' : '') },
          { h: '', html: l => signed ? '' : `<button class="ghost sm" data-unmatch="${l.id}">Not this one</button>` }],
          { search: false }) + '</details>') : '') +
      card('Outstanding checks and deposits in transit',
        `<p class="muted small pad">Worked out from the ledger. Nothing here is typed in, and nothing needs a decision.</p>
         <h3 class="dh pad">Payments the bank has not made yet</h3>` +
        table(oc || [], owed(), { search: false, empty: 'No outstanding checks.' }) +
        `<h3 class="dh pad">Money the bank has not received yet</h3>` +
        table(dt || [], owed(), { search: false, empty: 'Nothing in transit.' })) +
      (signed ? '' : `<div class="pad"><button class="primary" id="signrec"${diff !== 0 || unmatched.length ? ' disabled' : ''}>Reconcile and sign</button>
        ${diff !== 0 || unmatched.length ? `<span class="muted small"> \u2014 ${unmatched.length ? 'every line has to be accounted for' : 'the bank and the books have to agree'} first</span>` : ''}</div>`);

    bind('#pickstmt', 'change', (e, el) => { recStmt = el.value; pages['Bank reconciliation'](); });
    bind('[data-match]', 'click', (e, b) => act('match_bank_line',
      { p_line: Number(b.dataset.match), p_entry: b.dataset.entry }, `Matched to ${b.dataset.entry}`));
    bind('[data-unmatch]', 'click', (e, b) => reason('Not this one', 'Why the match is wrong',
      why => act('unmatch_bank_line', { p_line: Number(b.dataset.unmatch), p_reason: why }, 'Unmatched')));
    bind('#signrec', 'click', () => decide(`Reconcile ${B[s.bank_account]?.name || ''} to ${day(s.statement_date)}`, {
      facts: [['What the bank says', money(st?.statement_balance, true)],
              ['Outstanding checks', `${money(st?.outstanding_checks, true)} (${st?.outstanding_check_count ?? 0})`],
              ['Deposits in transit', `${money(st?.deposits_in_transit, true)} (${st?.deposits_in_transit_count ?? 0})`],
              ['Adjusted bank balance', money(st?.adjusted_balance, true)],
              ['What the books say', money(st?.book_balance, true)],
              ['Difference', money(diff, true)],
              ['Lines accounted for', `${matched.length} of ${lines.length}`]],
      rec: { verdict: 'Sign it', tone: 'ok',
             summary: 'The bank and the books agree once the outstanding items are allowed for, and every line on the statement is accounted for.',
             reasons: [{ ok: true, text: 'The difference is nothing.' },
                       { ok: true, text: `Every one of the ${lines.length} lines is matched to a ledger entry.` },
                       { ok: null, text: 'Once signed, this statement and its matches are settled and cannot be changed.' }] },
      basis: [{ kind: 'Built-in control', cite: 'Checked on the server', verified: 'built-in',
                text: 'A reconciliation cannot be signed while the bank and the books disagree, or while any statement line is unaccounted for.' },
              { kind: 'District policy', cite: 'Separation of duties', verified: 'built-in',
                text: 'Whoever released the payments on this statement cannot sign its reconciliation, unless the district has turned on the small-office setting \u2014 which the reconciliation then records.' }],
      options: [{ label: 'Reconcile and sign', primary: true,
        what: 'Records that the books were checked against the bank on this date, with the outstanding items as they stood.',
        when: 'the numbers above are what you expect.',
        run: () => act('sign_reconciliation', { p_statement: s.id },
                       r => r.separation_waived ? 'Signed, with separation of duties waived and recorded' : 'Reconciled and signed') }] }));
  },


  // BF-07. Three statements for one fund, each number the sum of journal lines a person can open. The exhibit each
  // one feeds is named from the state's guide; the exhibits' own column layout was not read and is not claimed.
  async ['Financial statements']() {
    const iso = d => `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}-${String(d.getDate()).padStart(2, '0')}`;
    const T = ['Balance sheet', 'Revenues and expenditures', 'Budget to actual'];
    const EXHIBIT = { [T[0]]: 'C-1', [T[1]]: 'C-2', [T[2]]: 'G-1' };   // the annual report exhibit each one feeds (FASRG v20 Module 1, 1.5.1.3)
    STMT.to ??= iso(new Date()); STMT.from ??= `${fy() - 1}-07-01`;
    const funds = await soft(rpc('trial_balance_check', {}), []);
    STMT.fund ??= funds[0]?.fund || null;
    const f = STMT.fund, bad = funds.find(x => x.fund === f && Number(x.difference) !== 0);
    const [bs, os, ba] = f ? await Promise.all([
      soft(rpc('fund_balance_sheet', { p_fund: f, p_as_of: STMT.to }), []),
      soft(rpc('fund_operating_statement', { p_fund: f, p_from: STMT.from, p_to: STMT.to }), []),
      soft(rpc('budget_to_actual', { p_fiscal_year: fy(), p_through: STMT.to }), [])]) : [[], [], []];
    const NAMES = { asset: 'Assets', liability: 'Liabilities', clearing: 'Clearing accounts', fund_balance: 'Fund balance', revenue: 'Revenues',
                    expenditure: 'Expenditures', other_source: 'Other resources', other_use: 'Other uses', net_change: 'Net change' };
    const sum = (rows, ...sec) => rows.filter(r => sec.includes(r.section)).reduce((t, r) => t + Number(r.amount), 0);
    const amount = (r, from) => r.account_key
      ? `<button class="linkbtn" data-lines="${esc(r.account_key)}" data-from="${from}" data-name="${esc(r.account_name || '')}">${money(r.amount, true)}</button>` : `<b>${money(r.amount, true)}</b>`;
    const lines = (rows, from) => table(rows, [
        { h: '', v: r => NAMES[r.section] || r.section },
        { h: 'Account', html: r => r.account_key ? `<b>${esc(r.account_key)}</b> <span class="muted">${esc(r.account_name || '')}</span>` : esc(r.account_name || '') },
        { h: 'Amount', num: true, html: r => amount(r, from) }], { search: false, limit: 500, empty: 'Nothing posted in this fund for these dates.' });
    const assets = sum(bs, 'asset'), other = sum(bs, 'liability', 'clearing', 'fund_balance');
    const body = STMT.tab === T[0]
      ? card(`Balance sheet as of ${day(STMT.to)}`, lines(bs, '2000-01-01') +
          `<p class="pad small">Assets ${money(assets, true)}. Liabilities and fund balance ${money(other, true)}.
           ${Math.round(assets * 100) === Math.round(other * 100) ? pill('They agree', 'ok') : pill('They do not agree', 'bad')}</p>` +
          (bs.some(r => r.section === 'fund_balance' && !r.account_key) ? `<p class="muted small pad">The last line is this year's revenue less its spending. It becomes part of fund balance when the year is closed, which this stack does not do yet.</p>` : ''))
      : STMT.tab === T[1]
      ? card(`Revenues, expenditures and the change in fund balance, ${day(STMT.from)} to ${day(STMT.to)}`, lines(os, STMT.from))
      : card(`Budget to actual by function, fiscal year ${fy()}, through ${day(STMT.to)}`, table(ba.filter(r => r.fund === f), [
          { h: 'Function', html: r => `<b>${esc(r.function_code)}</b>` },
          { h: 'Budget', num: true, html: r => link('budget', money(r.budget, true)) },
          { h: 'Encumbered', num: true, html: r => link('general-ledger', money(r.encumbered, true)) },
          { h: 'Actual', num: true, html: r => `<button class="linkbtn" data-lines="fn:${esc(r.function_code)}" data-from="${fy() - 1}-07-01" data-name="Function ${esc(r.function_code)}">${money(r.actual, true)}</button>` },
          { h: 'Remaining', num: true, html: r => `<b>${money(r.remaining, true)}</b>` }], { search: false, limit: 500, empty: 'No budgeted functions in this fund.' }) +
          `<p class="muted small pad">Budget and encumbrances come from the budget ledger. Actual comes from the journal, so it agrees with the statement of revenues and expenditures.</p>`);
    main().innerHTML = head('Financial statements', `What the journal adds up to for one fund. Every amount opens the entries behind it. Drafts are not included; a reversed entry and its reversal both are, which is what leaves nothing.`,
        `<button class="ghost" id="stcsv">Download CSV</button><button class="ghost" id="stprint">Print</button>`) +
      `<div class="card"><div class="pad" style="display:flex;gap:16px;flex-wrap:wrap;align-items:end">
         <label>Fund <select id="stfund">${opts(funds.map(x => x.fund), f)}</select></label>
         <label>From <input type="date" id="stfrom" value="${STMT.from}"></label>
         <label>Through <input type="date" id="stto" value="${STMT.to}"></label></div>
       <p class="muted small pad">${esc(SOURCES.fasrgStatements.text)} ${esc(SOURCES.fasrgStatements.note)} <span class="muted">(${esc(SOURCES.fasrgStatements.cite)}, read ${day(SOURCES.fasrgStatements.verified)})</span></p>
       ${bad ? `<p class="small pad">${pill('Needs attention', 'bad')} Fund ${esc(f)} is out of balance by ${money(bad.difference, true)}. See ${link('journal', 'the journal')}.</p>` : ''}</div>` +
      (f ? tabs(T, STMT.tab) + `<p class="muted small">Feeds exhibit ${EXHIBIT[STMT.tab]} of the annual financial report.</p>` + body : card('Nothing posted yet', '<p class="pad">The statements appear once the journal has a posted entry.</p>'));
    const again = () => pages['Financial statements']();
    bind('[data-tab]', 'click', (e, el) => { STMT.tab = el.dataset.tab; again(); });
    $('#stfund')?.addEventListener('change', e => { STMT.fund = e.target.value; again(); });
    $('#stfrom')?.addEventListener('change', e => { if (e.target.value) { STMT.from = e.target.value; again(); } });
    $('#stto')?.addEventListener('change', e => { if (e.target.value) { STMT.to = e.target.value; again(); } });
    $('#stprint')?.addEventListener('click', () => window.print());
    $('#stcsv')?.addEventListener('click', () => {
      const q = v => `"${String(v ?? '').replace(/"/g, '""')}"`;
      const rows = STMT.tab === T[2]
        ? [['Fund', 'Function', 'Budget', 'Encumbered', 'Actual', 'Remaining'], ...ba.filter(r => r.fund === f).map(r => [r.fund, r.function_code, r.budget, r.encumbered, r.actual, r.remaining])]
        : [['Fund', 'Section', 'Account', 'Name', 'Amount'], ...(STMT.tab === T[0] ? bs : os).map(r => [f, NAMES[r.section] || r.section, r.account_key, r.account_name, r.amount])];
      const a = document.createElement('a');
      a.href = URL.createObjectURL(new Blob([rows.map(r => r.map(q).join(',')).join('\n')], { type: 'text/csv' }));
      a.download = `${STMT.tab.toLowerCase().replace(/[^a-z]+/g, '-')}-fund-${f}-${STMT.to}.csv`; a.click(); URL.revokeObjectURL(a.href);
    });
    bind('[data-lines]', 'click', async (e, el) => {
      const L = await soft(rpc('statement_lines', { p_fund: f, p_account_key: el.dataset.lines, p_from: el.dataset.from, p_to: STMT.to }), []);
      openDialog(`${el.dataset.lines.replace(/^fn:/, 'Function ')} ${el.dataset.name && !el.dataset.lines.startsWith('fn:') ? '· ' + el.dataset.name : ''}`, table(L, [
        { h: 'Entry', html: x => `<b>${esc(x.entry)}</b>${x.status === 'Reversed' ? ' ' + pill('Reversed', 'warn') : ''}` },
        { h: 'Date', v: x => day(x.entry_date) },
        { h: 'What', html: x => `${esc(x.description || '')}${x.memo ? ` <span class="muted small">${esc(x.memo)}</span>` : ''}` },
        { h: 'Account', k: 'account_key' },
        { h: 'Debit', num: true, v: x => Number(x.debit) ? money(x.debit, true) : '' },
        { h: 'Credit', num: true, v: x => Number(x.credit) ? money(x.credit, true) : '' }], { search: false, limit: 500, empty: 'No lines.' }) +
        `<p class="muted small pad">Open ${link('journal', 'the journal')} for the full entry.</p>`);
    });
  },

  // BF-20. Closing a fiscal year: one entry per fund that brings revenue and spending to nothing and puts the
  // result in fund balance. The screen shows exactly what would post before anyone decides.
  async ['Year end']() {
    const first = YE.fy == null;
    YE.fy ??= fy() - 1;
    let [dry, years, P, setting] = await Promise.all([
      soft(rpc('close_fiscal_year', { p_fiscal_year: YE.fy, p_dry_run: true }), null),
      soft(sel('fiscal_years', '*', q => q.order('fiscal_year', { ascending: false })), []), peopleNames(),
      soft(sel('settings', 'key,value,basis,label', q => q.in('key', ['fund_balance_control_object', 'year_end_open_po'])), [])]);
    const accts = await soft(records(['account_code']), []);
    // Opened fresh on a year with nothing to close and nothing closed (a district in its first year): show this year instead.
    if (first && !(dry?.entries || []).length && !dry?.checklist?.closed && !years.length) {
      YE.fy = fy(); dry = await soft(rpc('close_fiscal_year', { p_fiscal_year: YE.fy, p_dry_run: true }), null);
    }
    const c = dry?.checklist || {}, entries = dry?.entries || [], rec0 = years.find(y => y.fiscal_year === YE.fy);
    // BF-20b: the three things between the last month's close and the year's.
    const [acc, roll] = c.closed ? [null, null] : await Promise.all([
      soft(rpc('accrue_received_not_invoiced', { p_fiscal_year: YE.fy, p_dry_run: true }), null),
      soft(rpc('roll_open_purchase_orders', { p_fiscal_year: YE.fy, p_dry_run: true }), null)]);
    const accN = acc?.orders?.length || 0, rollN = roll?.orders?.length || 0, lapse = roll?.rule === 'lapse';
    const poRule = setting.find(x => x.key === 'year_end_open_po'), fbRule = setting.find(x => x.key === 'fund_balance_control_object');
    const open = c.months_open || [];
    const stops = [
      !c.ended && `Fiscal year ${YE.fy} does not end until ${day(c.ends)}.`,
      open.length && `${open.length === 1 ? `${open[0]} is` : `${open.length} months are`} still open${open.length > 1 ? `, starting with ${open[0]}` : ''}. Close ${open.length === 1 ? 'it' : 'each one'} on ${link('general-ledger', 'General ledger')}.`,
      c.prior_year_open && `Fiscal year ${YE.fy - 1} has revenue or spending that was never closed. Close it first.`,
      +c.drafts > 0 && `${c.drafts} journal ${+c.drafts === 1 ? 'entry' : 'entries'} dated in the year ${+c.drafts === 1 ? 'is' : 'are'} still a draft. See ${link('journal', 'the journal')}.`,
      +c.funds_out_of_balance > 0 && `A fund is out of balance. See ${link('journal', 'the journal')}.`,
      c.fund_balance_object_ok === false && `The closing account is set to object ${esc(c.fund_balance_object)}, which is not a fund balance object.`].filter(Boolean);
    const total = entries.reduce((n, e) => n + Number(e.to_fund_balance || 0), 0);
    main().innerHTML = head('Year end', 'Closing a fiscal year moves each fund\'s revenue less its spending into fund balance, so the new year starts from the old year\'s ending balances.',
        c.closed ? `<button class="ghost" id="yereopen">Reopen fiscal year ${YE.fy}</button>` : `<button class="primary" id="yeclose">Review and close fiscal year ${YE.fy}</button>`) +
      `<div class="card"><div class="pad" style="display:flex;gap:16px;flex-wrap:wrap;align-items:end">
         <label>Fiscal year <select id="yefy">${opts([fy(), fy() - 1, fy() - 2, fy() - 3].map(String), String(YE.fy))}</select></label>
         <span class="small">${c.starts ? `${day(c.starts)} to ${day(c.ends)}` : ''} ${c.closed ? pill('Closed', 'ok') : stops.length ? pill(`${stops.length} in the way`, 'bad') : pill('Ready to close', 'ok')}</span></div>
       ${c.closed && rec0 ? `<p class="small pad">Closed ${when(rec0.closed_at)} by ${esc(P[rec0.closed_by] || 'someone')}${rec0.note ? `: ${esc(rec0.note)}` : ''}. ${money(rec0.to_fund_balance, true)} went to fund balance in ${(rec0.entries || []).map(e => esc(e)).join(', ')}.</p>` : ''}
       ${!c.closed && stops.length ? `<ul class="small pad">${stops.map(x => `<li>${x}</li>`).join('')}</ul>` : ''}
       <p class="muted small pad">${esc(SOURCES.fasrgClosing.text)} <span class="muted">(${esc(SOURCES.fasrgClosing.cite)}, read ${day(SOURCES.fasrgClosing.verified)})</span></p></div>` +
      (c.closed ? '' : card('Before the close', `<table><thead><tr><th scope="col">Before the close</th><th scope="col">Where it stands</th><td></td></tr></thead><tbody>
          <tr><td><b>Audit adjustments</b><br><span class="muted small">Entries dated ${day(c.ends)}, allowed into the closed last month while the adjusting period is open.</span></td>
              <td>${c.adjusting_open ? pill('Adjusting period open', 'ok') : pill('Not open')}</td>
              <td class="num">${c.adjusting_open ? `<button class="ghost sm" id="yeadj">New adjusting entry</button>` : `<button class="ghost sm" id="yeopenadj">Open the adjusting period</button>`}</td></tr>
          <tr><td><b>Received, not invoiced</b><br><span class="muted small">Goods that arrived by year end with no invoice yet are that year's spending. Each reverses on the first open day of the new year.</span></td>
              <td>${accN ? `${accN} ${accN === 1 ? 'order' : 'orders'}, ${money(acc.total, true)}` : pill('None', 'ok')}</td>
              <td class="num">${accN ? `<button class="ghost sm" id="yeaccrue">Review and accrue</button>` : ''}</td></tr>
          <tr><td><b>Purchase orders still open</b><br><span class="muted small">${lapse ? 'This district lets open encumbrances lapse at year end.' : 'This district carries open encumbrances into the new year.'}</span></td>
              <td>${rollN ? `${rollN} ${rollN === 1 ? 'order' : 'orders'}, ${money(roll.total, true)}` : pill('None', 'ok')}</td>
              <td class="num">${rollN ? `<button class="ghost sm" id="yeroll">Review and ${lapse ? 'release' : 'carry forward'}</button>` : ''}</td></tr>
        </tbody></table>`) +
      card(`What closing fiscal year ${YE.fy} would post`,
        entries.length ? entries.map(e => `<h3 class="pad" style="margin-top:16px;font-size:15px">Fund ${esc(e.fund)}: ${money(Math.abs(e.to_fund_balance), true)} ${Number(e.to_fund_balance) >= 0 ? 'to' : 'out of'} fund balance</h3>` +
          table(e.lines, [
            { h: 'Account', html: l => `<b>${esc(l.account_key)}</b> <span class="muted">${esc(l.account_name || '')}</span>` },
            { h: 'Debit', num: true, v: l => Number(l.debit) ? money(l.debit, true) : '' },
            { h: 'Credit', num: true, v: l => Number(l.credit) ? money(l.credit, true) : '' }], { search: false, limit: 500 })).join('') +
          `<p class="muted small pad">Nothing here is posted. This is what the close would write, dated ${day(c.ends)}, one entry per fund.</p>`
        : '<p class="pad">No revenue or spending is waiting to be closed for this year.</p>')) +
      card('Closed years', table(years, [
        { h: 'Fiscal year', html: y => `<b>${y.fiscal_year}</b>` }, { h: 'Status', html: y => status(y.status) },
        { h: 'Closed', v: y => when(y.closed_at) }, { h: 'By', v: y => P[y.closed_by] || '—' },
        { h: 'To fund balance', num: true, v: y => money(y.to_fund_balance, true) },
        { h: 'Note', v: y => y.status === 'Reopened' ? `Reopened: ${y.reopen_reason || ''}` : (y.note || '') }], { search: false, empty: 'No year has been closed yet.' }));
    const again = () => pages['Year end']();
    $('#yefy')?.addEventListener('change', e => { YE.fy = +e.target.value; again(); });
    bind('#yeclose', 'click', () => decide(`Close fiscal year ${YE.fy}`, {
      facts: [['Fiscal year', `${YE.fy}: ${day(c.starts)} to ${day(c.ends)}`], ['Funds', String(entries.length)], ['To fund balance', money(total, true)],
              ['Closes into', `Object ${c.fund_balance_object}`], ['Months still open', String(open.length)], ['Drafts in the year', String(c.drafts ?? 0)]],
      rec: stops.length ? { verdict: 'Not yet', tone: 'bad', summary: stops[0].replace(/<[^>]+>/g, ''), reasons: stops.map(x => ({ ok: false, text: x.replace(/<[^>]+>/g, '') })) }
        : { verdict: 'Close the year', tone: 'ok', summary: `Every month is closed and nothing is in the way. ${entries.length} ${entries.length === 1 ? 'entry' : 'entries'} will post, dated ${day(c.ends)}.`,
            reasons: [{ ok: true, text: 'Every month of the year is closed.' }, { ok: true, text: 'No draft entries are dated in the year.' }, { ok: true, text: 'Every fund balances.' }] },
      basis: [SOURCES.fasrgClosing, SOURCES.fasrgFundBalance, fromSetting(fbRule, 'Fund balance object a year closes into'), SOURCES.ownwork].filter(Boolean),
      options: stops.length ? [] : [{ label: `Close fiscal year ${YE.fy}`, primary: true,
        what: 'Posts one closing entry per fund, dated the last day of the year. It can be reopened with a reason until the next year is closed.',
        when: 'the entries below the checklist are what you expect.',
        run: () => act('close_fiscal_year', { p_fiscal_year: YE.fy, p_dry_run: false }, r => `Fiscal year ${YE.fy} closed: ${money(r.to_fund_balance, true)} to fund balance.`) }] }));
    bind('#yeopenadj', 'click', () => act('open_adjusting_period', { p_fiscal_year: YE.fy }, `Adjusting period open for fiscal year ${YE.fy}.`));
    bind('#yeadj', 'click', () => formDialog(`Adjusting entry for fiscal year ${YE.fy}`, [
      { name: 'w', label: 'What it is for', required: true, full: true, placeholder: 'Auditor reclassification of legal fees' },
      { name: 'a1', label: 'Debit this account', type: 'select', options: accts.map(a => ({ value: a.key, label: `${a.key} · ${a.name}` })) },
      { name: 'a2', label: 'Credit this account', type: 'select', options: accts.map(a => ({ value: a.key, label: `${a.key} · ${a.name}` })) },
      { name: 'm', label: 'Amount', type: 'number', step: '0.01', min: 0.01, required: true }], 'Save draft',
      d => act('create_adjusting_entry', { p_fiscal_year: YE.fy, p_description: d.w, p_lines: [{ account: d.a1, debit: +d.m }, { account: d.a2, credit: +d.m }] },
               r => `${r.id} saved as a draft, dated ${day(c.ends)}. Someone else posts it on the Journal screen.`),
      'Whoever writes an adjusting entry cannot post it, and whoever prepared one cannot close the year.'));
    bind('#yeaccrue', 'click', () => decide(`Accrue goods received and not invoiced, fiscal year ${YE.fy}`, {
      facts: [['Orders', String(accN)], ['Total', money(acc.total, true)], ...acc.orders.slice(0, 6).map(o => [o.po, `${money(o.amount, true)} · ${o.vendor || ''} · received ${day(o.received)}`])],
      rec: c.adjusting_open ? { verdict: 'Accrue them', tone: 'ok', summary: `Each is posted as fiscal year ${YE.fy} spending and as accrued expenditures, and taken back out on the first open day of the new year.`,
              reasons: [{ ok: true, text: 'Each order was received on or before the last day of the year.' }, { ok: true, text: 'No invoice for it reached the journal by then.' }] }
        : { verdict: 'Not yet', tone: 'bad', summary: 'Open the adjusting period first. The accrual is dated the last day of the year, in a month that is closed.', reasons: [{ ok: false, text: 'The adjusting period is not open.' }] },
      basis: [SOURCES.fasrgAccrual, SOURCES.ownwork],
      options: c.adjusting_open ? [{ label: 'Post the accrual', primary: true, what: 'Posts one entry per order dated the last day of the year, and its reversal in the new year.', when: 'the orders above are the ones received without an invoice.',
        run: () => act('accrue_received_not_invoiced', { p_fiscal_year: YE.fy, p_dry_run: false }, r => `${r.accrued} accrued, ${money(r.total, true)}. Reverses ${day(r.reverses_on)}.`) }] : [] }));
    bind('#yeroll', 'click', () => decide(`Purchase orders still open at the end of fiscal year ${YE.fy}`, {
      facts: [['Orders', String(rollN)], ['Open encumbrance', money(roll.total, true)], ['District rule', lapse ? 'Let them lapse' : 'Carry them into the new year'],
              ...roll.orders.slice(0, 6).map(o => [o.po, `${money(o.amount, true)} · ${o.vendor || ''} · ${o.status}`])],
      rec: c.ended ? { verdict: lapse ? 'Release them' : 'Carry them forward', tone: 'ok',
              summary: lapse ? `The encumbrances are released from fiscal year ${YE.fy}. Each order stays open and unfunded until purchasing cancels it or it is funded again.`
                             : `Each encumbrance is closed in fiscal year ${YE.fy} and recorded again in ${YE.fy + 1}, against that year's budget.`,
              reasons: [{ ok: true, text: `Fiscal year ${YE.fy} has ended.` }, { ok: null, text: 'Cancel any order that is no longer wanted before doing this.' }] }
        : { verdict: 'Not yet', tone: 'bad', summary: `Fiscal year ${YE.fy} has not ended.`, reasons: [{ ok: false, text: 'Open orders are carried only after the year ends.' }] },
      basis: [SOURCES.fasrgEncumbrances, fromSetting(poRule, 'Purchase orders still open at year end'), SOURCES.ownwork].filter(Boolean),
      options: c.ended ? [{ label: lapse ? 'Release the encumbrances' : 'Carry them forward', primary: true, what: 'Writes to the budget ledger for both years. It does not change any order.', when: 'every order above is still wanted.',
        run: () => act('roll_open_purchase_orders', { p_fiscal_year: YE.fy, p_dry_run: false }, r => lapse ? `${r.lapsed} released.` : `${r.carried} carried into ${YE.fy + 1}.`) }] : [] }));
    bind('#yereopen', 'click', () => formDialog(`Reopen fiscal year ${YE.fy}`, [
      { name: 'why', label: 'Why it is being reopened', required: true, full: true, placeholder: 'Auditor adjustment to accrued payables' }], 'Reopen',
      d => act('reopen_fiscal_year', { p_fiscal_year: YE.fy, p_reason: d.why }, `Fiscal year ${YE.fy} reopened. Its closing entries were reversed.`),
      'Reopening reverses the closing entries so the year can be corrected and closed again. The reason stays on the record.'));
  },
};
export default pages;
