// Public Information Stack, phase 2 (0174): the overview, the list of requests, one request, and entering a request
// that arrived by mail, email, fax or in person. The original is shown as it arrived and cannot be edited; staff keep a
// working summary beside it. Phase 3 (0175): dates counted from the rules on the Legal screen, each read from Government Code
// chapter 552 with its subsection; the steps a person records on a request; the business-day calendar; and the legal
// administrator's readings. The screen holds no day count and decides nothing. No model is used.
import { main, esc, day, when, num, rpc, act, head, card, kpis, table, pill, bind, formDialog, fileDocument, toast } from '../ui.js';

const soft = async (p, d) => { try { const v = await p; return v ?? d; } catch { return d; } };
const SAMPLE = pill('Sample data', 'warn');
const qp = () => new URLSearchParams(location.hash.split('?')[1] || '');
const here = (view, params) => { const s = new URLSearchParams(params).toString(); return `#/public_information/${view}${s ? '?' + s : ''}`; };
const plural = (n, one, many) => `${num(n)} ${n === 1 ? one : many}`;
const noRole = title => { main().innerHTML = head(title, 'Your role does not include the Public Information Office.'); };
const TONE = { Received: 'warn', 'In progress': '', 'Awaiting requestor': 'warn', Closed: 'ok', Withdrawn: '' };
const state = r => pill(r.status, TONE[r.status] || '') + (r.close_reason && ['Closed', 'Withdrawn'].includes(r.status) ? `<div class="small muted">${esc(r.close_reason)}</div>` : '');
const age = n => n === 0 ? 'today' : n === 1 ? '1 day ago' : `${num(n)} days ago`;
const law = (cite, url) => cite ? (url ? `<a href="${esc(url)}" target="_blank" rel="noopener">${esc(cite)}</a>` : esc(cite)) : '';
const UNIT = { business_day: 'business days', calendar_day: 'calendar days' };
// The 10th business day, as every list shows it
const tenth = t => !t ? '' : t.state === 'not counted' ? '<span class="small muted">Not counted. Pause and confirm.</span>'
  : `${esc(day(t.due))}<div class="small">${t.state === 'met' ? pill(t.late ? 'Met late' : 'Met', t.late ? 'warn' : 'ok') : t.state === 'passed' ? pill('Passed, nothing recorded', 'bad')
    : t.state === 'ended' ? '<span class="muted">Closed</span>' : `<span class="muted">${plural(t.left, 'business day', 'business days')} left</span>`}</div>`;
const stands = d => d.state === 'not counted' ? `<span class="small muted">${esc(d.why || 'Not counted.')}</span>`
  : d.state === 'met' ? `${pill(d.late ? 'Done late' : 'Done', d.late ? 'warn' : 'ok')} <span class="small">${esc(d.met_by || '')}, ${esc(day(d.met_on))}</span>`
  : d.state === 'passed' ? pill(d.who === 'requestor' ? 'Passed, no answer recorded' : d.who === 'attorney general' ? 'Passed' : 'Passed, nothing recorded', d.who === 'district' && !d.optional ? 'bad' : 'warn')
  : d.state === 'ended' ? '<span class="small muted">The request was closed first.</span>'
  : `<span class="small">${plural(d.left, d.unit === 'business_day' ? 'business day' : 'day', d.unit === 'business_day' ? 'business days' : 'days')} left</span>`;
const WHOSE = { requestor: 'The requestor\'s', 'attorney general': 'The Attorney General\'s', 'third party': 'A third party\'s' };
const CHANNELS = ['Email', 'Mail', 'In person', 'Fax', 'Other'], DELIVERY = ['No preference stated', 'Electronic copies', 'Paper copies', 'Inspection in person'];
const OUTCOMES = ['Released in full', 'Released in part', 'No responsive information', 'Duplicate of another request', 'Other'];
// The browser's local date and time, for the "received" box
const nowLocal = () => { const d = new Date(Date.now() - new Date().getTimezoneOffset() * 60000); return d.toISOString().slice(0, 16); };

