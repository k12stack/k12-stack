// supabase-js 2.120.0 here, newer than the app's 2.45.4: the OAuth server API (auth.oauth) arrived after 2.45.
import { createClient } from './vendor/supabase-js-2.120.0.mjs';
const cfg = window.K12_CONFIG || {};
const box = document.getElementById('c');
const esc = v => String(v ?? '').replace(/[&<>"']/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
const id = new URLSearchParams(location.search).get('authorization_id');
const show = html => { box.innerHTML = html; };
(async () => {
  if (!cfg.supabaseUrl || !id) return show('<h1>Nothing to approve</h1><p>Open this page from the app that asked for access.</p>');
  const sb = createClient(cfg.supabaseUrl, cfg.supabaseKey);
  const { data: { session } } = await sb.auth.getSession();
  if (!session) {
    return show(`<h1>Sign in first</h1><p>Sign in to K12 Stack in another tab, then reload this page to finish connecting.</p>
      <p><a class="button primary" href="/app/index.html" target="_blank" rel="noopener">Sign in</a></p>`);
  }
  const { data: d, error } = await sb.auth.oauth.getAuthorizationDetails(id);
  if (error || !d) return show('<h1>This request has expired</h1><p>Go back to the app and connect again.</p>');
  const scopes = String(d.scope || d.scopes || '').split(/[ ,]+/).filter(Boolean);
  show(`<h1>Allow ${esc(d.client?.name || d.client_name || 'this app')} to use K12 Stack as you?</h1>
    <p>Signed in as <b>${esc(session.user.email)}</b>.</p>
    <p>It can do only what you can do, and only what your district allows for connectors. For the Claude connector that means reading the TEKS and the curriculum library,
       seeing your classes as counts, and saving drafts for you to review. It never sees student names, and nothing it does is published, graded or sent.</p>
    ${scopes.length ? `<p class="small">Requested: ${scopes.map(esc).join(', ')}</p>` : ''}
    <p><button class="primary" id="yes">Allow</button> <button class="ghost" id="no">Deny</button></p>
    <p class="small muted">You can disconnect it at any time in the app that asked.</p>`);
  const finish = async ok => {
    const r = ok ? await sb.auth.oauth.approveAuthorization(id) : await sb.auth.oauth.denyAuthorization(id);
    const to = r.data?.redirect_to || r.data?.redirect_url;
    if (to) location.href = to; else show('<h1>Done</h1><p>You can close this window.</p>');
  };
  document.getElementById('yes').addEventListener('click', () => finish(true));
  document.getElementById('no').addEventListener('click', () => finish(false));
})().catch(() => show('<h1>Something went wrong</h1><p>Go back to the app and try again.</p>'));
