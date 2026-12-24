// push-send: drains public.push_outbox and sends each message to one browser through its maker's push service
// (Web Push; the App, phase 8, migration 0222). Like email-send and sms-send, only the database starts a send run.
// A message is the stack's name and the kind of ask, encrypted for that browser; no record text is ever queued.
// Without VAPID_PUBLIC_KEY, VAPID_PRIVATE_KEY and VAPID_SUBJECT it sends nothing, and the App says phone
// notifications are not connected. A GET returns the public key, which is public by design: a browser needs it to
// subscribe.
import { createClient } from "jsr:@supabase/supabase-js@2";
import { kickAllowed } from "../_shared/kick.js";
import { send } from "../_shared/webpush.js";
import { gated, screenDelivery } from "../_shared/outbound.js";

const PUBLIC = Deno.env.get("VAPID_PUBLIC_KEY") ?? "";
const PRIVATE = Deno.env.get("VAPID_PRIVATE_KEY") ?? "";
const SUBJECT = Deno.env.get("VAPID_SUBJECT") ?? "";
const KICK_SECRET = Deno.env.get("KICK_SECRET") ?? "";
const BATCH = 60;
const MAX_ATTEMPTS = 4;
const ready = !!(PUBLIC && PRIVATE && /^(mailto:|https:\/\/)/.test(SUBJECT));
const cors = { "Access-Control-Allow-Origin": "*", "Access-Control-Allow-Headers": "authorization, apikey, content-type, x-client-info" };

const db = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!, {
  auth: { persistSession: false },
});

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response(null, { headers: cors });
  if (req.method === "GET") return Response.json({ configured: ready, publicKey: ready ? PUBLIC : null }, { headers: cors });
  if (!kickAllowed(req.headers, KICK_SECRET)) return Response.json({ error: "Only the database starts a send run." }, { status: 401 });
  if (!ready) return Response.json({ configured: false, sent: 0 });
  await db.from("push_outbox").update({ status: "Queued" }).eq("status", "Sending")
    .lt("next_try_at", new Date(Date.now() - 10 * 60_000).toISOString());
  const { data: rows, error } = await db.from("push_outbox").select("*, sub:push_subscriptions(id, endpoint, p256dh, auth, failures)")
    .eq("status", "Queued").lte("next_try_at", new Date().toISOString()).order("created_at").limit(BATCH);
  if (error) return Response.json({ error: error.message }, { status: 500 });
  let sent = 0, failed = 0, dropped = 0;
  for (const m of rows ?? []) {
    const { data: claimed } = await db.from("push_outbox")
      .update({ status: "Sending", attempts: m.attempts + 1, next_try_at: new Date().toISOString() })
      .eq("id", m.id).eq("status", "Queued").select("id");
    if (!claimed?.length) continue;
    const later = new Date(Date.now() + 2 ** (m.attempts + 1) * 60_000).toISOString();
    try {
      // What the phone shows: the stack and the ask. It opens the App, where the words are.
      // R7: personal identifiers are filtered out of every notification before it leaves
      const s = screenDelivery({ title: m.title ?? "", body: m.body ?? "" });
      const r = await send(m.sub, JSON.stringify({ title: s.value.title, body: s.value.body, tag: m.topic, url: m.path || "/me" }),
        { publicKey: PUBLIC, privateKey: PRIVATE, subject: SUBJECT }, gated({ purpose: "delivery", screened: s }));
      if (r.ok) {
        sent++;
        await db.from("push_outbox").update({ status: "Sent", error: null, sent_at: new Date().toISOString() }).eq("id", m.id);
        await db.from("push_subscriptions").update({ last_sent_at: new Date().toISOString(), failures: 0 }).eq("id", m.sub.id);
      } else if (r.gone) {
        dropped++; // the browser dropped the subscription: the device is turned off, and its queue goes with it
        await db.from("push_subscriptions").delete().eq("id", m.sub.id);
      } else {
        failed++;
        const retry = (r.status === 429 || r.status >= 500) && m.attempts + 1 < MAX_ATTEMPTS;
        await db.from("push_outbox").update({ status: retry ? "Queued" : "Failed", error: `The push service answered ${r.status}`, next_try_at: later }).eq("id", m.id);
        await db.from("push_subscriptions").update({ failures: (m.sub.failures ?? 0) + 1 }).eq("id", m.sub.id);
      }
    } catch (err) {
      failed++;
      await db.from("push_outbox").update({ status: m.attempts + 1 < MAX_ATTEMPTS ? "Queued" : "Failed", error: String(err).slice(0, 300), next_try_at: later }).eq("id", m.id);
    }
  }
  return Response.json({ configured: true, sent, failed, dropped });
});
