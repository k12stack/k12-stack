// A teacher's voice comment (0592): up to three minutes, recorded in the browser, kept in the class's private store. It is
// saved as plain WAV sound, which every browser and the iPhone can play. Nothing is sent anywhere else, and nothing is made
// from it: the line of words beside it is the teacher's own.
import { sb, rpc, plainError, esc, visitor } from './ui.js';
import { fileAddress } from './class-files.js';

export const MOST = 180, RATE = 16000;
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

/** The recorder. The demo never records its visitors (0548): it offers our own sample instead. got() answers { bytes, seconds } or null; clear() starts over. */
export function recorder(box, change = () => {}) {
  let have = null, live = null, url = null;
  const drop = () => { if (url) URL.revokeObjectURL(url); url = null; };
  const draw = (note = '') => { drop();
    box.innerHTML = live ? `<button type="button" class="primary sm" data-stop>Stop</button> <b class="voiceclock" data-clock>0:00</b> <span class="small muted" role="status">Recording. Up to ${MOST / 60} minutes.</span>`
      : have ? `<audio controls preload="metadata"></audio> <button type="button" class="ghost sm" data-again>Record it again</button> <button type="button" class="linkbtn small" data-drop>Don't use it</button>`
      : `<button type="button" class="ghost sm" data-rec>${visitor ? 'Use our sample recording' : 'Record your voice'}</button> <span class="small muted" role="status">${esc(note || (visitor ? 'The demo never records you.' : ''))}</span>`;
    if (have) { url = URL.createObjectURL(new Blob([have.bytes], { type: 'audio/wav' })); box.querySelector('audio').src = url; }
    box.querySelector('[data-rec], [data-again]')?.addEventListener('click', start); box.querySelector('[data-stop]')?.addEventListener('click', stop);
    box.querySelector('[data-drop]')?.addEventListener('click', () => { have = null; draw(); change(); });
  };
  async function start() {
    if (live) return; have = null;
    if (visitor) { try { const r = await fetch('/app/samples/class-voice-comment.wav'); if (!r.ok) throw 0; have = { bytes: await r.arrayBuffer(), seconds: 10 }; draw(); } catch { draw('The sample is not here right now.'); } return change(); }
    let mic; try { mic = await navigator.mediaDevices.getUserMedia({ audio: { echoCancellation: true, noiseSuppression: true } }); }
    catch { return draw('The browser didn\'t allow the microphone. Allow it for this site and try again.'); }
    const ctx = new AudioContext(), parts = []; let n = 0;
    try { await ctx.audioWorklet.addModule('/app/voice-worklet.js'); } catch { mic.getTracks().forEach(t => t.stop()); ctx.close(); return draw('This browser can\'t record here. Write the comment instead.'); }
    const node = new AudioWorkletNode(ctx, 'k12-voice'); ctx.createMediaStreamSource(mic).connect(node);
    live = { mic, ctx, parts, end: () => n };
    node.port.onmessage = e => { if (!live) return; parts.push(e.data); n += e.data.length; const s = n / ctx.sampleRate, c = box.querySelector('[data-clock]'); if (c) c.textContent = clock(s); if (s >= MOST || !box.isConnected) stop(); };
    draw(); box.querySelector('[data-stop]').focus(); change();
  }
  function stop() {
    if (!live) return; const { mic, ctx, parts, end } = live, all = new Float32Array(end()); live = null; let o = 0; for (const p of parts) { all.set(p, o); o += p.length; }
    mic.getTracks().forEach(t => t.stop()); const rate = ctx.sampleRate; ctx.close();
    const sound = resample(all, rate).subarray(0, MOST * RATE), seconds = Math.round(sound.length / RATE);
    have = seconds >= 1 ? { bytes: wav(sound), seconds } : null; draw(have ? '' : 'That was too short. Try again.'); change();
  }
  draw();
  return { got: () => have, busy: () => !!live, clear: () => { if (live) stop(); have = null; draw(); } };
}

/** Store the recording and put it on the work as one comment. where: { assignment, student, file, page, x, y } */
export async function sendVoice(sound, words, where) {
  const sha = [...new Uint8Array(await crypto.subtle.digest('SHA-256', sound.bytes))].map(b => b.toString(16).padStart(2, '0')).join(''), bytes = sound.bytes.byteLength;
  const at = await rpc('voice_comment_path', { p_assignment: where.assignment, p_student: where.student, p_ext: 'wav', p_sha256: sha, p_bytes: bytes });
  const { error } = await sb.storage.from('learning-files').upload(at.path, new Blob([sound.bytes], { type: 'audio/wav' }), { contentType: 'audio/wav', upsert: false });
  if (error && !/exists|Duplicate/i.test(error.message)) throw new Error(plainError(error));
  return rpc('add_voice_comment', { p_assignment: where.assignment, p_student: where.student, p_path: at.path, p_bytes: bytes, p_seconds: sound.seconds, p_body: words,
    p_file: where.file || null, p_page: where.file ? where.page || 1 : null, p_x: where.x ?? null, p_y: where.y ?? null });
}

/** A button that plays a comment's recording, for a list of comments. */
export const listenButton = c => c.audio ? `<button type="button" class="ghost sm" data-listen="${esc(c.id)}">Listen, ${clock(c.seconds || 0)}</button>` : '';
export function bindListen(root, comments) {
  root.querySelectorAll('[data-listen]').forEach(b => b.addEventListener('click', async () => { const c = comments.find(x => x.id === b.dataset.listen), a = document.createElement('audio');
    b.disabled = true;
    try { a.controls = true; a.src = await fileAddress(c.audio); a.setAttribute('aria-label', `Voice comment: ${c.body}`); b.replaceWith(a); a.focus(); await a.play(); }
    catch (e) { if (!a.isConnected) { b.disabled = false; b.textContent = e.message; } } }));
}
