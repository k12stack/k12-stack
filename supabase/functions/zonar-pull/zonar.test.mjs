// node supabase/functions/zonar-pull/zonar.test.mjs
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { positionsUrl, readPositions, safeError, pull, dbData } from './zonar.js';

test('the request asks for every asset now, on the saved address, with the account', () => {
  const u = new URL(positionsUrl('https://omi.zonarsystems.net/interface.php', 'acme', 'reader', 'p&ss=1'));
  assert.equal(u.origin + u.pathname, 'https://omi.zonarsystems.net/interface.php');
  assert.equal(u.searchParams.get('customer'), 'acme');
  assert.equal(u.searchParams.get('action'), 'showposition');
  assert.equal(u.searchParams.get('operation'), 'current');
  assert.equal(u.searchParams.get('format'), 'json');
  assert.equal(u.searchParams.get('password'), 'p&ss=1');     // encoded, never split
});

test('only an https address on Zonar\'s own domain is used', () => {
  for (const bad of ['http://omi.zonarsystems.net/x', 'https://zonarsystems.net.evil.example/x', 'https://evil.example/zonarsystems.net', 'https://omi.zonarsystems.net/x?a=1'])
    assert.throws(() => positionsUrl(bad, 'a', 'u', 'p'), /Zonar/);
});

test('readings in the usual shapes become unit, time and point', () => {
  const rows = readPositions({ assets: [
    { fleet: '14', lat: '29.61', long: '-95.61', time: '2026-12-08T13:06:00Z', speed: '12', heading: '90' },
    { assetno: 'Z-15', latitude: 29.62, longitude: -95.62, timestamp: 1796000000 },
    { name: 'no point', time: '2026-12-08T13:06:00Z' },
  ] });
  assert.equal(rows.length, 2);
  assert.deepEqual(rows[0], { unit: '14', at: '2026-12-08T13:06:00.000Z', lat: 29.61, lng: -95.61, speed_mph: 12, heading: 90 });
  assert.equal(rows[1].unit, 'Z-15');
  assert.equal(rows[1].at, new Date(1796000000 * 1000).toISOString());
});

test('an answer in a shape the reader does not know is an error, not an empty feed', () => {
  assert.throws(() => readPositions({ hello: 'world' }), /shape/);
  assert.throws(() => readPositions('<xml/>'), /shape/);
  assert.deepEqual(readPositions({ assets: [] }), []);
});

test('an error never carries the address, which holds the password', () => {
  const url = positionsUrl('https://omi.zonarsystems.net/interface.php', 'acme', 'reader', 'secret123');
  const msg = safeError(new Error('fetch failed for ' + url), ['secret123', 'reader']);
  assert.doesNotMatch(msg, /secret123|reader|password=/);
});

test('a pull reads the feed once and hands back the rows; a refused answer gives the status only', async () => {
  const calls = [];
  const ok = async (u) => { calls.push(u); return { ok: true, status: 200, json: async () => ({ assets: [{ fleet: '14', lat: 1, long: 2, time: '2026-12-08T13:06:00Z' }] }) }; };
  const rows = await pull(ok, { base_url: 'https://omi.zonarsystems.net/interface.php', account: 'acme' }, 'u', 'p');
  assert.equal(calls.length, 1); assert.equal(rows.length, 1);
  const no = async () => ({ ok: false, status: 401, json: async () => ({}) });
  await assert.rejects(pull(no, { base_url: 'https://omi.zonarsystems.net/interface.php', account: 'acme' }, 'u', 'p'), /answered 401\.$/);
});

test('a database call that fails is a failure with a plain message, never a pull that read nothing', () => {
  assert.deepEqual(dbData({ data: { taken: 3 }, error: null }, 'Saving the readings'), { taken: 3 });
  assert.throws(() => dbData({ data: null, error: { message: 'permission denied for function tr_record_positions', code: '42501' } }, 'Saving the readings'),
    (e) => e.message === 'Saving the readings failed in the database.' && !/42501|permission/.test(e.message));
  assert.throws(() => dbData({ data: { error: 'Readings come as a list of at most 5000, from a known provider.' }, error: null }, 'Saving the readings'),
    (e) => e.message === 'Readings come as a list of at most 5000, from a known provider.');
});
