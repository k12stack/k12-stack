// K12 Stack demo app. No build step: plain ES modules.
// Opens on the demo's people: choose a role and work as that person (app/front.js). The server decides everything.
import { sb, $, main, esc, rpc, sel, toast, onRerender, closeDialog, head, loading, district,
  begin, latest, drawn, always, missed, problem, onAgain, SKELETON } from './ui.js';
import { titleFor, nameTab } from './titles.js';
import { fiscal, zone } from './today.js';
import { bellButton, wireBell } from './notifications.js';
import { CORE, OPERATIONS, STACK_NAMES, MENUS, MENU_NEEDS, ALIASES } from './stacks.js';
import { logo, themeBtn, settingsBtn } from './brand.js';
import { stacksOf } from './roles.js';
import { demoPeople } from './demo-keep.js';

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
onAgain(() => boot());
// A link clicked inside a screen is a step in the current person's work, not a choice of role. Remember that it was
// a link, so the demo keeps the same person instead of signing in as the other stack's default role (see boot).
let followedLink = false;
let door = true;
if (typeof document !== 'undefined') document.addEventListener('click', e => {
  const a = e.target.closest?.('main a[href^="#/"], .mine a[href^="#/"]');
  if (a && !e.defaultPrevented && e.button === 0 && !e.metaKey && !e.ctrlKey && !e.shiftKey) followedLink = true;
}, true);

async function ensureSession() {
  if ((await sb.auth.getSession()).data.session) return;
  const { error } = await sb.auth.signInAnonymously();
  if (error && (!error.status || error.status >= 429 || /fetch|network|timeout/i.test(error.message))) throw Object.assign(new Error("K12 Stack isn't answering right now. Try again in a moment."), { kind: 'busy' });
  if (error) throw new Error("The demo isn't set up on this site yet. Tell your technology office.");
}

// Session storage, if there is any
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

// A change of person is one at a time and always finishes, so two quick choices end on the second one, not on whichever
// the server answered last
let changing = Promise.resolve();
const becoming = ask => { const next = changing.then(() => always(ask)); changing = next.catch(() => {}); return next; };

// Every change of address comes through here. It takes the next number (ui.js, begin): the tab and the page say so at once,
// and an older change that is still waiting for an answer stops there and never draws over this one.
async function boot() {
  closeDialog();
  const first = door; door = false;
  const my = begin();
  nameTab(titleFor(location.hash));
  if (!sb) { $('#app').innerHTML = `<div class="launch-wrap"><div class="notice dark">Not connected. Set <code>SUPABASE_URL</code> and <code>SUPABASE_PUBLISHABLE_KEY</code> in Vercel, then redeploy.</div></div>`; return; }
  onTheWay();
  try { await openAddress(my, first); } catch (e) { if (latest(my)) notNow(e); } finally { drawn(my); }
}
// What shows while the next screen is on its way: the menu already on the new screen, and an empty page under it
function onTheWay() {
  if (scrollY) scrollTo({ top: 0, behavior: 'instant' });
  const want = route(), side = $('#nav'), at = location.hash, was = state.path, page = at.split('?')[0]; state.path = page;
  // A district's own pages keep their header. Another child or another tab is marked at once, and the last one's page goes
  if (/^#\/(d|careers)\//.test(at) && document.body.matches('.portal, .careers')) {
    document.querySelectorAll('.kidpick a, .cptabs a').forEach(a => { const on = a.getAttribute('href') === at; if (a.closest('.kidpick')) { a.classList.toggle('primary', on); a.classList.toggle('ghost', !on); a.setAttribute('aria-current', on); } else on ? a.setAttribute('aria-current', 'page') : a.removeAttribute('aria-current'); });
    const wait = `${SKELETON}<p class="loadline" role="status">Getting this page…</p>`, c = $('#cpage');
    if (c && was === page) { c.innerHTML = wait; return; }
    const w = $('.launch-wrap'); if (w) { [...w.children].forEach(x => x.matches('header, footer') || x.remove()); w.querySelector('header')?.insertAdjacentHTML('afterend', `<div id="cwait">${wait}</div>`); return; }
  }
  if (side && want.stack && state.at === want.stack) {
    side.querySelectorAll('a').forEach(a => { const on = a.getAttribute('href') === `#/${want.stack}/${want.view}` || !want.view && a.getAttribute('href') === `#/${want.stack}/${slug(state.menu?.[0] || '')}`;
      a.classList.toggle('on', on); on ? a.setAttribute('aria-current', 'page') : a.removeAttribute('aria-current'); });
    loading(want.stack);
  } else if (side || !document.querySelector('#app .launch-wrap .rolegrid, #app .launch-wrap .stackgrid')) {
    document.body.className = 'work opening'; state.at = null;
    $('#app').innerHTML = `<div class="workarea"><div class="topbar"><a class="logo" href="#/">${logo()}</a></div><main id="main" tabindex="-1"></main></div>`; loading(want.stack);
  }
}
// No answer just now. The person stays who they are and where they are: nothing is signed out and no role is picked again.
function notNow(e) {
  if (!main() || !document.querySelector('#nav')) {
    document.body.className = 'work opening'; state.at = null;
    $('#app').innerHTML = `<div class="workarea"><div class="topbar"><a class="logo" href="#/">${logo()}</a>${themeBtn}</div><main id="main" tabindex="-1"></main></div>`;
  }
  const who = state.me?.person?.name || state.me?.role_label;
  main().innerHTML = head(titleFor(location.hash).split(' · ')[0]) + problem(e) + (e.kind !== 'busy' ? '' : `<p class="muted">${who ? `You are still ${esc(who)}, and your changes are kept.` : 'Your place in the demo is kept.'}</p>`);
}

