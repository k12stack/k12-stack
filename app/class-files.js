// Files of a class: what a teacher hands out and what a student turns in (0400). A file is hashed here, put where the
// server says, and recorded once. The storage rules check the person again on every read and write.
import './class-style.js';
import { sb, esc, rpc, plainError, toast } from './ui.js';

export const TAKES = 'image/*,.pdf,.docx,.xlsx,.pptx,.doc,.xls,.ppt,.txt,.csv,.rtf,.odt,.ods,.odp,.mp3,.m4a,.wav,.mp4,.mov,.webm';
export const size = n => n >= 1048576 ? `${(n / 1048576).toFixed(1)} MB` : `${Math.max(1, Math.round(n / 1024))} KB`;
const ICON = { pdf: 'PDF', jpg: 'Photo', png: 'Photo', webp: 'Photo', heic: 'Photo', gif: 'Photo', docx: 'Word', doc: 'Word', xlsx: 'Excel', xls: 'Excel', pptx: 'Slides', ppt: 'Slides',
  mp3: 'Sound', m4a: 'Sound', wav: 'Sound', mp4: 'Video', mov: 'Video', webm: 'Video', txt: 'Text', csv: 'Table' };
export const isPicture = f => ['jpg', 'png', 'webp', 'gif'].includes(f.ext);

/** Store one file. where: { assignment } for a student's work, { class } for a file of the class. Answers the file. */
export async function storeFile(file, where) {
  const sha = [...new Uint8Array(await crypto.subtle.digest('SHA-256', await file.arrayBuffer()))].map(b => b.toString(16).padStart(2, '0')).join('');
  const at = await rpc('learning_file_path', { p_name: file.name, p_sha256: sha, p_bytes: file.size, p_assignment: where.assignment || null, p_class: where.class || null });
  const { error } = await sb.storage.from('learning-files').upload(at.path, file, { contentType: file.type || 'application/octet-stream', upsert: false });
  if (error && !/exists|Duplicate/i.test(error.message)) throw new Error(plainError(error));   // the same file twice is the same file
  return (await rpc('add_learning_file', { p_path: at.path, p_name: file.name, p_bytes: file.size })).file;
}

/** An address for one file that works for ten minutes, for the person signed in. */
export async function fileAddress(f, save = false) {
  if (f.url) return f.url;
  const { data, error } = await sb.storage.from('learning-files').createSignedUrl(f.path, 600, save ? { download: f.name } : undefined);
  if (error) throw new Error(plainError(error));
  return data.signedUrl;
}

// What the teacher wrote about a picture, a recording or a page (0682): read by everyone, and by a screen reader right after the file's name
const says = f => !f.words ? '' : f.words.length > 200 ? `<details class="fwords"><summary>What it says</summary><p data-own>${esc(f.words)}</p></details>` : `<p class="fwords small" data-own>${esc(f.words)}</p>`;
export const fileList = (files, { remove = false } = {}) => (files || []).length ? `<ul class="cfiles">${files.map(f => `<li><button type="button" class="linkbtn" data-file="${esc(f.id)}">${esc(f.name)}</button>
  <span class="small muted">${ICON[f.ext] || esc(f.ext || '')} · ${size(f.bytes)}</span>${remove ? ` <button type="button" class="linkbtn small" data-nofile="${esc(f.id)}" aria-label="Remove ${esc(f.name)}">Remove</button>` : ''}${says(f)}</li>`).join('')}</ul>` : '';
export const linkList = (links, { remove = false } = {}) => (links || []).length ? `<ul class="cfiles">${links.map((l, i) => `<li><a href="${esc(l.url)}" target="_blank" rel="noopener noreferrer">${esc(l.label || l.url)}</a>
  <span class="small muted">${l.captions ? 'Video, with captions' : 'Link'}</span>${l.play && !remove ? ` <button type="button" class="ghost sm" data-play="${esc(l.play)}" aria-label="Play here: ${esc(l.label || l.url)}">Play here</button><span class="small muted">It plays from ${esc(l.from || 'another site')}.</span>` : ''}${remove ? ` <button type="button" class="linkbtn small" data-nolink="${i}" aria-label="Remove ${esc(l.label || l.url)}">Remove</button>` : ''}</li>`).join('')}</ul>` : '';

// A video from a service the district switched on (0695). Nothing is asked of that service until someone presses Play.
const PLAYERS = /^https:\/\/(www\.youtube-nocookie\.com\/embed\/|player\.vimeo\.com\/video\/)[\w-]+(\?dnt=1)?$/;
if (typeof document !== 'undefined') document.addEventListener('click', e => { const b = e.target.closest?.('[data-play]'); if (!b || !PLAYERS.test(b.dataset.play)) return;
  const f = document.createElement('iframe'); f.className = 'cvideo'; f.src = b.dataset.play; f.title = b.getAttribute('aria-label').replace(/^[^:]*: /, ''); f.allow = 'fullscreen; encrypted-media; picture-in-picture'; f.allowFullscreen = true; f.referrerPolicy = 'strict-origin-when-cross-origin'; b.closest('li').append(f); b.remove(); f.focus(); });

/** Open a file in a new tab. The tab opens first, because a browser only allows one on the click itself. */
export async function openFile(f) {
  const tab = window.open('about:blank', '_blank');
  try { const u = await fileAddress(f, !(isPicture(f) || f.ext === 'pdf' || f.ext === 'txt')); if (tab) { tab.opener = null; tab.location = u; } else location.href = u; }
  catch (e) { tab?.close(); toast(e.message, 'bad'); }
}
export const bindFiles = (root, files) => root.querySelectorAll('[data-file]').forEach(b => b.addEventListener('click', e => { e.preventDefault(); const f = files.find(x => x.id === b.dataset.file); if (f) openFile(f); }));

