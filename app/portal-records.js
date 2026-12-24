// A district's public information requests page (0371, 0372), loaded by app/portal.js when it is opened:
//   #/d/<district>/records                     file a request; see where one stands with its number and follow code
//   #/d/<district>/records/delivery/<token>    the records a district released, opened with a code sent to the requestor's email
// No sign-in. Nobody is asked why they want a record. Every answer comes from a server function that knows only the one
// request a follow code, or a link and its code, opens.
import { sb, $, esc, day, when, toast, within, problem } from './ui.js';
import './pir-style.js';

const NONE = 'No answer from the district just now. Try again in a minute.';
const SLOW = 'The download took too long. Check your connection and try again.';
const call = async (fn, args) => { try { const { data, error } = await sb.rpc(fn, args); return error || !data ? { allowed: false, failed: true, reason: NONE } : data; } catch { return { allowed: false, failed: true, reason: NONE }; } };
const busy = async (f, go) => { const b = f.querySelector('button[type=submit], button:not([type])'); b.disabled = true; try { await go(); } finally { if (b.isConnected) b.disabled = false; } };
const says = (sel, t, bad) => { const p = $(sel); if (p) { p.className = bad ? 'notice' : ''; p.textContent = t; if (bad) p.focus?.(); } };

export async function recordsPortal({ d, shell, action, token }) {
  if (action === 'delivery') return delivery({ d, shell, token });
  const p = await call('public_request_page', { p_district: d.slug });
  if (p.failed) return shell(d, `<section class="hero"><div class="eyebrow">${esc(d.district)}</div><h1>Public information requests</h1>${problem({ told: true, kind: 'busy' })}</section>`);
  if (!p.open) return shell(d, `<section class="hero"><h1>This page isn't open</h1><p>${esc(d.district)} doesn't take requests here. Write to the district, or bring your request in.</p></section>`);
  shell(d, `<section class="hero"><div class="eyebrow">${esc(d.district)}</div><h1>Public information requests</h1><p>Ask for the district's records, or see where your request stands. You don't need an account, and you don't have to say why.</p></section>
    <section class="card pad" aria-labelledby="hask"><h2 id="hask">Ask for records</h2><form class="pirform" id="ask" novalidate>
      <label>What records are you asking for?<textarea name="request_text" rows="6" maxlength="20000" required></textarea><small>Say what the records are about, and the dates if you know them. We keep your words exactly as you write them. Don't include private details, such as a Social Security number.</small></label>
      <label>How do you want them?<select name="delivery"><option value="No preference stated">No preference</option><option>Electronic copies</option><option>Paper copies</option><option value="Inspection in person">See them in person</option></select></label>
      <label>Email (optional)<input type="email" name="email" autocomplete="email"><small>We need it to send electronic copies. We also send your request number there.</small></label>
      <label>Name (optional)<input name="name" autocomplete="name" maxlength="200"></label>
      <label>Phone (optional)<input name="phone" type="tel" autocomplete="tel" maxlength="60"></label>
      <label>Mailing address (optional)<input name="address" autocomplete="street-address" maxlength="400"></label>
      <div class="pirtrap" aria-hidden="true"><label>Leave this empty<input name="website" tabindex="-1" autocomplete="off"></label></div>
      <p id="askmsg" role="alert" tabindex="-1"></p><button type="submit" class="primary big">Send my request</button></form></section>
    <section class="card pad" aria-labelledby="hsee"><h2 id="hsee">See where your request stands</h2><form class="pirform" id="see" novalidate>
      <label>Request number<input name="no" autocomplete="off" placeholder="PIR-2026-0001" required></label><label>Follow code<input name="code" autocomplete="off" required><small>You got it when you sent the request, and by email if you gave one.</small></label>
      <div id="seemsg" role="status" tabindex="-1"></div><button type="submit" class="big">Look it up</button></form></section>
    ${p.ways ? `<section class="card pad"><h2>Other ways to ask</h2><p>${esc(p.ways)}</p></section>` : ''}`);
  $('#ask').addEventListener('submit', e => { e.preventDefault(); const f = e.target; busy(f, async () => {
    const v = Object.fromEntries(new FormData(f)), r = await call('public_request_submit', { p_district: d.slug, p_fields: v });
    if (!r.allowed) return says('#askmsg', r.reason, true);
    f.closest('section').innerHTML = `<h2 tabindex="-1" id="filed">Your request is in</h2><p>Your number is</p><p class="pircode">${esc(r.tracking_no)}</p><p>Your follow code is</p><p class="pircode">${esc(r.code)}</p>
      <p><b>Write both down.</b> They are the only way to see where your request stands here${r.emailed ? ', and we sent them to your email' : ''}. The district got it ${esc(when(r.received_at))}.</p>${p.sample ? '<p class="small">This is a sample district. Nobody will work on this request, and no email is sent.</p>' : ''}`;
    $('#filed').focus(); $('#see').no.value = r.tracking_no; $('#see').code.value = r.code; }); });
  $('#see').addEventListener('submit', e => { e.preventDefault(); const f = e.target; busy(f, async () => {
    const r = await call('public_request_status', { p_district: d.slug, p_tracking: f.no.value, p_code: f.code.value });
    if (!r.allowed) return says('#seemsg', r.reason, true);
    $('#seemsg').className = 'notice'; $('#seemsg').innerHTML = `<p><b>${esc(r.tracking_no)}</b>, received ${esc(day(r.received_at))}</p><p>${esc(r.says)}</p>${r.sent_at ? `<p>Records were sent to your email ${esc(day(r.sent_at))}. Look for a message with a private link.</p>` : ''}`; }); });
}

