// Board and Governance Stack, phase 1 (0167). The command center says what needs attention before the next meeting and
// across the next 180 days. Every screen reads a server function. Readiness, posting dates and what belongs in the
// pipeline are rules on the server, each with its reason. A person publishes an agenda; nothing else can.
import '../gov-style.js';
import { main, esc, day, when, money, num, rpc, act, head, card, kpis, table, status, pill, bind, openDialog, formDialog, fileDocument, toast } from '../ui.js';

const soft = async (p, d) => { try { const v = await p; return v ?? d; } catch { return d; } };
const go = (v, n) => `<a href="#/governance/${v}">${n}</a>`;
const SAMPLE = pill('Sample data', 'warn');
const TYPES = [{ value: 'approval', label: 'Board approval' }, { value: 'consent', label: 'Consent agenda' }, { value: 'discussion', label: 'Discussion' }, { value: 'information', label: 'Information' },
  { value: 'acknowledgment', label: 'Acknowledgment' }, { value: 'closed', label: 'Closed session' }];
const typeName = t => TYPES.find(x => x.value === t)?.label || t;
const SOURCE = { change_order: 'From Capital Projects', solicitation: 'From Purchasing', requisition: 'From Purchasing', budget_amendment: 'From Finance', outside: 'From another program' };
const CATEGORIES = ['Budget and tax rate', 'Finance and audit', 'Investments', 'Purchasing and contracts', 'Bond and construction', 'Policy', 'Board training', 'Superintendent evaluation', 'Plans and reports', 'Elections', 'Other'];
const law = o => o.requirement_status === 'VERIFIED' ? `<span class="small muted">${esc(o.authority)}</span>` : o.requirement_status ? pill('Needs legal review', 'warn') : '';
const fmtTime = t => t ? new Date('2000-01-01T' + t).toLocaleTimeString('en-US', { hour: 'numeric', minute: '2-digit' }) : 'Hour not set';

// A ring that fills with the share of items that are ready. The number and the words beside it say the same thing.
function ring(ready, total) {
  const r = 34, c = 2 * Math.PI * r, f = total ? ready / total : 0;
  return `<svg viewBox="0 0 84 84" width="84" height="84" role="img" aria-label="${ready} of ${total} items ready">
    <circle cx="42" cy="42" r="${r}" fill="none" stroke="var(--line)" stroke-width="8"/>
    <circle cx="42" cy="42" r="${r}" fill="none" stroke="var(--${f === 1 ? 'success' : 'brand'})" stroke-width="8" stroke-linecap="round" stroke-dasharray="${(c * f).toFixed(1)} ${c.toFixed(1)}" transform="rotate(-90 42 42)" class="ringfill"/>
    <text x="42" y="47" text-anchor="middle" font-size="18" font-weight="700" fill="currentColor">${total ? Math.round(f * 100) : 0}%</text></svg>`;
}

// The next 180 days on one line: meetings above, obligations below, today at the left edge.
function horizon(meetings, obligations) {
  const W = 720, H = 100, L = 8, R = 8, days = 180, today = new Date(); today.setHours(0, 0, 0, 0);
  const x = d => L + (W - L - R) * Math.min(Math.max((new Date(d + 'T00:00') - today) / 864e5, 0), days) / days;
  const months = []; for (let i = 0; i < 7; i++) { const m = new Date(today.getFullYear(), today.getMonth() + i, 1); if (m >= today) months.push(m); }
  const iso = d => d.toISOString().slice(0, 10);
  return `<svg viewBox="0 0 ${W} ${H}" role="img" aria-label="Meetings and obligations over the next 180 days" style="width:100%;height:auto">
    <line x1="${L}" x2="${W - R}" y1="48" y2="48" stroke="var(--line)" stroke-width="2"/>
    ${[30, 60, 90, 180].map(n => `<line x1="${L + (W - L - R) * n / days}" x2="${L + (W - L - R) * n / days}" y1="40" y2="56" stroke="var(--line)"/><text x="${L + (W - L - R) * n / days - 3}" y="80" text-anchor="end" font-size="10" fill="currentColor">${n} days</text>`).join('')}
    ${months.map(m => `<text x="${x(iso(new Date(m.getTime() - m.getTimezoneOffset() * 6e4)))}" y="96" font-size="10" fill="currentColor">${esc(m.toLocaleDateString('en-US', { month: 'short' }))}</text>`).join('')}
    ${meetings.filter(m => new Date(m.date + 'T00:00') >= today).map(m => `<g><title>${esc(m.kind)} meeting, ${esc(day(m.date))}: ${m.items} items, ${esc(m.status.toLowerCase())}</title>
      <rect x="${x(m.date) - 5}" y="14" width="10" height="26" rx="3" fill="var(--${m.status === 'Posted' ? 'success' : 'brand'})"/></g>`).join('')}
    ${obligations.filter(o => o.due_on).map(o => `<g><title>${esc(o.title)}, due ${esc(day(o.due_on))}${o.responsible ? '' : ': no owner'}</title>
      <circle cx="${x(o.due_on)}" cy="64" r="5" fill="var(--${o.days < 0 ? 'danger' : !o.responsible ? 'warning' : 'viz-2'})"/></g>`).join('')}
    <text x="${L}" y="10" font-size="10" fill="currentColor">Bars: Board meetings (green when posted). Dots: obligations (red overdue, amber no owner).</text></svg>`;
}

function itemFields(i = {}) {
  return [{ name: 'title', label: 'Title', required: true, full: true, value: i.title }, { name: 'action_type', label: 'What the Board is asked to do', type: 'select', options: TYPES, value: i.action_type || 'approval' },
    { name: 'department', label: 'Department', value: i.department }, { name: 'summary', label: 'Summary', type: 'textarea', full: true, value: i.summary },
    { name: 'recommendation', label: 'Recommended Board action', type: 'textarea', full: true, value: i.recommendation, help: 'For an approval or consent item. Say exactly what the Board is asked to approve.' },
    { name: 'amount', label: 'Amount ($)', type: 'number', min: 0, step: '0.01', value: i.amount }, { name: 'funding_source', label: 'Funding source', value: i.funding_source },
    { name: 'procurement_method', label: 'Procurement method', value: i.procurement_method }, { name: 'policy_refs', label: 'Policy references', value: i.policy_refs, help: 'For example CH(LOCAL).' },
    { name: 'needs_legal_review', label: 'Legal review', type: 'select', options: [{ value: '', label: 'Not needed' }, { value: 'y', label: 'Needs legal review before it is ready' }], value: i.needs_legal_review ? 'y' : '' },
    ...(i.source_kind && i.source_kind !== 'outside' ? [] : [{ name: 'their_program', label: 'Program it came from', value: i.source_program, help: 'Leave blank if it started here.' }, { name: 'their_reference', label: 'That program\'s number', value: i.source_ref, help: 'The Board\'s answer goes out with it.' }]),
    { name: 'background', label: 'Background', type: 'textarea', full: true, value: i.background }];
}
const itemPayload = f => ({ title: f.title, action_type: f.action_type, department: f.department, summary: f.summary, recommendation: f.recommendation, amount: f.amount, funding_source: f.funding_source,
  procurement_method: f.procurement_method, policy_refs: f.policy_refs, needs_legal_review: !!f.needs_legal_review, background: f.background, ...('their_reference' in f ? { their_program: f.their_program, their_reference: f.their_reference } : {}) });

const readyPill = i => i.status === 'Ready' ? pill('Ready', 'ok') : pill(`${i.readiness.passed} of ${i.readiness.checks} checks`, i.readiness.score >= 70 ? 'warn' : 'bad');
const itemCard = (i, o, opts = {}) => `<div class="govitem" draggable="${o.can_build && opts.drag ? 'true' : 'false'}" data-item="${esc(i.id)}">
  <div><b>${esc(i.title)}</b> ${pill(typeName(i.action_type))} ${readyPill(i)} ${i.sample ? SAMPLE : ''}</div>
  <div class="small muted">${[i.department, i.amount != null ? money(i.amount) : '', SOURCE[i.source_kind] ? `${i.source_program ? 'From ' + i.source_program : SOURCE[i.source_kind]} (${i.source_ref})` : ''].filter(Boolean).map(esc).join(' · ')}</div>
  ${i.basis ? `<div class="small"><b>Why it is here:</b> ${esc(i.basis)}</div>` : ''}
  ${i.readiness.missing.length && i.status !== 'Ready' ? `<div class="small"><b>Missing:</b> ${esc(i.readiness.missing.join('; '))}.</div>` : ''}
  <div class="govact">${o.can_prepare && !opts.locked ? `<button class="sm" data-edit="${esc(i.id)}">Edit</button> <button class="sm" data-doc="${esc(i.id)}">Attach</button>` : ''}
    ${!opts.locked && o.can_legal && i.needs_legal_review && !i.legal_reviewed && !i.mine ? `<button class="sm" data-legal="${esc(i.id)}">Record legal review</button>` : ''}
    ${!opts.locked && o.can_exec && !i.exec_reviewed && !i.mine && ['approval', 'consent'].includes(i.action_type) ? `<button class="sm" data-exec="${esc(i.id)}">Record executive review</button>` : ''}
    ${!opts.locked && o.can_prepare && i.status !== 'Ready' && i.readiness.score === 100 ? `<button class="sm primary" data-ready="${esc(i.id)}">Mark ready</button>` : ''}
    ${!opts.locked && o.can_build ? `<button class="sm" data-move="${esc(i.id)}">${i.meeting ? 'Move' : 'Place on a meeting'}</button>${i.meeting ? '' : ` <button class="sm" data-wd="${esc(i.id)}">Not for the Board</button>`}` : ''}</div></div>`;

