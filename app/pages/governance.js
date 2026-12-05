// Board and Governance Stack, phase 1 (0167). The command center says what needs attention before the next meeting and
// across the next 180 days. Every screen reads a server function. Readiness, posting dates and what belongs in the
// pipeline are rules on the server, each with its reason. A person publishes an agenda; nothing else can.
import { main, esc, day, when, money, num, rpc, act, head, card, kpis, table, status, pill, bind, openDialog, formDialog, fileDocument, toast } from '../ui.js';

const soft = async (p, d) => { try { const v = await p; return v ?? d; } catch { return d; } };
const go = (v, n) => `<a href="#/governance/${v}">${n}</a>`;
const SAMPLE = pill('Sample data', 'warn');
const TYPES = [{ value: 'approval', label: 'Board approval' }, { value: 'consent', label: 'Consent agenda' }, { value: 'discussion', label: 'Discussion' }, { value: 'information', label: 'Information' },
  { value: 'acknowledgment', label: 'Acknowledgment' }, { value: 'closed', label: 'Closed session' }];
const typeName = t => TYPES.find(x => x.value === t)?.label || t;
const SOURCE = { change_order: 'From Capital Projects', solicitation: 'From Purchasing', requisition: 'From Purchasing', budget_amendment: 'From Finance' };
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
    { name: 'background', label: 'Background', type: 'textarea', full: true, value: i.background }];
}
const itemPayload = f => ({ title: f.title, action_type: f.action_type, department: f.department, summary: f.summary, recommendation: f.recommendation, amount: f.amount, funding_source: f.funding_source,
  procurement_method: f.procurement_method, policy_refs: f.policy_refs, needs_legal_review: !!f.needs_legal_review, background: f.background });

const readyPill = i => i.status === 'Ready' ? pill('Ready', 'ok') : pill(`${i.readiness.passed} of ${i.readiness.checks} checks`, i.readiness.score >= 70 ? 'warn' : 'bad');
const itemCard = (i, o, opts = {}) => `<div class="govitem" draggable="${o.can_build && opts.drag ? 'true' : 'false'}" data-item="${esc(i.id)}">
  <div><b>${esc(i.title)}</b> ${pill(typeName(i.action_type))} ${readyPill(i)} ${i.sample ? SAMPLE : ''}</div>
  <div class="small muted">${[i.department, i.amount != null ? money(i.amount) : '', SOURCE[i.source_kind] ? `${SOURCE[i.source_kind]} (${i.source_ref})` : ''].filter(Boolean).map(esc).join(' · ')}</div>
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
              ${mn.edited ? '<span class="small muted">Edited by hand after they were assembled.</span>' : '<span class="small muted">Assembled from the record. Nothing was added.</span>'}</p><pre class="govpre">${esc(mn.body)}</pre>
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
};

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
