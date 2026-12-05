// energy-gateway: the only door a district's on-site energy gateway uses. Outbound from the district, read only.
//   POST /enroll  { code, version, host }                         one-time setup code -> a gateway id and secret (returned once)
//   GET  /config  Authorization: Gateway <id>.<secret>            the connections this gateway should read
//   POST /report  Authorization: Gateway <id>.<secret>  { connections, points, readings }
// Nothing this function returns is a command. There is no route that carries a value to write to a building, and the
// database has nowhere to keep one (0165). Device passwords never come here: they stay on the gateway.
import { createClient } from "jsr:@supabase/supabase-js@2";

const db = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!, { auth: { persistSession: false } });
const json = (body: unknown, status = 200) => new Response(JSON.stringify(body), { status, headers: { "Content-Type": "application/json" } });
const sha256 = async (s: string) => [...new Uint8Array(await crypto.subtle.digest("SHA-256", new TextEncoder().encode(s)))].map((b) => b.toString(16).padStart(2, "0")).join("");
const str = (v: unknown, n = 200) => (typeof v === "string" && v.trim() ? v.trim().slice(0, n) : null);

async function auth(req: Request) {
  const m = (req.headers.get("authorization") || "").match(/^Gateway ([0-9a-f-]{36})\.([A-Za-z0-9_-]{32,})$/);
  if (!m) return null;
  const { data } = await db.from("energy_gateways").select("id, org_id, secret_hash, revoked_at").eq("id", m[1]).maybeSingle();
  if (!data || data.revoked_at || !data.secret_hash || data.secret_hash !== await sha256(m[2])) return null;
  return data as { id: string; org_id: string };
}

async function enroll(req: Request) {
  const b = await req.json().catch(() => ({}));
  const code = String(b.code ?? "").toUpperCase().replace(/[^A-Z0-9]/g, "");
  if (code.length !== 12) return json({ error: "That isn't a setup code. It looks like ABCD-EFGH-JKLM." }, 400);
  const pretty = `${code.slice(0, 4)}-${code.slice(4, 8)}-${code.slice(8)}`;
  const { data: e } = await db.from("energy_gateway_enrollments").select("*").eq("code_hash", await sha256(pretty)).maybeSingle();
  if (!e || e.used_at || new Date(e.expires_at) < new Date()) return json({ error: "That setup code is used or expired. Create a new one in Energy › Equipment." }, 401);
  // claim the code first, so a second attempt with the same code can't also succeed
  const { data: claimed } = await db.from("energy_gateway_enrollments").update({ used_at: new Date().toISOString() }).eq("id", e.id).is("used_at", null).select("id");
  if (!claimed?.length) return json({ error: "That setup code was just used." }, 409);
  const secret = btoa(String.fromCharCode(...crypto.getRandomValues(new Uint8Array(32)))).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
  const now = new Date().toISOString();
  const { data: g, error } = await db.from("energy_gateways").insert({ org_id: e.org_id, name: e.name, secret_hash: await sha256(secret), version: str(b.version, 40), host_info: str(b.host, 120),
    enrolled_at: now, last_seen: now, created_by: e.created_by }).select("id").single();
  if (error) return json({ error: error.message }, 500);
  await db.from("energy_gateway_enrollments").update({ gateway: g.id }).eq("id", e.id);
  return json({ gateway_id: g.id, secret, note: "Save this secret now. It is not shown again." });
}

Deno.serve(async (req) => {
  const path = new URL(req.url).pathname.replace(/^.*\/energy-gateway/, "") || "/";
  try {
    if (req.method === "POST" && path === "/enroll") return await enroll(req);
    const g = await auth(req);
    if (!g) return json({ error: "Unknown or removed gateway. Enroll it again with a new setup code." }, 401);
    if (req.method === "GET" && path === "/config") {
      const { data, error } = await db.rpc("energy_gateway_config", { p_org: g.org_id, p_gateway: g.id });
      return error ? json({ error: error.message }, 500) : json(data);
    }
    if (req.method === "POST" && path === "/report") {
      if (+(req.headers.get("content-length") || 0) > 8_000_000) return json({ error: "Report too large. Send fewer readings at a time." }, 413);
      const b = await req.json().catch(() => null);
      if (!b || typeof b !== "object") return json({ error: "Send { connections, points, readings }." }, 400);
      const { data, error } = await db.rpc("energy_gateway_report", { p_org: g.org_id, p_gateway: g.id,
        p_payload: { connections: Array.isArray(b.connections) ? b.connections : [], points: Array.isArray(b.points) ? b.points : [], readings: Array.isArray(b.readings) ? b.readings : [] } });
      if (error) return json({ error: error.message }, 500);
      return data?.error ? json(data, 400) : json(data);
    }
    return json({ error: "Not found." }, 404);
  } catch (e) {
    return json({ error: String(e).slice(0, 300) }, 500);
  }
});
