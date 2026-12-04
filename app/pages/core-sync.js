// Core: sign-in rules (Wave 1, ID-02) and, later, the system-of-record sync (ID-05).
// The server decides who may change anything: save_org_sign_in is the System Architect's alone.
import { main, esc, sel, act, head, card, pill, formDialog, bind } from '../ui.js';

const NAMES = { google: 'Google', azure: 'Microsoft', email: 'An emailed code', classlink: 'ClassLink', clever: 'Clever' };
const list = a => (a || []).length ? a.map(x => pill(x)).join(' ') : '<span class="muted">Any</span>';

const pages = {
  async 'Sign-in'() {
    let r = null;
    try { r = (await sel('org_sign_in', 'providers,domains,tenants,saved_at'))[0] || null; } catch { /* not readable */ }
    const rows = r ? [
      ['Ways to sign in', (r.providers || []).map(p => pill(NAMES[p] || p)).join(' ')],
      ['Email domains', list(r.domains)], ['Microsoft tenants', list(r.tenants)]]
      : [['Ways to sign in', 'Any: Google, Microsoft or an emailed code'], ['Email domains', '<span class="muted">Any</span>'], ['Microsoft tenants', '<span class="muted">Any</span>']];
    main().innerHTML = head('Sign-in', 'How staff may sign in to this district. A sign-in outside these rules is no staff member anywhere: the server refuses it, not only this screen. Candidates, renters and families sign in through their own portals and are not bound by these rules.',
      '<button class="primary" id="edit">Change the rules</button>') +
      card('Staff sign-in rules', `<table class="tbl"><tbody>${rows.map(([k, v]) => `<tr><th>${esc(k)}</th><td>${v}</td></tr>`).join('')}</tbody></table>
        <p class="small muted">${r ? 'Saved ' + esc(new Date(r.saved_at).toLocaleString()) + '.' : 'No rules saved yet.'} You cannot save rules that would lock you out.
        Microsoft and the tenant check work once the district's Entra application is connected; until then Microsoft says "not connected".</p>`);
    bind('#edit', 'click', () => formDialog('Staff sign-in rules', [
      { name: 'providers', label: 'Ways to sign in (comma-separated: google, azure, email)', value: (r?.providers || ['google', 'azure', 'email']).join(', '), required: true, full: true,
        help: 'azure is Microsoft. ClassLink and Clever can be added once they are connected.' },
      { name: 'domains', label: 'Email domains', value: (r?.domains || []).join(', '), full: true, help: 'Comma-separated, without the @. Blank means any.' },
      { name: 'tenants', label: 'Microsoft tenant ids', value: (r?.tenants || []).join(', '), full: true, help: 'From Entra ID › Overview. Blank means any.' },
    ], 'Save', f => act('save_org_sign_in', {
      p_providers: String(f.providers || '').split(',').map(x => x.trim()).filter(Boolean),
      p_domains: String(f.domains || '').split(',').map(x => x.trim()).filter(Boolean),
      p_tenants: String(f.tenants || '').split(',').map(x => x.trim()).filter(Boolean),
    }, 'Sign-in rules saved')));
  },
};
export default pages;
