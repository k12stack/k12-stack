// "Notify this browser" under a student's or a parent's Class notices (0686), and on a trustee's portal (0811, as = 'trustee:<district>'). It uses the App's own worker and keys (me/push.js); the
// notice says only that there is something new. Signing out turns this browser off, so a shared computer stops telling the last person.
import { rpc, toast } from './ui.js';
import { worker, publicKey, supported, iPhoneTab, bytes, b64u } from './me/push.js';

const ON = 'k12.classpush';
const mark = v => { try { v ? localStorage.setItem(ON, v) : localStorage.removeItem(ON); } catch { /* the browser keeps nothing */ } };
const marked = () => { try { return localStorage.getItem(ON); } catch { return null; } };

const trusteeOf = as => /^trustee:[a-z0-9-]+$/.test(as || '') ? as.slice(8) : null;
/** The district whose trustee turned this browser on, if one did. */
export const trusteeHere = () => trusteeOf(marked());
export async function deviceRow(root, as, visitor) {
  if (!root) return; let el = root.parentElement.querySelector('#cpush'); if (!el) { el = document.createElement('section'); el.id = 'cpush'; el.className = 'card'; root.after(el); }
  const say = html => { el.innerHTML = `<h2>This browser</h2>${html}`; }, note = t => say(`<p class="muted">${t}</p>`);
  if (visitor) return note('Not connected in this demo.');
  if (!supported()) return iPhoneTab() ? note('On an iPhone, turn notices on in the K12 Stack app.') : note('This browser can\'t show notices.');
  const r = await worker(), k = await publicKey(); if (!el.isConnected) return;
  if (!r || !k) return note('Your district has not connected browser notices yet.');
  if (Notification.permission === 'denied') return note('Notices are blocked for this page in your browser\'s settings.');
  const sub = await r.pushManager.getSubscription().catch(() => null), on = sub && marked() === as;
  say(`<p>${on ? 'This browser tells you when there is something new. It never says what.' : 'This browser can tell you when there is something new. It never says what. Don\'t turn it on where other people use the computer.'}</p><button type="button" class="ghost" id="cpush-go">${on ? 'Turn it off here' : 'Tell me in this browser'}</button>`);
  el.querySelector('#cpush-go').addEventListener('click', async () => { try {
    if (on) { await forgetDevice(as); toast('Turned off here.', 'ok'); return deviceRow(root, as, visitor); }
    if (await Notification.requestPermission() !== 'granted') return deviceRow(root, as, visitor);
    const s = await r.pushManager.subscribe({ userVisibleOnly: true, applicationServerKey: bytes(k) }), j = s.toJSON();
    const d = trusteeOf(as);
    await rpc(d ? 'save_trustee_push' : 'save_class_push', { ...(d ? { p_district: d } : { p_as: as }), p_endpoint: s.endpoint, p_p256dh: j.keys?.p256dh || b64u(s.getKey('p256dh')), p_auth: j.keys?.auth || b64u(s.getKey('auth')), p_device: 'Browser' });
    mark(as); toast('This browser will tell you.', 'ok');
  } catch (e) { toast("We couldn't turn that on just now. Try again in a moment.", 'bad'); } deviceRow(root, as, visitor); });
}
/** Turns this browser off for whoever turned it on. Used when they say so, and when they sign out. */
export async function forgetDevice(as = marked()) {
  if (!as || !supported()) return;
  const r = await worker(), s = await r?.pushManager.getSubscription().catch(() => null); mark(null);
  const d = trusteeOf(as);
  if (s) { await rpc(d ? 'remove_trustee_push' : 'remove_class_push', { ...(d ? { p_district: d } : { p_as: as }), p_endpoint: s.endpoint }).catch(() => {}); await s.unsubscribe().catch(() => {}); }
}
