// People leaving (0350): notice, the last day, End access now, and a pause. Shown on Human Resource › Positions and loaded
// with it. The server works out who may, when access ends and what the stacks hear; this only asks and shows.
import { esc, rpc, act, bind, pill, table, card, day, formDialog, openDialog, toast } from './ui.js';
import { unlessRefused } from './parts.js';
import { todayIso } from './today.js';

const strip = s => String(s ?? '').replace(' (demo)', '').replace(' (synthetic)', '');
const list = v => Array.isArray(v) ? v : [];
const inDays = n => n <= 0 ? 'Today' : n === 1 ? 'Tomorrow' : `In ${n} days`;

export async function loadLeaving() {
  const d = await unlessRefused(rpc('people_leaving')); return d?.allowed ? d : null;
}

/** The last day by person, so a position can say its holder is leaving. */
export const lastDays = d => Object.fromEntries(list(d?.leaving).map(p => [p.person, p.last_day]));

export function leavingCards(d) {
  if (!d) return '';
  const can = d.can_act, who = r => `<b>${esc(strip(r.name))}</b><div class="small muted">${esc(r.title || '')}</div>`;
  const cards = [];
  if (list(d.leaving).length) cards.push(card('People leaving', table(d.leaving, [{ h: 'Employee', html: who },
    { h: 'Last day', html: r => `${esc(day(r.last_day))}<div class="small muted">${esc(inDays(r.days_left))}</div>` },
    { h: 'Access ends', html: r => `${esc(r.access_ends_text)}<div class="small muted">${esc(r.reason || '')}${r.notice_date ? `, notice ${esc(day(r.notice_date))}` : ''}</div>` },
    { h: 'Before then', html: r => list(r.flags).map(f => `<div class="small">${esc(f)}</div>`).join('') || '<span class="small muted">Nothing flagged</span>' },
    { h: '', html: r => can ? `<button class="ghost sm" data-move="${r.person}">Change last day</button> <button class="ghost sm" data-stay="${r.person}">They are staying</button>` : '' }], { search: false })));
  if (list(d.paused).length) cards.push(card('Access paused', table(d.paused, [{ h: 'Employee', html: who },
    { h: 'Since', v: r => day(r.since) }, { h: 'Why', html: r => `${esc(r.reason)}<div class="small muted">${esc(strip(r.paused_by || ''))}</div>` },
    { h: '', html: r => can ? `<button class="ghost sm" data-resume="${r.person}">Turn access back on</button>` : '' }], { search: false })));
  if (list(d.left).length) cards.push(card('People who left', table(d.left, [{ h: 'Employee', html: who }, { h: 'Last day', v: r => day(r.last_day) },
    { h: 'Access ended', html: r => `${esc(r.access_ended_text)}${r.how === 'Ended now' ? ` ${pill('Ended now', 'warn')}` : r.how === 'Before 0350' ? ` ${pill('Account was still on', 'warn')}` : ''}` },
    { h: 'Reason', html: r => `${esc(r.reason || '')}${r.note ? `<div class="small muted">${esc(r.note)}</div>` : ''}` }, { h: 'Recorded by', v: r => strip(r.recorded_by || '') },
    { h: 'Checklist', html: r => { const c = r.checklist, n = list(c?.items).filter(i => i.done).length; if (!c) return '';   // 0355
        return `<button class="ghost sm" data-check="${esc(r.person)}">${c.complete ? 'Done' : `${n} of ${c.items.length} done`}</button>`; } }], { search: false })));
  return cards.join('');
}

// What is left to do for someone who left, a line at a time. The server keeps who did each and when.
function checklist(d, person) {
  const r = d.left.find(p => p.person === person), c = r.checklist;
  openDialog(`After ${strip(r.name)} left`, `<ul class="plain">${c.items.map((i, n) => `<li><label class="check"><input type="checkbox" data-line="${n}" ${i.done ? 'checked' : ''} ${d.can_act ? '' : 'disabled'}> ${esc(i.item)}</label>
      <div class="small muted">${esc([i.authority, i.done_by && `Done by ${strip(i.done_by)}`, i.note].filter(Boolean).join(' · '))}</div></li>`).join('')}</ul>
    <p class="small muted">Technology has its own ticket for the accounts and equipment.</p>`, dlg => dlg.querySelectorAll('[data-line]').forEach(x => x.addEventListener('change', async () => {
    try { const a = await rpc('tick_departure_item', { p_checklist: c.id, p_item: +x.dataset.line, p_done: x.checked });
      if (a.allowed === false) throw new Error(a.reason);
      c.items[+x.dataset.line].done = x.checked; c.complete = a.complete; toast(a.complete ? 'Everything on the list is done.' : 'Saved', 'ok');
    } catch (err) { x.checked = !x.checked; toast(err.message, 'bad'); }
  })));
}

