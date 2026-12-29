// Cybersecurity compliance: the Texas and federal requirements K12 Stack tracks, checked against the
// district's own records. The live view is recomputed on every visit; "Run audit" saves a dated record for the board.
import { main, esc, num, day, rpc, act, bind, head, kpis, tableFixed as table, formDialog, openDialog, $, problem } from '../ui.js';
import { todayIso, zone, districtIso, nowBox } from '../today.js';

const ST = {
  'Not met': { k: 'bad', rank: 0, label: 'Not met' },
  'Not entered': { k: 'none', rank: 0.5, label: 'Nothing entered yet' },   // nothing on record, so nothing to say either way (0786)
  'At risk': { k: 'warn', rank: 1, label: 'At risk' },
  Due: { k: 'due', rank: 2, label: 'Due later' },
  Met: { k: 'ok', rank: 3, label: 'Met' },
  'N/A': { k: 'na', rank: 4, label: 'Does not apply' },
};
const CATS = ['Governance', 'Training', 'Incident response', 'Student data privacy', 'Prohibited technology', 'Internet safety (CIPA)', 'Technical safeguards'];
const EVIDENCE = new Set(['policy', 'tcf_align', 'tcf_assessment', 'training_cert', 'ir_plan', 'covered_policy', 'cipa_policy', 'cipa_education', 'device_rules', 'ferpa_notice', 'covered_devices']);
const GOES_TO = {
  coordinator: 'Training', coord_cyber: 'Training', coord_ai: 'Training', trustee_cyber: 'Training', staff_training: 'Training',
  incident_48h: 'Incidents', incident_final: 'Incidents', tea_breach: 'Incidents', parent_notice: 'Incidents', ag_notice: 'Incidents',
  dpa: 'Apps and privacy', consent: 'Apps and privacy', covered_devices: 'Safeguards', cipa_filter: 'Safeguards',
  mfa: 'Safeguards', edr: 'Safeguards', dmarc: 'Safeguards', local_admin: 'Safeguards', backups: 'Safeguards', kev: 'Safeguards',
};
const TABS = ['Overview', 'Requirements', 'Incidents', 'Training', 'Apps and privacy', 'Safeguards', 'Audit history'];
const REPORT_URL = 'https://www.txcc.texas.gov/report-an-incident';
let tab = 'Overview';
const rf = { q: '', cat: '', st: '', kind: '' };

const chip = s => `<span class="cy-st cy-${(ST[s] || ST['N/A']).k}">${esc((ST[s] || {}).label || s)}</span>`;
const daysTo = d => Math.round((new Date(String(d).slice(0, 10) + 'T12:00:00') - new Date(new Date().toDateString() + ' 12:00')) / 864e5);
const stamp = t => t ? new Date(t).toLocaleString('en-US', { timeZone: zone.tz, month: 'short', day: 'numeric', year: 'numeric', hour: 'numeric', minute: '2-digit' }) : '';
const hoursBetween = (a, b) => Math.round((new Date(b) - new Date(a)) / 36e5);
const localNow = () => nowBox();
const toIso = v => v ? districtIso(v) : null;
function addBizDays(t, n) { const d = new Date(t); let k = 0; while (k < n) { d.setDate(d.getDate() + 1); if (d.getDay() % 6) k++; } return d; }

// Section box: title is text (escaped), extra is trusted HTML for the right side of the header
const box = (title, body, extra = '') => `<section class="cy-box">${title || extra ? `<header><h2>${esc(title)}</h2>${extra ? `<div>${extra}</div>` : ''}</header>` : ''}${body}</section>`;

