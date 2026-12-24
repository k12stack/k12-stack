// routing-worker: the only door a district's routing worker uses. Outbound from the district's server.
//   POST /enroll  { code, version, host }                        one-time setup code -> a worker id and secret (returned once)
//   GET  /jobs    Authorization: Worker <id>.<secret>            the routing jobs that wait: points and counts, no names, no ids of people or stops
//   POST /answer  Authorization: Worker <id>.<secret>  { job, answer }
//   POST /road-map   Authorization: Worker ...  { step: "start" | "rows" | "finish", ... }   public roads for the district's own road map
//   POST /addresses  Authorization: Worker ...  { step: "start" | "rows" | "finish", ... }   public address points for its address book
// A map that was sent changes nothing until a person puts it in use (0761, 0762).
// A job never holds a student's name, a home point, a stop's name or any record id (0242 builds it that way and a test
// reads it back). An answer changes nothing by itself: the database checks it against the job, and a person applies it
// to a draft scenario. Nothing this function returns is a command.
import { createClient } from "jsr:@supabase/supabase-js@2";

const db = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!, { auth: { persistSession: false } });
const json = (body: unknown, status = 200) => new Response(JSON.stringify(body), { status, headers: { "Content-Type": "application/json" } });
const sha256 = async (s: string) => [...new Uint8Array(await crypto.subtle.digest("SHA-256", new TextEncoder().encode(s)))].map((b) => b.toString(16).padStart(2, "0")).join("");
const str = (v: unknown, n = 200) => (typeof v === "string" && v.trim() ? v.trim().slice(0, n) : null);
const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/;

async function auth(req: Request) {
  const m = (req.headers.get("authorization") || "").match(/^Worker ([0-9a-f-]{36})\.([A-Za-z0-9_-]{32,})$/);
  if (!m) return null;
  const { data } = await db.from("tr_workers").select("id, org_id, secret_hash, revoked_at").eq("id", m[1]).maybeSingle();
  if (!data || data.revoked_at || !data.secret_hash || data.secret_hash !== await sha256(m[2])) return null;
  return data as { id: string; org_id: string };
}

async function enroll(req: Request) {
  const b = await req.json().catch(() => ({}));
  const code = String(b.code ?? "").toUpperCase().replace(/[^A-Z0-9]/g, "");
  if (code.length !== 12) return json({ error: "That isn't a setup code. It looks like ABCD-EFGH-JKLM." }, 400);
  const pretty = `${code.slice(0, 4)}-${code.slice(4, 8)}-${code.slice(8)}`;
  const { data: e } = await db.from("tr_worker_enrollments").select("*").eq("code_hash", await sha256(pretty)).maybeSingle();
  if (!e || e.used_at || new Date(e.expires_at) < new Date()) return json({ error: "That setup code is used or expired. Create a new one in Transportation, under Stops and routes, in a draft scenario." }, 401);
  // claim the code first, so a second attempt with the same code can't also succeed
  const { data: claimed } = await db.from("tr_worker_enrollments").update({ used_at: new Date().toISOString() }).eq("id", e.id).is("used_at", null).select("id");
  if (!claimed?.length) return json({ error: "That setup code was just used." }, 409);
  const secret = btoa(String.fromCharCode(...crypto.getRandomValues(new Uint8Array(32)))).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
  const now = new Date().toISOString();
  const { data: w, error } = await db.from("tr_workers").insert({ org_id: e.org_id, name: e.name, secret_hash: await sha256(secret), version: str(b.version, 40), host_info: str(b.host, 120),
    enrolled_at: now, last_seen: now, created_by: e.created_by }).select("id").single();
  if (error) return json({ error: error.message }, 500);
  await db.from("tr_worker_enrollments").update({ worker: w.id }).eq("id", e.id);
  return json({ worker_id: w.id, secret, note: "Save this secret now. It is not shown again." });
}

Deno.serve(async (req) => {
  const url = new URL(req.url);
  const path = url.pathname.replace(/^.*\/routing-worker/, "") || "/";
  try {
    if (req.method === "POST" && path === "/enroll") return await enroll(req);
    const w = await auth(req);
    if (!w) return json({ error: "Unknown or removed routing worker. Enroll it again with a new setup code." }, 401);
    if (req.method === "GET" && path === "/jobs") {
      const { data, error } = await db.rpc("tr_worker_jobs", { p_org: w.org_id, p_worker: w.id,
        p_version: str(url.searchParams.get("version"), 40), p_engine: str(url.searchParams.get("engine"), 80) });
      if (error) return json({ error: error.message }, 500);
      return data?.error ? json(data, 401) : json(data);
    }
    if (req.method === "POST" && path === "/answer") {
      if (+(req.headers.get("content-length") || 0) > 1_000_000) return json({ error: "Answer too large." }, 413);
      const b = await req.json().catch(() => null);
      if (!b || typeof b !== "object" || !UUID.test(String(b.job ?? "")) || !b.answer || typeof b.answer !== "object" || Array.isArray(b.answer)) return json({ error: "Send { job, answer }." }, 400);
      const { data, error } = await db.rpc("tr_worker_answer", { p_org: w.org_id, p_worker: w.id, p_job: b.job, p_answer: b.answer });
      if (error) return json({ error: error.message }, 500);
      return data?.error ? json(data, 400) : json(data);
    }
    if (req.method === "POST" && (path === "/road-map" || path === "/addresses")) {
      if (+(req.headers.get("content-length") || 0) > 2_000_000) return json({ error: "Send fewer rows at a time." }, 413);
      const b = await req.json().catch(() => null);
      if (!b || typeof b !== "object" || Array.isArray(b) || !["start", "rows", "finish"].includes(b.step)) return json({ error: "Send a step: start, rows or finish." }, 400);
      const { data, error } = await db.rpc(path === "/road-map" ? "tr_worker_roads" : "tr_worker_addresses", { p_org: w.org_id, p_worker: w.id, p_step: b.step, p_body: b });
      if (error) return json({ error: error.message }, 500);
      return data?.error ? json(data, 400) : json(data);
    }
    return json({ error: "Not found." }, 404);
  } catch (e) {
    return json({ error: String(e).slice(0, 300) }, 500);
  }
});
