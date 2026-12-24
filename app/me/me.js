// The App (docs/design/app.md): one screen for a person's work. It is only an interface. Every row it shows is the
// answer of a server function a stack or Core already gives, and every action opens the stack's own screen. It keeps
// no records and decides nothing. The functions it may call are listed in app/tests/me.test.mjs.
import { sb, $, esc, rpc, sel, toast, day, money, rec, openDialog, closeDialog, problem, onAgain, SKELETON, madeUpHost } from '../ui.js';
import { providerButtons, wireProviders } from '../signin.js';
import { bellButton, wireBell } from '../notifications.js';
import { logo, themeBtn, settingsBtn } from '../brand.js';
import { STACK_NAMES } from '../stacks.js';
import { roleGroups, roleOf, stacksOf, LENS } from '../roles.js';
import { mountAssistant } from './assistant.js';
import { dashboard } from './dash.js';
import { worker, badge, phoneRow } from './push.js';
import { modelRow } from './gemma.js';
import { dueStatus, dueClass, dueWord, dueStyles } from '../due.js';
import { SHARED, watch as watchDemo } from '../shared-demo.js';
import { last, keep as keepDemo, forget, people, demoPeople } from '../demo-keep.js';

const keep = { get: k => { try { return sessionStorage.getItem(k); } catch { return null; } },
               set: (k, v) => { try { sessionStorage.setItem(k, v); } catch { /* ignore */ } } };
const state = { me: null, uid: null, work: null, personas: [], side: keep.get('k12.me.side') === 'file' ? 'file' : 'role', tab: keep.get('k12.me.tab') === 'dash' ? 'dash' : 'todo', edit: false };
const isDistrict = me => !!(me && me.signed_in && me.org && me.org.kind === 'district');
const strip = s => String(s || '').replace(/ \(synthetic\)| \(demo\)/g, '');
// A staff person the lists can answer for: signed in or in the demo, and not the System Architect (who reads no records).
const hasPerson = me => !!(me && me.person && (me.person.level ?? 0) < 6);

// The to-do list is asked for as the page opens, beside who this is and not after it. Each answer is checked on the
// server by itself, so neither needs the other to be right.
const askWork = () => rpc('my_work').catch(e => ({ items: [], count: 0, problem: e.message, again: e.kind !== 'denied' }));
onAgain(() => (state.me?.person ? shell() : boot()));
const nameTab = t => { document.title = `${t} · K12 Stack`; };

async function boot() {
  if (!sb) { $('#app').innerHTML = '<div class="me-signin"><div class="notice dark">Not connected. Set <code>SUPABASE_URL</code> and <code>SUPABASE_PUBLISHABLE_KEY</code>, then redeploy.</div></div>'; return; }
  // A returning demo visitor sees the page as they left it while the server is asked again (demo-keep.js, made-up data only)
  let was = state.me ? null : last(), answer = null;
  if (was && people()) {
    state.personas = people(); state.me = was.me; state.uid = was.uid; state.work = was.work;
    shell(new Promise(done => { answer = done; }));
  } else was = null;
  let session = (await sb.auth.getSession()).data.session, work = null;
  if (session) work = state.side === 'file' ? null : askWork();   // the employee file has no list on it
  else {
    const { data, error } = await sb.auth.signInAnonymously(); if (error) return signIn(error.message);
    session = data.session;
  }
  const uid = session.user.id, list = state.personas.length && !was ? null : demoPeople(sel, state);
  const who = rpc('whoami').catch(e => ({ failed: e }));
  await list;
  const me = await who; state.uid = uid;
  if (was && me.failed) return answer({ items: [], problem: me.failed.message });   // no answer just now: what is on screen stays, and says so
  // No answer is not "nobody": the person stays who they are, and the page says so
  if (me.failed) { nameTab('Your work'); $('#app').innerHTML = `<div class="me-wrap"><header class="me-head"><a class="logo" href="/#/" aria-label="K12 Stack: all stacks">${logo()}</a></header><main class="me-main" id="main"><h1>Your work</h1>${problem(me.failed)}<p class="muted">Your place is kept.</p></main></div>`; return; }
  state.me = me; watchDemo(me);
  if (state.me.architect_until) { location.replace('/#/core'); return; }   // working as System Architect (0354)
  // Your own district: the App is for your work, so use the hat that is not the System Architect
  if (isDistrict(state.me) && !hasPerson(state.me)) {
    const hat = (state.me.hats || []).find(h => h.level < 6);
    if (hat) { try { await rpc('switch_hat', { p_person: hat.person }); state.me = await rpc('whoami'); work = null; } catch (e) { return signIn(e.message); } }
  }
  // A parent or a student has no staff side: their own page is the district's family or student page (0553)
  const lens = !hasPerson(state.me) && (state.me?.lenses || []).find(l => l.kind === 'family' || l.kind === 'student');
  if (lens && state.me.org?.slug) { location.replace(`/#/d/${/^sandbox-/.test(state.me.org.slug) ? 'demo' : state.me.org.slug}/${lens.kind}`); return; }
  if (!hasPerson(state.me)) {
    forget(); state.work = null;
    if (was) { location.replace('/#/'); return; }   // they are nobody in the demo now: choose a person again
    return signIn(null, state.me?.signed_in ? await whyNot() : null);
  }
  if (was && was.uid === uid && was.me.person.id === state.me.person.id && was.me.persona === state.me.persona) return answer(work);
  state.work = null;   // somebody else: nothing of the last person stays on screen
  await shell(work);
}

