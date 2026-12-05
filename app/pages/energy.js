// Energy Management Stack, phase 1 (0163). The command center shows what needs attention, most important first, with the
// evidence behind each item. Every screen reads a server function; the browser never reads an energy table.
// This stack monitors and recommends. Nothing here writes to building equipment.
import { main, esc, day, when, money, num, rpc, act, head, card, kpis, table, status, pill, bind, bar, openDialog, formDialog, toast } from '../ui.js';

const soft = async (p, d) => { try { const v = await p; return v ?? d; } catch { return d; } };
const go = (v, n) => `<a href="#/energy/${v}">${n}</a>`;
const COMMODITIES = [{ value: 'electricity', label: 'Electricity' }, { value: 'natural_gas', label: 'Natural gas' }, { value: 'water', label: 'Water' }, { value: 'propane', label: 'Propane' },
  { value: 'steam', label: 'Steam' }, { value: 'chilled_water', label: 'Chilled water' }, { value: 'other', label: 'Other' }];
const commodity = c => COMMODITIES.find(x => x.value === c)?.label || c;
const KIND = { overnight: 'Overnight use', weekend: 'Weekend use', missing_data: 'Silent meter', bill_jump: 'Bill above usual' };
const SEV = { Critical: 'bad', High: 'bad', Medium: 'warn', Low: '' };
const SAMPLE = pill('Sample data', 'warn');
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
      <dt>Estimated cost a month</dt><dd>${x.est_monthly_cost != null ? esc(money(x.est_monthly_cost)) + ' (an estimate, not a saving)' : 'Not estimated: this account has no bills to take a rate from'}</dd>
      <dt>Confidence</dt><dd>${Math.round(x.confidence * 100)}%</dd><dt>First seen</dt><dd>${esc(when(x.first_seen))}</dd>${evidenceRows(x.evidence)}</dl>
    <p class="small muted">Found by a rule on this meter's own history. A person decides what to do; nothing is changed at the building from here.</p>`);
}

