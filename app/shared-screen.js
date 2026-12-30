// Screens the server describes once (0450, shared_screen): the website draws them here and the phone draws the same
// answer (GovernanceScreenView), so neither can have something the other lacks. A screen is a few tiles, a chart, sections
// of records and the steps the signed-in person may take. The server decides who sees what and checks every step again.
import { zone } from './today.js';
import { sb, main, esc, rpc, toast, pill, table, kpis, head, card, openDialog, closeDialog, bind, fileDocument, plainError } from './ui.js';
import { outLink } from './parts.js';
import { asked, missing, buildArgs, fill, once } from './screen-forms.js';
import { chart } from './screen-chart.js';
import { keepFile } from './csv.js';
const paper = () => import('./gov-screens.js');   // a private paper: its bytes are checked against their fingerprint (0873)

if (typeof document !== 'undefined' && document.head && !document.querySelector('link[data-shared]')) {
  const l = document.createElement('link'); l.rel = 'stylesheet'; l.href = '/app/shared-screen.css'; l.dataset.shared = '1';
  await new Promise(done => { l.onload = l.onerror = done; setTimeout(done, 2000); document.head.appendChild(l); });
}
const slug = s => s.toLowerCase().replace(/[^a-z0-9]+/g, '-');
const plain = s => String(s ?? '').replace(/ \((demo|synthetic)\)/g, '');
const query = () => new URLSearchParams(location.hash.split('?')[1] || '');
// A file's button, with the words its teacher wrote beside it (0682)
const fileButton = (f, n) => `<button type="button" class="ghost sm" data-file="${n}">${esc(plain(f.title))}</button>${f.words ? `<p class="small ssbody">${esc(f.words)}</p>` : ''}`;
const more = r => (r.files?.length || r.facts?.length || r.lines?.length || r.body || r.actions?.length || r.link || r.markup);
let seq = 0;

/** A stored file's bytes: a sample drawing ships with the website; every other file is read as the signed-in person. */
export async function getFile(path) {
  if (/^sample\/[a-z0-9-]+\.(pdf|jpg|wav)$/.test(path)) { const r = await fetch('/app/samples/' + path.slice(7)); if (!r.ok) throw new Error('It is not here.'); return r.blob(); }
  // A file on a bid (0481) and a class's file (0400) each have a bucket of their own
  const own = { 'sealed-bids/': 'sealed-bids', 'class-files/': 'learning-files' }, at = Object.keys(own).find(k => path.startsWith(k));
  const { data, error } = await sb.storage.from(at ? own[at] : 'district-documents').download(at ? path.slice(at.length) : path);
  if (error || !data) throw new Error(/fetch|network|timeout/i.test(error?.message || '') ? plainError(error) : 'It is not available to you, or it is no longer there.');
  return data;
}
export async function openFile(f) {
  const tab = window.open('', '_blank'); if (tab) tab.opener = null;
  try { const url = URL.createObjectURL(await getFile(f.path)); if (tab) tab.location = url; else location.assign(url); setTimeout(() => URL.revokeObjectURL(url), 60000); } catch (e) { tab?.close(); toast(e.message, 'bad'); }
}
const fileAsStaff = async (file, a, args) => { const d = await fileDocument(file, { title: file.name, kind: a.document_kind || 'project_file' }); return { ...args, [a.document_arg || 'p_document']: d.id }; };

// Where a row or a tile leads. A page of its own keeps its record in the address, not after a question mark: a student's work on
// the grading desk ("work/student") and a quiz's results
const OWN = ['learning/Grade work', 'learning/Quizzes'];
export const openAt = (stack, screen, o) => o.screen === 'Sign' ? `#/signatures?e=${encodeURIComponent(o.ref)}` : `#/${stack}/${slug(o.screen || screen)}${!o.ref ? '' : OWN.includes(`${stack}/${o.screen}`) ? '/' + String(o.ref).split('/').map(encodeURIComponent).join('/') : `?ref=${encodeURIComponent(o.ref)}`}`;