let cssDone = false;
function injectCss() {
  if (cssDone) return; cssDone = true;
  const s = document.createElement('style');
  s.textContent = `
.cy-st{display:inline-flex;align-items:center;gap:6px;font-size:13px;font-weight:600;padding:2px 10px;border-radius:999px;white-space:nowrap}
.cy-st::before{content:"";width:8px;height:8px;border-radius:50%;background:currentColor}
.cy-ok{color:var(--success);background:color-mix(in srgb,var(--success) 12%,transparent)}
.cy-warn{color:var(--warning);background:var(--warning-subtle)}
.cy-bad{color:var(--danger);background:var(--danger-subtle)}
.cy-due{color:var(--brand);background:var(--brand-subtle)}
.cy-na,.cy-none{color:var(--ink-muted);background:var(--surface-subtle)}
.cy-box{border:1px solid var(--line);border-radius:12px;background:var(--surface);padding:18px 20px;margin-bottom:16px;min-width:0}
.cy-box>header{display:flex;justify-content:space-between;align-items:center;gap:12px;margin-bottom:12px}
.cy-box>header h2{margin:0;font-size:18px}
.cy-tabs{display:flex;gap:4px;flex-wrap:wrap;border-bottom:1px solid var(--line);margin:4px 0 18px}
.cy-tabs button{background:none;border:0;border-bottom:3px solid transparent;padding:10px 14px;font-size:15px;color:var(--ink-secondary);cursor:pointer;border-radius:0}
.cy-tabs button.on{color:var(--ink);border-color:var(--brand);font-weight:600}
.cy-tabs button span{font-size:12px;margin-left:6px;padding:1px 7px;border-radius:999px;background:var(--danger-subtle);color:var(--danger);font-weight:700}
.cy-hero{display:grid;grid-template-columns:minmax(0,1.6fr) minmax(0,1fr);gap:18px;margin-bottom:18px}
.cy-ledger{border:1px solid var(--line);border-radius:12px;background:var(--surface);padding:22px 24px}
.cy-ledger .big{font-size:44px;font-weight:700;line-height:1;letter-spacing:-.02em;font-variant-numeric:tabular-nums}
.cy-ledger .big small{font-size:22px;color:var(--ink-muted);font-weight:600}
.cy-ledger .lead{font-size:17px;margin:6px 0 16px;color:var(--ink-secondary)}
.cy-squares{display:flex;flex-wrap:wrap;gap:5px;margin-bottom:6px}
.cy-squares button{width:30px;height:30px;border-radius:6px;border:0;padding:0;cursor:pointer;position:relative}
.cy-squares.sm button{width:22px;height:22px;border-radius:5px}
.cy-squares button:focus-visible{outline:2px solid var(--ink);outline-offset:2px}
.sq-ok{background:var(--success)}.sq-warn{background:var(--warning)}.sq-bad{background:var(--danger)}.sq-due{background:var(--brand)}.sq-na{background:var(--track)}.sq-none{background:var(--surface);box-shadow:inset 0 0 0 2px var(--danger)}
.cy-legend{display:flex;gap:6px 16px;flex-wrap:wrap;font-size:13px;color:var(--ink-secondary);margin-top:12px}
.cy-legend i{display:inline-block;width:11px;height:11px;border-radius:3px;margin-right:6px;vertical-align:-1px}
.cy-sub{font-size:14px;color:var(--ink-secondary);margin:14px 0 8px;font-weight:600}
.cy-score{border:1px solid var(--line);border-radius:12px;background:var(--surface);padding:22px 24px;display:flex;flex-direction:column;gap:10px}
.cy-score .n{font-size:40px;font-weight:700;font-variant-numeric:tabular-nums;line-height:1}
.cy-score .meta{font-size:14px;color:var(--ink-secondary)}
.cy-trend{display:flex;align-items:flex-end;gap:8px;height:84px;margin-top:4px}
.cy-trend div{flex:1;display:flex;flex-direction:column;align-items:center;gap:4px;font-size:11px;color:var(--ink-muted);font-variant-numeric:tabular-nums}
.cy-trend b{display:block;width:100%;max-width:34px;border-radius:4px 4px 0 0;background:var(--brand)}
.cy-trend div.now b{background:var(--ink)}
.cy-fix{display:flex;flex-direction:column;gap:10px}
.cy-item{border:1px solid var(--line);border-left-width:4px;border-radius:10px;padding:14px 16px;background:var(--surface)}
.cy-item.bad{border-left-color:var(--danger)}.cy-item.warn{border-left-color:var(--warning)}.cy-item.due{border-left-color:var(--brand)}.cy-item.ok{border-left-color:var(--success)}
.cy-item .top{display:flex;gap:12px;align-items:flex-start;justify-content:space-between}
.cy-item h3{margin:0 0 4px;font-size:16px}
.cy-item p{margin:4px 0;font-size:14px}
.cy-item .cite{font-size:12px;color:var(--ink-muted)}
.cy-item .do{font-size:14px;color:var(--ink-secondary)}
.cy-item .row{margin-top:8px}
.cy-due-list{display:flex;flex-direction:column}
.cy-due-list div{display:grid;grid-template-columns:86px 1fr auto;gap:10px;padding:10px 0;border-bottom:1px solid var(--line);align-items:center;font-size:14px}
.cy-due-list div:last-child{border-bottom:0}
.cy-due-list b{font-variant-numeric:tabular-nums}
.cy-cats{display:grid;grid-template-columns:repeat(auto-fill,minmax(260px,1fr));gap:12px}
.cy-cat{border:1px solid var(--line);border-radius:10px;padding:14px 16px;background:var(--surface);cursor:pointer;text-align:left;font:inherit;color:inherit}
.cy-cat:hover{background:var(--hover)}
.cy-cat h3{margin:0 0 8px;font-size:15px;display:flex;justify-content:space-between;gap:8px}
.cy-cat h3 span{font-size:13px;color:var(--ink-muted);font-weight:500}
.cy-cat ul{list-style:none;margin:0;padding:0;display:flex;flex-direction:column;gap:5px;font-size:13px}
.cy-cat li{display:flex;gap:8px;align-items:baseline}
.cy-cat li i{width:8px;height:8px;border-radius:50%;flex:none;transform:translateY(-1px)}
.cy-filter{display:flex;flex-wrap:wrap;gap:10px 14px;align-items:flex-end;margin-bottom:12px}
.cy-filter label{display:flex;flex-direction:column;gap:4px;font-size:13px;color:var(--ink-muted)}
.cy-filter .grow{flex:1;min-width:220px}
.cy-steps{display:flex;flex-wrap:wrap;gap:8px;margin-top:10px}
.cy-step{border:1px solid var(--line);border-radius:8px;padding:8px 10px;font-size:13px;min-width:150px;background:var(--surface)}
.cy-step b{display:block;font-size:13px;margin-bottom:2px}
.cy-step.done{border-color:color-mix(in srgb,var(--success) 45%,var(--line))}
.cy-step.late{border-color:var(--danger);background:var(--danger-subtle)}
.cy-step.open{border-color:var(--warning);background:var(--warning-subtle)}
.cy-step button{margin-top:6px}
.cy-metrics{display:grid;grid-template-columns:repeat(auto-fill,minmax(230px,1fr));gap:12px}
.cy-metric{border:1px solid var(--line);border-radius:10px;padding:14px 16px;background:var(--surface);display:flex;flex-direction:column;gap:6px}
.cy-metric .v{font-size:30px;font-weight:700;font-variant-numeric:tabular-nums;line-height:1.1}
.cy-metric .l{font-size:14px;font-weight:600}
.cy-metric .s{font-size:13px;color:var(--ink-muted)}
.cy-meter{height:8px;border-radius:4px;background:var(--track);overflow:hidden}
.cy-meter span{display:block;height:100%;border-radius:4px}
.cy-help{font-size:13px;color:var(--ink-muted)}
.cy-ev{list-style:none;padding:0;margin:6px 0;display:flex;flex-direction:column;gap:6px;font-size:14px}
.cy-ev li{padding:8px 10px;border:1px solid var(--line);border-radius:8px}
#cyprint{display:none}
@media (max-width:900px){.cy-hero{grid-template-columns:1fr}}
@media print{body *{visibility:hidden}#cyprint,#cyprint *{visibility:visible}#cyprint{display:block;position:absolute;left:0;top:0;width:100%;color:#000;font-size:12pt}
#cyprint table{width:100%;border-collapse:collapse}#cyprint td,#cyprint th{border-bottom:1px solid #999;padding:6px 4px;text-align:left;vertical-align:top}#cyprint h1{font-size:20pt;margin:0 0 4pt}}
`;
  document.head.appendChild(s);
}

const SQ_TONE = { 'Not met': 'bad', 'Not entered': 'none', 'At risk': 'warn', Due: 'due', Met: 'ok', 'N/A': 'na' };
const squares = (items, sm) => `<div class="cy-squares ${sm ? 'sm' : ''}" role="list">${items.map(i =>
  `<button role="listitem" class="sq-${SQ_TONE[i.status]}" data-req="${esc(i.id)}" title="${esc(i.title)}: ${esc((ST[i.status] || {}).label || i.status)}" aria-label="${esc(i.title)}: ${esc((ST[i.status] || {}).label || i.status)}"></button>`).join('')}</div>`;
const legend = () => `<div class="cy-legend">${['Met', 'Due', 'At risk', 'Not met', 'Not entered', 'N/A'].map(s => `<span><i class="sq-${SQ_TONE[s]}"></i>${ST[s].label}</span>`).join('')}</div>`;
const byRank = (a, b) => ST[a.status].rank - ST[b.status].rank || (b.required - a.required) || String(a.due || '9').localeCompare(String(b.due || '9'));

