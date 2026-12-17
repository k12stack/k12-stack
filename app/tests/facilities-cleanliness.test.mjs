// Cleanliness inspections (app/facilities-cleanliness.js, 0255). What is tested is what the screen says and sends from
// an answer of the server, and the whole screen drawn from one; the dialogs and clicks run only in a browser. The scorecard is the one recorded from the
// demo district (facilities-fixtures.js); stacks/facilities/tests/cleanliness.test.sql checks the server.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { fmtLevel, levelName, change, dueText, monthRow, monthLabel, ratingText, ratingsFromForm, areasFromForm, clientRef, scorecardHtml, walksHtml } from '../facilities-cleanliness.js';
import { FACILITIES } from './facilities-fixtures.js';
import RULES from '../menu-rules.js';
import M from '../../stacks/manifest.js';

const src = readFileSync(new URL('../facilities-cleanliness.js', import.meta.url), 'utf8');
const sc = FACILITIES.cleanliness_scorecard;

test('a level reads to one decimal and is named for the level it rounds to', () => {
  assert.equal(fmtLevel(2), '2');
  assert.equal(fmtLevel(2.5), '2.5');
  assert.equal(fmtLevel(2.33), '2.3');
  assert.equal(fmtLevel(null), '');
  assert.equal(levelName(1.4, sc.levels), sc.levels[0].name);
  assert.equal(levelName(2.5, sc.levels), sc.levels[2].name, 'a half rounds to the worse level');
  assert.equal(levelName(9, sc.levels), sc.levels[4].name);
  assert.equal(levelName(null, sc.levels), '');
});

test('lower is cleaner: a campus whose average went down got cleaner', () => {
  assert.deepEqual(change({ average: 2.5, prior_average: 3 }), { tone: 'ok', text: 'Cleaner by 0.5' });
  assert.deepEqual(change({ average: 3.2, prior_average: 3 }), { tone: 'bad', text: 'Worse by 0.2' });
  assert.equal(change({ average: 3.04, prior_average: 3 }).text, 'No change');
  assert.equal(change({ average: 3, prior_average: null }), null, 'a first inspection has nothing to compare with');
});

test('when a campus was last walked, and whether it is due', () => {
  assert.equal(dueText({ last_day: null }, 30), 'Never inspected');
  assert.equal(dueText({ last_day: '2026-11-02', days_since: 45, due: true }, 30), '45 days ago, due every 30');
  assert.equal(dueText({ last_day: '2026-12-14', days_since: 3, due: false }, 30), '3 days ago');
  assert.equal(dueText({ last_day: '2026-12-17', days_since: 0, due: false }, 30), 'Today');
});

test('the months across the table come from the server, one cell a campus a month', () => {
  const c = sc.campuses[0], row = monthRow(c.id, sc.months, sc.trend);
  assert.equal(row.length, sc.months.length);
  assert.ok(row.some(Boolean), 'the campus was walked in at least one month shown');
  assert.equal(monthRow('no-such-campus', sc.months, sc.trend).filter(Boolean).length, 0);
  assert.equal(monthLabel('2026-11'), 'Nov');
});

test('a rating reads in words with its target', () => {
  assert.equal(ratingText({ area: 'Restrooms', place: 'Second floor', level: 3, target: 2 }, sc.levels), `Restrooms (Second floor): level 3, ${sc.levels[2].name}. Target 2.`);
  assert.equal(ratingText({ area: 'Library', place: null, level: 1, target: 3 }, sc.levels), `Library: level 1, ${sc.levels[0].name}. Target 3.`);
});

test('only the areas given a level are sent, each with its place and note when there is one', () => {
  const sent = ratingsFromForm({ location: 'x', day: '2026-12-17', note: '',
    'area:1': 'Classrooms', 'lvl:1': '3', 'place:1': '', 'note:1': '',
    'area:2': 'Restrooms', 'lvl:2': '4', 'place:2': ' Second floor ', 'note:2': 'Soap empty',
    'area:3': 'Restrooms', 'lvl:3': '2', 'place:3': 'First floor', 'note:3': '',
    'area:4': 'Library', 'lvl:4': '', 'place:4': 'ignored', 'note:4': 'ignored' });
  assert.deepEqual(sent, [{ area: 'Classrooms', level: 3 }, { area: 'Restrooms', level: 4, place: 'Second floor', note: 'Soap empty' },
    { area: 'Restrooms', level: 2, place: 'First floor' }]);
  assert.deepEqual(ratingsFromForm({ 'area:1': 'Classrooms', 'lvl:1': '' }), []);
});

