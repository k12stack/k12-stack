// Work Order Stack: work orders with response deadlines, assets and PM, inspections, cleanliness, parts, registers, campus health and FCI.
import { main, esc, money, num, day, when, sel, rpc, act, bind, pill, status, bar, table, kpis, head, card,
         records, peopleNames, formDialog, openDialog, formData, problem, share, say, toast } from '../ui.js';
import { cleanlinessScreen } from '../facilities-cleanliness.js';
import { openJob, prioPill } from '../wo-job.js';
import { listScreen, showOnly } from '../wo-list.js';
import { stockScreen } from '../wo-stock.js';
import { registersScreen } from '../wo-registers.js';
import { sharedPage } from '../shared-screen.js';
import { calendarHtml } from '../wo-calendar.js';

const PRIORITIES = ['Low', 'Medium', 'High', 'Emergency'];
const healthTone = h => h >= 80 ? 'ok' : h >= 65 ? 'warn' : 'bad';
const healthWord = h => { const t = healthTone(h); return say(t, { ok: 'Good', warn: 'Fair', bad: 'Poor' }[t]); };

async function categories() {
  const s = await sel('settings', 'value', q => q.eq('key', 'wo_categories'));
  return s[0]?.value || ['HVAC', 'Electrical', 'Plumbing', 'General'];
}
async function maintenanceStaff() {
  const [ra, P] = await Promise.all([sel('role_assignments', 'person_id,department_id,role', q => q.eq('department_id', 'maintenance')), peopleNames()]);
  return ra.map(r => ({ value: r.person_id, label: `${P[r.person_id] || r.person_id} (${r.role})` }));
}

async function newWorkOrder() {
  const [R, cats, staff, assets] = await Promise.all([records(['location']), categories(), maintenanceStaff(), sel('asset_status', 'key,name', q => q.order('name'))]);   // what is in use: a retired asset gets no new work
  formDialog('New work order', [
    { name: 't', label: 'Problem', required: true, full: true, placeholder: 'Room 118 too warm' },
    { name: 'd', label: 'Details', type: 'textarea', full: true },
    { name: 'l', label: 'Campus', type: 'select', options: R.$list('location').map(l => ({ value: l.key, label: l.name })) },
    { name: 'room', label: 'Room or area' },
    { name: 'c', label: 'Category', type: 'select', options: cats }, { name: 'p', label: 'Priority', type: 'select', options: PRIORITIES, value: 'Medium' },
    { name: 'a', label: 'Asset', type: 'select', blank: '(none)', options: assets.map(a => ({ value: a.key, label: a.name })) },
    { name: 'to', label: 'Assign to', type: 'select', blank: '(dispatch later)', options: staff },
    { name: 'by', label: 'Requested by', placeholder: 'Their district email, so they hear about it' }, { name: 'ch', label: 'How it came in', type: 'select', options: ['Web form', 'Phone', 'Email', 'Walk-up', 'Sensor'] }],
    'Create work order', f => act('create_work_order', { p_title: f.t, p_detail: f.d || null, p_location_key: f.l, p_asset_key: f.a || null, p_priority: f.p, p_requested_by: f.by || null,
      p_channel: f.ch, p_assign_to: f.to || null, p_category: f.c, p_room: f.room || null, p_client_ref: crypto.randomUUID(), p_estimated_cost: null },
      r => `${r.id || 'Work order'} created. Response deadline set by priority.`),
    'The response deadline comes from the priority (district setting). Overdue work escalates automatically every hour.');
}

