// Changing work after it was saved (0830, app/class-change.js): what the teacher is told, and that the phone's words are the same.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
const read = p => readFileSync(new URL('../../' + p, import.meta.url), 'utf8');
const { soFar, offDays } = await import('../class-change.js');

test('a teacher is told what a change does only when somebody has started', () => {
  assert.equal(soFar({ so_far: { started: 0, turned_in: 0, graded: 0 } }), '');
  const said = soFar({ so_far: { started: 4, turned_in: 3, graded: 2 } });
  assert.match(said, /Turned in: 3 · Graded: 2/); assert.match(said, /lateness is worked out again/);
});
test('a copied date with no school that day is named', () => {
  assert.equal(offDays({ off_days: [] }), ''); assert.equal(offDays({}), '');
  assert.equal(offDays({ off_days: [{ title: 'Essay', due_on: '2026-11-27' }] }), ' Check these dates, there is no school that day: Essay (Nov 27, 2026).');
});
test('the phone gives the same warning and the same choices', () => {
  const web = read('app/class-change.js'), phone = read('ios/Packages/K12StackCore/Sources/K12StackCore/ClassChange.swift');
  for (const s of ['If you change the due date, lateness is worked out again for work already turned in.', 'Keep the points: 17 stays 17', 'Keep the percent: 17 of 20 becomes 34 of 40', 'those students keep their work and their grades, and the grades still count',
    'Only this student and their family see the other date.', 'The copy is a draft. Students, work and grades are not copied.']) { assert.ok(web.includes(s), s); assert.ok(phone.includes(s), s); }
});
