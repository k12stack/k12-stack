// IT inventory: equipment (devices and network gear in one list), supplies with a recommended action for each,
// and replacement plans that turn age, warranty, repairs and criticality into a year-by-year spend.
import { main, esc, money, big, num, day, sel, rpc, act, bind, pill, table, tableFixed, kpis, head, card, formDialog, openDialog, closeDialog, redraw, toast, $, rec, stackOn, problem, say } from '../ui.js';
import { unlessRefused } from '../parts.js';
import '../it-style.js';
import { paged } from '../paged.js';

const campus = n => String(n || '').replace(' (demo)', '');
async function caps() { return new Set(await unlessRefused(rpc('my_capabilities', { p_app: 'technology' }), [])); }
const debounce = (fn, ms = 250) => { let t; return (...a) => { clearTimeout(t); t = setTimeout(() => fn(...a), ms); }; };
// A priority out of 100, with its size in a word
const priority = n => { const [k, t, w] = n >= 70 ? [3, 'bad', 'High'] : n >= 50 ? [2, 'warn', 'Medium'] : [1, '', 'Low']; return `<span class="score s${k}">${Math.round(n)}</span> ${say(t, w)}`; };
const FLAG_TONE = { 'Past expected life': 'bad', 'Due this year': 'warn', 'Warranty expired': 'warn', 'Warranty ends in 90 days': 'warn', OK: 'ok' };

// Five spend groups, always in this order and color (validated categorical slots 1-5)
const GROUPS = ['Network', 'Wireless', 'Power', 'Servers', 'Devices and classroom'];
const groupOf = c => c === 'Network' ? 'Network' : c === 'Wireless' ? 'Wireless' : c === 'Power' ? 'Power' : c === 'Server' ? 'Servers' : 'Devices and classroom';

// ---------------------------------------------------------------- Equipment
const eq = { q: '', category: '', site: '', flag: '', sort: 'score', page: 0 };
const PAGE = 50;

async function equipmentPage() {
  const C = await caps();
  main().innerHTML = head('Equipment', 'Every device and every piece of network gear in one list: age against expected life, warranty, repairs and what it costs to replace. The priority score feeds the replacement plan.',
    '<button class="ghost" id="every">Find it on every list</button> <button class="ghost" id="other">Retired and undated</button>' + (C.has('technology.device.manage') ? ' <button class="primary" id="add">Add a device</button>' : '')) + '<div id="eqbody"><p class="muted">Loading…</p></div>';
  bind('#add', 'click', () => addDevice());
  bind('#every', 'click', async () => (await import('../asset-tools.js')).findDialog());   // Finance's tags and Maintenance's equipment too (0369)
  bind('#other', 'click', () => otherDevices());
  await drawEquipment(C);
}

// Equipment ages what has a purchase date and is in use. The rest is here (0786).
function otherDevices() {
  openDialog('Devices not in the list', '<p class="muted">Retired devices, and ones with no purchase date, which can\'t be aged or planned. Open one to change it.</p><div id="oth"></div>', d =>
    paged(d.querySelector('#oth'), { size: 20, placeholder: 'Asset tag, name, serial or place', empty: 'None.', show: [{ value: 'Retired', label: 'Retired' }, { value: 'No purchase date', label: 'No purchase date' }],
      load: ({ q, offset, show }) => rpc('it_find_devices', { p_q: q || null, p_show: show, p_limit: 20, p_offset: offset }),
      cols: [{ h: 'Device', html: r => `<button type="button" class="linkbtn" data-dev="${esc(r.tag)}">${esc(r.tag)}</button> ${esc(r.name)}<div class="small muted">${[r.model, r.serial].filter(Boolean).map(esc).join(' · ')}</div>` },
        { h: 'Where', v: r => campus(r.site) }, { h: 'Status', html: r => `${esc(r.status)}${r.retired_on ? `<div class="small muted">${day(r.retired_on)}</div>` : ''}` }],
      ready: box => box.querySelectorAll('[data-dev]').forEach(b => b.addEventListener('click', () => deviceDialog(b.dataset.dev))) }));
}

