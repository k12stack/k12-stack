// Draws a Board screen from the server's answer (governance_app_screen, public_board_screen; 0301, 0362 to 0364): tiles,
// tables of records, and the steps on them. The iPhone app draws the same answers, so the two never say different things.
// A step names its function; the server checks again who may. A paper is fetched with the reader's own sign-in, checked
// against its fingerprint and opened; no link to it is made that someone else could use.
import './gov-style.js';
import { sb, esc, rpc, head, card, kpis, table, pill, bind, toast, openDialog, closeDialog, plainError, problem } from './ui.js';
import { outLink } from './parts.js';
import { stepArgs, missing, asked, doneWords, slug } from './gov-steps.js';

const KINDS = ['form', 'paper', 'upload', 'erase'];
const plain = s => String(s ?? '').replace(/ \((demo|synthetic)\)/g, '');
const TYPES = { pdf: 'application/pdf', png: 'image/png', jpg: 'image/jpeg', jpeg: 'image/jpeg' };
const hex = async buf => [...new Uint8Array(await crypto.subtle.digest('SHA-256', buf))].map(b => b.toString(16).padStart(2, '0')).join('');

/** Fetch a stored file, check it, and open it. The demo's own papers are served with the app. */
export async function openPaper(f) {
  let blob;
  if (f.path.startsWith('sample:')) { const r = await fetch('/app/samples/' + f.path.slice(7)); if (!r.ok) throw new Error('That sample paper is not here.'); blob = await r.blob(); }
  else { const { data, error } = await sb.storage.from(f.bucket).download(f.path); if (error) throw new Error(/fetch|network|timeout/i.test(error.message) ? plainError(error) : 'We couldn\'t open that file. It may have been removed. Try again in a moment, or ask the office that keeps it.'); blob = data; }
  const buf = await blob.arrayBuffer();
  if (f.sha256 && await hex(buf) !== f.sha256.toLowerCase()) throw new Error('The stored file does not match its fingerprint, so it was not opened. Tell the office that keeps it.');
  const type = TYPES[(f.path.split('.').pop() || '').toLowerCase()];
  const url = URL.createObjectURL(new Blob([buf], { type: type || 'application/octet-stream' }));
  const w = type ? window.open(url, '_blank') : null;
  if (w) w.opener = null;
  else openDialog(plain(f.title), `<p>${type ? 'The paper is ready.' : 'This kind of file opens in its own program.'}</p><p><a class="primary" href="${url}" ${type ? 'target="_blank" rel="noopener"' : `download="${esc(f.name || 'paper')}"`}>${type ? 'Open it' : 'Save it'}</a></p>`);
  setTimeout(() => URL.revokeObjectURL(url), 600000);
}

