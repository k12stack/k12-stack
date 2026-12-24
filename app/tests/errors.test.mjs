// Dec 21: the ask showed "canceling statement due to statement timeout". The website shows the database's own errors
// in plain words, as the phone does (ServerError.plain), and keeps what a stack wrote for people as it is.
import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { plainError } from '../steady.js';

const ui = readFileSync(new URL('../ui.js', import.meta.url), 'utf8');

test('a database error is never shown raw on the website', () => {
  assert.equal(plainError({ code: '57014', message: 'canceling statement due to statement timeout' }),
    'K12 Stack took too long to answer. Try again in a moment.');
  assert.equal(plainError({ code: '42883', message: 'function foo(integer) does not exist' }),
    "This part of K12 Stack isn't ready yet. Try again in a moment. If it keeps happening, tell your district's K12 Stack team.");
  assert.equal(plainError({ code: '23505', message: 'duplicate key value violates unique constraint' }),
    "Something went wrong in K12 Stack. Try again in a moment. If it keeps happening, tell your district's K12 Stack team.");
  assert.equal(plainError({ code: '42501', message: 'permission denied for function payroll_app' }), "You don't have access to that in K12 Stack.");
  assert.equal(plainError({ code: 'P0001', message: 'Enter a first day and a last day on or after it.' }), 'Enter a first day and a last day on or after it.');
  assert.equal(plainError({ message: 'Failed to fetch' }), "K12 Stack can't be reached. Check your connection and try again.");
});

test('every call the website makes goes through plainError', () => {
  assert.equal((ui.match(/await answer\(at, \w+, error, status\);/g) || []).length, 2, 'rpc and sel both go through answer(), which throws trouble()');
  assert.ok(!/throw new Error\(error\.message\)/.test(ui), 'no raw error.message is thrown');
});
