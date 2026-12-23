// The stack manifest is the one description of every stack (work order 2026-12-01, task 1).
// This checks its shape, so every reader of it (app, docs, website, catalog test) can trust it.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import M from '../manifest.js';

const ARR = ['modules', 'importKinds', 'folders', 'dbModules', 'pages', 'seeds', 'demoRoles'];
const STR = ['id', 'name', 'tag', 'blurb', 'group', 'status', 'defaultChief', 'tryThis'];

test('the manifest has its top-level parts', () => {
  assert.equal(M.version, 1);
  for (const k of ['chiefs', 'groups', 'stacks']) assert.ok(Array.isArray(M[k]), k);
  assert.equal(M.core.id, 'core');
  assert.ok(M.core.menus.default.length);
});

for (const s of M.stacks) test(`${s.id}: every key, with the right type`, () => {
  for (const k of STR) assert.equal(typeof s[k], 'string', k);
  for (const k of ARR) assert.ok(Array.isArray(s[k]), k);
  assert.equal(typeof s.sort, 'number');
  assert.equal(typeof s.inCatalog, 'boolean');
  assert.ok(s.menus && Array.isArray(s.menus.default), 'menus.default');
  assert.equal(typeof s.menuNeeds, 'object');
  if ('menuRoles' in s) assert.equal(typeof s.menuRoles, 'string', 'menuRoles names a server function');
  assert.ok(['live', 'coming_soon'].includes(s.status), 'status');
  assert.ok(M.groups.some(g => g.id === s.group), 'group');
  assert.ok(M.chiefs.some(c => c.id === s.defaultChief), 'defaultChief');
  assert.ok(!('no' in s), 'stacks are not numbered');
});

test('ids are unique, and so are sort numbers', () => {
  const ids = M.stacks.map(s => s.id), sorts = M.stacks.map(s => s.sort);
  assert.equal(new Set(ids).size, ids.length);
  assert.equal(new Set(sorts).size, sorts.length);
});

test('a live stack has screens, demo roles and something to try', () => {
  for (const s of M.stacks.filter(s => s.status === 'live')) {
    assert.ok(s.menus.default.length, s.id + ' menus');
    assert.ok(s.demoRoles.length, s.id + ' demoRoles');
    assert.ok(s.tryThis, s.id + ' tryThis');
  }
});

test('every permission-gated view is a view in that stack', () => {
  for (const s of M.stacks) {
    const views = new Set(Object.values(s.menus).flat());
    for (const v of Object.keys(s.menuNeeds)) assert.ok(views.has(v), `${s.id}: ${v}`);
  }
});

test('stacks are named for the work, never for an office', () => {
  const words = M.chiefs.flatMap(c => [c.title, c.short]);
  for (const s of [M.core, ...M.stacks]) for (const w of words)
    assert.ok(!new RegExp(`\\b${w}\\b`).test(`${s.name} ${s.tag} ${s.blurb}`), `${s.id} mentions ${w}`);
});

// The demo's front page and the website print these. A stack's words were once pasted over Core's.
test('Core and each stack have a description of their own', () => {
  const first = s => s.blurb.split(/[.:]/)[0];
  const all = [M.core, ...M.stacks].map(first);
  assert.equal(new Set(all).size, all.length, 'two descriptions open with the same words');
  assert.match(M.core.blurb, /under every stack/);
});

// Two stacks show the rules for leave and substitutes: Human Resource owns them, and the Employee Stack does while Human
// Resource is off (0520). The server decides who may change one (setting_problem).
const SHARED = { 'Leave and substitutes': ['hr', 'campus'] };
test('each settings category belongs to Core or to one stack, and a stack with settings has a Settings screen', () => {
  const seen = new Map();
  for (const s of [M.core, ...M.stacks]) for (const c of s.settingsCategories || []) {
    if (SHARED[c]) { assert.ok(SHARED[c].includes(s.id), `${c} is not for ${s.id}`); continue; }
    assert.ok(!seen.has(c), `${c} is claimed by ${seen.get(c)} and ${s.id}`);
    seen.set(c, s.id);
  }
  for (const s of M.stacks) if (s.settingsCategories.length) assert.ok(s.menus.default.includes('Settings'), `${s.id} shows Settings`);
});

// A stack's card (the launcher and k12stack.org) lists `modules`. Each one is a screen a person can open in that stack.
test('every screen named on a stack card is in that stack\'s menu', () => {
  for (const s of [M.core, ...M.stacks]) {
    const menu = new Set(Object.values(s.menus).flat());
    for (const m of s.modules || []) assert.ok(menu.has(m), `${s.id}: "${m}" is on the card but not in a menu`);
  }
});
