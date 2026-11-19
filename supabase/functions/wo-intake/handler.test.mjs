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
const env = { SUPABASE_URL: 'http://db', SUPABASE_ANON_KEY: 'anon', LLM_PROVIDER: 'ollama', LLM_MODEL: 'test', OLLAMA_URL: 'http://llm', ALLOWED_ORIGIN: 'https://app.test' };
const state = { rpcCalls: [], ctxError: null, modelText: '{}', modelOk: true };
let handler;

globalThis.Deno = { env: { get: k => env[k] }, serve: h => { handler = h; } };
globalThis.__mockCreateClient = (_url, _key, opts) => ({
  rpc: async (fn, params) => {
    state.rpcCalls.push({ fn, params, auth: opts.global.headers.Authorization });
    if (fn === 'intake_context') return state.ctxError ? { data: null, error: state.ctxError }
      : { data: { locations: [{ key: 'LMS', name: 'Lakeview Middle School', aliases: [] }], categories: ['HVAC'], priorities: ['High'] }, error: null };
    return { data: { id: 'draft-1', suggestion: params.p_suggestion }, error: null };
  },
});
globalThis.fetch = async () => state.modelOk
  ? new Response(JSON.stringify({ message: { content: state.modelText } }), { status: 200 })
  : new Response('down', { status: 500 });

const src = module.stripTypeScriptTypes(readFileSync(join(here, 'index.ts'), 'utf8'))
  .replace(/import \{ createClient \} from 'npm:[^']+';/, 'const createClient = globalThis.__mockCreateClient;')
  .replace("from './intake.js'", `from '${pathToFileURL(join(here, 'intake.js')).href}'`);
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
