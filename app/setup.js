// "Start your district": the practice district, the setup board, any file matched to our sheets, lists that leave the app, and
// work for another program (docs/design/start-your-district.md). Loaded when #/setup is opened. The server decides who may do what.
import { $, main, esc, rpc, sel, num, when, day, toast, bind, card, table, pill, head, openDialog, closeDialog, sb, plainError } from './ui.js';
import { logo, themeBtn } from './brand.js';
import { TAKES, readTables, shapes, secretColumns, sendable, applyMap, holes, csv } from './setup-files.js';
import { isPrivate } from './download.js';

export const save = (name, text) => Object.assign(document.createElement('a'), { href: URL.createObjectURL(new Blob([text], { type: 'text/csv' })), download: name }).click();
let css = false;
export const shell = (me, inner) => { document.body.className = 'work setup';
  if (!css) { css = true; document.head.appendChild(Object.assign(document.createElement('link'), { rel: 'stylesheet', href: new URL('./setup.css', import.meta.url).href })); }
  $('#app').innerHTML = `<div class="workarea"><div class="topbar"><a class="logo" href="#/">${logo()}</a><span class="crumb">${esc(me?.org?.name || 'Demo ISD')}</span>${me?.org?.practice
    ? `<span class="demo">Practice district, made-up data only, deleted after 7 days</span><button class="ghost small" id="todemo">Back to the demo</button>` : ''}${themeBtn}</div><main id="main" tabindex="-1">${inner}</main></div>`;
  $('#todemo')?.addEventListener('click', async () => { try { await rpc('use_practice', { p_on: false }); location.hash = '#/'; location.reload(); } catch (e) { toast(e.message, 'bad'); } }); };
const setMain = html => { main().innerHTML = html; };
const say = e => toast(e.message, 'bad');
const nav = `<p class="small"><a href="#/setup">Setup board</a> · <a href="#/setup/lists">Lists to send</a> · <a href="#/api">API</a> · <a href="#/">Your stacks</a></p>`;

/** One person who set up a small district holds two roles in it. A step one role may not take is tried once as the other. */
export async function asEither(me, fn) {
  try { return await fn(); } catch (e) {
    const other = (me?.hats || []).find(h => h.person !== me.person?.id); if (!other) throw e;
    await rpc('switch_hat', { p_person: other.person });
    try { return await fn(); } catch { throw e; } finally { await rpc('switch_hat', { p_person: me.person.id }).catch(() => {}); }
  }
}

export async function setupRoute({ state }) {
  try { state.me = await rpc('whoami'); } catch { state.me = {}; }
  const me = state.me, [, , a, b] = location.hash.split('/');
  document.title = 'Set up your district · K12 Stack';
  try {
    if (a === 'new') return await starting(me);
    if (a === 'lists') return await lists(me, b);
    if (a === 'send') return await sending(me, b);
    if (a && b) return await loading(me, a, b);
    return await board(me);
  } catch (e) { shell(me, head('Set up your district') + `<div class="notice">${esc(e.message)}</div>${nav}`); }
}

// ---------- the switch from the demo ----------
async function starting(me) {
  const list = await sel('setup_stacks', 'app_id,want,win'), names = await sel('stack_catalog', 'app_id,name,sort', q => q.order('sort')), by = Object.fromEntries(list.map(x => [x.app_id, x]));
  const state_ = await rpc('signup_state').catch(() => ({}));
  shell(me, head('Start your district', 'Start with one thing or all of it. Every stack works by itself, and you can add the rest whenever you are ready.') +
    `<div class="notice" style="border-color:var(--brand);background:var(--brand-subtle)"><b>This is a practice district.</b> Only you can see it, it uses made-up data, and it is deleted after 7 days. ${state_.state === 'open' || state_.state === 'invited' ? 'Your real district starts from <a href="#/start">Sign in</a>.' : 'Real districts can\'t start here yet.'} A file you try is read on your device and is never sent.</div>
    <form id="new" class="card"><fieldset><legend><b>What do you want to do first?</b> Pick as many as you like.</legend><div class="pickgroup">${names.filter(n => by[n.app_id]).map(n =>
      `<label class="pick"><input type="checkbox" name="s" value="${n.app_id}"><span><b>${esc(by[n.app_id].want)}</b><small>${esc(n.name)}</small></span></label>`).join('')}</div><p class="notice cfonote" hidden>${CFO_SAYS}</p></fieldset>
      <p><label>Name your practice district<input name="name" required minlength="2" maxlength="108" placeholder="Smalltown ISD" autocomplete="off"></label></p>
      <p><button class="primary big">Start</button> <a class="btn ghost" href="#/">Back to the demo</a></p></form>`);
  cfoNote($('#new'), 's');
  $('#new').addEventListener('submit', async e => { e.preventDefault(); const f = new FormData(e.target), s = f.getAll('s'), go = e.target.querySelector('button');
    if (!s.length) return toast('Pick at least one thing to do.', 'bad');
    go.disabled = true; go.textContent = 'Starting…';
    try { await rpc('start_practice', { p_name: f.get('name'), p_stacks: s }); location.hash = '#/setup'; } catch (err) { go.disabled = false; go.textContent = 'Start'; say(err); } });
}

