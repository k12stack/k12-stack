// Shared screen helpers. Every write is a server function that checks who is signed in; this file only shows and asks.
import { createClient } from './vendor/supabase-js-2.45.4.mjs';
import { allRows, LONG_READS } from './all-rows.js';
import { moved } from './demo-keep.js';

const cfg = (typeof window !== 'undefined' && window.K12_CONFIG) || {};
export const sb = cfg.supabaseUrl && cfg.supabaseKey ? createClient(cfg.supabaseUrl, cfg.supabaseKey) : null;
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
export const day = d => d ? new Date(String(d).length === 10 ? d + 'T12:00:00' : d).toLocaleDateString('en-US', { month: 'short', day: 'numeric', year: 'numeric' }) : '';
export const when = d => d ? new Date(d).toLocaleString('en-US', { weekday: 'short', month: 'short', day: 'numeric', hour: 'numeric', minute: '2-digit' }) : '';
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
export const district = { apps: null };
export const stackOn = id => !district.apps || district.apps.includes(id);

// ---------- data ----------
// The database's own errors in plain words; a stack's own (P0001...) as written. Tested in app/tests/errors.test.mjs.
export function plainError(e) {
  const c = String(e?.code || ''), m = String(e?.message || '');
  if (c === '57014' || /statement timeout|canceling statement/i.test(m)) return 'K12 Stack took too long to answer. Try again in a moment.';
  if (c === '42501' || /permission denied/i.test(m)) return "You don't have access to that in K12 Stack.";
  return !c || c.startsWith('P0') ? m : "Something went wrong in K12 Stack. Try again in a moment. If it keeps happening, tell your district's K12 Stack team.";
}
export async function rpc(fn, params = {}) {
  moved(fn);
  const { data, error } = LONG_READS.has(fn) ? await allRows(() => sb.rpc(fn, params)) : await sb.rpc(fn, params);
  if (error) throw new Error(plainError(error));
  if (data && data.allowed === false) throw new Error(data.reason || data.note || data.status || 'Not allowed');
  return data;
}
export async function sel(table, cols = '*', build = q => q) {
  const { data, error } = await allRows(() => build(sb.from(table).select(cols)));
  if (error) throw new Error(plainError(error));
  return data || [];
}
// Records (vendors, accounts, locations, items, assets, contracts) by id, for names in tables
export async function records(kinds) {
  const rows = await sel('records', 'id,kind,key,name', q => q.in('kind', kinds));
  const by = Object.fromEntries(rows.map(r => [r.id, r]));
  by.$list = kind => rows.filter(r => r.kind === kind).sort((a, b) => a.name.localeCompare(b.name));
  by.$name = id => by[id]?.name || '';
  by.$key = id => by[id]?.key || '';
  return by;
}
export async function peopleNames() {
  try { const p = await sel('people', 'id,full_name'); return Object.fromEntries(p.map(x => [x.id, x.full_name])); } catch { return {}; }
}

// ---------- feedback ----------
export function toast(msg, kind = '') {
  const t = $('#toast'); t.textContent = msg; t.className = kind; t.style.display = 'block';
  clearTimeout(t._h); t._h = setTimeout(() => (t.style.display = 'none'), 5200);
}
let rerender = async () => {};
export const onRerender = fn => (rerender = fn);
/** Call a server function, say what happened, redraw the screen. Refusals show the server's reason. */
export async function act(fn, params, ok) {
  try { const r = await rpc(fn, params); closeDialog(); toast(typeof ok === 'function' ? ok(r) : (ok || 'Saved'), 'ok'); await rerender(); return r; }
  catch (e) { toast(e.message, 'bad'); return null; }
}

// ---------- building blocks ----------
export const pill = (t, kind = '') => `<span class="pill ${kind}">${esc(t)}</span>`;
export const tone = s => /Paid|Released|Approved|Completed|Met|Current|Verified|On track|PO issued|Received|Active|Ready to pay|Committed|Pass|Healthy/.test(s) ? 'ok'
  : /Breached|Missed|Stopped|exception|duplicate|Denied|Overdue|Expired|Fail|Suspended|Emergency|Rejected|PM overdue/i.test(s) ? 'bad'
  : /Pending|Requested|At risk|Due|Waiting|Held|second|Needs|On hold|High|Ends within|soon|Never|Draft|In progress|Dispatched/i.test(s) ? 'warn' : '';
