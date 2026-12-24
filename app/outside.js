// What a class page, a piece of work or a quiz opens outside K12 Stack: an outside tool (0694) or a live class (0695). The server lists the
// doors and says why one is shut; a press asks it again, and only then is there an address. Drawn the same for students and teachers.
import { esc, rpc, toast } from './ui.js';
import { openTool } from './cloud.js';

const list = v => Array.isArray(v) ? v : [];
/** The rows of a list, without a frame of their own. */
export const doorRows = doors => list(doors).map(d => `<li><div class="what"><h3 data-own>${esc(d.title)}</h3><p class="small muted">${esc(d.line || '')}</p>${d.why ? `<p class="small">${esc(d.why)}</p>` : ''}</div>${
  d.call && !d.why ? `<button type="button" class="primary sm" data-door="${esc(JSON.stringify([d.call, d.args]))}" aria-label="${esc(`${d.label}: ${d.title}`)}">${esc(d.label)}</button>` : ''}</li>`).join('');
export const doorCard = (doors, title = 'Live class and tools') => list(doors).length ? `<section class="card"><h2>${esc(title)}</h2><ul class="uitems">${doorRows(doors)}</ul></section>` : '';

const MAY = ['lti_begin_launch', 'join_class_meeting'];
export async function openDoor(call, args) {
  if (!MAY.includes(call)) return;
  try { openTool(await rpc(call, args)); } catch (e) { toast(e.message, 'bad'); }
}
export function bindDoors(root) {
  root.querySelectorAll('[data-door]').forEach(b => b.addEventListener('click', async () => { b.disabled = true; await openDoor(...JSON.parse(b.dataset.door)); b.disabled = false; }));
}
