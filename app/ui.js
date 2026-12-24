// Shared screen helpers. Every write is a server function that checks who is signed in; this file only shows and asks.
import { zone } from './today.js';
import { createClient } from './vendor/supabase-js-2.45.4.mjs';
import { allRows, LONG_READS } from './all-rows.js';
import { moved, moves } from './demo-keep.js';
import { steady, plainError, trouble } from './steady.js';
export { plainError, trouble, within } from './steady.js';

const cfg = (typeof window !== 'undefined' && window.K12_CONFIG) || {};
export const sb = cfg.supabaseUrl && cfg.supabaseKey ? createClient(cfg.supabaseUrl, cfg.supabaseKey, { global: { fetch: steady((...a) => fetch(...a)) } }) : null;
// A visitor to the demo uses our made-up files, never their own (0548, demo-files.js)
export let visitor = false; let guarded;
// Words a student typed without a signal stay in this browser for that sign-in alone (work-keep.js). They go at sign out, and when somebody else signs in.
const leave = uid => { try { for (const k of Object.keys(localStorage)) if (k.startsWith('k12.later.') && !(uid && k.startsWith(`k12.later.${uid}.`))) localStorage.removeItem(k); } catch { /* nothing is kept here */ } };
sb?.auth.onAuthStateChange((e, s) => { if (e === 'SIGNED_OUT' || s?.user?.id) leave(s?.user?.id); visitor = !!s?.user?.is_anonymous; if (visitor) guarded ||= import('./demo-files.js').then(m => m.guard(sb, () => visitor)); });
export const $ = s => document.querySelector(s);
export const $$ = s => [...document.querySelectorAll(s)];
export const main = () => $('#main');