async function drawEquipment(C) {
  let d;
  try { d = await rpc('equipment_search', { p_q: eq.q || null, p_category: eq.category || null, p_site: eq.site || null, p_flag: eq.flag || null, p_sort: eq.sort, p_limit: PAGE, p_offset: eq.page * PAGE }); }
  catch (e) { $('#eqbody').innerHTML = problem(e); return; }
  const s = d.summary, pages = Math.max(1, Math.ceil(d.total / PAGE));
  const flagCount = Object.fromEntries((d.facets.flag || []).map(f => [f.v, f.n]));
  $('#eqbody').innerHTML = kpis([
    { label: 'Items', value: num(s.count), sub: `${big(s.value)} to replace` },
    { label: 'Past expected life', value: num(s.past_life), sub: big(s.past_life_cost), tone: s.past_life ? 'bad' : 'ok' },
    { label: 'Due this year', value: num(s.due_next), sub: big(s.due_next_cost), tone: s.due_next ? 'warn' : '' },
    { label: 'Warranty expired', value: num(s.warranty_expired), tone: 'warn' },
    { label: 'Warranty ends in 90 days', value: num(s.warranty_90), tone: s.warranty_90 ? 'warn' : '' }]) +
    `<div class="filterbar">
      <label class="grow">Search<input id="eqq" type="search" value="${esc(eq.q)}" placeholder="Asset tag, hostname, model, serial, campus or room"></label>
      <label>Category<select id="eqcat"><option value="">All</option>${d.facets.category.map(f => `<option value="${esc(f.v)}" ${f.v === eq.category ? 'selected' : ''}>${esc(f.v)} (${num(f.n)})</option>`).join('')}</select></label>
      <label>Campus<select id="eqsite"><option value="">All</option>${d.facets.site.map(f => `<option value="${esc(f.v)}" ${f.v === eq.site ? 'selected' : ''}>${esc(campus(f.v))} (${num(f.n)})</option>`).join('')}</select></label>
      <label>Sort<select id="eqsort">${[['score', 'Replacement priority'], ['age', 'Oldest'], ['warranty', 'Warranty ending'], ['cost', 'Most expensive'], ['tag', 'Asset tag']].map(([v, l]) => `<option value="${v}" ${v === eq.sort ? 'selected' : ''}>${l}</option>`).join('')}</select></label>
    </div>
    <div class="chips" role="group" aria-label="Filter by condition">${['', 'Past expected life', 'Due this year', 'Warranty expired', 'Warranty ends in 90 days', 'Down or degraded'].map(f =>
      `<button class="chip ${f === eq.flag ? 'on' : ''}" data-flag="${esc(f)}">${f || 'All'}${f && flagCount[f] != null ? ` <span>${num(flagCount[f])}</span>` : ''}</button>`).join('')}</div>` +
    tableFixed(d.rows, [
      { h: 'Equipment', html: r => `<b>${esc(r.tag)}</b> ${esc(r.name)}<div class="small muted">${[r.model !== r.name ? r.model : '', r.serial].filter(Boolean).map(esc).join(' · ')}</div>` },
      { h: 'Category', v: r => r.category }, { h: 'Where', html: r => `${esc(campus(r.site))}${r.assigned ? `<div class="small muted nodl">${esc(r.assigned)}</div>` : ''}` },
      { h: 'Age', html: r => `<div class="agebar" title="${r.age} of ${r.life_years} years"><span style="width:${Math.min(100, r.age / r.life_years * 100)}%" class="${r.age >= r.life_years ? 'hot' : ''}"></span></div><span class="small">${r.age} of ${r.life_years} yrs</span>` },
      { h: 'Warranty', html: r => r.warranty_ends ? (new Date(r.warranty_ends) >= new Date() ? `<span class="small">Until ${day(r.warranty_ends)}</span>` : pill('Expired', 'warn')) : '<span class="small muted">None</span>' },
      { h: 'Repairs', num: true, v: r => +r.repairs ? money(r.repairs) : '' }, { h: 'Replace at', num: true, v: r => money(r.replacement_cost) },
      { h: 'Priority', num: true, html: r => priority(r.score) },
      { h: '', html: r => pill(r.flag, FLAG_TONE[r.flag] || '') }],
      { empty: 'No equipment matches.', rowAttr: r => `class="clickrow" data-row="${esc(r.source)}|${esc(r.ref)}" tabindex="0"` }) +
    `<div class="pager"><span class="small muted">${num(d.total)} items · page ${eq.page + 1} of ${pages}</span>
      <button class="ghost sm" id="prev" ${eq.page ? '' : 'disabled'}>Previous</button><button class="ghost sm" id="next" ${eq.page + 1 < pages ? '' : 'disabled'}>Next</button></div>
    <p class="small muted">Priority (0 to 100) weighs age against expected life (40), expired warranty (15), repairs against replacement cost (25), how much depends on it (20) and whether it is failing now (10).</p>`;
  const redo = () => { eq.page = 0; drawEquipment(C); };
  $('#eqq').addEventListener('input', debounce(e => { eq.q = e.target.value.trim(); redo(); }));
  $('#eqcat').addEventListener('change', e => { eq.category = e.target.value; redo(); });
  $('#eqsite').addEventListener('change', e => { eq.site = e.target.value; redo(); });
  $('#eqsort').addEventListener('change', e => { eq.sort = e.target.value; redo(); });
  bind('[data-flag]', 'click', (e, b) => { eq.flag = b.dataset.flag; redo(); });
  bind('#prev', 'click', () => { eq.page--; drawEquipment(C); });
  bind('#next', 'click', () => { eq.page++; drawEquipment(C); });
  const open = el => { const [src, ref] = el.dataset.row.split('|'); const r = d.rows.find(x => x.ref === ref); equipmentDetail(r, C); };
  document.querySelectorAll('[data-row]').forEach(el => { el.addEventListener('click', () => open(el)); el.addEventListener('keydown', e => { if (e.key === 'Enter') open(el); }); });
}

