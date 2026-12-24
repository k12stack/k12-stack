// What the app asks the database for, checked against what the database has. A screen that calls a function by a name,
// or with a parameter, that no migration made fails for a visitor as a 404; this finds it before the merge.
//   node scripts/contract.mjs <database>   a database built from every migration (CI job "contract" builds one)
//   node scripts/contract.mjs --build      builds a throwaway one first (needs createdb, dropdb and psql, like core/tests/run.sh)
// It reads the code, not a running page, so a name held in a variable is listed as not checked, never passed in silence.
//
// Checked for every call in app/, stacks/*/index.js and the iPhone app's list of functions:
//   - the function is in public, and a browser (anon or authenticated) may run it
//   - every parameter sent is one of its parameters, and every parameter without a default is sent
//   - every table or view read is there, readable by a browser, walled by row level security, with every column named
//   - every edge function called is in supabase/functions
import { execFileSync } from 'node:child_process';
import { existsSync, readFileSync, readdirSync } from 'node:fs';
import { fileURLToPath } from 'node:url';

const root = new URL('..', import.meta.url);

// ---------------------------------------------------------------- reading the code
/** The arguments of a call, as source text, from just after its "(". Strings, templates, comments and brackets are respected. */
export function argsAt(src, i) {
  const out = []; let from = i, depth = 0;
  for (; i < src.length; i++) {
    const c = src[i];
    if (c === "'" || c === '"') { const q = c; for (i++; i < src.length && src[i] !== q; i++) if (src[i] === '\\') i++; continue; }
    if (c === '`') { i = template(src, i); continue; }
    if (c === '/' && src[i + 1] === '/') { i = src.indexOf('\n', i); if (i < 0) break; continue; }
    if (c === '/' && src[i + 1] === '*') { i = src.indexOf('*/', i) + 1; continue; }
    if (c === '/' && /[=(,:?&|!{;[]\s*$/.test(src.slice(Math.max(0, i - 6), i)) || c === '/' && /=>\s*$/.test(src.slice(Math.max(0, i - 6), i))) { let set = false; for (i++; i < src.length && (set || src[i] !== '/'); i++) { if (src[i] === '\\') i++; else if (src[i] === '[') set = true; else if (src[i] === ']') set = false; } continue; }
    if ('([{'.includes(c)) depth++;
    else if (')]}'.includes(c)) { if (!depth) { const last = src.slice(from, i).trim(); if (last) out.push(last); return out; } depth--; }
    else if (c === ',' && !depth) { out.push(src.slice(from, i).trim()); from = i + 1; }
  }
  return out;
}
function template(src, i) {
  for (i++; i < src.length && src[i] !== '`'; i++) {
    if (src[i] === '\\') i++;
    else if (src[i] === '$' && src[i + 1] === '{') { let d = 1; for (i += 2; i < src.length && d; i++) { if (src[i] === '`') i = template(src, i); else if (src[i] === "'" || src[i] === '"') { const q = src[i]; for (i++; src[i] !== q && i < src.length; i++) if (src[i] === '\\') i++; } else if (src[i] === '{') d++; else if (src[i] === '}') d--; } i--; }
  }
  return i;
}
/** The keys of an object written out in the code: { keys, open } where open says a spread or a computed key is in it. */
export function keysOf(text) {
  const inner = text.trim(); if (!inner.startsWith('{')) return null;
  const keys = []; let open = false;
  for (const p of argsAt(inner, 1)) {
    const m = p.replace(/^(\/\/.*\n|\/\*[\s\S]*?\*\/|\s)+/, '').match(/^(?:async\s+)?['"]?([A-Za-z_$][\w$]*)['"]?\s*(?::|$|\()/);
    if (m) keys.push(m[1]); else open = true;
  }
  return { keys, open };
}
const names = text => [...text.matchAll(/(['"`])([a-z][a-z0-9_]*)\1/g)].map(m => m[2]);
const line = (src, i) => src.slice(0, i).split('\n').length;

/** Every call one file makes: [{ kind: 'rpc' | 'table' | 'edge', name, line, keys?, open?, cols? }], and the ones by variable. */
export function callsIn(src) {
  const calls = [], unknown = [];
  // rpc('name', { … }), act('name', { … }, …), sb.rpc(…)
  for (const m of src.matchAll(/(?<![\w$.])(?:sb\.)?(rpc|act)\(|(?<=\bsb\s*)\.(rpc)\(/g)) {
    if (/(function|async)\s+$/.test(src.slice(Math.max(0, m.index - 10), m.index))) continue;
    const args = argsAt(src, m.index + m[0].length), found = names(args[0] || '');
    const direct = /^(['"`])[a-z][a-z0-9_]*\1$/.test(args[0] || ''), either = !direct && /\?/.test(args[0] || '') ? names((args[0]).slice(args[0].indexOf('?'))) : [];
    const list = direct ? found : either;
    if (!list.length) { unknown.push({ line: line(src, m.index), what: (args[0] || '').slice(0, 60) }); continue; }
    const o = args[1] ? keysOf(args[1]) : { keys: [], open: false };
    for (const name of list) calls.push({ kind: 'rpc', name, line: line(src, m.index), keys: o?.keys || [], open: !o || o.open || (either.length > 0) });
  }
  // send('name', { p_… }) and other helpers that hand both on: a name followed by an object of p_ parameters is a call
  for (const m of src.matchAll(/(?<![\w$])(?!(?:rpc|act)\()([\w$]+)\((['"])([a-z][a-z0-9]*(?:_[a-z0-9]+)+)\2,\s*(?=\{\s*(?:p_\w+))/g)) {
    const o = keysOf(argsAt(src, m.index + m[0].length)[0] || ''); if (o) calls.push({ kind: 'rpc', name: m[3], line: line(src, m.index), ...o });
  }
  // sel('table', 'columns', …) from ui.js; a file's own helper of that name draws a menu
  const reads = /import \{[^}]*\bsel\b[^}]*\} from '[^']*ui\.js'/.test(src);
  if (reads) for (const m of src.matchAll(/(?<![\w$.])sel\(/g)) {
    if (/function\s+$/.test(src.slice(Math.max(0, m.index - 10), m.index))) continue;
    const [t, c = "'*'", b = ''] = argsAt(src, m.index + 4);
    if (!/^(['"])[a-z][a-z0-9_]*\1$/.test(t || '')) { unknown.push({ line: line(src, m.index), what: 'sel ' + (t || '').slice(0, 60) }); continue; }
    calls.push({ kind: 'table', name: names(t)[0], line: line(src, m.index), cols: [...columns(c), ...filters(b)] });
  }
  for (const m of src.matchAll(/\bsb\s*\.from\((['"])([a-z][a-z0-9_]*)\1\)([\s\S]{0,40}?)\.select\(/g))
    calls.push({ kind: 'table', name: m[2], line: line(src, m.index), cols: columns(argsAt(src, m.index + m[0].length)[0] || "'*'") });
  for (const m of src.matchAll(/\bcallFunction\((['"])([\w-]+)\1/g)) calls.push({ kind: 'edge', name: m[2], line: line(src, m.index) });
  return { calls, unknown };
}
/** The columns of the table itself in a select list; an embedded table's own list is left out. */
export function columns(text) {
  const m = text.trim().match(/^(['"`])([\s\S]*)\1$/); if (!m || m[2].includes('${')) return [];
  let d = 0, flat = ''; for (const c of m[2]) { if (c === '(') { d++; flat += '('; } else if (c === ')') d--; else if (!d) flat += c; }
  return flat.split(',').map(x => x.trim()).filter(x => x && x !== '*' && !x.includes('(')).map(x => x.replace(/^[\w ]+:(?!:)/, '').replace(/(::|->).*$/, '').trim()).filter(x => /^[a-z_][a-z0-9_]*$/.test(x));
}
const filters = text => [...text.matchAll(/\.(?:eq|neq|gt|gte|lt|lte|in|is|like|ilike|order|contains|overlaps|not)\((['"])([a-z_][a-z0-9_]*)\1/g)].map(m => m[2]);

// ---------------------------------------------------------------- what is wrong
/** db: { functions: { name: [{ args, needs, may }] }, tables: { name: { cols, may, walled } }, edge: [names] } */
export function problems(calls, db) {
  const out = [];
  for (const c of calls) {
    const say = why => out.push(`${c.file}:${c.line} ${c.name}: ${why}`);
    if (c.kind === 'edge') { if (!db.edge.includes(c.name)) say('there is no such edge function in supabase/functions'); continue; }
    if (c.kind === 'table') {
      const t = db.tables[c.name]; if (!t) { say('no migration makes this table or view'); continue; }
      if (!t.may) say('a browser may not read it (no grant)');
      if (!t.walled) say('it has no row level security');
      const gone = [...new Set(c.cols)].filter(x => !t.cols.includes(x)); if (gone.length) say(`it has no column ${gone.join(', ')}`);
      continue;
    }
    const all = db.functions[c.name]; if (!all) { say('no migration makes this function'); continue; }
    if (!all.some(f => f.may)) { say('a browser may not run it (no grant)'); continue; }
    if (all.some(f => f.may && c.keys.every(k => f.args.includes(k)) && (c.open || f.needs.every(k => c.keys.includes(k))))) continue;
    const f = all.find(x => x.may), extra = c.keys.filter(k => !f.args.includes(k)), less = c.open ? [] : f.needs.filter(k => !c.keys.includes(k));
    say([extra.length && `it takes no ${extra.join(', ')}`, less.length && `it needs ${less.join(', ')}`].filter(Boolean).join('; ') || 'no version of it takes these parameters');
  }
  return out;
}

// ---------------------------------------------------------------- the database
export function catalog(db) {
  const q = sql => JSON.parse(execFileSync('psql', ['-X', '-At', '-d', db, '-c', sql], { encoding: 'utf8', maxBuffer: 1 << 28 }).trim() || '{}');
  const may = (what, x, p) => `(has_${what}_privilege('anon', ${x}, '${p}') or has_${what}_privilege('authenticated', ${x}, '${p}'))`;
  return {
    functions: q(`select json_object_agg(proname, f) from (select p.proname, json_agg(json_build_object('may', ${may('function', 'p.oid', 'execute')},
        'args', coalesce(to_json(p.proargnames[1:p.pronargs]), '[]'), 'needs', coalesce(to_json(p.proargnames[1:p.pronargs - p.pronargdefaults]), '[]'))) as f
      from pg_proc p where p.pronamespace = 'public'::regnamespace group by 1) x`),
    // a view with security_invoker reads its tables as the person; one without is walled by its own words, so it is listed as it is
    tables: q(`select json_object_agg(relname, json_build_object('may', ${may('table', 'c.oid', 'select')} or ${may('any_column', 'c.oid', 'select')}, 'walled', c.relkind in ('v', 'm') or c.relrowsecurity,
        'cols', (select json_agg(attname) from pg_attribute a where a.attrelid = c.oid and a.attnum > 0 and not a.attisdropped)))
      from pg_class c where c.relnamespace = 'public'::regnamespace and c.relkind in ('r', 'v', 'm', 'p')`),
    edge: readdirSync(new URL('supabase/functions/', root), { withFileTypes: true }).filter(d => d.isDirectory() && !d.name.startsWith('_')).map(d => d.name),
  };
}
export function clientFiles() {
  const js = d => existsSync(new URL(d, root)) ? readdirSync(new URL(d, root)).filter(f => f.endsWith('.js')).map(f => d + f) : [];
  return [...js('app/'), ...js('app/pages/'), ...js('app/me/'), ...readdirSync(new URL('stacks/', root), { withFileTypes: true }).filter(d => d.isDirectory()).flatMap(d => js(`stacks/${d.name}/`))];
}
export function clientCalls() {
  const calls = [], unknown = [];
  // the iPhone app's functions are one list, checked by name (its tests check what it sends)
  const swift = 'ios/Packages/K12StackCore/Sources/K12StackCore/Server.swift';
  if (existsSync(new URL(swift, root))) { const all = readFileSync(new URL(swift, root), 'utf8'), src = all.slice(0, all.indexOf('\n}')); for (const m of src.matchAll(/^    case ([a-z][a-z0-9_]*)\s*$/gm)) calls.push({ kind: 'rpc', name: m[1], line: line(src, m.index), keys: [], open: true, file: swift }); }
  for (const file of clientFiles()) { const r = callsIn(readFileSync(new URL(file, root), 'utf8')); calls.push(...r.calls.map(c => ({ ...c, file }))); unknown.push(...r.unknown.map(u => ({ ...u, file }))); }
  return { calls, unknown };
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  let db = process.argv[2], made = null;
  if (!db) { console.error('Usage: node scripts/contract.mjs <database> | --build'); process.exit(2); }
  if (db === '--build') {
    db = made = 'k12_contract_' + process.pid; execFileSync('createdb', [db]);
    const files = ['core/tests/supabase_stub.sql', ...readdirSync(new URL('supabase/migrations/', root)).filter(f => f.endsWith('.sql')).sort().map(f => 'supabase/migrations/' + f)];
    // each in a session of its own, as they are applied: a file's own helpers (pg_temp.swap) end with it
    for (const f of files) execFileSync('psql', ['-X', '-q', '-v', 'ON_ERROR_STOP=1', '-d', db, '-f', f], { cwd: fileURLToPath(root), stdio: ['ignore', 'ignore', 'pipe'], maxBuffer: 1 << 28, env: { ...process.env, PGOPTIONS: '-c client_min_messages=warning' } });
  }
  try {
    const { calls, unknown } = clientCalls(), bad = problems(calls, catalog(db)), n = k => new Set(calls.filter(c => c.kind === k).map(c => c.name)).size;
    console.log(`${calls.length} calls in ${clientFiles().length} files: ${n('rpc')} functions, ${n('table')} tables and views, ${n('edge')} edge functions.`);
    console.log(`${unknown.length} more name what they call in a variable, and are not checked here.`);
    if (process.argv.includes('--list')) unknown.forEach(u => console.log(`  ${u.file}:${u.line} ${u.what}`));
    if (bad.length) { console.error(`\n${bad.length} do not match the database:\n  ${bad.join('\n  ')}`); process.exitCode = 1; } else console.log('Every one matches the database.');
  } finally { if (made) execFileSync('dropdb', [made]); }
}
