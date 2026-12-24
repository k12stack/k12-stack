// Information Technology Stack: tickets tied to time and supplies, devices, supplies that reorder themselves,
// purchasing in stages (Director, Finance, IT purchaser) with a recommendation at every decision, the team map and access.
import { main, esc, money, num, day, when, ago, sel, rpc, act, bind, pill, status, bar, table, kpis, head, card, tabs, peopleNames, formDialog, openDialog, formData, toast, $, rec, stackOn, share, problem } from '../ui.js';
import { unlessRefused } from '../parts.js';
import { track } from '../progress.js';
import { saveSheet } from '../sheet.js';
import { dueStatus, dueClass, dueWord, dueStyles } from '../due.js';
import { accessPanel } from './access.js';
import { linksPage, offerGuides, thread } from '../staff-help.js';
import invPages from './it-inventory.js';
import netPages from './it-network.js';
import cyberPages from './it-cyber.js';

const PRIORITIES = ['Low', 'Medium', 'High', 'Critical'];
const STATUSES = ['New', 'Assigned', 'In progress', 'Waiting on parts', 'Waiting on requester', 'Resolved', 'Closed'];
const CLOSED = ['Resolved', 'Closed'];
// How close an open ticket is to its due time (Thomas, Dec 22): red past due, yellow due within 24 hours, green with
// time to do it, on the row's left edge with the word. A resolved one, or one with no due time, is plain.
const tDue = t => CLOSED.includes(t.status) ? null : dueStatus(t.due_at);
const tDueRow = t => tDue(t) ? `class="${dueClass(tDue(t))}"` : '';
const prio = p => pill(p, p === 'Critical' ? 'bad' : p === 'High' ? 'warn' : '');
const campus = n => String(n || '').replace(' (demo)', '');
let ticketTab = 'Open', ticketCampus = '', lastNearby = null, opened = null;

// ---------- shared loading ----------
async function caps() {
  return new Set(await unlessRefused(rpc('my_capabilities', { p_app: 'technology' }), []));
}
async function itRecords() {
  const rows = await sel('records', 'id,kind,key,name,data', q => q.in('kind', ['location', 'device', 'item', 'vendor', 'account_code']));
  const by = Object.fromEntries(rows.map(r => [r.id, r]));
  by.$list = kind => rows.filter(r => r.kind === kind && (kind !== 'item' || r.data?.department === 'technology')).sort((a, b) => a.name.localeCompare(b.name));
  by.$name = id => by[id]?.name || '';
  by.$campuses = () => rows.filter(r => r.kind === 'location' && r.data?.lat && r.key !== 'IT-DEPOT' && r.key !== 'WH-MAIN').sort((a, b) => a.name.localeCompare(b.name));
  return by;
}
async function itStaff() {
  const [ra, P] = await Promise.all([sel('role_assignments', 'person_id,role', q => q.eq('department_id', 'technology')), peopleNames()]);
  return ra.map(r => ({ value: r.person_id, label: `${P[r.person_id] || ''} (${r.role})`, role: r.role }));
}
const parseReasons = r => (r && typeof r.reasons === 'string' ? { ...r, reasons: JSON.parse(r.reasons || '[]') } : r);
const steps = (labels, at) => `<ol class="steps">${labels.map((l, i) => `<li class="${i < at ? 'done' : i === at ? 'on' : ''}">${esc(l)}</li>`).join('')}</ol>`;

// ---------- new ticket ----------
async function newTicket(C) {
  const [R] = await Promise.all([itRecords()]);
  const cats = (await sel('settings', 'value', q => q.eq('key', 'it_categories')))[0]?.value || ['Device', 'Network', 'Account and access', 'Software', 'Classroom AV', 'Printing'];
  const staff = C.has('technology.ticket.assign') ? await itStaff() : [];
  formDialog('New ticket', [
    { name: 't', label: 'Problem', required: true, full: true, placeholder: 'Projector in Room 104 won\'t turn on' },
    { name: 'd', label: 'Details', type: 'textarea', full: true },
    { name: 'l', label: 'Campus', type: 'select', options: R.$campuses().map(l => ({ value: l.key, label: campus(l.name) })) },
    { name: 'room', label: 'Room or area' },
    { name: 'c', label: 'Category', type: 'select', options: cats }, { name: 'p', label: 'Priority', type: 'select', options: PRIORITIES, value: 'Medium' },
    { name: 'dev', label: 'Device (asset tag)', type: 'select', blank: '(none)', options: R.$list('device').map(d => ({ value: d.key, label: `${d.key} · ${d.name}` })) },
    ...(C.has('technology.ticket.create') ? [{ name: 'by', label: 'Requested by', placeholder: 'Leave blank if it\'s for you' }] : []),
    ...(staff.length ? [{ name: 'to', label: 'Assign to', type: 'select', blank: '(dispatch later)', options: staff }] : [])],
  'Open ticket', f => act('create_it_ticket', { p_title: f.t, p_detail: f.d || null, p_category: f.c, p_priority: f.p, p_location_key: f.l, p_room: f.room || null,
    p_device_key: f.dev || null, p_requester: f.by || null, p_channel: 'Web form', p_assign_to: f.to || null }, r => `${r.id} opened. The response time is set by priority.`),
  'Anyone can open a ticket for themselves. The response time comes from the priority (a district setting). Type a name or work email that is one person on staff, and they see the ticket too.');
  offerGuides('technology');
}