// ---------- formatting ----------
export const esc = v => String(v ?? '').replace(/[&<>"']/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
export const money = (n, cents = false) => n == null || n === '' ? '' : Number(n).toLocaleString('en-US', { style: 'currency', currency: 'USD', maximumFractionDigits: cents ? 2 : 0, minimumFractionDigits: cents ? 2 : 0 });
export const big = n => { const v = Number(n || 0); const a = Math.abs(v);
  return a >= 1e9 ? `$${(v / 1e9).toFixed(1)}B` : a >= 1e6 ? `$${(v / 1e6).toFixed(1)}M` : a >= 1e4 ? `$${Math.round(v / 1e3)}K` : money(v); };
export const num = n => n == null ? '' : Number(n).toLocaleString('en-US');
export const pct = (a, b) => (+b ? Math.round((+a / +b) * 100) : 0);
export const day = d => !d ? '' : String(d).length === 10 ? new Date(d + 'T12:00:00').toLocaleDateString('en-US', { month: 'short', day: 'numeric', year: 'numeric' }) : new Date(d).toLocaleDateString('en-US', { timeZone: zone.tz, month: 'short', day: 'numeric', year: 'numeric' });
export const when = d => d ? new Date(d).toLocaleString('en-US', { timeZone: zone.tz, weekday: 'short', month: 'short', day: 'numeric', hour: 'numeric', minute: '2-digit' }) : '';
export const ago = d => { if (!d) return ''; const h = (Date.now() - new Date(d)) / 36e5;
  return h < 1 ? `${Math.max(1, Math.round(h * 60))} min ago` : h < 48 ? `${Math.round(h)} h ago` : `${Math.round(h / 24)} days ago`; };
// Start and end of a Postgres range like ["2026-12-09 18:00:00+00","2026-12-09 21:00:00+00")
const rangePart = (r, i) => { const m = [...String(r || '').matchAll(/(\d{4}-\d\d-\d\d)[ T](\d\d:\d\d(?::\d\d)?)(?:\.\d+)?([+-]\d\d)(?::?(\d\d))?/g)][i];
  return m ? `${m[1]}T${m[2]}${m[3]}:${m[4] || '00'}` : null; };
export const rangeStart = r => rangePart(r, 0);
export const rangeEnd = r => rangePart(r, 1);
export const hours = r => { const a = rangeStart(r), b = rangeEnd(r); return a && b ? (new Date(b) - new Date(a)) / 36e5 : null; };

// The stacks this district runs, set once somebody is signed in (app.js). A screen never says work went to one that is off,
// and offers a form that needs one only when it is there. Before anyone is known, everything counts as on.
export const district = { apps: null, who: null };   // who: the person signed in, so what was read for one is never kept for the next
export const stackOn = id => !district.apps || district.apps.includes(id);

// ---------- which screen is being drawn ----------
// Every change of screen gets the next number. What a screen asked for while it was being drawn is dropped if somebody has
// moved on by the time it is answered, so a slow answer never draws an old screen over the new one. Anything asked for
// after a screen is up (a button, a form) is always answered.
const load = { n: 0, drawing: 0, missed: null, denied: false };
export const begin = () => { load.missed = null; load.denied = false; return (load.drawing = ++load.n); };
export const latest = n => n === load.n;
export const drawn = n => { if (latest(n)) load.drawing = 0; };
/** Something asked for once and kept for later screens: answered even if the screen that asked is gone. */
export const always = ask => { const was = load.drawing; load.drawing = 0; try { return ask(); } finally { load.drawing = was; } };
const NEVER = new Promise(() => {});
/** What this screen could not read, if anything ('busy', 'missing' or 'broken'; a refusal is an answer, not a miss) */
export const missed = () => load.missed;
const unanswered = () => load.missed && (load.missed.kind === 'busy' || !load.denied) ? load.missed : null;
function answer(at, fn, error, status) {
  if (at && !latest(at) && !moves(fn)) return NEVER;
  if (!error) return null;
  const e = trouble(error, status);
  if (e.kind === 'denied') load.denied = true;
  else if (e.kind !== 'said' && load.missed?.kind !== 'busy') load.missed = e;
  throw e;
}

// ---------- data ----------
// A failure is thrown in plain words with its kind (steady.js): 'denied' is the only one that is about the person's role.
export async function rpc(fn, params = {}) {
  const at = load.drawing; moved(fn);
  const { data, error, status } = LONG_READS.has(fn) ? await allRows(() => sb.rpc(fn, params)) : await sb.rpc(fn, params);
  await answer(at, fn, error, status);
  if (data && data.allowed === false) { load.denied = true; throw Object.assign(new Error(data.reason || data.note || data.status || 'Not allowed'), { kind: 'denied' }); }
  return data;
}
export async function sel(table, cols = '*', build = q => q) {
  const at = load.drawing, { data, error, status } = await allRows(() => build(sb.from(table).select(cols)));
  await answer(at, table, error, status);
  return data || [];
}
/** What went wrong, where the content would have been. Trying again is offered for anything but a refusal. */
export const problem = e => `<div class="notice problem" role="alert"><p>${esc(e?.message || String(e))}</p>${['denied', 'said'].includes(e?.kind) ? '' : '<button type="button" class="ghost sm" data-retry>Try again</button>'}</div>`;
/** A screen this person's role doesn't open. Said only when the server answered; when it didn't, the screen says that. */
export function noAccess(title, why, more = '') { const e = unanswered(); main().innerHTML = e ? head(title) + problem(e) : head(title, why) + more; }
/** The same for one part of a screen: a refusal reads as before, no answer says so and offers to try again. */
export const notYours = why => unanswered() ? problem(unanswered()) : `<div class="empty">${esc(why)}</div>`;
/** The same as a message, for a button */
export const whyNot = why => unanswered()?.message || why;
// A button's step that failed with nobody watching for it: said, never silent
if (typeof window !== 'undefined') window.addEventListener('unhandledrejection', e => { if (e.reason?.kind) { e.preventDefault(); toast(e.reason.message, 'bad'); } });
let retry = () => location.reload();
export const onAgain = fn => (retry = fn);
if (typeof document !== 'undefined') document.addEventListener('click', e => { const b = e.target.closest?.('[data-retry]'); if (b) { b.disabled = true; b.textContent = 'Trying again…'; retry(); } });
// Records (vendors, accounts, locations, items, assets, contracts) by id, for names in tables
let kept = {};   // names are asked for once a minute, and again after anything is saved
export async function records(kinds) {
  const k = kinds.join(), was = kept[k]; if (was && Date.now() - was.at < 6e4) return was.by;
  const rows = (await rpc('record_names', { p_kinds: kinds })).map(([id, kind, key, name, object, fund]) => ({ id, kind, key, name, data: { fasrg: { object, fund } } }));
  const by = Object.fromEntries(rows.map(r => [r.id, r]));
  by.$list = kind => rows.filter(r => r.kind === kind).sort((a, b) => a.name.localeCompare(b.name));
  by.$name = id => by[id]?.name || '';
  by.$key = id => by[id]?.key || '';
  kept[k] = { at: Date.now(), by }; return by;
}
export async function peopleNames() {
  if (Date.now() - kept.pAt < 6e4) return kept.p;
  try { const p = await sel('people', 'id,full_name'); kept.pAt = Date.now(); return kept.p = Object.fromEntries(p.map(x => [x.id, x.full_name])); } catch { return {}; }
}

// ---------- feedback ----------
export function toast(msg, kind = '') {
  const t = $('#toast'); t.textContent = msg; t.className = kind; t.style.display = 'block';
  clearTimeout(t._h); t._h = setTimeout(() => (t.style.display = 'none'), 5200);
}
let rerender = async () => {};
export const onRerender = fn => (rerender = fn), redraw = () => rerender();
/** Call a server function, say what happened, redraw the screen. Refusals show the server's reason. */
export async function act(fn, params, ok) {
  try { const r = await rpc(fn, params); kept = {}; closeDialog(); toast(typeof ok === 'function' ? ok(r) : (ok || 'Saved'), 'ok'); await rerender(); return r; }
  catch (e) { toast(e.message, 'bad'); return null; }
}

// ---------- building blocks ----------
export const pill = (t, kind = '') => `<span class="pill ${kind}">${esc(t)}</span>`;
export const tone = s => /Paid|Released|Approved|Completed|Met|Current|Verified|On track|PO issued|Received|Active|Ready to pay|Committed|Pass|Healthy/.test(s) ? 'ok'
  : /Breached|Missed|Stopped|exception|duplicate|Denied|Overdue|Expired|Fail|Suspended|Emergency|Rejected|PM overdue/i.test(s) ? 'bad'
  : /Pending|Requested|At risk|Due|Waiting|Held|second|Needs|On hold|High|Ends within|soon|Never|Draft|In progress|Dispatched/i.test(s) ? 'warn' : '';
export const status = s => pill(s, tone(s));
/** What a color means, in a word with a small mark beside it: nothing is said by color alone (WCAG 1.4.1). Sorting and downloads skip it. */
const SAYS = { ok: 'OK', warn: 'Worth a look', bad: 'Needs attention' };
export const say = (kind, word = SAYS[kind]) => word ? `<span class="say nodl ${kind || ''}">${CK[kind]?.[1] || ''}${esc(word)}</span>` : '';
/** A bar of how much is used. From warnAt percent it changes color and says why; word replaces that, for a bar that isn't a limit. */
export const bar = (part, whole, warnAt = 90, word = '') => { const n = pct(part, whole), p = Math.min(100, n), hot = p >= warnAt;
  return `<div class="bar" role="img" aria-label="${p}%" title="${p}%"><span style="width:${p}%" class="${hot ? 'hot' : ''}"></span></div>${
    hot ? say('warn', word || (n > 100 ? 'Over the limit' : n === 100 ? 'At the limit' : 'Close to the limit')) : ''}`; };

/** The same with its number beside it, for a column that has nothing else to say how much */
export const share = (part, whole, warnAt = 90) => `<span class="barpct">${pct(part, whole)}%</span>${bar(part, whole, warnAt).replace('role="img"', 'aria-hidden="true"')}`;

// A table of records. Past 8 rows it gets a search box, up to three filters (columns with a short list of values) and
// shows the first `limit` rows with a button for the rest, so the same screen works for a district of 40 staff or 4,000.
// Pass { search: false } where the screen already searches (or pages on the server).
// dl.on: app/download.js shows a Download button for signed-in staff; the server says yes or no to each file (0368).
export const dl = {};
let tableSeq = 0;
const plainText = s => String(s ?? '').replace(/<[^>]*>/g, ' ').replace(/&nbsp;/g, ' ').replace(/&lt;/g, '<').replace(/&gt;/g, '>')
  .replace(/&quot;/g, '"').replace(/&#39;/g, "'").replace(/&amp;/g, '&').replace(/\s+/g, ' ').trim();
export function table(rows, cols, { empty = 'Nothing here yet.', rowAttr = null, cls = '', search = true, limit = 100, download = dl.on } = {}) {
  if (!rows.length) return `<div class="empty">${esc(empty)}</div>`;
  const cellHtml = (r, c) => c.html ? c.html(r) : esc(c.v ? c.v(r) : r[c.k]);
  const tools = search !== false && rows.length > 8;
  const html = rows.map(r => cols.map(c => cellHtml(r, c)));
  const text = html.map(cells => cells.map(plainText));
  let filters = [];
  if (tools) {
    filters = cols.map((c, i) => ({ c, i, vals: [...new Set(text.map(t => t[i]).filter(Boolean))] }))
      .filter(f => !f.c.num && f.c.h && f.vals.length >= 2 && f.vals.length <= 12 && f.vals.length < rows.length && f.vals.every(v => v.length <= 40))
      .slice(0, 3);
  }
  const fcols = new Set(filters.map(f => f.i));
  // A column nobody named: one that holds a mark on every row says Status, one with buttons says so to a screen reader, so a
  // value never reads as part of the column before it (live audit, Dec 24)
  const naming = cols.map((c, i) => c.h || (html.some(r => /class="pill/.test(r[i])) && !html.some(r => /<(button|input|a|select)\b/.test(r[i])) ? 'Status' : ''));
  const unnamed = i => html.some(r => /<(button|a)\b/.test(r[i])) ? '<span class="tsr">Actions</span>' : '';
  const id = 'tb' + (++tableSeq), get = download && dl.on ? '<button type="button" class="ghost sm" data-tdl>Download</button>' : '';
  const bar = tools ? `<div class="tbar" role="search">
    <label class="tq"><span class="tsr">Search this list</span><input type="search" data-tq placeholder="Search ${rows.length} rows" aria-controls="${id}"></label>
    ${filters.map(f => `<label class="tf"><span class="tsr">${esc(f.c.h)}</span><select data-tcol="${f.i}" aria-label="${esc(f.c.h)}">
      <option value="">${esc(f.c.h)}: all</option>${f.vals.sort((a, b) => a.localeCompare(b, undefined, { numeric: true })).map(v => `<option>${esc(v)}</option>`).join('')}</select></label>`).join('')}
    <span class="tcount small muted" data-tcount aria-live="polite">${rows.length > limit ? `Showing ${limit} of ${rows.length}` : `${rows.length} rows`}</span>${get}
  </div>` : '';
  const body = rows.map((r, n) => `<tr ${rowAttr ? rowAttr(r) : ''}${tools ? ` data-ts="${esc(text[n].join(' ').toLowerCase())}"` : ''}${tools && n >= limit ? ' hidden' : ''}>${
    cols.map((c, i) => `<td class="${c.num ? 'num' : ''}"${fcols.has(i) ? ` data-f="${esc(text[n][i])}"` : ''}>${html[n][i]}</td>`).join('')}</tr>`).join('');
  const grid = `<div class="tablewrap ${cls}" tabindex="0" role="region" aria-label="Table: ${esc(cols.filter(c => c.h).slice(0, 3).map(c => c.h).join(', ')) || 'list'}"><table id="${id}"><thead><tr>${
    cols.map((c, i) => naming[i] ? `<th scope="col" class="${c.num ? 'num' : ''}"${rows.length > 2 ? ' tabindex="0"' : ''}>${esc(naming[i])}</th>` : `<td class="${c.num ? 'num' : ''}">${unnamed(i)}</td>`).join('')}</tr></thead><tbody>${body}</tbody></table></div>`;
  if (!tools) return get ? `${grid}<p class="formactions">${get}</p>` : grid;
  return `<div class="tbox" data-tbox data-limit="${limit}">${bar}${grid}<div class="empty" data-tnone hidden>No rows match. Clear the search or a filter.</div>${
    rows.length > limit ? `<button type="button" class="btn tmore" data-tmore>Show all ${rows.length}</button>` : ''}</div>`;
}
// Searching, filtering and sorting a table drawn at any time (app/table-tools.js, loaded the first time one is used)
if (typeof document !== 'undefined' && !document.k12Tables) {
  document.k12Tables = true;
  for (const k of ['input', 'change', 'click', 'keydown']) document.addEventListener(k, e => { if (e.target.closest?.('[data-tbox], th[tabindex]')) import('./table-tools.js').then(m => m.use(k, e.target, e.key)); });
}
// Same as table() without the search box, for screens that search on their own.
export const tableFixed = (rows, cols, opts = {}) => table(rows, cols, { ...opts, search: false });
// None of something to watch for is not a warning, so a 0 has no color and no word
export const kpis = items => `<div class="kpis">${items.map(k => { const t = /warn|bad/.test(k.tone) && plainText(k.value) === '0' ? '' : k.tone || '';
  return `<div class="kpi ${t}"><div class="kl">${esc(k.label)}</div><div class="kv">${k.value}</div>${k.sub ? `<div class="ks">${k.sub}</div>` : ''}${say(t)}</div>`; }).join('')}</div>`;
export const head = (title, lead, actions = '') => `<div class="pagehead"><div><h1>${esc(title)}</h1>${lead ? `<p class="lead">${lead}</p>` : ''}</div>${actions ? `<div class="actions">${actions}</div>` : ''}</div>`;
export const card = (title, body, extra = '') => `<section class="card">${title ? `<div class="cardhead"><h2>${esc(title)}</h2>${extra}</div>` : ''}${body}</section>`;
export const opts = (list, val, label = x => x, value = x => x) => list.map(x => `<option value="${esc(value(x))}" ${value(x) === val ? 'selected' : ''}>${esc(label(x))}</option>`).join('');
export const formData = f => Object.fromEntries(new FormData(f).entries());
export function bind(selector, ev, fn, root = document) {
  root.querySelectorAll(selector).forEach(el => el.addEventListener(ev, e => { if (ev !== 'change' && ev !== 'input') e.preventDefault(); if (ev !== 'click') fn(e, el); else if (!pressed.has(el)) working(el, fn(e, el)); }));
}
/** What was pressed says so while its answer is on the way (a form that needs its lists first), and a second press waits for
    the first. It ends with the answer, with the reason there is none (every request has a limit), or when a window opens. */
export function working(el, going) {
  if (typeof going?.then !== 'function') return going;
  pressed.add(el); el.setAttribute?.('aria-busy', 'true');
  return going.finally(() => rested(el));
}
const pressed = new Set(), rested = el => { pressed.delete(el); el.removeAttribute?.('aria-busy'); };
export function tabs(list, current, attr = 'data-tab') {
  return `<div class="tabs">${list.map(t => `<button class="${t === current ? 'on' : ''}" aria-pressed="${t === current}" ${attr}="${esc(t)}">${esc(t)}</button>`).join('')}</div>`;
}

// ---------- dialog (forms and detail views) ----------
export function openDialog(title, body, onReady) {
  const d = $('#dlg');
  pressed.forEach(rested);
  d.innerHTML = `<div class="dlghead"><h2 id="dlgtitle">${esc(title)}</h2><button class="x" aria-label="Close">×</button></div><div class="dlgbody">${body}</div>`;
  d.querySelector('.x').addEventListener('click', closeDialog);
  d.setAttribute('aria-labelledby', 'dlgtitle');
  if (!d.open) d.showModal();
  if (onReady) onReady(d);
  if ([...d.querySelectorAll('select')].some(s => s.options.length > 25)) import('./pick.js').then(m => m.upgradeAll(d));   // type to find one of thousands
}
// ---------- recommendations: a verdict, a one-line summary, and every reason behind an (i) button ----------
const INFO = '<svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.75" stroke-linecap="round" aria-hidden="true"><circle cx="12" cy="12" r="9.25"/><path d="M12 11v5.5"/><circle cx="12" cy="7.6" r="0.7" fill="currentColor"/></svg>';
// The check run (docs/design/app.md, Check cards): wherever a person has to act, each check in order (passed, needs
// review, stop), why, and what corrects it; then the recommendation. Its styles and movement are app/checks.css.
let ckCss = false;
const needCheckCss = () => { if (ckCss || typeof document === 'undefined') return; ckCss = true;
  const l = document.createElement('link'); l.rel = 'stylesheet'; l.href = new URL('./checks.css', import.meta.url).href; document.head.appendChild(l); };
const CK = {
  ok: ['Passed', '<svg viewBox="0 0 24 24" aria-hidden="true"><circle cx="12" cy="12" r="10" fill="currentColor"/><path d="m7.5 12.5 3 3 6-6.5" fill="none" stroke="var(--surface)" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round"/></svg>'],
  warn: ['Needs your review', '<svg viewBox="0 0 24 24" aria-hidden="true"><path d="M12 3.2 22 20.5H2Z" fill="currentColor" stroke="currentColor" stroke-width="1.6" stroke-linejoin="round"/><path d="M12 10v4.6" stroke="var(--surface)" stroke-width="2.2" stroke-linecap="round"/><circle cx="12" cy="17.4" r="1.2" fill="var(--surface)"/></svg>'],
  skip: ['Not run', '<svg viewBox="0 0 24 24" aria-hidden="true"><circle cx="12" cy="12" r="3" fill="currentColor"/></svg>'],
  bad: ['Stop', '<svg viewBox="0 0 24 24" aria-hidden="true"><path d="M8 2.5h8l5.5 5.5v8L16 21.5H8L2.5 16V8Z" fill="currentColor"/><path d="m9 9 6 6M15 9l-6 6" stroke="var(--surface)" stroke-width="2.2" stroke-linecap="round"/></svg>'] };
export function checks(reasons) {
  const list = (typeof reasons === 'string' ? JSON.parse(reasons || '[]') : (reasons || [])).filter(Boolean);
  if (!list.length) return '';
  needCheckCss();
  return `<ol class="checks" style="--n:${list.length}">${list.map((x, i) => { const k = x.skipped ? 'skip' : x.ok === true ? 'ok' : x.ok === false ? 'bad' : 'warn';
    return `<li class="${k}" style="--i:${i}"><span class="ck-ico">${CK[k][1]}</span><span class="ck-body">${x.name ? `<b>${esc(x.name)}</b> ` : ''}<span class="ck-sr">${CK[k][0]}: </span>${esc(x.text)}${
      x.fix && k !== 'ok' && k !== 'skip' ? `<span class="ck-fix">To correct it: ${esc(x.fix)}</span>` : ''}</span></li>`; }).join('')}</ol>`;
}
export function rec(r, label = 'Recommendation') {
  if (!r || !r.verdict) return '';
  const list = checks(r.reasons);
  return `<div class="rec ${esc(r.tone || 'ok')}${list ? ' haschecks' : ''}" style="--n:${list ? (list.match(/<li /g) || []).length : 0}">${list}
<div class="rechead"><div class="rectext"><span class="reclabel">${esc(label)}</span> <b>${esc(r.verdict)}</b><div class="recsum">${esc(r.summary || '')}</div></div></div></div>`;
}
/** A decision with its reasons on screen: the facts, a recommendation, what it rests on, and each choice.
 *  facts [[label, html]] · rec {verdict, tone, summary, reasons} · basis [{kind, cite, text, note, verified}] ·
 *  options [{label, what, when, primary, run}]. A basis line with verified === null turns the recommendation into
 *  "Pause and confirm": nobody is asked to rely on a source that has not been checked. */
export function decide(title, { facts = [], rec: r, basis = [], options = [] }) {
  const lines = basis.filter(Boolean);
  const unchecked = lines.filter(b => b.verified === null);
  const shown = unchecked.length ? { verdict: 'Pause and confirm', tone: 'warn',
    summary: `This rests on ${unchecked.map(b => b.cite).join(' and ')}, which has not been checked against the source yet. Confirm it before deciding.`, reasons: r?.reasons } : r;
  const mark = b => b.verified === null ? pill('Not yet checked', 'warn') : b.verified === 'district' ? pill('District setting')
    : b.verified === 'built-in' ? pill('Built in') : `<span class="muted small">Checked ${esc(b.verified)}</span>`;
  openDialog(title, `<dl class="facts">${facts.map(([k, v]) => `<div><dt>${esc(k)}</dt><dd>${v}</dd></div>`).join('')}</dl>
    ${rec(shown)}
    ${lines.length ? `<h3 class="dh">What this decision rests on</h3><ul class="basis">${lines.map(b => `<li><div><b>${esc(b.kind)}</b> · ${esc(b.cite)} ${mark(b)}</div>
      <div class="small">${esc(b.text)}${b.note ? ` <span class="muted">${esc(b.note)}</span>` : ''}</div></li>`).join('')}</ul>` : ''}
    <h3 class="dh">Your choices</h3><table class="choices"><tbody>${options.map((o, i) => `<tr><td><button type="button" class="${o.primary ? 'primary' : 'ghost'} sm" data-opt="${i}">${esc(o.label)}</button></td>
      <td><div>${esc(o.what)}</div>${o.when ? `<div class="small muted">Choose it when: ${esc(o.when)}</div>` : ''}</td></tr>`).join('')}
      <tr><td><button type="button" class="ghost sm" id="dlgcancel">Decide later</button></td><td><div>Nothing changes. It stays in the list.</div></td></tr></tbody></table>`, d => {
    d.querySelector('#dlgcancel').addEventListener('click', closeDialog);
    d.querySelectorAll('[data-opt]').forEach(b => b.addEventListener('click', () => options[+b.dataset.opt].run()));
  });
}
if (typeof document !== 'undefined') document.addEventListener('click', e => {
  const b = e.target.closest?.('.infobtn'); if (!b) return;
  const w = document.getElementById(b.getAttribute('aria-controls')); if (!w) return;
  const open = w.hidden; w.hidden = !open; b.setAttribute('aria-expanded', String(open));
});

// ---------- "How this was calculated" beside a number (UX-06): the formula in words, its inputs, and the records ----------
/** A small (i) beside a number. kind is one explain_number knows: budget_available, encumbrance, cash, payables_aging, undeposited. */
export const explainBtn = (kind, key = '') =>
  `<button type="button" class="infobtn xs" data-explain="${esc(kind)}" data-key="${esc(key ?? '')}" aria-label="How this was calculated" title="How this was calculated">${INFO}</button>`;
if (typeof document !== 'undefined') document.addEventListener('click', async e => {
  const b = e.target.closest?.('[data-explain]'); if (!b) return;
  e.preventDefault();
  const x = await rpc('explain_number', { p_kind: b.dataset.explain, p_key: b.dataset.key || null }).catch(() => null);
  if (!x) return openDialog('How this was calculated', '<p class="pad">There is nothing to explain for this number yet.</p>');
  const sum = (x.inputs || []).reduce((a, i) => a + +i.amount, 0);
  openDialog(x.label, rec({ verdict: money(x.value, true), tone: 'ok', summary: x.formula,
      reasons: (x.inputs || []).map(i => ({ ok: null, text: `${i.label}: ${money(i.amount, true)}` })) }, 'How this was calculated') +
    `<table class="tbl"><tbody>${(x.inputs || []).slice(0, 12).map(i => `<tr><td>${esc(i.label)}</td><td class="num">${money(i.amount, true)}</td></tr>`).join('')}
      ${(x.inputs || []).length > 12 ? `<tr><td class="muted">and ${(x.inputs.length - 12)} more</td><td></td></tr>` : ''}
      <tr><td><b>Total</b></td><td class="num"><b>${money(sum, true)}</b></td></tr></tbody></table>` +
    (x.records?.length ? `<h3 class="pad">The records behind it</h3>` + table(x.records, [
      { h: 'Record', html: r => `<a href="#/business_office/${esc(r.link)}">${esc(r.id)}</a>` }, { h: 'What', k: 'label' },
      { h: 'Date', v: r => day(r.date) }, { h: 'Amount', num: true, v: r => money(r.amount, true) }], { search: false, limit: 50 }) : ''));
});

/** File a document through the documents service (UX-07): hash it in the browser, store the bytes in the district's
 *  own folder, and record it once by its hash, linked to the records it supports. Returns file_document's answer. */
export async function fileDocument(file, { title, kind, links = [] }) {
  const hash = [...new Uint8Array(await crypto.subtle.digest('SHA-256', await file.arrayBuffer()))].map(b => b.toString(16).padStart(2, '0')).join('');
  const path = await rpc('document_upload_path', { p_sha256: hash, p_ext: (file.name.split('.').pop() || '').slice(0, 5) });
  if (!path) throw new Error('This file could not be stored: only district staff can file documents.');
  const { error } = await sb.storage.from('district-documents').upload(path, file, { contentType: file.type || 'application/octet-stream', upsert: false });
  if (error && !/exists|Duplicate/i.test(error.message)) throw trouble(error);   // the same file twice is the same document
  return rpc('file_document', { p_title: title, p_kind: kind, p_sha256: hash, p_storage_path: path, p_links: links });
}

// ---------- Loading, with a little whimsy: shown only past a blink, so a fast load never flickers ----------
const LOADING = {
  _: ['Dusting off the files', 'Flipping through the Rolodex', 'Sharpening the pencils', 'Finding the right binder', 'Asking the copier nicely',
      'Straightening the bulletin board', 'Checking the mailboxes', 'Warming up the laminator', 'Looking under the stack of memos', 'Refilling the stapler'],
  business_office: ['Counting every penny twice', 'Balancing the books', 'Finding the receipt', 'Lining up the debits and credits'],
  work_orders: ['Grabbing the toolbox', 'Checking the boiler room', 'Finding the right wrench'],
  hr: ['Pulling the personnel files', 'Updating the org chart'],
  technology: ['Turning it off and on again', 'Untangling the cables'],
  learning: ['Opening the gradebook', 'Erasing the whiteboard'],
  student_records: ['Pulling the cumulative folders'],
  facility_rentals: ['Checking the gym calendar'],
  projects: ['Unrolling the blueprints'],
};
let loadTimer = null, loadSpin = null;
export const SKELETON = '<div class="skel" aria-hidden="true"><i></i><i></i><i></i><i></i><i></i></div>';
/** Put the shape of a screen in #main at once, with a loading line under it that appears after 250 ms and changes every 1.6 s until the screen replaces it. */
export function loading(stack) {
  clearTimeout(loadTimer); clearInterval(loadSpin);
  const lines = [...(LOADING[stack] || []), ...LOADING._].sort(() => Math.random() - 0.5);
  const m = $('#main'); if (!m) return;
  m.innerHTML = SKELETON + '<div class="loadline" role="status" aria-live="polite"></div>';
  const el = m.querySelector('.loadline');
  let i = 0;
  const show = () => { if (!el.isConnected) { clearInterval(loadSpin); return; } el.textContent = lines[i++ % lines.length] + '…'; el.classList.remove('in'); void el.offsetWidth; el.classList.add('in'); };
  loadTimer = setTimeout(() => { if (el.isConnected) { show(); loadSpin = setInterval(show, 1600); } }, 250);
}

/** Close by exception (UX-03, the BF-06 pattern): rows that need a person are expanded; settled rows collapse to one
 *  line with a count. data-exc-count on the wrapper is the number of expanded rows. */
export function byException(rows, needsPerson, cols, { settledLabel = 'settled', empty = 'Nothing needs a person.', search = false } = {}) {
  const exc = rows.filter(needsPerson), done = rows.filter(r => !needsPerson(r));
  return `<div class="byexc" data-exc-count="${exc.length}">${table(exc, cols, { search, empty })}</div>` +
    (done.length ? `<details class="settled pad"><summary class="small">${done.length} ${esc(settledLabel)}, collapsed on purpose. Show them</summary>${table(done, cols, { search: false })}</details>` : '');
}

/** A total whose records are listed further down the same screen: clicking it brings that list into view (UX-05). */
export const toRows = html => `<a href="#" class="torows" data-torows>${html}</a>`;
if (typeof document !== 'undefined') document.addEventListener('click', e => {
  const a = e.target.closest?.('[data-torows]'); if (!a) return;
  e.preventDefault();
  const k = a.closest('.kpis'), t = [...document.querySelectorAll('#main table')].find(x => !k || (k.compareDocumentPosition(x) & Node.DOCUMENT_POSITION_FOLLOWING));
  t?.scrollIntoView({ behavior: 'smooth', block: 'start' });
});

// The demo's other systems have made-up addresses (.example never leads anywhere), so a link to one says so and stays here
export const madeUpHost = u => { try { return /\.example$/i.test(new URL(u).hostname); } catch { return false; } };
if (typeof document !== 'undefined') document.addEventListener('click', e => {
  const a = e.target.closest?.('a[href^="http"]'); if (!a || !madeUpHost(a.href)) return;
  e.preventDefault(); const name = a.dataset.name || a.textContent.trim();
  openDialog(name, `<p>In your district this opens <b>${esc(name)}</b>${a.title ? `: ${esc(a.title.split(' · ')[0].replace(/^./, c => c.toLowerCase()))}` : ''}. The demo district is made up, so there is no page behind it.</p><p class="muted small">Technology keeps this list, and chooses who sees each link.</p>`);
}, true);

export function closeDialog() { const d = $('#dlg'); if (d && d.open) d.close(); }
/** A form in a dialog. fields: [{name,label,type,options,value,required,step,full,help}] */
export function formDialog(title, fields, submitLabel, onSubmit, note = '') {
  const field = f => {
    const req = f.required ? 'required' : '';
    const input = f.type === 'select' ? `<select name="${f.name}" ${req}>${f.blank ? `<option value="">${esc(f.blank)}</option>` : ''}${f.options.map(o => typeof o === 'string'
        ? `<option ${o === f.value ? 'selected' : ''}>${esc(o)}</option>` : `<option value="${esc(o.value)}" ${o.value === f.value ? 'selected' : ''}>${esc(o.label)}</option>`).join('')}</select>`
      : f.type === 'textarea' ? `<textarea name="${f.name}" rows="${f.rows || 3}" ${req}>${esc(f.value ?? '')}</textarea>`
      : `<input name="${f.name}" type="${f.type || 'text'}" value="${esc(f.value ?? '')}" ${f.step ? `step="${f.step}"` : ''} ${f.min != null ? `min="${f.min}"` : ''} ${f.placeholder ? `placeholder="${esc(f.placeholder)}"` : ''} ${f.accept ? `accept="${esc(f.accept)}"` : ''} ${f.capture ? `capture="${esc(f.capture)}"` : ''} ${req}>`;
    return `<label class="${f.full ? 'full' : ''}">${esc(f.label)}${input}${f.help ? `<small>${esc(f.help)}</small>` : ''}</label>`;
  };
  openDialog(title, `${note ? `<p class="muted">${note}</p>` : ''}<form class="grid2" id="dlgform">${fields.map(field).join('')}
    <div class="full formactions"><button type="button" class="ghost" id="dlgcancel">Cancel</button><button class="primary">${esc(submitLabel)}</button></div></form>`, d => {
    d.querySelector('#dlgcancel').addEventListener('click', closeDialog);
    d.querySelector('#dlgform').addEventListener('submit', e => { e.preventDefault(); onSubmit(formData(e.target)); });
  });
}