async function equipmentDetail(r, C) {
  if (r.source === 'network' && C.has('technology.network.view')) {
    const { nodeDialog } = await import('./it-network.js');
    return nodeDialog(r.ref);
  }
  if (r.source === 'network') return showDevice(r, r);
  deviceDialog(r.tag, r);
}

const CATEGORIES = ['Chromebook', 'Laptop', 'Desktop', 'Tablet', 'Classroom AV', 'Printing', 'Phone', 'Network'];
const DEVICE_STATUS = ['In service', 'In repair', 'Spare', 'Lost'];
/** One device: what it is, and for whoever may, changing it, moving it, retiring it or putting it back (0786). r is its row in Equipment. */
export async function deviceDialog(tag, r = null) {
  let d; try { d = await rpc('it_device', { p_tag: tag }); } catch (e) { return toast(e.message, 'bad'); }
  if (d?.allowed === false) return toast(d.reason, 'bad');
  if (d?.tag) showDevice(d, r);
}

function showDevice(d, r) {
  const gone = ['Retired', 'Disposed'].includes(d.status);
  const save = (changes, why, ok) => act('change_device', { p_tag: d.tag, p_changes: changes, p_why: why || null }, ok);
  openDialog(`${d.tag} · ${d.name}`, `<div class="facts">
    <div><span>Category</span>${esc(d.category || 'Device')}</div><div><span>Where</span>${esc(campus(d.site || d.location))}${d.assigned ? ' · ' + esc(d.assigned) : ''}</div>
    <div><span>Model</span>${esc(d.model || '—')}</div><div><span>Serial</span>${esc(d.serial || '—')}</div>
    <div><span>Purchased</span>${d.purchased ? day(d.purchased) : 'No date yet'}</div><div><span>Expected life</span>${d.life_years} years${r ? `, due FY${r.due_fy}` : ''}</div>
    <div><span>Warranty</span>${d.warranty_ends ? day(d.warranty_ends) : 'None'}</div><div><span>Status</span>${esc(d.status)}${d.loaner ? `. ${esc(d.loaner)}` : d.checked_out ? ', checked out to a student' : ''}</div>
    ${r ? `<div><span>Repairs so far</span>${money(r.repairs)}</div>` : ''}<div><span>Replacement</span>${money(d.replacement_cost ?? d.cost)}</div>
    ${r ? `<div><span>Priority</span><b>${Math.round(r.score)}</b> of 100</div><div><span>Condition</span>${pill(r.flag, FLAG_TONE[r.flag] || '')}</div>` : ''}
    ${d.open_tickets == null ? '' : `<div><span>Open tickets</span>${num(d.open_tickets)}</div>`}</div>
    ${gone ? `<p>Retired${d.retired_on ? ` ${day(d.retired_on)}` : ''}${d.retired_why ? `: ${esc(d.retired_why)}` : ''}.</p>` : ''}
    <p class="small muted">Repairs come from tickets on this device: labor time and supplies used.</p>
    ${d.may_change ? `<p class="formactions">${gone ? '<button class="ghost" id="back">Put it back in service</button>' : '<button class="ghost" id="retire">Retire it</button> <button class="primary" id="edit">Change or move it</button>'}</p>` : ''}`, box => {
    box.querySelector('#edit')?.addEventListener('click', () => editDevice(d, save));
    box.querySelector('#back')?.addEventListener('click', () => save({ status: 'In service' }, null, `${d.tag} is back in service`));
    box.querySelector('#retire')?.addEventListener('click', () => formDialog(`Retire ${d.tag}`, [{ name: 'w', label: 'Why', required: true, full: true, placeholder: 'Broken and not worth fixing, sold, recycled or replaced' }], 'Retire it',
      f => save({ status: 'Retired' }, f.w, `${d.tag} is retired`), 'It leaves Equipment, the replacement plan and check-out. Its tickets stay, and it can be put back.'));
  });
}

