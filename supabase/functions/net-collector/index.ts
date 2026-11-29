// net-collector: the only door a district's on-site discovery collector uses.
//   POST /enroll  { code, version, host }      one-time setup code -> a collector id and secret (returned once)
//   GET  /config  Authorization: Collector <id>.<secret>        ranges, exclusions, SNMP version, schedule
//   POST /report  Authorization: Collector <id>.<secret>  { run, devices }   what the scan found
// SNMP credentials never come here: they stay on the collector, inside the district.
import { createClient } from "jsr:@supabase/supabase-js@2";

const db = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!, { auth: { persistSession: false } });
const KINDS = new Set(["Core", "Distribution", "Access switch", "Router", "Firewall", "Wireless controller", "Access point", "UPS", "Server"]);
const MAX_DEVICES = 20000;

const json = (body: unknown, status = 200) => new Response(JSON.stringify(body), { status, headers: { "Content-Type": "application/json" } });
const sha256 = async (s: string) => [...new Uint8Array(await crypto.subtle.digest("SHA-256", new TextEncoder().encode(s)))].map((b) => b.toString(16).padStart(2, "0")).join("");
const str = (v: unknown, n = 200) => (typeof v === "string" && v.trim() ? v.trim().slice(0, n) : null);
const normMac = (v: unknown) => { const m = String(v ?? "").replace(/[^0-9a-f]/gi, "").toUpperCase(); return m.length === 12 ? m : null; };
const ipOk = (v: unknown) => typeof v === "string" && /^(\d{1,3}\.){3}\d{1,3}$/.test(v) && v.split(".").every((x) => +x <= 255);

async function auth(req: Request) {
  const h = req.headers.get("authorization") || "";
  const m = h.match(/^Collector ([0-9a-f-]{36})\.([A-Za-z0-9_-]{32,})$/);
  if (!m) return null;
  const { data } = await db.from("net_collectors").select("id, org_id, name, secret_hash, revoked_at").eq("id", m[1]).maybeSingle();
  if (!data || data.revoked_at || !data.secret_hash || data.secret_hash !== await sha256(m[2])) return null;
  return data;
}

// Guess what a device is from what it says about itself (sysDescr, LLDP capabilities, UPS-MIB)
function guessKind(d: Record<string, unknown>): string | null {
  const k = str(d.kind, 40); if (k && KINDS.has(k)) return k;
  const s = `${d.descr ?? ""} ${d.model ?? ""} ${d.hostname ?? ""}`.toLowerCase();
  const caps = String(d.capabilities ?? "").toLowerCase();
  if (d.ups || /\bups\b|smart-ups|symmetra|eaton 9|powerware|liebert/.test(s)) return "UPS";
  if (/fortigate|palo alto|pa-\d|asa ?\d|firepower|sonicwall|srx/.test(s)) return "Firewall";
  if (/wireless lan controller|\bwlc\b|mobility controller|9800-/.test(s)) return "Wireless controller";
  if (/access point|\bap-\d|\bap\d|aironet|meraki mr|unifi ap|\bwap\b/.test(s) || caps.includes("wlan")) return "Access point";
  if (/\bcore\b|-core|nexus|9500|8400|6400/.test(s)) return "Core";
  if (/\bdist|-ds\d|9400|6300m.*dist/.test(s)) return "Distribution";
  if (/router|isr\d|asr\d|mx\d{2,3}|edgerouter/.test(s) || (caps.includes("router") && !caps.includes("bridge"))) return "Router";
  if (/switch|catalyst|aruba cx|procurve|\bex\d{4}|icx/.test(s) || caps.includes("bridge")) return "Access switch";
  if (/linux|windows|vmware|esxi|server/.test(s)) return "Server";
  return null;
}