/** Put a file in the private place the server names for it, and give back its fingerprint and address. A photo is made smaller first (0873). */
export async function store(place, file) {
  if (place.kind === 'personnel') {
    if (/^image\//.test(file.type)) try { file = new File([await (await import('./photo-up.js')).smaller(file)], file.name.replace(/\.[^.]*$/, '') + '.jpg', { type: 'image/jpeg' }); } catch { /* one this browser can't draw goes as it is */ }
    if (file.size > 10485760) throw new Error('That file is over 10 MB. Save it smaller, or scan it in black and white.');
  }
  const sha = await hex(await file.arrayBuffer()), ext = (file.name.split('.').pop() || '').toLowerCase();
  const to = place.kind === 'my_grievance' ? await rpc('my_grievance_file_path', { p_district: place.district, p_id: place.ref, p_sha256: sha, p_ext: ext })
    : place.kind === 'personnel' ? await rpc('personnel_file_path', { p_person: place.ref, p_sha256: sha, p_ext: ext })
    : await rpc('board_file_path', { p_kind: place.kind, p_ref: place.ref, p_sha256: sha, p_ext: ext });
  const { error } = await sb.storage.from(to.bucket).upload(to.path, file, { contentType: file.type || 'application/octet-stream', upsert: false });
  if (error && !/exists|Duplicate/i.test(error.message)) throw new Error('The file was not stored. Try again.');
  return { p_sha256: sha, p_path: to.path };
}
/** Remove a stored file, and make sure it is gone before anyone writes down that it is. */
async function erase(f) {
  const { data, error } = await sb.storage.from(f.bucket).remove([f.path]);
  if (!error && data?.length) return;
  const { data: still } = await sb.storage.from(f.bucket).createSignedUrl(f.path, 10);
  if (error || still?.signedUrl) throw new Error('The stored file is still there, so nothing was recorded. Try again, or ask your technology office.');
}

async function run(a, values, file, again) {
  const args = stepArgs(a, values);
  if (a.kind === 'paper') { const f = await rpc(a.call, args); closeDialog(); await openPaper(f); return again(); }
  if (a.kind === 'upload') Object.assign(args, await store(a.place, file));
  if (a.kind === 'erase' && a.file && !a.file.path.startsWith('sample:')) await erase(a.file);
  const r = await rpc(a.call, args);
  closeDialog(); toast(doneWords(a, r), 'ok'); await again();
}

const input = (f, lists) => {
  const id = `name="${esc(f.name)}" ${f.required ? 'required' : ''}`, v = f.value ?? '', said = esc(plain(f.label));
  const options = (f.kind === 'yesno' ? ['Yes', 'No'] : f.list ? lists[f.list] || [] : f.options || []).map(o => typeof o === 'string' ? { value: o, label: o } : o);
  if (f.kind === 'choice' || f.kind === 'yesno') return `<select ${id} aria-label="${said}">${f.required && v && f.kind === 'choice' || f.kind === 'yesno' ? '' : `<option value="">${esc(f.none || 'Choose')}</option>`}${options.map(o => `<option value="${esc(o.value)}" ${String(o.value) === String(v) ? 'selected' : ''}>${esc(plain(o.label))}</option>`).join('')}</select>`;
  if (f.kind === 'long') return `<textarea ${id} aria-label="${said}" rows="4">${esc(v)}</textarea>`;
  return `<input ${id} aria-label="${said}" value="${esc(v)}" type="${{ date: 'date', datetime: 'datetime-local', email: 'email', url: 'url', number: 'number', time: 'time' }[f.kind] || 'text'}">`;
};

/** A step's form: what it does, its fields, and one button. */
function ask(a, lists, again) {
  const fields = a.fields || [];
  openDialog(a.title || a.label, `${a.intro ? `<p class="muted">${esc(plain(a.intro))}</p>` : ''}<form class="grid2" id="govstep">
    ${fields.map(f => `<label class="${f.kind === 'long' || fields.length === 1 ? 'full' : ''}" data-field="${esc(f.name)}">${esc(plain(f.label))}${input(f, lists)}${f.help ? `<small>${esc(f.help)}</small>` : ''}</label>`).join('')}
    ${a.kind === 'upload' ? '<label class="full">The file<input type="file" name="gov-file" required accept=".pdf,.png,.jpg,.jpeg,.docx,.xlsx,.pptx"></label>' : ''}
    ${a.confirm ? `<p class="full govnote">${esc(plain(a.confirm))}</p>` : ''}${a.disabled ? `<p class="full muted">${esc(a.disabled)}</p>` : ''}
    <div class="full formactions"><button type="button" class="ghost" data-cancel>Cancel</button><button class="primary" ${a.disabled ? 'disabled' : ''}>${esc(a.submit || a.label)}</button></div></form>`, d => {
    const form = d.querySelector('#govstep'), values = () => Object.fromEntries([...new FormData(form)].filter(([k]) => k !== 'gov-file'));
    const show = () => fields.forEach(f => { const box = form.querySelector(`[data-field="${CSS.escape(f.name)}"]`), on = asked(f, values()); if (f.when) { box.hidden = !on; box.querySelector('[name]').required = on && !!f.required; } });
    show(); form.addEventListener('change', show);
    d.querySelector('[data-cancel]').addEventListener('click', closeDialog);
    form.addEventListener('submit', async e => {
      e.preventDefault();
      const v = values(), need = missing(a, v), btn = form.querySelector('.primary');
      if (need.length) return toast('Still needed: ' + need.join(', ') + '.', 'bad');
      btn.disabled = true;
      try { await run(a, v, form['gov-file']?.files[0], again); } catch (x) { toast(x.message, 'bad'); btn.disabled = false; }
    });
  });
}

/** The screen as HTML, and the wiring for its steps. href(screen, ref) says where a record opens. */
export function draw(o, { href, again, back = '' }) {
  const steps = [], lists = o.lists || {};
  const btn = (a, about = '') => { if (!KINDS.includes(a.kind || 'form')) return '';
    steps.push(a); return `<button type="button" class="${a.style === 'primary' ? 'primary' : 'ghost'} sm" data-step="${steps.length - 1}"${about ? ` aria-label="${esc(plain(a.label))}: ${esc(plain(about))}"` : ''}>${esc(plain(a.label))}</button>`; };
  const btns = (list, about) => (list || []).map(a => btn(a, about)).join(' ');
  const more = r => { const facts = r.facts || [], lines = r.lines || [];
    const inner = `${facts.length ? `<dl class="facts">${facts.map(([k, v]) => `<div><dt>${esc(k)}</dt><dd>${esc(plain(v))}</dd></div>`).join('')}</dl>` : ''}${lines.length ? `<ul>${lines.map(l => `<li><b>${esc(plain(l.title))}</b>${l.value ? ` ${esc(l.value)}` : ''}${l.detail ? `<div class="small">${esc(plain(l.detail))}</div>` : ''}</li>`).join('')}</ul>` : ''}${r.body ? `<pre class="govpre">${esc(r.body)}</pre>` : ''}`;
    return inner ? `<details${r.body || (facts.length + lines.length) <= 3 ? ' open' : ''}><summary>Details<span class="tsr"> of ${esc(plain(r.title))}</span></summary>${inner}</details>` : ''; };
  const rows = s => { const list = s.rows || [];
    if (!list.length) return s.text != null ? '' : s.empty ? `<div class="empty">${esc(s.empty)}</div>` : '';
    return table(list, [
      { h: 'Name', html: r => `${r.open ? `<a href="${esc(href(r.open.screen || o.screen, r.open.ref))}"><b>${esc(plain(r.title))}</b></a>` : `<b>${esc(plain(r.title))}</b>`}${/^https:\/\//.test(r.link || '') ? ' ' + outLink(r.link, r.link_label || 'Open', { cls: 'small' }) : ''}${r.detail ? `<div class="small muted">${esc(plain(r.detail))}</div>` : ''}${more(r)}` },
      ...(list.some(r => r.value) ? [{ h: 'Amount', num: true, v: r => r.value || '' }] : []),
      ...(list.some(r => r.status) ? [{ h: 'Status', html: r => r.status ? pill(plain(r.status), r.tone || '') : '' }] : []),
      ...(list.some(r => (r.actions || []).length) ? [{ h: 'Steps', html: r => btns(r.actions, r.title) }] : [])], { search: list.length > 8 }); };
  const tiles = (o.tiles || []).map(t => ({ label: t.label, value: t.open ? `<a href="${esc(href(t.open.screen || o.screen, t.open.ref))}">${esc(plain(t.value))}</a>` : esc(plain(t.value)), tone: t.tone, sub: t.detail ? esc(plain(t.detail)) : '' }));
  const html = (back ? `<p class="small">${back}</p>` : '') + head(plain(o.title), o.intro ? esc(plain(o.intro)) : '', btns(o.actions)) +
    (o.note ? `<div class="govnote">${esc(plain(o.note))}</div>` : '') + (tiles.length ? kpis(tiles) : '') +
    (o.search ? `<form class="row" id="govq" role="search" style="gap:8px;margin:12px 0"><input name="q" type="search" value="${esc(o.search.q || '')}" placeholder="${esc(o.search.prompt)}" aria-label="${esc(o.search.prompt)}" style="flex:1"><button>Search</button>${o.search.q ? '<button type="button" id="govqx">Clear</button>' : ''}</form>` : '') +
    (o.sections || []).map(s => card(plain(s.title), `${s.text ? `<pre class="govpre">${esc(s.text)}</pre>` : ''}${rows(s)}${s.footer ? `<p class="small muted">${esc(plain(s.footer))}</p>` : ''}`, btns(s.actions))).join('') +
    (!(o.sections || []).length && o.empty ? `<div class="empty">${esc(o.empty)}</div>` : '');
  const wire = root => {
    bind('[data-step]', 'click', async (e, b) => { const a = steps[+b.dataset.step];
      if ((a.fields || []).length || a.confirm || a.kind === 'upload' || a.disabled) return ask(a, lists, again);
      b.disabled = true; try { await run(a, {}, null, again); } catch (x) { toast(x.message, 'bad'); } if (b.isConnected) b.disabled = false; }, root);
  };
  return { html, wire };
}

const param = k => new URLSearchParams(location.hash.split('?')[1] || '').get(k);
export const withParams = (base, p) => { const s = new URLSearchParams(Object.entries(p).filter(([, v]) => v)).toString().replace(/%3A/gi, ':'); return base + (s ? '?' + s : ''); };
export function wireSearch(root, base, ref) {
  const f = root.querySelector('#govq');
  f?.addEventListener('submit', e => { e.preventDefault(); location.hash = withParams(base, { r: ref, q: f.q.value.trim() }); });
  root.querySelector('#govqx')?.addEventListener('click', () => { location.hash = withParams(base, { r: ref }); });
}

/** One of the staff screens, on the stack's menu it belongs to. */
export function staffScreen(screen, home = `#/governance/${slug(screen)}`) {
  const href = (s, ref) => withParams(s === screen ? home : `#/governance/${slug(s)}`, { r: ref });
  return async function page() {
    const main = document.querySelector('#main'), ref = param('r');
    let o; try { o = await rpc('governance_app_screen', { p_screen: screen, p_ref: ref, p_q: param('q') }); }
    catch (e) { main.innerHTML = head(screen) + problem(e) + (ref ? `<p><a href="${home}">Back to ${esc(screen.toLowerCase())}</a></p>` : ''); return; }
    const v = draw(o, { href, again: page, back: ref ? `<a href="${home}">${esc(screen)}</a>` : '' });
    main.innerHTML = v.html; v.wire(main); wireSearch(main, home, ref);
  };
}
