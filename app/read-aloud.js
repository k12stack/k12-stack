// Reads a page, directions, a question or a comment out loud, for students and families (0682). It uses the browser's own
// speech and only a voice that is on this device: some browsers also list voices that send every word to their maker, and
// those are never used here. When the device has no voice for the language it says so and reads nothing.
// Nothing is kept but the person's own choice of language and speed, on this device.
import './class-style.js';
import { esc, toast } from './ui.js';

const ES = /(?:^|[^\p{L}])(el|la|los|las|de|del|que|qué|y|en|un|una|por|para|con|se|tu|su|es|son|está|al|como|cómo|más|lee|escribe|cada|tus|sus|muy|pero|este|esta)(?=$|[^\p{L}])/giu;
const EN = /(?:^|[^\p{L}])(the|of|and|to|is|in|you|that|it|for|on|are|with|as|your|be|this|have|from|what|how|write|read|each|or|not|we|was|will)(?=$|[^\p{L}])/giu;
/** 'es', 'en', or null when the words don't say. */
export function wordsLanguage(text) {
  const t = String(text || ''), es = (t.match(ES) || []).length + 2 * (t.match(/[ñ¿¡]/gi) || []).length + (t.match(/[áéíóú]/gi) || []).length, en = (t.match(EN) || []).length;
  return es > en ? 'es' : en > es ? 'en' : null;
}
/** The voice to use: on the device, of this language, in the kind of English or Spanish heard in Texas first. Null: none. */
export function pickVoice(lang, voices) {
  const near = { es: ['es-us', 'es-mx', 'es-419'], en: ['en-us'] }[lang] || [], code = v => String(v.lang || '').toLowerCase().replace('_', '-');
  const mine = (voices || []).filter(v => v.localService === true && code(v).split('-')[0] === lang), at = v => { const i = near.indexOf(code(v)); return i < 0 ? 9 : i; };
  return mine.sort((a, b) => at(a) - at(b) || (b.default ? 1 : 0) - (a.default ? 1 : 0))[0] || null;
}
/** Long words in pieces a voice can take, cut where a sentence ends. */
export function pieces(text, most = 220) {
  const out = []; let now = '';
  for (const s of String(text || '').replace(/\s+/g, ' ').trim().match(/[^.!?;:]+[.!?;:]*\s*/g) || []) { if (now && (now + s).length > most) { out.push(now.trim()); now = ''; } now += s; }
  if (now.trim()) out.push(now.trim()); return out;
}
const keep = { get: k => { try { return localStorage.getItem(k); } catch { return null; } }, set: (k, v) => { try { localStorage.setItem(k, v); } catch { /* not kept */ } } };
const synth = typeof window !== 'undefined' ? window.speechSynthesis : null;
export const canRead = () => !!synth && typeof SpeechSynthesisUtterance !== 'undefined';
/** The button. Put it anywhere inside an element with data-read; that element is what is read. */
export const readButton = () => canRead() ? '<button type="button" class="ghost sm aloudbtn" data-aloud>Read aloud</button>' : '';

const BLOCKS = 'h1,h2,h3,h4,h5,h6,p,li,dt,dd,legend,summary,label,td,th,.ssbody', SKIP = 'button,select,textarea,input,option,svg,script,style,[data-noaloud],[hidden]';
/** What is on the screen in this box, line by line, with the words of each. */
export function linesOf(box) {
  const words = el => { const c = el.cloneNode(true); c.querySelectorAll(SKIP).forEach(x => x.remove()); return (c.textContent || '').replace(/\s+/g, ' ').trim(); };
  const all = [...box.querySelectorAll(BLOCKS)].filter(el => !el.closest(SKIP) && !el.querySelector(BLOCKS) && !el.closest('details:not([open]) > :not(summary)'));
  const lines = all.map(el => ({ el, text: words(el) })).filter(x => x.text);
  return lines.length ? lines : [{ el: box, text: words(box) }].filter(x => x.text);
}

