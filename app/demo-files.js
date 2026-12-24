// The demo and practice districts take our made-up files only (0548). Loaded for a visitor (a temporary demo sign-in), never
// for a district. A file of theirs is stopped on this device, before any screen reads it, and one of ours is offered instead.
// The server refuses the same files, whatever a browser sends. An input marked data-local is read here and never sent.
import { esc, sel, always } from './ui.js';

export const NOT_YOURS = 'The demo takes our made-up files only, so nobody\'s real records end up here. Your file stayed on your device.';
const hash = async f => [...new Uint8Array(await crypto.subtle.digest('SHA-256', await f.arrayBuffer()))].map(b => b.toString(16).padStart(2, '0')).join('');
let list; const ours = () => list ||= always(() => sel('made_up_files', 'sha256,file')).catch(() => { list = null; return []; });
const inPath = p => /([0-9a-f]{64})\.[a-z0-9]+$/.exec(p || '')?.[1];
const sample = async sha => (await ours()).find(x => x.sha256 === sha)?.file;
const TYPE = { pdf: 'application/pdf', png: 'image/png', jpg: 'image/jpeg' };

/** The papers of ours an input would take, by its own accept list. */
export function fits(files, accept) {
  const want = String(accept || '').toLowerCase().split(',').map(s => s.trim()).filter(Boolean);
  return [...files].sort((a, b) => b.startsWith('sample-') - a.startsWith('sample-') || a.localeCompare(b)).filter(f => { const e = f.split('.').pop(), t = TYPE[e] || ''; return !want.length || want.some(w => w === '.' + e || w === t || (w === '.jpeg' && e === 'jpg') || (w.endsWith('/*') && t.startsWith(w.slice(0, -1)))); });
}
export const called = f => { const [n, e] = f.split('.'); const w = n.replace(/^sample-/, '').replace(/^pir-/, 'records request ').replace(/-/g, ' ').replace(/^([ace]) (\d+)( \d)?$/, (_, a, b, c) => `drawing ${a.toUpperCase()}-${b}${c ? ', sheet' + c : ''}`); return `${w[0].toUpperCase()}${w.slice(1)} (${{ pdf: 'PDF', png: 'photo', jpg: 'photo', docx: 'Word', xlsx: 'Excel' }[e] || e})`; };

async function put(input, name) {
  const r = await fetch('/app/samples/' + name); if (!r.ok) throw new Error('That file is not here.');
  const t = new DataTransfer(); t.items.add(new File([await r.blob()], name, { type: TYPE[name.split('.').pop()] || '' }));
  input.files = t.files; hand(input);
}
const passed = new WeakSet();
const hand = input => { passed.add(input); input.dispatchEvent(new Event('change', { bubbles: true })); };

async function offer(input) {
  const files = fits((await ours()).map(x => x.file), input?.accept);
  let d = document.getElementById('ownfile'); if (!d) { d = document.createElement('dialog'); d.id = 'ownfile'; d.setAttribute('aria-labelledby', 'ownfilet'); document.body.append(d); }
  d.innerHTML = `<div class="dlghead"><h2 id="ownfilet">Use a made-up file here</h2></div><div class="dlgbody"><p>${esc(NOT_YOURS)}</p>
    ${files.length && input ? `<form class="row"><label>Our files<select name="f">${files.map(f => `<option value="${esc(f)}">${esc(called(f))}</option>`).join('')}</select></label><button class="primary">Use this one</button></form>` : ''}
    <p class="small">To check a list of your own, <a href="/#/setup">set up a practice district</a>. It reads the file on your device and never sends what is in its rows.</p>
    <p class="formactions"><button type="button" class="ghost" data-x>Close</button></p></div>`;
  d.querySelector('[data-x]').onclick = () => d.close();
  d.querySelector('a').onclick = () => { d.close(); document.getElementById('dlg')?.close?.(); };
  d.querySelector('form')?.addEventListener('submit', async e => { e.preventDefault(); const f = new FormData(e.target).get('f'); d.close(); try { await put(input, f); } catch (err) { d.querySelector('p').textContent = err.message; d.showModal(); } });
  if (!d.open) d.showModal();
}

/** Stops a visitor's own file wherever one is picked or dropped, and keeps files out of the store. on(): is this a visitor? */
export function guard(sb, on) {
  document.addEventListener('change', e => {
    const input = e.target;
    if (!on() || input?.type !== 'file' || !input.files?.length || 'local' in input.dataset) return;
    if (passed.delete(input)) return;
    e.stopImmediatePropagation();
    const files = [...input.files], back = new DataTransfer(); files.forEach(f => back.items.add(f));
    input.value = '';   // a form sent meanwhile holds nothing
    Promise.all(files.map(async f => sample(await hash(f)))).then(ok => { if (ok.every(Boolean)) { input.files = back.files; hand(input); } else offer(input); }).catch(() => offer(input));
  }, true);
  document.addEventListener('drop', e => {
    if (!on() || !e.dataTransfer?.files?.length) return;
    const input = e.target.closest?.('label')?.querySelector('input[type=file]');
    if (input && 'local' in input.dataset) return;
    e.preventDefault(); e.stopImmediatePropagation(); offer(input);
  }, true);

  // Nothing is stored for a visitor. One of our papers counts as stored, and is read from the website. A copy made here of one
  // of ours (a page with words blacked out) lasts as long as this tab.
  const made = new Map(), get = Object.getOwnPropertyDescriptor(Object.getPrototypeOf(sb), 'storage')?.get, store = () => get ? get.call(sb) : real, real = get ? null : sb.storage;
  const read = async path => { if (made.has(path)) return made.get(path); const f = await sample(inPath(path)); if (!f) return null; const r = await fetch('/app/samples/' + f); return r.ok ? r.blob() : null; };
  Object.defineProperty(sb, 'storage', { configurable: true, get: () => { const s = store(); return !on() ? s : { from: b => { const at = s.from(b); return {
    upload: async (path, body, o = {}) => { if (o.madeHere) { made.set(path, body); return { data: { path }, error: null }; }
      const f = body?.arrayBuffer && await sample(await hash(body)); return f && inPath(path) ? { data: { path }, error: null } : { data: null, error: { message: NOT_YOURS, code: 'P0001' } }; },
    download: async path => { const x = await read(path); return x ? { data: x, error: null } : at.download(path); },
    createSignedUrl: async (path, secs, o) => { const x = await read(path); return x ? { data: { signedUrl: made.has(path) ? URL.createObjectURL(x) : new URL('/app/samples/' + await sample(inPath(path)), location.href).href }, error: null } : at.createSignedUrl(path, secs, o); },
    remove: p => at.remove(p) }; } }; } });
}
