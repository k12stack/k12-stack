// Work Order Stack: work orders with response deadlines, assets and PM, inspections, cleanliness, parts, campus health and FCI.
import { main, esc, rpc, money, num, day, when, ago, sel, act, bind, pill, status, bar, table, kpis, head, card, tabs,
         records, peopleNames, formDialog, openDialog, formData, $ } from '../ui.js';
import { cleanlinessScreen } from '../facilities-cleanliness.js';
import { dueStatus, dueClass, dueWord, dueStyles } from '../due.js';

const PRIORITIES = ['Low', 'Medium', 'High', 'Emergency'];
const STATUSES = ['Open', 'Dispatched', 'In progress', 'On hold', 'Completed'];
let woTab = 'Open', woCampus = '';
const prioPill = p => pill(p, p === 'Emergency' ? 'bad' : p === 'High' ? 'warn' : '');
const healthTone = h => h >= 80 ? 'ok' : h >= 65 ? 'warn' : 'bad';
// How close an open work order is to its due time (Thomas, Dec 22): red past due, yellow due within 24 hours, green
// with time to do it, on the row's left edge with the word. A finished one, or one with no due time, is plain.
const DONE_MAX = 500;
const OPEN_SLA = q => q.not('sla', 'in', '(Met,Missed)');   // finished work is in the thousands; its deadline is worked out on the page
const woDue = w => w.status === 'Completed' ? null : dueStatus(w.due_at);

async function categories() {
  const s = await sel('settings', 'value', q => q.eq('key', 'wo_categories'));
  return s[0]?.value || ['HVAC', 'Electrical', 'Plumbing', 'General'];
}
async function maintenanceStaff() {
  const [ra, P] = await Promise.all([sel('role_assignments', 'person_id,department_id,role', q => q.eq('department_id', 'maintenance')), peopleNames()]);
  return ra.map(r => ({ value: r.person_id, label: `${P[r.person_id] || r.person_id} (${r.role})` }));
}

async function newWorkOrder() {
  const [R, cats, staff] = await Promise.all([records(['location', 'asset']), categories(), maintenanceStaff()]);
  formDialog('New work order', [
    { name: 't', label: 'Problem', required: true, full: true, placeholder: 'Room 118 too warm' },
    { name: 'd', label: 'Details', type: 'textarea', full: true },
    { name: 'l', label: 'Campus', type: 'select', options: R.$list('location').map(l => ({ value: l.key, label: l.name })) },
    { name: 'room', label: 'Room or area' },
    { name: 'c', label: 'Category', type: 'select', options: cats }, { name: 'p', label: 'Priority', type: 'select', options: PRIORITIES, value: 'Medium' },
    { name: 'a', label: 'Asset', type: 'select', blank: '(none)', options: R.$list('asset').map(a => ({ value: a.key, label: a.name })) },
    { name: 'to', label: 'Assign to', type: 'select', blank: '(dispatch later)', options: staff },
    { name: 'by', label: 'Requested by', placeholder: 'Front office' }, { name: 'ch', label: 'How it came in', type: 'select', options: ['Web form', 'Phone', 'Email', 'Walk-up', 'Sensor'] }],
    'Create work order', f => act('create_work_order', { p_title: f.t, p_detail: f.d || null, p_location_key: f.l, p_asset_key: f.a || null, p_priority: f.p, p_requested_by: f.by || null,
      p_channel: f.ch, p_assign_to: f.to || null, p_category: f.c, p_room: f.room || null, p_client_ref: crypto.randomUUID(), p_estimated_cost: null },
      r => `${r.id || 'Work order'} created. Response deadline set by priority.`),
    'The response deadline comes from the priority (district setting). Overdue work escalates automatically every hour.');
}

