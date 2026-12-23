// K12 Stack demo app. No build step: plain ES modules, supabase-js from a CDN.
// Opens on the demo district's people: choose a role and work as that person (app/front.js). The server decides everything.
import { sb, $, main, esc, rpc, sel, toast, bind, onRerender, closeDialog, table, pill, head, card, kpis, big, loading, district } from './ui.js';
import { bellButton, wireBell } from './notifications.js';
import { CORE, GROUPS, OPERATIONS, STACK_NAMES, MENUS, MENU_NEEDS, IMPORT_KINDS, ALIASES } from './stacks.js';
import { logo, themeBtn, settingsBtn } from './brand.js';
import { stacksOf } from './roles.js';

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
let ntk = null;   // need-to-know.js, loaded with the first stack opened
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
let door = true;
if (typeof document !== 'undefined') document.addEventListener('click', e => {
  const a = e.target.closest?.('main a[href^="#/"], .mine a[href^="#/"]');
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
const isDistrict = me => !!(me && me.org && (me.signed_in && me.org.kind === 'district' || me.org.practice));   // a practice district works like a real one (0500)

async function signOut() {
  await sb.auth.signOut();
  state.me = null;
  if (location.hash && location.hash !== '#/') location.hash = '#/'; else boot();
}
// Leaving the demo keeps the visitor's private copy, so choosing a person again finds their changes
async function leaveDemo() {
  try { await rpc('end_demo'); } catch (e) { return toast(e.message, 'bad'); }
  state.me = null; if (location.hash !== '#/') location.hash = '#/'; else boot();
}
// New districts can sign up only where the deployment says so: DISTRICT_SIGNUP=open (app/build-config.mjs). The public
// demo leaves it off until K12 Stack is ready for real data; people whose district is already set up still sign in.
const signupOpen = () => typeof window !== 'undefined' && window.K12_CONFIG?.districtSignup === true;
const COMMUNITY = 'https://www.k12stack.org/community', WIKI = 'https://github.com/k12stack/k12-stack/wiki';
const account = me => me?.signed_in
  ? `<a href="#/start">${esc(me.email || 'Your account')}</a> · <a href="#/me/security">Sign-in security</a> · <button class="linkbtn" id="signout">Sign out</button>`
  : `<a href="#/start" class="signin">${signupOpen() ? 'Sign in · Start your district' : 'Sign in'}</a>`;
function bindAccount() { $('#signout')?.addEventListener('click', signOut); }

async function boot() {
  closeDialog();
  const first = door; door = false;
  if (!sb) { $('#app').innerHTML = `<div class="launch-wrap"><div class="notice dark">Not connected. Set <code>SUPABASE_URL</code> and <code>SUPABASE_PUBLISHABLE_KEY</code> in Vercel, then redeploy.</div></div>`; return; }
  if (/^#\/public(?![\w-])/.test(location.hash)) return publicDashboard();   // no sign-in
  if (/^#\/(careers|reference)\b/.test(location.hash)) return (await import('./careers.js')).careersRoute({ logo, themeBtn }); // candidates and references: k12stack.org/jobs sends them here
  if (/^#\/d\//.test(location.hash)) return (await import('./portal.js')).portalRoute({ logo, themeBtn }); // a district's portals: linked from its own website
  if (/^#\/(sign|verify|signatures)\b/.test(location.hash)) return (await import('./sign.js')).route({ logo, themeBtn }); // signing links, Verify: no account
  if (/^#\/accept\//.test(location.hash)) return (await import('./pages/campus.js')).acceptRoute(decodeURIComponent(location.hash.slice('#/accept/'.length)), { logo, themeBtn }); // a sub's one-time job link: no sign-in
  try { await ensureSession(); } catch (e) { return launcher(e.message); }
  if (/^#\/start/.test(location.hash)) return (await import('./start.js')).startPage({ state, account, bindAccount, later, open: signupOpen(), COMMUNITY }); // sign-in, your organizations, the setup wizard
  if (/^#\/setup(\/|$)/.test(location.hash)) return (await import('./setup.js')).setupRoute({ state });   // start your district, any file, lists out
  if (/^#\/api$/.test(location.hash)) return (await import('./api-settings.js')).apiRoute({ state });
  if (!state.personas.length) { try { state.personas = await sel('demo_personas', 'key,label,description,stack,role_label,is_default,sort,person', q => q.order('sort')); } catch { /* not set up */ } }
  const want = route();
  // Arriving from the App (app/me/) is a step in that person's work too: keep the same person.
  const viaLink = followedLink || later.get('k12.from') === 'app'; followedLink = false; later.del('k12.from');
  try { state.me = await rpc('whoami'); } catch { state.me = {}; }
  // The district's sign-in rules (ID-02): a staff sign-in outside them is refused on the server; say why and sign out.
  // A second sign-in step it still owes (0288, mfa) is a code or set-up screen instead, never a sign-out (app/mfa.js).
  if (state.me.signed_in) {
    let c; try { c = (await sb.rpc('check_sign_in')).data; } catch { /* older database */ }
    if (c?.mfa) { if (await (await import('./mfa.js')).gate(c, { logo, themeBtn, boot, signOut })) return; }
    else if (c?.allowed === false) { await sb.auth.signOut(); state.me = {}; toast(c.reason, 'bad'); return launcher(c.reason); }
    // Their staff access ended or is paused (0350), but the same sign-in is also a family's or an applicant's: it stays.
    if (c?.staff_ended) { state.me.org = null; return launcher(c.staff_ended); }
  }
  if (/^#\/me\/security/.test(location.hash)) return (await import('./mfa.js')).mine({ logo, themeBtn, signOut });
  // Back from Google or Microsoft: carry on where the visitor was headed
  const after = later.get('k12.after');
  if (after && state.me.signed_in) { later.del('k12.after'); location.hash = after; return; }
  // Signed in from the App's own sign-in screen: go back to it (only ever to /me)
  if (later.get('k12.after.path') === '/me' && state.me.signed_in) { later.del('k12.after.path'); location.href = '/me'; return; }
  // Working as System Architect for an hour (0354): Core and nothing else, until they go back or it runs out
  if (state.me.architect_until && want.stack !== 'core') { location.hash = '#/core'; return; }
  if (first && !location.hash && state.me.person?.level < 6) { location.replace('/me'); return; }
  if (!want.stack || want.stack === 'all') return launcher();
  if (state.me.architect_until) { /* the person stays who they are; no hat or demo login is switched */ }
  else if (isDistrict(state.me)) {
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
      toast(`That screen is in the ${STACK_NAMES[want.stack] || 'another stack'}, which ${cur.role_label || 'your role'} doesn't use. To see it, choose a role that does.`, 'bad');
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
  // Some screens need a permission (Network) or a part the person plays in the stack; people without it don't see
  // them in the menu, and the superintendent starts on a short one (need-to-know.js, menu-rules.js). That is for
  // focus only: every server function still checks who may see what.
  const def = OPERATIONS.find(x => x.id === want.stack);
  state.shown = null;
  if (def) {
    ntk ||= await import('./need-to-know.js');
    state.shown = await ntk.menuFor({ stack: want.stack, menu, own: MENU_NEEDS[want.stack], rolesFn: def.menuRoles, staff: !!state.me.person, view: want.view });
    menu = state.shown.menu;
  }
  state.view = menu.find(v => slug(v) === want.view) || (want.view === 'signatures' ? 'Signatures' : menu[0]); // signatures wait in to-dos (0299)
  state.menu = menu;
  renderShell(want.stack, menu);
  await render();
  ntk?.sayWhy(def && MENUS[want.stack], want.view, state.view);
}
onRerender(() => render());

// ---------- the public bond dashboard: totals only, off unless the district turns it on ----------
async function publicDashboard() {
  document.body.className = 'public';
  let d;
  // #/public/<district>: that district's page. #/public alone: the visitor's own district, or the demo
  const of = location.hash.match(/^#\/public\/([a-z0-9-]+)/)?.[1];
  try { d = await rpc('public_bond_dashboard', of ? { p_org: of } : {}); } catch (e) { d = { enabled: false, error: e.message }; }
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


// ---------- the front of the demo: choose a role, or browse by stack (app/front.js, loaded when it is shown) ----------
async function launcher(problem = null) {
  document.body.className = 'launch';
  if (isDistrict(state.me)) return districtLauncher(problem);
  (await import('./front.js')).front({ state, go, pagesFor, account, bindAccount, stacks: route().stack === 'all', signupOpen: signupOpen(), COMMUNITY, WIKI }, problem);
}
// ---------- your organization's launcher ----------
function districtLauncher(problem) {
  const me = state.me, on = new Set(me.apps || []);
  const tile = s => `<button class="stack live" data-s="${s.id}">
      <div class="stacktop"><span class="badge live">On</span></div>
      <h3>${esc(s.name)}</h3><div class="tag">${esc(s.tag)}</div><p>${esc(s.blurb)}</p><span class="open">Open the stack</span></button>`;
  const offList = OPERATIONS.filter(s => s.live && !on.has(s.id));
  $('#app').innerHTML = `<div class="launch-wrap">
    <header class="lnav"><a class="logo" href="#/">${logo()}</a>${themeBtn}<span class="lnav-r">${esc(me.org.name)} · ${account(me)}</span></header>
    <section class="hero"><div class="eyebrow">${me.org.practice ? 'Practice district · made-up data only, deleted after 7 days' : 'Your organization · cloud pilot'}</div>
      <h1>${esc(me.org.name)}</h1>
      <p>Core sets up your people, org chart, approval paths and settings. Open a stack to work in it. The cloud pilot is for operations data: please don't load student records.</p>
      ${problem ? `<div class="notice dark">${esc(problem)}</div>` : ''}
      <p><a class="cta" href="#/setup">Set up your district</a> <a class="cta ghost" href="/me">Your to-dos</a> <a class="cta ghost" href="#/api">API</a>${me.org.practice ? ' <button class="cta ghost" id="todemo">Back to the demo</button>' : ''}</p></section>
    <section class="layer"><div class="layerhead"><span class="eyebrow">Layer 1</span><h2>Core Stack</h2><p>You set this up as the System Architect.</p></div>
      <button class="stack core live" data-s="core"><div class="stacktop"><span class="no">00</span><span class="badge live">System Architect</span></div>
        <h3>${esc(CORE.name)}</h3><div class="tag">${esc(CORE.tag)}</div><p>${esc(CORE.blurb)}</p><span class="open">Open Core</span></button></section>
    <section class="layer"><div class="layerhead"><span class="eyebrow">Layer 2</span><h2>Your stacks</h2><p>You work in these as the Director.</p></div>
      ${on.size ? `<div class="stackgrid">${OPERATIONS.filter(s => on.has(s.id)).map(tile).join('')}</div>` : '<div class="notice dark">No stacks yet. Add one below.</div>'}
      ${offList.length ? `<div class="addstacks"><h3>Add a stack</h3>${offList.map(s => `<label><input type="checkbox" value="${s.id}"> ${esc(s.name)} <small>${esc(s.tag)}</small></label>`).join('')}
        <button class="primary" id="addstacks">Add selected stacks</button></div>` : ''}</section>
    <footer class="lfoot"><a href="https://k12stack.org/terms" target="_blank" rel="noopener">Terms</a> · <a href="https://k12stack.org/privacy" target="_blank" rel="noopener">Privacy</a> · <a href="${WIKI}" target="_blank" rel="noopener">Guide</a> · <a href="#/start">Switch organization</a></footer>
  </div>`;
  bind('.stack.live', 'click', (e, el) => go(el.dataset.s));
  bindAccount();
  $('#todemo')?.addEventListener('click', async () => { try { await rpc('use_practice', { p_on: false }); state.me = null; boot(); } catch (e) { toast(e.message, 'bad'); } });
  $('#addstacks')?.addEventListener('click', async () => {
    const ids = [...document.querySelectorAll('.addstacks input:checked')].map(i => i.value);
    if (!ids.length) return toast('Pick at least one stack.', 'bad');
    try { const r = await rpc('add_stacks', { p_app_ids: ids }); if (r.allowed === false) return toast(r.reason, 'bad'); toast('Added. You run them as the Director.', 'ok'); await boot(); }
    catch (e) { toast(e.message, 'bad'); }
  });
}

// ---------- inside a stack ----------
function renderShell(stack, menu) {
  document.body.className = 'work';
  const me = state.me;
  const hats = isDistrict(me) ? (me.hats || []) : [];
  const roles = hats.length ? hats.map(h => ({ key: h.person, role_label: h.label, description: h.level >= 6 ? 'Sets up Core. Never approves.' : 'Runs the stacks you turned on.' }))
    : isDistrict(me) ? [{ key: me.person?.id, role_label: me.person?.title || 'Staff', description: '' }]   // a district's own staff are themselves, never a demo role
                            : state.personas.filter(p => p.stack === stack);
  const demo = !hats.length && !!me.persona;
  // The demo: every stack this person works in, one tap apart, as the same person
  const mine = demo ? stacksOf(state.personas, state.personas.find(p => p.key === me.persona)) : [];
  const acting = isDistrict(me) ? me.person?.id : me.persona;
  $('#app').innerHTML = `<a class="skip" href="#main" id="skip">Skip to the screen</a><aside class="side">
      <a class="logo" href="#/" title="${demo ? 'Change user' : 'All stacks'}">${logo()}</a>
      <a class="back" href="#/">← ${demo ? 'Change user' : 'All stacks'}</a>
      ${demo && me.person?.level < 6 ? `<nav class="mine" aria-label="Your work"><a href="/me">My to-dos</a>${mine.length > 1 ? (mine.length > 8 ? '<details><summary>Stacks</summary>' : '') + mine.map(id => `<a href="#/${id}" class="${id === stack ? 'on' : ''}"${id === stack ? ' aria-current="true"' : ''}>${esc(STACK_NAMES[id].replace(/ Stack$/, ''))}</a>`).join('') + (mine.length > 8 ? '</details>' : '') : ''}</nav>` : ''}
      <div class="stackname">${esc(STACK_NAMES[stack] || '')}</div>
      <nav id="nav" aria-label="Screens">${menu.map(v => `<a href="#/${stack}/${slug(v)}" class="${v === state.view ? 'on' : ''}"${v === state.view ? ' aria-current="page"' : ''}>${esc(v)}</a>`).join('')}</nav>
      ${ntk?.allScreens(state.shown) || ''}
      <div class="actas">${me.architect_until ? '<small>System Architect. Sets up Core. Never approves.</small>' : `<label>Acting as<select id="role">${roles.map(r => `<option value="${esc(r.key)}" ${r.key === acting ? 'selected' : ''}>${esc(r.role_label)}</option>`).join('')}</select></label>
        <small>${esc(roles.find(r => r.key === acting)?.description || '')}</small>`}
        <small class="who">${esc(me.person?.name || me.renter_org?.name || '')}</small></div>
    </aside>
    <div class="workarea"><div class="topbar"><button class="ghost menu" id="menu" aria-label="Menu" aria-expanded="false">☰</button><span class="crumb">${esc(me.district || '')} · ${esc(STACK_NAMES[stack] || '')}</span>
      ${stack === 'business_office' ? `<form class="topsearch" id="fsearch" role="search"><input type="search" id="fq" placeholder="Search vendors, orders, invoices, checks, accounts or an amount" aria-label="Search Business and Finance"></form>` : ''}
      ${me.org?.practice ? `<span class="demo">Practice district, made-up data only</span>` : me.org?.kind === 'sandbox'
        ? `<span class="demo" title="Only you can see this copy. It is deleted after 7 days${me.org.expires_at ? ` (${new Date(me.org.expires_at).toLocaleDateString()})` : ''}.">Your private sandbox</span><button class="ghost small" id="resetbox" title="Throw away your changes and start from a fresh copy">Start over</button>`
        : isDistrict(me) ? `<span class="demo" title="The cloud pilot is for operations data. Don't load student records.">Pilot · no student records</span>`
        : `<span class="demo">Synthetic demo data</span>`}${me.person ? `<button class="ghost small" id="scandoc" aria-label="Scan a document">Scan<span class="wide"> a document</span></button>${bellButton()}` : ''}${themeBtn}${settingsBtn}</div><main id="main" tabindex="-1"></main></div>`;
  if (me.architect_until) import('./architect.js').then(m => m.architectBand(me.architect_until));
  $('#role')?.addEventListener('change', async e => {
    try {
      if (hats.length) await rpc('switch_hat', { p_person: e.target.value }); else await rpc('start_demo', { p_persona: e.target.value });
      toast(`Now acting as ${e.target.selectedOptions[0].text}`, 'ok'); await boot();
    }
    catch (err) { toast(err.message, 'bad'); }
  });
  $('#menu').addEventListener('click', e => e.currentTarget.setAttribute('aria-expanded', String(document.body.classList.toggle('navopen'))));
  $('#skip').addEventListener('click', e => { e.preventDefault(); main().focus(); });   // the hash is the address of a screen, so the link moves focus itself
  ntk?.wireAllScreens(state.shown, boot);
  wireBell();   // CM-01
  $('#settings').addEventListener('click', async () => (await import('./settings.js')).openSettings({ me, label: me.role_label || roles.find(r => r.key === acting)?.role_label, signOut: demo ? leaveDemo : signOut }));
  $('#scandoc')?.addEventListener('click', async () => (await import('./doc-scan.js')).scanDocument({ demo: !isDistrict(me) }));   // 0310
  $('#fsearch')?.addEventListener('submit', async e => {   // UX-05
    e.preventDefault(); const q = $('#fq').value.trim(); if (!q) return;
    (await import('./finance-search.js')).financeSearch(q);
  });
  $('#resetbox')?.addEventListener('click', async () => {
    if (await (await import('./settings.js')).startOver()) { state.me = {}; location.hash = '#/'; }
  });
}

let lastScreen = '';
async function render() {
  document.body.classList.remove('navopen'); $('#menu')?.setAttribute('aria-expanded', 'false');
  district.apps = isDistrict(state.me) ? state.me.apps || [] : null;
  const ctx = { me: state.me, stack: route().stack, menu: state.menu || [] };
  loading(ctx.stack);   // whimsy while the screen loads; the screen replaces it
  if (await ntk?.noticeFirst(ctx.stack, state.view, render)) return;   // the notice before a protected record
  const page = state.view === 'Import' ? importPage : state.view === 'Settings' && ctx.stack !== 'core' ? settingsPage
    : state.view === 'Signatures' ? (await import('./pages/signatures.js')).default.Signatures
    : (await pagesFor(ctx.stack))[state.view];
  try { await (page || (() => (main().innerHTML = head(state.view, 'Coming soon.'))))(ctx);
    if (state.view === 'Settings') { const { demoLine } = await import('./settings.js'); if (state.view === 'Settings') main().insertAdjacentHTML('afterbegin', demoLine(state.me, state.me.role_label)); } }
  catch (e) { main().innerHTML = head(state.view) + `<div class="notice">${esc(e.message)}</div>`; }
  import('./setup.js').then(m => m.onScreen(ctx, state.view, isDistrict(state.me))).catch(() => {});
  // The tab and a screen reader say which screen this is, and the keyboard starts at its top (WCAG 2.4.2, 2.4.3)
  const screen = `${ctx.stack}/${state.view}`, h1 = main()?.querySelector('h1');
  document.title = `${h1?.textContent.trim() || state.view} · ${(STACK_NAMES[ctx.stack] || '').replace(/ Stack$/, '')} · K12 Stack`;
  if (lastScreen && lastScreen !== screen && h1 && !document.querySelector('dialog[open]') && !main().contains(document.activeElement)) { h1.tabIndex = -1; h1.focus({ preventScroll: true }); }
  lastScreen = screen;
}

// ---------- settings, shared by every stack (work order task 8) ----------
async function settingsPage({ stack }) {
  const s = OPERATIONS.find(x => x.id === stack);
  const { settingsScreen } = await import('./pages/core.js');
  return settingsScreen({ categories: s?.settingsCategories || [], title: `${(s?.name || 'Stack').replace(/ Stack$/, '')} settings`,
    intro: 'The district choices this stack runs on, each with its owner and the rule behind it. You can change the ones you own; the server checks the owner and the limits. Every setting is also in Core › Settings.' });
}

// ---------- bulk import, shared by every stack ----------
async function importPage({ stack }) {
  let kinds = await sel('import_kinds', 'kind,title,description,who,columns,sort,in_pieces', q => q.order('sort'));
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
    card('Upload', `<p>Your export has other column names, or is a Word file or a PDF? <a href="#/setup/${stack}/${k.kind}">Match its columns</a>.</p><form class="row"><label>Sheet (CSV or Excel)<input type="file" id="file" accept=".csv,.xlsx,.xls"></label>
          <button class="ghost" id="check" disabled>Check</button><button class="primary" id="load" disabled>Load</button></form><div id="result" role="status"></div>`) + '<div id="loads"></div>';
  const big = await import('./loads.js'); big.loadsCard($('#loads'));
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
    try {
      rows = await readSheet(f, k.title); const large = rows.length > big.BIG;
      $('#result').innerHTML = `<p>${rows.length} rows read from ${esc(f.name)}.</p>` + (large ? big.bigChoice(k, rows.length) + '<div id="tried"></div>' : '');
      $('#check').disabled = large; $('#load').disabled = true;
      if (large) big.wireBig(k, rows, fname, some => run(false, some, $('#tried')), $('#loads'));
    }
    catch (err) { $('#result').innerHTML = `<div class="notice">${esc(err.message)}</div>`; }
  });
  const run = async (commit, some = rows, out = $('#result')) => {
    const { data, error } = await sb.rpc('import_rows', { p_kind: k.kind, p_rows: some, p_commit: commit, p_filename: fname });
    if (error || data?.reason) { out.innerHTML = `<div class="notice">${esc(error?.message || data.reason)}</div>`; return; }
    out.innerHTML = `<p><b>${esc(data.status)}</b>: ${data.rows} rows, ${data.errors} problems.</p>` +
      table(data.results, [{ h: 'Row', k: 'row', num: true }, { h: '', html: r => r.ok ? pill(r.skipped ? 'Skipped' : 'OK', 'ok') : pill('Problem', 'bad') }, { h: 'Message', k: 'message' }]);
    $('#load').disabled = commit || data.errors > 0 || some !== rows;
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
    .map(r => Object.fromEntries(Object.entries(r).filter(([k]) => k && !k.startsWith('__EMPTY')).map(([k, v]) => [k.trim(), String(v ?? '').trim().replace(/^'(?=[=+\-@])/, '')]).filter(([k]) => k !== 'problem')))   // the reason column of a file sent back to fix
    .filter(r => Object.values(r).some(v => v !== ''));
}

if (typeof window !== 'undefined' && document.getElementById('app')) boot();
