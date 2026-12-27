// A copy of a Google or Microsoft file for each student (0688): the parts that need no page.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { outLink } from '../parts.js';

const src = readFileSync(new URL('../class-copies.js', import.meta.url), 'utf8');
globalThis.__outLink = outLink;
const m = await import('data:text/javascript,' + encodeURIComponent('const outLink = globalThis.__outLink;\nconst esc = s => String(s).replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/"/g, "&quot;"), when = s => s;\n' + src.replace(/^import .*$/gm, '')));

test('how far it is, in words', () => {
  assert.equal(m.howFar({ made: 3, total: 12, left: 18 }), '3 of 12 made'); assert.equal(m.howFar({ made: 12, total: 12, left: 0 }), 'All 12 made and shared');
  assert.equal(m.howFar({ made: 12, total: 12, left: 1 }), 'All 12 made. 1 change to who can open them still to do.'); assert.equal(m.howFar(null), '');
});
test('a copy that should be closed and isn\'t is never called closed', () => {
  assert.equal(m.access({ access: 'edit', want: 'view' }), 'Can still change it'); assert.equal(m.access({ access: 'edit', want: 'edit' }), 'Can work in it');
  assert.equal(m.access({ access: 'view', want: 'view' }), 'Can read it'); assert.equal(m.access({ access: 'none', want: 'none' }), 'Not shared yet'); assert.equal(m.access({ access: 'none', want: 'edit' }), 'Waiting to be shared');
});
test('the student and the teacher get a link that opens apart, and a family gets words and no link', () => {
  const copy = { name: 'Story <planner', said: 'Work in this file.', url: 'https://docs.google.com/document/d/f1/edit?a="b' }, student = m.studentCopy({ viewer: 'student', copy });
  assert.match(student, /Open your copy/); assert.match(student, /rel="noopener noreferrer"/); assert.match(student, /Story &lt;planner/); assert.ok(!student.includes('?a="b"'));
  assert.match(m.studentCopy({ viewer: 'student', copy: { ...copy, shared: true } }), /Your group's copy/);
  const family = m.studentCopy({ viewer: 'family', copy: { name: 'Story', said: 'Ask Ava to show it to you.' } }); assert.match(family, /The file they work in/); assert.ok(!family.includes('<a '));
  assert.equal(m.studentCopy({}), ''); assert.equal(m.studentCopy({ copy: null }), ''); assert.equal(m.deskCopy({ copy: null }), '');
  assert.match(m.deskCopy({ copy: { ...copy, behind: true } }), /class="notice"/); assert.match(m.deskCopy({ copy }), /class="notice ok"/);
});
test('the browser only ever asks K12 Stack\'s own server function, and keeps no sign-in', () => {
  assert.ok(!/googleapis|graph\.microsoft|localStorage|sessionStorage|access_token/.test(src));
  assert.match(src, /history\.replaceState/, 'what came back is taken out of the address');
});
test('every sentence the server says to a teacher, a student or a family about copies has Spanish', async () => {
  const { speaker } = await import('../spanish.js'), words = (await import('../spanish-words.js')).default, staff = (await import('../spanish-staff.js')).default, voice = speaker(words, staff), miss = [];
  const at = p => readFileSync(new URL('../../' + p, import.meta.url), 'utf8');
  const sql = at('supabase/migrations/0688_learning_class_copies.sql').replace(/--[^\n]*/g, ''), js = at('supabase/functions/class-copies/class-copies.js').replace(/^\s*\/\/.*$/gm, '');
  const said = [...[...sql.matchAll(/'((?:[^']|'')*)'/g)].map(m => m[1].replaceAll("''", "'")), ...[...js.matchAll(/no\('((?:[^'\\]|\\.)*)'|n => `([^`]*)`/g)].map(m => (m[1] || m[2]).replaceAll("\\'", "'"))].map(s => s.trim()).filter(s => /^[A-Z%$ ].* [a-z]+.*[.]$/.test(s));
  assert.ok(said.length > 50, String(said.length));
  for (const s of said) { let n = 0; const f = s.replace(/until %s/, 'until Thu, Dec 3, 3:05 PM').replace(/%s|\$\{n\}/g, () => ['Rosa', 'Google', 'Google'][n++]), es = voice.say(f);
    if (/Only the System Architect|Not allowed|already|aren't signed in there|Pause, go on/.test(s)) continue;                    // the architect's own page and refusals are in English
    if (es === f || /\b(?:the|your|you|and|is|are|was|not|for|with|to|this|it|in|on)\b/i.test(es)) miss.push(`${s} => ${es}`); }
  assert.deepEqual(miss, []);
});
