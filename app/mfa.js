// The second sign-in step in the web app (migration 0288, docs/design/backups-and-mfa.md). Loaded only when it is needed:
// when check_sign_in() asks for it, on #/me/security, and by screens that ask for a fresh code.
// The server decides everything. The session's token says aal1 or aal2 and is signed by Supabase Auth; a session that
// owes the step is nobody on the server. These screens only follow check_sign_in() and the server's refusals.
// Supabase Auth's own MFA API does the factor work (https://supabase.com/docs/guides/auth/auth-mfa).
import { zone } from './today.js';
import { sb, $, esc, rpc, toast, openDialog, closeDialog, day, when, trouble, problem as whatWentWrong } from './ui.js';

const GROUPS = { admin: 'Administrators', finance: 'Finance', hr: 'Human Resources', student_records: 'Student Records',
  technology: 'Information Technology', all: 'Everyone on staff' };
const longDate = d => new Date(d).toLocaleDateString('en-US', { timeZone: 'America/Chicago', month: 'long', day: 'numeric', year: 'numeric' });
const later = { get: k => { try { return sessionStorage.getItem(k); } catch { return null; } },
                set: (k, v) => { try { sessionStorage.setItem(k, v); } catch { /* ignore */ } } };

// ---------------------------------------------------------------- talking to Supabase Auth
/** The person's authenticator apps: all (finished or not) and ready (verified TOTP factors). */
export async function factors() {
  if (!sb?.auth?.mfa) return { all: [], ready: [] };
  const { data, error } = await sb.auth.mfa.listFactors();
  if (error) throw trouble(error);
  const all = (data?.all || []).filter(f => f.factor_type === 'totp');
  return { all, ready: all.filter(f => f.status === 'verified') };
}
const plain = e => /invalid|expired|code/i.test(e?.message || '')
  ? 'That code did not work. Codes change every 30 seconds. Try the newest one.' : (e?.message || 'Something went wrong. Try again.');

/** Check one code against one factor (challenge, then verify), then tell the server. The token is aal2 after this. */
export async function verifyCode(factorId, code) {
  const c = await sb.auth.mfa.challenge({ factorId });
  if (c.error) throw new Error(plain(c.error));
  const v = await sb.auth.mfa.verify({ factorId, challengeId: c.data.id, code: String(code || '').replace(/\D/g, '') });
  if (v.error) throw new Error(plain(v.error));
  try { await rpc('mfa_verified'); } catch { /* check_sign_in records it too, at the next session check */ }
}

// ---------------------------------------------------------------- small pieces of screen
const codeBox = `<label>Code<input name="code" inputmode="numeric" autocomplete="one-time-code" pattern="[0-9 ]{6,7}" maxlength="7"
  required placeholder="123456" aria-describedby="mfahelp"></label>`;
const choose = list => list.length < 2 ? '' : `<fieldset class="mfapick"><legend>Which app?</legend>${list.map((f, i) =>
  `<label><input type="radio" name="factor" value="${esc(f.id)}" ${i ? '' : 'checked'}> ${esc(f.friendly_name || 'Authenticator app')}
   <small class="muted">added ${esc(day(f.created_at))}</small></label>`).join('')}</fieldset>`;
const STYLE = `<style>
  .mfa form { display: grid; gap: 12px; max-width: 420px; }
  .mfa label { display: grid; gap: 6px; font-weight: 600; }
  .mfa input[name=code] { font-size: 22px; letter-spacing: .3em; max-width: 220px; padding: 10px 12px; font-variant-numeric: tabular-nums; }
  .mfa input[type=text] { font-size: 16px; padding: 10px 12px; }
  .mfa .mfapick { border: 0; padding: 0; margin: 0; display: grid; gap: 6px; }
  .mfa .mfapick label { display: flex; gap: 8px; align-items: center; font-weight: 500; }
  .mfa .mfaerr { color: var(--danger); margin: 0; min-height: 1.2em; }
  .mfa .mfaqr { display: flex; gap: 20px; align-items: flex-start; flex-wrap: wrap; margin: 12px 0; }
  .mfa .mfaqr img { width: 200px; height: 200px; background: white; padding: 8px; border-radius: 8px; border: 1px solid var(--line); }
  .mfa .mfasecret { font-size: 16px; letter-spacing: .08em; word-break: break-all; }
  .mfa ol { padding-left: 20px; line-height: 1.6; } .mfa .acts { display: flex; gap: 8px; flex-wrap: wrap; }
  .mfa .card { margin-top: 20px; } .mfa table.tbl { width: 100%; }
</style>`;
const formErr = (form, msg) => { const p = form.querySelector('.mfaerr'); if (p) p.textContent = msg || ''; };
const busy = (form, on) => form.querySelectorAll('button').forEach(b => { b.disabled = on; });

