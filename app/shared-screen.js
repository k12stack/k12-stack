// Screens the server describes once (0450, shared_screen): the website draws them here and the phone draws the same
// answer (GovernanceScreenView), so neither can have something the other lacks. A screen is a few tiles, a chart, sections
// of records and the steps the signed-in person may take. The server decides who sees what and checks every step again.
import { sb, main, esc, rpc, toast, pill, table, kpis, head, card, openDialog, closeDialog, bind, fileDocument } from './ui.js';
import { asked, missing, buildArgs, fill } from './screen-forms.js';

if (typeof document !== 'undefined' && document.head && !document.querySelector('link[data-shared]')) {
  const l = document.createElement('link'); l.rel = 'stylesheet'; l.href = '/app/shared-screen.css'; l.dataset.shared = '1';
  await new Promise(done => { l.onload = l.onerror = done; setTimeout(done, 2000); document.head.appendChild(l); });
}
const slug = s => s.toLowerCase().replace(/[^a-z0-9]+/g, '-');
const plain = s => String(s ?? '').replace(/ \((demo|synthetic)\)/g, '');
const query = () => new URLSearchParams(location.hash.split('?')[1] || '');
const more = r => (r.files?.length || r.facts?.length || r.lines?.length || r.body || r.actions?.length || r.link || r.markup);
let seq = 0;

/** A stored file's bytes: a sample drawing ships with the website; every other file is read as the signed-in person. */
export async function getFile(path) {
  if (/^sample\/[a-z0-9-]+\.pdf$/.test(path)) { const r = await fetch('/app/samples/' + path.slice(7)); if (!r.ok) throw new Error('It is not here.'); return r.blob(); }
  const { data, error } = await sb.storage.from('district-documents').download(path);
  if (error || !data) throw new Error('It is not available to you, or it is no longer there.');
  return data;
}
async function openFile(f) {
  const tab = window.open('', '_blank'); if (tab) tab.opener = null;
  try { const url = URL.createObjectURL(await getFile(f.path)); if (tab) tab.location = url; else location.assign(url); setTimeout(() => URL.revokeObjectURL(url), 60000); } catch (e) { tab?.close(); toast(e.message, 'bad'); }
}
const fileAsStaff = async (file, a, args) => { const d = await fileDocument(file, { title: file.name, kind: a.document_kind || 'project_file' }); return { ...args, [a.document_arg || 'p_document']: d.id }; };

/** A page for a stack's menu: export default { Forecast: sharedPage('business_office', 'Forecast') } */
export const sharedPage = (stack, screen, extras = {}) => async () => {
  const q = query(), redraw = () => sharedPage(stack, screen, extras)();
  const j = await rpc('shared_screen', { p_stack: stack, p_screen: screen, p_ref: q.get('ref'), p_q: q.get('q'), p_web: true });
  const go = (k, v) => { const p = query(); v ? p.set(k, v) : p.delete(k); if (k === 'ref') p.delete('q'); location.hash = `#/${stack}/${slug(screen)}${[...p].length ? '?' + p : ''}`; };
  drawScreen(main(), j, { redraw, go, extras, title: screen, href: o => `#/${stack}/${slug(o.screen || screen)}${o.ref ? `?ref=${encodeURIComponent(o.ref)}` : ''}` });
};

