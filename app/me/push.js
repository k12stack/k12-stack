// Phone notifications for the App (work order 2026-12-10, phase 8; Core 0222). A person turns this device on; the
// browser gives a subscription, which Core keeps; Core then sends this device the stack's name and the kind of ask
// whenever something lands in the person's inbox. Nothing from a record or an employee file is sent to a phone.
// The service worker (sw.js) shows the notification and opens the App. It keeps no page and no answer on the device.
import { rpc, esc, toast } from '../ui.js';

const cfg = () => (typeof window !== 'undefined' && window.K12_CONFIG) || {};
export const supported = () => typeof navigator !== 'undefined' && 'serviceWorker' in navigator && typeof window !== 'undefined' && 'PushManager' in window && 'Notification' in window;
export const iPhoneTab = () => /iPhone|iPad/.test(navigator.userAgent || '') && !(window.matchMedia?.('(display-mode: standalone)').matches || navigator.standalone);
export const bytes = s => { const raw = atob(String(s).replace(/-/g, '+').replace(/_/g, '/').padEnd(Math.ceil(String(s).length / 4) * 4, '=')), out = new Uint8Array(raw.length); for (let i = 0; i < raw.length; i++) out[i] = raw.charCodeAt(i); return out; };
export const b64u = buf => btoa(String.fromCharCode(...new Uint8Array(buf))).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');

let reg = null, key;
/** Register the service worker. Served at /me the worker comes from the site's root so it can cover /me. */
export async function worker() {
  if (reg || !supported()) return reg;
  const here = location.pathname.startsWith('/app/me/');
  try { reg = await navigator.serviceWorker.register(here ? '/app/me/sw.js' : '/me-sw.js', { scope: here ? '/app/me/' : '/me' }); } catch { reg = null; }
  return reg;
}
/** The deployment's public push key, or null when the owner has not set the keys (the App then says so). */
export async function publicKey() {
  if (key !== undefined) return key;
  key = null;
  if (!/^https:\/\//.test(cfg().supabaseUrl || '')) return key;   // only a real project address; the screen test's stand-in is not one
  try { const r = await fetch(`${cfg().supabaseUrl}/functions/v1/push-send`, { headers: { apikey: cfg().supabaseKey || '' } }); const j = r.ok ? await r.json() : null; key = j?.publicKey || null; } catch { key = null; }
  return key;
}
/** The same number the To-dos tab shows, on the App's icon. */
export function badge(n) {
  try { if (n > 0) navigator.setAppBadge?.(n); else navigator.clearAppBadge?.(); } catch { /* this device has no icon badge */ }
}

/** Draw the "Notify this phone" row into el. */
export async function phoneRow(el) {
  if (!el) return;
  const say = html => { el.innerHTML = `<div class="me-phone">${html}</div>`; };
  if (!supported()) return iPhoneTab() ? say('<span class="small muted">To be notified on this iPhone, add this page to your Home Screen (Share, then Add to Home Screen) and open it from there.</span>') : (el.innerHTML = '');
  const r = await worker(), k = await publicKey();
  if (!r || !k) return say('<span class="small muted">Phone notifications are not connected in this demo.</span>');
  let sub = null; try { sub = await r.pushManager.getSubscription(); } catch { sub = null; }
  if (Notification.permission === 'denied') return say('<span class="small muted">Notifications are blocked for this page in your browser\'s settings.</span>');
  say(sub ? `<span>This device is notified when something is waiting on you.</span><button type="button" class="ghost sm" id="push-off">Turn off</button>`
    : `<span>Get a notification on this device when something is waiting on you. It says what kind of work is waiting, never pay, leave or a record.</span><button type="button" class="ghost sm" id="push-on">Notify this device</button>`);
  el.querySelector('#push-on')?.addEventListener('click', async () => {
    try {
      if (await Notification.requestPermission() !== 'granted') return phoneRow(el);
      const s = await r.pushManager.subscribe({ userVisibleOnly: true, applicationServerKey: bytes(k) });
      const j = s.toJSON(), ans = await rpc('save_push_subscription', { p_endpoint: s.endpoint, p_p256dh: j.keys?.p256dh || b64u(s.getKey('p256dh')), p_auth: j.keys?.auth || b64u(s.getKey('auth')),
        p_device: /iPhone/.test(navigator.userAgent) ? 'iPhone' : /iPad/.test(navigator.userAgent) ? 'iPad' : /Android/.test(navigator.userAgent) ? 'Android phone' : 'Computer' });
      if (ans && ans.allowed === false) { await s.unsubscribe().catch(() => {}); toast(ans.reason, 'bad'); }
      else toast('This device will be notified.', 'ok');
    } catch (e) { toast("We couldn't turn that on just now. Try again in a moment.", 'bad'); }
    phoneRow(el);
  });
  el.querySelector('#push-off')?.addEventListener('click', async () => {
    try { await rpc('remove_push_subscription', { p_endpoint: sub.endpoint, p_id: null }); await sub.unsubscribe(); toast('Turned off for this device.', 'ok'); } catch (e) { toast(e.message, 'bad'); }
    phoneRow(el);
  });
}
