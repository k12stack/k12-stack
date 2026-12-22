#!/usr/bin/env node
// Runs the SQL tests, each file in its own throwaway Postgres database. Start it with core/tests/run.sh.
//
// Building a database from every migration takes about 20 seconds, so it is done once. What several files start from is
// kept as a template, and each file gets its own copy of it (a quarter of a second), so no file sees another's changes:
//
//   migrations ── seed.sql ── stacks/tests/fixture.sql        every test but the demo ones, as each file asks
//             └── helpers.sql ── demo.sql ── demo_it.sql ...   *demo.test.sql files, which load the demo district alone
//
// A demo test names the seed files it loads in the \i lines at its top. The longest run of them that another file also
// starts with is loaded once, in that order, into a template; the file then runs without those lines and loads any
// others itself. A \i line further down (loading the demo a second time, say) is part of the test and always runs.
//
// Files run side by side, slowest first by core/tests/sql-times.json. That file only decides order and split: a file it
// doesn't list still runs. Every file runs even after one fails, and the failures are listed together at the end.
import { spawn } from 'node:child_process';
import { existsSync, mkdtempSync, readFileSync, readdirSync, rmSync, writeFileSync } from 'node:fs';
import { availableParallelism, tmpdir } from 'node:os';
import { basename, dirname, join, resolve } from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';

const root = join(dirname(fileURLToPath(import.meta.url)), '..', '..');
const TIMES = 'core/tests/sql-times.json';

// ---------------------------------------------------------------- which files, in what order

export function allFiles(dir = root) {
  const tests = d => existsSync(join(dir, d)) ? readdirSync(join(dir, d)).filter(f => f.endsWith('.test.sql')).sort().map(f => `${d}/${f}`) : [];
  return [...tests('core/tests'), ...tests('stacks/tests'), ...readdirSync(join(dir, 'stacks')).sort().flatMap(s => tests(`stacks/${s}/tests`))];
}

const isDemo = f => f.endsWith('demo.test.sql');
export const slowestFirst = (files, times) => {
  const t = f => times[f] ?? (isDemo(f) ? 120 : 3);          // not timed yet: demo tests are the slow ones
  return [...files].sort((a, b) => t(b) - t(a) || (a < b ? -1 : 1)).map(file => ({ file, t: t(file) }));
};

// Splits the files over n machines so each has about the same work: every file goes to exactly one.
export function shard(files, times, k, n) {
  const parts = Array.from({ length: n }, () => ({ t: 0, files: [] }));
  for (const { file, t } of slowestFirst(files, times)) {
    const least = parts.reduce((a, b) => (b.t < a.t ? b : a));
    least.t += t; least.files.push(file);
  }
  return parts[k - 1].files;
}

// ---------------------------------------------------------------- what each file starts from

// The demo seed files named at the very top of a test, before any other statement.
export function leadingSeeds(sql) {
  const seeds = [];
  for (const line of sql.split('\n')) {
    if (/^\s*(--.*)?$/.test(line)) continue;
    const m = line.match(/^\\i\s+(supabase\/seed\/\S+\.sql)\s*$/);
    if (!m) break;
    seeds.push(m[1]);
  }
  return seeds;
}

// The same file with its first n \i lines blanked, so line numbers in messages still match.
export function withoutSeeds(sql, n) {
  return sql.split('\n').map(l => (n > 0 && l.startsWith('\\i ') ? (n--, '-- (already loaded)') : l)).join('\n');
}

// Which template each file is copied from. A template is the list of files loaded after the migrations.
export function plan(files, read) {
  const starts = new Map(files.map(f => {
    const sql = read(f);
    if (isDemo(f)) return [f, leadingSeeds(sql)];
    // Stack tests get the shared fixture unless they opt out (tests written against core/tests/seed.sql alone).
    const fixture = f.startsWith('stacks/') && !/^-- fixture: none/m.test(sql);
    return [f, ['core/tests/seed.sql', ...(fixture ? ['stacks/tests/fixture.sql'] : [])]];
  }));
  const uses = new Map();                                    // each beginning -> how many demo files start with it
  for (const f of files.filter(isDemo)) for (let i = 1; i <= starts.get(f).length; i++) {
    const k = starts.get(f).slice(0, i).join(' ');
    uses.set(k, (uses.get(k) ?? 0) + 1);
  }
  return new Map(files.map(f => {
    let load = starts.get(f), skip = 0;
    if (isDemo(f)) {
      while (load.length && uses.get(load.join(' ')) < 2) load = load.slice(0, -1);
      skip = load.length;
      load = ['core/tests/helpers.sql', ...load];
    }
    return [f, { load, skip }];
  }));
}

