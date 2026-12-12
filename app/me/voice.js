// Voice for the assistant bar (docs/design/app.md, Assistant; work order 2026-12-10, phase 7, decision D3).
// The microphone turns speech into the same text a person would type. A spoken question gets a spoken reply.
// In the demo the browser's own recognition does the listening, and a browser may send the audio to its maker, so the
// microphone is offered only in the demo district, which is synthetic. A district's own server needs transcription on
// that server; it is not built, so a signed-in district sees no microphone. Replies are spoken with a voice that is
// on the device. Nothing is recorded or kept here.
const Rec = () => globalThis.SpeechRecognition || globalThis.webkitSpeechRecognition || null;

/** Whether this browser can listen at all. */
export const canListen = () => !!Rec();

/** Listen for one sentence. on.text(words, final) as it is heard; on.end(reason) when it stops. Returns stop(). */
export function listen(on) {
  const R = Rec(); if (!R) { on.end?.('unsupported'); return () => {}; }
  const r = new R(); let said = '', done = false;
  const finish = why => { if (done) return; done = true; on.end?.(why, said.trim()); };
  r.lang = 'en-US'; r.interimResults = true; r.continuous = false; r.maxAlternatives = 1;
  r.onresult = e => { said = [...e.results].map(x => x[0].transcript).join(' '); on.text?.(said.trim(), [...e.results].every(x => x.isFinal)); };
  r.onerror = e => finish(e.error === 'not-allowed' || e.error === 'service-not-allowed' ? 'blocked' : e.error === 'no-speech' ? 'silence' : 'error');
  r.onend = () => finish(said.trim() ? 'heard' : 'silence');
  try { r.start(); } catch { finish('error'); }
  return () => { try { r.stop(); } catch { /* already stopped */ } };
}

/** The words of a reply, for speaking: what was said and the facts, without buttons, the check card or small print. */
export function wordsOf(el) {
  const c = el.cloneNode(true);
  c.querySelectorAll('button, .me-picks, .me-cardact, .runchecks, .small, a').forEach(x => x.remove());
  c.querySelectorAll('dl.facts > div').forEach(d => { d.textContent = `${d.querySelector('dt')?.textContent || ''}: ${d.querySelector('dd')?.textContent || ''}. `; });
  return c.textContent.replace(/\s+/g, ' ').trim();
}

/** Stop speaking. */
export const hush = () => { try { globalThis.speechSynthesis?.cancel(); } catch { /* nothing was speaking */ } };

/** Say a reply aloud with a voice kept on the device. Says nothing if the device has none. */
export function speak(text) {
  const s = globalThis.speechSynthesis; if (!s || !globalThis.SpeechSynthesisUtterance || !text) return false;
  hush();
  const voices = s.getVoices?.() || [], local = voices.filter(v => v.localService && /^en/i.test(v.lang));
  if (voices.length && !local.length) return false;        // only voices that send the words away: stay silent
  const u = new globalThis.SpeechSynthesisUtterance(text); u.lang = 'en-US'; if (local[0]) u.voice = local[0];
  s.speak(u); return true;
}
