// State reports and cost (Transportation phase 10, 0247): worksheets for the Route Services and Operations reports, worked out
// from the year's records, and the due dates a person confirmed. The server works out every figure (tr_route_services,
// tr_operations, tr_reports, tr_report_route); this words it, draws it and gathers what a person types. The system does not file:
// a person carries the figures into the State's system and says here that it was filed.
// A route's riders open by name one route at a time (tr_report_route), and Student Records logs the opening.
import { zone } from './today.js';
import { main, esc, day, num, money, rpc, act, head, card, kpis, table, pill, bind, tabs, openDialog, formDialog, toast, notYours, belongsTo, noAccess } from './ui.js';

export const SERVICES = ['Regular', 'Special', 'Career and technical', 'Private'];
export const CATEGORIES = ['Type A', 'Type B', 'Type C', 'Type D', 'Passenger car', 'Passenger van', 'Motor bus or activity bus'];
export const PROGRAMS = ['Regular', 'Special'];
export const WAIVER_KINDS = ['Missed instructional day', 'Staff development day'];
export const MILE_GROUPS = ['Non-school organizations', 'Other use'];
export const REPORTS = ['Route Services Report', 'Operations Report'];
export const TABS = ['Route services', 'Operations', 'Due dates', 'Records kept'];
const CHECK = 'Worked out from the records. Check before using.';

// How sure a figure is, as the server says it. Nothing here ever reads as compliant, eligible or approved.
export const statePill = s => s === 'Confirmed' || s === 'Filed' ? pill(s, 'ok') : s === 'Worked out' ? pill(s)
  : s === 'Suggested' ? pill('Suggested, check', 'warn') : pill(s || 'Pause and confirm', 'warn');
const looksHtml = l => (l || []).length ? `<ul class="small">${l.map(x => `<li>${esc(x)}</li>`).join('')}</ul>` : '<span class="muted small">Nothing to look at</span>';
// The source's own name for a rule often already names its section ("Tex. Transp. Code 545.2535 and 545.426"); the
// section is added only when the name does not already hold it, so no rule reads "545.426, 545.426".
export const citeText = r => {
  const c = r?.citation || '', s = r?.cite || '';
  if (!s) return c;
  const held = new RegExp(`(^|[^\\d.])${s.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')}(?![\\d])`).test(c);
  return held ? c : c ? `${c}, ${s}` : s;
};
const ruleHtml = r => r ? `<p class="muted small"><b>${esc(citeText(r))}.</b> ${esc(r.asks || '')}${r.confirm ? ' <i>Confirm first: ' + esc(r.confirm) + '</i>' : ''}</p>` : '';
const sample = x => x?.sample ? ' ' + pill('Sample data', 'warn') : '';
const blank = v => v === '' || v == null ? null : v;
const plural = (n, one, many) => `${num(n)} ${n === 1 ? one : many}`;

// A figure the server worked out: a cost per mile or per rider, or nothing yet with what it waits on.
export const perText = (v, what) => v == null ? `No cost per ${what} yet` : `${money(v, true)} per ${what}`;
// A due date: what the handbook says until a person confirms the year's date, then the date, then that it was filed.
export const dueText = d => d.state === 'Pause and confirm' ? `The handbook says ${d.due}. Confirm this year's date.`
  : d.state === 'Filed' ? `Filed ${day(d.filed_on)}${d.filed_by ? ' by ' + d.filed_by : ''}`
  : `Due ${day(d.due_on)}. On the to-do list from ${d.remind_days} days before.`;

// ---------- what a person enters ----------
export const routeFields = l => [
  { name: 'service', label: 'Service', type: 'select', blank: 'Not said yet', options: SERVICES, value: l?.service || '' },
  { name: 'daily_miles', label: 'Daily miles', type: 'number', step: '0.1', min: 0, value: l?.daily_miles ?? '',
    help: "From the route's turn-by-turn description: the miles the bus runs on one route day." }];
export const routeFrom = (route, f) => ({ p_route: route, p_service: blank(f.service), p_daily_miles: f.daily_miles === '' || f.daily_miles == null ? null : +f.daily_miles });
export const countFields = () => [
  { name: 'counted_on', label: 'Day counted', type: 'date', required: true },
  { name: 'riders', label: 'Riders counted', type: 'number', min: 0, required: true,
    help: 'One official count. Counting again on the same day replaces it. Counts from two different months make the average.' }];
export const waiverFields = () => [
  { name: 'day', label: 'Day', type: 'date', required: true },
  { name: 'kind', label: 'Kind of day', type: 'select', options: WAIVER_KINDS, required: true },
  { name: 'approval', label: 'What approved it', type: 'textarea', full: true, required: true,
    help: 'Such as the date and number of the waiver letter, as you read it. Only a day the calendar does not already hold as a school day.' }];
