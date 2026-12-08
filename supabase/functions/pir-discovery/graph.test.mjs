// node supabase/functions/pir-discovery/graph.test.mjs
// The Microsoft 365 connector against the simulator. This proves the connector's own logic. It does not prove that a
// live tenant answers the same way: that is a district's first connection, recorded by a person.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { GRAPH, tokenRequest, searchString, inDates, runPlan, checkTenant, searchMailbox, mailItem, fileItem } from './graph.js';
import { simulatorFetch, MAILBOXES, FILES } from './simulator.js';

const ctx = { base: GRAPH, token: 'simulated' };
const PIO = 'pio@sample-isd.example', TRN = 'transportation@sample-isd.example', FAC = 'facilities@sample-isd.example';

test('the token request is client credentials for Graph, sent to the tenant', () => {
  const { url, init } = tokenRequest('tenant-1', 'app-1', 's3cret');
  assert.equal(url, 'https://login.microsoftonline.com/tenant-1/oauth2/v2.0/token');
  assert.match(init.body, /grant_type=client_credentials/);
  assert.match(init.body, /scope=https%3A%2F%2Fgraph\.microsoft\.com%2F\.default/);
  assert.equal(init.method, 'POST');
});

test('quotes in the words cannot end the search string early', () => {
  assert.equal(searchString('  route "14"  change\\ '), 'route 14 change');
});

test('a day counts whole, and an item with no date is not inside a range', () => {
  assert.ok(inDates('2026-11-03T23:59:00Z', '2026-11-03', '2026-11-03'));
  assert.ok(!inDates('2026-11-04T00:00:00Z', null, '2026-11-03'));
  assert.ok(!inDates(null, '2026-01-01', null));
  assert.ok(inDates(null, null, null));
});

test('mail is searched one named mailbox at a time, every page read', async () => {
  const f = simulatorFetch({ pageSize: 2 });
  const out = await runPlan(f, ctx, { part: 'mail', terms: 'route 14', custodians: [PIO, TRN] });
  assert.equal(out.ok, true);
  assert.deepEqual(out.searched, [{ where: PIO, found: 2, more: false }, { where: TRN, found: 3, more: false }]);
  assert.equal(out.items.length, 5);
  assert.ok(f.calls.filter(c => c.url.includes(encodeURIComponent(TRN))).length === 2, 'three matches at two a page is two requests');
  assert.ok(f.calls.every(c => c.method === 'GET'), 'reading mail sends nothing but GET');
  assert.ok(f.calls.every(c => !/\$select=[^&]*body/.test(c.url)), 'no body is asked for');
});

test('the same message in two mailboxes carries the same duplicate key, and each copy is kept', async () => {
  const out = await runPlan(simulatorFetch(), ctx, { part: 'mail', terms: 'route 14 change', custodians: [PIO, TRN] });
  assert.equal(out.items.length, 2);
  assert.equal(out.items[0].dup_key, out.items[1].dup_key);
  assert.notEqual(out.items[0].ref, out.items[1].ref);
  assert.deepEqual(out.items.map(i => i.held_by), [PIO, TRN]);
  assert.ok(out.items.every(i => !('body' in i) && !JSON.stringify(i).includes('no longer stop')), 'nothing of the body comes back');
});

test('dates are applied to what came back', async () => {
  const all = await runPlan(simulatorFetch(), ctx, { part: 'mail', terms: 'route 14', custodians: [TRN] });
  const late = await runPlan(simulatorFetch(), ctx, { part: 'mail', terms: 'route 14', custodians: [TRN], from: '2026-01-01' });
  const day = await runPlan(simulatorFetch(), ctx, { part: 'mail', terms: 'route 14', custodians: [TRN], from: '2026-11-05', to: '2026-11-05' });
  assert.equal(all.items.length, 3);
  assert.equal(late.items.length, 2);
  assert.deepEqual(day.items.map(i => i.title), ['RE: Route 14 stop at Elm (sample)']);
});

test('a mailbox that cannot be read fails the whole search, and nothing is kept from the others', async () => {
  const out = await runPlan(simulatorFetch(), ctx, { part: 'mail', terms: 'route 14', custodians: [PIO, 'locked@sample-isd.example'] });
  assert.equal(out.ok, false);
  assert.equal(out.items.length, 0);
  assert.equal(out.searched[1].error, '403 ErrorAccessDenied');
  const gone = await runPlan(simulatorFetch(), ctx, { part: 'mail', terms: 'route 14', custodians: ['nobody@sample-isd.example'] });
  assert.equal(gone.ok, false);
  assert.match(gone.searched[0].error, /^404/);
});

