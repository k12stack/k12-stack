// The everyday home (Dec 24, 2026): what a person can ask for in one tap, what waits on them, and what waits on someone else.
// Pure drawing and grouping. The server says what this person may ask for (my_processes), which screens they have
// (my_app_areas) and where each request stands (my_request_tracker); nothing here widens any of it.
import { esc } from '../ui.js';
import { requestCard, grouped } from '../progress.js';

const I = p => `<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.75" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">${p}</svg>`;
const ICON = {
  off: I('<rect x="4" y="5" width="16" height="15" rx="2"/><path d="M4 10h16M8 3v4M16 3v4M9 15h6"/>'),
  fix: I('<path d="M14.5 6.5a4 4 0 0 0-5.2 5.2L4 17v3h3l5.3-5.3a4 4 0 0 0 5.2-5.2l-2.6 2.6-2.4-.6-.6-2.4Z"/>'),
  tech: I('<rect x="4" y="5" width="16" height="11" rx="2"/><path d="M2.5 19.5h19"/>'),
  bus: I('<rect x="4" y="4" width="16" height="13" rx="2.5"/><path d="M4 11h16M7.5 17v2.5M16.5 17v2.5M8 14h.01M16 14h.01"/>'),
  pay: I('<rect x="3" y="6" width="18" height="12" rx="2"/><circle cx="12" cy="12" r="2.5"/><path d="M6.5 9.5h.01M17.5 14.5h.01"/>'),
  buy: I('<path d="M4 5h2l2 10h9l2-7H7"/><circle cx="9.5" cy="19" r="1.25"/><circle cx="16.5" cy="19" r="1.25"/>'),
};
/** What each kind of request is called on a button, in everyday words. */
export const ASKS = [
  { key: 'people.absence', name: 'Request time off or a sub', chip: 'Time off or a sub', icon: 'off' },
  { key: 'facilities.request', name: 'Fix something in my room', chip: 'Fix something', icon: 'fix', photo: true },
  { key: 'technology.request', name: 'Tech help', chip: 'Tech help', icon: 'tech' },
  { key: 'transportation.trip', name: 'Ask for a bus or trip', chip: 'Bus or trip', icon: 'bus' },
  { key: 'procurement.requisition', name: 'Buy something', chip: 'Buy something', icon: 'buy', later: true },
];
/** The buttons this person gets: only what the server says they may ask for, and their own pay and leave. all: every kind. */
export function quickActions(procs, { all = false, pay = true } = {}) {
  const may = new Map((procs || []).map(p => [p.key, p]));
  const out = ASKS.filter(a => may.has(a.key) && (all || !a.later)).map(a => ({ ...a, do: `ask:${a.key}`, proc: may.get(a.key) }));
  if (pay) out.push({ name: 'See my leave and pay stubs', chip: 'Leave and pay', icon: 'pay', do: 'go:pay' });
  return out;
}
export const quickHtml = list => !list.length ? '' : `<section class="me-quick" aria-label="Ask for something"><div class="quick">${list.map(a =>
  `<button type="button" class="quick-act" data-do="${esc(a.do)}"><span class="quick-ico">${ICON[a.icon] || ''}</span><span>${esc(a.name)}</span></button>`).join('')}</div></section>`;

const MOST = 4;
/** One group of requests: the first few, and the rest behind one button. */
const group = (id, name, list, empty = '') => !list.length && !empty ? '' : `<section class="me-group" id="g-${id}"><h2>${esc(name)} ${list.length ? `<span class="muted">${list.length}</span>` : ''}</h2>
  ${list.length ? `<div class="me-reqs">${list.slice(0, MOST).map(r => requestCard(r)).join('')}</div>${list.length > MOST ? `<div class="me-reqs" data-rest hidden>${list.slice(MOST).map(r => requestCard(r)).join('')}</div><button type="button" class="ghost" data-more>Show all ${list.length}</button>` : ''}` : `<p class="me-empty">${esc(empty)}</p>`}</section>`;
/** The groups after the to-dos. t: my_request_tracker()'s answer, null while it is on its way, { failed } when it didn't come. */
export function requestsHtml(t, todos, { full = false } = {}) {
  if (!t) return full ? '<p class="loading" role="status">Getting your requests…</p>' : '';
  if (t.failed) return t.missing && !full ? '' : `<div class="notice problem" role="alert"><p>${esc(t.words)}</p><button type="button" class="ghost sm" data-again>Try again</button></div>`;
  if (t.allowed === false) return full ? `<p class="me-empty">${esc(t.reason || '')}</p>` : '';
  const g = grouped(t.items, full ? [] : todos);
  return `${(t.unavailable || []).length ? `<div class="notice">These didn't load just now: ${esc(t.unavailable.map(u => u.label).join(', '))}.</div>` : ''}
    ${full ? group('mine', 'Action needed by me', g.mine) : ''}${group('theirs', 'Waiting on someone else', g.theirs, full ? 'Nothing you asked for is waiting on anyone.' : '')}${group('done', 'Recently completed', g.done)}`;
}
export function wireGroups(root) {
  root.querySelectorAll('[data-more]').forEach(b => b.addEventListener('click', () => { const rest = b.previousElementSibling; rest.hidden = false; b.remove(); rest.querySelector('a')?.focus(); }));
}

/** The room of the person's last repair or tech request, so they don't choose it again. choices: the campuses the stack offers. */
export function lastPlace(items) {
  const r = (items || []).filter(x => /^(facilities\.repairs|technology\.tickets)$/.test(x.source) && x.detail).sort((a, b) => String(b.submitted).localeCompare(String(a.submitted)))[0];
  if (!r) return {};
  const [place, ...room] = r.detail.split(' · ');
  return { place, room: room.join(' · ') };
}