// ---------------------------------------------------------------- running psql

const tmp = () => (tmp.dir ??= mkdtempSync(join(tmpdir(), 'k12-sql-')));

function sh(cmd, args) {
  return new Promise(done => {
    const p = spawn(cmd, args, { cwd: root, stdio: ['ignore', 'pipe', 'pipe'] });
    let out = '';
    p.stdout.on('data', d => { out += d; }); p.stderr.on('data', d => { out += d; });
    p.on('error', e => done({ code: 127, out: `${cmd}: ${e.message}` }));
    p.on('close', code => done({ code: code ?? 1, out }));
  });
}

const quiet = ['already exists, skipping', 'does not exist, skipping', 'has already been granted membership'];

// Fails on any ERROR, on psql's own errors (a \gset that found no row stops the file: a test that stopped early is not
// a test that passed) and on psql's exit status.
export function judge({ code, out }) {
  const lines = out.split('\n').map(l => l.replace(/^psql:.*?:\d+: (NOTICE|ERROR): {2}/, '$1: '))
    .filter(l => l && !quiet.some(q => l.includes(q)));
  return { ok: code === 0 && !lines.some(l => /^(ERROR|FATAL|PANIC)/.test(l) || /^psql:.*?error: /.test(l)), text: lines.join('\n') };
}
async function psql(db, args) {
  return judge(await sh('psql', ['-X', '-q', '-t', '-A', '-o', '/dev/null', '-v', 'ON_ERROR_STOP=1', '-d', db, ...args]));
}
async function must(cmd, args) {
  const r = await sh(cmd, args);
  if (r.code) throw new Error(r.out.trim() || `${cmd} failed`);
  return r.out;
}

// ---------------------------------------------------------------- templates

const prefix = `k12_test_${process.pid}_${Math.random().toString(36).slice(2, 7)}`;
// Seeds and tests both count from today, so a template is only good on the day it was built, in UTC and in Texas.
const day = () => ['UTC', 'America/Chicago'].map(timeZone => new Date().toLocaleDateString('en-CA', { timeZone })).join(' ');

class Template {
  constructor(load, parent) { Object.assign(this, { load, parent, built: null, building: false, error: null, settings: [], session: null }); }
  get fresh() { return !this.building && this.built === day(); }

  async copyTo(db) {
    await must('createdb', ['-T', this.db, db]);
    // Settings made with "alter database" (the demo's encryption key, demo_sis.sql) belong to a database, and copying
    // one leaves them behind.
    if (this.settings.length) await must('psql', ['-X', '-q', '-v', 'ON_ERROR_STOP=1', '-d', 'postgres',
      ...this.settings.flatMap(s => ['-c', `alter database "${db}" set ${s}`])]);
  }