function actionFor(i, C) {
  if (!C.can_manage) return GOES_TO[i.check] ? `<button class="ghost sm" data-go="${esc(GOES_TO[i.check])}">Open ${esc(GOES_TO[i.check].toLowerCase())}</button>` : '';
  if (EVIDENCE.has(i.check) && !(i.check === 'covered_devices' && i.status === 'Not met')) return `<button class="primary sm" data-ev="${esc(i.id)}">Record evidence</button>`;
  if (i.check === 'unsupported_gear') return '<button class="ghost sm" data-href="#/technology/replacement-plan">Open the replacement plan</button>';
  if (GOES_TO[i.check]) return `<button class="ghost sm" data-go="${esc(GOES_TO[i.check])}">Open ${esc(GOES_TO[i.check].toLowerCase())}</button>`;
  return '';
}
const itemCard = (i, C) => `<article class="cy-item ${SQ_TONE[i.status]}"><div class="top"><div><h3>${esc(i.title)}</h3><div class="cite">${esc(i.citation)} · ${esc(i.required ? i.source : 'Best practice' + (i.source === 'TEA guidance' ? ', recommended by TEA' : ''))}</div></div>${chip(i.status)}</div>
  <p>${esc(i.detail || '')}</p>${i.status !== 'Met' && i.status !== 'N/A' ? `<p class="do"><b>What to do:</b> ${esc(i.fix)}${i.owner ? ` <span class="cite">Owner: ${esc(i.owner)}</span>` : ''}</p>` : ''}
  <div class="row">${actionFor(i, C)}<button class="ghost sm" data-req="${esc(i.id)}">Details</button></div></article>`;

// ---------------------------------------------------------------- page
async function cyberPage() {
  injectCss();
  let C;
  try { C = await rpc('cyber_overview'); }
  catch (e) {
    main().innerHTML = head('Cybersecurity compliance', 'Texas and federal cybersecurity requirements, checked against the district\'s records.') +
      box('', `${problem(e)}<p class="cy-help">The Director of Technology and the Network Administrator have this by default; anyone else can be granted "See cybersecurity compliance" in Team.</p>`);
    return;
  }
  const L = C.live, R = L.results;
  const notMet = R.filter(i => i.status === 'Not met' || i.status === 'Not entered').length;
  main().innerHTML = head('Cybersecurity compliance',
    'The Texas and federal cybersecurity requirements K12 Stack tracks, checked against the district\'s own records each time you open this page. Running an audit saves a dated copy for the board.',
    `${C.can_manage ? '<button class="primary" id="runaudit">Run audit</button>' : ''}<button class="ghost" id="board">Board summary</button>`) +
    `<nav class="cy-tabs" role="tablist">${TABS.map(t => `<button role="tab" aria-selected="${t === tab}" class="${t === tab ? 'on' : ''}" data-tab="${esc(t)}">${esc(t)}${t === 'Overview' && notMet ? `<span>${notMet}</span>` : ''}</button>`).join('')}</nav>
    <div id="cybody"></div><div id="cyprint" aria-hidden="true"></div>`;
  bind('[data-tab]', 'click', (e, b) => { tab = b.dataset.tab; cyberPage(); });
  bind('#runaudit', 'click', () => act('cyber_run_audit', {}, r => `Audit saved: ${r.required_met} of ${r.required_total} legal requirements met.`));
  bind('#board', 'click', () => boardSummary(C));
  const body = $('#cybody');
  ({ Overview: overview, Requirements: requirements, Incidents: incidents, Training: training, 'Apps and privacy': apps, Safeguards: safeguards, 'Audit history': history })[tab](body, C);
  wire(body, C);
}

function wire(root, C) {
  root.querySelectorAll('[data-req]').forEach(b => b.addEventListener('click', e => { e.preventDefault(); reqDialog(C.live.results.find(i => i.id === b.dataset.req), C); }));
  root.querySelectorAll('[data-ev]').forEach(b => b.addEventListener('click', e => { e.preventDefault(); evidenceDialog(C.live.results.find(i => i.id === b.dataset.ev)); }));
  root.querySelectorAll('[data-href]').forEach(b => b.addEventListener('click', e => { e.preventDefault(); location.hash = b.dataset.href; }));
  root.querySelectorAll('[data-go]').forEach(b => b.addEventListener('click', e => { e.preventDefault(); tab = b.dataset.go; cyberPage(); }));
}

// ---------------------------------------------------------------- overview
function overview(el, C) {
  const L = C.live, R = L.results, req = R.filter(i => i.required), best = R.filter(i => !i.required);
  const hist = C.history || [];
  const pts = [...hist.map(h => ({ s: +h.score, d: h.run_at })), { s: +L.score, d: null }];
  const max = Math.max(100, ...pts.map(p => p.s));
  const fix = R.filter(i => ['Not met', 'Not entered', 'At risk'].includes(i.status)).sort(byRank);
  const soon = R.filter(i => i.due && i.status !== 'Met' && daysTo(i.due) <= 300).sort((a, b) => String(a.due).localeCompare(String(b.due)));
  const open = (C.incidents || []).filter(i => !i.closed_at);
  el.innerHTML = `<section class="cy-hero">
      <div class="cy-ledger"><div class="big">${L.required_met} <small>of ${L.required_total}</small></div>
        <div class="lead">requirements in Texas and federal law are met right now${req.some(i => i.status === 'Due') ? ', counting annual items that aren\'t due yet' : ''}.</div>
        ${squares(req.sort((a, b) => CATS.indexOf(a.category) - CATS.indexOf(b.category)))}
        <div class="cy-sub">Best practice from TEA and national guidance: ${L.best_met} of ${L.best_total}</div>
        ${squares(best, true)}${legend()}
        <p class="cy-help">Each square is one requirement. Select a square for the law, what the records show and what to do.</p></div>
      <div class="cy-score"><div class="meta">Compliance score</div><div class="n">${(+L.score).toFixed(1)}</div>
        <div class="meta">Legal requirements count three times as much as best practices; "at risk" counts as half.</div>
        <div class="cy-trend" aria-label="Score at each saved audit">${pts.map((p, i) => `<div class="${p.d ? '' : 'now'}" title="${p.d ? day(p.d) : 'Now'}: ${p.s.toFixed(1)}"><span>${Math.round(p.s)}</span><b style="height:${Math.max(4, p.s / max * 54)}px"></b>${p.d ? esc(new Date(p.d).toLocaleDateString('en-US', { month: 'short', day: 'numeric' })) : 'Now'}</div>`).join('')}</div>
        <div class="meta">${C.last_run ? `Last saved audit ${day(C.last_run.run_at)}${C.last_run.by ? ` by ${esc(C.last_run.by)}` : ''}: ${C.last_run.required_met} of ${C.last_run.required_total} met.` : 'No audit saved yet.'}</div></div>
    </section>` +
    (open.length ? `<div class="notice">${open.map(i => incidentAlert(i)).join('<br>')}</div>` : '') +
    `<div class="cols">` +
    box(`Fix these first (${fix.length})`, fix.length ? `<div class="cy-fix">${fix.slice(0, 8).map(i => itemCard(i, C)).join('')}</div>${fix.length > 8 ? `<p><button class="ghost sm" data-go="Requirements">See all ${fix.length}</button></p>` : ''}`
      : '<div class="empty">Nothing is out of compliance. Keep the annual items on schedule.</div>') +
    box('Coming due', soon.length ? `<div class="cy-due-list">${soon.slice(0, 10).map(i => { const n = daysTo(i.due);
      return `<div><b>${esc(new Date(String(i.due).slice(0, 10) + 'T12:00').toLocaleDateString('en-US', { month: 'short', day: 'numeric' }))}</b><span><a href="#" data-req="${esc(i.id)}">${esc(i.title)}</a></span><span class="cy-help">${n < 0 ? `${-n} days late` : n === 0 ? 'today' : `${n} days`}</span></div>`; }).join('')}</div>`
      : '<div class="empty">Nothing with a deadline in the next 10 months.</div>') + `</div>` +
    box('By area', `<div class="cy-cats">${CATS.map(c => { const xs = R.filter(i => i.category === c); const ok = xs.filter(i => i.status === 'Met' || i.status === 'Due').length;
      return `<button class="cy-cat" data-cat="${esc(c)}"><h3>${esc(c)}<span>${ok} of ${xs.filter(i => i.status !== 'N/A').length} met</span></h3><ul>${xs.map(i => `<li><i class="sq-${SQ_TONE[i.status]}"></i>${esc(i.title)}</li>`).join('')}</ul></button>`; }).join('')}</div>`);
  el.querySelectorAll('[data-cat]').forEach(b => b.addEventListener('click', () => { rf.cat = b.dataset.cat; rf.st = ''; tab = 'Requirements'; cyberPage(); }));
}

