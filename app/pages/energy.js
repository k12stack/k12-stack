// Energy Management Stack, phase 1 (0163). The command center shows what needs attention, most important first, with the
// evidence behind each item. Every screen reads a server function; the browser never reads an energy table.
// This stack monitors and recommends. Nothing here writes to building equipment.
import { zone } from '../today.js';
import { main, esc, stackOn, day, when, money, num, rpc, act, head, card, kpis, table, status, pill, bind, bar, openDialog, formDialog, fileDocument, toast, noAccess, share, belongsTo } from '../ui.js';
import { saveCsv } from '../csv.js';
import '../energy-style.js';

const soft = async (p, d) => { try { const v = await p; return v ?? d; } catch { return d; } };
const go = (v, n) => `<a href="#/energy/${v}">${n}</a>`;
const COMMODITIES = [{ value: 'electricity', label: 'Electricity' }, { value: 'natural_gas', label: 'Natural gas' }, { value: 'water', label: 'Water' }, { value: 'propane', label: 'Propane' },
  { value: 'steam', label: 'Steam' }, { value: 'chilled_water', label: 'Chilled water' }, { value: 'other', label: 'Other' }];
const commodity = c => COMMODITIES.find(x => x.value === c)?.label || c;
const KIND = { overnight: 'Overnight use', weekend: 'Weekend use', missing_data: 'Silent meter', bill_jump: 'Bill above usual', missing_bill: 'Bill not received', bill_duplicate: 'Possible duplicate',
  bill_overlap: 'Days billed twice', bill_gap: 'Days not billed', bill_estimated: 'Estimated reading', bill_math: 'Lines do not add up', bill_late_fee: 'Late fee', bill_rate: 'Cost per unit', bill_demand: 'Demand', bill_meter: 'Bill against meter',
  equip_no_data: 'Equipment silent', equip_after_hours: 'Running overnight', simultaneous_heat_cool: 'Heating and cooling', zone_off_setpoint: 'Off setpoint', sensor_stuck: 'Stuck sensor', over_budget: 'Over budget', drift: 'Creeping up' };
const SEV = { Critical: 'bad', High: 'bad', Medium: 'warn', Low: '' };
const SAMPLE = pill('Sample data', 'warn');
const seeIt = i => i.storage_path ? ' <button type="button" class="ghost sm" id="seebill">Open the document</button>' : '';
const sampleNote = 'These meters and bills come from a simulator, not from a utility or a building. They are sample data.';

// One meter's load by hour. Hours with no reading are drawn as a gap and named; they are never joined up or shown as zero.
function profileChart(p) {
  const hrs = p?.hours || [], W = 720, H = 220, L = 52, R = 12, T = 14, B = 34;
  if (!hrs.length) return '<p class="muted">No readings for this meter.</p>';
  const vals = hrs.map(h => h.v == null ? null : +h.v), max = Math.max(1, ...vals.filter(v => v != null));
  const x = i => L + (W - L - R) * (i / Math.max(1, hrs.length - 1)), y = v => T + (H - T - B) * (1 - v / max);
  let path = '', gaps = '', open = false, gapStart = null;
  vals.forEach((v, i) => {
    if (v == null) { if (gapStart == null) gapStart = i; open = false; return; }
    if (gapStart != null) { gaps += `<rect x="${x(gapStart - 0.5)}" y="${T}" width="${x(i - 0.5) - x(gapStart - 0.5)}" height="${H - T - B}" fill="var(--warning-subtle)"/>`; gapStart = null; }
    path += `${open ? 'L' : 'M'}${x(i).toFixed(1)} ${y(v).toFixed(1)} `; open = true;
  });
  if (gapStart != null) gaps += `<rect x="${x(gapStart - 0.5)}" y="${T}" width="${x(hrs.length - 1) - x(gapStart - 0.5)}" height="${H - T - B}" fill="var(--warning-subtle)"/>`;
  const days = hrs.map((h, i) => ({ i, d: new Date(h.t) })).filter(o => o.d.getHours() === 0);
  const missing = vals.filter(v => v == null).length;
  return `<svg viewBox="0 0 ${W} ${H}" role="img" aria-label="Hourly use for meter ${esc(p.meter)}" style="width:100%;height:auto">
    ${gaps}
    ${[0, 0.5, 1].map(f => `<line x1="${L}" x2="${W - R}" y1="${y(max * f)}" y2="${y(max * f)}" stroke="var(--line)"/><text x="${L - 6}" y="${y(max * f) + 4}" text-anchor="end" font-size="11" fill="currentColor">${num(Math.round(max * f))}</text>`).join('')}
    ${days.map(o => `<line x1="${x(o.i)}" x2="${x(o.i)}" y1="${T}" y2="${H - B}" stroke="var(--line)"/><text x="${x(o.i) + 3}" y="${H - B + 14}" font-size="11" fill="currentColor">${esc(o.d.toLocaleDateString('en-US', { weekday: 'short', month: 'numeric', day: 'numeric' }))}</text>`).join('')}
    <path d="${path}" fill="none" stroke="var(--viz-1)" stroke-width="1.75" stroke-linejoin="round"/>
    <text x="${L}" y="${H - 4}" font-size="11" fill="currentColor">${esc(p.unit)} an hour${missing ? ` · shaded: ${missing} hour${missing === 1 ? '' : 's'} with no reading` : ''}</text></svg>`;
}

const evidenceRows = ev => Object.entries(ev || {}).map(([k, v]) => `<dt>${esc(k.replace(/_/g, ' '))}</dt><dd>${esc(/^\d{4}-\d\d-\d\dT/.test(String(v)) ? when(v) : v)}</dd>`).join('');

async function showEvidence(x) {
  const p = x.meter_id ? await soft(rpc('meter_profile', { p_meter: x.meter_id, p_days: 10 }), null) : null;
  openDialog(x.title, `${x.sample ? `<p>${SAMPLE} ${esc(sampleNote)}</p>` : ''}
    <p>${esc(x.description)}</p>
    ${p ? profileChart(p) : ''}
    <dl class="facts"><dt>Likely cause</dt><dd>${esc(x.likely_cause || 'Not known')}</dd><dt>Recommended next step</dt><dd>${esc(x.recommended_action || '')}</dd>
      <dt>Estimated cost a month</dt><dd>${x.est_monthly_cost != null ? esc(money(x.est_monthly_cost)) + (x.evidence?.actual ? ' (as billed)' : ' (an estimate, not a saving)') : 'Not estimated: this account has no bills to take a rate from'}</dd>
      <dt>Confidence</dt><dd>${Math.round(x.confidence * 100)}%</dd><dt>First seen</dt><dd>${esc(when(x.first_seen))}</dd>${evidenceRows(x.evidence)}</dl>
    <p class="small muted">Found by a rule on this meter's own history. A person decides what to do; nothing is changed at the building from here.</p>`);
}

