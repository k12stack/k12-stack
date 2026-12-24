// The picture view for young children (0692, docs/work-orders/2026-12-24-young-children.md), on a page of its own at /class.
// Nobody is signed in here and nothing of a sign-in is loaded: every call carries only the public key and a word the child's badge,
// or the device their teacher opened, was given. That word opens ten server functions made for this page and nothing else. The
// child's word is kept in memory alone, so closing or reloading the page signs them out. The iPhone and iPad show the same view
// (PictureClassViews.swift).
import { SAY, say, named, first, nextUp, ways, badgeIn, typed, pickTwo, answered, word, reasonIn } from './words.js';
import { wordsLanguage, pickVoice, pieces, resample, wav, clock, RATE, COLORS, thin } from '../plain-media.js';

const cfg = window.K12_CONFIG || {}, root = document.getElementById('app'), MOST = 60, DEVICE = 'k12.class.device';
const esc = v => String(v ?? '').replace(/[&<>"']/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
const keep = { get: k => { try { return localStorage.getItem(k); } catch { return null; } }, set: (k, v) => { try { v == null ? localStorage.removeItem(k) : localStorage.setItem(k, v); } catch { /* not kept */ } } };
let lang = keep.get('k12.class.lang') === 'es' ? 'es' : 'en', device = word(keep.get(DEVICE)), session = null, today = null, at = 0, idle = null, leaving = () => {};
const t = k => say(k, lang);

// ---------- the server ----------
async function post(path, body) {
  const r = await fetch(cfg.supabaseUrl + path, { method: 'POST', headers: { apikey: cfg.supabaseKey, 'content-type': 'application/json' }, body: JSON.stringify(body), credentials: 'omit', cache: 'no-store', referrerPolicy: 'no-referrer', signal: AbortSignal.timeout?.(path.startsWith('/functions/') ? 90000 : 20000) });   // no screen waits for good
  return r;
}
async function ask(fn, args) {
  let r; try { r = await post('/rest/v1/rpc/public_picture_' + fn, args); } catch { return { allowed: false, reason: t('no_signal') }; }
  const j = await r.json().catch(() => null);
  return r.ok && j ? j : { allowed: false, reason: t('no_signal') };
}
const over = r => { if (r?.over) { session = null; today = null; open(); return true; } return false; };

// ---------- the screen ----------
/** One screen at a time. Focus goes to its heading, so a screen reader and a switch start there. */
function show(html, wire = () => {}) {
  leaving(); leaving = () => {}; hush();
  root.innerHTML = html; document.documentElement.lang = lang;
  root.querySelectorAll('[data-listen]').forEach(b => b.addEventListener('click', () => readOut(b)));
  root.querySelector('[data-lang]')?.addEventListener('click', () => { lang = lang === 'es' ? 'en' : 'es'; keep.set('k12.class.lang', lang); again(); });
  root.querySelector('[data-bye]')?.addEventListener('click', bye); root.querySelector('[data-teachers]')?.addEventListener('click', teachers);
  wire(root); const h = root.querySelector('h1'); if (h) { h.tabIndex = -1; h.focus({ preventScroll: true }); } scrollTo(0, 0); stir();
}
let again = () => {};   // draws this screen once more, in the other language
const on = (sel, fn) => root.querySelectorAll(sel).forEach(b => b.addEventListener('click', e => fn(b, e)));
const listen = () => canSpeak ? `<button type="button" class="small" data-listen><span class="big" aria-hidden="true">🔊</span> <span>${esc(t('listen'))}</span></button>` : '';
const langButton = () => `<button type="button" class="small" data-lang lang="${lang === 'es' ? 'en' : 'es'}">${lang === 'es' ? 'English' : 'Español'}</button>`;
const top = () => `<div class="bar"><span class="me">${today ? `<span aria-hidden="true">${esc(today.me?.icon)}</span><span>${esc(today.name || (today.me ? named(today.me, lang) : ''))}</span>` : ''}</span><span class="bar">${listen()}${langButton()}</span></div>`;
const foot = (more = '') => `<div class="foot">${more}${session ? `<button type="button" class="small" data-bye>${esc(t('bye'))} <span aria-hidden="true">👋</span></button>` : ''}${device && !session ? `<button type="button" class="small" data-teachers>${esc(t('teachers'))}</button>` : ''}</div>`;
const note = m => m ? `<p class="note" role="alert">${esc(reasonIn(m, lang))}</p>` : '';

// ---------- reading out loud, by a voice on this device ----------
const synth = window.speechSynthesis, canSpeak = !!synth && typeof SpeechSynthesisUtterance !== 'undefined';
const hush = () => { if (canSpeak) synth.cancel(); };
/** Reads the screen's heading, words and choices, each in the language it is written in. Only a voice kept on the device is used. */
async function readOut(b) {
  if (synth.speaking) return hush();
  let all = synth.getVoices(); if (!all.length) all = await new Promise(r => { synth.addEventListener('voiceschanged', () => r(synth.getVoices()), { once: true }); setTimeout(() => r(synth.getVoices()), 1000); });
  let any = false;
  for (const el of root.querySelectorAll('h1, p[data-say], .note, .pics img[alt]:not([alt=""]), [data-choice], .ways button')) {
    const words = (el.alt || el.dataset.choice || el.textContent || '').trim(), v = words && (pickVoice(el.dataset.own != null || el.alt ? wordsLanguage(words) || lang : lang, all));
    if (v) for (const s of pieces(words)) { const u = new SpeechSynthesisUtterance(s); u.voice = v; u.lang = v.lang; u.rate = .85; synth.speak(u); any = true; }
  }
  if (!any) b.insertAdjacentHTML('afterend', `<span class="small" role="status">${esc(t('no_voice'))}</span>`);
}

// ---------- who is there ----------
/** The first screen: the class's pictures on a device the teacher opened, or a badge anywhere. */
async function open(said = '') {
  again = () => open(); session = null; today = null;
  const c = device ? await ask('faces', { p_device: device }) : null;
  if (c?.over) { device = null; keep.set(DEVICE, null); }
  if (c && !c.allowed && !c.over) return show(`${top()}<h1>${esc(t('hello'))}</h1>${note(c.reason)}<button type="button" class="go" data-again>${esc(t('again'))}</button>`, () => on('[data-again]', () => open()));
  const faces = c?.allowed && c.tap ? c.faces : [];
  show(`${top()}<h1>${esc(faces.length ? t('tap') : t('badge'))}</h1>${note(said)}${faces.length ? `<ul class="faces">${faces.map(f => `<li><button type="button" data-face="${esc(f.key)}"><span class="big" aria-hidden="true">${esc(f.icon)}</span><span>${esc(f.name || named(f, lang))}</span></button></li>`).join('')}</ul>` : ''}
    <div class="ways"><button type="button" data-camera><span class="big" aria-hidden="true">📷</span><span>${esc(faces.length ? t('badge') : t('camera'))}</span></button></div>${faces.length ? '' : `<p data-say class="small">${esc(t('scanner'))}</p>`}
    ${foot(device ? '' : `<p class="small">${esc(t('teachers_open'))}</p><a class="link small" href="/#/start">${esc(t('sign_in'))}</a>`)}`, () => {
    on('[data-face]', b => tap(b.dataset.face)); on('[data-camera]', () => camera());
    const line = typed(), key = e => { if (e.target.closest?.('input')) return; const l = line(e.key, Date.now()); const c = l && badgeIn(l); if (c) { e.preventDefault(); badge(c); } };
    addEventListener('keydown', key, true); leaving = () => removeEventListener('keydown', key, true);
  });
}
async function letIn(r) { if (r?.over) return open(r.reason); if (!r.allowed) return open(r.reason); session = word(r.session); if (!session) return open(t('no_signal')); await work(); }
const badge = async code => letIn(await ask('badge', { p_code: code, p_device: device }));
async function tap(icon, two = null, said = '') {
  const r = await ask('tap', { p_device: device, p_icon: icon, p_password: two });
  if (r.over) return open(r.reason);
  if (!r.needs && !r.wrong && !r.wait) return letIn(r);
  if (r.needs) tap.pictures = r.pictures; const list = tap.pictures || [];
  let have = []; again = () => tap(icon);
  show(`${top()}<h1>${esc(t('two'))}</h1>${note(said || r.reason)}<ul class="faces">${list.map(p => `<li><button type="button" data-pic="${esc(p.key)}" aria-pressed="false"><span class="big" aria-hidden="true">${esc(p.icon)}</span><span>${esc(named(p, lang))}</span></button></li>`).join('')}</ul>
    <button type="button" class="go" data-go disabled>${esc(t('start'))}</button>${foot(`<button type="button" class="small" data-home>${esc(t('back'))}</button>`)}`, () => {
    on('[data-home]', () => open());
    on('[data-pic]', b => { have = pickTwo(have, b.dataset.pic); root.querySelectorAll('[data-pic]').forEach(x => x.setAttribute('aria-pressed', have.includes(x.dataset.pic))); root.querySelector('[data-go]').disabled = have.length < 2; });
    on('[data-go]', b => { b.disabled = true; tap(icon, have); });
  });
}
async function bye() { const s = session; session = null; today = null; if (s) await ask('bye', { p_session: s }); open(); }
/** Nobody has touched it for a while: the next child must not find the last one's work open. */
function stir() { clearTimeout(idle); if (session && device) idle = setTimeout(bye, 5 * 60000); }
for (const e of ['pointerdown', 'keydown']) addEventListener(e, stir, { passive: true });

function teachers() {
  again = teachers;
  show(`${top()}<h1>${esc(t('teachers'))}</h1><p data-say>${esc(t('teachers_say'))}</p><div class="ways"><button type="button" data-stay class="go">${esc(t('stay'))}</button><button type="button" data-close>${esc(t('close'))}</button></div>`, () => {
    on('[data-stay]', () => open()); on('[data-close]', async () => { await ask('bye', { p_session: device }); device = null; keep.set(DEVICE, null); location.href = '/'; }); });
}

// ---------- the camera: only after a press, only here, and nothing it sees is kept ----------
async function lens(box, facing) {
  const media = await navigator.mediaDevices.getUserMedia({ audio: false, video: { facingMode: { ideal: facing }, width: { ideal: 1920 } } }), v = box.querySelector('video');
  const off = () => media.getTracks().forEach(x => x.stop()); leaving = off; document.addEventListener('visibilitychange', () => document.hidden && off(), { once: true }); if (!box.isConnected) { off(); return null; }
  v.srcObject = media; await v.play(); return { v, off };
}
async function camera(facing = 'user') {
  again = () => camera(facing);
  const can = 'BarcodeDetector' in window && await window.BarcodeDetector.getSupportedFormats().then(f => f.includes('qr_code'), () => false);
  if (!can || !navigator.mediaDevices?.getUserMedia) return show(`${top()}<h1>${esc(t('badge'))}</h1>${note(t('no_reader'))}<button type="button" class="go" data-home>${esc(t('back'))}</button>${foot()}`, () => on('[data-home]', () => open()));
  show(`${top()}<h1>${esc(t('badge'))}</h1><p data-say>${esc(t('camera_says'))}</p><button type="button" class="go" data-start><span class="big" aria-hidden="true">📷</span> ${esc(t('start'))}</button>${foot(`<button type="button" class="small" data-home>${esc(t('back'))}</button>`)}`, () => {
    on('[data-home]', () => open()); on('[data-start]', () => look(facing)); });
}
async function look(facing) {
  show(`${top()}<h1>${esc(t('hold'))}</h1><video playsinline muted aria-hidden="true"></video><div class="bar"><button type="button" data-turn aria-label="${esc(t('camera'))}">🔄</button><button type="button" data-home>${esc(t('back'))}</button></div>${foot()}`, () => { on('[data-home]', () => open()); on('[data-turn]', () => look(facing === 'user' ? 'environment' : 'user')); });
  let cam; try { cam = await lens(root, facing); } catch { return open(t('no_camera')); } if (!cam) return;
  const eye = new window.BarcodeDetector({ formats: ['qr_code'] }), end = Date.now() + 60000;
  while (cam.v.isConnected) {
    const seen = await eye.detect(cam.v).catch(() => []), code = seen.map(s => badgeIn(s.rawValue)).find(Boolean);
    if (code) { cam.off(); return badge(code); }
    if (Date.now() > end) { cam.off(); return open(); }
    await new Promise(r => setTimeout(r, 200));
  }
}

// ---------- today's work, one thing at a time ----------
async function work(said = '') {
  const r = await ask('today', { p_session: session }); if (over(r)) return; if (!r.allowed) return open(r.reason);
  today = r; at = first(r.items); piece(said);
}
const pictures = list => list?.length ? `<div class="pics">${list.map(p => `<img alt="${esc(p.words || '')}" data-pic-file="${esc(p.id)}" ${p.url && /^\/app\/samples\/[a-z0-9-]+\.(png|jpg)$/.test(p.url) ? `src="${esc(p.url)}"` : ''}>`).join('')}</div>` : '';
/** Each picture is asked for with the child's word; the page has no address of its own for it. */
function getPictures() {
  root.querySelectorAll('[data-pic-file]:not([src])').forEach(async img => { try { const r = await post('/functions/v1/picture-files/see', { session, file: img.dataset.picFile }); if (!r.ok || !/^image\//.test(r.headers.get('content-type') || '')) throw 0;
    const url = URL.createObjectURL(await r.blob()); img.onload = () => URL.revokeObjectURL(url); img.src = url; } catch { if (!img.alt) img.remove(); } });
}
function piece(said = '') {
  again = () => piece(); const items = today.items, w = items[at], left = items.filter(x => !x.done).length;
  if (!w) return show(`${top()}<h1>${esc(t('none'))}</h1>${note(said)}${foot()}`);
  const way = { photo: ['📷', 'photo'], draw: ['✏️', 'draw'], voice: ['🎤', 'voice'] };
  show(`${top()}${left ? '' : `<p class="note" data-say>✓ ${esc(t('all_done'))}</p>`}<h1 data-own>${esc(w.title)}</h1>${note(said)}${w.done ? `<p data-say>✓ ${esc(t('did'))}</p>` : ''}${w.note ? `<p class="note" data-say data-own>${esc(t('teacher_said'))}: ${esc(w.note)}</p>` : ''}
    ${pictures(w.pictures)}${w.words ? `<p data-say data-own>${esc(w.words)}</p>` : ''}
    ${w.done ? '' : w.quiz ? `<button type="button" class="go" data-quiz><span class="big" aria-hidden="true">👉</span> ${esc(t('start'))}</button>` : `<div class="ways">${ways(today).map(k => `<button type="button" data-way="${k}"><span class="big" aria-hidden="true">${way[k][0]}</span><span>${esc(t(way[k][1]))}</span></button>`).join('')}</div>`}
    ${foot(items.length > 1 ? `<button type="button" data-step="-1">◀ <span>${esc(t('back'))}</span></button><span class="small">${at + 1} / ${items.length}</span><button type="button" data-step="1"><span>${esc(t('next'))}</span> ▶</button>` : '')}`, () => {
    getPictures(); on('[data-step]', b => { at = (at + +b.dataset.step + items.length) % items.length; piece(); });
    on('[data-way]', b => ({ photo, draw, voice })[b.dataset.way](w)); on('[data-quiz]', () => quiz(w)); });
}
async function didIt(w) {
  w.done = true; delete w.again; delete w.note; const n = nextUp(today.items, at); again = () => didIt(w);
  show(`${top()}<h1>${esc(t('done'))} <span aria-hidden="true">🎉</span></h1>${n < 0 ? `<p data-say>${esc(t('all_done'))}</p>` : ''}<div class="ways">${n < 0 ? '' : `<button type="button" class="go" data-next>${esc(t('next'))} ▶</button>`}<button type="button" data-bye>${esc(t('bye'))} <span aria-hidden="true">👋</span></button></div>`, () => on('[data-next]', () => { at = n; piece(); }));
}

// ---------- making something ----------
const hex = async b => [...new Uint8Array(await crypto.subtle.digest('SHA-256', b))].map(x => x.toString(16).padStart(2, '0')).join('');
const b64 = b => { const u = new Uint8Array(b); let s = ''; for (let i = 0; i < u.length; i += 0x8000) s += String.fromCharCode(...u.subarray(i, i + 0x8000)); return btoa(s); };
const SAMPLES = { photo: ['class-work-number-lines.jpg', 'jpg'], drawing: ['class-child-drawing.png', 'png'], voice: ['class-child-tune.wav', 'wav'] };
/** Keeps what the child made and turns it in. The demo keeps our own made-up file in its place, and sends nothing of a visitor's. */
async function turnIn(w, kind, bytes, seconds = null) {
  show(`${top()}<h1 role="status">${esc(t('sending'))}…</h1>`); let r;
  if (today.made_up) { const [f, ext] = SAMPLES[kind]; try { bytes = await (await fetch('/app/samples/' + f)).arrayBuffer(); } catch { return piece(t('no_signal')); }
    r = await ask('add', { p_session: session, p_item: w.id, p_kind: kind, p_ext: ext, p_sha256: await hex(bytes), p_bytes: bytes.byteLength, p_seconds: kind === 'voice' ? 3 : null });
  } else { try { r = await (await post('/functions/v1/picture-files/add', { session, item: w.id, kind, seconds, data: b64(bytes) })).json(); } catch { r = { allowed: false, reason: t('no_signal') }; } }
  if (over(r)) return; if (!r?.allowed || !r.id) return piece(r?.reason || t('no_signal'));
  r = await ask('turn_in', { p_session: session, p_item: w.id, p_files: [r.id] }); if (over(r)) return; if (!r.allowed) return piece(r.reason);
  didIt(w);
}
/** Look at it before it goes. */
function sure(w, kind, bytes, type, back, seconds, extra = '') {
  const url = URL.createObjectURL(new Blob([bytes], { type })); again = () => sure(w, kind, bytes, type, back, seconds, extra);
  show(`${top()}<h1>${esc(t('turn_in'))}?</h1>${extra ? `<p data-say class="note">${esc(extra)}</p>` : ''}${kind === 'voice' ? `<audio controls src="${url}"></audio>` : `<div class="pics"><img alt="${esc(t('picture'))}" src="${url}"></div>`}
    <div class="ways"><button type="button" class="go" data-go><span class="big" aria-hidden="true">✓</span><span>${esc(t('turn_in'))}</span></button><button type="button" data-redo><span class="big" aria-hidden="true">↺</span><span>${esc(t('again'))}</span></button></div>${foot()}`, () => {
    on('[data-go]', () => turnIn(w, kind, bytes, seconds)); on('[data-redo]', back); });
  leaving = () => URL.revokeObjectURL(url);
}
const sample = async (w, kind, type, words) => { try { const b = await (await fetch('/app/samples/' + SAMPLES[kind][0])).arrayBuffer(); sure(w, kind, b, type, () => piece(), 3, words); } catch { piece(t('no_signal')); } };

async function photo(w) {
  if (today.made_up) return sample(w, 'photo', 'image/jpeg', t('sample_photo'));
  again = () => photo(w);
  show(`${top()}<h1>${esc(t('photo'))}</h1><video playsinline muted aria-hidden="true"></video><div class="ways"><button type="button" class="go" data-take disabled><span class="big" aria-hidden="true">📷</span><span>${esc(t('take'))}</span></button><button type="button" data-home>${esc(t('back'))}</button></div>${foot()}`, () => on('[data-home]', () => piece()));
  let cam; try { cam = await lens(root, 'environment'); } catch { return piece(t('no_camera')); } if (!cam) return;
  const b = root.querySelector('[data-take]'); b.disabled = false;
  b.addEventListener('click', () => { const k = Math.min(1, 1600 / Math.max(cam.v.videoWidth, cam.v.videoHeight)), c = document.createElement('canvas'); c.width = Math.round(cam.v.videoWidth * k); c.height = Math.round(cam.v.videoHeight * k); c.getContext('2d').drawImage(cam.v, 0, 0, c.width, c.height); cam.off();
    c.toBlob(async f => f ? sure(w, 'photo', await f.arrayBuffer(), 'image/jpeg', () => photo(w)) : piece(t('no_camera')), 'image/jpeg', .82); });
}

function draw(w) {
  const strokes = []; let color = 'black', now = null, pen = [.5, .5], down = false; again = () => draw(w);
  show(`${top()}<h1>${esc(t('draw'))}</h1>${today.made_up ? `<p class="note small" data-say>${esc(t('sample_draw'))}</p>` : ''}<canvas width="1200" height="900" tabindex="0" role="img" aria-label="${esc(t('canvas'))}"></canvas>
    <div class="pens" role="group" aria-label="${esc(t('pen'))}">${Object.entries(COLORS).filter(([k]) => k !== 'yellow').map(([k, [name, c]]) => `<button type="button" data-color="${k}" aria-pressed="${k === color}" aria-label="${esc(lang === 'es' ? { red: 'Rojo', blue: 'Azul', green: 'Verde', black: 'Negro', pink: 'Rosa' }[k] : name)}"><span class="dot" style="--c:${c}"></span></button>`).join('')}
      <button type="button" data-undo>↶ ${esc(t('undo'))}</button><button type="button" data-clear>${esc(t('clear'))}</button></div>
    <div class="ways"><button type="button" class="go" data-go disabled><span>${esc(t('next'))}</span> ▶</button><button type="button" data-home>${esc(t('back'))}</button></div>${foot()}`, () => {
    const c = root.querySelector('canvas'), g = c.getContext('2d'), go = root.querySelector('[data-go]');
    const paint = (cross = document.activeElement === c && usesKeys) => { g.fillStyle = 'white'; g.fillRect(0, 0, 1200, 900); g.lineCap = g.lineJoin = 'round'; g.lineWidth = 14;
      for (const s of [...strokes, ...(now ? [now] : [])]) { g.strokeStyle = COLORS[s.c][1]; g.beginPath(); const p = s.p.length === 1 ? [s.p[0], s.p[0]] : s.p; p.forEach(([x, y], i) => i ? g.lineTo(x * 1200, y * 900) : g.moveTo(x * 1200, y * 900)); g.stroke(); }
      if (cross) { g.lineWidth = 5; g.strokeStyle = '#111827'; g.beginPath(); g.arc(pen[0] * 1200, pen[1] * 900, down ? 12 : 24, 0, 7); g.stroke(); } go.disabled = !strokes.length; };
    let usesKeys = false; const spot = e => { const r = c.getBoundingClientRect(); return [(e.clientX - r.left) / r.width, (e.clientY - r.top) / r.height].map(v => Math.min(1, Math.max(0, v))); };
    const end = () => { if (now) { now.p = thin(now.p); strokes.push(now); now = null; down = false; paint(); } };
    c.addEventListener('pointerdown', e => { e.preventDefault(); usesKeys = false; end(); c.setPointerCapture(e.pointerId); now = { c: color, p: [spot(e)], id: e.pointerId }; paint(); });
    c.addEventListener('pointermove', e => { if (now?.id !== e.pointerId) return; for (const x of e.getCoalescedEvents?.().length ? e.getCoalescedEvents() : [e]) now.p.push(spot(x)); paint(); });
    for (const n of ['pointerup', 'pointercancel']) c.addEventListener(n, e => { if (now?.id === e.pointerId) end(); });
    c.addEventListener('keydown', e => { const d = { ArrowLeft: [-.02, 0], ArrowRight: [.02, 0], ArrowUp: [0, -.027], ArrowDown: [0, .027] }[e.key];
      if (d) { e.preventDefault(); usesKeys = true; pen = pen.map((v, i) => Math.min(1, Math.max(0, v + d[i]))); if (down) now.p.push(pen); paint(); } else if (e.key === ' ') { e.preventDefault(); usesKeys = true; if (down) end(); else { down = true; now = { c: color, p: [pen] }; paint(); } } });
    c.addEventListener('blur', () => { end(); paint(false); });
    on('[data-color]', b => { color = b.dataset.color; root.querySelectorAll('[data-color]').forEach(x => x.setAttribute('aria-pressed', x === b)); });
    on('[data-undo]', () => { strokes.pop(); paint(); }); on('[data-clear]', () => { strokes.length = 0; paint(); }); on('[data-home]', () => piece());
    on('[data-go]', () => { paint(false); c.toBlob(async f => { if (f) sure(w, 'drawing', await f.arrayBuffer(), 'image/png', () => draw(w), null, today.made_up ? t('sample_draw') : ''); }, 'image/png'); }); paint(false); });
}

async function voice(w) {
  if (today.made_up) return sample(w, 'voice', 'audio/wav', t('sample_voice'));
  again = () => voice(w);
  show(`${top()}<h1>${esc(t('voice'))}</h1><div class="ways"><button type="button" class="go" data-rec><span class="big" aria-hidden="true">🎤</span><span>${esc(t('record'))}</span></button><button type="button" data-home>${esc(t('back'))}</button></div><p role="status" data-clock></p>${foot()}`, () => { on('[data-home]', () => piece()); on('[data-rec]', record); });
  async function record() {
    let mic; try { mic = await navigator.mediaDevices.getUserMedia({ audio: { echoCancellation: true, noiseSuppression: true } }); } catch { return piece(t('no_mic')); }
    const ctx = new AudioContext(), parts = []; let n = 0, done = false; const off = () => { mic.getTracks().forEach(x => x.stop()); if (ctx.state !== 'closed') ctx.close(); }; leaving = off;
    try { await ctx.audioWorklet.addModule('/app/voice-worklet.js'); } catch { off(); return piece(t('no_signal')); }
    const node = new AudioWorkletNode(ctx, 'k12-voice'), b = root.querySelector('[data-rec]'), stop = () => { if (done) return; done = true; const all = new Float32Array(n); let o = 0; for (const p of parts) { all.set(p, o); o += p.length; } const rate = ctx.sampleRate; off();
      const sound = resample(all, rate).subarray(0, MOST * RATE), s = Math.round(sound.length / RATE); s >= 1 ? sure(w, 'voice', wav(sound), 'audio/wav', () => voice(w), Math.min(MOST, s)) : voice(w); };
    node.port.onmessage = e => { if (done) return; parts.push(e.data); n += e.data.length; const s = n / ctx.sampleRate, c = root.querySelector('[data-clock]'); if (c) c.textContent = `● ${clock(s)}`; if (s >= MOST) stop(); };
    ctx.createMediaStreamSource(mic).connect(node); const fresh = b.cloneNode(false); fresh.innerHTML = `<span class="big" aria-hidden="true">■</span><span>${esc(t('stop'))}</span>`; b.replaceWith(fresh); fresh.addEventListener('click', stop); fresh.focus();
  }
}

// ---------- a quiz of taps, one question at a time. No score comes back. ----------
async function quiz(w) {
  const r = await ask('quiz', { p_session: session, p_item: w.id }); if (over(r)) return; if (!r.allowed) { if (r.done) w.done = true; return piece(r.reason); }
  const qs = r.questions, said = {}; let i = 0;
  const one = () => { again = one; const q = qs[i], opts = q.kind === 'true_false' ? [[true, t('true'), '👍'], [false, t('false'), '👎']] : q.choices.map(c => [c.id, c.words, '']), last = i === qs.length - 1;
    show(`${top()}<h1 data-own>${esc(q.words || t('pick'))}</h1>${pictures(q.pictures)}<div class="choices" role="group" aria-label="${esc(q.words || t('pick'))}">${opts.map(([id, words, icon], k) => `<button type="button" data-pick="${k}" data-choice="${esc(words)}" ${q.kind === 'choice' ? 'data-own' : ''} aria-pressed="${said[q.id] === id}">${icon ? `<span class="big" aria-hidden="true">${icon}</span>` : ''}<span>${esc(words)}</span></button>`).join('')}</div>
      <div class="ways">${i ? `<button type="button" data-prev>◀ ${esc(t('back'))}</button>` : ''}<button type="button" class="go" data-on ${q.id in said ? '' : 'disabled'}>${last ? `✓ ${esc(t('turn_in'))}` : `${esc(t('next'))} ▶`}</button></div>${foot(`<span class="small">${i + 1} / ${qs.length}</span>`)}`, () => { getPictures();
      on('[data-pick]', b => { said[q.id] = opts[+b.dataset.pick][0]; root.querySelectorAll('[data-pick]').forEach(x => x.setAttribute('aria-pressed', x === b)); root.querySelector('[data-on]').disabled = false; });
      on('[data-prev]', () => { i--; one(); });
      on('[data-on]', async b => { if (!last) { i++; return one(); } if (!answered(qs, said)) { i = qs.findIndex(x => !(x.id in said)); return one(); } b.disabled = true;
        const x = await ask('quiz_in', { p_session: session, p_item: w.id, p_answers: said }); if (over(x)) return; x.allowed ? didIt(w) : piece(x.reason); }); }); };
  one();
}

document.title = `K12 Stack · ${SAY.hello[lang === 'es' ? 1 : 0]}`;
open();
