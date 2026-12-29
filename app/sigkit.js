// Core › Signatures, the parts both screens use: drawing a PDF's pages (pdf.js, served from app/vendor), the fields on
// top of them, and adopting a typed or drawn signature. The staff screen (pages/signatures.js) and the signing page
// (sign.js) import this; neither loads pdf.js until a document is opened.
import { esc, openDialog, closeDialog } from './ui.js';
import './sig-style.js';

export const KINDS = ['Signature', 'Initials', 'Date signed', 'Name', 'Text', 'Checkbox'];
// Default sizes in PDF points (1/72 inch), turned into fractions of the page when a field is dropped.
export const SIZE = { Signature: [170, 40], Initials: [56, 32], 'Date signed': [100, 20], Name: [150, 20], Text: [150, 20], Checkbox: [14, 14] };
export const COLORS = ['#0066cc', '#b4469c', '#007a70', '#c26a00', '#6b4fd8', '#c42b1c', '#2f7d32', '#8a5a00'];

let pdfjs = null;
async function lib() {
  if (!pdfjs) {
    pdfjs = await import('/app/vendor/pdfjs-4.10.38.min.mjs');
    pdfjs.GlobalWorkerOptions.workerSrc = '/app/vendor/pdfjs-4.10.38.worker.min.mjs';
  }
  return pdfjs;
}

export async function sha256(buf) {
  return [...new Uint8Array(await crypto.subtle.digest('SHA-256', buf))].map(b => b.toString(16).padStart(2, '0')).join('');
}

export async function openPdf(bytes) {
  const p = await lib();
  return p.getDocument({ data: new Uint8Array(bytes), isEvalSupported: false, enableXfa: false }).promise;
}

// Each page's size in points, as the server will stamp it (unrotated, like pdf-lib reads it).
export async function pageSizes(doc) {
  const out = [];
  for (let i = 1; i <= doc.numPages; i++) { const v = (await doc.getPage(i)).getViewport({ scale: 1, rotation: 0 }); out.push({ w: Math.round(v.width * 100) / 100, h: Math.round(v.height * 100) / 100 }); }
  return out;
}

/** Draws every page into `host`, each with a layer for fields. Returns [{el, layer, w, h}] (w, h in CSS pixels). */
export async function renderPages(doc, host, { width } = {}) {
  host.innerHTML = '';
  const want = width || Math.min(host.clientWidth || 820, 900);
  const dpr = Math.min(window.devicePixelRatio || 1, 2);
  const pages = [];
  for (let i = 1; i <= doc.numPages; i++) {
    const page = await doc.getPage(i);
    const base = page.getViewport({ scale: 1, rotation: 0 });
    const vp = page.getViewport({ scale: want / base.width, rotation: 0 });
    const el = document.createElement('div');
    el.className = 'sigpage'; el.style.width = vp.width + 'px'; el.style.height = vp.height + 'px'; el.dataset.page = String(i);
    el.innerHTML = `<canvas aria-hidden="true"></canvas><div class="siglayer" data-page="${i}"></div><span class="signum">Page ${i} of ${doc.numPages}</span>`;
    host.appendChild(el);
    const c = el.querySelector('canvas');
    c.width = Math.floor(vp.width * dpr); c.height = Math.floor(vp.height * dpr); c.style.width = vp.width + 'px'; c.style.height = vp.height + 'px';
    await page.render({ canvasContext: c.getContext('2d'), viewport: page.getViewport({ scale: (want / base.width) * dpr, rotation: 0 }) }).promise;
    pages.push({ el, layer: el.querySelector('.siglayer'), w: vp.width, h: vp.height });
  }
  return pages;
}

/** A field's box, positioned by its fractions of the page. */
export function place(el, f) {
  el.style.left = (f.x * 100) + '%'; el.style.top = (f.y * 100) + '%'; el.style.width = (f.w * 100) + '%'; el.style.height = (f.h * 100) + '%';
}

export const fieldLabel = f => f.label || (f.kind === 'Date signed' ? 'Date' : f.kind);

// ---------------------------------------------------------------- adopting a signature
const SCRIPT_FONT = 'Caveat';
function scriptFont() {
  if (!document.getElementById('sigfont')) {
    const l = document.createElement('link'); l.id = 'sigfont'; l.rel = 'stylesheet';
    l.href = 'https://fonts.googleapis.com/css2?family=Caveat:wght@600&display=swap'; document.head.appendChild(l);
  }
  return document.fonts?.load(`600 48px ${SCRIPT_FONT}`).catch(() => null);
}

function typedPng(text, initials) {
  const c = document.createElement('canvas'); c.width = initials ? 260 : 700; c.height = 160;
  const x = c.getContext('2d'); let size = 96;
  x.font = `600 ${size}px ${SCRIPT_FONT}, "Segoe Script", "Brush Script MT", cursive`;
  while (x.measureText(text).width > c.width - 30 && size > 30) { size -= 4; x.font = `600 ${size}px ${SCRIPT_FONT}, "Segoe Script", "Brush Script MT", cursive`; }
  x.fillStyle = '#0d1a40'; x.textBaseline = 'middle'; x.fillText(text, 15, c.height / 2 + 6);
  return trim(c);
}