function editDevice(d, save) {
  formDialog(`Change ${d.tag}`, [
    { name: 'name', label: 'Name', value: d.name, required: true }, { name: 'category', label: 'Category', type: 'select', value: d.category, options: [...new Set([d.category, ...CATEGORIES].filter(Boolean))] },
    { name: 'location', label: 'Campus', type: 'select', value: d.location, options: d.locations.map(l => ({ value: l.key, label: campus(l.name) })) }, { name: 'assigned', label: 'Assigned to', value: d.assigned, placeholder: 'Room, cart or person' },
    { name: 'status', label: 'Status', type: 'select', value: d.status, options: [...new Set([d.status, ...DEVICE_STATUS])] }, { name: 'model', label: 'Model', value: d.model }, { name: 'serial', label: 'Serial', value: d.serial },
    { name: 'purchased', label: 'Purchased', type: 'date', value: d.purchased }, { name: 'warranty_ends', label: 'Warranty ends', type: 'date', value: d.warranty_ends }, { name: 'cost', label: 'Cost', type: 'number', step: '0.01', min: 0, value: d.cost },
    { name: 'replacement_cost', label: 'Replacement cost', type: 'number', step: '0.01', min: 0, value: d.replacement_cost }, { name: 'life_years', label: 'Expected life (years)', type: 'number', min: 1, value: d.life_years },
    { name: 'why', label: 'Note for the record', full: true }], 'Save changes',
  ({ why, ...f }) => save(f, why, `${d.tag} is up to date`), 'What changed, from what and by whom, is kept on record.');
}

async function addDevice() {
  const locs = await sel('records', 'key,name', q => q.eq('kind', 'location').order('name'));
  formDialog('Add a device', [
    { name: 'k', label: 'Asset tag', required: true }, { name: 'n', label: 'Name', required: true },
    { name: 'c', label: 'Category', type: 'select', options: ['Chromebook', 'Laptop', 'Desktop', 'Tablet', 'Classroom AV', 'Printing', 'Phone', 'Network'] },
    { name: 'l', label: 'Campus', type: 'select', options: locs.map(l => ({ value: l.key, label: campus(l.name) })) },
    { name: 'm', label: 'Model' }, { name: 's', label: 'Serial' }, { name: 'a', label: 'Assigned to', placeholder: 'Room, cart or person' },
    { name: 'p', label: 'Purchased', type: 'date', required: true }, { name: 'w', label: 'Warranty ends', type: 'date' }, { name: 'cost', label: 'Cost', type: 'number' },
    { name: 'rep', label: 'Replacement cost', type: 'number' }, { name: 'life', label: 'Expected life (years)', type: 'number', value: '4' }],
  'Save device', f => saveDevice(f.k, () => rpc('save_device', { p_key: f.k, p_name: f.n, p_category: f.c, p_location_key: f.l, p_model: f.m || null, p_serial: f.s || null, p_assigned: f.a || null,
    p_purchased: f.p || null, p_warranty_ends: f.w || null, p_cost: f.cost ? +f.cost : null, p_replacement_cost: f.rep ? +f.rep : null, p_life_years: f.life ? +f.life : 4, p_status: 'In service' })),
  'Add classroom and staff devices here. Switches, access points and battery backups come from discovery, on Network.');
}
// A tag already on file is refused, with the way to the device it belongs to
async function saveDevice(tag, send) {
  let why; try { await send(); closeDialog(); toast('Device saved', 'ok'); return redraw(); } catch (e) { why = e.message; }
  const form = $('#dlgform'); if (!form) return toast(why, 'bad');
  form.querySelector('.dupe')?.remove();
  form.insertAdjacentHTML('beforeend', `<p class="full dupe" role="alert">${esc(why)}${/is already on file/.test(why) ? ` <button type="button" class="linkbtn" id="opendupe">Open ${esc(tag)}</button>` : ''}</p>`);
  $('#opendupe')?.addEventListener('click', () => deviceDialog(tag));
}

// ---------------------------------------------------------------- Supplies
async function supplyForm() {
  const places = await sel('records', 'key,name', q => q.eq('kind', 'location').order('name')), fin = stackOn('business_office');
  formDialog('Add a supply', [{ name: 'k', label: 'Supply number', required: true, placeholder: 'T-BULB' }, { name: 'n', label: 'Name', required: true },
    { name: 'l', label: 'Where it is kept', type: 'select', required: true, options: places.map(p => ({ value: p.key, label: p.name })), help: places.length ? '' : 'Load your schools and buildings first.' },
    { name: 'oh', label: 'On hand (count)', type: 'number', min: 0, value: 0 }, { name: 'rp', label: 'Reorder at', type: 'number', min: 0, value: 0 }, { name: 'rq', label: 'Order quantity', type: 'number', min: 0, value: 0 },
    { name: 'c', label: 'Unit cost', type: 'number', step: '0.01', min: 0 }, { name: 'v', label: 'Vendor', help: fin ? 'The number or name Purchasing has.' : 'Who you buy it from.' },
    { name: 'a', label: 'Account code', help: fin ? 'Needed to ask for more.' : 'If you know it. It is not checked here.' }, { name: 'd', label: 'Days for delivery', type: 'number', min: 0, value: 10 }], 'Save supply',
    f => act('save_supply', { p_key: f.k, p_name: f.n, p_location_key: f.l, p_on_hand: +f.oh || 0, p_reorder_point: +f.rp || 0, p_reorder_qty: +f.rq || 0, p_unit_cost: +f.c || 0, p_vendor: f.v || null, p_account_key: f.a || null, p_unit: null, p_lead_days: f.d === '' ? null : +f.d }, 'Supply saved'),
    'A number already on the shelf is replaced, count and all.');
}