// Signed in, but nobody here: a staff access that ended or is paused says so (0350)
async function whyNot() { try { return (await rpc('check_sign_in'))?.staff_ended || null; } catch (e) { return e.message; } }

// ---------- sign-in: the demo's own providers, or one of the demo district's people ----------
async function signIn(problem = null, ended = null) {
  nameTab('Sign in to your work');
  const people = roleGroups(state.personas).flatMap(g => g.list).filter(p => (p.person || LENS[p.key]) && p.stack !== 'core');   // each person once
  // The Orbit (docs/design/app.md, Look and motion): a core with four tilted rings, on true black in both themes
  $('#app').innerHTML = `<div class="me-wrap"><main class="me-signin" data-theme="dark"><div>
    <div class="me-orbit" aria-hidden="true"><i></i><i></i><i></i><i></i><b></b></div>
    <a class="logo" href="/#/">${logo()}</a>
    <h1>Sign in to your work</h1>
    <p class="lead">One sign-in opens your to-dos for your role and your own employee file.</p>
    ${problem ? `<div class="notice">${esc(problem)}</div>` : ''}
    ${ended ? `<div class="notice">${esc(ended)}</div>` : state.me?.signed_in ? '<div class="notice">You are signed in, but no staff record is linked to this account yet. Ask your district\'s System Architect, or try the demo below.</div>' : await providerButtons()}
    ${people.length ? `<h2 class="dh">Or try the demo district as</h2><div class="me-personas">${people.map(p =>
      `<button type="button" data-persona="${esc(p.key)}">${esc(p.role_label || p.label)}<span>${esc(p.sees)}</span></button>`).join('')}</div>` : ''}
    <p class="small muted">No passwords. The demo district is made up. ${esc(SHARED)} <a href="https://github.com/k12stack/k12-stack/wiki" target="_blank" rel="noopener">Guide</a></p></div></main></div>`;
  wireProviders($('#app'), () => keep.set('k12.after.path', '/me'));   // the provider returns to /, which sends the person back here
  document.querySelectorAll('[data-persona]').forEach(b => b.addEventListener('click', () => actAs(b.dataset.persona)));
}
async function actAs(key) {
  try { const r = await rpc('start_demo', { p_persona: key }); if (r && r.allowed === false) return toast(r.reason, 'bad'); } catch (e) { return toast(e.message, 'bad'); }
  if (LENS[key]) { location.href = `/#/d/demo/${LENS[key]}`; return; }
  await boot();
}
async function signOut() {
  try { if (state.me?.signed_in) await sb.auth.signOut(); else await rpc('end_demo'); } catch { /* already out */ }
  forget(); state.me = null; state.work = null; await boot();
}