async function enroll(req: Request) {
  const b = await req.json().catch(() => ({}));
  const code = String(b.code ?? "").toUpperCase().replace(/[^A-Z0-9]/g, "");
  if (code.length !== 12) return json({ error: "That isn't a setup code. It looks like ABCD-EFGH-JKLM." }, 400);
  const pretty = `${code.slice(0, 4)}-${code.slice(4, 8)}-${code.slice(8)}`;
  const { data: e } = await db.from("net_enrollments").select("*").eq("code_hash", await sha256(pretty)).maybeSingle();
  if (!e || e.used_at || new Date(e.expires_at) < new Date()) return json({ error: "That setup code is used or expired. Create a new one in Network › Discover." }, 401);
  // claim the code first, so a second attempt with the same code can't also succeed
  const { data: claimed } = await db.from("net_enrollments").update({ used_at: new Date().toISOString() }).eq("id", e.id).is("used_at", null).select("id");
  if (!claimed?.length) return json({ error: "That setup code was just used." }, 409);
  const secret = btoa(String.fromCharCode(...crypto.getRandomValues(new Uint8Array(32)))).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
  const { data: c, error } = await db.from("net_collectors").insert({
    org_id: e.org_id, name: e.name, secret_hash: await sha256(secret), version: str(b.version, 40), host_info: str(b.host, 120),
    enrolled_at: new Date().toISOString(), last_seen: new Date().toISOString(), created_by: e.created_by,
  }).select("id").single();
  if (error) return json({ error: error.message }, 500);
  await db.from("net_enrollments").update({ collector: c.id }).eq("id", e.id);
  return json({ collector_id: c.id, secret, note: "Save this secret now. It is not shown again." });
}

async function config(c: { id: string; org_id: string }) {
  await db.from("net_collectors").update({ last_seen: new Date().toISOString() }).eq("id", c.id);
  const { data } = await db.from("net_discovery_config").select("ranges, exclude, snmp_version, schedule").eq("org_id", c.org_id).maybeSingle();
  return json(data ?? { ranges: [], exclude: [], snmp_version: "v3", schedule: "Daily" });
}

