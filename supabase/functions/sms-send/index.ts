// sms-send: drains public.sms_outbox and sends each text through Twilio. Like email-send, anyone may call it (the database
// calls it once a minute); it only sends what the database already queued, and demo districts never queue a real send.
// Without TWILIO_ACCOUNT_SID, TWILIO_AUTH_TOKEN and TWILIO_FROM (a number or Messaging Service SID) it sends nothing.
// Twilio handles STOP and HELP replies on its own; a sub who replies STOP is blocked by the carrier and the send fails
// with code 21610, which turns texts off for that sub here too.
import { createClient } from "jsr:@supabase/supabase-js@2";
import { kickAllowed } from "../_shared/kick.js";
import { outboundFetch, screenDelivery } from "../_shared/outbound.js";

const SID = Deno.env.get("TWILIO_ACCOUNT_SID") ?? "";
const TOKEN = Deno.env.get("TWILIO_AUTH_TOKEN") ?? "";
const FROM = Deno.env.get("TWILIO_FROM") ?? "";
const BATCH = 40;
const MAX_ATTEMPTS = 4;

const db = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!, {
  auth: { persistSession: false },
});

// US numbers to E.164: 281-555-0142 -> +12815550142
function e164(raw: string): string | null {
  const s = raw.trim();
  if (s.startsWith("+")) return /^\+[1-9]\d{7,14}$/.test(s.replace(/[^\d+]/g, "")) ? s.replace(/[^\d+]/g, "") : null;
  const d = s.replace(/\D/g, "");
  if (d.length === 10) return "+1" + d;
  if (d.length === 11 && d.startsWith("1")) return "+" + d;
  return null;
}

async function sendOne(to: string, body: string) {
  // R7: personal identifiers (SSNs, birth dates, ID numbers) are filtered out of every text before it leaves
  const s = screenDelivery(body);
  const form = new URLSearchParams({ To: to, Body: s.value });
  if (FROM.startsWith("MG")) form.set("MessagingServiceSid", FROM); else form.set("From", FROM);
  const res = await outboundFetch(`https://api.twilio.com/2010-04-01/Accounts/${SID}/Messages.json`, {
    method: "POST",
    headers: { Authorization: "Basic " + btoa(`${SID}:${TOKEN}`), "Content-Type": "application/x-www-form-urlencoded" },
    body: form,
  }, { purpose: "delivery", screened: s });
  const out = await res.json().catch(() => ({}));
  return { ok: res.ok, status: res.status, id: out?.sid as string | undefined, code: out?.code as number | undefined, error: out?.message as string | undefined };
}

const KICK_SECRET = Deno.env.get("KICK_SECRET") ?? "";

Deno.serve(async (req: Request) => {
  if (!kickAllowed(req.headers, KICK_SECRET)) return Response.json({ error: "Only the database starts a send run." }, { status: 401 });
  if (!SID || !TOKEN || !FROM) return Response.json({ configured: false, sent: 0 });
  await db.from("sms_outbox").update({ status: "Queued" }).eq("status", "Sending")
    .lt("next_try_at", new Date(Date.now() - 10 * 60_000).toISOString());
  const { data: rows, error } = await db.from("sms_outbox").select("*").eq("status", "Queued")
    .lte("next_try_at", new Date().toISOString()).order("created_at").limit(BATCH);
  if (error) return Response.json({ error: error.message }, { status: 500 });
  let sent = 0, failed = 0;
  for (const m of rows ?? []) {
    const { data: claimed } = await db.from("sms_outbox")
      .update({ status: "Sending", attempts: m.attempts + 1, next_try_at: new Date().toISOString() })
      .eq("id", m.id).eq("status", "Queued").select("id");
    if (!claimed?.length) continue;
    const to = e164(m.to_phone);
    if (!to) {
      failed++;
      await db.from("sms_outbox").update({ status: "Failed", error: "Not a valid mobile number." }).eq("id", m.id);
      continue;
    }
    try {
      const r = await sendOne(to, m.body);
      if (r.ok) {
        sent++;
        await db.from("sms_outbox").update({ status: "Sent", provider_id: r.id, error: null, sent_at: new Date().toISOString() }).eq("id", m.id);
      } else {
        failed++;
        if (r.code === 21610) { // the person replied STOP
          await db.from("sub_profiles").update({ sms_ok: false }).eq("org_id", m.org_id).eq("phone", m.to_phone);
        }
        const retry = (r.status === 429 || r.status >= 500) && m.attempts + 1 < MAX_ATTEMPTS;
        await db.from("sms_outbox").update({
          status: retry ? "Queued" : "Failed",
          error: `${r.status}${r.code ? "/" + r.code : ""}: ${r.error ?? "not sent"}`.slice(0, 500),
          next_try_at: new Date(Date.now() + 2 ** (m.attempts + 1) * 60_000).toISOString(),
        }).eq("id", m.id);
      }
    } catch (err) {
      failed++;
      await db.from("sms_outbox").update({
        status: m.attempts + 1 < MAX_ATTEMPTS ? "Queued" : "Failed",
        error: String(err).slice(0, 500),
        next_try_at: new Date(Date.now() + 2 ** (m.attempts + 1) * 60_000).toISOString(),
      }).eq("id", m.id);
    }
  }
  return Response.json({ configured: true, sent, failed });
});
