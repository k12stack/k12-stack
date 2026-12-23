// The front of a district of your own, or of a practice district: Core, its stacks, and the way to add one (app/app.js loads it).
import { $, esc, rpc, toast, bind } from './ui.js';
import { CORE, OPERATIONS } from './stacks.js';
import { logo, themeBtn } from './brand.js';

// ---------- your organization's launcher ----------
export function districtLauncher({ state, go, account, bindAccount, boot, WIKI }, problem) {
  const me = state.me, on = new Set(me.apps || []);
  const tile = s => `<button class="stack live" data-s="${s.id}">
      <div class="stacktop"><span class="badge live">On</span></div>
      <h3>${esc(s.name)}</h3><div class="tag">${esc(s.tag)}</div><p>${esc(s.blurb)}</p><span class="open">Open the stack</span></button>`;
  const offList = OPERATIONS.filter(s => s.live && !on.has(s.id));
  $('#app').innerHTML = `<div class="launch-wrap">
    <header class="lnav"><a class="logo" href="#/">${logo()}</a>${themeBtn}<span class="lnav-r">${esc(me.org.name)} · ${account(me)}</span></header>
    <section class="hero"><div class="eyebrow">${me.org.practice ? 'Practice district · made-up data only, deleted after 7 days' : 'Your organization · cloud pilot'}</div>
      <h1>${esc(me.org.name)}</h1>
      <p>Core sets up your people, org chart, approval paths and settings. Open a stack to work in it. The cloud pilot is for operations data: please don't load student records.</p>
      ${problem ? `<div class="notice dark">${esc(problem)}</div>` : ''}
      <p><a class="cta" href="#/setup">Set up your district</a> <a class="cta ghost" href="/me">Your to-dos</a> <a class="cta ghost" href="#/api">API</a>${me.org.practice ? ' <button class="cta ghost" id="todemo">Back to the demo</button>' : ''}</p></section>
    <section class="layer"><div class="layerhead"><span class="eyebrow">Layer 1</span><h2>Core Stack</h2><p>You set this up as the System Architect.</p></div>
      <button class="stack core live" data-s="core"><div class="stacktop"><span class="no">00</span><span class="badge live">System Architect</span></div>
        <h3>${esc(CORE.name)}</h3><div class="tag">${esc(CORE.tag)}</div><p>${esc(CORE.blurb)}</p><span class="open">Open Core</span></button></section>
    <section class="layer"><div class="layerhead"><span class="eyebrow">Layer 2</span><h2>Your stacks</h2><p>You work in these as the Director.</p></div>
      ${on.size ? `<div class="stackgrid">${OPERATIONS.filter(s => on.has(s.id)).map(tile).join('')}</div>` : '<div class="notice dark">No stacks yet. Add one below.</div>'}
      ${offList.length ? `<div class="addstacks"><h3>Add a stack</h3>${offList.map(s => `<label><input type="checkbox" value="${s.id}"> ${esc(s.name)} <small>${esc(s.tag)}</small></label>`).join('')}
        <button class="primary" id="addstacks">Add selected stacks</button></div>` : ''}</section>
    <footer class="lfoot"><a href="https://k12stack.org/terms" target="_blank" rel="noopener">Terms</a> · <a href="https://k12stack.org/privacy" target="_blank" rel="noopener">Privacy</a> · <a href="${WIKI}" target="_blank" rel="noopener">Guide</a> · <a href="#/start">Switch organization</a></footer>
  </div>`;
  bind('.stack.live', 'click', (e, el) => go(el.dataset.s));
  bindAccount();
  $('#todemo')?.addEventListener('click', async () => { try { await rpc('use_practice', { p_on: false }); state.me = null; boot(); } catch (e) { toast(e.message, 'bad'); } });
  // The server refuses Business and Finance until the CFO is named (0549), so the way there is offered
  const cfoNext = e => { toast(e.message, 'bad'); if (/CFO/.test(e.message)) location.hash = '#/setup'; };
  $('#addstacks')?.addEventListener('click', async () => {
    const ids = [...document.querySelectorAll('.addstacks input:checked')].map(i => i.value);
    if (!ids.length) return toast('Pick at least one stack.', 'bad');
    try { await rpc('add_stacks', { p_app_ids: ids }); toast('Added. You run them as the Director.', 'ok'); await boot(); }
    catch (e) { cfoNext(e); }
  });
}

