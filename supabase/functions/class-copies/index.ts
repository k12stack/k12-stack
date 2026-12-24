// Supabase Edge Function: a copy of a Google or Microsoft file for each student. What it does and what leaves is in class-copies.js.
// Deploy with verify_jwt = false: the way back from Google and Microsoft has no session (its state is checked), the scheduled run is
// checked by KICK_SECRET, and every other route checks the person in the database.
//
// Secrets: GOOGLE_FILES_CLIENT_SECRET and MICROSOFT_FILES_CLIENT_SECRET (a server with several districts adds _ and the first eight
//   characters of the district's id), TOKEN_ENCRYPTION_KEY (32 random bytes, base64; the same one Canva uses),
//   CLASS_COPIES_REDIRECT_URI (this function's /callback address, the one registered at Google and Microsoft), KICK_SECRET (without it the
//   scheduled run is refused), APP_URL, ALLOWED_ORIGIN. SUPABASE_URL, SUPABASE_ANON_KEY and SUPABASE_SERVICE_ROLE_KEY are Supabase's.
import { createClient } from 'npm:@supabase/supabase-js@2.45.4';
import { classCopies } from './class-copies.js';

const env = (k: string) => Deno.env.get(k) ?? '';
const db = createClient(env('SUPABASE_URL'), env('SUPABASE_SERVICE_ROLE_KEY'), { auth: { persistSession: false } });

Deno.serve(classCopies({
  env,
  service: {
    rpc: (fn: string, args: Record<string, unknown>) => db.rpc(fn, args),
    // The service key reads past the district wall here only to list the districts; everything after runs inside one of them
    districts: async () => ((await db.from('organizations').select('id').eq('kind', 'district').eq('status', 'Active')).data ?? []).map((o: { id: string }) => o.id),
  },
  asPerson: (auth: string) => createClient(env('SUPABASE_URL'), env('SUPABASE_ANON_KEY'), { global: { headers: { Authorization: auth } }, auth: { persistSession: false } }),
}));
