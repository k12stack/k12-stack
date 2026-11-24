// K12 Stack demo app. No build step: plain ES modules, supabase-js from a CDN.
// Opens on the stacks (as on k12stack.org). Each stack signs in as one of its demo roles; the server decides everything.
import { sb, $, main, esc, rpc, sel, toast, bind, onRerender, closeDialog, table, pill, head, card, kpis, big } from './ui.js';
import { CORE, OPERATIONS, STACK_NAMES, MENUS, IMPORT_KINDS } from './stacks.js';
import { parseCSV } from '/stacks/rentals/index.js';
import corePages from './pages/core.js';
import moneyPages from './pages/money.js';
import workPages from './pages/workorders.js';
import rentalPages from './pages/rentals.js';
import projectPages from './pages/projects.js';

export { esc, table, rangeStart } from './ui.js';
const PAGES = { core: corePages, business_office: moneyPages, purchasing: moneyPages, work_orders: workPages, facility_rentals: rentalPages, projects: projectPages };
const state = { me: null, personas: [], view: null };
const slug = s => s.toLowerCase().replace(/[^a-z0-9]+/g, '-');

// ---------- routing: #/<stack>/<screen> ----------
function route() {
  const [, stack, view] = location.hash.match(/^#\/([a-z_]+)(?:\/([a-z0-9-]+))?/) || [];
  return { stack: stack || null, view: view || null };
}
function go(stack, view = null) {
  const h = stack ? `#/${stack}${view ? '/' + slug(view) : ''}` : '#/';
  if (location.hash !== h) location.hash = h; else boot();
}
if (typeof window !== 'undefined') window.addEventListener('hashchange', () => boot());

async function ensureSession() {
  let session = (await sb.auth.getSession()).data.session;
  if (!session) {
    const { data, error } = await sb.auth.signInAnonymously();
    if (error) throw new Error(`Demo logins need anonymous sign-ins. In Supabase, open Authentication › Sign In / Providers and turn on “Allow anonymous sign-ins”. (${error.message})`);
    session = data.session;
  }
  return session;
}

async function boot() {
  closeDialog();
  if (!sb) { $('#app').innerHTML = `<div class="launch-wrap"><div class="notice dark">Not connected. Set <code>SUPABASE_URL</code> and <code>SUPABASE_PUBLISHABLE_KEY</code> in Vercel, then redeploy.</div></div>`; return; }
  if (/^#\/public/.test(location.hash)) return publicDashboard();   // no sign-in
  try { await ensureSession(); } catch (e) { return launcher(e.message); }
  if (!state.personas.length) { try { state.personas = await sel('demo_personas', 'key,label,description,stack,role_label,is_default,sort', q => q.order('sort')); } catch { /* not set up */ } }
  const want = route();
  try { state.me = await rpc('whoami'); } catch { state.me = {}; }
  if (!want.stack) return launcher();
  // Open the stack in the URL, signing in as its default role if needed
  if (state.me.stack !== want.stack) {
    const p = state.personas.find(x => x.stack === want.stack && x.is_default);
    if (!p) return launcher(STACK_NAMES[want.stack] ? `${STACK_NAMES[want.stack]} isn't in this demo yet.` : null);
    try {
      const r = await rpc('start_demo', { p_persona: p.key });
      if (r && r.allowed === false) return launcher(r.reason);
      if (r && r.new_sandbox) toast('Your private copy of the demo district is ready. Change anything: only you can see it.', 'ok');
      state.me = await rpc('whoami');
    } catch (e) { return launcher(e.message); }
  }
  const menu = MENUS[state.me.renter_org ? 'facility_rentals_renter' : want.stack] || ['Overview'];
  state.view = menu.find(v => slug(v) === want.view) || menu[0];
  renderShell(want.stack, menu);
  await render();
}
onRerender(() => render());

// ---------- the public bond dashboard: totals only, open to anyone, off unless the district turns it on ----------
async function publicDashboard() {
  document.body.className = 'public';
  let d;
  try { d = await rpc('public_bond_dashboard'); } catch (e) { d = { enabled: false, error: e.message }; }
  if (!d.enabled) { $('#app').innerHTML = `<div class="pubwrap"><h1>Bond program dashboard</h1><div class="notice">This district hasn’t published its bond dashboard.</div></div>`; return; }
  const sum = k => d.propositions.reduce((a, p) => a + +p[k], 0);
  const PH = ['Planning', 'Design', 'Procurement', 'Construction', 'Closeout', 'Complete'];
  $('#app').innerHTML = `<header class="pubhead"><div class="pubwrap"><div class="eyebrow">${esc(d.district || '')} · Public bond dashboard</div>
      <h1>Where the bond money is going</h1><p>Updated ${new Date(d.as_of).toLocaleString('en-US', { dateStyle: 'medium', timeStyle: 'short' })} from the district’s project records. Totals only.</p></div></header>
    <div class="pubwrap">${kpis([{ label: 'Approved by voters', value: big(sum('authorized')) }, { label: 'Bonds sold', value: big(sum('sold')) }, { label: 'Budgeted to projects', value: big(sum('budgeted')) },
        { label: 'Under contract', value: big(sum('committed')) }, { label: 'Spent', value: big(sum('spent')), tone: 'ok' }, { label: 'Projects', value: d.projects.length }])}
      ${card('By proposition', table(d.propositions, [{ h: 'Proposition', html: p => `<b>${esc(p.name)}</b>` }, { h: 'Approved by voters', num: true, v: p => big(p.authorized) },
        { h: 'Sold', num: true, v: p => big(p.sold) }, { h: 'Budgeted', num: true, v: p => big(p.budgeted) }, { h: 'Spent', num: true, v: p => big(p.spent) },
        { h: 'Spent of approved', html: p => `<div class="bar"><span style="width:${Math.min(100, Math.round(p.spent / p.authorized * 100))}%"></span></div>` }]))}
      ${card('Projects', table(d.projects, [{ h: 'Project', html: p => `<b>${esc(p.name)}</b><div class="small muted">${esc(String(p.campus || '').replace(' (demo)', ''))} · ${esc(p.delivery_method)}</div>` },
        { h: 'Phase', html: p => `<div class="ministeps">${PH.map((x, i) => `<i class="${i < PH.indexOf(p.phase) ? 'done' : x === p.phase ? 'on' : ''}" title="${x}"></i>`).join('')}</div><span class="small">${esc(p.phase)}</span>` },
        { h: 'Budget', num: true, v: p => big(p.budget) }, { h: 'Change orders', num: true, v: p => big(p.change_orders) }, { h: 'Spent', num: true, v: p => big(p.spent) },
        { h: 'Spent of budget', html: p => `<div class="bar"><span style="width:${Math.min(100, Math.round((p.spent || 0) / (p.budget || 1) * 100))}%"></span></div>` },
        { h: 'Substantial completion', v: p => p.substantial_completion ? new Date(p.substantial_completion + 'T12:00').toLocaleDateString('en-US', { month: 'short', year: 'numeric' }) : '' }]))}
      <p class="muted small">Published under the district’s commitment to a transparent construction program. Detailed records are available through a public information request (Gov’t Code ch. 552).</p></div>`;
}

// ---------- the launcher: the Stackverse ----------
function launcher(problem = null) {
  document.body.className = 'launch';
  const has = id => state.personas.some(p => p.stack === id);
  const tile = s => `<button class="stack ${s.live && has(s.id) ? 'live' : 'soon'}" data-s="${s.id}" ${s.live && has(s.id) ? '' : 'disabled'}>
      <div class="stacktop"><span class="no">${esc(s.no)}</span>${s.live && has(s.id) ? '<span class="badge live">Live demo</span>' : '<span class="badge">In progress</span>'}</div>
      <h3>${esc(s.name)}</h3><div class="tag">${esc(s.tag)}</div><p>${esc(s.blurb)}</p>
      ${s.modules ? `<ul class="mods">${s.modules.map(m => `<li>${esc(m)}</li>`).join('')}</ul>` : ''}
      ${s.live && has(s.id) ? '<span class="open">Open the stack →</span>' : ''}</button>`;
  $('#app').innerHTML = `<div class="launch-wrap">
    <header class="lnav"><a class="logo" href="#/">${logo()}<span>K12<b>Stack</b></span></a><span class="lnav-r">Live demo · ${esc(state.me?.district || 'Demo ISD (synthetic)')}</span></header>
    <section class="hero"><div class="eyebrow">The K-12 Operations Stackverse · Live demo</div>
      <h1>Just keep <span>stacking.</span></h1>
      <p>Pick a stack and work in it. You get your own private copy of the demo district: submit a work order, turn a requisition into a purchase order, approve a change order. Nobody else sees your changes. Every screen runs on the real server rules: approval limits, separation of duties, Texas procurement thresholds and the audit log. The district is synthetic; nothing here is real data.</p>
      ${problem ? `<div class="notice dark">${esc(problem)}</div>` : ''}</section>
    <section class="layer"><div class="layerhead"><span class="eyebrow">Layer 1</span><h2>Core Stack</h2><p>The foundation every other stack plugs into.</p></div>
      <button class="stack core ${has('core') ? 'live' : 'soon'}" data-s="core" ${has('core') ? '' : 'disabled'}>
        <div class="stacktop"><span class="no">00</span><span class="badge live">System administrator</span></div>
        <h3>${esc(CORE.name)}</h3><div class="tag">${esc(CORE.tag)}</div><p>${esc(CORE.blurb)}</p>
        <ul class="mods">${CORE.modules.map(m => `<li>${esc(m)}</li>`).join('')}</ul><span class="open">Open Core →</span></button></section>
    <section class="layer"><div class="layerhead"><span class="eyebrow">Layer 2</span><h2>Operations Stack</h2><p>The day-to-day engine. Each repository stands alone and shares Core's people, records and events.</p></div>
      <div class="stackgrid">${OPERATIONS.map(tile).join('')}</div></section>
    <footer class="lfoot">Open source and district-owned. <a href="https://www.k12stack.org" target="_blank" rel="noopener">k12stack.org</a> · <a href="#/public">Public bond dashboard</a> · <a href="/prototype/">Original prototype</a></footer>
  </div>`;
  bind('.stack.live', 'click', (e, el) => go(el.dataset.s));
  if (state.personas.length === 0 && !problem) {
    $('.hero').insertAdjacentHTML('beforeend', '<div class="notice dark">No demo logins are set up. Run <code>supabase/seed/demo.sql</code> in the demo project.</div>');
  }
}
const logo = () => `<svg width="22" height="22" viewBox="0 0 24 24" fill="none" aria-hidden="true"><path d="M12 3 3 7.5 12 12l9-4.5L12 3Z" fill="#5b9dff"/><path d="m3 12 9 4.5 9-4.5" stroke="#5b9dff" stroke-width="1.8"/><path d="m3 16.5 9 4.5 9-4.5" stroke="#5b9dff" stroke-width="1.8" opacity=".6"/></svg>`;

// ---------- inside a stack ----------
function renderShell(stack, menu) {
  document.body.className = 'work';
  const roles = state.personas.filter(p => p.stack === stack);
  const me = state.me;
  $('#app').innerHTML = `<aside class="side">
      <a class="logo" href="#/" title="All stacks">${logo()}<span>K12<b>Stack</b></span></a>
      <a class="back" href="#/">← All stacks</a>
      <div class="stackname">${esc(STACK_NAMES[stack] || '')}</div>
      <nav id="nav">${menu.map(v => `<a href="#/${stack}/${slug(v)}" class="${v === state.view ? 'on' : ''}">${esc(v)}</a>`).join('')}</nav>
      <div class="actas"><label>Acting as<select id="role">${roles.map(r => `<option value="${esc(r.key)}" ${r.key === me.persona ? 'selected' : ''}>${esc(r.role_label)}</option>`).join('')}</select></label>
        <small>${esc(roles.find(r => r.key === me.persona)?.description || '')}</small>
        <small class="who">${esc(me.person?.name || me.renter_org?.name || '')}</small></div>
    </aside>
    <div class="workarea"><div class="topbar"><button class="ghost menu" id="menu" aria-label="Menu">☰</button><span class="crumb">${esc(me.district || '')} · ${esc(STACK_NAMES[stack] || '')}</span>
      ${me.org?.kind === 'sandbox'
        ? `<span class="demo" title="Only you can see this copy. It is deleted after 7 days${me.org.expires_at ? ` (${new Date(me.org.expires_at).toLocaleDateString()})` : ''}.">Your private sandbox</span><button class="ghost small" id="resetbox" title="Throw away your changes and start from a fresh copy">Start over</button>`
        : `<span class="demo">Synthetic demo data</span>`}</div><main id="main"><p class="muted">Loading…</p></main></div>`;
  $('#role').addEventListener('change', async e => {
    try { await rpc('start_demo', { p_persona: e.target.value }); toast(`Now acting as ${e.target.selectedOptions[0].text}`, 'ok'); await boot(); }
    catch (err) { toast(err.message, 'bad'); }
  });
  $('#menu').addEventListener('click', () => document.body.classList.toggle('navopen'));
  $('#resetbox')?.addEventListener('click', async () => {
    if (!confirm('Start over with a fresh copy of the demo district? Everything you changed will be deleted.')) return;
    try { await rpc('reset_sandbox'); state.me = {}; toast('Your sandbox was cleared. Open any stack for a fresh copy.', 'ok'); location.hash = '#/'; }
    catch (err) { toast(err.message, 'bad'); }
  });
}

async function render() {
  document.body.classList.remove('navopen');
  const ctx = { me: state.me, stack: route().stack };
  const page = state.view === 'Import' ? importPage : PAGES[ctx.stack]?.[state.view];
  try { await (page || (() => (main().innerHTML = head(state.view, 'Coming soon.'))))(ctx); }
  catch (e) { main().innerHTML = head(state.view) + `<div class="notice">${esc(e.message)}</div>`; }
}

// ---------- bulk import, shared by every stack ----------
async function importPage({ stack }) {
  let kinds = await sel('import_kinds', 'kind,title,description,who,columns,sort', q => q.order('sort'));
  if (IMPORT_KINDS[stack]) kinds = kinds.filter(k => IMPORT_KINDS[stack].includes(k.kind));
  const k = kinds.find(x => x.kind === state.importKind) || kinds[0];
  if (!k) { main().innerHTML = head('Bulk import', 'Nothing to load here.'); return; }
  state.importKind = k.kind;
  main().innerHTML = head('Bulk import', 'Load a whole sheet at once. <b>Check</b> runs every row through the same rules as the screens and saves nothing. <b>Load</b> saves only if every row passes. You can load only what you could enter by hand.',
      `<a class="btn ghost" href="/templates/k12-stack-import-templates.xlsx" download>All templates (Excel)</a>`) +
    card('', `<form class="row"><label>What to load<select id="kind">${kinds.map(x => `<option value="${x.kind}" ${x.kind === k.kind ? 'selected' : ''}>${esc(x.title)}</option>`).join('')}</select></label>
        <button class="ghost" id="tpl" type="button">Download CSV template</button></form>
        <p>${esc(k.description)} <span class="muted">Who can load it: ${esc(k.who)}.</span></p>
        ${table(k.columns, [{ h: 'Column', html: c => `<code>${esc(c.name)}</code>` }, { h: 'Required', html: c => c.required ? pill('Required', 'warn') : '' }, { h: 'Type', k: 'type' }, { h: 'Help', k: 'help' }, { h: 'Example', k: 'example' }])}`) +
    card('Upload', `<form class="row"><label>Sheet (CSV or Excel)<input type="file" id="file" accept=".csv,.xlsx,.xls"></label>
          <button class="ghost" id="check" disabled>Check</button><button class="primary" id="load" disabled>Load</button></form><div id="result"></div>`);
  bind('#kind', 'change', async (e, s) => { state.importKind = s.value; await render(); });
  bind('#tpl', 'click', () => {
    const line = vals => vals.map(v => /[",\n]/.test(v) ? `"${v.replace(/"/g, '""')}"` : v).join(',');
    const blob = new Blob([line(k.columns.map(c => c.name)) + '\n' + line(k.columns.map(c => c.example)) + '\n'], { type: 'text/csv' });
    Object.assign(document.createElement('a'), { href: URL.createObjectURL(blob), download: `${k.kind}.csv` }).click();
  });
  let rows = null, fname = null;
  $('#file').addEventListener('change', async e => {
    const f = e.target.files[0]; if (!f) return;
    fname = f.name;
    try { rows = await readSheet(f, k.title); $('#result').innerHTML = `<p>${rows.length} rows read from ${esc(f.name)}.</p>`; $('#check').disabled = false; $('#load').disabled = true; }
    catch (err) { $('#result').innerHTML = `<div class="notice">${esc(err.message)}</div>`; }
  });
  const run = async commit => {
    const { data, error } = await sb.rpc('import_rows', { p_kind: k.kind, p_rows: rows, p_commit: commit, p_filename: fname });
    if (error || data?.reason) { $('#result').innerHTML = `<div class="notice">${esc(error?.message || data.reason)}</div>`; return; }
    $('#result').innerHTML = `<p><b>${esc(data.status)}</b>: ${data.rows} rows, ${data.errors} problems.</p>` +
      table(data.results, [{ h: 'Row', k: 'row', num: true }, { h: '', html: r => r.ok ? pill(r.skipped ? 'Skipped' : 'OK', 'ok') : pill('Problem', 'bad') }, { h: 'Message', k: 'message' }]);
    $('#load').disabled = commit || data.errors > 0;
    if (commit && data.status === 'Committed') toast(`Loaded ${data.rows} rows`, 'ok');
  };
  bind('#check', 'click', () => run(false));
  bind('#load', 'click', () => run(true));
}

// CSV or Excel to an array of row objects keyed by header, every value as text
export async function readSheet(file, title = null) {
  if (/\.xlsx?$/i.test(file.name)) {
    const XLSX = await import('https://cdn.jsdelivr.net/npm/xlsx@0.18.5/xlsx.mjs');
    const wb = XLSX.read(await file.arrayBuffer(), { type: 'array' });
    const name = wb.SheetNames.find(n => title && n === title.slice(0, 31)) || wb.SheetNames.find(n => n !== 'How to use') || wb.SheetNames[0];
    return cleanRows(XLSX.utils.sheet_to_json(wb.Sheets[name], { raw: false, defval: '' }));
  }
  return cleanRows(parseCSV(await file.text()));
}
export function cleanRows(rows) {
  return rows
    .map(r => Object.fromEntries(Object.entries(r).filter(([k]) => k && !k.startsWith('__EMPTY')).map(([k, v]) => [k.trim(), String(v ?? '').trim()])))
    .filter(r => Object.values(r).some(v => v !== ''));
}

if (typeof window !== 'undefined' && document.getElementById('app')) boot();
