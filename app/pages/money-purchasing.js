// Business and Finance: purchasing screens. Split from money.js so no screen file grows past the size budget (app/tests/budget.test.mjs).
import { sigButton } from '../sigsend.js';
import { $, main, esc, money, big, num, day, when, sel, act, bind, toast, pill, status, bar, table, kpis, head, card, tabs, records, peopleNames, formDialog, closeDialog, sb, decide, openDialog, rpc, toRows, fileDocument } from '../ui.js';
import { addPapers } from '../papers.js';
import { SOURCES, fromSetting } from '../sources.js';
import { LOOK, fy, rules, amt, reason, soft } from './money.js';

let reqTab = 'All';
const lines = () => import('../order-lines.js');   // orders made of lines (0379), loaded when one is opened

// UX-01: the requester says what, where and paid from what; the district's coding rules pick the account, and the
// review step shows it with the rule's reason. With no rule, nothing is guessed: finance codes it.
// Scan a document (app/doc-scan.js) opens the same form from a quote: pre carries its vendor and amount, and what to do after.
export async function newRequisition(R, pre = {}) {
  const [units, rulesList] = await Promise.all([sel('org_units', 'id,name,kind', q => q.eq('kind', 'department').order('name')),
    soft(sel('coding_rules', 'category,organization,funding', q => q.eq('active', true)), [])]);
  const cats = [...new Set(rulesList.map(r => r.category))].sort(), funds = [...new Set(['Local', ...rulesList.map(r => r.funding).filter(Boolean)])];
  formDialog('New requisition', [
    { name: 't', label: 'What is it for', required: true, full: true, placeholder: 'HVAC filters for spring PM' },
    { name: 'c', label: 'What are you buying', type: 'select', options: [...cats.map(c => ({ value: c, label: c })), { value: 'Something else', label: 'Something else' }] },
    { name: 'o', label: 'Where is it for', type: 'select', options: [{ value: '', label: 'The whole department' }, ...R.$list('location').map(l => ({ value: l.key, label: l.name }))] },
    { name: 'f', label: 'Paid from', type: 'select', options: funds.map(f => ({ value: f, label: f === 'Local' ? 'The department budget' : f })) },
    { name: 'd', label: 'Department', type: 'select', options: units.map(u => ({ value: u.id, label: u.name })), value: 'maintenance' },
    { name: 'v', label: 'Vendor', type: 'select', value: pre.vendor, options: R.$list('vendor').map(v => ({ value: v.key, label: v.name })) },
    { name: 'm', label: 'Amount', type: 'number', step: '0.01', min: 0.01, value: pre.amount, required: true }],
    'Review', async d => {
      const p = await rpc('propose_account', { p_category: d.c, p_org: d.o || null, p_funding: d.f }).catch(() => ({ found: false, why: '' }));
      decide(`Review: ${d.t}`, {
        facts: [['Buying', esc(d.c)], ['For', esc(d.o ? R.$list('location').find(l => l.key === d.o)?.name || d.o : 'The whole department')], ['Paid from', esc(d.f)],
                ['Vendor', esc(R.$name(R.$list('vendor').find(v => v.key === d.v)?.id))], ['Amount', money(+d.m, true)],
                ['Account', p.found ? `<b>${esc(p.account_name || p.account)}</b> <span class="muted small">${esc(p.account)}</span>` : 'Accounts Payable will choose it']],
        rec: p.found ? { verdict: 'Send it', tone: 'ok', summary: 'The account comes from the district\'s coding rule. The contract, procurement and budget checks run when you send it.', reasons: [{ ok: true, text: p.why }] }
                     : { verdict: 'Send it to be coded', tone: 'warn', summary: p.why, reasons: [{ ok: null, text: 'Nothing is guessed. Accounts Payable codes it, then the usual checks run.' }] },
        options: [{ label: 'Send', primary: true, what: 'Submits the requisition.', run: async () => {
          try {
            const x = await rpc('submit_purchase_request', { p_title: d.t, p_department: d.d, p_category: d.c, p_organization: d.o || null, p_funding: d.f, p_vendor_key: d.v, p_amount: +d.m });
            closeDialog(); toast(`${x.id}: ${x.status}${x.note ? ' — ' + x.note : ''}`, x.status === 'Pending approval' || x.status === 'Needs coding' ? 'ok' : 'bad');
            if (pre.after) await pre.after(x); else await pages.Requisitions();
          } catch (e) { toast(e.message, 'bad'); }
        } }]
      });
    }, `You do not need an account code. Every request runs the contract, competitive-procurement and budget checks before anyone approves it.${pre.from ? ' ' + esc(pre.from) : ''}`);
}

