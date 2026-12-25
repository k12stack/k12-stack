// Need to know in the app (work order 2026-12-10, tasks 3, 3a and 3b): which screens a person's menu shows, the
// superintendent's short menu, and the notice before a protected record. Loaded when a stack is opened, not with
// the first page. Focus only: every server function still checks who may see what.
// A protected record never opens without its notice: when the server can't be asked for it, the screen says so and stops
// there (Dec 24). A menu that couldn't be read stays whole, because hiding a screen is only for focus.
import * as tiers from './tiers.js';
import { $, main, esc, rpc, bind, head, card, problem, toast } from './ui.js';
import { partFailed } from './parts.js';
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
  // A failure isn't an answer: a screen whose permission couldn't be asked about stays on the menu, and the server still checks it
  const unknown = re => { for (const v of Object.keys(needs)) if ([].concat(needs[v]).some(c => re.test(c))) delete needs[v]; };
  if (asked.some(c => !/^(part|role):/.test(c))) { try { caps = await rpc('my_capabilities', { p_app: stack }); } catch (e) { if (e.kind !== 'denied') unknown(/^(?!part:|role:)/); } }
  if (staff) { try { parts = await rpc('stack_parts', { p_stack: stack }); } catch { /* not there yet */ } }
  if (rolesFn && asked.some(c => c.startsWith('role:'))) { try { roles = await rpc(rolesFn); } catch (e) { if (e.kind !== 'denied') unknown(/^role:/); } }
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
// showing in place of the screen, or when the notice couldn't be read, so the record isn't opened. The server holds the superintendent to it; everyone else is asked here.
export async function noticeFirst(stack, view, again, person) {
  offer(stack, view, person);   // each list offers its download (app/download.js)
  const cls = noticeClass(RULES[stack], view);
  if (!cls) return false;
  const stop = e => { main().innerHTML = head(view) + '<div id="noticestop"></div>'; partFailed($('#noticestop'), e, again); return true; };
  let n; try { n = await rpc('record_notice', { p_class: cls }); }
  catch (e) { if (e.kind !== 'denied') return stop(e); main().innerHTML = head(view) + problem(e); return true; }
  if (typeof n?.needs_ack !== 'boolean') return stop(null);   // no plain yes or no: not opened
  if (!n.needs_ack) return false;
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
  if (name && main()?.querySelector('h1')?.textContent.trim().toLowerCase() !== name.toLowerCase()) main()?.insertAdjacentHTML('afterbegin', `<div class="notice">This is ${esc(shown)}. ${esc(name)} opens for people who use it in their work. If you need it, ask your district admin.</div>`);
}

// Who starts on the everyday choices, and which screens come first on a long menu (app/app.js draws them)
export { tiers };
