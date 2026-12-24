// The family portal: the devices, books and materials a student has from the district (0378). What was lost or damaged
// shows without an amount: nothing is charged here.
import { partFailed } from './parts.js';
export async function itemsCard(box, { rpc, esc, day, pill }) {
  if (!box) return;
  let r; try { r = await rpc('my_student_items'); } catch (e) { return partFailed(box, e, () => itemsCard(box, { rpc, esc, day, pill }), 'Devices and books from school'); }
  const kids = r?.students || [];
  if (!r?.allowed || !kids.length) { if (box.querySelector?.('[data-redo]')) box.innerHTML = ''; return; }
  box.innerHTML = `<section class="card famcard"><div class="cardhead"><h2>Devices and books from school</h2></div>
    ${kids.map(k => `<div class="gradeclass"><h3>${esc(k.name)}</h3>${k.leaving && k.items.length ? '<p class="small bad">Please return these to the campus office.</p>' : ''}
      ${k.items.length ? `<table class="worktable"><thead><tr><th scope="col">Item</th><th scope="col">Due back</th></tr></thead><tbody>${k.items.map(x => `<tr><td>${esc(x.name)}${x.qty > 1 ? ` × ${esc(x.qty)}` : ''}<div class="small muted">${esc(x.code)}${x.accessories?.length ? ` · with <span data-own>${esc(x.accessories.join(', '))}</span>` : ''}</div></td>
        <td class="small">${x.due_on ? (x.overdue ? pill(`Was due ${day(x.due_on)}`, 'bad') : esc(day(x.due_on))) : 'No date set'}</td></tr>`).join('')}</tbody></table>` : '<p class="small">Nothing is out now.</p>'}
      ${k.lost.map(x => `<p class="small">${esc(x.name)}: recorded as ${esc(x.kind.toLowerCase())} on ${esc(day(x.on))}. Ask the campus office if that looks wrong.</p>`).join('')}</div>`).join('')}</section>`;
}