function incidentAlert(i) {
  const due48 = new Date(new Date(i.detected_at).getTime() + 48 * 36e5);
  if (!i.txcc_reported_at) return `<b>${esc(i.ref)}</b>: report to the Texas Cyber Command by ${stamp(due48)} (${Math.max(0, Math.round((due48 - new Date()) / 36e5))} hours left). <a href="${REPORT_URL}" target="_blank" rel="noopener">Reporting form</a> or hotline (877) 347-2476.`;
  if (i.recovered_at && !i.txcc_final_at) return `<b>${esc(i.ref)}</b>: final report due ${day(addBizDays(i.recovered_at, 10))}, 10 business days after recovery.`;
  if (i.student_data && !i.parents_notified_at) return `<b>${esc(i.ref)}</b>: student information was involved and parents haven't been notified.`;
  return `<b>${esc(i.ref)}</b> is open: ${esc(i.title)}.`;
}

// ---------------------------------------------------------------- requirements
function requirements(el, C) {
  const R = C.live.results;
  const rows = R.filter(i => (!rf.cat || i.category === rf.cat) && (!rf.st || i.status === rf.st) && (!rf.kind || (rf.kind === 'law' ? i.required : !i.required))
    && (!rf.q || (i.title + ' ' + i.citation + ' ' + (i.detail || '') + ' ' + i.plain).toLowerCase().includes(rf.q.toLowerCase()))).sort(byRank);
  el.innerHTML = `<div class="cy-filter"><label class="grow">Search<input id="rq" type="search" value="${esc(rf.q)}" placeholder="Law, topic or citation (e.g. 11.175, FERPA, TikTok)"></label>
      <label>Area<select id="rcat"><option value="">All</option>${CATS.map(c => `<option ${c === rf.cat ? 'selected' : ''}>${esc(c)}</option>`).join('')}</select></label>
      <label>Status<select id="rst"><option value="">All</option>${Object.keys(ST).map(s => `<option value="${esc(s)}" ${s === rf.st ? 'selected' : ''}>${esc(ST[s].label)}</option>`).join('')}</select></label>
      <label>Type<select id="rkind"><option value="">All</option><option value="law" ${rf.kind === 'law' ? 'selected' : ''}>Required by law</option><option value="best" ${rf.kind === 'best' ? 'selected' : ''}>Best practice</option></select></label></div>` +
    table(rows, [
      { h: 'Status', html: i => chip(i.status) },
      { h: 'Requirement', html: i => `<b>${esc(i.title)}</b><div class="small muted">${esc(i.detail || '')}</div>` },
      { h: 'Area', v: i => i.category },
      { h: 'Source', html: i => `${esc(i.required ? i.source : 'Best practice')}<div class="small muted">${esc(i.citation)}</div>` },
      { h: 'How often', v: i => i.frequency },
      { h: '', html: i => actionFor(i, C) }],
      { empty: 'Nothing matches.', rowAttr: i => `class="clickrow" data-req="${esc(i.id)}" tabindex="0"` }) +
    `<p class="cy-help">${R.length} requirements. Laws and rules change; each item names its source so the coordinator can confirm it against the current statute.</p>`;
  const redo = () => { const keep = document.activeElement?.id; requirements(el, C); wire(el, C); if (keep) { const f = $('#' + keep); f?.focus(); if (f?.setSelectionRange && f.type === 'search') f.setSelectionRange(f.value.length, f.value.length); } };
  let t; $('#rq').addEventListener('input', e => { clearTimeout(t); t = setTimeout(() => { rf.q = e.target.value.trim(); redo(); }, 200); });
  $('#rcat').addEventListener('change', e => { rf.cat = e.target.value; redo(); });
  $('#rst').addEventListener('change', e => { rf.st = e.target.value; redo(); });
  $('#rkind').addEventListener('change', e => { rf.kind = e.target.value; redo(); });
  el.querySelectorAll('tr[data-req]').forEach(tr => tr.addEventListener('keydown', e => { if (e.key === 'Enter') reqDialog(R.find(i => i.id === tr.dataset.req), C); }));
}

function reqDialog(i, C) {
  if (!i) return;
  openDialog(i.title, `<p>${chip(i.status)} <span class="cy-help">${esc(i.required ? (i.source === 'Texas law' ? 'Required by Texas law' : 'Required by federal law') : 'Best practice')} · ${esc(i.frequency)}</span></p>
    <p>${esc(i.plain)}</p>
    <div class="facts"><div><span>Source</span>${esc(i.citation)}</div><div><span>Owner</span>${esc(i.owner || '—')}</div></div>
    <h3>What the records show</h3><p>${esc(i.detail || '')}</p>
    ${i.status !== 'Met' && i.status !== 'N/A' ? `<h3>What to do</h3><p>${esc(i.fix)}</p>` : ''}
    ${(i.evidence || []).length ? `<h3>Evidence on file</h3><ul class="cy-ev">${i.evidence.map(e => `<li><b>${esc(e.title)}</b><div class="small muted">${day(e.on)}${e.expires ? ` · expires ${day(e.expires)}` : ''}${e.link ? ` · <a href="${esc(e.link)}" target="_blank" rel="noopener">Open</a>` : ''}</div></li>`).join('')}</ul>` : ''}
    <div class="row">${C.can_manage && EVIDENCE.has(i.check) ? `<button class="primary" id="dev">Record evidence</button>` : ''}
      ${GOES_TO[i.check] ? `<button class="ghost" id="dgo">Open ${esc(GOES_TO[i.check].toLowerCase())}</button>` : ''}
      ${C.can_manage ? (i.applies ? '<button class="ghost" id="dna">Doesn\'t apply to us</button>' : '<button class="ghost" id="dap">It applies again</button>') : ''}</div>`, d => {
    d.querySelector('#dev')?.addEventListener('click', () => evidenceDialog(i));
    d.querySelector('#dgo')?.addEventListener('click', () => { tab = GOES_TO[i.check]; cyberPage(); d.close?.(); document.querySelector('#dlg')?.close?.(); });
    d.querySelector('#dna')?.addEventListener('click', () => formDialog(`Doesn't apply: ${i.title}`, [{ name: 'r', label: 'Why it doesn\'t apply', type: 'textarea', full: true, required: i.required }], 'Save',
      f => act('cyber_set_applies', { p_requirement: i.id, p_applies: false, p_reason: f.r || null }, 'Saved. The audit leaves it out and shows your reason.'),
      i.required ? 'This is required by law, so a reason is required and kept on record.' : ''));
    d.querySelector('#dap')?.addEventListener('click', () => act('cyber_set_applies', { p_requirement: i.id, p_applies: true, p_reason: null }, 'Saved.'));
  });
}

