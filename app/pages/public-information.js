// Public Information Stack, phase 2 (0174): the overview, the list of requests, one request, and entering a request
// that arrived by mail, email, fax or in person. The original is shown as it arrived and cannot be edited; staff keep a
// working summary beside it. No statutory date is counted yet, and the screens say so. No model is used.
import { main, esc, day, when, num, rpc, act, head, card, kpis, table, pill, bind, formDialog, fileDocument, toast } from '../ui.js';

const soft = async (p, d) => { try { const v = await p; return v ?? d; } catch { return d; } };
const SAMPLE = pill('Sample data', 'warn');
const qp = () => new URLSearchParams(location.hash.split('?')[1] || '');
const here = (view, params) => { const s = new URLSearchParams(params).toString(); return `#/public_information/${view}${s ? '?' + s : ''}`; };
const plural = (n, one, many) => `${num(n)} ${n === 1 ? one : many}`;
const noRole = title => { main().innerHTML = head(title, 'Your role does not include the Public Information Office.'); };
const TONE = { Received: 'warn', 'In progress': '', 'Awaiting requestor': 'warn', Closed: 'ok', Withdrawn: '' };
const state = r => pill(r.status, TONE[r.status] || '') + (r.close_reason && r.status === 'Closed' ? `<div class="small muted">${esc(r.close_reason)}</div>` : '');
const age = n => n === 0 ? 'today' : n === 1 ? '1 day ago' : `${num(n)} days ago`;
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
    `<p class="small muted">Statutory dates are not counted yet. Pause and confirm each date against Government Code chapter 552.</p>` +
    card('The request, as it arrived', `<blockquote>${esc(r.request_text).replace(/\n/g, '<br>')}</blockquote>
      <p class="small muted">This is the original. No one can edit it. Fingerprint (SHA-256): <code>${esc(r.fingerprint)}</code></p>
      <p class="small">${r.original ? `File of the original: <b>${esc(r.original.title)}</b> <span class="muted">${esc((r.original.sha256 || '').slice(0, 12))}</span>. It is attached once and not replaced.` : 'No file of the original is attached (the letter, the email or the counter form).'}
        ${r.late_entry_reason ? `<br>Entered late: ${esc(r.late_entry_reason)}` : ''}</p>`,
      !r.original && r.can_intake ? '<label class="small">Attach the original <input type="file" id="orig"></label>' : '') +
    card('Requestor', `<p><b>${esc(q.name || 'No name given')}</b>${q.organization ? ', ' + esc(q.organization) : ''}</p>
      <p class="small">${[q.email, q.phone, q.address].filter(Boolean).map(esc).join(' · ') || '<span class="muted">No contact details given. A requestor does not have to give any.</span>'}</p>
      <p class="small">Wants: ${esc(r.delivery.toLowerCase())}${r.date_from || r.date_to ? ` · Records ${r.date_from ? 'from ' + esc(day(r.date_from)) : ''} ${r.date_to ? 'to ' + esc(day(r.date_to)) : ''}` : ''}</p>`) +
    card('The office\'s working file', `<p>${r.summary ? esc(r.summary) : '<span class="muted">No working summary yet.</span>'}</p>
      <p class="small">Category: ${esc(r.category || 'not set')} · Coordinator: <b>${esc(r.coordinator_name || 'no one')}</b> · Entered by ${esc(r.entered_by || '')} on ${esc(day(r.entered_at))}</p>
      <p class="small">Task: ${r.task ? `${esc(r.task.status.toLowerCase())}, with ${(r.task.assignees || []).map(esc).join(', ') || 'no one'}` : 'none'} ·
        Legal hold: ${r.hold ? `${pill('H-' + r.hold.hold_no + ' ' + r.hold.status, r.hold.status === 'active' ? 'ok' : '')} <span class="muted">${esc(r.hold.reason || '')}</span>` : '<span class="muted">none placed (the district has turned the automatic hold off, or no one could be named on it)</span>'}</p>`,
      (open && r.can_manage ? '<button id="edit">Change the working details</button> ' : '') + (r.can_intake ? '<button id="note">Add a note</button>' : '')) +
    card('Where it stands', `<p>${state(r)}</p><p class="small muted">A status is the office's own bookkeeping. It starts and stops no statutory clock.</p>`,
      (open && r.can_manage ? (r.status !== 'In progress' ? '<button data-to="In progress">Work is under way</button> ' : '') + (r.status !== 'Awaiting requestor' ? '<button data-to="Awaiting requestor">Waiting on the requestor</button> ' : '') : '') +
      (open && r.can_close ? '<button class="primary" id="close">Close</button> <button id="withdraw">Record a withdrawal</button>' : '') + (!open && r.can_close ? '<button id="reopen">Reopen</button>' : '')) +
    card('History', table(r.history || [], [{ h: 'When', v: e => when(e.at) }, { h: 'What', html: e => `<b>${esc(e.kind)}</b>` }, { h: '', v: e => e.detail }, { h: 'By', v: e => e.by || '' }], { search: false }) +
      '<p class="small muted">The history only grows. No entry is edited or removed.</p>');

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
        { label: 'With the district 15 days or more', value: num(a.d15 || 0), tone: a.d15 ? 'bad' : '', sub: 'calendar days, as a fact' },
        { label: 'No coordinator', value: num(c.no_coordinator || 0), tone: c.no_coordinator ? 'warn' : '' }]) +
      card('Open requests, oldest first', table(o.oldest || [], [
        { h: 'Request', html: r => `<a href="${here('requests', { r: r.id })}"><b>${esc(r.tracking_no)}</b></a> ${r.sample ? SAMPLE : ''}<div class="small muted">${esc(r.summary)}</div>` },
        { h: 'Received', v: r => age(r.age) }, { h: 'Status', html: r => pill(r.status, TONE[r.status] || '') }, { h: 'Coordinator', v: r => r.coordinator || '' }],
        { empty: 'No request is open.', search: false }) + `<p class="small"><a href="${here('requests')}">All requests</a></p>`) +
      card('How long open requests have been here', table([{ k: '3 days or fewer', n: a.d0_3 }, { k: '4 to 7 days', n: a.d4_7 }, { k: '8 to 14 days', n: a.d8_14 }, { k: '15 days or more', n: a.d15 }],
        [{ h: 'Calendar days since it was received', v: x => x.k }, { h: 'Requests', v: x => x.n || 0 }], { search: false }) +
        '<p class="small muted">Calendar days, counted from the day each request was received. These are not business days and not a deadline.</p>') +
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
      `<div class="tabs">${tab('open', 'Open')}${tab('closed', 'Closed and withdrawn')}${tab('all', 'All')}</div>
      <form id="find" class="pad"><input name="q" value="${esc(search)}" placeholder="Search the number, the words or the name" aria-label="Search requests"><button>Search</button></form>` +
      card('', table(rs, [
        { h: 'Request', html: r => `<a href="${here('requests', { r: r.id })}"><b>${esc(r.tracking_no)}</b></a> ${r.sample ? SAMPLE : ''}<div class="small muted">${esc(r.summary)}</div>` },
        { h: 'Requestor', html: r => `${esc(r.requestor)}${r.organization ? `<div class="small muted">${esc(r.organization)}</div>` : ''}` },
        { h: 'Received', html: r => `${esc(day(r.received_at))}<div class="small muted">${esc(r.channel)}, ${esc(age(r.age))}</div>` },
        { h: 'Status', html: state }, { h: 'Coordinator', v: r => r.coordinator || '' },
        { h: 'Original', html: r => r.has_original ? pill('File attached', 'ok') : '<span class="muted small">Text only</span>' }],
        { empty: search ? 'No request matches that search.' : status === 'open' ? 'No request is open. When one arrives by mail, email or in person, enter it here.' : 'None.', search: false }));
    bind('#new', 'click', () => intake(r => { location.hash = here('requests', { r: r.id }); }));
    bind('main .tabs [data-s]', 'click', (e, x) => { location.hash = here('requests', { s: x.dataset.s, ...(search ? { q: search } : {}) }); });
    document.getElementById('find')?.addEventListener('submit', e => { e.preventDefault(); location.hash = here('requests', { s: status, q: e.target.q.value.trim() }); });
  },
};

export default pages;
