// Supabase Edge Function: Public Information, the released files (migration 0371, docs/work-orders/2026-12-23-redact-and-deliver.md).
//   POST /pir-release/file   { token, pass, file }: one file of an approved set, to whoever holds the emailed link and has given the
//        code. The database decides, as the visitor (public_records_file), and logs it; this function fetches the bytes it was told it may,
//        checks they are the approved ones, and for a redacted file checks again that it holds only pictures of pages.
// The link and the pass travel in the body, never in an address, so no log keeps them. Nothing is sent to any other service.
// Deploy with verify_jwt = false: a requestor has no account. Secrets: SUPABASE_URL, SUPABASE_ANON_KEY,
// SUPABASE_SERVICE_ROLE_KEY (set by Supabase), ALLOWED_ORIGIN.
import { createClient } from 'npm:@supabase/supabase-js@2.45.4';
import { BUCKET, fileFor } from './release.js';

const env = (k: string) => Deno.env.get(k) ?? '';
const cors = { 'Access-Control-Allow-Origin': env('ALLOWED_ORIGIN') || '*', 'Access-Control-Allow-Headers': 'authorization, content-type, apikey, x-client-info',
  'Access-Control-Allow-Methods': 'POST, OPTIONS', Vary: 'Origin' };
const reply = (status: number, body: unknown) => new Response(JSON.stringify(body), { status, headers: { ...cors, 'Content-Type': 'application/json' } });
const admin = createClient(env('SUPABASE_URL'), env('SUPABASE_SERVICE_ROLE_KEY'), { auth: { persistSession: false } });

Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') return new Response(null, { headers: cors });
  if (req.method !== 'POST' || !new URL(req.url).pathname.endsWith('/file')) return reply(404, { error: 'Unknown route' });
  try {
    const body = await req.json().catch(() => ({}));
    const visitor = createClient(env('SUPABASE_URL'), env('SUPABASE_ANON_KEY'), { auth: { persistSession: false } });
    const out = await fileFor({
      ask: (p_token: string, p_pass: string, p_file: string) => visitor.rpc('public_records_file', { p_token, p_pass, p_file }),
      load: async (path: string) => {
        const { data, error } = await admin.storage.from(BUCKET).download(path);
        if (error || !data) throw new Error('File not found');
        return new Uint8Array(await data.arrayBuffer());
      },
    }, body);
    if (!out.bytes) return reply(out.status, { error: out.error });
    return new Response(new Blob([out.bytes as BlobPart], { type: 'application/pdf' }), { headers: { ...cors, 'Content-Type': 'application/pdf',
      'Cache-Control': 'private, no-store', 'X-Content-Type-Options': 'nosniff', 'Content-Disposition': `attachment; filename="${out.name}"` } });
  } catch {
    return reply(502, { error: 'The records could not be opened just now. Try again.' });
  }
});
