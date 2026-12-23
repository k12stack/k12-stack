// Supabase Edge Function: the K12 Stack API (0545, docs/design/api.md). Off in every district until a System Architect turns it on.
//   GET  /api/v1                              what this key may do
//   GET  /api/v1/lists/<list>?from=0&limit=200   one page of a list, up to 500 rows
//   POST /api/v1/sheets/<sheet>[?check=1]     up to 500 rows into a sheet, through the same rules as the Import screen
// Authorization: Bearer k12_... The database decides everything: whether the key is good, which list, whose view, which columns.
// This function reads the key, screens the answer (../_shared/outbound.js, R7) and says as little as possible about a refusal.
// Nothing about a call but its list, count and time is kept, and nothing is written to this function's own log.
// Deploy with verify_jwt = false: another program has no Supabase session.
import { createClient } from 'npm:@supabase/supabase-js@2.45.4';
import { readKey, sha256, route, screened, wordsIn, REASONS } from './api.js';

const db = createClient(Deno.env.get('SUPABASE_URL')!, Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!, { auth: { persistSession: false } });
const answer = (status: number, body: unknown, extra: Record<string, string> = {}) =>
  new Response(JSON.stringify(body), { status, headers: { 'Content-Type': 'application/json', 'Cache-Control': 'no-store', 'X-Content-Type-Options': 'nosniff', ...extra } });
const no = (status: number, reason?: string, retry?: number) => answer(status, { error: reason ?? (REASONS as Record<number, string>)[status] ?? REASONS[500] },
  { ...(status === 401 ? { 'WWW-Authenticate': 'Bearer' } : {}), ...(retry ? { 'Retry-After': String(retry) } : {}) });

Deno.serve(async (req) => {
  try {
    const k = readKey(req.headers.get('Authorization'));
    if (!k) return no(401);
    const r = route(req.method, req.url);
    if (r.status) return no(r.status);
    const who = { p_org: k.org, p_hash: await sha256(k.key) };

    if (r.do === 'write') {
      const text = await req.text();
      if (text.length > 1_000_000) return no(413);
      let rows; try { rows = JSON.parse(text); } catch { return no(400); }
      if (!Array.isArray(rows) || !rows.length || rows.length > 500 || rows.some(x => typeof x !== 'object' || x === null || Array.isArray(x))) return no(413);
      const { data, error } = await db.rpc('api_write', { ...who, p_sheet: r.sheet, p_rows: rows, p_commit: r.commit });
      if (error) return no(500);
      if (!data.allowed && !data.results) return no(data.status, data.reason, data.retry);
      return answer(data.status, { saved: data.saved, rows: data.rows, errors: data.errors, results: data.results });
    }
    const { data, error } = r.do === 'about' ? await db.rpc('api_about', who) : await db.rpc('api_read', { ...who, p_list: r.list, p_from: r.from, p_limit: r.limit });
    if (error) return no(500);
    if (!data.allowed) return no(data.status, data.reason, data.retry);
    if (r.do === 'about') return answer(200, { district: data.district, read: data.read, write: data.write });
    // Names of this district's own people found in what is left. If they can't be looked up, nothing goes out
    const names = await db.rpc('ai_names_in_text', { p_org: data.org, p_text: wordsIn(data.rows) });
    const s = names.error ? null : screened(data.rows, data.private ?? [], names.data ?? []);
    if (!s) return no(500);
    return answer(200, { list: data.list, title: data.title, from: data.from, next: data.next, left_out: data.left_out, covered: s.removed, rows: s.rows });
  } catch { return no(500); }
});