/** A page for a stack's menu: export default { Forecast: sharedPage('business_office', 'Forecast') } */
export const sharedPage = (stack, screen, extras = {}) => async () => {
  // A slow answer never draws over the page someone has moved on to
  const q = query(), here = location.hash, page = here.split('?')[0], redraw = () => location.hash.split('?')[0] === page ? sharedPage(stack, screen, extras)() : undefined;
  const j = await rpc('shared_screen', { p_stack: stack, p_screen: screen, p_ref: q.get('ref'), p_q: q.get('q'), p_web: true });
  if (location.hash !== here) return;
  const go = (k, v) => { const p = query(); v ? p.set(k, v) : p.delete(k); if (k === 'ref') p.delete('q'); location.hash = `#/${stack}/${slug(screen)}${[...p].length ? '?' + p : ''}`; };
  drawScreen(main(), j, { redraw, go, extras, title: screen, href: o => openAt(stack, screen, o) });
};

/** Draws a described screen into `root`: a stack's page, or the contractor's page of a district's portal (portal-contractor.js). */
export function drawScreen(root, j, { redraw, go = () => {}, href, extras = {}, title = '', heading, attach = fileAsStaff, aloud = () => '' }) {
  const acts = [], why = a => a.disabled ? ` <span class="small muted sswhy">${esc(a.disabled)}</span>` : '', button = (a, small = true) => { acts.push(a); return `<button type="button" class="${a.style === 'primary' ? 'primary' : 'ghost'}${small ? ' sm' : ''}${a.style === 'destructive' ? ' danger' : ''}" data-act="${acts.length - 1}" ${a.disabled ? 'disabled' : ''}>${esc(a.label)}</button>${why(a)}`; };
  const rows = [], files = [];
  const section = s => {
    const list = s.rows || [], steps = list.some(r => r.actions?.length || r.lines?.length), opens = list.some(r => r.open), same = s.table && list.length === s.table.rows.length && list.every((r, i) => plain(r.title) === plain(s.table.rows[i][0]));
    // A table that says the same as the list stands in for it, keeping each row's link and state; one that says something else (a comparison) goes under it
    const grid = () => { const at = new Map(s.table.rows.map((r, i) => [r, same ? list[i] : null])); return table(s.table.rows, s.table.cols.map((h, i) => ({ h: h || ' ', num: i > 0 && s.table.rows.some(r => /^-?\$?[\d,.]+/.test(r[i] || '')),
      ...(i ? { v: r => plain(r[i]) } : { html: r => { const o = at.get(r), t = esc(plain(r[0])); return (o?.open ? `<a href="${href(o.open)}"><b>${t}</b></a>` : t) + (o?.status ? ' ' + pill(o.status, o.tone || '') : ''); } }) })), { empty: s.empty || 'Nothing here.', search: s.table.rows.length > 14 }); };
    const only = s.table && !steps && (same || !opens), both = s.table && !same && (steps || opens);
    const body = only ? grid() : list.length ? table(list, [
          { h: 'What', html: r => { rows.push(r); const t = esc(plain(r.title)); return (more(r) ? `<button type="button" class="ssrow" data-row="${rows.length - 1}">${t}</button>` : r.open ? `<a href="${href(r.open)}"><b>${t}</b></a>` : `<b>${t}</b>`) + (r.detail ? `<div class="small muted">${esc(plain(r.detail))}</div>` : ''); } },
          ...(list.some(r => r.value) ? [{ h: 'Figure', num: true, v: r => r.value ?? '' }] : []), ...(list.some(r => r.status) ? [{ h: 'Status', html: r => r.status ? pill(r.status, r.tone || '') : '' }] : []),
          ...(list.some(r => r.actions?.length || r.open) ? [{ h: '', html: r => (r.actions || []).slice(0, 2).map(a => button(a)).join(' ') + (r.open && more(r) ? ` <a href="${href(r.open)}">Open</a>` : '') }] : [])], { empty: s.empty || 'Nothing here.' }) + (both ? grid() : '')
        : s.text ? '' : `<div class="empty">${esc(s.empty || 'Nothing here.')}</div>`;
    // A section to read (messages, directions, notices): the words themselves are on the page, not behind a press
    if (s.read && list.length) return card(plain(s.title), list.map(r => `<article class="ssread" data-read><h3>${esc(plain(r.title))}${r.status ? ' ' + pill(r.status, r.tone || '') : ''}</h3>${r.detail ? `<p class="small muted">${esc(plain(r.detail))}</p>` : ''}${r.body ? `<div class="ssbody">${esc(r.body)}</div>${r.translate?.web ? `<div data-translate="${esc(r.translate.from)}-${esc(r.translate.to)}"></div>` : ''}${aloud()}` : ''}${
      r.facts?.length ? `<dl class="facts">${r.facts.map(([k, v]) => `<div><dt>${esc(k)}</dt><dd>${esc(plain(v))}</dd></div>`).join('')}</dl>` : ''}${r.link ? `<p>${outLink(r.link, r.link_label || 'Open')}</p>` : ''}${
      r.files?.length || r.actions?.length ? `<div class="ssacts">${(r.files || []).map(f => { files.push(f); return fileButton(f, files.length - 1); }).join('')}${(r.actions || []).map(a => button(a)).join('')}</div>` : ''}</article>`).join('') + (s.footer ? `<p class="ssfoot">${esc(s.footer)}</p>` : ''));
    return card(plain(s.title), (s.text ? `<p class="pad">${esc(s.text)}</p>` : '') + body + (s.footer ? `<p class="ssfoot">${esc(s.footer)}</p>` : '') + (s.actions?.length ? `<div class="ssacts">${s.actions.map(a => button(a)).join('')}</div>` : ''));
  };
  const top = (j.actions || []).map(a => button(a, false)).join(' ');
  root.innerHTML = (j.back ? `<p class="ssback"><a href="${href({ screen: j.back.screen, ref: j.back.ref })}">\u2190 ${esc(j.back.label)}</a></p>` : '') + (heading ? heading(j, top) : head(plain(j.title || title), esc(plain(j.intro || '')), top)) + (j.note ? `<p class="ssnote">${esc(j.note)}</p>` : '') +
    (j.pick?.options?.length || j.search ? `<div class="ssbar">${j.pick?.options?.length ? `<label>${esc(j.pick.label)}<select data-pick>${j.pick.none ? `<option value="">${esc(j.pick.none)}</option>` : ''}${j.pick.options.map(o => `<option value="${esc(o.value)}" ${o.value === (j.ref || j.pick.ref) ? 'selected' : ''}>${esc(plain(o.label))}</option>`).join('')}</select></label>` : ''}${
      j.search ? `<label>${esc(j.search.prompt)}<input type="search" data-search value="${esc(j.search.q || '')}"></label>` : ''}</div>` : '') +
    (j.tiles?.length ? kpis(j.tiles.map(t => ({ label: t.label, value: t.open ? `<a href="${href(t.open)}">${esc(t.value)}</a>` : esc(t.value), sub: t.detail ? esc(plain(t.detail)) : '', tone: t.tone }))) : '') +
    (extras.before ? extras.before(j) : '') + (j.drawing ? '<div class="card dw" data-drawing></div>' : '') + (j.map?.areas?.length || j.map?.draw ? '<div class="card" data-areas></div>' : '') + (j.chart ? card('', chart(j.chart)) : '') + (j.empty && !j.sections?.length ? `<div class="empty">${esc(j.empty)}</div>` : '') + (j.sections || []).map(section).join('') + (extras.after ? extras.after(j) : '');
  const wire = root => { bind('[data-act]', 'click', (e, b) => step(acts[+b.dataset.act], redraw, attach), root); bind('[data-file]', 'click', (e, b) => openFile(files[+b.dataset.file]), root); bind('[data-row]', 'click', (e, b) => record(rows[+b.dataset.row]), root); };
  const record = r => openDialog(plain(r.title), `${r.detail ? `<p>${esc(plain(r.detail))}</p>` : ''}${r.status ? `<p>${pill(r.status, r.tone || '')}</p>` : ''}${
    r.facts?.length || r.value ? `<dl class="facts">${[...(r.value ? [['Figure', r.value]] : []), ...(r.facts || [])].map(([k, v]) => `<div><dt>${esc(k)}</dt><dd>${esc(plain(v))}</dd></div>`).join('')}</dl>` : ''}${
    r.lines?.length ? table(r.lines, [{ h: ' ', html: l => `${esc(plain(l.title))}${l.detail ? `<div class="small muted">${esc(plain(l.detail))}</div>` : ''}` }, { h: ' ', num: true, v: l => l.value || '' }], { search: false }) : ''}${r.body ? `<div data-read><div class="ssbody pad">${esc(r.body)}</div>${aloud()}</div>` : ''}${
    r.files?.length ? `<div class="ssacts">${r.files.map(f => { files.push(f); return fileButton(f, files.length - 1); }).join('')}</div>` : ''}${
    r.link ? `<p>${outLink(r.link, r.link_label || 'Open')}</p>` : ''}<div class="ssacts">${(r.actions || []).map(a => button(a)).join('')}</div>`, wire);
  wire(root); hovers(root);
  const sheet = root.querySelector('[data-drawing]'), areas = root.querySelector('[data-areas]');   // found now: a page opened meanwhile has its own
  if (j.drawing) import('./shared-drawing.js').then(m => sheet.isConnected && m.drawDrawing(sheet, j.drawing, { getFile, step: a => step(a, redraw, attach) }));
  if (areas) import('./shared-map.js').then(m => areas.isConnected && m.drawMap(areas, j.map, { step: a => step(a, redraw, attach) }));
  if (root.querySelector('[data-translate]')) import('./message-translate.js').then(m => m.offerTranslation(root));   // a message in the reader's language, inside this browser (0683)
  bind('[data-pick]', 'change', (e, s) => go('ref', s.value), root); bind('[data-search]', 'change', (e, s) => go('q', s.value.trim()), root);
  if (extras.wire) extras.wire(j, { redraw, step: a => step(a, redraw, attach), record, go });
}

