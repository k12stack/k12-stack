// The browser tab's name for every address in the app, set the moment the address changes (app.js, begin), so the tab, the
// history list and a screen reader never name the page before. A page may say more once it knows more (a job's title).
// Tested in app/tests/titles.test.mjs, which walks every stack's menu.
import { STACK_NAMES, MENUS, ALIASES } from './stacks.js';

const slug = v => v.toLowerCase().replace(/[^a-z0-9]+/g, '-').replace(/-$/, ''), short = n => n.replace(/ Stack$/, '');
const words = v => { const w = v.replace(/-/g, ' '); return w.charAt(0).toUpperCase() + w.slice(1); };
const PORTAL = { family: 'Family page', student: 'Student page', teacher: 'Teacher page', staff: 'Staff sign-in', jobs: 'Jobs', rentals: 'Rent a space', bond: 'Public bond dashboard', finance: 'Spending and budget',
  records: 'Public records requests', board: 'Board agendas and minutes', policies: 'Policies', grievance: 'File a grievance', trustee: 'Trustee page', plans: 'Improvement plans', contractor: 'Contractor page', bids: 'Bids', vendor: 'Vendor page' };
const FIXED = [[/^#?\/?$/, 'Choose a role'], [/^#\/all$/, 'Browse by stack'], [/^#\/start/, 'Sign in'], [/^#\/setup\/new/, 'Start your district'], [/^#\/setup\/lists/, 'Lists to send'], [/^#\/setup/, 'Set up your district'],
  [/^#\/api$/, 'API'], [/^#\/public(?![\w-])/, 'Public bond dashboard'], [/^#\/careers\/profile/, 'My job profile'], [/^#\/careers\/me/, 'My applications'], [/^#\/careers/, 'Job'], [/^#\/reference/, 'Reference'],
  [/^#\/sign\//, 'Sign a document'], [/^#\/verify/, 'Check a signed document'], [/^#\/signatures/, 'Signatures'], [/^#\/accept\//, 'Substitute job'], [/^#\/me\/security/, 'Sign-in security']];

export function titleFor(hash) {
  const at = String(hash || '').split('?')[0], fixed = FIXED.find(([re]) => re.test(at));
  if (fixed) return `${fixed[1]} · K12 Stack`;
  const d = at.match(/^#\/d\/[a-z0-9-]+(?:\/([a-z]+))?/); if (d) return `${PORTAL[d[1]] || 'District pages'} · K12 Stack`;
  const m = at.match(/^#\/([a-z_]+)(?:\/([a-z0-9-]+))?/), id = m && (ALIASES[m[1]] || m[1]), name = STACK_NAMES[id];
  if (!name) return 'K12 Stack';
  const all = [...(MENUS[id] || []), ...Object.keys(MENUS).filter(k => k.startsWith(id + '_')).flatMap(k => MENUS[k])];
  const view = m[2] ? all.find(v => slug(v) === m[2].replace(/-$/, '')) || words(m[2]) : (MENUS[id] || ['Overview'])[0];
  return `${view} · ${short(name)} · K12 Stack`;
}
export const nameTab = title => { document.title = title; };
