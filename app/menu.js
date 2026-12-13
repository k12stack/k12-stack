// The menu a person sees in a stack (work order 2026-12-10, tasks 3 and 3a). Pure functions: no server, no page.
// Focus only. The server checks every read and write; a screen left off a menu is not a screen locked.
// The rules are in app/menu-rules.js and stacks/manifest.js (menuNeeds); app/need-to-know.js asks the server and draws.
const slug = s => s.toLowerCase().replace(/[^a-z0-9]+/g, '-');   // as app.js names a screen in the address

// A stack's needs: the manifest's own (capabilities, its own roles) and the parts the menu rules add beside them
export const needsOf = (own, rule) => ({ ...(own || {}), ...((rule && rule.needs) || {}) });

// How many screens a reader's short menu has when the stack names none of its own (brief in app/menu-rules.js)
const SHORT = 4;

// What a person holds, in the words the needs use:
//   a capability          "technology.network.view"   from my_capabilities(stack)
//   "part:<part>"         the part they play in the stack, from stack_parts(stack): reader, cabinet, counsel, staff,
//                         manager, head, chief, work:<department>
//   "role:<role>"         a role the stack names itself, from its menuRoles function (Elevate)
// parts that is not a list means the server could not say (the app can be released before the database function
// exists): partsKnown is false and no part hides a screen, so the menu stays as it was.
export function holdings(capabilities, parts, roles) {
  const list = x => (Array.isArray(x) ? x : []);
  const held = [...list(capabilities), ...list(parts).map(p => 'part:' + p), ...list(roles).map(r => 'role:' + r)];
  held.partsKnown = Array.isArray(parts);
  return held;
}

// menu: the stack's screens in order. needs: needsOf(). brief: the reader's short menu.
// view: the screen the address names (a slug). all: the reader asked for every screen.
export function stackMenu({ menu, needs = {}, brief = null, holds = [], view = null, all = false }) {
  const reader = holds.includes('part:reader');
  if (!reader) {
    const has = c => holds.includes(c) || (c.startsWith('part:') && holds.partsKnown === false);
    return { menu: menu.filter(v => !needs[v] || [].concat(needs[v]).some(has)), reader, short: false, hidden: 0 };
  }
  // A reader (the superintendent) reads every screen, so no part is asked; the short menu is for focus.
  if (all) return { menu, reader, short: false, hidden: 0 };
  const own = (brief || []).filter(v => menu.includes(v));
  const keep = own.length ? own : menu.slice(0, SHORT);
  const named = view && menu.find(v => slug(v) === view);
  const shown = menu.filter(v => keep.includes(v) || v === named);
  return { menu: shown, reader, short: shown.length < menu.length, hidden: menu.length - shown.length };
}

// The class of protected record a screen opens ("student" or "health"), or null. rule: the stack's entry in app/menu-rules.js
export function noticeClass(rule, view) {
  return (rule && rule.notice && rule.notice[view]) || null;
}