async function report(req: Request, c: { id: string; org_id: string }) {
  const len = +(req.headers.get("content-length") || 0);
  if (len > 25_000_000) return json({ error: "Report too large. Split the ranges across collectors." }, 413);
  const b = await req.json().catch(() => null);
  if (!b || !Array.isArray(b.devices)) return json({ error: "Send { run, devices: [...] }." }, 400);
  if (b.devices.length > MAX_DEVICES) return json({ error: `Up to ${MAX_DEVICES} devices per report.` }, 413);
  // one report a minute per collector
  const { data: recent } = await db.from("net_discovery_runs").select("id").eq("collector", c.id).gt("started_at", new Date(Date.now() - 60_000).toISOString()).limit(1);
  if (recent?.length) return json({ error: "One report a minute." }, 429);

  const org = c.org_id;
  const [{ data: nodes }, { data: sites }] = await Promise.all([
    db.from("net_nodes").select("id, site, hostname, ip, mac, kind, firmware, model, serial, closet, parent, monitored").eq("org_id", org),
    db.from("net_sites").select("id, key, name").eq("org_id", org),
  ]);
  const byMac = new Map<string, any>(), byIp = new Map<string, any>(), byName = new Map<string, any>();
  for (const n of nodes ?? []) {
    const m = normMac(n.mac); if (m) byMac.set(m, n);
    if (n.ip) byIp.set(n.ip, n);
    if (n.hostname) byName.set(String(n.hostname).toLowerCase(), n);
  }
  const siteByKey = new Map((sites ?? []).map((s: any) => [String(s.key).toUpperCase(), s.id]));
  const r = b.run ?? {};
  const { data: run, error: re } = await db.from("net_discovery_runs").insert({
    org_id: org, collector: c.id, source: "Collector", started_at: new Date().toISOString(), hosts_scanned: Math.max(0, +r.hosts_scanned || 0), status: "Running",
    note: r.started_at ? `Scan started ${String(r.started_at).slice(0, 40)} on the collector.` : null,
  }).select("id").single();
  if (re) return json({ error: re.message }, 500);

  const seen = new Set<string>();
  const rows: any[] = [];
  let nNew = 0, nChg = 0;
  for (const d of b.devices as Record<string, unknown>[]) {
    const ip = ipOk(d.ip) ? String(d.ip) : null, mac = normMac(d.mac), hostname = str(d.hostname, 120);
    if (!ip && !mac) continue;
    const match = (mac && byMac.get(mac)) || (hostname && byName.get(hostname.toLowerCase())) || (ip && byIp.get(ip)) || null;
    const kind = guessKind(d);
    // the uplink: the LLDP neighbor this device reports, if we know it
    const nb = Array.isArray(d.neighbors) ? (d.neighbors as any[]).find((x) => x && (x.remote_sysname || x.remote_mac)) : null;
    const parent = nb ? (byName.get(String(nb.remote_sysname ?? "").toLowerCase()) || byMac.get(normMac(nb.remote_mac) ?? "")) : null;
    // the site: the parent's, the match's, or the hostname prefix (FHS-IDF3-SW1 -> FHS)
    const prefix = hostname?.split(/[-_.]/)[0]?.toUpperCase();
    const site = match?.site ?? parent?.site ?? (prefix ? siteByKey.get(prefix) : null) ?? null;
    const row: any = { org_id: org, run: run.id, ip, mac, hostname, descr: str(d.descr, 500), vendor: str(d.vendor, 80), model: str(d.model, 80), serial: str(d.serial, 80),
      firmware: str(d.firmware, 80), kind, site, closet: str(d.closet, 40) ?? match?.closet ?? null, parent: parent?.id ?? null, parent_name: str(nb?.remote_sysname, 120),
      parent_port: str(nb?.local_port ?? nb?.remote_port, 40), matched_node: match?.id ?? null, change: "Same", changes: {}, raw: d };
    if (match) {
      seen.add(match.id);
      const ch: Record<string, unknown> = {};
      for (const k of ["firmware", "model", "serial", "ip"]) if (row[k] && match[k] && String(row[k]) !== String(match[k])) ch[k] = [match[k], row[k]];
      if (parent && match.parent && parent.id !== match.parent) ch.uplink = [match.parent, parent.id];
      if (Object.keys(ch).length) { row.change = "Changed"; row.changes = ch; nChg++; }
    } else { row.change = "New"; nNew++; }
    rows.push(row);
  }
  // known, monitored devices inside the scanned ranges that didn't answer
  const { data: cfg } = await db.from("net_discovery_config").select("ranges").eq("org_id", org).maybeSingle();
  const inRanges = (ip: string | null) => !!ip && (cfg?.ranges ?? []).some((cidr: string) => {
    const [base, bits] = cidr.split("/"); const toN = (x: string) => x.split(".").reduce((a, o) => (a << 8) + +o, 0) >>> 0;
    const mask = bits === "0" ? 0 : (~0 << (32 - +bits)) >>> 0; return (toN(ip) & mask) === (toN(base) & mask);
  });
  let nMiss = 0;
  for (const n of nodes ?? []) {
    if (!n.monitored || seen.has(n.id) || !inRanges(n.ip)) continue;
    rows.push({ org_id: org, run: run.id, ip: n.ip, mac: n.mac, hostname: n.hostname, kind: n.kind, site: n.site, closet: n.closet, parent: n.parent, matched_node: n.id, change: "Missing", changes: {}, raw: {} });
    nMiss++;
  }
  for (let i = 0; i < rows.length; i += 1000) {
    const { error } = await db.from("net_discovered").insert(rows.slice(i, i + 1000));
    if (error) { await db.from("net_discovery_runs").update({ status: "Failed", note: error.message.slice(0, 300), finished_at: new Date().toISOString() }).eq("id", run.id); return json({ error: error.message }, 500); }
  }
  await db.from("net_discovery_runs").update({ status: "Done", finished_at: new Date().toISOString(), found: rows.length - nMiss, new_count: nNew, changed_count: nChg, missing_count: nMiss }).eq("id", run.id);
  await db.from("net_collectors").update({ last_seen: new Date().toISOString(), ...(str(b.version, 40) ? { version: str(b.version, 40) } : {}) }).eq("id", c.id);
  return json({ run: run.id, found: rows.length - nMiss, new: nNew, changed: nChg, missing: nMiss });
}

Deno.serve(async (req) => {
  const path = new URL(req.url).pathname.replace(/^.*\/net-collector/, "") || "/";
  try {
    if (req.method === "POST" && path === "/enroll") return await enroll(req);
    const c = await auth(req);
    if (!c) return json({ error: "Unknown or revoked collector. Enroll it again with a new setup code." }, 401);
    if (req.method === "GET" && path === "/config") return await config(c);
    if (req.method === "POST" && path === "/report") return await report(req, c);
    return json({ error: "Not found." }, 404);
  } catch (e) {
    return json({ error: String(e).slice(0, 300) }, 500);
  }
});