// ---------- the shell ----------
// The demo's people, each once however many stacks they work in (app/roles.js)
function demoRoles() { demoRoles.all ||= roleGroups(state.personas); return demoRoles.all.flatMap(g => g.list).filter(p => (p.person || LENS[p.key]) && p.stack !== 'core'); }
// The stacks this person works in: a demo person's logins, or the stacks a district turned on for them
const myStacks = me => (isDistrict(me) ? (me.apps || []).filter(id => id !== 'core') : stacksOf(state.personas, state.personas.find(p => p.key === me.persona))).filter(id => STACK_NAMES[id]);
let bar = { person: null, el: null };
let drawn = 0;   // which drawing of the page is the latest, so a slow answer never fills in an older one
async function shell(ask = null) {
  const mine = ++drawn;
  const me = state.me, file = state.side === 'file';
  nameTab(file ? 'My employee file' : state.tab === 'dash' ? 'My dashboard' : 'My to-dos');
  // "Working as": the demo district's people, or your own hats. Choosing one is the server's switch, not the App's.
  const hats = isDistrict(me) ? (me.hats || []).filter(h => h.level < 6).map(h => ({ v: 'hat:' + h.person, t: h.label, on: h.person === me.person.id }))
    : demoRoles().map(p => ({ v: 'persona:' + p.key, t: p.role_label || p.label, on: p === roleOf(demoRoles.all, state.personas, me.persona) }));
  const title = strip(me.person.title || me.role_label || '');
  $('#app').innerHTML = `<div class="me-wrap">
    <header class="me-head"><a class="logo" href="/#/" aria-label="K12 Stack: all stacks">${logo()}</a>
      <div class="me-switch" role="group" aria-label="Switch between your role and your employee file">
        <button type="button" data-side="role" aria-pressed="${!file}">My role</button>
        <button type="button" data-side="file" aria-pressed="${file}">My employee file</button></div></header>
    ${file ? '<div class="me-band file">Your own file. You, your supervisor and HR see it.</div>'
      : `<div class="me-band"><label for="actas">Working as</label>${hats.length > 1
          ? `<select id="actas">${hats.map(h => `<option value="${esc(h.v)}" ${h.on ? 'selected' : ''}>${esc(strip(h.t))}</option>`).join('')}</select>`
          : `<b id="actas">${esc(title)}</b>`}</div>`}
    <main class="me-main" id="main"></main>
    <div class="me-bar" id="asst"></div></div>`;
  document.querySelectorAll('[data-side]').forEach(b => b.addEventListener('click', () => { state.side = b.dataset.side; keep.set('k12.me.side', state.side); shell(); }));
  $('select#actas')?.addEventListener('change', async e => {
    const [kind, id] = e.target.value.split(/:(.*)/s);
    if (kind === 'persona') return actAs(id);
    try { await rpc('switch_hat', { p_person: id }); } catch (err) { toast(err.message, 'bad'); }
    await boot();
  });
  // My role shows its tabs at once and fills the list in when it comes. The bell waits for the list, which matters more.
  const current = () => mine === drawn, filled = file ? employeeFile(current) : roleSide(ask || askWork(), current);
  // The buttons work from the first moment; they never wait for an answer that may be slow or not come
  $('#settings')?.addEventListener('click', async () => (await import('../settings.js')).openSettings({ me: state.me, label: title, signOut }));
  assistant(me);
  if (file) wireBell();
  await filled;
  if (!file && current()) await wireBell();
}
// A link into a stack is a step in this person's work: the demo keeps the same person (app/app.js, boot)
if (typeof document !== 'undefined') document.addEventListener('click', e => { if (e.target.closest?.('#main a[href^="/#/"]')) keep.set('k12.from', 'app'); }, true);