// ---------- ticket detail ----------
async function detail(id, C) {
  C = C || await caps();
  const [[t], [sla], [cost], supplies, time, R, P, inv, me, talk] = await Promise.all([
    sel('it_tickets', '*', q => q.eq('id', id)), sel('it_ticket_sla', '*', q => q.eq('ticket', id)), sel('it_ticket_costs', '*', q => q.eq('ticket', id)),
    sel('it_ticket_supplies', '*', q => q.eq('ticket', id).order('used_at')), sel('it_time_entries', '*', q => q.eq('ticket', id).order('started_at')),
    itRecords(), peopleNames(), sel('inventory', 'item,on_hand,reorder_point'), rpc('whoami'),
    rpc('it_ticket_card', { p_id: id }).catch(() => ({}))]);
  const myId = me.person?.id;
  const open = !CLOSED.includes(t.status);
  const running = time.find(e => !e.ended_at && e.person_id === myId);
  const [assignRec, deviceRec] = await Promise.all([
    open && !t.assigned_to && C.has('technology.ticket.assign') ? rpc('recommend_assignee', { p_ticket: id }).then(parseReasons).catch(() => null) : null,
    t.device ? rpc('recommend_device_action', { p_ticket: id }).then(parseReasons).catch(() => null) : null]);
  const staff = C.has('technology.ticket.assign') ? await itStaff() : [];
  const stock = Object.fromEntries(inv.map(i => [i.item, i]));
  const dev = R[t.device];
  openDialog(`${t.id} · ${t.title}`, `<div class="facts">
    <div><span>Status</span>${status(t.status)}</div><div><span>Priority</span>${prio(t.priority)}</div>
    <div><span>Response</span>${sla?.sla ? status(sla.sla) : ''} <small>${t.due_at ? when(t.due_at) : ''}</small></div>
    <div><span>Where</span>${esc(campus(R.$name(t.location)))}${t.room ? ' · ' + esc(t.room) : ''}</div>
    <div><span>Device</span>${dev ? `${esc(dev.key)} · ${esc(dev.data?.model || dev.name)}` : '—'}</div><div><span>Category</span>${esc(t.category)}</div>
    <div><span>Assigned</span>${esc(P[t.assigned_to] || 'Not dispatched')}</div><div><span>Requested</span>${esc(t.requester || '')} · ${ago(t.created_at)}</div>
    <div><span>Job cost</span><b>${money(+cost.labor_cost + +cost.supply_cost, true)}</b> <small>${num(cost.minutes)} min labor ${money(cost.labor_cost, true)} · supplies ${money(cost.supply_cost, true)}</small></div></div>
    ${t.detail ? `<p>${esc(t.detail)}</p>` : ''}${t.resolution ? `<p class="muted">Resolution: ${esc(t.resolution)}</p>` : t.note ? `<p class="muted">Latest note: ${esc(t.note)}</p>` : ''}
    ${assignRec ? rec(assignRec) + (assignRec.person ? `<div class="recact"><button class="primary sm" id="takeRec">Assign to ${esc(assignRec.verdict.replace('Assign to ', ''))}</button></div>` : '') : ''}
    ${deviceRec ? rec(deviceRec, 'Device') : ''}
    ${open ? `<h3>Update</h3><form class="grid2" id="upd">
      ${C.has('technology.ticket.work') || C.has('technology.ticket.close') ? `<label>Status<select name="s">${STATUSES.filter(x => x !== 'Closed' && (C.has('technology.ticket.close') || !CLOSED.includes(x))).map(x => `<option ${x === t.status ? 'selected' : ''}>${x}</option>`).join('')}</select></label>` : ''}
      ${C.has('technology.ticket.assign') ? `<label>Priority<select name="p">${PRIORITIES.map(x => `<option ${x === t.priority ? 'selected' : ''}>${x}</option>`).join('')}</select></label>
        <label>Assign to<select name="a"><option value="">(no change)</option>${staff.map(o => `<option value="${o.value}">${esc(o.label)}</option>`).join('')}</select></label>`
        : C.has('technology.ticket.work') && t.assigned_to !== myId ? `<label>Assign<select name="a"><option value="">(no change)</option><option value="${myId}">Take it myself</option></select></label>` : ''}
      <label class="full">Note<input name="n" placeholder="What you found or did. Required to resolve."></label>
      <div class="full formactions"><button class="primary">Save update</button></div></form>` : ''}
    <h3>Replies</h3>${thread(talk.replies)}
    ${talk.may_reply ? `<form class="grid2" id="rep"><label class="full">Reply to ${esc(t.requester || 'the person who sent it')}<textarea name="b" rows="2" maxlength="4000" required></textarea></label>
      <div class="full formactions">${open && !talk.sent_by_me ? '<button type="button" class="ghost" id="askwait">Send and wait for their answer</button>' : ''}<button class="ghost">Send reply</button></div></form>`
      : open && !t.requester_person ? '<p class="small muted">Nobody on staff is on record as sending this ticket, so replies are off. Notes stay with IT.</p>' : ''}
    <h3>Time</h3>${table(time, [{ h: 'Who', v: e => P[e.person_id] || '' }, { h: 'Started', v: e => when(e.started_at) },
      { h: 'Minutes', num: true, html: e => e.ended_at ? num(e.minutes) : pill('Running', 'warn') }, { h: 'Cost', num: true, v: e => e.minutes ? money(e.minutes / 60 * (e.rate || 32), true) : '' }, { h: 'Note', k: 'note' }],
      { empty: 'No time logged yet.' })}
    ${open && C.has('technology.ticket.work') ? `<div class="row">${running ? `<button class="primary" id="stop">Stop timer</button>` : `<button class="ghost" id="start">Start timer</button>`}
      <form class="row" id="logt"><label>Or log minutes<input name="m" type="number" min="1" max="720" style="min-width:90px" required></label><label>Note<input name="n"></label><button class="ghost">Log time</button></form></div>` : ''}
    <h3>Supplies used</h3>${table(supplies, [{ h: 'Supply', v: s => R.$name(s.item) }, { h: 'Qty', k: 'qty', num: true }, { h: 'Cost', num: true, v: s => money(s.qty * s.unit_cost, true) },
      { h: 'By', v: s => P[s.used_by] || '' }, { h: 'When', v: s => when(s.used_at) }], { empty: 'No supplies used yet.' })}
    ${open && C.has('technology.supply.use') ? `<form class="row" id="sup"><label>Use a supply<select name="i">${R.$list('item').map(i => `<option value="${esc(i.key)}">${esc(i.name)} (${num(stock[i.id]?.on_hand ?? 0)} on hand)</option>`).join('')}</select></label>
      <label>Qty<input name="q" type="number" value="1" min="1" style="min-width:70px"></label><button class="ghost">Take from stock</button></form>
      <p class="small muted">Taking a supply updates stock and the job cost. If stock falls to its reorder point, a restock request goes to the IT Director with a recommendation.</p>` : ''}`, d => {
    const again = () => detail(id, C);
    d.querySelector('#takeRec')?.addEventListener('click', async () => { if (await act('update_it_ticket', { p_id: id, p_assign_to: assignRec.person }, 'Assigned')) again(); });
    d.querySelector('#upd')?.addEventListener('submit', async e => { e.preventDefault(); const f = formData(e.target);
      const r = await act('update_it_ticket', { p_id: id, p_status: f.s && f.s !== t.status ? f.s : null, p_priority: f.p && f.p !== t.priority ? f.p : null,
        p_assign_to: f.a || null, p_note: f.n || null }, 'Ticket updated'); if (r) again(); });
    const reply = async then => { const f = d.querySelector('#rep'); if (f.reportValidity() && await act('reply_it_ticket', { p_id: id, p_body: formData(f).b, p_then: then }, 'Sent. They are told.')) again(); };
    d.querySelector('#rep')?.addEventListener('submit', e => { e.preventDefault(); reply(null); }); d.querySelector('#askwait')?.addEventListener('click', () => reply('Wait'));
    d.querySelector('#start')?.addEventListener('click', async () => { if (await act('start_it_timer', { p_ticket: id }, 'Timer started')) again(); });
    d.querySelector('#stop')?.addEventListener('click', async () => { if (await act('stop_it_timer', { p_ticket: id, p_note: null }, r => `Logged ${r.minutes} minutes`)) again(); });
    d.querySelector('#logt')?.addEventListener('submit', async e => { e.preventDefault(); const f = formData(e.target);
      if (await act('log_it_time', { p_ticket: id, p_minutes: +f.m, p_note: f.n || null }, 'Time logged')) again(); });
    d.querySelector('#sup')?.addEventListener('submit', async e => { e.preventDefault(); const f = formData(e.target);
      const r = await act('use_it_supply', { p_ticket: id, p_item_key: f.i, p_qty: +f.q },
        r => r.requisition ? `Stock is low (${num(r.on_hand)} left). ${r.requisition} went to the IT Director with a recommendation.` : `Taken from stock. ${num(r.on_hand)} left.`);
      if (r) again(); });
  });
}

