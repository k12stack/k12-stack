// The stack contract (work order 2026-12-01, task 5). Every live stack in stacks/manifest.js must have:
//   1. its folders, each with a README.md and a tests/ folder holding at least one .test.sql
//   2. its page files, which together define a screen for every view in its menus (Import, Settings and Signatures are shared)
//   3. demo data: its seed files exist, scripts/load-demo.sh loads them, and a seed adds a demo persona for it
//   4. a walk in the app smoke test (app/tests/smoke.mjs walks every live stack in the manifest)
//   5. its database modules registered in a migration, and no module claimed by two stacks
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync, existsSync, readdirSync } from 'node:fs';
import { register } from 'node:module';
import M from '../manifest.js';

register('./browser-imports.mjs', import.meta.url);

const root = new URL('../../', import.meta.url);
const read = p => readFileSync(new URL(p, root), 'utf8');
const has = p => existsSync(new URL(p, root));
const live = M.stacks.filter(s => s.status === 'live');
const migrations = readdirSync(new URL('supabase/migrations/', root)).map(f => read('supabase/migrations/' + f)).join('\n');
const loadDemo = read('scripts/load-demo.sh');
const smoke = read('app/tests/smoke.mjs');
const SHARED = new Set(['Import', 'Settings', 'Signatures']);

for (const s of live) {
  test(`${s.id}: folders, README and SQL tests`, () => {
    assert.ok(s.folders.length, 'lists at least one folder');
    for (const f of s.folders) {
      assert.ok(has(`${f}/README.md`), `${f}/README.md`);
      const t = `${f}/tests/`;
      assert.ok(has(t) && readdirSync(new URL(t, root)).some(x => x.endsWith('.test.sql')), `${t} has a .test.sql`);
    }
  });

  test(`${s.id}: a screen for every menu view`, async () => {
    // The screens the app really loads for this stack: pagesFor() reads the manifest's pages and mounts.
    const { pagesFor } = await import(new URL('app/app.js', root));
    const views = new Set(Object.entries(await pagesFor(s.id)).filter(([, f]) => typeof f === 'function').map(([v]) => v));
    for (const v of Object.values(s.menus).flat()) if (!SHARED.has(v)) assert.ok(views.has(v), `no screen for "${v}"`);
    for (const p of s.pages) assert.ok(has(p), p);
  });

  test(`${s.id}: demo data`, () => {
    assert.ok(s.seeds.length, 'lists at least one seed file');
    for (const f of s.seeds) {
      assert.ok(has(`supabase/seed/${f}`), f);
      assert.ok(loadDemo.includes(f), `scripts/load-demo.sh loads ${f}`);
    }
    const seeds = s.seeds.map(f => read(`supabase/seed/${f}`)).join('\n');
    assert.match(seeds, new RegExp(`demo_personas[\\s\\S]*?'${s.id}'`), 'a seed adds a demo persona for this stack');
  });

  test(`${s.id}: walked in the app smoke test`, () => {
    // smoke.mjs opens every screen of every live stack in the manifest
    assert.match(smoke, /stacks\/manifest\.js/, 'app/tests/smoke.mjs reads its stack list from the manifest');
    assert.match(smoke, /status === 'live'/, 'and walks every live stack');
  });
}

test('every database module is registered and belongs to one stack', () => {
  const seen = new Map();
  for (const s of M.stacks) for (const d of s.dbModules) {
    assert.ok(!seen.has(d), `${d} is claimed by ${seen.get(d)} and ${s.id}`);
    seen.set(d, s.id);
    assert.match(migrations, new RegExp(`insert into stacks[^;]*'${d}'`, 'i'), `${d} is inserted into stacks by a migration`);
  }
});
