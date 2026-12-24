// A stand-in tool tries every address of the platform, honestly and then not. Nothing outside this file is called.
// Run: node --test supabase/functions/lti/platform.test.mjs
// The database is a small stand-in too: what it decides is tested for real in stacks/learning/tests/classroom_outside_tools.test.sql.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { platform } from './platform.js';
import { idTokenPayload, publicJwk, SCOPE, signJwt, verifyJwt } from './lti.js';
import { readTicket } from '../../../app/lti-launch.js';
import { screen, checkOutbound } from '../_shared/outbound.js';

const ORG = 'a0000000-0000-0000-0000-000000000001', ELSE = 'b0000000-0000-0000-0000-000000000009', ISS = 'https://k12.example/functions/v1/lti', NS = 'https://purl.imsglobal.org/spec/lti/claim/', DL = 'https://purl.imsglobal.org/spec/lti-dl/claim/';
const LINK = `${ORG}.11111111-1111-1111-1111-111111111111`, LAUNCH = `${ORG}.22222222-2222-2222-2222-222222222222`, CLIENT = `${ORG}.33333333-3333-3333-3333-333333333333`;
async function pair(kid) {
  const k = await crypto.subtle.generateKey({ name: 'RSASSA-PKCS1-v1_5', modulusLength: 2048, publicExponent: new Uint8Array([1, 0, 1]), hash: 'SHA-256' }, true, ['sign', 'verify']);
  return { ...(await crypto.subtle.exportKey('jwk', k.privateKey)), kid, iat: 1767225600 };
}
const secs = () => Math.floor(Date.now() / 1000), form = o => ({ method: 'POST', headers: { 'Content-Type': 'application/x-www-form-urlencoded' }, body: new URLSearchParams(o).toString() });

async function world(over = {}) {
  const ours = await pair('ours'), next = await pair('next'), theirs = await pair('theirs'), w = { ours, theirs, calls: [], fetched: 0, served: { keys: [publicJwk(theirs)] }, used: new Set(), jtis: new Set() };
  const db = {
    lti_launch_claims: a => a.p_login_hint === LAUNCH && a.p_message_hint === 'hint' && a.p_client_id === CLIENT && a.p_redirect_uri === 'https://tool.example/launch' && !w.used.has(LAUNCH) && w.used.add(LAUNCH)
      ? { allowed: true, redirect_uri: a.p_redirect_uri, may_name: false, claims: { aud: CLIENT, sub: 'code', nonce: a.p_nonce, [NS + 'context']: { id: 'c', label: 'R3', title: 'Plan for Xochitl Quintanilla, Ms. Garcia' }, [NS + 'resource_link']: { id: 'l', title: 'Fluency for Maria Lopez' } } } : { allowed: false, reason: 'login_required' },
    ai_names_in_text: a => (/xochitl quintanilla/i.test(a.p_text) && a.p_org === ORG ? ['xochitl quintanilla'] : []),
    lti_note_key: a => { w.key = a; return null; },
    lti_tool_for_client: a => ({ allowed: a.p_client_id === CLIENT, jwks_url: 'https://tool.example/jwks' }),
    lti_take_assertion: a => ({ allowed: !w.jtis.has(a.p_jti) && !!w.jtis.add(a.p_jti) }),
    lti_store_token: a => ({ allowed: a.p_scopes.length > 0, scopes: a.p_scopes, expires_in: 3600 }),
    lti_take_pick: a => ({ allowed: a.p_data === 'hint' && a.p_deployment_id === 'dep', items: a.p_items.length }),
    lti_line_item: a => ({ allowed: a.p_token === 'good', item: { id: 'x', resourceLinkId: '1111', tag: 'quiz' } }),
    lti_post_score: a => a.p_token !== 'good' ? { allowed: false, reason: 'unauthorized' } : a.p_user_id === 'code' ? { allowed: true } : { allowed: false, reason: 'unknown user' },
    lti_results: a => ({ allowed: a.p_token === 'good', results: [] }),
    lti_members: a => ({ allowed: a.p_token === 'good', context: { id: 'c' }, members: [{ user_id: 'code' }], next: a.p_skip ? null : 1 }), ...over };
  w.go = platform({ issuer: ISS, app: 'https://app.k12.example/', secrets: () => ({ current: JSON.stringify(ours), next: JSON.stringify(next) }),
    rpc: async (name, args) => { w.calls.push([name, args]); if (!db[name]) throw new Error('no ' + name); return db[name](args); },
    get: async url => { checkOutbound(url, {}, { purpose: 'credentials' }); w.fetched++; return new Response(JSON.stringify(w.served)); },
    screen: (t, names) => screen({ destination: 'external', value: t, names }).value });
  w.ask = (path, init) => w.go(new Request(ISS + path, init));
  w.assertion = (more = {}, key = theirs) => signJwt({ iss: CLIENT, sub: CLIENT, aud: ISS + '/token', iat: secs(), exp: secs() + 300, jti: crypto.randomUUID(), ...more }, key);
  w.token = async (assertion, scope = SCOPE.score) => w.ask('/token', form({ grant_type: 'client_credentials', client_assertion_type: 'urn:ietf:params:oauth:client-assertion-type:jwt-bearer', client_assertion: await assertion, scope }));
  w.pick = (more = {}, key = theirs) => signJwt({ iss: CLIENT, aud: ISS, iat: secs(), exp: secs() + 300, nonce: 'n', [NS + 'message_type']: 'LtiDeepLinkingResponse', [NS + 'version']: '1.3.0', [NS + 'deployment_id']: 'dep', [DL + 'data']: 'hint', [DL + 'content_items']: [{ type: 'ltiResourceLink' }], ...more }, key);
  return w;
}
const AUTH = { scope: 'openid', response_type: 'id_token', response_mode: 'form_post', prompt: 'none', client_id: CLIENT, redirect_uri: 'https://tool.example/launch', login_hint: LAUNCH, lti_message_hint: 'hint', state: 'st', nonce: 'n-1' };
const where = r => new URL(r.headers.get('location'));

