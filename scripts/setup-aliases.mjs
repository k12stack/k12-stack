// The words other programs use for our columns, from stacks/file-aliases.json, as the insert a migration carries.
//   node scripts/setup-aliases.mjs           prints it
// Column names only. No file, person or district is in that list.
import { readFileSync } from 'node:fs';
const { every_sheet, one_sheet } = JSON.parse(readFileSync(new URL('../stacks/file-aliases.json', import.meta.url), 'utf8'));
const list = cs => Object.entries(cs).flatMap(([c, hs]) => hs.map(h => [c, h]));
const rows = [...list(every_sheet).map(r => ['*', ...r]), ...Object.entries(one_sheet).flatMap(([k, cs]) => list(cs).map(r => [k, ...r]))];
console.log('delete from setup_aliases;\ninsert into setup_aliases (kind, col, header) values\n' + rows.map(r => `  (${r.map(x => `'${x.replace(/'/g, "''")}'`).join(', ')})`).join(',\n') + '\non conflict do nothing;');