// ---------- purchasing ----------
async function purchasingData() {
  const [reqs, pos, lines, R, P] = await Promise.all([
    sel('requisitions', '*', q => q.eq('department', 'technology').order('created_at', { ascending: false })),
    sel('purchase_orders', '*', q => q.eq('department', 'technology')), sel('requisition_lines', '*'), itRecords(), peopleNames()]);
  const PO = Object.fromEntries(pos.map(p => [p.requisition, p]));
  const L = Object.fromEntries(lines.map(l => [l.requisition, l]));
  const stage = q => { const p = PO[q.id];
    if (q.status === 'Awaiting department approval') return 'department';
    if (q.status === 'Returned') return 'returned';
    if (!p) return /Stopped|Held/.test(q.status) ? 'stopped' : 'finance';
    if (p.status === 'Received' || p.status === 'Closed') return 'received';
    return p.ordered_at ? 'ordered' : 'order'; };
  return { reqs, PO, L, R, P, stage };
}
const STEP_LABELS = ['Requested', 'IT Director', 'Finance', 'Ordered', 'Received'];
const STEP_AT = { department: 1, finance: 2, stopped: 2, order: 3, ordered: 4, received: 5, returned: 1 };

const STEP_OUT = ['Requested', 'IT Director', 'Sent out', 'Ordered', 'Received'];   // Business and Finance off: your own purchasing office orders (0522)
function reqCard(q, D, recObj, actions) {
  const p = D.PO[q.id], l = D.L[q.id];
  return `<article class="reqcard">
    <div class="reqtop"><div><div class="small muted">${esc(q.id)}${p ? ' · ' + esc(p.id) : ''} · ${ago(q.created_at)}</div><h3>${esc(q.title)}</h3>
      <div class="small muted">${[D.R.$name(q.vendor), D.R.$name(q.account)].filter(Boolean).map(esc).join(' · ')}${l && !q.lined ? ` · ${num(l.qty)} at ${money(l.unit_cost, true)}` : ''}</div></div>
      <div class="reqamt">${money(q.amount, true)}</div></div>
    ${track({ steps: q.outside ? STEP_OUT : STEP_LABELS, at: q.outside && D.stage(q) === 'order' ? 2 : STEP_AT[D.stage(q)] ?? 0, state: D.stage(q) === 'stopped' ? 'stopped' : 'open' }, `${q.title}: where it stands`)}
    <p class="small">${esc(q.note || '')}${q.requested_by ? ` <span class="muted">Requested by ${esc(D.P[q.requested_by] || '')}.</span>` : ''}${p?.order_confirmation ? ` <span class="muted">${q.outside ? 'Order number' : 'Vendor confirmation'} ${esc(p.order_confirmation)}.</span>` : ''}</p>
    ${recObj ? rec(recObj) : ''}${actions || ''}</article>`;
}

// ---------- location map (no map service: campuses and people placed by latitude and longitude) ----------
function teamMap(campuses, people) {
  const pts = [...campuses, ...people.filter(p => p.lat)];
  if (!pts.length) return '<div class="empty">No map points.</div>';
  const lats = pts.map(p => +p.lat), lngs = pts.map(p => +p.lng);
  const pad = 0.006, minLat = Math.min(...lats) - pad, maxLat = Math.max(...lats) + pad, minLng = Math.min(...lngs) - pad, maxLng = Math.max(...lngs) + pad;
  const W = 640, H = 380, x = lng => ((lng - minLng) / (maxLng - minLng)) * (W - 40) + 20, y = lat => (1 - (lat - minLat) / (maxLat - minLat)) * (H - 40) + 20;
  const initials = n => n.replace('Demo ', '').split(' ').map(w => w[0]).join('').slice(0, 2);
  const right = c => x(c.lng) > W * 0.62, lx = c => right(c) ? x(c.lng) - 11 : x(c.lng) + 11, py = p => Math.max(16, y(p.lat) - 20);
  const placed = [], ly = c => { let yy = y(c.lat) + 4; while (placed.some(q => Math.abs(q.y - yy) < 14 && Math.abs(q.x - lx(c)) < 150)) yy += 14; placed.push({ x: lx(c), y: yy }); return yy; };
  return `<svg class="teammap" viewBox="0 0 ${W} ${H}" role="img" aria-label="Map of campuses and team members sharing their location">
    <rect x="0" y="0" width="${W}" height="${H}" rx="10" class="mapbg"/>
    ${campuses.map(c => `<g class="mapcampus"><rect x="${x(c.lng) - 7}" y="${y(c.lat) - 7}" width="14" height="14" rx="3"/>
      <text x="${lx(c)}" y="${ly(c)}" text-anchor="${right(c) ? 'end' : 'start'}">${esc(campus(c.name))}${c.open ? ` · ${c.open} open` : ''}</text></g>`).join('')}
    ${people.filter(p => p.lat).map(p => `<g class="mapperson"><circle cx="${x(p.lng)}" cy="${py(p)}" r="13"/><text x="${x(p.lng)}" y="${py(p) + 4}" text-anchor="middle">${esc(initials(p.name))}</text></g>`).join('')}
  </svg>`;
}

