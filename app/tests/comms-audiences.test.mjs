// The website's New message form offers only the audiences the server says this person may reach (0303). The answers
// are made up here in the shape comm_audience_choices sends (core/tests/family_message_reach_demo.test.sql checks it).
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { audienceOptions } from '../comms-audiences.js';

const page = readFileSync(new URL('../pages/comms.js', import.meta.url), 'utf8');

test('a principal is offered their own campus\'s families and classes, and one student typed in', () => {
  const o = audienceOptions({ everyone: false,
    kinds: [{ value: 'staff_campus', label: 'A campus\'s staff' }, { value: 'guardians_campus', label: 'A campus\'s families' },
            { value: 'guardians_class', label: 'A class\'s families' }, { value: 'guardians_student', label: 'One student\'s family' }],
    lists: { staff_campus: [{ value: 'LMS', label: 'Lakeview Middle' }, { value: 'RBE', label: 'Riverbend Elementary' }],
             guardians_campus: [{ value: 'RBE', label: 'Riverbend Elementary' }], guardians_class: [{ value: 'c-1', label: 'Math 3 (RBE)' }] },
    typed: { guardians_student: 'Type the student\'s id.' } });
  assert.deepEqual(o.map(x => x.value), ['staff_campus|LMS', 'staff_campus|RBE', 'guardians_campus|RBE', 'guardians_class|c-1', 'guardians_student|']);
  assert.equal(o[2].label, 'A campus\'s families: Riverbend Elementary');
  assert.match(o[4].label, /type which below/);
  assert.ok(!o.some(x => x.value === 'guardians_campus|LMS'), 'no other campus\'s families');
});

test('Transportation is offered every route\'s riders, or one route\'s', () => {
  const o = audienceOptions({ kinds: [{ value: 'staff_department', label: 'A department\'s staff' }, { value: 'guardians_riders', label: 'Bus riders\' families' }],
    lists: { staff_department: [{ value: 'transportation', label: 'Transportation' }], guardians_riders: [{ value: 'r-1', label: 'Route 1' }] } });
  assert.deepEqual(o.map(x => x.value), ['staff_department|transportation', 'guardians_riders|', 'guardians_riders|r-1']);
  assert.equal(o[1].label, 'Bus riders\' families: every route');
  assert.deepEqual(audienceOptions({ kinds: [{ value: 'guardians_riders', label: 'Bus riders\' families' }], lists: {} }).map(x => x.value), ['guardians_riders|']);
});

test('a department with no families is offered its staff only, and nobody gets an empty answer wrong', () => {
  assert.deepEqual(audienceOptions({ kinds: [{ value: 'staff_department', label: 'A department\'s staff' }], lists: { staff_department: [{ value: 'maintenance', label: 'Maintenance' }] } })
    .map(x => x.value), ['staff_department|maintenance']);
  assert.deepEqual(audienceOptions({}), []);
  assert.deepEqual(audienceOptions({ allowed: false, reason: 'Sign in.' }), []);
});

test('the form reads the list from the server and no longer offers every kind with a typed "which"', () => {
  assert.match(page, /rpc\('comm_audience_choices'\)/);
  assert.match(page, /audienceOptions\(c\)/);
  assert.doesNotMatch(page, /name: 'kind', label: 'Or: who it goes to', type: 'select', options: KINDS/);
});
