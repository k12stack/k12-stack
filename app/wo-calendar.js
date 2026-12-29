// The calendar of planned work (0823): a week by technician, or a month. The server sends the days, the people and what is on
// each day ("grid"); this draws it above the sections every described screen has. The phone lists the same by day.
import { esc, num, pill } from './ui.js';

const DAYS = ['Sunday', 'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday'], MONTHS = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
const at = d => new Date(d + 'T12:00:00Z'), iso = d => d.toISOString().slice(0, 10), plus = (d, n) => iso(new Date(+at(d) + n * 864e5));
/** Every day from one to the other. */
export const span = (from, to) => { const out = []; for (let d = from; d <= to; d = plus(d, 1)) out.push(d); return out; };
const link = i => i.what === 'job' ? `#/work_orders/work-orders?ref=${encodeURIComponent(i.ref)}` : i.what === 'upkeep' ? `#/work_orders/assets-and-pm?ref=${encodeURIComponent(i.ref)}` : '#/work_orders/inspections';
const one = (i, who) => `<li><a href="${link(i)}">${i.time ? `<b>${esc(i.time)}</b> ` : ''}${esc(i.title)}</a><span class="small muted">${esc([i.place, who ? i.who || (i.what === 'job' ? 'nobody has it' : '') : ''].filter(Boolean).join(' · '))}</span>${i.status && i.status !== 'Upkeep coming' && i.status !== 'Inspection due' ? pill(i.status, i.tone || '') : ''}</li>`;
const cell = (list, who = false, most = 99) => list.length ? `<ul class="plain">${list.slice(0, most).map(i => one(i, who)).join('')}</ul>${list.length > most ? `<details><summary class="small">${num(list.length - most)} more</summary><ul class="plain">${list.slice(most).map(i => one(i, who)).join('')}</ul></details>` : ''}` : '';
const heading = (d, today) => `${DAYS[at(d).getUTCDay()]}<span class="small muted"> ${MONTHS[at(d).getUTCMonth()]} ${at(d).getUTCDate()}${d === today ? ', today' : ''}</span>`;

export function calendarHtml(j) {
  const g = j.grid; if (!g) return '';
  const go = (ref, words) => `<a class="btn ghost sm" href="#/work_orders/calendar?ref=${encodeURIComponent(ref)}">${words}</a>`, week = g.kind === 'week', days = span(g.from, g.to), on = d => g.items.filter(i => i.day === d);
  const bar = `<div class="toolbar">${go(g.before, week ? 'Week before' : 'Month before')} ${go(g.now, week ? 'This week' : 'This month')} ${go(g.after, week ? 'Week after' : 'Month after')} ${go(g.other, week ? 'Whole month' : 'By the week')}</div>`;
  if (week) {
    const jobs = g.items.filter(i => i.what === 'job'), rest = g.items.filter(i => i.what !== 'job');
    // Someone who has left the team still shows beside the job they had
    const names = new Map(g.people.map(p => [p.id, p.name])); for (const i of jobs) if (i.person && !names.has(i.person) && g.who === 'all') names.set(i.person, i.who || 'Someone else');
    const rows = [...[...names].map(([id, name]) => ({ name, items: names.size === 1 && g.who !== 'all' ? jobs : jobs.filter(i => i.person === id) })), ...(jobs.some(i => !i.person) || g.who === 'none' ? [{ name: 'Nobody has it yet', items: jobs.filter(i => !i.person) }] : []), ...(rest.length ? [{ name: 'Upkeep and inspections', items: rest }] : [])];
    return `${bar}<div class="card wocal"><table><caption class="tsr">Planned work by technician</caption><thead><tr><th scope="col">Who</th>${days.map(d => `<th scope="col" ${d === g.today ? 'class="today"' : ''}>${heading(d, g.today)}</th>`).join('')}</tr></thead>
      <tbody>${rows.map(r => `<tr><th scope="row">${esc(r.name)}</th>${days.map(d => `<td ${d === g.today ? 'class="today"' : ''}>${cell(r.items.filter(i => i.day === d))}</td>`).join('')}</tr>`).join('') || `<tr><td colspan="8">Nothing planned.</td></tr>`}</tbody></table></div>`;
  }
  const first = at(g.from).getUTCDay(), cells = [...Array(first).fill(null), ...days]; while (cells.length % 7) cells.push(null);
  return `${bar}<div class="card wocal month"><table><caption class="tsr">Planned work this month</caption><thead><tr>${DAYS.map(d => `<th scope="col">${d}</th>`).join('')}</tr></thead><tbody>${Array.from({ length: cells.length / 7 }, (_, w) => `<tr>${cells.slice(w * 7, w * 7 + 7).map(d => d
    ? `<td ${d === g.today ? 'class="today"' : ''}><b>${at(d).getUTCDate()}</b>${d === g.today ? ' <span class="small">today</span>' : ''}${cell(on(d), true, 4)}</td>` : '<td></td>').join('')}</tr>`).join('')}</tbody></table></div>`;
}