function assistant(me) {
  // The assistant: where this person can go in the App, and whatever their stacks let them ask for (assistant.js)
  const to = (side, tab) => async () => { state.side = side; if (tab) state.tab = tab; keep.set('k12.me.side', side); keep.set('k12.me.tab', state.tab); await shell(); };
  // One bar per person, kept across screens so what it said stays on screen when it takes you somewhere
  if (bar.person === me.person.id) return $('#asst').replaceWith(bar.el);
  bar = { person: me.person.id, el: $('#asst') };
  // Voice is for the demo district only: the browser's own speech recognition may send audio away (voice.js, decision D3)
  mountAssistant(bar.el, { voice: !state.me.signed_in, stacks: () => myStacks(state.me), name: id => STACK_NAMES[id].replace(/ Stack$/, ''), open: link => { keep.set('k12.from', 'app'); location.href = '/' + link; },
    scan: async () => (await import('../doc-scan.js')).scanDocument({ demo: !isDistrict(state.me) }),   // 0310
    model: () => modelRow($('#model')), reload: () => { if (state.side === 'role' && state.tab === 'todo') shell(); }, go: [
    { label: 'your to-dos', words: ['to-do', 'to-dos', 'todo', 'todos', 'tasks', 'due', 'waiting on me'], run: to('role', 'todo') },
    { label: 'your dashboard', words: ['dashboard', 'measures', 'numbers', 'how many'], run: to('role', 'dash') },
    { label: 'your employee file', words: ['employee file', 'pay stub', 'pay stubs', 'paystub', 'leave balance', 'my pay', 'paid'], run: to('file') }] });
}
const tools = () => `<span class="me-tools">${bellButton()}${themeBtn}${settingsBtn}</span>`;