async function suppliesPage() {
  const C = await caps();
  const [r, used, P] = await Promise.all([rpc('recommend_supply_actions'),
    sel('it_ticket_supplies', 'ticket,item,qty,unit_cost,used_by,used_at', q => q.order('used_at', { ascending: false }).limit(30)),
    sel('people', 'id,full_name').then(p => Object.fromEntries(p.map(x => [x.id, x.full_name]))).catch(() => ({}))]);
  const items = r.items, name = Object.fromEntries(items.map(i => [i.item, i.name]));
  const act_ = items.filter(i => i.action);
  const canReq = C.has('technology.requisition.submit') || C.has('technology.inventory.adjust'), canAdj = C.has('technology.inventory.adjust');
  main().innerHTML = head('Supplies', 'Stock in the technology depot. Each supply gets a recommendation from how fast it is used, how long delivery takes and what is already on order. Click the ⓘ for the reasons.', canAdj ? '<button class="primary" id="addsup">Add a supply</button>' : '') +
    kpis([{ label: 'Supplies', value: items.length }, { label: 'Need action', value: act_.length, tone: act_.length ? 'warn' : 'ok' },
      { label: 'Reorder now', value: items.filter(i => i.rec.verdict === 'Reorder now').length, tone: 'bad' },
      { label: 'On order', value: items.filter(i => i.open_req).length },
      { label: 'Stock value', value: money(items.reduce((a, i) => a + i.on_hand * i.unit_cost, 0)) }]) +
    card('Recommended actions', act_.length ? `<div class="supgrid">${act_.map(i => `<article class="supcard">
        <div class="suptop"><div><h3>${esc(i.name)}</h3><div class="small muted">${esc(i.key)} · ${num(i.on_hand)} on hand · reorder at ${num(i.reorder_point)}</div></div>
          <div class="cover ${i.cover_days != null && i.cover_days <= i.lead_days ? 'hot' : ''}"><b>${i.cover_days ?? '—'}</b><span>days of stock</span></div></div>
        ${rec(i.rec)}
        <div class="row">${i.action === 'restock' && canReq ? `<button class="primary sm" data-restock="${esc(i.key)}" data-qty="${i.reorder_qty}">Request ${num(i.reorder_qty)}</button>` : ''}
          ${canAdj && (i.action === 'adjust' || i.rec.verdict === 'Reorder soon') ? `<button class="ghost sm" data-adj="${esc(i.key)}">Adjust reorder point</button>` : ''}
          ${!canReq && !canAdj ? '<span class="small muted">Someone with "Request purchases" can act on this.</span>' : ''}</div></article>`).join('')}</div>`
      : items.length ? '<div class="empty">Nothing needs attention. Every supply fits how fast it is used.</div>' : '<div class="empty">No supplies yet. Load the Technology supplies sheet on Import, or add one.</div>') +
    card('All supplies', table(items, [{ h: 'Supply', html: i => `<b>${esc(i.name)}</b><div class="small muted">${esc(i.key)}</div>` },
      { h: 'On hand', num: true, v: i => num(i.on_hand) }, { h: 'Reorder at', num: true, v: i => num(i.reorder_point) }, { h: 'Order qty', num: true, v: i => num(i.reorder_qty) },
      { h: 'Used, 90 days', num: true, v: i => num(i.used90) }, { h: 'Days of stock', num: true, v: i => i.cover_days ?? '—' }, { h: 'Delivery', num: true, v: i => `${i.lead_days} days` },
      { h: 'Unit cost', num: true, v: i => money(i.unit_cost, true) }, { h: 'Recommendation', html: i => pill(i.rec.verdict, i.rec.tone === 'ok' ? 'ok' : i.rec.tone) }], { empty: 'No supplies yet.' })) +
    card('Recently used', table(used, [{ h: 'Ticket', html: u => `<b>${esc(u.ticket)}</b>` }, { h: 'Supply', v: u => name[u.item] || '' }, { h: 'Qty', k: 'qty', num: true },
      { h: 'Cost', num: true, v: u => money(u.qty * u.unit_cost, true) }, { h: 'By', v: u => P[u.used_by] || '' }, { h: 'When', v: u => day(u.used_at) }], { empty: 'Nothing used yet.' }));
  bind('[data-restock]', 'click', (e, b) => formDialog(`Request ${items.find(i => i.key === b.dataset.restock).name}`,
    [{ name: 'q', label: 'Quantity', type: 'number', value: b.dataset.qty, required: true, min: 1 }], 'Send to the IT Director',
    f => act('request_restock', { p_item_key: b.dataset.restock, p_qty: +f.q }, x => `${x.requisition} went to the IT Director${stackOn('business_office') ? ' with a budget recommendation' : ''}.`),
    stackOn('business_office') ? 'The request follows the usual path: IT Director, then Finance, then whoever has IT purchasing rights.' : 'The IT Director approves it, then it goes to your own purchasing office.'));
  bind('#addsup', 'click', supplyForm);
  bind('[data-adj]', 'click', (e, b) => { const i = items.find(x => x.key === b.dataset.adj);
    formDialog(`Adjust ${i.name}`, [{ name: 'oh', label: 'On hand (count)', type: 'number', value: i.on_hand },
      { name: 'rp', label: 'Reorder at', type: 'number', value: Math.max(i.suggested_reorder_point, i.action === 'adjust' && i.rec.verdict === 'Overstocked' ? i.reorder_point : 0) || i.reorder_point },
      { name: 'rq', label: 'Order quantity', type: 'number', value: i.rec.verdict === 'Overstocked' ? Math.max(1, Math.round(i.reorder_qty / 2)) : i.reorder_qty }], 'Save',
      f => act('adjust_it_stock', { p_item_key: i.key, p_on_hand: +f.oh, p_reorder_point: +f.rp, p_reorder_qty: +f.rq }, 'Stock updated'),
      `Suggested from 90 days of use and ${i.lead_days} days for delivery. Every change is recorded.`); });
}

