// Who has this now? The steps a request goes through, the one it is on, and the person or office that has it.
// One drawing for every kind of request: a repair, tech help, time off, a room, a bus, a purchase. It draws what the server
// says and works nothing out. Its styles are in app/everyday.css.
import './everyday-style.js';
import { esc, pill } from './ui.js';
import { zone } from './today.js';

const AT = { stopped: 'stop', closed: 'stop' };
const SAY = { done: 'Done: ', now: 'Now: ', stop: 'Stopped here: ', next: 'Not yet: ' };
/** The steps. at: the one it is on, counted from 0; as many as there are steps means all of them are done. */
export const track = ({ steps = [], at = 0, state = 'open' }, label = 'Where it stands') => `<ol class="track" aria-label="${esc(label)}">${steps.map((s, i) => {
  const k = i < at ? 'done' : i > at ? 'next' : AT[state] || 'now';
  return `<li class="${k}"${k === 'now' ? ' aria-current="step"' : ''}><span class="track-dot" aria-hidden="true"></span><span class="track-name"><span class="tsr">${SAY[k]}</span>${esc(s)}</span></li>`; }).join('')}</ol>`;

/** Whose turn it is, in a sentence. */
export function whoHas({ who, stage, state }) {
  const s = String(stage || '').trim(), then = s && !/^Given to /.test(s) ? ` ${s}${/[.!?]$/.test(s) ? '' : '.'}` : '';
  if (state === 'you') return `It's your turn.${then}`;
  if (state === 'open' && who) return `${who} has this now.${then || ' It hasn\'t been started yet.'}`;
  return then.trim();
}
/** A day as people say it: today, yesterday, or "Dec 3". */
export function dayWord(at, now = new Date()) {
  if (!at) return '';
  const d = new Date(at), key = x => x.toLocaleDateString('en-CA', { timeZone: zone.tz });
  if (key(d) === key(now)) return 'today';
  if (key(d) === key(new Date(now - 864e5))) return 'yesterday';
  return d.toLocaleDateString('en-US', { timeZone: zone.tz, month: 'short', day: 'numeric', ...(d.getFullYear() === now.getFullYear() ? {} : { year: 'numeric' }) });
}
export const whenSent = ({ submitted, updated }, now = new Date()) => [submitted && `Sent ${dayWord(submitted, now)}`, updated && updated !== submitted && `Last update ${dayWord(updated, now)}`].filter(Boolean).join(' · ');

// The same steps where a screen already has the request's own answer (My tickets, My requests), as 0740 reads them
export const ticketSteps = t => ({ steps: ['Sent', 'Assigned', 'In progress', 'Fixed'], at: /Resolved|Closed/.test(t.status) ? 4 : t.status === 'New' || !t.assignee ? 1 : 2, state: t.waiting_on_me ? 'you' : 'open' });
export const repairSteps = w => ({ steps: ['Sent', 'Assigned', 'In progress', 'Done'], at: w.status === 'Completed' ? 4 : w.assignee ? 2 : 1, state: 'open' });

const WORD = { you: ['Your turn', 'warn'], stopped: ['Not approved', 'bad'], done: ['Done', 'ok'], closed: ['Closed', ''] };
export const stateWord = s => WORD[s]?.[0] || 'In progress';
/** One request, as a card. A finished one is short: its steps are all behind it. */
export function requestCard(r, { prefix = '/' } = {}) {
  const [word, tone] = WORD[r.state] || ['In progress', ''];
  return `<article class="me-req" data-req="${esc(r.key)}" data-state="${esc(r.state)}"><div class="me-reqtop"><h3>${esc(r.title)}</h3>${pill(word, tone)}</div>
    <p class="small muted">${esc([r.kind, r.detail].filter(Boolean).join(' · '))}</p>
    ${r.state === 'done' || r.state === 'closed' ? '' : track(r, `${r.title}: where it stands`)}
    <p class="track-who">${esc(whoHas(r))}</p><p class="track-when small">${esc(whenSent(r))}</p>
    ${r.link ? `<a class="me-reqopen" href="${esc(prefix + r.link)}">Open<span class="sr tsr"> ${esc(r.title)}</span></a>` : ''}</article>`;
}

const GROUPS = [['mine', 'Action needed by me'], ['theirs', 'Waiting on someone else'], ['done', 'Recently completed']];
/** The person's requests, in the three groups the home page has. A request already on the to-do list (the same question from
 *  Technology, say) is left out of the first, so nothing is listed twice. */
export function grouped(items, todos = []) {
  const on = new Set(todos.map(t => String(t.key)));
  const out = { mine: [], theirs: [], done: [] };
  for (const r of items || []) {
    if (r.state === 'you') { if (!on.has(String(r.key))) out.mine.push(r); }
    else out[['done', 'closed', 'stopped'].includes(r.state) ? 'done' : 'theirs'].push(r);
  }
  return out;
}
export const GROUP_NAMES = Object.fromEntries(GROUPS);
