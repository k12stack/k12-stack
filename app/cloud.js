// Picking files where they already live: Google Drive (Google Picker), Microsoft 365 (OneDrive and SharePoint File Picker v8)
// and Canva. Only public settings reach the browser (client ids); sign-in happens with Google or Microsoft in their own
// windows, and the server checks every link before it is attached (attach_cloud_file, 0080). Nothing is copied.
import { sb, esc, toast, within, trouble, plainError } from './ui.js';
import { outLink } from './parts.js';

const cfg = (typeof window !== 'undefined' && window.K12_CONFIG) || {};
const loaded = new Map();
function script(src) {
  if (!loaded.has(src)) loaded.set(src, new Promise((ok, no) => {
    const s = document.createElement('script'); s.src = src; s.async = true; s.onload = ok; s.onerror = () => no(new Error('Couldn\'t load ' + new URL(src).host));
    document.head.appendChild(s);
  }));
  return loaded.get(src);
}

// ---------------------------------------------------------------- Google Drive
export async function pickGoogle(c) {
  await Promise.all([script('https://apis.google.com/js/api.js'), script('https://accounts.google.com/gsi/client')]);
  await new Promise(ok => window.gapi.load('picker', ok));
  const token = await new Promise((ok, no) => {
    const tc = window.google.accounts.oauth2.initTokenClient({ client_id: c.client_id, scope: 'https://www.googleapis.com/auth/drive.file',
      callback: r => r.error ? no(new Error(r.error)) : ok(r.access_token) });
    tc.requestAccessToken({ prompt: '' });
  });
  return new Promise(ok => {
    const P = window.google.picker;
    const b = new P.PickerBuilder().addView(new P.DocsView().setIncludeFolders(true)).setOAuthToken(token)
      .setCallback(d => { if (d.action === P.Action.PICKED) { const f = d.docs[0]; ok({ name: f.name, url: f.url, mime: f.mimeType, id: f.id }); }
                          else if (d.action === P.Action.CANCEL) ok(null); });
    if (c.browser_key) b.setDeveloperKey(c.browser_key);
    if (c.app_id) b.setAppId(c.app_id);
    b.build().setVisible(true);
  });
}

// ---------------------------------------------------------------- Microsoft 365 (File Picker v8)
export async function pickMicrosoft(c) {
  await script('/app/vendor/msal-browser-3.27.0.min.js');
  const msal = new window.msal.PublicClientApplication({ auth: { clientId: c.client_id, authority: `https://login.microsoftonline.com/${c.tenant_id || 'organizations'}`,
    redirectUri: location.origin + '/app/index.html' } });
  await msal.initialize();
  const base = String(c.sharepoint_url || '').replace(/\/$/, '');
  const scope = [`${base}/.default`];
  const token = async () => {
    const account = msal.getAllAccounts()[0];
    try { return (await msal.acquireTokenSilent({ scopes: scope, account })).accessToken; }
    catch { return (await msal.acquireTokenPopup({ scopes: scope })).accessToken; }
  };
  const channelId = crypto.randomUUID();
  const options = { sdk: '8.0', entry: { oneDrive: { files: {} } }, authentication: {}, messaging: { origin: location.origin, channelId },
    typesAndSources: { mode: 'files', pivots: { oneDrive: true, recent: true, shared: true, sharedLibraries: true } } };
  const win = window.open('', 'K12Picker', 'width=1080,height=680');
  if (!win) throw new Error('Allow pop-ups to pick a file.');
  const form = win.document.createElement('form');
  form.method = 'POST';
  form.action = `${base}/_layouts/15/FilePicker.aspx?${new URLSearchParams({ filePicker: JSON.stringify(options), locale: 'en-us' })}`;
  const input = win.document.createElement('input'); input.type = 'hidden'; input.name = 'access_token'; input.value = await token();
  form.appendChild(input); win.document.body.appendChild(form); form.submit();
  return new Promise(ok => {
    let port;
    const done = v => { window.removeEventListener('message', onMsg); try { win.close(); } catch { /* closed */ } ok(v); };
    const onMsg = e => {
      if (e.source !== win || e.data?.type !== 'initialize' || e.data.channelId !== channelId) return;
      port = e.ports[0];
      port.addEventListener('message', async m => {
        const d = m.data;
        if (d.type !== 'command') return;
        port.postMessage({ type: 'acknowledge', id: d.id });
        const cmd = d.data?.command;
        if (cmd === 'authenticate') port.postMessage({ type: 'result', id: d.id, data: { result: 'token', token: await token() } });
        else if (cmd === 'pick') {
          const f = (d.data.items || [])[0];
          port.postMessage({ type: 'result', id: d.id, data: { result: 'success' } });
          done(f ? { name: f.name, url: f.webUrl, mime: f.file?.mimeType, id: f.id } : null);
        } else if (cmd === 'close') done(null);
        else port.postMessage({ type: 'result', id: d.id, data: { result: 'error', error: { code: 'unsupportedCommand', message: cmd } } });
      });
      port.start();
      port.postMessage({ type: 'activate' });
    };
    window.addEventListener('message', onMsg);
    const timer = setInterval(() => { if (win.closed) { clearInterval(timer); done(null); } }, 800);
  });
}