const pages = {
  async 'Command center'() {
    const o = await soft(rpc('energy_command_center'), null);
    if (!o) { main().innerHTML = head('Energy command center', 'Your role does not include Energy Management.'); return; }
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
            <div class="small muted">${esc(x.site || 'District')}${x.meter ? ' · meter ' + esc(x.meter) : ''} · ${x.est_monthly_cost != null ? 'about ' + esc(money(x.est_monthly_cost)) + ' a month (estimate)' : 'cost not estimated'} · confidence ${Math.round(x.confidence * 100)}%${x.assigned_to ? ' · with ' + esc(x.assigned_to) : ''}</div></div>
          <div class="excact"><button class="sm" data-ev="${esc(x.id)}">Evidence</button>${o.can_work ? `${x.status === 'Open' ? ` <button class="sm" data-ack="${esc(x.id)}">Acknowledge</button>` : ''} <button class="sm primary" data-close="${esc(x.id)}">Close</button>` : ''}</div></div>`).join('')
          : '<p class="muted">Nothing needs attention. The checks run every hour.</p>')) +
      card('Campuses', `<div class="tiles">${(o.sites || []).map(s => `<a class="tile ${s.worst >= 60 ? 'thigh' : s.open ? 'topen' : ''}" href="#/energy/command-center?site=${encodeURIComponent(s.label)}">
          <b>${esc(s.label)}</b><span>${s.open ? `${s.open} open · ${+s.at_risk ? 'about ' + esc(money(s.at_risk)) + ' a month (estimate)' : 'cost not estimated'}` : 'Nothing open'}</span>
          <span class="small">${s.eui != null ? `${esc(s.eui)} kBtu per sq ft a year` : 'No floor area'}${s.cost_per_sqft != null ? ` · ${esc(money(s.cost_per_sqft, true))} per sq ft` : ''}</span></a>`).join('') || '<p class="muted">No sites set up yet. Add them on Accounts and meters.</p>'}</div>
        <p class="small muted">Energy use per square foot is the last 30 days of interval data, scaled to a year. Colour follows the highest-priority open item; the words say the same.</p>`) +
      card('Cost by utility, last 12 months', table(o.cost_by_commodity || [], [{ h: 'Utility', v: c => commodity(c.commodity) }, { h: 'Cost', num: true, html: c => go('bills', esc(money(c.cost))) },
        { h: 'Share', html: c => bar(c.cost, o.cost_12m, 101) }], { empty: 'No bills entered yet.', search: false }));
    bind('#run', 'click', () => act('run_energy_detectors', {}, r => `Checked. ${r.raised_or_refreshed} item${r.raised_or_refreshed === 1 ? '' : 's'} open or refreshed.`));
    bind('[data-ev]', 'click', (e, b) => showEvidence(all.find(x => x.id === b.dataset.ev)));
    bind('[data-ack]', 'click', (e, b) => act('work_energy_exception', { p_id: b.dataset.ack, p_status: 'Acknowledged' }, 'Acknowledged'));
    bind('[data-close]', 'click', (e, b) => formDialog('Close this item', [
      { name: 'status', label: 'Outcome', type: 'select', options: [{ value: 'Resolved', label: 'Resolved: the problem was fixed' }, { value: 'Dismissed', label: 'Dismissed: this is expected, not a problem' }, { value: 'In progress', label: 'Still being worked' }], value: 'Resolved' },
      { name: 'note', label: 'What was done, or why it is not a problem', type: 'textarea', required: true, full: true }], 'Save',
      f => act('work_energy_exception', { p_id: b.dataset.close, p_status: f.status, p_note: f.note }, 'Saved'), 'If the problem comes back it will be raised again.'));
  },

  async 'Accounts and meters'() {
    const o = await soft(rpc('energy_accounts_overview'), null);
    if (!o) { main().innerHTML = head('Accounts and meters', 'Your role does not include Energy Management.'); return; }
    const meters = (o.accounts || []).flatMap(a => (a.meters || []).map(m => ({ ...m, account_number: a.account_number, commodity: a.commodity })));
    const sample = meters.some(m => m.source === 'simulated');
    main().innerHTML = head('Accounts and meters', `Providers, buildings, utility accounts and the meters under them. A meter can serve more than one building. ${sample ? SAMPLE : ''}`,
      o.can_setup ? '<button id="np">Add a provider</button> <button id="ns">Add a building</button> <button id="na">Add an account</button> <button class="primary" id="nm">Add a meter</button>' : '') +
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
        { h: 'Built', v: s => s.year_built || '' }, { h: 'Students', num: true, v: s => s.students != null ? num(s.students) : '' }], { empty: 'No buildings yet.' })) +
      card('Providers', table(o.providers || [], [{ h: 'Provider', k: 'name' }, { h: 'Supplies', v: p => (p.commodities || []).map(commodity).join(', ') }, { h: 'Paid as vendor', v: p => p.vendor_key || '' }, { h: 'Phone', v: p => p.phone || '' }], { empty: 'No providers yet.', search: false }));
    bind('[data-prof]', 'click', async (e, b) => { const m = meters.find(x => x.id === b.dataset.prof); const p = await soft(rpc('meter_profile', { p_meter: m.id, p_days: 14 }), null);
      openDialog(`Meter ${m.meter_number}: the last 14 days`, (p?.sample ? `<p>${SAMPLE} ${esc(sampleNote)}</p>` : '') + profileChart(p)); });
    bind('#np', 'click', () => formDialog('Add a provider', [{ name: 'name', label: 'Name', required: true }, { name: 'vendor', label: 'Vendor key in Business and Finance', help: 'Optional. Links bills to the vendor that is paid.' }, { name: 'phone', label: 'Phone' }],
      'Save', f => act('save_utility_provider', { p_name: f.name, p_vendor_key: f.vendor || null, p_phone: f.phone || null }, 'Provider saved')));
    bind('#ns', 'click', () => formDialog('Add a building', [{ name: 'loc', label: 'Campus or site', type: 'select', options: (o.locations || []).map(l => ({ value: l.key, label: l.name })) },
      { name: 'name', label: 'Building name', value: 'Main building', required: true }, { name: 'sqft', label: 'Floor area (sq ft)', type: 'number', min: 1 }, { name: 'year', label: 'Year built', type: 'number' }, { name: 'students', label: 'Students', type: 'number', min: 0 }],
      'Save', f => act('save_energy_site', { p_location_key: f.loc, p_name: f.name, p_floor_area_sqft: f.sqft || null, p_year_built: f.year || null, p_students: f.students || null }, 'Building saved')));
    bind('#na', 'click', () => formDialog('Add a utility account', [{ name: 'prov', label: 'Provider', type: 'select', options: (o.providers || []).map(p => p.name) }, { name: 'num', label: 'Account number', required: true },
      { name: 'com', label: 'Utility', type: 'select', options: COMMODITIES, value: 'electricity' }, { name: 'addr', label: 'Service address' }, { name: 'rate', label: 'Rate or tariff name', help: 'As printed on the bill.' },
      { name: 'cycle', label: 'Days between bills', type: 'number', value: 30, min: 7 }, { name: 'ledger', label: 'Account code', help: 'Optional. The budget line these bills are paid from.' }],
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
    const o = await soft(rpc('energy_accounts_overview'), null);
    if (!o) { main().innerHTML = head('Utility bills', 'Your role does not include Energy Management.'); return; }
    const bills = o.bills || [], meters = (o.accounts || []).flatMap(a => a.meters || []).filter(m => m.interval_minutes);
    main().innerHTML = head('Utility bills', `Every bill entered, newest first. A bill well above its account's usual cost is flagged for review before it is paid. ${bills.some(b => b.source === 'simulated') ? SAMPLE : ''}`,
      o.can_enter ? '<button id="nr">Load meter readings</button> <button class="primary" id="nb">Enter a bill</button>' : '') +
      card('', table(bills, [{ h: 'Account', html: b => `<b>${esc(b.account_number)}</b><div class="small muted">${esc(b.provider)}</div>` }, { h: 'Utility', v: b => commodity(b.commodity) },
        { h: 'Service period', v: b => `${day(b.period_start)} to ${day(b.period_end)}` }, { h: 'Use', num: true, v: b => b.usage != null ? num(b.usage) : '' }, { h: 'Demand', num: true, v: b => b.demand != null ? num(b.demand) : '' },
        { h: 'Amount', num: true, v: b => money(b.amount, true) }, { h: 'Due', v: b => b.due_on ? day(b.due_on) : '' },
        { h: 'Status', html: b => status(b.status) + (b.estimated_read ? ' ' + pill('Estimated read', 'warn') : '') + (b.source === 'simulated' ? ' ' + SAMPLE : '') }], { empty: 'No bills yet. Enter one, or load a year of history on Import.' }));
    bind('#nb', 'click', () => formDialog('Enter a bill', [{ name: 'acct', label: 'Utility account', type: 'select', options: (o.accounts || []).map(a => ({ value: a.account_number, label: `${a.account_number} · ${a.provider}` })) },
      { name: 'inv', label: 'Invoice number' }, { name: 'from', label: 'Service from', type: 'date', required: true }, { name: 'to', label: 'Service to', type: 'date', required: true },
      { name: 'amount', label: 'Amount due ($)', type: 'number', step: '0.01', min: 0, required: true }, { name: 'usage', label: 'Use', type: 'number', step: 'any', min: 0 }, { name: 'demand', label: 'Billed demand', type: 'number', step: 'any', min: 0 },
      { name: 'due', label: 'Due date', type: 'date' }, { name: 'est', label: 'Reading', type: 'select', options: [{ value: '', label: 'Actual reading' }, { value: 'y', label: 'Estimated by the utility' }] }],
      'Save', f => act('enter_utility_bill', { p_account_number: f.acct, p_period_start: f.from, p_period_end: f.to, p_amount: +f.amount, p_usage: f.usage === '' ? null : +f.usage, p_demand: f.demand === '' ? null : +f.demand,
        p_invoice_number: f.inv || null, p_due_on: f.due || null, p_estimated_read: !!f.est }, 'Bill entered'),
      'Entering a bill here does not pay it. Payment stays with Business and Finance.'));
    bind('#nr', 'click', () => formDialog('Load meter readings', [{ name: 'meter', label: 'Meter', type: 'select', options: meters.map(m => m.meter_number) },
      { name: 'rows', label: 'Readings, one a line: time, value', type: 'textarea', required: true, full: true, help: 'For example: 2026-12-01 14:00, 182.5. A line with no value stops the load; nothing is filled in.' }],
      'Load', f => { const rows = f.rows.split(/\n/).map(l => l.trim()).filter(Boolean).map(l => { const [at, value, demand] = l.split(',').map(s => s.trim()); const d = new Date(at);
          return { at: isNaN(d) ? '' : d.toISOString(), value: value ?? '', demand: demand ?? '' }; });
        if (!rows.length) return toast('Nothing to load.', 'bad');
        return act('load_meter_readings', { p_meter_number: f.meter, p_rows: rows }, r => `${r.loaded} reading${r.loaded === 1 ? '' : 's'} loaded`); }));
  },
};
export default pages;