function evidenceDialog(i) {
  if (!i) return;
  formDialog(`Record evidence: ${i.title}`, [
    { name: 't', label: 'What it is', required: true, full: true, placeholder: i.hint || 'Document, board action or confirmation' },
    { name: 'd', label: 'Date', type: 'date', required: true, value: todayIso() },
    { name: 'x', label: 'Expires (optional)', type: 'date' },
    { name: 'l', label: 'Link to the document (optional)', full: true, placeholder: 'https://…' },
    { name: 'n', label: 'Note (optional)', type: 'textarea', full: true }], 'Save evidence',
  f => act('cyber_record_evidence', { p_requirement: i.id, p_title: f.t, p_effective: f.d, p_expires: f.x || null, p_link: f.l || null, p_note: f.n || null }, 'Evidence saved. The checklist is updated.'),
  `${i.citation}. Evidence is kept with who recorded it and when.`);
}

// ---------------------------------------------------------------- incidents
function steps(i, C) {
  const now = new Date(), det = new Date(i.detected_at), out = [];
  const step = (label, at, dueAt, key, note) => {
    let cls = 'open', txt;
    if (at) { cls = dueAt && new Date(at) > dueAt ? 'late' : 'done'; txt = `${stamp(at)}${dueAt && new Date(at) > dueAt ? ' (late)' : ''}`; }
    else if (dueAt && now > dueAt) { cls = 'late'; txt = `Was due ${stamp(dueAt)}`; }
    else txt = dueAt ? `Due ${stamp(dueAt)}` : 'Not yet';
    out.push(`<div class="cy-step ${cls}"><b>${esc(label)}</b>${esc(txt)}${note ? `<div class="small muted">${esc(note)}</div>` : ''}${!at && C.can_manage && key ? `<button class="ghost sm" data-step="${esc(i.id)}|${key}|${esc(label)}">Record</button>` : ''}</div>`);
  };
  const d48 = new Date(det.getTime() + 48 * 36e5);
  step('State report (Texas Cyber Command)', i.txcc_reported_at, d48, 'txcc', i.txcc_reported_at ? `${hoursBetween(i.detected_at, i.txcc_reported_at)} hours after discovery; limit 48` : '48 hours from discovery');
  if (i.student_data) step('TEA report (student information)', i.tea_reported_at, d48, 'tea', 'Same state form');
  if (i.student_data) step('Parents notified', i.parents_notified_at, null, 'parents', 'As soon as practicable');
  step('Recovered', i.recovered_at, null, 'recovered');
  if (i.recovered_at) { const fd = addBizDays(i.recovered_at, 10); fd.setHours(23, 59); step('Final report', i.txcc_final_at, fd, 'final', '10 business days after recovery'); }
  if (i.texans_affected >= 250) {
    step('Attorney General', i.ag_notified_at, new Date(det.getTime() + 30 * 864e5), 'ag', `${num(i.texans_affected)} Texans; within 30 days`);
    step('Affected people', i.individuals_notified_at, new Date(det.getTime() + 60 * 864e5), 'individuals', 'Within 60 days');
  }
  step('Closed', i.closed_at, null, 'closed');
  return `<div class="cy-steps">${out.join('')}</div>`;
}

function incidents(el, C) {
  const xs = C.incidents || [];
  el.innerHTML = box('Report an incident', `<p>Report a security incident to the Texas Cyber Command within 48 hours of discovering it. School districts use the same form to meet the TEA requirement. Calling the hotline also counts.</p>
      <div class="row"><a href="${REPORT_URL}" target="_blank" rel="noopener">Open the state reporting page</a><span class="cy-help" style="margin:0 14px">Hotline (877) 347-2476</span>
      ${C.can_manage ? '<button class="primary" id="newinc">Log an incident here</button>' : ''}</div>
      <p class="cy-help">Logging it here starts the clocks: 48-hour state report, TEA and parent notice if student information is involved, the final report 10 business days after recovery, and Attorney General notice at 250 or more Texans.</p>`) +
    (xs.length ? xs.map(i => box(`${i.ref} · ${i.title}`, `<div class="cy-help">${esc(i.kind)} · discovered ${stamp(i.detected_at)}${i.student_data ? ` · student information involved` : ''}${i.texans_affected ? ` · ${num(i.texans_affected)} people` : ''}</div>
      ${i.summary ? `<p>${esc(i.summary)}</p>` : ''}${steps(i, C)}`, i.closed_at ? '<span class="cy-st cy-ok">Closed</span>' : '<span class="cy-st cy-warn">Open</span>')).join('')
      : box('', '<div class="empty">No incidents logged.</div>'));
  bind('#newinc', 'click', () => formDialog('Log an incident', [
    { name: 't', label: 'What happened', required: true, full: true, placeholder: 'e.g. Staff mailbox taken over by phishing' },
    { name: 'k', label: 'Kind', type: 'select', options: ['Phishing or account takeover', 'Ransomware', 'Data exposure', 'Malware', 'Denial of service', 'Vendor breach', 'Other'] },
    { name: 'd', label: 'Discovered', type: 'datetime-local', required: true, value: localNow() },
    { name: 's', label: 'Student information involved?', type: 'select', options: ['No', 'Yes'] },
    { name: 'n', label: 'People whose sensitive information was involved', type: 'number', value: '0', min: 0 },
    { name: 'm', label: 'Summary', type: 'textarea', full: true }], 'Log incident',
  f => act('cyber_log_incident', { p_title: f.t, p_kind: f.k, p_detected: toIso(f.d), p_student_data: f.s === 'Yes', p_texans: +f.n || 0, p_summary: f.m || null },
    r => `${r.ref} logged. Report it to the state by ${stamp(r.report_by)}.`),
  'Report to the state as soon as you can; 48 hours is the legal limit.'));
  el.querySelectorAll('[data-step]').forEach(b => b.addEventListener('click', e => { e.preventDefault(); const [id, step, label] = b.dataset.step.split('|');
    formDialog(`Record: ${label}`, [{ name: 'a', label: 'When', type: 'datetime-local', required: true, value: localNow() }], 'Save',
      f => act('cyber_incident_step', { p_id: id, p_step: step, p_at: toIso(f.a) }, 'Saved.'), 'Use the time the report was filed or the notice was sent.'); }));
}

