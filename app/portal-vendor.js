// The vendor's page of a district's portal, #/d/<district>/vendor (0619). A person the district invited signs in with that email, accepts
// the district's terms, and sees that vendor's orders, invoices and payments: described screens (0450) from vendor_screen, which answers
// for that one vendor. Every step is a vendor function that checks again.
import { sb, esc, rpc, toast, problem } from './ui.js';
import { drawScreen } from './shared-screen.js';

const TABS = ['Orders', 'Invoices and payments', 'Your details'];
const slug = s => s.toLowerCase().replace(/[^a-z0-9]+/g, '-');

export async function vendorPortal(d, tools) {
  const { shell, session, signInBox, wireSignIn } = tools, here = location.hash, page = here.split('?')[0], moved = () => location.hash !== here;
  const again = () => location.hash.split('?')[0] === page ? vendorPortal(d, tools) : undefined, p_district = d.slug, top = `<div class="eyebrow">${esc(d.district)}</div><h1>Vendors</h1>`;
  const s = await session(), visitor = !!s?.user?.is_anonymous;
  if (moved()) return;
  const door = why => { shell(d, `<section class="hero">${top}<p>Your orders from the district, your invoices, and when each one was paid.</p>${signInBox(why)}</section>`); wireSignIn(again); };
  if (!s || (visitor && d.slug !== 'demo')) return door('Sign in with the email address the district invited.');
  const stop = words => moved() ? undefined : shell(d, `<section class="hero">${top}${typeof words === 'string' ? `<div class="notice">${esc(words)}</div>` : problem(words)}</section>`, visitor ? null : s);
  let h;
  try {
    h = await rpc('vendor_home', { p_district });
    // Asked every time: the district may have invited them for another vendor since
    if (!visitor && (await rpc('link_vendor_account', { p_district })).linked) h = await rpc('vendor_home', { p_district });
  } catch (e) { return stop(e); }
  if (moved()) return;
  if (!h.vendor && visitor) return door('Sign in with the email address the district invited.');
  if (!h.vendor) return stop(`This sign-in did not open for ${s.user?.email || 'this account'}. It opens only for a person the district invited. Ask the district's Accounts Payable office.`);
  if (h.terms_due) {
    shell(d, `<section class="hero">${top}<p>Read the district's terms before you go on.</p></section><section class="card"><h2>Terms</h2><div class="ssbody pad">${esc(h.terms)}</div><div class="ssacts"><button type="button" class="primary" id="vterms">I have read these terms and I accept them</button></div></section>`, s);
    document.querySelector('#vterms').addEventListener('click', async e => { e.target.disabled = true; try { await rpc('accept_vendor_terms', { p_district }); again(); } catch (x) { toast(x.message, 'bad'); e.target.disabled = false; } });
    return;
  }
  const q = new URLSearchParams(here.split('?')[1] || ''), all = h.vendors || [], v = all.find(x => x.id === q.get('v')) || all[0], tab = TABS.find(t => slug(t) === q.get('t')) || TABS[0], p_vendor = v.id;
  const href = o => { const p = new URLSearchParams(); if (all.length > 1) p.set('v', o.vendor || p_vendor); const t = o.screen || tab; if (t !== TABS[0]) p.set('t', slug(t)); return `#/d/${d.slug}/vendor${[...p].length ? '?' + p : ''}`; };
  let j; try { j = await rpc('vendor_screen', { p_district, p_vendor, p_tab: tab, p_ref: q.get('ref') }); } catch (e) { return stop(e); }
  if (moved()) return;
  shell(d, `<section class="hero"><div class="eyebrow">${esc(d.district)}</div><h1>${esc(v.name)}</h1><p>${esc(h.name)}${visitor ? '. You are looking at a made-up firm in your own copy of the demo.' : ''}</p>
      ${all.length > 1 ? `<label>Vendor <select id="vven">${all.map(x => `<option value="${esc(x.id)}" ${x.id === p_vendor ? 'selected' : ''}>${esc(x.name)}</option>`).join('')}</select></label>` : ''}</section>
    <nav class="cptabs" aria-label="Your account">${TABS.map(t => `<a href="${href({ screen: t })}" ${t === tab ? 'aria-current="page"' : ''}>${t}</a>`).join('')}</nav><div id="vpage"></div>`, visitor ? null : s);
  document.querySelector('#vven')?.addEventListener('change', e => { location.hash = href({ vendor: e.target.value }); });
  drawScreen(document.querySelector('#vpage'), j, { redraw: again, href, heading: (x, acts) => `<div class="cphead"><h2>${esc(x.title || tab)}</h2>${x.intro ? `<p class="muted">${esc(x.intro)}</p>` : ''}${acts ? `<div>${acts}</div>` : ''}</div>`,
    attach: async (file, a, args) => {
      if (file.size > 10485760) throw new Error('That file is over 10 MB. Send a smaller one.');
      const p_sha256 = [...new Uint8Array(await crypto.subtle.digest('SHA-256', await file.arrayBuffer()))].map(b => b.toString(16).padStart(2, '0')).join(''), p_ext = (file.name.split('.').pop() || '').toLowerCase().slice(0, 5);
      const path = await rpc('vendor_upload_path', { p_district, p_vendor, p_sha256, p_ext }); if (!path) throw new Error('That file cannot be sent here. Use a PDF or a photo.');
      const { error } = await sb.storage.from('district-documents').upload(path, file, { contentType: file.type || 'application/octet-stream', upsert: false });
      if (error && !/exists|Duplicate/i.test(error.message)) throw new Error('The file did not finish uploading. Try again.');
      return { ...args, p_sha256, p_ext, p_title: file.name };
    } });
}