// ---------------------------------------------------------------- the Edge Functions
export async function callFunction(name, path, body) {
  if (!sb) throw new Error('Not connected in this demo.');
  const { data } = await sb.auth.getSession();
  const [r, out] = await within(fetch(`${cfg.supabaseUrl}/functions/v1/${name}${path}`, { method: 'POST',
    headers: { 'Content-Type': 'application/json', Authorization: `Bearer ${data.session?.access_token || ''}`, apikey: cfg.supabaseKey }, body: JSON.stringify(body || {}) })
    .then(async r => [r, await r.json().catch(() => ({}))], e => { throw trouble(e); }), 180, 'K12 Stack took too long to answer. Try again in a moment.');
  if (!r.ok) { const e = out.error ? new Error(out.error) : trouble({ code: 'none', message: '' }, r.status); e.detail = out; throw e; }
  return out;
}
export const functionUrl = name => cfg.supabaseUrl ? `${cfg.supabaseUrl}/functions/v1/${name}` : `https://<your project>.supabase.co/functions/v1/${name}`;

export const PROVIDERS = { google_files: 'Google Drive', microsoft_files: 'Microsoft 365', canva: 'Canva' };
/** Pick with the provider's own picker; a pasted share link always works too. Resolves {name,url,mime,id} or null. */
export async function pickFile(provider, conn, paste = false) {
  if (paste || provider === 'canva') {
    const url = prompt(`Paste the ${PROVIDERS[provider]} share link`);
    return url ? { name: prompt('What should it be called?', 'File') || 'File', url: url.trim() } : null;
  }
  try { return provider === 'google_files' ? await pickGoogle(conn.config) : await pickMicrosoft(conn.config); }
  catch (e) { toast(`${plainError(e)} You can paste a share link instead.`, 'bad'); return null; }
}
/** The address a press opened: a tool's own sign-in with the platform's parameters (OIDC third-party login, by GET), or a live class. */
export function launchAddress(r) {
  const u = new URL(r.url || r.login_url);
  if (u.protocol !== 'https:') throw new Error('That isn\'t a secure address, so it was not opened.');
  if (!r.url) for (const [k, v] of Object.entries(r.params || {})) if (v) u.searchParams.set(k, v);
  return u.toString();
}
/** Opens it in a new tab that can't reach back into this one. (Asking window.open for "noopener" answers nothing even when it worked.) */
export function openTool(r) {
  const w = window.open(launchAddress(r), '_blank');
  if (w) w.opener = null; else toast('Allow pop-ups to open the tool.', 'bad');
}
export const linkList = links => (links || []).map(l => `${outLink(l.url, l.label || l.name || 'Open')}${l.provider ? ` <span class="small muted">${esc(PROVIDERS[l.provider] || '')}</span>` : ''}`).join(' · ');
