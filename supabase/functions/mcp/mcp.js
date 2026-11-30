// The Claude connector for K12 Stack: a Model Context Protocol server (JSON-RPC 2.0 over Streamable HTTP, JSON replies).
// It reads curriculum and drafts. It never publishes, approves, grades or sends anything, and it never returns student
// names: the database (mcp_call, 0080) enforces that, along with the two keys and ai_check (0072).

export const PROTOCOL_VERSIONS = ['2025-06-18', '2025-03-26', '2024-11-05'];
export const SERVER_INFO = { name: 'k12-stack', title: 'K12 Stack', version: '0.5.0' };
export const INSTRUCTIONS = 'K12 Stack is a Texas school district\'s system. Use these tools to read the TEKS, the curriculum library and ' +
  'the classes the signed-in teacher teaches, and to save drafts. Drafts are private until the teacher reviews them. ' +
  'There is no student information here, and nothing you do is published, graded or sent.';

const rpcError = (id, code, message) => ({ jsonrpc: '2.0', id: id ?? null, error: { code, message } });
const rpcResult = (id, result) => ({ jsonrpc: '2.0', id, result });

/**
 * Handles one JSON-RPC message. Returns the reply, or null for a notification.
 * deps.listTools(): Promise<tool[]>   deps.callTool(name, args): Promise<{allowed, result?, reason?, label?}>
 */
export async function handleMessage(msg, deps) {
  if (!msg || typeof msg !== 'object' || msg.jsonrpc !== '2.0' || typeof msg.method !== 'string') {
    return rpcError(msg?.id, -32600, 'Invalid request');
  }
  const isNotification = msg.id === undefined || msg.id === null;
  if (isNotification) return null;
  switch (msg.method) {
    case 'initialize': {
      const asked = msg.params?.protocolVersion;
      return rpcResult(msg.id, { protocolVersion: PROTOCOL_VERSIONS.includes(asked) ? asked : PROTOCOL_VERSIONS[0],
        capabilities: { tools: { listChanged: false } }, serverInfo: SERVER_INFO, instructions: INSTRUCTIONS });
    }
    case 'ping': return rpcResult(msg.id, {});
    case 'tools/list': {
      const tools = await deps.listTools();
      return rpcResult(msg.id, { tools: tools.map(t => ({ ...t, annotations: { readOnlyHint: !t.name.startsWith('draft_'), destructiveHint: false,
        openWorldHint: false, title: t.name.replace(/_/g, ' ') } })) });
    }
    case 'tools/call': {
      const name = msg.params?.name;
      const args = msg.params?.arguments ?? {};
      if (typeof name !== 'string') return rpcError(msg.id, -32602, 'Tool name is required');
      if (typeof args !== 'object' || Array.isArray(args)) return rpcError(msg.id, -32602, 'Arguments must be an object');
      const r = await deps.callTool(name, args);
      if (!r || r.allowed === false) {
        return rpcResult(msg.id, { content: [{ type: 'text', text: (r && r.reason) || 'Not allowed.' }], isError: true });
      }
      return rpcResult(msg.id, { content: [{ type: 'text', text: JSON.stringify(r.result ?? null, null, 2) },
        ...(r.label ? [{ type: 'text', text: r.label }] : [])], structuredContent: { result: r.result ?? null }, isError: false });
    }
    default: return rpcError(msg.id, -32601, `Method not found: ${msg.method}`);
  }
}

/** A batch or a single message; returns what to send back, or null when nothing needs a reply (202). */
export async function handleBody(body, deps) {
  if (Array.isArray(body)) {
    if (!body.length) return rpcError(null, -32600, 'Empty batch');
    const out = (await Promise.all(body.map(m => handleMessage(m, deps)))).filter(Boolean);
    return out.length ? out : null;
  }
  return handleMessage(body, deps);
}

/** OAuth 2.0 Protected Resource Metadata (RFC 9728) pointing MCP clients at Supabase Auth's OAuth 2.1 server */
export function resourceMetadata(resourceUrl, supabaseUrl) {
  return { resource: resourceUrl, authorization_servers: [`${supabaseUrl.replace(/\/$/, '')}/auth/v1`],
    bearer_methods_supported: ['header'], scopes_supported: ['openid', 'email', 'profile'], resource_name: 'K12 Stack' };
}