// ---------------------------------------------------------------- a code, on screen or in a dialog
/** A code form for the given factors. onOk runs after the code checks out. */
function codeForm(id, list) {
  return `<form id="${id}" novalidate>${choose(list)}${codeBox}
    <p id="mfahelp" class="small muted">Open your authenticator app and enter the 6-digit code it shows for K12 Stack.</p>
    <p class="mfaerr" role="alert"></p>
    <div class="acts"><button class="primary" type="submit">Check code</button></div></form>`;
}
function wireCode(form, list, onOk) {
  form.querySelector('input[name=code]')?.focus();
  form.addEventListener('submit', async e => {
    e.preventDefault();
    const code = form.querySelector('input[name=code]').value;
    if (!/^\d{6}$/.test(code.replace(/\s/g, ''))) return formErr(form, 'Enter the 6 numbers your app shows.');
    const factorId = form.querySelector('input[name=factor]:checked')?.value || list[0].id;
    busy(form, true); formErr(form, '');
    try { await verifyCode(factorId, code); await onOk(); }
    catch (err) { formErr(form, err.message); form.querySelector('input[name=code]').select(); }
    finally { busy(form, false); }
  });
}

/** Ask for a fresh code in a small dialog. Resolves true once a code checked out. A form dialog that was open stays as
 *  it was (with what the person typed) and comes back after the code. */
export function askCode(why = 'For this step, enter a new code from your authenticator app.') {
  return new Promise(async resolve => {
    let list = [];
    try { list = (await factors()).ready; } catch { /* none */ }
    if (!list.length) { toast('Set up an authenticator app first. Open Sign-in security from your account.', 'bad'); return resolve(false); }
    const d = $('#dlg'), wasOpen = d.open, kept = wasOpen ? [...d.childNodes] : [];
    kept.forEach(n => n.remove());
    let done = false;
    const onClose = () => finish(false);
    const finish = ok => {
      if (done) return; done = true; d.removeEventListener('close', onClose);
      if (ok && wasOpen) { d.replaceChildren(...kept); if (!d.open) d.showModal(); } else if (d.open) d.close();
      resolve(ok);
    };
    openDialog('Enter a code again', `<div class="mfa">${STYLE}<p>${esc(why)}</p>${codeForm('mfastep', list)}</div>`, dd => {
      wireCode(dd.querySelector('#mfastep'), list, () => finish(true));
    });
    d.addEventListener('close', onClose);
  });
}

// The refusal that means "the code is too old for this action" (0288 _mfa_fresh).
const NEEDS_CODE = /Enter a code from your authenticator app again/i;
const reasonOf = e => e?.detail?.reason || e?.message || String(e || '');
export const needsCode = e => NEEDS_CODE.test(reasonOf(e));
const check = r => { if (r && r.allowed === false) throw new Error(r.reason || 'Not allowed'); return r; };

/** Run a server call. If the server answers that it needs a fresh code, ask for one, then run the call once more.
 *  ask is askCode; app/tests/mfa.test.mjs passes its own. */
export async function withCode(call, ask = askCode) {
  try { return check(await call()); }
  catch (e) {
    if (!needsCode(e)) throw e;
    if (!(await ask())) throw new Error('No code was entered, so nothing changed.');
    return check(await call());
  }
}
/** withCode, then say what happened and redraw; a refusal shows the server's reason. */
export async function actWithCode(call, ok, redraw) {
  try {
    const r = await withCode(call);
    closeDialog(); toast(typeof ok === 'function' ? ok(r) : (ok || 'Saved'), 'ok');
    if (redraw) await redraw();
    return r;
  } catch (e) { toast(reasonOf(e), 'bad'); return null; }
}