test('a launch goes by way of K12 Stack\'s own page, signed, and the tool can check it with the published keys', async () => {
  const w = await world(), keys = (await (await w.ask('/jwks')).json()).keys;
  assert.deepEqual(keys.map(k => k.kid), ['ours', 'next']); assert.ok(keys.every(k => !k.d && k.use === 'sig'));
  const r = await w.ask('/auth?' + new URLSearchParams(AUTH));
  assert.equal(r.status, 303); assert.equal(where(r).origin + where(r).pathname, 'https://app.k12.example/app/lti-launch.html'); assert.equal(where(r).search, '', 'the launch is after the #, which no server sees');
  const t = await readTicket(where(r).hash.slice(4), keys);
  assert.equal(t.action, 'https://tool.example/launch'); assert.equal(t.fields.state, 'st');
  const p = await verifyJwt(t.fields.id_token, { keys }, { iss: ISS, aud: CLIENT });
  assert.equal(p.nonce, 'n-1'); assert.equal(p.exp - p.iat, 300);
  assert.doesNotMatch(JSON.stringify(p), /Garcia|Lopez|Quintanilla/, 'a name inside a title stays here');
  assert.deepEqual([w.key.p_kid, w.key.p_made_on], ['ours', '2026-01-01'], 'the district sees which key signed and how old it is');
  const again = await w.ask('/auth', form(AUTH));
  assert.equal(where(again).hash, '#expired', 'the same launch, played again, opens nothing');
});

