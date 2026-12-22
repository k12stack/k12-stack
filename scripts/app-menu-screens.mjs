// Every screen on a stack's website menu, with who the website's menu shows it to (stacks/manifest.js and
// app/menu-rules.js), as the rows of app_menu_screens (migration 0281). The phone's own screens use these rows
// through _app_menu_may, so a phone menu follows the website's. The shared screens (Settings, Import, Signatures,
// Setup) have their own list (0278). app/tests/parity.test.mjs compares the migration with this output.
//   node scripts/app-menu-screens.mjs          prints the insert
import manifest from '../stacks/manifest.js';
import RULES from '../app/menu-rules.js';

const SHARED = new Set(['Settings', 'Import', 'Signatures', 'Setup']);
const list = (x) => (x == null ? [] : Array.isArray(x) ? x : [x]);
const cap = (n) => (/^(part|role|menu):/.test(n) ? n : 'cap:' + n);

export function menuScreens() {
  const rows = [];
  for (const s of manifest.stacks) {
    for (const [menu, screens] of Object.entries(s.menus || {})) {
      for (const screen of screens) {
        if (SHARED.has(screen) || rows.some((r) => r.stack === s.id && r.screen === screen)) continue;
        const needs = [...list(RULES[s.id]?.needs?.[screen]), ...list(s.menuNeeds?.[screen]).map(cap)];
        if (menu !== 'default') needs.push('menu:' + menu);
        rows.push({ stack: s.id, screen, needs });
      }
    }
  }
  return rows;
}

const q = (s) => "'" + s.replace(/'/g, "''") + "'";
export const insertSql = () => 'insert into app_menu_screens (stack, screen, needs) values\n' +
  menuScreens().map((r) => `  (${q(r.stack)}, ${q(r.screen)}, array[${r.needs.map(q).join(', ')}]::text[])`).join(',\n') + ';';

if (process.argv[1] && import.meta.url.endsWith(process.argv[1].split('/').pop())) console.log(insertSql());