// ---------------------------------------------------------------- Replacement plan
const COLORS = ['var(--viz-1)', 'var(--viz-2)', 'var(--viz-3)', 'var(--viz-4)', 'var(--viz-5)'];

function spendChart(f) {
  const cols = [{ label: 'Backlog', sub: 'past life now', parts: f.backlog_by_category || {} },
    ...f.years.map(y => ({ label: `FY${y.fy}`, sub: `${num(y.count)} items`, parts: y.by_category || {} }))];
  cols.forEach(c => { c.g = GROUPS.map(g => Object.entries(c.parts).filter(([k]) => groupOf(k) === g).reduce((a, [, v]) => a + +v, 0)); c.total = c.g.reduce((a, b) => a + b, 0); });
  const max = Math.max(1, ...cols.map(c => c.total)), W = 720, H = 260, padL = 56, padB = 40, padT = 18, bw = Math.min(72, (W - padL - 20) / cols.length - 18);
  const step = (W - padL - 20) / cols.length, y = v => H - padB - (v / max) * (H - padB - padT);
  const ticks = [0, 0.25, 0.5, 0.75, 1].map(t => t * max);
  const bars = cols.map((c, i) => { let acc = 0; const x = padL + i * step + (step - bw) / 2;
    const segs = c.g.map((v, gi) => { if (!v) return ''; const y0 = y(acc), y1 = y(acc + v); acc += v;
      const h = Math.max(0, y0 - y1 - 2);
      return `<rect x="${x}" y="${y1}" width="${bw}" height="${h}" rx="${acc === c.total ? 4 : 0}" fill="${COLORS[gi]}" class="${i === 0 ? 'backlog' : ''}"><title>${esc(c.label)} · ${GROUPS[gi]}: ${money(v)}</title></rect>`; }).join('');
    return `<g class="vbar" tabindex="0"><title>${esc(c.label)}: ${money(c.total)}</title>${segs}
      <text x="${x + bw / 2}" y="${y(c.total) - 6}" text-anchor="middle" class="vval">${big(c.total)}</text>
      <text x="${x + bw / 2}" y="${H - padB + 16}" text-anchor="middle" class="vlab">${esc(c.label)}</text>
      <text x="${x + bw / 2}" y="${H - padB + 30}" text-anchor="middle" class="vsub">${esc(c.sub)}</text></g>`; }).join('');
  return `<figure class="vizfig"><svg viewBox="0 0 ${W} ${H}" role="img" aria-label="Replacement spend by fiscal year, stacked by equipment group">
      ${ticks.map(t => `<line x1="${padL}" x2="${W - 10}" y1="${y(t)}" y2="${y(t)}" class="vgrid"/><text x="${padL - 8}" y="${y(t) + 4}" text-anchor="end" class="vtick">${big(t)}</text>`).join('')}
      <line x1="${padL + step}" x2="${padL + step}" y1="${padT}" y2="${H - padB}" class="vsep"/>${bars}</svg>
    <figcaption class="vlegend">${GROUPS.map((g, i) => `<span><i style="background:${COLORS[i]}"></i>${esc(g)}</span>`).join('')}</figcaption></figure>
    <details class="tableview"><summary>Show as a table</summary>${tableFixed(cols, [{ h: 'Year', v: c => c.label }, ...GROUPS.map((g, i) => ({ h: g, num: true, v: c => c.g[i] ? money(c.g[i]) : '' })), { h: 'Total', num: true, v: c => money(c.total) }])}</details>`;
}

