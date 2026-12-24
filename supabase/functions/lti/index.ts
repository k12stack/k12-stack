// Supabase Edge Function: outside learning tools by LTI 1.3, with K12 Stack as the platform. Its addresses are in platform.js.
// Deploy with verify_jwt = false: tools call it without a Supabase session, and prove who they are with signatures.
//
// Secrets (supabase secrets set ...). scripts/lti-key.mjs makes a key:
//   LTI_PRIVATE_JWK        the key that signs
//   LTI_NEXT_PRIVATE_JWK   optional: the next key, published a day or more before it takes over
//   LTI_LAST_JWK           optional: the key before this one, kept published for a day after the change
//   LTI_ISSUER             this function's address, e.g. https://<project>.supabase.co/functions/v1/lti (the same as in Outside tools)
//   APP_URL                where K12 Stack opens in a browser; its /app/lti-launch.html hands the launch to the tool
//   SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY   provided by Supabase
import { createClient } from 'npm:@supabase/supabase-js@2.45.4';
import { outboundFetch, screen } from '../_shared/outbound.js';
import { platform } from './platform.js';

const env = (k: string) => Deno.env.get(k) ?? '';
const db = createClient(env('SUPABASE_URL'), env('SUPABASE_SERVICE_ROLE_KEY'), { auth: { persistSession: false } });

Deno.serve(platform({
  issuer: env('LTI_ISSUER').replace(/\/$/, ''),
  app: env('APP_URL') || 'https://app.k12stack.org',
  secrets: () => ({ current: env('LTI_PRIVATE_JWK'), next: env('LTI_NEXT_PRIVATE_JWK'), last: env('LTI_LAST_JWK') }),
  // deno-lint-ignore no-explicit-any
  rpc: async (name: string, args: any) => { const { data, error } = await db.rpc(name, args); if (error) throw new Error(error.message); return data; },
  // Only a tool's published keys are ever fetched: no redirect, five seconds
  get: (url: string) => outboundFetch(url, { headers: { Accept: 'application/json' }, redirect: 'error', signal: AbortSignal.timeout(5000) }, { purpose: 'credentials' }),
  screen: (title: string, names: string[]) => screen({ destination: 'external', value: title, names }).value,
}));