test('a launch asked for wrongly opens nothing and sends nothing to the address it gave', async () => {
  for (const bad of [{ redirect_uri: 'https://evil.example/cb' }, { redirect_uri: 'https://tool.example/launch/../other' }, { client_id: `${ELSE}.33333333-3333-3333-3333-333333333333` }, { lti_message_hint: 'guess' }]) {
    const w = await world(), r = await w.ask('/auth?' + new URLSearchParams({ ...AUTH, ...bad }));
    assert.equal(r.headers.get('location'), 'https://app.k12.example/app/lti-launch.html#expired', JSON.stringify(bad));
  }
  const w = await world();
  for (const bad of [{ nonce: '' }, { response_mode: 'query' }, { redirect_uri: 'http://tool.example/launch' }, { response_type: 'code' }]) assert.equal((await w.ask('/auth?' + new URLSearchParams({ ...AUTH, ...bad }))).status, 400);
  assert.equal(w.calls.length, 0, 'and the database isn\'t asked');
});

test('a tool gets a key only with its own signature, for us, once', async () => {
  const w = await world(), one = await w.assertion();
  const ok = await (await w.token(one, `${SCOPE.score} ${SCOPE.nrps} https://evil.example/all`)).json();
  assert.match(ok.access_token, new RegExp(`^${ORG}\\.[0-9a-f]{64}$`)); assert.equal(ok.scope, `${SCOPE.score} ${SCOPE.nrps}`);
  const cheats = { 'the same request again': one, 'meant for someone else': w.assertion({ aud: 'https://other.example/token' }), 'signed with another key': w.assertion({}, await pair('theirs')), 'a key we never saw': w.assertion({}, await pair('unknown')),
    'run out': w.assertion({ exp: secs() - 3600 }), 'no id of its own': w.assertion({ jti: undefined }), 'speaking for another': w.assertion({ sub: `${ORG}.44444444-4444-4444-4444-444444444444` }), 'from another district': w.assertion({ iss: `${ELSE}.33333333-3333-3333-3333-333333333333`, sub: `${ELSE}.33333333-3333-3333-3333-333333333333` }),
    'not signed at all': `${btoa('{"alg":"none"}')}.${btoa(JSON.stringify({ iss: CLIENT, sub: CLIENT, aud: ISS, exp: secs() + 300, iat: secs(), jti: 'x' }))}.`, nonsense: 'abc' };
  for (const [what, a] of Object.entries(cheats)) { const r = await w.token(a); assert.equal(r.status, 401, what); assert.deepEqual(await r.json(), { error: 'invalid_client' }, what); }
  assert.equal((await w.token(w.assertion(), 'https://evil.example/all')).status, 400, 'nothing it may do: no key');
});

test('a tool that changes its own key is looked up again, but not on every wrong try', async () => {
  let t = Date.now(); const w = await world(), fresh = await pair('theirs-2');
  assert.equal((await w.token(w.assertion())).status, 200); assert.equal(w.fetched, 1);
  assert.equal((await w.token(w.assertion())).status, 200); assert.equal(w.fetched, 1, 'kept for a while');
  w.served = { keys: [publicJwk(fresh)] };
  const real = Date.now; Date.now = () => t + 40_000;
  try { assert.equal((await w.token(w.assertion({}, fresh))).status, 200); assert.equal(w.fetched, 2);
    for (let i = 0; i < 5; i++) await w.token(w.assertion({}, w.ours));
    assert.equal(w.fetched, 2, 'five bad keys in a row don\'t make us ask five times'); } finally { Date.now = real; }
});

test('what a teacher picked comes back only from that tool, and never in the tool\'s own words on the page', async () => {
  const w = await world(), send = async jwt => where(await w.ask('/pick/' + LAUNCH, form({ JWT: await jwt }))).hash;
  assert.equal(await send(w.pick()), '#picked');
  assert.equal(await send(w.pick({ [DL + 'content_items']: [] })), '#empty');
  const n = w.calls.filter(c => c[0] === 'lti_take_pick').length;
  for (const [what, j] of Object.entries({ 'another audience': w.pick({ aud: 'https://other.example' }), 'another key': w.pick({}, await pair('theirs')), 'another district': w.pick({ iss: `${ELSE}.33333333-3333-3333-3333-333333333333` }), 'no nonce': w.pick({ nonce: undefined }),
    'a launch, not an answer': w.pick({ [NS + 'message_type']: 'LtiResourceLinkRequest' }), 'run out': w.pick({ exp: secs() - 600 }), 'no data': w.pick({ [DL + 'data']: undefined }), empty: '' })) assert.equal(await send(j), '#nopick', what);
  assert.equal(w.calls.filter(c => c[0] === 'lti_take_pick').length, n, 'and none of those reach the class');
  assert.equal(await send(w.pick({ [DL + 'data']: 'someone else\'s' })), '#nopick');
});

