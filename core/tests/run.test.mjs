// The SQL test runner (core/tests/run.mjs): every file runs, on one machine or split over several, and each starts from
// what it asks for. These need no database; the runner itself is exercised by every SQL test run.
import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync, readdirSync } from 'node:fs';
import { allFiles, judge, leadingSeeds, plan, shard, withoutSeeds } from './run.mjs';

const root = new URL('../../', import.meta.url);
const files = allFiles();
const read = f => readFileSync(new URL(f, root), 'utf8');

test('every SQL test in the repository is found', () => {
  const found = readdirSync(root, { recursive: true }).map(String)
    .filter(f => f.endsWith('.test.sql') && !/(^|\/)(node_modules|\.git)\//.test(f)).sort();
  assert.deepEqual([...files].sort(), found);
});

test('a split runs every file exactly once, whatever the times file says', () => {
  for (const times of [{}, JSON.parse(read('core/tests/sql-times.json')), { 'core/tests/gone.test.sql': 900 }])
    for (const n of [1, 2, 3, 4, 7]) {
      const parts = Array.from({ length: n }, (_, i) => shard(files, times, i + 1, n));
      assert.deepEqual(parts.flat().sort(), [...files].sort());
    }
});

test('the workflow runs every part of the split, and a release waits for them', () => {
  const yml = read('.github/workflows/test.yml');
  const [, list, ] = yml.match(/part: \[([\d, ]+)\]/);
  const [, n] = yml.match(/SQL_TEST_SHARD: \$\{\{ matrix\.part \}\}\/(\d+)/);
  assert.deepEqual(list.split(',').map(Number), Array.from({ length: Number(n) }, (_, i) => i + 1));
  assert.match(yml, /release:\n\s+needs: \[test, sql, screens, contract, journeys\]/);
});

test('only the seed files at the very top of a demo test come from a template', () => {
  const sql = '-- about\n\n\\i supabase/seed/demo.sql\n\\i supabase/seed/demo_it.sql\nselect 1;\n\\i supabase/seed/demo_it.sql\n';
  assert.deepEqual(leadingSeeds(sql), ['supabase/seed/demo.sql', 'supabase/seed/demo_it.sql']);
  assert.equal(withoutSeeds(sql, 1), '-- about\n\n-- (already loaded)\n\\i supabase/seed/demo_it.sql\nselect 1;\n\\i supabase/seed/demo_it.sql\n');
  assert.deepEqual(leadingSeeds('select 1;\n\\i supabase/seed/demo.sql\n'), []);
});

test('each file starts from what it asks for, in the order it asks', () => {
  const sql = {
    'core/tests/a.test.sql': 'select 1;',
    'stacks/x/tests/b.test.sql': 'select 1;',
    'stacks/x/tests/c.test.sql': '-- fixture: none\nselect 1;',
    'core/tests/one_demo.test.sql': '\\i supabase/seed/demo.sql\n\\i supabase/seed/demo_it.sql\nselect 1;',
    'core/tests/two_demo.test.sql': '\\i supabase/seed/demo.sql\n\\i supabase/seed/demo_it.sql\n\\i supabase/seed/demo_sis.sql\n',
    'core/tests/three_demo.test.sql': '\\i supabase/seed/demo.sql\n\\i supabase/seed/demo.sql\n',
  };
  const p = plan(Object.keys(sql), f => sql[f]);
  const [seed, fixture, helpers, demo, it] = ['core/tests/seed.sql', 'stacks/tests/fixture.sql', 'core/tests/helpers.sql', 'supabase/seed/demo.sql', 'supabase/seed/demo_it.sql'];
  assert.deepEqual([...p.values()], [
    { load: [seed], skip: 0 }, { load: [seed, fixture], skip: 0 }, { load: [seed], skip: 0 },
    { load: [helpers, demo, it], skip: 2 },
    { load: [helpers, demo, it], skip: 2 },          // and loads demo_sis itself: no other file starts that way
    { load: [helpers, demo], skip: 1 },              // and loads the demo a second time itself
  ]);
  // For the real files: what the template holds plus what the file still loads is what it named, in order.
  for (const [f, { load, skip }] of plan(files, read)) if (f.endsWith('demo.test.sql'))
    assert.deepEqual([...load.slice(1), ...leadingSeeds(read(f)).slice(skip)], leadingSeeds(read(f)), f);
});

test('an error anywhere fails the step, even when psql went on', () => {
  assert.ok(judge({ code: 0, out: 'psql:a b.sql:3: NOTICE:  ok - fine\npsql:x.sql:1: NOTICE:  relation "x" already exists, skipping\n' }).ok);
  assert.equal(judge({ code: 0, out: 'psql:a b.sql:3: NOTICE:  ok - fine\n' }).text, 'NOTICE: ok - fine');
  assert.ok(!judge({ code: 0, out: 'psql:a b.sql:3: ERROR:  no\n' }).ok);
  assert.ok(!judge({ code: 0, out: 'psql:a.sql:9: error: no rows returned for \\gset\n' }).ok);
  assert.ok(!judge({ code: 0, out: 'psql: error: connection to server failed\n' }).ok);
  assert.ok(!judge({ code: 3, out: '' }).ok);
});
