// Need to know in the app (work order 2026-12-10, tasks 3, 3a and 3b): which screens a person's menu shows, the
// superintendent's short menu, and the notice before a protected record. Loaded when a stack is opened, not with
// the first page. Focus only: every server function still checks who may see what.
// The app can be released before migration 0224 is applied. Until then the server cannot answer stack_parts or
// record_notice: no part hides a screen and no notice is shown, so the app works as it did.
import { $, main, esc, rpc, toast, bind, head, card } from './ui.js';
import { stackMenu, holdings, needsOf, noticeClass } from './menu.js';
import RULES from './menu-rules.js';
import { offer } from './download.js';

const ALL = 'k12.allScreens';   // the reader asked for every screen, until the tab closes
const wantsAll = () => sessionStorage.getItem(ALL) === '1';

// The menu for the signed-in person. own: the stack's menuNeeds in the manifest. rolesFn: its menuRoles function.
// staff: a district person is signed in (a renter or a job seeker plays no part, and none is asked of them).
export async function menuFor({ stack, menu, own, rolesFn, staff, view }) {
  const rule = RULES[stack] || {};
  const needs = needsOf(own, rule);
  const asked = Object.values(needs).flat();
  let caps = [], parts = null, roles = [];
  if (asked.some(c => !/^(part|role):/.test(c))) { try { caps = await rpc('my_capabilities', { p_app: stack }); } catch { /* none */ } }
  if (staff) { try { parts = await rpc('stack_parts', { p_stack: stack }); } catch { /* not there yet */ } }
  if (rolesFn && asked.some(c => c.startsWith('role:'))) { try { roles = await rpc(rolesFn); } catch { /* none */ } }
  return stackMenu({ menu, needs, brief: rule.brief, holds: holdings(caps, parts, roles), view, all: wantsAll() });
}

// Under the menu, for a reader only: the way to every screen, and back to the short menu
export const allScreens = m => !m?.reader || !(m.short || wantsAll()) ? ''
  : `<button class="ghost small" id="allscreens" title="You read every screen. The short menu keeps the ones you are likely to open first.">${m.short ? `All screens (${esc(String(m.hidden))} more)` : 'Short menu'}</button>`;
export function wireAllScreens(m, again) {
  $('#allscreens')?.addEventListener('click', () => {
    if (m.short) sessionStorage.setItem(ALL, '1'); else sessionStorage.removeItem(ALL);
    again();
  });
}

// Before a screen that opens a protected record: the district's notice, and a logged yes. True when the notice is
// showing in place of the screen. The server holds the superintendent to it; everyone else is asked here.
export async function noticeFirst(stack, view, again, person) {
  offer(stack, view, person);   // each list offers its download (app/download.js)
  const cls = noticeClass(RULES[stack], view);
  if (!cls) return false;
  let n = null; try { n = await rpc('record_notice', { p_class: cls }); } catch { /* not there yet */ }
  if (!n || n.needs_ack !== true) return false;
  main().innerHTML = head(view) + card(n.title || 'Before you open this record',
    `<p>${esc(n.text || '')}</p><p class="muted small">${esc(n.logged || '')}${n.hours ? ` You will be asked again after ${esc(String(n.hours))} hours.` : ''}</p>
     <form class="row"><button class="primary" id="noticeok" type="button">I understand. Open the screen</button></form>`);
  bind('#noticeok', 'click', async () => {
    try { await rpc('acknowledge_record_notice', { p_class: cls }); await again(); }
    catch (e) { toast(e.message, 'bad'); }
  });
  return true;
}

// The address named a screen this person's menu doesn't have: say so, and don't leave them on another one with no word why.
// all: the stack's whole menu. view: the screen the address names (a slug). shown: the screen they got
export function sayWhy(all, view, shown) {
  const slug = v => v.toLowerCase().replace(/[^a-z0-9]+/g, '-'), name = view && slug(shown) !== view && (all || []).find(v => slug(v) === view);
  if (name && main()?.querySelector('h1')?.textContent.trim().toLowerCase() !== name.toLowerCase()) main()?.insertAdjacentHTML('afterbegin', `<div class="notice">${esc(name)} opens for people whose role here uses it, so this is ${esc(shown)}. If your work needs ${esc(name)}, ask your System Architect.</div>`);
}