export const status = s => pill(s, tone(s));
export const bar = (part, whole, warnAt = 90) => { const p = Math.min(100, pct(part, whole));
  return `<div class="bar" title="${p}%"><span style="width:${p}%" class="${p >= warnAt ? 'hot' : ''}"></span></div>`; };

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
    cols.map(c => c.h ? `<th scope="col" class="${c.num ? 'num' : ''}">${esc(c.h)}</th>` : `<td class="${c.num ? 'num' : ''}"></td>`).join('')}</tr></thead><tbody>${body}</tbody></table></div>`;
  if (!tools) return get ? `${grid}<p class="formactions">${get}</p>` : grid;
  return `<div class="tbox" data-tbox data-limit="${limit}">${bar}${grid}<div class="empty" data-tnone hidden>No rows match. Clear the search or a filter.</div>${
    rows.length > limit ? `<button type="button" class="btn tmore" data-tmore>Show all ${rows.length}</button>` : ''}</div>`;
}
// The search box and filters work by delegation, so tables drawn at any time are live without wiring.
function runTable(box) {
  const q = (box.querySelector('[data-tq]')?.value || '').trim().toLowerCase().split(/\s+/).filter(Boolean);
  const fs = [...box.querySelectorAll('[data-tcol]')].filter(s => s.value).map(s => [+s.dataset.tcol, s.value]);
  const all = box.dataset.all === '1', limit = +box.dataset.limit || 100;
  let match = 0, shown = 0;
  const rows = box.querySelectorAll(':scope > .tablewrap > table > tbody > tr');
  for (const tr of rows) {
    const ok = q.every(w => (tr.dataset.ts || '').includes(w)) && fs.every(([i, v]) => tr.cells[i]?.dataset.f === v);
    if (ok) match++;
    const vis = ok && (all || match <= limit);
    tr.hidden = !vis; tr.dataset.no = ok ? '' : 1;
    if (vis) shown++;
  }
  const filtered = q.length || fs.length;
  const count = box.querySelector('[data-tcount]');
  if (count) count.textContent = shown < match ? `Showing ${shown} of ${match}${filtered ? ' matching' : ''}` : filtered ? `${match} of ${rows.length} match` : `${rows.length} rows`;
  const none = box.querySelector('[data-tnone]');
  if (none) none.hidden = match > 0;
  const more = box.querySelector('[data-tmore]');
  if (more) { more.hidden = shown >= match; more.textContent = `Show all ${match}`; }
}
if (typeof document !== 'undefined' && !document.k12Tables) {
  document.k12Tables = true;
  const onEdit = e => { const box = e.target.closest?.('[data-tbox]'); if (box && e.target.matches('[data-tq], [data-tcol]')) runTable(box); };
  document.addEventListener('input', onEdit);
  document.addEventListener('change', onEdit);
  document.addEventListener('click', e => { const b = e.target.closest?.('[data-tmore]'); if (!b) return; const box = b.closest('[data-tbox]'); box.dataset.all = '1'; runTable(box); });
}
// Same as table() without the search box, for screens that search on their own.
export const tableFixed = (rows, cols, opts = {}) => table(rows, cols, { ...opts, search: false });
export const kpis = items => `<div class="kpis">${items.map(k => `<div class="kpi ${k.tone || ''}"><div class="kl">${esc(k.label)}</div><div class="kv">${k.value}</div>${k.sub ? `<div class="ks">${k.sub}</div>` : ''}</div>`).join('')}</div>`;
export const head = (title, lead, actions = '') => `<div class="pagehead"><div><h1>${esc(title)}</h1>${lead ? `<p class="lead">${lead}</p>` : ''}</div>${actions ? `<div class="actions">${actions}</div>` : ''}</div>`;
export const card = (title, body, extra = '') => `<section class="card">${title ? `<div class="cardhead"><h2>${esc(title)}</h2>${extra}</div>` : ''}${body}</section>`;
export const opts = (list, val, label = x => x, value = x => x) => list.map(x => `<option value="${esc(value(x))}" ${value(x) === val ? 'selected' : ''}>${esc(label(x))}</option>`).join('');
export const formData = f => Object.fromEntries(new FormData(f).entries());
export function bind(selector, ev, fn, root = document) {
  root.querySelectorAll(selector).forEach(el => el.addEventListener(ev, e => { if (ev !== 'change' && ev !== 'input') e.preventDefault(); fn(e, el); }));
}
export function tabs(list, current, attr = 'data-tab') {
  return `<div class="tabs">${list.map(t => `<button class="${t === current ? 'on' : ''}" aria-pressed="${t === current}" ${attr}="${esc(t)}">${esc(t)}</button>`).join('')}</div>`;
}

// ---------- dialog (forms and detail views) ----------
export function openDialog(title, body, onReady) {
  const d = $('#dlg');
  d.innerHTML = `<div class="dlghead"><h2 id="dlgtitle">${esc(title)}</h2><button class="x" aria-label="Close">×</button></div><div class="dlgbody">${body}</div>`;
  d.querySelector('.x').addEventListener('click', closeDialog);
  d.setAttribute('aria-labelledby', 'dlgtitle');
  if (!d.open) d.showModal();
  if (onReady) onReady(d);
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
  if (error && !/exists|Duplicate/i.test(error.message)) throw new Error(plainError(error));   // the same file twice is the same document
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
/** Put the loading line in #main; it appears after 250 ms and changes every 1.6 s until the screen replaces it. */
export function loading(stack) {
  clearTimeout(loadTimer); clearInterval(loadSpin);
  const lines = [...(LOADING[stack] || []), ...LOADING._].sort(() => Math.random() - 0.5);
  const m = $('#main'); if (!m) return;
  m.innerHTML = '<div class="loadline" role="status" aria-live="polite"></div>';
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
