// The everyday home (Dec 24, 2026): who gets the five choices, what search finds, and how a request's progress is said.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { everyday, EVERYDAY_MENU, FIVE, DAILY, mainFirst, split } from '../tiers.js';
import { MENUS } from '../stacks.js';
import { index, search, closest } from '../me/places.js';
import { EVERYDAY } from './everyday-fixtures.js';

const read = p => readFileSync(new URL('../../' + p, import.meta.url), 'utf8');
const who = (title, level, base = [], more = {}) => ({ person: { id: 'p', title, level }, roles: base.map(b => ({ role: b, base: b })), chief_of: [], ...more });

test('teachers, coaches, counselors, campus offices, custodians, drivers and technicians start on the five choices', () => {
  assert.equal(EVERYDAY_MENU, true); assert.deepEqual(FIVE.map(f => f.id), ['today', 'requests', 'pay', 'work', 'tools']);
  for (const [title, level, base] of [['Teacher, Grade 3', 1, ['Teacher']], ['Instructional Coach', 2, []], ['Counselor, Riverbend Elementary', 2, ['Counselor']], ['Administrative Assistant, Riverbend Elementary', 2, ['Administrative Assistant']],
    ['Attendance Clerk, Riverbend Elementary', 1, ['Attendance Clerk']], ['Lead Custodian', 1, []], ['Instructional Aide', 1, ['Instructional Aide']], ['Substitute', 1, ['Substitute']], ['Bus Driver', 1, ['Clerk']], ['HVAC Technician', 2, ['Clerk']], ['Field Technician', 2, ['Specialist']]])
    assert.equal(everyday(who(title, level, base)), true, title);
});
test('specialists, managers, principals, chiefs and the System Architect keep the full menus', () => {
  for (const [title, level, base] of [['AP Clerk', 2, ['Clerk']], ['HR Specialist', 2, ['Specialist']], ['Custodial Supervisor', 2, ['Manager']], ['Routing Specialist', 2, ['Specialist']], ['Principal, Riverbend Elementary', 3, ['Principal']],
    ['Assistant Principal, Riverbend Elementary', 3, ['Assistant Principal']], ['Director of Transportation', 3, ['Director']], ['Superintendent', 5, []], ['System Architect', 6, []], ['Buyer', 2, ['Specialist']]])
    assert.equal(everyday(who(title, level, base)), false, title);
  assert.equal(everyday(who('Teacher', 1, ['Teacher'], { chief_of: ['x'] })), false); assert.equal(everyday(who('Teacher', 1, ['Teacher'], { architect_until: 'x' })), false); assert.equal(everyday({}), false); assert.equal(everyday(null), false);
  assert.equal(everyday(who('Teacher', 1, ['Teacher', 'Manager'])), false, 'a teacher who also leads an office keeps the office\'s menu');
});
test('a long menu puts the daily screens first and loses none', () => {
  for (const [stack, first] of Object.entries(DAILY)) for (const v of first) assert.ok(MENUS[stack]?.includes(v), `${stack} has no screen called ${v}`);
  for (const [stack, menu] of Object.entries(MENUS)) { const [a, b] = split(stack, menu); assert.deepEqual([...a, ...b].sort(), [...menu].sort(), stack); assert.ok(menu.length <= 8 || !DAILY[stack] || a.length <= 6, stack); }
  assert.deepEqual(split('energy', MENUS.energy), [MENUS.energy, []]);
});
test('My work starts with a person\'s main job, and leaves set-up screens to All tools', () => {
  for (const [key, first] of [['campus_teacher', 'Teaching and Learning'], ['campus_secretary', 'Student Records'], ['transportation_driver', 'Transportation']]) {
    const all = EVERYDAY[`my_app_areas@${key}`].filter(a => !a.screens.every(s => ['campus', 'hr'].includes(s.stack))), mine = mainFirst(all);
    assert.equal(mine[0].area, first, key);
    assert.deepEqual(all.filter(a => !mine.includes(a)).flatMap(a => a.screens.map(s => s.screen)).filter(s => !['Import', 'Settings'].includes(s)), [], `${key} loses no daily screen`);
  }
  assert.ok(!mainFirst(EVERYDAY['my_app_areas@campus_secretary']).some(a => a.area === 'Communications'), 'a stack with only Bulk import is not daily work');
});
test('the menu is focus only: no code asks who is everyday before it opens or refuses a screen', () => {
  const app = read('app/app.js'); assert.equal((app.match(/everyday\(/g) || []).length, 1, 'once, to draw the menu');
  for (const f of ['app/need-to-know.js', 'app/menu.js', 'app/menu-rules.js']) assert.doesNotMatch(read(f), /everyday\(/, f);
});

const asks = [['ask:people.absence', 'Request time off or a sub'], ['ask:facilities.request', 'Fix something in my room'], ['ask:technology.request', 'Tech help'], ['ask:transportation.trip', 'Ask for a bus or trip']].map(([d, name]) => ({ do: d, name }));
const goes = [{ do: 'go:pay', name: 'My time and pay' }, { do: 'go:requests', name: 'My requests' }, { do: 'go:today', name: 'Today' }, { do: 'go:tools', name: 'Directory and tools' }];
const teacher = index({ asks, goes, areas: EVERYDAY['my_app_areas@campus_teacher'] }), director = index({ asks, goes, areas: EVERYDAY['my_app_areas@transportation_director'] });
const top = (all, t) => search(all, t).map(e => e.id);
test('search knows the words people use', () => {
  for (const [said, id] of [['pay stub', 'go:pay'], ['paycheck', 'go:pay'], ['sick days', 'ask:people.absence'], ['leave', 'ask:people.absence'], ['sub', 'ask:people.absence'], ['work orders', 'ask:facilities.request'], ['my room is cold', 'ask:facilities.request'],
    ['tickets', 'ask:technology.request'], ['laptop', 'ask:technology.request'], ['bus', 'ask:transportation.trip'], ['field trip', 'ask:transportation.trip'], ['gradebook', 'learning/Gradebook'], ['directory', 'campus/Directory']])
    assert.equal(top(teacher, said)[0], id, `${said}: ${top(teacher, said).join(', ')}`);
  assert.ok(top(teacher, 'appraisal').some(id => id.startsWith('elevate/')), top(teacher, 'appraisal').join());
  assert.ok(top(director, 'bus').includes('transportation/Trips'));
});
test('search offers only the screens the server says this person has', () => {
  const has = new Set(EVERYDAY['my_app_areas@campus_teacher'].flatMap(a => a.screens.map(s => `${s.stack}/${s.screen}`)));
  for (const t of ['pay stub', 'sub', 'work orders', 'payment runs', 'purchase', 'tickets', 'bus', 'settings', 'people', 'audit', 'vendors', 'journal', 'network'])
    for (const id of [...top(teacher, t), ...closest(teacher, t).map(e => e.id)]) assert.ok(/^(ask|go):/.test(id) || has.has(id), `${t} offered ${id}`);
  assert.ok(!top(teacher, 'trips').includes('transportation/Trips'), 'a teacher has no Trips screen, so it is not offered');
});
test('when nothing fits, the two or three closest are offered', () => {
  assert.deepEqual(search(teacher, 'zzqx'), []); const near = closest(teacher, 'zzqx'); assert.ok(near.length >= 2 && near.length <= 3); assert.equal(closest(teacher, 'gradbok')[0].id, 'learning/Gradebook');
  assert.deepEqual(search(teacher, 'a'), [], 'one letter is not a search');
});

// progress.js draws in the browser; its words are plain functions
const P = await import('../progress.js');
test('a request says who has it now, in a sentence', () => {
  assert.equal(P.whoHas({ who: 'Maya Ellison', stage: 'Waiting for your supervisor to decide', state: 'open' }), 'Maya Ellison has this now. Waiting for your supervisor to decide.');
  assert.equal(P.whoHas({ who: 'Ana Ruiz', stage: 'Given to Ana Ruiz', state: 'open' }), 'Ana Ruiz has this now. It hasn\'t been started yet.');
  assert.equal(P.whoHas({ who: 'You', stage: 'Technology has a question for you', state: 'you' }), 'It\'s your turn. Technology has a question for you.');
  assert.equal(P.whoHas({ who: null, stage: 'Done', state: 'done' }), 'Done.');
});
test('the steps never rest on color alone', () => {
  const h = P.track({ steps: ['Sent', 'Assigned', 'Done'], at: 1, state: 'open' });
  assert.match(h, /class="done".*Done: <\/span>Sent/s); assert.match(h, /class="now" aria-current="step".*Now: <\/span>Assigned/s); assert.match(h, /class="next".*Not yet: <\/span>Done/s);
  assert.match(P.track({ steps: ['Sent', 'Supervisor'], at: 1, state: 'stopped' }), /class="stop".*Stopped here/s); assert.equal((P.track({ steps: ['A', 'B'], at: 2 }).match(/class="done"/g) || []).length, 2);
});
test('days are said the way people say them', () => {
  const now = new Date('2026-12-24T18:00:00Z'); assert.equal(P.whenSent({ submitted: '2026-12-03T15:00:00Z', updated: '2026-12-24T15:00:00Z' }, now), 'Sent Dec 3 · Last update today');
  assert.equal(P.whenSent({ submitted: '2026-12-23T15:00:00Z', updated: '2026-12-23T15:00:00Z' }, now), 'Sent yesterday'); assert.equal(P.whenSent({ submitted: '2025-12-23T15:00:00Z' }, now), 'Sent Dec 23, 2025');
});
test('requests fall in three groups, and none is listed twice', () => {
  const items = EVERYDAY['my_request_tracker@campus_teacher'].items, g = P.grouped(items, []), n = P.grouped(items, EVERYDAY['my_work@campus_teacher'].items);
  assert.equal(g.mine.length, 1); assert.ok(g.theirs.length >= 3 && g.done.length >= 3); assert.equal(n.mine.length, 0, 'Technology\'s question is already a to-do'); assert.equal(g.mine.length + g.theirs.length + g.done.length, items.length);
  for (const r of items) { assert.ok(r.steps.length >= 3 && r.at <= r.steps.length, r.key); assert.ok(r.state !== 'open' || r.who, `${r.title} says who has it`); assert.ok(r.submitted, r.title); }
});
test('the short form sends only on Send, and only once', () => {
  const s = read('app/me/ask-form.js'); assert.equal((s.match(/p_op: 'submit'/g) || []).length, 1); assert.match(s, /if \(send\.disabled\) return;/); assert.match(s, /form\.addEventListener\('submit'/);
  assert.match(s, /stop \? '' : JSON\.stringify\(facts\)/, 'a request a check stopped can never be sent by pressing again');
});

test('a yes or no is never guessed from one word of a sentence', async () => {
  const { pick, extract } = await import('../me/assistant.js');
  const subs = [{ value: 'yes', label: 'Yes, find a sub' }, { value: 'no', label: 'No sub needed' }];
  assert.equal(pick(subs, 'a sub is needed'), null); assert.equal(pick(subs, 'not sure'), null);
  assert.equal(pick(subs, 'yes please').value, 'yes'); assert.equal(pick(subs, 'Sí').value, 'yes'); assert.equal(pick(subs, 'no thanks').value, 'no');
  const proc = { facts: [{ key: 'needs_sub', kind: 'choice' }] };
  assert.equal(extract(proc, 'I am sick tomorrow and a sub is needed', { needs_sub: subs }).needs_sub, undefined);
  assert.equal(extract(proc, 'sick tomorrow, no sub needed', { needs_sub: subs }).needs_sub, 'no');
});

// "It's cold in my room" (0770). The same sentences as MyRoom.mentioned and settleRoom in the phone's app.
test('a sentence that points at their own room, and one that does not', async () => {
  const { saysMyRoom } = await import('../me/assistant.js');
  for (const t of ["it's cold in my room", 'My classroom is freezing', 'it is hot in here', 'the sink in my room is leaking', "I'm so cold", 'It\u2019s too hot today.', "it's freezing"]) assert.equal(saysMyRoom(t), true, t);
  for (const t of ['the toilet is leaking', "it's cold in the gym", "it's hot in the hall outside my room", 'the light next to my classroom is out', "it's cold in room 12", 'no hot water', "it's cold at Oakdale"]) assert.equal(saysMyRoom(t), false, t);
});
test('their own room goes in only where there is one it can be', async () => {
  const { settleRoom, extract } = await import('../me/assistant.js');
  const a = { value: 'Room 204', label: 'Room 204', location_key: 'RBE' }, b = { value: 'Room 210', label: 'Room 210', location_key: 'RBE' }, c = { value: 'Room 3', label: 'Room 3', location_key: 'OAK' }, office = { value: 'Office 9', label: 'Office 9' };
  const go = (own, facts = {}) => { const f = { own, facts: { ...facts }, choices: {}, mine: false }; settleRoom(f); return f; };
  let f = go([a]); assert.deepEqual([f.facts, f.mine], [{ room: 'Room 204', location_key: 'RBE' }, true]);
  f = go([a, b]); assert.deepEqual([f.facts, f.choices.room.length, f.mine], [{ location_key: 'RBE' }, 2, false], 'two rooms: their campus is known and the room is asked');
  f = go([a, c]); assert.deepEqual(f.facts, {}, 'two campuses: neither is picked');
  f = go([a, c], { location_key: 'OAK' }); assert.equal(f.facts.room, 'Room 3', 'the campus they name settles it');
  f = go([a], { location_key: 'OAK' }); assert.deepEqual([f.facts, f.mine], [{ location_key: 'OAK' }, false], 'their room is never put at another campus');
  f = go([a], { room: 'Room 12' }); assert.equal(f.facts.room, 'Room 12', 'a room they name wins');
  f = go([office]); assert.deepEqual(f.facts, { room: 'Office 9' }, 'a room with no campus on file leaves the building to ask');
  const proc = { facts: [{ key: 'room', kind: 'text' }] };
  assert.equal(extract(proc, 'my room is cold', {}).room, undefined); assert.equal(extract(proc, 'room 204 is cold', {}).room, 'room 204'); assert.equal(extract(proc, 'rm B is cold', {}).room, 'rm B');
});
test('a campus is named, could be several, or is not named at all', async () => {
  const { campusesIn, extract } = await import('../me/assistant.js');
  const at = [['LMS', 'Lakeview Middle (demo)'], ['OPM', 'Oak Park Middle (demo)'], ['FHS', 'Founders High (demo)'], ['IT', 'Technology depot (demo)']].map(([value, label]) => ({ value, label }));
  for (const [t, want] of [["There's a leak in the library ceiling", ''], ['a leak in the middle of the library', ''], ['the shelf is too high and the technology is out', ''], ['a leak at Lakeview Middle', 'LMS'], ['a leak at the high school', 'FHS'], ['a leak at the middle school', 'LMS,OPM']]) assert.equal(campusesIn(t, at).map(c => c.value).join(), want, t);
  const proc = { facts: [{ key: 'location_key', kind: 'choice' }, { key: 'room', kind: 'text' }] }, f = t => extract(proc, t, { location_key: at });
  assert.deepEqual(f("There's a leak in the library ceiling"), { room: 'library' }); assert.deepEqual(f('a leak in the gym at Lakeview'), { location_key: 'LMS', room: 'gym' });
  assert.equal(f("it's cold in my room by the kitchen").room, undefined); assert.equal(f('a leak in the hallway outside my room').room, 'hallway'); assert.equal(f('the sink in the teachers\u2019 lounge drips').room, "teachers' lounge");
});