/** Draws a described screen into `root`: a stack's page, or the contractor's page of a district's portal (portal-contractor.js). */
export function drawScreen(root, j, { redraw, go = () => {}, href, extras = {}, title = '', heading, attach = fileAsStaff }) {
  const acts = [], button = (a, small = true) => { acts.push(a); return `<button type="button" class="${a.style === 'primary' ? 'primary' : 'ghost'}${small ? ' sm' : ''}${a.style === 'destructive' ? ' danger' : ''}" data-act="${acts.length - 1}" ${a.disabled ? `disabled title="${esc(a.disabled)}"` : ''}>${esc(a.label)}</button>`; };
  const rows = [];
  const section = s => {
    const list = s.rows || [], shown = s.table && !list.some(r => r.actions?.length || r.lines?.length || r.open);
    const body = shown ? table(s.table.rows, s.table.cols.map((h, i) => ({ h: h || ' ', num: i > 0 && s.table.rows.some(r => /^-?\$?[\d,.]+/.test(r[i] || '')), v: r => plain(r[i]) })), { empty: s.empty || 'Nothing here.', search: s.table.rows.length > 14 })
      : list.length ? table(list, [
          { h: 'What', html: r => { rows.push(r); const t = esc(plain(r.title)); return (more(r) ? `<button type="button" class="ssrow" data-row="${rows.length - 1}">${t}</button>` : r.open ? `<a href="${href(r.open)}"><b>${t}</b></a>` : `<b>${t}</b>`) + (r.detail ? `<div class="small muted">${esc(plain(r.detail))}</div>` : ''); } },
          ...(list.some(r => r.value) ? [{ h: 'Figure', num: true, v: r => r.value ?? '' }] : []), ...(list.some(r => r.status) ? [{ h: 'Status', html: r => r.status ? pill(r.status, r.tone || '') : '' }] : []),
          ...(list.some(r => r.actions?.length || r.open) ? [{ h: '', html: r => (r.actions || []).slice(0, 2).map(a => button(a)).join(' ') + (r.open && more(r) ? ` <a href="${href(r.open)}">Open</a>` : '') }] : [])], { empty: s.empty || 'Nothing here.' })
        : s.text ? '' : `<div class="empty">${esc(s.empty || 'Nothing here.')}</div>`;
    return card(plain(s.title), (s.text ? `<p class="pad">${esc(s.text)}</p>` : '') + body + (s.footer ? `<p class="ssfoot">${esc(s.footer)}</p>` : '') + (s.actions?.length ? `<div class="ssacts">${s.actions.map(a => button(a)).join('')}</div>` : ''));
  };
  const top = (j.actions || []).map(a => button(a, false)).join(' ');
  root.innerHTML = (heading ? heading(j, top) : head(plain(j.title || title), esc(plain(j.intro || '')), top)) + (j.note ? `<div class="notice">${esc(j.note)}</div>` : '') +
    (j.pick?.options?.length || j.search ? `<div class="ssbar">${j.pick?.options?.length ? `<label>${esc(j.pick.label)}<select data-pick>${j.pick.none ? `<option value="">${esc(j.pick.none)}</option>` : ''}${j.pick.options.map(o => `<option value="${esc(o.value)}" ${o.value === (j.ref || j.pick.ref) ? 'selected' : ''}>${esc(plain(o.label))}</option>`).join('')}</select></label>` : ''}${
      j.search ? `<label>${esc(j.search.prompt)}<input type="search" data-search value="${esc(j.search.q || '')}"></label>` : ''}</div>` : '') +
    (j.tiles?.length ? kpis(j.tiles.map(t => ({ label: t.label, value: t.open ? `<a href="${href(t.open)}">${esc(t.value)}</a>` : esc(t.value), sub: t.detail ? esc(plain(t.detail)) : '', tone: t.tone }))) : '') +
    (extras.before ? extras.before(j) : '') + (j.drawing ? '<div class="card dw" data-drawing></div>' : '') + (j.chart ? card('', chart(j.chart)) : '') + (j.empty && !j.sections?.length ? `<div class="empty">${esc(j.empty)}</div>` : '') + (j.sections || []).map(section).join('') + (extras.after ? extras.after(j) : '');
  const wire = root => { bind('[data-act]', 'click', (e, b) => step(acts[+b.dataset.act], redraw, attach), root); bind('[data-file]', 'click', (e, b) => openFile(files[+b.dataset.file]), root); bind('[data-row]', 'click', (e, b) => record(rows[+b.dataset.row]), root); };
  const files = [], record = r => openDialog(plain(r.title), `${r.detail ? `<p>${esc(plain(r.detail))}</p>` : ''}${r.status ? `<p>${pill(r.status, r.tone || '')}</p>` : ''}${
    r.facts?.length || r.value ? `<dl class="facts">${[...(r.value ? [['Figure', r.value]] : []), ...(r.facts || [])].map(([k, v]) => `<div><dt>${esc(k)}</dt><dd>${esc(plain(v))}</dd></div>`).join('')}</dl>` : ''}${
    r.lines?.length ? table(r.lines, [{ h: ' ', html: l => `${esc(plain(l.title))}${l.detail ? `<div class="small muted">${esc(plain(l.detail))}</div>` : ''}` }, { h: ' ', num: true, v: l => l.value || '' }], { search: false }) : ''}${r.body ? `<div class="ssbody pad">${esc(r.body)}</div>` : ''}${
    r.files?.length ? `<div class="ssacts">${r.files.map(f => { files.push(f); return `<button type="button" class="ghost sm" data-file="${files.length - 1}">${esc(plain(f.title))}</button>`; }).join('')}</div>` : ''}${
    r.link ? `<p><a href="${esc(r.link)}" target="_blank" rel="noopener">${esc(r.link_label || 'Open')}</a></p>` : ''}<div class="ssacts">${(r.actions || []).map(a => button(a)).join('')}</div>`, wire);
  wire(root); hovers(root);
  if (j.drawing) import('./shared-drawing.js').then(m => m.drawDrawing(root.querySelector('[data-drawing]'), j.drawing, { getFile, step: a => step(a, redraw, attach) }));
  bind('[data-pick]', 'change', (e, s) => go('ref', s.value), root); bind('[data-search]', 'change', (e, s) => go('q', s.value.trim()), root);
  if (extras.wire) extras.wire(j, { redraw, step: a => step(a, redraw, attach), record, go });
}