async function openAddress(my, first) {
  const live = () => latest(my), at = location.hash;
  if (/^#\/public(?![\w-])/.test(at)) return (await import('./public-bond.js')).publicDashboard();   // no sign-in
  if (/^#\/(careers|reference)\b/.test(at)) return (await import('./careers.js')).careersRoute({ logo, themeBtn }); // candidates and references: k12stack.org/jobs sends them here
  if (/^#\/d\//.test(at)) return (await import('./portal.js')).portalRoute({ logo, themeBtn }); // a district's portals: linked from its own website
  if (/^#\/(sign|verify|signatures)\b/.test(at)) return (await import('./sign.js')).route({ logo, themeBtn }); // signing links, Verify: no account
  if (/^#\/accept\//.test(at)) return (await import('./pages/campus.js')).acceptRoute(decodeURIComponent(at.slice('#/accept/'.length)), { logo, themeBtn }); // a sub's one-time job link: no sign-in
  try { await ensureSession(); } catch (e) { if (e.kind === 'busy') throw e; return live() && launcher(e.message); }
  await changing;
  if (!live()) return;
  if (/^#\/start/.test(at)) return (await import('./start.js')).startPage({ state, account, bindAccount, later, open: signupOpen(), COMMUNITY }); // sign-in, your organizations, the setup wizard
  if (/^#\/setup(\/|$)/.test(at)) return (await import('./setup.js')).setupRoute({ state });   // start your district, any file, lists out
  if (/^#\/api$/.test(at)) return (await import('./api-settings.js')).apiRoute({ state });
  const asked = rpc('whoami'); asked.catch(() => {});
  if (!state.personas.length) await always(() => demoPeople(sel, state));
  const want = route();
  // Arriving from the App (app/me/) is a step in that person's work too: keep the same person.
  const viaLink = followedLink || later.get('k12.from') === 'app'; followedLink = false; later.del('k12.from');
  // No answer is not "nobody": it goes to notNow, with the person kept as they were
  const me = await asked;
  if (!live()) { followedLink ||= viaLink; return; }
  state.me = me || {};
  // The district's sign-in rules (ID-02): a staff sign-in outside them is refused on the server; say why and sign out.
  // A second sign-in step it still owes (0288, mfa) is a code or set-up screen instead, never a sign-out (app/mfa.js).
  if (state.me.signed_in) {
    let c; try { c = (await sb.rpc('check_sign_in')).data; } catch { /* older database */ }
    if (!live()) return;
    if (c?.mfa) { if (await (await import('./mfa.js')).gate(c, { logo, themeBtn, boot, signOut })) return; }
    else if (c?.allowed === false) { await sb.auth.signOut(); state.me = {}; toast(c.reason, 'bad'); return launcher(c.reason); }
    // Their staff access ended or is paused (0350), but the same sign-in is also a family's or an applicant's: it stays.
    if (c?.staff_ended) { state.me.org = null; return launcher(c.staff_ended); }
  }
  if (/^#\/me\/security/.test(at)) return (await import('./mfa.js')).mine({ logo, themeBtn, signOut });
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
      try { await becoming(() => rpc('switch_hat', { p_person: hat.person })); } catch (e) { if (e.kind === 'busy') throw e; return live() && launcher(e.message); }
      if (!live()) return;
      state.me = await rpc('whoami');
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
    let r; try { r = await becoming(() => rpc('start_demo', { p_persona: p.key })); } catch (e) { if (e.kind !== 'denied') throw e; return live() && launcher(e.message); }
    if (r?.new_sandbox) toast('Your private copy of the demo district is ready. Change anything: only you can see it.', 'ok');
    if (!live()) return;
    state.me = await rpc('whoami');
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
  ntk ||= await import('./need-to-know.js');
  if (def) {
    state.shown = await ntk.menuFor({ stack: want.stack, menu, own: MENU_NEEDS[want.stack], rolesFn: def.menuRoles, staff: !!state.me.person, view: want.view });
    menu = state.shown.menu;
  }
  if (!live()) return;
  state.view = menu.find(v => slug(v) === want.view) || (want.view === 'signatures' ? 'Signatures' : menu[0]); // signatures wait in to-dos (0299)
  state.menu = menu;
  renderShell(want.stack, menu);
  await draw(my);
  if (live()) ntk?.sayWhy(def && MENUS[want.stack], want.view, state.view);
}
onRerender(() => render());

// ---------- the front of the demo: choose a role, or browse by stack (app/front.js, loaded when it is shown) ----------
async function launcher(problem = null) {
  state.at = null;
  document.body.className = 'launch';
  if (isDistrict(state.me)) return (await import('./district.js')).districtLauncher({ state, go, account, bindAccount, boot, WIKI }, problem);
  (await import('./front.js')).front({ state, go, pagesFor, account, bindAccount, stacks: route().stack === 'all', signupOpen: signupOpen(), COMMUNITY, WIKI }, problem);
}
// ---------- inside a stack ----------
// The menu on a phone: it opens over the screen and closes by its ×, a tap beside it, or Escape
function sideMenu(open, back = false) {
  document.body.classList.toggle('navopen', open); $('#menu')?.setAttribute('aria-expanded', String(open));
  const s = $('.side-scrim'); if (s) s.hidden = !open;
  if (open) $('.side-close')?.focus(); else if (back) $('#menu')?.focus();
}
if (typeof document !== 'undefined') document.addEventListener('keydown', e => { if (e.key === 'Escape' && document.body.classList.contains('navopen') && !document.querySelector('dialog[open]')) sideMenu(false, true); });
function renderShell(stack, menu) {
  state.at = stack;
  document.body.className = 'work';
  const me = state.me;
  const hats = isDistrict(me) ? (me.hats || []) : [];
  const roles = hats.length ? hats.map(h => ({ key: h.person, role_label: h.label, description: h.level >= 6 ? 'Sets up Core. Never approves.' : 'Runs the stacks you turned on.' }))
    : isDistrict(me) ? [{ key: me.person?.id, role_label: me.person?.title || 'Staff', description: '' }]   // a district's own staff are themselves, never a demo role
                            : state.personas.filter(p => p.stack === stack);
  const demo = !hats.length && !!me.persona;
  // The demo: every stack this person works in, one tap apart, as the same person
  const T = ntk?.tiers, five = !!T?.everyday(me);   // loaded with the stack (app/tiers.js), not with the first page
  const mine = demo ? stacksOf(state.personas, state.personas.find(p => p.key === me.persona)) : five ? (me.apps || []).filter(id => STACK_NAMES[id] && id !== 'core') : [];
  // Everyday staff start on five choices; every stack they have is under All tools (app/tiers.js)
  const folded = five || mine.length > 8, [daily, rest] = T ? T.split(stack, menu) : [menu, []];
  const acting = isDistrict(me) ? me.person?.id : me.persona;
  const item = v => `<a href="#/${stack}/${slug(v)}" class="${v === state.view ? 'on' : ''}"${v === state.view ? ' aria-current="page"' : ''}>${esc(v)}</a>`;
  $('#app').innerHTML = `<a class="skip" href="#main" id="skip">Skip to the screen</a><aside class="side" id="side"><button type="button" class="side-close" aria-label="Close menu">×</button>
      <a class="logo" href="#/" title="${demo ? 'Change user' : five ? 'All tools' : 'All stacks'}">${logo()}</a>
      <a class="back" href="#/"><span aria-hidden="true">←</span> ${demo ? 'Change user' : five ? 'All tools' : 'All stacks'}</a>
      ${me.person?.level < 6 && (demo || five) ? `<nav class="mine" aria-label="Your work">${five ? T.FIVE.map(p => `<a href="/me#${p.id}">${esc(p.name)}</a>`).join('') : '<a href="/me">My to-dos</a>'}${mine.length > (five ? 0 : 1) ? (folded ? `<details><summary>${five ? 'All tools' : 'Stacks'}</summary>` : '') + mine.map(id => `<a href="#/${id}" class="${id === stack ? 'on' : ''}"${id === stack ? ' aria-current="true"' : ''}>${esc(STACK_NAMES[id].replace(/ Stack$/, ''))}</a>`).join('') + (folded ? '</details>' : '') : ''}</nav>` : ''}
      <div class="stackname">${esc(STACK_NAMES[stack] || '')}</div>
      <nav id="nav" aria-label="Screens">${daily.map(item).join('')}${rest.length ? `<div class="navmore">More screens</div>${rest.map(item).join('')}` : ''}</nav>
      ${ntk?.allScreens(state.shown) || ''}
      <div class="actas">${me.architect_until ? '<small>System Architect. Sets up Core. Never approves.</small>' : `<label>Acting as<select id="role">${roles.map(r => `<option value="${esc(r.key)}" ${r.key === acting ? 'selected' : ''}>${esc(r.role_label)}</option>`).join('')}</select></label>
        <small class="asfull">${esc(roles.find(r => r.key === acting)?.role_label || '')}</small><small>${esc(roles.find(r => r.key === acting)?.description || '')}</small>`}
        <small class="who">${esc(me.person?.name || me.renter_org?.name || '')}</small></div>
    </aside><div class="side-scrim" hidden></div>
    <div class="workarea"><div class="topbar"><button class="ghost menu" id="menu" aria-label="Menu" aria-controls="side" aria-expanded="false">☰</button><span class="crumb">${esc(me.district || '')} · ${esc(STACK_NAMES[stack] || '')}</span>
      ${stack === 'business_office' ? `<form class="topsearch" id="fsearch" role="search"><input type="search" id="fq" placeholder="Search vendors, orders, invoices, checks, accounts or an amount" aria-label="Search Business and Finance"></form>` : ''}
      ${me.org?.practice ? `<span class="demo">Practice district, made-up data only</span>` : me.org?.kind === 'sandbox'
        ? `<span class="demo" title="Only you can see this copy. It is deleted after 7 days${me.org.expires_at ? ` (${new Date(me.org.expires_at).toLocaleDateString('en-US', { timeZone: zone.tz })})` : ''}.">Your private demo</span><button class="ghost small" id="resetbox" title="Throw away your changes and start from a fresh copy">Start over</button>`
        : isDistrict(me) ? `<span class="demo" title="The cloud pilot is for operations data. Don't load student records.">Pilot · no student records</span>`
        : `<span class="demo">Made-up demo data</span>`}${me.person ? `<button class="ghost small" id="scandoc" aria-label="Scan a document">Scan<span class="wide"> a document</span></button>${bellButton()}` : ''}${themeBtn}${settingsBtn}</div><main id="main" tabindex="-1"></main></div>`;
  if (me.architect_until) import('./architect.js').then(m => m.architectBand(me.architect_until));
  $('#role')?.addEventListener('change', async e => {
    const to = e.target.value, text = e.target.selectedOptions[0].text; e.target.disabled = true; loading(stack);
    try { await becoming(() => hats.length ? rpc('switch_hat', { p_person: to }) : rpc('start_demo', { p_persona: to })); toast(`Now acting as ${text}`, 'ok'); }
    catch (err) { toast(err.message, 'bad'); }
    await boot();   // whoever the server says this is now, and their screen
  });
  $('#menu').addEventListener('click', () => sideMenu(!document.body.classList.contains('navopen')));
  for (const x of ['.side-close', '.side-scrim']) $(x).addEventListener('click', () => sideMenu(false, true));
  $('#skip').addEventListener('click', e => { e.preventDefault(); main().focus(); });   // the hash is the address of a screen, so the link moves focus itself
  ntk?.wireAllScreens(state.shown, boot);
  always(() => wireBell());   // CM-01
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
/** Draw the screen again, after something was saved or a choice on it changed. */
async function render() { const my = begin(); try { await draw(my); } finally { drawn(my); } }
async function draw(my) {
  sideMenu(false);
  district.apps = isDistrict(state.me) ? state.me.apps || [] : null; district.who = state.me.person?.id; fiscal.month = state.me.fiscal_start || 7; zone.tz = state.me.time_zone || 'America/Chicago';
  const ctx = { me: state.me, stack: state.at || route().stack, menu: state.menu || [] }, view = state.view, live = () => latest(my) && !!main();
  const screen = `${ctx.stack}/${view}`;
  loading(ctx.stack);   // whimsy while the screen loads; the screen replaces it
  try {
    if (await ntk?.noticeFirst(ctx.stack, view, render, state.me.person?.level > 0)) return;   // the notice before a protected record
    const page = view === 'Import' ? c => import('./import-page.js').then(m => m.importPage(c, state, render)) : view === 'Settings' && ctx.stack !== 'core' ? settingsPage
      : view === 'Signatures' ? (await import('./pages/signatures.js')).default.Signatures
      : (await pagesFor(ctx.stack))[view];
    if (!live()) return;
    await (page || (() => (main().innerHTML = head(view, 'Coming soon.'))))(ctx);
    if (!live()) return;
    if (view === 'Settings') { const { demoLine } = await import('./settings.js'); if (live()) main().insertAdjacentHTML('afterbegin', demoLine(state.me, state.me.role_label)); }
    // Part of the screen had no answer: the rest is there, and it says what is not
    if (missed() && !main().querySelector('.problem')) main().insertAdjacentHTML('afterbegin', problem(Object.assign(new Error("Part of this screen didn't load, so what you see may be incomplete. Your access hasn't changed. Try again in a moment."), { kind: 'busy' })));
  } catch (e) { if (!live()) return; console.warn(`${screen}: ${e.message}`); main().innerHTML = head(view) + problem(e); }
  import('./setup.js').then(m => latest(my) && m.onScreen(ctx, view, isDistrict(state.me))).catch(() => {});
  // The tab and a screen reader say which screen this is, and the keyboard starts at its top (WCAG 2.4.2, 2.4.3)
  const h1 = main()?.querySelector('h1');
  nameTab(`${h1?.textContent.trim() || view} · ${(STACK_NAMES[ctx.stack] || '').replace(/ Stack$/, '')} · K12 Stack`);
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

if (typeof window !== 'undefined' && document.getElementById('app')) boot();