function intake(after) {
  formDialog('Enter a request', [
    { name: 'request_text', label: 'The request, in the requestor\'s own words', type: 'textarea', required: true, full: true, help: 'Type or paste it exactly as written. It cannot be edited after you save; your own summary goes elsewhere.' },
    { name: 'channel', label: 'How it arrived', type: 'select', required: true, options: CHANNELS },
    { name: 'received_at', label: 'When the district received it', type: 'datetime-local', required: true, value: nowLocal(), help: 'The day and time it reached the district, not when you are entering it.' },
    { name: 'late_entry_reason', label: 'If it arrived more than a day ago, why it is entered now', full: true },
    { name: 'requestor_name', label: 'Requestor\'s name (if given)', help: 'A requestor does not have to give a name.' },
    { name: 'requestor_organization', label: 'Organization (if given)' },
    { name: 'requestor_email', label: 'Email (if given)', type: 'email' }, { name: 'requestor_phone', label: 'Phone (if given)' },
    { name: 'requestor_address', label: 'Mailing address (if given)', full: true },
    { name: 'delivery', label: 'How they want the records', type: 'select', options: DELIVERY, value: DELIVERY[0] },
    { name: 'date_from', label: 'Records from (if stated)', type: 'date' }, { name: 'date_to', label: 'Records to (if stated)', type: 'date' }], 'Save the request',
    v => act('pir_intake', { p_fields: { ...v, received_at: v.received_at ? new Date(v.received_at).toISOString() : '' } },
      r => { after?.(r); return `Saved as ${r.tracking_no}. A legal hold is placed and the task is with the coordinator.`; }),
    'Do not ask why the records are wanted. Enter only what the requestor wrote.');
}

