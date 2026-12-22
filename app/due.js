// How close a piece of work is to its due date, the same rule as the phone's DueStatus (K12StackCore/DueColors.swift).
// Thomas, Dec 22: "If a task is past due it should have a red hue to the edge of the glass cards. Yellow if they are
// due within 24 hours and green if they have time to do." Every color comes with its word, so nothing rests on color
// alone; work with no due date has neither. Loaded with the screens that use it (the App's to-dos, Work orders, IT
// tickets), never with the first page (app/tests/budget.test.mjs).

export const WORDS = { past: 'Past due', soon: 'Due soon', on: 'On track' };
const MARKS = { past: '!', soon: '◷', on: '✓' };
const DAY = 864e5;
const MONTHS = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

// Minutes a time zone is ahead of UTC at a moment (Chicago in December: -360).
function offset(ms, timeZone) {
  const p = Object.fromEntries(new Intl.DateTimeFormat('en-US', { timeZone, hourCycle: 'h23', year: 'numeric', month: '2-digit', day: '2-digit',
    hour: '2-digit', minute: '2-digit', second: '2-digit' }).formatToParts(new Date(ms)).map(x => [x.type, x.value]));
  return Math.round((Date.UTC(+p.year, +p.month - 1, +p.day, +p.hour % 24, +p.minute, +p.second) - ms) / 6e4);
}

// The moment a due runs out. A day alone (2026-12-22) is the whole of that day in the district's time zone, so it runs
// out when the next day begins there. A full time (2026-12-22T15:00:00Z) is that moment. Null when there is none.
export function deadline(due, timeZone) {
  const text = String(due ?? '').trim();
  if (!text) return null;
  const m = text.match(/^(\d{4})-(\d{2})-(\d{2})$/);
  if (m) {
    const [y, mo, d] = [+m[1], +m[2], +m[3]];
    const day = new Date(Date.UTC(y, mo - 1, d));
    if (day.getUTCFullYear() !== y || day.getUTCMonth() !== mo - 1 || day.getUTCDate() !== d) return null;   // February 30
    const next = Date.UTC(y, mo - 1, d + 1);
    let zone = timeZone;
    try { offset(next, zone); } catch { zone = undefined; }
    if (!zone) return new Date(next + new Date(next).getTimezoneOffset() * 6e4);   // the browser's own zone
    let at = next - offset(next, zone) * 6e4;
    at = next - offset(at, zone) * 6e4;   // once more, for a day the clocks change
    return new Date(at);
  }
  const t = Date.parse(text.replace(' ', 'T').replace(/([+-]\d\d)$/, '$1:00'));
  return Number.isNaN(t) ? null : new Date(t);
}

// 'past' once the deadline has come, 'soon' when it comes within the next 24 hours (24 hours exactly counts as soon),
// 'on' when it is further off, null with no due.
export function dueStatus(due, { now = Date.now(), timeZone } = {}) {
  const end = deadline(due, timeZone);
  if (!end) return null;
  const left = end.getTime() - Number(now);
  return left <= 0 ? 'past' : left <= DAY ? 'soon' : 'on';
}

// "Past due · Dec 20"; the word alone for a full time; null with no status.
export function dueLabel(status, due) {
  if (!status) return null;
  const m = String(due ?? '').match(/^(\d{4})-(\d{2})-(\d{2})$/);
  return m ? `${WORDS[status]} · ${MONTHS[+m[2] - 1]} ${+m[3]}` : WORDS[status];
}

// The class that puts the color on a card's or a row's left edge.
export const dueClass = status => status ? `due due-${status}` : '';

// The word, with a shape as well as a color.
export const dueWord = (status, due) => status
  ? `<span class="due-word due-${status}"><span aria-hidden="true">${MARKS[status]}</span> ${dueLabel(status, due)}</span>` : '';

// The styles, added once when a screen that shows due colors is opened. Increase Contrast: a wider, solid edge.
export function dueStyles(doc = typeof document === 'undefined' ? null : document) {
  if (!doc || doc.getElementById('k12-due')) return;
  const s = doc.createElement('style');
  s.id = 'k12-due';
  s.textContent = `.due-past{--due:var(--danger)}.due-soon{--due:var(--warning)}.due-on{--due:var(--success)}
.due.me-todo{border-left:4px solid var(--due);padding-left:10px;box-shadow:inset 10px 0 12px -10px var(--due)}
tr.due>td:first-child{box-shadow:inset 4px 0 0 var(--due)}
.due-word,.me-todo .due-word{display:inline-block;width:auto;margin-top:2px;padding:0 8px;border:1px solid var(--due);border-radius:999px;font-size:12px;line-height:20px;font-weight:600;color:var(--ink,inherit);background:color-mix(in srgb,var(--due) 14%,transparent)}
.due-word>span,.me-todo .due-word>span{display:inline;color:var(--due)}
@media (prefers-contrast:more){.due.me-todo{border-left-width:6px;box-shadow:none}tr.due>td:first-child{box-shadow:inset 6px 0 0 var(--due)}.due-word{border-width:2px;background:none}}`;
  doc.head.appendChild(s);
}
