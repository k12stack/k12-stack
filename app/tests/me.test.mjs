// The App (app/me/) is only an interface (docs/design/app.md; work order 2026-12-10, phase 2).
// It may call only the server functions the demo already answers, read no table of record, and write nothing itself.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync, readdirSync } from 'node:fs';

const root = new URL('../../', import.meta.url);
const files = readdirSync(new URL('app/me/', root)).filter(f => f.endsWith('.js'));
const src = files.map(f => readFileSync(new URL('app/me/' + f, root), 'utf8')).join('\n');

// Add a function here only when the demo answers it, in the same pull request that makes the App call it.
const MAY_CALL = new Set(['whoami', 'switch_hat', 'start_demo', 'end_demo', 'my_work', 'my_work_review', 'my_day', 'my_measures', 'save_my_measures']);

test('the App calls only the demo\'s own server functions', () => {
  const called = new Set([...src.matchAll(/\brpc\(\s*'([a-z_0-9]+)'/g)].map(m => m[1]));
  for (const fn of called) assert.ok(MAY_CALL.has(fn), `app/me calls ${fn}(), which is not on the list in app/tests/me.test.mjs`);
  assert.doesNotMatch(src, /\bsb\.rpc\(|\bact\(/, 'every call goes through rpc(), so this test sees it');
});

test('the App reads no table of record and writes nothing', () => {
  const tables = new Set([...src.matchAll(/\bsel\(\s*'([a-z_]+)'/g)].map(m => m[1]));
  assert.deepEqual([...tables], ['demo_personas'], 'the only table it reads is the demo district\'s list of people to try');
  assert.doesNotMatch(src, /\.from\(|\.insert\(|\.update\(|\.delete\(|\.upsert\(/, 'no direct table access');
  assert.doesNotMatch(src, /localStorage/, 'a person\'s choices are kept in Core, not only in the browser');
});

test('the only thing the App saves is a person\'s own display choice', () => {
  const writes = [...src.matchAll(/\brpc\(\s*'([a-z_0-9]+)'/g)].map(m => m[1]).filter(f => !/^(whoami|my_|start_demo|end_demo|switch_hat)/.test(f));
  assert.deepEqual([...new Set(writes)], ['save_my_measures']);
});

test('a to-do cannot be closed from the App', () => {
  assert.doesNotMatch(src, /type="checkbox"|complete_assignment|approve_|deny_/, 'no tick box and no decision: the stack\'s own screen does the work');
});

test('the App is served at /me and is published with the demo', () => {
  const v = JSON.parse(readFileSync(new URL('vercel.json', root), 'utf8'));
  assert.ok(v.rewrites.some(r => r.source === '/me' && r.destination === '/app/me/index.html'));
  const html = readFileSync(new URL('app/me/index.html', root), 'utf8');
  assert.doesNotMatch(html, /<script(?![^>]*\bsrc=)/, 'no inline script (the content policy forbids it)');
});
