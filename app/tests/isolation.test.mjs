// A stack's screens load only when it is opened, and stacks don't import each other's screens
// (work order 2026-12-01, task 7).
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync, readdirSync } from 'node:fs';
import M from '../../stacks/manifest.js';

const root = new URL('../../', import.meta.url);
const read = p => readFileSync(new URL(p, root), 'utf8');

test('app.js loads no stack screen up front', () => {
  const src = read('app/app.js');
  assert.doesNotMatch(src, /^import [^;]* from '\.\/pages\//m, 'no static import from ./pages/');
  assert.doesNotMatch(src, /^import [^;]* from '\.\/(careers|portal)\.js'/m, 'careers and portals load on their own routes');
});

test('a page file imports only its own stack\'s pages, or Core\'s', () => {
  const owner = new Map();
  for (const s of [M.core, ...M.stacks]) for (const p of s.pages || []) owner.set(p, s.id);
  const core = new Set(M.core.pages);
  for (const f of readdirSync(new URL('app/pages/', root)).filter(f => f.endsWith('.js'))) {
    const p = 'app/pages/' + f, mine = owner.get(p);
    assert.ok(mine, `${p} belongs to a stack in stacks/manifest.js`);
    for (const m of read(p).matchAll(/(?:from |import\()\s*'\.\/([\w-]+\.js)'/g)) {
      const dep = 'app/pages/' + m[1];
      assert.ok(owner.get(dep) === mine || core.has(dep), `${p} (${mine}) imports ${dep} (${owner.get(dep)})`);
    }
  }
});

test('every mount points at a real export', async () => {
  const { register } = await import('node:module');
  register('../../stacks/tests/browser-imports.mjs', import.meta.url);
  for (const s of [M.core, ...M.stacks]) for (const m of s.mounts || []) {
    const mod = await import(new URL(m.from, root));
    assert.equal(typeof mod[m.export], 'function', `${s.id} › ${m.view}: ${m.from} exports ${m.export}`);
  }
});