// ---------- the CFO (0549) ----------
/** What a starting form says while Business and Finance is picked. */
export const cfoNote = (form, name) => { const n = form.querySelector('.cfonote'), show = () => { n.hidden = !form.querySelector(`input[name=${name}][value=business_office]:checked`); }; form.addEventListener('change', show); show(); };
export const CFO_SAYS = 'Business and Finance needs your CFO, who alone changes the finance settings. You name them on the next screen, and it turns on then.';
const cfoCard = (me, b) => { const c = b.cfo; if (!c) return '';
  const why = c.waits ? 'Business and Finance turns on when your CFO is named. Everything else you picked is ready now.' : c.name ? '' : 'You can wait until you add Business and Finance. The finance settings in your other stacks stay as they are until then.';
  if (c.name) return `<details class="card" id="cfo"><summary><b>Your CFO is ${esc(c.name)}</b><div class="small">Only the CFO changes the finance settings and the Board's purchase limit.</div></summary>${me.org?.practice ? '' : cfoForm(b)}</details>`;
  return `<details class="card" id="cfo" ${c.waits ? 'open' : ''}><summary><b>Name your CFO</b> ${c.waits ? pill('Needed', 'warn') : ''}<div class="small">Only the CFO changes the finance settings and the Board's purchase limit.</div></summary><p>${why}</p>${me.org?.practice
    ? '<p>A practice district uses a made-up CFO, and you can act as them.</p><p><button class="primary" id="cfo_made">Use a made-up CFO</button></p>' : cfoForm(b)}</details>`; };
const cfoForm = b => `<form id="cfoform"><fieldset><legend>Who is it?</legend><label><input type="radio" name="how" value="new" checked> Someone not here yet</label>
    ${b.helpers?.length ? '<label><input type="radio" name="how" value="staff"> Someone on your staff list</label>' : ''}<label><input type="radio" name="how" value="me"> I am the CFO</label></fieldset>
  <div data-how="new"><label>Name<input name="name" maxlength="120" autocomplete="off"></label><label>Work email<input name="email" type="email" maxlength="200" autocomplete="off"></label><p class="small muted">They sign in with this email.</p></div>
  ${b.helpers?.length ? `<div data-how="staff" hidden><label>Who<select name="who"><option value="">Choose</option>${b.helpers.map(h => `<option value="${h.id}">${esc(h.name)}${h.title ? `, ${esc(h.title)}` : ''}</option>`).join('')}</select></label></div>` : ''}
  <p><button class="primary">Name the CFO</button></p></form>`;
function wireCfo(me, again) {
  const go = async (name = null, email = null, isMe = false, person = null) => { try { const r = await rpc('name_cfo', { p_name: name, p_email: email, p_me: isMe, p_person: person }); toast(r.say, 'ok'); await state0(me); await again(); } catch (e) { say(e); } };
  $('#cfo_made')?.addEventListener('click', () => go());
  const f = $('#cfoform'); if (!f) return; const how = () => new FormData(f).get('how');
  f.addEventListener('change', () => f.querySelectorAll('[data-how]').forEach(d => { d.hidden = d.dataset.how !== how(); }));
  f.addEventListener('submit', async e => { e.preventDefault(); const d = new FormData(f), h = how();
    if (h === 'staff' && !d.get('who')) return toast('Choose someone on your staff list.', 'bad');
    await (h === 'me' ? go(null, null, true) : h === 'staff' ? go(null, null, false, d.get('who')) : go(d.get('name'), d.get('email'))); });
}

