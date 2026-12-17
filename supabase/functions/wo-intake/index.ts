// Supabase Edge Function: AI-assisted work order intake (ported from MWOS voice intake).
// - Runs on the server. A model key never reaches the browser or GitHub.
// - Acts as the signed-in person: their token is passed through, so the database checks them.
// - Only creates a draft (save_wo_draft). The person confirms in the app (confirm_wo_draft).
// - The model is the district's own server or the district's own key (../_shared/ai.js, policy R1, R2, R5). The service
//   key is used only to read that key for the district ai_route named (ai_key_for_call, 0254). On the shared hosted
//   server a district with no key of its own gets a blank draft to fill in by hand (K12-SEC-034).
// - Whatever is sent to an outside provider is screened first: personal details are taken out (../_shared/outbound.js, R7).
//
// Secrets (supabase secrets set ...): SUPABASE_SERVICE_ROLE_KEY; ALLOWED_ORIGIN (the app's address).
//   On a district's own server only (K12_DISTRICT_SERVER=true): LLM_PROVIDER, LLM_MODEL, OLLAMA_URL or ANTHROPIC_API_KEY.
import { createClient } from 'npm:@supabase/supabase-js@2.45.4';
import { buildPrompt, parseModelOutput, MAX_TRANSCRIPT } from './intake.js';
import { modelFor } from '../_shared/ai.js';

const env = (k: string) => Deno.env.get(k) ?? '';
const origin = env('ALLOWED_ORIGIN');
const cors = {
  'Access-Control-Allow-Origin': origin,
  'Access-Control-Allow-Headers': 'authorization, content-type, apikey, x-client-info',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
  'Vary': 'Origin',
};
const reply = (status: number, body: unknown) =>
  new Response(JSON.stringify(body), { status, headers: { ...cors, 'Content-Type': 'application/json' } });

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
  const sb = createClient(env('SUPABASE_URL'), env('SUPABASE_ANON_KEY'), {
    global: { headers: { Authorization: auth } }, auth: { persistSession: false },
  });
  const { data: context, error: ctxErr } = await sb.rpc('intake_context');
  if (ctxErr) return reply(403, { error: 'Only district staff can use intake' });

  // deno-lint-ignore no-explicit-any
  const rpc = async (name: string, args: any) => { const { data, error } = await sb.rpc(name, args); if (error) throw new Error(error.message); return data; };
  const admin = createClient(env('SUPABASE_URL'), env('SUPABASE_SERVICE_ROLE_KEY'), { auth: { persistSession: false } });
  // deno-lint-ignore no-explicit-any
  const serviceRpc = async (name: string, args: any) => { const { data, error } = await admin.rpc(name, args); if (error) throw new Error(error.message); return data; };

  let suggestion = {};
  let model = 'none';
  try {
    const { p } = await modelFor(rpc, serviceRpc, env, 'wo-intake', { maxTokens: 400 });
    if (p) {
      model = p.model;
      suggestion = parseModelOutput(await p.complete(buildPrompt(transcript, context)));
    }
  } catch (_e) {
    // The model is optional: the person still gets a blank draft to fill in by hand
    model = 'unavailable';
  }
  const { data, error } = await sb.rpc('save_wo_draft', { p_transcript: transcript, p_suggestion: suggestion, p_model: model });
  if (error) return reply(400, { error: error.message });
  return reply(200, data);
});
