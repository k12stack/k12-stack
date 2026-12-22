// Dec 21: the ask showed "canceling statement due to statement timeout". The website shows the database's own errors
// in plain words, as the phone does (ServerError.plain), and keeps what a stack wrote for people as it is.
import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { dirname, join } from 'node:path';

const root = join(dirname(fileURLToPath(import.meta.url)), '..', '..');
const ui = readFileSync(join(root, 'app', 'ui.js'), 'utf8');
const src = ui.match(/export function plainError\(e\) \{[\s\S]*?\n\}/);
assert.ok(src, 'plainError is in app/ui.js');
const plainError = new Function(`${src[0].replace('export ', '')}; return plainError;`)();

test('a database error is never shown raw on the website', () => {
  assert.equal(plainError({ code: '57014', message: 'canceling statement due to statement timeout' }),
    'K12 Stack took too long to answer. Try again in a moment.');
  assert.equal(plainError({ code: '42883', message: 'function foo(integer) does not exist' }),
    "Something went wrong in K12 Stack. Try again in a moment. If it keeps happening, tell your district's K12 Stack team.");
  assert.equal(plainError({ code: '42501', message: 'permission denied for function payroll_app' }), "You don't have access to that in K12 Stack.");
  assert.equal(plainError({ code: 'P0001', message: 'Enter a first day and a last day on or after it.' }), 'Enter a first day and a last day on or after it.');
  assert.equal(plainError({ message: 'Failed to fetch' }), 'Failed to fetch');
});

test('every call the website makes goes through plainError', () => {
  assert.match(ui, /if \(error\) throw new Error\(plainError\(error\)\);\n  if \(data && data\.allowed === false\)/);
  assert.ok(!/throw new Error\(error\.message\)/.test(ui), 'no raw error.message is thrown');
});
