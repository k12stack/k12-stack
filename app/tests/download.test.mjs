// node --test app/tests/download.test.mjs
// Downloading a list (0368): the file holds what the screen shows, the screens that never offer it match the server's own
// list, and a list drawn for anyone who isn't signed-in staff has no button.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { table, dl } from '../ui.js';
import { offer, NEVER, cellText, readTable } from '../download.js';
import manifest from '../../stacks/manifest.js';

const sql = readFileSync(new URL('../../supabase/migrations/0368_downloads_and_copies.sql', import.meta.url), 'utf8');
const rows = n => Array.from({ length: n }, (_, i) => ({ a: `Row ${i}`, b: i }));
const cols = [{ h: 'Name', k: 'a' }, { h: 'Amount', num: true, k: 'b' }];

test('the button is on every list, long or short, and only for signed-in staff', () => {
  offer('business_office', 'Vendors', null);
  assert.doesNotMatch(table(rows(20), cols), /data-tdl/);
  offer('business_office', 'Vendors', { id: 1 });
  assert.equal(dl.on, true);
  for (const n of [1, 8, 9, 300]) assert.equal(table(rows(n), cols).match(/data-tdl/g).length, 1, `${n} rows`);
  assert.match(table(rows(3), cols, { search: false }), /data-tdl/);
  assert.doesNotMatch(table(rows(3), cols, { download: false }), /data-tdl/);
  assert.doesNotMatch(table([], cols), /data-tdl/);
});

test('no button where a list can name students or holds private facts', () => {
  for (const [s, v] of [['student_records', 'Students'], ['learning', 'Gradebook'], ['transportation', 'Riders'], ['business_office', 'Payroll'], ['core', 'Security']]) {
    offer(s, v, { id: 1 });
    assert.doesNotMatch(table(rows(20), cols), /data-tdl/, `${s}/${v}`);
  }
  offer('transportation', 'Fleet', { id: 1 });
  assert.match(table(rows(20), cols), /data-tdl/);
  offer();
});

test('the screens match the server\'s list, and each is a real screen', () => {
  const body = sql.slice(sql.indexOf('create function _list_download_why_not'), sql.indexOf('create function log_list_download'));
  const server = {};
  for (const m of body.matchAll(/p_stack = '(\w+)' and p_screen (?:= ('[^']+')|in \(([^)]*)\))/g)) (server[m[1]] ||= []).push(...(m[2] || m[3]).split(', ').map(x => x.slice(1, -1)));
  for (const m of body.matchAll(/p_stack in \(([^)]*)\)\n/g)) for (const s of m[1].split(', ')) server[s.slice(1, -1)] = '*';
  if (/or p_stack = 'elevate' or|when p_stack = 'elevate' or/.test(body)) server.elevate = '*';
  const sort = o => Object.fromEntries(Object.entries(o).sort().map(([k, v]) => [k, v === '*' ? v : [...v].sort()]));
  assert.deepEqual(sort(NEVER), sort(server));
  const menus = { ...Object.fromEntries(manifest.stacks.map(s => [s.id, Object.values(s.menus || {}).flat()])), core: Object.values(manifest.core.menus || { default: manifest.core.menu }).flat() };
  for (const [s, v] of Object.entries(NEVER)) if (v !== '*') for (const x of v) assert.ok(menus[s].includes(x), `${s}/${x} is not a screen`);
});

test('the phone leaves out the same screens', () => {
  const swift = readFileSync(new URL('../../ios/Packages/K12StackCore/Sources/K12StackCore/ListDownload.swift', import.meta.url), 'utf8');
  const phone = Object.fromEntries([...swift.slice(swift.indexOf('static let never'), swift.indexOf('public static func offered')).matchAll(/"(\w+)": \[([^\]]*)\]/g)]
    .map(([, s, v]) => [s, v === '"*"' ? '*' : v.split(', ').map(x => x.slice(1, -1))]));
  assert.deepEqual(phone, NEVER);
});

test('who a device is assigned to stays out of the file', () => {
  assert.match(readFileSync(new URL('../pages/it-inventory.js', import.meta.url), 'utf8'), /class="small muted nodl">\$\{esc\(r\.assigned\)\}/);
  const who = { ...E('DIV', 'Assigned to a student'), matches: q => q.split(', ').includes('.nodl') };
  assert.equal(cellText(E('TD', 'Riverbend Elementary', who)), 'Riverbend Elementary');
});

// Enough of a page to read a table from
const T = data => ({ nodeType: 3, data });
const E = (nodeName, ...kids) => ({ nodeType: 1, nodeName, childNodes: kids.map(k => (typeof k === 'string' ? T(k) : k)),
  matches: q => q.split(', ').includes(nodeName.toLowerCase()), classList: { contains: () => false } });
const num = (...k) => ({ ...E('TH', ...k), classList: { contains: c => c === 'num' } });
const row = (no, ...cells) => ({ dataset: { no }, cells: cells.map(c => E('TD', ...[].concat(c))) });

test('a cell reads as it does on the screen, without its buttons', () => {
  assert.equal(cellText(E('TD', E('B', 'V-100'), ' Oak  Supply', E('DIV', 'Net 30 · Active'), E('BUTTON', 'Edit'))), 'V-100 Oak Supply; Net 30 · Active');
});

test('the file has the rows the search leaves in, amounts as numbers, and no column of buttons', () => {
  const t = { tHead: { rows: [{ cells: [E('TH', 'Vendor'), num('Paid'), E('TD'), E('TD')] }] },
    tBodies: [{ rows: [row('', 'Oak Supply', '$1,200.50', [E('BUTTON', 'Open')], 'Active'), row('1', 'Hidden by the search', '$5', '', ''), row(undefined, 'Elm', '-$3', '', '')] }] };
  assert.deepEqual(readTable(t), { columns: ['Vendor', 'Paid', 'More'], rows: [['Oak Supply', '1200.50', 'Active'], ['Elm', '-3', '']] });
});
