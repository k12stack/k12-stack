// node supabase/functions/oneroster-pull/roster.test.mjs
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { tokenRequest, flatten, pages, pullOneRoster, pullEdFi, mapRows, COLLECTIONS } from './roster.js';

const fake = (data, calls = []) => async (url, init) => {
  calls.push({ url, init });
  const u = new URL(url); const key = u.pathname.split('/').pop();
  const limit = +u.searchParams.get('limit'), offset = +u.searchParams.get('offset');
  const all = data[key] || [];
  return { ok: true, status: 200, json: async () => (data.__bare ? all.slice(offset, offset + limit) : { [key]: all.slice(offset, offset + limit) }) };
};

test('the token request is client credentials with HTTP Basic', () => {
  const { url, init } = tokenRequest('https://x.example/oauth/token', 'id', 'secret');
  assert.equal(url, 'https://x.example/oauth/token');
  assert.equal(init.headers.Authorization, 'Basic ' + btoa('id:secret'));
  assert.match(init.body, /grant_type=client_credentials/);
});

test('a REST object becomes the CSV row the importer reads', () => {
  const row = flatten({ sourcedId: 'c1', status: 'active', title: 'Math 3', course: { href: 'h', sourcedId: 'co1', type: 'course' },
    school: { sourcedId: 's1' }, terms: [{ sourcedId: 't1' }, { sourcedId: 't2' }], grades: ['03', '04'], periods: ['1'] });
  assert.deepEqual(row, { sourcedId: 'c1', status: 'active', title: 'Math 3', courseSourcedId: 'co1', schoolSourcedId: 's1',
    termSourcedIds: 't1,t2', grades: '03,04', periods: '1' });
});

test('OneRoster 1.2 roles give the primary role', () => {
  const row = flatten({ sourcedId: 'u1', roles: [{ roleType: 'secondary', role: 'aide' }, { roleType: 'primary', role: 'teacher', org: { sourcedId: 's1' } }] });
  assert.equal(row.role, 'teacher');
  assert.equal(row.primaryOrgSourcedId, 's1');
});

test('paging reads every page and stops on a short one', async () => {
  const calls = [];
  const users = Array.from({ length: 25 }, (_, i) => ({ sourcedId: 'u' + i }));
  const got = await pages(fake({ users }, calls), 'https://r.example/users', 'tok', 'users', 10);
  assert.equal(got.length, 25);
  assert.equal(calls.length, 3);
  assert.equal(calls[0].init.headers.Authorization, 'Bearer tok');
});

test('a failed page stops the pull', async () => {
  await assert.rejects(pages(async () => ({ ok: false, status: 401 }), 'https://r.example/users', 't', 'users'), /401/);
});

test('the whole roster comes back as the CSV bundle', async () => {
  const files = await pullOneRoster(fake({ orgs: [{ sourcedId: 'o1', name: 'Riverbend', type: 'school' }] }), 'https://r.example/', 't');
  assert.deepEqual(Object.keys(files), COLLECTIONS.map(c => c[1]));
  assert.equal(files['orgs.csv'][0].name, 'Riverbend');
});

test('Ed-Fi answers a bare list, and only a resource name is accepted', async () => {
  const got = await pullEdFi(fake({ __bare: true, students: [{ studentUniqueId: '1' }] }), 'https://e.example/api', 't', 'students');
  assert.equal(got.length, 1);
  await assert.rejects(pullEdFi(fake({}), 'https://e.example/api', 't', '../x'), /resource/);
});

test('mappings shape rows for the sync engine', () => {
  assert.deepEqual(mapRows([{ vendorNumber: 'V1', name: { legal: 'Acme' } }], [{ local_field: 'key', remote_field: 'vendorNumber' }, { local_field: 'name', remote_field: 'name.legal' }]),
    [{ key: 'V1', name: 'Acme' }]);
});
