// The shared demo's filter is in the database (0731) and the one for outside services is in JavaScript. They look for the same things.
import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { GIVEN_NAMES, PLACE_WORDS, DETECTORS, scrub } from '../../supabase/functions/_shared/outbound.js';

const sql = readFileSync(new URL('../../supabase/migrations/0731_shared_demo_words.sql', import.meta.url), 'utf8');
const samples = readFileSync(new URL('./shared_demo_words_demo.test.sql', import.meta.url), 'utf8');
const words = fn => new Set(sql.split(`function ops.${fn}()`)[1].split('$n$')[1].trim().split(/\s+/));
const block = name => samples.split(`-- samples: ${name}\n`)[1].split(';\n')[0];
const found = text => { const r = scrub(text); return r !== text && (r?.text ?? r) !== text; };

test('the first names and place words are the same lists', () => {
  assert.deepEqual([...words('given_names')].sort(), [...GIVEN_NAMES].sort());
  assert.deepEqual([...words('place_words')].sort(), [...PLACE_WORDS].sort());
});
test('every kind of personal detail stopped on its way out is stopped in the demo', () => {
  const kinds = new Set([...sql.matchAll(/kind := '(\w+)'/g)].map(m => m[1]));
  assert.deepEqual(DETECTORS.filter(d => !kinds.has(d)), []);
});
// The database's is looser in three places, so that work in the demo isn't refused: a school named after a person, a budget
// account that looks like a Social Security number, and a number shorter than nine digits (an order, a tag).
test('both stop the same samples, and let the same ones through', () => {
  const stopped = [...block('stopped').matchAll(/\('(\w+)', '([^']+)'\)/g)].map(m => m[2]), kept = [...block('kept').matchAll(/\('([^']+)'\)/g)].map(m => m[1]);
  assert.equal(stopped.length, 16); assert.equal(kept.length, 5);
  assert.deepEqual(stopped.filter(s => !found(s)), []);
  assert.deepEqual(kept.filter(found), []);
});