// ---------- the board ----------
const NEED = { needs: 'To start', better: 'Better with', later: 'Later' };
const show = v => Array.isArray(v) ? v.join(', ') : v === true ? 'Yes' : v === false ? 'No' : v && typeof v === 'object' ? 'set' : String(v ?? 'not set');
async function board(me) {
  const b = await rpc('setup_board'), open = sessionStorage.getItem('k12.setup');
  const done = i => i.have > 0 || i.state !== 'To do';
  const item = (s, i) => `<tr><td><b>${esc(i.title)}</b><div class="small muted">${esc(i.why)}</div>${i.note ? `<div class="small">${esc(i.note)}</div>` : ''}</td>
    <td>${i.have ? pill(`${num(i.have)} here`, 'ok') : i.state === 'Skipped' ? pill('Skipped') : i.state === 'Done' ? pill('Done', 'ok') : i.need === 'needs' ? pill('Needed', 'warn') : ''}</td>
    <td class="small">${i.assigned_to ? `${esc(i.assigned_to)}${i.due ? `, by ${esc(day(i.due))}` : ''}` : `<span class="muted">${esc(i.who)}</span>`}</td>
    <td><a class="btn ${i.have ? 'ghost' : 'primary'} sm" href="#/setup/${s.app}/${i.kind}" aria-label="Load ${esc(i.title)}">Load</a> ${b.lead ? `<button class="ghost sm" data-give="${s.app}|${i.kind}" aria-label="Give ${esc(i.title)} to someone">Give</button>` : ''}
      ${i.state === 'To do' && !i.have ? `<button class="ghost sm" data-state="${s.app}|${i.kind}|Skipped" aria-label="Skip ${esc(i.title)}">Skip</button>` : i.state === 'Skipped' ? `<button class="ghost sm" data-state="${s.app}|${i.kind}|To do" aria-label="Put ${esc(i.title)} back">Put back</button>` : ''}</td></tr>`;
  const stack = s => { const need = s.items.filter(i => i.need === 'needs'), left = need.filter(i => !done(i)).length;
    const part = n => { const list = s.items.filter(i => i.need === n); return list.length ? `<h3>${NEED[n]}</h3><div class="tablewrap" tabindex="0" role="region" aria-label="${esc(s.name)}: ${NEED[n]}"><table><thead><tr><th scope="col">Sheet</th><th scope="col">Here</th><th scope="col">Who</th><td></td></tr></thead><tbody>${list.map(i => item(s, i)).join('')}</tbody></table></div>` : ''; };
    return `<details class="card" data-stack="${s.app}" ${b.stacks.length === 1 || open === s.app ? 'open' : ''}><summary><b>${esc(s.name)}</b> ${left ? pill(`${left} of ${need.length} to load`, 'warn') : pill(s.opened_at ? 'Open to your people' : 'Ready to open', 'ok')}<div class="small">${esc(s.want)}</div></summary>
      <p><b>Your first win:</b> ${esc(s.win)}</p>${part('needs')}${part('better')}${part('later')}
      ${s.choices.length ? `<h3>Your choices</h3>` + table(s.choices, [{ h: 'Choice', html: c => `<b>${esc(c.label)}</b><div class="small muted">${esc(c.say)}</div><div class="small muted">${esc(c.source)}</div>` }, { h: 'Now', v: c => show(c.now) },
        { h: 'We suggest', html: c => c.recommend == null ? '<span class="muted">Your call</span>' : esc(show(c.recommend)) }, { h: '', html: c => c.recommend != null && JSON.stringify(c.recommend) !== JSON.stringify(c.now) ? `<button class="ghost sm" data-use="${esc(c.key)}" data-app="${s.app}">Use it</button>` : `<span class="small muted">Change it in ${esc(s.name.replace(/ Stack$/, ''))} › Settings</span>` }], { search: false }) : ''}
      <h3>Where this stack ends</h3><p class="small">Each of these goes to another stack when it is on. Until then, take the list out and load the answer back.</p>
      ${table(s.edges, [{ h: 'When', k: 'when' }, { h: 'Goes out', html: e => e.on ? `<span class="muted">To ${esc(e.needs)}, by itself</span>` : esc(e.out || '') }, { h: 'Comes back', html: e => e.on ? '' : esc(e.back || '') }], { search: false })}
      <p><button class="primary" data-open="${s.app}">${s.opened_at ? 'Open the stack' : 'Open it to your people'}</button> <a class="btn ghost" href="#/setup/lists/${s.app}">Lists to send</a> <a class="btn ghost" href="#/setup/send/${s.app}">Work for another program</a>
        ${b.lead ? `<button class="ghost" data-off="${s.app}">Turn this stack off</button>` : ''}</p></details>`; };
  shell(me, head('Set up your district', `${esc(b.district || me.org?.name || '')}. Load what you have, in any order. Skip what you don't need. Nothing here has to be finished today.`) + nav + (b.cfo?.waits ? cfoCard(me, b) : '') + b.stacks.map(stack).join('') + (b.cfo?.waits ? '' : cfoCard(me, b)) +
    (b.off?.length ? `<details class="card" ${b.stacks.length ? '' : 'open'}><summary><b>Add a stack</b><div class="small">Up to the full product, whenever you want it.</div></summary><form id="add"><div class="pickgroup">${b.off.map(o => `<label class="pick"><input type="checkbox" name="s" value="${o.app}"><span><b>${esc(o.name)}</b><small>${esc(o.want)}${o.was_on ? ' It was on before; everything it had is still there.' : ''}</small></span></label>`).join('')}</div><p><button class="primary">Add</button></p></form></details>` : '') + '<div id="recent"></div>');
  document.querySelectorAll('details[data-stack]').forEach(d => d.addEventListener('toggle', () => { if (d.open) sessionStorage.setItem('k12.setup', d.dataset.stack); }));
  const again = () => board(me).catch(say);
  wireCfo(me, again);
  bind('[data-state]', 'click', async (e, x) => { const [app, kind, st] = x.dataset.state.split('|'); try { await rpc('save_setup_task', { p_app: app, p_kind: kind, p_state: st }); await again(); } catch (err) { say(err); } });
  bind('[data-give]', 'click', (e, x) => { const [app, kind] = x.dataset.give.split('|');
    if (!b.helpers?.length) return toast('Load your staff first. Then a sheet can be given to someone.', 'bad');
    openDialog('Give this sheet to someone', `<form id="give"><label>Who<select name="who" required><option value="">Choose</option>${b.helpers.map(h => `<option value="${h.id}">${esc(h.name)}${h.title ? `, ${esc(h.title)}` : ''}</option>`).join('')}</select></label>
      <label>By<input type="date" name="due"></label><label>Note<input name="note" maxlength="500"></label><p><button class="primary">Give it</button></p></form>`, d => d.querySelector('#give').addEventListener('submit', async ev => { ev.preventDefault(); const f = new FormData(ev.target);
      try { await rpc('save_setup_task', { p_app: app, p_kind: kind, p_person: f.get('who'), p_due: f.get('due') || null, p_note: f.get('note') || null }); closeDialog(); toast('They are told, with a link to this sheet.', 'ok'); await again(); } catch (err) { say(err); } })); });
  bind('[data-use]', 'click', async (e, x) => { const c = b.stacks.find(s => s.app === x.dataset.app).choices.find(y => y.key === x.dataset.use);
    try { await rpc('set_setup_choice', { p_key: c.key, p_value: c.recommend }); toast('Set.', 'ok'); await again(); } catch (err) { say(err); } });
  bind('[data-open]', 'click', async (e, x) => { const app = x.dataset.open; const { data, error } = await sb.rpc('open_stack', { p_app: app, p_anyway: false });
    if (error) return toast(plainError(error), 'bad');
    if (data.allowed) { location.hash = `#/${app}`; return; }
    if (!data.missing) return toast(data.reason, 'bad');
    openDialog('Open it now?', `<p>${esc(data.reason)}</p><p>You can open it anyway and load these later.</p><p><button class="primary" id="anyway">Open it anyway</button> <button class="ghost" id="no">Not yet</button></p>`, d => { d.querySelector('#no').onclick = closeDialog;
      d.querySelector('#anyway').onclick = async () => { try { await rpc('open_stack', { p_app: app, p_anyway: true }); closeDialog(); location.hash = `#/${app}`; } catch (err) { say(err); } }; }); });
  bind('[data-off]', 'click', async (e, x) => { const app = x.dataset.off; try { const c = await rpc('turn_off_stack', { p_app: app, p_check: true });
    openDialog(`Turn off ${c.name}?`, `<p>${esc(c.say)}</p>${c.handed_over.length ? `<p>These go to a list to send instead:</p><ul>${c.handed_over.map(h => `<li>${esc(h)}</li>`).join('')}</ul>` : ''}<form id="off"><label>Why (kept on file)<input name="why" maxlength="300"></label><p><button class="primary">Turn it off</button></p></form>`, d => d.querySelector('#off').addEventListener('submit', async ev => { ev.preventDefault();
      try { await rpc('turn_off_stack', { p_app: app, p_why: new FormData(ev.target).get('why'), p_check: false }); closeDialog(); toast('It is off. Everything it had is kept.', 'ok'); await again(); } catch (err) { say(err); } })); } catch (err) { say(err); } });
  $('#add')?.addEventListener('submit', async e => { e.preventDefault(); const s = new FormData(e.target).getAll('s'); if (!s.length) return toast('Pick a stack.', 'bad');
    if (s.includes('business_office') && b.cfo && !b.cfo.name) { $('#cfo').open = true; $('#cfo').scrollIntoView({ block: 'center' }); return toast('Name your CFO first. Business and Finance turns on after that.', 'bad'); }
    try { await rpc('add_stacks', { p_app_ids: s }); toast('Added.', 'ok'); state0(me); await again(); } catch (err) { say(err); } });
  recent($('#recent'));
}
const state0 = async me => { try { Object.assign(me, await rpc('whoami')); } catch { /* the board still draws */ } };

