// The due colors and words on the website (app/due.js), the same rule as the phone's (DueColors.swift, 0299).
// Thomas, Dec 22: "If a task is past due it should have a red hue to the edge of the glass cards. Yellow if they are
// due within 24 hours and green if they have time to do."
import test from 'node:test';
import assert from 'node:assert/strict';
import { deadline, dueStatus, dueLabel, dueClass, dueWord, dueStyles, WORDS } from '../due.js';

const CHI = 'America/Chicago';
const at = iso => new Date(iso).getTime();

test('no due date: no color and no word', () => {
  for (const due of [null, undefined, '', '  ', 'someday', '2026-02-30']) assert.equal(dueStatus(due, { now: at('2026-12-22T12:00:00Z'), timeZone: CHI }), null, String(due));
  assert.equal(dueLabel(null, '2026-12-22'), null);
  assert.equal(dueClass(null), '');
  assert.equal(dueWord(null, '2026-12-22'), '');
});

test('the three colors, and the edge at 24 hours', () => {
  const now = at('2026-12-22T12:00:00Z');
  assert.equal(dueStatus('2026-12-22T11:59:00Z', { now }), 'past');
  assert.equal(dueStatus('2026-12-22T12:00:00Z', { now }), 'past', 'a deadline that has come is past');
  assert.equal(dueStatus('2026-12-22T12:01:00Z', { now }), 'soon');
  assert.equal(dueStatus('2026-12-23T12:00:00Z', { now }), 'soon', 'exactly 24 hours away is due soon');
  assert.equal(dueStatus('2026-12-23T12:00:01Z', { now }), 'on', 'a second more is on track');
  assert.equal(dueStatus('2026-12-22 18:00:00+00', { now }), 'soon', 'a Postgres time reads too');
  assert.deepEqual(WORDS, { past: 'Past due', soon: 'Due soon', on: 'On track' });
});

test('a day alone lasts to the end of that day in the district', () => {
  // Due December 22 in Chicago runs out at midnight there: 06:00 UTC on December 23.
  assert.equal(deadline('2026-12-22', CHI).toISOString(), '2026-12-23T06:00:00.000Z');
  assert.equal(dueStatus('2026-12-22', { now: at('2026-12-23T05:00:00Z'), timeZone: CHI }), 'soon', '11 PM in Chicago: an hour left');
  assert.equal(dueStatus('2026-12-22', { now: at('2026-12-23T06:00:00Z'), timeZone: CHI }), 'past', 'midnight in Chicago: past due');
  assert.equal(dueStatus('2026-12-25', { now: at('2026-12-22T12:00:00Z'), timeZone: CHI }), 'on');
  // The day the clocks change: March 8, 2026 ends at 05:00 UTC on March 9 (Central Daylight Time).
  assert.equal(deadline('2026-03-08', CHI).toISOString(), '2026-03-09T05:00:00.000Z');
  assert.equal(deadline('2026-11-01', CHI).toISOString(), '2026-11-02T06:00:00.000Z');
  assert.equal(deadline('2026-12-22', 'Not/A_Zone') instanceof Date, true, 'an unknown zone falls back to the browser\'s own');
});

test('the words and the edge', () => {
  assert.equal(dueLabel('past', '2026-12-20'), 'Past due · Dec 20');
  assert.equal(dueLabel('soon', '2026-12-22T15:00:00Z'), 'Due soon', 'a full time shows the word alone');
  assert.equal(dueClass('on'), 'due due-on');
  assert.match(dueWord('past', '2026-12-20'), /class="due-word due-past"[^>]*><span aria-hidden="true">!<\/span> Past due · Dec 20<\/span>/);
});

test('the styles go in once, with a wider solid edge for Increase Contrast', () => {
  const added = [];
  const doc = { getElementById: id => added.find(s => s.id === id) || null, createElement: () => ({}), head: { appendChild: s => added.push(s) } };
  dueStyles(doc); dueStyles(doc);
  assert.equal(added.length, 1);
  assert.match(added[0].textContent, /@media \(prefers-contrast:more\)/);
  assert.match(added[0].textContent, /\.due-past\{--due:var\(--danger\)\}/);
  dueStyles(null);
});
