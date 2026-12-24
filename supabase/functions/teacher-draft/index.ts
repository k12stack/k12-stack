// Supabase Edge Function: a first draft for a teacher (0687): quiz questions, a rubric, or feedback from the rubric's marks.
//   POST /teacher-draft {kind: 'quiz' | 'rubric' | 'feedback', ask: {...}}  (signed in, a teacher of the class)
//        -> {allowed: true, draft} to open in the ordinary editor, or {allowed: false, reason}. Nothing is saved anywhere.
// No student and no parent can use it: the database answers only a teacher of the class named, and ai_route answers only staff.
// The model is the district's own server or the district's own key, never a person's and never the deployment's on a shared server
// (../_shared/ai.js, 0271). The service key is used only to read that key for the district ai_route named. What goes out is
// what teacher_draft_input allowed, screened again on the way (../_shared/outbound.js). A student's work is never part of it.
// Deploy with verify_jwt = false. Secrets: SUPABASE_SERVICE_ROLE_KEY, ALLOWED_ORIGIN; K12_DISTRICT_SERVER on a district's own server.
import { createClient } from 'npm:@supabase/supabase-js@2.45.4';
import { modelFor } from '../_shared/ai.js';
import { draft, KINDS } from './draft.js';

const env = (k: string) => Deno.env.get(k) ?? '';
const origin = env('ALLOWED_ORIGIN');
const cors = { 'Access-Control-Allow-Origin': origin, 'Access-Control-Allow-Headers': 'authorization, content-type, apikey, x-client-info',
  'Access-Control-Allow-Methods': 'POST, OPTIONS', Vary: 'Origin' };
const reply = (status: number, body: unknown) => new Response(JSON.stringify(body), { status, headers: { ...cors, 'Content-Type': 'application/json' } });

Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') return new Response(null, { headers: cors });
  if (req.method !== 'POST') return reply(404, { error: 'Unknown route' });
  if (origin && req.headers.get('origin') && req.headers.get('origin') !== origin) return reply(403, { error: 'Origin not allowed' });
  const auth = req.headers.get('Authorization');
  if (!auth) return reply(401, { error: 'Sign in first' });
  const body = await req.json().catch(() => ({}));
  if (!KINDS.includes(body.kind) || typeof body.ask !== 'object' || body.ask === null) return reply(400, { error: 'Ask for a quiz, a rubric or feedback.' });
  const sb = createClient(env('SUPABASE_URL'), env('SUPABASE_ANON_KEY'), { global: { headers: { Authorization: auth } }, auth: { persistSession: false } });
  // deno-lint-ignore no-explicit-any
  const rpc = async (name: string, args: any) => { const { data, error } = await sb.rpc(name, args); if (error) throw new Error(error.message); return data; };
  const admin = createClient(env('SUPABASE_URL'), env('SUPABASE_SERVICE_ROLE_KEY'), { auth: { persistSession: false } });
  // deno-lint-ignore no-explicit-any
  const serviceRpc = async (name: string, args: any) => { const { data, error } = await admin.rpc(name, args); if (error) throw new Error(error.message); return data; };
  try {
    // A teacher first. Only then is a key looked for
    const ready = await rpc('teacher_draft_ready', {});
    if (!ready?.allowed || !ready.on) return reply(200, { allowed: false, reason: ready?.why ?? ready?.reason ?? 'This help is for teachers.' });
    const { p, why } = await modelFor(rpc, serviceRpc, env, 'teacher-draft', { sources: ['internal', 'district'], maxTokens: 4000 });
    return reply(200, await draft(rpc, p, why, body.kind, body.ask));
  } catch (e) {
    return reply(502, { error: String((e as Error).message) });
  }
});