const pages = {
  async 'Command center'() {
    const o = await soft(rpc('energy_command_center'), null);
    if (!o) { noAccess('Energy command center', belongsTo('Energy Management')); return; }
    const only = decodeURIComponent(location.hash.split('?site=')[1] || '');
    const all = o.exceptions || [], ex = only ? all.filter(x => x.site === only) : all;
    const elec = (o.use || []).find(u => u.commodity === 'electricity');
    const chg = v => v == null ? 'Not enough history to compare' : `${v > 0 ? 'Up' : 'Down'} ${Math.abs(v)}% on the 30 days before`;
    const yoy = +o.cost_prior_12m ? Math.round((o.cost_12m / o.cost_prior_12m - 1) * 100) : null;
    main().innerHTML = head('Energy command center', `What needs attention across the district, most important first. ${o.sample ? SAMPLE + ' ' + esc(sampleNote) : ''}`,
      o.can_run ? '<button id="run">Run the checks now</button>' : '') +
      kpis([{ label: 'Need attention', value: go('command-center', all.length), tone: all.length ? 'warn' : 'ok', sub: all.filter(x => SEV[x.severity] === 'bad').length + ' high' },
        { label: 'Estimated cost of open problems', value: go('command-center', esc(money(o.est_monthly_at_risk))), sub: 'a month, if nothing changes. An estimate.' },
        { label: 'Utility cost, last 12 months', value: go('bills', esc(money(o.cost_12m))), sub: yoy == null ? 'No earlier year on file to compare' : `${yoy > 0 ? 'Up' : 'Down'} ${Math.abs(yoy)}% on the year before` },
        { label: 'Electricity, last 30 days', value: go('accounts-and-meters', elec ? `${esc(num(elec.last_30))} ${esc(elec.unit)}` : 'No readings'), sub: elec ? chg(elec.change_pct) : '' },
        { label: 'Peak demand, last 30 days', value: go('accounts-and-meters', o.peak_demand?.value != null ? esc(num(o.peak_demand.value)) + ' kW' : 'No readings'), sub: o.peak_demand?.at ? esc(when(o.peak_demand.at)) : '' },
        { label: 'Interval meters reporting', value: go('accounts-and-meters', `${o.meters?.reporting ?? 0} of ${o.meters?.interval ?? 0}`), tone: (o.meters?.reporting ?? 0) < (o.meters?.interval ?? 0) ? 'warn' : 'ok' }]) +
      card(only ? `Needs attention at ${only}` : 'Needs attention', (only ? `<p class="small"><a href="#/energy/command-center">Show every campus</a></p>` : '') +
        (ex.length ? ex.map(x => `<div class="exc" data-x="${esc(x.id)}">
          <div class="excscore ${SEV[x.severity]}" title="Priority, 0 to 100: money, severity and age, scaled by confidence">${x.priority}</div>
          <div class="excbody"><div><b>${esc(x.title)}</b> ${pill(x.severity, SEV[x.severity])} ${pill(KIND[x.kind] || x.kind)} ${x.status !== 'Open' ? status(x.status) : ''} ${x.sample ? SAMPLE : ''}</div>
            <div class="small">${esc(x.description)}</div>
            <div class="small"><b>Likely cause:</b> ${esc(x.likely_cause || 'Not known')} <b>Next step:</b> ${esc(x.recommended_action || '')}</div>
            <div class="small muted">${esc(x.site || 'District')}${x.meter ? ' · meter ' + esc(x.meter) : ''}${x.equipment ? ' · ' + esc(x.equipment) : ''} · ${x.est_monthly_cost != null ? (x.evidence?.actual ? esc(money(x.est_monthly_cost)) + ' billed' : 'about ' + esc(money(x.est_monthly_cost)) + ' a month (estimate)') : 'cost not estimated'} · confidence ${Math.round(x.confidence * 100)}%${x.assigned_to ? ' · with ' + esc(x.assigned_to) : ''}</div></div>
          <div class="excact"><button class="sm" data-ev="${esc(x.id)}">Evidence</button>${o.can_work ? `${x.status === 'Open' ? ` <button class="sm" data-ack="${esc(x.id)}">Acknowledge</button>` : ''} <button class="sm primary" data-close="${esc(x.id)}">Close</button>` : ''}</div></div>`).join('')
          : `<p class="muted">Nothing is open from the last check. ${o.can_run ? 'Press Run the checks now to look again.' : 'Energy Management runs the checks.'}</p>`)) +
      card('Campuses', `<div class="tiles">${(o.sites || []).map(s => `<a class="tile ${s.worst >= 60 ? 'thigh' : s.open ? 'topen' : ''}" href="#/energy/command-center?site=${encodeURIComponent(s.label)}">
          <b>${esc(s.label)}</b><span>${s.open ? `${s.open} open · ${+s.at_risk ? 'about ' + esc(money(s.at_risk)) + ' a month (estimate)' : 'cost not estimated'}` : 'Nothing open'}</span>
          <span class="small">${s.eui != null ? `${esc(s.eui)} kBtu per sq ft a year` : esc(s.eui_why || 'No floor area')}${s.cost_per_sqft != null ? ` · ${esc(money(s.cost_per_sqft, true))} per sq ft` : ''}</span></a>`).join('') || '<p class="muted">No sites set up yet. Add them on Accounts and meters.</p>'}</div>
        <p class="small muted">Energy use per square foot is the last 30 days of interval data, scaled to a year. A submeter is not added on top of the meter above it. Colour follows the highest-priority open item; the words say the same.</p>`) +
      card('Cost by utility, last 12 months', table(o.cost_by_commodity || [], [{ h: 'Utility', v: c => commodity(c.commodity) }, { h: 'Cost', num: true, html: c => go('bills', esc(money(c.cost))) },
        { h: 'Share', html: c => share(c.cost, o.cost_12m, 101) }], { empty: 'No bills entered yet.', search: false }));
    bind('#run', 'click', () => act('run_energy_detectors', {}, r => `Checked. ${r.raised_or_refreshed} item${r.raised_or_refreshed === 1 ? '' : 's'} open or refreshed.`));
    bind('[data-ev]', 'click', (e, b) => showEvidence(all.find(x => x.id === b.dataset.ev)));
    bind('[data-ack]', 'click', (e, b) => act('work_energy_exception', { p_id: b.dataset.ack, p_status: 'Acknowledged' }, 'Acknowledged'));
    bind('[data-close]', 'click', (e, b) => formDialog('Close this item', [
      { name: 'status', label: 'Outcome', type: 'select', options: [{ value: 'Resolved', label: 'Resolved: the problem was fixed' }, { value: 'Dismissed', label: 'Dismissed: this is expected, not a problem' }, { value: 'In progress', label: 'Still being worked' }], value: 'Resolved' },
      { name: 'note', label: 'What was done, or why it is not a problem', type: 'textarea', required: true, full: true }], 'Save',
      f => act('work_energy_exception', { p_id: b.dataset.close, p_status: f.status, p_note: f.note }, 'Saved'), 'If the problem comes back it will be raised again.'));
  },

  async 'Accounts and meters'() {
    const [o, src] = await Promise.all([soft(rpc('energy_accounts_overview'), null), soft(rpc('energy_data_sources'), null)]);
    if (!o) { noAccess('Accounts and meters', belongsTo('Energy Management')); return; }
    const meters = (o.accounts || []).flatMap(a => (a.meters || []).map(m => ({ ...m, account_number: a.account_number, commodity: a.commodity })));
    const sample = meters.some(m => m.source === 'simulated');
    main().innerHTML = head('Accounts and meters', `Providers, buildings, utility accounts and the meters under them. A meter can serve more than one building. ${sample ? SAMPLE : ''}`,
      o.can_setup ? '<button id="np">Add a provider</button> <button id="ns">Add a building</button> <button id="na">Add an account</button> <button class="primary" id="nm">Add a meter</button>' : '') +
      (src?.allowed ? card('Where these numbers come from', kpis([{ label: 'Real meters', value: num(src.meters), sub: `${num(src.meters_read)} with readings` },
        { label: 'Real bills', value: go('bills', num(src.bills)), sub: src.last_bill ? `through ${esc(day(src.last_bill))}` : 'none yet' },
        { label: 'Last real reading', value: src.last_reading ? esc(when(src.last_reading)) : 'None yet' },
        ...(src.demo ? [{ label: 'Simulated, demo only', value: num(src.sample_meters + src.sample_bills), tone: 'warn', sub: `${num(src.sample_meters)} meters, ${num(src.sample_bills)} bills` }] : [])]) +
        `<p>${src.demo ? `${SAMPLE} A demo district shows simulated meters and bills. A real district never does: they can't be entered there, and none is shown.` : esc(src.next)}
        ${src.can_enter ? '<a href="#/energy/import">Load meters, readings and bills from a sheet</a>.' : ''}</p>`) : '') +
      card('Utility accounts', table(o.accounts || [], [{ h: 'Account', html: a => `<b>${esc(a.account_number)}</b><div class="small muted">${esc(a.provider)}${a.service_address ? ' · ' + esc(a.service_address) : ''}</div>` },
        { h: 'Utility', v: a => commodity(a.commodity) }, { h: 'Rate', v: a => a.rate_name || '' },
        { h: 'Billed rate', num: true, v: a => a.rate != null ? `$${a.rate} a unit` : 'No bills yet' }, { h: 'Last bill ends', v: a => a.last_bill ? day(a.last_bill) : 'None' },
        { h: 'Meters', num: true, v: a => (a.meters || []).length }, { h: 'Status', html: a => status(a.status) }], { empty: 'No utility accounts yet. Add one, or load them on Import.' })) +
      card('Meters', table(meters, [{ h: 'Meter', html: m => `<b>${esc(m.meter_number)}</b>${m.name ? `<div class="small muted">${esc(m.name)}</div>` : ''}` },
        { h: 'Account', k: 'account_number' }, { h: 'Unit', k: 'unit' }, { h: 'Under', v: m => m.under || '' },
        { h: 'Serves', v: m => (m.serves || []).map(s => `${s.site}${+s.share < 1 ? ' ' + Math.round(s.share * 100) + '%' : ''}`).join(', ') },
        { h: 'Data', html: m => m.source === 'simulated' ? SAMPLE : esc(m.interval_minutes ? `${m.interval_minutes}-minute, ${m.source.replace('_', ' ')}` : 'Bills only') },
        { h: 'Last reading', v: m => m.last_reading ? when(m.last_reading) : m.interval_minutes ? 'None yet' : '' },
        { h: '', html: m => m.interval_minutes ? `<button class="sm" data-prof="${esc(m.id)}">Load profile</button>` : '' }], { empty: 'No meters yet.' })) +
      card('Buildings', table(o.sites || [], [{ h: 'Campus', k: 'campus' }, { h: 'Building', k: 'name' }, { h: 'Floor area (sq ft)', num: true, v: s => s.floor_area != null ? num(s.floor_area) : '' },
        { h: 'Built', v: s => s.year_built || '' }, { h: 'Students', num: true, v: s => s.students != null ? num(s.students) : '' }], { empty: 'No buildings yet.', download: false })) +
      card('Providers', table(o.providers || [], [{ h: 'Provider', k: 'name' }, { h: 'Supplies', v: p => (p.commodities || []).map(commodity).join(', ') }, { h: 'Paid as vendor', v: p => p.vendor_key || '' }, { h: 'Phone', v: p => p.phone || '' }], { empty: 'No providers yet.', search: false, download: false }));
    bind('[data-prof]', 'click', async (e, b) => { const m = meters.find(x => x.id === b.dataset.prof); const p = await soft(rpc('meter_profile', { p_meter: m.id, p_days: 14 }), null);
      openDialog(`Meter ${m.meter_number}: the last 14 days`, (p?.sample ? `<p>${SAMPLE} ${esc(sampleNote)}</p>` : '') + profileChart(p)); });
    bind('#np', 'click', () => formDialog('Add a provider', [{ name: 'name', label: 'Name', required: true }, stackOn('business_office') ? { name: 'vendor', label: 'Vendor key in Business and Finance', help: 'Optional. Links bills to the vendor that is paid.' }
      : { name: 'vendor', label: 'Vendor number in your finance program', help: 'Optional. It goes in the file of bills to pay.' }, { name: 'phone', label: 'Phone' }],
      'Save', f => act('save_utility_provider', { p_name: f.name, p_vendor_key: f.vendor || null, p_phone: f.phone || null }, 'Provider saved')));
    bind('#ns', 'click', () => formDialog('Add a building', [{ name: 'loc', label: 'Campus or site', type: 'select', options: (o.locations || []).map(l => ({ value: l.key, label: l.name })) },
      { name: 'name', label: 'Building name', value: 'Main building', required: true }, { name: 'sqft', label: 'Floor area (sq ft)', type: 'number', min: 1 }, { name: 'year', label: 'Year built', type: 'number' }, { name: 'students', label: 'Students', type: 'number', min: 0 }],
      'Save', f => act('save_energy_site', { p_location_key: f.loc, p_name: f.name, p_floor_area_sqft: f.sqft || null, p_year_built: f.year || null, p_students: f.students || null }, 'Building saved')));
    bind('#na', 'click', () => formDialog('Add a utility account', [{ name: 'prov', label: 'Provider', type: 'select', options: (o.providers || []).map(p => p.name) }, { name: 'num', label: 'Account number', required: true },
      { name: 'com', label: 'Utility', type: 'select', options: COMMODITIES, value: 'electricity' }, { name: 'addr', label: 'Service address' }, { name: 'rate', label: 'Rate or tariff name', help: 'As printed on the bill.' },
      { name: 'cycle', label: 'Days between bills', type: 'number', value: 30, min: 7 }, { name: 'ledger', label: 'Account code', help: `Optional. The budget line these bills are paid from${stackOn('business_office') ? '' : ', as your finance program writes it'}.` }],
      'Save', f => act('save_utility_account', { p_provider: f.prov, p_account_number: f.num, p_commodity: f.com, p_service_address: f.addr || null, p_rate_name: f.rate || null, p_cycle_days: +f.cycle || 30, p_ledger_account: f.ledger || null }, 'Account saved')));
    bind('#nm', 'click', () => formDialog('Add a meter', [{ name: 'acct', label: 'Utility account', type: 'select', options: (o.accounts || []).map(a => ({ value: a.account_number, label: `${a.account_number} · ${a.provider}` })) },
      { name: 'num', label: 'Meter number', required: true }, { name: 'name', label: 'What it measures' }, { name: 'unit', label: 'Unit', value: 'kWh', required: true, help: 'kWh, therm, gal, and so on.' },
      { name: 'mult', label: 'Multiplier', type: 'number', value: 1, step: 'any' }, { name: 'int', label: 'Interval data', type: 'select', blank: 'None: bills only', options: [{ value: '15', label: 'Every 15 minutes' }, { value: '30', label: 'Every 30 minutes' }, { value: '60', label: 'Hourly' }] },
      { name: 'site', label: 'Building it serves', type: 'select', blank: 'Set later', options: (o.sites || []).map(s => ({ value: s.name + '|' + s.location_key, label: `${s.campus} · ${s.name}` })) },
      { name: 'parent', label: 'Sits under meter', type: 'select', blank: 'None: it is a main meter', options: meters.map(m => m.meter_number) }],
      'Save', f => { const [sn, lk] = (f.site || '').split('|');
        return act('save_meter', { p_account_number: f.acct, p_meter_number: f.num, p_unit: f.unit, p_sites: sn ? [{ site: sn, location: lk, share: 1 }] : [], p_name: f.name || null, p_multiplier: +f.mult || 1,
          p_interval_minutes: f.int ? +f.int : null, p_source: f.int ? 'file' : 'manual', p_parent_meter: f.parent || null }, 'Meter saved'); },
      'To split a meter between buildings, load it on Import with each building and its share.'));
  },

  async 'Bills'() {
    const o = await soft(rpc('energy_bills_overview'), null);
    if (!o) { noAccess('Utility bills', belongsTo('Energy Management')); return; }
    const fin = o.pays_here ?? stackOn('business_office');
    const toPay = (o.bills || []).filter(b => b.status === 'Payment requested');
    const bills = o.bills || [], intake = o.intake || [], expected = o.expected || [], late = expected.filter(e => +e.days_late > 0);
    const acctOpts = (o.accounts || []).map(a => ({ value: a.account_number, label: `${a.account_number} · ${a.provider}` }));
    const want = decodeURIComponent(location.hash.split('?s=')[1] || '');
    const rows = want ? bills.filter(b => b.status === want) : bills;
    const openF = b => (b.findings || []).filter(f => f.status !== 'Resolved' && f.status !== 'Dismissed');
    main().innerHTML = head('Utility bills', `Bills come in, are checked against the account's own history, and ${fin ? 'go to Business and Finance as a requisition when a person sends them' : 'wait in a file for your finance office when a person marks them ready'}. Nothing is paid from here. ${bills.some(b => b.source === 'simulated') ? SAMPLE : ''}`,
      (!fin && toPay.length ? '<button id="topay">Download bills to pay</button> ' : '') + (o.can_enter ? '<button id="nr">Load meter readings</button> <button id="up">Upload a bill</button> <button class="primary" id="nb">Enter a bill</button>' : '')) +
      kpis([{ label: 'Documents waiting to be keyed', value: `<a href="#/energy/bills" data-jump="intake">${intake.length}</a>`, tone: intake.length ? 'warn' : 'ok' },
        { label: 'Bills not yet received', value: `<a href="#/energy/bills" data-jump="expected">${late.length}</a>`, tone: late.length ? 'bad' : 'ok', sub: 'past their usual cycle' },
        { label: 'Flagged for review', value: go('bills?s=Flagged', bills.filter(b => b.status === 'Flagged').length), tone: bills.some(b => b.status === 'Flagged') ? 'warn' : 'ok' },
        { label: fin ? 'Sent for payment' : 'Waiting to be paid', value: go('bills?s=Payment requested', toPay.length) },
        { label: 'Entered in 30 days', value: go('bills', esc(money(o.month?.amount))), sub: `${o.month?.received ?? 0} bills` }]) +
      (intake.length ? `<div id="intake">${card('Documents waiting to be keyed', table(intake, [{ h: 'Document', html: i => `<b>${esc(i.file_name || i.document)}</b><div class="small muted">Received ${esc(day(i.received_at))}${i.received_by ? ' by ' + esc(i.received_by) : ''}</div>` },
        { h: 'Fields', html: i => i.proposed_by === 'agent' ? pill('Proposed by the agent', 'warn') + ' <span class="small">Check every field against the document.</span>' : i.proposed_by ? 'Started by a person' : 'Not started' },
        { h: '', html: i => `${i.storage_path ? `<button class="sm" data-open="${esc(i.id)}" aria-label="Open ${esc(i.file_name || i.document)}">Open</button> ` : '<span class="small muted">No copy of the file is stored.</span> '}` + (o.can_enter ? `<button class="sm primary" data-key="${esc(i.id)}">Check and enter</button> <button class="sm" data-rej="${esc(i.id)}">Not a bill</button>` : '') }], { search: false }))}</div>` : '') +
      `<div id="expected">${card('When each bill is expected', table(expected, [{ h: 'Account', html: e => `<b>${esc(e.account_number)}</b><div class="small muted">${esc(e.provider)}</div>` }, { h: 'Utility', v: e => commodity(e.commodity) },
        { h: 'Last bill ends', v: e => day(e.last_bill_ends) }, { h: 'Billed about every', v: e => `${e.cycle_days} days` }, { h: 'Next expected by', v: e => day(e.expected_by) },
        { h: 'Status', html: e => (+e.days_late > 0 ? pill(`${e.days_late} days late`, 'bad') : pill('On time', 'ok')) + (e.sample ? ' ' + SAMPLE : '') }], { empty: 'Enter one bill for an account and its next one is watched for.' }))}</div>` +
      card(want ? `Bills: ${want}` : 'Bills', (want ? '<p class="small"><a href="#/energy/bills">Show all</a></p>' : '') + table(rows, [
        { h: 'Account', html: b => `<b>${esc(b.account_number)}</b><div class="small muted">${esc(b.provider)}${b.invoice_number ? ' · ' + esc(b.invoice_number) : ''}</div>` },
        { h: 'Service period', v: b => `${day(b.period_start)} to ${day(b.period_end)}` }, { h: 'Use', num: true, v: b => b.usage != null ? num(b.usage) : '' }, { h: 'Demand', num: true, v: b => b.demand != null ? num(b.demand) : '' },
        { h: 'Amount', num: true, v: b => money(b.amount, true) },
        { h: 'Status', html: b => status(!fin && b.status === 'Payment requested' ? 'Waiting to be paid' : b.status) + (b.payment_reference ? ` <span class="small">${esc(b.payment_reference)}, ${esc(day(b.paid_on))}</span>` : '') + (b.requisition ? ` <span class="small">${esc(b.requisition)}</span>` : '') + (b.estimated_read ? ' ' + pill('Estimated read', 'warn') : '') + (b.source === 'simulated' ? ' ' + SAMPLE : '') },
        { h: 'Checks', html: b => (b.findings || []).length ? `<button class="sm" data-find="${esc(b.id)}">${openF(b).length ? openF(b).length + ' to look at' : 'Reviewed'}</button>` : '<span class="small muted">Nothing found</span>' },
        { h: '', html: b => b.status === 'Paid' ? '' : b.status === 'Payment requested' ? (!fin && o.can_request ? `<button class="sm primary" data-paid="${esc(b.id)}">Record the payment</button>` : '') : [o.can_enter ? `<button class="sm" data-lines="${esc(b.id)}">Lines</button>` : '',
            b.status === 'Flagged' && o.can_review && b.entered_by !== o.me ? `<button class="sm" data-review="${esc(b.id)}">Review</button>` : '',
            b.status !== 'Flagged' && o.can_request ? (b.ready ? `<button class="sm primary" data-pay="${esc(b.id)}">${fin ? 'Send for payment' : 'Ready to pay'}</button>` : '<span class="small muted">Needs a vendor and an account code</span>') : ''].filter(Boolean).join(' ') }],
        { empty: 'No bills yet. Enter one, upload one, or load a year of history on Import.' }));
    const bill = id => bills.find(b => b.id === id);
    bind('[data-jump]', 'click', (e, a) => { e.preventDefault(); document.getElementById(a.dataset.jump)?.scrollIntoView({ behavior: 'smooth' }); });
    const billFields = (v = {}) => [{ name: 'account_number', label: 'Utility account', type: 'select', options: acctOpts, value: v.account_number },
      { name: 'invoice_number', label: 'Invoice number', value: v.invoice_number }, { name: 'period_start', label: 'Service from', type: 'date', required: true, value: v.period_start }, { name: 'period_end', label: 'Service to', type: 'date', required: true, value: v.period_end },
      { name: 'amount', label: 'Amount due ($)', type: 'number', step: '0.01', min: 0, required: true, value: v.amount }, { name: 'usage', label: 'Use', type: 'number', step: 'any', min: 0, value: v.usage },
      { name: 'demand', label: 'Billed demand', type: 'number', step: 'any', min: 0, value: v.demand }, { name: 'due_on', label: 'Due date', type: 'date', value: v.due_on },
      { name: 'est', label: 'Reading', type: 'select', options: [{ value: '', label: 'Actual reading' }, { value: 'y', label: 'Estimated by the utility' }], value: v.estimated_read ? 'y' : '' }];
    bind('#nb', 'click', () => formDialog('Enter a bill', billFields(), 'Save',
      f => act('enter_utility_bill', { p_account_number: f.account_number, p_period_start: f.period_start, p_period_end: f.period_end, p_amount: +f.amount, p_usage: f.usage === '' ? null : +f.usage, p_demand: f.demand === '' ? null : +f.demand,
        p_invoice_number: f.invoice_number || null, p_due_on: f.due_on || null, p_estimated_read: !!f.est }, r => r.findings ? `Bill entered. ${r.findings} thing${r.findings === 1 ? '' : 's'} to look at.` : 'Bill entered. Nothing unusual found.'),
      'Entering a bill does not pay it. It is checked at once against this account\'s earlier bills.'));
    bind('#up', 'click', () => formDialog('Upload a bill', [{ name: 'file', label: 'The bill (PDF or image)', type: 'file', accept: 'application/pdf,image/*', required: true, full: true }], 'Upload',
      async f => { try { const d = await fileDocument(f.file, { title: f.file.name, kind: 'utility_bill' }); await act('receive_bill_document', { p_document: d.id, p_file_name: f.file.name }, 'Received. It is waiting to be keyed.'); } catch (e) { toast(e.message, 'bad'); } },
      'The document is filed once. The same file a second time is refused, so a bill is not entered twice.'));
    const openBill = async i => (await import('../shared-screen.js')).openFile({ path: i.storage_path });
    bind('[data-open]', 'click', (e, b) => openBill(intake.find(x => x.id === b.dataset.open)));
    bind('[data-key]', 'click', (e, b) => { const i = intake.find(x => x.id === b.dataset.key);
      formDialog(`Check and enter: ${i.file_name || i.document}`, billFields(i.proposed || {}), 'Confirm and enter',
        f => act('confirm_bill_intake', { p_intake: i.id, p_fields: { account_number: f.account_number, invoice_number: f.invoice_number, period_start: f.period_start, period_end: f.period_end, amount: f.amount, usage: f.usage, demand: f.demand,
          due_on: f.due_on, estimated_read: !!f.est, lines: i.proposed?.lines || [] } }, r => +r.findings ? `Bill entered. ${r.findings} thing${+r.findings === 1 ? '' : 's'} to look at.` : 'Bill entered. Nothing unusual found.'),
        i.proposed_by === 'agent' ? 'These values were proposed by the agent from the document. You are confirming them: check each one.' + seeIt(i) : 'Key the values from the document.' + seeIt(i));
      bind('#seebill', 'click', () => openBill(i)); });
    bind('[data-rej]', 'click', (e, b) => formDialog('Not a bill', [{ name: 'note', label: 'Why', type: 'textarea', required: true, full: true }], 'Reject', f => act('reject_bill_intake', { p_intake: b.dataset.rej, p_note: f.note }, 'Rejected')));
    bind('[data-find]', 'click', (e, x) => { const b = bill(x.dataset.find);
      openDialog(`Checks on ${b.account_number}, ${day(b.period_start)} to ${day(b.period_end)}`, table(b.findings, [{ h: 'Finding', html: f => `<b>${esc(f.title)}</b><div class="small">${esc(f.description)}</div>` },
        { h: 'Cost', num: true, v: f => f.est != null ? money(f.est) : '' }, { h: 'Status', html: f => status(f.status) }], { search: false }) +
        (b.lines?.length ? `<h3>Lines</h3>` + table(b.lines, [{ h: 'Kind', v: l => l.kind.replace('_', ' ') }, { h: 'Description', v: l => l.description || '' }, { h: 'Amount', num: true, v: l => money(l.amount, true) }], { search: false }) : '') +
        (b.review_note ? `<p><b>Review:</b> ${esc(b.review_note)}</p>` : '') + '<p class="small muted">Each check compares the bill with this account\'s earlier bills, its own lines, or the district\'s meter data. A cost is an estimate unless it says it was billed.</p>'); });
    bind('[data-lines]', 'click', (e, x) => { const b = bill(x.dataset.lines);
      formDialog('Bill lines', [{ name: 'lines', label: 'One a line: kind, description, amount', type: 'textarea', full: true, value: (b.lines || []).map(l => `${l.kind}, ${l.description || ''}, ${l.amount}`).join('\n'),
        help: 'Kinds: energy, demand, delivery, fuel, tax, fee, late_fee, credit, other. For example: late_fee, Late payment charge, 45.00' }], 'Save',
        f => act('set_bill_lines', { p_bill: b.id, p_lines: f.lines.split(/\n/).map(l => l.trim()).filter(Boolean).map(l => { const p = l.split(',').map(s => s.trim()); return { kind: p[0], description: p.slice(1, -1).join(', '), amount: p.at(-1) }; }) },
          r => r.findings ? `Saved. ${r.findings} thing${r.findings === 1 ? '' : 's'} to look at.` : 'Saved'), `Amount due: ${esc(money(b.amount, true))}. Lines that do not add up to it are flagged.`); });
    bind('[data-review]', 'click', (e, x) => formDialog('Review this bill', [{ name: 'note', label: 'What you checked and what you found', type: 'textarea', required: true, full: true }], 'Mark reviewed',
      f => act('review_utility_bill', { p_bill: x.dataset.review, p_note: f.note }, 'Reviewed. It can now be sent for payment.'), 'The person who entered a bill cannot review it.'));
    bind('#topay', 'click', () => saveCsv('utility-bills-to-pay.csv', [['provider', b => b.provider], ['vendor_number', b => b.vendor_key], ['account_number', b => b.account_number], ['service_address', b => b.service_address], ['invoice_number', b => b.invoice_number],
      ['period_start', b => b.period_start], ['period_end', b => b.period_end], ['usage', b => b.usage], ['demand', b => b.demand], ['amount', b => b.amount], ['due_on', b => b.due_on], ['ledger_account', b => b.ledger_account]], toPay));
    bind('[data-paid]', 'click', (e, x) => { const b = bill(x.dataset.paid);
      formDialog('Record the payment', [{ name: 'r', label: 'Check, voucher or payment number', required: true }, { name: 'd', label: 'Paid on', type: 'date', required: true, value: new Date().toLocaleDateString('en-CA', { timeZone: zone.tz }) }], 'Mark it paid',
        f => act('record_bill_paid', { p_bill: b.id, p_reference: f.r, p_paid_on: f.d, p_amount: null }, 'Marked paid'), `Your finance office paid ${esc(money(b.amount, true))} to ${esc(b.provider)}. To record many at once, load Utility bills paid on Import.`); });
    bind('[data-pay]', 'click', (e, x) => { const b = bill(x.dataset.pay);
      if (!fin) return act('request_bill_payment', { p_bill: b.id }, 'It is on the list of bills to pay. Download the list for your finance office, then record the payment here.');
      formDialog('Send for payment', [], 'Send the requisition', () => act('request_bill_payment', { p_bill: b.id }, r => `${r.requisition}: ${r.status}`),
        `This files a requisition in Business and Finance for ${esc(money(b.amount, true))} to ${esc(b.provider)}, in your name. Someone else approves it there. Nothing is paid from here.`); });
    bind('#nr', 'click', async () => { const ao = await soft(rpc('energy_accounts_overview'), {}); const meters = (ao.accounts || []).flatMap(a => a.meters || []).filter(m => m.interval_minutes);
      formDialog('Load meter readings', [{ name: 'meter', label: 'Meter', type: 'select', options: meters.map(m => m.meter_number) },
        { name: 'rows', label: 'Readings, one a line: time, value', type: 'textarea', required: true, full: true, help: 'For example: 2026-12-01 14:00, 182.5. A line with no value stops the load; nothing is filled in.' }],
        'Load', f => { const rows = f.rows.split(/\n/).map(l => l.trim()).filter(Boolean).map(l => { const [at, value, demand] = l.split(',').map(s => s.trim()); const d = new Date(at);
            return { at: isNaN(d) ? '' : d.toISOString(), value: value ?? '', demand: demand ?? '' }; });
          if (!rows.length) return toast('Nothing to load.', 'bad');
          return act('load_meter_readings', { p_meter_number: f.meter, p_rows: rows }, r => `${r.loaded} reading${r.loaded === 1 ? '' : 's'} loaded`); }, 'For one meter, a few readings. For many meters or months, use the <a href="#/energy/import">Meter readings sheet</a>.'); });
  },

  async 'Equipment'() {
    const o = await soft(rpc('energy_equipment_overview'), null);
    if (!o) { noAccess('Equipment', belongsTo('Energy Management')); return; }
    const eq = o.equipment || [], conns = o.connections || [], gws = o.gateways || [], un = o.unmapped || [];
    const endpoint = ((typeof window !== 'undefined' && window.K12_CONFIG?.supabaseUrl) || '') + '/functions/v1/energy-gateway';
    const val = p => p.value == null ? 'No reading yet' : `${esc(num(p.value))}${p.unit && p.unit !== 'on/off' ? ' ' + esc(p.unit) : p.unit === 'on/off' ? (+p.value ? ' (on)' : ' (off)') : ''}`;
    main().innerHTML = head('Equipment', `Building equipment read through a gateway inside the district. ${pill('Read only', 'ok')} Nothing on this screen, or anywhere in K12 Stack, can change a setpoint, a schedule or a switch in a building. ${conns.some(c => c.sample) ? SAMPLE : ''}`,
      [o.can_manage ? '<button id="ng">Add a gateway</button> <button id="nc">Add a connection</button>' : '', o.can_setup ? '<button class="primary" id="ne">Add equipment</button>' : ''].join(' ')) +
      kpis([{ label: 'Equipment', value: `<a href="#/energy/equipment" data-jump="eq">${eq.length}</a>` },
        { label: 'With an open fault', value: `<a href="#/energy/command-center">${eq.filter(e => +e.open).length}</a>`, tone: eq.some(e => +e.open) ? 'warn' : 'ok' },
        { label: 'Connections', value: `<a href="#/energy/equipment" data-jump="conn">${conns.length}</a>`, tone: conns.some(c => c.status === 'Error') ? 'bad' : '', sub: conns.filter(c => c.status === 'Error').length + ' with an error' },
        { label: 'Points waiting to be named', value: `<a href="#/energy/equipment" data-jump="un">${un.length}</a>`, tone: un.length ? 'warn' : 'ok' },
        { label: 'Gateways online', value: `<a href="#/energy/equipment" data-jump="gw">${gws.filter(g => g.online).length} of ${gws.filter(g => !g.revoked).length}</a>` }]) +
      `<div id="eq">${card('Equipment', table(eq, [{ h: 'Equipment', html: e => `<b>${esc(e.name)}</b> ${e.sample ? SAMPLE : ''}<div class="small muted">${esc(e.type)}${e.serves ? ' · ' + esc(e.serves) : ''}${e.asset ? ' · asset ' + esc(e.asset) : ''}</div>` },
        { h: 'Building', k: 'site' },
        { h: 'Now', html: e => (e.points || []).length ? e.points.map(p => `<div class="small"><a href="#" data-hist="${esc(p.id)}">${esc(p.role)}</a>: ${val(p)}</div>`).join('') : '<span class="small muted">No points mapped</span>' },
        { h: 'Faults', html: e => +e.open ? go('command-center', pill(`${e.open} open`, 'warn')) : '<span class="small muted">None</span>' }], { empty: 'No equipment yet. Add it here or on Import, then map its points.' }))}</div>` +
      (un.length ? `<div id="un">${card('Points waiting to be named', '<p class="small">A connection found these. Say which equipment each belongs to and what it measures; until then no check uses it.</p>' + table(un, [
        { h: 'Point', html: p => `<b>${esc(p.name || p.address)}</b> ${p.sample ? SAMPLE : ''}<div class="small muted">${esc(p.connection)} · ${esc(p.address)}</div>` },
        { h: 'Last value', v: p => p.value == null ? '' : `${num(p.value)}${p.unit ? ' ' + p.unit : ''}` }, { h: 'Seen', v: p => p.at ? when(p.at) : '' },
        { h: '', html: p => o.can_setup ? `<button class="sm primary" data-map="${esc(p.id)}">Name it</button>` : '' }]))}</div>` : '') +
      `<div id="conn">${card('Connections', table(conns, [{ h: 'Connection', html: c => `<b>${esc(c.name)}</b> ${c.sample ? SAMPLE : ''}<div class="small muted">${esc({ bacnet_ip: 'BACnet/IP', modbus_tcp: 'Modbus TCP', mqtt: 'MQTT', simulator: 'Simulator' }[c.protocol])}${c.address ? ' · ' + esc(c.address) : ''}</div>` },
        { h: 'Gateway', v: c => c.gateway || (c.sample ? 'None needed' : '') }, { h: 'Read every', v: c => c.poll_seconds >= 60 ? `${Math.round(c.poll_seconds / 60)} min` : `${c.poll_seconds} s` },
        { h: 'Status', html: c => (c.sample ? pill('Simulated', 'warn') : status(c.status)) + (c.last_error ? `<div class="small">${esc(c.last_error)}</div>` : '') + (c.last_ok ? `<div class="small muted">Last read ${esc(when(c.last_ok))}</div>` : '') },
        { h: 'Points', num: true, v: c => `${c.points}${+c.unmapped ? ` (${c.unmapped} to name)` : ''}` }], { empty: 'No connections yet.', search: false }))}</div>` +
      `<div id="gw">${card('Gateways', table(gws, [{ h: 'Gateway', html: g => `<b>${esc(g.name)}</b><div class="small muted">${esc(g.host || '')}${g.version ? ' · version ' + esc(g.version) : ''}</div>` },
        { h: 'Status', html: g => g.revoked ? pill('Removed') : g.online ? pill('Online', 'ok') : pill('Not heard from', 'bad') }, { h: 'Last heard', v: g => g.last_seen ? when(g.last_seen) : '' },
        { h: '', html: g => o.can_manage && !g.revoked ? `<button class="sm" data-revoke="${esc(g.id)}">Remove</button>` : '' }],
        { empty: 'No gateway yet. A gateway is a small program the district runs on its own network; see gateway/README.md in the repository.', search: false }))}</div>`;
    bind('[data-jump]', 'click', (e, a) => { e.preventDefault(); document.getElementById(a.dataset.jump)?.scrollIntoView({ behavior: 'smooth' }); });
    bind('[data-hist]', 'click', async (e, a) => { e.preventDefault(); const p = await soft(rpc('point_history', { p_point: a.dataset.hist, p_hours: 72 }), null);
      openDialog(`${p?.meter || 'Point'}: the last three days`, (p?.sample ? `<p>${SAMPLE} This point is on a simulated connection.</p>` : '') + profileChart(p)); });
    bind('#ng', 'click', () => formDialog('Add a gateway', [{ name: 'name', label: 'Where it runs', required: true, full: true, placeholder: 'Founders High mechanical room' }], 'Get a setup code', async f => {
      const r = await rpc('create_gateway_enrollment', { p_name: f.name }).catch(e => (toast(e.message, 'bad'), null)); if (!r) return;
      openDialog('Setup code', `<p>Run the gateway inside the district with this code. It is shown once, works one time, and expires in an hour.</p>
        <dl class="facts"><dt>Code</dt><dd><b>${esc(r.code)}</b></dd><dt>Address</dt><dd>${esc(endpoint)}</dd></dl>
        <p class="small muted">The gateway only reads equipment and only makes outbound calls. Device passwords stay on it and never come here.</p>`); },
      'A gateway is a small program the district runs on its own network. The cloud never reaches into a building.'));
    bind('[data-revoke]', 'click', (e, b) => formDialog('Remove this gateway', [], 'Remove', () => act('revoke_energy_gateway', { p_id: b.dataset.revoke }, 'Removed. Its connections are switched off.'), 'It will be refused from now on. Readings already received are kept.'));
    bind('#nc', 'click', () => formDialog('Add a connection', [{ name: 'name', label: 'Name', required: true, placeholder: 'Founders High BACnet' },
      { name: 'protocol', label: 'Protocol', type: 'select', options: [{ value: 'bacnet_ip', label: 'BACnet/IP' }, { value: 'modbus_tcp', label: 'Modbus TCP' }, { value: 'mqtt', label: 'MQTT' }, ...(o.demo ? [{ value: 'simulator', label: 'Simulator (sample data)' }] : [])] },
      { name: 'gateway', label: 'Gateway', type: 'select', blank: o.demo ? 'None (simulator only)' : 'Choose a gateway', options: gws.filter(g => !g.revoked).map(g => ({ value: g.id, label: g.name })) },
      { name: 'address', label: 'Address', full: true, help: 'BACnet: 10.20.0.5:47808/1201. Modbus: 10.20.0.9:502/1;i:0,h:100. MQTT: 10.20.0.12:1883;bldg/#. No passwords: they stay on the gateway.' },
      { name: 'poll', label: 'Read every (seconds)', type: 'number', value: 300, min: 30 }], 'Save',
      f => act('save_energy_connection', { p_name: f.name, p_protocol: f.protocol, p_gateway: f.gateway || null, p_address: f.address || null, p_poll_seconds: +f.poll || 300 }, 'Connection saved'),
      o.demo ? 'A simulator connection makes sample data and is labelled that way everywhere.' : gws.some(g => !g.revoked) ? '' : 'Add a gateway first. A connection is read by one.'));
    bind('#ne', 'click', () => formDialog('Add equipment', [{ name: 'site', label: 'Building', type: 'select', options: (o.sites || []).map(s => ({ value: s.name + '|' + s.location_key, label: s.label })) },
      { name: 'name', label: 'Name', required: true, placeholder: 'RTU-3' }, { name: 'type', label: 'Kind', type: 'select', options: o.types || [] },
      { name: 'serves', label: 'What it serves', placeholder: 'Rooms 101 to 118' }, { name: 'asset', label: 'Asset key', help: 'Optional. The asset record Work Order keeps for it.' }], 'Save',
      f => { const [sn, lk] = f.site.split('|'); return act('save_equipment', { p_location_key: lk, p_site: sn, p_name: f.name, p_type: f.type, p_asset_key: f.asset || null, p_serves: f.serves || null }, 'Equipment saved'); }));
    bind('[data-map]', 'click', (e, b) => { const p = un.find(x => x.id === b.dataset.map);
      formDialog(`Name this point: ${p.name || p.address}`, [{ name: 'eq', label: 'Equipment', type: 'select', options: eq.map(x => ({ value: x.id, label: `${x.name} · ${x.site}` })) },
        { name: 'role', label: 'What it measures', type: 'select', options: o.roles || [] }, { name: 'unit', label: 'Unit', value: p.unit || '' }], 'Save',
        f => act('map_energy_point', { p_point: p.id, p_equipment: f.eq, p_role: f.role, p_unit: f.unit || null }, 'Point named'), eq.length ? '' : 'Add the equipment first.'); });
  },

  async 'Budget and forecast'() {
    const o = await soft(rpc('energy_budget_overview'), null);
    if (!o) { noAccess('Budget and forecast', belongsTo('Energy Management')); return; }
    const sites = o.sites || [], fc = o.forecast || [], T = o.totals || {}, F = o.forecast_total || {}, W = o.weather || {};
    const over = sites.filter(s => +s.variance_pct > 0);
    main().innerHTML = head('Budget and forecast', `Utility cost against budget for the fiscal year that began ${esc(day(o.fiscal_year_starts))}, and what next month's bills are likely to be. ${sites.some(s => s.sample) ? SAMPLE : ''}`,
      o.can_set ? '<button id="ws">Set a weather station</button> <button class="primary" id="nb">Set a budget</button>' : '') +
      kpis([{ label: 'Spent against a budget', value: go('bills', esc(money(T.actual))), sub: 'this fiscal year, in months that are fully billed' },
        { label: 'Budget to date', value: T.budget_to_date != null ? `<a href="#/energy/budget-and-forecast" data-jump="bud">${esc(money(T.budget_to_date))}</a>` : 'No budget set', tone: +T.actual > +T.budget_to_date ? 'bad' : 'ok',
          sub: T.budget_to_date ? `${+T.actual > +T.budget_to_date ? 'Over' : 'Under'} by ${esc(money(Math.abs(T.actual - T.budget_to_date)))}` : '' },
        { label: 'Buildings over budget', value: `<a href="#/energy/budget-and-forecast" data-jump="bud">${over.length}</a>`, tone: over.length ? 'warn' : 'ok' },
        { label: 'Next month, forecast', value: F.expected != null ? `<a href="#/energy/budget-and-forecast" data-jump="fc">${esc(money(F.expected))}</a>` : 'Not enough history', sub: F.expected != null ? `Likely between ${esc(money(F.low))} and ${esc(money(F.high))}. A forecast, not a bill.` : '' },
        { label: 'Daily temperatures loaded', value: go('import', num(W.days || 0)), sub: W.days ? `through ${esc(day(W.latest))}${W.sample ? ' · simulated' : ''}` : 'Comparisons are not adjusted for weather' }]) +
      `<div id="bud">${card('Each building against its budget, year to date', table(sites, [{ h: 'Building', html: s => `<b>${esc(s.label)}</b> ${s.sample ? SAMPLE : ''}` },
        { h: 'Budget to date', num: true, v: s => s.budget_to_date != null ? money(s.budget_to_date) : 'Not set' }, { h: 'Spent', num: true, html: s => s.actual != null ? go('bills', esc(money(s.actual))) : '' },
        { h: 'Against budget', html: s => s.variance_pct == null ? '' : pill(`${+s.variance_pct > 0 ? 'Over' : 'Under'} by ${Math.abs(s.variance_pct)}%`, +s.variance_pct > 5 ? 'bad' : +s.variance_pct > 0 ? 'warn' : 'ok') },
        { h: 'Full-year budget', num: true, v: s => s.budget_year != null ? money(s.budget_year) : '' }, { h: 'Weather station', v: s => s.weather_station || 'None' }],
        { empty: 'No buildings yet.' }) + '<p class="small muted">Each bill is spread evenly over the days it covers. Only utilities with a budget and months that are fully billed are compared, and only against those months\' budget, so a month still waiting for its bill is left out, not counted as zero.</p>')}</div>` +
      `<div id="fc">${card('Next month\'s bills', table(fc, [{ h: 'Account', html: f => `<b>${esc(f.account_number)}</b><div class="small muted">${esc(f.provider)} · ${esc(commodity(f.commodity))}</div>` },
        { h: 'Forecast', num: true, v: f => f.expected != null ? money(f.expected) : 'No forecast' }, { h: 'Likely range', v: f => f.expected != null ? `${money(f.low)} to ${money(f.high)}` : '' },
        { h: 'How it was worked out', html: f => `<span class="small">${esc(f.basis || 'Fewer than 15 months of bills on this account. A forecast needs last year to compare with.')}</span>` }], { empty: 'No accounts yet.' }) +
        `<p class="small muted">${+F.without ? `${F.without} account${+F.without === 1 ? ' has' : 's have'} too little history and ${+F.without === 1 ? 'is' : 'are'} left out of the total. ` : ''}A forecast is arithmetic on past bills. It does not know about rate changes, new buildings or unusual weather ahead.</p>`)}</div>`;
    bind('[data-jump]', 'click', (e, a) => { e.preventDefault(); document.getElementById(a.dataset.jump)?.scrollIntoView({ behavior: 'smooth' }); });
    const siteOpts = sites.map(s => ({ value: s.name + '|' + s.location_key, label: s.label }));
    bind('#nb', 'click', () => formDialog('Set a budget', [{ name: 'site', label: 'Building', type: 'select', options: siteOpts }, { name: 'com', label: 'Utility', type: 'select', options: COMMODITIES, value: 'electricity' },
      { name: 'month', label: 'Month', type: 'month', required: true }, { name: 'amount', label: 'Budget for that month ($)', type: 'number', min: 0, step: '0.01', required: true }], 'Save',
      f => { const [sn, lk] = f.site.split('|'); return act('save_energy_budget', { p_location_key: lk, p_site: sn, p_commodity: f.com, p_month: f.month + '-01', p_amount: +f.amount }, 'Budget saved'); },
      'A whole year at once is quicker on Import.'));
    bind('#ws', 'click', () => formDialog('Set a weather station', [{ name: 'site', label: 'Building', type: 'select', options: siteOpts }, { name: 'station', label: 'Station', help: 'The same name used when daily temperatures were loaded. Blank removes it.' }], 'Save',
      f => { const [sn, lk] = f.site.split('|'); return act('set_site_weather_station', { p_location_key: lk, p_site: sn, p_station: f.station || '' }, 'Saved'); }));
  },
};
export default pages;