// ---------------------------------------------------------------- training
function training(el, C) {
  const T = C.training || [], ty = C.training_year, inYear = d => d && d >= ty.start && d <= ty.end;
  const lastStart = new Date(ty.start); lastStart.setFullYear(lastStart.getFullYear() - 1); const ls = lastStart.toISOString().slice(0, 10);
  const inLast = d => d && d >= ls && d < ty.start;
  const label = `${ty.start.slice(0, 4)}–${ty.end.slice(2, 4)}`;
  const coord = T.filter(t => t.group_kind === 'Coordinator');
  const trustees = [...new Set(T.filter(t => t.group_kind === 'Trustee').map(t => t.name))];
  const st = C.staff_training, pctv = st ? Math.round(st.completed * 1000 / Math.max(st.required, 1)) / 10 : 0, target = C.settings.staff_target_pct;
  const last = (rows, pred) => rows.filter(r => pred(r.completed_on)).sort((a, b) => b.completed_on.localeCompare(a.completed_on))[0];
  el.innerHTML = `<p class="cy-help">Training year ${label} runs ${day(ty.start)} to ${day(ty.end)}; the state certification is due by August 31.</p>` +
    `<div class="cols">` + box('Cybersecurity coordinator', `<p><b>${esc(C.settings.coordinator_name || 'Not designated')}</b>${C.settings.designated_on ? `<span class="cy-help"> · designated ${day(C.settings.designated_on)}</span>` : ''}</p>` +
      table(['Cybersecurity', 'AI'], [{ h: 'Course', v: k => k === 'AI' ? 'AI awareness (new in 2025)' : 'Cybersecurity awareness' },
        { h: `This year (${label})`, html: k => { const r = last(coord.filter(c => c.course_kind === k), inYear); return r ? `${chip('Met')} <span class="small">${day(r.completed_on)}</span>` : chip('Due'); } },
        { h: 'Last year', html: k => { const r = last(coord.filter(c => c.course_kind === k), inLast); return r ? day(r.completed_on) : '<span class="muted">—</span>'; } }]) +
      (C.can_manage ? '<div class="row"><button class="ghost sm" id="setcoord">Change coordinator</button></div>' : ''),
      C.can_manage ? '<button class="primary sm" id="addtr">Record training</button>' : '') +
    box('Staff', st ? `<div class="cy-metric" style="border:0;padding:0"><div class="v">${pctv}%</div><div class="cy-meter"><span style="width:${Math.min(100, pctv)}%;background:${pctv >= target ? 'var(--success)' : pctv >= target - 10 ? 'var(--warning)' : 'var(--danger)'}"></span></div>
      <div class="s">${num(st.completed)} of ${num(st.required)} staff trained in the last ${C.settings.staff_frequency_months} months. District target ${target}%. As of ${day(st.as_of)}${st.source ? `, from ${esc(st.source)}` : ''}.</div></div>` : '<div class="empty">No staff numbers yet.</div>',
      C.can_manage ? '<button class="ghost sm" id="staffupd">Update numbers</button>' : '') + `</div>` +
    box('Board of trustees', table(trustees, [{ h: 'Trustee', v: n => n },
      { h: `This year (${label})`, html: n => { const r = last(T.filter(t => t.name === n), inYear); return r ? `${chip('Met')} <span class="small">${day(r.completed_on)}</span>` : chip('Due'); } },
      { h: 'Last year', html: n => { const r = last(T.filter(t => t.name === n), inLast); return r ? day(r.completed_on) : `<span class="cy-st cy-bad">Missing</span>`; } }], { empty: 'No trustees on record.' }));
  bind('#addtr', 'click', () => formDialog('Record training', [
    { name: 'g', label: 'Who', type: 'select', options: ['Coordinator', 'Trustee'] },
    { name: 'n', label: 'Name', required: true, value: C.settings.coordinator_name || '', full: true, placeholder: 'For trustees, e.g. Trustee, Place 4: Name' },
    { name: 'c', label: 'Course', type: 'select', options: ['Cybersecurity', 'AI'] },
    { name: 'd', label: 'Completed', type: 'date', required: true, value: todayIso() },
    { name: 'p', label: 'Certified program', full: true, value: 'Texas Cybersecurity Awareness Training (state certified)' }], 'Save',
  f => act('cyber_record_training', { p_group: f.g, p_name: f.n, p_course: f.c, p_completed: f.d, p_program: f.p || null, p_person: f.g === 'Coordinator' && f.n === C.settings.coordinator_name ? C.settings.coordinator : null }, 'Training recorded.'),
  'Use a program on the state\'s certified list.'));
  bind('#staffupd', 'click', () => formDialog('Update staff training', [
    { name: 'r', label: 'Staff required to train', type: 'number', required: true, value: st ? st.required : '' },
    { name: 'c', label: 'Completed', type: 'number', required: true, value: st ? st.completed : '' },
    { name: 's', label: 'Source', value: st ? st.source || '' : 'the district training system', full: true }], 'Save',
  f => act('cyber_update_staff_training', { p_required: +f.r, p_completed: +f.c, p_source: f.s || null }, 'Updated.'), 'Copy the numbers from the training platform\'s completion report.'));
  bind('#setcoord', 'click', async () => {
    let P = []; try { P = await rpc('cyber_people_options'); } catch { /* fall back to free entry */ }
    formDialog('Cybersecurity settings', [
      ...(P.length ? [{ name: 'c', label: 'Coordinator', type: 'select', options: P.map(p => ({ value: p.id, label: p.full_name })), value: C.settings.coordinator }] : []),
      { name: 'd', label: 'Designated on', type: 'date', value: C.settings.designated_on || '' },
      { name: 't', label: 'Staff training target (%)', type: 'number', value: C.settings.staff_target_pct },
      { name: 'f', label: 'Staff train every (months)', type: 'number', value: C.settings.staff_frequency_months },
      { name: 'e', label: 'Takes E-Rate for internet or internal connections?', type: 'select', options: ['Yes', 'No'], value: C.settings.erate ? 'Yes' : 'No' }], 'Save',
    f => act('cyber_save_settings', { p_coordinator: f.c || C.settings.coordinator, p_designated_on: f.d || null, p_staff_target_pct: +f.t, p_staff_frequency_months: +f.f, p_erate: f.e === 'Yes' }, 'Settings saved.'),
    'The superintendent designates the coordinator (Tex. Educ. Code §11.175(d)).');
  });
}