// ---------- a step: its form, a last question when it matters, then the server's own answer ----------
async function run(a, values, file, after, attach) {
  let args = buildArgs(a, values);
  if (a.kind === 'attach' && file) args = await attach(file, a, args);
  const r = await rpc(a.call, args); closeDialog(); toast(fill(a.done, r, values, a.fields) || 'Done.', 'ok'); await after(); return r;
}
export function step(a, after, attach = fileAsStaff) {
  const fields = a.fields || [], confirm = (values, file) => a.confirm
    ? openDialog(a.title || a.label, `<p class="pad">${esc(fill(a.confirm, {}, values, fields))}</p><div class="formactions"><button type="button" class="ghost" data-no>Not now</button> <button type="button" class="primary" data-yes>${esc(a.submit || a.label)}</button></div>`, d => {
        d.querySelector('[data-no]').addEventListener('click', closeDialog);
        d.querySelector('[data-yes]').addEventListener('click', e => { e.target.disabled = true; run(a, values, file, after, attach).catch(x => { toast(x.message, 'bad'); e.target.disabled = false; }); }); })
    : run(a, values, file, after, attach);
  if (!fields.length && a.kind !== 'attach') return Promise.resolve(confirm({}, null)).catch(x => toast(x.message, 'bad'));
  const id = 'ssf' + (++seq), options = f => (f.options || []).map(o => typeof o === 'string' ? { value: o, label: o } : o);
  const today = new Date().toLocaleDateString('en-CA');
  const input = f => { const v = f.value ?? (f.required && f.kind === 'date' ? today : ''), req = f.required && !f.when ? 'required' : '';
    return f.kind === 'choice' || f.kind === 'yesno' ? `<select name="${esc(f.name)}" ${req}><option value="">${esc(f.none || (f.required ? 'Choose' : 'None'))}</option>${(f.kind === 'yesno' ? ['Yes', 'No'].map(x => ({ value: x, label: x })) : options(f)).map(o => `<option value="${esc(o.value)}" ${String(o.value) === String(v) ? 'selected' : ''}>${esc(plain(o.label))}</option>`).join('')}</select>`
      : f.kind === 'long' ? `<textarea name="${esc(f.name)}" rows="3" ${req}>${esc(v)}</textarea>` : `<input name="${esc(f.name)}" type="${{ date: 'date', datetime: 'datetime-local', time: 'time', number: 'text', email: 'email', url: 'url' }[f.kind] || 'text'}" ${f.kind === 'number' ? 'inputmode="decimal"' : ''} value="${esc(v)}" ${req}>`; };
  openDialog(a.title || a.label, `${a.intro ? `<p class="muted">${esc(a.intro)}</p>` : ''}<form class="grid2" id="${id}">${a.kind === 'attach' ? `<label class="full">${esc(a.file_label || 'File')}<input type="file" name="__file" ${a.accept ? `accept="${esc(a.accept)}"` : ''} ${a.file_optional ? '' : 'required'}></label>` : ''}${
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

// ---------- a chart: lines over time, or bars side by side. The table under it carries every figure ----------
const short = (n, unit) => { const a = Math.abs(n), s = n < 0 ? '-' : '', m = unit === 'money' ? '$' : ''; const t = (x, u) => `${s}${m}${+x.toFixed(x < 10 ? 1 : 0)}${u}`;
  return a >= 1e9 ? t(a / 1e9, 'B') : a >= 1e6 ? t(a / 1e6, 'M') : a >= 1e4 ? t(a / 1e3, 'K') : `${s}${m}${Math.round(a).toLocaleString('en-US')}`; };
export function chart(c) {
  const W = 860, H = 260, L = 58, R = 12, T = 10, B = 28, all = c.series.flatMap(s => s.values).filter(v => v != null).map(Number);
  if (!all.length) return '';
  let lo = Math.min(...all), hi = Math.max(...all); const bars = c.kind === 'bar';
  if (bars || lo > 0 && lo < hi * .4) lo = Math.min(0, lo); else if (lo > 0) lo -= (hi - lo || hi) * .25;
  const raw = (hi - lo || 1) / 4, mag = 10 ** Math.floor(Math.log10(raw)), tick = [1, 2, 2.5, 5, 10].map(x => x * mag).find(x => x >= raw);
  lo = Math.floor(lo / tick) * tick; hi = Math.ceil(hi / tick) * tick; if (hi === lo) hi = lo + tick;
  const n = c.x.length, w = (W - L - R) / n, x = i => L + w * (i + .5), y = v => T + (H - T - B) * (1 - (v - lo) / (hi - lo));
  const ticks = []; for (let v = lo; v <= hi + tick / 2; v += tick) ticks.push(v);
  const k = (s, i) => s.quiet ? 'q' : c.series.filter(z => !z.quiet).indexOf(s) % 4, solid = c.series.filter(s => !s.quiet);
  const marks = bars ? c.series.map((s, i) => { const bw = Math.min(26, (w - 10) / c.series.length - 2); return s.values.map((v, j) => v == null ? '' : `<rect class="f${k(s)}" x="${x(j) - (bw + 2) * c.series.length / 2 + i * (bw + 2)}" y="${Math.min(y(v), y(0))}" width="${bw}" height="${Math.max(1, Math.abs(y(v) - y(0)))}" rx="2"/>`).join(''); }).join('')
    : c.series.map(s => { let d = '', up = true; s.values.forEach((v, i) => { if (v == null) { up = true; return; } d += `${up ? 'M' : 'L'}${x(i).toFixed(1)} ${y(v).toFixed(1)}`; up = false; }); const last = s.values.map((v, i) => [v, i]).filter(z => z[0] != null).pop();
        return `<path class="s s${k(s)} ${s.quiet ? 'quiet' : ''}" d="${d}"/>${last && !s.quiet ? `<circle class="f${k(s)}" cx="${x(last[1])}" cy="${y(last[0])}" r="4"/>` : ''}`; }).join('');
  const every = Math.ceil(n / 12), say = i => `${c.x[i]}: ` + c.series.filter(s => s.values[i] != null).map(s => `${s.name} ${short(+s.values[i], c.unit)}`).join(', ');
  return `<figure class="sschart" data-chart><figcaption>${esc(c.title)}</figcaption>${c.series.length > 1 ? `<ul class="sskey">${c.series.map(s => `<li><i class="k${k(s)}"></i>${esc(s.name)}</li>`).join('')}</ul>` : ''}
    <svg viewBox="0 0 ${W} ${H}" role="img" aria-label="${esc(`${c.title}. ${say(0)}. ${say(n - 1)}.`)}">${ticks.map(v => `<line class="${Math.abs(v) < tick / 1e6 && lo < 0 ? 'zero' : 'grid'}" x1="${L}" x2="${W - R}" y1="${y(v)}" y2="${y(v)}"/><text x="${L - 8}" y="${y(v) + 4}" text-anchor="end">${esc(short(v, c.unit))}</text>`).join('')}
      ${c.x.map((t, i) => `<rect class="hit" x="${L + w * i}" y="${T}" width="${w}" height="${H - T - B}" data-tip="${esc(say(i))}"/>${i % every ? '' : `<text x="${x(i)}" y="${H - 8}" text-anchor="middle">${esc(bars && t.length > 14 ? t.slice(0, 13) + '…' : t)}</text>`}`).join('')}
      <g pointer-events="none">${marks}</g></svg><p class="sstip" aria-live="polite">${esc(say(n - 1))}</p></figure>`;
}
function hovers(root) { root.querySelectorAll('[data-chart]').forEach(f => { const tip = f.querySelector('.sstip'); f.querySelectorAll('.hit').forEach(h => h.addEventListener('pointerenter', () => { tip.textContent = h.dataset.tip; })); }); }
