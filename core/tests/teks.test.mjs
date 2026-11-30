// The TEKS reader (app/teks.js). The package below is SYNTHETIC: real structure, invented text.
// Run: node --test core/tests/teks.test.mjs
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { parseCasePackage, parseCaseCsv, toCsv, kindOf } from '../../app/teks.js';

const item = (identifier, humanCodingScheme, CFItemType, fullStatement, extra = {}) =>
  ({ identifier, humanCodingScheme, CFItemType, fullStatement, uri: `https://teks.example/uri/${identifier}`, ...extra });
const child = (c, p) => ({ associationType: 'isChildOf', originNodeURI: { identifier: c }, destinationNodeURI: { identifier: p } });
const pkg = {
  CFDocument: { title: 'Synthetic Mathematics TEKS', subject: ['Mathematics'], adoptionStatus: 'Adopted', statusStartDate: '2020-08-01' },
  CFItems: [
    item('c', '111.99', 'Course', '§111.99. Grade 7, Adopted 2099.', { educationLevel: ['07'] }),
    item('i', '111.99.a', 'Introduction', 'Synthetic introduction text.'),
    item('k3', '111.99.b.3', 'Knowledge and Skills', 'Synthetic knowledge and skills statement three.'),
    item('a', '111.99.b.3.A', 'Student Expectation', 'Synthetic student expectation A.'),
    item('b', '111.99.b.3.B', 'Student Expectation', 'Synthetic student expectation B.'),
    item('bi', '111.99.b.3.B.i', 'Breakout', 'Synthetic breakout i.'),
    item('old', '111.99.b.3.C', 'Student Expectation', 'Synthetic, no longer in effect.', { statusEndDate: '2001-01-01' }),
  ],
  CFAssociations: [child('i', 'c'), child('k3', 'c'), child('a', 'k3'), child('b', 'k3'), child('bi', 'b'), child('old', 'k3')],
};

test('a CASE package becomes standards rows with their 19 TAC place', () => {
  const r = parseCasePackage(pkg, { today: '2026-11-29' });
  assert.deepEqual(r.counts, { knowledge_skill: 1, student_expectation: 2, breakout: 1 });
  const a = r.rows.find(x => x.case_id === 'a');
  assert.equal(a.code, '111.99.b.3.A');
  assert.equal(a.tac_section, '§111.99');
  assert.equal(a.knowledge_skill, '(3)');
  assert.equal(a.student_expectation, '(A)');
  assert.equal(a.type, 'student_expectation');
  assert.equal(a.grade, '7');
  assert.equal(a.subject, 'Mathematics');
  assert.equal(a.course_title, 'Grade 7');
  assert.equal(a.statement, 'Synthetic student expectation A.', 'the text is TEA\'s, unchanged');
  assert.equal(a.source_url, 'https://teks.example/uri/a');
  const bi = r.rows.find(x => x.case_id === 'bi');
  assert.deepEqual([bi.type, bi.student_expectation, bi.breakout], ['breakout', '(B)', '(i)']);
  assert.equal(r.rows.find(x => x.case_id === 'k3').student_expectation, '');
});

test('introductions and containers are left out, and ended items are skipped', () => {
  const r = parseCasePackage(pkg, { today: '2026-11-29' });
  assert.ok(!r.rows.some(x => ['c', 'i', 'old'].includes(x.case_id)));
  assert.equal(r.skipped.ended, 1);
});

test('TEKS adopted but not yet effective, or ended, are flagged', () => {
  const later = parseCasePackage({ ...pkg, CFDocument: { ...pkg.CFDocument, statusStartDate: '2030-08-01' } }, { today: '2026-11-29' });
  assert.match(later.warnings.join(' '), /take effect 2030-08-01/);
  const ended = parseCasePackage({ ...pkg, CFDocument: { ...pkg.CFDocument, statusEndDate: '2020-01-01' } }, { today: '2026-11-29' });
  assert.match(ended.warnings.join(' '), /ended 2020-01-01/);
});

test('without a subject in the file, the 19 TAC chapter names it', () => {
  const r = parseCasePackage({ ...pkg, CFDocument: { title: 'x' } }, { today: '2026-11-29' });
  assert.equal(r.rows[0].subject, 'Mathematics');
});

test('the CASE CSV reads the same way, with common column names', () => {
  const rows = pkg.CFItems.map(i => ({ Identifier: i.identifier, 'Full Statement': i.fullStatement, 'Human Coding Scheme': i.humanCodingScheme,
    'CFItemType': i.CFItemType, 'Education Level': (i.educationLevel || []).join(','), URI: i.uri, statusEndDate: i.statusEndDate || '',
    isChildOf: (pkg.CFAssociations.find(a => a.originNodeURI.identifier === i.identifier) || { destinationNodeURI: {} }).destinationNodeURI.identifier || '' }));
  const r = parseCaseCsv(rows, { subject: 'Mathematics' }, { today: '2026-11-29' });
  assert.deepEqual(r.counts, { knowledge_skill: 1, student_expectation: 2, breakout: 1 });
  assert.equal(r.rows.find(x => x.case_id === 'b').knowledge_skill, '(3)');
  assert.throws(() => parseCaseCsv([{ foo: 1 }]), /identifier and fullStatement/);
});

test('anything that isn\'t a CASE file is refused plainly', () => {
  assert.throws(() => parseCasePackage({ hello: 1 }), /CASE package/);
});

test('item types fall back to the coding when TEA\'s type is missing', () => {
  assert.equal(kindOf('', '111.99.b.3.A'), 'student_expectation');
  assert.equal(kindOf('', '111.99.b.3.A.ii'), 'breakout');
  assert.equal(kindOf('', '111.99.b.3'), 'knowledge_skill');
});

test('the CSV for the standards import has the import\'s columns and quotes text', () => {
  const csv = toCsv([{ framework: 'TEKS', code: 'x', statement: 'has, a comma and "quotes"' }]);
  assert.match(csv.split('\n')[0], /^framework,code,statement,subject,grade,case_id/);
  assert.match(csv, /"has, a comma and ""quotes"""/);
});
