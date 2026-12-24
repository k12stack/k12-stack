// What a student writes without a signal, on the website (app/work-keep.js) and the iPhone (0680): kept until the school has it, sent once.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';

const read = f => readFileSync(new URL('../../' + f, import.meta.url), 'utf8');
const keep = await import('data:text/javascript,' + encodeURIComponent(read('app/work-keep.js').replace(/^import .*$/gm, 'const esc = x => x, when = x => x, plainError = e => e.message, sb = {};')));
const store = () => { const at = {}; const put = (k, v) => Object.defineProperty(at, k, { value: v, enumerable: false, configurable: true, writable: true });
  put('setItem', (k, v) => { at[k] = v; }); put('getItem', k => at[k] ?? null); put('removeItem', k => { delete at[k]; }); return at; };
const one = (more = {}) => ({ uid: 'u1', student: 's1', assignment: 'a1', title: 'Essay', body: 'My words', note: '', files: ['f1'], links: [], seen: '2026-12-20T00:00:00Z', pressed: '2026-12-24T14:00:00Z', mark: 'm1', ...more });

test('one sign-in never sees another one\'s work', () => {
  const at = store(); keep.keep(one(), at);
  assert.equal(keep.kept('u1', 's1', 'a1', at).body, 'My words');
  assert.equal(keep.kept('u2', 's1', 'a1', at), null);
  assert.equal(keep.allKept('u2', at).length, 0); assert.equal(keep.allKept('u1', at).length, 1); assert.equal(keep.allKept('', at).length, 1);
});
test('it stays here until the school says it has it, and goes with the same mark every time', async () => {
  const at = store(), r = one(), marks = []; keep.keep(r, at);
  const lost = await keep.sendKept(r, false, async a => { marks.push(a.p_mark); return { error: { message: 'TypeError: Failed to fetch' } }; }, at);
  assert.equal(lost.state, 'waiting'); assert.ok(keep.kept('u1', 's1', 'a1', at));
  const thrown = await keep.sendKept(r, false, async a => { marks.push(a.p_mark); throw new Error('Load failed'); }, at);
  assert.equal(thrown.state, 'waiting'); assert.ok(keep.kept('u1', 's1', 'a1', at));
  const no = await keep.sendKept(r, false, async () => ({ data: { allowed: false, why: 'closed', reason: 'It is closed.' } }), at);
  assert.deepEqual([no.state, no.reason], ['no', 'It is closed.']); assert.ok(keep.kept('u1', 's1', 'a1', at), 'a no keeps the copy');
  const done = await keep.sendKept(r, false, async a => { marks.push(a.p_mark); return { data: { allowed: true, receipt: 'x' } }; }, at);
  assert.equal(done.state, 'in'); assert.equal(keep.kept('u1', 's1', 'a1', at), null);
  assert.deepEqual(marks, ['m1', 'm1', 'm1']);
});
test('what is sent carries the time it was pressed, and says a browser said so', () => {
  assert.deepEqual(keep.sendArgs(one()), { p_assignment: 'a1', p_mark: 'm1', p_said_at: '2026-12-24T14:00:00Z', p_said_by: 'browser', p_body: 'My words', p_files: [{ id: 'f1' }], p_links: [], p_note: '', p_seen: '2026-12-20T00:00:00Z', p_anyway: false });
});
test('a browser that keeps nothing says so, and never claims it did', () => {
  const full = { setItem() { throw new Error('full'); } };
  assert.equal(keep.keep(one(), full), false); assert.equal(keep.kept('u1', 's1', 'a1', null), null); assert.deepEqual(keep.allKept('u1', null), []);
});
test('no signal is told apart from a no', () => {
  assert.ok(keep.noSignal(new Error('TypeError: Failed to fetch'))); assert.ok(keep.noSignal({ message: 'Load failed' }));
  assert.ok(!keep.noSignal(new Error('This assignment is closed.'))); assert.ok(!keep.noSignal(null));
});
test('signing out takes it off the computer, and a quiz is never kept', () => {
  assert.match(read('app/ui.js'), /k12\.later\./); assert.equal(keep.START, 'k12.later.');
  const quiz = read('app/student-class.js').split('async function quizPage')[1];
  assert.doesNotMatch(quiz, /\bkeep\(|localStorage|submit_work_later/);
});
test('the phone and the website send the same thing', () => {
  const swift = read('ios/Packages/K12StackCore/Sources/K12StackCore/ClassOffline.swift');
  for (const k of Object.keys(keep.sendArgs(one()))) assert.ok(swift.includes(`"${k}"`), `the phone sends ${k}`);
});
test('no student and no family page has a button that asks AI', () => {
  for (const f of ['app/student-class.js', 'app/portal.js', 'app/portal-family.js', 'ios/K12Stack/Views/StudentWorkViews.swift', 'ios/K12Stack/Views/FamilyViews.swift']) assert.doesNotMatch(read(f), /ai-draft|teacher.draft|leDraft|SafetyHelper/i, f);
});
test('an AI draft is marked, has to be read, and is never saved by the button that asks for it', () => {
  const src = read('app/ai-draft.js'), quiz = read('app/pages/quizzes.js'), room = read('app/pages/classroom.js');
  assert.deepEqual([...src.matchAll(/(?:rpc|act)\('(\w+)'/g)].map(m => m[1]).sort(), ['class_page', 'teacher_draft_ready']);
  assert.match(quiz, /if \(ai && !f\.read\.checked\)/); assert.match(room, /name="read" required/);
  const note = src.match(/AI_NOTE = '([^']+)'/)[1];
  assert.ok(read('ios/Packages/K12StackCore/Sources/K12StackCore/TeacherDrafts.swift').includes(`note = "${note}"`), 'the phone says it in the same words');
});