// ------------------------------------------------------------------ one request
async function requestPage(id) {
  const r = await soft(rpc('pir_request', { p_id: id }), null);
  if (!r || r.allowed === false) { main().innerHTML = head('Request', `That request is not available. <a href="${here('requests')}">All requests</a>`); return; }
  const q = r.requestor || {}, open = !['Closed', 'Withdrawn'].includes(r.status);
  main().innerHTML = head(r.tracking_no, `${pill(r.status, TONE[r.status] || '')} ${r.sample ? SAMPLE : ''} Received ${esc(when(r.received_at))} by ${esc(r.channel.toLowerCase())}, ${esc(age(r.age))}. <a href="${here('requests')}">All requests</a>`) +
    card('The request, as it arrived', `<blockquote>${esc(r.request_text).replace(/\n/g, '<br>')}</blockquote>
      <p class="small muted">This is the original. No one can edit it. Fingerprint (SHA-256): <code>${esc(r.fingerprint)}</code></p>
      <p class="small">${r.original ? `File of the original: <b>${esc(r.original.title)}</b> <span class="muted">${esc((r.original.sha256 || '').slice(0, 12))}</span>. It is attached once and not replaced.` : 'No file of the original is attached (the letter, the email or the counter form).'}
        ${r.late_entry_reason ? `<br>Entered late: ${esc(r.late_entry_reason)}` : ''}</p>`,
      !r.original && r.can_intake ? '<label class="small">Attach the original <input type="file" id="orig"></label>' : '') +
    card('Dates under chapter 552', table(r.dates || [], [
        { h: 'What', html: d => `<b>${esc(d.title)}</b>${WHOSE[d.who] ? ` ${pill(WHOSE[d.who] + ' date')}` : ''}${d.optional ? ` ${pill('Only if the district sues')}` : ''}
            <div class="small">${law(d.citation, d.url)}${d.reading === 'confirmed' ? ' · confirmed by the district\'s counsel' : d.state === 'not counted' ? '' : ' · not yet confirmed by the district\'s counsel'}</div>
            ${d.ways ? `<div class="small muted">Met by any of: ${d.ways.map(w => `${esc(w.kind.toLowerCase())} (${esc(w.citation.replace("Tex. Gov't Code ", ''))})`).join('; ')}.</div>` : ''}
            ${(d.conditions || []).map(c => `<div class="small">${c.ok === true ? 'On record' : c.ok === false ? '<b>Not on record</b>' : '<b>Confirm</b>'}: ${esc(c.text)} (${esc(c.citation.replace("Tex. Gov't Code ", ''))})</div>`).join('')}` },
        { h: 'Date', html: d => d.due ? `${d.wording ? `<span class="small muted">${esc(d.wording)}</span> ` : ''}<b>${esc(day(d.due))}</b>${d.extended ? ' <span class="small muted">with the 10 more days</span>' : ''}
            <div class="small muted">${esc(String(d.count))} ${UNIT[d.unit]} from ${esc(day(d.from))}</div>` : '<span class="muted">No date</span>' },
        { h: 'Where it stands', html: d => stands(d) + (d.who === 'requestor' && d.state === 'passed' && r.can_close && open ? ` <button data-wd="${esc(d.key)}">Record as withdrawn</button>` : '') }],
        { search: false }) +
      `<p class="small muted">Counted from ${esc((r.start?.basis || '').toLowerCase())}, ${esc(day(r.start?.day))}${r.start?.citation ? ` (${esc(r.start.citation)})` : ''}, in business days as
        <a href="${here('legal')}">the district's calendar</a> has them. A date is counted only from a rule read from the statute; see <a href="${here('legal')}">Legal</a>.
        This is not legal advice. Nothing here is decided by the software: a person records each step.</p>`,
      open && r.can_manage ? '<button id="step">Record a step</button>' : '') +
    card('Requestor', `<p><b>${esc(q.name || 'No name given')}</b>${q.organization ? ', ' + esc(q.organization) : ''}</p>
      <p class="small">${[q.email, q.phone, q.address].filter(Boolean).map(esc).join(' · ') || '<span class="muted">No contact details given. A requestor does not have to give any.</span>'}</p>
      <p class="small">Wants: ${esc(r.delivery.toLowerCase())}${r.date_from || r.date_to ? ` · Records ${r.date_from ? 'from ' + esc(day(r.date_from)) : ''} ${r.date_to ? 'to ' + esc(day(r.date_to)) : ''}` : ''}</p>`) +
    card('The office\'s working file', `<p>${r.summary ? esc(r.summary) : '<span class="muted">No working summary yet.</span>'}</p>
      <p class="small">Category: ${esc(r.category || 'not set')} · Coordinator: <b>${esc(r.coordinator_name || 'no one')}</b> · Entered by ${esc(r.entered_by || '')} on ${esc(day(r.entered_at))}</p>
      <p class="small">Task: ${r.task ? `${esc(r.task.status.toLowerCase())}, with ${(r.task.assignees || []).map(esc).join(', ') || 'no one'}` : 'none'} ·
        Legal hold: ${r.hold ? `${pill('H-' + r.hold.hold_no + ' ' + r.hold.status, r.hold.status === 'active' ? 'ok' : '')} <span class="muted">${esc(r.hold.reason || '')}</span>` : '<span class="muted">none placed (the district has turned the automatic hold off, or no one could be named on it)</span>'}</p>`,
      (open && r.can_manage ? '<button id="edit">Change the working details</button> ' : '') + (r.can_intake ? '<button id="note">Add a note</button>' : '')) +
    card('Where it stands', `<p>${state(r)}</p><p class="small muted">A status is the office's own bookkeeping. Dates are counted from the steps recorded above, never from a status.</p>`,
      (open && r.can_manage ? (r.status !== 'In progress' ? '<button data-to="In progress">Work is under way</button> ' : '') + (r.status !== 'Awaiting requestor' ? '<button data-to="Awaiting requestor">Waiting on the requestor</button> ' : '') : '') +
      (open && r.can_close ? '<button class="primary" id="close">Close</button> <button id="withdraw">Record a withdrawal</button>' : '') + (!open && r.can_close ? '<button id="reopen">Reopen</button>' : '')) +
    card('History', table(r.history || [], [{ h: 'When', v: e => when(e.at) }, { h: 'What', html: e => `<b>${esc(e.kind)}</b>${e.corrected ? ' ' + pill('Does not count', 'warn') : ''}` }, { h: '', v: e => e.detail }, { h: 'By', v: e => e.by || '' },
      { h: '', html: e => e.dated && !e.corrected && r.can_close && open ? `<button class="ghost" data-fix="${e.id}">Correct</button>` : '' }], { search: false }) +
      '<p class="small muted">The history only grows. No entry is edited or removed. A mistaken step is corrected by a second entry that says it does not count.</p>');

  bind('#step', 'click', () => formDialog('Record a step', [
    { name: 'kind', label: 'What happened', type: 'select', required: true, full: true, options: (r.clock_kinds || []).map(k => k.kind) }], 'Next', v => {
      const k = (r.clock_kinds || []).find(x => x.kind === v.kind); if (!k) return;
      formDialog(k.kind, [{ name: 'on', label: 'The day it happened', type: 'date', required: true, value: r.today },
        ...(k.fields || []).map(f => ({ name: f.name, label: f.label, type: f.type || 'text', required: !!f.required, options: f.options, blank: f.options ? 'Choose' : undefined, full: !f.type || f.type === 'select' })),
        { name: 'note', label: 'Note (optional)', full: true }], 'Record',
        x => { const { on, note, ...fields } = x; return act('pir_record_event', { p_id: id, p_kind: k.kind, p_on: on, p_fields: fields, p_note: note || null }, 'Recorded in the history.'); },
        `${esc(k.says)}${k.citation ? ` (${esc(k.citation)})` : ''} Record what was done and the day it was done. Recording it sends nothing.`);
    }, 'Each step is an entry in the history with the day it happened. The dates above are counted from these entries.'));
  bind('[data-fix]', 'click', (e, b) => formDialog('Correct an entry', [{ name: 'reason', label: 'Why this entry does not count', type: 'textarea', required: true, full: true }], 'Correct',
    v => act('pir_correct_event', { p_event: Number(b.dataset.fix), p_reason: v.reason }, 'Corrected. The entry stays in the history and no longer counts.'),
    'The entry is not removed. A second entry says it does not count, and why.'));
  bind('[data-wd]', 'click', (e, b) => { const d = (r.dates || []).find(x => x.key === b.dataset.wd);
    formDialog('Record as withdrawn', [{ name: 'note', label: 'Note (optional)', type: 'textarea', full: true }], 'Record the withdrawal',
      v => act('pir_withdraw_by_rule', { p_id: id, p_rule: b.dataset.wd, p_note: v.note || null }, 'Recorded as withdrawn. The legal hold stays until a person releases it.'),
      `${esc(d?.says || '')} (${esc(d?.citation || '')}) The server checks that the date has passed with no answer on record and that each condition is on record. You are recording the district's decision; the software does not make it.`); });
  document.getElementById('orig')?.addEventListener('change', async e => {
    const f = e.target.files[0]; if (!f) return;
    try {
      const d = await fileDocument(f, { title: `${r.tracking_no} original: ${f.name}`, kind: 'public_information_request', links: [{ table: 'pir_requests', id }] });
      const docId = d?.id;
      if (!docId) throw new Error(d?.reason || 'The file could not be filed.');
      await act('pir_attach_original', { p_id: id, p_document: docId }, 'Attached. It is kept with its own fingerprint and is not replaced.');
    } catch (err) { toast(err.message, 'bad'); }
  });
  bind('#edit', 'click', () => formDialog('Working details', [
    { name: 'summary', label: 'Working summary', type: 'textarea', full: true, value: r.summary || '', help: 'Your reading of the request. The original above is not changed.' },
    { name: 'category', label: 'Category', value: r.category || '', help: 'For example: Finance, Personnel, Student, Construction.' },
    { name: 'coordinator', label: 'Coordinator', type: 'select', blank: 'No one', value: r.coordinator || '', options: (r.people || []).map(p => ({ value: p.id, label: p.name })) },
    { name: 'delivery', label: 'How they want the records', type: 'select', options: DELIVERY, value: r.delivery },
    { name: 'date_from', label: 'Records from', type: 'date', value: r.date_from || '' }, { name: 'date_to', label: 'Records to', type: 'date', value: r.date_to || '' },
    { name: 'requestor_name', label: 'Requestor\'s name', value: q.name || '' }, { name: 'requestor_organization', label: 'Organization', value: q.organization || '' },
    { name: 'requestor_email', label: 'Email', type: 'email', value: q.email || '' }, { name: 'requestor_phone', label: 'Phone', value: q.phone || '' },
    { name: 'requestor_address', label: 'Mailing address', full: true, value: q.address || '' }], 'Save',
    v => act('pir_update', { p_id: id, p_fields: v }, x => x.changed ? 'Saved. The change is in the history, with what it was before.' : 'Nothing changed.'),
    'Each change is written to the history with what it was before.'));
  bind('#note', 'click', () => formDialog('Add a note', [{ name: 'note', label: 'Note', type: 'textarea', required: true, full: true }], 'Add', v => act('pir_note', { p_id: id, p_note: v.note }, 'Added to the history.')));
  bind('[data-to]', 'click', (e, b) => b.dataset.to === 'Awaiting requestor'
    ? formDialog('Waiting on the requestor', [{ name: 'note', label: 'What the office is waiting on', type: 'textarea', required: true, full: true }], 'Save',
        v => act('pir_set_status', { p_id: id, p_to: 'Awaiting requestor', p_note: v.note }, 'Saved.'), 'This is the office\'s bookkeeping. Whether a clock is paused is a question of law this screen does not answer.')
    : act('pir_set_status', { p_id: id, p_to: b.dataset.to }, 'Saved.'));
  bind('#close', 'click', () => formDialog('Close the request', [{ name: 'reason', label: 'How it ended', type: 'select', required: true, options: OUTCOMES },
    { name: 'note', label: 'How the request was answered', type: 'textarea', required: true, full: true }], 'Close',
    v => act('pir_set_status', { p_id: id, p_to: 'Closed', p_note: v.note, p_reason: v.reason }, 'Closed. The legal hold stays until a person releases it.'),
    'Closing records what happened. It releases nothing and sends nothing.'));
  bind('#withdraw', 'click', () => formDialog('Record a withdrawal', [{ name: 'note', label: 'How and when the requestor withdrew it', type: 'textarea', required: true, full: true }], 'Record',
    v => act('pir_set_status', { p_id: id, p_to: 'Withdrawn', p_note: v.note }, 'Recorded.'), 'Record only what the requestor did. Whether a request is treated as withdrawn by law is not decided here.'));
  bind('#reopen', 'click', () => formDialog('Reopen the request', [{ name: 'note', label: 'Why', type: 'textarea', required: true, full: true }], 'Reopen',
    v => act('pir_set_status', { p_id: id, p_to: 'In progress', p_note: v.note }, 'Reopened.')));
}

