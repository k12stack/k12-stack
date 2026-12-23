// Any district's file to our sheets, on the device (app/setup-files.js). Every row here is made up.
import { readFileSync } from 'node:fs';
import test from 'node:test';
import assert from 'node:assert/strict';
import { sendable, cells, gaps, tableOf, shape, shapes, secretColumns, applyMap, holes, csv } from '../setup-files.js';

const EXPORT = `Practice ISD,,,\r\nWork Order Listing,,,\r\n,,,\r\nRequest ID,Subject,Building,Date Submitted\r\nWO-1,"Leak, under sink",Oak Hill,12/01/2026\r\nWO-2,Door sticks,Cedar,12/02/2026\r\nRequest ID,Subject,Building,Date Submitted\r\nWO-3,Light out,Cedar,12/03/2026\r\nTotal,3,,\r\n`;
test('the column names are found under title lines; repeats, blanks and totals are left out', () => {
  const t = tableOf(cells(EXPORT));
  assert.deepEqual(t.headers, ['Request ID', 'Subject', 'Building', 'Date Submitted']);
  assert.equal(t.rows.length, 3); assert.equal(t.rows[0].Subject, 'Leak, under sink'); assert.equal(t.skipped.length, 1);
});
test('tabs, semicolons and two columns with one name', () => {
  assert.deepEqual(tableOf(cells('Name\tName\tGrade\nAda\tMoss\t3\n')).headers, ['Name', 'Name (2)', 'Grade']);
  assert.equal(tableOf(cells('Key;School\nOAK;Oak Hill\n')).rows[0].School, 'Oak Hill');
});
test('a PDF: columns stand apart, and a line that does not line up is said, not guessed', () => {
  const t = tableOf(gaps('Bus   Kind   Seats\nP-1   School bus   71\nP-2   School bus\nP-3   Van   12'), true);
  assert.equal(t.rows.length, 2); assert.equal(t.skipped[0].why, 'its columns did not line up');
});
test('only the shape of a value is ever sent', () => {
  assert.equal(shape('Maria Lopez'), 'a a'); assert.equal(shape('maria.lopez@x.org'), 'a.a@a.a'); assert.equal(shape('José 12/01/2026'), 'aa 99/99/9999'.replace('aa', 'a'));
  const t = tableOf(cells('Name,Email,Born\nMaria Lopez,maria@x.org,2/3/2015\nBen Ode,ben@x.org,2/4/2015\n'));
  assert.ok(!/[b-zB-Z0-8]/.test(Object.values(shapes(t)).join('')), 'no letter but a, no digit but 9');
});
test('a column that looks like Social Security numbers is caught, an account code is not', () => {
  const t = tableOf(cells('Name,Id No,Account\nAda Moss,512-44-9876,199-51-6319\n'));
  assert.deepEqual(secretColumns(t), ['Id No']);
});
test('a column nobody matched is never in the rows', () => {
  const t = tableOf(cells('First,Last,Salary,Site\nAda,Moss,50000,Oak Hill\n'));
  const rows = applyMap(t, { full_name: { from: ['First', 'Last'], how: 'join' }, location: { from: ['Site'] }, level: { how: 'same', value: '4' } }, { location: { 'oak hill': 'OAK' } });
  assert.deepEqual(rows, [{ full_name: 'Ada Moss', location: 'OAK', level: '4' }]);
});
test('names split both ways', () => {
  const t = tableOf(cells('Student;Gr\n"Moss, Ada B";3\nBen Lake;4\n')), m = { last_name: { from: ['Student'], how: 'last' }, first_name: { from: ['Student'], how: 'first' } };
  assert.deepEqual(applyMap(t, m), [{ last_name: 'Moss', first_name: 'Ada' }, { last_name: 'Lake', first_name: 'Ben' }]);
});
test('empty required cells are found before anything is sent; a sheet cannot carry a formula', () => {
  assert.deepEqual(holes([{ key: 'A' }, { key: 'B', name: 'Bee' }], [{ name: 'key', required: true }, { name: 'name', required: true }]), [{ row: 1, missing: ['name'] }]);
  assert.equal(csv(['a', 'b'], [{ a: '=1+1', b: '-5' }]), "a,b\r\n'=1+1,-5\r\n");
});

// What the server is told (0562). The names it knows come from known_headers.
const KNOWN = { names: ['campus', 'email', 'first name', 'full name', 'last name', 'name', 'room number', 'school', 'ssn last four', 'title'], parts: ['room number', 'first name', 'last name', 'title'] };
test('a column is called by a name we know, part of one, or its number', () => {
  const { sent, held } = sendable(['School', 'E-mail', 'Student Last Name (Legal)', 'Room_Number', 'ROOM NUMBER', 'Notes from Ms. Lopez'], { ...KNOWN, names: [...KNOWN.names, 'e mail'] });
  assert.deepEqual(sent, { School: 'school', 'E-mail': 'e mail', 'Student Last Name (Legal)': 'last name 3', Room_Number: 'room number', 'ROOM NUMBER': 'room number 5', 'Notes from Ms. Lopez': 'column 6' });
  assert.deepEqual(held, {});
});
test('a file with no line of column names sends none of its first row, and neither does a pattern', () => {
  const rows = [['Maria Lopez', '512-44-9876', 'mlopez@example.org', '(281) 555-0142', '4410 Oak St', '03/14/2015', 'José Núñez', 'S1029384'], ['Dev Patel', '', 'dpatel@example.org', '281-555-0143', '12 Elm', '04/02/2014', 'Zoë Q', 'S1029385']];
  const t = { headers: rows[0], rows: rows.map(r => Object.fromEntries(rows[0].map((h, i) => [h, r[i]]))) }, { sent, held } = sendable(t.headers, KNOWN);
  assert.deepEqual([Object.values(sent), held], [['column 1', 'column 2', 'column 3', 'column 4', 'column 5', 'column 6', 'column 7', 'column 8'], {}]);
  const all = JSON.stringify([Object.values(sent), Object.values(shapes(t))]);
  for (const word of rows.flat().flatMap(c => c.split(/[^\p{L}\p{N}]+/u)).filter(w => w.length > 1)) assert.ok(!all.toLowerCase().includes(word.toLowerCase()), word);
  for (const x of Object.values(shapes(t))) assert.match(x, /^[a9@/.,:$()#+ -]*$/);
});
test('a column of identity, bank or sign-in numbers stays, under any name', () => {
  assert.deepEqual(sendable(['Emp SSN', 'Routing #', 'School'], KNOWN), { sent: { School: 'school' }, held: { 'Emp SSN': 'identity numbers', 'Routing #': 'bank, card or sign-in numbers' } });
});
test('the screens ask with those names and nothing else of the file', () => {
  const s = readFileSync(new URL('../setup.js', import.meta.url), 'utf8');
  for (const [call] of s.matchAll(/rpc\('(match_file|save_match)', \{[^;]*?\}\)/g)) assert.doesNotMatch(call, /tab\.|t\.headers|t\.rows/, call);
  assert.equal([...s.matchAll(/rpc\('match_file'/g)].length, 2);
});
