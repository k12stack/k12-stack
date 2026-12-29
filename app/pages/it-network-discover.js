// Network › Discover (split from it-network.js, and loaded the first time it is opened): the places on the map, what to scan, the
// collectors, and the review of what one found, where a new device is given the campus and kind the collector couldn't tell (0786).
import { zone } from '../today.js';
import { esc, num, ago, rpc, pill, tableFixed as table, openDialog, closeDialog, formDialog, toast, problem, say } from '../ui.js';
import { functionUrl } from '../cloud.js';
import { S, KIND_CODE, campus, iconSvg, kindIcon, render, networkPage, updateLive } from './it-network.js';

export async function discoverTab(body) {
body.innerHTML = '<p class="muted">Loading…</p>';
let st; try { st = await rpc('net_discovery_state'); } catch (e) { body.innerHTML = problem(e); return; }
const cfg = st.config || {}, can = st.can_manage, lr = st.last_run;
const age = t => t ? ago(t) : 'never';
body.innerHTML = `<div class="disc">
<section class="hud"><h2>How discovery works</h2><ol class="how">
<li>Set the address ranges to scan, below.</li>
<li>Add a collector: a small program on a server inside the district. You give it a <b>one-time setup code</b>; it works once and expires in an hour.</li>
<li>The collector pings each range, then asks the devices that answer for their name, model, serial and firmware (SNMP), and which switch port they're on (LLDP).</li>
<li>You review what it found. New devices go on the map only when you add them.</li></ol>
<p class="small" style="margin:8px 0 0">Discovery finds and lists your gear. It doesn’t watch it: a device it finds reads “Not checked”.</p>
<p class="small muted" style="margin:8px 0 0">Your SNMP passwords stay on the collector and never come to K12 Stack. What it finds (names, addresses, models, serial numbers) is sent to K12 Stack over HTTPS; nothing connects in. <a href="https://github.com/k12stack/k12-stack/tree/main/collector" target="_blank" rel="noopener">Collector setup guide</a></p></section>
<section class="hud"><h2>Places on the map ${can && (st.places || []).length ? '<button class="ghost sm more" id="places" type="button">Choose places</button>' : ''}</h2>
${st.sites.length ? `<p>${num(st.sites.length)} ${st.sites.length === 1 ? 'place is' : 'places are'} on the map.</p>` : `<p><b>Start here.</b> A found device goes on the map at one of your campuses, so choose them first.</p>`}
${(st.places || []).length ? '' : '<p class="muted">No campuses are on file yet. Load your schools and buildings on Import.</p>'}
<p class="small muted">A device whose name starts with a campus code (such as FHS-IDF3-SW1) finds its campus by itself.</p></section>
<section class="hud"><h2>What to scan</h2><form id="dcfg">
<label>Address ranges, one per line<textarea name="ranges" placeholder="10.20.0.0/16&#10;10.30.12.0/24" ${can ? '' : 'disabled'}>${esc((cfg.ranges || []).join('\n'))}</textarea></label>
<label>Skip these<textarea name="exclude" style="min-height:56px" placeholder="10.20.99.0/24" ${can ? '' : 'disabled'}>${esc((cfg.exclude || []).join('\n'))}</textarea></label>
<div class="row2"><label>SNMP version<select name="snmp" ${can ? '' : 'disabled'}><option value="v3" ${cfg.snmp_version !== 'v2c' ? 'selected' : ''}>SNMPv3 (recommended)</option><option value="v2c" ${cfg.snmp_version === 'v2c' ? 'selected' : ''}>SNMPv2c</option></select></label>
<label>How often<select name="schedule" ${can ? '' : 'disabled'}>${['Hourly', 'Daily', 'Weekly', 'Manual'].map(x => `<option ${cfg.schedule === x || (!cfg.schedule && x === 'Daily') ? 'selected' : ''}>${x}</option>`).join('')}</select></label></div>
${can ? '<button class="primary" type="submit">Save ranges</button>' : '<p class="small muted">Changing discovery needs “Manage network devices”.</p>'}</form></section>
<section class="hud"><h2>Collectors ${can ? '<button class="ghost sm more" id="addcoll" type="button">Add a collector</button>' : ''}</h2>
${st.collectors.length || st.pending_codes.length ? `<div>${st.collectors.map(c => `<div class="coll"><span class="devicon">${iconSvg('V')}</span><div class="grow"><b>${esc(c.name)}</b>
<small>${pill(c.state, c.state === 'Online' ? 'ok' : c.state === 'Revoked' ? '' : 'warn')} ${c.host ? esc(c.host) + ' · ' : ''}${c.version ? 'v' + esc(c.version) + ' · ' : ''}last heard ${esc(age(c.last_seen))}</small></div>
${can && !c.revoked ? `<button class="ghost sm" data-revoke="${esc(c.id)}">Remove</button>` : ''}</div>`).join('')}
${st.pending_codes.map(p => `<div class="coll"><span class="devicon">${iconSvg('V')}</span><div class="grow"><b>${esc(p.name)}</b><small>${pill('Waiting for setup', 'warn')} setup code expires ${new Date(p.expires_at).toLocaleTimeString([], { timeZone: zone.tz, hour: 'numeric', minute: '2-digit' })}</small></div></div>`).join('')}</div>`
  : '<p class="muted">No collectors yet.</p>'}
${st.demo ? `<div class="notice" style="margin-top:10px">This is a demo district, so no collector can reach it. Run a sample discovery to see the review.${can ? ' <button class="primary sm" id="sample" type="button">Run a sample discovery</button>' : ''}</div>` : ''}</section>
<section class="hud"><h2>Latest discovery</h2>${lr ? `<div class="runbar"><div><b>${num(lr.found)}</b><span>devices found</span></div><div><b>${num(lr.new_count)}</b><span>new</span></div>
<div><b>${num(lr.changed_count)}</b><span>changed</span></div><div><b>${num(lr.missing_count)}</b><span>didn't answer</span></div><div><b>${esc(age(lr.finished_at || lr.started_at))}</b><span>${esc(lr.source === 'Sample' ? 'sample run' : lr.status === 'Running' ? 'running' : 'finished')}</span></div></div>
<p class="small muted">${num(st.pending)} waiting for your review.</p>` : '<p class="muted">Nothing yet. Once a collector reports, its findings show here.</p>'}</section>
<section class="hud wide" id="review"></section></div>`;
const f = body.querySelector('#dcfg');
f?.addEventListener('submit', async e => { e.preventDefault(); const v = new FormData(f), lines = k => String(v.get(k) || '').split(/[\s,]+/).map(x => x.trim()).filter(Boolean);
  try { const r = await rpc('net_save_discovery_config', { p_ranges: lines('ranges'), p_exclude: lines('exclude'), p_snmp: v.get('snmp'), p_schedule: v.get('schedule') }); if (r.allowed === false) return toast(r.reason, 'bad'); toast('Saved. Collectors pick it up on their next check.', 'ok'); }
  catch (err) { toast(err.message, 'bad'); } });
body.querySelector('#places')?.addEventListener('click', () => choosePlaces(st.places, () => discoverTab(body)));
body.querySelector('#addcoll')?.addEventListener('click', addCollector);
body.querySelectorAll('[data-revoke]').forEach(b => b.addEventListener('click', async () => { if (!confirm('Remove this collector? It stops reporting at once. You can enroll it again with a new setup code.')) return;
  try { const r = await rpc('net_revoke_collector', { p_id: b.dataset.revoke }); if (r.allowed === false) return toast(r.reason, 'bad'); toast('Removed.', 'ok'); discoverTab(body); } catch (e) { toast(e.message, 'bad'); } }));
body.querySelector('#sample')?.addEventListener('click', async e => { const was = e.target.textContent, back = () => { e.target.disabled = false; e.target.textContent = was; }; e.target.disabled = true; e.target.textContent = 'Scanning…';
  try { const r = await rpc('net_demo_discover'); if (r.allowed === false) { back(); return toast(r.reason, 'bad'); } toast(`Found ${r.new} new, ${r.changed} changed, ${r.missing} not answering.`, 'ok'); discoverTab(body); } catch (err) { toast(err.message, 'bad'); back(); } });
if (lr) reviewList(body.querySelector('#review'), lr.id, can, st.sites);
else body.querySelector('#review').remove();
}
function choosePlaces(places, done) {
const off = places.filter(p => !p.on), center = places.find(p => p.center);
openDialog('Places on the network map', `<form id="plf"><p class="muted">Your campuses and buildings. Devices are placed at one of these.</p>
${off.length ? `<div class="chkcol">${off.map(p => `<label class="chk"><input type="checkbox" name="p" value="${esc(p.id)}" checked> ${esc(campus(p.name))} <span class="small muted">${esc(p.key)}</span></label>`).join('')}</div>` : '<p>Every campus and building on file is on the map.</p>'}
<label>Where is the main network room?<select name="c"><option value="">Not one of these</option>${places.map(p => `<option value="${esc(p.id)}" ${p.id === center?.id ? 'selected' : ''}>${esc(campus(p.name))}</option>`).join('')}</select></label>
<div class="formactions"><button class="primary">Put them on the map</button></div></form>`, d => d.querySelector('#plf').addEventListener('submit', async e => { e.preventDefault(); const f = new FormData(e.target);
  try { const r = await rpc('net_save_sites', { p_locations: f.getAll('p'), p_center: f.get('c') || null }); closeDialog(); toast(`${num(r.added)} added to the map.`, 'ok'); done(); } catch (err) { toast(err.message, 'bad'); } }));
}
async function addCollector() {
const name = prompt('Name this collector (where it runs):', 'Data center collector'); if (!name) return;
let r; try { r = await rpc('net_create_enrollment', { p_name: name }); } catch (e) { return toast(e.message, 'bad'); }
if (r.allowed === false) return toast(r.reason, 'bad');
const until = new Date(r.expires_at).toLocaleTimeString([], { timeZone: zone.tz, hour: 'numeric', minute: '2-digit' });
openDialog('One-time setup code', `<p>Give this code to the collector when you set it up. It works <b>once</b> and expires at <b>${esc(until)}</b>. It isn't shown again; if it expires, make a new one.</p>
<div class="codebox">${esc(r.code)}</div>
<p class="small">On a server inside the district that can reach your switches (Docker shown; the guide has the other way):</p>
<div class="cmd">docker run --rm -v k12-collector:/data -e K12_ENDPOINT=${esc(functionUrl('net-collector'))} \\
  ghcr.io/k12stack/netscan --enroll ${esc(r.code)}
docker run -d --name k12-collector --restart unless-stopped -v k12-collector:/data \\
  -e K12_ENDPOINT=${esc(functionUrl('net-collector'))} \\
  -e K12_SNMP_USER=… -e K12_SNMP_AUTH_PASS=… -e K12_SNMP_PRIV_PASS=… ghcr.io/k12stack/netscan</div>
<p class="small muted">With How often set to Manual it only checks in. To scan: <code>docker exec k12-collector python3 /app/k12_netscan.py --once</code></p>
<p class="small muted">The SNMP user and passwords go on the collector, not here. <a href="https://github.com/k12stack/k12-stack/tree/main/collector" target="_blank" rel="noopener">Setup guide</a></p>
<div class="row"><button class="primary" id="copycode" type="button">Copy the code</button><button class="ghost" id="donecode" type="button">Done</button></div>`, d => {
  d.querySelector('#copycode').addEventListener('click', async () => { try { await navigator.clipboard.writeText(r.code); toast('Copied.', 'ok'); } catch { toast(r.code, ''); } });
  d.querySelector('#donecode').addEventListener('click', () => { closeDialog(); render(); });
});
}
async function reviewList(box, run, can, sites = []) {
const v = S.rev || (S.rev = { change: null });
const draw = async () => {
  let r; try { r = await rpc('net_discovered_list', { p_run: run, p_change: v.change, p_decision: 'Pending', p_limit: 300, p_offset: 0 }); } catch (e) { box.innerHTML = problem(e); return; }
  const cnt = r.counts || {};
  const desc = x => x.change === 'Changed' ? Object.entries(x.changes || {}).map(([k, [a, b]]) => `<span class="ch">${esc(k)}: ${esc(a)} → <b>${esc(b)}</b></span>`).join(' ')
    : x.change === 'Missing' ? '<span class="ch">Known device that didn’t answer</span>' : `<span class="ch">${x.parent ? `on ${esc(x.parent)}${x.parent_port ? ' port ' + esc(x.parent_port) : ''}` : 'uplink not found'}</span>`;
  box.innerHTML = `<h2>Review what was found</h2>
  <div class="nchips">${[[null, 'All'], ['New', 'New'], ['Changed', 'Changed'], ['Missing', 'Didn’t answer']].map(([k, l]) => `<button class="nchip ${v.change === k ? 'on' : ''}" data-ch="${k || ''}">${l}<span>${num(k ? cnt[k] || 0 : (cnt.New || 0) + (cnt.Changed || 0) + (cnt.Missing || 0))}</span></button>`).join('')}</div>
  ${r.rows.length ? table(r.rows, [
    { h: '', html: x => can ? `<input type="checkbox" data-pick="${esc(x.id)}" aria-label="Select ${esc(x.hostname || x.ip)}">` : '' },
    { h: 'Device', html: x => `${kindIcon(x.kind)}<b>${esc(x.hostname || x.ip || '')}</b><div class="small muted">${x.kind ? esc(x.kind) : say('warn', 'Choose its kind')}${x.model ? ' · ' + esc([x.vendor, x.model].filter(Boolean).join(' ')) : ''}</div>` },
    { h: 'Found', html: x => pill(x.change === 'Missing' ? 'Didn’t answer' : x.change, x.change === 'New' ? 'ok' : x.change === 'Missing' ? 'bad' : 'warn') },
    { h: 'Where', html: x => `${x.site ? esc(campus(x.site)) : x.change === 'New' ? say('warn', 'Choose its campus') : '—'}<div class="small muted">${esc(x.closet || '')}</div>` },
    { h: 'Address', html: x => `${esc(x.ip || '')}<div class="small muted">${esc(x.mac || '')}</div>` },
    { h: 'What it means', html: desc }], { empty: 'Nothing to review.' })
  + (can ? `<div class="noc-filter" style="margin-top:12px"><button class="ghost sm" id="pickall" type="button">Select all</button>
    <button class="ghost" id="placep" type="button">Set campus or kind</button>
    <button class="primary" id="applyp" type="button">Apply selected</button><button class="ghost" id="ignorep" type="button">Ignore selected</button>
    <span class="small muted">Apply adds new devices to the map with their uplink, updates changed ones, and notes the ones that didn’t answer. A new device needs a campus and a kind first.</span></div>` : '')
  : '<p class="muted">Everything found matches the map. Nothing to review.</p>'}`;
  box.querySelectorAll('[data-ch]').forEach(b => b.addEventListener('click', () => { v.change = b.dataset.ch || null; draw(); }));
  box.querySelector('#pickall')?.addEventListener('click', () => box.querySelectorAll('[data-pick]').forEach(c => { c.checked = true; }));
  const act2 = async action => { const ids = [...box.querySelectorAll('[data-pick]:checked')].map(c => c.dataset.pick); if (!ids.length) return toast('Select devices first.', 'bad');
    try { const res = await rpc('net_apply_discovered', { p_ids: ids, p_action: action }); if (res.allowed === false) return toast(res.reason, 'bad');
      toast(action === 'ignore' ? `Ignored ${res.ignored}.` : `Added ${res.added}, updated ${res.updated}.${res.skipped ? ` ${res.skipped} still need a campus or a kind.` : ''}`, 'ok');
      if (action !== 'ignore' && res.added) { if (!S.ov?.counts?.total) return networkPage(); try { [S.ov, S.topo] = await Promise.all([rpc('net_overview'), rpc('net_topology')]); updateLive(); } catch { /* keep the old map */ } }
      draw(); } catch (e) { toast(e.message, 'bad'); } };
  box.querySelector('#placep')?.addEventListener('click', () => { const ids = [...box.querySelectorAll('[data-pick]:checked')].map(c => c.dataset.pick); if (!ids.length) return toast('Select devices first.', 'bad');
    if (!sites.length) return toast('Choose the places on the map first, above.', 'bad');
    formDialog(`Set campus or kind for ${num(ids.length)}`, [{ name: 's', label: 'Campus', type: 'select', blank: 'Leave as found', options: sites.map(s => ({ value: s.id, label: campus(s.name) })) },
      { name: 'k', label: 'Kind', type: 'select', blank: 'Leave as found', options: Object.keys(KIND_CODE) }], 'Set', async f => {
      const r = await rpc('net_place_discovered', { p_ids: ids, p_site: f.s || null, p_kind: f.k || null }); closeDialog(); toast(`Set for ${num(r.set)}. Now apply them.`, 'ok'); await draw(); }, 'For new devices. The ones already on the map keep theirs.'); });
  box.querySelector('#applyp')?.addEventListener('click', () => act2('apply'));
  box.querySelector('#ignorep')?.addEventListener('click', () => act2('ignore'));
};
await draw();
}