// ---------------------------------------------------------------- apps
const appKey = { q: '' };
function dpaState(a) {
  if (!a.student_data) return { t: 'Not needed', k: 'na' };
  if (!a.dpa_signed_on) return { t: 'No agreement', k: 'bad' };
  const n = daysTo(a.dpa_expires_on);
  if (a.dpa_expires_on && n < 0) return { t: `Expired ${day(a.dpa_expires_on)}`, k: 'bad' };
  if (a.dpa_expires_on && n <= 60) return { t: `Expires ${day(a.dpa_expires_on)}`, k: 'warn' };
  return { t: a.dpa_expires_on ? `Current to ${day(a.dpa_expires_on)}` : 'Signed', k: 'ok' };
}
function apps(el, C) {
  const A = C.apps || [], used = A.filter(a => a.status === 'Approved');
  const gaps = used.filter(a => ['bad'].includes(dpaState(a).k)).length, consent = used.filter(a => a.used_by !== 'Staff' && a.consent_required && !a.consent_on_file).length;
  const rows = A.filter(a => !appKey.q || (a.name + ' ' + (a.vendor || '')).toLowerCase().includes(appKey.q.toLowerCase()));
  el.innerHTML = kpis([{ label: 'Apps in use', value: used.length }, { label: 'Receive student data', value: used.filter(a => a.student_data).length },
      { label: 'Missing or expired agreement', value: gaps, tone: gaps ? 'bad' : 'ok' }, { label: 'Missing parent consent', value: consent, tone: consent ? 'bad' : 'ok' },
      { label: 'Waiting for review', value: A.filter(a => a.status === 'Pending review').length }]) +
    box('Apps and privacy agreements', `<div class="cy-filter"><label class="grow">Search<input id="aq" type="search" value="${esc(appKey.q)}" placeholder="App or company"></label></div>` +
      table(rows, [{ h: 'App', html: a => `<b>${esc(a.name)}</b><div class="small muted">${esc(a.vendor || '')}</div>` }, { h: 'Used by', v: a => a.used_by },
        { h: 'Student data', v: a => a.student_data ? 'Yes' : 'No' }, { h: 'Privacy agreement', html: a => { const s = dpaState(a); return `<span class="cy-st cy-${s.k}">${esc(s.t)}</span>`; } },
        { h: 'Parent consent', html: a => a.used_by === 'Staff' || !a.consent_required ? '<span class="muted">Not required</span>' : a.consent_on_file ? '<span class="cy-st cy-ok">On file</span>' : '<span class="cy-st cy-bad">Missing</span>' },
        { h: 'Status', v: a => a.status }, { h: '', html: a => C.can_manage ? `<button class="ghost sm" data-app="${esc(a.id)}">Edit</button>` : '' }], { empty: 'No apps on the list.' }),
      C.can_manage ? '<button class="primary sm" data-app="">Add an app</button>' : '') +
    `<p class="cy-help">Texas law limits what companies may do with student information they get for school purposes (Tex. Educ. Code §§32.151–32.157). TEA's standards require parent consent before students use software, apart from state assessments and similar uses.</p>`;
  let t; $('#aq').addEventListener('input', e => { clearTimeout(t); t = setTimeout(() => { appKey.q = e.target.value.trim(); apps(el, C); wire(el, C); const f = $('#aq'); f.focus(); f.setSelectionRange(f.value.length, f.value.length); }, 200); });
  el.querySelectorAll('[data-app]').forEach(b => b.addEventListener('click', e => { e.preventDefault(); const a = A.find(x => x.id === b.dataset.app) || {};
    formDialog(a.id ? `Edit ${a.name}` : 'Add an app', [
      { name: 'n', label: 'App', required: true, value: a.name || '' }, { name: 'v', label: 'Company', value: a.vendor || '' },
      { name: 'u', label: 'Used by', type: 'select', options: ['Students', 'Staff', 'Students and staff'], value: a.used_by || 'Students' },
      { name: 's', label: 'Receives student information?', type: 'select', options: ['Yes', 'No'], value: a.student_data === false ? 'No' : 'Yes' },
      { name: 'ds', label: 'Privacy agreement signed', type: 'date', value: a.dpa_signed_on || '' }, { name: 'de', label: 'Agreement expires', type: 'date', value: a.dpa_expires_on || '' },
      { name: 'cr', label: 'Needs parent consent?', type: 'select', options: ['Yes', 'No'], value: a.consent_required === false ? 'No' : 'Yes' },
      { name: 'cf', label: 'Consent collected?', type: 'select', options: ['No', 'Yes'], value: a.consent_on_file ? 'Yes' : 'No' },
      { name: 'st', label: 'Status', type: 'select', options: ['Approved', 'Pending review', 'Blocked'], value: a.status || 'Pending review' }], 'Save',
    f => act('cyber_save_app', { p_id: a.id || null, p_name: f.n, p_vendor: f.v || null, p_used_by: f.u, p_student_data: f.s === 'Yes', p_dpa_signed: f.ds || null, p_dpa_expires: f.de || null,
      p_consent_required: f.cr === 'Yes', p_consent_on_file: f.cf === 'Yes', p_status: f.st }, 'App saved.'),
    'An app that receives student data can\'t be approved until its privacy agreement is signed.'); }));
}

