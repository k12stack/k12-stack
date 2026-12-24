// The contractor's page of a district's portal, #/d/<district>/contractor (0462). A person the district invited signs in with
// that email, accepts the district's terms, and works on their own contract: the same described screens staff have (0450),
// from contractor_screen, which answers for that one contract. Every step is a contractor function that checks again.
import { sb, esc, rpc, toast, problem } from './ui.js';
import { drawScreen } from './shared-screen.js';

const TABS = ['Contract', 'Pay applications', 'Questions', 'Submittals', 'Daily reports', 'Site items', 'Drawings', 'Subcontractors', 'Closeout'];
const slug = s => s.toLowerCase().replace(/[^a-z0-9]+/g, '-');
const query = () => new URLSearchParams(location.hash.split('?')[1] || '');

export async function contractorPortal(d, { shell, session, signInBox, wireSignIn }) {
  // A slow answer never draws over the page someone has moved on to
  const here = location.hash, page = here.split('?')[0], moved = () => location.hash !== here;
  const again = () => location.hash.split('?')[0] === page ? contractorPortal(d, { shell, session, signInBox, wireSignIn }) : undefined, p_district = d.slug, top = `<div class="eyebrow">${esc(d.district)}</div><h1>Contractors</h1>`;
  const s = await session(), visitor = !!s?.user?.is_anonymous;
  if (moved()) return;
  const door = why => { shell(d, `<section class="hero">${top}<p>Pay applications, questions, submittals and daily reports for your firm's contract.</p>${signInBox(why)}</section>`); wireSignIn(again); };
  if (!s || (visitor && d.slug !== 'demo')) return door('Sign in with the email address the district invited.');
  const stop = words => moved() ? undefined : shell(d, `<section class="hero">${top}${typeof words === 'string' ? `<div class="notice">${esc(words)}</div>` : problem(words)}</section>`, visitor ? null : s);
  let h;
  try {
    h = await rpc('contractor_home', { p_district });
    if (!h.contractor && !visitor) { const l = await rpc('link_contractor_account', { p_district }); if (l.linked) h = await rpc('contractor_home', { p_district }); }
  } catch (e) { return stop(e); }
  if (moved()) return;
  if (!h.contractor && visitor) return door('Sign in with the email address the district invited.');
  if (!h.contractor) return stop(`This sign-in did not open for ${s.user?.email || 'this account'}. It opens only for a person the district invited, until their last day. Ask the district's project manager.`);
  if (h.terms_due) {
    shell(d, `<section class="hero">${top}<p>Read the district's terms before you go on.</p></section><section class="card"><h2>Terms</h2><div class="ssbody pad">${esc(h.terms)}</div><div class="ssacts"><button type="button" class="primary" id="cterms">I have read these terms and I accept them</button></div></section>`, s);
    document.querySelector('#cterms').addEventListener('click', async e => { e.target.disabled = true; try { await rpc('accept_contractor_terms', { p_district }); again(); } catch (x) { toast(x.message, 'bad'); e.target.disabled = false; } });
    return;
  }
  const q = query(), contracts = h.contracts || [], k = contracts.find(c => c.cc === q.get('c')) || contracts[0], tab = TABS.find(t => slug(t) === q.get('t')) || TABS[0], p_cc = k.cc;
  const href = o => { const p = new URLSearchParams(); if (contracts.length > 1) p.set('c', o.cc || p_cc); const t = o.screen || tab; if (t !== TABS[0]) p.set('t', slug(t)); if (o.ref) p.set('ref', o.ref); return `#/d/${d.slug}/contractor${[...p].length ? '?' + p : ''}`; };
  let j; try { j = await rpc('contractor_screen', { p_district, p_cc, p_tab: tab, p_ref: q.get('ref') }); } catch (e) { return stop(e); }
  if (moved()) return;
  shell(d, `<section class="hero"><div class="eyebrow">${esc(k.firm)}</div><h1>${esc(k.project)}</h1><p>${esc(h.name)}${visitor ? '. You are looking at a made-up firm in your own copy of the demo.' : ''}</p>
      ${contracts.length > 1 ? `<label>Project <select id="ccc">${contracts.map(c => `<option value="${esc(c.cc)}" ${c.cc === p_cc ? 'selected' : ''}>${esc(c.project)}</option>`).join('')}</select></label>` : ''}</section>
    <nav class="cptabs" aria-label="Your contract">${TABS.map(t => `<a href="${href({ screen: t })}" ${t === tab ? 'aria-current="page"' : ''}>${t}</a>`).join('')}</nav><div id="cpage"></div>`, visitor ? null : s);
  document.querySelector('#ccc')?.addEventListener('change', e => { location.hash = href({ cc: e.target.value }); });
  drawScreen(document.querySelector('#cpage'), j, { redraw: again, href, heading: (x, acts) => `<div class="cphead"><h2>${esc(x.title || tab)}</h2>${x.intro ? `<p class="muted">${esc(x.intro)}</p>` : ''}${acts ? `<div>${acts}</div>` : ''}</div>`,
    attach: async (file, a, args) => {
      const p_sha256 = [...new Uint8Array(await crypto.subtle.digest('SHA-256', await file.arrayBuffer()))].map(b => b.toString(16).padStart(2, '0')).join(''), p_ext = (file.name.split('.').pop() || '').toLowerCase().slice(0, 5);
      if (file.size > 10485760) throw new Error('That file is over 10 MB. Send a smaller one.');
      const path = await rpc('contractor_upload_path', { p_district, p_cc, p_sha256, p_ext }); if (!path) throw new Error('That file cannot be sent here. Use a PDF or a photo.');
      const { error } = await sb.storage.from('district-documents').upload(path, file, { contentType: file.type || 'application/octet-stream', upsert: false });
      if (error && !/exists|Duplicate/i.test(error.message)) throw new Error('The file did not finish uploading. Try again.');
      return { ...args, p_sha256, p_ext, p_title: file.name };
    } });
}