export const passFields = () => [
  { name: 'month', label: 'Month', type: 'month', required: true },
  { name: 'passes', label: 'Passes bought', type: 'number', min: 0, required: true },
  { name: 'cost_each', label: 'Cost of each pass', type: 'number', step: '0.01', min: 0, required: true }];
export const passFrom = f => ({ p_month: `${f.month}-01`, p_passes: +f.passes, p_cost_each: +f.cost_each });
export const milesFields = () => [
  { name: 'group', label: 'Group', type: 'select', options: MILE_GROUPS, required: true },
  { name: 'miles', label: 'Miles for the year', type: 'number', min: 0, required: true },
  { name: 'method', label: 'How the miles were found', type: 'textarea', full: true, required: true,
    help: 'Such as odometer readings before and after each use. Entering a group again replaces it.' }];
export const vehicleFields = v => [
  { name: 'category', label: 'Type for the report', type: 'select', blank: 'Not said yet', options: CATEGORIES, value: v?.category || '' },
  { name: 'program', label: 'Program', type: 'select', blank: 'Not said yet', options: PROGRAMS, value: v?.program || '' }];
export const dateFields = (report, d) => [
  { name: 'report', label: 'Report', type: 'select', options: REPORTS, value: report || REPORTS[0], required: true },
  { name: 'due_on', label: 'Due date', type: 'date', value: d?.due_on || '', required: true },
  { name: 'basis', label: 'What the date rests on', type: 'textarea', full: true, value: d?.basis || '', required: true,
    help: "Such as the handbook for the year or the agency's notice, as you read it." },
  { name: 'remind_days', label: 'Remind me this many days before', type: 'number', min: 1, value: d?.remind_days ?? 30, required: true }];
// How many riders on a route a person has confirmed, and in which category. None is called not eligible: that is a person's call.
export const eligText = e => `Eligibility: ${num(e?.confirmed)} confirmed for two or more miles or a hazardous area, ` +
  `${num(e?.other)} confirmed in another category, ${num(e?.waiting)} not confirmed yet.`;
// The official counts on a route, with no names. Only someone who keeps the reports sees Remove.
export const countsHtml = (counts, can) => table(counts || [], [{ h: 'Day', v: c => day(c.counted_on) }, { h: 'Riders', v: c => num(c.riders), num: true },
  { h: '', html: c => can ? `<button data-rcdel="${c.id}">Remove</button>` : '' }], { search: false, empty: 'No counts yet.' });
// Which answers the screen asks for: the open tab's, and the due dates for the heading, the years and the third tab.
export const rpcsFor = t => [...(t === 'Operations' ? ['tr_operations'] : t === 'Records kept' ? ['tr_records_kept'] : t === 'Due dates' ? [] : ['tr_route_services']), 'tr_reports'];
// How each kind of record is kept (0248): the series from the State's schedule, or that a person classifies it. Nothing here
// sets a destruction date; Core's disposition asks a person.
export const keptHtml = k => !k ? notYours(belongsTo('Transportation')) : `<p class="muted">${esc(k.says)}</p><p class="muted small">${esc(k.positions)}</p>` +
  table(k.records || [], [{ h: 'Record', html: r => `<b>${esc(r.what)}</b><div class="small muted">${esc(r.note || '')}</div>` },
    { h: 'Series', html: r => `${esc(r.series)}${r.title ? `<div class="small muted">${esc(r.title)}</div>` : ''}` }, { h: 'Kept', v: r => r.period || '' },
    { h: 'Filed', html: r => r.automatic ? `${num(r.classified ?? 0)}` : pill('By a person', 'warn') }], { search: false });

export const filedFields = today => [
  { name: 'filed_on', label: 'Day it was filed', type: 'date', value: today, required: true },
  { name: 'note', label: 'Note', type: 'textarea', full: true, help: "Such as the confirmation the State's system showed." }];

// ---------- the screen ----------
let tab = TABS[0], year = null;   // kept while the screen redraws after a save