// ---------------------------------------------------------------- safeguards
const METRICS = [
  { key: 'mfa_pct', check: 'mfa', label: 'Staff email with multi-factor sign-in', unit: '%', type: 'pct' },
  { key: 'edr_pct', check: 'edr', label: 'Servers and staff devices with EDR', unit: '%', type: 'pct' },
  { key: 'local_admin_pct', check: 'local_admin', label: 'Staff devices without local admin', unit: '%', type: 'pct' },
  { key: 'filter_coverage_pct', check: 'cipa_filter', label: 'District devices filtered', unit: '%', type: 'pct' },
  { key: 'dmarc_policy', check: 'dmarc', label: 'DMARC policy', type: 'dmarc' },
  { key: 'restore_test_on', check: 'backups', label: 'Last backup restore test', type: 'date' },
  { key: 'kev_overdue', check: 'kev', label: 'Known exploited vulnerabilities overdue', type: 'count' },
];
function safeguards(el, C) {
  const M = C.metrics || {}, R = C.live.results, byCheck = k => R.find(i => i.check === k);
  const gear = byCheck('unsupported_gear'), open = (C.prohibited || []).filter(p => !p.cleared_on);
  el.innerHTML = `<div class="cy-metrics">${METRICS.map(m => { const v = M[m.key], i = byCheck(m.check), tone = SQ_TONE[i?.status] || 'na';
      const val = !v ? '—' : m.type === 'pct' ? `${+v.value}%` : m.type === 'dmarc' ? `p=${esc(v.text)}` : m.type === 'date' ? `${daysTo(v.as_of) * -1} days ago` : num(v.value);
      return `<div class="cy-metric"><div class="l">${esc(m.label)}</div><div class="v">${val}</div>
        ${m.type === 'pct' && v ? `<div class="cy-meter"><span class="sq-${tone}" style="width:${Math.min(100, +v.value)}%"></span></div>` : ''}
        <div>${i ? chip(i.status) : ''}</div><div class="s">${v ? `${m.type === 'date' ? esc(v.text || '') + ' · ' : ''}As of ${day(v.as_of)}${v.source ? ` · ${esc(v.source)}` : ''}` : 'Not recorded'}</div>
        ${C.can_manage ? `<div><button class="ghost sm" data-metric="${m.key}">Update</button></div>` : ''}</div>`; }).join('')}
      ${gear ? `<div class="cy-metric"><div class="l">Network and server gear past its expected life</div><div>${chip(gear.status)}</div><div class="s">${esc(gear.detail || '')}</div><div><button class="ghost sm" data-href="#/technology/replacement-plan">Open the replacement plan</button></div></div>` : ''}</div>` +
    box('Covered applications on district devices',
      table(C.prohibited || [], [{ h: 'Application', html: p => `<b>${esc(p.app)}</b>` }, { h: 'Devices', k: 'device_count', num: true }, { h: 'Found', v: p => day(p.found_on) },
        { h: 'Status', html: p => p.cleared_on ? `<span class="cy-st cy-ok">Removed ${day(p.cleared_on)}</span>` : '<span class="cy-st cy-bad">Still installed</span>' },
        { h: 'Note', v: p => p.note || '' }, { h: '', html: p => !p.cleared_on && C.can_manage ? `<button class="primary sm" data-clear="${esc(p.id)}">Mark removed</button>` : '' }], { empty: 'Device management hasn\'t found any covered applications.' }) +
      '<p class="cy-help">Government Code chapter 620 bans TikTok and other covered applications on district-owned or leased devices. The state publishes the current list of prohibited technologies.</p>',
      open.length ? `<span class="cy-st cy-bad">${open.length} open</span>` : '');
  el.querySelectorAll('[data-metric]').forEach(b => b.addEventListener('click', e => { e.preventDefault(); const m = METRICS.find(x => x.key === b.dataset.metric), v = M[m.key] || {};
    const fields = m.type === 'pct' ? [{ name: 'v', label: `${m.label} (%)`, type: 'number', required: true, value: v.value ?? '', min: 0 }]
      : m.type === 'count' ? [{ name: 'v', label: 'Overdue count from the latest scan', type: 'number', required: true, value: v.value ?? '', min: 0 }]
      : m.type === 'dmarc' ? [{ name: 't', label: 'Policy', type: 'select', options: ['reject', 'quarantine', 'none'], value: v.text || 'none' }]
      : [{ name: 't', label: 'What was restored', required: true, full: true, value: v.text || '' }, { name: 'o', label: 'Offline or immutable copy', value: (M.offline_backup || {}).text || '', full: true }];
    formDialog(`Update: ${m.label}`, [...fields, { name: 'd', label: m.type === 'date' ? 'Date of the restore test' : 'As of', type: 'date', required: true, value: todayIso() },
      { name: 's', label: 'Source', value: v.source || '', full: true }], 'Save', async f => {
      const r = await act('cyber_save_metric', { p_key: m.key, p_value: f.v === undefined ? null : +f.v, p_text: f.t || null, p_as_of: f.d, p_source: f.s || null }, 'Updated.');
      if (r && m.type === 'date' && f.o) await rpc('cyber_save_metric', { p_key: 'offline_backup', p_value: null, p_text: f.o, p_as_of: f.d, p_source: f.s || null });
    }, 'Copy the number from the console that reports it.'); }));
  el.querySelectorAll('[data-clear]').forEach(b => b.addEventListener('click', e => { e.preventDefault();
    formDialog('Mark removed', [{ name: 'n', label: 'Note', full: true, placeholder: 'e.g. Removed by device management' }], 'Save',
      f => act('cyber_clear_prohibited', { p_id: b.dataset.clear, p_note: f.n || null }, 'Finding cleared.')); }));
}

// ---------------------------------------------------------------- history
function history(el, C) {
  const H = [...(C.history || [])].reverse();
  el.innerHTML = box('Saved audits', table(H, [{ h: 'When', v: h => stamp(h.run_at) }, { h: 'Score', num: true, v: h => (+h.score).toFixed(1) },
    { h: 'Legal requirements met', v: h => `${h.required_met} of ${h.required_total}` }, { h: '', html: h => `<button class="ghost sm" data-run="${esc(h.id)}">Open</button>` }],
    { empty: 'No saved audits yet. Run one to start the record.' }) + '<p class="cy-help">A saved audit is a dated copy of every result, for the board, auditors and the next coordinator.</p>');
  el.querySelectorAll('[data-run]').forEach(b => b.addEventListener('click', async e => { e.preventDefault();
    const r = await rpc('cyber_audit_run', { p_id: b.dataset.run }), res = r.results || [];
    openDialog(`Audit of ${stamp(r.run_at)}`, `<p><b>${r.required_met} of ${r.required_total}</b> legal requirements met · best practice ${r.best_met} of ${r.best_total} · score ${(+r.score).toFixed(1)}${r.by ? ` · run by ${esc(r.by)}` : ''}</p>` +
      (res.length ? table([...res].sort(byRank), [{ h: 'Status', html: i => chip(i.status) }, { h: 'Requirement', html: i => `<b>${esc(i.title)}</b><div class="small muted">${esc(i.detail || '')}</div>` }, { h: 'Source', v: i => i.citation }])
        : '<p class="cy-help">Only the totals were kept for this audit (it was brought over from the district\'s earlier tracking).</p>'));
  }));
}

// ---------------------------------------------------------------- board summary (print)
function boardSummary(C) {
  const L = C.live, R = [...L.results].sort(byRank), inc = (C.incidents || []).filter(i => new Date(i.detected_at) > new Date(Date.now() - 365 * 864e5));
  const rows = xs => `<table><tr><th>Status</th><th>Requirement</th><th>Source</th><th>Where it stands</th></tr>${xs.map(i => `<tr><td>${esc((ST[i.status] || {}).label)}</td><td>${esc(i.title)}</td><td>${esc(i.citation)}</td><td>${esc(i.detail || '')}</td></tr>`).join('')}</table>`;
  $('#cyprint').innerHTML = `<h1>Cybersecurity compliance summary</h1><p>${new Date().toLocaleDateString('en-US', { month: 'long', day: 'numeric', year: 'numeric' })} · Cybersecurity coordinator: ${esc(C.settings.coordinator_name || 'not designated')}</p>
    <p><b>${L.required_met} of ${L.required_total}</b> requirements in Texas and federal law are met. Best practice: ${L.best_met} of ${L.best_total}. Score ${(+L.score).toFixed(1)}.</p>
    <h2>Required by law</h2>${rows(R.filter(i => i.required))}<h2>Best practice</h2>${rows(R.filter(i => !i.required))}
    <h2>Incidents in the last 12 months</h2>${inc.length ? `<table><tr><th>Incident</th><th>Discovered</th><th>State report</th><th>Status</th></tr>${inc.map(i => `<tr><td>${esc(i.ref)} ${esc(i.title)}</td><td>${day(i.detected_at)}</td><td>${i.txcc_reported_at ? `${hoursBetween(i.detected_at, i.txcc_reported_at)} hours` : 'Not filed'}</td><td>${i.closed_at ? 'Closed' : 'Open'}</td></tr>`).join('')}</table>` : '<p>None.</p>'}
    <p style="margin-top:24pt">This summary leaves out technical detail about incidents and systems. Check with counsel before publishing it.</p>`;
  window.print();
}

export default { Cybersecurity: cyberPage };
