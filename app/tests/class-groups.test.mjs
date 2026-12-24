// Group work (0685) and Falling behind (0684): the parts that need no page.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';

// Both files draw with the app's own helpers, which need a browser; what is tested here doesn't
const read = f => readFileSync(new URL('../' + f, import.meta.url), 'utf8');
const load = async (f, head) => import('data:text/javascript,' + encodeURIComponent(head + read(f).replace(/^import .*$/gm, '')));
const g = await load('class-groups.js', "const esc = s => String(s).replace(/</g, '&lt;').replace(/\"/g, '&quot;'), when = s => s;\n");

test('the form becomes groups of students, and an empty group is left out', () => {
  assert.deepEqual(g.arranged([{ id: 'x', name: 'One' }, { name: 'Two' }, { name: 'Three' }], { a: 0, b: '1', c: '', d: 0 }), [{ id: 'x', name: 'One', students: ['a', 'd'] }, { name: 'Two', students: ['b'] }]);
});
test('a shuffle that lands on the same students keeps their group, so their work stays', () => {
  assert.deepEqual(g.keepSame([{ name: 'Group 1', students: ['b', 'a'] }, { name: 'Group 2', students: ['c'] }], [{ id: 'x', name: 'Bridge crew', students: ['a', 'b'] }]),
    [{ id: 'x', name: 'Bridge crew', students: ['b', 'a'] }, { name: 'Group 2', students: ['c'] }]);
});
test('when a groupmate saved first, files added here come along and files they took off stay off', () => {
  const f = id => ({ id });
  assert.deepEqual(g.together([f(1), f(3)], [f(1), f(2), f(4)], [f(1), f(2)], 'id'), [f(1), f(3), f(4)]);
});
test('a student sees first names and initials, and a page that says who changed it first', () => {
  const w = { group: { id: 'x', name: 'Bridge <crew', members: ['Bo S.', 'Dee M.'], changed_by: 'Bo S.', added: { f: 'You' } }, work: {}, state: 'draft', can_turn_in: true };
  const said = g.studentGroup(w);
  assert.match(said, /You and Bo S\., Dee M\. share this work/); assert.match(said, /Bridge &lt;crew/); assert.match(said, /Last changed by Bo S\./);
  assert.match(g.addedBy(w, 'f'), /Added by you/); assert.equal(g.addedBy(w, 'z'), ''); assert.equal(g.studentGroup({}), '');
  assert.match(g.studentGroup({ group: { alone: true } }), /You can start on your own/);
  const met = g.clash({ by: 'Bo S.', turned_in: false }, 'my <words'); assert.match(met, /Bo S\. changed this while you were writing/); assert.match(met, /my &lt;words/); assert.match(met, /readonly/);
});
test('a grade is for the group unless the student has a score of their own', () => {
  const w = own => ({ student: { id: 'a', name: 'Sample, Ava' }, group: { id: 'x', name: 'Bridge crew', own, members: [{ id: 'a', name: 'Sample, Ava', own }, { id: 'b', name: 'Sample, Bo' }] } });
  assert.match(g.gradeFor(w(false), 'Ava'), /value="all" checked/); assert.match(g.gradeFor(w(true), 'Ava'), /value="one" checked/);
  assert.match(g.gradeFor(w(true), 'Ava'), /Also change the ones with a score of their own: Sample, Ava/); assert.equal(g.gradeFor({ group: null }, 'Ava'), '');
});
test('nothing on the student\'s side of group work writes to another student', () => {
  const src = read('class-groups.js') + read('student-class.js');
  assert.ok(!/write_to_|add_work_comment|post_class_update/.test(src));
});
test('a row of Falling behind opens the desk on that student, and any other screen by its record', async () => {
  const { openAt } = await import('data:text/javascript,' + encodeURIComponent("const slug = s => s.toLowerCase().replace(/[^a-z0-9]+/g, '-');\n" + read('shared-screen.js').match(/const OWN = [\s\S]*?\n(export const openAt = .*)\n/)[0]));
  assert.equal(openAt('learning', 'Falling behind', { screen: 'Grade work', ref: 'w1/s1' }), '#/learning/grade-work/w1/s1');
  assert.equal(openAt('learning', 'Falling behind', { ref: 'c1:s1' }), '#/learning/falling-behind?ref=c1%3As1');
  assert.equal(openAt('learning', 'Falling behind', { screen: 'Progress notices' }), '#/learning/progress-notices');
});