// ---------- location sharing for the signed-in person ----------
async function sendDeviceLocation() {
  if (!navigator.geolocation) return toast('This browser can\'t share a location.', 'bad');
  navigator.geolocation.getCurrentPosition(async pos => {
    try { lastNearby = await rpc('report_location', { p_lat: pos.coords.latitude, p_lng: pos.coords.longitude, p_accuracy: Math.round(pos.coords.accuracy), p_source: 'device' });
      announceNearby(); await pages['My work'](); }
    catch (e) { toast(e.message, 'bad'); }
  }, err => toast(err.code === 1 ? 'Location permission was denied in the browser.' : 'Couldn\'t get a location.', 'bad'), { enableHighAccuracy: true, timeout: 15000 });
}
function announceNearby() {
  const n = (lastNearby?.nearby || []).filter(x => !x.assigned_to).length;
  if (n) toast(`${n} open ticket${n === 1 ? '' : 's'} within ${lastNearby.nearby.length ? Math.max(...lastNearby.nearby.map(x => +x.miles)).toFixed(1) : 0} miles. See My work.`, 'ok');
}

const pages = {
  async Overview() {
    const [C, tickets, sla, inv, D, R] = await Promise.all([caps(), sel('it_tickets', 'id,title,priority,status,location,assigned_to,created_at,category'),
      sel('it_ticket_sla', 'ticket,sla'), sel('inventory', 'item,on_hand,reorder_point'), purchasingData(), itRecords()]);
    const S = Object.fromEntries(sla.map(s => [s.ticket, s.sla]));
    const open = tickets.filter(t => !CLOSED.includes(t.status));
    const items = new Set(R.$list('item').map(i => i.id));
    const low = inv.filter(i => items.has(i.item) && +i.on_hand <= +i.reorder_point);
    const waiting = D.reqs.filter(q => D.stage(q) === 'department');
    const byCampus = R.$campuses().map(c => ({ c: campus(c.name), n: open.filter(t => t.location === c.id).length })).filter(x => x.n).sort((a, b) => b.n - a.n);
    main().innerHTML = head('Technology overview', 'Open tickets, response times, supplies and purchases waiting on a decision. Every decision comes with a recommendation; click the ⓘ to see why.',
      '<button class="primary" id="new">New ticket</button>') +
      kpis([{ label: 'Open tickets', value: open.length, sub: `${open.filter(t => !t.assigned_to).length} not dispatched` },
        { label: 'Critical and high', value: open.filter(t => /Critical|High/.test(t.priority)).length, tone: 'warn' },
        { label: 'Past response time', value: open.filter(t => S[t.id] === 'Breached').length, tone: 'bad', sub: `${open.filter(t => S[t.id] === 'At risk').length} at risk` },
        { label: 'Purchases waiting on IT', value: waiting.length, tone: waiting.length ? 'warn' : 'ok', sub: 'Director approval' },
        { label: 'Supplies at reorder point', value: low.length, tone: low.length ? 'warn' : 'ok' },
        { label: 'Resolved', value: tickets.filter(t => CLOSED.includes(t.status)).length, tone: 'ok' }]) +
      `<div class="cols">` + card('Most urgent', table(open.filter(t => S[t.id] === 'Breached' || t.priority === 'Critical' || t.priority === 'High').slice(0, 8), [
        { h: 'Ticket', html: t => `<a href="#" data-t="${t.id}"><b>${esc(t.id)}</b> ${esc(t.title)}</a>` }, { h: 'Campus', v: t => campus(R.$name(t.location)) },
        { h: '', html: t => prio(t.priority) + ' ' + status(S[t.id] || '') }], { empty: 'Nothing urgent.' })) +
      card('Open by campus', table(byCampus, [{ h: 'Campus', k: 'c' }, { h: 'Open', k: 'n', num: true }, { h: 'Share', html: x => share(x.n, open.length, 101) }])) + `</div>` +
      card('Purchases in progress', D.reqs.filter(q => !['received', 'returned'].includes(D.stage(q))).length
        ? table(D.reqs.filter(q => !['received', 'returned'].includes(D.stage(q))), [{ h: 'Request', html: q => `<b>${esc(q.id)}</b> ${esc(q.title)}` },
          { h: 'Amount', num: true, v: q => money(q.amount, true) }, { h: 'Where it is', html: q => steps(STEP_LABELS, STEP_AT[D.stage(q)] ?? 0) }])
        : '<div class="empty">No purchases in progress.</div>', '<a class="small" href="#/technology/purchasing">Open Purchasing</a>');
    bind('#new', 'click', () => newTicket(C));
    bind('[data-t]', 'click', (e, a) => detail(a.dataset.t, C));
  },

  async Tickets() {
    const [C, tickets, sla, R, P, me] = await Promise.all([caps(), sel('it_tickets', '*', q => q.order('created_at', { ascending: false }).limit(500)),
      sel('it_ticket_sla', 'ticket,sla'), itRecords(), peopleNames(), rpc('whoami')]);
    const S = Object.fromEntries(sla.map(s => [s.ticket, s.sla]));
    const T = ['Open', 'Not dispatched', 'Past response time', 'Mine', 'Resolved', 'All'];
    const shown = tickets.filter(t => (!ticketCampus || t.location === ticketCampus) && (ticketTab === 'All' ? true : ticketTab === 'Open' ? !CLOSED.includes(t.status)
      : ticketTab === 'Not dispatched' ? !t.assigned_to && !CLOSED.includes(t.status) : ticketTab === 'Past response time' ? S[t.id] === 'Breached'
      : ticketTab === 'Mine' ? t.assigned_to === me.person?.id && !CLOSED.includes(t.status) : CLOSED.includes(t.status)));
    dueStyles();
    main().innerHTML = head('Tickets', 'Click a ticket to dispatch it, log time, use supplies or resolve it.', '<button class="primary" id="new">New ticket</button>') +
      `<div class="toolbar">${tabs(T, ticketTab)}<label class="inline">Campus <select id="campus"><option value="">All campuses</option>${R.$campuses().map(l => `<option value="${l.id}" ${l.id === ticketCampus ? 'selected' : ''}>${esc(campus(l.name))}</option>`).join('')}</select></label></div>` +
      table(shown, [{ h: 'Id', html: t => `<a href="#" data-t="${t.id}"><b>${esc(t.id)}</b></a>` },
        { h: 'Problem', html: t => `<a href="#" data-t="${t.id}">${esc(t.title)}</a><div class="small muted">${esc(t.category)}${t.device ? ' · ' + esc(R[t.device]?.key || '') : ''}</div>${dueWord(tDue(t))}` },
        { h: 'Where', html: t => `${esc(campus(R.$name(t.location)))}<div class="small muted">${esc(t.room || '')}</div>` }, { h: 'Priority', html: t => prio(t.priority) },
        { h: 'Status', html: t => status(t.status) }, { h: 'Assigned', v: t => P[t.assigned_to] || '' }, { h: 'Opened', v: t => ago(t.created_at) },
        { h: 'Response', html: t => S[t.id] ? status(S[t.id]) : '' }], { empty: 'No tickets match.', rowAttr: tDueRow });
    bind('.tabs button', 'click', (e, b) => { ticketTab = b.dataset.tab; pages.Tickets(); });
    bind('#campus', 'change', (e, s) => { ticketCampus = s.value; pages.Tickets(); });
    bind('[data-t]', 'click', (e, a) => detail(a.dataset.t, C));
    bind('#new', 'click', () => newTicket(C));
  },

  async 'My work'() {
    const [C, me, R, loc, time] = await Promise.all([caps(), rpc('whoami'), itRecords(), sel('staff_locations', '*'), sel('it_time_entries', 'ticket,started_at,ended_at,person_id', q => q.is('ended_at', null))]);
    const myId = me.person?.id;
    const tickets = (await sel('it_tickets', '*', q => q.eq('assigned_to', myId).order('due_at'))).filter(t => !CLOSED.includes(t.status));
    const s = loc[0];
    const sharing = s?.sharing && new Date(s.sharing_until) > new Date();
    const demo = ['demo', 'sandbox'].includes(me.org?.kind);
    const running = time.find(e => e.person_id === myId);
    dueStyles();
    main().innerHTML = head('My work', 'Your tickets, your timer and, if you choose, your location so the system can point out other open tickets nearby.') +
      (running ? `<div class="notice ok">Timer running on <a href="#" data-t="${running.ticket}"><b>${esc(running.ticket)}</b></a> since ${when(running.started_at)}.</div>` : '') +
      `<div class="cols">` + card('Location sharing', `
        <p>${sharing ? `${pill('Sharing', 'ok')} until ${when(s.sharing_until)}. ${s.updated_at && s.lat ? `Last sent ${ago(s.updated_at)}${s.source === 'simulated' ? ' (simulated)' : ''}.` : 'No location sent yet.'}`
          : `${pill('Off')} Your location isn't shared.`}</p>
        <p class="small muted">Off unless you turn it on. It turns itself off after the hours you choose. Only your current point is kept, never a history, and only your supervisors with "See where the team is" can see it.</p>
        ${sharing ? `<div class="row"><button class="primary" id="sendloc">Send my location now</button><button class="ghost" id="stopshare">Stop sharing</button></div>
          ${demo ? `<form class="row" id="sim"><label>Demo: I'm at<select name="c">${R.$campuses().map(c => `<option value="${esc(c.key)}">${esc(campus(c.name))}</option>`).join('')}</select></label><button class="ghost">Use this campus</button></form>` : ''}`
          : `<form class="row" id="share"><label>Share for<select name="h"><option value="4">4 hours</option><option value="8" selected>8 hours (a shift)</option><option value="12">12 hours</option></select></label><button class="primary">Turn on sharing</button></form>`}`) +
      card('Open tickets nearby', lastNearby ? (lastNearby.nearby?.length ? `<p class="small muted">Near ${esc(campus(lastNearby.nearest_campus))}. Unassigned tickets and yours within the district's radius.</p>` +
          table(lastNearby.nearby, [{ h: 'Ticket', html: n => `<a href="#" data-t="${n.id}"><b>${esc(n.id)}</b> ${esc(n.title)}</a>` }, { h: 'Where', v: n => `${campus(n.campus)}${n.room ? ' · ' + n.room : ''}` },
            { h: 'Miles', num: true, k: 'miles' }, { h: '', html: n => n.assigned_to ? pill('Yours', 'ok') : C.has('technology.ticket.work') ? `<button class="ghost sm" data-take="${n.id}">Take it</button>` : prio(n.priority) }])
          : '<div class="empty">No other open tickets nearby.</div>')
        : `<div class="empty">${sharing ? 'Send your location to see open tickets nearby.' : 'Turn on location sharing to see open tickets near you.'}</div>`) + `</div>` +
      card('Assigned to me', table(tickets, [{ h: 'Ticket', html: t => `<a href="#" data-t="${t.id}"><b>${esc(t.id)}</b> ${esc(t.title)}</a>` },
        { h: 'Where', v: t => `${campus(R.$name(t.location))}${t.room ? ' · ' + t.room : ''}` }, { h: 'Priority', html: t => prio(t.priority) }, { h: 'Status', html: t => status(t.status) },
        { h: 'Due', html: t => `${esc(when(t.due_at))}${dueWord(tDue(t))}` }, { h: '', html: t => C.has('technology.ticket.work') ? (running?.ticket === t.id ? `<button class="primary sm" data-stop="${t.id}">Stop timer</button>` : `<button class="ghost sm" data-start="${t.id}">Start timer</button>`) : '' }],
        { empty: 'Nothing assigned to you.', rowAttr: tDueRow }));
    bind('[data-t]', 'click', (e, a) => detail(a.dataset.t, C));
    const want = new URLSearchParams(location.hash.split('?')[1] || '').get('t');   // from a notice (0358)
    if (want && want !== opened) { opened = want; detail(want, C).catch(e => toast(e.message, 'bad')); }
    bind('#share', 'submit', async (e, f) => { if (await act('set_location_sharing', { p_on: true, p_hours: +formData(f).h }, 'Location sharing is on')) { if (!demo) sendDeviceLocation(); } });
    bind('#stopshare', 'click', async () => { lastNearby = null; await act('set_location_sharing', { p_on: false, p_hours: null }, 'Location sharing is off. Your point was deleted.'); });
    bind('#sendloc', 'click', () => sendDeviceLocation());
    bind('#sim', 'submit', async (e, f) => { try { lastNearby = await rpc('simulate_location_at', { p_campus_key: formData(f).c }); announceNearby(); await pages['My work'](); } catch (err) { toast(err.message, 'bad'); } });
    bind('[data-take]', 'click', async (e, b) => { if (await act('update_it_ticket', { p_id: b.dataset.take, p_assign_to: myId }, `${b.dataset.take} is yours`)) {
      if (lastNearby) lastNearby.nearby = lastNearby.nearby.map(n => n.id === b.dataset.take ? { ...n, assigned_to: myId } : n); await pages['My work'](); } });
    bind('[data-start]', 'click', (e, b) => act('start_it_timer', { p_ticket: b.dataset.start }, 'Timer started'));
    bind('[data-stop]', 'click', (e, b) => act('stop_it_timer', { p_ticket: b.dataset.stop, p_note: null }, r => `Logged ${r.minutes} minutes`));
  },

  async Devices() {
    const [C, R, tickets, costs] = await Promise.all([caps(), itRecords(), sel('it_tickets', 'id,device,status,created_at'), sel('it_ticket_costs', '*')]);
    const cost = Object.fromEntries(costs.map(c => [c.ticket, +c.labor_cost + +c.supply_cost]));
    const rows = R.$list('device').map(d => { const mine = tickets.filter(t => t.device === d.id); const age = d.data?.purchased ? (Date.now() - new Date(d.data.purchased)) / 31557600000 : null;
      return { ...d, age, open: mine.filter(t => !CLOSED.includes(t.status)).length, spent: mine.reduce((a, t) => a + (cost[t.id] || 0), 0), n: mine.length }; });
    const camp = Object.fromEntries(R.$list('location').map(l => [l.key, campus(l.name)]));
    main().innerHTML = head('Devices', 'Every device with its age against expected life, warranty, open tickets and what it has cost to repair. A ticket on a device recommends repair or replace.',
      C.has('technology.device.manage') ? '<button class="primary" id="add">Add device</button>' : '') +
      kpis([{ label: 'Devices', value: rows.length }, { label: 'Past expected life', value: rows.filter(r => r.age >= (r.data?.life_years || 4)).length, tone: 'warn' },
        { label: 'Under warranty', value: rows.filter(r => r.data?.warranty_ends && new Date(r.data.warranty_ends) >= new Date()).length, tone: 'ok' },
        { label: 'With open tickets', value: rows.filter(r => r.open).length, tone: 'warn' }, { label: 'Repair cost to date', value: money(rows.reduce((a, r) => a + r.spent, 0)) }]) +
      table(rows, [{ h: 'Device', html: d => `<b>${esc(d.key)}</b> ${esc(d.name)}<div class="small muted">${esc(d.data?.model || '')} · ${esc(d.data?.serial || '')}</div>` },
        { h: 'Campus', v: d => camp[d.data?.location] || '' }, { h: 'Assigned', v: d => d.data?.assigned || '' }, { h: 'Category', v: d => d.data?.category || '' },
        { h: 'Age', html: d => d.age == null ? '' : `${bar(d.age, d.data?.life_years || 4, 100, 'Past its expected life')}<span class="small">${d.age.toFixed(1)} of ${d.data?.life_years || 4} yrs</span>` },
        { h: 'Warranty', html: d => d.data?.warranty_ends ? (new Date(d.data.warranty_ends) >= new Date() ? pill('Until ' + day(d.data.warranty_ends), 'ok') : pill('Expired', '')) : '' },
        { h: 'Tickets', num: true, v: d => d.open ? `${d.open} open / ${d.n}` : d.n }, { h: 'Repairs', num: true, v: d => money(d.spent) },
        { h: 'Replace at', num: true, v: d => money(d.data?.replacement_cost) }]);
    bind('#add', 'click', () => formDialog('Add a device', [
      { name: 'k', label: 'Asset tag', required: true }, { name: 'n', label: 'Name', required: true },
      { name: 'c', label: 'Category', type: 'select', options: ['Chromebook', 'Laptop', 'Desktop', 'Tablet', 'Classroom AV', 'Network', 'Printing', 'Phone'] },
      { name: 'l', label: 'Campus', type: 'select', options: R.$campuses().map(l => ({ value: l.key, label: campus(l.name) })) },
      { name: 'm', label: 'Model' }, { name: 's', label: 'Serial' }, { name: 'a', label: 'Assigned to', placeholder: 'Room, cart or person' },
      { name: 'p', label: 'Purchased', type: 'date' }, { name: 'w', label: 'Warranty ends', type: 'date' }, { name: 'cost', label: 'Cost', type: 'number' },
      { name: 'rep', label: 'Replacement cost', type: 'number' }, { name: 'life', label: 'Expected life (years)', type: 'number', value: '4' }],
    'Save device', f => act('save_device', { p_key: f.k, p_name: f.n, p_category: f.c, p_location_key: f.l, p_model: f.m || null, p_serial: f.s || null, p_assigned: f.a || null,
      p_purchased: f.p || null, p_warranty_ends: f.w || null, p_cost: f.cost ? +f.cost : null, p_replacement_cost: f.rep ? +f.rep : null, p_life_years: f.life ? +f.life : 4, p_status: 'In service' }, 'Device saved')));
  },

  async Supplies() {
    const [C, R, inv, used, D, P] = await Promise.all([caps(), itRecords(), sel('inventory', '*'), sel('it_ticket_supplies', '*', q => q.order('used_at', { ascending: false }).limit(40)), purchasingData(), peopleNames()]);
    const stock = Object.fromEntries(inv.map(i => [i.item, i]));
    const onOrder = item => D.reqs.find(q => D.L[q.id]?.item === item && !['received', 'returned', 'stopped'].includes(D.stage(q)));
    const rows = R.$list('item').map(i => ({ ...i, s: stock[i.id] || {}, order: onOrder(i.id) }));
    main().innerHTML = head('Supplies', 'Stock in the technology depot. Using a supply on a ticket takes it out of stock. At the reorder point, a restock request is drafted for the IT Director automatically, with a recommendation.') +
      kpis([{ label: 'Supplies', value: rows.length }, { label: 'At reorder point', value: rows.filter(r => +r.s.on_hand <= +r.s.reorder_point).length, tone: 'warn' },
        { label: 'On order', value: rows.filter(r => r.order).length }, { label: 'Stock value', value: money(rows.reduce((a, r) => a + (+r.s.on_hand || 0) * (+r.s.unit_cost || 0), 0)) }]) +
      card('Stock', table(rows, [{ h: 'Supply', html: r => `<b>${esc(r.name)}</b><div class="small muted">${esc(r.key)} · ${esc(R.$name(R.$list('vendor').find(v => v.key === r.data?.vendor)?.id) || r.data?.vendor || '')}</div>` },
        { h: 'On hand', num: true, v: r => num(r.s.on_hand) }, { h: 'Reorder at', num: true, v: r => num(r.s.reorder_point) }, { h: 'Order qty', num: true, v: r => num(r.s.reorder_qty) },
        { h: 'Unit cost', num: true, v: r => money(r.s.unit_cost, true) },
        { h: '', html: r => r.order ? pill(`On order · ${r.order.id}`, 'warn') : +r.s.on_hand <= +r.s.reorder_point ? pill('Reorder', 'bad') : pill('OK', 'ok') },
        ...(C.has('technology.inventory.adjust') ? [{ h: '', html: r => `<button class="ghost sm" data-adj="${esc(r.key)}">Adjust</button>` }] : [])])) +
      card('Recently used', table(used, [{ h: 'Ticket', html: u => `<b>${esc(u.ticket)}</b>` }, { h: 'Supply', v: u => R.$name(u.item) }, { h: 'Qty', k: 'qty', num: true },
        { h: 'Cost', num: true, v: u => money(u.qty * u.unit_cost, true) }, { h: 'By', v: u => P[u.used_by] || '' }, { h: 'When', v: u => when(u.used_at) }], { empty: 'Nothing used yet.' }));
    bind('[data-adj]', 'click', (e, b) => { const r = rows.find(x => x.key === b.dataset.adj);
      formDialog(`Adjust ${r.name}`, [{ name: 'oh', label: 'On hand (count)', type: 'number', value: r.s.on_hand }, { name: 'rp', label: 'Reorder at', type: 'number', value: r.s.reorder_point },
        { name: 'rq', label: 'Order quantity', type: 'number', value: r.s.reorder_qty }], 'Save',
      f => act('adjust_it_stock', { p_item_key: r.key, p_on_hand: +f.oh, p_reorder_point: +f.rp, p_reorder_qty: +f.rq }, 'Stock updated'),
      'Use this after a physical count. Every change is recorded.'); });
  },

  async Purchasing() {
    const [C, D, me] = await Promise.all([caps(), purchasingData(), rpc('whoami')]);
    const finance = (me.roles || []).some(r => r.department === 'purchasing' && ['Manager', 'Assistant Director', 'Director'].includes(r.base)) || (me.chief_of || []).includes('cfo');
    const by = s => D.reqs.filter(q => D.stage(q) === s);
    const out = !stackOn('business_office');
    const mayPlace = q => C.has('technology.purchase.place') || (q.outside && (C.has('technology.requisition.submit') || C.has('technology.requisition.approve')));
    const wantRec = [...(C.has('technology.requisition.approve') ? by('department') : []), ...(finance ? by('finance') : []),
      ...by('order').filter(q => mayPlace(q))];
    const recs = Object.fromEntries(await Promise.all(wantRec.map(async q => [q.id, await rpc('recommend_requisition', { p_req: q.id }).catch(() => null)])));
    const section = (title, list, lead, actions, empty) => card(title, list.length ? `<p class="small muted">${lead}</p><div class="reqlist">${list.map(q => reqCard(q, D, recs[q.id], actions(q))).join('')}</div>`
      : `<div class="empty">${empty}</div>`);
    main().innerHTML = head('Purchasing', out ? 'Each request goes to the IT Director, then to your own purchasing office. K12 Stack does not check your budget or procurement law here, because Business and Finance is not on. Write the order number down when they place it, and receive it when it arrives: the stock goes up by itself.'
      : 'Supplies reorder themselves. Each request goes to the IT Director, then Finance, then whoever has IT purchasing rights. At every step the system checks the rules first and recommends a decision; click the ⓘ to see its reasons.', out && by('order').length ? '<button class="ghost" id="sendout">Download what to order</button>' : '') +
      section('Waiting for the IT Director', by('department'), `The Director approves the department's purchases. ${out ? 'Quantity against recent use' : 'Budget, spending pace, quantity against recent use'} and duplicates are checked first.`,
        q => C.has('technology.requisition.approve') ? `<form class="row reqact" data-dept="${q.id}"><label class="grow">Note<input name="n" placeholder="Required if you go against the recommendation"></label>
          <button class="ghost" data-ret="${q.id}" type="button">Return</button><button class="primary">Approve</button></form>` : '<p class="small muted">Waiting for the IT Director.</p>',
        'Nothing waiting for the IT Director.') +
      (out && !by('finance').length ? '' : section('With Finance', by('finance'), 'Purchasing checks the contract, the competitive threshold (TEC 44.031), the budget and the vendor\'s paperwork, then issues the purchase order.',
        q => finance ? `<div class="row reqact"><button class="primary" data-fin="${q.id}">Approve and issue the purchase order</button></div>` : '<p class="small muted">Waiting for Purchasing in the Business Office.</p>',
        'Nothing with Finance.')) +
      section(out ? 'Send out for ordering' : 'Ready to order', by('order'), out ? 'Approved by the department. Send it to your purchasing office, then write their order number here.' : 'The purchase order is approved and the money is set aside. Whoever has IT purchasing rights places the order.',
        q => mayPlace(q) ? `<form class="row reqact" data-place="${D.PO[q.id].id}"><label class="grow">${q.outside ? 'Their order number' : 'Vendor confirmation number'}<input name="c" required placeholder="${q.outside ? 'From your purchasing office' : 'From the vendor\'s order confirmation'}"></label>
          <button class="primary">Mark as ordered</button></form>` : '<p class="small muted">Waiting for someone with IT purchasing rights.</p>', 'Nothing to order.') +
      section('On order', by('ordered'), `Receive an order when it arrives. Stock restocks automatically${out ? '.' : ' and Accounts Payable can match the invoice.'}`,
        q => C.has('technology.purchase.receive') ? `<div class="row reqact"><button class="primary" data-recv="${D.PO[q.id].id}">Receive</button></div>` : '', 'Nothing on order.') +
      card('Finished and stopped', table(D.reqs.filter(q => ['received', 'returned', 'stopped'].includes(D.stage(q))), [{ h: 'Request', html: q => `<b>${esc(q.id)}</b> ${esc(q.title)}` },
        { h: 'Amount', num: true, v: q => money(q.amount, true) }, { h: 'Result', html: q => status(D.stage(q) === 'received' ? 'Received' : q.status) }, { h: 'Note', k: 'note' }], { empty: 'Nothing yet.' }));
    bind('[data-dept]', 'submit', (e, f) => act('approve_department_requisition', { p_req: f.dataset.dept, p_note: formData(f).n || null },
      r => r.outside ? 'Approved. Send it to your purchasing office.' : r.status === 'Pending approval' ? 'Approved. Sent to Finance with its procurement check.' : `Approved, but Finance's check stopped it: ${r.status}.`));
    bind('#sendout', 'click', () => saveSheet('purchases-to-order.csv', [['request', 'title', 'vendor', 'item', 'quantity', 'unit_cost', 'amount', 'account', 'requested_by', 'approved_on', 'their_order_number'],
      ...by('order').map(q => { const l = D.L[q.id] || {}; return [q.id, q.title, D.R.$name(q.vendor), D.R.$name(l.item), l.qty, l.unit_cost, q.amount, D.R.$name(q.account), D.P[q.requested_by] || '', String(q.dept_approved_at || '').slice(0, 10), '']; })]));
    bind('[data-ret]', 'click', (e, b) => formDialog(`Return ${b.dataset.ret}`, [{ name: 'r', label: 'Why', type: 'textarea', full: true, required: true }], 'Return request',
      f => act('return_department_requisition', { p_req: b.dataset.ret, p_reason: f.r }, 'Returned')));
    bind('[data-fin]', 'click', (e, b) => act('approve_requisition', { p_req: b.dataset.fin }, r => `${r.po} issued. It goes to the IT purchaser to order.`));
    bind('[data-place]', 'submit', (e, f) => act('place_purchase_order', { p_po: f.dataset.place, p_confirmation: formData(f).c, p_note: null }, 'Marked as ordered'));
    bind('[data-recv]', 'click', (e, b) => act('receive_po', { p_po: b.dataset.recv, p_note: null }, 'Received. Stock restocked.'));
  },

  async Team() {
    const [C, me] = await Promise.all([caps(), rpc('whoami')]);
    let map = '';
    if (C.has('technology.location.view')) {
      const tl = await rpc('team_locations', { p_app: 'technology' }).catch(e => ({ error: e }));
      map = tl.error ? problem(tl.error) : card('Where the team is', `<div class="mapwrap">${teamMap(tl.campuses, tl.team)}
        <div class="maplist">${tl.team.map(p => `<div class="mapper"><b>${esc(p.name.replace('Demo ', ''))}</b><div class="small muted">${esc(p.title || p.role)}</div>
          <div class="small">${p.sharing ? `${pill('Sharing', 'ok')} ${ago(p.updated_at)}${p.source === 'simulated' ? ' · simulated' : ''}` : pill('Not sharing')}
          · ${p.open} open${p.working_on ? ` · on ${esc(p.working_on)}` : ''}</div></div>`).join('')}</div></div>
        <p class="small muted">People appear only while they choose to share. Each time someone looks at this map, it is recorded.</p>`);
    }
    main().innerHTML = head('Team', 'Who is in the department, what each person can do, and (for people who share it) where they are.') + map +
      (C.has('technology.team.manage') || me.person?.level === 6 ? card('Access', '<div id="access"></div>') : card('Your access', '<div id="access"></div>'));
    await accessPanel($('#access'), { app: 'technology', department: 'technology', self: !(C.has('technology.team.manage') || me.person?.level === 6), me });
  },

  async Automations() {
    const names = ['technology.ticket.opened', 'technology.supply.used', 'procurement.stock.low', 'procurement.requisition.drafted', 'technology.requisition.approved',
      'procurement.po.released', 'technology.order.placed', 'procurement.goods.received', 'core.access.changed'];
    const ev = await unlessRefused(sel('events', 'name,created_at', q => q.in('name', names).order('created_at', { ascending: false }).limit(1000)), []);
    const count = n => ev.filter(e => e.name === n).length, last = n => ev.find(e => e.name === n)?.created_at;
    const rules = [
      ['A ticket is opened', 'Set the response deadline from its priority; recommend a technician by workload, distance and who is already at that campus.', 'technology.ticket.opened', false],
      ['A supply is used on a ticket', 'Take it out of stock and add it to the job cost.', 'technology.supply.used', false],
      ['Stock reaches its reorder point', 'Draft a restock request for the department\'s Director, with a budget recommendation.', 'procurement.stock.low', false],
      ['The Director approves', 'Run the procurement checks and send it to Finance with a recommendation.', 'technology.requisition.approved', false],
      ['Finance issues the purchase order', 'Set the money aside in the budget and send the order to whoever has IT purchasing rights.', 'procurement.po.released', false],
      ['The order is placed', 'Record the vendor\'s confirmation and wait for delivery.', 'technology.order.placed', false],
      ['The order is received', 'Restock the supplies and open the invoice for three-way match.', 'procurement.goods.received', false],
      ['A person\'s access changes', 'Record who changed what, and why.', 'core.access.changed', false],
      ['A decision needs a person', 'Recommend approve, review or don\'t approve, with every reason behind the ⓘ. Going against a "don\'t approve" needs a written reason.', null, true]];
    main().innerHTML = head('Automations', 'What the system does on its own, and where it stops for a person. Counts are from your copy of the district.') +
      table(rules, [{ h: 'When', html: r => `<b>${esc(r[0])}</b>` }, { h: 'The system', v: r => r[1] }, { h: 'Person decides', html: r => r[3] || /Director|Finance|order is placed/.test(r[0]) ? pill('Yes', 'warn') : pill('No', 'ok') },
        { h: 'Runs', num: true, v: r => r[2] ? count(r[2]) : '' }, { h: 'Last', v: r => r[2] && last(r[2]) ? ago(last(r[2])) : '' }]);
  },
};
delete pages.Devices;
Object.assign(pages, invPages, netPages, cyberPages, { Links: linksPage });
export default pages;