test('set up sends the areas as names with targets, without the blank rows', () => {
  assert.deepEqual(areasFromForm({ 'aname:0': 'Restrooms', 'atarget:0': '2', 'aname:1': ' Band hall ', 'atarget:1': '3', 'aname:2': '', 'atarget:2': '3', 'lname:1': 'Spotless' }),
    { Restrooms: 2, 'Band hall': 3 });
});

test('each walk carries its own key, so a retry is the same inspection', () => {
  const a = clientRef(), b = clientRef();
  assert.match(a, /^web-[a-z0-9]+-[a-z0-9]+$/);
  assert.notEqual(a, b);
  assert.match(src, /p_client_ref: ref/);
});

test('the recorded scorecard has what the screen draws', () => {
  assert.equal(sc.levels.length, 5);
  assert.ok(sc.areas.length >= 5 && sc.areas.every(a => a.area && a.target >= 1 && a.target <= 5));
  assert.ok(sc.campuses.length >= 6 && sc.campuses.every(c => c.name && c.average != null && c.rated > 0));
  for (let i = 1; i < sc.campuses.length; i++) assert.ok(sc.campuses[i - 1].average >= sc.campuses[i].average, 'the campus that needs attention most is first');
  assert.ok(sc.campuses.some(c => c.due), 'one campus is past the district\'s days');
  assert.ok(sc.campuses.some(c => c.follow_up), 'one walk opened follow-up work');
  assert.equal(sc.sample, true, 'the demo district\'s inspections are labelled sample data');
  assert.equal(sc.can_inspect, true);
  assert.ok(FACILITIES.cleanliness_walks.walks.every(w => w.ratings.length && w.campus));
});

test('the screen cites its standard, sends nothing off the server and is on the Maintenance menu for supervisors and up', () => {
  assert.match(src, /APPA/);
  assert.match(src, /NCES 2003-347/);
  assert.doesNotMatch(src, /fetch\(|https?:\/\//, 'no call leaves the district\'s own server');
  const wo = M.stacks.find(s => s.id === 'work_orders');
  assert.ok(wo.menus.default.includes('Cleanliness') && wo.modules.includes('Cleanliness'));
  assert.equal(RULES.work_orders.needs.Cleanliness, 'part:manager');
  assert.ok(RULES.work_orders.brief.includes('Cleanliness'), 'the superintendent\'s short menu has it');
});

test('the whole screen draws from the recorded scorecard with nothing missing', () => {
  const html = scorecardHtml(sc);
  assert.doesNotMatch(html, /undefined|NaN|\[object Object\]|null/, 'no value fell through unformatted');
  for (const c of sc.campuses) assert.ok(html.includes(c.name.replace(/ \(demo\)$/, '')) || html.includes(c.name), `${c.name} is on the screen`);
  for (const a of sc.by_area) assert.ok(html.includes(a.area.replace(/&/g, '&amp;')), `${a.area} is on the screen`);
  for (const l of sc.levels) assert.ok(html.includes(l.name), `level ${l.level} is explained`);
  assert.match(html, /id="clnew"/, 'a supervisor can start an inspection');
  assert.doesNotMatch(html, /id="clsetup"/, 'set up is for whoever may change the settings');
  assert.match(html, /Sample data/, 'sample data is labelled');
  assert.match(html, /data-campus="[0-9a-f-]{36}"/, 'a campus opens its inspections');
  assert.match(html, /Due/, 'the campus past its days is marked');
});

test('who may do what changes the buttons, and a district with no inspections is told so plainly', () => {
  const reader = scorecardHtml({ ...sc, can_inspect: false, can_setup: false });
  assert.doesNotMatch(reader, /id="clnew"|id="clsetup"/, 'a reader gets no buttons');
  assert.match(scorecardHtml({ ...sc, can_setup: true }), /id="clsetup"/);
  const empty = scorecardHtml({ ...sc, sample: false, campuses: sc.campuses.map(c => ({ id: c.id, name: c.name, walks: 0, due: true })),
    trend: [], district_trend: [], by_area: [], district: { campuses: sc.campuses.length, walked: 0, due: sc.campuses.length, rated: 0, met: 0, tone: '' } });
  assert.doesNotMatch(empty, /undefined|NaN|\[object Object\]/);
  assert.match(empty, /No inspections|no inspections|Never inspected/);
});

test('the inspections behind a number list every area with its level and target', () => {
  const html = walksHtml(FACILITIES.cleanliness_walks.walks, sc);
  assert.doesNotMatch(html, /undefined|NaN|\[object Object\]/);
  for (const w of FACILITIES.cleanliness_walks.walks) for (const r of w.ratings) assert.ok(html.includes(r.area.replace(/&/g, '&amp;')));
  assert.match(walksHtml([], sc), /No inspections match/);
});