// Crops a drawing to its ink, with a small margin, so it fills the field it lands in.
function trim(c) {
  const x = c.getContext('2d'), { width: w, height: h } = c, d = x.getImageData(0, 0, w, h).data;
  let t = h, l = w, r = 0, b = 0;
  for (let y = 0; y < h; y++) for (let i = 0; i < w; i++) if (d[(y * w + i) * 4 + 3] > 10) { if (y < t) t = y; if (y > b) b = y; if (i < l) l = i; if (i > r) r = i; }
  if (r <= l || b <= t) return null;
  const m = 8, o = document.createElement('canvas'); o.width = r - l + m * 2; o.height = b - t + m * 2;
  o.getContext('2d').drawImage(c, l - m, t - m, o.width, o.height, 0, 0, o.width, o.height);
  return o.toDataURL('image/png');
}

/** Ask the signer to type or draw. Resolves {png, method} or null if they close it. again: they have one, and want another. */
export function adopt({ name, initials = false, again = false }) {
  const guess = initials ? String(name || '').split(/\s+/).filter(Boolean).map(w => w[0].toUpperCase()).join('') : name || '';
  return new Promise(resolve => {
    let done = false;
    openDialog(`${again ? 'Change' : 'Add'} your ${initials ? 'initials' : 'signature'}`, `
      <div class="tabs" role="tablist"><button class="on" data-mode="typed">Type</button><button data-mode="drawn">Draw</button></div>
      <div data-pane="typed"><label class="full">${initials ? 'Your initials' : 'Your full name'}<input id="sigtext" value="${esc(guess)}" maxlength="${initials ? 6 : 80}" autocomplete="name"></label>
        <div class="sigpreview" id="sigprev" aria-live="polite"></div></div>
      <div data-pane="drawn" hidden><canvas class="sigpad" id="sigpad" width="700" height="220" aria-label="Draw your ${initials ? 'initials' : 'signature'} here"></canvas>
        <p class="small muted">Use your finger, a stylus or the mouse. <button type="button" class="linkbtn" id="sigclear">Clear</button></p></div>
      <p class="small muted">By choosing Adopt, you agree this is your electronic ${initials ? 'initials' : 'signature'} and it has the same effect as signing by hand.</p>
      <div class="formactions"><button type="button" class="ghost" id="sigcancel">Cancel</button><button type="button" class="primary" id="sigok">Adopt and sign</button></div>`, async d => {
      let mode = 'typed';
      const input = d.querySelector('#sigtext'), prev = d.querySelector('#sigprev'), pad = d.querySelector('#sigpad');
      await scriptFont();
      const show = () => { prev.style.fontFamily = `${SCRIPT_FONT}, cursive`; prev.textContent = input.value || ' '; };
      input.addEventListener('input', show); show();
      d.querySelectorAll('[data-mode]').forEach(b => b.addEventListener('click', () => {
        mode = b.dataset.mode;
        d.querySelectorAll('[data-mode]').forEach(x => x.classList.toggle('on', x === b));
        d.querySelectorAll('[data-pane]').forEach(p => (p.hidden = p.dataset.pane !== mode));
      }));
      // drawing
      const g = pad.getContext('2d'); g.lineWidth = 4; g.lineCap = 'round'; g.lineJoin = 'round'; g.strokeStyle = '#0d1a40';
      let down = false, inked = false;
      const at = e => { const r = pad.getBoundingClientRect(); return [(e.clientX - r.left) * pad.width / r.width, (e.clientY - r.top) * pad.height / r.height]; };
      pad.addEventListener('pointerdown', e => { down = true; pad.setPointerCapture(e.pointerId); g.beginPath(); g.moveTo(...at(e)); });
      pad.addEventListener('pointermove', e => { if (!down) return; g.lineTo(...at(e)); g.stroke(); inked = true; });
      ['pointerup', 'pointercancel'].forEach(t => pad.addEventListener(t, () => (down = false)));
      d.querySelector('#sigclear').addEventListener('click', () => { g.clearRect(0, 0, pad.width, pad.height); inked = false; });
      d.querySelector('#sigcancel').addEventListener('click', () => { done = true; closeDialog(); resolve(null); });
      d.querySelector('#sigok').addEventListener('click', () => {
        const png = mode === 'typed' ? (input.value.trim() ? typedPng(input.value.trim(), initials) : null) : (inked ? trim(pad) : null);
        if (!png) { (mode === 'typed' ? input : pad).focus(); return; }
        done = true; closeDialog(); resolve({ png, method: mode, text: mode === 'typed' ? input.value.trim() : null });
      });
      d.addEventListener('close', () => { if (!done) resolve(null); }, { once: true });
    });
  });
}