// ---------- a step: its form, a last question when it matters, then the server's own answer ----------
async function run(a, values, file, after, attach) {
  let args = buildArgs(a, values);
  if (a.kind === 'attach' && file) args = await attach(file, a, args);
  if (a.kind === 'textfile' && file) args = { ...args, [a.text_arg || 'p_text']: await file.text(), [a.name_arg || 'p_file']: file.name };
  if (a.kind === 'upload') args = { ...args, ...await (await paper()).store(a.place, file) };
  const r = await rpc(a.call, args); if (a.kind === 'paper') { closeDialog(); await (await paper()).openPaper(r); return r; }
  if (a.kind === 'savefile') keepFile(r.name, r.text); if (a.kind === 'picture_open') return (await import('./class/open.js')).openHere(r);   // a device young children share (0692)
  closeDialog(); toast(fill(a.done, r, values, a.fields) || 'Done.', 'ok'); await after(); return r;
}
const going = new Set(), TAKES = ['attach', 'textfile', 'upload'];
export function step(asked_, after, attach = fileAsStaff) {
  const a = once(asked_);   // one mark for this attempt, however many times its button is pressed
  const fields = a.fields || [], confirm = (values, file) => a.confirm
    ? openDialog(a.title || a.label, `<p class="pad">${esc(fill(a.confirm, {}, values, fields))}</p><div class="formactions"><button type="button" class="ghost" data-no>Not now</button> <button type="button" class="primary" data-yes>${esc(a.submit || a.label)}</button></div>`, d => {
        d.querySelector('[data-no]').addEventListener('click', closeDialog);
        d.querySelector('[data-yes]').addEventListener('click', e => { e.target.disabled = true; run(a, values, file, after, attach).catch(x => { toast(x.message, 'bad'); e.target.disabled = false; }); }); })
    : run(a, values, file, after, attach);
  // A paper to print or save (0570): it takes the whole screen, and going back draws the screen again
  // Something outside K12 Stack: the reply holds its address, and nothing else changes here (0694, 0695)
  if (a.kind === 'launch') return import('./outside.js').then(m => m.openDoor(a.call, a.args || {}));
  if (a.kind === 'print') return import('./paper.js').then(async m => { await m.paperScreen(a.call, a.args || {}, '<button type="button" class="ghost" id="ppback">Back</button>'); document.querySelector('#ppback')?.addEventListener('click', () => after()); }).catch(x => toast(x.message, 'bad'));
  if (!fields.length && !TAKES.includes(a.kind)) {
    if (going.has(asked_)) return Promise.resolve();
    going.add(asked_); return Promise.resolve(confirm({}, null)).catch(x => toast(x.message, 'bad')).finally(() => going.delete(asked_));
  }
  const id = 'ssf' + (++seq), options = f => (f.options || []).map(o => typeof o === 'string' ? { value: o, label: o } : o);
  const today = new Date().toLocaleDateString('en-CA', { timeZone: zone.tz });
  const input = f => { const v = f.value ?? (f.required && f.kind === 'date' ? today : ''), req = f.required && !f.when ? 'required' : '',
      said = f.label + (f.required ? '' : ' (optional)') + (f.help ? '. ' + f.help : '');
    return f.kind === 'choice' || f.kind === 'yesno' ? `<select name="${esc(f.name)}" aria-label="${esc(said)}" ${req}><option value="">${esc(f.none || (f.required ? 'Choose' : 'None'))}</option>${(f.kind === 'yesno' ? ['Yes', 'No'].map(x => ({ value: x, label: x })) : options(f)).map(o => `<option value="${esc(o.value)}" ${String(o.value) === String(v) ? 'selected' : ''}>${esc(plain(o.label))}</option>`).join('')}</select>`
      : f.kind === 'long' ? `<textarea name="${esc(f.name)}" aria-label="${esc(said)}" rows="3" ${req}>${esc(v)}</textarea>` : `<input name="${esc(f.name)}" aria-label="${esc(said)}" type="${{ date: 'date', datetime: 'datetime-local', time: 'time', number: 'text', email: 'email', url: 'url' }[f.kind] || 'text'}" ${f.kind === 'number' ? 'inputmode="decimal"' : ''} value="${esc(v)}" ${req}>`; };
  openDialog(a.title || a.label, `${a.intro ? `<p class="muted">${esc(a.intro)}</p>` : ''}${a.link ? `<p>${outLink(a.link, a.link_label || 'Open')}</p>` : ''}<form class="grid2" id="${id}">${TAKES.includes(a.kind) ? `<label class="full">${esc(a.file_label || 'File')}<input type="file" name="__file" ${a.accept ? `accept="${esc(a.accept)}"` : ''} ${a.file_optional ? '' : 'required'}></label>` : ''}${
    fields.map(f => `<label class="${f.kind === 'long' ? 'full' : ''}" data-f="${esc(f.name)}">${esc(f.label)}${f.required ? '' : ' (optional)'}${input(f)}${f.help ? `<small>${esc(f.help)}</small>` : ''}</label>`).join('')}
    <div class="full formactions"><button type="button" class="ghost" data-no>Cancel</button><button class="primary">${esc(a.submit || a.label)}</button></div></form>`, d => {
    const form = d.querySelector('#' + id), values = () => Object.fromEntries([...new FormData(form)].filter(([k]) => k !== '__file'));
    const show = () => fields.forEach(f => { if (f.when) form.querySelector(`[data-f="${CSS.escape(f.name)}"]`).hidden = !asked(f, values()); });
    form.addEventListener('change', show); show(); d.querySelector('[data-no]').addEventListener('click', closeDialog);
    form.addEventListener('submit', async e => { e.preventDefault(); const v = values(), need = missing(fields, v), b = form.querySelector('.primary');
      if (need.length) return toast('Still needed: ' + need.join(', '), 'bad');
      try { buildArgs(a, v); b.disabled = true; await confirm(v, form.elements.__file?.files?.[0] || null); } catch (x) { toast(x.message, 'bad'); b.disabled = false; } });
  });
}

function hovers(root) { root.querySelectorAll('[data-chart]').forEach(f => { const tip = f.querySelector('.sstip'); f.querySelectorAll('.hit').forEach(h => h.addEventListener('pointerenter', () => { tip.textContent = h.dataset.tip; })); }); }
