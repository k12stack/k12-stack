// node --test app/tests/download.test.mjs
// Downloading a list (0368): the file holds what the screen shows, the screens that never offer it match the server's own
// list, and a list drawn for anyone who isn't signed-in staff has no button.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync, readdirSync } from 'node:fs';
import { table, dl } from '../ui.js';
import { offer, OFFERED, isPrivate, cellText, readTable } from '../download.js';
import { PRIVATE } from '../../stacks/private-screens.js';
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
  for (const [s, v] of [['student_records', 'Students'], ['learning', 'Gradebook'], ['transportation', 'Riders'], ['transportation', 'My bus'], ['transportation', 'Drivers'], ['communications', 'Messages'],
    ['public_information', 'Requests'], ['business_office', 'Payroll'], ['campus', 'Staff'], ['core', 'Security'], ['business_office', 'A screen added later'], ['constructor', 'name']]) {
    offer(s, v, { id: 1 });
    assert.doesNotMatch(table(rows(20), cols), /data-tdl/, `${s}/${v}`);
  }
  offer('transportation', 'Fleet', { id: 1 });
  assert.match(table(rows(20), cols), /data-tdl/);
  offer();
});

test('the screens match the server\'s list, and each is a real screen', () => {
  const body = sql.slice(sql.indexOf('create function _list_download_offered'), sql.indexOf('create function _list_download_why_not'));
  const server = Object.fromEntries([...body.matchAll(/when '(\w+)' then array\[([^\]]*)\]/g)].map(([, k, v]) => [k, [...v.matchAll(/'([^']*)'/g)].map(x => x[1])]));
  server.business_office.push('Reports');   // 0604 adds it to the server's list
  assert.deepEqual(OFFERED, server);
  const menus = { ...Object.fromEntries(manifest.stacks.map(s => [s.id, Object.values(s.menus || {}).flat()])), core: Object.values(manifest.core.menus || { default: manifest.core.menu }).flat() };
  for (const [s, v] of Object.entries(OFFERED)) for (const x of v) assert.ok(menus[s].includes(x), `${s}/${x} is not a screen`);
});

const menus = { core: Object.values(manifest.core.menus || { default: manifest.core.menu }).flat(), ...Object.fromEntries(manifest.stacks.map(s => [s.id, Object.values(s.menus || {}).flat()])) };
test('every screen is classified: its lists may be a file, or they may not', () => {
  const missing = [], twice = [], gone = [];
  for (const [s, v] of Object.entries(menus)) for (const x of new Set(v)) { const yes = !!OFFERED[s]?.includes(x), no = !!PRIVATE[s]?.includes(x);
    if (!yes && !no) missing.push(`${s}/${x}`); if (yes && no) twice.push(`${s}/${x}`); assert.equal(isPrivate(s, x), !yes); }
  for (const [s, v] of Object.entries(PRIVATE)) for (const x of v) if (!menus[s]?.includes(x)) gone.push(`${s}/${x}`);
  assert.deepEqual(missing, [], 'Read what the new screen shows. If it can name or describe a person, add it to stacks/private-screens.js. If not, add it to OFFERED, the server\'s list and the phone\'s');
  assert.deepEqual([twice, gone], [[], []]);
  for (const [s, x] of [['student_records', 'Students'], ['campus', 'Staff'], ['hr', 'People'], ['learning', 'Gradebook'], ['hr', 'A screen added later'], ['a_new_stack', 'Overview'], ['constructor', 'name']]) assert.ok(isPrivate(s, x), `${s}/${x}`);
});

test('no page makes a file of what is on the screen except the Download button, which asks the server first', () => {
  const dir = new URL('../', import.meta.url), src = f => readFileSync(new URL(f, dir), 'utf8');
  const files = [...readdirSync(dir), ...readdirSync(new URL('pages/', dir)).map(f => `pages/${f}`)].filter(f => f.endsWith('.js'));
  assert.deepEqual(files.filter(f => /querySelectorAll\([^)]*table[^)]*\)[\s\S]{0,900}(csv|save|Blob)\(/.test(src(f)) && f !== 'download.js'), []);
  assert.ok(!files.some(f => src(f).includes('note_screen_export')), 'the wizard\'s own way out is gone (0564)');
  const d = src('download.js'), body = d.slice(d.indexOf('export async function download'));
  assert.ok(body.indexOf("await rpc('log_list_download'") > 0 && body.indexOf("await rpc('log_list_download'") < body.indexOf('new Blob('), 'the record is written before the file is made');
});

test('the phone offers the same screens', () => {
  const swift = readFileSync(new URL('../../ios/Packages/K12StackCore/Sources/K12StackCore/ListDownload.swift', import.meta.url), 'utf8');
  const phone = Object.fromEntries([...swift.slice(swift.indexOf('static let offeredScreens'), swift.indexOf('public static func offered')).matchAll(/"(\w+)": \[([^\]]*)\]/g)]
    .map(([, s, v]) => [s, v.split(', ').map(x => x.slice(1, -1))]));
  assert.deepEqual(phone, OFFERED);
});

test('every one of those lists has its share button on the phone', () => {
  const dir = new URL('../../ios/K12Stack/Views/', import.meta.url), views = readdirSync(dir).map(f => readFileSync(new URL(f, dir), 'utf8')).join('\n');
  const drawnByOneView = ['business_office', 'planning_funding', 'governance', 'core'];   // the server's answer names the screen
  const missing = Object.entries(OFFERED).filter(([s]) => !drawnByOneView.includes(s)).flatMap(([s, v]) => v.map(x => [s, x])).filter(([s, x]) => !views.includes(`ShareListButton(stack: "${s}", screen: "${x}"`)).map(x => x.join('/'));
  assert.deepEqual(missing, ['transportation/State reports'], 'State reports stay on the website (the owner, December 16)');
  for (const [, s, x] of views.matchAll(/ShareListButton\(stack: "(\w+)", screen: "([^"]+)"/g)) assert.ok(OFFERED[s]?.includes(x), `${s}/${x} is not cleared, so its button would never show`);
});

test('a vendor\'s tax id, bank details and phone never have a button, though the vendor list does', () => {
  const src = f => readFileSync(new URL(`../pages/${f}`, import.meta.url), 'utf8');
  const after = (text, from) => text.slice(text.indexOf(from), text.indexOf('download: false', text.indexOf(from)));
  for (const [f, from] of [['money-purchasing.js', 'Tax id ending'], ['money-purchasing.js', 'x.bank_name'], ['energy.js', "h: 'Phone'"], ['money.js', "h: 'Bank account'"]]) {
    const t = src(f); assert.ok(t.includes(from), from); assert.ok(after(t, from).length < 1500, `${f}: the table with ${from} says download: false`);
  }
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
