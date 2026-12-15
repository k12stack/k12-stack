// Runs the Edge Function handler under Node with Deno, Supabase and the model mocked.
// Needs Node 22.13+ (module.stripTypeScriptTypes). Run: node --test supabase/functions/wo-intake/*.test.mjs
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync, writeFileSync, mkdtempSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join, dirname } from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';
import module from 'node:module';

const here = dirname(fileURLToPath(import.meta.url));
// A district's own server (K12_DISTRICT_SERVER) may use its own model settings; the shared hosted server may not.
const env = { SUPABASE_URL: 'http://db', SUPABASE_ANON_KEY: 'anon', SUPABASE_SERVICE_ROLE_KEY: 'service', K12_DISTRICT_SERVER: 'true',
  LLM_PROVIDER: 'ollama', LLM_MODEL: 'test', OLLAMA_URL: 'http://llm', ALLOWED_ORIGIN: 'https://app.test' };
const ROUTE = { allowed: true, org: 'org-a', person: 'p-1', internal: { set: false }, district: { has_key: false }, personal: { allowed: false, has_key: false } };
const state = { rpcCalls: [], ctxError: null, modelText: '{}', modelOk: true, route: ROUTE, districtKey: null, sent: [] };
let handler;

globalThis.Deno = { env: { get: k => env[k] }, serve: h => { handler = h; } };
globalThis.__mockCreateClient = (_url, _key, opts) => ({
  rpc: async (fn, params) => {
    const auth = opts.global?.headers?.Authorization ?? `service:${_key}`;
    state.rpcCalls.push({ fn, params, auth });
    if (fn === 'ai_route') return { data: state.route, error: null };
    if (fn === 'ai_key_for_call') return auth === 'service:service' ? { data: params.p_org === state.route.org && params.p_source === 'district' ? state.districtKey : null, error: null }
      : { data: null, error: { message: 'permission denied' } };
    if (fn === 'ai_names_in_text') return auth === 'service:service' ? { data: params.p_org === state.route.org && /dana reyes/i.test(params.p_text) ? ['dana reyes'] : [], error: null }
      : { data: null, error: { message: 'permission denied' } };
    if (fn === 'ai_outbound_note') return { data: { allowed: true }, error: null };
    if (fn === 'intake_context') return state.ctxError ? { data: null, error: state.ctxError }
      : { data: { locations: [{ key: 'LMS', name: 'Lakeview Middle School', aliases: [] }], categories: ['HVAC'], priorities: ['High'] }, error: null };
    return { data: { id: 'draft-1', suggestion: params.p_suggestion }, error: null };
  },
});
globalThis.fetch = async (url, init) => { state.sent.push({ url: String(url), body: JSON.parse(init.body) });
  if (!state.modelOk) return new Response('down', { status: 500 });
  return new Response(JSON.stringify(String(url).includes('anthropic') ? { content: [{ text: state.modelText }] } : { message: { content: state.modelText } }), { status: 200 }); };

const src = module.stripTypeScriptTypes(readFileSync(join(here, 'index.ts'), 'utf8'))
  .replace(/import \{ createClient \} from 'npm:[^']+';/, 'const createClient = globalThis.__mockCreateClient;')
  .replace("from './intake.js'", `from '${pathToFileURL(join(here, 'intake.js')).href}'`)
  .replace("from '../_shared/ai.js'", `from '${pathToFileURL(join(here, '..', '_shared', 'ai.js')).href}'`);
const file = join(mkdtempSync(join(tmpdir(), 'wo-intake-')), 'index.mjs');
writeFileSync(file, src);
await import(pathToFileURL(file).href);

const post = (body, headers = {}) => handler(new Request('http://fn/wo-intake', {
  method: 'POST', body: typeof body === 'string' ? body : JSON.stringify(body),
  headers: { 'content-type': 'application/json', origin: 'https://app.test', ...headers } }));

test('no sign-in, no draft', async () => {
  assert.equal((await post({ transcript: 'hi' })).status, 401);
});

test('other websites are refused', async () => {
  assert.equal((await post({ transcript: 'hi' }, { authorization: 'Bearer u', origin: 'https://evil.test' })).status, 403);
});