// ---------------------------------------------------------------- setting up an authenticator app
/** Draw the set-up steps in box. done(factor) runs once the first code checks out. cancel() if they stop. */
async function enrollInto(box, { spare = false, done, cancel }) {
  const name0 = spare ? 'Spare' : 'My phone';
  box.innerHTML = `<form id="mfaname">
      <label>Name this app<input type="text" name="name" value="${esc(name0)}" maxlength="40" required autocomplete="off"></label>
      <p class="small muted">So you can tell your apps apart later, for example "iPhone" or "Office tablet".</p>
      <p class="mfaerr" role="alert"></p>
      <div class="acts"><button class="primary" type="submit">Next</button>${cancel ? '<button class="ghost" type="button" data-cancel>Cancel</button>' : ''}</div></form>`;
  box.querySelector('[data-cancel]')?.addEventListener('click', () => cancel());
  const form = box.querySelector('#mfaname');
  form.addEventListener('submit', async e => {
    e.preventDefault();
    const name = form.querySelector('input[name=name]').value.trim() || name0;
    busy(form, true); formErr(form, '');
    try {
      // An app that was started and never finished would block a new one with the same name: remove it first.
      const { all } = await factors();
      for (const f of all.filter(x => x.status !== 'verified')) await sb.auth.mfa.unenroll({ factorId: f.id });
      let r = await sb.auth.mfa.enroll({ factorType: 'totp', friendlyName: name });
      if (r.error && /friendly name|already exists/i.test(r.error.message)) {
        r = await sb.auth.mfa.enroll({ factorType: 'totp', friendlyName: `${name} (${new Date().toLocaleString('en-US', { timeZone: zone.tz, month: 'short', day: 'numeric', hour: 'numeric', minute: '2-digit' })})` });
      }
      // Supabase asks for a code from an app already set up before it adds another one
      if (r.error && /aal2|assurance|level/i.test(r.error.message) && await askCode('Enter a code from the app you already have, then add the new one.')) {
        r = await sb.auth.mfa.enroll({ factorType: 'totp', friendlyName: name });
      }
      if (r.error) throw new Error("We couldn't add that app just now. Try again in a moment.");
      showQr(box, r.data, { done, cancel });
    } catch (err) { formErr(form, err.message); busy(form, false); }
  });
}
// Supabase gives the QR code as an SVG (data:image/svg+xml;utf-8,<svg...>). Shown as an image, never as markup, on white
// in either theme so a phone can read it.
const qrSrc = q => { const svg = String(q || '').replace(/^data:image\/svg\+xml;(utf-8|charset=utf-8),/, '');
  return svg.startsWith('<svg') ? 'data:image/svg+xml;charset=utf-8,' + encodeURIComponent(svg) : String(q || ''); };
function showQr(box, f, { done, cancel }) {
  const t = f.totp || {};
  box.innerHTML = `<ol>
      <li>Open an authenticator app on your phone. Apple Passwords, Google Authenticator, Microsoft Authenticator and 1Password all work.</li>
      <li>Add an account in the app and scan this code.</li>
      <li>Enter the 6-digit code the app shows.</li></ol>
    <div class="mfaqr" id="mfaqr"><img src="${esc(qrSrc(t.qr_code))}" alt="Code to scan with your authenticator app">
      <div><p>Can't scan it? Type this key into the app instead:</p><p><code class="mfasecret">${esc(t.secret || '')}</code>
        <button class="ghost sm" type="button" data-copy>Copy</button></p>
        ${t.uri ? `<p class="small"><a href="${esc(t.uri)}">On this phone? Add it to an app here.</a></p>` : ''}</div></div>
    <form id="mfaenroll" novalidate>${codeBox}
      <p id="mfahelp" class="small muted">The code changes every 30 seconds. Use the newest one.</p>
      <p class="mfaerr" role="alert"></p>
      <div class="acts"><button class="primary" type="submit">Turn it on</button><button class="ghost" type="button" data-stop>Cancel</button></div></form>`;
  box.querySelector('[data-copy]').addEventListener('click', async () => {
    try { await navigator.clipboard.writeText(t.secret || ''); toast('Copied.', 'ok'); } catch { toast(t.secret || ''); } });
  box.querySelector('[data-stop]').addEventListener('click', async () => {
    try { await sb.auth.mfa.unenroll({ factorId: f.id }); } catch { /* removed at the next try */ }
    if (cancel) cancel(); else enrollInto(box, { done, cancel });
  });
  wireCode(box.querySelector('#mfaenroll'), [f], () => done(f));
}

// ---------------------------------------------------------------- the sign-in step (check_sign_in)
const page = ({ logo, themeBtn }, inner) => `<div class="launch-wrap mfa">${STYLE}
  <header class="lnav"><a class="logo" href="#/">${typeof logo === 'function' ? logo() : ''}</a>${themeBtn || ''}
    <span class="lnav-r"><button class="linkbtn" id="mfaout">Sign out</button></span></header>${inner}</div>`;
const lostHelp = `<p class="small">Lost your phone? Use your spare app if you added one. If not, ask your IT department for a reset.
  Two administrators must approve it, and they check who you are first.</p>`;

/** check_sign_in() answered with mfa. True when a screen now stands in for the app (verify or enroll); false to carry on
 *  (soon: a notice is shown). Never signs out: the person may sign out themselves. */
