// The stack list the app uses, derived from stacks/manifest.js. Change stacks there, not here.
// `id` matches demo_personas.stack. Stacks that are not live show as coming soon and don't open.
import M from '../stacks/manifest.js';

export const MANIFEST = M;
export const CORE = M.core;
export const CHIEFS = M.chiefs;
// The groupings the launcher and k12stack.org both show stacks under, in order.
export const GROUPS = M.groups;
export const OPERATIONS = M.stacks.map(s => ({ ...s, live: s.status === 'live' }));
export const STACK_NAMES = Object.fromEntries([CORE, ...OPERATIONS].map(s => [s.id, s.name]));
// Old links, e.g. the Purchasing Stack is part of the Business and Finance Stack now
export const ALIASES = M.aliases;
// The office a stack is suggested to sit under at setup. A district's real answer comes from the server
// (stack_chiefs(), which reads its own org chart); this is only the fallback before a district has placed it.
export const defaultChiefOf = id => CHIEFS.find(c => c.id === OPERATIONS.find(s => s.id === id)?.defaultChief);

// Screens in each stack, in menu order. Variants: the renter sees only the renter portal, and so on.
const VARIANT = { renter: 'facility_rentals_renter', employee: 'hr_employee', sub: 'campus_sub' };
export const MENUS = { core: CORE.menus.default };
for (const s of M.stacks) {
  if (s.menus.default.length) MENUS[s.id] = s.menus.default;
  for (const [k, v] of Object.entries(s.menus)) if (k !== 'default') MENUS[VARIANT[k]] = v;
}
// Screens that need a permission; people without it don't see them in the menu
export const MENU_NEEDS = Object.fromEntries(M.stacks.filter(s => Object.keys(s.menuNeeds).length).map(s => [s.id, s.menuNeeds]));
// What each stack can bulk load (Core can load everything)
export const IMPORT_KINDS = Object.fromEntries(M.stacks.filter(s => s.importKinds.length).map(s => [s.id, s.importKinds]));
