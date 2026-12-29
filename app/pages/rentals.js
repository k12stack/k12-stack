// Facility Rental Stack: requests, insurance and rate class, approvals, fees and waivers, payments, and the renter portal.
import { sigButton } from '../sigsend.js';
import { main, esc, stackOn, money, day, when, rangeStart, rangeEnd, hours, sel, act, rpc, bind, toast, pill, status, table, kpis, head, card, tabs,
         records, formDialog, openDialog, formData, $, problem } from '../ui.js';
import { todayIso, zone, districtIso, daysOf } from '../today.js';

const LAYOUTS = ['As is', 'Banquet', 'Theater', 'Classroom', 'Reception', 'Boardroom'];
let reqTab = 'Requested';
const strip = s => String(s || '').replace(' (demo)', '').replace(' (synthetic)', '');
async function lookups() {
  const [venues, orgs, R, gear] = await Promise.all([sel('venues', 'id,name,kind,capacity,rates,deposit,custodial_rate,hvac_zone,location,active', q => q.order('name')),
    sel('rental_orgs', 'id,name,status,rate_class,insurance_expires,contact_name,contact_email,contact_phone', q => q.order('name')), records(['location']), sel('rental_equipment', 'id,name,rate,unit', q => q.order('name'))]);
  const V = Object.fromEntries(venues.map(v => [v.id, v])), O = Object.fromEntries(orgs.map(o => [o.id, o]));
  const vname = id => V[id] ? `${V[id].name}, ${strip(R.$name(V[id].location))}` : '';
  return { venues, orgs, R, V, O, vname, gear };
}
const slot = r => { const a = rangeStart(r.during), b = rangeEnd(r.during);
  return a ? `${when(a)}–${new Date(b).toLocaleTimeString('en-US', { timeZone: zone.tz, hour: 'numeric', minute: '2-digit' })}` : ''; };

function bookingForm(L, { staff }) {
  const tomorrow = todayIso(staff ? 2 : 15);
  formDialog(staff ? 'New booking request' : 'Request a booking', [
    ...(staff ? [{ name: 'org', label: 'Organization', type: 'select', options: L.orgs.map(o => ({ value: o.id, label: `${strip(o.name)} (${o.status})` })) }] : []),
    { name: 'v', label: 'Venue', type: 'select', options: L.venues.filter(v => v.active).map(v => ({ value: v.id, label: `${L.vname(v.id)} · up to ${v.capacity}` })) },
    { name: 'e', label: 'Event', required: true, placeholder: 'U12 practice' }, { name: 'a', label: 'Expected attendance', type: 'number', value: '30', min: 1 },
    { name: 'd', label: 'Date', type: 'date', required: true, value: tomorrow }, { name: 's', label: 'Start', type: 'time', value: '18:00', required: true },
    { name: 'h', label: 'Hours', type: 'number', value: '2', min: 1 }, { name: 'lay', label: 'Layout', type: 'select', options: LAYOUTS },
    { name: 'r', label: 'Repeat', type: 'select', options: [{ value: 'once', label: 'Once' }, { value: 'weekly', label: 'Weekly' }, { value: 'biweekly', label: 'Every two weeks' }, { value: 'monthly', label: 'Monthly' }] },
    { name: 'n', label: 'How many times', type: 'number', value: '1', min: 1 },
    { name: 'tb', label: 'Tables', type: 'number', value: '0', min: 0 }, { name: 'ch', label: 'Chairs', type: 'number', value: '0', min: 0 },
    ...L.gear.map(g => ({ name: 'eq_' + g.id, label: `${g.name}, ${money(g.rate, true)} ${g.unit === 'hour' ? 'an hour' : 'an event'}`, type: 'number', value: '0', min: 0 }))],
    'Request', async f => {
      const starts = new Date(districtIso(`${f.d}T${f.s}`)), ends = new Date(starts.getTime() + +f.h * 36e5);
      try {
        const r = await rpc('request_reservation', { p_venue: f.v, p_event_name: f.e, p_starts: starts.toISOString(), p_ends: ends.toISOString(), p_attendance: +f.a,
          p_layout: f.lay, p_tables: +f.tb || 0, p_chairs: +f.ch || 0, p_equipment: Object.fromEntries(L.gear.filter(g => +f['eq_' + g.id] > 0).map(g => [g.id, +f['eq_' + g.id]])), p_repeat: f.r, p_count: +f.n, ...(staff ? { p_org: f.org } : {}) });
        openDialog('Request sent', table(r.dates, [{ h: 'Date', v: x => when(x.starts) }, { h: '', html: x => x.created ? pill('Requested', 'ok') : pill('Not booked', 'bad') },
          { h: 'Total or reason', v: x => x.created ? money(x.total, true) : x.reason }]) + `<p class="muted">Staff confirm insurance and rate class before approving.${stackOn('work_orders') ? ' Maintenance gets the setup work order when it is approved.' : ''}</p>`);
      } catch (e) { toast(e.message, 'bad'); }
    }, staff ? 'Staff can book on behalf of a registered organization; district notice rules don’t apply to staff.' : 'Requests need advance notice. The quote is the district’s published rate for your rate class.');
}

