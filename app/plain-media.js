// Sound, voices and ink with no screen and no sign-in behind them, for the classroom (read-aloud.js, voice-note.js, work-ink.js) and
// for the young children's page (class/class.js), which must not load anything that holds a person's sign-in.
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

export const RATE = 16000;
export const clock = s => `${Math.floor(s / 60)}:${String(Math.floor(s % 60)).padStart(2, '0')}`;
/** Sound at one rate, at another: each new sample is the middle of the old ones it covers. */
export function resample(from, rate, to = RATE) {
  if (rate === to) return from;
  const step = rate / to, out = new Float32Array(Math.floor(from.length / step));
  for (let i = 0; i < out.length; i++) { const a = Math.floor(i * step), b = Math.max(a + 1, Math.min(from.length, Math.floor((i + 1) * step))); let sum = 0; for (let k = a; k < b; k++) sum += from[k]; out[i] = sum / (b - a); }
  return out;
}
/** Samples from -1 to 1 as a WAV file: one voice, 16 bits. */
export function wav(samples, rate = RATE) {
  const buf = new ArrayBuffer(44 + samples.length * 2), v = new DataView(buf), word = (o, s) => [...s].forEach((c, i) => v.setUint8(o + i, c.charCodeAt(0)));
  word(0, 'RIFF'); v.setUint32(4, 36 + samples.length * 2, true); word(8, 'WAVEfmt '); v.setUint32(16, 16, true); v.setUint16(20, 1, true); v.setUint16(22, 1, true);
  v.setUint32(24, rate, true); v.setUint32(28, rate * 2, true); v.setUint16(32, 2, true); v.setUint16(34, 16, true); word(36, 'data'); v.setUint32(40, samples.length * 2, true);
  for (let i = 0; i < samples.length; i++) { const x = Math.max(-1, Math.min(1, samples[i])); v.setInt16(44 + i * 2, x < 0 ? x * 0x8000 : x * 0x7fff, true); }
  return buf;
}


export const COLORS = { red: ['Red', '#c81e1e'], blue: ['Blue', '#1d4ed8'], green: ['Green', '#15803d'], black: ['Black', '#111827'], yellow: ['Yellow', '#facc15'], pink: ['Pink', '#f472b6'] };
export const near = (a, b) => Math.hypot(a[0] - b[0], a[1] - b[1]);
/** Fewer points, the same line: one closer than two thousandths of the page to the one before it says nothing. */
export const thin = pts => { const out = []; for (const q of pts) if (!out.length || near(q, out.at(-1)) > 0.002) out.push(q); return out; };
