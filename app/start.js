// Sign in, your organizations, and the setup wizard (#/start). Loaded when it is opened.
// `open` says whether a new district may sign up here (DISTRICT_SIGNUP, app/build-config.mjs).
import { $, esc, rpc, sel, toast, bind } from './ui.js';
import { providerButtons, wireProviders } from './signin.js';
import { OPERATIONS } from './stacks.js';
import { logo, themeBtn, langBtn } from './brand.js';
import { CFO_SAYS, cfoNote } from './setup.js';

export async function startPage({ state, account, bindAccount, later, open, COMMUNITY }) {
  document.body.className = 'launch';
  let me = {}; try { me = await rpc('whoami'); } catch (e) { if (['busy', 'broken'].includes(e.kind)) throw e; /* signed out */ }
  state.me = me;
  const shell = inner => `<div class="launch-wrap"><header class="lnav"><a class="logo" href="#/">${logo()}</a>${langBtn()}${themeBtn}<span class="lnav-r">${account(me)}</span></header>${inner}
    <footer class="lfoot"><a href="https://k12stack.org/terms" target="_blank" rel="noopener">Terms of Service</a> · <a href="https://k12stack.org/privacy" target="_blank" rel="noopener">Privacy Policy</a> · <a href="#/">Back to the demo</a></footer></div>`;
  // The website says the same thing (k12stack.org, "Want to plant it first?"). Change both together.
  const paused = `<p class="notice" id="signup-paused">New district sign-ups are paused. We're looking for a small number of districts to pilot K12 Stack once it's ready for real data. <a href="${COMMUNITY}" target="_blank" rel="noopener">Tell us how your district works</a>.</p>`;
  if (!me.signed_in) {
    $('#app').innerHTML = shell(`<section class="hero start">${open ? `<div class="eyebrow">Cloud pilot</div><h1>Start your district.</h1>
      <p>Sign in, name your organization and pick the stacks you want. You'll get Core plus those stacks, empty and ready to set up. Add more stacks any time.</p>`
      : `<div class="eyebrow">Sign in</div><h1>Sign in to your district.</h1>
      <p>For people whose district is already set up here.</p>`}
      <div class="signin-box">${await providerButtons()}
        <p class="small">By continuing you agree to the <a href="https://k12stack.org/terms" target="_blank" rel="noopener">Terms of Service</a> and <a href="https://k12stack.org/privacy" target="_blank" rel="noopener">Privacy Policy</a>. The pilot is for operations data; don't load student records.</p>
        <p><a href="/class"><b>Class badge or picture</b></a><br><span class="small">For young children whose teacher gave them a badge. No email and no password.</span></p></div>${open ? '' : paused}</section>`);
    bindAccount();
    wireProviders($('#app'), () => later.set('k12.after', '#/start'));
    return;
  }
  let orgs = [], catalog = [];
  try { orgs = await rpc('my_organizations'); } catch { /* none */ }
  if (open) try { catalog = await sel('stack_catalog', 'app_id,name,default_chief,status,sort', q => q.order('sort')); } catch { /* none */ }
  const blurb = id => OPERATIONS.find(s => s.id === id)?.blurb || '';
  $('#app').innerHTML = shell(`<section class="hero start"><div class="eyebrow">Signed in as ${esc(me.email || '')}</div>
      <h1>${orgs.length ? 'Your organizations' : open ? 'Create your organization' : 'No district is linked to this account'}</h1>
      ${orgs.length ? `<div class="orglist">${orgs.map(o => `<div class="orgrow"><b>${esc(o.name)}</b> <small>${esc(o.role)}</small><button class="primary sm" data-org="${o.id}">Open</button></div>`).join('')}</div>${open ? `
        <h2 class="mt">Create another</h2>` : ''}` : open ? '<p>Two minutes: a name, the stacks you want, and the pilot terms.</p>' : ''}
      ${!open ? paused : `<form id="wizard" class="wizard">
        <label>1. Organization name<input name="name" required minlength="2" maxlength="120" placeholder="Smalltown ISD"></label>
        <fieldset><legend>2. Stacks to start with (Core is always on)</legend>
          <div class="pickgroup">
            ${catalog.map(c => { const soon = c.status && c.status !== 'live';
              return `<label class="pick ${soon ? 'soon' : ''}"><input type="checkbox" name="stack" value="${c.app_id}" ${soon ? 'disabled' : c.app_id === 'work_orders' ? 'checked' : ''}><span><b>${esc(c.name)}</b>${soon ? ' <span class="badge">Coming soon</span>' : ''}<small>${esc(blurb(c.app_id))}</small></span></label>`; }).join('')}</div>
          <p class="notice cfonote" hidden>${CFO_SAYS}</p>
        </fieldset>
        <label class="terms"><input type="checkbox" name="terms" required> 3. I agree to the <a href="https://k12stack.org/terms" target="_blank" rel="noopener">Terms of Service</a> and <a href="https://k12stack.org/privacy" target="_blank" rel="noopener">Privacy Policy</a>, and I won't load student records into the cloud pilot.</label>
        <p class="small">You'll be the System Architect (you set up Core) and the Director of each stack you pick, and you can switch between the two. Approvals still need a second person, so invite your team in Core › People.</p>
        <button class="primary big" type="submit">Create organization</button>
      </form>`}</section>`);
  bindAccount();
  bind('[data-org]', 'click', async (e, b) => {
    try { const r = await rpc('choose_organization', { p_org: b.dataset.org }); if (r.allowed === false) return toast(r.reason, 'bad'); state.me = null; location.hash = '#/'; }
    catch (err) { toast(err.message, 'bad'); }
  });
  if ($('#wizard')) cfoNote($('#wizard'), 'stack');
  $('#wizard')?.addEventListener('submit', async e => {
    e.preventDefault();
    const f = new FormData(e.target);
    try {
      const r = await rpc('create_organization', { p_name: f.get('name'), p_stacks: f.getAll('stack'), p_accept_terms: f.get('terms') === 'on' });
      if (r.allowed === false) return toast(r.reason, 'bad');
      toast(`${f.get('name')} is ready.`, 'ok'); state.me = null; location.hash = f.getAll('stack').includes('business_office') ? '#/setup' : '#/';
    } catch (err) { toast(err.message, 'bad'); }
  });
}