test('empty or oversized transcripts are refused', async () => {
  assert.equal((await post({ transcript: '' }, { authorization: 'Bearer u' })).status, 400);
  assert.equal((await post({ transcript: 'x'.repeat(2001) }, { authorization: 'Bearer u' })).status, 400);
  assert.equal((await post('not json', { authorization: 'Bearer u' })).status, 400);
});

test('non-staff are refused before the model is called', async () => {
  state.ctxError = { message: 'Only district staff can use intake.' };
  state.rpcCalls = [];
  assert.equal((await post({ transcript: 'AC out' }, { authorization: 'Bearer trustee' })).status, 403);
  assert.ok(!state.rpcCalls.some(c => c.fn === 'save_wo_draft'));
  state.ctxError = null;
});

test('a draft is saved as the signed-in person with only checked fields', async () => {
  state.rpcCalls = [];
  state.modelText = '{"location_key":"LMS","title":"AC out","priority":"High","assign_to":"boss"}';
  const r = await post({ transcript: 'AC out at Lakeview' }, { authorization: 'Bearer staff-token' });
  assert.equal(r.status, 200);
  const save = state.rpcCalls.find(c => c.fn === 'save_wo_draft');
  assert.equal(save.auth, 'Bearer staff-token');
  assert.deepEqual(save.params.p_suggestion, { location_key: 'LMS', title: 'AC out', priority: 'High' });
  assert.equal(r.headers.get('access-control-allow-origin'), 'https://app.test');
});

test('if the model is down, the person still gets a blank draft', async () => {
  state.rpcCalls = [];
  state.modelOk = false;
  const r = await post({ transcript: 'leak in gym' }, { authorization: 'Bearer staff-token' });
  assert.equal(r.status, 200);
  const save = state.rpcCalls.find(c => c.fn === 'save_wo_draft');
  assert.deepEqual(save.params.p_suggestion, {});
  assert.equal(save.params.p_model, 'unavailable');
  state.modelOk = true;
});

test('on the shared hosted server, a district with no key of its own gets a blank draft and nothing is sent', async () => {
  env.K12_DISTRICT_SERVER = ''; state.rpcCalls = []; state.sent = [];
  const r = await post({ transcript: 'AC out at Lakeview' }, { authorization: 'Bearer staff-token' });
  assert.equal(r.status, 200);
  assert.equal(state.sent.length, 0);
  assert.equal(state.rpcCalls.find(c => c.fn === 'save_wo_draft').params.p_model, 'none');
  env.K12_DISTRICT_SERVER = 'true';
});

test('with the district\'s own key, the call goes to that provider with personal details taken out', async () => {
  env.K12_DISTRICT_SERVER = ''; state.rpcCalls = []; state.sent = [];
  state.route = { ...ROUTE, district: { has_key: true, provider: 'anthropic', model: 'claude-x' } };
  state.districtKey = { provider: 'anthropic', model: 'claude-x', key: 'fake-district-key' };
  state.modelText = '{"title":"AC out"}';
  const r = await post({ transcript: 'AC out in 214 for dana reyes, call me at 512-555-0142' }, { authorization: 'Bearer staff-token' });
  assert.equal(r.status, 200);
  const key = state.rpcCalls.find(c => c.fn === 'ai_key_for_call');
  assert.deepEqual([key.auth, key.params.p_org, key.params.p_person], ['service:service', 'org-a', 'p-1'], 'the key is read with the service key, for the district the database named');
  assert.equal(state.sent[0].url, 'https://api.anthropic.com/v1/messages');
  assert.match(state.sent[0].body.messages[0].content, /for \[name\], call me at \[phone\]/);
  assert.ok(!JSON.stringify(state.sent).includes('555-0142') && !/dana/i.test(JSON.stringify(state.sent)));
  assert.equal(state.rpcCalls.find(c => c.fn === 'ai_names_in_text').auth, 'service:service', 'the district\'s names are checked with the service key');
  const note = state.rpcCalls.find(c => c.fn === 'ai_outbound_note');
  assert.deepEqual([note.auth, note.params.p_outcome, note.params.p_removed], ['Bearer staff-token', 'Removed', { name: 1, phone: 1 }]);
  assert.equal(state.rpcCalls.find(c => c.fn === 'save_wo_draft').params.p_model, 'claude-x');
  state.route = ROUTE; state.districtKey = null; env.K12_DISTRICT_SERVER = 'true';
});
