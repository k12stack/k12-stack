// Any district's file to our sheets, on the device (app/setup-files.js). Every row here is made up.
import test from 'node:test';
import assert from 'node:assert/strict';
import { cells, gaps, tableOf, shape, shapes, secretColumns, applyMap, holes, csv } from '../setup-files.js';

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