async function detail(id) {
  const [[w], sla, parts, R, P, staff, stock] = await Promise.all([sel('work_orders', '*', q => q.eq('id', id)), sel('work_order_sla', '*', q => q.eq('work_order', id)),
    sel('work_order_parts', '*', q => q.eq('work_order', id)), records(['location', 'asset', 'item']), peopleNames(), maintenanceStaff(), sel('inventory', 'item,location,on_hand')]);
  const s = sla[0] || {};
  const shelf = stock.filter(x => +x.on_hand > 0 && R.$name(x.item)).sort((a, b) => R.$name(a.item).localeCompare(R.$name(b.item)));
  openDialog(`${w.id} · ${w.title}`, `<div class="facts">
      <div><span>Status</span>${status(w.status)}</div><div><span>Priority</span>${prioPill(w.priority)}</div>
      <div><span>Deadline</span>${s.sla ? status(s.sla) : ''} <small>${w.due_at ? when(w.due_at) : ''}</small></div>
      <div><span>Where</span>${esc(R.$name(w.location))}${w.room ? ' · ' + esc(w.room) : ''}</div>
      <div><span>Asset</span>${esc(R.$name(w.asset) || '—')}</div><div><span>Kind</span>${esc(w.kind)} · ${esc(w.category || '')}</div>
      <div><span>Assigned</span>${esc(P[w.assigned_to] || 'Not dispatched')}</div><div><span>Came in</span>${esc(w.channel || '')} · ${esc(w.requested_by || '')} · ${ago(w.created_at)}</div>
      ${w.old_number ? `<div><span>Old number</span>${esc(w.old_number)}</div>` : ''}
      <div><span>Estimate</span>${w.estimated_cost ? money(w.estimated_cost) : '—'}</div></div>
    ${w.detail ? `<p>${esc(w.detail)}</p>` : ''}${w.note ? `<p class="muted">Latest note: ${esc(w.note)}</p>` : ''}
    <h3>Update</h3><form class="grid2" id="upd">
      <label>Status<select name="s">${STATUSES.map(x => `<option ${x === w.status ? 'selected' : ''}>${x}</option>`).join('')}</select></label>
      <label>Priority<select name="p">${PRIORITIES.map(x => `<option ${x === w.priority ? 'selected' : ''}>${x}</option>`).join('')}</select></label>
      <label>Assign to<select name="a"><option value="">(no change)</option>${staff.map(o => `<option value="${o.value}">${esc(o.label)}</option>`).join('')}</select></label>
      <label>Estimated cost<input name="e" type="number" step="1" value="${esc(w.estimated_cost ?? '')}"></label>
      <label class="full">Note<input name="n" placeholder="What was done or found"></label>
      <div class="full formactions"><button class="primary">Save update</button></div></form>
    <h3>Parts used</h3>${table(parts, [{ h: 'Part', v: p => R.$name(p.item) }, { h: 'Qty', k: 'qty', num: true }, { h: 'Cost', num: true, v: p => money(p.qty * p.unit_cost, true) }, { h: 'When', v: p => when(p.issued_at) }], { empty: 'No parts issued yet.' })}
    ${w.status === 'Completed' ? '' : !shelf.length ? '<p class="muted small">No parts are on the shelf. Count them on Parts, or load Parts on hand.</p>'
      : `<form class="row" id="part"><label>Issue a part<select name="i">${shelf.map(x => `<option value="${esc(x.item + '|' + x.location)}">${esc(R.$name(x.item))} (${num(x.on_hand)} at ${esc(R.$name(x.location))})</option>`).join('')}</select></label>
      <label>Qty<input name="q" type="number" value="1" min="1" style="min-width:70px"></label><button class="ghost">Issue the part</button></form>`}`, d => {
    d.querySelector('#upd').addEventListener('submit', e => { e.preventDefault(); const f = formData(e.target);
      act('update_work_order', { p_id: w.id, p_status: f.s !== w.status ? f.s : null, p_assign_to: f.a || null, p_note: f.n || null, p_priority: f.p !== w.priority ? f.p : null,
        p_estimated_cost: f.e !== '' && +f.e !== +w.estimated_cost ? +f.e : null }, 'Work order updated'); });
    d.querySelector('#part')?.addEventListener('submit', e => { e.preventDefault(); const f = formData(e.target);
      const [item, place] = f.i.split('|');
      act('issue_part', { p_work_order: w.id, p_item_key: R.$key(item), p_location_key: R.$key(place), p_qty: +f.q }, 'Part issued; stock and job cost updated'); });
  });
}