const pages = {
  async Overview() {
    const [res, bal, rev, L] = await Promise.all([sel('reservations', 'id,org,venue,event_name,during,status,quote,waived'), sel('reservation_balances', '*'), sel('rental_revenue', '*'), lookups()]);
    const now = new Date();
    const upcoming = res.filter(r => r.status === 'Approved' && new Date(rangeStart(r.during)) > now).sort((a, b) => rangeStart(a.during).localeCompare(rangeStart(b.during)));
    const owed = bal.filter(b => +b.balance > 0 && /Approved|Completed/.test(res.find(r => r.id === b.reservation)?.status));
    const over = res.filter(r => r.status === 'Approved' && new Date(rangeEnd(r.during)) <= now).length;
    main().innerHTML = head('Facility rentals overview', 'Community use of district facilities under GKD(LOCAL): district use first, insurance verified, published rates by rate class' + (stackOn('work_orders') ? ', and setup sent to Maintenance automatically.' : '.')) +
      kpis([{ label: 'Waiting for a decision', value: res.filter(r => r.status === 'Requested').length, tone: 'warn' },
            { label: 'Upcoming approved', value: upcoming.length },
            { label: 'Over, to close out', value: over ? `<a href="#/facility_rentals/requests" data-over>${over}</a>` : 0, tone: over ? 'warn' : '' },
            { label: 'Billed (approved)', value: money(rev.reduce((a, r) => a + +r.billed, 0)) },
            { label: 'Balance due', value: money(owed.reduce((a, b) => a + +b.balance, 0)), tone: owed.length ? 'warn' : '' },
            { label: 'Fees waived', value: money(res.reduce((a, r) => a + +r.waived, 0)), sub: 'public purpose recorded' },
            { label: 'Organizations pending', value: L.orgs.filter(o => o.status === 'Pending').length }]) +
      `<div class="cols">` + card('Next up', table(upcoming.slice(0, 8), [{ h: 'When', v: slot }, { h: 'Event', html: r => `<b>${esc(r.event_name)}</b><div class="small muted">${esc(strip(L.O[r.org]?.name))}</div>` }, { h: 'Venue', v: r => L.vname(r.venue) }], { empty: 'Nothing approved yet.' })) +
      card('Revenue by venue', table(rev, [{ h: 'Venue', v: r => r.venue }, { h: 'Month', v: r => new Date(r.month + 'T12:00').toLocaleDateString('en-US', { month: 'short', year: 'numeric' }) },
        { h: 'Bookings', k: 'bookings', num: true }, { h: 'Hours', k: 'hours', num: true }, { h: 'Billed', num: true, v: r => money(r.billed) }])) + `</div>`;
    bind('[data-over]', 'click', () => { reqTab = 'To close out'; });
  },

  async Requests() {
    const [res, L, sent] = await Promise.all([sel('reservations', 'id,org,venue,event_name,attendance,during,status,status_reason,quote,waived,layout,created_at', q => q.order('created_at', { ascending: false })), lookups(), rpc('rental_told_list').catch(() => null)]);
    const told = r => { const t = sent?.told?.[r.id]; return t ? `<div class="small muted">${t.ok ? esc(t.words) : `<b>${esc(t.words)}</b>`}</div>` : ''; };   // the last email about it, or why none went (0804)
    const T = ['Requested', 'Approved', 'To close out', 'Closed out', 'Denied', 'Cancelled', 'Paid, then cancelled', 'All'];
    const closing = /close out|Closed out|Paid, then/i.test(reqTab) ? await (await import('../rentals-close.js')).closeouts(reqTab) : null;
    const shown = res.filter(r => reqTab === 'All' || r.status === reqTab);
    const ins = o => !o?.insurance_expires ? pill('No insurance on file', 'bad') : new Date(o.insurance_expires) < new Date(Date.now() + 60 * 864e5) ? pill(`Insurance to ${day(o.insurance_expires)}`, 'warn') : pill('Insured', 'ok');
    main().innerHTML = head('Booking requests', 'Approve, deny with a reason the renter sees, or waive fees for a public purpose (Tex. Const. art. III, sec. 52). Approval checks insurance against the event date and blocks double-booking. The renter is emailed your answer.',
        '<button class="primary" id="new">New booking</button>') + tabs(T, reqTab) +
      (closing ? closing.html : table(shown, [{ h: 'Id', k: 'id' }, { h: 'Event', html: r => `<b>${esc(r.event_name)}</b><div class="small muted">${esc(strip(L.O[r.org]?.name))} · ${r.attendance} people · ${esc(r.layout)}</div>` },
        { h: 'Venue', v: r => L.vname(r.venue) }, { h: 'When', v: slot }, { h: 'Renter', html: r => `${pill(L.O[r.org]?.rate_class || '')} ${ins(L.O[r.org])}` },
        { h: 'Total', num: true, html: r => `${money(r.quote?.total, true)}${+r.waived ? `<div class="small">${money(r.waived)} waived</div>` : ''}` },
        { h: 'Status', html: r => status(r.status) + (r.status_reason ? `<div class="small muted">${esc(r.status_reason)}</div>` : '') + told(r) },
        { h: '', html: r => r.status === 'Requested' ? `<button class="ghost sm" data-ok="${r.id}">Approve</button> <button class="ghost sm" data-no="${r.id}">Deny</button>`
            : r.status === 'Approved' ? `<button class="ghost sm" data-w="${r.id}" data-max="${(r.quote?.total || 0) - (r.quote?.deposit || 0)}">Waive fees</button> `
              + sigButton({ title: `Rental agreement: ${r.event_name}, ${strip(L.O[r.org]?.name || '')}`, stack: 'rentals', kind: 'reservation', id: r.id, ref: '#/facility_rentals/requests',
                  short: 'Agreement', label: 'Send the rental agreement for signature', why: 'The renter signs the facility use agreement before the event.' }) : '' }], { empty: 'Nothing here.' }));
    closing?.wire();
    bind('.tabs button', 'click', (e, b) => { reqTab = b.dataset.tab; pages.Requests(); });
    bind('[data-ok]', 'click', (e, b) => act('approve_reservation', { p_id: b.dataset.ok }, stackOn('work_orders') ? 'Approved. Maintenance has the setup work order.' : 'Approved. Set up the space by hand: Work Order is off.'));
    bind('[data-no]', 'click', (e, b) => formDialog('Deny the request', [{ name: 'why', label: 'Reason the renter will see', required: true, full: true }], 'Deny',
      f => act('deny_reservation', { p_id: b.dataset.no, p_reason: f.why }, 'Denied')));
    bind('[data-w]', 'click', (e, b) => formDialog('Waive fees', [{ name: 'm', label: `Amount (up to ${money(b.dataset.max, true)}; the deposit can’t be waived)`, type: 'number', step: '0.01', value: b.dataset.max, required: true },
      { name: 'p', label: 'Public purpose', required: true, full: true, placeholder: 'Free public concert for district families' }], 'Waive',
      f => act('waive_rental_fee', { p_id: b.dataset.w, p_amount: +f.m, p_public_purpose: f.p }, 'Waiver recorded'), 'Directors waive fees, and only with a stated public purpose.'));
    bind('#new', 'click', () => bookingForm(L, { staff: true }));
  },

  async Calendar() {
    const [res, blk, L] = await Promise.all([sel('reservations', 'id,org,venue,event_name,during,status', q => q.in('status', ['Approved', 'Requested'])), sel('rental_blackouts', 'id,venue,location,during,reason'), lookups()]);
    // A blackout stands on every day it covers, and one that is running stays until its last day; days are the district's own
    const from = todayIso(), on = iso => new Date(iso).toLocaleDateString('en-CA', { timeZone: zone.tz });
    const items = [...res.filter(r => r.during && rangeStart(r.during)).map(r => ({ day: on(rangeStart(r.during)), at: rangeStart(r.during), r })),
      ...blk.flatMap(b => daysOf(rangeStart(b.during), rangeEnd(b.during), from).map(d => ({ day: d, at: '', b })))].filter(x => x.day >= from)
      .sort((a, b) => a.day.localeCompare(b.day) || a.at.localeCompare(b.at));
    const days = [...new Set(items.map(x => x.day))];
    main().innerHTML = head('Calendar', 'Approved and requested bookings, and district blackout dates, by day.') +
      (days.length ? days.map(d => card(new Date(d + 'T12:00').toLocaleDateString('en-US', { weekday: 'long', month: 'long', day: 'numeric' }),
        `<ul class="agenda">${items.filter(x => x.day === d).map(x => x.r
          ? `<li><span class="t">${new Date(rangeStart(x.r.during)).toLocaleTimeString('en-US', { timeZone: zone.tz, hour: 'numeric', minute: '2-digit' })}</span><b>${esc(x.r.event_name)}</b> · ${esc(L.vname(x.r.venue))} · ${esc(strip(L.O[x.r.org]?.name))} ${status(x.r.status)}</li>`
          : `<li class="blk"><span class="t">All day</span><b>Blackout:</b> ${esc(x.b.reason)} ${x.b.venue ? '· ' + esc(L.vname(x.b.venue)) : x.b.location ? '· ' + esc(strip(L.R.$name(x.b.location))) : '· District-wide'}</li>`).join('')}</ul>`)).join('')
        : '<div class="empty">Nothing on the calendar.</div>');
  },

  async Payments() {
    const [res, bal, pays, L] = await Promise.all([sel('reservations', 'id,org,venue,event_name,during,status'), sel('reservation_balances', '*'),
      sel('rental_payments', '*', q => q.order('received_at', { ascending: false }).limit(50)), lookups()]);
    const R = Object.fromEntries(res.map(r => [r.id, r]));
    const due = bal.filter(b => /Approved|Completed/.test(R[b.reservation]?.status) && +b.balance > 0);
    main().innerHTML = head('Payments', 'Balances on approved bookings, and payments received. Card payments go through the district’s processor; card numbers are never stored here.') +
      card('Balance due', table(due, [{ h: 'Booking', html: b => `<b>${esc(b.reservation)}</b> ${esc(R[b.reservation].event_name)}` }, { h: 'Renter', v: b => strip(L.O[b.org]?.name) },
        { h: 'When', v: b => slot(R[b.reservation]) }, { h: 'Due', num: true, v: b => money(b.due, true) }, { h: 'Paid', num: true, v: b => money(b.paid, true) },
        { h: 'Balance', num: true, html: b => `<b>${money(b.balance, true)}</b>` }, { h: '', html: b => `<button class="ghost sm" data-pay="${b.reservation}" data-bal="${b.balance}">Record payment</button>` }], { empty: 'Nothing owed.' })) +
      card('Received', table(pays, [{ h: 'When', v: p => when(p.received_at) }, { h: 'Booking', k: 'reservation' }, { h: 'Method', k: 'method' }, { h: 'Reference', k: 'reference' }, { h: 'Amount', num: true, v: p => money(p.amount, true) }]));
    bind('[data-pay]', 'click', (e, b) => formDialog(`Record a payment on ${b.dataset.pay}`, [
      { name: 'm', label: 'Amount', type: 'number', step: '0.01', value: b.dataset.bal, required: true },
      { name: 'how', label: 'Method', type: 'select', options: ['Check', 'ACH', 'Card (processor)', 'Cash', 'Purchase order'] }, { name: 'ref', label: 'Check or receipt number' }],
      'Record', f => act('record_rental_payment', { p_id: b.dataset.pay, p_amount: +f.m, p_method: f.how, p_reference: f.ref || null }, stackOn('business_office') ? 'Payment recorded; revenue posts to Finance' : 'Payment recorded')));
  },

  async Organizations() {
    const L = await lookups();
    main().innerHTML = head('Renter organizations', 'Groups register themselves, or staff add them. Staff verify insurance and set the rate class before any booking can be approved.', '<button class="primary" id="add">Add organization</button>') +
      table(L.orgs, [{ h: 'Organization', html: o => `<b>${esc(strip(o.name))}</b>${o.contact_name || o.contact_email || o.contact_phone ? `<div class="small muted">${esc([o.contact_name, o.contact_email, o.contact_phone].filter(Boolean).join(' · '))}</div>` : ''}` }, { h: 'Status', html: o => status(o.status) }, { h: 'Rate class', k: 'rate_class' },
        { h: 'Insurance through', html: o => o.insurance_expires ? day(o.insurance_expires) : pill('None on file', 'bad') },
        { h: '', html: o => `<button class="ghost sm" data-v="${o.id}">${o.status === 'Verified' ? 'Update' : 'Verify'}</button>` }]);
    bind('#add', 'click', () => formDialog('Add an organization', [
      { name: 'n', label: 'Organization', required: true, full: true }, { name: 'c', label: 'Contact' }, { name: 'e', label: 'Email', type: 'email' }, { name: 'p', label: 'Phone' },
      { name: 'r', label: 'Rate class', type: 'select', options: ['Nonprofit', 'Commercial', 'District partner'] }, { name: 'i', label: 'Insurance certificate expires', type: 'date' }],
      'Add organization', f => act('save_rental_org', { p_name: f.n, p_contact_name: f.c || null, p_email: f.e || null, p_phone: f.p || null, p_rate_class: f.r, p_insurance_expires: f.i || null, p_note: null },
        a => a?.new === false ? 'That organization was already here. Its contact is updated.' : 'Added. Look at its insurance certificate, then press Verify.'), 'It waits as Pending until someone verifies its insurance.'));
    bind('[data-v]', 'click', (e, b) => { const o = L.O[b.dataset.v]; formDialog(`Verify ${strip(o.name)}`, [
      { name: 'c', label: 'Rate class', type: 'select', options: ['Nonprofit', 'Commercial', 'District partner'], value: o.rate_class },
      { name: 'i', label: 'Insurance certificate expires', type: 'date', required: true, value: o.insurance_expires || '' },
      { name: 's', label: 'Status', type: 'select', options: ['Verified', 'Pending', 'Suspended'], value: 'Verified' }],
      'Save', f => act('verify_rental_org', { p_org: o.id, p_rate_class: f.c, p_insurance_expires: f.i, p_status: f.s }, 'Organization updated')); });
  },

  async Venues() {
    const L = await lookups();
    main().innerHTML = head('Venues and rates', 'Spaces outside groups can rent, with hourly rates by rate class, deposit, custodial rate and heating and cooling zone.', '<button class="primary" id="add">Add venue</button>') +
      table(L.venues, [{ h: 'Venue', html: v => `<b>${esc(v.name)}</b><div class="small muted">${esc(strip(L.R.$name(v.location)))}</div>` }, { h: 'Kind', k: 'kind' }, { h: 'Capacity', k: 'capacity', num: true },
        { h: 'Nonprofit', num: true, v: v => money(v.rates.Nonprofit) + '/h' }, { h: 'Commercial', num: true, v: v => money(v.rates.Commercial) + '/h' },
        { h: 'Partner', num: true, v: v => money(v.rates['District partner']) + '/h' }, { h: 'Deposit', num: true, v: v => money(v.deposit) }, { h: 'Heating and cooling zone', k: 'hvac_zone' }]) +
      card('Equipment to rent', table(L.gear, [{ h: 'Item', k: 'name' }, { h: 'Price', num: true, v: g => money(g.rate, true) }, { h: 'Charged', v: g => g.unit === 'hour' ? 'by the hour' : 'once an event' }], { empty: 'Nothing to rent yet. Add chairs, projectors or scoreboards and their price.' }), '<button class="ghost sm" id="gear">Add equipment</button>');
    bind('#gear', 'click', () => formDialog('Add equipment to rent', [{ name: 'n', label: 'Item', required: true }, { name: 'r', label: 'Price', type: 'number', step: '0.01', min: 0, required: true },
      { name: 'u', label: 'Charged', type: 'select', options: [{ value: 'flat', label: 'Once an event' }, { value: 'hour', label: 'By the hour' }] }],
      'Save equipment', f => act('save_rental_equipment', { p_name: f.n, p_rate: +f.r, p_unit: f.u }, 'Equipment saved'), 'A name already on the list gets the new price.'));
    bind('#add', 'click', () => formDialog('Add a venue', [
      { name: 'l', label: 'Campus', type: 'select', options: L.R.$list('location').map(l => ({ value: l.key, label: l.name })) }, { name: 'n', label: 'Name', required: true },
      { name: 'k', label: 'Kind', type: 'select', options: ['Gym', 'Cafeteria', 'Auditorium', 'Field', 'Classroom', 'Library'] }, { name: 'c', label: 'Capacity', type: 'number', required: true },
      { name: 'np', label: 'Nonprofit rate per hour', type: 'number', value: '50' }, { name: 'cm', label: 'Commercial rate per hour', type: 'number', value: '120' },
      { name: 'dp', label: 'District partner rate per hour', type: 'number', value: '0' }, { name: 'dep', label: 'Deposit', type: 'number', value: '100' },
      { name: 'cu', label: 'Custodial rate per hour', type: 'number', value: '40' }, { name: 'z', label: 'Heating and cooling zone', help: 'Approving a booking puts the on and off times for this zone on the setup work order. Someone sets them by hand in the building controls.' }],
      'Save venue', f => act('save_venue', { p_location_key: f.l, p_name: f.n, p_kind: f.k, p_capacity: +f.c, p_rates: { Nonprofit: +f.np, Commercial: +f.cm, 'District partner': +f.dp },
        p_deposit: +f.dep, p_custodial_rate: +f.cu, p_hvac_zone: f.z || null }, 'Venue saved')));
  },

  async Blackouts() {
    const [blk, L] = await Promise.all([sel('rental_blackouts', '*'), lookups()]);
    const ends = b => new Date(new Date(rangeEnd(b.during)).getTime() - 1000).toISOString(), date = iso => new Date(iso).toLocaleDateString('en-CA', { timeZone: zone.tz });
    blk.sort((a, b) => rangeStart(a.during).localeCompare(rangeStart(b.during)));
    const fields = b => [{ name: 's', label: 'From', type: 'date', required: true, value: b ? date(rangeStart(b.during)) : '' }, { name: 'e', label: 'Through', type: 'date', required: true, value: b ? date(ends(b)) : '' },
      { name: 'r', label: 'Reason', required: true, placeholder: 'STAAR testing', value: b?.reason || '' },
      ...(b?.venue ? [] : [{ name: 'l', label: 'Campus', type: 'select', blank: 'District-wide', options: L.R.$list('location').map(l => ({ value: l.key, label: l.name })), value: L.R.$list('location').find(l => l.id === b?.location)?.key || '' }])];
    main().innerHTML = head('Blackout dates', 'District use comes first: testing days, school events and closures block bookings.', '<button class="primary" id="add">Add blackout</button>') +
      table(blk, [{ h: 'From', v: b => day(date(rangeStart(b.during))) }, { h: 'Through', v: b => day(date(ends(b))) }, { h: 'Reason', k: 'reason' },
        { h: 'Where', v: b => b.venue ? L.vname(b.venue) : b.location ? strip(L.R.$name(b.location)) : 'District-wide' },
        { h: '', html: b => `<button class="ghost sm" data-bo="${b.id}" aria-label="Change ${esc(b.reason)}">Change</button> <button class="ghost sm" data-borm="${b.id}" aria-label="Remove ${esc(b.reason)}">Remove</button>` }], { empty: 'No blackout dates yet.' });
    bind('#add', 'click', () => formDialog('Add a blackout', fields(), 'Save', f => { if (f.e < f.s) return toast('The last day can’t be before the first day.', 'bad');
      const next = new Date(f.e + 'T12:00Z'); next.setUTCDate(next.getUTCDate() + 1);
      return act('save_blackout', { p_starts: districtIso(f.s + 'T00:00'), p_ends: districtIso(next.toISOString().slice(0, 10) + 'T00:00'), p_reason: f.r, p_location_key: f.l || null }, 'Blackout saved'); }));
    bind('[data-bo]', 'click', (e, x) => { const b = blk.find(y => y.id === x.dataset.bo);
      formDialog('Change the blackout', fields(b), 'Save', f => act('change_blackout', { p_id: b.id, p_first: f.s, p_last: f.e, p_reason: f.r, p_location_key: f.l || null }, 'Blackout changed'),
        `Whole days.${b.venue ? ` This one is for ${esc(L.vname(b.venue))} only.` : ''} A booking already approved on a new date stays: cancel it with the renter.`); });
    bind('[data-borm]', 'click', (e, x) => { const b = blk.find(y => y.id === x.dataset.borm);
      formDialog(`Remove “${b.reason}”?`, [], 'Remove it', () => act('remove_blackout', { p_id: b.id }, 'Blackout removed'), 'Groups can ask for these dates again.'); });
  },

  // ---------- game tickets (0280): comps for a named holder, scanned once at the gate; the phone adds Apple Wallet ----------
  async 'Game tickets'() {
    let L;
    try { L = await rpc('ticket_events_list') || {}; }
    catch (e) { main().innerHTML = head('Game tickets') + problem(e); return; }
    const kinds = ['Athletics', 'Fine arts', 'Graduation', 'Other'];
    const eventForm = (e = {}) => !(L.campuses || []).length ? toast('Load a school on Schools and buildings first. A ticketed event belongs to a campus.', 'bad') : formDialog(e.id ? 'Change the event' : 'New event', [
      { name: 'title', label: 'Event', required: true, value: e.title || '', placeholder: 'Varsity football vs. Riverside' },
      { name: 'kind', label: 'Kind', type: 'select', options: kinds, value: e.kind || 'Athletics' },
      { name: 'campus', label: 'Campus', type: 'select', options: L.campuses || [], value: e.campus || '' },
      { name: 'venue', label: 'Where on campus', required: true, value: e.venue || '', placeholder: 'Stadium, home side' },
      { name: 'd', label: 'Date', type: 'date', required: true, value: e.starts_at ? new Date(e.starts_at).toLocaleDateString('en-CA', { timeZone: zone.tz }) : '' },
      { name: 't', label: 'Starts', type: 'time', required: true, value: e.starts_at ? new Date(e.starts_at).toLocaleTimeString('en-GB', { timeZone: zone.tz, hour: '2-digit', minute: '2-digit' }) : '19:00' },
      { name: 'price', label: 'Gate price', type: 'number', value: e.price ?? '0', min: 0 },
      { name: 'capacity', label: 'Seats', type: 'number', required: true, value: e.capacity || '', min: 1 },
      ...(e.id ? [{ name: 'status', label: 'Status', type: 'select', options: ['Open', 'Closed', 'Cancelled'], value: e.status }] : []),
      { name: 'note', label: 'Note on the pass', value: e.note || '', placeholder: 'Clear bag rule at every gate.' }],
      'Save', f => act('ticket_event_save', { p_fields: { ...f, id: e.id || '', starts_at: districtIso(`${f.d}T${f.t}`) } }, r => r.told ? `Event saved. ${r.told === 1 ? '1 person' : `${r.told} people`} with tickets will get an email.` : 'Event saved'),
      `${e.id ? 'When the day, time, place or status changes, people who gave an email with their tickets are told. ' : ''}Tickets here are handed out at no charge. Selling tickets waits until the district chooses its payment account.`);
    main().innerHTML = head('Game tickets', 'Tickets for district events. Each one lets one person in once; the phone app adds it to Apple Wallet.',
        (L.can_manage ? '<button class="primary" id="new">New event</button> ' : '') + '<button class="ghost" id="scan">Check a code</button>') +
      table(L.events || [], [{ h: 'When', v: e => when(e.starts_at) }, { h: 'Event', html: e => `<b>${esc(e.title)}</b><div class="small muted">${esc(strip(e.campus_name))} · ${esc(e.venue)}</div>` },
        { h: 'Price', num: true, v: e => +e.price ? money(e.price, true) : 'Free' }, { h: 'Out', num: true, v: e => `${e.issued} of ${e.capacity}` },
        { h: 'In', num: true, k: 'scanned' }, { h: 'Status', html: e => status(e.status) }, { h: '', html: e => `<button class="ghost sm" data-ev="${e.id}">Open</button>` }],
        { empty: 'No events yet.' });
    bind('#new', 'click', () => eventForm());
    bind('#scan', 'click', () => formDialog('Check a ticket code', [{ name: 's', label: 'Code on the ticket', required: true, placeholder: '12 letters and numbers' }], 'Check',
      async f => { try { const r = await rpc('ticket_scan', { p_serial: f.s.trim().toUpperCase() });
        openDialog(r.admit ? 'Let them in' : 'Don’t let them in', `<p>${status(r.admit ? 'Approved' : 'Denied')} ${esc(r.said)}</p>`); } catch (e) { toast(e.message, 'bad'); } }));
    bind('[data-ev]', 'click', async (_, b) => {
      let E; try { E = await rpc('ticket_event', { p_id: b.dataset.ev }); } catch (e) { toast(e.message, 'bad'); return; }
      const e = E.event || {};
      openDialog(e.title, `<p class="muted">${esc(when(e.starts_at))} · ${esc(strip(e.campus_name))}, ${esc(e.venue)} · ${e.issued} of ${e.capacity} out, ${e.scanned} in</p>` +
        (E.can_manage ? `<p><button class="primary sm" id="give">Hand out tickets</button> <button class="ghost sm" id="edit">Change the event</button></p>` +
          table(E.tickets || [], [{ h: 'Holder', html: t => `${esc(t.holder)}${t.email ? `<div class="small muted">${esc(t.email)}</div>` : ''}` }, { h: 'Code', html: t => `<code>${esc(t.serial)}</code>` }, { h: 'Kind', k: 'kind' },
            { h: 'Status', html: t => t.voided ? status('Voided') + `<div class="small muted">${esc(t.void_reason || '')}</div>` : t.scanned_at ? status('Completed') + ` <span class="small muted">in ${esc(when(t.scanned_at))}</span>` : status('Active') },
            { h: '', html: t => !t.voided && t.kind === 'Comp' ? `<button class="ghost sm" data-void="${t.id}">Void</button>` : '' }], { empty: 'No tickets out yet.' }) : ''),
        () => {
          bind('#edit', 'click', () => eventForm(e));
          bind('#give', 'click', () => formDialog('Hand out tickets', [{ name: 'h', label: 'Whose tickets', required: true, placeholder: 'Garcia family' },
            { name: 'n', label: 'How many', type: 'number', value: '2', min: 1, max: 20 },
            { name: 'm', label: 'Email (optional)', type: 'email', full: true, help: 'Used only to say that the event moved or is cancelled.' }], 'Hand out',
            f => act('ticket_issue', { p_event: e.id, p_holder: f.h, p_count: +f.n, p_email: f.m || null }, r => `${r.tickets.length} ticket${r.tickets.length === 1 ? '' : 's'} handed out. The phone app adds them to Apple Wallet.`)));
          bind('[data-void]', 'click', (_, v) => formDialog('Void this ticket', [{ name: 'r', label: 'Why', required: true, placeholder: 'Family can’t come' }], 'Void',
            f => act('ticket_void', { p_ticket: v.dataset.void, p_reason: f.r }, 'Ticket voided')));
        });
    });
  },

  // ---------- the renter portal ----------
  async 'Book a venue'({ me }) {
    const L = await lookups();
    main().innerHTML = head(`Book a venue`, `Signed in for ${esc(strip(me.renter_org?.name))}. Choose a space and ask for dates; the district confirms insurance and rate class before approving.`, '<button class="primary" id="new">Request a booking</button>') +
      `<div class="venuegrid">${L.venues.filter(v => v.active).map(v => `<div class="card venue"><h3>${esc(v.name)}</h3><div class="muted">${esc(strip(L.R.$name(v.location)))} · ${esc(v.kind)} · up to ${v.capacity}</div>
        <p>${money(v.rates[L.orgs[0]?.rate_class] ?? v.rates.Commercial)}/hour for your rate class, plus custodial ${money(v.custodial_rate)}/hour and a ${money(v.deposit)} deposit.</p>
        <button class="ghost sm" data-q="${v.id}">Price a date</button></div>`).join('')}</div>`;
    bind('#new', 'click', () => bookingForm(L, { staff: false }));
    bind('[data-q]', 'click', (e, b) => formDialog('Price a booking', [{ name: 'd', label: 'Date', type: 'date', required: true }, { name: 's', label: 'Start', type: 'time', value: '18:00' }, { name: 'h', label: 'Hours', type: 'number', value: '2' }],
      'Get a quote', async f => { const a = new Date(districtIso(`${f.d}T${f.s}`)), z = new Date(a.getTime() + +f.h * 36e5);
        try { const q = await rpc('rental_quote', { p_venue: b.dataset.q, p_org: me.renter_org.id, p_during: `[${a.toISOString()},${z.toISOString()})` });
          openDialog('Quote', table(Object.entries({ Rent: q.rent, Equipment: q.equipment, Layout: q.layout, Custodial: q.custodial, Deposit: q.deposit, Total: q.total }).map(([k, v]) => ({ k, v })),
            [{ h: '', k: 'k' }, { h: '', num: true, v: r => money(r.v, true) }]) + `<p class="muted">${q.hours} hours at ${money(q.hourly)}/hour (${esc(q.rate_class)}).</p>`); }
        catch (err) { toast(err.message, 'bad'); } }));
  },
  async 'My bookings'() {
    const [res, bal, L] = await Promise.all([sel('reservations', 'id,venue,event_name,during,status,status_reason,quote,waived', q => q.order('created_at', { ascending: false })), sel('reservation_balances', '*'), lookups()]);
    const B = Object.fromEntries(bal.map(b => [b.reservation, b]));
    main().innerHTML = head('My bookings', 'Your requests and what you owe. You can cancel anything not yet held.') +
      table(res, [{ h: 'Event', html: r => `<b>${esc(r.event_name)}</b>` }, { h: 'Venue', v: r => L.vname(r.venue) }, { h: 'When', v: slot }, { h: 'Total', num: true, v: r => money(r.quote?.total, true) },
        { h: 'Balance', num: true, v: r => money(B[r.id]?.balance, true) }, { h: 'Status', html: r => status(r.status) + (r.status_reason ? `<div class="small muted">${esc(r.status_reason)}</div>` : '') },
        { h: '', html: r => /Requested|Approved/.test(r.status) ? `<button class="ghost sm" data-cx="${r.id}">Cancel</button>` : '' }], { empty: 'No bookings yet. Request one on Book a venue.' });
    bind('[data-cx]', 'click', (e, b) => { const r = res.find(x => x.id === b.dataset.cx), paid = +B[r.id]?.paid || 0;
      formDialog(`Cancel ${r.event_name}?`, [{ name: 'why', label: 'Reason (optional)', full: true }], 'Cancel the booking', f => act('cancel_reservation', { p_id: r.id, p_reason: f.why || null }, 'Cancelled'),
        `${slot(r)} is given up, and someone else can book it. This can’t be undone.${paid ? ` You paid ${money(paid, true)}: Facility Rentals decides what goes back, and you see it here.` : ''}`); });
  },
};
export default pages;
