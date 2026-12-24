// What a student writes on the website while there is no signal (0686). The words, the note and the names of files already sent are
// kept in this browser, for this sign-in alone, until the school has them. They go when they are sent, and at sign out. A photo or a
// file is not kept: a browser gives no safe place for one, and the iPhone app does. This is not a website that opens without a signal:
// it is a page already open that doesn't lose what is on it. Quizzes are never kept: their clock and their key are the server's.
import { sb, plainError, esc, when } from './ui.js';

export const START = 'k12.later.';
const box = () => { try { return window.localStorage; } catch { return null; } };        // a browser may refuse to keep anything
const keyOf = (uid, student, assignment) => `${START}${uid}.${student}.${assignment}`;
export const newMark = () => (crypto.randomUUID ? crypto.randomUUID() : [...crypto.getRandomValues(new Uint8Array(16))].map(b => b.toString(16).padStart(2, '0')).join(''));

export const keep = (r, at = box()) => { try { at.setItem(keyOf(r.uid, r.student, r.assignment), JSON.stringify(r)); return true; } catch { return false; } };
export const kept = (uid, student, assignment, at = box()) => { try { const r = JSON.parse(at.getItem(keyOf(uid, student, assignment))); return r && r.assignment === assignment ? r : null; } catch { return null; } };
export const drop = (r, at = box()) => { try { at.removeItem(keyOf(r.uid, r.student, r.assignment)); } catch { /* nothing was kept */ } };
/** Everything this sign-in has here, or everything at all when no one is named. */
export const allKept = (uid = '', at = box()) => { try { return Object.keys(at).filter(k => k.startsWith(START + (uid ? uid + '.' : ''))).map(k => { try { return JSON.parse(at.getItem(k)); } catch { return null; } }).filter(Boolean); } catch { return []; } };

/** True when the school was never reached, as opposed to the school saying no. */
export const noSignal = e => (typeof navigator !== 'undefined' && navigator.onLine === false) || /failed to fetch|networkerror|load failed|fetch failed|network (request|connection)|err_internet|can't be reached/i.test(String(e?.message || e || ''));

/** The arguments that send one kept piece. The mark makes it one turning in, however often it is sent. */
export const sendArgs = (r, anyway = false) => ({ p_assignment: r.assignment, p_mark: r.mark, p_said_at: r.pressed, p_said_by: 'browser', p_body: r.body ?? '', p_files: (r.files || []).map(id => ({ id })), p_links: r.links || [], p_note: r.note ?? '', p_seen: r.seen || null, p_anyway: anyway });

/** Sends one that was pressed. Answers { state: 'in' | 'waiting' | 'no', reply, reason }. It stays here unless the school has it. */
export async function sendKept(r, anyway = false, call = a => sb.rpc('submit_work_later', { ...a }), at = box()) {
  let got; try { got = await call(sendArgs(r, anyway)); } catch (e) { got = { error: e }; }
  if (got.error) return noSignal(got.error) ? { state: 'waiting' } : { state: 'no', reason: plainError(got.error) };
  if (got.data?.allowed === false) return { state: 'no', reply: got.data, reason: got.data.reason || 'It was not taken.' };
  drop(r, at);
  return { state: 'in', reply: got.data };
}

/** The two times of work that waited for a signal: what the phone or browser says, beside when the school had it. */
export const saidLine = s => s?.said_at ? `<p class="small">Pressed ${esc(when(s.said_at))}, as said by the ${s.said_by === 'browser' ? 'browser' : 'phone'}. It waited for a signal.</p>` : '';

let going = false;
/** Sends everything pressed and still here, oldest first. Stops at the first that still finds no signal. */
export async function sendWaiting(uid, done = () => {}) {
  if (going) return; going = true;
  try { for (const r of allKept(uid).filter(x => x.pressed && !x.refused).sort((a, b) => a.pressed < b.pressed ? -1 : 1)) { const out = await sendKept(r); if (out.state === 'waiting') break; if (out.state === 'no') keep({ ...r, refused: out.reason, why: out.reply?.why || null }); done(r, out); } }
  finally { going = false; }
}
