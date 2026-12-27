// Board and Governance Stack, phase 7 (0173): the Chief of Staff workspace and the briefing before a meeting.
// Everything here is assembled from the district's records by fixed rules. No model writes it, nothing predicts, and
// nothing scores or profiles a trustee. Each risk shows the rule that raised it and the records behind it.
import '../gov-style.js';
import { main, esc, day, when, money, num, rpc, act, head, card, kpis, table, pill, bind, formDialog, noAccess, belongsTo, problem } from '../ui.js';

const soft = async (p, d) => { try { const v = await p; return v ?? d; } catch { return d; } };
const SAMPLE = pill('Sample data', 'warn');
const qp = () => new URLSearchParams(location.hash.split('?')[1] || '');
const go = link => `#/governance/${link}`;
const plural = (n, one, many) => `${num(n)} ${n === 1 ? one : many}`;
const noRole = title => { noAccess(title, belongsTo('Board Services')); };
const inDays = n => n == null ? '' : n < 0 ? `${-n} day${n === -1 ? '' : 's'} ago` : n === 0 ? 'today' : n === 1 ? 'tomorrow' : `in ${n} days`;
const KINDS = ['Superintendent priority', 'Board priority', 'District initiative', 'Strategic plan commitment', 'Major project', 'Upcoming decision'];
const sev = s => pill(s, s === 'High' ? 'bad' : 'warn');
const evidence = r => `<details><summary>${plural((r.evidence || []).length, 'record', 'records')} behind this</summary><ul>${(r.evidence || []).map(e => `<li><b>${esc(e.label)}</b>${e.detail ? `<div class="small muted">${esc(e.detail)}</div>` : ''}</li>`).join('')}</ul>
  <p class="small muted">Rule: ${esc(r.rule)}</p></details>`;

