// K12 Stack demo app. No build step: plain ES modules, supabase-js from a CDN.
// Opens on the stacks (as on k12stack.org). Each stack signs in as one of its demo roles; the server decides everything.
import { sb, $, main, esc, rpc, sel, toast, bind, onRerender, closeDialog, table, pill, head, card, kpis, big, loading } from './ui.js';
import { providerButtons, wireProviders } from './signin.js';
import { bellButton, wireBell } from './notifications.js';
import { CORE, GROUPS, OPERATIONS, STACK_NAMES, MENUS, MENU_NEEDS, IMPORT_KINDS, ALIASES } from './stacks.js';

export { esc, table, rangeStart } from './ui.js';
// A stack's screens load when it is opened, not before (work order task 7). stacks/manifest.js lists each stack's
// page files (their default exports are its screens) and any screen it mounts from another file.
const pageCache = {};
export async function pagesFor(id) {
  if (pageCache[id]) return pageCache[id];
  const s = id === 'core' ? CORE : OPERATIONS.find(x => x.id === id);
  if (!s) return {};
  const mods = await Promise.all([...(s.pages || []), ...(s.mounts || []).map(m => m.from)].map(p => import('/' + p)));
  const out = {};
  (s.pages || []).forEach((p, i) => Object.assign(out, mods[i].default || {}));
  (s.mounts || []).forEach((m, i) => { out[m.view] = mods[(s.pages || []).length + i][m.export]; });
  return (pageCache[id] = out);
}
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
// A link clicked inside a screen is a step in the current person's work, not a choice of role. Remember that it was
// a link, so the demo keeps the same person instead of signing in as the other stack's default role (see boot).
let followedLink = false;
if (typeof document !== 'undefined') document.addEventListener('click', e => {
  const a = e.target.closest?.('main a[href^="#/"]');
  if (a && !e.defaultPrevented && e.button === 0 && !e.metaKey && !e.ctrlKey && !e.shiftKey) followedLink = true;
}, true);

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
  if (/^#\/public(?![\w-])/.test(location.hash)) return publicDashboard();   // no sign-in
  if (/^#\/(careers|reference)\b/.test(location.hash)) return (await import('./careers.js')).careersRoute({ logo, themeBtn }); // candidates and references: k12stack.org/jobs sends them here
  if (/^#\/d\//.test(location.hash)) return (await import('./portal.js')).portalRoute({ logo, themeBtn }); // a district's portals: linked from its own website
  if (/^#\/(sign|verify|signatures)\b/.test(location.hash)) return (await import('./sign.js')).route({ logo, themeBtn }); // signing links, Verify: no account
  if (/^#\/accept\//.test(location.hash)) return (await import('./pages/campus.js')).acceptRoute(decodeURIComponent(location.hash.slice('#/accept/'.length)), { logo, themeBtn }); // a sub's one-time job link: no sign-in
  try { await ensureSession(); } catch (e) { return launcher(e.message); }
  if (/^#\/start/.test(location.hash)) return startPage();
  if (!state.personas.length) { try { state.personas = await sel('demo_personas', 'key,label,description,stack,role_label,is_default,sort,person', q => q.order('sort')); } catch { /* not set up */ } }
  const want = route();
  const viaLink = followedLink; followedLink = false;
  try { state.me = await rpc('whoami'); } catch { state.me = {}; }
  // The district's sign-in rules (ID-02): a staff sign-in outside them is refused on the server; say why and sign out.
  if (state.me.signed_in) {
    try { const c = await rpc('check_sign_in'); if (c && c.allowed === false) { await sb.auth.signOut(); state.me = {}; toast(c.reason, 'bad'); return launcher(c.reason); } } catch { /* older database */ }
  }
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
    // The demo: open the stack in the URL. Choosing a stack (the launcher, a typed or bookmarked address) signs in as
    // its default role. A link clicked inside a screen never changes who you are: it keeps the same person (a teacher
    // stays the teacher), and if that person has no role there, it stays put rather than handing out a higher role.
    const cur = viaLink ? state.personas.find(x => x.key === state.me.persona) : null;
    const same = cur ? state.personas.find(x => x.stack === want.stack && x.person && x.person === cur.person) : null;
    if (cur && !same) {
      toast(`That screen is in the ${STACK_NAMES[want.stack] || 'another stack'}, which ${cur.role_label || 'your role'} doesn't use. To try it as one of its roles, open that stack from All stacks.`, 'bad');
      location.hash = `#/${state.me.stack}`;
      return;
    }
    const p = same || state.personas.find(x => x.stack === want.stack && x.is_default);
    if (!p) return launcher(STACK_NAMES[want.stack] ? `${STACK_NAMES[want.stack]} isn't in this demo yet.` : null);
    try {
      const r = await rpc('start_demo', { p_persona: p.key });
      if (r && r.allowed === false) return launcher(r.reason);
      if (r && r.new_sandbox) toast('Your private copy of the demo district is ready. Change anything: only you can see it.', 'ok');
      state.me = await rpc('whoami');
    } catch (e) { return launcher(e.message); }
  }
  // In the HR stack, someone without an HR role (an employee) sees only their own records
  const hrSelf = want.stack === 'hr' && (state.me.persona ? ['hr_employee', 'hr_hourly', 'hr_hiring_manager'].includes(state.me.persona)
    : !(state.me.roles || []).some(r => r.department === 'human_resources') && !(state.me.chief_of || []).includes('chro') && state.me.person?.level !== 5);
  // In the Campus stack, a substitute sees the sub screens
  const isSub = want.stack === 'campus' && (state.me.roles || []).some(r => r.base === 'Substitute');
  let menu = MENUS[state.me.renter_org ? 'facility_rentals_renter' : hrSelf ? 'hr_employee' : isSub ? 'campus_sub' : want.stack] || ['Overview'];
  // Some screens need a permission (Network); people without it don't see them in the menu
  const needs = MENU_NEEDS[want.stack];
  // A stack can also show screens by the part a person plays in it (manifest menuRoles: a server function that names
  // them; menuNeeds "role:<part>"). That is for focus only: every server function still checks who may see what.
  if (needs) {
    let mine = []; try { mine = await rpc('my_capabilities', { p_app: want.stack }); } catch { /* none */ }
    const rolesFn = OPERATIONS.find(x => x.id === want.stack)?.menuRoles;
    if (rolesFn) { try { mine = mine.concat((await rpc(rolesFn)).map(r => 'role:' + r)); } catch { /* none */ } }
    menu = menu.filter(v => !needs[v] || [].concat(needs[v]).some(c => mine.includes(c)));
  }
  state.view = menu.find(v => slug(v) === want.view) || menu[0];
  state.menu = menu;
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

// Grouping the launcher by chief was dead code reading a hardcoded chief per stack. If it comes back it reads
// stack_chiefs() instead, so it shows the district's own offices rather than the catalog's suggestion (0098).

// ---------- the launcher: the Stackverse ----------
function launcher(problem = null) {
  document.body.className = 'launch';
  if (isDistrict(state.me)) return districtLauncher(problem);
  const has = id => state.personas.some(p => p.stack === id);
  const tile = s => `<button class="stack ${s.live && has(s.id) ? 'live' : 'soon'}" data-s="${s.id}" ${s.live && has(s.id) ? '' : 'disabled'}>
      <div class="stacktop">${s.live && has(s.id) ? '<span class="badge live">Live demo</span>' : '<span class="badge">Coming soon</span>'}</div>
      <h3>${esc(s.name)}</h3><div class="tag">${esc(s.tag)}</div><p>${esc(s.blurb)}</p>
      ${s.modules ? `<ul class="mods">${s.modules.map(m => `<li>${esc(m)}</li>`).join('')}</ul>` : ''}
      ${s.live && has(s.id) ? '<span class="open">Open the stack</span>' : ''}</button>`;
  $('#app').innerHTML = `<div class="launch-wrap">
    <header class="lnav"><a class="logo" href="#/">${logo()}</a>${themeBtn}<span class="lnav-r">Live demo · ${esc(state.me?.district || 'Demo ISD (synthetic)')} · ${account(state.me)}</span></header>
    <section class="hero"><div class="eyebrow">Live demo</div>
      <h1>Just keep stacking.</h1>
      <p>Pick a stack and work in it. You get your own private copy of the demo district: submit a work order, turn a requisition into a purchase order, approve a change order. Nobody else sees your changes. Every screen runs on the real server rules: approval limits, separation of duties, Texas procurement thresholds and the audit log. The district is synthetic; nothing here is real data.</p>
      ${problem ? `<div class="notice dark">${esc(problem)}</div>` : ''}
      <p><a class="cta" href="#/start">Start your district's free pilot</a></p></section>
    <section class="layer"><div class="layerhead"><span class="eyebrow">Layer 1</span><h2>Core Stack</h2><p>The foundation every other stack plugs into.</p></div>
      <button class="stack core ${has('core') ? 'live' : 'soon'}" data-s="core" ${has('core') ? '' : 'disabled'}>
        <div class="stacktop"><span class="no">00</span><span class="badge live">System administrator</span></div>
        <h3>${esc(CORE.name)}</h3><div class="tag">${esc(CORE.tag)}</div><p>${esc(CORE.blurb)}</p>
        <ul class="mods">${CORE.modules.map(m => `<li>${esc(m)}</li>`).join('')}</ul><span class="open">Open Core</span></button></section>
    <section class="layer"><div class="layerhead"><span class="eyebrow">Layer 2</span><h2>The stacks</h2><p>The day-to-day engine. Your district decides who runs each stack, and every stack works through Core's people, records and events.</p></div>
      ${GROUPS.map(g => ({ g, list: OPERATIONS.filter(s => s.group === g.id).sort((a, b) => !!(b.live && has(b.id)) - !!(a.live && has(a.id))) })).filter(x => x.list.length)
        .map(x => `<div class="stackgroup" data-group="${x.g.id}"><h3 class="grouphead">${esc(x.g.name)}</h3><div class="stackgrid">${x.list.map(tile).join('')}</div></div>`).join('')}</section>
    <footer class="lfoot">District-owned. K12 Stack will be released as open source. <a href="https://www.k12stack.org" target="_blank" rel="noopener">k12stack.org</a> · <a href="#/public">Public bond dashboard</a> · <a href="/prototype/">Original prototype</a></footer>
  </div>`;
  bind('.stack.live', 'click', (e, el) => go(el.dataset.s));
  // Start fetching a stack's screens the moment the pointer or a finger reaches its card, so the click finds them ready.
  document.querySelectorAll('.stack.live').forEach(el => ['pointerenter', 'focus', 'touchstart'].forEach(ev =>
    el.addEventListener(ev, () => { pagesFor(el.dataset.s).catch(() => {}); }, { once: true, passive: true })));
  bindAccount();
  if (state.personas.length === 0 && !problem) {
    $('.hero').insertAdjacentHTML('beforeend', '<div class="notice dark">No demo logins are set up. Run <code>supabase/seed/demo.sql</code> in the demo project.</div>');
  }
}
// K12 Stack wordmark ("K12" stacked on "STACK"), same as k12stack.org. K12 takes the text color, STACK the brand blue.
const logo = () => `<svg viewBox="0 26.7 171.9 119.9" role="img" aria-label="K12 Stack"><path fill="currentColor" d="M0 100V27.7H20.2V56.9L41.1 27.7H63L43.1 55.3L66.2 100H45.3L29.2 69.5L20.2 81.1V100ZM82.1 100V48.9H70.1V38.7Q76.1 38.7 80.1 37.3Q84.1 35.9 86.4 33.4Q88.6 31 89.1 27.7H101.6V100ZM114 100V91.4V87Q114 81.5 116 77.6Q118 73.6 121.4 70.7Q124.7 67.8 128.7 65.6Q132.7 63.4 136.7 61.7Q140.7 59.9 144.1 58.2Q147.4 56.5 149.4 54.5Q151.5 52.5 151.5 49.9Q151.5 46.6 149.2 44.5Q147 42.4 143 42.4Q139 42.4 135.7 44.8Q132.3 47.2 131.2 53.2H112.9Q112.9 45.7 116.2 39.7Q119.5 33.7 126.2 30.2Q133 26.7 143.4 26.7Q152.2 26.7 158.6 29.6Q165 32.5 168.4 37.7Q171.9 42.8 171.9 49.7Q171.9 55.1 169.9 59Q168 62.9 164.7 65.5Q161.5 68.2 157.6 70.2Q153.8 72.1 149.9 73.6Q146.1 75.1 142.8 76.5Q139.6 78 137.6 79.8Q135.7 81.5 135.7 84H171.4V100Z"/><path fill="var(--brand)" d="M15.1 146.6Q12.4 146.6 9.9 146Q7.3 145.3 5.1 144Q3 142.7 1.6 140.6Q0.2 138.6 0 135.8H9.3Q9.6 137 10.3 137.9Q11.1 138.7 12.4 139.2Q13.8 139.6 15.6 139.6Q16.7 139.6 17.9 139.4Q19 139.1 19.8 138.5Q20.5 137.8 20.5 136.7Q20.5 135.2 19.3 134.7Q18.1 134.1 16.4 133.8L10.6 132.8Q7.6 132.2 5.4 130.9Q3.2 129.7 2.1 127.6Q1 125.5 1 122.6Q1 119.2 2.9 116.8Q4.8 114.3 8 113.1Q11.3 111.8 15.4 111.8Q19.8 111.8 22.9 113.1Q26 114.5 27.7 116.9Q29.4 119.3 29.4 122.5H20.4Q20.2 121.2 19.6 120.4Q18.9 119.6 17.8 119.2Q16.7 118.8 15.1 118.8Q12.6 118.8 11.6 119.7Q10.6 120.6 10.6 121.6Q10.6 122.7 11.4 123.4Q12.2 124.2 14.4 124.5L19.4 125.4Q23 125.9 25.2 127.3Q27.5 128.7 28.6 130.9Q29.7 133 29.7 135.7Q29.7 139 27.7 141.5Q25.8 143.9 22.5 145.3Q19.2 146.6 15.1 146.6ZM43.4 146.2V120.2H33.8V112.2H62.3V120.2H52.6V146.2ZM65.3 146.2 77.3 112.2H86.7L98.7 146.2H89.7L87.4 139.6H76.7L74.4 146.2ZM78.6 131.8H85.3L82 120.9ZM119.2 146.6Q114.3 146.6 110.7 144.3Q107 142 105 138Q103 133.9 103 128.7Q103 123.6 105 119.8Q107 115.9 110.6 113.8Q114.3 111.7 119.2 111.7Q123.3 111.7 126.5 113.3Q129.7 114.9 131.6 117.7Q133.6 120.5 134 124.2H124.4Q124.2 122.6 123.5 121.5Q122.8 120.3 121.6 119.7Q120.5 119.1 118.9 119.1Q117.2 119.1 115.9 120Q114.5 120.8 113.8 123Q113 125.1 113 128.9Q113 134.5 114.7 136.9Q116.3 139.3 118.9 139.3Q120.5 139.3 121.6 138.5Q122.8 137.7 123.5 136.4Q124.2 135.1 124.4 133.5H134Q133.6 136.1 132.8 138.5Q132 140.9 130.3 142.7Q128.7 144.6 126 145.6Q123.3 146.6 119.2 146.6ZM140.7 146.2V112.2H150.2V125.9L160.1 112.2H170.3L161 125.2L171.9 146.2H162L154.5 131.8L150.2 137.3V146.2Z"/></svg>`;
// Light/dark switch; index.html handles the click and remembers the choice.
const themeBtn = `<button class="themebtn" type="button" data-theme-toggle aria-label="Switch between light and dark mode"><svg class="moon" width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.75" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M12 3a6 6 0 0 0 9 9 9 9 0 1 1-9-9Z"/></svg><svg class="sun" width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.75" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><circle cx="12" cy="12" r="4"/><path d="M12 2v2M12 20v2M4.93 4.93l1.41 1.41M17.66 17.66l1.41 1.41M2 12h2M20 12h2M6.34 17.66l-1.41 1.41M19.07 4.93l-1.41 1.41"/></svg></button>`;

// ---------- your organization's launcher ----------
function districtLauncher(problem) {
  const me = state.me, on = new Set(me.apps || []);
  const tile = s => `<button class="stack live" data-s="${s.id}">
      <div class="stacktop"><span class="badge live">On</span></div>
      <h3>${esc(s.name)}</h3><div class="tag">${esc(s.tag)}</div><p>${esc(s.blurb)}</p><span class="open">Open the stack</span></button>`;
  const offList = OPERATIONS.filter(s => s.live && !on.has(s.id));
  $('#app').innerHTML = `<div class="launch-wrap">
    <header class="lnav"><a class="logo" href="#/">${logo()}</a>${themeBtn}<span class="lnav-r">${esc(me.org.name)} · ${account(me)}</span></header>
    <section class="hero"><div class="eyebrow">Your organization · cloud pilot</div>
      <h1>${esc(me.org.name)}</h1>
      <p>Core sets up your people, org chart, approval paths and settings. Open a stack to work in it. The cloud pilot is for operations data: please don't load student records.</p>
      ${problem ? `<div class="notice dark">${esc(problem)}</div>` : ''}</section>
    <section class="layer"><div class="layerhead"><span class="eyebrow">Layer 1</span><h2>Core Stack</h2><p>You set this up as the System Architect.</p></div>
      <button class="stack core live" data-s="core"><div class="stacktop"><span class="no">00</span><span class="badge live">System Architect</span></div>
        <h3>${esc(CORE.name)}</h3><div class="tag">${esc(CORE.tag)}</div><p>${esc(CORE.blurb)}</p><span class="open">Open Core</span></button></section>
    <section class="layer"><div class="layerhead"><span class="eyebrow">Layer 2</span><h2>Your stacks</h2><p>You work in these as the Director.</p></div>
      ${on.size ? `<div class="stackgrid">${OPERATIONS.filter(s => on.has(s.id)).map(tile).join('')}</div>` : '<div class="notice dark">No stacks yet. Add one below.</div>'}
      ${offList.length ? `<div class="addstacks"><h3>Add a stack</h3>${offList.map(s => `<label><input type="checkbox" value="${s.id}"> ${esc(s.name)} <small>${esc(s.tag)}</small></label>`).join('')}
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
  const shell = inner => `<div class="launch-wrap"><header class="lnav"><a class="logo" href="#/">${logo()}</a>${themeBtn}<span class="lnav-r">${account(me)}</span></header>${inner}
    <footer class="lfoot"><a href="https://k12stack.org/terms" target="_blank" rel="noopener">Terms of Service</a> · <a href="https://k12stack.org/privacy" target="_blank" rel="noopener">Privacy Policy</a> · <a href="#/">Back to the demo</a></footer></div>`;
  if (!me.signed_in) {
    $('#app').innerHTML = shell(`<section class="hero start"><div class="eyebrow">Free cloud pilot</div><h1>Start your district.</h1>
      <p>Sign in, name your organization and pick the stacks you want. You'll get Core plus those stacks, empty and ready for your data. Add more stacks any time.</p>
      <div class="signin-box">${await providerButtons()}
        <p class="small">By continuing you agree to the <a href="https://k12stack.org/terms" target="_blank" rel="noopener">Terms of Service</a> and <a href="https://k12stack.org/privacy" target="_blank" rel="noopener">Privacy Policy</a>. The pilot is for operations data; don't load student records.</p></div></section>`);
    bindAccount();
    wireProviders($('#app'), () => later.set('k12.after', '#/start'));
    return;
  }
  let orgs = [], catalog = [];
  try { orgs = await rpc('my_organizations'); } catch { /* none */ }
  try { catalog = await sel('stack_catalog', 'app_id,name,default_chief,status,sort', q => q.order('sort')); } catch { /* none */ }
  const blurb = id => OPERATIONS.find(s => s.id === id)?.blurb || '';
  $('#app').innerHTML = shell(`<section class="hero start"><div class="eyebrow">Signed in as ${esc(me.email || '')}</div>
      <h1>${orgs.length ? 'Your organizations' : 'Create your organization'}</h1>
      ${orgs.length ? `<div class="orglist">${orgs.map(o => `<div class="orgrow"><b>${esc(o.name)}</b> <small>${esc(o.role)}</small><button class="primary sm" data-org="${o.id}">Open</button></div>`).join('')}</div>
        <h2 class="mt">Create another</h2>` : '<p>Two minutes: a name, the stacks you want, and the pilot terms.</p>'}
      <form id="wizard" class="wizard">
        <label>1. Organization name<input name="name" required minlength="2" maxlength="120" placeholder="Smalltown ISD"></label>
        <fieldset><legend>2. Stacks to start with (Core is always on)</legend>
          <div class="pickgroup">
            ${catalog.map(c => { const soon = c.status && c.status !== 'live';
              return `<label class="pick ${soon ? 'soon' : ''}"><input type="checkbox" name="stack" value="${c.app_id}" ${soon ? 'disabled' : c.app_id === 'work_orders' ? 'checked' : ''}><span><b>${esc(c.name)}</b>${soon ? ' <span class="badge">Coming soon</span>' : ''}<small>${esc(blurb(c.app_id))}</small></span></label>`; }).join('')}</div>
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
      <a class="logo" href="#/" title="All stacks">${logo()}</a>
      <a class="back" href="#/">← All stacks</a>
      <div class="stackname">${esc(STACK_NAMES[stack] || '')}</div>
      <nav id="nav">${menu.map(v => `<a href="#/${stack}/${slug(v)}" class="${v === state.view ? 'on' : ''}">${esc(v)}</a>`).join('')}</nav>
      <div class="actas"><label>Acting as<select id="role">${roles.map(r => `<option value="${esc(r.key)}" ${r.key === acting ? 'selected' : ''}>${esc(r.role_label)}</option>`).join('')}</select></label>
        <small>${esc(roles.find(r => r.key === acting)?.description || '')}</small>
        <small class="who">${esc(me.person?.name || me.renter_org?.name || '')}</small></div>
    </aside>
    <div class="workarea"><div class="topbar"><button class="ghost menu" id="menu" aria-label="Menu">☰</button><span class="crumb">${esc(me.district || '')} · ${esc(STACK_NAMES[stack] || '')}</span>
      ${stack === 'business_office' ? `<form class="topsearch" id="fsearch" role="search"><input type="search" id="fq" placeholder="Search vendors, orders, invoices, checks, accounts or an amount" aria-label="Search Business and Finance"></form>` : ''}
      ${me.org?.kind === 'sandbox'
        ? `<span class="demo" title="Only you can see this copy. It is deleted after 7 days${me.org.expires_at ? ` (${new Date(me.org.expires_at).toLocaleDateString()})` : ''}.">Your private sandbox</span><button class="ghost small" id="resetbox" title="Throw away your changes and start from a fresh copy">Start over</button>`
        : isDistrict(me) ? `<span class="demo" title="The cloud pilot is for operations data. Don't load student records.">Pilot · no student records</span>`
        : `<span class="demo">Synthetic demo data</span>`}${me.person ? bellButton() : ''}${themeBtn}</div><main id="main"></main></div>`;
  $('#role').addEventListener('change', async e => {
    try {
      if (hats.length) await rpc('switch_hat', { p_person: e.target.value }); else await rpc('start_demo', { p_persona: e.target.value });
      toast(`Now acting as ${e.target.selectedOptions[0].text}`, 'ok'); await boot();
    }
    catch (err) { toast(err.message, 'bad'); }
  });
  $('#menu').addEventListener('click', () => document.body.classList.toggle('navopen'));
  wireBell();   // CM-01
  $('#fsearch')?.addEventListener('submit', async e => {   // UX-05
    e.preventDefault(); const q = $('#fq').value.trim(); if (!q) return;
    (await import('./finance-search.js')).financeSearch(q);
  });
  $('#resetbox')?.addEventListener('click', async () => {
    if (!confirm('Start over with a fresh copy of the demo district? Everything you changed will be deleted.')) return;
    try { await rpc('reset_sandbox'); state.me = {}; toast('Your sandbox was cleared. Open any stack for a fresh copy.', 'ok'); location.hash = '#/'; }
    catch (err) { toast(err.message, 'bad'); }
  });
}

async function render() {
  document.body.classList.remove('navopen');
  const ctx = { me: state.me, stack: route().stack, menu: state.menu || [] };
  loading(ctx.stack);   // whimsy while the screen loads; the screen replaces it
  const page = state.view === 'Import' ? importPage : state.view === 'Settings' && ctx.stack !== 'core' ? settingsPage
    : state.view === 'Signatures' ? (await import('./pages/signatures.js')).default.Signatures
    : (await pagesFor(ctx.stack))[state.view];
  try { await (page || (() => (main().innerHTML = head(state.view, 'Coming soon.'))))(ctx); }
  catch (e) { main().innerHTML = head(state.view) + `<div class="notice">${esc(e.message)}</div>`; }
}

// ---------- settings, shared by every stack: its own categories of the settings registry (work order task 8) ----------
async function settingsPage({ stack }) {
  const s = OPERATIONS.find(x => x.id === stack);
  const { settingsScreen } = await import('./pages/core.js');
  return settingsScreen({ categories: s?.settingsCategories || [], title: `${(s?.name || 'Stack').replace(/ Stack$/, '')} settings`,
    intro: 'The district choices this stack runs on, each with its owner and the rule behind it. You can change the ones you own; the server checks the owner and the limits. Every setting is also in Core › Settings.' });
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
    const XLSX = await import('./vendor/xlsx-0.18.5.mjs');
    const wb = XLSX.read(await file.arrayBuffer(), { type: 'array' });
    const name = wb.SheetNames.find(n => title && n === title.slice(0, 31)) || wb.SheetNames.find(n => n !== 'How to use') || wb.SheetNames[0];
    return cleanRows(XLSX.utils.sheet_to_json(wb.Sheets[name], { raw: false, defval: '' }));
  }
  const { parseCSV } = await import('/stacks/rentals/index.js');
  return cleanRows(parseCSV(await file.text()));
}
export function cleanRows(rows) {
  return rows
    .map(r => Object.fromEntries(Object.entries(r).filter(([k]) => k && !k.startsWith('__EMPTY')).map(([k, v]) => [k.trim(), String(v ?? '').trim()])))
    .filter(r => Object.values(r).some(v => v !== ''));
}

if (typeof window !== 'undefined' && document.getElementById('app')) boot();