const routeCols = can => [
  { h: 'Route', html: l => `<b>${esc(l.name)}</b>${sample(l)}${l.active === false ? ' ' + pill('Not in use') : ''}` },
  { h: 'Service', html: l => l.service ? esc(l.service) : statePill(l.service_state) },
  { h: 'Daily miles', v: l => l.daily_miles == null ? '' : num(l.daily_miles), num: true },
  { h: 'Route days', html: l => num(l.days) + (l.waiver_days ? `<div class="muted small">${plural(l.waiver_days, 'waiver day', 'waiver days')}</div>` : ''), num: true },
  { h: 'Miles', v: l => l.miles == null ? '' : num(l.miles), num: true },
  { h: 'Average riders', html: l => l.adr == null ? statePill(l.adr_state) : `${num(l.adr)} ${statePill(l.adr_state)}` },
  { h: 'Riders', v: l => num(l.riders), num: true },
  { h: 'To look at', html: l => looksHtml(l.looks) },
  { h: '', html: l => `<button data-rcounts="${l.route}">Counts</button> <button data-rroute="${l.route}">Riders</button>` + (can ? ` <button data-rset="${l.route}">Service and miles</button> <button data-rcount="${l.route}">Add a count</button>` : '') }];

function routeServices(o) {
  const t = o.totals || {}, can = o.can_manage;
  return kpis([{ label: 'Routes', value: num(t.routes) }, { label: 'Route days', value: num(t.days) },
      { label: 'Route miles', value: num(t.miles ?? 0), sub: esc(CHECK) }, { label: 'Average daily riders', value: num(t.adr ?? 0), sub: esc(CHECK) },
      { label: 'Routes with something to look at', value: num(t.waiting), tone: t.waiting ? 'warn' : '' }]) +
    card('Routes', ruleHtml(o.rule) + ruleHtml(o.counts_rule) + table(o.routes || [], routeCols(can), { empty: 'No routes yet.' })) +
    card('Days added by a waiver', '<p class="muted small">Missed instructional days and staff development days the State approved, as a person reads the approval. They add to each route that carried riders that day and ran no school day for its campuses.</p>' +
      table(o.waiver_days || [], [{ h: 'Day', v: w => day(w.day) }, { h: 'Kind', k: 'kind' }, { h: 'What approved it', html: w => esc(w.approval) + sample(w) }, { h: 'Entered by', k: 'entered_by' },
        { h: '', html: w => can ? `<button data-rwdel="${w.id}">Remove</button>` : '' }], { empty: 'None entered.', search: false }) +
      (can ? '<p><button id="rwadd">Add a day</button></p>' : '')) +
    card('Bus passes', '<p class="muted small">Passes bought for students to ride public transit, by month.</p>' +
      table(o.bus_passes || [], [{ h: 'Month', v: b => new Date(b.month + 'T12:00:00').toLocaleDateString('en-US', { month: 'long', year: 'numeric' }) }, { h: 'Passes', v: b => num(b.passes), num: true },
        { h: 'Each', v: b => money(b.cost_each, true), num: true }, { h: 'Total', html: b => money(b.total, true) + sample(b), num: true }], { empty: 'None entered.', search: false }) +
      (can ? '<p><button id="rpadd">Enter a month</button></p>' : ''));
}