const pages = {
  // ---------------------------------------------------------------- the workspace
  async 'Workspace'() {
    const o = await soft(rpc('governance_workspace'), null);
    if (!o) return noRole('Workspace');
    const risks = o.risks || [], dl = o.deadlines || [], ch = o.changed || [], n = o.next_meeting, c = o.commitments || {}, w = o.workload || {}, pr = o.priorities || [];
    const high = risks.filter(r => r.severity === 'High').length;
    main().innerHTML = head('Workspace', `This morning, ${esc(day(o.today))}. ${esc(o.assembled)}`, `<a href="${go('meeting-briefing')}">Briefing for the next meeting</a>`) +
      kpis([{ label: 'Risks on the radar', value: num(risks.length), tone: high ? 'bad' : risks.length ? 'warn' : '', sub: `${num(high)} high` },
        { label: 'Dates in the next two weeks', value: num(dl.length) },
        { label: 'Board directives open', value: num(c.directives_open || 0), tone: c.directives_overdue ? 'bad' : '', sub: `${num(c.directives_overdue || 0)} past due` },
        { label: 'Trustee questions waiting', value: num(c.questions_waiting || 0), tone: c.questions_waiting ? 'warn' : '' },
        { label: 'With legal review', value: num(c.legal_reviews || 0), sub: 'assessments and policy findings' }]) +
      card('Risk radar', risks.length ? risks.map(r => `<div class="govitem"><div>${sev(r.severity)} <b>${esc(r.area)}.</b> <a href="${go(r.link)}">${esc(r.title)}</a></div>${evidence(r)}</div>`).join('')
        : '<div class="empty">Nothing on the radar. Every rule was checked against today\'s records.</div>') +
      card('The next meeting', n ? `<p><b>${esc(day(n.date))}</b>, ${esc(n.kind)} meeting, ${esc(inDays(n.days))}. ${pill(n.status === 'Posted' ? 'Agenda posted' : 'Agenda not posted', n.status === 'Posted' ? 'ok' : 'warn')}
          ${n.status === 'Posted' ? '' : `<span class="small muted">Last day to post, by this system's count: ${esc(day(n.post_by))}</span>`}</p>
          <p>${num(n.ready)} of ${plural(n.items, 'item is', 'items are')} ready. Packet: ${n.packet ? esc(n.packet.status.toLowerCase()) + (n.packet.out_of_date ? ' ' + pill('Out of date', 'warn') : '') : 'none built'}.
            <a href="${go('meeting-briefing')}?m=${esc(n.id)}">Open the briefing</a></p>` +
          table(n.not_ready || [], [{ h: 'Not ready', html: i => `<b>${esc(i.title)}</b><div class="small muted">${esc(i.department || 'No department named')}</div>` },
            { h: 'Still needs', html: i => (i.missing || []).map(esc).join('<br>') }], { empty: 'Every item on the next agenda is ready.', search: false })
        : '<div class="empty">No meeting is planned.</div>') +
      card('Dates in the next two weeks', table(dl, [{ h: 'When', html: d => `${esc(day(d.due))} <span class="small muted">${esc(inDays(d.days))}</span>` }, { h: 'What', v: d => d.what },
        { h: '', html: d => `<a href="${go(d.link)}">${esc(d.title)}</a>` }], { empty: 'Nothing dated in the next 14 days.', search: false })) +
      card('Since this time yesterday', table(ch, [{ h: 'When', v: x => when(x.at) }, { h: 'What', v: x => x.what }, { h: '', html: x => `<a href="${go(x.link)}">${esc(x.title)}</a>` }],
        { empty: 'Nothing new in the last 24 hours.', search: false })) +
      card('Departments that still owe something', table(o.departments || [], [{ h: 'Department', v: d => d.department }, { h: 'Items not ready on a coming agenda', v: d => d.items_not_ready || '' },
        { h: 'Board directives open', v: d => d.directives_open || '' }, { h: 'Past due', html: d => d.directives_overdue ? pill(String(d.directives_overdue), 'bad') : '' }],
        { empty: 'No department has an item waiting or a directive open.', search: false })) +
      card('Priorities', table(pr, [
        { h: 'Priority', html: p => `<b>${esc(p.title)}</b> ${p.sample ? SAMPLE : ''}<div class="small muted">${esc(p.kind)}${p.note ? ' · ' + esc(p.note) : ''}</div>` },
        { h: 'Owner', html: p => `${esc(p.owner_name || '')}<div class="small muted">${esc(p.department || '')}</div>` },
        { h: 'Date', html: p => p.due_on ? `${esc(day(p.due_on))} <span class="small muted">${p.status === 'Active' ? esc(inDays(p.days)) : ''}</span>` : '' },
        { h: 'Board meeting', v: p => p.meeting_date ? day(p.meeting_date) : '' }, { h: 'Status', html: p => pill(p.status, p.status === 'Done' ? 'ok' : p.status === 'Active' && p.days < 0 ? 'bad' : '') },
        { h: '', html: p => o.can_manage ? `<button class="sm" data-pr="${esc(p.id)}">Change</button>` : '' }],
        { empty: 'No priorities listed. The superintendent\'s and the Board\'s priorities, initiatives and coming decisions go here.', search: false }),
        o.can_manage ? '<button id="npr">Add a priority</button>' : '') +
      card('Work already scheduled', `<p class="small muted">What is on the calendar now, beside what recent meetings carried. This is a count of scheduled work, not a prediction.</p>
        <p>The last ${plural(w.meetings_counted || 0, 'meeting', 'meetings')} held carried ${w.usual_items != null ? `about ${plural(w.usual_items, 'item', 'items')} each` : 'no items on record'}. ${plural(w.unplaced || 0, 'proposed item is', 'proposed items are')} on no agenda yet.</p>` +
        table(w.meetings || [], [{ h: 'Meeting', html: m => `${esc(day(m.date))} ${esc(m.kind)}` }, { h: 'Items', html: m => `${num(m.items)}${w.usual_items != null && m.items > w.usual_items * 1.5 ? ' ' + pill('Heavier than usual', 'warn') : ''}` },
          { h: 'For approval', v: m => m.approvals }, { h: 'Amount', v: m => m.amount != null ? money(m.amount) : '' }], { empty: 'No meeting is planned.', search: false }) +
        table(w.months || [], [{ h: 'Month', v: m => m.month }, { h: 'Meetings', v: m => m.meetings || '' }, { h: 'Calendar entries due', v: m => m.calendar || '' },
          { h: 'Directives due', v: m => m.directives || '' }, { h: 'Policy reviews due', v: m => m.policy_reviews || '' }], { search: false }));

    const form = p => formDialog(p ? 'Change the priority' : 'Add a priority', [
      { name: 'kind', label: 'Kind', type: 'select', required: true, value: p?.kind || KINDS[0], options: KINDS.map(k => ({ value: k, label: k })) },
      { name: 'title', label: 'Title', required: true, full: true, value: p?.title || '' },
      { name: 'owner', label: 'Owner', type: 'select', blank: 'No one named', value: p?.owner || '', options: (o.people || []).map(x => ({ value: x.id, label: x.name })) },
      { name: 'department', label: 'Department', value: p?.department || '' },
      { name: 'due_on', label: 'Date', type: 'date', value: p?.due_on || '' },
      { name: 'target_meeting', label: 'Board meeting it is headed for', type: 'select', blank: 'None', value: p?.target_meeting || '', options: (o.meeting_choices || []).map(x => ({ value: x.id, label: x.label })) },
      ...(p ? [{ name: 'status', label: 'Status', type: 'select', value: p.status, options: ['Active', 'Done', 'Dropped'].map(x => ({ value: x, label: x })) }] : []),
      { name: 'note', label: 'Note', type: 'textarea', full: true, value: p?.note || '' }], 'Save',
      v => act('save_priority', { p_id: p ? p.id : null, p_fields: { kind: v.kind, title: v.title, owner: v.owner || '', department: v.department || '', due_on: v.due_on || '', target_meeting: v.target_meeting || '',
        note: v.note || '', ...(p ? { status: v.status } : {}) } }, 'Saved.'));
    bind('#npr', 'click', () => form(null));
    bind('[data-pr]', 'click', (e, b) => form(pr.find(x => x.id === b.dataset.pr)));
  },

  // ---------------------------------------------------------------- the briefing before a meeting
  async 'Meeting briefing'() {
    const id = qp().get('m');
    let why = '', gone = null;
    const o = await rpc('governance_meeting_briefing', { p_meeting: id || null }).catch(e => { if (e.kind === 'said') why = e.message; else if (e.kind !== 'denied') gone = e; return null; });
    if (gone) { main().innerHTML = head('Meeting briefing') + problem(gone); return; }
    if (!o && !why) return noRole('Meeting briefing');
    if (!o) { main().innerHTML = head('Meeting briefing', `${esc(why)} ${why === 'No meeting is planned.' ? `<a href="${go('agendas')}">Plan a meeting</a>, or load the Board meeting schedule on <a href="#/governance/import">Import</a>.` : ''}`); return; }
    const m = o.meeting, v = o.overview || {}, mo = o.money || {};
    main().innerHTML = head(`Briefing: ${day(m.date)} ${m.kind} meeting`, `${esc(inDays(m.days))}${m.place ? ' · ' + esc(m.place) : ''}. ${esc(o.assembled)}`,
        (o.choices || []).length > 1 ? `<select id="pick" aria-label="Meeting">${o.choices.map(c => `<option value="${esc(c.id)}" ${c.id === m.id ? 'selected' : ''}>${esc(c.label)}</option>`).join('')}</select>` : '') +
      kpis([{ label: 'Items', value: num(v.items || 0), sub: `${num(v.ready || 0)} ready` }, { label: 'For approval', value: num(v.approvals || 0), sub: `${num(v.consent || 0)} on consent` },
        { label: 'Money on the agenda', value: mo.total != null ? money(mo.total) : 'None', sub: `${plural(mo.items || 0, 'item', 'items')} with an amount` },
        { label: 'Closed-session items', value: num(v.closed || 0), sub: 'counted, never described here' }]) +
      `<div class="govnote">Agenda: ${m.status === 'Posted' ? `posted, version ${esc(m.agenda_version)}` : 'not posted'}. Packet: ${o.packet ? esc(o.packet.status.toLowerCase()) + (o.packet.out_of_date ? ', out of date' : '') : 'none built'}. A closed-session item is counted above and appears nowhere else in this briefing.</div>` +
      card('Decisions expected', table(o.decisions || [], [{ h: 'Item', html: d => `<b>${esc(d.title)}</b><div class="small muted">${esc(d.section || '')}${d.department ? ' · ' + esc(d.department) : ''}</div>` },
        { h: 'Staff recommendation', v: d => d.recommendation || '' }, { h: 'Amount', v: d => d.amount != null ? money(d.amount) : '' }, { h: 'From', v: d => d.funding_source || '' }, { h: 'Papers', v: d => d.papers || '' }],
        { empty: 'No item asks the Board to act.', search: false }) +
        ((mo.no_funding_source || []).length ? `<p class="small">${pill('No funding source named', 'warn')} ${mo.no_funding_source.map(esc).join('; ')}</p>` : '')) +
      card('Items that deserve a second look', table(o.attention || [], [{ h: 'Item', v: a => a.item }, { h: 'Why', html: a => pill(a.why, a.why === 'Not ready' ? 'bad' : 'warn') }, { h: 'The fact behind it', v: a => a.fact }],
        { empty: 'No item was flagged by any rule.', search: false }) + '<p class="small muted">Each line is a fixed rule and a fact from the record. None is a judgment of the item.</p>') +
      card('For the superintendent', table(o.superintendent || [], [{ h: 'Item for approval with no executive review recorded', v: s => s.item }, { h: 'Department', v: s => s.department || '' }],
        { empty: 'Every item for approval has a recorded executive review, or the district does not require one.', search: false })) +
      card('Policy on this agenda', table(o.policy || [], [{ h: 'Policy', html: p => `<b>${esc(p.code)}</b> ${esc(p.policy)}` }, { h: 'Item', v: p => p.item }, { h: 'Where the revision came from', v: p => p.origin }, { h: 'Status', v: p => p.status }],
        { empty: 'No policy revision is on this agenda.', search: false })) +
      card('Questions trustees have asked', table(o.questions || [], [{ h: 'Question', html: q => `${esc(q.question)}${q.item ? `<div class="small muted">About: ${esc(q.item)}</div>` : ''}` },
        { h: 'Answer', html: q => q.answer ? esc(q.answer) : pill('Waiting for an answer', 'warn') }], { empty: 'No trustee has asked a question about this meeting.', search: false }) +
        '<p class="small muted">These are the questions actually asked in the trustee portal. Nothing here guesses what anyone will ask or how anyone will vote.</p>') +
      card('Board directives still open', table(o.directives || [], [{ h: 'Directive', html: d => `${esc(d.description)}<div class="small muted">Given ${esc(day(d.from))}${d.department ? ' · ' + esc(d.department) : ''}</div>` },
        { h: 'Due', html: d => d.due_on ? `${esc(day(d.due_on))}${d.overdue ? ' ' + pill('Past due', 'bad') : ''}` : '' }, { h: '', html: d => d.reports_here ? pill('Reports at this meeting', 'warn') : '' }],
        { empty: 'No directive is open.', search: false })) +
      card('What the Board did before on these items', table(o.history || [], [{ h: 'Item', v: h => h.item }, { h: 'Meeting', v: h => day(h.date) }, { h: 'Motion', v: h => h.motion || '' }, { h: 'Outcome', v: h => h.outcome || '' }],
        { empty: 'No earlier meeting took up an item with the same source or title.', search: false }));
    document.getElementById('pick')?.addEventListener('change', e => { location.hash = `${go('meeting-briefing')}?m=${e.target.value}`; });
  },
};

export default pages;