export async function gate(c, ctx) {
  if (c.mfa === 'soon') { soonNotice(c); return false; }
  if (c.mfa !== 'verify' && c.mfa !== 'enroll') return false;
  document.body.className = 'launch';
  let list = [];
  try { list = (await factors()).ready; } catch { /* none */ }
  const wire = () => $('#mfaout')?.addEventListener('click', () => ctx.signOut());
  if (list.length) {   // verify (also when the server says enroll but an app is already set up: a code finishes it)
    $('#app').innerHTML = page(ctx, `<section class="hero start"><div class="eyebrow">Second sign-in step</div><h1>Enter your code</h1>
      <p>${esc(c.mfa === 'verify' ? c.reason : 'Enter the code from your authenticator app.')}</p>
      <div class="signin-box">${codeForm('mfacode', list)}</div>${lostHelp}</section>`);
    wire();
    wireCode($('#mfacode'), list, () => ctx.boot());
    return true;
  }
  $('#app').innerHTML = page(ctx, `<section class="hero start"><div class="eyebrow">Second sign-in step</div><h1>Set up an authenticator app</h1>
    <p>${esc(c.reason || 'Your role needs a second sign-in step. Set up an authenticator app to continue.')}</p>
    <p class="small">After your password or Google sign-in, you'll enter a 6-digit code from an app on your phone. Someone who steals your sign-in still can't get in without your phone.</p>
    <div class="signin-box" id="mfabox"></div></section>`);
  wire();
  await enrollInto($('#mfabox'), { done: () => offerSpare($('#mfabox'), () => ctx.boot()) });
  return true;
}
/** Right after the first app: ask for a spare on another device (they may skip). */
function offerSpare(box, next, retitle = true) {
  const h1 = retitle && $('.hero h1'); if (h1) h1.textContent = 'Your second sign-in step is on';
  box.innerHTML = `<div id="mfaspare"><p><b>Add a spare in case you lose your phone.</b></p>
    <p>Set up a second app on another device, like a tablet or a work phone, or in a password manager. There are no recovery codes, so a spare is the quickest way back in.</p>
    <div class="acts"><button class="primary" type="button" data-spare>Add a spare</button><button class="ghost" type="button" data-skip>Skip for now</button></div></div>`;
  box.querySelector('[data-skip]').addEventListener('click', () => next());
  box.querySelector('[data-spare]').addEventListener('click', () =>
    enrollInto(box, { spare: true, done: () => { toast('Your spare is ready.', 'ok'); next(); }, cancel: () => next() }));
}

/** mfa 'soon': keep working, and a notice with the date and Set up now. Dismissed until the tab closes. */
export function soonNotice(c) {
  if (later.get('k12.mfa.soon') || document.getElementById('mfasoon')) return;
  const el = document.createElement('div');
  el.id = 'mfasoon'; el.setAttribute('role', 'status');
  el.style.cssText = 'position:fixed;left:16px;right:16px;bottom:16px;z-index:40;max-width:760px;margin:0 auto;display:flex;gap:12px;align-items:center;flex-wrap:wrap;'
    + 'background:var(--surface);color:var(--ink);border:1px solid var(--line-strong);border-left:4px solid var(--warning);border-radius:8px;padding:12px 16px;box-shadow:0 6px 24px rgba(0,0,0,.15)';
  el.innerHTML = `<span style="flex:1 1 320px">Set up a second sign-in step before <b>${esc(c.enroll_by ? longDate(c.enroll_by) : 'the date your district set')}</b>. Your role needs it.</span>
    <button class="primary sm" type="button" data-setup>Set up now</button><button class="ghost sm" type="button" data-later>Later</button>`;
  el.querySelector('[data-setup]').addEventListener('click', () => { el.remove(); location.hash = '#/me/security'; });
  el.querySelector('[data-later]').addEventListener('click', () => { later.set('k12.mfa.soon', '1'); el.remove(); });
  document.body.appendChild(el);
}