const nameOf = (d, id) => strip([...list(d.leaving), ...list(d.paused), ...list(d.left)].find(p => p.person === id)?.name || '');

export function bindLeaving(d) {
  if (!d) return;
  bind('[data-move]', 'click', (e, b) => formDialog(`Change last day: ${nameOf(d, b.dataset.move)}`, [
    { name: 'd', label: 'Last day worked', type: 'date', required: true, min: d.today, value: d.leaving.find(p => p.person === b.dataset.move)?.last_day }],
    'Save', f => act('change_last_day', { p_person: b.dataset.move, p_last_day: f.d }, r => `Saved. Access ends ${r.access_ends_text}.`), 'Payroll is told the new day.'));
  bind('[data-stay]', 'click', (e, b) => formDialog(`${nameOf(d, b.dataset.stay)} is staying`, [], 'Take the notice back',
    () => act('cancel_notice', { p_person: b.dataset.stay }, 'Done. Payroll was told they are staying.'), 'Their access, pay and position go on as they were.'));
  bind('[data-check]', 'click', (e, b) => checklist(d, b.dataset.check));
  bind('[data-resume]', 'click', (e, b) => act('resume_access', { p_person: b.dataset.resume }, 'Access is on again. They sign in as before.'));
}

/** The Leaving form for one person: notice first, then the two buttons that work at once. */
export function leavingForm(person, name, d) {
  const n = esc(strip(name)), hour = d?.ends_hour ?? 24;
  const at = hour === 24 ? 'at midnight at the end of that day' : `at ${hour > 12 ? hour - 12 : hour}:00 ${hour >= 12 ? 'PM' : 'AM'} that day`;
  const today = d?.today || todayIso(), reasons = d?.reasons || ['Resignation', 'Retirement', 'End of contract', 'Non-renewal', 'Termination', 'Other'];
  const had = list(d?.leaving).find(p => p.person === person);
  formDialog(`Leaving: ${strip(name)}`, [
    { name: 'g', label: 'Notice given', type: 'date', value: had?.notice_date || today },
    { name: 'd', label: 'Last day worked', type: 'date', required: true, min: today, value: had?.last_day || '', help: `Access ends ${at}.` },
    { name: 'r', label: 'Reason', type: 'select', options: reasons, value: had?.reason || '' }],
    'Save last day', f => act('record_departure_notice', { p_person: person, p_notice_date: f.g || null, p_last_day: f.d, p_reason: f.r },
      r => `Saved. Access ends ${r.access_ends_text}. Payroll was told.`),
    `Until then nothing changes: they sign in, clock in and are paid as usual. After it, the position opens and their roles and classes end. Nothing they did is deleted.
     <span class="formactions"><button type="button" class="ghost sm" id="lv-pause">Pause access</button> <button type="button" class="ghost sm" id="lv-now">End access now</button></span>`);
  document.querySelector('#lv-now')?.addEventListener('click', () => formDialog(`End access now: ${strip(name)}`, [
    { name: 'r', label: 'Reason', type: 'select', options: ['Termination', ...reasons.filter(r => r !== 'Termination')] },
    { name: 'n', label: 'Note for Human Resources', full: true }],
    'End access now', f => act('end_access_now', { p_person: person, p_reason: f.r, p_note: f.n || null }, `${strip(name)} is signed out everywhere. Payroll was told.`),
    `${n} will be signed out everywhere right away, and today becomes their last day. For a contract employee, pause access until the Board or the hearing process is done: pausing is not a dismissal.`));
  document.querySelector('#lv-pause')?.addEventListener('click', () => formDialog(`Pause access: ${strip(name)}`, [
    { name: 'r', label: 'Why (Human Resources sees this; they do not)', type: 'textarea', required: true, full: true }],
    'Pause access', f => act('pause_access', { p_person: person, p_reason: f.r }, `${strip(name)} can't sign in until you turn access back on.`),
    'For leave during an investigation, or an account someone else may have. They stay employed, keep their position and are paid as usual.'));
}