  async build() {
    this.building = true; this.error = null;
    const started = Date.now(), today = day();
    try {
      this.db = `${prefix}_t${Template.count++}`;
      databases.add(this.db);
      if (!this.parent) {
        await must('createdb', [this.db]);
        for (const f of ['core/tests/supabase_stub.sql', ...readdirSync(join(root, 'supabase/migrations')).filter(f => f.endsWith('.sql')).sort().map(f => `supabase/migrations/${f}`)])
          await this.step(f, ['-f', f]);
      } else {
        await this.parent.copyTo(this.db);
        const mine = this.load.slice(this.parent.load.length);
        // A demo test used to load its seeds in its own session, and some leave a session setting behind. Keep those.
        const names = [...new Set(mine.flatMap(f => [...readFileSync(join(root, f), 'utf8').matchAll(/set_config\(\s*'([\w.]+)'/g)].map(m => m[1])))];
        const session = join(tmp(), `${this.db}.sql`);
        await this.step(mine.map(f => basename(f)).join(', '), [
          ...(this.parent.session ? ['-f', this.parent.session] : []), ...mine.flatMap(f => ['-f', f]),
          '-c', `\\o ${session}`,
          '-c', `select format('select set_config(%L, %L, false);', n, current_setting(n, true)) from unnest(array[${names.map(n => `'${n}'`).join(', ')}]::text[]) n where current_setting(n, true) is not null`]);
        if (this.load.some(f => f.startsWith('supabase/seed/'))) {
          if (this.parent.session) writeFileSync(session, readFileSync(this.parent.session, 'utf8') + readFileSync(session, 'utf8'));
          this.session = session;
        }
      }
      // A live server gathers statistics by itself soon after a load, and the longest demo tests take half as long again
      // without them. A copy brings them along. Not for the test district: it is nearly empty until a test fills it, and
      // statistics that say so make those tests slower.
      if (this.load.some(f => f.startsWith('supabase/seed/'))) await this.step('analyze', ['-c', 'analyze']);
      this.settings = (await must('psql', ['-X', '-A', '-t', '-d', 'postgres', '-c',
        `select format('%s = %L', split_part(c, '=', 1), substr(c, position('=' in c) + 1)) from pg_db_role_setting s
           join pg_database d on d.oid = s.setdatabase, unnest(s.setconfig) c where d.datname = '${this.db}' and s.setrole = 0`])).split('\n').filter(Boolean);
      await must('psql', ['-X', '-q', '-d', 'postgres', '-c', `alter database "${this.db}" with allow_connections false`]);  // a copy needs it idle
      this.built = today;
      console.log(`-- ${this.parent ? `loaded ${this.load.slice(this.parent.load.length).map(f => basename(f)).join(', ')}` : 'built the database from every migration'} (${((Date.now() - started) / 1000).toFixed(1)} s)`);
    } catch (e) { this.error = e.message; }
    this.building = false;
  }
  async step(name, args) {
    const r = await psql(this.db, args);
    if (!r.ok) throw new Error(`${name}\n${r.text}`);
  }
}
Template.count = 0;

// The templates the plan needs, each copied from the longest other one it begins with.
function templates(steps) {
  const base = new Template([], null);
  const all = [base], key = l => l.join(' ');
  const want = [...new Map([...steps.values()].map(s => [key(s.load), s.load])).values()].sort((a, b) => a.length - b.length);
  for (const load of want) {
    const parent = all.filter(t => t.load.length < load.length && t.load.every((f, i) => f === load[i])).at(-1) ?? base;
    all.push(new Template(load, parent));
  }
  const byKey = new Map(all.map(t => [key(t.load), t]));
  return s => byKey.get(key(s.load));
}

// ---------------------------------------------------------------- the run

const databases = new Set();
let count = 0;
async function runFile(file, step, template) {
  const db = `${prefix}_${count++}`;
  databases.add(db);
  try {
    await template.copyTo(db);
    let args = ['-f', file];
    if (step.skip) {
      const copy = join(tmp(), `${db}.sql`);
      writeFileSync(copy, withoutSeeds(readFileSync(resolve(root, file), 'utf8'), step.skip));
      args = ['-f', template.session, '-f', copy];
    }
    return await psql(db, args);
  } catch (e) { return { ok: false, text: e.message }; } finally {
    if ((await sh('dropdb', ['--if-exists', db])).code === 0) databases.delete(db);
  }
}

async function main(argv) {
  const times = existsSync(join(root, TIMES)) ? JSON.parse(readFileSync(join(root, TIMES), 'utf8')) : {};
  const flags = argv.filter(a => a.startsWith('--'));
  const unknown = flags.find(f => !['--list', '--save-times'].includes(f));
  if (unknown) throw new Error(`unknown option ${unknown}`);
  let files = argv.filter(a => !a.startsWith('--'));
  const missing = files.filter(f => !existsSync(resolve(root, f)));
  if (missing.length) throw new Error(`no such file: ${missing.join(', ')}`);
  files = files.length ? [...new Set(files)] : allFiles();
  if (process.env.SQL_TEST_SHARD) {
    const [, k, n] = (process.env.SQL_TEST_SHARD.match(/^(\d+)\/(\d+)$/) ?? []).map(Number);
    if (!(k >= 1 && k <= n)) throw new Error(`SQL_TEST_SHARD is "${process.env.SQL_TEST_SHARD}"; it should look like 2/4`);
    files = shard(files, times, k, n);
  }
  if (!files.length) throw new Error('no SQL tests found');
  if (flags.includes('--list')) { console.log(files.join('\n')); return 0; }

  const jobs = Number(process.env.SQL_TEST_JOBS || Math.min(availableParallelism(), 8));
  if (!(jobs >= 1)) throw new Error(`SQL_TEST_JOBS is "${process.env.SQL_TEST_JOBS}"; it should be a number`);
  const steps = plan(files, f => readFileSync(resolve(root, f), 'utf8'));
  const templateOf = templates(steps);
  const waiting = slowestFirst(files, times).map(x => x.file);
  const took = {}, failed = [];
  const started = Date.now();
  console.log(`${files.length} files, ${jobs} at a time.`);

  await new Promise(done => {
    let busy = 0;
    const start = job => { busy++; job().finally(() => { busy--; next(); }); };
    const next = () => {
      while (busy < jobs) {
        // A file whose template could not be built has failed: say so, and go on with the rest.
        for (let i = waiting.length - 1; i >= 0; i--) {
          let t = templateOf(steps.get(waiting[i])); while (t && !t.error) t = t.parent;
          if (t) { const [f] = waiting.splice(i, 1); failed.push(f); t.told ??= !console.log(`\nCOULD NOT LOAD ${t.error}`); }
        }
        const needed = new Set();
        for (const f of waiting) for (let t = templateOf(steps.get(f)); t && !t.fresh; t = t.parent) needed.add(t);
        const build = [...needed].find(t => !t.building && (!t.parent || t.parent.fresh));
        if (build) { start(() => build.build()); continue; }
        const i = waiting.findIndex(f => templateOf(steps.get(f)).fresh);
        if (i < 0) break;
        const [file] = waiting.splice(i, 1);
        start(async () => {
          const t0 = Date.now();
          const r = await runFile(file, steps.get(file), templateOf(steps.get(file)));
          took[file] = (Date.now() - t0) / 1000;
          console.log(`== ${file} (${took[file].toFixed(1)} s)${r.text ? `\n${r.text}` : ''}${r.ok ? '' : `\nFAILED: ${file}`}`);
          if (!r.ok) failed.push(file);
        });
      }
      if (!busy) done();
    };
    next();
  });

  const slow = Object.entries(took).sort((a, b) => b[1] - a[1]).slice(0, 10);
  if (files.length > 10) console.log(`\nSlowest:\n${slow.map(([f, s]) => `  ${s.toFixed(0).padStart(4)} s  ${f}`).join('\n')}`);
  console.log(`\nTook ${((Date.now() - started) / 60000).toFixed(1)} minutes.`);
  if (flags.includes('--save-times')) {
    const keep = Object.fromEntries(Object.entries({ ...times, ...took }).filter(([f]) => existsSync(join(root, f))).sort(([a], [b]) => (a < b ? -1 : 1)).map(([f, s]) => [f, Math.max(1, Math.round(s))]));
    writeFileSync(join(root, TIMES), `${JSON.stringify(keep, null, 1)}\n`);
  }
  if (failed.length || Object.keys(took).length !== files.length) {
    console.log(`FAILED: ${failed.length} of ${files.length} files\n${failed.sort().map(f => `  ${f}`).join('\n')}`);
    return 1;
  }
  console.log(`All SQL tests passed (${files.length} files).`);
  return 0;
}

async function cleanUp() {
  await Promise.all([...databases].map(db => sh('dropdb', ['--if-exists', '--force', db])));
  if (tmp.dir) rmSync(tmp.dir, { recursive: true, force: true });
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  for (const s of ['SIGINT', 'SIGTERM']) process.once(s, async () => { await cleanUp(); process.exit(130); });
  let code = 1;
  try { code = await main(process.argv.slice(2)); } catch (e) { console.error(e.message); }
  await cleanUp();
  process.exitCode = code;
}
