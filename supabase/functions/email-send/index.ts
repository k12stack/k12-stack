// email-send: drains public.email_outbox and sends each email through Resend, in the district's branding.
// Anyone may call it (the database calls it on every new email and once a minute); it only sends what the database
// already queued and authorized, so calling it just sends sooner. Without RESEND_API_KEY it sends nothing.
import { createClient } from "jsr:@supabase/supabase-js@2";
import { kickAllowed } from "../_shared/kick.js";
import { ALERT_KINDS, inOrder, replyLine, senderFor, tagFor } from "../_shared/mail.js";
import { outboundFetch, screenDelivery } from "../_shared/outbound.js";

// Who an email comes from, by what it is (_shared/mail.js): hiring; sub job offers and confirmations; and everything else, a
// district notice, from EMAIL_NOTICE_FROM_ADDRESS once it is set (its domain must be verified with Resend first).
const FROM = {
  hiring: Deno.env.get("EMAIL_FROM_ADDRESS") ?? "careers@k12stack.org",
  subs: Deno.env.get("SUB_FROM_ADDRESS") ?? "subs@k12stack.org",
  notices: Deno.env.get("EMAIL_NOTICE_FROM_ADDRESS") ?? "",
};
const RESEND_KEY = Deno.env.get("RESEND_API_KEY") ?? "";
const BATCH = 25;
const MAX_ATTEMPTS = 4;

const db = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!, {
  auth: { persistSession: false },
});

const esc = (s: unknown) =>
  String(s ?? "").replace(/[&<>"']/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" }[c]!));
