// The demo's list of stacks (#/all), beside its people (app/front.js). Loaded when it is opened.
import { $, esc, bind } from './ui.js';
import { CORE, GROUPS, OPERATIONS } from './stacks.js';
import { logo, themeBtn } from './brand.js';
import { foot, none } from './front.js';

export function stacks(ctx, problem) {
  const { state, go, pagesFor, account, bindAccount } = ctx;
  const has = id => state.personas.some(p => p.stack === id);
  const tile = s => `<button class="stack ${s.live && has(s.id) ? 'live' : 'soon'}" data-s="${s.id}" ${s.live && has(s.id) ? '' : 'disabled'}>
      <div class="stacktop">${s.live && has(s.id) ? '<span class="badge live">Live demo</span>' : '<span class="badge">Coming soon</span>'}</div>
      <h3>${esc(s.name)}</h3><div class="tag">${esc(s.tag)}</div><p>${esc(s.blurb)}</p>
      ${s.modules ? `<ul class="mods">${s.modules.map(m => `<li>${esc(m)}</li>`).join('')}</ul>` : ''}
      ${s.live && has(s.id) ? '<span class="open">Open</span>' : ''}</button>`;
  $('#app').innerHTML = `<div class="launch-wrap">
    <header class="lnav"><a class="logo" href="#/">${logo()}</a>${themeBtn}<span class="lnav-r">${['Live demo', esc(state.me?.district || 'Demo ISD, made-up data'), state.me?.signed_in && account(state.me)].filter(Boolean).join(' · ')}</span></header>
    <section class="hero"><div class="eyebrow">Live demo</div>
      <h1>Browse by stack.</h1>
      <p>Each stack opens as its usual role. To see a whole job instead, across every stack it touches, <a href="#/">choose a role</a>.</p>
      ${problem ? `<div class="notice dark">${esc(problem)}</div>` : ''}</section>
    <section class="layer"><div class="layerhead"><span class="eyebrow">Layer 1</span><h2>Core Stack</h2><p>The foundation every other stack plugs into.</p></div>
      <button class="stack core ${has('core') ? 'live' : 'soon'}" data-s="core" ${has('core') ? '' : 'disabled'}>
        <div class="stacktop"><span class="no">00</span><span class="badge live">System administrator</span></div>
        <h3>${esc(CORE.name)}</h3><div class="tag">${esc(CORE.tag)}</div><p>${esc(CORE.blurb)}</p>
        <ul class="mods">${CORE.modules.map(m => `<li>${esc(m)}</li>`).join('')}</ul><span class="open">Open Core</span></button></section>
    <section class="layer"><div class="layerhead"><span class="eyebrow">Layer 2</span><h2>The stacks</h2><p>The day-to-day engine. Your district decides who runs each stack, and every stack works through Core's people, records and events.</p></div>
      ${GROUPS.map(g => ({ g, list: OPERATIONS.filter(s => s.group === g.id).sort((a, b) => !!(b.live && has(b.id)) - !!(a.live && has(a.id))) })).filter(x => x.list.length)
        .map(x => `<div class="stackgroup" data-group="${x.g.id}"><h3 class="grouphead">${esc(x.g.name)}</h3><div class="stackgrid">${x.list.map(tile).join('')}</div></div>`).join('')}</section>
    ${foot(ctx)}
  </div>`;
  bind('.stack.live', 'click', (e, el) => go(el.dataset.s));
  // Start fetching a stack's screens the moment the pointer or a finger reaches its card, so the click finds them ready.
  document.querySelectorAll('.stack.live').forEach(el => ['pointerenter', 'focus', 'touchstart'].forEach(ev =>
    el.addEventListener(ev, () => { pagesFor(el.dataset.s).catch(() => {}); }, { once: true, passive: true })));
  bindAccount();
  none(state, problem);
}
