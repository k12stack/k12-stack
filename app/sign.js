// The signing page (#/sign/<link>) and the Verify page (#/verify/<district>). No account is needed for either.
// Everything a signer may do is decided by the database from the link (public_signature_*, migration 0204); this page
// only shows it. The PDF comes from the signatures function, which asks the database what the link may open.
import { zone } from './today.js';
import { sb, esc, rpc, toast, openDialog, closeDialog, day, problem, within, trouble } from './ui.js';
import { openPdf, renderPages, place, adopt, fieldLabel, sha256 } from './sigkit.js';
import { providerButtons, wireProviders } from './signin.js';

const cfg = window.K12_CONFIG || {};
const fileUrl = token => `${cfg.supabaseUrl}/functions/v1/signatures?do=file&t=${encodeURIComponent(token)}`;
const stamp = d => d ? new Date(d).toLocaleString('en-US', { timeZone: zone.tz, month: 'short', day: 'numeric', year: 'numeric', hour: 'numeric', minute: '2-digit' }) : '';

async function fetchPdf(token, v) {
  const slow = 'The document took too long to open. Try again in a moment.';
  if (v.file?.sample) { const r = await within(fetch(`/app/samples/${v.file.sample}`), 60, slow); if (!r.ok) throw new Error('The demo paper could not be loaded.'); return r.arrayBuffer(); }
  // a staff signer's link opens only for them, so the request carries their sign-in when there is one
  const { data } = await sb.auth.getSession(), access = data?.session?.access_token;
  const r = await within(fetch(fileUrl(token), { headers: { apikey: cfg.supabaseKey || '', ...(access ? { Authorization: `Bearer ${access}` } : {}) } }).catch(e => { throw trouble(e); }), 120, slow);
  if (r.status >= 500) throw trouble({ code: 'none', message: '' }, r.status);
  if (!r.ok) { let m = 'We couldn\'t open the document. Ask the person who sent it for a new link.'; try { m = (await r.json()).error || m; } catch { /* not json */ } throw new Error(m); }
  return within(r.arrayBuffer(), 120, slow);
}

function download(buf, name) {
  const a = document.createElement('a'); a.href = URL.createObjectURL(new Blob([buf], { type: 'application/pdf' })); a.download = name || 'document.pdf';
  document.body.appendChild(a); a.click(); setTimeout(() => { URL.revokeObjectURL(a.href); a.remove(); }, 1000);
}

/** #/sign/<link> and #/verify/<district> need no account. #/signatures?e=<envelope> (the link in a sender's email) opens
 *  Signatures in the first stack this person has, so a district owner acts as their Director hat, not the System Architect. */
export async function route(ui) {
  const h = location.hash, at = p => decodeURIComponent(h.slice(p.length));
  if (h.startsWith('#/sign/')) return signRoute(at('#/sign/'), ui);
  if (h.startsWith('#/verify/')) return verifyRoute(at('#/verify/'), ui);
  let apps = []; try { apps = (await rpc('whoami')).apps || []; } catch { /* signed out: the launcher asks */ }
  location.hash = `#/${apps.find(a => a !== 'core') || 'core'}/signatures${h.slice('#/signatures'.length)}`;
}