const color = (c: unknown, d: string) => (typeof c === "string" && /^#[0-9a-f]{3,8}$/i.test(c) ? c : d);
const nameSafe = (s: string) => s.replace(/["<>\r\n]/g, "").slice(0, 70);

type Brand = {
  display_name?: string; logo?: string; primary_color?: string; accent_color?: string; website?: string;
  phone?: string; address?: string; email_signature?: string; city?: string; state?: string;
};

function render(e: Record<string, string>, b: Brand, district: string) {
  const primary = color(b.primary_color, "#1f3a5f");
  const paras = String(e.body).split(/\n{2,}/).map((p) =>
    `<p style="margin:0 0 16px;font-size:17px;line-height:1.55;color:#1d1d1f">${esc(p).replace(/\n/g, "<br>")}</p>`
  ).join("");
  // most mail apps block embedded (data:) images, so only a hosted logo is shown; otherwise the district's name
  const logo = b.logo && b.logo.startsWith("https://")
    ? `<img src="${esc(b.logo)}" alt="${esc(district)}" style="max-height:56px;max-width:220px;display:block">`
    : `<div style="font-size:22px;font-weight:700;color:${primary}">${esc(district)}</div>`;
  const button = e.link
    ? `<p style="margin:24px 0 8px"><a href="${esc(e.link)}" style="display:inline-block;background:${primary};color:#ffffff;text-decoration:none;font-size:17px;font-weight:600;padding:14px 22px;border-radius:6px">${esc(e.link_label || "Open")}</a></p>
       <p style="margin:0 0 16px;font-size:13px;color:#6e6e73">Or copy this link: ${esc(e.link)}</p>`
    : "";
  const sig = b.email_signature
    ? `<p style="margin:16px 0 0;font-size:15px;line-height:1.5;color:#1d1d1f">${esc(b.email_signature).replace(/\n/g, "<br>")}</p>`
    : "";
  const foot = [b.address, [b.city, b.state].filter(Boolean).join(", "), b.phone, b.website].filter(Boolean).map(esc).join(" · ");
  const html = `<!doctype html><html><body style="margin:0;background:#f4f5f7">
<table role="presentation" width="100%" cellpadding="0" cellspacing="0" style="background:#f4f5f7;padding:24px 12px"><tr><td align="center">
<table role="presentation" width="100%" cellpadding="0" cellspacing="0" style="max-width:600px;background:#ffffff;border-radius:8px;border-top:6px solid ${primary}">
<tr><td style="padding:28px 32px 8px;font-family:Segoe UI,Helvetica,Arial,sans-serif">${logo}</td></tr>
<tr><td style="padding:16px 32px 28px;font-family:Segoe UI,Helvetica,Arial,sans-serif">${paras}${button}${sig}</td></tr>
</table>
<p style="max-width:600px;margin:16px auto 0;font-family:Segoe UI,Helvetica,Arial,sans-serif;font-size:12px;line-height:1.5;color:#6e6e73">${foot ? foot + "<br>" : ""}Sent by ${esc(district)} through K12 Stack. ${replyLine(e.reply_to)}</p>
</td></tr></table></body></html>`;
  const text = `${e.body}${e.link ? `\n\n${e.link_label || "Open"}: ${e.link}` : ""}${b.email_signature ? `\n\n${b.email_signature}` : ""}\n\n--\nSent by ${district} through K12 Stack. ${replyLine(e.reply_to)}`;
  return { html, text };
}

async function sendOne(e: Record<string, string>) {
  const [{ data: brand }, { data: dn }] = await Promise.all([
    db.from("brand_kits").select("*").eq("org_id", e.org_id).maybeSingle(),
    db.from("settings").select("value").eq("org_id", e.org_id).eq("key", "district_name").maybeSingle(),
  ]);
  const b = (brand ?? {}) as Brand;
  const district = b.display_name || (typeof dn?.value === "string" ? dn.value : "") || "K12 Stack";
  // R7: personal identifiers (SSNs, birth dates, ID numbers) are filtered out of every message before it leaves
  const s = screenDelivery({ subject: e.subject, body: e.body, link_label: e.link_label ?? "" });
  const m = { ...e, ...s.value };
  const { html, text } = render(m, b, district);
  const to = e.to_name ? `${nameSafe(e.to_name)} <${e.to_email}>` : e.to_email;
  const res = await outboundFetch("https://api.resend.com/emails", {
    method: "POST",
    headers: { Authorization: `Bearer ${RESEND_KEY}`, "Content-Type": "application/json", "Idempotency-Key": e.id },
    body: JSON.stringify({
      from: `${nameSafe(district)} <${senderFor(e.kind, FROM)}>`,
      to: [to],
      reply_to: e.reply_to || undefined,
      subject: m.subject,
      html,
      text,
      tags: [{ name: "kind", value: tagFor(e.kind) }],
    }),
  }, { purpose: "delivery", screened: s });
  const out = await res.json().catch(() => ({}));
  return { ok: res.ok, status: res.status, id: out?.id as string | undefined, error: out?.message as string | undefined };
}

const KICK_SECRET = Deno.env.get("KICK_SECRET") ?? "";

Deno.serve(async (req: Request) => {
  if (!kickAllowed(req.headers, KICK_SECRET)) return Response.json({ error: "Only the database starts a send run." }, { status: 401 });
  if (!RESEND_KEY) return Response.json({ configured: false, sent: 0 });
  // put back anything a crashed run left half-sent
  await db.from("email_outbox").update({ status: "Queued" }).eq("status", "Sending")
    .lt("next_try_at", new Date(Date.now() - 10 * 60_000).toISOString());
  // emergency alerts first, then the oldest
  const due = () => db.from("email_outbox").select("*").eq("status", "Queued").lte("next_try_at", new Date().toISOString()).order("created_at").limit(BATCH);
  const { data: alerts, error: alertError } = await due().in("kind", ALERT_KINDS);
  if (alertError) return Response.json({ error: alertError.message }, { status: 500 });
  const { data: others, error } = (alerts?.length ?? 0) < BATCH
    ? await due().not("kind", "in", `(${ALERT_KINDS.map((k) => `"${k}"`).join(",")})`) : { data: [], error: null };
  const rows = inOrder(alerts, others, BATCH);
  if (error) return Response.json({ error: error.message }, { status: 500 });
  let sent = 0, failed = 0;
  for (const e of rows) {
    // claim it; another run may have taken it first
    const { data: claimed } = await db.from("email_outbox")
      .update({ status: "Sending", attempts: e.attempts + 1, next_try_at: new Date().toISOString() })
      .eq("id", e.id).eq("status", "Queued").select("id");
    if (!claimed?.length) continue;
    try {
      const r = await sendOne(e);
      if (r.ok) {
        sent++;
        await db.from("email_outbox").update({ status: "Sent", provider_id: r.id, error: null, sent_at: new Date().toISOString() }).eq("id", e.id);
      } else {
        const retry = (r.status === 429 || r.status >= 500) && e.attempts + 1 < MAX_ATTEMPTS;
        failed++;
        await db.from("email_outbox").update({
          status: retry ? "Queued" : "Failed",
          error: `${r.status}: ${r.error ?? "not sent"}`.slice(0, 500),
          next_try_at: new Date(Date.now() + 2 ** (e.attempts + 1) * 60_000).toISOString(),
        }).eq("id", e.id);
      }
    } catch (err) {
      failed++;
      await db.from("email_outbox").update({
        status: e.attempts + 1 < MAX_ATTEMPTS ? "Queued" : "Failed",
        error: String(err).slice(0, 500),
        next_try_at: new Date(Date.now() + 2 ** (e.attempts + 1) * 60_000).toISOString(),
      }).eq("id", e.id);
    }
    await new Promise((r) => setTimeout(r, 550)); // stay under Resend's 2 requests a second
  }
  return Response.json({ configured: true, sent, failed });
});