let opened = null;   // the work order an address named, opened once
const onePage = sharedPage('work_orders', 'Assets and PM');   // one asset (0822): the same page the phone draws
const pages = {
  async Overview() {
    let o; try { o = await rpc('wo_app_overview'); } catch (e) { main().innerHTML = head('Maintenance overview') + problem(e); return; }
    const go = (n, f) => `<a href="#/work_orders/work-orders" data-only='${esc(JSON.stringify(f))}'>${num(n)}</a>`;
    main().innerHTML = head('Maintenance overview', 'Open work, response deadlines and campus condition. Deadlines come from priority; overdue work escalates every hour.', '<button class="primary" id="new">New work order</button>') +
      kpis([{ label: 'Open work orders', value: go(o.open, {}), sub: `${num(o.not_corrective)} PM, setup or follow-up` },
            { label: 'Emergency and high', value: go(o.urgent_count, { priority: 'Emergency and high' }), tone: 'warn' },
            { label: 'Past deadline', value: go(o.breached, { tab: 'Past deadline' }), tone: 'bad', sub: `${num(o.at_risk)} at risk` },
            { label: 'Nobody has them', value: go(o.unassigned, { tab: 'Unassigned' }), tone: 'warn' },
            ...(o.scope === 'district' ? [{ label: 'Inspections overdue', value: `<a href="#/work_orders/inspections">${num(o.inspections_overdue)}</a>`, tone: 'warn' }, { label: 'PM overdue', value: `<a href="#/work_orders/assets-and-pm">${num(o.pm_overdue)}</a>`, tone: 'bad' }] : []),
            { label: 'Completed', value: go(o.completed, { tab: 'Completed' }), tone: 'ok' }]) +
      (o.campuses.length ? card('Campus health', `<div class="campuses">${o.campuses.map(h => `<div class="campus"><div class="cname">${esc(h.name)}</div>
          <div class="score ${healthTone(h.health)}">${h.health}</div>${healthWord(h.health)}<div class="small muted">FCI ${h.fci == null ? '—' : (h.fci * 100).toFixed(1) + '%'}</div>
          <div class="small">${h.emergency ? pill(`${h.emergency} emergency`, 'bad') + ' ' : ''}${h.late ? pill(`${h.late} late`, 'warn') : ''}</div></div>`).join('')}</div>`) : '') +
      `<div class="cols">` + card('Open by category', table(o.by_category, [{ h: 'Category', html: c => c.category === 'Other' ? 'Other' : `<a href="#/work_orders/work-orders" data-only='${esc(JSON.stringify({ category: c.category }))}'>${esc(c.category)}</a>` }, { h: 'Open', k: 'open', num: true }, { h: 'Share', html: x => share(x.open, o.open, 101) }])) +
      card('Most urgent', table(o.urgent, [{ h: 'Work order', html: w => `<a href="#" data-wo="${w.id}"><b>${esc(w.id)}</b> ${esc(w.title)}</a>` }, { h: 'Campus', k: 'campus' },
        { h: '', html: w => prioPill(w.priority) + ' ' + status(w.sla || '') }], { empty: 'Nothing past its deadline.' })) + `</div>`;
    bind('#new', 'click', newWorkOrder);
    bind('[data-only]', 'click', (e, a) => showOnly(JSON.parse(a.dataset.only)));
    bind('[data-wo]', 'click', (e, a) => openJob(a.dataset.wo));
  },

  // A page at a time, filtered on the server (0360)
  async 'Work orders'() {
    await listScreen({ open: openJob, create: newWorkOrder });
    const want = new URLSearchParams(location.hash.split('?')[1] || '').get('ref');   // from an asset's page or the calendar
    if (want && want !== opened) { opened = want; await openJob(want); } else if (!want) opened = null;
  },

  async 'Assets and PM'() {
    if (new URLSearchParams(location.hash.split('?')[1] || '').get('ref')) return onePage();
    const [rows, cats, gone] = await Promise.all([sel('asset_status', '*', q => q.order('next_pm')), categories(), sel('records', 'key,name,data', q => q.eq('kind', 'asset').not('data->>retired_on', 'is', null).order('name').limit(200))]);
    const page = k => `#/work_orders/assets-and-pm?ref=${encodeURIComponent(k)}`;
    const R = await records(['location']);
    main().innerHTML = head('Assets and preventive maintenance', 'Equipment by campus with PM schedules, age against expected life, and replacement value (which feeds FCI). PM work orders open automatically ahead of the due date.',
        '<button class="ghost" id="every">Find it on every list</button> <button class="primary" id="add">Add asset</button>') +
      kpis([{ label: 'Assets', value: rows.length }, { label: 'PM overdue', value: rows.filter(a => a.pm_state === 'PM overdue').length, tone: 'bad' },
            { label: 'PM due in 14 days', value: rows.filter(a => a.pm_state === 'PM due soon').length, tone: 'warn' },
            { label: 'Past expected life', value: rows.filter(a => a.life_used_pct >= 100).length, tone: 'warn' },
            { label: 'Replacement value', value: money(rows.reduce((a, r) => a + +(r.replacement_cost || 0), 0)) }]) +
      table(rows, [{ h: 'Asset', html: a => `<a href="${page(a.key)}"><b>${esc(a.key)}</b> ${esc(a.name)}</a><div class="small muted">${esc([a.make, a.model].filter(Boolean).join(' '))}</div>` },
        { h: 'Campus', v: a => (a.location || '').replace(' (demo)', '') }, { h: 'Category', k: 'category' },
        { h: 'Life used', html: a => a.life_used_pct == null ? '' : `${bar(a.life_used_pct, 100, 100, 'Past its expected life')}<span class="small">${a.life_used_pct}% of ${a.life_years} yrs</span>` },
        { h: 'Next PM', v: a => day(a.next_pm) }, { h: 'PM', html: a => status(a.pm_state) }, { h: 'Open work', k: 'open_work', num: true },
        { h: 'Replacement', num: true, v: a => money(a.replacement_cost) }]) +
      (gone.length ? card('Retired', table(gone, [{ h: 'Asset', html: a => `<a href="${page(a.key)}"><b>${esc(a.key)}</b> ${esc(a.name)}</a>` }, { h: 'Retired', v: a => day(a.data?.retired_on) }, { h: 'Why', v: a => a.data?.retired_why || '' }])) : '');
    bind('#every', 'click', async () => (await import('../asset-tools.js')).findDialog());   // Finance's tags and Technology's devices too (0369)
    bind('#add', 'click', () => formDialog('Add an asset', [
      { name: 'k', label: 'Asset tag', required: true }, { name: 'n', label: 'Name', required: true },
      { name: 'l', label: 'Campus', type: 'select', options: R.$list('location').map(l => ({ value: l.key, label: l.name })) }, { name: 'c', label: 'Category', type: 'select', options: cats },
      { name: 'mk', label: 'Make' }, { name: 'md', label: 'Model' }, { name: 'cost', label: 'Cost', type: 'number' }, { name: 'acq', label: 'Acquired', type: 'date' },
      { name: 'life', label: 'Expected life (years)', type: 'number' }, { name: 'pm', label: 'PM every (days)', type: 'number', value: '90' },
      { name: 'next', label: 'Next PM', type: 'date' }, { name: 'rep', label: 'Replacement cost', type: 'number' }],
      'Save asset', f => rows.some(a => a.key === f.k) || gone.some(a => a.key === f.k) ? toast(`${f.k} is already on file. Open it on the list to change it.`, 'bad') : act('save_asset', { p_key: f.k, p_name: f.n, p_location_key: f.l, p_cost: f.cost ? +f.cost : null, p_acquired: f.acq || null, p_life_years: f.life ? +f.life : null,
        p_source: 'Entered', p_category: f.c, p_make: f.mk || null, p_model: f.md || null, p_serial: null, p_pm_interval_days: f.pm ? +f.pm : null, p_next_pm: f.next || null,
        p_replacement_cost: f.rep ? +f.rep : null }, 'Asset saved')));
  },

  async Inspections() {
    const [due, recent, templates, R, P, blank] = await Promise.all([sel('inspections_due', '*', q => q.order('due_on')),
      sel('inspections', 'id,point,inspector,performed_at,status,failed_items,follow_up,notes', q => q.order('performed_at', { ascending: false }).limit(30)),
      sel('inspection_templates', 'id,name,category,frequency_days,items,basis'), records(['location']), peopleNames(), sel('settings', 'value', q => q.eq('key', 'wo_inspections_start_blank'))]);
    const chosen = blank[0]?.value === false ? ' checked' : '';   // the district's setting: every item starts unanswered, or at Pass (0821)
    const T = Object.fromEntries(templates.map(t => [t.id, t]));
    const pt = Object.fromEntries(due.map(d => [d.point, d]));
    main().innerHTML = head('Inspections', 'Life-safety and condition checklists by location. A failed item opens follow-up work automatically.', '<a class="btn ghost" href="#/work_orders/checklists">Checklists and places</a>') +
      kpis(['Overdue', 'Never inspected', 'Due this week', 'Current'].map(s => ({ label: s, value: due.filter(d => d.state === s).length, tone: s === 'Current' ? 'ok' : s === 'Due this week' ? 'warn' : 'bad' }))) +
      card('Checklists due', table(due, [{ h: 'Checklist', html: d => `<b>${esc(d.name)}</b><div class="small muted">${esc(T[d.template]?.basis || '')}</div>` },
        { h: 'Campus', v: d => R.$name(d.location).replace(' (demo)', '') }, { h: 'Area', k: 'area' }, { h: 'Last', v: d => day(d.last_done) },
        { h: 'Due', v: d => day(d.due_on) }, { h: '', html: d => status(d.state) }, { h: '', html: d => `<button class="ghost sm" data-ins="${d.point}">Inspect</button>` }])) +
      card('Recent results', table(recent, [{ h: 'When', v: i => when(i.performed_at) }, { h: 'Checklist', v: i => pt[i.point]?.name || '' }, { h: 'Area', v: i => pt[i.point]?.area || '' },
        { h: 'Inspector', v: i => P[i.inspector] || '' }, { h: 'Result', html: i => status(i.status) }, { h: 'Follow-up', v: i => i.follow_up || '' }]));
    bind('[data-ins]', 'click', (e, b) => {
      const d = pt[b.dataset.ins], t = T[d.template];
      openDialog(`${t.name}: ${d.area}`, `${t.basis ? `<p class="muted">${esc(t.basis)}</p>` : ''}<form id="insp" class="checklist">${t.items.map(it => `<div class="item"><span>${esc(it.label)}</span>${it.type === 'text'
          ? `<input name="${it.id}" aria-label="${esc(it.label)}" required>` : `<label class="inline"><input type="radio" name="${it.id}" value="pass" required${chosen}> Pass</label><label class="inline"><input type="radio" name="${it.id}" value="fail"> Fail</label>`}</div>`).join('')}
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
        { h: 'Score', html: h => `<span class="score sm ${healthTone(h.health)}">${h.health}</span> ${healthWord(h.health)}` }, { h: 'Emergency', k: 'open_emergency', num: true }, { h: 'High', k: 'open_high', num: true },
        { h: 'Medium', k: 'open_medium', num: true }, { h: 'Late', k: 'breached', num: true }, { h: 'Failing inspections', k: 'failing_inspections', num: true },
        { h: 'PM overdue', k: 'pm_overdue', num: true }, { h: 'FCI', num: true, html: h => h.fci == null ? '' : `${(h.fci * 100).toFixed(1)}% ${h.fci > 0.1 ? pill('Poor', 'bad') : h.fci > 0.05 ? pill('Fair', 'warn') : pill('Good', 'ok')}` }]) +
      `<p class="muted small">FCI bands follow common practice: under 5% good, 5–10% fair, over 10% poor.</p>`;
  },

  // How clean the campuses are, from supervisors' walks (0270). Supervisors and above: the server decides.
  async Cleanliness() { await cleanlinessScreen(); },

  // Stock in every place, moves and counts (0360)
  async Parts() { await stockScreen(); },

  // Where the asbestos is, pest treatments, who is trained, and the notices (0361)
  async 'Asbestos and pests'() { await registersScreen(); },

  // Several jobs at once, people on a job, and two requests for one problem (0828)
  'Give out work': sharedPage('work_orders', 'Give out work'),
  // Who does what when (0823)
  Calendar: sharedPage('work_orders', 'Calendar', { before: calendarHtml }),

  // How each job is done, and the steps that go on it (0820)
  Procedures: sharedPage('work_orders', 'Procedures'),
  // What is inspected, how often and where (0821)
  Checklists: sharedPage('work_orders', 'Checklists'),
};
export default pages;
