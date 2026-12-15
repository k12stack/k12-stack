// Supabase Edge Function: the Claude connector (MCP server) for K12 Stack.
//   GET  /mcp/.well-known/oauth-protected-resource   where to sign in (Supabase Auth's OAuth 2.1 server)
//   POST /mcp                                         JSON-RPC: initialize, tools/list, tools/call, ping
// Every call runs as the signed-in teacher: their OAuth access token is passed through, and the database checks the
// two keys (Architect + ai.connectors), the AI rules (ai_check) and the teacher's own permissions (mcp_call, 0080).
// What a tool returns leaves K12 Stack for the AI service the teacher connected, so it is screened like any outbound call
// (../_shared/outbound.js, policy R7): personal contact and identity details, and names the shared screen recognizes
// (a common first name and surname, or a title before a name), are taken out, and the district's AI log records the
// count, never the text. mcp_call already keeps student names out (0080).
// Deploy with verify_jwt = false so the 401 can carry the sign-in hint; the database still checks the token on every call.
//
// Setup: enable the OAuth 2.1 server in Supabase Auth (Authentication > OAuth Server) with the consent page at
// /app/oauth-consent.html, and add this function's address as a custom connector in Claude.
// Secrets: MCP_RESOURCE_URL (this function's address); SUPABASE_URL and SUPABASE_ANON_KEY are provided by Supabase.
import { createClient } from 'npm:@supabase/supabase-js@2.45.4';
import { handleBody, resourceMetadata } from './mcp.js';
import { screen, logEntry } from '../_shared/outbound.js';

const supabaseUrl = Deno.env.get('SUPABASE_URL')!;
const resource = (Deno.env.get('MCP_RESOURCE_URL') ?? '').replace(/\/$/, '');
const metaUrl = `${resource}/.well-known/oauth-protected-resource`;
const json = (status: number, body: unknown, extra: Record<string, string> = {}) =>
  new Response(body === null ? null : JSON.stringify(body), { status, headers: { 'Content-Type': 'application/json', 'Cache-Control': 'no-store', ...extra } });
const unauthorized = () => json(401, { error: 'Sign in to K12 Stack to use this connector.' },
  { 'WWW-Authenticate': `Bearer resource_metadata="${metaUrl}"` });

Deno.serve(async (req) => {
  const url = new URL(req.url);
  if (req.method === 'GET' && url.pathname.endsWith('/.well-known/oauth-protected-resource')) {
    return json(200, resourceMetadata(resource, supabaseUrl));
  }
  if (req.method === 'DELETE') return new Response(null, { status: 405 });   // no server-held sessions to end
  if (req.method !== 'POST') return json(405, { error: 'POST only' }, { Allow: 'POST' });
  const auth = req.headers.get('Authorization') ?? '';
  if (!/^Bearer\s+\S+/.test(auth)) return unauthorized();

  const sb = createClient(supabaseUrl, Deno.env.get('SUPABASE_ANON_KEY')!, { global: { headers: { Authorization: auth } }, auth: { persistSession: false } });
  const { data: me, error: meErr } = await sb.rpc('connection_whoami');
  if (meErr || !me?.allowed) return unauthorized();

  let body;
  try { body = await req.json(); } catch { return json(400, { jsonrpc: '2.0', id: null, error: { code: -32700, message: 'Parse error' } }); }
  const deps = {
    listTools: async () => { const { data } = await sb.rpc('mcp_tools'); return data ?? []; },
    callTool: async (name: string, args: unknown) => {
      const { data, error } = await sb.rpc('mcp_call', { p_tool: name, p_args: args });
      if (error) return { allowed: false, reason: 'K12 Stack refused the call.' };
      if (!data?.allowed || data.result === undefined) return data;
      const s = screen({ destination: 'external', value: data.result });
      if (Object.keys(s.removed).length) await sb.rpc('ai_outbound_note', logEntry(`mcp:${name}`, { vendor: 'Claude connector' }, s)).then(() => null, () => null);
      return { ...data, result: s.value };
    },
  };
  const out = await handleBody(body, deps);
  return out === null ? new Response(null, { status: 202 }) : json(200, out);
});