const pages = {
  async 'Command center'() {
    const o = await soft(rpc('governance_command_center'), null);
    if (!o) { main().innerHTML = head('Governance command center', 'Your role does not include Board Services.'); return; }
    const n = o.next_meeting, w = o.windows || {}, att = o.attention || [], R = o.requirements || {};
    main().innerHTML = head('Governance command center', `What needs attention before the next Board meeting and over the next 180 days. ${o.sample ? SAMPLE : ''}`,
      o.can_prepare ? '<button id="no">Add an obligation</button> <button class="primary" id="ni">Draft an agenda item</button>' : '') +
      (n ? `<div class="govnext">${ring(n.ready, n.items)}
          <div><div class="small muted">Next meeting</div><div class="govdate"><a href="#/governance/agendas?m=${esc(n.id)}">${esc(n.kind)} meeting, ${esc(day(n.date))}</a></div>
            <div>${n.days_away === 0 ? 'Today' : `In ${n.days_away} day${n.days_away === 1 ? '' : 's'}`} · ${esc(fmtTime(n.starts_at))} · ${esc(n.place || 'Place not set')}</div>
            <div>${n.status === 'Posted' ? pill('Agenda published', 'ok') + ' ' + (n.bulletin_posted ? pill('On the bulletin board', 'ok') : pill('Bulletin board not confirmed', 'warn'))
              : n.days_to_post < 0 ? pill('Past the posting deadline', 'bad') : pill(`Post by ${day(n.post_by)}`, n.days_to_post <= 3 ? 'warn' : '')}
              <span class="small muted">Three business days before the meeting, Tex. Gov't Code §551.043</span></div></div>
          <div class="govcounts"><a href="#/governance/agendas?m=${esc(n.id)}"><b>${n.items}</b> proposed</a><a href="#/governance/agendas?m=${esc(n.id)}"><b>${n.ready}</b> ready</a>
            <a href="#/governance/agendas?m=${esc(n.id)}"><b>${n.awaiting_documents}</b> awaiting documents</a><a href="#/governance/agendas?m=${esc(n.id)}"><b>${n.awaiting_legal}</b> awaiting legal review</a>
            <a href="#/governance/agendas?m=${esc(n.id)}"><b>${n.awaiting_finance}</b> awaiting financial detail</a><a href="#/governance/agendas?m=${esc(n.id)}"><b>${n.awaiting_executive}</b> awaiting executive review</a></div></div>`
        : card('', `<p class="muted">No Board meeting is planned. ${o.can_build ? go('agendas', 'Plan one') + '.' : ''}</p>`)) +
      kpis([{ label: 'Overdue', value: go('calendar', w.overdue ?? 0), tone: w.overdue ? 'bad' : 'ok' }, { label: 'Next 30 days', value: go('calendar', w.d30 ?? 0) }, { label: '31 to 60 days', value: go('calendar', w.d60 ?? 0) },
        { label: '61 to 90 days', value: go('calendar', w.d90 ?? 0) }, { label: '91 to 180 days', value: go('calendar', w.d180 ?? 0) },
        { label: 'In the pipeline', value: go('agendas', (o.pipeline || []).length), tone: (o.pipeline || []).length ? 'warn' : 'ok', sub: 'proposed, on no agenda yet' },
        ...(o.recordings ? [{ label: 'Closed meetings, no record', value: go('closed-sessions?f=missing', o.recordings.closed_missing), tone: +o.recordings.closed_missing ? 'bad' : 'ok', sub: 'a record is required by law' }] : []),
        ...(o.recordings && +o.recordings.archive_late ? [{ label: 'Recordings late online', value: go('recordings?f=late', o.recordings.archive_late), tone: 'bad', sub: 'not within seven days' }] : []),
        ...(o.directives ? [{ label: 'Open directives', value: go('directives', o.directives.open), tone: +o.directives.overdue ? 'bad' : '', sub: `${o.directives.overdue} overdue · ${o.directives.no_owner} with no owner` }] : [])]) +
      card('The next 180 days', horizon(o.meetings || [], o.obligations || [])) +
      card('Needs attention', att.length ? att.map(a => `<a class="govattn" href="#/governance/${esc(a.link)}"><span>${pill(a.kind, a.rank <= 2 ? 'bad' : a.rank <= 4 ? 'warn' : '')}</span>
          <span><b>${esc(a.title)}</b><span class="small">${esc(a.why)}</span></span></a>`).join('') + '<p class="small muted">Each line is a rule that fired on a record. Open it to see the record.</p>'
        : '<p class="muted">Nothing needs attention.</p>') +
      card('Purchasing and operations to the Board', (o.pipeline || []).length ? (o.pipeline || []).map(i => itemCard(i, { ...o, can_legal: false, can_exec: false })).join('')
          + '<p class="small muted">Another stack announced each of these, and a rule decided the Board may be needed. None is on an agenda until a person places it.</p>'
        : '<p class="muted">Nothing is waiting. Items appear here when a purchase, award, change order or budget amendment may need the Board.</p>') +
      card('Requirements', `<p>${go('calendar', R.verified ?? 0)} legal requirements are read from their source and enforced. ${go('calendar', R.for_review ?? 0)} more are listed for legal review; the district dates those itself.
        <span class="small muted">This is not legal advice. The system flags; counsel decides.</span></p>`);
    wireItems(o, [...(o.pipeline || [])], o.meetings || []);
    bind('#ni', 'click', () => formDialog('Draft an agenda item', itemFields(), 'Save', f => act('save_agenda_item', { p_id: null, p_fields: itemPayload(f) }, 'Drafted. It is on no agenda yet.')));
    bind('#no', 'click', () => obligationForm(null, o.meetings || [], []));
  },

  async 'Agendas'() {
    const want = decodeURIComponent(location.hash.split('?m=')[1] || '') || null;
    const o = await soft(rpc('governance_agendas', { p_meeting: want }), null);
    if (!o) { main().innerHTML = head('Agendas', 'Your role does not include Board Services.'); return; }
    const m = o.meeting, locked = m && m.status !== 'Planned', all = [...(m?.sections || []).flatMap(s => s.items), ...(o.unplaced || [])];
    main().innerHTML = head('Agendas', 'Build the agenda for a meeting, see what each item still needs, and publish it when it is ready. Publishing is always done by a person.',
      o.can_build ? '<button id="nm">Plan a meeting</button>' : '') +
      card('', `<label class="small">Meeting <select id="pick">${(o.meetings || []).map(x => `<option value="${esc(x.id)}" ${m && x.id === m.id ? 'selected' : ''}>${esc(day(x.date))} · ${esc(x.kind)} · ${esc(x.status)}</option>`).join('')}</select></label>`) +
      (m ? card(`${esc(m.kind)} meeting, ${esc(day(m.date))}`, `<p>${esc(fmtTime(m.starts_at))} · ${esc(m.place || 'Place not set')} ${status(m.status)} ${m.version ? pill('Version ' + m.version) : ''} ${m.sample ? SAMPLE : ''}</p>
          ${m.emergency_reason ? `<p><b>Emergency:</b> ${esc(m.emergency_reason)}</p>` : ''}
          ${locked ? `<p>Published ${esc(when(m.published_at))} by ${esc(m.published_by || '')}. Bulletin board: ${m.bulletin_posted_at ? 'confirmed ' + esc(when(m.bulletin_posted_at)) : '<b>not confirmed</b>'}. Website: ${m.website_posted_at ? 'confirmed ' + esc(when(m.website_posted_at)) : 'not confirmed'}.</p>`
            : `<p>${m.days_to_post < 0 ? pill('Past the posting deadline', 'bad') : `Post by <b>${esc(day(m.post_by))}</b>`} <span class="small muted">so the notice is up for three business days before the meeting (Tex. Gov't Code §551.043). How those days are counted is for the district's counsel.</span></p>`}
          ${!locked && m.blockers.length ? `<div class="govblock"><b>Before this can be published</b><ul>${m.blockers.map(b => `<li>${esc(b)}</li>`).join('')}</ul></div>` : ''}
          <div>${o.can_build && !locked ? '<button id="em">Change date, hour or place</button> <button id="ns">Add a section</button>' : ''} <button id="pv">Preview</button>
            ${o.can_publish && !locked ? `<button class="primary" id="pub" ${m.blockers.length ? 'disabled title="See what stands in the way above"' : ''}>Publish the agenda</button>` : ''}
            ${o.can_build && m.status === 'Posted' ? `${m.bulletin_posted_at ? '' : '<button id="cb">Confirm it is on the bulletin board</button>'} ${m.website_posted_at ? '' : '<button id="cw">Confirm it is on the website</button>'}` : ''}
            ${o.can_publish && m.status === 'Posted' ? '<button id="ro">Reopen to change it</button>' : ''} ${m.versions.length ? '<button id="vh">Version history</button>' : ''}</div>`) +
        m.sections.map(s => card(`${esc(s.title)}${s.kind === 'closed' ? ` ${s.closed_under ? pill('Closed under ' + s.closed_under) : pill('Section not named', 'bad')}` : ''}`,
          `<div class="govdrop" data-section="${esc(s.id)}">${s.items.map(i => itemCard(i, o, { drag: !locked, locked })).join('') || `<p class="small muted">${s.kind === 'public comment' ? 'The public may address the Board on agenda items (Tex. Gov\'t Code §551.007).' : 'No items.'}</p>`}</div>
           ${s.kind === 'closed' && o.can_build && !locked ? `<button class="sm" data-sec="${esc(s.id)}">Name the section it is held under</button>` : ''}`)).join('')
        : card('', '<p class="muted">No meeting yet.</p>')) +
      card('Not on an agenda', `<div class="govdrop" data-section="">${(o.unplaced || []).map(i => itemCard(i, o, { drag: true })).join('') || '<p class="small muted">Every item is placed.</p>'}</div>
        ${o.can_prepare ? '<button id="ni">Draft an agenda item</button>' : ''}`);
    bind('#pick', 'change', (e, s) => { location.hash = '#/governance/agendas?m=' + s.value; });
    wireItems(o, all, (o.meetings || []).filter(x => x.status === 'Planned'), m);
    bind('#ni', 'click', () => formDialog('Draft an agenda item', itemFields(), 'Save', f => act('save_agenda_item', { p_id: null, p_fields: itemPayload(f) }, 'Drafted')));
    const meetingForm = x => formDialog(x ? 'Change the meeting' : 'Plan a meeting', [{ name: 'kind', label: 'Kind', type: 'select', options: ['Regular', 'Special', 'Workshop', 'Public hearing', 'Emergency'], value: x?.kind || 'Regular' },
      { name: 'date', label: 'Date', type: 'date', required: true, value: x?.date }, { name: 'time', label: 'Hour', type: 'time', value: x?.starts_at?.slice(0, 5) }, { name: 'place', label: 'Place', full: true, value: x?.place },
      { name: 'why', label: 'For an emergency meeting: the emergency', type: 'textarea', full: true, value: x?.emergency_reason }], 'Save',
      f => act('save_board_meeting', { p_id: x?.id || null, p_kind: f.kind, p_date: f.date, p_starts_at: f.time || null, p_place: f.place || null, p_emergency_reason: f.why || null }, 'Saved'),
      'A notice states the date, hour, place and subject of the meeting (Tex. Gov\'t Code §551.041).');
    bind('#nm', 'click', () => meetingForm(null)); bind('#em', 'click', () => meetingForm(m));
    bind('#ns', 'click', () => formDialog('Add a section', [{ name: 'kind', label: 'Kind', type: 'select', options: [{ value: 'public hearing', label: 'Public hearing' }, { value: 'closed', label: 'Closed session' }, { value: 'action', label: 'Action items' }, { value: 'discussion', label: 'Discussion' }, { value: 'information', label: 'Information' }] },
      { name: 'title', label: 'Title', required: true }, { name: 'under', label: 'For a closed session: the section of chapter 551 it is held under', help: 'A person names it. K12 Stack does not choose one; which section applies is a legal judgment.' }], 'Add',
      f => act('save_agenda_section', { p_meeting: m.id, p_kind: f.kind, p_title: f.title, p_closed_under: f.under || null }, 'Section added')));
    bind('[data-sec]', 'click', (e, b) => { const s = m.sections.find(x => x.id === b.dataset.sec);
      formDialog('Closed session', [{ name: 'under', label: 'Section or sections of chapter 551', required: true, value: s.closed_under || '', help: 'For example 551.074. Confirm with counsel which section applies.' }], 'Save',
        f => act('save_agenda_section', { p_meeting: m.id, p_kind: 'closed', p_title: s.title, p_closed_under: f.under, p_id: s.id }, 'Saved'),
        'Before a closed meeting the presiding officer announces it and identifies the section it is held under (Tex. Gov\'t Code §551.101).'); });
    bind('#pv', 'click', () => openDialog('Agenda preview', `<pre class="govpre">${esc(m.preview)}</pre><p class="small muted">${locked ? 'As it stands.' : 'A draft. It is not published.'}</p>`));
    bind('#vh', 'click', () => openDialog('Version history', m.versions.map(v => `<h3>Version ${v.version}</h3><p class="small muted">Published ${esc(when(v.published_at))} by ${esc(v.by || '')}${v.note ? ' · ' + esc(v.note) : ''}</p><pre class="govpre">${esc(v.body)}</pre>`).join('')));
    bind('#pub', 'click', () => formDialog('Publish the agenda', [{ name: 'note', label: 'Note for the record (optional)' }], 'Publish', async f => {
      const r = await rpc('publish_agenda', { p_meeting: m.id, p_note: f.note || null }).catch(e => (toast(e.message, 'bad'), null)); if (!r) return;
      toast(`Version ${r.version} published. ${r.next}`); pages.Agendas(); },
      `You are publishing the agenda for ${esc(day(m.date))} in your name. It is then fixed; a change needs it reopened and a new notice. Posting on the bulletin board and the website is still yours to do and confirm.`));
    bind('#cb', 'click', () => act('confirm_posting', { p_meeting: m.id, p_where: 'bulletin' }, 'Recorded'));
    bind('#cw', 'click', () => act('confirm_posting', { p_meeting: m.id, p_where: 'website' }, 'Recorded'));
    bind('#ro', 'click', () => formDialog('Reopen the agenda', [{ name: 'why', label: 'Why it is being changed', type: 'textarea', required: true, full: true }], 'Reopen',
      f => act('reopen_agenda', { p_meeting: m.id, p_reason: f.why }, r => r.note), 'The published version stays on the record. A changed agenda needs a new notice.'));
    // drag an item onto a section, or onto "Not on an agenda"; the Move button does the same without a mouse
    if (o.can_build) {
      let dragged = null;
      bind('.govitem[draggable=true]', 'dragstart', (e, el) => { dragged = el.dataset.item; e.dataTransfer.effectAllowed = 'move'; el.classList.add('dragging'); });
      bind('.govitem', 'dragend', (e, el) => el.classList.remove('dragging'));
      bind('.govdrop', 'dragover', (e, el) => { e.preventDefault(); el.classList.add('over'); });
      bind('.govdrop', 'dragleave', (e, el) => el.classList.remove('over'));
      bind('.govdrop', 'drop', (e, el) => { e.preventDefault(); el.classList.remove('over'); if (!dragged || !m) return;
        act('place_agenda_item', { p_item: dragged, p_meeting: el.dataset.section ? m.id : null, p_section: el.dataset.section || null }, r => r.section ? `Moved to ${r.section}` : 'Taken off the agenda'); });
    }
  },

  async 'Calendar'() {
    const o = await soft(rpc('governance_calendar'), null);
    if (!o) { main().innerHTML = head('Governance calendar', 'Your role does not include Board Services.'); return; }
    const obs = o.obligations || [], open = obs.filter(x => x.status !== 'Done'), reqs = o.requirements || [];
    const byMonth = {}; open.forEach(x => { const k = x.due_on ? x.due_on.slice(0, 7) : 'No date'; (byMonth[k] ||= []).push(x); });
    (o.meetings || []).forEach(m => { (byMonth[m.date.slice(0, 7)] ||= []); });
    const keys = Object.keys(byMonth).sort((a, b) => a === 'No date' ? 1 : b === 'No date' ? -1 : a.localeCompare(b));
    const monthName = k => k === 'No date' ? 'No date yet' : new Date(k + '-15').toLocaleDateString('en-US', { month: 'long', year: 'numeric' });
    main().innerHTML = head('Governance calendar', 'What the district must bring to the Board and when, month by month. An obligation with a verified source shows its citation; one without says it needs legal review, and its date is the district\'s own.',
      [o.can_setup ? '<button id="nb">Non-business days</button>' : '', o.can_prepare ? '<button class="primary" id="no">Add an obligation</button>' : ''].join(' ')) +
      keys.map(k => card(monthName(k), ((o.meetings || []).filter(m => m.date.slice(0, 7) === k).map(m => `<div class="govmeet"><a href="#/governance/agendas?m=${esc(m.id)}"><b>${esc(day(m.date))}</b> ${esc(m.kind)} meeting</a> ${status(m.status)} <span class="small muted">${m.items} items · post by ${esc(day(m.post_by))}</span></div>`).join('')) +
        table(byMonth[k], [{ h: 'Obligation', html: x => `<b>${esc(x.title)}</b> ${x.sample ? SAMPLE : ''}<div class="small muted">${esc(x.category)}${x.repeats_months ? ` · repeats every ${x.repeats_months} months` : ''}</div>` },
          { h: 'Due', v: x => x.due_on ? day(x.due_on) : '' }, { h: 'Owner', html: x => x.responsible ? esc(x.responsible) : pill('No owner', 'warn') }, { h: 'Meeting', v: x => x.target_date ? day(x.target_date) : '' },
          { h: 'Source', html: law }, { h: 'Status', html: x => status(x.status) },
          { h: '', html: x => o.can_prepare ? `<button class="sm" data-ob="${esc(x.id)}">Edit</button> <button class="sm" data-done="${esc(x.id)}">Done</button>` : '' }], { empty: 'No obligations this month.', search: false }))).join('') +
      card('Requirements register', '<p class="small">What the law requires of a Texas school board, as far as it has been read for K12 Stack. A requirement is enforced only when it is verified. This is not legal advice.</p>' +
        table(reqs, [{ h: 'Requirement', html: r => `<b>${esc(r.title)}</b><div class="small">${esc(r.requires)}</div>${r.note ? `<div class="small muted">${esc(r.note)}</div>` : ''}` },
          { h: 'Authority', html: r => r.authority ? `<a href="${esc(r.source_url)}" target="_blank" rel="noopener">${esc(r.authority)}</a><div class="small muted">Read ${esc(day(r.last_reviewed))}</div>` : '<span class="small muted">Not read</span>' },
          { h: 'Status', html: r => r.status === 'VERIFIED' ? pill('Verified', 'ok') : pill('Needs legal review', 'warn') }, { h: 'When', v: r => r.recurrence },
          { h: '', html: r => o.can_prepare && ['yearly', 'on an event', 'once per term'].includes(r.recurrence) && !r.adopted ? `<button class="sm" data-adopt="${esc(r.key)}">Put on the calendar</button>` : r.adopted ? '<span class="small muted">On the calendar</span>' : '' }], { search: true }));
    bind('#no', 'click', () => obligationForm(null, o.meetings || [], o.people || []));
    bind('[data-ob]', 'click', (e, b) => obligationForm(obs.find(x => x.id === b.dataset.ob), o.meetings || [], o.people || []));
    bind('[data-done]', 'click', (e, b) => act('save_obligation', { p_id: b.dataset.done, p_fields: { status: 'Done' } }, r => r.next ? 'Done. The next one is on the calendar.' : 'Done'));
    bind('[data-adopt]', 'click', (e, b) => { const r = reqs.find(x => x.key === b.dataset.adopt); obligationForm({ title: r.title, requirement: r.key, category: 'Other', repeats_months: r.recurrence === 'yearly' ? 12 : null }, o.meetings || [], o.people || [], true); });
    bind('#nb', 'click', () => formDialog('Non-business days', [{ name: 'day', label: 'Day', type: 'date', required: true }, { name: 'label', label: 'What it is', required: true, placeholder: 'Winter break' }], 'Add',
      f => act('save_non_business_day', { p_day: f.day, p_label: f.label }, 'Added'),
      `Days the district is closed are not counted when the posting deadline is worked out. On file: ${(o.non_business_days || []).map(d => `${esc(day(d.day))} (${esc(d.label)})`).join(', ') || 'none'}. Whether a given day counts as a business day is for the district's counsel.`));
  },

  async 'Meetings'() {
    const want = decodeURIComponent(location.hash.split('?m=')[1] || '') || null;
    const o = await soft(rpc('governance_meeting_record', { p_meeting: want }), null);
    if (!o) { main().innerHTML = head('Meetings', 'Your role does not include Board Services.'); return; }
    const m = o.meeting, mem = o.members || [], mn = m?.minutes, closedRec = mn?.status === 'Approved', present = new Set(m?.present || []);
    const items = (m?.sections || []).flatMap(s => s.items.map(i => ({ ...i, sectionKind: s.kind })));
    main().innerHTML = head('Meetings', 'What the Board did. A person records who was present, each motion and how each trustee voted. Minutes are assembled from that record and stay a draft until the Board approves them.',
      o.can_setup ? '<button id="nt">Add a trustee</button>' : '') +
      card('', (o.meetings || []).length ? `<label class="small">Meeting <select id="pick">${o.meetings.map(x => `<option value="${esc(x.id)}" ${m && x.id === m.id ? 'selected' : ''}>${esc(day(x.date))} · ${esc(x.kind)} · ${esc(x.status)}</option>`).join('')}</select></label>`
        : '<p class="muted">No meeting has been held yet. A meeting appears here on its date, once its agenda is published.</p>') +
      (m ? card(`${esc(m.kind)} meeting, ${esc(day(m.date))} ${m.sample ? SAMPLE : ''}`, `<p><b>Present:</b> ${m.attendance_recorded ? esc(mem.filter(b => present.has(b.id)).map(b => b.name).join(', ') || 'no one') : 'not recorded yet'}
          ${m.attendance_recorded ? ` · <b>Absent:</b> ${esc(mem.filter(b => !present.has(b.id)).map(b => b.name).join(', ') || 'none')}` : ''}</p>
          ${o.can_record && !closedRec ? `<button id="att">${m.attendance_recorded ? 'Correct who was present' : 'Record who was present'}</button>` : ''}`) +
        m.sections.filter(s => s.items.length || s.kind === 'closed').map(s => card(esc(s.title), s.kind === 'closed'
          ? `<p class="small">Held in closed session${s.closed_under ? ' under Tex. Gov\'t Code §' + esc(s.closed_under) : ''}. No motion is recorded here: a final action, decision or vote is made in open meeting (Tex. Gov't Code §551.102). Nothing discussed in closed session is kept on this screen.</p>`
          : s.items.map(i => `<div class="govitem"><div><b>${esc(i.title)}</b> ${pill(typeName(i.action_type))} ${i.motions.length ? '' : i.outcome ? pill(i.outcome, 'ok') : pill('No outcome recorded', 'warn')}</div>
              ${i.recommendation ? `<div class="small muted">Asked: ${esc(i.recommendation)}</div>` : ''}
              ${i.motions.map(x => `<div class="small"><b>Motion:</b> ${esc(x.motion)} Moved by ${esc(x.moved_by)}${x.seconded_by ? ', seconded by ' + esc(x.seconded_by) : ''}. ${pill(x.outcome, x.outcome === 'Carried' ? 'ok' : 'warn')} ${x.ayes} aye, ${x.noes} no ${x.sample ? SAMPLE : ''}
                ${o.can_record && !closedRec ? `<button class="sm" data-strike="${esc(x.id)}">Strike this entry</button>` : ''}</div>`).join('')}
              ${i.outcome_note ? `<div class="small">${esc(i.outcome_note)}</div>` : ''}
              ${o.can_record && !closedRec && m.status === 'Held' ? `<div class="govact"><button class="sm primary" data-motion="${esc(i.id)}">Record a motion</button> <button class="sm" data-out="${esc(i.id)}">No vote: record what happened</button>
                ${o.can_prepare ? `<button class="sm" data-dir="${esc(i.id)}">Add a directive</button>` : ''}</div>` : ''}</div>`).join(''))).join('') +
        card('Minutes', mn ? `<p>${mn.status === 'Approved' ? pill('Approved by the Board', 'ok') + ' ' + esc(day(mn.approved_at)) : pill(mn.status === 'Draft' ? 'DRAFT' : 'In review, not yet approved', 'warn') + ' These are not official minutes until the Board approves them.'}
              ${mn.edited ? '<span class="small muted">Edited by hand after they were assembled.</span>' : '<span class="small muted">Assembled from the record. Nothing was added.</span>'}</p>
              ${mn.behind ? '<div class="notice">A motion was recorded after this draft was made, so the draft does not have it. Press Rebuild from the record.</div>' : ''}<pre class="govpre">${esc(mn.body)}</pre>
            <div>${o.can_record && mn.status === 'Draft' ? '<button id="md">Rebuild from the record</button> <button id="me">Edit</button> <button class="primary" id="mr">Send for review</button>' : ''}
              ${o.can_review && mn.status === 'In review' ? `<button id="mb">Back to draft</button> ${mn.mine ? '<span class="small muted">You drafted these, so someone else records the approval.</span>' : '<button class="primary" id="ma">Record the Board\'s approval</button>'}` : ''}</div>`
          : `<p class="muted">No minutes yet.</p>${o.can_record && m.status === 'Held' ? '<button class="primary" id="md">Assemble draft minutes</button>' : ''}`) +
        card('Directives from this meeting', table(m.directives, [{ h: 'What the Board asked for', k: 'description' }, { h: 'Owner', html: d => d.responsible ? esc(d.responsible) : pill('No owner', 'warn') }, { h: 'Due', v: d => d.due_on ? day(d.due_on) : '' },
          { h: 'Status', html: d => status(d.status) }], { empty: 'None recorded.', search: false }) + (o.can_prepare && m.status === 'Held' ? '<button id="nd">Add a directive</button> ' : '') + go('directives', 'All directives'))
        : '');
    bind('#pick', 'change', (e, s) => { location.hash = '#/governance/meetings?m=' + s.value; });
    bind('#nt', 'click', () => formDialog('Add a trustee', [{ name: 'name', label: 'Name', required: true }, { name: 'office', label: 'Office', type: 'select', options: ['Trustee', 'President', 'Vice President', 'Secretary'] },
      { name: 'seat', label: 'Seat or position' }, { name: 'term', label: 'Term ends', type: 'date' }], 'Save', f => act('save_board_member', { p_name: f.name, p_office: f.office, p_seat: f.seat || null, p_term_ends: f.term || null }, 'Saved')));
    const memberChecks = (name, on) => mem.map(b => `<label class="check"><input type="checkbox" name="${name}" value="${esc(b.id)}" ${on(b) ? 'checked' : ''}> ${esc(b.name)}${b.office !== 'Trustee' ? ', ' + esc(b.office) : ''}</label>`).join('');
    bind('#att', 'click', () => { openDialog('Who was present', `<form id="af">${memberChecks('p', b => !m.attendance_recorded || present.has(b.id))}<p class="small muted">Untick anyone who was absent.</p><button class="primary">Save</button></form>`);
      document.getElementById('af').addEventListener('submit', e => { e.preventDefault(); act('hold_meeting', { p_meeting: m.id, p_present: [...e.target.querySelectorAll('input:checked')].map(x => x.value) }, 'Recorded'); }); });
    bind('[data-motion]', 'click', (e, b) => { const i = items.find(x => x.id === b.dataset.motion), here = mem.filter(x => present.has(x.id)), opt = here.map(x => `<option value="${esc(x.id)}">${esc(x.name)}</option>`).join('');
      openDialog(`Record a motion: ${i.title}`, `<form id="mf"><label>The motion, as it was made<textarea name="motion" required>${esc(i.recommendation || '')}</textarea></label>
        <label>Moved by<select name="by" required>${opt}</select></label><label>Seconded by<select name="sec"><option value="">No second recorded</option>${opt}</select></label>
        <fieldset><legend>How each trustee present voted</legend>${here.map(x => `<label class="row">${esc(x.name)} <select name="v_${esc(x.id)}" required><option value="">Choose</option><option>Aye</option><option>No</option><option>Abstain</option><option>Recused</option></select></label>`).join('')}</fieldset>
        <label>Outcome the presiding officer declared<select name="out" required><option value="">Choose</option><option>Carried</option><option>Failed</option><option>Tabled</option><option>Withdrawn</option></select></label>
        <p class="small muted">Enter what happened. Nothing is filled in for you: no vote, no second and no outcome.</p><button class="primary">Record</button></form>`);
      document.getElementById('mf').addEventListener('submit', async ev => { ev.preventDefault(); const f = Object.fromEntries(new FormData(ev.target));
        const votes = here.filter(x => f['v_' + x.id]).map(x => ({ member: x.id, vote: f['v_' + x.id] }));
        await act('record_motion', { p_meeting: m.id, p_item: i.id, p_motion: f.motion, p_moved_by: f.by, p_seconded_by: f.sec || null, p_votes: votes, p_outcome: f.out }, r => r.check || `Recorded: ${r.ayes} aye, ${r.noes} no.`); }); });
    bind('[data-out]', 'click', (e, b) => formDialog('What happened to this item', [{ name: 'o', label: 'Outcome', type: 'select', options: ['Presented', 'Discussed', 'Tabled', 'Not reached'] }, { name: 'n', label: 'Note for the minutes', type: 'textarea', full: true }], 'Record',
      f => act('note_item_outcome', { p_item: b.dataset.out, p_outcome: f.o, p_note: f.n || null }, 'Recorded')));
    bind('[data-strike]', 'click', (e, b) => formDialog('Strike this entry', [{ name: 'why', label: 'What was wrong with it', type: 'textarea', required: true, full: true }], 'Strike',
      f => act('strike_motion', { p_motion: b.dataset.strike, p_reason: f.why }, 'Struck. It stays on the record, out of the minutes.'), 'For an entry made in error. It is not deleted.'));
    const dirForm = item => formDialog('Add a directive', [{ name: 'd', label: 'What the Board asked for', type: 'textarea', required: true, full: true }, { name: 'dept', label: 'Department' },
      { name: 'who', label: 'Owner', type: 'select', blank: 'No one yet', options: o.people || [] }, { name: 'due', label: 'Due', type: 'date' }], 'Save',
      f => act('save_directive', { p_id: null, p_fields: { description: f.d, meeting: m.id, item: item || '', department: f.dept, responsible: f.who || '', due_on: f.due || '' } }, 'Directive added'),
      'Record what the Board actually asked for. A directive is not a vote.');
    bind('[data-dir]', 'click', (e, b) => dirForm(b.dataset.dir)); bind('#nd', 'click', () => dirForm(null));
    bind('#md', 'click', () => act('draft_minutes', { p_meeting: m.id }, r => r.note));
    bind('#me', 'click', () => formDialog('Edit the draft minutes', [{ name: 'b', label: 'Minutes', type: 'textarea', required: true, full: true, value: mn.body }], 'Save', f => act('edit_minutes', { p_meeting: m.id, p_body: f.b }, 'Saved'),
      'Rebuilding from the record replaces your edits. Do not add a motion, a second or a vote that is not on the record.'));
    bind('#mr', 'click', () => act('set_minutes_status', { p_meeting: m.id, p_status: 'In review' }, 'Sent for review'));
    bind('#mb', 'click', () => act('set_minutes_status', { p_meeting: m.id, p_status: 'Draft' }, 'Back to draft'));
    bind('#ma', 'click', () => formDialog('Record the Board\'s approval', [{ name: 'mo', label: 'The motion that approved these minutes', type: 'select', options: m.later_motions || [] }], 'Record',
      f => act('record_minutes_approval', { p_meeting: m.id, p_motion: f.mo }, 'Approved'), (m.later_motions || []).length ? 'Minutes become official when the Board approves them at a later meeting.' : 'No carried motion at a later meeting is on record yet. Record that meeting first.'));
  },

  async 'Directives'() {
    const o = await soft(rpc('governance_directives'), null);
    if (!o) { main().innerHTML = head('Directives and decisions', 'Your role does not include Board Services.'); return; }
    const ds = o.directives || [], open = ds.filter(d => ['Open', 'In progress', 'Reported back'].includes(d.status));
    main().innerHTML = head('Directives and decisions', `What the Board asked for and what it decided. A directive stays here until it is done. ${ds.some(d => d.sample) ? SAMPLE : ''}`) +
      kpis([{ label: 'Open', value: go('directives', open.length) }, { label: 'Overdue', value: go('directives', open.filter(d => d.days < 0).length), tone: open.some(d => d.days < 0) ? 'bad' : 'ok' },
        { label: 'No owner', value: go('directives', open.filter(d => !d.responsible).length), tone: open.some(d => !d.responsible) ? 'warn' : 'ok' },
        { label: 'Due in 14 days', value: go('directives', open.filter(d => d.days >= 0 && d.days <= 14).length) }, { label: 'Decisions on record', value: go('directives', (o.decisions || []).length) }]) +
      card('Directives', table(ds, [{ h: 'What the Board asked for', html: d => `<b>${esc(d.description)}</b> ${d.sample ? SAMPLE : ''}<div class="small muted">${go('meetings?m=' + d.meeting, 'Meeting of ' + esc(day(d.meeting_date)))}${d.item ? ' · ' + esc(d.item) : ''}${d.note ? ' · ' + esc(d.note) : ''}</div>` },
        { h: 'Owner', html: d => d.responsible ? esc(d.responsible) + (d.department ? `<div class="small muted">${esc(d.department)}</div>` : '') : pill('No owner', 'warn') },
        { h: 'Due', html: d => d.due_on ? esc(day(d.due_on)) + (d.days < 0 && open.includes(d) ? ' ' + pill(`${-d.days} days late`, 'bad') : '') : '' }, { h: 'Report back', v: d => d.report_date ? day(d.report_date) : '' },
        { h: 'Status', html: d => status(d.status) }, { h: '', html: d => o.can_prepare && open.includes(d) ? `<button class="sm" data-d="${esc(d.id)}">Update</button>` : '' }], { empty: 'No directives yet. Add one from the meeting it came from.' })) +
      card('Decisions', table(o.decisions || [], [{ h: 'Meeting', html: d => go('meetings?m=' + d.meeting, esc(day(d.date))) }, { h: 'Motion', html: d => `${esc(d.motion)} ${d.sample ? SAMPLE : ''}${d.item ? `<div class="small muted">${esc(d.item)}</div>` : ''}` },
        { h: 'Outcome', html: d => pill(d.outcome, d.outcome === 'Carried' ? 'ok' : 'warn') }, { h: 'Vote', v: d => `${d.ayes} aye, ${d.noes} no` }], { empty: 'No motions recorded yet.' }));
    bind('[data-d]', 'click', (e, b) => { const d = ds.find(x => x.id === b.dataset.d);
      formDialog('Update the directive', [{ name: 'status', label: 'Status', type: 'select', options: ['Open', 'In progress', 'Reported back', 'Done', 'Dropped'], value: d.status }, { name: 'who', label: 'Owner', type: 'select', blank: 'No one yet', options: o.people || [], value: d.responsible_id },
        { name: 'dept', label: 'Department', value: d.department }, { name: 'due', label: 'Due', type: 'date', value: d.due_on },
        { name: 'rep', label: 'Report back at', type: 'select', blank: 'Not decided', options: (o.meetings || []).filter(x => x.status !== 'Held').map(x => ({ value: x.id, label: `${day(x.date)} · ${x.kind}` })), value: d.report_meeting },
        { name: 'note', label: 'Note', type: 'textarea', full: true, value: d.note, help: 'Needed to mark it done or dropped: how it was completed, or why it was dropped.' }], 'Save',
        f => act('save_directive', { p_id: d.id, p_fields: { status: f.status, responsible: f.who || '', department: f.dept, due_on: f.due || '', report_meeting: f.rep || '', note: f.note } }, 'Saved')); });
  },

  // The policy library (0169). An adopted text is never edited here: a change is a revision shown against it, and it
  // becomes the policy only when a person records the Board's carried motion.
  async 'Policies'() {
    const h = location.hash, pid = decodeURIComponent(h.split('?p=')[1] || '') || null, q = decodeURIComponent(h.split('?q=')[1] || '') || null;
    if (pid) return policyPage(pid);
    const o = await soft(rpc('governance_policies', { p_q: q }), null);
    if (!o) { main().innerHTML = head('Policies', 'Your role does not include Board Services.'); return; }
    const ps = o.policies || [], c = o.counts || {}, secs = [...new Set(ps.map(p => p.section))].sort();
    const due = p => p.status !== 'In force' ? status('Retired') : p.review_days == null ? '' : p.review_days < 0 ? pill(`Review ${-p.review_days} days late`, 'bad') : p.review_days <= 90 ? pill(`Review in ${p.review_days} days`, 'warn') : esc(day(p.next_review_on));
    main().innerHTML = head('Policies', `What the Board has adopted, when each policy is next reviewed, and what is proposed. An adopted text is never edited: a change is a revision the Board adopts. ${ps.some(p => p.sample) ? SAMPLE : ''}`,
        o.can_manage ? '<button class="primary" id="pf">File an adopted policy</button> <button id="pp">Choose what the public reads</button>' : '') +
      kpis([{ label: 'In force', value: go('policies', c.in_force ?? 0) }, { label: 'Review overdue', value: go('policies', c.review_due ?? 0), tone: c.review_due ? 'bad' : 'ok' },
        { label: 'Review in 90 days', value: go('policies', c.review_soon ?? 0), tone: c.review_soon ? 'warn' : 'ok' }, { label: 'Revisions in progress', value: go('policies', c.revisions ?? 0) },
        { label: 'No text on file', value: go('policies', c.no_text ?? 0), tone: c.no_text ? 'warn' : 'ok' },
        { label: 'On the public page', value: num(ps.filter(p => p.public).length), sub: q ? 'of these' : '' }]) +
      `<form id="pq" class="row" style="gap:8px;margin:12px 0"><input name="q" type="search" placeholder="Search codes, titles and adopted text" value="${esc(q || '')}" aria-label="Search policies" style="flex:1"><button>Search</button>${q ? go('policies', 'Clear') : ''}</form>` +
      (q ? `<p class="small muted">${ps.length} ${ps.length === 1 ? 'policy matches' : 'policies match'} "${esc(q)}". The search reads adopted text only, not proposed revisions.</p>` : '') +
      (ps.length ? secs.map(sec => card(`Section ${esc(sec)}`, table(ps.filter(p => p.section === sec), [
        { h: 'Policy', html: p => `<a href="#/governance/policies?p=${esc(p.id)}"><b>${esc(p.code)} (${esc(p.kind.toUpperCase())})</b> ${esc(p.title)}</a> ${p.sample ? SAMPLE : ''}${p.found_in === 'text' ? '<div class="small muted">Found in the adopted text</div>' : ''}` },
        { h: 'Owner', v: p => p.department || '' }, { h: 'Adopted', html: p => (p.adopted_on ? esc(day(p.adopted_on)) : pill('No date on file', 'warn')) + (p.has_text ? '' : ' ' + pill('No text on file', 'warn')) },
        { h: 'Version', v: p => p.version }, { h: 'Public', html: p => p.public ? pill('Public', 'ok') : '<span class="muted">Staff only</span>' }, { h: 'Next review', html: due }, { h: 'Proposed', html: p => p.revision ? pill('Revision: ' + p.revision.toLowerCase(), 'warn') : '' }], { search: false, cls: 'govfixed' }))).join('')
        : `<div class="empty">${q ? 'No adopted policy matches.' : 'No policies on file yet. File the ones the Board has adopted, or bring them in under Import.'}</div>`);
    document.getElementById('pq')?.addEventListener('submit', e => { e.preventDefault(); const v = new FormData(e.target).get('q').trim(); location.hash = '#/governance/policies' + (v ? '?q=' + encodeURIComponent(v) : ''); });
    bind('#pp', 'click', () => publicChoice(ps.filter(p => p.status === 'In force')));
    bind('#pf', 'click', () => formDialog('File an adopted policy', [{ name: 'code', label: 'Code', required: true }, { name: 'kind', label: 'Type', type: 'select', options: ['Local', 'Legal', 'Regulation', 'Exhibit'] },
      { name: 'title', label: 'Title', required: true, full: true }, { name: 'on', label: 'Date on the adopted policy', type: 'date' }, { name: 'mo', label: 'Months between reviews', type: 'number', min: 1, help: 'Blank uses the district setting.' },
      { name: 'dept', label: 'Department that owns it' }, { name: 'src', label: 'Where this copy came from' }, { name: 'body', label: 'The adopted text', type: 'textarea', full: true }], 'File',
      f => act('file_policy', { p_code: f.code, p_kind: f.kind, p_title: f.title, p_body: f.body || null, p_adopted_on: f.on || null, p_review_months: f.mo ? +f.mo : null, p_department: f.dept || null, p_document: null, p_source_note: f.src || null }, 'Filed'),
      'For a policy the Board has already adopted, as it reads today. A change that is not adopted yet is a revision.'));
  },
};

// Word-by-word comparison of the adopted text and the proposed text. Long texts are compared paragraph by paragraph.
function redline(a, b) {
  const split = (t, re) => (t || '').split(re).filter(x => x !== '');
  let x = split(a, /(\s+)/), y = split(b, /(\s+)/);
  if (x.length * y.length > 4e6) { x = split(a, /(\n+)/); y = split(b, /(\n+)/); }
  const n = x.length, m = y.length, w = m + 1, L = new Uint32Array((n + 1) * w);
  for (let i = n - 1; i >= 0; i--) for (let j = m - 1; j >= 0; j--) L[i * w + j] = x[i] === y[j] ? L[(i + 1) * w + j + 1] + 1 : Math.max(L[(i + 1) * w + j], L[i * w + j + 1]);
  const out = []; let i = 0, j = 0, added = 0, removed = 0;
  const push = (k, t) => { if (out.length && out[out.length - 1][0] === k) out[out.length - 1][1] += t; else out.push([k, t]); };
  while (i < n || j < m) {
    if (i < n && j < m && x[i] === y[j]) { push('same', x[i]); i++; j++; }
    else if (j < m && (i === n || L[i * w + j + 1] >= L[(i + 1) * w + j])) { push('ins', y[j]); if (y[j].trim()) added++; j++; }
    else { push('del', x[i]); if (x[i].trim()) removed++; i++; }
  }
  return { added, removed, html: out.map(([k, t]) => k === 'same' ? esc(t) : k === 'ins' ? `<ins class="govins">${esc(t)}</ins>` : `<del class="govdel">${esc(t)}</del>`).join('') };
}

// Which adopted policies are on the district's public page (0362). Staff read every one either way.
const LICENSED = 'Anyone can read a public policy, without a sign-in. Check first that the district may publish the text: policy text is often licensed.';
function publicChoice(ps) {
  openDialog('Choose what the public reads', `<p class="muted">${LICENSED}</p><form id="pubf">${table(ps, [{ h: 'Public', html: p => `<input type="checkbox" name="p" value="${esc(p.id)}" aria-label="${esc(p.code)} ${esc(p.title)} on the public page" ${p.public ? 'checked' : ''}>` },
    { h: 'Policy', html: p => `<b>${esc(p.code)} (${esc(p.kind.toUpperCase())})</b> ${esc(p.title)}` }, { h: 'Adopted', v: p => p.adopted_on ? day(p.adopted_on) : 'No date on file' }], { limit: 5000 })}<div class="formactions"><button class="primary">Save</button></div></form>`, d =>
    d.querySelector('#pubf').addEventListener('submit', async e => { e.preventDefault();
      const on = new Set([...e.target.querySelectorAll('input[name=p]:checked')].map(x => x.value)), add = ps.filter(p => !p.public && on.has(p.id)).map(p => p.id), off = ps.filter(p => p.public && !on.has(p.id)).map(p => p.id);
      if (off.length && add.length) { try { await rpc('set_policy_public', { p_policies: off, p_public: false }); } catch (x) { return toast(x.message, 'bad'); } return act('set_policy_public', { p_policies: add, p_public: true }, 'Saved'); }
      if (off.length || add.length) return act('set_policy_public', { p_policies: off.length ? off : add, p_public: !off.length }, 'Saved');
      toast('Nothing changed.'); }));
}

async function policyPage(id) {
  const o = await soft(rpc('governance_policy', { p_id: id }), null);
  if (!o || !o.policy) { main().innerHTML = head('Policy', o ? 'No such policy.' : 'Your role does not include Board Services.') + `<p>${go('policies', 'All policies')}</p>`; return; }
  const p = o.policy, vs = o.versions || [], rs = o.revisions || [], cur = vs.find(v => v.status === 'In force'), open = rs.find(r => ['Draft', 'Legal review', 'Ready for the Board', 'With the Board'].includes(r.status));
  const adoptedBy = v => v.motion ? `Adopted by Board motion: "${esc(v.motion)}" (${go('meetings?m=' + v.meeting, 'the meeting record')})` : 'Filed as already adopted' + (v.source_note ? `. Source: ${esc(v.source_note)}` : '');
  const revCard = r => { const d = redline(r.base_body, r.proposed_body), live = r === open;
    const next = !live ? '' : r.status === 'Draft' ? (o.can_prepare ? `<button data-edit="${esc(r.id)}">Edit the proposed text</button> <button class="primary" data-move="${esc(r.id)}" data-to="${o.legal_required ? 'Legal review' : 'Ready for the Board'}">${o.legal_required ? 'Send to legal review' : 'Mark ready for the Board'}</button>` : '')
      : r.status === 'Legal review' ? (o.can_legal && !r.mine ? `<button class="primary" data-legal="${esc(r.id)}">Record the legal review</button>` : `<span class="small muted">${r.mine ? 'Someone other than the drafter records the legal review.' : 'Waiting for a person to record the legal review.'}</span>`) + (o.can_prepare ? ` <button data-move="${esc(r.id)}" data-to="Draft">Back to draft</button>` : '')
      : r.status === 'Ready for the Board' ? (o.can_build ? `<button class="primary" data-send="${esc(r.id)}">Send to the Board as an agenda item</button>` : '') + (o.can_prepare ? ` <button data-move="${esc(r.id)}" data-to="Draft">Back to draft</button>` : '')
      : `<span class="small">${r.item_date ? `On the agenda for ${go('agendas?m=' + r.item_meeting, esc(day(r.item_date)))}.` : `Proposed to the Board; not on an agenda yet. Place it under ${go('agendas', 'Agendas')}.`}</span>` +
        (o.can_record && !r.mine && (r.motions || []).length ? ` <button class="primary" data-act="${esc(r.id)}">Record the Board's action</button>` : r.mine && (r.motions || []).length ? ' <span class="small muted">Someone other than the drafter records the Board\'s action.</span>' : '');
    return card(`${live ? 'Proposed revision' : 'Revision'} · ${esc(r.status)}`, `<div class="govblock"><b>Not adopted.</b> This is a proposal against version ${esc(r.base_no)}. ${r.status === 'Adopted' ? 'The Board adopted it; it is now a version below.' : 'The policy in force is the adopted text.'} ${r.sample ? SAMPLE : ''}</div>
      <p><b>Why:</b> ${esc(r.reason)}</p><p class="small muted">Origin: ${esc(r.origin)}${r.origin_note ? ' · ' + esc(r.origin_note) : ''}${r.origin !== 'District' ? '. Where a revision comes from does not make it binding; the Board decides.' : ''} · Drafted by ${esc(r.drafted_by || 'unknown')}, ${esc(day(r.created_at))}</p>
      ${r.legal_at ? `<p class="small">Legal review recorded by ${esc(r.legal_by)} on ${esc(day(r.legal_at))}: ${esc(r.legal_note)}</p>` : ''}${r.closed_note ? `<p class="small">${esc(r.closed_note)}</p>` : ''}
      <p class="small muted">${d.added} words added, ${d.removed} removed. Added text is underlined; removed text is struck through.</p><pre class="govpre govred">${d.html}</pre>
      <div class="row" style="gap:8px;margin-top:10px">${next}${live && o.can_prepare && r.status !== 'With the Board' ? ` <button data-wd="${esc(r.id)}">Withdraw</button>` : ''}</div>`); };
  main().innerHTML = head(`${p.code} (${p.kind.toUpperCase()}) ${p.title}`, `${go('policies', 'All policies')} · ${p.status === 'Retired' ? 'Retired' : `Version ${esc(cur?.no ?? '')} in force`} ${p.sample ? SAMPLE : ''}`,
      (o.can_prepare && !open && p.status === 'In force' && cur?.body ? '<button class="primary" id="pr">Propose a revision</button> ' : '') + (o.can_manage ? '<button id="pv">Record a review</button> <button id="pe">Owner and review cycle</button>' + (p.status === 'In force' ? ` <button id="pubt">${p.public ? 'Take it off the public page' : 'Put it on the public page'}</button>` : '') : '')) +
    kpis([{ label: 'Adopted', value: cur?.adopted_on ? esc(day(cur.adopted_on)) : 'No date on file' }, { label: 'Last reviewed', value: p.last_reviewed_on ? esc(day(p.last_reviewed_on)) : 'Never' },
      { label: 'Next review', value: p.next_review_on ? esc(day(p.next_review_on)) : 'Not set', tone: p.review_days < 0 ? 'bad' : p.review_days <= 90 ? 'warn' : 'ok' },
      { label: 'Review cycle', value: `${esc(p.review_months_used)} months${p.review_months ? '' : ' (district setting)'}` }, { label: 'Owner', value: esc(p.owner || p.department || 'No owner') }, { label: 'Who reads it', value: p.public ? 'Staff and the public' : 'Staff' }]) +
    (open ? revCard(open) : '') +
    card('Adopted text', cur?.body ? `<p class="small muted">${adoptedBy(cur)}</p><pre class="govpre">${esc(cur.body)}</pre>` : `<div class="empty">No text on file for this policy. ${cur?.has_document ? 'The adopted copy is filed as a document.' : 'A revision can\'t be drafted against a text that is not here.'}</div>`) +
    rs.filter(r => r !== open).map(revCard).join('') +
    card('Versions', table(vs, [{ h: 'Version', v: v => v.no }, { h: 'Adopted', v: v => v.adopted_on ? day(v.adopted_on) : 'No date on file' }, { h: 'How', html: adoptedBy }, { h: 'Status', html: v => pill(v.status, v.status === 'In force' ? 'ok' : '') },
      { h: '', html: v => v.status === 'Superseded' && v.body ? `<button class="sm" data-old="${esc(v.id)}">Read</button>` : '' }], { search: false }));
  const rev = i => rs.find(r => r.id === i);
  bind('#pr', 'click', () => formDialog('Propose a revision', [{ name: 'why', label: 'Why the change is proposed', type: 'textarea', required: true, full: true }, { name: 'origin', label: 'Where it comes from', type: 'select', options: ['District', 'Model policy update', 'Change in law', 'Audit or review', 'Board directive'] },
    { name: 'note', label: 'Reference', help: 'For example the update number, or the bill.' }, { name: 'body', label: 'Proposed text', type: 'textarea', required: true, full: true, value: cur.body }], 'Save the draft',
    f => act('save_policy_revision', { p_id: null, p_fields: { policy: p.id, proposed_body: f.body, reason: f.why, origin: f.origin, origin_note: f.note } }, 'Draft saved. The adopted policy is unchanged.'),
    'Start from the adopted text and change it. The adopted policy stays as it is until the Board adopts the revision.'));
  bind('#pubt', 'click', () => p.public ? act('set_policy_public', { p_policies: [p.id], p_public: false }, 'Off the public page. Staff still read it.')
    : formDialog('Put it on the public page', [], 'Put it on the page', () => act('set_policy_public', { p_policies: [p.id], p_public: true }, 'On the public page.'), LICENSED));
  bind('[data-edit]', 'click', (e, b) => { const r = rev(b.dataset.edit); formDialog('Edit the proposed text', [{ name: 'why', label: 'Why the change is proposed', type: 'textarea', required: true, full: true, value: r.reason }, { name: 'body', label: 'Proposed text', type: 'textarea', required: true, full: true, value: r.proposed_body }], 'Save',
    f => act('save_policy_revision', { p_id: r.id, p_fields: { proposed_body: f.body, reason: f.why } }, 'Saved')); });
  bind('[data-move]', 'click', (e, b) => act('move_policy_revision', { p_revision: b.dataset.move, p_to: b.dataset.to, p_note: null }, b.dataset.to === 'Draft' ? 'Back to draft. An earlier legal review no longer counts.' : 'Moved'));
  bind('[data-legal]', 'click', (e, b) => formDialog('Record the legal review', [{ name: 'n', label: 'Who reviewed it and what they concluded', type: 'textarea', required: true, full: true }], 'Record',
    f => act('move_policy_revision', { p_revision: b.dataset.legal, p_to: 'Ready for the Board', p_note: f.n }, 'Recorded. The revision is ready for the Board.'), 'K12 Stack records that a review happened. It does not review the policy.'));
  bind('[data-wd]', 'click', (e, b) => formDialog('Withdraw this revision', [{ name: 'n', label: 'Why', type: 'textarea', required: true, full: true }], 'Withdraw', f => act('move_policy_revision', { p_revision: b.dataset.wd, p_to: 'Withdrawn', p_note: f.n }, 'Withdrawn. It stays on file.')));
  bind('[data-send]', 'click', (e, b) => act('send_revision_to_board', { p_revision: b.dataset.send }, 'Proposed to the Board. Place it on a meeting under Agendas.'));
  bind('[data-act]', 'click', (e, b) => formDialog('Record the Board\'s action', [{ name: 'mo', label: 'The motion recorded on this item', type: 'select', options: rev(b.dataset.act).motions }], 'Record',
    f => act('record_policy_action', { p_revision: b.dataset.act, p_motion: f.mo }, r => r.adopted ? `Adopted. It is now version ${r.version}; the earlier version stays on file.` : 'Recorded. The policy is unchanged.'),
    'A carried motion files the proposed text as the next version. Any other outcome leaves the policy as it is.'));
  bind('#pv', 'click', () => formDialog('Record a review', [{ name: 'n', label: 'Who reviewed it and what they found', type: 'textarea', required: true, full: true }], 'Record', f => act('record_policy_review', { p_policy: p.id, p_note: f.n }, r => `Recorded. Next review ${day(r.next_review_on)}.`),
    'For a review that found no change is needed. If a change is needed, propose a revision.'));
  bind('#pe', 'click', () => formDialog('Owner and review cycle', [{ name: 'dept', label: 'Department', value: p.department }, { name: 'who', label: 'Owner', type: 'select', blank: 'No one yet', options: o.people || [], value: p.owner_id },
    { name: 'mo', label: 'Months between reviews', type: 'number', min: 1, value: p.review_months, help: 'Blank uses the district setting.' }, { name: 'next', label: 'Next review', type: 'date', value: p.next_review_on }], 'Save',
    f => act('save_policy', { p_id: p.id, p_fields: { department: f.dept, owner: f.who || '', review_months: f.mo || '', next_review_on: f.next || '' } }, 'Saved'), 'This does not change the text.'));
  bind('[data-old]', 'click', (e, b) => { const v = vs.find(x => x.id === b.dataset.old); openDialog(`Version ${v.no}, superseded`, `<p class="small muted">Kept as the Board adopted it. Not in force.</p><pre class="govpre">${esc(v.body)}</pre>`); });
}

function obligationForm(x, meetings, people, isNew) {
  formDialog(x && !isNew ? 'Edit the obligation' : 'Add an obligation', [{ name: 'title', label: 'What must happen', required: true, full: true, value: x?.title },
    { name: 'category', label: 'Category', type: 'select', options: CATEGORIES, value: x?.category || 'Other' }, { name: 'due_on', label: 'Due', type: 'date', value: x?.due_on },
    ...(people.length ? [{ name: 'responsible', label: 'Owner', type: 'select', blank: 'No one yet', options: people, value: x?.responsible_id }] : []),
    { name: 'department', label: 'Department', value: x?.department },
    { name: 'target_meeting', label: 'Board meeting', type: 'select', blank: 'Not decided', options: meetings.filter(m => m.status !== 'Held').map(m => ({ value: m.id, label: `${day(m.date)} · ${m.kind}` })), value: x?.target_meeting },
    { name: 'repeats_months', label: 'Repeats every (months)', type: 'number', min: 1, max: 60, value: x?.repeats_months }, { name: 'note', label: 'Note', type: 'textarea', full: true, value: x?.note }], 'Save',
    f => act('save_obligation', { p_id: x && !isNew ? x.id : null, p_fields: { title: f.title, category: f.category, due_on: f.due_on || '', ...(people.length ? { responsible: f.responsible || '' } : {}), department: f.department,
      target_meeting: f.target_meeting || '', repeats_months: f.repeats_months || '', note: f.note, ...(x?.requirement ? { requirement: x.requirement } : {}) } }, 'Saved'),
    x?.requirement_status && x.requirement_status !== 'VERIFIED' ? 'The law behind this has not been read for K12 Stack. The date is the district\'s own; confirm the requirement with counsel.' : '');
}

function wireItems(o, items, meetings, current) {
  const item = id => items.find(i => i.id === id);
  bind('[data-edit]', 'click', (e, b) => { const i = item(b.dataset.edit); formDialog('Edit the item', itemFields(i), 'Save', f => act('save_agenda_item', { p_id: i.id, p_fields: itemPayload(f) }, 'Saved'),
    i.legal_reviewed || i.exec_reviewed ? 'Changing the summary, the recommendation or the amount clears the reviews already recorded: they were of the item as it was.' : ''); });
  bind('[data-doc]', 'click', (e, b) => formDialog('Attach a document', [{ name: 'file', label: 'Document', type: 'file', required: true, full: true }], 'Attach',
    async f => { try { const d = await fileDocument(f.file, { title: f.file.name, kind: 'board_item' }); await act('attach_item_document', { p_item: b.dataset.doc, p_document: d.id }, 'Attached'); } catch (err) { toast(err.message, 'bad'); } }));
  bind('[data-legal]', 'click', (e, b) => formDialog('Record legal review', [{ name: 'note', label: 'Who reviewed it and what they concluded', type: 'textarea', required: true, full: true }], 'Record',
    f => act('record_item_review', { p_item: b.dataset.legal, p_kind: 'legal', p_note: f.note }, 'Recorded'), 'K12 Stack records that a review happened. It does not perform one.'));
  bind('[data-exec]', 'click', (e, b) => act('record_item_review', { p_item: b.dataset.exec, p_kind: 'executive' }, 'Executive review recorded'));
  bind('[data-ready]', 'click', (e, b) => act('mark_item_ready', { p_item: b.dataset.ready }, 'Ready'));
  bind('[data-wd]', 'click', (e, b) => formDialog('Not for the Board', [{ name: 'note', label: 'Why', type: 'textarea', required: true, full: true }], 'Withdraw', f => act('withdraw_agenda_item', { p_item: b.dataset.wd, p_note: f.note }, 'Withdrawn')));
  bind('[data-move]', 'click', (e, b) => { const i = item(b.dataset.move);
    formDialog(i.meeting ? 'Move the item' : 'Place on a meeting', [{ name: 'meeting', label: 'Meeting', type: 'select', blank: 'Take it off the agenda', options: meetings.filter(m => m.status === 'Planned' || !m.status).map(m => ({ value: m.id, label: `${day(m.date)} · ${m.kind}` })), value: i.meeting || current?.id },
      ...(current ? [{ name: 'section', label: 'Section', type: 'select', blank: 'The usual section for this kind of item', options: current.sections.map(s => ({ value: s.id, label: s.title })), value: i.section }] : [])], 'Save',
      f => act('place_agenda_item', { p_item: i.id, p_meeting: f.meeting || null, p_section: f.meeting === current?.id ? f.section || null : null }, r => r.section ? `Placed in ${r.section}` : 'Taken off the agenda')); });
}
export default pages;