const pages = {
  async Overview() {
    const [open, done, sla, health, insp, assets, R] = await Promise.all([sel('work_orders', 'id,title,priority,status,location,category,created_at,completed_at,kind', q => q.neq('status', 'Completed')),
      sel('work_orders', 'id', q => q.eq('status', 'Completed').gte('completed_at', new Date(Date.now() - 30 * 864e5).toISOString())),
      sel('work_order_sla', 'work_order,sla', OPEN_SLA), sel('campus_health', '*', q => q.order('health')), sel('inspections_due', 'state'), sel('asset_status', 'pm_state'), records(['location'])]);
    const S = Object.fromEntries(sla.map(s => [s.work_order, s.sla]));
    const cats = [...new Set(open.map(w => w.category || 'Other'))].map(c => ({ c, n: open.filter(w => (w.category || 'Other') === c).length })).sort((a, b) => b.n - a.n);
    main().innerHTML = head('Maintenance overview', 'Open work, response deadlines and campus condition. Deadlines come from priority; overdue work escalates every hour.', '<button class="primary" id="new">New work order</button>') +
      kpis([{ label: 'Open work orders', value: open.length, sub: `${open.filter(w => w.kind !== 'Corrective').length} PM, setup or follow-up` },
            { label: 'Emergency and high', value: open.filter(w => /Emergency|High/.test(w.priority)).length, tone: 'warn' },
            { label: 'Past deadline', value: open.filter(w => S[w.id] === 'Breached').length, tone: 'bad', sub: `${open.filter(w => S[w.id] === 'At risk').length} at risk` },
            { label: 'Inspections overdue', value: insp.filter(i => i.state === 'Overdue' || i.state === 'Never inspected').length, tone: 'warn' },
            { label: 'PM overdue', value: assets.filter(a => a.pm_state === 'PM overdue').length, tone: 'bad' },
            { label: 'Completed', value: done.length, tone: 'ok', sub: 'in the last 30 days' }]) +
      card('Campus health', `<div class="campuses">${health.filter(h => h.zone).map(h => `<div class="campus"><div class="cname">${esc(h.name.replace(' (demo)', ''))}</div>
          <div class="score ${healthTone(h.health)}">${h.health}</div><div class="small muted">FCI ${h.fci == null ? '—' : (h.fci * 100).toFixed(1) + '%'}</div>
          <div class="small">${h.open_emergency ? pill(`${h.open_emergency} emergency`, 'bad') + ' ' : ''}${h.breached ? pill(`${h.breached} late`, 'warn') : ''}</div></div>`).join('')}</div>`) +
      `<div class="cols">` + card('Open by category', table(cats, [{ h: 'Category', k: 'c' }, { h: 'Open', k: 'n', num: true }, { h: '', html: x => bar(x.n, open.length, 101) }])) +
      card('Most urgent', table(open.filter(w => S[w.id] === 'Breached' || w.priority === 'Emergency').slice(0, 8), [
        { h: 'Work order', html: w => `<a href="#" data-wo="${w.id}"><b>${esc(w.id)}</b> ${esc(w.title)}</a>` }, { h: 'Campus', v: w => R.$name(w.location).replace(' (demo)', '') },
        { h: '', html: w => prioPill(w.priority) + ' ' + status(S[w.id] || '') }], { empty: 'Nothing past its deadline.' })) + `</div>`;
    bind('#new', 'click', newWorkOrder);
    bind('[data-wo]', 'click', (e, a) => detail(a.dataset.wo));
  },

  async 'Work orders'() {
    const cols = 'id,old_number,title,room,priority,status,kind,category,location,assigned_to,created_at,due_at,completed_at', wantDone = woTab === 'Completed' || woTab === 'All';
    const [openOnes, done, sla, R, P] = await Promise.all([sel('work_orders', cols, q => q.neq('status', 'Completed')),
      wantDone ? sel('work_orders', cols, q => { const x = q.eq('status', 'Completed'); return (woCampus ? x.eq('location', woCampus) : x).order('completed_at', { ascending: false }).limit(DONE_MAX); }) : [],
      sel('work_order_sla', 'work_order,sla,hours_left', OPEN_SLA), records(['location']), peopleNames()]);
    const wo = [...openOnes, ...done].sort((a, b) => new Date(b.created_at) - new Date(a.created_at));
    const S = Object.fromEntries(sla.map(s => [s.work_order, s]));
    for (const w of done) if (w.kind === 'Corrective' && w.due_at) S[w.id] = { sla: new Date(w.completed_at) <= new Date(w.due_at) ? 'Met' : 'Missed' };
    const T = ['Open', 'Past deadline', 'Unassigned', 'Completed', 'All'];
    const shown = wo.filter(w => (!woCampus || w.location === woCampus) && (woTab === 'All' || (woTab === 'Open' ? w.status !== 'Completed'
      : woTab === 'Past deadline' ? S[w.id]?.sla === 'Breached' : woTab === 'Unassigned' ? !w.assigned_to && w.status !== 'Completed' : w.status === 'Completed')));
    dueStyles();
    main().innerHTML = head('Work orders', 'Click a work order to update it, reassign it or issue parts.', '<button class="primary" id="new">New work order</button>') +
      `<div class="toolbar">${tabs(T, woTab)}<label class="inline">Campus <select id="campus"><option value="">All campuses</option>${R.$list('location').map(l => `<option value="${l.id}" ${l.id === woCampus ? 'selected' : ''}>${esc(l.name)}</option>`).join('')}</select></label></div>` +
      (done.length >= DONE_MAX ? `<p class="muted small">The newest ${num(DONE_MAX)} finished work orders are listed. Pick a campus to go further back.</p>` : '') +
      table(shown, [{ h: 'Id', html: w => `<a href="#" data-wo="${w.id}"><b>${esc(w.id)}</b></a>${w.old_number ? `<div class="small muted">was ${esc(w.old_number)}</div>` : ''}` }, { h: 'Problem', html: w => `<a href="#" data-wo="${w.id}">${esc(w.title)}</a><div class="small muted">${esc(w.kind)} · ${esc(w.category || '')}</div>${dueWord(woDue(w))}` },
        { h: 'Where', html: w => `${esc(R.$name(w.location).replace(' (demo)', ''))}<div class="small muted">${esc(w.room || '')}</div>` }, { h: 'Priority', html: w => prioPill(w.priority) },
        { h: 'Status', html: w => status(w.status) }, { h: 'Assigned', v: w => P[w.assigned_to] || '' }, { h: 'Opened', v: w => ago(w.created_at) },
        { h: 'Deadline', html: w => S[w.id]?.sla && S[w.id].sla !== 'Not tracked' ? status(S[w.id].sla) : '<span class="muted small">—</span>' }],
        { empty: 'No work orders match.', rowAttr: w => woDue(w) ? `class="${dueClass(woDue(w))}"` : '' });
    bind('.tabs button', 'click', (e, b) => { woTab = b.dataset.tab; pages['Work orders'](); });
    bind('#campus', 'change', (e, s) => { woCampus = s.value; pages['Work orders'](); });
    bind('[data-wo]', 'click', (e, a) => detail(a.dataset.wo));
    bind('#new', 'click', newWorkOrder);
  },

  async 'Assets and PM'() {
    const [rows, cats] = await Promise.all([sel('asset_status', '*', q => q.order('next_pm')), categories()]);
    const R = await records(['location']);
    main().innerHTML = head('Assets and preventive maintenance', 'Equipment by campus with PM schedules, age against expected life, and replacement value (which feeds FCI). PM work orders open automatically ahead of the due date.',
        '<button class="primary" id="add">Add asset</button>') +
      kpis([{ label: 'Assets', value: rows.length }, { label: 'PM overdue', value: rows.filter(a => a.pm_state === 'PM overdue').length, tone: 'bad' },
            { label: 'PM due in 14 days', value: rows.filter(a => a.pm_state === 'PM due soon').length, tone: 'warn' },
            { label: 'Past expected life', value: rows.filter(a => a.life_used_pct >= 100).length, tone: 'warn' },
            { label: 'Replacement value', value: money(rows.reduce((a, r) => a + +(r.replacement_cost || 0), 0)) }]) +
      table(rows, [{ h: 'Asset', html: a => `<b>${esc(a.key)}</b> ${esc(a.name)}<div class="small muted">${esc([a.make, a.model].filter(Boolean).join(' '))}</div>` },
        { h: 'Campus', v: a => (a.location || '').replace(' (demo)', '') }, { h: 'Category', k: 'category' },
        { h: 'Life used', html: a => a.life_used_pct == null ? '' : `${bar(a.life_used_pct, 100, 100)}<span class="small">${a.life_used_pct}% of ${a.life_years} yrs</span>` },
        { h: 'Next PM', v: a => day(a.next_pm) }, { h: 'PM', html: a => status(a.pm_state) }, { h: 'Open work', k: 'open_work', num: true },
        { h: 'Replacement', num: true, v: a => money(a.replacement_cost) }]);
    bind('#add', 'click', () => formDialog('Add an asset', [
      { name: 'k', label: 'Asset tag', required: true }, { name: 'n', label: 'Name', required: true },
      { name: 'l', label: 'Campus', type: 'select', options: R.$list('location').map(l => ({ value: l.key, label: l.name })) }, { name: 'c', label: 'Category', type: 'select', options: cats },
      { name: 'mk', label: 'Make' }, { name: 'md', label: 'Model' }, { name: 'cost', label: 'Cost', type: 'number' }, { name: 'acq', label: 'Acquired', type: 'date' },
      { name: 'life', label: 'Expected life (years)', type: 'number' }, { name: 'pm', label: 'PM every (days)', type: 'number', value: '90' },
      { name: 'next', label: 'Next PM', type: 'date' }, { name: 'rep', label: 'Replacement cost', type: 'number' }],
      'Save asset', f => act('save_asset', { p_key: f.k, p_name: f.n, p_location_key: f.l, p_cost: f.cost ? +f.cost : null, p_acquired: f.acq || null, p_life_years: f.life ? +f.life : null,
        p_source: 'Entered', p_category: f.c, p_make: f.mk || null, p_model: f.md || null, p_serial: null, p_pm_interval_days: f.pm ? +f.pm : null, p_next_pm: f.next || null,
        p_replacement_cost: f.rep ? +f.rep : null }, 'Asset saved')));
  },

  async Inspections() {
    const [due, recent, templates, R, P] = await Promise.all([sel('inspections_due', '*', q => q.order('due_on')),
      sel('inspections', 'id,point,inspector,performed_at,status,failed_items,follow_up,notes', q => q.order('performed_at', { ascending: false }).limit(30)),
      sel('inspection_templates', 'id,name,category,frequency_days,items,basis'), records(['location']), peopleNames()]);
    const T = Object.fromEntries(templates.map(t => [t.id, t]));
    const pt = Object.fromEntries(due.map(d => [d.point, d]));
    main().innerHTML = head('Inspections', 'Life-safety and condition checklists by location. A failed item opens follow-up work automatically.') +
      kpis(['Overdue', 'Never inspected', 'Due this week', 'Current'].map(s => ({ label: s, value: due.filter(d => d.state === s).length, tone: s === 'Current' ? 'ok' : s === 'Due this week' ? 'warn' : 'bad' }))) +
      card('Checklists due', table(due, [{ h: 'Checklist', html: d => `<b>${esc(d.name)}</b><div class="small muted">${esc(T[d.template]?.basis || '')}</div>` },
        { h: 'Campus', v: d => R.$name(d.location).replace(' (demo)', '') }, { h: 'Area', k: 'area' }, { h: 'Last', v: d => day(d.last_done) },
        { h: 'Due', v: d => day(d.due_on) }, { h: '', html: d => status(d.state) }, { h: '', html: d => `<button class="ghost sm" data-ins="${d.point}">Inspect</button>` }])) +
      card('Recent results', table(recent, [{ h: 'When', v: i => when(i.performed_at) }, { h: 'Checklist', v: i => pt[i.point]?.name || '' }, { h: 'Area', v: i => pt[i.point]?.area || '' },
        { h: 'Inspector', v: i => P[i.inspector] || '' }, { h: 'Result', html: i => status(i.status) }, { h: 'Follow-up', v: i => i.follow_up || '' }]));
    bind('[data-ins]', 'click', (e, b) => {
      const d = pt[b.dataset.ins], t = T[d.template];
      openDialog(`${t.name}: ${d.area}`, `<p class="muted">${esc(t.basis)}</p><form id="insp" class="checklist">${t.items.map(it => `<div class="item"><span>${esc(it.label)}</span>${it.type === 'text'
          ? `<input name="${it.id}" aria-label="${esc(it.label)}" required>` : `<label class="inline"><input type="radio" name="${it.id}" value="pass" checked> Pass</label><label class="inline"><input type="radio" name="${it.id}" value="fail"> Fail</label>`}</div>`).join('')}
        <label class="full">Notes<input name="__notes"></label><div class="formactions"><button class="primary">Record inspection</button></div></form>`, dlg => {
        dlg.querySelector('#insp').addEventListener('submit', ev => { ev.preventDefault(); const f = formData(ev.target); const notes = f.__notes; delete f.__notes;
          act('record_inspection', { p_point: d.point, p_results: f, p_notes: notes || null }, r => r?.follow_up ? `Recorded. Failed items opened ${r.follow_up}.` : 'Inspection recorded'); });
      });
    });
  },

  async 'Campus health'() {
    const rows = await sel('campus_health', '*', q => q.order('health'));
    main().innerHTML = head('Campus health and FCI', 'Health starts from each campus’s condition score and loses points for open emergencies, high-priority and late work, failing inspections and overdue PM. FCI is open repair estimates plus assets past their life, over replacement value.') +
      table(rows.filter(r => r.zone), [{ h: 'Campus', html: h => `<b>${esc(h.name.replace(' (demo)', ''))}</b><div class="small muted">Zone ${esc(h.zone)}</div>` },
        { h: 'Health', html: h => `<span class="score sm ${healthTone(h.health)}">${h.health}</span>` }, { h: 'Emergency', k: 'open_emergency', num: true }, { h: 'High', k: 'open_high', num: true },
        { h: 'Medium', k: 'open_medium', num: true }, { h: 'Late', k: 'breached', num: true }, { h: 'Failing inspections', k: 'failing_inspections', num: true },
        { h: 'PM overdue', k: 'pm_overdue', num: true }, { h: 'FCI', num: true, html: h => h.fci == null ? '' : `${(h.fci * 100).toFixed(1)}% ${h.fci > 0.1 ? pill('Poor', 'bad') : h.fci > 0.05 ? pill('Fair', 'warn') : pill('Good', 'ok')}` }]) +
      `<p class="muted small">FCI bands follow common practice: under 5% good, 5–10% fair, over 10% poor.</p>`;
  },

  // How clean the campuses are, from supervisors' walks (0270). Supervisors and above: the server decides.
  async Cleanliness() { await cleanlinessScreen(); },

  async Parts() {
    const [desk, inv, used, R] = await Promise.all([rpc('parts_desk'), sel('inventory', '*'), sel('work_order_parts', '*', q => q.order('issued_at', { ascending: false }).limit(50)), records(['item', 'location'])]);
    main().innerHTML = head('Parts', 'Parts on the shelf and parts issued to work orders. Issuing a part takes it off the shelf and adds it to the job cost.' + (desk.kept_by === 'Maintenance' ? '' : ' Purchasing hears when stock is low.'),
        desk.may ? '<button class="primary" id="count">Count a part</button>' : '') +
      `<div class="cols">` + card('Stock', table(inv, [{ h: 'Part', html: r => `<b>${esc(R.$name(r.item))}</b><div class="small muted">${esc(R.$key(r.item))}</div>` }, { h: 'Where', v: r => R.$name(r.location) }, { h: 'On hand', num: true, v: r => num(r.on_hand) }, { h: 'Reorder at', num: true, v: r => num(r.reorder_point) },
        { h: '', html: r => +r.on_hand <= +r.reorder_point ? pill('Reorder', 'bad') : pill('OK', 'ok') }],
        { empty: desk.may ? 'No parts yet. Press Count a part, or load Parts on hand from Import.' : `No parts yet. ${desk.kept_by || 'Purchasing'} counts the shelf.` })) +
      card('Recently issued', table(used, [{ h: 'Work order', k: 'work_order' }, { h: 'Part', v: r => R.$name(r.item) }, { h: 'Qty', k: 'qty', num: true },
        { h: 'Cost', num: true, v: r => money(r.qty * r.unit_cost, true) }, { h: 'When', v: r => when(r.issued_at) }], { empty: 'No parts issued yet. Open a work order to issue one.' })) + `</div>`;
    bind('#count', 'click', () => formDialog('Count a part', [
      { name: 'k', label: 'Part number', required: true, full: true, placeholder: 'P-FILTER' }, { name: 'n', label: 'Name, if it is new', full: true },
      { name: 'l', label: 'Where it is kept', type: 'select', options: R.$list('location').map(l => ({ value: l.key, label: l.name })) }, { name: 'q', label: 'On hand', type: 'number', required: true },
      { name: 're', label: 'Reorder at', type: 'number' }, { name: 'c', label: 'Cost of one', type: 'number', step: '0.01' }],
      'Save the count', f => act('count_part', { p_item_key: f.k, p_name: f.n || null, p_location: f.l, p_on_hand: +f.q, p_reorder_point: f.re ? +f.re : 0, p_reorder_qty: 0, p_unit_cost: f.c ? +f.c : 0 }, 'Count saved')));
  },
};
export default pages;
