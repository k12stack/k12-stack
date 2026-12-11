// Elevate Stack, phase 5 (0188): professional growth. The growth plan (a need named in feedback or a goal, the dimension
// it speaks to, what will be done, and resources the library files under the same dimension or a priority beside it),
// learning recorded as what it is, and the resource library. Recording learning is never shown as better practice.
import { main, esc, day, num, rpc, act, head, card, kpis, table, pill, bind, formDialog as uiFormDialog } from '../ui.js';

// Students are never named in an evaluation (owner decision, 0204): every box someone writes about a teacher says so.
const NO_NAMES = 'Never name a student. Write "a student".';
const RECORD_FIELDS = new Set(['names', 'description', 'expected', 'note']);
const formDialog = (title, fields, ...rest) => uiFormDialog(title, (fields || []).map(f => f.type === 'textarea' && !RECORD_FIELDS.has(f.name)
  ? { ...f, help: f.help ? `${f.help} ${/name students|student/i.test(f.help) ? '' : NO_NAMES}`.trim() : NO_NAMES } : f), ...rest);

const soft = async (p, d) => { try { const v = await p; return v ?? d; } catch { return d; } };
const SAMPLE = pill('Sample data', 'warn');
const qp = () => new URLSearchParams(location.hash.split('?')[1] || '');
const here = (view, params) => { const s = new URLSearchParams(params || {}).toString(); return `#/elevate/${view}${s ? '?' + s : ''}`; };
const plural = (n, one, many) => `${num(n)} ${n === 1 ? one : many}`;
const STONE = { Planned: 'warn', 'In progress': '', Done: 'ok', 'Set aside': '' };
const KINDS = ['Course', 'Workshop', 'Conference', 'Online learning', 'Video', 'Article or guide', 'Coaching cycle', 'PLC protocol', 'Observation of a colleague', 'Other'];
const AS = { self: 'your own', appraiser: 'as their appraiser', coach: 'as their coach', lead: 'as their campus leader' };
const link = r => r.url ? `<a href="${esc(r.url)}" target="_blank" rel="noopener">${esc(r.title)}</a>` : esc(r.title);
const dimOptions = dims => (dims || []).map(d => ({ value: d.code, label: `${d.code} ${d.name}` }));

// Add a need to a plan from anywhere: a shared visit, a goal, or the plan itself. Used by elevate.js too.
export function addNeed({ employee, observation, goal, need = '', action = '', dims = [], code = '' }, after) {
  formDialog('Add to the growth plan', [
    { name: 'need', label: 'The need, in plain words', type: 'textarea', required: true, full: true, value: need },
    { name: 'code', label: 'The dimension it speaks to', type: 'select', blank: dims.length ? 'Not filed under a dimension' : 'No open appraisal to file under', value: code, options: dimOptions(dims) },
    { name: 'action', label: 'What will be done', type: 'textarea', full: true, value: action },
    { name: 'due_on', label: 'Look at it again by', type: 'date' }], 'Add to the plan',
    async v => { const r = await act('elevate_plan_item_save', { p_id: null, p_fields: { ...v, employee, observation, goal } }, 'Added. Resources filed under the same dimension are suggested beside it.'); if (r && after) after(r); },
    'The plan belongs to the educator. Where the need came from is kept with it. Nothing in a plan is a rating.');
}

function itemRow(o, mine) {
  return [{ h: 'Need', html: i => `<b>${esc(i.need)}</b>${i.sample ? ' ' + SAMPLE : ''}<div class="small muted">From ${esc(i.came_from.toLowerCase())}${i.observation ? ` (<a href="${here('visits', { o: i.observation })}">the visit</a>)` : ''}${i.added_by ? `, added by ${esc(i.added_by)}` : ''}</div>
        ${i.code ? `<div class="small">${pill(i.code, '')} ${esc(i.dimension || '')}</div>` : ''}` },
    { h: 'What will be done', html: i => `${esc(i.action || '')}${i.resource ? `<div class="small">Using: ${link(i.resource)}</div>` : ''}${i.due_on ? `<div class="small muted">Look again by ${esc(day(i.due_on))}</div>` : ''}
        ${i.reflection ? `<div class="small"><b>${mine ? 'My' : 'Their'} reflection:</b> ${esc(i.reflection)}</div>` : ''}` },
    { h: 'Suggested resources', html: i => (i.suggested || []).length ? i.suggested.map(s => `<div class="small">${link(s)} <span class="muted">${esc(s.kind)}. ${esc(s.why)}</span></div>`).join('')
        : `<span class="small muted">${i.code ? 'Nothing in the library is filed under it yet.' : 'File it under a dimension to see resources.'}</span>` },
    { h: 'Learning recorded', html: i => (i.learning || []).map(l => `<div class="small">${esc(l.kind)}: ${esc(l.title)}, ${esc(day(l.on_date))}</div>`).join('') || '' },
    { h: 'Status', html: i => pill(i.status, STONE[i.status] || '') + (i.status_note ? `<div class="small muted">${esc(i.status_note)}</div>` : '') },
    { h: '', html: i => o.plan ? `<button class="ghost" data-move="${esc(i.id)}">Update</button>` : '' }];
}