// ---------- files loaded lately, and taking one back ----------
async function recent(box, kinds = null) {
  const l = await rpc('recent_loads', { p_kinds: kinds }).catch(() => []); if (!box || !Array.isArray(l) || !l.length) return;
  box.innerHTML = card('Files you loaded', table(l, [{ h: 'File', html: x => `<b>${esc(x.title)}</b><div class="small muted">${esc(x.file || '')}</div>` }, { h: 'Rows', num: true, v: x => num(x.rows) }, { h: 'When', html: x => `${esc(when(x.at))}<div class="small muted">${esc(x.by || '')}</div>` },
    { h: '', html: x => x.undone_at ? pill('Taken back') : x.why_not ? `<span class="small muted">${esc(x.why_not)}</span>` : `<button class="ghost sm" data-undo="${x.id}">Take it back</button>` }], { search: false }));
  bind('[data-undo]', 'click', async (e, x) => { try { const c = await rpc('undo_load', { p_batch: x.dataset.undo, p_do: false });
    openDialog('Take this load back?', `<p>${num(c.changes)} changes from ${esc(c.file || 'this file')} are removed, and what was there before is put back.</p><p><button class="primary" id="yes">Take it back</button> <button class="ghost" id="no">Keep it</button></p>`, d => { d.querySelector('#no').onclick = closeDialog;
      d.querySelector('#yes').onclick = async () => { try { await rpc('undo_load', { p_batch: x.dataset.undo, p_do: true }); closeDialog(); toast('Taken back.', 'ok'); recent(box, kinds); } catch (err) { closeDialog(); say(err); } }; }); } catch (err) { say(err); } }, box);
}