// ---------------------------------------------------------------- the records themselves
async function delivery({ d, shell, token }) {
  let pass = null;
  const end = r => r.failed ? shell(d, `<section class="hero"><h1>Your records</h1>${problem({ told: true, kind: 'busy' })}</section>`) : shell(d, `<section class="hero"><h1>This link can't be opened</h1><p>${esc(r.reason || NONE)}</p></section>`);
  const first = await call('public_records_open', { p_token: token });
  if (!first.allowed) return end(first);
  const code = () => {
    shell(d, `<section class="hero"><div class="eyebrow">${esc(first.district)}</div><h1>Your records are ready</h1><p>To keep them private, we send a code to ${esc(first.email_hint)}, the address the request gave.</p></section>
      <section class="card pad"><div class="pirform"><button class="primary big" id="sendcode">Email me a code</button><p id="codemsg" role="status" tabindex="-1"></p>
        <form id="prove" class="pirform" novalidate hidden><label>Code<input name="code" inputmode="numeric" autocomplete="one-time-code" maxlength="6" required></label><button type="submit" class="primary big">Open my records</button></form></div></section>`);
    $('#sendcode').addEventListener('click', async e => { e.target.disabled = true; const r = await call('public_records_send_code', { p_token: token });
      if (!r.allowed) { e.target.disabled = false; if (r.state) return end(r); if (/just sent/.test(r.reason)) $('#prove').hidden = false; return says('#codemsg', r.reason, true); }
      says('#codemsg', `We sent a code to ${r.sent_to}. It works for 10 minutes.${r.demo_code ? ` This is a sample district and sends no email: the code is ${r.demo_code}.` : ''}`); $('#prove').hidden = false; $('#prove').code.focus(); setTimeout(() => { if (e.target.isConnected) { e.target.disabled = false; e.target.textContent = 'Send another code'; } }, 60000); });
    $('#prove').addEventListener('submit', e => { e.preventDefault(); const f = e.target; busy(f, async () => { const r = await call('public_records_prove', { p_token: token, p_code: f.code.value });
      if (!r.allowed) return r.state ? end(r) : says('#codemsg', r.reason, true); pass = r.pass; await list(); }); });
  };
  const list = async () => {
    const r = await call('public_records_open', { p_token: token, p_pass: pass });
    if (!r.allowed) return end(r); if (r.state !== 'open') return code();
    const gone = f => [f.withheld ? `The district withheld this whole file: ${esc(f.withheld.label)} (${esc(f.withheld.citation)}${f.withheld.reference ? `; ${esc(f.withheld.authority)}, ${esc(f.withheld.reference)}` : ''}).` : '',
      ...(f.marks || []).map(m => `The district took out ${m.count === 1 ? '1 part' : `${m.count} parts`} on page ${esc((m.pages || []).join(', '))}: ${esc(m.label)} (${esc(m.citation)}${m.reference ? `; ${esc(m.authority)}, ${esc(m.reference)}` : ''}).`)].filter(Boolean).map(x => `<p class="small">${x}</p>`).join('');
    shell(d, `<section class="hero"><div class="eyebrow">${esc(r.district)}</div><h1>Records for ${esc(r.tracking_no)}</h1><p>This link works until ${esc(day(r.expires_at))}. Download what you want to keep. The page asks for a new code after 30 minutes.</p></section>
      ${r.files.map(f => `<section class="card pad"><h2>${esc(f.title)}</h2><p class="small">${f.pages} page${f.pages === 1 ? '' : 's'}</p>${gone(f)}${f.withheld ? '' : `<button class="primary" data-get="${esc(f.id)}" data-paper="${f.paper ? 1 : ''}" data-name="${esc(f.title)}" aria-label="Download ${esc(f.title)}">Download</button>`}</section>`).join('')}
      <p class="small">If you need these records in another form, for example to use with a screen reader, ask the district. If you have a question about what was taken out, contact the district.</p>`);
    document.querySelectorAll('[data-get]').forEach(b => b.addEventListener('click', async () => { b.disabled = true;
      try { const { bytes, name } = await fetchFile(token, pass, b.dataset.get, b.dataset.paper); const a = document.createElement('a'); a.href = URL.createObjectURL(new Blob([bytes], { type: 'application/pdf' })); a.download = name || `${b.dataset.name.replace(/\.pdf$/i, '').replace(/[^\w .()-]+/g, '_')}.pdf`; document.body.append(a); a.click(); a.remove(); setTimeout(() => URL.revokeObjectURL(a.href), 60000); }
      catch (e) { toast(e.message, 'bad'); if (e.again) return code(); } finally { b.disabled = false; } }));
  };
  return code();
}
// A demo paper is served with the app; the district's own files come through the pir-release service, which asks the database first.
async function fetchFile(token, pass, file, paper) {
  if (paper) {
    const a = await call('public_records_file', { p_token: token, p_pass: pass, p_file: file });
    if (!a.allowed) throw Object.assign(new Error(a.reason), { again: a.state === 'prove' });
    const r = await within(fetch(`/app/samples/${encodeURIComponent(a.sample)}`), 60, SLOW); if (!r.ok) throw new Error('This demo paper could not be opened.');
    return { bytes: await r.arrayBuffer(), name: a.name };
  }
  const cfg = window.K12_CONFIG || {};
  const r = await within(fetch(`${cfg.supabaseUrl}/functions/v1/pir-release/file`, { method: 'POST', headers: { 'Content-Type': 'application/json', apikey: cfg.supabaseKey || '' }, body: JSON.stringify({ token, pass, file }) }).catch(() => null), 180, SLOW);
  if (!r?.ok) { const o = await r?.json().catch(() => ({})) || {}; throw Object.assign(new Error(o.error || NONE), { again: /new code/.test(o.error || '') }); }
  return { bytes: await within(r.arrayBuffer(), 180, SLOW), name: null };
}