const pages = {
  async Requisitions() {
    const [rows, R, P, S, budget] = await Promise.all([sel('requisitions', '*', q => q.order('created_at', { ascending: false })), records(LOOK), peopleNames(), rules(), sel('budget_status', '*', q => q.eq('fiscal_year', fy()))]);
    const T = ['All', 'Needs coding', 'Pending approval', 'PO issued', 'Returned', 'Stopped or held'];
    const shown = rows.filter(r => reqTab === 'All' || (reqTab === 'Stopped or held' ? /Stopped|Held/.test(r.status) : r.status === reqTab));
    main().innerHTML = head('Requisitions', 'Requests to buy. Each runs three checks in order: is there a contract with room left; would 12 months of spending with the vendor reach the district threshold in CH(LOCAL) or the state competitive threshold (Tex. Educ. Code § 44.031(a)); and is there budget.',
        '<button class="ghost" id="newlines">New request with lines</button> <button class="primary" id="new">New requisition</button>') + tabs(T, reqTab) +
      table(shown, [{ h: 'Id', k: 'id' }, { h: 'What', html: r => `<b>${esc(r.title)}</b><div class="muted small">${esc(R.$name(r.vendor))} · ${esc(R.$name(r.account))}</div>${r.lined ? `<button class="linkbtn" data-lines="${r.id}" aria-label="Lines of ${r.id}">See its lines</button>` : ''}` },
        { h: 'Requested by', v: r => P[r.requested_by] || '' }, { h: 'Amount', num: true, v: r => money(r.amount) }, { h: 'Status', html: r => status(r.status) },
        { h: 'Check result', html: r => `<span class="small">${esc(r.note || '')}</span>` },
        { h: '', html: r => r.status === 'Pending approval' ? `<button class="ghost sm" data-ok="${r.id}">Review</button>` : r.status === 'Needs coding' ? `<button class="ghost sm" data-coding="${r.id}">Code</button>` : r.status === 'Returned' ? `<button class="ghost sm" data-again="${r.id}">Fix and send again</button>` : '' }]);
    const again = () => pages.Requisitions();
    bind('[data-lines]', 'click', async (e, b) => (await lines()).showLines(b.dataset.lines, again));
    bind('#newlines', 'click', async () => (await lines()).requestLines(R, again));
    bind('[data-coding]', 'click', async (e, b) => { const r = rows.find(x => x.id === b.dataset.coding);   // UX-01
      if (r.lined) return (await lines()).codeLines(r.id, R, again);
      formDialog(`${r.id}: choose the account`, [
        { name: 'a', label: 'Account', type: 'select', options: R.$list('account_code').map(a => ({ value: a.key, label: `${a.name} (${a.key})` })) },
        { name: 'rule', label: `Make this the rule for ${r.buy_category || 'this kind of purchase'}${r.buy_organization ? ' at ' + r.buy_organization : ''}?`, type: 'select', full: true,
          options: [{ value: 'yes', label: 'Yes: code the next one like this without asking' }, { value: 'no', label: 'No: just this once' }] },
        { name: 'n', label: 'Why (requesters see it)', full: true, placeholder: 'Classroom supplies come from the instructional supplies line' }],
        'Code it', d => act('code_requisition', { p_req: r.id, p_account_key: d.a, p_make_rule: d.rule === 'yes', p_note: d.n || null }, x => `${r.id}: ${x.status}${x.rule ? ' · rule ' + x.rule + ' saved' : ''}`),
        `${esc(r.buy_category || '')}${r.buy_funding ? ', paid from ' + esc(r.buy_funding) : ''}. The contract, procurement and budget checks run on the account you choose. You cannot code your own request.`); });
    bind('[data-again]', 'click', async (e, b) => { const r = rows.find(x => x.id === b.dataset.again);
      if (r.lined) { const L = await lines(), x = await L.load(r.id); return x && L.requestLines(R, again, { ...x, why: r.note }); }
      formDialog(`${r.id}: fix and send again`, [{ name: 't', label: 'What is it for', value: r.title, required: true, full: true }, { name: 'm', label: 'Amount', type: 'number', step: '0.01', min: 0.01, value: r.amount, required: true }],
        'Send again', d => act('resubmit_requisition', { p_req: r.id, p_amount: +d.m, p_title: d.t }, x => `${r.id}: ${x.status}`), `Returned because: ${esc(r.note || '')}. The three checks run again when you send it.`); });
    bind('.tabs button', 'click', (e, b) => { reqTab = b.dataset.tab; pages.Requisitions(); });
    bind('[data-ok]', 'click', async (e, b) => {
      const r = rows.find(x => x.id === b.dataset.ok), line = budget.find(x => x.key === R.$key(r.account));
      const gaps = (await soft(rpc('vendor_compliance_gaps', { p_vendor: r.vendor }), [])).filter(g => g.required);   // BF-11
      const L = r.lined ? await lines() : null, X = L && await L.load(r.id), shares = X?.accounts || [];
      // With lines, each account is checked for its own share (0379); the one with the least left leads.
      const lefts = shares.map(a => ({ ...a, left: (z => z ? +z.available - +a.amount : null)(budget.find(x => x.key === a.key)) })).sort((a, b) => (a.left ?? 1e12) - (b.left ?? 1e12));
      const left = lefts.length ? lefts[0].left : line ? +line.available - +r.amount : null, district = amt(S.board_threshold), tight = lefts.length ? lefts[0].name : R.$name(r.account);
      const close = await (L || await lines()).closeOrders(r.id);
      decide(`${r.id}: ${r.title}`, {
        facts: [['Amount', money(r.amount, true)], ['Vendor', esc(R.$name(r.vendor))], ['Account', lefts.length > 1 ? lefts.map(a => `${esc(a.key)} ${money(a.amount, true)}`).join('<br>') : esc(R.$name(r.account))], ['Requested by', esc(P[r.requested_by] || '')],
          ['Budget left after this', left == null ? 'No budget line found' : money(left)], ['Contract', r.contract ? esc(R.$key(r.contract)) : 'None on file'],
          ['Vendor paperwork', gaps.length ? esc(gaps.map(g => g.sentence).join(' ')) : 'Nothing the district requires is missing']],
        rec: left != null && left < 0
          ? { verdict: 'Do not approve yet', tone: 'bad', summary: 'The account would be overspent. Ask for a budget transfer first.', reasons: [{ ok: false, text: `${money(-left)} over what is available in ${tight}.` }] }
          : { verdict: 'Approve', tone: 'ok', summary: 'It passed the contract, procurement and budget checks when it was submitted.',
              reasons: [{ ok: true, text: r.note || 'All three checks passed.' }, { ok: left != null, text: left == null ? 'No budget line was found for this account this year.' : `${money(left)} stays available in the account.` },
                { ok: null, text: 'Your own approval limit and the rule against approving your own request are checked when you approve.' }] },
        basis: [SOURCES.tec44031, fromSetting(S.board_threshold, district ? `District threshold ${money(district)}` : ''), ...(gaps.length ? [SOURCES.lgc176, SOURCES.gc2252908, SOURCES.irsW9] : []), SOURCES.ownwork],
        options: [{ label: 'Approve', primary: true, what: 'Issues the purchase order and reserves the budget.', when: 'the purchase is needed and the facts above are right.',
          run: () => act('approve_requisition', { p_req: r.id }, x => `${x.po || 'PO'} issued`) },
          { label: 'Return to requester', what: 'Sends it back with your reason. The requester can fix it and send it again.', when: 'the amount, vendor or description needs to change.',
            run: () => reason(`${r.id}: return to requester`, 'What needs to change', why => act('decide_requisition', { p_req: r.id, p_decision: 'Returned', p_reason: why }, 'Returned to the requester')) },
          { label: 'Deny', what: 'Closes the request. It cannot be sent again.', when: 'the purchase should not happen.',
            run: () => reason(`${r.id}: deny`, 'Why it is denied', why => act('decide_requisition', { p_req: r.id, p_decision: 'Denied', p_reason: why }, 'Denied')) }],
      });
      const more = `${X ? `<h3 class="dh">Lines</h3>${L.linesTable(X)}` : ''}${close}`;
      if (more) $('#dlg .choices')?.previousElementSibling?.insertAdjacentHTML('beforebegin', more);
      addPapers('requisition', r.id);   // UX-08
    });
    bind('#new', 'click', () => newRequisition(R));
  },

  async 'Purchase orders'() {
    const [rows, R, P, terms] = await Promise.all([sel('purchase_orders', '*', q => q.order('issued_at', { ascending: false })), records(LOOK), peopleNames(),
      soft(sel('contract_terms', 'contract,board_action,method,nte'), [])]);
    const [changes, rels] = await Promise.all([soft(sel('po_change_orders', '*'), []), soft(sel('po_releases', '*'), [])]);   // BF-14
    const board = c => terms.find(t => t.contract === c);   // UX-08: an order under a board-approved contract shows the board item
    main().innerHTML = head('Purchase orders', 'Approving a requisition issues the PO and encumbers the budget. Receiving is done by the requesting department, never by the approver.') +
      kpis([{ label: 'Issued, not received', value: toRows(rows.filter(r => r.status === 'Issued').length) }, { label: 'Received', value: toRows(rows.filter(r => r.status === 'Received').length) },
            { label: 'Open value', value: toRows(big(rows.filter(r => r.status === 'Issued').reduce((a, r) => a + +r.amount, 0))) }]) +
      table(rows, [{ h: 'PO', html: r => r.lined ? `<button class="linkbtn" data-lines="${r.id}" aria-label="Lines of ${r.id}">${r.id}</button>` : esc(r.id) }, { h: 'Vendor', v: r => R.$name(r.vendor) }, { h: 'Account', v: r => R.$name(r.account) },
        { h: 'Contract', html: r => r.contract ? `${esc(R.$key(r.contract))}${board(r.contract)?.board_action ? `<div class="muted small">Board item ${esc(board(r.contract).board_action)}</div>` : ''}` : '' },
        { h: 'Amount', num: true, v: r => money(r.amount, true) }, { h: 'Issued', v: r => day(r.issued_at) },
        { h: 'Approved by', v: r => P[r.issued_by] || '' }, { h: 'Status', html: r => status(r.status) },
        { h: '', html: r => r.status === 'Issued' ? `<button class="ghost sm" data-rcv="${r.id}">Receive</button> <button class="ghost sm" data-chg="${r.id}">Change</button> `
            + (r.lined ? '' : r.blanket ? `<button class="ghost sm" data-rel="${r.id}">Release</button>` : `<button class="ghost sm" data-blk="${r.id}">Make blanket</button>`) : r.received_at ? `<span class="small muted">${day(r.received_at)}</span>` : '' }]) +
      (changes.length || rels.length ? card('Change orders and releases', table([...changes.map(c => ({ ...c, what: 'Change order', amt: c.difference, when: c.approved_at, who: c.approved_by, note: c.reason })),
          ...rels.map(r => ({ ...r, what: 'Release', amt: r.amount, when: r.released_at, who: r.released_by, note: r.description }))].sort((a, b) => (b.when > a.when) - (b.when < a.when)),
        [{ h: 'Id', k: 'id' }, { h: 'Order', k: 'po' }, { h: '', k: 'what' }, { h: 'Amount', num: true, v: x => (x.what === 'Change order' && +x.amt > 0 ? '+' : '') + money(x.amt, true) },
         { h: 'Why', k: 'note' }, { h: 'By', v: x => P[x.who] || '' }, { h: 'When', v: x => day(x.when) }], { search: false })) : '');
    bind('[data-blk]', 'click', (e, b) => formDialog(`${b.dataset.blk}: make a blanket order`, [{ name: 'e', label: 'Ends', type: 'date', required: true }], 'Make blanket',
      d => act('make_blanket_po', { p_po: b.dataset.blk, p_ends: d.e }, 'It is a blanket order now'), 'The whole amount stays encumbered. The department releases against it, never past the total.'));
    bind('[data-rel]', 'click', (e, b) => formDialog(`${b.dataset.rel}: release`, [{ name: 'a', label: 'Amount', type: 'number', step: '0.01', min: 0.01, required: true },
      { name: 'w', label: 'What it is for', required: true, full: true }], 'Release', d => act('release_against_blanket', { p_po: b.dataset.rel, p_amount: +d.a, p_description: d.w }, x => `${x.id}: ${money(x.left, true)} left`)));
    const again = () => pages['Purchase orders']();
    bind('[data-lines]', 'click', async (e, b) => (await lines()).showLines(b.dataset.lines, again));
    bind('[data-chg]', 'click', async (e, b) => { const r = rows.find(x => x.id === b.dataset.chg);
      if (r.lined) return (await lines()).changeLines(r.id, again);
      formDialog(`${r.id}: change order`, [{ name: 'a', label: 'New amount', type: 'number', step: '0.01', min: 0.01, required: true, value: r.amount },
        { name: 'w', label: 'Why it changes', required: true, full: true }, { name: 'd', label: 'Date agreed', type: 'date', required: true, value: new Date().toISOString().slice(0, 10) }], 'Approve the change',
        d => act('change_po_amount', { p_po: r.id, p_new_amount: +d.a, p_reason: d.w, p_on: d.d }, x => `${x.id}: the encumbrance moved by ${money(x.difference, true)}`),
        `${esc(SOURCES.tec440411.cite)}: ${esc(SOURCES.tec440411.text)} A month that is closed cannot take the change.`); });
    // UX-07: receive on a phone. A photo of the packing slip is filed with the order, then the order is received.
    bind('[data-rcv]', 'click', async (e, b) => { const po = b.dataset.rcv;
      if (rows.find(x => x.id === po)?.lined) return (await lines()).receiveLines(po, again);
      formDialog(`Receive ${po}`, [
        { name: 'slip', label: 'Photo of the packing slip', type: 'file', accept: 'image/*,application/pdf', capture: 'environment', full: true },
        { name: 'n', label: 'Anything short, damaged or wrong?', full: true, placeholder: 'All here' }], 'Receive',
        async d => {
          try {
            if (d.slip && d.slip.size) await fileDocument(d.slip, { title: `Packing slip, ${po}`, kind: 'packing_slip', links: [{ kind: 'purchase_order', id: po }] });
            await act('receive_po', { p_po: po, p_note: d.n || 'All here' }, d.slip?.size ? 'Received, with the packing slip filed. Accounts Payable can match the invoice' : 'Received; Accounts Payable can match the invoice');
          } catch (err) { toast(err.message, 'bad'); }
        }, 'The photo is kept with the order, so whoever matches the invoice can see what arrived.'); });
  },

  async Vendors() {
    const [rows, VP, VC, req, P] = await Promise.all([sel('vendor_status', '*', q => q.order('name')), soft(sel('vendor_profiles', 'vendor,payment_method,remittance_email,payment_hold'), []),
      soft(sel('vendor_compliance', '*'), []), soft(sel('settings', 'key,value', q => q.eq('key', 'vendor_compliance_required')), []), peopleNames()]);
    const VB = await soft(sel('vendor_bank_details', '*', q => q.order('entered_at', { ascending: false })), []);   // BF-10a
    const ITEMS = [['w9', 'W-9'], ['insurance', 'Insurance certificate'], ['conflict_disclosure', 'Conflict of interest disclosure'], ['interested_parties', 'Certificate of interested parties']];
    const need = Array.isArray(req?.[0]?.value) ? req[0].value : [], today = new Date().toISOString().slice(0, 10);
    const fileOf = id => Object.fromEntries(VC.filter(c => c.vendor === id).map(c => [c.kind, c]));
    const gapsOf = id => { const f = fileOf(id); return need.filter(k => !f[k] || f[k].status === 'Missing' || (f[k].status === 'On file' && f[k].expires && f[k].expires < today)); };
    const V = await records(['vendor']), vid = k => V.$list('vendor').find(x => x.key === k)?.id, prof = k => VP.find(x => x.vendor === vid(k)) || {};
    const METHOD = { check: 'Check', ach: 'ACH', card: 'Card' };
    main().innerHTML = head('Vendors', 'Compliance on file and twelve months of orders. Spending that would reach the district threshold (CH(LOCAL)) or the state competitive threshold (Tex. Educ. Code § 44.031(a)) without a contract holds the requisition.',
        '<button class="primary" id="add">Add vendor</button>') +
      table(rows, [{ h: 'Vendor', html: v => `<b>${esc(v.name)}</b> <span class="muted">${esc(v.key)}</span>` }, { h: 'How we buy', k: 'basis' },
        { h: 'W-9', html: v => v.w9_on_file ? pill('On file', 'ok') : pill('Missing', 'bad') }, { h: 'CIQ', html: v => v.ciq_on_file ? pill('On file', 'ok') : pill('Missing', 'warn') },
        { h: 'Contracts', k: 'active_contracts', num: true }, { h: 'POs, 12 months', num: true, v: v => money(v.po_12mo) },
        { h: 'Paid by', html: v => `<button class="linkbtn" data-pm="${esc(v.key)}">${METHOD[prof(v.key).payment_method] || 'Check'}</button>` },
        { h: 'Bank', html: v => { const b = VB.find(x => x.vendor === vid(v.key) && x.status !== 'Superseded');
          return `<button class="linkbtn" data-bank="${esc(v.key)}">${prof(v.key).payment_hold ? pill('Held', 'bad') : b ? `${pill('Verified', 'ok')} <span class="muted small">ending ${esc(b.last4)}</span>` : prof(v.key).payment_method === 'ach' ? pill('None', 'bad') : 'None'}</button>`; } },
        { h: 'Paperwork', html: v => { const g = gapsOf(vid(v.key)); return `<button class="linkbtn" data-file="${esc(v.key)}">${g.length ? pill(`${g.length} missing`, 'bad') : need.length ? pill('Complete', 'ok') : 'View'}</button>`; } },
        { h: '', html: v => v.exempt ? pill('Exempt') : '' }]);
    // BF-11: the vendor's file. Recording and verifying are two people; the law behind each item is not yet checked.
    bind('[data-file]', 'click', (e, b) => {
      const key = b.dataset.file, f = fileOf(vid(key));
      openDialog(`${key}: paperwork`, table(ITEMS.map(([k, label]) => ({ k, label, c: f[k] })), [
          { h: 'Item', html: x => `<b>${esc(x.label)}</b>${need.includes(x.k) ? ' <span class="muted small">required by the district</span>' : ''}` },
          { h: 'Status', html: x => !x.c ? pill('Not on file', need.includes(x.k) ? 'bad' : 'warn') : x.c.status === 'On file' && x.c.expires && x.c.expires < today ? pill(`Expired ${day(x.c.expires)}`, 'bad') : status(x.c.status) },
          { h: 'Expires', v: x => x.c?.expires ? day(x.c.expires) : '' },
          { h: 'Details', v: x => [x.c?.tax_id_last4 ? `Tax id ending ${x.c.tax_id_last4}` : '', x.c?.tax_classification || '', x.c?.note || ''].filter(Boolean).join(' · ') },
          { h: 'Verified', html: x => x.c?.verified_by ? esc(P[x.c.verified_by] || 'Yes') : x.c?.status === 'On file' ? `<button class="ghost sm" data-verify="${x.k}">Verify</button>` : '' }], { search: false, download: false }) +
        `<p class="small pad">${pill('Pause and confirm', 'warn')} Which of these the law requires from which vendors has not been checked: ${[SOURCES.lgc176, SOURCES.gc2252908, SOURCES.irsW9].map(x => esc(x.cite)).join('; ')}. The district's own list decides what counts as missing.</p>
         <p class="pad"><button class="ghost sm" id="vcrec">Record an item</button></p>`);
      bind('[data-verify]', 'click', (e2, x) => act('verify_vendor_compliance', { p_vendor_key: key, p_kind: x.dataset.verify }, 'Verified'));
      bind('#vcrec', 'click', () => formDialog(`${key}: record an item`, [
        { name: 'k', label: 'Item', type: 'select', options: ITEMS.map(([value, label]) => ({ value, label })) },
        { name: 's', label: 'Status', type: 'select', options: ['On file', 'Missing', 'Not required'].map(x => ({ value: x, label: x })) },
        { name: 'x', label: 'Expires', type: 'date' }, { name: 'l4', label: 'Tax id, last four digits (W-9)', placeholder: '4417', maxlength: 4 },
        { name: 'tc', label: 'Tax classification (W-9)' }, { name: 'n', label: 'Note', full: true }], 'Save',
        d => act('save_vendor_compliance', { p_vendor_key: key, p_kind: d.k, p_status: d.s, p_expires: d.x || null, p_tax_id_last4: d.l4 || null, p_tax_classification: d.tc || null, p_note: d.n || null }, 'Saved. Someone else in Purchasing verifies it.'),
        'Never enter a whole tax id. It is deliberately not stored anywhere in this system.'));
    });
    // BF-10a: bank details. One person enters them, which holds payment; a second person confirms with the vendor.
    bind('[data-bank]', 'click', (e, b) => {
      const key = b.dataset.bank, id = vid(key), hist = VB.filter(x => x.vendor === id), cur = hist.find(x => x.status !== 'Superseded'), hold = prof(key).payment_hold;
      openDialog(`${key}: bank details`, `<p class="pad">${pill('A changed bank account is the most common way a district is defrauded', 'warn')} A second person confirms it with the vendor by phone, using a number already on file, never one from the email or letter that asked for the change.</p>` +
        (hold ? `<p class="pad"><b>Payments are held.</b> ${esc(hold)}</p>` : '') +
        table(hist, [{ h: 'Bank', html: x => `<b>${esc(x.bank_name)}</b> <span class="muted small">${esc(x.account_type)} ending ${esc(x.last4)}</span>` },
          { h: 'Status', html: x => status(x.status) }, { h: 'Entered', v: x => `${P[x.entered_by] || ''} ${day(x.entered_at)}` },
          { h: 'Verified', v: x => x.verified_by ? `${P[x.verified_by] || ''} ${day(x.verified_at)}: ${x.how_confirmed || ''}` : '' }, { h: 'Note', k: 'note' }],
          { search: false, download: false, empty: 'No bank details. A vendor paid by check needs none.' }) +
        `<p class="pad"><button class="ghost sm" id="vbnew">Enter new details</button> ${cur?.status === 'Entered' ? '<button class="ghost sm" id="vbok">Verify</button>' : ''}</p>`);
      bind('#vbnew', 'click', () => formDialog(`${key}: new bank details`, [
        { name: 'bk', label: 'Bank', required: true }, { name: 't', label: 'Account type', type: 'select', options: [{ value: 'checking', label: 'Checking' }, { value: 'savings', label: 'Savings' }] },
        { name: 'l4', label: 'Account, last four digits', required: true, placeholder: '7731', maxlength: 4 }, { name: 'n', label: 'Where the change came from', full: true }], 'Save and hold payments',
        d => act('enter_vendor_bank_details', { p_vendor_key: key, p_bank_name: d.bk, p_account_type: d.t, p_last4: d.l4, p_note: d.n || null }, 'Saved. Payments to this vendor are held until someone else verifies the details.'),
        'Never enter a whole account or routing number. They are deliberately not stored anywhere in this system.'));
      bind('#vbok', 'click', () => formDialog(`${key}: verify bank details`, [
        { name: 'h', label: 'How the vendor confirmed them', required: true, full: true, placeholder: 'Called the number in the vendor file and spoke to their controller' }], 'Verify',
        d => act('verify_vendor_bank_details', { p_vendor_key: key, p_how_confirmed: d.h }, 'Verified. The hold is off.'),
        'You cannot verify details you entered, or for a vendor you created. The server checks.'));
    });
    bind('[data-pm]', 'click', (e, b) => { const p = prof(b.dataset.pm); formDialog(`How ${b.dataset.pm} is paid`, [
      { name: 'm', label: 'Paid by', type: 'select', value: p.payment_method || 'check', options: [{ value: 'check', label: 'Check' }, { value: 'ach', label: 'ACH' }, { value: 'card', label: 'Card' }] },
      { name: 'e', label: 'Remittance email', type: 'email', value: p.remittance_email || '', full: true }], 'Save',
      d => act('set_vendor_payment_method', { p_vendor_key: b.dataset.pm, p_method: d.m, p_remittance_email: d.e || null }, 'Saved'),
      'Bank details for ACH are entered and checked by two people separately. Remittance emails go out only if the district has them turned on.'); });
    bind('#add', 'click', () => formDialog('Add a vendor', [
      { name: 'k', label: 'Vendor number', required: true, placeholder: 'V-ACME' }, { name: 'n', label: 'Name', required: true },
      { name: 'w9', label: 'W-9 on file', type: 'select', options: [{ value: 'true', label: 'Yes' }, { value: 'false', label: 'No' }] },
      { name: 'ciq', label: 'Conflict of interest questionnaire', type: 'select', options: [{ value: 'true', label: 'On file' }, { value: 'false', label: 'Not on file' }] },
      { name: 'b', label: 'How the district buys from them', value: 'Cooperative contract', full: true }],
      'Save vendor', d => act('save_vendor', { p_key: d.k, p_name: d.n, p_w9: d.w9 === 'true', p_ciq: d.ciq === 'true', p_basis: d.b }, 'Vendor saved')));
  },

  async Contracts() {
    const [rows, R, coops, need] = await Promise.all([sel('contract_status', '*', q => q.order('ends')), records(['vendor']),
      soft(sel('cooperative_contracts', '*'), []), soft(sel('settings', 'value', q => q.eq('key', 'cooperative_documentation')), [])]);   // BF-14
    const checklist = Array.isArray(need[0]?.value) ? need[0].value : [];
    const coopOf = c => coops.find(x => x.contract === c.contract);
    main().innerHTML = head('Contracts', 'Board-approved limits and terms. A requisition under a contract is checked against what is left, and stops if it would go over or the contract has ended.',
        '<button class="ghost" id="coop">Add a cooperative contract</button> <button class="primary" id="add">Add contract</button>') +
      table(rows, [{ h: 'Contract', html: c => `<b>${esc(c.key)}</b><div class="small">${esc(c.what)}</div>` }, { h: 'Vendor', k: 'vendor' }, { h: 'Method', html: c => esc(c.method) + (coopOf(c) ? `<div class="muted small">${esc(coopOf(c).cooperative)} ${esc(coopOf(c).coop_contract_no)}</div>` : '') },
        { h: 'Board limit', num: true, v: c => money(c.nte) }, { h: 'Used', html: c => bar(c.used, c.nte) }, { h: 'Left', num: true, v: c => money(c.remaining) },
        { h: 'Term', v: c => `${day(c.starts)} – ${day(c.ends)}` }, { h: 'Board action', k: 'board_action' }, { h: '', html: c => status(c.state) },
        { h: '', html: c => sigButton({ title: `Contract ${c.key}: ${c.what}`, stack: 'procurement', kind: 'contract', id: c.key, ref: '#/business_office/contracts', why: 'The vendor and the district\'s authorized signer sign the contract.' }) }]);
    bind('#add', 'click', () => formDialog('Add a contract', [
      { name: 'k', label: 'Contract number', required: true }, { name: 'v', label: 'Vendor', type: 'select', options: R.$list('vendor').map(v => ({ value: v.key, label: v.name })) },
      { name: 'w', label: 'What it covers', required: true, full: true },
      { name: 'm', label: 'Method', type: 'select', options: ['Cooperative contract', 'Competitive sealed proposal', 'Invitation for bids', 'Request for qualifications', 'Interlocal agreement', 'Sole source'] },
      { name: 'n', label: 'Board-approved limit', type: 'number', required: true }, { name: 's', label: 'Starts', type: 'date', required: true }, { name: 'e', label: 'Ends', type: 'date', required: true },
      { name: 'b', label: 'Board action', required: true, placeholder: 'Minutes 2026-08-14 item 9' }, { name: 'sp', label: 'Spent before (from old system)', type: 'number', value: '0' }],
      'Save contract', d => act('save_contract', { p_key: d.k, p_vendor_key: d.v, p_what: d.w, p_method: d.m, p_nte: +d.n, p_starts: d.s, p_ends: d.e, p_board_action: d.b, p_spent_before: +d.sp || 0 }, 'Contract saved')));
    bind('#coop', 'click', () => formDialog('Add a cooperative contract', [
      { name: 'k', label: 'Contract number (ours)', required: true }, { name: 'v', label: 'Vendor', type: 'select', options: R.$list('vendor').map(v => ({ value: v.key, label: v.name })) },
      { name: 'w', label: 'What it covers', required: true, full: true }, { name: 'c', label: 'Cooperative', required: true, placeholder: 'BuyBoard' },
      { name: 'cn', label: 'Cooperative contract number', required: true }, { name: 'n', label: 'Board-approved limit', type: 'number', required: true },
      { name: 's', label: 'Starts', type: 'date', required: true }, { name: 'e', label: 'Ends', type: 'date', required: true }, { name: 'b', label: 'Board action', required: true },
      ...checklist.map((item, i) => ({ name: 'ck' + i, label: item, type: 'select', required: true, blank: 'Confirm', options: [{ value: 'yes', label: 'Confirmed' }] }))], 'Save',
      d => act('save_cooperative_contract', { p_key: d.k, p_vendor_key: d.v, p_what: d.w, p_cooperative: d.c, p_coop_contract_no: d.cn, p_nte: +d.n, p_starts: d.s, p_ends: d.e,
        p_board_action: d.b, p_checklist: checklist.filter((_, i) => d['ck' + i] === 'yes') }, 'Cooperative contract saved'),
      checklist.length ? 'The district\'s checklist for cooperative purchases is below. Confirm each item.' : `The district has not set what a cooperative purchase must document (Settings). ${esc(SOURCES.tec44031.cite)} allows an interlocal contract as a method.`));
  },

  // BF-13: quotes, bids and proposals. The method is the district's own words; the law's timing and award factors
  // are shown, not enforced. An award by the only person who scored is refused on the server.
  async Procurements() {
    const [sols, resp, scores, reqs, R, P, sets, micro, sat, evals] = await Promise.all([
      soft(sel('solicitations', '*', q => q.order('created_at', { ascending: false })), []), soft(sel('solicitation_responses', '*'), []),
      soft(sel('solicitation_scores', '*'), []), soft(sel('requisitions', 'id,title,amount,status,solicitation,vendor', q => q.eq('status', 'Held: procurement needed')), []),
      records(['vendor']), peopleNames(),
      soft(sel('settings', 'key,value,label', q => q.in('key', ['competitive_threshold', 'board_threshold', 'quotes_required_at', 'quotes_required_count'])), []),
      soft(rpc('federal_threshold', { p_kind: 'micro_purchase' }), null), soft(rpc('federal_threshold', { p_kind: 'simplified_acquisition' }), null),
      soft(sel('solicitation_evaluators', 'solicitation,person'), [])]);
    const setv = k => { const v = sets.find(x => x.key === k)?.value; return v == null ? null : +v; };
    const waiting = reqs.filter(r => !r.solicitation);
    const fed = (label, f) => `<li><b>${esc(label)}:</b> ${f?.amount == null ? 'not set' : money(f.amount)} <span class="muted small">${esc(f?.why || '')}</span></li>`;
    main().innerHTML = head('Procurements', 'Quotes, bids and proposals, from the held requisition to the board-approved contract. The method is the district\'s choice; the law\'s timing and award factors are shown beside each step.',
        '<button class="primary" id="newsol">Start a procurement</button>') +
      kpis([{ label: 'Requisitions waiting for a procurement', value: toRows(waiting.length), tone: waiting.length ? 'bad' : '' },
            { label: 'Open', value: toRows(sols.filter(x => x.status === 'Open').length) }, { label: 'Awarded, waiting for the board', value: toRows(sols.filter(x => x.status === 'Awarded').length) }]) +
      table(sols, [{ h: 'Procurement', html: x => `<b>${esc(x.id)}</b> ${esc(x.title)}<div class="muted small">${esc(x.method)}${x.federal ? ' · federal funds' : ''}${x.requisition ? ' · for ' + esc(x.requisition) : ''}</div>` },
        { h: 'Estimate', num: true, v: x => x.estimate ? money(x.estimate) : '' }, { h: 'Due', v: x => x.due_at ? day(x.due_at) : '' },
        { h: 'Responses', num: true, v: x => num(resp.filter(r => r.solicitation === x.id).length) },
        { h: 'Award', html: x => x.award_vendor ? `${esc(R.$name(x.award_vendor))} ${money(x.award_amount)}<div class="muted small">${esc(P[x.awarded_by] || '')}</div>` : '' },
        { h: '', html: x => status(x.status) }, { h: '', html: x => `<button class="ghost sm" data-sol="${esc(x.id)}">Open</button>` }],
        { empty: 'No procurements yet. A requisition held for one shows up above; start one from it.' }) +
      card('Thresholds', `<ul class="pad">
          <li><b>State competitive threshold:</b> ${money(setv('competitive_threshold') ?? 100000)} in the aggregate over 12 months <span class="muted small">(${esc(SOURCES.tec44031.cite)})</span></li>
          <li><b>District threshold:</b> ${setv('board_threshold') == null ? 'not set' : money(setv('board_threshold'))} <span class="muted small">(CH(LOCAL))</span></li>
          <li><b>Written quotes:</b> ${setv('quotes_required_at') == null ? 'not set by the district' : `${setv('quotes_required_count') ?? 'some'} quotes at ${money(setv('quotes_required_at'))} and above`} <span class="muted small">(shown, not enforced)</span></li>
          ${fed('Federal micro-purchase', micro)}${fed('Federal simplified acquisition', sat)}</ul>
        <p class="pad"><button class="ghost sm" id="attest">Attest a board policy</button> <button class="ghost sm" id="notice">Record the notice to the state</button></p>
        <p class="muted small pad">${esc(SOURCES.cfr200.cite)}: ${esc(SOURCES.cfr200.text)}</p>`);
    const vendors = R.$list('vendor').map(v => ({ value: v.key, label: v.name }));
    bind('#newsol', 'click', () => formDialog('Start a procurement', [
      { name: 'r', label: 'For a held requisition', type: 'select', options: [{ value: '', label: 'None' }, ...waiting.map(r => ({ value: r.id, label: `${r.id} ${r.title} (${money(r.amount)})` }))] },
      { name: 't', label: 'What is being bought', required: true, full: true }, { name: 'm', label: 'Method, as the district names it', required: true, placeholder: 'Invitation for bids' },
      { name: 'e', label: 'Estimated value', type: 'number', step: '0.01' }, { name: 'f', label: 'Paid with federal funds?', type: 'select', options: [{ value: 'no', label: 'No' }, { value: 'yes', label: 'Yes' }] }],
      'Start', d => act('start_solicitation', { p_title: d.t, p_method: d.m, p_requisition: d.r || null, p_estimate: d.e ? +d.e : null, p_federal: d.f === 'yes' }, x => `${x.id} started`),
      `The methods the law allows are in ${esc(SOURCES.tec44031.cite)}; which the district uses, and when, is its own policy.`));
    bind('#attest', 'click', () => formDialog('Attest a board policy', [
      { name: 'k', label: 'Threshold', type: 'select', options: [{ value: 'micro_purchase', label: 'Micro-purchase (federal funds)' }, { value: 'simplified_acquisition', label: 'Simplified acquisition (federal funds)' }] },
      { name: 'p', label: 'Board policy', required: true, placeholder: 'CH(LOCAL) adopted 2026-11-12' }], 'Attest',
      d => act('attest_threshold_policy', { p_kind: d.k, p_policy_reference: d.p }, 'Attested'), 'The chief over purchasing attests that the board adopted it. Upload the policy under Documents.'));
    bind('#notice', 'click', () => formDialog('Notice to the state', [{ name: 'd', label: 'Date sent', type: 'date', required: true }, { name: 'r', label: 'Reference', required: true }], 'Save',
      d => act('record_threshold_state_notice', { p_kind: 'micro_purchase', p_on: d.d, p_reference: d.r }, 'Recorded')));
    bind('[data-sol]', 'click', (e, b) => {
      const x = sols.find(s => s.id === b.dataset.sol), rs = resp.filter(r => r.solicitation === x.id), sc = scores.filter(r => r.solicitation === x.id);
      const open = x.status === 'Open';
      openDialog(`${x.id}: ${x.title}`, `<p>${esc(x.method)}${x.requisition ? ` · for ${esc(x.requisition)}` : ''} · ${status(x.status)}</p>
        <p class="small">Notices ${x.first_notice_on ? day(x.first_notice_on) : '—'} and ${x.second_notice_on ? day(x.second_notice_on) : '—'} · due ${x.due_at ? when(x.due_at) : '—'} · opened ${x.opened_at ? when(x.opened_at) : '—'}</p>
        <p class="muted small">${esc(SOURCES.tec44031g.cite)}: ${esc(SOURCES.tec44031g.text)}</p>
        <p class="small"><b>Evaluation committee:</b> ${esc(evals.filter(e => e.solicitation === x.id).map(e => P[e.person] || 'Evaluator').join(', ') || 'none yet')}
          <span class="muted">Until the award, bids and scores are read only by Purchasing and the committee, and each evaluator sees only their own scores.</span></p>` +
        table(rs, [{ h: 'Vendor', v: r => R.$name(r.vendor) }, { h: 'Amount', num: true, v: r => r.amount == null ? '' : money(r.amount, true) },
          { h: 'Received', html: r => when(r.received_at) + (x.due_at && r.received_at > x.due_at ? ' ' + pill('Late', 'bad') : '') },
          { h: 'Scores', html: r => sc.filter(s => s.vendor === r.vendor).map(s => `<div class="small">${esc(s.criterion)}: <b>${num(s.score)}</b> <span class="muted">${esc(P[s.scorer] || '')}</span></div>`).join('') }],
          { search: false, empty: 'No responses recorded.' }) +
        `<p class="muted small">${esc(SOURCES.tec44031b.cite)}: ${esc(SOURCES.tec44031b.text)}</p>
        <p class="formactions">${open ? '<button class="ghost sm" id="tl">Timeline</button> <button class="ghost sm" id="rsp">Record a response</button> <button class="ghost sm" id="cmt">Committee</button> <button class="ghost sm" id="scr">Score</button> <button class="ghost sm" id="awd">Award</button>' : ''}
          ${x.status === 'Awarded' ? '<button class="ghost sm" id="ctr">Record the board-approved contract</button>' : ''}
          ${['Open', 'Awarded'].includes(x.status) ? '<button class="ghost sm" id="cnl">Cancel</button>' : ''}</p>`, d => {
        const on = (id, fn) => d.querySelector(id)?.addEventListener('click', fn);
        const rv = rs.map(r => ({ value: R.$key(r.vendor), label: R.$name(r.vendor) }));
        on('#tl', () => formDialog(`${x.id}: timeline`, [{ name: 'a', label: 'First notice', type: 'date', value: x.first_notice_on || '' }, { name: 'b', label: 'Second notice', type: 'date', value: x.second_notice_on || '' },
          { name: 'c', label: 'Due', type: 'datetime-local', required: true }, { name: 'o', label: 'Opened', type: 'datetime-local' }], 'Save',
          f => act('save_solicitation_timeline', { p_id: x.id, p_first_notice_on: f.a || null, p_second_notice_on: f.b || null, p_due_at: new Date(f.c).toISOString(), p_opened_at: f.o ? new Date(f.o).toISOString() : null },
            r => (r.notes || []).join(' ') || 'Saved')));
        on('#rsp', () => formDialog(`${x.id}: response`, [{ name: 'v', label: 'Vendor', type: 'select', options: vendors }, { name: 'a', label: 'Amount', type: 'number', step: '0.01' },
          { name: 'r', label: 'Received', type: 'datetime-local', required: true }, { name: 'n', label: 'Note', full: true }], 'Save',
          f => act('record_solicitation_response', { p_id: x.id, p_vendor_key: f.v, p_amount: f.a ? +f.a : null, p_received_at: new Date(f.r).toISOString(), p_note: f.n || null }, r => r.late ? 'Saved. It came in after the deadline.' : 'Saved')));
        on('#cmt', () => formDialog(`${x.id}: evaluation committee`, [{ name: 'p', label: 'Add an evaluator', type: 'select',
          options: Object.entries(P).map(([id, n]) => ({ value: id, label: n })).sort((a, b) => a.label.localeCompare(b.label)) }], 'Add',
          f => act('add_solicitation_evaluator', { p_id: x.id, p_person: f.p }, 'Added to the committee'), 'Evaluators read the responses and score them. Anyone with a department role can sit on it.'));
        on('#scr', () => formDialog(`${x.id}: score`, [{ name: 'v', label: 'Response', type: 'select', options: rv }, { name: 'c', label: 'Criterion', required: true, placeholder: 'Purchase price' },
          { name: 's', label: 'Score', type: 'number', step: '0.01', min: 0, required: true }, { name: 'n', label: 'Note', full: true }], 'Save',
          f => act('score_solicitation_response', { p_id: x.id, p_vendor_key: f.v, p_criterion: f.c, p_score: +f.s, p_note: f.n || null }, 'Scored')));
        on('#awd', () => formDialog(`${x.id}: award`, [{ name: 'v', label: 'Award to', type: 'select', options: rv }, { name: 'a', label: 'Amount', type: 'number', step: '0.01', required: true },
          { name: 'n', label: 'Why this vendor', full: true }], 'Award',
          f => act('award_solicitation', { p_id: x.id, p_vendor_key: f.v, p_amount: +f.a, p_note: f.n || null }, 'Awarded'), 'If you are the only one who scored it, someone else awards it.'));
        on('#ctr', () => formDialog(`${x.id}: contract`, [{ name: 'k', label: 'Contract number', required: true }, { name: 'n', label: 'Board-approved limit', type: 'number', required: true },
          { name: 's', label: 'Starts', type: 'date', required: true }, { name: 'e', label: 'Ends', type: 'date', required: true }, { name: 'b', label: 'Board action', required: true, value: x.board_action || '' }], 'Save contract',
          f => act('record_solicitation_contract', { p_id: x.id, p_contract_key: f.k, p_nte: +f.n, p_starts: f.s, p_ends: f.e, p_board_action: f.b },
            r => r.released ? `Contract saved. ${r.requisition} is released for approval.` : 'Contract saved')));
        on('#cnl', () => reason(`${x.id}: cancel`, 'Why it is cancelled', why => act('cancel_solicitation', { p_id: x.id, p_note: why }, 'Cancelled')));
      });
      addPapers('solicitation', x.id);
    });
  },

  // BF-01. Every account the district codes money to, with its state account code and the class the object
  // code puts it in. Search matches any segment, the key or the name.
  async Inventory() {
    const [inv, R] = await Promise.all([sel('inventory', '*'), records(['item', 'location'])]);
    const low = inv.filter(r => +r.on_hand <= +r.reorder_point);
    main().innerHTML = head('Inventory', 'Stock by item and location. Parts issued to work orders come out automatically; at the reorder point Purchasing is told.', '<button class="primary" id="adj">Adjust stock</button>') +
      kpis([{ label: 'Items stocked', value: toRows(inv.length) }, { label: 'At or below reorder point', value: toRows(low.length), tone: low.length ? 'bad' : '' },
            { label: 'Value on hand', value: toRows(money(inv.reduce((a, r) => a + r.on_hand * r.unit_cost, 0))) }]) +
      table(inv.sort((a, b) => a.on_hand / (a.reorder_point || 1) - b.on_hand / (b.reorder_point || 1)), [
        { h: 'Item', html: r => `<b>${esc(R.$name(r.item))}</b> <span class="muted">${esc(R.$key(r.item))}</span>` }, { h: 'Location', v: r => R.$name(r.location) },
        { h: 'On hand', num: true, v: r => num(r.on_hand) }, { h: 'Reorder at', num: true, v: r => num(r.reorder_point) }, { h: 'Reorder qty', num: true, v: r => num(r.reorder_qty) },
        { h: 'Unit cost', num: true, v: r => money(r.unit_cost, true) }, { h: '', html: r => +r.on_hand <= +r.reorder_point ? pill('Reorder', 'bad') : pill('OK', 'ok') }]);
    bind('#adj', 'click', () => formDialog('Adjust stock', [
      { name: 'i', label: 'Item', type: 'select', options: R.$list('item').map(i => ({ value: i.key, label: i.name })) },
      { name: 'l', label: 'Location', type: 'select', options: R.$list('location').map(l => ({ value: l.key, label: l.name })), value: 'WH-MAIN' },
      { name: 'o', label: 'On hand (count)', type: 'number', required: true }, { name: 'rp', label: 'Reorder point', type: 'number', value: '0' },
      { name: 'rq', label: 'Reorder quantity', type: 'number', value: '0' }, { name: 'u', label: 'Unit cost', type: 'number', step: '0.01', value: '0' }],
      'Save count', d => act('set_inventory', { p_item_key: d.i, p_location_key: d.l, p_on_hand: +d.o, p_reorder_point: +d.rp, p_reorder_qty: +d.rq, p_unit_cost: +d.u }, 'Stock updated'),
      'Purchasing and warehouse staff (Specialist and above) adjust counts.'));
  },
};
export default pages;
