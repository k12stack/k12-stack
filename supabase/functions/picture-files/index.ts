// Supabase Edge Function: files of the picture view for young children (migration 0692, docs/work-orders/2026-12-24-young-children.md).
//   POST /picture-files/add    { session, item, kind, seconds, data }: something a child made. The database decides, as a visitor with
//        no sign-in (public_picture_add), whether that session may add it and where it goes; this function cleans the picture, stores
//        it there and writes it down (_picture_file_in, which only this function may call).
//   POST /picture-files/see    { session, file }: one picture on today's work (public_picture_file decides).
//   POST /picture-files/sweep  { org }: started by the database (KICK_SECRET) to delete recordings past their last day.
// The session's word travels in the body, never in an address, so no log keeps it. Nothing is sent to any other service.
// Deploy with verify_jwt = false: a young child has no account. Secrets: SUPABASE_URL, SUPABASE_ANON_KEY, SUPABASE_SERVICE_ROLE_KEY
// (set by Supabase), ALLOWED_ORIGIN, KICK_SECRET.
import { createClient } from 'npm:@supabase/supabase-js@2.45.4';
import { BUCKET, add, see, sweep } from './picture.js';
import { kickAllowed } from '../_shared/kick.js';

const env = (k: string) => Deno.env.get(k) ?? '';
const cors = { 'Access-Control-Allow-Origin': env('ALLOWED_ORIGIN') || '*', 'Access-Control-Allow-Headers': 'authorization, content-type, apikey, x-client-info',
  'Access-Control-Allow-Methods': 'POST, OPTIONS', Vary: 'Origin' };
const reply = (status: number, body: unknown) => new Response(JSON.stringify(body), { status, headers: { ...cors, 'Content-Type': 'application/json', 'Cache-Control': 'no-store' } });
const admin = createClient(env('SUPABASE_URL'), env('SUPABASE_SERVICE_ROLE_KEY'), { auth: { persistSession: false } });
const visitor = createClient(env('SUPABASE_URL'), env('SUPABASE_ANON_KEY'), { auth: { persistSession: false } });

Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') return new Response(null, { headers: cors });
  const route = new URL(req.url).pathname.split('/').pop() ?? '';
  if (req.method !== 'POST' || !['add', 'see', 'sweep'].includes(route)) return reply(404, { error: 'Unknown route' });
  try {
    if (Number(req.headers.get('content-length') ?? 0) > 9 * 1048576) return reply(413, { allowed: false, reason: 'That is too big. Try again.' });
    const body = await req.json().catch(() => ({}));
    const ask = (name: string, args: Record<string, unknown>) => visitor.rpc(name, args), asOurs = (name: string, args: Record<string, unknown>) => admin.rpc(name, args);
    const remove = (path: string) => admin.storage.from(BUCKET).remove([path]);
    if (route === 'sweep') {
      if (!kickAllowed(req.headers, env('KICK_SECRET'))) return reply(401, { error: 'Not allowed' });
      const out = await sweep({ asOurs, remove }, body);
      return reply(out.status, out.body);
    }
    if (route === 'add') {
      const out = await add({ ask, asOurs, remove, put: (path: string, bytes: Uint8Array, contentType: string) => admin.storage.from(BUCKET).upload(path, bytes, { contentType, upsert: false }) }, body);
      return reply(out.status, out.body);
    }
    const out = await see({ ask, load: async (path: string) => { const { data, error } = await admin.storage.from(BUCKET).download(path); if (error || !data) throw new Error('File not found'); return new Uint8Array(await data.arrayBuffer()); } }, body);
    if (!('bytes' in out) || !out.bytes) return reply(out.status, (out as { body: unknown }).body);
    return new Response(new Blob([out.bytes as BlobPart], { type: out.type }), { headers: { ...cors, 'Content-Type': out.type as string, 'Cache-Control': 'private, no-store', 'X-Content-Type-Options': 'nosniff' } });
  } catch {
    return reply(502, { allowed: false, reason: 'That didn\'t work. Try again.' });
  }
});
