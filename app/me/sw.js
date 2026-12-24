// The App's service worker (phase 8). It does two things: show a notification when the district's server sends one,
// and open the App when it is tapped. It keeps no copy of any page or answer, so nothing from a record or an employee
// file is stored on the phone. What it shows is what was sent: the stack's name and the kind of ask.
// A student's or a parent's notice opens their own page on this site, and nothing else is ever opened from a message
const SCHOOL = /^\/#\/d\/[a-z0-9-]{1,80}\/(student|family)$/;
self.addEventListener('install', () => self.skipWaiting());
self.addEventListener('activate', e => e.waitUntil(self.clients.claim()));
self.addEventListener('push', e => {
  let m = {}; try { m = e.data ? e.data.json() : {}; } catch { m = {}; }
  const title = typeof m.title === 'string' && m.title ? m.title.slice(0, 60) : 'K12 Stack';
  const body = typeof m.body === 'string' ? m.body.slice(0, 120) : 'Something is waiting for you.';
  e.waitUntil(Promise.all([
    self.registration.showNotification(title, { body, tag: typeof m.tag === 'string' ? m.tag : 'k12', icon: '/app/me/icon-192.png', badge: '/app/me/icon-192.png', data: { url: SCHOOL.test(m.url) ? m.url : '/me' } }),
    self.navigator.setAppBadge ? self.navigator.setAppBadge().catch(() => {}) : null]));   // a dot until the App opens and shows the real count
});
self.addEventListener('notificationclick', e => {
  e.notification.close();
  const at = e.notification.data?.url;
  if (SCHOOL.test(at)) return e.waitUntil(self.clients.openWindow(at));
  e.waitUntil(self.clients.matchAll({ type: 'window', includeUncontrolled: true }).then(list => {
    const open = list.find(c => new URL(c.url).pathname.startsWith('/me') || new URL(c.url).pathname.startsWith('/app/me'));
    return open ? open.focus() : self.clients.openWindow('/me');   // always the App itself, never an address from the message
  }));
});