// ---------- My role: two tabs. To-dos come straight from my_work() (Core, 0208); nothing can be ticked off here. ----------
const appOf = link => (String(link || '').match(/^#\/([a-z_]+)/) || [])[1];
const tabCount = n => n ? `<span class="me-count" aria-label="${n} open">${n > 99 ? '99+' : n}</span>` : '';
async function roleSide(ask, current) {
  const dash = state.tab === 'dash', n = Number(state.work?.count) || 0;
  $('#main').innerHTML = `<h1 class="sr">${dash ? 'My dashboard' : 'My to-dos'}</h1>
    <div class="me-tabs"><div role="tablist" aria-label="My role">
      <button type="button" role="tab" class="me-tab" data-tab="todo" aria-selected="${!dash}">To-dos${tabCount(n)}</button>
      <button type="button" role="tab" class="me-tab" data-tab="dash" aria-selected="${dash}">Dashboard</button></div>${tools()}</div>
    <div id="pane">${dash ? '<p class="loading">Loading…</p>' : ''}</div>`;
  document.querySelectorAll('[data-tab]').forEach(b => b.addEventListener('click', () => { state.tab = b.dataset.tab; state.edit = false; state.goals = false; keep.set('k12.me.tab', state.tab); shell(); }));
  if (!dash) toDos(state.work, true);
  const board = dash ? dashboard(state, shell) : null;
  const w = await ask;
  if (!w || !current()) return;
  const now = Number(w.count) || 0, tab = $('[data-tab="todo"]');
  // The list could not be read just now: keep showing the last one, and say so
  if (w.problem && state.work && !state.work.problem) { if (!dash) checking(w.problem); await board; return; }
  const same = state.work && JSON.stringify(state.work) === JSON.stringify(w);
  state.work = w; keepDemo(state.uid, state.me, w);
  badge(now);   // the App's icon shows the same number as the tab
  if (tab) tab.innerHTML = `To-dos${tabCount(now)}`;
  if (dash) { await board; return; }
  if (same) checking(''); else toDos(w);
  links($('#links'));
}
const checking = t => { const c = $('#checking'); if (c) { c.textContent = t; c.hidden = !t; c.className = t ? 'notice' : 'small muted'; } };
// Signatures wait in this list (0299): a document, your timesheet, an agreement offered to you, and the papers signed
// on the website. Each opens its own signing page; the envelopes a person sent are one link away.
const SIGNING = new Set(['core.signatures', 'people.timesheet_sign', 'learning.agreements', 'core.signoffs']);
// The stacks this person works in, one tap apart. A long list is folded, as the phone app's Stacks list is.
const workRow = () => { const l = myStacks(state.me); if (!l.length) return '';
  const nav = `<nav class="me-work" aria-label="Stacks">${l.map(id => `<a href="/#/${esc(id)}">${esc(STACK_NAMES[id].replace(/ Stack$/, ''))}</a>`).join('')}</nav>`;
  return l.length > 8 ? `<details class="me-stacks"><summary>Stacks <span class="muted">${l.length}</span></summary>${nav}</details>` : `<h2 class="me-workhead">Stacks</h2>${nav}`; };
// Help for every employee, and the district's other systems (0358, 0359). Technology keeps the list and says who sees each
// link; a link opens that system's own page, and this page sends it nothing.
const helpRow = () => `<h2 class="me-helphead">Help and people</h2><nav class="me-help" aria-label="Help and people"><a href="/#/campus/my-tickets">My tickets</a><a href="/#/campus/how-to-guides">How-to guides</a><a href="/#/campus/directory">Directory</a><a href="/#/campus/forms">Forms</a></nav>`;
async function links(at) {
  let l = []; try { l = await rpc('my_links'); } catch { return; }   // a server without them yet shows none
  l = (Array.isArray(l) ? l : []).filter(x => /^https:\/\//i.test(x.address)); if (!l.length || !at) return;
  at.innerHTML = `<h2 class="me-helphead">Other systems</h2><nav class="me-help" aria-label="Other systems">${l.map(x => `<a href="${esc(x.address)}" target="_blank" rel="noopener noreferrer" data-name="${esc(x.name)}" title="${esc([x.about, madeUpHost(x.address) ? '' : x.host].filter(Boolean).join(' · '))}">${esc(x.name)}${madeUpHost(x.address) ? '<small class="me-sample">Sample</small>' : '<span class="sr"> (opens another site)</span>'}</a>`).join('')}</nav>`;
}
// w is null while the first answer is on its way; early says this one is the last answer, shown until the new one comes
function toDos(w, early = false) {
  const items = Array.isArray(w?.items) ? w.items : [];
  dueStyles();
  // Each card's left edge says how close it is to its due date: red past due, yellow due within 24 hours, green with
  // time to do it, and the word beside it. A date alone ends at the end of that day in the district (my_work's time_zone).
  const row = i => { const where = STACK_NAMES[appOf(i.link)] || (i.stack === 'core' ? 'Core' : ''), st = dueStatus(i.due, { timeZone: w?.time_zone });
    const body = `<b>${esc(strip(i.title))}</b><span>${esc([where, i.due ? 'Due ' + day(i.due) : ''].filter(Boolean).join(' · '))}</span>${i.detail ? `<span>${esc(strip(i.detail))}</span>` : ''}${dueWord(st, i.due)}`;
    return `<a class="me-todo ${dueClass(st)}" href="${i.link ? '/' + esc(i.link) : '#'}" data-source="${esc(i.source)}" data-key="${esc(i.key)}">${body}</a>`; };
  $('#pane').innerHTML = `${w?.problem ? problem({ message: w.problem, kind: w.again === false ? 'denied' : 'busy' }) : ''}
    <p id="checking" class="small muted" role="status"${early && w ? '' : ' hidden'}>${early && w ? 'Checking for changes…' : ''}</p>
    ${(w?.unavailable || []).length ? `<div class="notice">Not shown right now: ${esc(w.unavailable.map(u => u.label).join('; '))}.</div>` : ''}
    <div class="me-list">${items.length ? items.map(row).join('') : !w ? '<p class="loading" role="status">Getting your to-dos…</p>' : w.problem ? '' : '<p class="me-empty">Nothing is waiting on you.</p>'}</div>
    <p class="small muted">A to-do leaves this list when the work is done in its stack. Open one to finish it. A signature you need to give is here too.</p>${helpRow()}<div id="links"></div>${workRow()}
    <p class="small"><a id="sentdocs" href="/#/signatures">Documents you sent or signed</a></p><div id="phone"></div><div id="model"></div>`;
  $('#sentdocs')?.addEventListener('click', () => keep.set('k12.from', 'app'));
  phoneRow($('#phone')); modelRow($('#model'));
  document.querySelectorAll('.me-list a.me-todo').forEach(a => a.addEventListener('click', e => { e.preventDefault();
    card(items.find(i => i.source === a.dataset.source && String(i.key) === a.dataset.key)); }));
}

// The card behind a to-do (my_work_review, Core 0210): the stack's own checks, one after another, then its
// recommendation. The card decides nothing; the way forward is the stack's own screen.
async function card(i) {
  if (!i) return;
  let r; try { r = await rpc('my_work_review', { p_source: i.source, p_key: String(i.key) }); } catch (e) { return toast(e.message, 'bad'); }
  if (r && r.allowed === false) { toast(r.reason, 'bad'); return shell(); }
  const v = r.review, where = STACK_NAMES[appOf(i.link)] || '';
  openDialog(strip(i.title), `${i.detail ? `<p class="small muted">${esc(strip(i.detail))}</p>` : ''}
    ${v?.facts?.length ? `<dl class="facts">${v.facts.map(([k, val]) => `<div><dt>${esc(k)}</dt><dd>${esc(val)}</dd></div>`).join('')}</dl>` : ''}
    ${v?.rec ? rec(v.rec) : '<p class="small muted">This one has no checks to run. Read it, then do the work.</p>'}
    <div class="me-cardact">${i.link ? `<a class="me-go" href="/${esc(i.link)}">${SIGNING.has(i.source) ? 'Open it to sign' : `Open in ${esc(where || 'its stack')}`}</a>` : ''}
      <button type="button" class="ghost" id="notnow">Not now</button></div>
    <p class="small muted">Nothing is decided here. ${i.link ? 'The decision is made on that screen, and this to-do leaves your list when it is done.' : 'It leaves your list when it is marked done where it was assigned.'}</p>`,
    d => { d.querySelector('#notnow').addEventListener('click', closeDialog);
      d.querySelector('.me-go')?.addEventListener('click', () => keep.set('k12.from', 'app')); });
}

// ---------- My employee file: the Employee Stack's own answer, my_day() ----------
async function employeeFile(current) {
  $('#main').innerHTML = `<div class="me-tabs"><h1 class="me-tab" id="filename">${esc(strip(state.me.person.name || 'My employee file'))}</h1>${tools()}</div><div id="pane">${SKELETON}<p class="loading" role="status">Getting your file…</p></div>`;
  let d; try { d = await rpc('my_day'); } catch (e) { d = { problem: e }; }
  if (!current()) return;
  const open = (label, view) => `<a href="/#/campus/${view}">${esc(label)}</a>`;
  if (d.problem) { $('#pane').innerHTML = problem(d.problem); return; }
  const stubs = d.stubs || [], bal = d.leave?.balances || [], abs = (d.absences || []).slice(0, 4), tr = (d.training || []).filter(t => t.status !== 'Complete');
  if (d.person?.name) $('#filename').textContent = strip(d.person.name);
  $('#pane').innerHTML = `<div class="me-cols">
      <section class="me-sec"><h2>Pay stubs</h2><p class="small muted">${d.calendar?.next_pay ? 'Next pay date: ' + esc(day(d.calendar.next_pay)) : 'Your pay dates come from your work calendar.'}</p>
        ${stubs.length ? stubs.slice(0, 3).map(s => `<div class="me-row"><span><b>${esc(day(s.pay_date))}</b> · net ${esc(money(s.net, true))}</span>${open('View', 'my-day')}</div>`).join('') : '<p class="me-empty">No pay stubs yet.</p>'}</section>
      <section class="me-sec"><h2>Leave and absences</h2><p class="small muted">Leave you have left${d.leave?.school_year ? ', ' + esc(d.leave.school_year) : ''}</p>
        ${bal.length ? `<div class="me-nums">${bal.map(b => `<div><b>${+b.balance}</b><span>${esc(b.name)}</span></div>`).join('')}</div>` : '<p class="me-empty">No leave balances yet.</p>'}
        ${abs.map(a => `<div class="me-row"><span>${esc(day(a.starts))}${a.ends && a.ends !== a.starts ? ' to ' + esc(day(a.ends)) : ''} · ${esc(a.leave || '')}</span><span>${esc(a.status)}</span></div>`).join('')}
        <p>${open('Request time off', 'my-day')}</p></section>
      <section class="me-sec"><h2>Training and credentials</h2><p class="small muted">${tr.length ? `${tr.length} to finish` : 'Nothing to finish'}</p>
        ${tr.map(t => `<div class="me-row"><span><b>${esc(t.title)}</b>${t.due ? ' · due ' + esc(day(t.due)) : ''}</span><span>${esc(t.status)}</span></div>`).join('')}
        ${(d.credentials || []).map(c => `<div class="me-row"><span>${esc(c.credential)}</span><span>${c.expires ? 'Expires ' + esc(day(c.expires)) : esc(c.status || '')}</span></div>`).join('')}
        <p>${open('Open my day in the Employee Stack', 'my-day')}</p></section>
    </div>`;
}

if (typeof document !== 'undefined' && document.getElementById('app')) { worker(); boot(); }
