// node --test supabase/functions/_shared/ai.test.mjs
// Which model a call may use (policy R1, R2, R5; 0231), with a pretend database. No model is called.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { route, modelFor, NO_KEY } from './ai.js';

const envOf = o => k => o[k] ?? '';
const DEPLOY = envOf({ LLM_PROVIDER: 'anthropic', LLM_MODEL: 'deploy-model', ANTHROPIC_API_KEY: 'deployment-key' });
const R = (over = {}) => ({ allowed: true, org: 'org-a', person: 'p-1', internal: { set: false }, district: { has_key: false }, personal: { allowed: false, has_key: false }, ...over });
const db = (r, keys = {}) => {
  const calls = [];
  const rpc = async (n, a) => { calls.push(['user', n, a]); return n === 'ai_route' ? r : null; };
  const serviceRpc = async (n, a) => { calls.push(['service', n, a]); return a.p_org === r.org && a.p_person === r.person ? keys[a.p_source] ?? null : null; };
  return { rpc, serviceRpc, calls };
};

test('on the shared hosted server, a district with no key of its own gets no model, even if the deployment has one', async () => {
  const d = db(R());
  assert.deepEqual(await route(d.rpc, d.serviceRpc, DEPLOY), { none: NO_KEY });
  assert.ok(!d.calls.some(c => c[0] === 'service'), 'no key is read');
});

test('on a district\'s own server, the deployment\'s settings may be used', async () => {
  const d = db(R());
  const r = await route(d.rpc, d.serviceRpc, envOf({ K12_DISTRICT_SERVER: 'true', LLM_MODEL: 'x' }));
  assert.equal(r.source, 'deployment');
});

test('the district\'s own server comes first, then its key; a deployment key never rides along', async () => {
  const keys = { internal: { url: 'http://10.0.0.5:11434', model: 'llama3.1', api: 'ollama' }, district: { provider: 'openai', model: 'gpt-d', key: 'district-key' } };
  const both = db(R({ internal: { set: true }, district: { has_key: true } }), keys);
  const r1 = await route(both.rpc, both.serviceRpc, DEPLOY);
  assert.deepEqual([r1.source, r1.internal, r1.env('OLLAMA_URL'), r1.env('ANTHROPIC_API_KEY')], ['internal', 'http://10.0.0.5:11434', 'http://10.0.0.5:11434', '']);
  const key = db(R({ district: { has_key: true } }), keys);
  const r2 = await route(key.rpc, key.serviceRpc, DEPLOY);
  assert.deepEqual([r2.source, r2.env('OPENAI_API_KEY'), r2.env('ANTHROPIC_API_KEY'), r2.env('LLM_MODEL')], ['district', 'district-key', 'district-key', 'gpt-d']);
});

test('the key is read only for the district and person the database named, never one the request names', async () => {
  const d = db(R({ district: { has_key: true } }), { district: { provider: 'anthropic', model: 'm', key: 'k' } });
  await route(d.rpc, d.serviceRpc, DEPLOY);
  const read = d.calls.find(c => c[1] === 'ai_key_for_call');
  assert.deepEqual([read[0], read[2]], ['service', { p_org: 'org-a', p_person: 'p-1', p_source: 'district' }]);
});

test('a person\'s own key only where the feature takes it and the district turned personal keys on', async () => {
  const keys = { personal: { provider: 'anthropic', model: 'own', key: 'own-key' } };
  const off = db(R({ personal: { allowed: false, has_key: true } }), keys);
  assert.ok((await route(off.rpc, off.serviceRpc, DEPLOY, { personal: true })).none);
  const on = db(R({ personal: { allowed: true, has_key: true } }), keys);
  assert.ok((await route(on.rpc, on.serviceRpc, DEPLOY)).none, 'a feature that does not take personal keys');
  const r = await route(on.rpc, on.serviceRpc, DEPLOY, { personal: true });
  assert.deepEqual([r.source, r.env('LLM_VENDOR')], ['personal', 'Anthropic (own key)']);
  const { p } = await modelFor(on.rpc, on.serviceRpc, DEPLOY, 'elevate-assist', { personal: true });
  assert.equal(p.own, true);
});

test('not signed in as staff: no model and nothing read', async () => {
  const d = db({ allowed: false, reason: 'Sign in with your own staff account.' });
  assert.deepEqual(await route(d.rpc, d.serviceRpc, DEPLOY), { none: 'Sign in with your own staff account.' });
  assert.equal(d.calls.length, 1);
});

test('a district key goes to the provider screened, and the log gets what was removed', async () => {
  const d = db(R({ district: { has_key: true } }), { district: { provider: 'anthropic', model: 'm', key: 'k' } });
  const sent = [];
  const { p } = await modelFor(d.rpc, d.serviceRpc, DEPLOY, 'pir-assist', { fetchFn: async (u, i) => { sent.push(JSON.parse(i.body)); return { ok: true, json: async () => ({ content: [{ text: 'ok' }] }) }; } });
  await p.complete({ system: 's', user: 'Requestor: jo@example.org' });
  assert.equal(sent[0].messages[0].content, 'Requestor: [email]');
  await new Promise(r => setTimeout(r, 0));
  const note = d.calls.find(c => c[1] === 'ai_outbound_note');
  assert.deepEqual([note[0], note[2].p_feature, note[2].p_outcome, note[2].p_removed, note[2].p_host], ['user', 'pir-assist', 'Removed', { email: 1 }, 'api.anthropic.com']);
});
