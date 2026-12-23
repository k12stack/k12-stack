// Supabase Edge Function: Public Information, the released files (migration 0371, docs/work-orders/2026-12-23-redact-and-deliver.md).
//   POST /pir-release/file   { token, pass, file }: one file of an approved set, to whoever holds the emailed link and has given the
//        code. The database decides, as the visitor (public_records_file), and logs it; this function fetches the bytes it was told it may,
//        checks they are the approved ones, and for a redacted file checks again that it holds only pictures of pages.
//   POST /pir-release/staff  { file, which: 'original' | 'released' }: the same bytes for a member of staff on the phone, as the signed-in person
//        (pir_file_open decides and logs it). The website reads the private store directly under the same rule.
// The link and the pass travel in the body, never in an address, so no log keeps them. Nothing is sent to any other service.
// Deploy with verify_jwt = false: a requestor has no account. Secrets: SUPABASE_URL, SUPABASE_ANON_KEY,
// SUPABASE_SERVICE_ROLE_KEY (set by Supabase), ALLOWED_ORIGIN, APP_URL (where the app serves its demo papers).
import { createClient } from 'npm:@supabase/supabase-js@2.45.4';
import { BUCKET, fileFor, staffFile } from './release.js';
import { outboundFetch } from '../_shared/outbound.js';

const env = (k: string) => Deno.env.get(k) ?? '';
const APP = (env('APP_URL') || 'https://app.k12stack.org').replace(/\/$/, '');
const cors = { 'Access-Control-Allow-Origin': env('ALLOWED_ORIGIN') || '*', 'Access-Control-Allow-Headers': 'authorization, content-type, apikey, x-client-info',
  'Access-Control-Allow-Methods': 'POST, OPTIONS', Vary: 'Origin' };
const reply = (status: number, body: unknown) => new Response(JSON.stringify(body), { status, headers: { ...cors, 'Content-Type': 'application/json' } });
const admin = createClient(env('SUPABASE_URL'), env('SUPABASE_SERVICE_ROLE_KEY'), { auth: { persistSession: false } });

async function load(path: string): Promise<Uint8Array> {
  if (path.startsWith('sample:')) {   // the name's shape was checked before this is called (release.js)
    const r = await outboundFetch(`${APP}/app/samples/${path.slice(7)}`, {}, { purpose: 'own_app', app: APP });
    if (!r.ok) throw new Error('Demo paper not found');
    return new Uint8Array(await r.arrayBuffer());
  }
  const { data, error } = await admin.storage.from(BUCKET).download(path);
  if (error || !data) {   // a demo visitor used one of our papers: it is never stored, and the website serves it (0548)
    const { data: ours } = await admin.from('made_up_files').select('file').eq('sha256', path.match(/([0-9a-f]{64})\.pdf$/)?.[1] ?? '').maybeSingle();
    if (ours?.file) return load(`sample:${ours.file}`);
  }
  if (error || !data) throw new Error('File not found');
  return new Uint8Array(await data.arrayBuffer());
}

Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') return new Response(null, { headers: cors });
  const route = new URL(req.url).pathname.split('/').pop() ?? '';
  if (req.method !== 'POST' || !['file', 'staff'].includes(route)) return reply(404, { error: 'Unknown route' });
  try {
    const body = await req.json().catch(() => ({}));
    const bearer = req.headers.get('authorization') ?? '';
    if (route === 'staff' && !/^Bearer \S+$/i.test(bearer)) return reply(401, { error: 'Sign in first.' });
    // the database is asked as the visitor or as the signed-in person, never as the service
    const db = createClient(env('SUPABASE_URL'), env('SUPABASE_ANON_KEY'), { auth: { persistSession: false }, ...(route === 'staff' ? { global: { headers: { Authorization: bearer } } } : {}) });
    const out = route === 'staff'
      ? await staffFile({ ask: (p_file: string, p_which: string) => db.rpc('pir_file_open', { p_file, p_which }), load }, body)
      : await fileFor({ ask: (p_token: string, p_pass: string, p_file: string) => db.rpc('public_records_file', { p_token, p_pass, p_file }), load }, body);
    if (!out.bytes) return reply(out.status, { error: out.error });
    return new Response(new Blob([out.bytes as BlobPart], { type: 'application/pdf' }), { headers: { ...cors, 'Content-Type': 'application/pdf',
      'Cache-Control': 'private, no-store', 'X-Content-Type-Options': 'nosniff', 'Content-Disposition': `attachment; filename="${out.name}"` } });
  } catch {
    return reply(502, { error: 'The records could not be opened just now. Try again.' });
  }
});
