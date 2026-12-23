// Supabase Edge Function: Core › Signatures (migration 0204, docs/design/signatures.md).
//   GET  /signatures?do=file&t=<link>   the PDF a signing link may see (a staff signer also sends their sign-in, link.js): the original while it is out for
//        signature, the sealed copy once it exists. The database decides (public_signature_file), as the link holder;
//        this function only fetches the bytes it was told it may, with the service key.
//   POST /signatures?do=seal            (the database only: KICK_SECRET, like email-send) builds the sealed copy of every
//        completed envelope: each field drawn in, then a certificate of completion with the audit trail (finalize.js),
//        then the district's digital seal over the whole file (seal.js, migration 0206; the seal certificate is made on
//        first use and its key kept encrypted in the database), stores it as <org>/<envelope>/sealed-<sha256>.pdf in the
//        private signature-files bucket and records it. Without the district's encryption key it seals without the
//        digital seal and says so.
// Deploy with verify_jwt = false. Secrets: SUPABASE_URL, SUPABASE_ANON_KEY, SUPABASE_SERVICE_ROLE_KEY (set by Supabase),
// KICK_SECRET, ALLOWED_ORIGIN, APP_URL (where the app serves its demo papers, default https://app.k12stack.org).
import { createClient } from 'npm:@supabase/supabase-js@2.45.4';
import * as PDFLib from 'npm:pdf-lib@1.17.1';
import { buildSealedPdf, sameFile, sha256Hex } from './finalize.js';
import { fileForLink } from './link.js';
import { makeIdentity, addPlaceholder, signBytes } from './seal.js';
import forge from 'npm:node-forge@1.4.3';
import { pdflibAddPlaceholder } from 'npm:@signpdf/placeholder-pdf-lib@3.3.0';
import { P12Signer } from 'npm:@signpdf/signer-p12@3.3.0';
import { SignPdf } from 'npm:@signpdf/signpdf@3.3.0';
import { Buffer } from 'node:buffer';
import { kickAllowed } from '../_shared/kick.js';
import { outboundFetch } from '../_shared/outbound.js';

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
    const r = await outboundFetch(`${APP}/app/samples/${name}`, {}, { purpose: 'own_app', app: APP });
    if (!r.ok) throw new Error(`Demo paper not found (${r.status})`);
    return new Uint8Array(await r.arrayBuffer());
  }
  const { data, error } = await admin.storage.from(BUCKET).download(path);
  if (error || !data) {   // a demo visitor used one of our papers: it is never stored, and the website serves it (0548)
    const { data: ours } = await admin.from('made_up_files').select('file').eq('sha256', path.match(/([0-9a-f]{64})\.pdf$/)?.[1] ?? '').maybeSingle();
    if (ours?.file) return bytesOf(`sample:${ours.file}`);
  }
  if (error || !data) throw new Error(error?.message || 'File not found');
  return sameFile(path, new Uint8Array(await data.arrayBuffer()));
}

// deno-lint-ignore no-explicit-any
const SEAL_LIB: any = { forge, Buffer, pdflibAddPlaceholder, P12Signer, SignPdf };

// The district's seal, made the first time it seals. Null when the district's encryption key is not set up.
// deno-lint-ignore no-explicit-any
async function sealIdentity(org: string, district: string): Promise<any> {
  const { data: have, error } = await admin.rpc('signature_seal_identity', { p_org: org });
  if (error) return null;   // a database without 0206: seal without the digital seal
  if (have?.error) return null;
  if (have?.key_pem) return have;
  const made = makeIdentity(SEAL_LIB, { district });
  const { data: kept, error: e2 } = await admin.rpc('signature_seal_identity_save', { p_org: org, p_subject: made.subject, p_cert_pem: made.cert_pem,
    p_key_pem: made.key_pem, p_fingerprint: made.fingerprint, p_not_after: made.not_after });
  if (e2) throw new Error(e2.message);
  return kept?.key_pem ? kept : null;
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
      const id = await sealIdentity(q.org, input.district);
      if (id) input.seal = { subject: id.subject, fingerprint: id.fingerprint };
      const built = await buildSealedPdf(PDFLib, await bytesOf(input.file.path), input,
        id ? { beforeSave: (doc: unknown) => addPlaceholder(SEAL_LIB, doc, { district: input.district }) } : {});
      const out = id ? await signBytes(SEAL_LIB, built, id) : built;
      const sha = await sha256Hex(out);
      const path = `${q.org}/${q.envelope}/sealed-${sha}.pdf`;
      const up = await admin.storage.from(BUCKET).upload(path, new Blob([out as BlobPart], { type: 'application/pdf' }), { contentType: 'application/pdf', upsert: true });
      if (up.error) throw new Error(up.error.message);
      const { data: rec, error: e2 } = await admin.rpc('signature_seal_done', { p_org: q.org, p_envelope: q.envelope, p_path: path, p_sha256: sha,
        ...(id ? { p_seal_fingerprint: id.fingerprint, p_seal_subject: id.subject } : {}) });
      if (e2) throw new Error(e2.message);
      done.push({ envelope: q.envelope, sha256: sha, digital_seal: !!id, ...rec });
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
      // ask as the link holder, with their own sign-in if they sent one, never as the service: the database applies the link's checks
      const ask = (headers: Record<string, string>, t: string) => createClient(env('SUPABASE_URL'), env('SUPABASE_ANON_KEY'),
        { auth: { persistSession: false }, global: { headers } }).rpc('public_signature_file', { p_token: t });
      const { status, error, file: f } = await fileForLink(ask, req.headers, token);
      if (!f) return reply(status, { error });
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
