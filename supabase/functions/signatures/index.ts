// Supabase Edge Function: Core › Signatures (migration 0204, docs/design/signatures.md).
//   GET  /signatures?do=file&t=<link>   (no sign-in) the PDF a signing link may see: the original while it is out for
//        signature, the sealed copy once it exists. The database decides (public_signature_file), as the link holder;
//        this function only fetches the bytes it was told it may, with the service key.
//   POST /signatures?do=seal            (the database only: KICK_SECRET, like email-send) builds the sealed copy of every
//        completed envelope: each field drawn in, then a certificate of completion with the audit trail (finalize.js),
//        stores it as <org>/<envelope>/sealed-<sha256>.pdf in the private signature-files bucket and records it.
// Deploy with verify_jwt = false. Secrets: SUPABASE_URL, SUPABASE_ANON_KEY, SUPABASE_SERVICE_ROLE_KEY (set by Supabase),
// KICK_SECRET, ALLOWED_ORIGIN, APP_URL (where the app serves its demo papers, default https://app.k12stack.org).
import { createClient } from 'npm:@supabase/supabase-js@2.45.4';
import * as PDFLib from 'npm:pdf-lib@1.17.1';
import { buildSealedPdf, sha256Hex } from './finalize.js';
import { kickAllowed } from '../_shared/kick.js';

const env = (k: string) => Deno.env.get(k) ?? '';
const origin = env('ALLOWED_ORIGIN') || '*';
const APP = (env('APP_URL') || 'https://app.k12stack.org').replace(/\/$/, '');
const BUCKET = 'signature-files';
const cors = { 'Access-Control-Allow-Origin': origin, 'Access-Control-Allow-Headers': 'authorization, content-type, apikey, x-client-info',
  'Access-Control-Allow-Methods': 'GET, POST, OPTIONS', Vary: 'Origin' };
const reply = (status: number, body: unknown) => new Response(JSON.stringify(body), { status, headers: { ...cors, 'Content-Type': 'application/json' } });
const admin = createClient(env('SUPABASE_URL'), env('SUPABASE_SERVICE_ROLE_KEY'), { auth: { persistSession: false } });

// A demo paper ('sample:<file>') is served with the app; anything else is in the private bucket.
async function bytesOf(path: string): Promise<Uint8Array> {
  if (path.startsWith('sample:')) {
    const name = path.slice(7);
    if (!/^[a-z0-9-]+\.pdf$/.test(name)) throw new Error('Unknown demo paper');
    const r = await fetch(`${APP}/app/samples/${name}`);
    if (!r.ok) throw new Error(`Demo paper not found (${r.status})`);
    return new Uint8Array(await r.arrayBuffer());
  }
  const { data, error } = await admin.storage.from(BUCKET).download(path);
  if (error || !data) throw new Error(error?.message || 'File not found');
  return new Uint8Array(await data.arrayBuffer());
}

async function seal() {
  const { data: queue, error } = await admin.rpc('signature_seal_queue');
  if (error) throw new Error(error.message);
  const done: unknown[] = [];
  for (const q of (queue ?? []) as { org: string; envelope: string }[]) {
    try {
      const { data: input, error: e1 } = await admin.rpc('signature_seal_input', { p_org: q.org, p_envelope: q.envelope });
      if (e1) throw new Error(e1.message);
      if (!input) continue;
      const out = await buildSealedPdf(PDFLib, await bytesOf(input.file.path), input);
      const sha = await sha256Hex(out);
      const path = `${q.org}/${q.envelope}/sealed-${sha}.pdf`;
      const up = await admin.storage.from(BUCKET).upload(path, new Blob([out as BlobPart], { type: 'application/pdf' }), { contentType: 'application/pdf', upsert: true });
      if (up.error) throw new Error(up.error.message);
      const { data: rec, error: e2 } = await admin.rpc('signature_seal_done', { p_org: q.org, p_envelope: q.envelope, p_path: path, p_sha256: sha });
      if (e2) throw new Error(e2.message);
      done.push({ envelope: q.envelope, sha256: sha, ...rec });
    } catch (e) {
      await admin.rpc('signature_seal_failed', { p_org: q.org, p_envelope: q.envelope, p_error: String((e as Error).message) });
      done.push({ envelope: q.envelope, error: String((e as Error).message) });
    }
  }
  return done;
}

Deno.serve(async (req) => {
  const url = new URL(req.url), what = url.searchParams.get('do');
  if (req.method === 'OPTIONS') return new Response(null, { headers: cors });
  try {
    if (req.method === 'POST' && what === 'seal') {
      if (!kickAllowed(req.headers, env('KICK_SECRET'))) return reply(403, { error: 'Only the database starts a sealing run' });
      return reply(200, { sealed: await seal() });
    }
    if (req.method === 'GET' && what === 'file') {
      const token = url.searchParams.get('t') ?? '';
      // ask as the link holder, never as the service: the database applies the link's checks
      const asLink = createClient(env('SUPABASE_URL'), env('SUPABASE_ANON_KEY'), { auth: { persistSession: false },
        global: { headers: { 'x-forwarded-for': req.headers.get('x-forwarded-for') ?? '', 'user-agent': req.headers.get('user-agent') ?? '' } } });
      const { data: f, error } = await asLink.rpc('public_signature_file', { p_token: token });
      if (error) return reply(400, { error: error.message });
      if (!f?.allowed) return reply(403, { error: f?.reason ?? 'Not allowed' });
      const bytes = await bytesOf(f.path);
      const name = String(f.name || 'document.pdf').replace(/["\r\n]/g, '');
      return new Response(new Blob([bytes as BlobPart], { type: "application/pdf" }), { headers: { ...cors, 'Content-Type': 'application/pdf', 'Cache-Control': 'private, no-store',
        'Content-Disposition': `inline; filename="${name}"`, 'X-Sealed': String(!!f.sealed) } });
    }
    return reply(404, { error: 'Unknown route' });
  } catch (e) {
    return reply(502, { error: String((e as Error).message) });
  }
});