function operations(o) {
  const m = o.miles || {}, c = o.costs || {}, can = o.can_manage;
  const desc = Object.entries(m.route_description || {}).map(([k, v]) => `${esc(k)}: ${num(v)}`).join(', ');
  return kpis([{ label: 'Odometer miles', value: num(m.total) }, { label: 'Transportation costs', value: money(c.total), sub: `${day(c.from)} to ${day(c.to)}` },
      { label: 'Cost per mile', value: o.per_mile == null ? 'Not yet' : money(o.per_mile, true), sub: esc(CHECK), tone: 'warn' },
      { label: 'Cost per rider', value: o.per_rider == null ? 'Not yet' : money(o.per_rider, true), sub: esc(CHECK), tone: 'warn' }]) +
    ((o.looks || []).length ? card('To look at', looksHtml(o.looks)) : '') +
    card('Vehicles', ruleHtml(o.rule) + table(o.vehicles || [], [{ h: 'Vehicle', html: v => `<b>${esc(v.label)}</b>${sample(v)}` },
      { h: 'First reading', v: v => v.begin == null ? '' : num(v.begin), num: true }, { h: 'Last reading', v: v => v.end == null ? '' : num(v.end), num: true },
      { h: 'Miles', v: v => v.miles == null ? '' : num(v.miles), num: true },
      { h: 'Type', html: v => (v.category ? esc(v.category) + ' ' : '') + statePill(v.category_state) },
      { h: 'Program', html: v => (v.program ? esc(v.program) + ' ' : '') + statePill(v.program_state) },
      { h: 'To look at', html: v => looksHtml(v.looks) },
      { h: '', html: v => can ? `<button data-rveh="${v.vehicle}">Type and program</button>` : '' }], { empty: 'No vehicles yet.' }) +
      table(o.fleet || [], [{ h: 'Type', k: 'category' }, { h: 'Regular', v: f => num(f.regular), num: true }, { h: 'Special', v: f => num(f.special), num: true },
        { h: 'Program not said', v: f => num(f.not_said), num: true }], { search: false, empty: '' })) +
    card('Miles', table([['Route-related, from the odometer less the rest', m.route_related], ['Field and activity trips, completed', m.trips],
        ['Non-school organizations', m.non_school], ['Other use', m.other], ['Total from the odometer', m.total]].map(([k, v]) => ({ k, v })),
      [{ h: 'Group', k: 'k' }, { h: 'Miles', v: r => num(r.v ?? 0), num: true }], { search: false }) +
      (desc ? `<p class="muted small">Route miles from the route descriptions, by service: ${desc}.</p>` : '') +
      ((m.entries || []).length ? `<p class="muted small">${m.entries.map(e => `${esc(e.group)}: ${esc(e.method)} (${esc(e.entered_by || '')})`).join('<br>')}</p>` : '') +
      (can ? '<p><button id="rmadd">Enter non-school or other miles</button></p>' : '')) +
    card('Costs', `<p class="muted small">Posted journal lines on function 34, objects 6100 to 6500, ${day(c.from)} to ${day(c.to)}. ${esc(CHECK)}</p>` +
      table(c.by_object || [], [{ h: 'Object', v: x => `${x.code} ${x.name || ''}` }, { h: 'Amount', v: x => money(x.amount, true), num: true }], { search: false }) +
      table(c.by_program || [], [{ h: 'Program intent', v: x => `${x.pic} ${x.name || ''}` }, { h: 'Amount', v: x => money(x.amount, true), num: true }], { search: false, empty: '' }) +
      `<p class="small">${statePill('Suggested')} Special program costs, from program intent 23: ${money(c.special_suggested, true)}. ${o.special_per_mile == null ? '' : `That is ${perText(o.special_per_mile, 'special route mile')}.`}</p>`);
}

function dueDates(o) {
  const can = o.can_manage;
  return card('Due dates', '<p class="muted small">A person confirms each year\'s due date. The to-do list reminds whoever keeps the reports from the days before you choose, until someone says the report was filed. The system does not file.</p>' +
    table(o.dates || [], [{ h: 'Report', html: d => `<b>${esc(d.report)}</b>${sample(d)}` }, { h: 'Due', v: dueText }, { h: 'State', html: d => statePill(d.state) },
      { h: 'Rests on', html: d => d.basis ? esc(d.basis) : ruleHtml(d.rule) }, { h: 'Confirmed by', k: 'confirmed_by' }, { h: 'Filed note', k: 'filed_note' },
      { h: '', html: d => !can ? '' : d.state === 'Pause and confirm' ? `<button data-rconf="${esc(d.report)}">Confirm the date</button>`
        : d.state === 'Confirmed' ? `<button data-rfiled="${d.id}">Say it was filed</button> <button data-rchg="${d.id}">Change the date</button>` : '' }], { search: false, empty: 'No dates yet.' }));
}

async function openRoute(route) {
  let o; try { o = await rpc('tr_report_route', { p_route: route, ...(year ? { p_year: year } : {}) }); } catch (e) { toast(e.message, 'bad'); return; }
  const l = o.line || {};
  openDialog(l.name || 'Route', `<p>${num(l.days_counted)} days counted${l.days !== l.days_counted ? `, ${num(l.days)} on the report` : ''}. ` +
      esc(eligText(l.eligibility)) + '</p>' + looksHtml(l.looks) +
    (o.runs || []).map(n => `<h3>${esc(n.name)}</h3><p class="muted small">${esc(n.direction || '')}, ${esc(n.campus_name || '')}</p>` +
      table(n.riders || [], [{ h: 'Rider', k: 'name' }, { h: 'From', v: r => day(r.starts_on) }, { h: 'Until', v: r => r.ends_on ? day(r.ends_on) : '' }], { search: false, empty: 'No riders this year.' })).join('') +
    '<p class="muted small">Opening the names is logged in Student Records.</p>');
}

