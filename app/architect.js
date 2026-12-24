// Working as System Architect (0354). A district keeps at least two; the superintendent is the third person, from
// Settings (Thomas, 2026-12-22: "an option in settings to log in as architect"). Someone on staff who is one of the two
// uses the same way in, so they keep their own record. The server decides who may, for how long and on which device.
// Loaded only when Settings opens, while a turn is on, or on Core's Overview.
import { zone } from './today.js';
import { esc, rpc, toast, closeDialog, card, pill, when, formDialog, bind, act } from './ui.js';

const words = a => a.kind === 'Backup'
  ? 'You are the backup when neither System Architect can be reached. It lasts an hour, on this device only, and they are told. While it is on you can set the district up, but you can\'t open records or approve anything.'
  : 'You are one of your district\'s System Architects. It lasts an hour, on this device only. While it is on you can set the district up, but you can\'t open records or approve anything.';
export const short = n => n >= 2 ? '' : `Your district has ${n === 1 ? 'one System Architect' : 'no System Architect'} and needs at least two. Step in and name another.`;

/** The row in Settings. Nothing is drawn for anyone who may not. */
export async function architectRow(box) {
  let a; try { a = await rpc('my_architect'); } catch { return; }
  if (!a.may || a.on || !box.isConnected) return;
  box.innerHTML = `<form id="archform"><h3>System Architect access</h3><p class="small muted">${words(a)}</p>
    ${short(a.have) ? `<div class="notice">${esc(short(a.have))}</div>` : ''}
    ${a.kind === 'Backup' ? '<label>Why you need it<input name="why" required maxlength="300" autocomplete="off"></label>' : ''}
    <p><button class="ghost">Work as System Architect</button></p></form>`;
  box.querySelector('#archform').addEventListener('submit', async e => {
    e.preventDefault();
    const why = new FormData(e.target).get('why');
    try {
      const { withCode } = await import('./mfa.js');
      const r = await withCode(() => rpc('start_architect', { p_reason: why || null }));
      closeDialog(); toast(`You are working as System Architect until ${r.until_text}.`, 'ok');
      if (location.pathname.startsWith('/me')) location.href = '/#/core'; else if (location.hash === '#/core') dispatchEvent(new HashChangeEvent('hashchange')); else location.hash = '#/core';
    } catch (err) { toast(err.message, 'bad'); }
  });
}

let timer = null;
/** The line on every screen while a turn is on, with the way back. It goes back by itself when the hour is up. */
export function architectBand(until) {
  clearTimeout(timer);
  document.querySelector('#archband')?.remove();
  if (!until) return;
  const at = new Date(until);
  document.querySelector('.topbar')?.insertAdjacentHTML('afterend', `<div class="notice" id="archband" role="status">You are working as System Architect until ${esc(at.toLocaleTimeString('en-US', { timeZone: zone.tz, hour: 'numeric', minute: '2-digit' }))}. <button class="ghost sm" id="archstop">Go back to your own work</button></div>`);
  const back = () => { location.href = '/me'; };
  document.querySelector('#archstop')?.addEventListener('click', async () => { try { await rpc('stop_architect'); back(); } catch (e) { toast(e.message, 'bad'); } });
  timer = setTimeout(back, Math.max(0, at - Date.now()) + 1000);
}

/** Core › Overview: who they are, and naming or ending one. */
export function architectCard(o) {
  const row = a => `<li><b>${esc(a.name)}</b>${a.you ? ' (you)' : ''} ${a.note ? pill(a.note, 'warn') : ''}<span class="small muted"> ${esc(a.on_staff ? 'On staff. Steps in from Settings.' : a.email || '')}</span>
    ${o.can_change && !a.you ? `<button class="ghost sm" data-endarch="${esc(a.id)}">End access</button>` : ''}</li>`;
  return card('System Architects', `${o.have < 2 ? `<div class="notice">Your district has ${o.have === 1 ? 'one System Architect' : 'no System Architect'} who can sign in, and needs at least two at all times.</div>` : ''}
    <ul class="plain">${o.architects.map(row).join('')}</ul>
    <p class="small">Backup: ${o.backup.length ? `${o.backup.map(b => esc(b.name)).join(' and ')}, superintendent. Steps in from Settings, with a reason, for an hour.` : 'no superintendent has an account yet. Add one on People, at level 5.'}</p>
    ${o.used.length ? `<p class="small muted">Last used as backup: ${o.used.map(u => `${esc(u.name)}, ${esc(when(u.at))}: ${esc(u.reason || '')}`).join('; ')}</p>` : ''}`,
    o.can_change ? '<button class="ghost sm" id="namearch">Name a System Architect</button>' : '');
}
export function wireArchitects(o) {
  bind('#namearch', 'click', () => formDialog('Name a System Architect', [
    { name: 'email', label: 'Work email', type: 'email', required: true }, { name: 'name', label: 'Full name', help: 'Only for someone with no account yet.' }],
    'Name them', d => act('name_architect', { p_email: d.email, p_full_name: d.name || null }, r => r.from_settings ? 'Named. They step in from their own Settings.' : 'Named. They have it the first time they sign in with that email.'),
    'They can change the org chart, accounts, approval paths and connections. They read no records and approve nothing. Someone on staff keeps their own record and steps in when they need to. The other System Architects are told.'));
  bind('[data-endarch]', 'click', (e, b) => { const a = o.architects.find(x => x.id === b.dataset.endarch);
    formDialog(`End System Architect access: ${a?.name || ''}`, [], 'End their access', () => act('end_architect', { p_architect: a.id }, 'Ended'),
      `${a?.on_staff ? 'Their staff record, roles and work stay as they are.' : 'They can no longer sign in to Core.'} A district keeps at least two, so name another first if this leaves one.`); });
}
