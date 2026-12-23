// The demo's front door (app/roles.js): every demo person is on it once, in the group for their work.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { ROLES, roleGroups, roleOf, stacksOf } from '../roles.js';

const personas = JSON.parse(readFileSync(new URL('./snapshot.json', import.meta.url), 'utf8')).demo_personas;
const who = p => p.person || p.key;

test('every role on the front door is a real demo login, listed once', () => {
  const keys = ROLES.flatMap(g => g.list.map(([k]) => k));
  assert.equal(new Set(keys).size, keys.length);
  for (const k of keys) assert.ok(personas.some(p => p.key === k), `${k} is not a demo login`);
});

test('every demo person is on it exactly once, and placed by hand', () => {
  const groups = roleGroups(personas), shown = groups.flatMap(g => g.list).map(who);
  assert.deepEqual([...shown].sort(), [...new Set(personas.map(who))].sort());
  assert.equal(groups.find(g => g.group === 'More roles'), undefined, 'add the new person to ROLES in app/roles.js');
  assert.equal(shown.length, ROLES.flatMap(g => g.list).length, 'two entries in ROLES are the same person');
});

test('a person works in every stack they have a login for, whichever login is in use', () => {
  const principal = personas.find(p => p.key === 'safety_principal');
  const stacks = stacksOf(personas, principal);
  for (const s of ['campus', 'learning', 'student_records', 'elevate', 'safety']) assert.ok(stacks.includes(s), s);
  assert.equal(roleOf(roleGroups(personas), personas, 'safety_principal').key, 'campus_principal');
});