// ---------------------------------------------------------------- #/me/security: the person's own page
export async function mine(ctx) {
  document.body.className = 'launch';
  document.getElementById('mfasoon')?.remove();
  let s = {}, f = { all: [], ready: [] }, problem = null;
  try { s = await rpc('mfa_status'); } catch (e) { problem = e; }
  try { f = await factors(); } catch (e) { problem ||= e; }
  const back = '<p><a href="#/">Back to your work</a></p>';
  const shell = inner => { $('#app').innerHTML = page(ctx, `<section class="hero start" id="mfamine"><div class="eyebrow">Your account</div>
      <h1>Sign-in security</h1>${inner}${back}</section>`); $('#mfaout')?.addEventListener('click', () => ctx.signOut()); };
  if (!s.staff) {
    return shell(problem && problem.kind !== 'denied' ? whatWentWrong(problem) : '<p>This page is for district staff who sign in with their own account. Demo sign-ins and visitors have nothing to set up here.</p>');
  }
  const needBy = (s.district_requires || []).filter(g => (s.groups || []).includes(g)).map(g => GROUPS[g] || g);
  const rows = [
    ['Second sign-in step', s.turned_on ? '<b>On</b>' : 'Off'],
    ['Your role needs it', s.required ? `Yes. You are in: ${esc(needBy.join(', '))}` : 'No. You can still turn it on, and then it stays on for you.'],
    ...(s.required && !s.turned_on && s.enroll_by ? [['Set it up by', esc(longDate(s.enroll_by))]] : []),
    ['Last code entered', s.last_verified_at ? esc(when(s.last_verified_at)) : 'Never'],
    ['Code fresh enough for sensitive steps', s.fresh ? `Yes, entered in the last ${esc(String(s.fresh_minutes || 15))} minutes` : 'No. You will be asked for a new code.'],
  ];
  const list = f.all.length ? `<table class="tbl"><thead><tr><th>App</th><th>Added</th><th>State</th><th></th></tr></thead><tbody>${f.all.map(x => `<tr>
      <td><b>${esc(x.friendly_name || 'Authenticator app')}</b></td><td>${esc(day(x.created_at))}</td>
      <td>${x.status === 'verified' ? '<span class="pill ok">Ready</span>' : '<span class="pill warn">Not finished</span>'}</td>
      <td><button class="ghost sm" type="button" data-remove="${esc(x.id)}">Remove</button></td></tr>`).join('')}</tbody></table>`
    : '<p class="muted">No authenticator app yet.</p>';
  shell(`<p>A second sign-in step means a code from an app on your phone after you sign in. Someone who steals your sign-in still can't get in without it.</p>
    <section class="card"><div class="cardhead"><h2>Where you stand</h2></div>
      <table class="tbl"><tbody>${rows.map(([k, v]) => `<tr><th>${esc(k)}</th><td>${v}</td></tr>`).join('')}</tbody></table></section>
    <section class="card"><div class="cardhead"><h2>Your authenticator apps</h2></div>${list}
      ${f.ready.length === 1 ? '<p class="small">Add a spare in case you lose your phone.</p>' : ''}
      <div class="acts">${f.ready.length ? '<button class="primary" type="button" id="mfaadd">Add a spare</button><button class="ghost" type="button" id="mfaagain">Enter a code again</button>'
        : '<button class="primary" type="button" id="mfaadd">Set up an authenticator app</button>'}</div>
      <div id="mfabox"></div>${lostHelp}</section>`);
  const again = () => mine(ctx);
  $('#mfaadd')?.addEventListener('click', () => {
    $('#mfaadd').disabled = true;
    enrollInto($('#mfabox'), { spare: f.ready.length > 0, cancel: again, done: async () => {
      if (f.ready.length) { toast('Your spare is ready.', 'ok'); return again(); }
      toast('Your second sign-in step is on.', 'ok'); offerSpare($('#mfabox'), again, false); } });
  });
  $('#mfaagain')?.addEventListener('click', async () => { if (await askCode('Enter a code to confirm it is you. Sensitive steps then work without asking for a while.')) { toast('Code checked.', 'ok'); await again(); } });
  document.querySelectorAll('[data-remove]').forEach(b => b.addEventListener('click', () => removeFactor(f, f.all.find(x => x.id === b.dataset.remove), again)));
}

async function removeFactor(f, x, again) {
  if (!x) return;
  const last = x.status === 'verified' && f.ready.length === 1;
  if (!confirm(last ? `Remove ${x.friendly_name || 'this app'}? It is your only one, so your second sign-in step turns off.`
                    : `Remove ${x.friendly_name || 'this app'}? Codes from it will stop working.`)) return;
  if (last) {   // the server decides whether it may turn off (a role that needs it keeps it)
    try { await withCode(() => rpc('mfa_turn_off')); } catch (e) { return toast(reasonOf(e), 'bad'); }
  }
  let r = await sb.auth.mfa.unenroll({ factorId: x.id });
  if (r.error && /aal2|assurance|level/i.test(r.error.message) && await askCode()) r = await sb.auth.mfa.unenroll({ factorId: x.id });
  if (r.error) return toast("We couldn't remove that app just now. Nothing changed. Try again in a moment.", 'bad');
  toast(last ? 'Removed. Your second sign-in step is off.' : 'Removed.', 'ok');
  await again();
}