test('scores, the column, results and the class list need the hour\'s key', async () => {
  const w = await world(), H = { Authorization: 'Bearer good' }, score = { userId: 'code', timestamp: new Date().toISOString(), activityProgress: 'Completed', gradingProgress: 'FullyGraded', scoreGiven: 12, scoreMaximum: 10 };
  const post = (b, headers = H) => w.ask(`/ags/${LINK}/lineitem/scores`, { method: 'POST', headers, body: JSON.stringify(b) });
  assert.equal((await post(score)).status, 204, 'above the points is taken: the standard says a platform must, and a teacher decides');
  assert.equal((await post(score, {})).status, 401);
  assert.equal((await post({ ...score, userId: 'not in the class' })).status, 404);
  for (const bad of [{ scoreGiven: -1 }, { scoreMaximum: 0 }, { timestamp: 'yesterday' }, { gradingProgress: 'Done' }, { scoreGiven: '9' }]) assert.equal((await post({ ...score, ...bad })).status, 400, JSON.stringify(bad));
  assert.equal((await w.ask(`/ags/${LINK}/lineitem/scores`, { method: 'POST', headers: H, body: 'not json' })).status, 400);
  assert.equal((await (await w.ask(`/ags/${LINK}/lineitems?tag=quiz`, { headers: H })).json()).length, 1);
  assert.deepEqual(await (await w.ask(`/ags/${LINK}/lineitems?tag=other`, { headers: H })).json(), []);
  assert.equal((await w.ask(`/ags/${LINK}/lineitem/results`, { headers: {} })).status, 401);
  const m = await w.ask(`/nrps/${LINK}/memberships?role=Learner&limit=1`, { headers: H });
  assert.match(m.headers.get('link'), /from=1.*rel="next"/); assert.match(m.headers.get('content-type'), /membershipcontainer/);
  assert.equal((await w.ask(`/nrps/${LINK}/memberships?from=1`, { headers: H })).headers.get('link'), null);
  assert.equal((await w.ask(`/nrps/${LINK}/memberships?rlid=other`, { headers: H })).status, 403, 'another link\'s list');
  assert.equal((await w.ask('/ags/../../x', { headers: H })).status, 404);
});

test('a name in a title stays here when a tool asks for the column or the class list too', async () => {
  const w = await world({ lti_line_item: () => ({ allowed: true, item: { id: 'i', label: 'Fluency for Ms. Lopez', scoreMaximum: 10 } }), lti_members: () => ({ allowed: true, context: { id: 'c', title: 'Plan for Xochitl Quintanilla, Ms. Garcia' }, members: [], next: null }) }), H = { Authorization: 'Bearer good' };
  for (const path of [`/ags/${LINK}/lineitem`, `/ags/${LINK}/lineitems`, `/nrps/${LINK}/memberships`]) { const r = await w.ask(path, { headers: H }); assert.equal(r.status, 200); assert.doesNotMatch(await r.text(), /Garcia|Lopez/, path); }
});

test('when something breaks, nothing is said about why', async () => {
  const w = await world({ lti_line_item: () => { throw new Error('relation "secret" does not exist'); } }), r = await w.ask(`/ags/${LINK}/lineitem`, { headers: { Authorization: 'Bearer good' } });
  assert.equal(r.status, 500); assert.deepEqual(await r.json(), { error: 'server error' });
  assert.ok(idTokenPayload({}, ISS).iss);
});