export async function signRoute(token, { logo, themeBtn }) {
  document.body.className = 'public';
  const app = document.getElementById('app');
  const shell = inner => `<div class="signwrap"><header class="acchead"><span class="logo">${logo()}</span>${themeBtn}</header>${inner}
    <p class="small muted acfoot">This page came from a signing request sent to you. It never asks for a password. If you didn't expect it, don't sign, and contact the district.</p></div>`;
  let v;
  try { const { data, error } = await sb.rpc('public_signature_open', { p_token: token }); if (error) throw trouble(error); v = data; }
  catch (e) { app.innerHTML = shell(`<h1>${['said', 'denied'].includes(e.kind) ? "This link doesn't work" : 'Signature request'}</h1>${problem(e, '')}`); return; }
  const top = `<div class="eyebrow">${esc(v.district || 'Signature request')}</div><h1>${esc(v.title || 'Signature request')}</h1>`;
  if (!v.allowed) { app.innerHTML = shell(`${top}<div class="notice">${esc(v.reason)}</div>`); return; }
  const again = () => signRoute(token, { logo, themeBtn });

  // ---- prove who you are
  if (v.state === 'prove') {
    const how = { 'Access code': `<p>${esc(v.from)} gave you an access code for this document. Enter it to continue.</p>`,
      'Email code': `<p>We'll email a 6-digit code to <b>${esc(v.email_hint)}</b> to confirm it's you.</p><p><button class="ghost" id="sendcode">Email me a code</button></p>`,
      'Sign-in': `<p>This document is for <b>${esc(v.name)}</b> on the district's staff. Sign in with your district account, then open this link again.</p>` }[v.needs];
    app.innerHTML = shell(`${top}<p class="lead">Hello ${esc(v.name)}. ${esc(v.from)} asks you to sign this document.</p>${how}
      ${v.needs !== 'Sign-in' ? `<form id="prove" class="proveform"><label>Code<input name="code" inputmode="${v.needs === 'Email code' ? 'numeric' : 'text'}" autocomplete="one-time-code" required></label><button class="primary">Continue</button></form>`
        : `<div class="providers" id="providers"></div>`}`);
    const box = document.getElementById('providers');
    if (box) { box.innerHTML = await providerButtons(); wireProviders(box, () => { try { sessionStorage.setItem('k12.after', location.hash); } catch { /* private mode */ } }); }
    document.getElementById('sendcode')?.addEventListener('click', async e => {
      e.target.disabled = true;
      try { const r = await rpc('public_signature_send_code', { p_token: token }); toast(`Code sent to ${r.sent_to}.`, 'ok'); } catch (x) { toast(x.message, 'bad'); }
      setTimeout(() => (e.target.disabled = false), 60000);
    });
    document.getElementById('prove')?.addEventListener('submit', async e => {
      e.preventDefault();
      try { await rpc('public_signature_prove', { p_token: token, p_code: new FormData(e.target).get('code') }); again(); } catch (x) { toast(x.message, 'bad'); }
    });
    return;
  }

  const dl = `<button class="ghost" id="dl">Download ${v.sealed ? 'the signed copy' : 'the document'}</button>`;
  const intro = `${top}<p class="lead">From ${esc(v.from)}${v.me?.title ? ` · you sign as ${esc(v.me.title)}` : ''}</p>${v.message ? `<blockquote class="sigmsg">${esc(v.message)}</blockquote>` : ''}`;
  const finish = msg => `${intro}<div class="okbox">${msg}</div><p>${dl}</p>${v.sealed ? `<p class="small muted">Anyone can check this copy is unchanged at <a href="${esc(v.verify_url)}">${esc(v.verify_url.replace(/^https:\/\//, ''))}</a>.</p>` : ''}<div id="doc" class="sigdoc"></div>`;
  if (v.state === 'completed') app.innerHTML = shell(finish(v.sealed ? 'Everyone has signed. The signed copy with its certificate of completion is ready.' : 'Everyone has signed. The signed copy is being prepared; download it here in a few minutes.'));
  else if (v.state === 'signed') app.innerHTML = shell(finish('You signed. We\'ll email you when everyone has.'));
  else if (v.state === 'copy') app.innerHTML = shell(finish('You will receive the signed copy when everyone has signed.'));
  else if (v.state === 'waiting') app.innerHTML = shell(finish('Someone signs before you. We\'ll email you when it\'s your turn.'));
  if (v.state !== 'sign') { bindDownload(token, v); if (v.state !== 'copy') showDoc(token, v, false); return; }

  // ---- consent, then sign
  if (!v.me.consented) {
    app.innerHTML = shell(`${intro}<section class="card sigconsent"><h2>Before you sign</h2><p>${esc(v.consent_text)}</p>
      <label class="check"><input type="checkbox" id="agree"> I agree to use electronic records and signatures.</label>
      <p class="actionsrow"><button class="primary" id="go" disabled>Continue</button> ${dl} <button class="linkbtn" id="decline">Decline to sign</button></p></section>`);
    const agree = document.getElementById('agree'), go = document.getElementById('go');
    agree.addEventListener('change', () => (go.disabled = !agree.checked));
    go.addEventListener('click', async () => { try { await rpc('public_signature_consent', { p_token: token }); again(); } catch (x) { toast(x.message, 'bad'); } });
    bindDownload(token, v); bindDecline(token, again);
    return;
  }
  const mine = (v.fields || []).filter(f => f.mine);
  app.innerHTML = shell(`${intro}<div class="sigbar"><span id="progress" class="small"></span><span class="grow"></span>${dl}
      <button class="linkbtn" id="decline">Decline</button><button class="primary" id="finish" disabled>Finish</button></div>
    <p class="small muted">Click each highlighted box. Your signature goes where it is asked for; the date fills itself in. To change your signature or initials before you finish, click them again.</p>
    <div id="doc" class="sigdoc"></div>`);
  bindDownload(token, v); bindDecline(token, again);
  const state = { signature: null, initials: null, method: null, typed: null, values: {} };
  const pages = await showDoc(token, v, true);
  if (!pages || !document.getElementById('finish')) return;   // nothing to show, or the page moved on meanwhile
  const els = {};
  for (const f of mine) {
    const p = pages[f.page - 1]; if (!p) continue;
    const el = document.createElement(f.kind === 'Text' ? 'label' : 'button');
    el.className = `sigfield mine k-${f.kind.replace(/\s/g, '').toLowerCase()}${f.required ? ' req' : ''}`; place(el, f);
    if (f.kind === 'Text') el.innerHTML = `<input aria-label="${esc(fieldLabel(f))}" placeholder="${esc(fieldLabel(f))}${f.required ? ' *' : ''}" maxlength="500">`;
    else if (f.kind === 'Checkbox') { el.type = 'button'; el.setAttribute('role', 'checkbox'); el.setAttribute('aria-checked', 'false'); el.setAttribute('aria-label', fieldLabel(f)); }
    else if (f.kind === 'Date signed') { el.type = 'button'; el.disabled = true; el.textContent = new Date().toLocaleDateString('en-US', { month: '2-digit', day: '2-digit', year: 'numeric' }); }
    else if (f.kind === 'Name') { el.type = 'button'; el.disabled = true; el.textContent = v.me.name; }
    else { el.type = 'button'; el.textContent = `${f.kind === 'Initials' ? 'Initial' : 'Sign'} here`; }
    p.layer.appendChild(el); els[f.id] = el;
    if (f.kind === 'Text') el.querySelector('input').addEventListener('input', e => { state.values[f.id] = e.target.value; progress(); });
    if (f.kind === 'Checkbox') el.addEventListener('click', () => { const on = el.getAttribute('aria-checked') !== 'true'; el.setAttribute('aria-checked', String(on)); el.textContent = on ? '✓' : ''; state.values[f.id] = on ? 'true' : ''; progress(); });
    if (f.kind === 'Signature' || f.kind === 'Initials') el.addEventListener('click', async () => {
      const key = f.kind === 'Signature' ? 'signature' : 'initials';
      // One press fills every box of its kind, so a press on a filled one is a change of mind: ask again, and keep the old one if they close it
      const got = await adopt({ name: (key === 'signature' && state.typed) || v.me.name, initials: key === 'initials', again: !!state[key] });
      if (!got) return;
      state[key] = got.png; if (got.method && key === 'signature') { state.method = got.method; state.typed = got.text; }
      if (got.method && key === 'initials' && !state.method) state.method = got.method;
      for (const g of mine.filter(x => x.kind === f.kind)) { const b = els[g.id]; b.innerHTML = `<img alt="Your ${key}. Press to change it." src="${got.png}">`; b.classList.add('done'); }
      progress();
    });
  }
  const remaining = () => mine.filter(f => (f.kind === 'Signature' && !state.signature) || (f.kind === 'Initials' && !state.initials)
    || (f.required && (f.kind === 'Text' || f.kind === 'Checkbox') && !String(state.values[f.id] || '').trim()));
  function progress() {
    const left = remaining(), pr = document.getElementById('progress'), fin = document.getElementById('finish');
    if (!pr || !fin) return;   // the page moved on while the document was opening
    pr.textContent = left.length ? `${left.length} to go` : 'All set. Choose Finish to sign.';
    fin.disabled = !!left.length;
  }
  progress();
  document.querySelector('.sigfield.mine:not([disabled])')?.scrollIntoView({ block: 'center', behavior: 'smooth' });
  document.getElementById('finish').addEventListener('click', async e => {
    e.target.disabled = true;
    try {
      const r = await rpc('public_signature_submit', { p_token: token, p_values: { signature_png: state.signature, initials_png: state.initials, method: state.method || 'drawn', typed_name: state.typed, fields: state.values } });
      toast(r.completed ? 'Signed. Everyone has signed.' : 'Signed. Thank you.', 'ok'); again();
    } catch (x) { toast(x.message, 'bad'); e.target.disabled = false; }
  });
}

async function showDoc(token, v, editable) {
  const host = document.getElementById('doc'); if (!host) return null;
  host.innerHTML = '<p class="loading">Opening the document…</p>';
  try {
    const doc = await openPdf(await fetchPdf(token, v));
    const pages = await renderPages(doc, host);
    for (const f of (v.fields || []).filter(x => !x.mine || !editable)) {
      const p = pages[f.page - 1]; if (!p || (!f.image && !f.value)) continue;
      const el = document.createElement('div'); el.className = 'sigfield locked'; place(el, f);
      el.innerHTML = f.image ? `<img alt="Signed" src="${f.image}">` : esc(f.kind === 'Checkbox' ? '✓' : f.kind === 'Signature' ? '' : f.value);
      p.layer.appendChild(el);
    }
    return pages;
  } catch (e) { host.innerHTML = problem(e); return null; }
}

function bindDownload(token, v) {
  document.getElementById('dl')?.addEventListener('click', async () => {
    try { download(await fetchPdf(token, v), (v.file?.name || 'document.pdf').replace(/\.pdf$/i, '') + (v.sealed ? ' (signed).pdf' : '.pdf')); } catch (e) { toast(e.message, 'bad'); }
  });
}

function bindDecline(token, again) {
  document.getElementById('decline')?.addEventListener('click', () => openDialog('Decline to sign', `<p>The sender is told, with your reason, and the document stops here. You can't sign it after declining.</p>
    <form id="declineform" class="grid2"><label class="full">Why are you declining?<textarea name="reason" rows="3" required minlength="3"></textarea></label>
    <div class="full formactions"><button type="button" class="ghost" id="dlgcancel">Keep it</button><button class="danger">Decline</button></div></form>`, d => {
    d.querySelector('#dlgcancel').addEventListener('click', closeDialog);
    d.querySelector('#declineform').addEventListener('submit', async e => {
      e.preventDefault();
      try { await rpc('public_signature_decline', { p_token: token, p_reason: new FormData(e.target).get('reason') }); closeDialog(); toast('Declined. The sender has been told.', 'ok'); again(); }
      catch (x) { toast(x.message, 'bad'); }
    });
  }));
}

// ---------------------------------------------------------------- Verify
export async function verifyRoute(slug, { logo, themeBtn }) {
  document.body.className = 'public';
  const app = document.getElementById('app');
  app.innerHTML = `<div class="signwrap"><header class="acchead"><span class="logo">${logo()}</span>${themeBtn}</header>
    <div class="eyebrow">Verify a signed document</div><h1>Is this the file the district sealed?</h1>
    <p class="lead">Choose a PDF. Your browser works out the file's fingerprint, a long code only that exact file gives, and asks the district if it sealed a file with the same one. <b>The file never leaves your device.</b></p>
    <label class="sigdrop" id="drop"><input type="file" data-local accept="application/pdf,.pdf" id="pick"><span>Drop a PDF here, or choose one</span></label>
    <div id="out" aria-live="polite"></div>
    <p class="small muted acfoot">A match means the file is exactly the one sealed when everyone signed: nothing in it has changed. Electronic signatures: Tex. Bus. &amp; Com. Code ch. 322. Not legal advice.</p></div>`;
  const out = document.getElementById('out');
  const check = async file => {
    if (!file) return;
    out.innerHTML = '<p class="loading">Checking…</p>';
    const hash = await sha256(await file.arrayBuffer());
    let r; try { r = await rpc('public_signature_verify', { p_district: slug, p_sha256: hash }); } catch (e) { out.innerHTML = problem(e); return; }
    const fp = `<p class="small muted">Fingerprint <code>${esc(hash)}</code></p>`;
    if (r.found && r.match === 'sealed') out.innerHTML = `<div class="okbox"><b>Match.</b> This is the signed copy of “${esc(r.title)}” that ${esc(r.district)} sealed on ${esc(day(r.sealed_at))}.</div>
      <ul class="plain">${(r.signers || []).map(s => `<li>${esc(s.name)} signed ${esc(stamp(s.signed_at))}</li>`).join('')}</ul>
      <p class="small">${r.chain_ok ? 'Its signing history checks out.' : '<b>Warning:</b> its signing history didn\'t check out. Contact the district.'}</p>
      ${r.digital_seal ? `<p class="small">It carries the district's digital seal (${esc(r.seal_subject)}, certificate <code>${esc(r.seal_fingerprint)}</code>). Your PDF reader checks it too.</p>` : ''}${fp}`;
    else if (r.found) out.innerHTML = `<div class="notice">${esc(r.says)} (“${esc(r.title)}”, ${esc(String(r.status).toLowerCase())})</div>${fp}`;
    else out.innerHTML = `<div class="notice bad"><b>No match.</b> ${esc(r.reason)}</div>${fp}`;
  };
  document.getElementById('pick').addEventListener('change', e => check(e.target.files[0]));
  const drop = document.getElementById('drop');
  ['dragover', 'dragenter'].forEach(t => drop.addEventListener(t, e => { e.preventDefault(); drop.classList.add('over'); }));
  ['dragleave', 'drop'].forEach(t => drop.addEventListener(t, () => drop.classList.remove('over')));
  drop.addEventListener('drop', e => { e.preventDefault(); check(e.dataTransfer.files[0]); });
}
