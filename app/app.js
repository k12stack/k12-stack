// K12 Stack demo app. No build step: plain ES modules, supabase-js from a CDN.
// Opens on the stacks (as on k12stack.org). Each stack signs in as one of its demo roles; the server decides everything.
import { sb, $, main, esc, rpc, sel, toast, bind, onRerender, closeDialog, table, pill, head, card, kpis, big } from './ui.js';
import { CORE, CHIEFS, OPERATIONS, STACK_NAMES, MENUS, IMPORT_KINDS, ALIASES, chiefOf } from './stacks.js';
import { parseCSV } from '/stacks/rentals/index.js';
import corePages from './pages/core.js';
import moneyPages from './pages/money.js';
import workPages from './pages/workorders.js';
import rentalPages from './pages/rentals.js';
import projectPages from './pages/projects.js';
import hrPages from './pages/hr.js';

export { esc, table, rangeStart } from './ui.js';
const PAGES = { core: corePages, business_office: moneyPages, work_orders: workPages, facility_rentals: rentalPages, projects: projectPages, hr: hrPages };
const state = { me: null, personas: [], view: null };
const slug = s => s.toLowerCase().replace(/[^a-z0-9]+/g, '-');

// ---------- routing: #/<stack>/<screen> ----------
function route() {
  const [, stack, view] = location.hash.match(/^#\/([a-z_]+)(?:\/([a-z0-9-]+))?/) || [];
  return { stack: (stack && ALIASES[stack]) || stack || null, view: view || null };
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

// Small, safe session storage (it can be unavailable)
const later = { get: k => { try { return sessionStorage.getItem(k); } catch { return null; } },
                set: (k, v) => { try { sessionStorage.setItem(k, v); } catch { /* ignore */ } },
                del: k => { try { sessionStorage.removeItem(k); } catch { /* ignore */ } } };
const isDistrict = me => !!(me && me.signed_in && me.org && me.org.kind === 'district');

async function signInWith(provider) {
  later.set('k12.after', '#/start');
  const { error } = await sb.auth.signInWithOAuth({ provider, options: { redirectTo: location.origin + '/' } });
  if (error) toast(error.message, 'bad');
}
async function signOut() {
  await sb.auth.signOut();
  state.me = null;
  if (location.hash && location.hash !== '#/') location.hash = '#/'; else boot();
}
const account = me => me?.signed_in
  ? `<a href="#/start">${esc(me.email || 'Your account')}</a> · <button class="linkbtn" id="signout">Sign out</button>`
  : `<a href="#/start" class="signin">Sign in · Start your district</a>`;
function bindAccount() { $('#signout')?.addEventListener('click', signOut); }

async function boot() {
  closeDialog();
  if (!sb) { $('#app').innerHTML = `<div class="launch-wrap"><div class="notice dark">Not connected. Set <code>SUPABASE_URL</code> and <code>SUPABASE_PUBLISHABLE_KEY</code> in Vercel, then redeploy.</div></div>`; return; }
  if (/^#\/public/.test(location.hash)) return publicDashboard();   // no sign-in
  try { await ensureSession(); } catch (e) { return launcher(e.message); }
  if (/^#\/start/.test(location.hash)) return startPage();
  if (!state.personas.length) { try { state.personas = await sel('demo_personas', 'key,label,description,stack,role_label,is_default,sort', q => q.order('sort')); } catch { /* not set up */ } }
  const want = route();
  try { state.me = await rpc('whoami'); } catch { state.me = {}; }
  // Back from Google or Microsoft: carry on where the visitor was headed
  const after = later.get('k12.after');
  if (after && state.me.signed_in) { later.del('k12.after'); location.hash = after; return; }
  if (!want.stack) return launcher();
  if (isDistrict(state.me)) {
    // Your own organization: Core as the System Architect, every other stack as your Director hat
    if (want.stack !== 'core' && !(state.me.apps || []).includes(want.stack)) {
      return launcher(`${STACK_NAMES[want.stack] || 'That stack'} isn't turned on for ${state.me.org.name}. Add it in Core › Stacks.`);
    }
    const hat = (state.me.hats || []).find(h => (want.stack === 'core' ? h.level >= 6 : h.level < 6));
    if (hat && state.me.person?.id !== hat.person) {
      try { await rpc('switch_hat', { p_person: hat.person }); state.me = await rpc('whoami'); } catch (e) { return launcher(e.message); }
    }
  } else if (state.me.signed_in) {
    return launcher(state.me.org ? null : 'You are signed in. Create your organization to use the stacks, or sign out to try the demo.');
  } else if (state.me.stack !== want.stack) {
    // The demo: open the stack in the URL, signing in as its default role if needed
    const p = state.personas.find(x => x.stack === want.stack && x.is_default);
    if (!p) return launcher(STACK_NAMES[want.stack] ? `${STACK_NAMES[want.stack]} isn't in this demo yet.` : null);
    try {
      const r = await rpc('start_demo', { p_persona: p.key });
      if (r && r.allowed === false) return launcher(r.reason);
      if (r && r.new_sandbox) toast('Your private copy of the demo district is ready. Change anything: only you can see it.', 'ok');
      state.me = await rpc('whoami');
    } catch (e) { return launcher(e.message); }
  }
  // In the HR stack, someone without an HR role (an employee) sees only their own records
  const hrSelf = want.stack === 'hr' && (state.me.persona ? ['hr_employee', 'hr_hourly'].includes(state.me.persona)
    : !(state.me.roles || []).some(r => r.department === 'human_resources') && !(state.me.chief_of || []).includes('chro') && state.me.person?.level !== 5);
  const menu = MENUS[state.me.renter_org ? 'facility_rentals_renter' : hrSelf ? 'hr_employee' : want.stack] || ['Overview'];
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

// ---------- stacks grouped under the chief who owns them ----------
const byChief = (stacks, tile) => CHIEFS.filter(c => stacks.some(s => s.chief === c.id)).map(c => `<div class="chiefgroup">
    <div class="chiefhead"><span class="chiefbadge">${esc(c.short)}</span><b>${esc(c.title)}</b></div>
    <div class="stackgrid">${stacks.filter(s => s.chief === c.id).map(tile).join('')}</div></div>`).join('');

// ---------- the launcher: the Stackverse ----------
function launcher(problem = null) {
  document.body.className = 'launch';
  if (isDistrict(state.me)) return districtLauncher(problem);
  const has = id => state.personas.some(p => p.stack === id);
  const tile = s => `<button class="stack ${s.live && has(s.id) ? 'live' : 'soon'}" data-s="${s.id}" ${s.live && has(s.id) ? '' : 'disabled'}>
      <div class="stacktop"><span class="no">${esc(s.no)}</span>${s.live && has(s.id) ? '<span class="badge live">Live demo</span>' : '<span class="badge">Coming soon</span>'}</div>
      <h3>${esc(s.name)}</h3><div class="tag">${esc(s.tag)}</div><p>${esc(s.blurb)}</p>
      ${s.modules ? `<ul class="mods">${s.modules.map(m => `<li>${esc(m)}</li>`).join('')}</ul>` : ''}
      ${s.live && has(s.id) ? '<span class="open">Open the stack →</span>' : ''}</button>`;
  $('#app').innerHTML = `<div class="launch-wrap">
    <header class="lnav"><a class="logo" href="#/">${logo()}<span>K12<b>Stack</b></span></a><span class="lnav-r">Live demo · ${esc(state.me?.district || 'Demo ISD (synthetic)')} · ${account(state.me)}</span></header>
    <section class="hero"><div class="eyebrow">The K-12 Operations Stackverse · Live demo</div>
      <h1>Just keep <span>stacking.</span></h1>
      <p>Pick a stack and work in it. You get your own private copy of the demo district: submit a work order, turn a requisition into a purchase order, approve a change order. Nobody else sees your changes. Every screen runs on the real server rules: approval limits, separation of duties, Texas procurement thresholds and the audit log. The district is synthetic; nothing here is real data.</p>
      ${problem ? `<div class="notice dark">${esc(problem)}</div>` : ''}
      <p><a class="cta" href="#/start">Ready for the real thing? Start your district's free pilot →</a></p></section>
    <section class="layer"><div class="layerhead"><span class="eyebrow">Layer 1</span><h2>Core Stack</h2><p>The foundation every other stack plugs into.</p></div>
      <button class="stack core ${has('core') ? 'live' : 'soon'}" data-s="core" ${has('core') ? '' : 'disabled'}>
        <div class="stacktop"><span class="no">00</span><span class="badge live">System administrator</span></div>
        <h3>${esc(CORE.name)}</h3><div class="tag">${esc(CORE.tag)}</div><p>${esc(CORE.blurb)}</p>
        <ul class="mods">${CORE.modules.map(m => `<li>${esc(m)}</li>`).join('')}</ul><span class="open">Open Core →</span></button></section>
    <section class="layer"><div class="layerhead"><span class="eyebrow">Layer 2</span><h2>Operations Stack</h2><p>The day-to-day engine, grouped by the chief who owns each stack. No two stacks share a screen; they work together through Core's people, records and events.</p></div>
      ${byChief(OPERATIONS, tile)}</section>
    <footer class="lfoot">Open source and district-owned. <a href="https://www.k12stack.org" target="_blank" rel="noopener">k12stack.org</a> · <a href="#/public">Public bond dashboard</a> · <a href="/prototype/">Original prototype</a></footer>
  </div>`;
  bind('.stack.live', 'click', (e, el) => go(el.dataset.s));
  bindAccount();
  if (state.personas.length === 0 && !problem) {
    $('.hero').insertAdjacentHTML('beforeend', '<div class="notice dark">No demo logins are set up. Run <code>supabase/seed/demo.sql</code> in the demo project.</div>');
  }
}
const logo = () => `<svg width="22" height="22" viewBox="0 0 24 24" fill="none" aria-hidden="true"><path d="M12 3 3 7.5 12 12l9-4.5L12 3Z" fill="#5b9dff"/><path d="m3 12 9 4.5 9-4.5" stroke="#5b9dff" stroke-width="1.8"/><path d="m3 16.5 9 4.5 9-4.5" stroke="#5b9dff" stroke-width="1.8" opacity=".6"/></svg>`;

// ---------- your organization's launcher ----------
function districtLauncher(problem) {
  const me = state.me, on = new Set(me.apps || []);
  const tile = s => `<button class="stack live" data-s="${s.id}">
      <div class="stacktop"><span class="no">${esc(s.no)}</span><span class="badge live">On</span></div>
      <h3>${esc(s.name)}</h3><div class="tag">${esc(s.tag)}</div><p>${esc(s.blurb)}</p><span class="open">Open the stack →</span></button>`;
  const offList = OPERATIONS.filter(s => s.live && !on.has(s.id));
  $('#app').innerHTML = `<div class="launch-wrap">
    <header class="lnav"><a class="logo" href="#/">${logo()}<span>K12<b>Stack</b></span></a><span class="lnav-r">${esc(me.org.name)} · ${account(me)}</span></header>
    <section class="hero"><div class="eyebrow">Your organization · cloud pilot</div>
      <h1>${esc(me.org.name)}</h1>
      <p>Core sets up your people, org chart, approval paths and settings. Open a stack to work in it. The cloud pilot is for operations data: please don't load student records.</p>
      ${problem ? `<div class="notice dark">${esc(problem)}</div>` : ''}</section>
    <section class="layer"><div class="layerhead"><span class="eyebrow">Layer 1</span><h2>Core Stack</h2><p>You set this up as the System Architect.</p></div>
      <button class="stack core live" data-s="core"><div class="stacktop"><span class="no">00</span><span class="badge live">System Architect</span></div>
        <h3>${esc(CORE.name)}</h3><div class="tag">${esc(CORE.tag)}</div><p>${esc(CORE.blurb)}</p><span class="open">Open Core →</span></button></section>
    <section class="layer"><div class="layerhead"><span class="eyebrow">Layer 2</span><h2>Your stacks</h2><p>You work in these as the Director.</p></div>
      ${on.size ? byChief(OPERATIONS.filter(s => on.has(s.id)), tile) : '<div class="notice dark">No stacks yet. Add one below.</div>'}
      ${offList.length ? `<div class="addstacks"><h3>Add a stack</h3>${offList.map(s => `<label><input type="checkbox" value="${s.id}"> ${esc(s.name)} <small>${esc(chiefOf(s.id)?.short || '')} · ${esc(s.tag)}</small></label>`).join('')}
        <button class="primary" id="addstacks">Add selected stacks</button></div>` : ''}</section>
    <footer class="lfoot"><a href="https://k12stack.org/terms" target="_blank" rel="noopener">Terms</a> · <a href="https://k12stack.org/privacy" target="_blank" rel="noopener">Privacy</a> · <a href="#/start">Switch organization</a></footer>
  </div>`;
  bind('.stack.live', 'click', (e, el) => go(el.dataset.s));
  bindAccount();
  $('#addstacks')?.addEventListener('click', async () => {
    const ids = [...document.querySelectorAll('.addstacks input:checked')].map(i => i.value);
    if (!ids.length) return toast('Pick at least one stack.', 'bad');
    try { const r = await rpc('add_stacks', { p_app_ids: ids }); if (r.allowed === false) return toast(r.reason, 'bad'); toast('Added. You run them as the Director.', 'ok'); await boot(); }
    catch (e) { toast(e.message, 'bad'); }
  });
}

// ---------- sign in, your organizations, and the setup wizard ----------
async function startPage() {
  document.body.className = 'launch';
  let me = {}; try { me = await rpc('whoami'); } catch { /* signed out */ }
  state.me = me;
  const shell = inner => `<div class="launch-wrap"><header class="lnav"><a class="logo" href="#/">${logo()}<span>K12<b>Stack</b></span></a><span class="lnav-r">${account(me)}</span></header>${inner}
    <footer class="lfoot"><a href="https://k12stack.org/terms" target="_blank" rel="noopener">Terms of Service</a> · <a href="https://k12stack.org/privacy" target="_blank" rel="noopener">Privacy Policy</a> · <a href="#/">Back to the demo</a></footer></div>`;
  if (!me.signed_in) {
    $('#app').innerHTML = shell(`<section class="hero start"><div class="eyebrow">Free cloud pilot</div><h1>Start your district.</h1>
      <p>Sign in, name your organization and pick the stacks you want. You'll get Core plus those stacks, empty and ready for your data. Add more stacks any time.</p>
      <div class="signin-box"><button class="primary big" id="google">Continue with Google</button>
        <button class="ghost big" disabled title="Coming soon">Continue with Microsoft (coming soon)</button>
        <p class="small">By continuing you agree to the <a href="https://k12stack.org/terms" target="_blank" rel="noopener">Terms of Service</a> and <a href="https://k12stack.org/privacy" target="_blank" rel="noopener">Privacy Policy</a>. The pilot is for operations data; don't load student records.</p></div></section>`);
    bindAccount();
    $('#google').addEventListener('click', () => signInWith('google'));
    return;
  }
  let orgs = [], catalog = [];
  try { orgs = await rpc('my_organizations'); } catch { /* none */ }
  try { catalog = await sel('stack_catalog', 'app_id,name,chief,status,sort', q => q.order('sort')); } catch { /* none */ }
  const blurb = id => OPERATIONS.find(s => s.id === id)?.blurb || '';
  $('#app').innerHTML = shell(`<section class="hero start"><div class="eyebrow">Signed in as ${esc(me.email || '')}</div>
      <h1>${orgs.length ? 'Your organizations' : 'Create your organization'}</h1>
      ${orgs.length ? `<div class="orglist">${orgs.map(o => `<div class="orgrow"><b>${esc(o.name)}</b> <small>${esc(o.role)}</small><button class="primary sm" data-org="${o.id}">Open</button></div>`).join('')}</div>
        <h2 class="mt">Create another</h2>` : '<p>Two minutes: a name, the stacks you want, and the pilot terms.</p>'}
      <form id="wizard" class="wizard">
        <label>1. Organization name<input name="name" required minlength="2" maxlength="120" placeholder="Smalltown ISD"></label>
        <fieldset><legend>2. Stacks to start with (Core is always on)</legend>
          ${CHIEFS.filter(h => catalog.some(c => c.chief === h.id)).map(h => `<div class="pickgroup"><div class="chiefhead"><span class="chiefbadge">${esc(h.short)}</span><b>${esc(h.title)}</b></div>
            ${catalog.filter(c => c.chief === h.id).map(c => { const soon = c.status && c.status !== 'live';
              return `<label class="pick ${soon ? 'soon' : ''}"><input type="checkbox" name="stack" value="${c.app_id}" ${soon ? 'disabled' : c.app_id === 'work_orders' ? 'checked' : ''}><span><b>${esc(c.name)}</b>${soon ? ' <span class="badge">Coming soon</span>' : ''}<small>${esc(blurb(c.app_id))}</small></span></label>`; }).join('')}</div>`).join('')}
        </fieldset>
        <label class="terms"><input type="checkbox" name="terms" required> 3. I agree to the <a href="https://k12stack.org/terms" target="_blank" rel="noopener">Terms of Service</a> and <a href="https://k12stack.org/privacy" target="_blank" rel="noopener">Privacy Policy</a>, and I won't load student records into the cloud pilot.</label>
        <p class="small">You'll be the System Architect (you set up Core) and the Director of each stack you pick, and you can switch between the two. Approvals still need a second person, so invite your team in Core › People.</p>
        <button class="primary big" type="submit">Create organization</button>
      </form></section>`);
  bindAccount();
  bind('[data-org]', 'click', async (e, b) => {
    try { const r = await rpc('choose_organization', { p_org: b.dataset.org }); if (r.allowed === false) return toast(r.reason, 'bad'); state.me = null; location.hash = '#/'; }
    catch (err) { toast(err.message, 'bad'); }
  });
  $('#wizard').addEventListener('submit', async e => {
    e.preventDefault();
    const f = new FormData(e.target);
    try {
      const r = await rpc('create_organization', { p_name: f.get('name'), p_stacks: f.getAll('stack'), p_accept_terms: f.get('terms') === 'on' });
      if (r.allowed === false) return toast(r.reason, 'bad');
      toast(`${f.get('name')} is ready.`, 'ok'); state.me = null; location.hash = '#/';
    } catch (err) { toast(err.message, 'bad'); }
  });
}

// ---------- inside a stack ----------
function renderShell(stack, menu) {
  document.body.className = 'work';
  const me = state.me;
  const hats = isDistrict(me) ? (me.hats || []) : [];
  const roles = hats.length ? hats.map(h => ({ key: h.person, role_label: h.label, description: h.level >= 6 ? 'Sets up Core. Never approves.' : 'Runs the stacks you turned on.' }))
                            : state.personas.filter(p => p.stack === stack);
  const acting = hats.length ? me.person?.id : me.persona;
  $('#app').innerHTML = `<aside class="side">
      <a class="logo" href="#/" title="All stacks">${logo()}<span>K12<b>Stack</b></span></a>
      <a class="back" href="#/">← All stacks</a>
      <div class="stackname">${esc(STACK_NAMES[stack] || '')}</div>
      <nav id="nav">${menu.map(v => `<a href="#/${stack}/${slug(v)}" class="${v === state.view ? 'on' : ''}">${esc(v)}</a>`).join('')}</nav>
      <div class="actas"><label>Acting as<select id="role">${roles.map(r => `<option value="${esc(r.key)}" ${r.key === acting ? 'selected' : ''}>${esc(r.role_label)}</option>`).join('')}</select></label>
        <small>${esc(roles.find(r => r.key === acting)?.description || '')}</small>
        <small class="who">${esc(me.person?.name || me.renter_org?.name || '')}</small></div>
    </aside>
    <div class="workarea"><div class="topbar"><button class="ghost menu" id="menu" aria-label="Menu">☰</button><span class="crumb">${esc(me.district || '')} · ${esc(STACK_NAMES[stack] || '')}</span>
      ${me.org?.kind === 'sandbox'
        ? `<span class="demo" title="Only you can see this copy. It is deleted after 7 days${me.org.expires_at ? ` (${new Date(me.org.expires_at).toLocaleDateString()})` : ''}.">Your private sandbox</span><button class="ghost small" id="resetbox" title="Throw away your changes and start from a fresh copy">Start over</button>`
        : isDistrict(me) ? `<span class="demo" title="The cloud pilot is for operations data. Don't load student records.">Pilot · no student records</span>`
        : `<span class="demo">Synthetic demo data</span>`}</div><main id="main"><p class="muted">Loading…</p></main></div>`;
  $('#role').addEventListener('change', async e => {
    try {
      if (hats.length) await rpc('switch_hat', { p_person: e.target.value }); else await rpc('start_demo', { p_persona: e.target.value });
      toast(`Now acting as ${e.target.selectedOptions[0].text}`, 'ok'); await boot();
    }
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
