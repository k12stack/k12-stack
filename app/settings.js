// Settings, behind the gear on every signed-in screen: the App (/me) and each stack. It loads when it is opened.
// The demo reopens as the last person a visitor chose, so Change user is here (Thomas, 2026-12-22: "you need a way to
// change user in the settings so you can check them all out"). It opens the demo's first page, its list of people.
// A district's own account is never offered another person's sign-in, and the server's start_demo refuses one.
import { esc, openDialog, closeDialog } from './ui.js';

export const isDemo = me => !!(me && me.persona && !me.signed_in);
// One line for a stack's own Settings screen, so Change user is found there too
export const demoLine = (me, label) => isDemo(me)
  ? `<p id="demoline">You are trying the demo as <b>${esc(label)}</b>. <a href="/#/">Change user</a></p>` : '';

export function openSettings({ me, label, signOut }) {
  const row = (k, v) => v ? `<div><dt>${esc(k)}</dt><dd>${esc(v)}</dd></div>` : '', demo = isDemo(me);
  openDialog('Settings', `<dl class="facts">${row('Name', me?.person?.name || me?.renter_org?.name)}${row('Role', label)}${row('District', me?.org?.name || me?.district)}${demo ? '' : row('Account', me?.email)}</dl>
    ${demo ? `<p><button type="button" class="primary" id="changeuser">Change user</button></p>
      <p class="small muted">See the demo as anyone in the district. Your changes stay in your own private copy, whoever you choose.</p>`
      : '<p><a href="/#/me/security">Sign-in security</a></p>'}
    <p><button type="button" class="ghost" id="signout">${demo ? 'Leave the demo' : 'Sign out'}</button></p>`,
    d => {
      d.querySelector('#changeuser')?.addEventListener('click', () => { closeDialog(); location.href = '/#/'; });
      d.querySelector('#signout').addEventListener('click', () => { closeDialog(); signOut(); });
    });
}