// ---------- a file ----------
const ASKED = 'To suggest where each column goes, we send two things. The first is the column names we know, such as "room number"; one we don\'t know is sent as "column 7". The second is the pattern of what is under each column, such as 99/99/9999 for a date.';
let known = null;   // the column names K12 Stack knows (0564)
async function loading(me, app, kind) {
  const practice = !!me.org?.practice, k = (await sel('import_kinds', 'kind,title,description,who,columns,in_pieces,no_undo', q => q.eq('kind', kind)))[0];
  if (!k) throw new Error('There is no such sheet.');
  shell(me, head(k.title, esc(k.description), `<button class="ghost" id="tpl">Blank sheet (CSV)</button>`) + nav + card('Your file', `<p>Use the export you already have. Its columns can have any names.</p><p><label>CSV, Excel, Word or PDF<input type="file" id="file" ${practice ? 'data-local' : ''} accept="${TAKES}"></label></p>
    ${practice ? `<p class="small"><b>What is in your file stays on your device.</b> ${ASKED} That is all a practice district is sent. It loads our made-up rows.</p><p><button class="primary" id="sample">Load our made-up rows</button></p>` : `<p class="small muted">Who can load it: ${esc(k.who)}. Your file is read on your device. ${ASKED} Your rows are sent when you press Check, with only the columns you matched.</p>`}`) + '<div id="flow" role="status"></div><div id="recent"></div>');
  recent($('#recent'), [kind]);
  $('#tpl').onclick = () => save(`${kind}.csv`, csv(k.columns.map(c => c.name), [Object.fromEntries(k.columns.map(c => [c.name, c.example]))]));
  if (practice) $('#sample').onclick = async e => { e.target.disabled = true; try { const r = await sb.rpc('load_sample', { p_kind: kind }); const d = r.data; if (r.error || !d.allowed) throw new Error(r.error ? plainError(r.error) : d.reason || d.results?.find(x => !x.ok)?.message); toast(`${num(d.rows)} made-up rows loaded.`, 'ok'); location.hash = '#/setup'; } catch (err) { e.target.disabled = false; say(err); } };
  $('#file').onchange = async e => { const f = e.target.files[0], box = $('#flow'); if (!f) return;
    box.innerHTML = '<p>Reading your file…</p>';
    try { const ts = await readTables(f, m => { box.innerHTML = `<p>${esc(m)}…</p>`; });
      if (!ts.length) throw new Error('No table was found in that file. If it is a picture of a table, export it as a CSV or Excel file.');
      if (ts.length === 1) return await match(me, app, k, f, ts[0], practice, box);
      box.innerHTML = card('Which sheet?', `<p>This file has ${ts.length} sheets.</p><p>${ts.map((t, i) => `<button class="ghost" data-t="${i}">${esc(t.name)} (${num(t.rows.length)} rows)</button>`).join(' ')}</p>`);
      bind('[data-t]', 'click', (ev, x) => match(me, app, k, f, ts[+x.dataset.t], practice, box).catch(err => { box.innerHTML = `<div class="notice">${esc(err.message)}</div>`; }), box);
    } catch (err) { box.innerHTML = `<div class="notice">${esc(err.message)}</div>`; } };
}
async function match(me, app, k, file, t, practice, box) {
  const secret = secretColumns(t); let tab = t;
  if (secret.length) tab = { ...t, headers: t.headers.filter(h => !secret.includes(h)) };   // it stays on this device
  known ||= await rpc('known_headers');
  const { sent, held } = sendable(tab.headers, known), theirs = Object.fromEntries(Object.entries(sent).map(([h, x]) => [x, h])), all = shapes(tab), ask = { p_headers: Object.values(sent), p_shapes: Object.fromEntries(Object.entries(sent).filter(([h]) => all[h]).map(([h, x]) => [x, all[h]])) };
  const m = ask.p_headers.length ? await rpc('match_file', { ...ask, p_kind: k.kind, p_app: app }) : { sheets: [], refused: [] }, s = m.sheets[0], refused = [...secret, ...Object.keys(held), ...m.refused.map(r => theirs[r.header])], heads = tab.headers.filter(h => !refused.includes(h));
  for (const x of Object.values(s?.map || {})) if (x.from) x.from = x.from.map(h => theirs[h]).filter(Boolean);
  const map = s?.map || {}, first = h => esc((t.rows.find(r => r[h]) || {})[h]?.slice(0, 40) || '');
  const other = !Object.keys(map).length || s.score < 0.4 ? ask.p_headers.length && (await rpc('match_file', { p_headers: ask.p_headers, p_shapes: ask.p_shapes })).sheets.find(x => x.kind !== k.kind && x.score > 0.6) : null;
  const pick = c => { const at = map[c.name], v = at?.how === 'join' ? '+join' : at?.how === 'same' ? '+same' : at?.how ? `${at.how}:${at.from[0]}` : at?.from?.[0] || '';
    return `<select data-col="${esc(c.name)}" aria-label="Column for ${esc(c.name)}"><option value="">${c.required ? 'Choose a column' : 'Leave out'}</option>${at?.how === 'join' ? `<option value="+join" selected>${esc(at.from.join(' + '))}</option>` : ''}${['first', 'last'].includes(at?.how) ? `<option value="${esc(v)}" selected>${esc(at.from[0])} (${at.how} name)</option>` : ''}${heads.map(h => `<option value="${esc(h)}" ${v === h ? 'selected' : ''}>${esc(h)}</option>`).join('')}<option value="+same">The same for every row…</option></select>`; };
  box.innerHTML = card('Match the columns', `<p>${num(t.rows.length)} rows read from ${esc(file.name)}.${t.skipped.length ? ` ${num(t.skipped.length)} lines were left out (${esc([...new Set(t.skipped.map(x => x.why))].join('; '))}: line ${t.skipped.slice(0, 6).map(x => x.line).join(', ')}).` : ''}</p>
    ${t.unsure ? '<div class="notice">This came from a PDF, so look at a few rows before you load. A CSV or Excel export of the same report is safer.</div>' : ''}
    ${refused.length ? `<div class="notice"><b>Left on your device:</b> ${esc([...new Set(refused)].join(', '))}. K12 Stack does not take Social Security, bank, card or sign-in numbers.</div>` : ''}
    ${other ? `<div class="notice">This looks more like <a href="#/setup/${app}/${other.kind}">${esc(other.title)}</a>.</div>` : ''}
    <details class="small"><summary>See exactly what was sent to suggest this</summary><p>${Object.entries(ask.p_shapes).map(([h, x]) => `${esc(h)}: <code>${esc(x)}</code>`).concat(ask.p_headers.filter(h => !(h in ask.p_shapes)).map(h => `${esc(h)}: empty`)).join('<br>') || 'Nothing.'}</p></details>
    <div class="tablewrap" tabindex="0" role="region" aria-label="Columns"><table><thead><tr><th scope="col">We need</th><th scope="col">Your column</th><th scope="col">First value</th></tr></thead><tbody>${k.columns.map(c => `<tr><td><b>${esc(c.name.replace(/_/g, ' '))}</b> ${c.required ? pill('Needed', 'warn') : ''}<div class="small muted">${esc(c.help || c.type || '')}</div></td><td>${pick(c)} ${map[c.name] && !map[c.name].sure && s.how !== 'saved' ? pill('Check this', 'warn') : ''}</td><td class="small" data-first="${esc(c.name)}">${map[c.name]?.from ? map[c.name].from.map(first).join(' ') : ''}</td></tr>`).join('')}</tbody></table></div>
    <p><button class="primary" id="check">${practice ? 'Check it on this device' : 'Check'}</button></p><div id="out"></div>`);
  const fixes = {};
  bind('[data-col]', 'change', (e, x) => { const c = x.dataset.col, v = x.value;
    if (!v) delete map[c]; else if (v === '+same') { const val = prompt(`What should every row say for ${c.replace(/_/g, ' ')}?`); if (!val) { x.value = ''; delete map[c]; } else map[c] = { how: 'same', value: val, sure: true }; }
    else if (v !== '+join' && !/^(first|last):/.test(v)) map[c] = { from: [v], sure: true };
    box.querySelector(`[data-first="${CSS.escape(c)}"]`).innerHTML = map[c]?.how === 'same' ? esc(map[c].value) : (map[c]?.from || []).map(first).join(' '); }, box);
  $('#check').onclick = () => check(false);
  async function check(commit) {
    const out = $('#out'), missing = k.columns.filter(c => c.required && !map[c.name]).map(c => c.name.replace(/_/g, ' '));
    if (missing.length) { out.innerHTML = `<div class="notice">Choose a column for: ${esc(missing.join(', '))}. If your file has none, pick "The same for every row".</div>`; return; }
    const rows = applyMap(t, map, fixes), empty = holes(rows, k.columns);
    if (practice) { out.innerHTML = `<div class="notice"><b>${num(rows.length - empty.length)} of ${num(rows.length)} rows have everything they need.</b> ${empty.length ? `Row ${empty.slice(0, 8).map(x => x.row).join(', ')} is missing ${esc([...new Set(empty.flatMap(x => x.missing))].join(', ').replace(/_/g, ' '))}.` : ''} What is in your file stayed on your device. In your own district this button checks every row against the rules and loads it.</div>`; return; }
    out.innerHTML = '<p>Checking every row. Nothing is saved yet…</p>';
    const keep = Object.fromEntries(Object.entries(map).filter(([, x]) => x.from?.length));
    try {
      if (rows.length > 5000) { if (!k.in_pieces) throw new Error(`${k.title} loads as one file of up to 5,000 rows.`);
        if (!commit) { const r = await one(rows.slice(0, 500), false); return result(r, rows, true); }
        const { sendFile } = await import('./loads.js'); await sendFile((f, p) => asEither(me, () => rpc(f, p)), k.kind, rows, file.name, false, (n, of) => { out.innerHTML = `<p>Sending ${num(n)} of ${num(of)} rows. Keep this page open until it says sent.</p>`; });
        out.innerHTML = '<div class="notice"><b>Sent.</b> It loads by itself now. You are told when it is done, and any row with a problem is listed to fix.</div>'; return; }
      const r = await one(rows, commit);
      if (r.allowed && commit) { rpc('save_match', { p_kind: k.kind, p_headers: ask.p_headers, p_map: Object.fromEntries(Object.entries(keep).map(([c, x]) => [c, { ...x, from: x.from.map(h => sent[h]) }])) }).catch(() => {}); toast(`${num(r.rows)} rows loaded.`, 'ok'); location.hash = '#/setup'; return; }
      result(r, rows, false);
    } catch (err) { out.innerHTML = `<div class="notice">${esc(err.message)}</div>`; }
  }
  async function one(rows, commit) { const { data, error } = await sb.rpc('setup_import', { p_kind: k.kind, p_rows: rows, p_commit: commit, p_filename: file.name }); if (error) throw new Error(plainError(error)); if (data.reason) throw new Error(data.reason); return data; }
  function result(r, rows, part) { const out = $('#out'), bad = {};
    r.results.forEach(x => { if (!x.ok) (bad[x.message] ||= []).push(x.row); });
    const list = Object.entries(bad).sort((a, b) => b[1].length - a[1].length);
    out.innerHTML = list.length ? `<div class="notice"><b>${num(r.errors)} of ${num(r.rows)} rows have a problem.</b> Nothing was loaded.</div>` + table(list, [{ h: 'Problem', html: x => `${esc(x[0])}${/"([^"]+)"/.test(x[0]) ? ` <button class="ghost sm" data-fix="${esc(x[0].match(/"([^"]+)"/)[1])}">Fix it in every row</button>` : ''}` }, { h: 'Rows', html: x => `${num(x[1].length)}<div class="small muted">${x[1].slice(0, 8).join(', ')}${x[1].length > 8 ? '…' : ''}</div>` }], { search: false })
      : `<div class="notice" style="border-color:var(--ok)"><b>${part ? 'The first 500 rows are fine.' : `All ${num(r.rows)} rows are fine.`}</b>${r.as ? ` They load as your ${esc(r.as)} role.` : ''}</div><p><button class="primary" id="load">Load ${num(rows.length)} rows</button></p>`;
    $('#load')?.addEventListener('click', e => { e.target.disabled = true; check(true); });
    bind('[data-fix]', 'click', (e, x) => { const from = x.dataset.fix, to = prompt(`"${from}" should be:`); if (!to) return;
      for (const c of Object.keys(map)) if (rows.some(q => (q[c] || '').toLowerCase() === from.toLowerCase())) (fixes[c] ||= {})[from.toLowerCase()] = to; check(false); }, out); }
}

// ---------- lists that leave the app ----------
async function lists(me, app) {
  const l = await rpc('my_exports', { p_app: app || null }), names = Object.fromEntries((await sel('stack_catalog', 'app_id,name')).map(x => [x.app_id, x.name])), past = await rpc('export_history').catch(() => []);
  shell(me, head('Lists to send', 'Take a list to whoever does the next step, or to another program. You only get what you can already see here, and each list you take is written down: who, what, when and why.') + nav +
    card('', table(l, [{ h: 'List', html: x => `<b>${esc(x.title)}</b><div class="small muted">${esc(names[x.app] || 'Core')}</div>` }, { h: '', html: x => Object.keys(x.private).length ? pill('Names people', 'warn') : '' },
      { h: '', html: x => Object.keys(x.private).length ? `<button class="ghost sm" data-get="${x.feed}">Without names</button> <button class="ghost sm" data-named="${x.feed}">With names…</button>` : `<button class="ghost sm" data-get="${x.feed}">Download</button>` }], { empty: 'No list here is yours to take. Open this as the person who runs the stack.' })) +
    (past.length ? card('What went out', table(past, [{ h: 'List', k: 'title' }, { h: 'Who', k: 'by' }, { h: 'When', v: x => when(x.at) }, { h: 'Rows', num: true, v: x => num(x.rows) }, { h: 'Why', html: x => x.private.length ? `${pill('Named people', 'warn')} ${esc(x.reason || '')}` : '' }])) : ''));
  const get = async (feed, priv, why) => { let rows = [], r, from = 0; do { r = await rpc('export_list', { p_feed: feed, p_private: priv, p_reason: why, p_from: from }); rows = rows.concat(r.rows); from += 5000; } while (r.more);
    if (!rows.length) return toast('That list is empty right now.', 'bad'); save(`${feed.replace(/_/g, '-')}.csv`, csv(Object.keys(rows[0]), rows)); toast(`${num(rows.length)} rows saved.`, 'ok'); lists(me, app); };
  bind('[data-get]', 'click', (e, x) => get(x.dataset.get, false, null).catch(say));
  bind('[data-named]', 'click', (e, x) => { const f = l.find(y => y.feed === x.dataset.named); openDialog(f.title, `<p><b>This file names or describes people:</b> ${esc(Object.keys(f.private).join(', ').replace(/_/g, ' '))}. Send it only to someone who may have it, and delete your copy when they do.</p><form id="why"><label>Who is it for, and why?<input name="why" required minlength="5" maxlength="300"></label><p><button class="primary">Download</button></p></form>`,
    d => d.querySelector('#why').addEventListener('submit', ev => { ev.preventDefault(); const w = new FormData(ev.target).get('why'); closeDialog(); get(f.feed, true, w).catch(say); })); });
}

// ---------- work for another program ----------
async function sending(me, app) {
  const r = await asEither(me, () => rpc('hand_over_list', { p_app: app, p_all: true })), items = r.items, open = items.filter(i => ['To send', 'Sent'].includes(i.status));
  shell(me, head('Work for another program', 'What this stack would have handed to a stack that is off. Send the list, then type or load what came of it.', `<a class="btn ghost" href="#/setup/${app}/hand_over_answers">Load the answers</a>`) + nav +
    card('', table(items, [{ h: '', html: i => i.status === 'To send' ? `<input type="checkbox" data-id="${i.id}" checked aria-label="Line ${esc(i.number)}">` : '' }, { h: 'Number', k: 'number' }, { h: 'What', html: i => `<b>${esc(i.what)}</b><div class="small">${esc(Object.entries(i.details).map(([a, b]) => `${a}: ${b}`).join(' · '))}</div>` }, { h: 'For', html: i => `${esc(i.to || '')}${i.back_on ? ' ' + pill('On now', 'ok') : ''}` },
      { h: 'Status', html: i => `${pill(i.status, i.status === 'Answered' ? 'ok' : i.status === 'To send' ? 'warn' : '')}${i.their_reference ? `<div class="small">${esc(i.their_reference)} ${esc(i.their_status || '')}</div>` : ''}` }, { h: '', html: i => ['To send', 'Sent'].includes(i.status) ? `<button class="ghost sm" data-ans="${i.number}">Answer</button>` : '' }], { empty: 'Nothing is waiting.' }) +
      (open.length ? `<p><button class="primary" id="send">Download what is ticked</button></p>` : '')) + [...new Set(items.filter(i => i.back_on && ['To send', 'Sent'].includes(i.status)).map(i => i.to_app))].map(a => `<p><button class="ghost" data-take="${a}">Bring the open lines into ${esc(items.find(i => i.to_app === a).to)}</button></p>`).join(''));
  const again = () => sending(me, app).catch(say);
  $('#send')?.addEventListener('click', async () => { const ids = [...document.querySelectorAll('[data-id]:checked')].map(x => +x.dataset.id), rows = items.filter(i => ids.includes(i.id)); if (!rows.length) return toast('Tick a line first.', 'bad');
    const cols = [...new Set(rows.flatMap(i => Object.keys(i.details)))]; try { await asEither(me, () => rpc('mark_handed', { p_ids: ids, p_status: 'Sent' })); save('work-to-send.csv', csv(['number', 'what', 'for', 'date', ...cols], rows.map(i => ({ ...i.details, number: i.number, what: i.what, for: i.to, date: String(i.at).slice(0, 10) })))); await again(); } catch (e) { say(e); } });
  bind('[data-ans]', 'click', (e, x) => openDialog(`What came of ${x.dataset.ans}?`, `<form id="ans"><label>Their number<input name="ref" maxlength="120"></label><label>How it stands<input name="st" maxlength="120" placeholder="Finished"></label><label>Note<input name="note" maxlength="500"></label><p><button class="primary">Save</button></p></form>`, d => d.querySelector('#ans').addEventListener('submit', async ev => { ev.preventDefault(); const f = new FormData(ev.target);
    try { await asEither(me, () => rpc('answer_hand_over', { p_number: x.dataset.ans, p_reference: f.get('ref') || null, p_status: f.get('st') || null, p_note: f.get('note') || null })); closeDialog(); await again(); } catch (err) { say(err); } })));
  bind('[data-take]', 'click', async (e, x) => { try { const t = await asEither(me, () => rpc('take_in_hand_overs', { p_app: x.dataset.take })); toast(`${num(t.taken)} lines brought in.`, 'ok'); await again(); } catch (err) { say(err); } });
}

// ---------- on every stack's screens ----------
const takesNow = {};   // does this person have a list of this stack to take out, asked once
const takes = ctx => { const k = `${ctx.me?.org?.id} ${ctx.me?.person?.id} ${ctx.stack}`; if (!ctx.me?.person) return false; return takesNow[k] ??= rpc('my_exports', { p_app: ctx.stack }).then(l => Array.isArray(l) && l.length > 0).catch(() => { delete takesNow[k]; return false; }); };
/** What an empty screen says in a district that is setting up, and where the lists of a private screen are taken out. */
export async function onScreen(ctx, view, isDistrict) {
  const m = main(), page = m?.querySelector('.pagehead'); if (!page || view === 'Settings' || view === 'Import') return;
  if (isDistrict && m.querySelector('.empty')) { const h = await rpc('setup_hint', { p_app: ctx.stack, p_screen: view }).catch(() => null);
    if (h?.say && page.isConnected) page.insertAdjacentHTML('afterend', `<div class="notice" style="border-color:var(--brand);background:var(--brand-subtle)">${esc(h.say)}${h.kind && h.can_load ? ` <a href="#/setup/${esc(ctx.stack)}/${esc(h.kind)}">Load ${esc(h.title)}</a>` : ''}</div>`); }
  // A list leaves a screen through the Download button, where someone cleared that screen (download.js). On any other screen a
  // list may name or describe people, so this says where the same lists are taken out with a reason.
  if (isPrivate(ctx.stack, view) && m.querySelector('.tablewrap > table') && !m.querySelector('[data-takelists]') && await takes(ctx) && page.isConnected)
    m.insertAdjacentHTML('beforeend', `<p class="small muted" data-takelists>The lists on this screen aren't saved as a file, because they can name or describe people. <a href="#/setup/lists/${esc(ctx.stack)}">Lists to send</a> has the ones you may take out, and asks why when a list names people.</p>`);
}
