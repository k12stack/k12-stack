// The bell in every stack's top bar and "My notifications" (Wave 1, CM-01). The count clicks through to the list.
// Everything is the signed-in person's own: my_notifications(), mark_notification_read(), save_notification_prefs().
import { zone } from './today.js';
import { $, esc, rpc, act, toast, openDialog, closeDialog, pill, loadWords } from './ui.js';

const BELL = '<svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.75" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M6 8a6 6 0 0 1 12 0c0 7 3 9 3 9H3s3-2 3-9"/><path d="M10.3 21a1.94 1.94 0 0 0 3.4 0"/></svg>';
const CH = { inapp: 'In the app', email: 'Email', sms: 'Text' };

export const bellButton = () => `<button class="themebtn bell" type="button" id="bell" aria-label="Notifications">${BELL}<span class="bellcount" hidden></span></button>`;

export async function wireBell() {
  const b = $('#bell'); if (!b) return;
  b.addEventListener('click', () => showNotifications());   // the bell opens at once, whether or not the count has come
  let n = null;
  try { n = await rpc('my_notifications', { p_limit: 30 }); } catch { /* signed out or older database */ }
  const unread = Number(n?.unread) || 0, c = b.querySelector('.bellcount');
  if (unread) { c.hidden = false; c.textContent = unread > 99 ? '99+' : String(unread); b.setAttribute('aria-label', `Notifications, ${unread} unread`); }
}

const stillOpen = () => $('#dlg')?.open && $('#dlgtitle')?.textContent === 'My notifications';
async function showNotifications() {
  openDialog('My notifications', '<p class="pad muted" role="status">Getting your notifications…</p>');
  let n; try { n = await rpc('my_notifications', { p_limit: 50 }); }
  catch (e) { if (stillOpen()) openDialog('My notifications', `<div class="pad notice problem" role="alert"><p>${esc(loadWords(e))}</p><button type="button" class="ghost sm" id="nagain">Try again</button></div>`, d => d.querySelector('#nagain').addEventListener('click', showNotifications)); return; }
  if (!stillOpen()) return;
  const items = Array.isArray(n?.items) ? n.items : [];
  openDialog('My notifications', `
    ${items.length ? `<ul class="notes">${items.map(i => `<li class="${i.read_at ? '' : 'unread'}"><div><b>${esc(i.title)}</b> ${i.read_at ? '' : pill('New', 'warn')}</div>
        <div class="small">${esc(i.body)}</div><div class="small muted">${esc(new Date(i.created_at).toLocaleString('en-US', { timeZone: zone.tz }))}${i.link ? ` · <a href="${esc(i.link)}" data-close>Open</a>` : ''}</div></li>`).join('')}</ul>`
      : '<p class="pad muted">Nothing yet. When something needs you, it shows here.</p>'}
    <div class="formactions"><button type="button" class="ghost" id="nprefs">My choices</button>${n?.unread ? '<button type="button" class="primary" id="nread">Mark all read</button>' : ''}</div>`, d => {
    d.querySelectorAll('[data-close]').forEach(a => a.addEventListener('click', closeDialog));
    d.querySelector('#nread')?.addEventListener('click', () => act('mark_notification_read', {}, 'Marked read'));
    d.querySelector('#nprefs')?.addEventListener('click', () => showPrefs(n));
  });
}

function showPrefs(n) {
  const topics = Array.isArray(n?.topics) ? n.topics : [], prefs = Array.isArray(n?.prefs) ? n.prefs : [];
  const mine = t => prefs.find(p => p.topic === t)?.channels || topics.find(x => x.topic === t)?.default_channels || ['inapp', 'email'];
  const any = prefs.find(p => p.sms_phone) || {};
  openDialog('My notification choices', `<form id="nform" class="grid2">
    <table class="tbl full"><thead><tr><th>Notification</th>${Object.values(CH).map(c => `<th>${c}</th>`).join('')}</tr></thead><tbody>
      ${topics.map(t => `<tr><td>${esc(t.label)}${t.required ? ' <span class="small muted">(always in the app)</span>' : ''}</td>
        ${Object.keys(CH).map(c => `<td><input type="checkbox" aria-label="${esc(t.label)}: ${esc(CH[c])}" name="${esc(t.topic)}" value="${c}" ${mine(t.topic).includes(c) ? 'checked' : ''} ${t.required && c === 'inapp' ? 'checked disabled' : ''}></td>`).join('')}</tr>`).join('')}
    </tbody></table>
    <label>Quiet hours start<input type="time" name="qs" value="${esc(any.quiet_start || '')}"><small>Texts wait until quiet hours end. Email and the app never wait.</small></label>
    <label>Quiet hours end<input type="time" name="qe" value="${esc(any.quiet_end || '')}"></label>
    <label>Mobile number for texts<input name="phone" value="${esc(any.sms_phone || '')}" autocomplete="tel"></label>
    <label class="check"><input type="checkbox" name="consent" ${any.sms_consent_at ? 'checked' : ''}> I agree to receive texts from the district at this number.</label>
    <div class="full formactions"><button type="button" class="ghost" id="dlgcancel">Cancel</button><button class="primary">Save</button></div></form>`, d => {
    d.querySelector('#dlgcancel').addEventListener('click', closeDialog);
    d.querySelector('#nform').addEventListener('submit', async e => {
      e.preventDefault();
      const f = e.target, qs = f.qs.value || null, qe = f.qe.value || null, phone = f.phone.value.trim() || null, consent = f.consent.checked;
      try {
        for (const t of topics) {
          const ch = [...f.querySelectorAll(`input[name="${CSS.escape(t.topic)}"]:checked`)].map(x => x.value);
          const r = await rpc('save_notification_prefs', { p_topic: t.topic, p_channels: ch, p_quiet_start: qs, p_quiet_end: qe, p_sms_phone: phone, p_sms_consent: consent });
          if (r && r.allowed === false) return toast(r.reason, 'bad');
        }
        closeDialog(); toast('Your choices are saved', 'ok');
      } catch (err) { toast(err.message, 'bad'); }
    });
  });
}
