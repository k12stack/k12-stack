// Settings, behind the gear on every signed-in screen: the App (/me) and each stack. It loads when it is opened.
// The demo reopens as the last person a visitor chose, so Change user is here (Thomas, 2026-12-22: "you need a way to
// change user in the settings so you can check them all out"). It opens the demo's first page, its list of people.
// Start over is here too, because a phone's top bar has no room for it (Thomas, 2026-12-22).
// A district's own account is never offered another person's sign-in, and the server's start_demo refuses one.
import { esc, rpc, toast, openDialog, closeDialog } from './ui.js';
import { langBtn } from './brand.js';

export const isDemo = me => !!(me && me.persona && !me.signed_in);
// One line for a stack's own Settings screen, so Change user is found there too
export const demoLine = (me, label) => isDemo(me)
  ? `<p id="demoline">You are trying the demo as <b>${esc(label)}</b>. <a href="/#/">Change user</a></p>` : '';

// Throws the visitor's private copy away, on their yes. True when it is gone.
export async function startOver() {
  if (!confirm('Start over with a fresh copy of the demo district? Everything you changed will be deleted.')) return false;
  try { const r = await rpc('reset_sandbox'); if (r?.allowed === false) throw new Error(r.reason); } catch (err) { toast(err.message, 'bad'); return false; }
  toast('Your private copy was cleared. Choose a person for a fresh one.', 'ok'); return true;
}

export function openSettings({ me, label, signOut }) {
  const row = (k, v) => v ? `<div><dt>${esc(k)}</dt><dd>${esc(v)}</dd></div>` : '', demo = isDemo(me);
  openDialog('Settings', `<dl class="facts">${row('Name', me?.person?.name || me?.renter_org?.name)}${row('Role', label)}${row('District', me?.org?.name || me?.district)}${demo ? '' : row('Account', me?.email)}</dl>
    ${demo ? `<p><button type="button" class="primary" id="changeuser">Change user</button></p>
      <p class="small muted">See the demo as anyone in the district. Your changes stay in your own private copy, whoever you choose.</p>`
      : '<p><a href="/#/me/security">Sign-in security</a></p>'}
    ${demo && me.org?.kind === 'sandbox' ? `<p><button type="button" class="ghost" id="startover">Start over</button></p>
      <p class="small muted">Deletes what you changed and gives you a fresh copy of the demo district.</p>` : ''}
    <p>Language ${langBtn()}</p>
    <p class="small muted">Spanish covers what students and families see, and Teaching and Learning. The other stacks are in English for now.</p>
    <div id="archrow"></div>
    <p><button type="button" class="ghost" id="signout">${demo ? 'Leave the demo' : 'Sign out'}</button></p>`,
    d => {
      if (me?.person) import('./architect.js').then(m => m.architectRow(d.querySelector('#archrow')));   // the superintendent, and staff who are System Architects (0354)
      d.querySelector('#changeuser')?.addEventListener('click', () => { closeDialog(); location.href = '/#/'; });
      d.querySelector('#startover')?.addEventListener('click', async () => { if (await startOver()) { closeDialog(); location.href = '/#/'; } });
      d.querySelector('#signout').addEventListener('click', () => { closeDialog(); signOut(); });
    });
}