function planCard(p, C) {
  const s = p.summary || {}, yrs = s.years || [];
  const maxv = Math.max(1, ...yrs.map(y => Math.max(+y.budget, +y.planned)));
  return `<article class="plancard ${p.status === 'Adopted' ? 'adopted' : ''}">
    <div class="plantop"><div><div class="small muted">${esc(p.id)} · ${esc(p.strategy)} · ${day(p.created_at)}</div><h3>${esc(p.name)}</h3>
      <div class="small">${money(p.annual_budget)} a year for ${p.horizon_years} years, starting FY${p.start_fy}</div></div>${pill(p.status, p.status === 'Adopted' ? 'ok' : p.status === 'Draft' ? 'warn' : '')}</div>
    <div class="planyears">${yrs.map(y => `<div class="py" title="FY${y.fy}: ${money(y.planned)} planned of ${money(y.budget)}"><div class="pybar"><span style="height:${(+y.planned / maxv) * 100}%"></span><i style="bottom:${(+y.budget / maxv) * 100}%"></i></div>
      <b>FY${y.fy}</b><span>${big(y.planned)}</span><span class="muted">${num(y.count)} items</span></div>`).join('')}</div>
    <div class="planfacts"><div><span>Funded</span><b>${big(s.funded)}</b></div><div><span>Unfunded</span><b class="${+s.unfunded ? 'bad' : ''}">${big(s.unfunded)}</b> <small>${num(s.unfunded_count)} items</small></div>
      <div><span>Backlog cleared</span><b>${s.backlog_cleared_fy ? 'FY' + s.backlog_cleared_fy : +s.unfunded ? 'Not in this plan' : 'Nothing past life'}</b></div><div><span>Needed to keep pace</span><b>${money(s.needed_per_year)}</b> a year</div></div>
    ${rec(p.recommendation)}
    <div class="row"><button class="ghost sm" data-lines="${esc(p.id)}">See the ${num(s.items)} items</button>
      ${p.status !== 'Adopted' && C.has('technology.requisition.approve') ? `<button class="primary sm" data-adopt="${esc(p.id)}" data-v="${esc(p.recommendation?.verdict || '')}">Adopt plan</button>` : ''}
      ${p.status !== 'Archived' && C.has('technology.plan.manage') ? `<button class="ghost sm" data-archive="${esc(p.id)}">Archive</button>` : ''}</div></article>`;
}

async function planLines(id) {
  const lines = await sel('it_replacement_plan_lines', 'tag,name,category,site,due_fy,fy,cost,score,reason', q => q.eq('plan', id).order('fy', { nullsFirst: false }).order('score', { ascending: false }));
  const fys = [...new Set(lines.map(l => l.fy))];
  openDialog(`${id} · ${num(lines.length)} items`, `<div class="chips">${fys.map(f => `<button class="chip" data-fy="${f ?? 'none'}">${f ? 'FY' + f : 'Unfunded'} <span>${num(lines.filter(l => l.fy === f).length)}</span></button>`).join('')}</div><div id="pl"></div>`, d => {
    const draw = f => { d.querySelector('#pl').innerHTML = table(lines.filter(l => f === undefined || String(l.fy ?? 'none') === f).slice(0, 400), [
      { h: 'Item', html: l => `<b>${esc(l.tag)}</b> ${esc(l.name || '')}<div class="small muted">${esc(l.reason || '')}</div>` }, { h: 'Group', v: l => groupOf(l.category) },
      { h: 'Campus', v: l => campus(l.site) }, { h: 'Due', v: l => 'FY' + l.due_fy }, { h: 'Planned', html: l => l.fy ? 'FY' + l.fy : pill('Unfunded', 'bad') },
      { h: 'Cost', num: true, v: l => money(l.cost) }, { h: 'Priority', num: true, v: l => Math.round(l.score) }]);
      d.querySelectorAll('[data-fy]').forEach(b => b.classList.toggle('on', b.dataset.fy === f)); };
    d.querySelectorAll('[data-fy]').forEach(b => b.addEventListener('click', () => draw(b.dataset.fy)));
    draw(String(fys[0] ?? 'none'));
  });
}

