// The file route of the signatures function: a staff signer's own sign-in reaches the database, and nobody else's does.
import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { linkHeaders, fileForLink } from './link.js';

const LINK = 'a0000000-0000-0000-0000-000000000001.' + 'f'.repeat(64);
const req = h => new Headers({ 'user-agent': 'test', 'x-forwarded-for': '192.0.2.1', ...h });
// the database's rule for a link that asks for the person's own sign-in ('Sign-in') or for nothing more ('Link')
const db = (verify, seen = []) => async (headers, token) => {
  seen.push(headers); assert.equal(token, LINK);
  if (headers.Authorization === 'Bearer stale') return { data: null, error: { message: 'JWT expired' }, status: 401 };
  return { error: null, status: 200, data: verify === 'Link' || headers.Authorization === 'Bearer owen'
    ? { allowed: true, path: 'org/env/x.pdf' } : { allowed: false, reason: 'This link can\'t open the document now.' } };
};

test('a staff signer who is signed in opens the document from their link', async () => {
  const seen = [], r = await fileForLink(db('Sign-in', seen), req({ authorization: 'Bearer owen' }), LINK);
  assert.equal(r.status, 200); assert.equal(r.file.path, 'org/env/x.pdf');
  assert.deepEqual(seen, [{ 'x-forwarded-for': '192.0.2.1', 'user-agent': 'test', Authorization: 'Bearer owen' }]);
});

test('the same link in anyone else\'s hands is still refused', async () => {
  for (const h of [{}, { authorization: 'Bearer cora' }, { authorization: 'Basic b3dlbg==' }]) {
    const r = await fileForLink(db('Sign-in'), req(h), LINK);
    assert.equal(r.status, 403); assert.equal(r.file, undefined);
  }
});

test('an emailed link needs no sign-in, and an expired one in the browser does not shut it out', async () => {
  assert.equal((await fileForLink(db('Link'), req({}), LINK)).status, 200);
  assert.equal((await fileForLink(db('Link'), req({ authorization: 'Bearer stale' }), LINK)).status, 200);
});

test('a staff signer whose sign-in expired is told to sign in again (the phone refreshes on 401)', async () => {
  const r = await fileForLink(db('Sign-in'), req({ authorization: 'Bearer stale' }), LINK);
  assert.equal(r.status, 401); assert.match(r.error, /Sign in again/);
});

test('only a bearer sign-in is passed on', () => {
  assert.equal(linkHeaders(req({ authorization: 'Bearer a b' })).Authorization, undefined);
  assert.equal(linkHeaders(req({ authorization: 'Bearer owen' }), false).Authorization, undefined);
});

test('the function asks through fileForLink with the public key, never the service key', () => {
  const src = readFileSync(new URL('./index.ts', import.meta.url), 'utf8');
  const route = src.slice(src.indexOf("what === 'file'"), src.indexOf("'Unknown route'"));
  assert.match(route, /fileForLink\(ask, req\.headers, token\)/);
  assert.match(route, /env\('SUPABASE_ANON_KEY'\)/);
  assert.ok(!/SERVICE_ROLE|admin\.rpc/.test(route));
});
