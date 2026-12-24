// The bid page of a district's portal, #/d/<district>/bids (0481). Anyone sees what is out for bid. A firm signs in with an
// email, says who it is, accepts the district's terms, takes the package, and sends a bid that stays sealed until the opening.
// The screens come described from the server (bidder_screen), as staff screens do (0450). Every step checks again there.
import { sb, esc, rpc, toast, problem } from './ui.js';
import { drawScreen } from './shared-screen.js';

const TABS = ['Out for bid', 'My bids'];
const slug = s => s.toLowerCase().replace(/[^a-z0-9]+/g, '-');
const query = () => new URLSearchParams(location.hash.split('?')[1] || '');
const plain = s => String(s ?? '').replace(/ \(demo\)/g, '');

export async function bidsPortal(d, { shell, session, signInBox, wireSignIn }) {
  // A slow answer never draws over the page someone has moved on to
  const here = location.hash, page = here.split('?')[0], moved = () => location.hash !== here;
  const again = () => location.hash.split('?')[0] === page ? bidsPortal(d, { shell, session, signInBox, wireSignIn }) : undefined, p_district = d.slug, top = `<div class="eyebrow">${esc(d.district)}</div><h1>Bids</h1>`;
  const s = await session(), visitor = !!s?.user?.is_anonymous;
  if (moved()) return;
  const stop = words => moved() ? undefined : shell(d, `<section class="hero">${top}${typeof words === 'string' ? `<div class="notice">${esc(words)}</div>` : problem(words)}</section>`, visitor ? null : s);
  const door = async () => {
    let b = []; try { b = (await rpc('public_bids', { p_district })).bids || []; } catch { /* the sign-in still shows */ }
    shell(d, `<section class="hero">${top}<p>What the district is buying. Sign in to get a package, ask a question or send a sealed bid.</p></section>
      ${b.length ? b.map(x => `<section class="card pad"><h2>${esc(plain(x.title))}</h2><p>${esc(x.summary)}</p><p class="muted">${esc(x.id)} · ${esc(x.method)} · Due ${esc(x.due)}</p></section>`).join('') : '<div class="empty">Nothing is out for bid right now.</div>'}
      <section class="card pad">${signInBox('Sign in with your work email.')}</section>`);
    wireSignIn(again);
  };
  if (!s || (visitor && d.slug !== 'demo')) return door();
  let h; try { h = await rpc('bidder_home', { p_district }); } catch (e) { return stop(e); }
  if (moved()) return;
  if (!h.open) return stop('This district does not take bids here.');
  if (!h.bidder && visitor) return door();
  if (!h.bidder) {
    shell(d, `<section class="hero">${top}<p>Tell the district who you are. Every bid you send goes out under this name.</p></section>
      <section class="card pad"><form class="grid2" id="bfirm"><label class="full">Your firm's legal name<input name="f" required></label><label>Your name<input name="c" required autocomplete="name"></label><label>Phone (optional)<input name="p" type="tel" autocomplete="tel"></label>
      <div class="full formactions"><button class="primary">Save</button></div></form><p class="muted small">Signed in as ${esc(s.user?.email || '')}.</p></section>`, s);
    document.querySelector('#bfirm').addEventListener('submit', async e => { e.preventDefault(); const f = new FormData(e.target), b = e.target.querySelector('.primary'); b.disabled = true;
      try { await rpc('register_bidder', { p_district, p_firm: f.get('f'), p_contact: f.get('c'), p_phone: f.get('p') || null }); again(); } catch (x) { toast(x.message, 'bad'); b.disabled = false; } });
    return;
  }
  if (h.terms_due) {
    shell(d, `<section class="hero">${top}<p>Read the district's terms before you go on.</p></section><section class="card"><h2>Terms</h2><div class="ssbody pad">${esc(h.terms)}</div><div class="ssacts"><button type="button" class="primary" id="bterms">I have read these terms and I accept them for ${esc(plain(h.firm))}</button></div></section>`, s);
    document.querySelector('#bterms').addEventListener('click', async e => { e.target.disabled = true; try { await rpc('accept_bidder_terms', { p_district }); again(); } catch (x) { toast(x.message, 'bad'); e.target.disabled = false; } });
    return;
  }
  const q = query(), ref = q.get('ref'), tab = TABS.find(t => slug(t) === q.get('t')) || TABS[0];
  const href = o => { const p = new URLSearchParams(), t = o.screen || tab; if (t !== TABS[0]) p.set('t', slug(t)); if (o.ref) p.set('ref', o.ref); return `#/d/${d.slug}/bids${[...p].length ? '?' + p : ''}`; };
  let j; try { j = await rpc('bidder_screen', { p_district, p_tab: tab, p_ref: ref }); } catch (e) { return stop(e); }
  if (moved()) return;
  shell(d, `<section class="hero"><div class="eyebrow">${esc(d.district)}</div><h1>${esc(plain(h.firm))}</h1><p>${esc(plain(h.contact))}${visitor ? '. You are looking at a made-up firm in your own copy of the demo.' : ''}</p></section>
    <nav class="cptabs" aria-label="Bids">${TABS.map(t => `<a href="${href({ screen: t })}" ${t === tab ? 'aria-current="page"' : ''}>${t}</a>`).join('')}</nav><div id="cpage"></div>`, visitor ? null : s);
  drawScreen(document.querySelector('#cpage'), j, { redraw: again, href, heading: (x, acts) => `<div class="cphead"><h2>${esc(plain(x.title || tab))}</h2>${x.intro ? `<p class="muted">${esc(plain(x.intro))}</p>` : ''}${acts ? `<div>${acts}</div>` : ''}</div>`,
    attach: async (file, a, args) => {
      if (file.size > 26214400) throw new Error('That file is over 25 MB. Send a smaller one, or split it.');
      const { p_sha256, p_ext } = await fingerprint(file);
      const path = await rpc('bidder_upload_path', { p_district, p_id: args.p_id, p_sha256, p_ext });
      if (!path) throw new Error('That file cannot be added. Use a PDF, Word, Excel or picture file, before the deadline.');
      const { error } = await sb.storage.from('sealed-bids').upload(path, file, { contentType: file.type || 'application/octet-stream', upsert: false });
      if (error && !/exists|Duplicate/i.test(error.message)) throw new Error('The file did not finish uploading. Try again.');
      return { ...args, p_sha256, p_ext, p_title: file.name };
    } });
}
const fingerprint = async file => ({ p_sha256: [...new Uint8Array(await crypto.subtle.digest('SHA-256', await file.arrayBuffer()))].map(b => b.toString(16).padStart(2, '0')).join(''), p_ext: (file.name.split('.').pop() || '').toLowerCase().slice(0, 5) });