const pages = {
  async 'Growth plan'() {
    const who = qp().get('p'), o = await soft(rpc('elevate_plan', who ? { p_employee: who } : {}), null);
    if (!o || o.allowed === false) { main().innerHTML = head('Growth plan', 'That growth plan is not available to you.') + `<p><a href="${here('growth-plan')}">My growth plan</a></p>`; return; }
    const mine = o.role === 'self', items = o.items || [], open = items.filter(i => ['Planned', 'In progress'].includes(i.status));
    const e = o.employee || {}, ap = o.appraisal;
    main().innerHTML = head(mine ? 'My growth plan' : `Growth plan: ${e.name}`,
        `${mine ? 'What you are working on, where each need came from, and what the district offers for it.' : `You are reading this ${esc(AS[o.role] || '')}.`}${ap ? ` Appraised under ${esc(ap.framework)} by ${esc(ap.appraiser)}.` : ''}`,
        [`<button class="primary" id="need">Add a need</button>`, mine ? '<button class="ghost" id="learn">Record learning</button>' : '',
         o.plan && ['self', 'appraiser'].includes(o.role) ? '<button class="ghost" id="close">Close the plan</button>' : '', mine ? '' : `<a class="btn" href="${here('growth-plan')}">My growth plan</a>`].join(' ')) +
      kpis([{ label: 'Needs being worked on', value: `<a href="#needs">${num(open.length)}</a>`, sub: `${plural(items.length, 'line', 'lines')} in the plan` },
        { label: 'Done', value: `<a href="#needs">${num(items.filter(i => i.status === 'Done').length)}</a>`, sub: 'the planned action took place' },
        { label: 'Learning recorded this year', value: `<a href="#learning">${num(Number(o.hours_this_year || 0))} hours</a>`, sub: plural((o.learning || []).length, 'record', 'records') },
        { label: 'Coaching', value: (o.coaches || []).length ? esc(o.coaches.map(c => c.name).join(', ')) : 'None assigned', sub: (o.coaches || []).map(c => c.focus).filter(Boolean).map(esc).join('; ') }]) +
      `<p class="small muted">${esc(o.says)}</p>` +
      `<div id="needs"></div>` + card('Needs and what will be done', table(items, itemRow(o, mine), { search: false, empty: 'Nothing in the plan yet. A need can come from feedback on a visit, from a goal, or from you.' })) +
      ((o.goals || []).length ? card('Goals not yet in the plan', table(o.goals, [{ h: 'Goal', html: g => `<b>${esc(g.kind)}</b><div>${esc(g.statement)}</div>` },
          { h: '', html: g => `<button class="ghost" data-goal="${esc(g.id)}">Add to the plan</button>` }], { search: false })) : '') +
      `<div id="learning"></div>` + card('Learning recorded', table(o.learning || [], [{ h: 'When', v: l => day(l.on_date) }, { h: 'What', html: l => `${esc(l.title)}${l.sample ? ' ' + SAMPLE : ''}${l.note ? `<div class="small muted">${esc(l.note)}</div>` : ''}` },
          { h: '', v: l => l.kind }, { h: 'Hours', v: l => l.hours ? num(Number(l.hours)) : '' }], { search: false, empty: 'No learning recorded.' }) +
        '<p class="small muted">A record that the learning took place. It does not count as evidence and does not change any rating, goal or line in the plan.</p>') +
      ((o.closed || []).length ? card('Earlier plans', table(o.closed, [{ h: 'Opened', v: p => day(p.opened_at) }, { h: 'Closed', v: p => day(p.closed_at) }, { h: 'Lines', v: p => `${num(p.done)} done of ${num(p.items)}` }, { h: 'Why closed', v: p => p.note || '' }], { search: false })) : '') +
      ((o.people || []).length ? card('People whose growth you support', table(o.people, [{ h: 'Educator', html: p => `<a href="${here('growth-plan', { p: p.id })}"><b>${esc(p.name)}</b></a><div class="small muted">${esc(p.title || '')}</div>` },
          { h: 'As', v: p => p.as === 'coach' ? 'Their coach' : 'Their appraiser' }, { h: 'Needs being worked on', v: p => num(p.open) }], { search: false })) : '');

    const after = () => window.dispatchEvent(new HashChangeEvent('hashchange'));
    bind('#need', 'click', () => addNeed({ employee: e.id, dims: o.dimensions }, after));
    bind('[data-goal]', 'click', (ev, b) => { const g = o.goals.find(x => x.id === b.dataset.goal); addNeed({ employee: e.id, goal: g.id, need: g.statement, dims: o.dimensions }, after); });
    bind('[data-move]', 'click', (ev, b) => { const i = items.find(x => x.id === b.dataset.move), res = [...(i.suggested || []), ...(i.resource && !(i.suggested || []).some(s => s.id === i.resource.id) ? [i.resource] : [])];
      formDialog(i.need, [{ name: 'status', label: 'Status', type: 'select', value: i.status, options: ['Planned', 'In progress', 'Done', 'Set aside'] },
          { name: 'status_note', label: 'Note (needed to set it aside)', full: true, value: i.status_note || '' },
          { name: 'action', label: 'What will be done', type: 'textarea', full: true, value: i.action || '' },
          { name: 'resource', label: 'Resource', type: 'select', blank: 'None', value: i.resource?.id || '', options: res.map(r => ({ value: r.id, label: r.title })) },
          { name: 'due_on', label: 'Look at it again by', type: 'date', value: i.due_on || '' },
          ...(!i.code && (o.dimensions || []).length ? [{ name: 'code', label: 'File under a dimension', type: 'select', blank: 'Not filed', options: dimOptions(o.dimensions) }] : []),
          ...(mine ? [{ name: 'reflection', label: 'My reflection', type: 'textarea', full: true, value: i.reflection || '' }] : [])], 'Save',
        v => { const f = { ...v }; if (!mine) delete f.reflection; if (!f.code) delete f.code; return act('elevate_plan_item_save', { p_id: i.id, p_fields: f }, 'Saved.'); },
        '"Done" means the planned action took place. Whether practice changed is seen in visits and evidence.'); });
    bind('#learn', 'click', async () => { const lib = await soft(rpc('elevate_resources'), { resources: [] });
      formDialog('Record learning', [{ name: 'resource', label: 'From the library', type: 'select', blank: 'Something not in the library', options: (lib.resources || []).map(r => ({ value: r.id, label: r.title })) },
          { name: 'title', label: 'Or name it', full: true }, { name: 'kind', label: 'Attended or completed', type: 'select', required: true, options: ['Attended', 'Completed'] },
          { name: 'on_date', label: 'When', type: 'date', required: true }, { name: 'hours', label: 'Hours', type: 'number', step: '0.25', min: 0 },
          { name: 'plan_item', label: 'For this line in my plan', type: 'select', blank: 'Not for a line', options: open.map(i => ({ value: i.id, label: i.need.slice(0, 80) })) },
          { name: 'note', label: 'Note', full: true }], 'Record', v => act('elevate_learning_record', { p_fields: v }, 'Recorded.'),
        'This records that the learning took place. It is not counted as evidence and changes nothing on its own.'); });
    bind('#close', 'click', () => formDialog('Close the plan', [{ name: 'note', label: 'Why it is closed', full: true, required: true }], 'Close',
      v => act('elevate_plan_close', { p_employee: e.id, p_note: v.note }, 'Closed. A new plan starts with the next need.')));
  },

  async 'Resources'() {
    const p = qp(), o = await soft(rpc('elevate_resources', { p_search: p.get('q') || null, p_code: p.get('d') || null }), null);
    if (!o) { main().innerHTML = head('Resources', 'The library is not available.'); return; }
    const list = o.resources || [], fws = o.frameworks || [], dimOpts = fws.flatMap(f => (f.dimensions || []).map(d => ({ value: `${f.short}|${d.code}`, label: `${f.short} ${d.code} ${d.name}` })));
    main().innerHTML = head('Resources', 'Professional learning the district offers, filed under the dimensions and priorities it speaks to.', o.can_manage ? '<button class="primary" id="add">Add a resource</button>' : '') +
      `<p class="small muted">${esc(o.says)}</p>` +
      `<form id="find" class="grid2"><label>Search<input name="q" value="${esc(p.get('q') || '')}" placeholder="Title, description or source"></label>
        <label>Dimension<select name="d"><option value="">Any</option>${[...new Set(fws.flatMap(f => (f.dimensions || []).map(d => d.code)))].map(c => `<option ${c === p.get('d') ? 'selected' : ''}>${esc(c)}</option>`).join('')}</select></label>
        <div class="full formactions"><button class="ghost">Find</button></div></form>` +
      card(`${plural(list.length, 'resource', 'resources')}`, table(list, [{ h: 'Resource', html: r => `<b>${link(r)}</b>${r.sample ? ' ' + SAMPLE : ''}${r.status === 'Retired' ? ' ' + pill('Retired', '') : ''}${r.review_due ? ' ' + pill('Review due', 'warn') : ''}
            <div class="small muted">${esc(r.kind)}, from ${esc(r.source)}${r.owner ? `. Kept by ${esc(r.owner)}` : ''}</div>${r.description ? `<div class="small">${esc(r.description)}</div>` : ''}` },
          { h: 'Speaks to', html: r => [...(r.dimensions || []).map(d => `<div class="small">${pill(`${d.framework} ${d.code}`, '')} ${esc(d.name || '')}</div>`), ...(r.priorities || []).map(x => `<div class="small">${pill('Priority', '')} ${esc(x.name)}</div>`)].join('') || '<span class="small muted">Not filed yet</span>' },
          { h: 'For', v: r => (r.roles || []).join(', ') || 'Anyone' },
          { h: 'Use', html: r => `${r.licence ? `<div class="small">${esc(r.licence)}</div>` : ''}${r.accessibility ? `<div class="small muted">${esc(r.accessibility)}</div>` : ''}` },
          { h: 'In plans', v: r => num(r.in_plans) },
          { h: '', html: r => o.can_manage ? `<button class="ghost" data-link="${esc(r.id)}">File under</button> <button class="ghost" data-edit="${esc(r.id)}">Change</button>` : '' }], { search: false, empty: 'Nothing matches.' })) +
      (o.alignment ? card('Needs and the library, by dimension', table(o.alignment, [{ h: 'Dimension', html: a => `<b>${esc(a.framework)} ${esc(a.code)}</b> ${esc(a.name || '')}` },
          { h: 'Needs named this year', html: a => a.hidden ? `<span class="small muted">Fewer than ${num(o.min_group)} people. Not shown.</span>` : `${num(a.needs)} <span class="small muted">from ${plural(a.people, 'person', 'people')}</span>` },
          { h: 'Resources filed here', html: a => `<a href="${here('resources', { d: a.code })}">${num(a.resources)}</a>` }], { search: false }) +
        '<p class="small muted">Where needs are named and the library has little, the district may want to add professional learning. These are needs named in growth plans, not ratings, and no one is named.</p>') : '');

    bind('#find', 'submit', e => { e.preventDefault(); const v = Object.fromEntries(new FormData(e.target)); location.hash = here('resources', Object.fromEntries(Object.entries(v).filter(([, x]) => x))); });
    const fields = r => [{ name: 'title', label: 'Title', required: true, full: true, value: r?.title || '' }, { name: 'kind', label: 'Kind', type: 'select', required: true, value: r?.kind || '', blank: 'Choose', options: KINDS },
      { name: 'source', label: 'Where it comes from', required: true, value: r?.source || '' }, { name: 'url', label: 'Link', type: 'url', value: r?.url || '' },
      { name: 'description', label: 'What it is', type: 'textarea', full: true, value: r?.description || '' }, { name: 'roles', label: 'Who it is for (separate with ;)', value: (r?.roles || []).join('; ') },
      { name: 'published_on', label: 'Published', type: 'date', value: r?.published_on || '' }, { name: 'review_on', label: 'Review by', type: 'date', value: r?.review_on || '' },
      { name: 'accessibility', label: 'Accessibility', full: true, value: r?.accessibility || '' }, { name: 'licence', label: 'Licence or limits on use', full: true, value: r?.licence || '' },
      ...(r ? [{ name: 'status', label: 'Status', type: 'select', value: r.status, options: ['Active', 'Retired'] }] : [])];
    const save = (id, v) => act('elevate_resource_save', { p_id: id, p_fields: { ...v, roles: (v.roles || '').split(';').map(s => s.trim()).filter(Boolean) } }, 'Saved.');
    bind('#add', 'click', () => formDialog('Add a resource', fields(null), 'Add', v => save(null, v), 'Link to the work rather than copying it, and say any limit on its use.'));
    bind('[data-edit]', 'click', (e, b) => { const r = list.find(x => x.id === b.dataset.edit); formDialog(r.title, fields(r), 'Save', v => save(r.id, v), 'A resource is retired, never deleted.'); });
    bind('[data-link]', 'click', (e, b) => formDialog('File this resource', [{ name: 'at', label: 'Under a dimension', type: 'select', blank: 'None', options: dimOpts },
        { name: 'priority', label: 'Or beside a district priority', type: 'select', blank: 'None', options: (o.priority_list || []).map(x => ({ value: x.id, label: x.name })) }], 'File',
      v => { if (v.priority) return act('elevate_resource_link', { p_resource: b.dataset.link, p_framework_short: null, p_code: null, p_priority: v.priority, p_on: true }, 'Filed.');
        const [short, code] = (v.at || '|').split('|'); return act('elevate_resource_link', { p_resource: b.dataset.link, p_framework_short: short, p_code: code, p_priority: null, p_on: true }, 'Filed.'); },
      'Filed by the framework\'s short name and the dimension\'s code, so it stays filed when the framework gets a new version.'));
  },
};
export default pages;
