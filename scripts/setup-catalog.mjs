// The database's copy of stacks/start.js: what each stack needs to start by itself.
//   node scripts/setup-catalog.mjs --sql       prints the insert statements, for a new migration
//   node scripts/setup-catalog.mjs --check     fails when the newest migration that carries the catalog differs from stacks/start.js
// A migration that has been applied is never edited: change stacks/start.js, then put --sql in a new one.
import { readFileSync, readdirSync } from 'node:fs';
import START from '../stacks/start.js';
const root = new URL('..', import.meta.url);
const q = v => v == null ? 'null' : "'" + String(v).replace(/'/g, "''") + "'";
const j = v => v == null ? 'null' : q(JSON.stringify(v)) + '::jsonb';
const rows = f => Object.entries(START).flatMap(([app, s]) => f(app, s)).join(',\n');
export const MARK = ['-- setup catalog: begin (from stacks/start.js by scripts/setup-catalog.mjs)', '-- setup catalog: end'];
export function sql() {
  const items = (app, s) => ['needs', 'better', 'later'].flatMap(n => s[n].map(x => [n, x])).map(([n, x], i) => `  (${q(app)}, ${q(x.kind)}, ${q(n)}, ${q(x.why)}, ${i + 1})`);
  return [MARK[0], 'delete from setup_stacks;   -- its items, choices, screens and edges go with it',
    'insert into setup_stacks (app_id, want, win) values', rows((a, s) => [`  (${q(a)}, ${q(s.want)}, ${q(s.win)})`]) + ';',
    'insert into setup_items (app_id, kind, need, why, sort) values', rows(items) + ';',
    'insert into setup_choices (app_id, key, recommend, say, source, sort) values', rows((a, s) => s.settings.map((x, i) => `  (${q(a)}, ${q(x.key)}, ${j(x.recommend)}, ${q(x.say)}, ${q(x.source)}, ${i + 1})`)) + ';',
    'insert into setup_screens (app_id, screen, say, kind) values', rows((a, s) => Object.entries(s.empty).map(([k, x]) => `  (${q(a)}, ${q(k)}, ${q(x.say)}, ${q(x.kind)})`)) + ';',
    'insert into setup_edges (app_id, sort, moment, needs, goes_out, comes_back, then_) values', rows((a, s) => s.edges.map((e, i) => `  (${q(a)}, ${i + 1}, ${q(e.when)}, ${q(e.needs)}, ${q(e.out)}, ${q(e.back)}, ${q(e.then)})`)) + ';',
    MARK[1]].join('\n');
}
if (process.argv[2] === '--sql') console.log(sql());
if (process.argv[2] === '--check') {
  const dir = new URL('supabase/migrations/', root);
  const last = readdirSync(dir).sort().filter(f => readFileSync(new URL(f, dir), 'utf8').includes(MARK[0])).at(-1);
  const text = last ? readFileSync(new URL(last, dir), 'utf8') : '';
  if (!text.includes(sql())) { console.error(`stacks/start.js and ${last || 'the migrations'} differ. Put the output of "node scripts/setup-catalog.mjs --sql" in a new migration.`); process.exit(1); }
  console.log(`The setup catalog in ${last} matches stacks/start.js.`);
}