async function replacementPage() {
  const C = await caps();
  const [f, plans] = await Promise.all([rpc('replacement_forecast', { p_years: 5 }), sel('it_replacement_plans', '*', q => q.neq('status', 'Archived').order('created_at', { ascending: false }))]);
  const due5 = f.years.reduce((a, y) => a + +y.cost, 0);
  const need = Math.ceil((+f.backlog.cost + due5) / 5 / 1000) * 1000;
  main().innerHTML = head('Replacement plan', 'What is past its life now, what comes due each year, and plans that fit it to a budget. Plans are scheduled by risk, so the equipment most likely to take a campus down is funded first.') +
    kpis([{ label: 'Backlog now', value: big(f.backlog.cost), sub: `${num(f.backlog.count)} items past their life`, tone: +f.backlog.count ? 'bad' : 'ok' },
      { label: 'Critical in the backlog', value: num(f.backlog.critical), sub: 'core network and power', tone: +f.backlog.critical ? 'bad' : 'ok' },
      { label: 'Comes due in 5 years', value: big(due5), sub: `FY${f.current_fy} to FY${f.current_fy + 4}` },
      { label: 'Yearly spend to catch up', value: big(need), sub: 'backlog plus 5 years, spread evenly' }]) +
    card('Spend by year', spendChart(f), '<span class="small muted">Replacement cost at today\'s prices</span>') +
    `<div class="cols">` + card('Where the backlog is', table(f.by_site.slice(0, 12), [{ h: 'Campus', v: s => campus(s.site) }, { h: 'Past life', num: true, v: s => num(s.backlog) },
        { h: 'Backlog', num: true, v: s => money(s.backlog_cost) }, { h: 'Due in 5 years', num: true, v: s => money(s.due_cost) }], { empty: 'Nothing past its life.' })) +
      card('Highest risk', table(f.top_risk, [{ h: 'Equipment', html: r => `<b>${esc(r.tag)}</b><div class="small muted">${esc(r.name)} · ${esc(campus(r.site))}</div>` },
        { h: 'Age', v: r => `${r.age} of ${r.life_years} yrs` }, { h: 'Cost', num: true, v: r => money(r.replacement_cost) },
        { h: 'Priority', num: true, html: r => priority(r.score) }])) + `</div>` +
    card('Plans', (C.has('technology.plan.manage') ? `<form class="filterbar" id="newplan">
        <label class="grow">Plan name<input name="n" required value="FY${f.current_fy} technology refresh"></label>
        <label>Yearly budget<input name="b" type="number" min="0" step="1000" required value="${need}"></label>
        <label>Years<select name="y">${[3, 4, 5, 6, 7].map(y => `<option ${y === 5 ? 'selected' : ''}>${y}</option>`).join('')}</select></label>
        <label>Order<select name="s"><option>Risk first</option><option>Oldest first</option></select></label>
        <button class="primary">Build plan</button></form>
        <p class="small muted">The plan schedules every item that is past its life or comes due within the plan, in priority order, into the first year with budget left. Whatever doesn't fit is shown as unfunded.</p>` : '') +
      (plans.length ? `<div class="planlist">${plans.map(p => planCard(p, C)).join('')}</div>` : '<div class="empty">No plans yet. Build one from a yearly budget.</div>'));
  $('#newplan')?.addEventListener('submit', async e => { e.preventDefault(); const v = Object.fromEntries(new FormData(e.target));
    const b = e.target.querySelector('button'), was = b.textContent; b.disabled = true; b.textContent = 'Building…';
    await act('create_replacement_plan', { p_name: v.n, p_annual_budget: +v.b, p_years: +v.y, p_strategy: v.s }, r => `${r.plan} built. Check the recommendation before adopting it.`);
    if (b.isConnected) { b.disabled = false; b.textContent = was; } });
  bind('[data-lines]', 'click', (e, b) => planLines(b.dataset.lines));
  bind('[data-archive]', 'click', (e, b) => act('archive_replacement_plan', { p_plan: b.dataset.archive }, 'Plan archived'));
  bind('[data-adopt]', 'click', (e, b) => b.dataset.v === 'Underfunded'
    ? formDialog(`Adopt ${b.dataset.adopt}`, [{ name: 'n', label: 'Why adopt it as funded?', type: 'textarea', full: true, required: true }], 'Adopt plan',
        x => act('adopt_replacement_plan', { p_plan: b.dataset.adopt, p_note: x.n }, 'Plan adopted. The previous plan was archived.'),
        'The recommendation is not to adopt this plan at this budget. Your reason is kept on record.')
    : act('adopt_replacement_plan', { p_plan: b.dataset.adopt, p_note: null }, 'Plan adopted. The previous plan was archived.'));
}

export default { Equipment: equipmentPage, Supplies: suppliesPage, 'Replacement plan': replacementPage };
