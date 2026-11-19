// Supabase Edge Function: AI-assisted work order intake (ported from MWOS voice intake).
// - Runs on the server. The model key lives in Supabase secrets, never in the browser or in GitHub.
// - Acts as the signed-in person: their token is passed through, so the database checks them.
// - Only creates a draft (save_wo_draft). The person confirms in the app (confirm_wo_draft).
//
// Secrets (supabase secrets set ...):
//   LLM_PROVIDER   'ollama' (district server, default) or 'anthropic'
//   LLM_MODEL      model name for that provider
//   OLLAMA_URL     e.g. http://ollama:11434 (district server)
//   ANTHROPIC_API_KEY   only when LLM_PROVIDER=anthropic
//   ALLOWED_ORIGIN the app's address, e.g. https://k12-stack.vercel.app
import { createClient } from 'npm:@supabase/supabase-js@2.45.4';
import { buildPrompt, parseModelOutput, MAX_TRANSCRIPT } from './intake.js';

const origin = Deno.env.get('ALLOWED_ORIGIN') ?? '';
const cors = {
  'Access-Control-Allow-Origin': origin,
  'Access-Control-Allow-Headers': 'authorization, content-type, apikey, x-client-info',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
  'Vary': 'Origin',
};
const reply = (status: number, body: unknown) =>
  new Response(JSON.stringify(body), { status, headers: { ...cors, 'Content-Type': 'application/json' } });

async function callModel(system: string, user: string): Promise<{ text: string; model: string }> {
  const provider = Deno.env.get('LLM_PROVIDER') ?? 'ollama';
  const model = Deno.env.get('LLM_MODEL');
  if (!model) throw new Error('LLM_MODEL is not set');
  if (provider === 'anthropic') {
    const key = Deno.env.get('ANTHROPIC_API_KEY');
    if (!key) throw new Error('ANTHROPIC_API_KEY is not set');
    const r = await fetch('https://api.anthropic.com/v1/messages', {
      method: 'POST',
      headers: { 'x-api-key': key, 'anthropic-version': '2023-06-01', 'content-type': 'application/json' },
      body: JSON.stringify({ model, max_tokens: 400, system, messages: [{ role: 'user', content: user }] }),
    });
    if (!r.ok) throw new Error(`Model error ${r.status}`);
    const d = await r.json();
    return { text: (d.content ?? []).map((c: { text?: string }) => c.text ?? '').join(''), model };
  }
  const base = Deno.env.get('OLLAMA_URL');
  if (!base) throw new Error('OLLAMA_URL is not set');
  const r = await fetch(`${base}/api/chat`, {
    method: 'POST',
    headers: { 'content-type': 'application/json' },
    body: JSON.stringify({ model, stream: false, format: 'json',
      messages: [{ role: 'system', content: system }, { role: 'user', content: user }] }),
  });
  if (!r.ok) throw new Error(`Model error ${r.status}`);
  const d = await r.json();
  return { text: d.message?.content ?? '', model };
}

Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') return new Response(null, { headers: cors });
  if (req.method !== 'POST') return reply(405, { error: 'POST only' });
  if (origin && req.headers.get('origin') && req.headers.get('origin') !== origin) return reply(403, { error: 'Origin not allowed' });
  const auth = req.headers.get('Authorization');
  if (!auth) return reply(401, { error: 'Sign in first' });

  let transcript: unknown;
  try { ({ transcript } = await req.json()); } catch { return reply(400, { error: 'Send JSON: {"transcript": "..."}' }); }
  if (typeof transcript !== 'string' || !transcript.trim() || transcript.length > MAX_TRANSCRIPT) {
    return reply(400, { error: `Transcript must be 1 to ${MAX_TRANSCRIPT} characters` });
  }

  // Everything below runs as the signed-in person
  const sb = createClient(Deno.env.get('SUPABASE_URL')!, Deno.env.get('SUPABASE_ANON_KEY')!, {
    global: { headers: { Authorization: auth } }, auth: { persistSession: false },
  });
  const { data: context, error: ctxErr } = await sb.rpc('intake_context');
  if (ctxErr) return reply(403, { error: 'Only district staff can use intake' });

  let suggestion = {};
  let model = 'none';
  try {
    const { system, user } = buildPrompt(transcript, context);
    const out = await callModel(system, user);
    suggestion = parseModelOutput(out.text);
    model = out.model;
  } catch (_e) {
    // The model is optional: the person still gets a blank draft to fill in by hand
    model = 'unavailable';
  }
  const { data, error } = await sb.rpc('save_wo_draft', { p_transcript: transcript, p_suggestion: suggestion, p_model: model });
  if (error) return reply(400, { error: error.message });
  return reply(200, data);
});