const pages = {
  // ---------------------------------------------------------------- overview
  async 'Overview'() {
    const o = await soft(rpc('pir_overview'), null);
    if (!o) return noRole('Public information');
    const c = o.counts || {}, a = o.ages || {};
    main().innerHTML = head('Public information requests', 'Every request the district has received, where each stands, and what was done.', o.can_intake ? '<button class="primary" id="new">Enter a request</button>' : '') +
      `<p class="small muted">${esc(o.deadlines)}</p>` +
      kpis([{ label: 'Open', value: num(c.open || 0), sub: `${num(c.received || 0)} not yet started` }, { label: 'Waiting on the requestor', value: num(c.awaiting_requestor || 0) },
        { label: 'Received this month', value: num(c.new_this_month || 0), sub: `${num(c.closed_this_month || 0)} closed` },
        { label: 'Past the 10th business day', value: `<a href="${here('requests', { s: 'passed' })}">${num(c.tenth_passed || 0)}</a>`, tone: c.tenth_passed ? 'bad' : '', sub: 'open, with nothing recorded' },
        { label: '10th business day coming up', value: `<a href="${here('requests', { s: 'soon' })}">${num(c.tenth_soon || 0)}</a>`, tone: c.tenth_soon ? 'warn' : '', sub: `within ${plural(o.soon_days, 'business day', 'business days')}` },
        { label: 'No coordinator', value: num(c.no_coordinator || 0), tone: c.no_coordinator ? 'warn' : '' }]) +
      card('Open requests, by their 10th business day', table(o.oldest || [], [
        { h: 'Request', html: r => `<a href="${here('requests', { r: r.id })}"><b>${esc(r.tracking_no)}</b></a> ${r.sample ? SAMPLE : ''}<div class="small muted">${esc(r.summary)}</div>` },
        { h: 'Received', v: r => age(r.age) }, { h: '10th business day', html: r => tenth(r.tenth) }, { h: 'Status', html: r => pill(r.status, TONE[r.status] || '') }, { h: 'Coordinator', v: r => r.coordinator || '' }],
        { empty: 'No request is open.', search: false }) + `<p class="small"><a href="${here('requests')}">All requests</a> · ${c.tenth_not_counted ? `${plural(c.tenth_not_counted, 'open request has', 'open requests have')} no counted date. ` : ''}The 10th business day is from Tex. Gov't Code §552.221(d); <a href="${here('legal')}">the rules and the calendar</a>.</p>`) +
      card('How long open requests have been here', table([{ k: '3 days or fewer', n: a.d0_3 }, { k: '4 to 7 days', n: a.d4_7 }, { k: '8 to 14 days', n: a.d8_14 }, { k: '15 days or more', n: a.d15 }],
        [{ h: 'Calendar days since it was received', v: x => x.k }, { h: 'Requests', v: x => x.n || 0 }], { search: false }) +
        '<p class="small muted">Calendar days since each request was received, as a fact. The dates the law sets are in the table above and on each request.</p>') +
      card('Last 12 months', `<div class="grid2">${table(o.by_channel || [], [{ h: 'How it arrived', v: x => x.channel }, { h: 'Requests', v: x => x.n }], { empty: 'None yet.', search: false })}
        ${table(o.by_category || [], [{ h: 'Category', v: x => x.category }, { h: 'Requests', v: x => x.n }], { empty: 'None yet.', search: false })}</div>`) +
      card('Latest activity', table(o.recent || [], [{ h: 'When', v: e => when(e.at) }, { h: 'Request', html: e => `<a href="${here('requests', { r: e.request })}">${esc(e.tracking_no)}</a>` },
        { h: 'What', html: e => `<b>${esc(e.kind)}</b> ${esc(e.detail)}` }, { h: 'By', v: e => e.by || '' }], { empty: 'Nothing yet.', search: false }));
    bind('#new', 'click', () => intake());
  },

  // ---------------------------------------------------------------- requests
  async 'Requests'() {
    const p = qp();
    if (p.get('r')) return requestPage(p.get('r'));
    const status = p.get('s') || 'open', search = p.get('q') || '';
    const o = await soft(rpc('pir_request_list', { p_status: status, p_search: search || null }), null);
    if (!o) return noRole('Requests');
    const rs = o.requests || [], tab = (k, label) => `<button type="button" data-s="${k}" class="${k === status ? 'on' : ''}">${label}</button>`;
    main().innerHTML = head('Requests', 'Each request keeps its original words, when and how it arrived, and everything done since.', o.can_intake ? '<button class="primary" id="new">Enter a request</button>' : '') +
      `<div class="tabs">${tab('open', 'Open')}${tab('soon', '10th business day coming up')}${tab('passed', 'Past the 10th business day')}${tab('closed', 'Closed and withdrawn')}${tab('all', 'All')}</div>
      <form id="find" class="pad"><input name="q" value="${esc(search)}" placeholder="Search the number, the words or the name" aria-label="Search requests"><button>Search</button></form>` +
      card('', table(rs, [
        { h: 'Request', html: r => `<a href="${here('requests', { r: r.id })}"><b>${esc(r.tracking_no)}</b></a> ${r.sample ? SAMPLE : ''}<div class="small muted">${esc(r.summary)}</div>` },
        { h: 'Requestor', html: r => `${esc(r.requestor)}${r.organization ? `<div class="small muted">${esc(r.organization)}</div>` : ''}` },
        { h: 'Received', html: r => `${esc(day(r.received_at))}<div class="small muted">${esc(r.channel)}, ${esc(age(r.age))}</div>` },
        { h: '10th business day', html: r => tenth(r.tenth) }, { h: 'Status', html: state }, { h: 'Coordinator', v: r => r.coordinator || '' },
        { h: 'Original', html: r => r.has_original ? pill('File attached', 'ok') : '<span class="muted small">Text only</span>' }],
        { empty: search ? 'No request matches that search.' : status === 'open' ? 'No request is open. When one arrives by mail, email or in person, enter it here.' : 'None.', search: false }));
    bind('#new', 'click', () => intake(r => { location.hash = here('requests', { r: r.id }); }));
    bind('main .tabs [data-s]', 'click', (e, x) => { location.hash = here('requests', { s: x.dataset.s, ...(search ? { q: search } : {}) }); });
    document.getElementById('find')?.addEventListener('submit', e => { e.preventDefault(); location.hash = here('requests', { s: status, q: e.target.q.value.trim() }); });
  },

  // ---------------------------------------------------------------- legal: the rules, the calendar, the readings
  async 'Legal'() {
    const o = await soft(rpc('pir_legal'), null);
    if (!o) return noRole('Legal');
    const KINDS = [['calendar', 'The business-day calendar'], ['receipt', 'When a request is received'], ['deadline', 'Dates'], ['consequence', 'What a missed date does'], ['duty', 'Other duties, shown and not counted'], ['not read', 'Not read']];
    const reading = r => r.status !== 'VERIFIED' ? '' : `${r.reading === 'confirmed' ? pill('Confirmed', 'ok') : r.reading === 'paused' ? pill('Paused', 'warn') : '<span class="small muted">Not yet confirmed</span>'}
      ${r.reading_by ? `<div class="small muted">${esc(r.reading_by)}, ${esc(day(r.reading_at))}${r.reading_note ? ': ' + esc(r.reading_note) : ''}</div>` : ''}
      ${o.is_legal_admin ? `<div>${r.reading !== 'confirmed' ? `<button class="ghost" data-rd="confirmed" data-k="${esc(r.key)}">Confirm</button>` : ''}${r.reading !== 'paused' ? ` <button class="ghost" data-rd="paused" data-k="${esc(r.key)}">Pause</button>` : ''}${r.reading !== 'unconfirmed' ? ` <button class="ghost" data-rd="unconfirmed" data-k="${esc(r.key)}">Clear</button>` : ''}</div>` : ''}`;
    const rules = k => table((o.rules || []).filter(r => r.kind === k), [
      { h: 'Rule', html: r => `<b>${esc(r.title)}</b><div class="small">${esc(r.says)}</div>${r.note ? `<div class="small muted">${esc(r.note)}</div>` : ''}` },
      { h: 'Law', html: r => r.status === 'VERIFIED' ? `${law(r.citation, r.url)}<div class="small muted">Read ${esc(day(r.read_on))}. Section last changed ${esc(day(r.in_force_since))}${r.amended_by ? ', ' + esc(r.amended_by) : ''}.</div>` : pill('Not read', 'warn') },
      { h: 'Counted', html: r => r.counted ? `${esc(String(r.count))} ${UNIT[r.unit]}` : '<span class="small muted">No</span>' },
      { h: 'This district\'s reading', html: reading }], { search: false });
    main().innerHTML = head('Legal', 'The rules every date is counted from, the calendar they are counted on, and the district\'s own reading of each.') +
      `<p class="small muted">${esc(String(o.read.verified))} rules were read from Government Code chapter 552 and section 662.003 at ${esc(o.read.where)} on ${esc(day(o.read.on))}; ${esc(String(o.read.counted))} are counted.
        ${esc(String(o.read.not_read))} subjects were not read and say so. Each rule states only what the subsection says. This is not legal advice: the district's counsel confirms each reading before the district relies on it.</p>` +
      kpis([{ label: 'Rules read from the statute', value: num(o.read.verified) }, { label: 'Counted', value: num(o.read.counted) },
        { label: 'Confirmed by counsel', value: num((o.rules || []).filter(r => r.reading === 'confirmed').length), sub: `${num((o.rules || []).filter(r => r.reading === 'paused').length)} paused` },
        { label: 'Days the board designated', value: `${num(o.designated.used)} of ${num(o.designated.max)}`, sub: `in ${o.designated.year}, Tex. Gov't Code §552.0031(f)` }]) +
      card('The legal administrator', (o.legal_admins || []).length
        ? `<p>${o.legal_admins.map(a => `<b>${esc(a.name)}</b>, ${esc(a.title || 'legal counsel')} <span class="small muted">(${esc(a.reference)})</span>`).join('; ')}</p>
           <p class="small muted">Only the district's legal counsel confirms a reading or pauses a rule. A pause stops the date being counted and shows the reason in its place. Neither changes what a rule says or its numbers; those change only when the statute is read again.</p>`
        : '<p>No legal counsel is named for this district. Readings stay unconfirmed until one is named under the legal roles in Core.</p>') +
      card('The district\'s nonbusiness days', table(o.days || [], [{ h: 'Day', v: d => day(d.day) }, { h: 'Kind', html: d => `${esc(d.kind[0].toUpperCase() + d.kind.slice(1))}${d.sample ? ' ' + SAMPLE : ''}` }, { h: 'Name', v: d => d.label },
          { h: 'Board action', v: d => d.reference || '' }, { h: 'Entered by', v: d => d.by || '' },
          { h: '', html: d => o.can_calendar ? `<button class="ghost" data-rm="${esc(d.day)}">Remove</button>` : '' }], { empty: 'None entered. Only weekends and the holidays below are skipped.', search: false }) +
        `<p class="small muted">A day here is not a business day for this district. Adding or removing one moves every open date counted in business days (${num(o.open_requests)} open ${o.open_requests === 1 ? 'request' : 'requests'}). A school break is not a nonbusiness day unless the board designates its days.</p>`,
        o.can_calendar ? '<button id="addday">Add a day</button>' : '') +
      card('National and state holidays', table(o.holidays || [], [{ h: 'Day', v: h => new Date(h.day + 'T12:00:00').toLocaleDateString('en-US', { weekday: 'short', month: 'short', day: 'numeric', year: 'numeric' }) },
          { h: 'Holiday', v: h => h.name }, { h: 'Law', v: h => h.citation }, { h: '', html: h => h.weekend ? '<span class="small muted">On a weekend. The Friday before or Monday after is a business day unless the district enters it as observed.</span>' : '' }], { search: false })) +
      KINDS.map(([k, title]) => card(title, rules(k))).join('');
    bind('#addday', 'click', () => formDialog('Add a nonbusiness day', [{ name: 'day', label: 'Day', type: 'date', required: true },
      { name: 'kind', label: 'Kind', type: 'select', required: true, options: [{ value: 'designated', label: 'Designated by the board (§552.0031(f))' }, { value: 'optional holiday', label: 'Optional holiday the officer observes (§552.0031(c))' }, { value: 'observed holiday', label: 'Weekend holiday observed on a Friday or Monday (§552.0031(e))' }] },
      { name: 'label', label: 'Name', full: true, help: 'For an optional holiday: Rosh Hashanah, Yom Kippur or Good Friday.' },
      { name: 'reference', label: 'Board action', full: true, help: 'For a designated day: the meeting date and the item.' }], 'Add',
      v => act('pir_save_nonbusiness_day', { p_day: v.day, p_kind: v.kind, p_label: v.label || null, p_reference: v.reference || null }, 'Added. Open dates counted in business days have moved with it.'),
      `Not more than ${num(o.designated.max)} days may be designated in a calendar year; ${num(o.designated.used)} are entered for ${o.designated.year}.`));
    bind('[data-rm]', 'click', (e, b) => formDialog('Remove a nonbusiness day', [{ name: 'reason', label: 'Why', type: 'textarea', required: true, full: true }], 'Remove',
      v => act('pir_remove_nonbusiness_day', { p_day: b.dataset.rm, p_reason: v.reason }, 'Removed. Open dates have moved with it.'), 'The day is kept in the record with who removed it and why.'));
    bind('[data-rd]', 'click', (e, b) => b.dataset.rd === 'paused'
      ? formDialog('Pause a rule', [{ name: 'note', label: 'Why', type: 'textarea', required: true, full: true }], 'Pause',
          v => act('pir_set_reading', { p_rule: b.dataset.k, p_decision: 'paused', p_note: v.note }, 'Paused. Its date is no longer counted, and your reason is shown in its place.'),
          'While a rule is paused no date is counted from it on any request. The office tracks that date by hand.')
      : act('pir_set_reading', { p_rule: b.dataset.k, p_decision: b.dataset.rd }, b.dataset.rd === 'confirmed' ? 'Confirmed.' : 'Cleared.'));
  },
};

export default pages;
