// Supabase Edge Function: release a payment run from the iPhone app with Face ID (migration 0251).
//   POST /payment-release  (signed in) {challenge, signature}  ->  what release_payment_run returns, or {allowed: false, reason}
// The phone asked the database for a challenge (release_challenge), showed the run, asked for Face ID and signed the
// challenge with its Secure Enclave key. This checks the signature against the key on file for the signed-in person's
// phone (release_proof_input, as that person), marks the challenge checked with the service key
// (_release_mark_verified, granted to service_role only), and releases as the person (release_payment_run_verified),
// so every rule of release_payment_run still applies. See release.js.
// Deploy with verify_jwt = false (it checks the session itself, like wo-help). Secrets: SUPABASE_URL,
// SUPABASE_ANON_KEY and SUPABASE_SERVICE_ROLE_KEY (set by Supabase); ALLOWED_ORIGIN.
import { createClient } from 'npm:@supabase/supabase-js@2.45.4';
import { release } from './release.js';

const env = (k: string) => Deno.env.get(k) ?? '';
const origin = env('ALLOWED_ORIGIN');
const cors = { 'Access-Control-Allow-Origin': origin, 'Access-Control-Allow-Headers': 'authorization, content-type, apikey, x-client-info',
  'Access-Control-Allow-Methods': 'POST, OPTIONS', Vary: 'Origin' };
const reply = (status: number, body: unknown) => new Response(JSON.stringify(body), { status, headers: { ...cors, 'Content-Type': 'application/json' } });
const admin = createClient(env('SUPABASE_URL'), env('SUPABASE_SERVICE_ROLE_KEY'), { auth: { persistSession: false } });

Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') return new Response(null, { headers: cors });
  if (req.method !== 'POST') return reply(404, { error: 'Unknown route' });
  if (origin && req.headers.get('origin') && req.headers.get('origin') !== origin) return reply(403, { error: 'Origin not allowed' });
  const auth = req.headers.get('Authorization');
  if (!auth) return reply(401, { error: 'Sign in first' });
  if (Number(req.headers.get('content-length') ?? 0) > 4_000) return reply(413, { error: 'Too large.' });
  const body = await req.json().catch(() => ({}));
  const sb = createClient(env('SUPABASE_URL'), env('SUPABASE_ANON_KEY'), { global: { headers: { Authorization: auth } }, auth: { persistSession: false } });
  // deno-lint-ignore no-explicit-any
  const rpc = async (name: string, args: any) => { const { data, error } = await sb.rpc(name, args); if (error) throw new Error(error.message); return data; };
  // deno-lint-ignore no-explicit-any
  const serviceRpc = async (name: string, args: any) => { const { data, error } = await admin.rpc(name, args); if (error) throw new Error(error.message); return data; };
  try {
    const { status, out } = await release(rpc, serviceRpc, body);
    return reply(status, out);
  } catch (e) {
    return reply(502, { error: String((e as Error).message) });
  }
});