/** Files and links being gathered: a picker, a camera on a phone, and a box for a link. Draws itself inside `box` and
 *  keeps { files, links }. onChange runs after each change. */
export function gather(box, start, where, { links = true, onChange = () => {}, note = '' } = {}) {
  const got = { files: [...(start.files || [])], links: [...(start.links || [])], busy: 0 };
  const changed = () => { onChange(got); box.dispatchEvent(new CustomEvent('gathered', { bubbles: true })); };   // easy-check.js listens
  const draw = () => {
    box.innerHTML = `${fileList(got.files, { remove: true })}${linkList(got.links, { remove: true })}
      <div class="gatherbar"><label class="btn ghost filebtn">Add files or photos<input type="file" multiple accept="${TAKES}"></label>
      ${links ? '<button type="button" class="ghost" data-addlink>Add a link</button>' : ''}<span class="small muted" role="status">${got.busy ? 'Uploading…' : note}</span></div>
      <div class="linkadd" hidden><label>Link address<input type="url" placeholder="https://"></label><label>What to call it<input type="text"></label><button type="button" class="ghost" data-linkgo>Add</button></div>`;
    bindFiles(box, got.files);
    box.querySelector('input[type=file]').addEventListener('change', async e => {
      const picked = [...e.target.files]; got.busy++; draw();
      for (const f of picked) { try { const x = await storeFile(f, where); if (!got.files.some(y => y.id === x.id)) got.files.push(x); } catch (err) { toast(`${f.name}: ${err.message}`, 'bad'); } }
      got.busy--; draw(); changed();
    });
    box.querySelectorAll('[data-nofile]').forEach(b => b.addEventListener('click', () => { got.files = got.files.filter(f => f.id !== b.dataset.nofile); draw(); changed(); }));
    box.querySelectorAll('[data-nolink]').forEach(b => b.addEventListener('click', () => { got.links.splice(+b.dataset.nolink, 1); draw(); changed(); }));
    const add = box.querySelector('.linkadd');
    box.querySelector('[data-addlink]')?.addEventListener('click', () => { add.hidden = !add.hidden; if (!add.hidden) add.querySelector('input').focus(); });
    const go = () => { const [u, t] = add.querySelectorAll('input'), url = u.value.trim();
      if (!/^https:\/\/[a-z0-9.-]+\.[a-z0-9-]+(:\d+)?([/?#]\S*)?$/i.test(url)) return toast('A link starts with https:// and has no spaces.', 'bad');
      got.links.push({ url, label: t.value.trim() || url.replace(/^https:\/\//, '').slice(0, 60) }); draw(); changed(); };
    box.querySelector('[data-linkgo]')?.addEventListener('click', go);
    add?.querySelectorAll('input').forEach(i => i.addEventListener('keydown', e => { if (e.key === 'Enter') { e.preventDefault(); go(); } }));
  };
  draw();
  return got;
}

/** Draw a photo or a PDF inside `box`, one frame for each page, and call each(frame, page) when a page is ready. Anything
 *  else gets a button that opens it. */
export async function showPages(box, f, each = () => {}) {
  box.innerHTML = '<p class="small muted">Opening…</p>';
  try {
    const u = await fileAddress(f);
    if (isPicture(f)) {
      box.innerHTML = `<div class="pageframe" data-page="1"><img alt="${f.decorative ? '' : esc(f.words || f.name)}" src="${esc(u)}"></div>`;
      const img = box.querySelector('img'); await new Promise(done => { img.onload = img.onerror = done; if (img.complete) done(); });
      return each(box.firstElementChild, 1);
    }
    if (f.ext !== 'pdf') { box.innerHTML = `<p>${esc(f.name)} opens in its own app.</p><button type="button" class="ghost" data-own>Open ${esc(f.name)}</button>`; return box.querySelector('[data-own]').addEventListener('click', () => openFile(f)); }
    const { openPdf } = await import('./sigkit.js'), got = await fetch(u);
    if (!got.ok) throw new Error('It could not be opened.');
    const pdf = await openPdf(await got.arrayBuffer());
    box.innerHTML = '';
    for (let n = 1; n <= Math.min(pdf.numPages, 40); n++) {
      const page = await pdf.getPage(n), at = page.getViewport({ scale: 1 }), view = page.getViewport({ scale: Math.min(2, 1400 / at.width) });
      const frame = document.createElement('div'); frame.className = 'pageframe'; frame.dataset.page = n;
      const c = document.createElement('canvas'); c.width = view.width; c.height = view.height; c.setAttribute('role', 'img'); c.setAttribute('aria-label', `${f.name}, page ${n}`);
      frame.append(c); box.append(frame); each(frame, n);
      await page.render({ canvasContext: c.getContext('2d'), viewport: view }).promise;
    }
    if (pdf.numPages > 40) box.insertAdjacentHTML('beforeend', `<p class="small muted">The first 40 of ${pdf.numPages} pages.</p>`);
  } catch (e) { box.innerHTML = `<p class="small">This file can't be shown here. ${esc(e.message)}</p><button type="button" class="ghost" data-own>Open ${esc(f.name)}</button>`; box.querySelector('[data-own]').addEventListener('click', () => openFile(f)); }
}
