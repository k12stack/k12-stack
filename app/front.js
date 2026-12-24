// The front of the demo. It opens on people, not software: choose a role and work as that person, with their to-dos, their
// employee file and every stack they use (owner, 2026-12-22). "Browse by stack" (#/all) is the list of stacks.
import { $, esc, rpc, toast, bind } from './ui.js';
import { STACK_NAMES } from './stacks.js';
import { logo, themeBtn } from './brand.js';
import { roleGroups, roleOf, LENS } from './roles.js';

export const foot = ({ signupOpen, WIKI }) => `<footer class="lfoot">Free and district-owned. K12 Stack is open source under the AGPL-3.0 license. <a href="https://github.com/k12stack/k12-stack" target="_blank" rel="noopener">Source on GitHub</a> · <a href="${WIKI}" target="_blank" rel="noopener">Guide</a> · <a href="https://www.k12stack.org" target="_blank" rel="noopener">k12stack.org</a> · <a href="#/public">Public bond dashboard</a> · <a href="#/start">${signupOpen ? 'Account sign-in · Start your district' : 'Account sign-in'}</a></footer>`;
export const none = (state, problem) => { if (state.personas.length === 0 && !problem) $('.hero').insertAdjacentHTML('beforeend', '<div class="notice dark">The demo isn\'t set up on this site yet. Tell your technology office.</div>'); };

export async function front(ctx, problem) { return ctx.stacks ? (await import('./front-stacks.js')).stacks(ctx, problem) : roles(ctx, problem); }

// ---------- choose a role ----------
function roles(ctx, problem) {
  const { state, go, account, bindAccount, COMMUNITY } = ctx;
  const groups = roleGroups(state.personas), now = roleOf(groups, state.personas, state.me?.persona);
  const names = r => r.stacks.map(id => STACK_NAMES[id].replace(/ Stack$/, ''));
  const uses = r => !names(r).length ? 'The family and student side' : r.stacks.length > 10 ? 'Works across every department' : names(r).join(' · ');
  const label = r => r.role_label || r.label;
  const card = r => `<button type="button" class="role" data-role="${esc(r.key)}" data-find="${esc([label(r), r.sees, ...names(r)].join(' ').toLowerCase())}">
      <b>${esc(label(r))}</b><span>${esc(r.sees)}</span><small>${esc(uses(r))}</small></button>`;
  $('#app').innerHTML = `<div class="launch-wrap">
    <header class="lnav"><a class="logo" href="#/">${logo()}</a>${themeBtn}<span class="lnav-r">${state.me?.signed_in ? account(state.me) : ''}</span></header>
    <section class="hero"><div class="eyebrow">Demo ISD, a made-up district</div>
      <h1>Whose day do you want to see?</h1>
      <p>Choose a role, yours or one you\u2019re curious about. You\u2019ll see that person\u2019s to-dos and the work they do. No password, and your changes stay in your own private copy.</p>
      ${problem ? `<div class="notice dark">${esc(problem)}</div>` : ''}
      ${now ? `<p><button type="button" class="cta" data-role="${esc(now.key)}">Continue as ${esc(label(now))}</button></p>` : ''}
      <p><a class="cta ghost" href="#/setup/new">Start your district</a></p>
      <label class="rolefind">Find a role<input type="search" id="rolefind" placeholder="Principal, bus driver, invoices\u2026" autocomplete="off"></label></section>
    <p id="norole" class="muted" role="status" hidden>No role matches that. Try another word, or <a href="#/all">browse by stack</a>.</p>
    ${groups.map(g => `<section class="rolegroup"><h2 class="grouphead">${esc(g.group)}</h2><div class="rolegrid">${g.list.map(card).join('')}</div></section>`).join('')}
    <p class="browse">Looking for one piece of software? <a href="#/all">Browse by stack</a>. Work in a district? <a href="${COMMUNITY}" target="_blank" rel="noopener">Tell us how your district works</a>.</p>${foot(ctx)}</div>`;
  $('#rolefind').addEventListener('input', e => {
    const words = e.target.value.toLowerCase().split(/\s+/).filter(Boolean);
    let any = false;
    document.querySelectorAll('.rolegroup').forEach(g => {
      let n = 0;
      g.querySelectorAll('.role').forEach(b => { const hit = words.every(w => b.dataset.find.includes(w)); b.hidden = !hit; n += hit; });
      g.hidden = !n; any ||= n > 0;
    });
    $('#norole').hidden = any;
  });
  let busy = false;
  bind('[data-role]', 'click', async (e, el) => {
    if (busy) return; busy = true;
    const p = state.personas.find(x => x.key === el.dataset.role), was = el.innerHTML;
    // The first role a visitor picks makes their private copy of the district, which takes a few seconds: say so
    el.setAttribute('aria-busy', 'true');
    if (el.matches('.role')) el.querySelector('small').textContent = 'Opening\u2026 the first time takes a few seconds';
    try {
      // Already this person: nothing to switch
      if (state.me?.persona !== p.key) { const r = await rpc('start_demo', { p_persona: p.key }); if (r && r.allowed === false) throw new Error(r.reason); }
      // A person's day opens on their to-dos. The System Architect and an outside renter have none, so they open their stack.
      // The demo's parent and student open their own page, not an employee's.
      if (LENS[p.key]) location.hash = `#/d/demo/${LENS[p.key]}`;
      else if (p.person && p.stack !== 'core') location.href = '/me'; else go(p.stack);
    } catch (err) { busy = false; el.innerHTML = was; el.removeAttribute('aria-busy'); toast(err.message, 'bad'); }
  });
  bindAccount();
  none(state, problem);
}
