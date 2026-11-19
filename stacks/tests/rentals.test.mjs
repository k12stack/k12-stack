// Run: node --test stacks/tests/*.test.mjs
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { rentals, parseCSV, parseICS } from '../rentals/index.js';

const fake = () => { const calls = []; return { calls, rpc: async (fn, params) => { calls.push({ fn, params }); return { data: { allowed: true }, error: null }; } }; };

test('request maps to request_reservation and checks the repeat', async () => {
  const sb = fake();
  await rentals(sb).request({ venueId: 'v1', eventName: 'Practice', starts: '2026-12-01T17:00:00-06:00', ends: '2026-12-01T19:00:00-06:00', attendance: 30, repeat: 'weekly', count: 8 });
  assert.equal(sb.calls[0].fn, 'request_reservation');
  assert.equal(sb.calls[0].params.p_repeat, 'weekly');
  assert.throws(() => rentals(sb).request({ repeat: 'daily' }), /Repeat must be/);
});

test('recordPayment refuses card numbers before they leave the browser', () => {
  const r = rentals(fake());
  assert.throws(() => r.recordPayment('RES-1', 100, 'Card (processor)', '4111 1111 1111 1111'), /card number/);
  assert.throws(() => r.recordPayment('RES-1', 100, 'Venmo'), /Method must be/);
});

test('parseCSV handles quotes, commas and blank lines', () => {
  const rows = parseCSV('event,date,notes\n"Spring Gala, 2027",2027-04-03,"Says ""hi"""\n\nPractice,2027-04-05,\n');
  assert.deepEqual(rows, [{ event: 'Spring Gala, 2027', date: '2027-04-03', notes: 'Says "hi"' }, { event: 'Practice', date: '2027-04-05', notes: '' }]);
});

test('parseICS reads events, unfolds lines and unescapes text', () => {
  const ics = 'BEGIN:VCALENDAR\r\nBEGIN:VEVENT\r\nSUMMARY:U12 practice\\, field 2\r\nLOCATION:Riverbend\r\n  Elementary\r\nDTSTART;TZID=America/Chicago:20270405T170000\r\nDTEND:20270405T190000\r\nEND:VEVENT\r\nBEGIN:VEVENT\r\nSUMMARY:All day\r\nDTSTART;VALUE=DATE:20270410\r\nEND:VEVENT\r\nEND:VCALENDAR';
  assert.deepEqual(parseICS(ics), [
    { summary: 'U12 practice, field 2', location: 'Riverbend Elementary', starts: '2027-04-05T17:00:00', ends: '2027-04-05T19:00:00' },
    { summary: 'All day', starts: '2027-04-10T00:00:00' },
  ]);
});