test('a mailbox with nothing matching is searched and empty, not an error', async () => {
  const out = await runPlan(simulatorFetch(), ctx, { part: 'mail', terms: 'cafeteria', custodians: [FAC] });
  assert.equal(out.ok, true);
  assert.deepEqual(out.searched, [{ where: FAC, found: 0, more: false }]);
});

test('a wrong token is refused, and the search says so', async () => {
  const out = await runPlan(simulatorFetch(), { ...ctx, token: 'wrong' }, { part: 'mail', terms: 'route 14', custodians: [PIO] });
  assert.equal(out.ok, false);
  assert.equal(out.searched[0].error, '401 InvalidAuthenticationToken');
});

test('at the limit of one search, the mailbox is reported as cut short', async () => {
  const many = Array.from({ length: 1000 }, (_, i) => ({ id: 'm' + i, subject: 'Route 14', receivedDateTime: '2026-11-01T00:00:00Z' }));
  const f = async () => ({ ok: true, status: 200, json: async () => ({ value: many }) });
  const out = await searchMailbox(f, GRAPH, 'x', PIO, { terms: 'route 14' });
  assert.equal(out.more, true);
  assert.equal(out.found, 1000);
});

test('files are searched through the search address, with the region, page by page', async () => {
  const f = simulatorFetch({ pageSize: 1 });
  const out = await runPlan(f, { ...ctx, region: 'US' }, { part: 'files', terms: 'route 14' });
  assert.equal(out.ok, true);
  assert.equal(out.items.length, 2);
  assert.equal(out.items[0].dup_key, out.items[1].dup_key, 'two files with the same content hash share a duplicate key');
  assert.equal(f.calls.length, 2);
  assert.ok(f.calls.every(c => c.method === 'POST' && c.url === `${GRAPH}/search/query`));
  assert.equal(JSON.parse(f.calls[0].body).requests[0].region, 'US');
  assert.deepEqual(JSON.parse(f.calls[0].body).requests[0].entityTypes, ['driveItem']);
  assert.match(out.items[0].location, /^https:\/\/sample-isd\.sharepoint\.example\//);
});

test('a file with no hash has no duplicate key: a duplicate is never guessed from a name', () => {
  const noHash = FILES.find(x => !x.resource.file);
  assert.equal(fileItem(noHash).dup_key, null);
  assert.equal(mailItem({ id: 'a', subject: 'x' }, PIO).dup_key, null);
});

test('the connector searches only mail and files', async () => {
  const out = await runPlan(simulatorFetch(), ctx, { part: 'calendar', terms: 'route 14' });
  assert.equal(out.ok, false);
  assert.equal((await runPlan(simulatorFetch(), ctx, { part: 'mail', terms: 'route 14', custodians: [] })).ok, false);
});

test('a health check reads one line about the tenant', async () => {
  const f = simulatorFetch();
  const good = await checkTenant(f, GRAPH, 'simulated');
  assert.equal(good.ok, true);
  assert.match(good.detail, /Sample ISD \(simulator\)/);
  assert.equal(f.calls.length, 1);
  const bad = await checkTenant(simulatorFetch(), GRAPH, 'wrong');
  assert.equal(bad.ok, false);
  assert.match(bad.detail, /401/);
  const down = await checkTenant(async () => { throw new Error('network down'); }, GRAPH, 'x');
  assert.equal(down.ok, false);
});

test('the simulator refuses anything that is not reading', async () => {
  const f = simulatorFetch();
  const r = await f(`${GRAPH}/users/${PIO}/messages`, { method: 'POST', headers: { Authorization: 'Bearer simulated' }, body: '{}' });
  assert.equal(r.status, 405);
  const d = await f(`${GRAPH}/users/${PIO}/messages/p1`, { method: 'DELETE', headers: { Authorization: 'Bearer simulated' } });
  assert.equal(d.status, 405);
});

test('every piece of simulator data is labelled sample', () => {
  for (const box of Object.values(MAILBOXES)) for (const m of box || []) assert.match(m.subject, /\(sample\)/);
  for (const x of FILES) assert.match(x.resource.name, /\(sample\)/);
});
