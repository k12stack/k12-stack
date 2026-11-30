// The Claude connector's JSON-RPC handling. Run: node --test supabase/functions/mcp/mcp.test.mjs
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { handleMessage, handleBody, resourceMetadata, PROTOCOL_VERSIONS } from './mcp.js';

const tools = [{ name: 'my_classes', description: 'x', inputSchema: { type: 'object' } }, { name: 'draft_material', description: 'y', inputSchema: { type: 'object' } }];
const calls = [];
const deps = {
  listTools: async () => tools,
  callTool: async (name, args) => { calls.push({ name, args });
    return name === 'blocked' ? { allowed: false, reason: 'District policy doesn\'t list this connection (ai.connectors).' }
      : { allowed: true, result: [{ class_id: 'c1', students: 24 }], label: 'AI output is a draft.' }; },
};

test('initialize agrees on a protocol version and says what the server is', async () => {
  const r = await handleMessage({ jsonrpc: '2.0', id: 1, method: 'initialize', params: { protocolVersion: '2025-03-26' } }, deps);
  assert.equal(r.result.protocolVersion, '2025-03-26');
  assert.ok(r.result.capabilities.tools);
  assert.match(r.result.instructions, /no student information/);
  const r2 = await handleMessage({ jsonrpc: '2.0', id: 2, method: 'initialize', params: { protocolVersion: '1999-01-01' } }, deps);
  assert.equal(r2.result.protocolVersion, PROTOCOL_VERSIONS[0]);
});

test('tools are listed with honest hints: only drafts write', async () => {
  const r = await handleMessage({ jsonrpc: '2.0', id: 3, method: 'tools/list' }, deps);
  const byName = Object.fromEntries(r.result.tools.map(t => [t.name, t]));
  assert.equal(byName.my_classes.annotations.readOnlyHint, true);
  assert.equal(byName.draft_material.annotations.readOnlyHint, false);
  assert.equal(byName.draft_material.annotations.destructiveHint, false);
});

test('a tool call returns the result, and a refusal comes back as a tool error with the reason', async () => {
  const ok = await handleMessage({ jsonrpc: '2.0', id: 4, method: 'tools/call', params: { name: 'my_classes', arguments: {} } }, deps);
  assert.equal(ok.result.isError, false);
  assert.match(ok.result.content[0].text, /"students": 24/);
  assert.equal(ok.result.content[1].text, 'AI output is a draft.');
  const no = await handleMessage({ jsonrpc: '2.0', id: 5, method: 'tools/call', params: { name: 'blocked', arguments: {} } }, deps);
  assert.equal(no.result.isError, true);
  assert.match(no.result.content[0].text, /ai\.connectors/);
  const bad = await handleMessage({ jsonrpc: '2.0', id: 6, method: 'tools/call', params: { name: 'x', arguments: [1] } }, deps);
  assert.equal(bad.error.code, -32602);
});

test('notifications get no reply; unknown methods and bad messages get JSON-RPC errors', async () => {
  assert.equal(await handleMessage({ jsonrpc: '2.0', method: 'notifications/initialized' }, deps), null);
  assert.equal((await handleMessage({ jsonrpc: '2.0', id: 7, method: 'resources/list' }, deps)).error.code, -32601);
  assert.equal((await handleMessage({ id: 8, method: 'ping' }, deps)).error.code, -32600);
  assert.deepEqual((await handleMessage({ jsonrpc: '2.0', id: 9, method: 'ping' }, deps)).result, {});
});

test('batches answer each request and skip notifications', async () => {
  const out = await handleBody([{ jsonrpc: '2.0', id: 1, method: 'ping' }, { jsonrpc: '2.0', method: 'notifications/initialized' }], deps);
  assert.equal(out.length, 1);
  assert.equal(await handleBody([{ jsonrpc: '2.0', method: 'notifications/initialized' }], deps), null);
});

test('the protected resource metadata points at Supabase Auth', () => {
  const m = resourceMetadata('https://p.supabase.co/functions/v1/mcp', 'https://p.supabase.co/');
  assert.deepEqual(m.authorization_servers, ['https://p.supabase.co/auth/v1']);
  assert.equal(m.resource, 'https://p.supabase.co/functions/v1/mcp');
});
