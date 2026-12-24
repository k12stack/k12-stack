// What opens outside K12 Stack (0694, 0695): the doors on a class page, the address a press opens, and the page that hands a launch
// to a tool. The iPhone's rules for the same are in OutsideTests.swift.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { doorRows, doorCard } from '../outside.js';
import { launchAddress } from '../cloud.js';
import { open } from '../lti-launch.js';

const MEET = { id: 'm1', title: 'Math <b>help</b>', line: 'Mon, Jan 4, 9:00 AM, 45 minutes.', label: 'Join', call: 'join_class_meeting', args: { p_id: 'm1' } };
test('a door has a button only when it is open, and a family only reads when it is', () => {
  const open_ = doorRows([MEET]), shut = doorRows([{ ...MEET, why: 'You can join from 8:50 AM.' }]), family = doorRows([{ id: 'm1', title: 'Help', line: 'Mon' }]);
  assert.match(open_, /data-door="\[&quot;join_class_meeting&quot;,\{&quot;p_id&quot;:&quot;m1&quot;\}\]"/);
  assert.ok(!open_.includes('<b>help'), 'a title is words, never markup');
  assert.ok(!/<button/.test(shut) && /You can join from 8:50 AM/.test(shut)); assert.ok(!/<button/.test(family));
  assert.equal(doorCard([]), ''); assert.equal(doorCard(undefined), '');
});

test('only a secure address opens, and a launch carries the platform\'s values once', () => {
  assert.equal(launchAddress({ url: 'https://meet.example.org/abc?pwd=1' }), 'https://meet.example.org/abc?pwd=1');
  const u = new URL(launchAddress({ login_url: 'https://tool.example/login?iss=other&keep=1', params: { iss: 'ours', target_link_uri: 'https://tool.example/open?a=1&b=2+3', lti_deployment_id: '' } }));
  assert.deepEqual([u.searchParams.getAll('iss'), u.searchParams.get('keep'), u.searchParams.get('target_link_uri'), u.searchParams.has('lti_deployment_id')], [['ours'], '1', 'https://tool.example/open?a=1&b=2+3', false]);
  for (const bad of [{ url: 'http://meet.example.org' }, { url: 'javascript:alert(1)' }, { login_url: 'http://tool.example' }, {}]) assert.throws(() => launchAddress(bad));
});

/** Just enough of a page to see what the launch page does. */
function page() {
  const c = { innerHTML: '' }, made = [];
  return { c, made, documentElement: {}, getElementById: () => c, body: { append: f => made.push(f) },
    createElement: tag => ({ tag, kids: [], append(k) { this.kids.push(k); }, submit() { this.sent = true; } }) };
}
const pair = await crypto.subtle.generateKey({ name: 'RSASSA-PKCS1-v1_5', modulusLength: 2048, publicExponent: new Uint8Array([1, 0, 1]), hash: 'SHA-256' }, true, ['sign', 'verify']);
const other = await crypto.subtle.generateKey({ name: 'RSASSA-PKCS1-v1_5', modulusLength: 2048, publicExponent: new Uint8Array([1, 0, 1]), hash: 'SHA-256' }, true, ['sign', 'verify']);
const jwk = { ...await crypto.subtle.exportKey('jwk', pair.publicKey), kid: 'k1' };
const b64 = x => Buffer.from(x).toString('base64url');
const ticket = async (said, key = pair.privateKey, head = { alg: 'RS256', kid: 'k1' }) => { const s = `${b64(JSON.stringify(head))}.${b64(JSON.stringify(said))}`; return `${s}.${b64(new Uint8Array(await crypto.subtle.sign('RSASSA-PKCS1-v1_5', key, Buffer.from(s))))}`; };
const SAID = { aud: 'k12-launch-page', exp: Date.now() / 1000 + 60, action: 'https://tool.example/launch', id_token: 'a.b.c', state: 'tool state' };
const get = async () => ({ json: async () => ({ keys: [jwk] }) });

test('the launch page posts what the platform signed, to where it said', async () => {
  const p = page(); await open(p, `#go=${await ticket(SAID)}`, 'https://k12.example', get);
  assert.equal(p.made.length, 1); assert.deepEqual([p.made[0].method, p.made[0].action, p.made[0].sent], ['post', 'https://tool.example/launch', true]);
  assert.deepEqual(p.made[0].kids.map(k => [k.name, k.value]), [['id_token', 'a.b.c'], ['state', 'tool state']]);
});
test('and posts nothing for a ticket that is forged, old, for something else, or going somewhere that is not secure', async () => {
  const none = await ticket(SAID), [h, b, s] = none.split('.');
  for (const [why, t] of [['another key', await ticket(SAID, other.privateKey)], ['no signature', `${b64('{"alg":"none"}')}.${b}.`], ['changed', `${h}.${b64(JSON.stringify({ ...SAID, action: 'https://bad.example' }))}.${s}`],
    ['old', await ticket({ ...SAID, exp: Date.now() / 1000 - 120 })], ['another audience', await ticket({ ...SAID, aud: 'tool' })], ['not secure', await ticket({ ...SAID, action: 'http://tool.example' })], ['a script', await ticket({ ...SAID, action: 'javascript:alert(1)' })], ['nothing', '']]) {
    const p = page(); await open(p, `#go=${t}`, 'https://k12.example', get); assert.equal(p.made.length, 0, why); assert.match(p.c.innerHTML, /This link has run out/);
  }
  const p = page(); await open(p, '#picked', '', get, true); assert.match(p.c.innerHTML, /Elegido/);
});

test('the launch page alone may post to a tool, and every other page keeps its own rules', () => {
  const v = JSON.parse(readFileSync(new URL('../../vercel.json', import.meta.url), 'utf8')), csp = r => r.headers.find(h => h.key === 'Content-Security-Policy')?.value || '';
  const all = v.headers.filter(r => csp(r)), launch = all.find(r => /lti-launch/.test(r.source) && !r.source.includes('?!'));
  assert.match(csp(launch), /form-action https:/); assert.match(csp(launch), /frame-ancestors 'none'/); assert.match(csp(launch), /script-src 'self'/); assert.ok(!/unsafe/.test(csp(launch)));
  for (const r of all.filter(r => r !== launch)) assert.ok(!/form-action https:/.test(csp(r)), r.source);
});