// The screen. The page calls this; a save redraws it through the page, and the tab and year stay as they were.
export async function screen(soft, whose) {
  const y = year ? { p_year: year } : {};
  const got = await Promise.all(rpcsFor(tab).map(f => soft(rpc(f, y), null))), rp = got.at(-1);
  const rs = tab === TABS[0] ? got[0] : null, ops = tab === 'Operations' ? got[0] : null, kept = tab === 'Records kept' ? got[0] : null;
  if (!rp) { noAccess('State reports', esc(whose)); return; }
  const years = (rp.years || []).map(s => `<option value="${s.id}" ${s.id === (rp.year?.id) ? 'selected' : ''}>${esc(s.name)}</option>`).join('');
  const body = tab === 'Operations' ? (ops ? operations(ops) : '<div class="empty">No school year is set up yet.</div>')
    : tab === 'Records kept' ? keptHtml(kept) : tab === 'Due dates' ? dueDates(rp) : (rs ? routeServices(rs) : '<div class="empty">No school year is set up yet.</div>');
  main().innerHTML = head('State reports', esc(rp.says), years ? `<select id="ryear" aria-label="School year">${years}</select>` : '') + tabs(TABS, tab) + body;
  const again = () => screen(soft, whose), yr = rp.year?.id;
  bind('[data-tab]', 'click', (e, el) => { tab = el.dataset.tab; again(); });
  bind('#ryear', 'change', (e, el) => { year = el.value; again(); });
  bind('[data-rroute]', 'click', (e, el) => openRoute(el.dataset.rroute));
  const line = id => (rs?.routes || []).find(l => l.route === id);
  bind('[data-rcounts]', 'click', (e, el) => openDialog(`${line(el.dataset.rcounts)?.name}: official counts`, countsHtml(line(el.dataset.rcounts)?.counts, rs?.can_manage),
    () => bind('[data-rcdel]', 'click', (e2, b) => act('tr_remove_rider_count', { p_id: b.dataset.rcdel }, 'Count removed'))));
  bind('[data-rset]', 'click', (e, el) => formDialog(`${line(el.dataset.rset)?.name}: service and miles`, routeFields(line(el.dataset.rset)), 'Save',
    f => act('tr_set_route_report', routeFrom(el.dataset.rset, f), 'Saved')));
  bind('[data-rcount]', 'click', (e, el) => formDialog(`${line(el.dataset.rcount)?.name}: an official count`, countFields(), 'Save',
    f => act('tr_record_rider_count', { p_route: el.dataset.rcount, p_counted_on: f.counted_on, p_riders: +f.riders }, 'Count saved')));
  bind('#rwadd', 'click', () => formDialog('A day added by a waiver', waiverFields(), 'Save',
    f => act('tr_save_waiver_day', { p_day: f.day, p_kind: f.kind, p_approval: f.approval }, 'Day saved')));
  bind('[data-rwdel]', 'click', (e, el) => act('tr_remove_waiver_day', { p_id: el.dataset.rwdel }, 'Day removed'));
  bind('#rpadd', 'click', () => formDialog('Bus passes for a month', passFields(), 'Save', f => act('tr_save_bus_passes', passFrom(f), 'Saved')));
  bind('#rmadd', 'click', () => formDialog('Non-school or other miles', milesFields(), 'Save',
    f => act('tr_save_other_miles', { p_year: yr, p_group: f.group, p_miles: +f.miles, p_method: f.method }, 'Saved')));
  bind('[data-rveh]', 'click', (e, el) => { const v = (ops?.vehicles || []).find(x => x.vehicle === el.dataset.rveh);
    formDialog(`${v?.label}: type and program`, vehicleFields(v), 'Save',
      f => act('tr_set_vehicle_report', { p_vehicle: el.dataset.rveh, p_category: blank(f.category), p_program: blank(f.program) }, 'Saved'),
      'A suggested type comes from the kind of vehicle in Fleet. Saving says it for the report.'); });
  bind('[data-rconf]', 'click', (e, el) => formDialog("Confirm this year's due date", dateFields(el.dataset.rconf), 'Confirm',
    f => act('tr_confirm_report_date', { p_report: f.report, p_due_on: f.due_on, p_basis: f.basis, p_remind_days: +f.remind_days }, 'Date confirmed')));
  bind('[data-rchg]', 'click', (e, el) => { const d = (rp.dates || []).find(x => x.id === el.dataset.rchg);
    formDialog('Change the due date', dateFields(d?.report, d).slice(1), 'Save',
      f => act('tr_confirm_report_date', { p_report: d.report, p_due_on: f.due_on, p_basis: f.basis, p_remind_days: +f.remind_days, p_id: d.id }, 'Date changed'),
      'This moves the reminder. It does not add a second one.'); });
  bind('[data-rfiled]', 'click', (e, el) => formDialog('Say the report was filed', filedFields(new Date().toLocaleDateString('en-CA', { timeZone: zone.tz })), 'Save',
    f => act('tr_mark_report_filed', { p_id: el.dataset.rfiled, p_filed_on: f.filed_on, p_note: blank(f.note) }, 'Saved'),
    "Only once it was filed in the State's system. This ends the reminder."));
}
