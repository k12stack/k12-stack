// Supabase Edge Function: finish approved second-step resets (migration 0288, docs/design/backups-and-mfa.md).
//   POST /mfa-reset   (the database, x-k12-kick) for each reset two administrators approved, remove the account's
//                     factors from Supabase Auth with the admin API, then mark the reset done.
// The database starts it when a reset is approved (_mfa_reset_kick) and every 10 minutes while one waits. Whether a
// reset may happen is decided only by the database (mfa_reset_decide); this function acts only on its list.
// Deploy with verify_jwt = false (no session; checked by KICK_SECRET). Secrets: KICK_SECRET; SUPABASE_URL and
// SUPABASE_SERVICE_ROLE_KEY are provided by Supabase. It reaches nothing but the district's own Supabase project.
import { createClient } from 'npm:@supabase/supabase-js@2.45.4';
import { resetRoute } from './reset.js';

const env = (k: string) => Deno.env.get(k) ?? '';
const admin = createClient(env('SUPABASE_URL'), env('SUPABASE_SERVICE_ROLE_KEY'), { auth: { persistSession: false } });
const json = (status: number, body: unknown) => new Response(JSON.stringify(body), { status, headers: { 'Content-Type': 'application/json' } });

// deno-lint-ignore no-explicit-any
const serviceRpc = async (name: string, args: any) => { const { data, error } = await admin.rpc(name, args); if (error) throw new Error(error.message); return data; };
const listFactors = async (userId: string) => {
  const { data, error } = await admin.auth.admin.mfa.listFactors({ userId });
  if (error) throw new Error('list');
  return data?.factors ?? [];
};
const deleteFactor = async (userId: string, id: string) => {
  const { error } = await admin.auth.admin.mfa.deleteFactor({ userId, id });
  if (error) throw new Error('delete');
};

Deno.serve(async (req) => {
  if (req.method !== 'POST') return json(404, { error: 'Unknown route' });
  try {
    const { status, out } = await resetRoute(req.headers, env('KICK_SECRET'), { serviceRpc, listFactors, deleteFactor });
    if (status === 200) console.log('mfa-reset:', JSON.stringify(out));   // counts only
    return json(status, out);
  } catch {
    return json(502, { error: 'Could not finish the resets. The next run tries again.' });
  }
});
