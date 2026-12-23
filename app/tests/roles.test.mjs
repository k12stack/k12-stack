// The demo's front door (app/roles.js): every demo person is on it once, in the group for their work.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync, readdirSync } from 'node:fs';
import { ROLES, roleGroups, roleOf, stacksOf, LENS } from '../roles.js';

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

// The recorded demo falls behind when a login is added to the seed and nobody records it again, and then the test above
// can't see the new person. The seed is what a real demo loads, so its logins are read from there too.
test('the recorded demo has every login the demo data makes', () => {
  const dir = new URL('../../supabase/seed/', import.meta.url), keys = new Set();
  for (const f of readdirSync(dir).filter(x => x.endsWith('.sql'))) {
    for (const [, rows] of readFileSync(new URL(f, dir), 'utf8').matchAll(/insert into demo_personas \(key,[^)]*\)\s*values([\s\S]*?);\s*\n/g))
      for (const [, k] of rows.matchAll(/^\s*(?:values\s*)?\('([a-z_]+)'\s*,/gm)) keys.add(k);
  }
  assert.ok(keys.size > 60 && keys.has('pay_manager'), `read ${keys.size} logins from the seed`);
  assert.deepEqual([...keys].filter(k => !personas.some(p => p.key === k)), [], 'add it to demo_personas in app/tests/snapshot.json');
});

test('the phone app lists the same people in the same groups, with the same words', () => {
  const swift = readFileSync(new URL('../../ios/Packages/K12StackCore/Sources/K12StackCore/DemoPeople.swift', import.meta.url), 'utf8');
  const table = swift.slice(swift.indexOf('static let groups'), swift.indexOf('// end of groups'));
  const phone = [...table.matchAll(/DemoGroup\("([^"]+)", \[([\s\S]*?)\n {8}\]\)/g)].map(([, group, rows]) => ({ group, list: [...rows.matchAll(/\["([a-z_]+)", "([^"]+)"\]/g)].map(m => [m[1], m[2]]) }));
  // The phone's list has staff, and the demo's parent and student (0550): no System Architect and no outside renter (demo_people, 0227)
  const web = ROLES.map(g => ({ group: g.group, list: g.list.filter(([k]) => { const p = personas.find(x => x.key === k); return LENS[k] || p.person && p.stack !== 'core'; }) })).filter(g => g.list.length);
  assert.deepEqual(phone, web);
});