let run = null;
export function stopReading() { if (!run) return; const r = run; run = null; synth.cancel(); r.now?.classList.remove('reading'); r.bar.remove(); if (r.from?.isConnected && document.activeElement === document.body) r.from.focus(); }
const voices = () => new Promise(done => { const v = synth.getVoices(); if (v.length) return done(v); const t = setTimeout(() => done(synth.getVoices()), 1200); synth.addEventListener('voiceschanged', () => { clearTimeout(t); done(synth.getVoices()); }, { once: true }); });

async function read(box, from) {
  stopReading();
  const all = await voices(), lines = linesOf(box); if (!lines.length) return;
  const bar = document.createElement('div'); bar.className = 'aloudbar'; bar.setAttribute('role', 'region'); bar.setAttribute('aria-label', 'Reading aloud');
  const choice = keep.get('k12.aloud.lang') || '', speed = keep.get('k12.aloud.speed') || '1';
  bar.innerHTML = `<button type="button" class="primary sm" data-stop>Stop</button> <button type="button" class="ghost sm" data-pause>Pause</button>
    <label>Language<select data-lang><option value="">As written</option><option value="en" ${choice === 'en' ? 'selected' : ''}>English</option><option value="es" lang="es" ${choice === 'es' ? 'selected' : ''}>Español</option></select></label>
    <label>Speed<select data-speed>${[['0.7', 'Slow'], ['1', 'Usual'], ['1.3', 'Fast']].map(([v, t]) => `<option value="${v}" ${v === speed ? 'selected' : ''}>${esc(t)}</option>`).join('')}</select></label>`;
  // A dialog covers the page, so the bar goes inside the one that is open
  (box.closest('dialog') || document.body).append(bar);
  const r = run = { bar, from, now: null, at: 0 }, page = wordsLanguage(lines.map(l => l.text).join(' ')) || document.documentElement.lang || 'en';
  const say = () => {
    synth.cancel(); const want = bar.querySelector('[data-lang]').value, rate = +bar.querySelector('[data-speed]').value, missing = new Set(); let any = false;
    const queue = []; for (let i = r.at; i < lines.length; i++) { const lang = want || (lines[i].text.length > 40 && wordsLanguage(lines[i].text)) || page, v = pickVoice(lang.slice(0, 2), all); if (!v) { missing.add(lang.slice(0, 2)); continue; } for (const t of pieces(lines[i].text)) queue.push([i, t, v]); }
    queue.forEach(([i, t, v], k) => { any = true; const u = new SpeechSynthesisUtterance(t); u.voice = v; u.lang = v.lang; u.rate = rate;
      u.onstart = () => { if (run !== r) return; r.at = i; if (r.now !== lines[i].el) { r.now?.classList.remove('reading'); r.now = lines[i].el; r.now.classList.add('reading'); r.now.scrollIntoView?.({ block: 'nearest' }); } };
      u.onend = () => { if (run === r && r.mark === mark && k === queue.length - 1) stopReading(); }; synth.speak(u); });
    const mark = r.mark = {};
    if (missing.size) toast(`This device has no voice of its own for ${missing.has('es') ? 'Spanish' : 'English'}. You can add one in its settings, or use the iPhone app.`);
    if (!any) stopReading();
  };
  bar.querySelector('[data-stop]').addEventListener('click', stopReading);
  bar.querySelector('[data-pause]').addEventListener('click', e => { if (synth.paused) { synth.resume(); e.target.textContent = 'Pause'; } else { synth.pause(); e.target.textContent = 'Go on'; } });
  bar.querySelector('[data-lang]').addEventListener('change', e => { keep.set('k12.aloud.lang', e.target.value); say(); });
  bar.querySelector('[data-speed]').addEventListener('change', e => { keep.set('k12.aloud.speed', e.target.value); say(); });
  say();
}
if (typeof document !== 'undefined' && canRead() && !document.k12Aloud) {
  document.k12Aloud = true;
  document.addEventListener('click', e => { const b = e.target.closest?.('[data-aloud]'); if (!b) return; e.preventDefault(); const box = b.closest('[data-read]'); if (box) read(box, b); });
  addEventListener('hashchange', stopReading); addEventListener('pagehide', stopReading);
  document.addEventListener('close', e => { if (e.target.id === 'dlg' && run?.bar.closest('dialog') !== null) stopReading(); }, true);
}
