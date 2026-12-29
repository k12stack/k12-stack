// District portals: stable links a district puts on its own website.
//   #/d/<district>            every portal the district has open
//   #/d/<district>/family     the family portal (parents, guardians and the family members they invite)
//   #/d/<district>/teacher   the teacher portal (classes and what is waiting to be graded)
//   #/d/<district>/staff      staff sign-in
//   #/d/<district>/jobs       the district's open jobs (applications use the K12 Stack careers pages)
//   #/d/<district>/rentals    facility rentals for community groups
//   #/d/<district>/bond       the public bond dashboard
//   #/d/<district>/budget     the budget book the finance chief published (budget-book.js)
//   #/d/<district>/records    file a public information request and follow it (portal-records.js); /records/delivery/<token> opens released records
//   #/d/<district>/board      agendas, approved minutes and recordings of the Board (or a link to the district's own page)
//   #/d/<district>/policies   the adopted policies the district made public (0362)
//   #/d/<district>/grievance  how to file a grievance; signed in, a person files and follows their own (0363)
//   #/d/<district>/trustee    the trustee portal: packets and their papers, questions for staff, the trustee's own training record
//   #/d/<district>/plans      the improvement plans a person put in public; plans/plan/<id> is one of them
//   #/d/<district>/trustee/packet/<id>   one published packet
//   #/d/<district>/contractor a firm's own contract: pay applications, questions, submittals and daily reports
//   #/d/<district>/vendor     a vendor's own orders, invoices and payments; /vendor/order/<token> is one order, opened from the district's email
//   #/d/<district>/bids       what is out for bid, its package, and a firm's sealed bids
// Welcome and invitation emails link to #/d/<district>/family/welcome/<token> and #/d/<district>/family/invite/<token>.
// Every decision is made by a server function; this file only shows and asks.
import { sb, $, esc, rpc, toast, day, when, pill, problem, openDialog, closeDialog } from './ui.js';
import { partLine, partFailed, outLink } from './parts.js';
import { openTool, linkList } from './cloud.js';
import { providerButtons, wireProviders } from './signin.js';
import { familyBus } from './family-bus.js';
import { langBtn } from './brand.js';

let H = { logo: () => 'K12 Stack', themeBtn: '' };
const later = { get: k => { try { return sessionStorage.getItem(k); } catch { return null; } },
                set: (k, v) => { try { sessionStorage.setItem(k, v); } catch { /* ignore */ } } };
const AREAS = [['grades', 'Grades'], ['attendance', 'Attendance'], ['discipline', 'Discipline'], ['fees', 'Fees'], ['messages', 'Messages'], ['transportation', 'Transportation']];
const SCOPES = { grades: 'Grades', attendance: 'Attendance', fees_view: 'See fees', fees_pay: 'Pay fees', discipline: 'Discipline', messages: 'Messages', transportation: 'Transportation' };
const scopeWords = list => (list || []).map(s => SCOPES[s] || s).join(', ');

const session = async () => (await sb.auth.getSession()).data.session;
const realSession = async () => { const s = await session(); return s && !s.user?.is_anonymous ? s : null; };

function shell(d, inner, s) {
  document.body.className = 'launch portal';
  const color = d?.color || '#1F4E79';
  $('#app').innerHTML = `<div class="launch-wrap" style="--dc:${esc(color)}"><header class="lnav"><a class="logo" href="${d?.slug ? `#/d/${esc(d.slug)}` : '#/'}">${d?.logo ? `<img src="${esc(d.logo)}" alt="" class="dlogo">` : ''}${esc(d?.district || 'K12 Stack')}</a>${langBtn()}${H.themeBtn}
    <span class="lnav-r">${d?.website ? `<a href="${esc(d.website)}" rel="noopener">District website</a>` : ''}${s ? `${s.user?.email ? ` · ${esc(s.user.email)}` : ''} · <button class="linkbtn" id="pout">Sign out</button>` : ''}</span></header>
    ${d?.sample ? '<div class="notice">Sample district. Everything here is made up.</div>' : ''}${inner}
    <footer class="lfoot">Runs on K12 Stack, free and open-source software the district owns. <a href="https://github.com/k12stack/k12-stack" target="_blank" rel="noopener">Source</a> · <a href="https://k12stack.org/privacy" target="_blank" rel="noopener">Privacy</a> · <a href="https://k12stack.org/terms" target="_blank" rel="noopener">Terms</a></footer></div>`;
  $('#pout')?.addEventListener('click', async () => {
    // What a student wrote without a signal goes at sign out, so they are told first
    let left = []; try { left = Object.keys(localStorage).filter(k => k.startsWith(`k12.later.${s?.user?.id}.`)); } catch { /* nothing is kept here */ }
    if (left.length && !await sureToLeave(left.length)) return;
    await (await import('./class-push.js')).forgetDevice().catch(() => {});
    await sb.auth.signOut(); portalRoute(H); });
}
const sureToLeave = n => new Promise(done => openDialog('Work here is not turned in', `<p>${n === 1 ? 'One piece of work is' : `${n} pieces of work are`} kept only on this computer. Signing out deletes ${n === 1 ? 'it' : 'them'}.</p><div class="formactions"><button type="button" class="ghost" data-stay>Stay signed in</button><button type="button" class="primary" data-go>Sign out and delete</button></div>`, d => {
  const end = yes => { closeDialog(); done(yes); }; d.querySelector('[data-stay]').addEventListener('click', () => end(false)); d.querySelector('[data-go]').addEventListener('click', () => end(true)); d.addEventListener('close', () => done(false), { once: true }); }));
const notFound = () => shell(null, `<section class="hero"><h1>We couldn't find that district</h1><p>Check the link on the district's website.</p></section>`);

// Google, or a code emailed to any address. Either way the email is verified before anything links.
function signInBox(why) {
  return `<div class="signin-box"><p>${why}</p><span class="providers"></span>
    <div class="or"><span>or use any email</span></div>
    <form id="otp" class="otp" novalidate><label>Email<input type="email" name="email" autocomplete="email" required placeholder="you@example.com"></label>
      <button class="big" type="submit">Email me a sign-in code</button></form></div>`;
}
function wireSignIn(again, ways = null) {
  const box = document.querySelector('.signin-box .providers');
  if (ways && !ways.some(w => w.id === 'email')) document.querySelectorAll('.signin-box .or, #otp').forEach(x => x.remove());   // the district's students don't use codes
  if (box) providerButtons(ways).then(h => { box.innerHTML = h; wireProviders(box, () => later.set('k12.after', location.hash)); });
  const f = $('#otp');
  if (!f) return;
  let email = '';
  f.addEventListener('submit', async e => {
    e.preventDefault();
    const btn = f.querySelector('button[type=submit]'); btn.disabled = true;
    try {
      if (!email) {
        const typed = String(f.email.value || '').trim().toLowerCase();
        if (!/^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(typed)) return toast('Enter a whole email address, like name@example.com.', 'bad');
        if ((await session())?.user?.is_anonymous) await sb.auth.signOut();
        const { error } = await sb.auth.signInWithOtp({ email: typed, options: { shouldCreateUser: true } });
        if (error) return toast(/rate|seconds/i.test(error.message) ? 'Please wait a minute before asking for another code.' : "We couldn't send a code just now. Try again in a moment.", 'bad');
        email = typed;
        f.innerHTML = `<p>We sent a sign-in code to <b>${esc(email)}</b>. Check your spam folder if it isn't there in a minute.</p>
          <label>Code<input name="code" inputmode="numeric" autocomplete="one-time-code" maxlength="10" required></label>
          <button class="primary big" type="submit">Sign in</button>`;
        f.code.focus();
        return;
      }
      const token = String(f.code.value || '').replace(/\D/g, '');
      if (token.length < 6) return toast('Enter the code from the email.', 'bad');
      const { error } = await sb.auth.verifyOtp({ email, token, type: 'email' });
      if (error) return toast(/expired|invalid/i.test(error.message) ? 'That code didn\'t work or has expired.' : "We couldn't check that code just now. Try again in a moment.", 'bad');
      again();
    } finally { const b = f.querySelector('button[type=submit]'); if (b) b.disabled = false; }
  });
}

// ---------------------------------------------------------------- router
export async function portalRoute(helpers) {
  H = { ...H, ...helpers };
  const m = location.hash.match(/^#\/d\/([a-z0-9-]+)(?:\/([a-z]+))?(?:\/(welcome|invite|packet|plan|delivery|order|work|quiz|class)\/([0-9a-f.-]+))?/);
  if (!m) return notFound();
  const [, slug, portal, action, token] = m;
  let d;
  const asked = /^sandbox-[0-9a-f]{12}$/.test(slug) ? 'demo' : slug;
  // A district's pages open with no sign-in at all (0352): a whole campus shares one internet address, and the sign-in
  // service limits anonymous sign-ins by address. Only the demo needs one, to find the visitor's own copy.
  let s0 = await session();
  if (!s0 && asked === 'demo') { try { await sb.auth.signInAnonymously(); s0 = true; } catch { /* the lookup below still answers */ } }
  try { d = await rpc(s0 ? 'district_portals' : 'public_portals', { p_district: asked }); } catch (e) { if (['busy', 'broken'].includes(e.kind)) throw e; d = null; }
  if (!d?.found) return notFound();
  // Once a visitor has opened the demo, "demo" finds their own copy and the answer carries the copy's name. The public
  // lookups only find a copy through "demo", so links and lookups keep that. Booking a room keeps the name it was given.
  d.own = d.slug; d.slug = asked;
  const open = k => (d.portals || []).find(p => p.key === k && p.open);
  if (!portal) return directory(d);
  if (portal === 'staff') { location.hash = '#/start'; return; }
  if (portal === 'bond') { location.hash = `#/public/${slug}`; return; }
  // Turned off, a person still reads the grievances they filed: the server says what is left to show
  if (portal === 'grievance' || (portal === 'policies' && open(portal))) return boardScreen(d, portal);
  if (portal === 'records' && action === 'delivery') return (await import('./portal-records.js')).recordsPortal({ d, shell, action, token });   // a link already sent works whether or not the page is open
  if (portal === 'vendor' && action === 'order') return (await import('./portal-order.js')).orderPage(d, { shell, token });   // so does an order: most vendors have no sign-in
  if (!open(portal)) return shell(d, `<section class="hero"><h1>This portal isn't open</h1><p>${esc(d.district)} doesn't offer it yet. <a href="#/d/${esc(slug)}">See every portal</a>.</p></section>`);
  if (portal === 'family') return family(d, action, token);
  if (portal === 'student') return studentPortal(d, ['work', 'quiz', 'class'].includes(action) ? action : null, token);
  if (portal === 'teacher') return teacherPortal(d);
  if (portal === 'jobs') return jobs(d);
  if (portal === 'rentals') return rentals(d);
  if (portal === 'finance') return spending(d);
  if (portal === 'budget') return (await import('./budget-book.js')).budgetPortal(d, shell);
  if (portal === 'board') return board(d);
  if (portal === 'plans') return (await import('./paper.js')).plansPortal(d, action === 'plan' ? token : null, shell);
  if (portal === 'records') return (await import('./portal-records.js')).recordsPortal({ d, shell });
  if (portal === 'trustee') return trustee(d, action === 'packet' ? token : null);
  if (portal === 'contractor') return (await import('./portal-contractor.js')).contractorPortal(d, { shell, session, signInBox, wireSignIn });
  if (portal === 'vendor') return (await import('./portal-vendor.js')).vendorPortal(d, { shell, session, signInBox, wireSignIn });
  if (portal === 'bids') return (await import('./portal-bids.js')).bidsPortal(d, { shell, session, signInBox, wireSignIn });
  return directory(d);
}

// ---------------------------------------------------------------- the directory
function directory(d) {
  const ps = (d.portals || []).filter(p => p.open);
  shell(d, `<section class="hero"><div class="eyebrow">${esc(d.city ? `${d.city}, ${d.state}` : d.state || '')}</div><h1>${esc(d.district)}</h1>
      <p>Choose where you're headed.</p></section>
    <div class="portalgrid">${ps.map(p => `<a class="card portalcard" href="#/d/${esc(d.slug)}/${esc(p.key)}"><h2>${esc(p.name)}</h2>
      <p>${esc(p.blurb)}</p>${p.key === 'jobs' && p.count ? `<span class="small">${p.count} open now</span>` : ''}</a>`).join('')}</div>`);
}

// ---------------------------------------------------------------- spending (BF-33), only when the district turns it on
async function spending(d) {
  let f; try { f = await rpc('public_finance', { p_district: d.slug }); } catch (e) { if (['busy', 'broken'].includes(e.kind)) throw e; f = null; }
  if (!f?.open) return shell(d, `<section class="hero"><h1>This page isn't open</h1><p>${esc(d.district)} doesn't publish it here. <a href="#/d/${esc(d.slug)}">See every portal</a>.</p></section>`);
  const usd = n => (+n).toLocaleString('en-US', { style: 'currency', currency: 'USD' });
  shell(d, `<section class="hero"><h1>Spending and budget</h1><p>Fiscal year ${esc(f.fiscal_year)}. ${esc(f.note)}</p></section>
    <section class="card"><h2>Budget by function</h2><table class="tbl"><thead><tr><th>Function</th><th class="num">Budget</th><th class="num">Spent</th></tr></thead><tbody>
      ${f.budget.map(b => `<tr><td>${esc(b.function)}</td><td class="num">${usd(b.budget)}</td><td class="num">${usd(b.actual)}</td></tr>`).join('')}</tbody></table></section>
    <section class="card"><h2>Payments, the last 12 months</h2><table class="tbl"><thead><tr><th>Paid</th><th>To</th><th class="num">Amount</th></tr></thead><tbody>
      ${f.register.map(p => `<tr><td>${esc(p.paid_on)}</td><td>${esc(p.payee)}</td><td class="num">${usd(p.amount)}</td></tr>`).join('') || '<tr><td colspan="3">No payments to show.</td></tr>'}</tbody></table></section>`);
}

// ---------------------------------------------------------------- the Board's public page (Governance phase 5)
// Only what a person published, the Board approved, or the district filed as online. A closed section, draft minutes,
// a packet and a trustee's question are never on it. Where the district links to its own site, this page is a signpost.
const usd = n => (+n).toLocaleString('en-US', { style: 'currency', currency: 'USD' });
const clock = t => { const [h, m] = String(t || '').split(':').map(Number); return Number.isInteger(h) && Number.isInteger(m) ? `${h % 12 || 12}:${String(m).padStart(2, '0')} ${h < 12 ? 'AM' : 'PM'}` : ''; };
const https = u => /^https:\/\/\S+$/.test(u || '') ? u : null;
async function board(d) {
  await import('./gov-style.js');
  let b; try { b = await rpc('public_board', { p_district: d.slug }); } catch (e) { if (['busy', 'broken'].includes(e.kind)) throw e; b = null; }
  if (!b?.open) return shell(d, `<section class="hero"><h1>This page isn't open</h1><p>${esc(d.district)} hasn't chosen where to publish Board agendas and minutes. <a href="#/d/${esc(d.slug)}">See every portal</a>.</p></section>`);
  if (b.mode === 'link') return shell(d, `<section class="hero"><div class="eyebrow">${esc(d.district)}</div><h1>Board meetings</h1>
    <p>${esc(d.district)} keeps its agendas, minutes and recordings on its own website.</p><p><a class="primary big" href="${esc(https(b.url) || '#')}" rel="noopener">Go to the Board page</a></p></section>`);
  const ms = b.meetings || [];
  shell(d, `<section class="hero"><div class="eyebrow">${esc(d.district)}</div><h1>Board meetings</h1>
    <p>Agendas as the district published them, minutes once the Board has approved them, and recordings once the district has put them online.</p></section>` +
    (ms.length ? ms.map(m => `<section class="card"><h2>${esc(day(m.date))}, ${esc(m.kind)} meeting</h2>
      <p class="small">${[clock(m.time), m.place].filter(Boolean).map(esc).join(' · ')}</p>
      ${m.agenda ? `<details><summary>Agenda, version ${esc(m.agenda.version)}</summary><pre class="govpre">${esc(m.agenda.body)}</pre></details>` : ''}
      ${m.minutes ? `<details><summary>Minutes, approved ${esc(day(m.minutes.approved_at))}</summary><pre class="govpre">${esc(m.minutes.body)}</pre></details>` : '<p class="small">Minutes are posted after the Board approves them.</p>'}
      ${(m.recordings || []).length ? `<p>${m.recordings.map(r => https(r.url) ? `<a href="${esc(r.url)}" target="_blank" rel="noopener">${esc(r.title)}</a> <span class="small">(${esc(r.kind.toLowerCase())})</span>` : '').filter(Boolean).join(' · ')}</p>` : ''}</section>`).join('')
      : '<section class="card"><p>No agenda has been published yet.</p></section>'));
}

// ---------------------------------------------------------------- public policy and grievances (0362, 0363)
// The server answers in the shape the iPhone app draws too (public_board_screen); app/gov-screens.js draws it here.
async function boardScreen(d, portal) {
  const { draw, withParams, wireSearch } = await import('./gov-screens.js');
  const s = await realSession(), home = `#/d/${d.slug}/${portal}`, q = new URLSearchParams(location.hash.split('?')[1] || ''), ref = q.get('r'), again = () => boardScreen(d, portal);
  let o;
  try { o = await rpc('public_board_screen', { p_district: d.slug, p_screen: portal === 'policies' ? 'Policies' : 'Grievance', p_ref: ref, p_q: q.get('q') }); }
  catch (e) { if (!['said', 'denied'].includes(e.kind)) throw e; return shell(d, `<section class="hero"><h1>That page isn't here</h1><p>${esc(e.message)} <a href="${esc(home)}">Go back</a>.</p></section>`, s); }
  const v = draw(o, { href: (_, r) => withParams(home, { r }), again, back: ref ? `<a href="${esc(home)}">All policies</a>` : `<a href="#/d/${esc(d.slug)}">${esc(d.district)}</a>` });
  shell(d, v.html + (o.signin ? signInBox(esc(o.signin)) : ''), s);
  const app = $('#app'); v.wire(app); wireSearch(app, home, ref);
  if (o.signin) wireSignIn(again);
}
// Papers open with the trustee's own sign-in: no link is made that someone else could use
async function wirePapers(fn, slug, extra = {}) {
  const { openPaper } = await import('./gov-screens.js');
  document.querySelectorAll('[data-paper]').forEach(b => b.addEventListener('click', async () => { b.disabled = true;
    try { await openPaper(await rpc(fn, { p_district: slug, ...extra, [fn === 'trustee_paper' ? 'p_document' : 'p_paper']: b.dataset.paper })); } catch (e) { toast(e.message, 'bad'); }
    b.disabled = false; }));
}

// ---------------------------------------------------------------- the trustee portal
// A trustee signs in with the email Board Services has on file. Staff see how many times a packet was opened, never who opened it,
// and the portal says so. A question becomes a task for Board Services and the answer goes to every trustee.
async function trustee(d, packet) {
  await import('./gov-style.js');
  const s = await realSession();
  const top = '<div class="eyebrow">' + esc(d.district) + '</div><h1>Trustee portal</h1>';
  // In the demo, they look around as its Board President
  let h = null;
  if (!s && d.sample) { try { h = await rpc('trustee_home', { p_district: d.slug }); } catch (e) { if (['busy', 'broken'].includes(e.kind)) throw e; h = null; } }
  if (!s && !h?.trustee) {
    shell(d, `<section class="hero">${top}<p>Packets, questions for staff, and your own training record.</p>${signInBox('Sign in with the email address Board Services has on file for you.')}</section>`);
    return wireSignIn(() => trustee(d));
  }
  const slug = d.slug, again = () => trustee(d, packet);
  const fail = e => shell(d, `<section class="hero">${top}${problem(e)}</section>`, s);
  try {
    h ??= await rpc('trustee_home', { p_district: slug });
    if (!h.trustee) { const l = await rpc('link_trustee_account', { p_district: slug }); if (l.linked) h = await rpc('trustee_home', { p_district: slug }); }
  } catch (e) { return fail(e); }
  if (!h.trustee) return shell(d, `<section class="hero">${top}<div class="govnote">The trustee portal did not open for ${esc(s.user?.email || 'this account')}. It opens only for the email Board Services has on file. Ask Board Services to check it.</div></section>`, s);

  if (packet) {
    let k; try { k = await rpc('trustee_packet', { p_district: slug, p_packet: packet }); } catch (e) { return fail(e); }
    if (!k?.allowed) return shell(d, `<section class="hero">${top}<div class="govnote">${esc(k?.reason || 'That packet is not available.')} <a href="#/d/${esc(slug)}/trustee">Back to the trustee portal</a></div></section>`, s);
    shell(d, `<section class="hero"><div class="eyebrow">${esc(d.district)}</div><h1>Packet for the ${esc(day(k.meeting.date))} ${esc(k.meeting.kind)} meeting</h1>
      <p><a href="#/d/${esc(slug)}/trustee">Back to the trustee portal</a></p></section>
      ${k.agenda_changed ? '<div class="govnote">The agenda has changed since this packet was published. Board Services will publish a new one.</div>' : ''}${k.note ? `<p>${esc(k.note)}</p>` : ''}
      <div class="govnote">Version ${esc(k.version)}, published ${esc(day(k.published_at))}. Opening a packet is counted, not named: staff see how many trustees have opened it, never which ones.${k.closed_left_out ? ` ${k.closed_left_out} closed-session item${k.closed_left_out === 1 ? ' is' : 's are'} not in the packet.` : ''}</div>` +
      (k.items || []).map(i => `<section class="card"><h2>${esc(i.position)}. ${esc(i.title)}</h2>
        <p class="small">${[i.section, i.action_type, i.amount != null ? usd(i.amount) : null, i.funding_source].filter(Boolean).map(esc).join(' · ')}</p>
        ${i.summary ? `<p>${esc(i.summary)}</p>` : ''}${i.background ? `<p>${esc(i.background)}</p>` : ''}${i.recommendation ? `<p><b>Staff recommendation.</b> ${esc(i.recommendation)}</p>` : ''}
        ${(i.documents || []).length ? `<h3>Papers</h3><ul>${i.documents.map(x => `<li>${esc(x.title)} ${x.file ? `<button type="button" class="ghost sm" data-paper="${esc(x.id)}" aria-label="Open ${esc(x.title)}">Open</button>` : '<span class="small">No file is stored for this one. Ask Board Services.</span>'}</li>`).join('')}</ul>` : ''}</section>`).join('') +
      `<p class="small">Fingerprint of this packet: <code>${esc(k.fingerprint || '')}</code></p>`, s);
    return wirePapers('trustee_paper', slug, { p_packet: packet });
  }

  const m = h.member, meetings = h.meetings || [], qs = h.questions || [], tr = h.training || [], closed = h.closed_papers || [];
  shell(d, `<section class="hero">${top}<p>${esc(m.name)}${m.office ? `, ${esc(m.office)}` : ''}.</p></section>` +
    `<section class="card"><h2>Upcoming meetings</h2>${meetings.length ? meetings.map(x => `<div class="govitem"><div><b>${esc(day(x.date))}</b>, ${esc(x.kind)} meeting <span class="small">${[clock(x.time), x.place].filter(Boolean).map(esc).join(' · ')}</span></div>
        <div class="small">${x.agenda_published ? 'Agenda published.' : 'No agenda yet.'} ${x.packet ? `Packet version ${esc(x.packet.version)}, ${x.packet.items} item${x.packet.items === 1 ? '' : 's'}${x.packet.closed_left_out ? `, ${x.packet.closed_left_out} closed-session left out` : ''}. ${x.packet.opened ? pill('You opened it', 'ok') : pill('Not opened yet', 'warn')}${x.packet.agenda_changed ? ' ' + pill('The agenda has changed since', 'warn') : ''}` : 'No packet yet.'}</div>
        <div>${x.packet ? `<a class="primary" href="#/d/${esc(slug)}/trustee/packet/${esc(x.packet.id)}">Open the packet</a> ` : ''}
          <details><summary>Ask staff a question</summary><form class="ask" data-m="${esc(x.id)}"><label>About<select name="item"><option value="">The meeting in general</option>${(x.items || []).map(i => `<option value="${esc(i.id)}">${esc(i.title)}</option>`).join('')}</select></label>
          <label>Your question<textarea name="q" rows="3" maxlength="2000" required></textarea></label><button class="primary" type="submit">Send to Board Services</button></form></details></div></div>`).join('')
      : '<p>No upcoming meeting is scheduled.</p>'}</section>` +
    (closed.length ? `<section class="card"><h2>Closed-session papers</h2><p class="small">Released to you by the head of Board Services. Each closes when the meeting day is over. Do not share one or ask about it here. Looks are counted, never named.</p><ul>${closed.map(c => `<li><b>${esc(c.title)}</b> <span class="small">${esc(day(c.date))} ${esc(c.kind)} meeting</span> <button type="button" class="ghost sm" data-paper="${esc(c.id)}" aria-label="Open ${esc(c.title)}">Open</button></li>`).join('')}</ul></section>` : '') +
    `<section class="card"><h2>Questions</h2><p class="small">Board Services answers every question, and the answer goes to every trustee, so no trustee has information the others do not. Do not put anything from a closed session in a question.</p>${qs.length ? qs.map(q => `<div class="govitem"><div><b>${esc(q.asked_by)}</b> <span class="small">${esc(when(q.asked_at))}${q.item ? ` · about <span data-own>${esc(q.item)}</span>` : ''}</span></div>
        <div data-own>${esc(q.question)}</div>${q.answer ? `<div class="govnote"><span data-own>${esc(q.answer)}</span> <span class="small">Answered ${esc(when(q.answered_at))}</span></div>` : `<div class="small">${pill('Waiting for an answer', 'warn')} ${q.mine ? `<button class="linkbtn" data-wd="${esc(q.id)}">Withdraw</button>` : ''}</div>`}</div>`).join('') : '<p>No questions yet.</p>'}</section>` +
    `<section class="card"><h2>Your training</h2>${tr.length ? `<table class="tbl"><thead><tr><th>Requirement</th><th>Where it comes from</th><th class="num">Hours</th><th>Due</th><th>Status</th></tr></thead><tbody>${tr.map(t => `<tr><td>${esc(t.name)}</td><td>${esc(t.basis || '')}</td><td class="num">${esc(t.hours_done)} of ${esc(t.hours_needed)}</td><td>${t.due_on ? esc(day(t.due_on)) : ''}</td><td>${pill(t.status, t.status === 'Complete' ? 'ok' : t.status === 'Overdue' ? 'bad' : t.status === 'Due soon' ? 'warn' : '')}${t.note ? `<div class="small">${esc(t.note)}</div>` : ''}</td></tr>`).join('')}</tbody></table>`
      : '<p>No training is being tracked for you yet.</p>'}<p class="small">Board Services records each completion. Ask them if something here is wrong.</p></section>`, s);

  if (closed.length) wirePapers('trustee_closed_paper', slug);
  // A notice in this browser when a packet is ready, replaced or withdrawn (0811)
  import('./class-push.js').then(c => c.deviceRow([...document.querySelectorAll('.card')].at(-1), `trustee:${slug}`, !s || d.sample)).catch(() => {});
  document.querySelectorAll('form.ask').forEach(f => f.addEventListener('submit', async e => {
    e.preventDefault();
    const btn = f.querySelector('button'); btn.disabled = true;
    try { await rpc('ask_trustee_question', { p_district: slug, p_meeting: f.dataset.m, p_item: f.item.value || null, p_question: f.q.value }); toast('Sent to Board Services.', 'ok'); again(); }
    catch (err) { toast(err.message, 'bad'); btn.disabled = false; }
  }));
  document.querySelectorAll('[data-wd]').forEach(b => b.addEventListener('click', async () => {
    try { await rpc('withdraw_trustee_question', { p_district: slug, p_question: b.dataset.wd }); toast('Withdrawn.', 'ok'); again(); } catch (err) { toast(err.message, 'bad'); }
  }));
}

// ---------------------------------------------------------------- jobs
async function jobs(d) {
  let r;
  r = await rpc('public_jobs', { p_district: d.slug, p_limit: 100 });
  const list = r.jobs || [];
  shell(d, `<section class="hero"><div class="eyebrow">${esc(d.district)}</div><h1>Jobs</h1><p>${list.length} open position${list.length === 1 ? '' : 's'}. One K12 Stack profile works for every district.</p></section>
    ${d.sample ? '<div class="notice" id="samplejobs"><b>These are sample postings.</b> The jobs aren’t real and nobody is hiring for them. They show how a district’s listings work.</div>' : ''}
    <div class="joblist">${list.map(j => `<a class="card jobcard" href="#/careers/${esc(d.slug)}/${esc(j.job_no)}"><h2>${esc(j.title)}</h2>${j.sample ? pill('Sample posting', 'warn') : ''}
      <p class="small">${[j.campus, j.employment_type, j.pay].filter(Boolean).map(esc).join(' · ')}</p>
      <span class="small">${j.closes ? `Apply by ${esc(day(j.closes))}` : 'Open until filled'}</span></a>`).join('') || '<p>No open jobs right now.</p>'}</div>`);
}

// ---------------------------------------------------------------- facility rentals
async function rentals(d) {
  const s = await realSession();
  if (!s) {
    shell(d, `<section class="hero"><div class="eyebrow">${esc(d.district)}</div><h1>Facility rentals</h1>
      <p>Request a gym, field or room for your group. The district confirms your insurance and rate class before approving.</p>
      ${signInBox('Sign in to request a space or see your bookings.')}</section>`);
    return wireSignIn(() => rentals(d));
  }
  let me = {}; try { me = await rpc('whoami'); } catch (e) { if (['busy', 'broken'].includes(e.kind)) throw e; /* new account */ }
  if (me.renter_org) { location.hash = '#/facility_rentals'; return; }
  shell(d, `<section class="hero"><div class="eyebrow">${esc(d.district)}</div><h1>Register your group</h1>
    <p>Once. Then request spaces and track your bookings here.</p>
    <form id="reg" class="wizard"><label>Organization name<input name="org" required minlength="2" placeholder="Cedar Springs Youth Soccer"></label>
      <label>Your name<input name="name" required></label><label>Email<input name="email" type="email" required value="${esc(s.user?.email || '')}"></label>
      <label>Phone<input name="phone" type="tel"></label><button class="primary big">Register</button></form></section>`, s);
  $('#reg').addEventListener('submit', async e => {
    e.preventDefault();
    const f = e.target;
    try {
      const r = await rpc('register_renter', { p_org_name: f.org.value, p_contact_name: f.name.value, p_email: f.email.value, p_phone: f.phone.value || null, p_district: d.own });
      if (r.allowed === false) return toast(r.reason, 'bad');
      toast('Registered. The district reviews new groups before the first booking.', 'ok');
      location.hash = '#/facility_rentals';
    } catch (err) { toast(err.message, 'bad'); }
  });
}

// ---------------------------------------------------------------- the family portal
// In the demo, a visitor who chose the made-up parent or student opens this page as them, with no email of their own. Anyone else
// who is only visiting is asked to sign in, as before.
const demoLens = async (d, kind) => { if (d.slug !== 'demo') return null; const s = await session(); if (!s?.user?.is_anonymous) return null;
  try { return ((await rpc('whoami'))?.lenses || []).some(l => l.kind === kind) ? s : null; } catch { return null; } };

async function family(d, action, token) {
  const visitor = await demoLens(d, 'family'), s = visitor || await realSession();
  if (!s) {
    const why = action === 'welcome' ? 'Sign in with the email address your welcome came to. Your account links to your students automatically.'
      : action === 'invite' ? 'Sign in with the email address the invitation came to.'
      : 'Sign in with the email address the campus has on file for you.';
    shell(d, `<section class="hero"><div class="eyebrow">${esc(d.district)}</div><h1>Family portal</h1>
      <p>See your students, and invite grandparents, sitters or tutors to see what you choose.</p>${signInBox(esc(why))}</section>`);
    return wireSignIn(() => family(d, action, token));
  }
  // Link the account first: a welcome link, an invitation, or the email on file
  try {
    if (action === 'welcome') {
      const r = await rpc('claim_family_account', { p_token: token });
      if (r.allowed === false) toast(r.reason, 'bad'); else toast('Your family account is ready.', 'ok');
      history.replaceState(null, '', `#/d/${d.slug}/family`);
    } else if (action === 'invite') {
      const r = await rpc('accept_family_invitation', { p_token: token });
      if (r.allowed === false) toast(r.reason, 'bad'); else toast('Invitation accepted.', 'ok');
      history.replaceState(null, '', `#/d/${d.slug}/family`);
    } else if (!visitor) {
      await rpc('link_family_account', { p_district: d.slug });
    }
  } catch (e) { toast(e.message, 'bad'); }
  if (await (await import('./portal-family.js')).familyPage({ d, s, shell, visitor: !!visitor })) return;
  let h;
  h = await rpc('family_home');
  if (!h.registered) {
    return shell(d, `<section class="hero"><h1>We couldn't find your family account</h1>
      <p>${esc(h.reason || '')}</p><p>You're signed in as <b>${esc(s.user?.email || '')}</b>. If the campus has a different address for you, sign out and use that one, or call the campus office.</p></section>`, s);
  }
  render(d, h, s);
}

function render(d, h, s) {
  const kids = h.students || [];
  shell(d, `<section class="hero"><div class="eyebrow">${esc(d.district)} · Family portal</div><h1>Hello, ${esc(String(h.name || '').split(' ')[0])}</h1>
      <p>${kids.length ? 'Your students and what you can see for each.' : 'No students are linked to your account yet. The campus office links them after it verifies you.'}</p></section>
    ${kids.map(k => student(k)).join('')}
    <div id="formscard"></div><div id="regcard"></div><div id="itemscard"></div><div id="transfercard"></div><div id="sisfamily"></div>
    <p class="small muted">Grades, attendance and messages appear here as the district turns on its learning system. What you can see follows federal and Texas law
      (FERPA, 34 CFR §99.4; Tex. Educ. Code §26.004) and any court order on file.</p>`, s);
  bindFamily(d, h);
}

function student(k) {
  const areas = AREAS.map(([key, label]) => { const a = k.areas?.[key] || {};
    return `<span class="area ${a.open ? 'on' : 'off'}" title="${esc(a.basis || '')}">${a.open ? '✓' : '—'} ${esc(label)}</span>`; }).join('');
  const who = k.relationship === 'invited' ? `Invited by ${esc(k.invited_by || 'the primary caregiver')}` : `${esc(k.relationship.replace('_', ' '))}${k.primary ? ' · primary caregiver' : ''}`;
  const fam = k.primary ? `<h3>Family members you've invited</h3>
      ${(k.family || []).length ? `<ul class="famlist">${k.family.map(f => `<li><b>${esc(f.name)}</b> <span class="small">${esc(f.email)}</span> · ${esc(scopeWords(f.scopes))}
        <button class="linkbtn" data-change="${esc(f.grant)}" data-scopes="${esc((f.scopes || []).join(','))}">Change</button>
        <button class="linkbtn" data-remove="${esc(f.grant)}">Remove</button></li>`).join('')}</ul>` : '<p class="small">No one yet.</p>'}
      ${(k.pending || []).length ? `<p class="small"><b>Waiting to accept:</b> ${k.pending.map(p => `${esc(p.email)} (${esc(scopeWords(p.scopes))}, until ${esc(day(p.expires))})
        <button class="linkbtn" data-cancel="${esc(p.id)}">Cancel</button>`).join('; ')}</p>` : ''}
      ${k.age18 ? '<p class="small">This student is 18, so family access now belongs to them.</p>' : `<button class="ghost" data-invite="${esc(k.id)}" data-name="${esc(k.name)}">Invite a family member</button>`}` : '';
  const grades = k.areas?.grades?.open ? `<p><button class="ghost" data-grades="${esc(k.id)}">Grades and work</button></p><div class="gradepanel" id="g-${esc(k.id)}"></div>` : '';
  const materials = k.relationship !== 'invited' ? `<p><button class="ghost" data-materials="${esc(k.id)}">Teaching materials</button></p><div class="gradepanel" id="m-${esc(k.id)}"></div>` : '';
  const notices = k.relationship !== 'invited' ? `<p><button class="ghost" data-notices="${esc(k.id)}">Progress notices${k.notices_waiting ? ` (${esc(k.notices_waiting)} to sign)` : ''}</button></p><div class="gradepanel" id="n-${esc(k.id)}"></div>` : '';
  return `<section class="card stucard"><div class="cardhead"><h2>${esc(k.name)}</h2>${pill(`Grade ${k.grade || ''}`)}</div>
    <p class="small">${esc(k.campus || '')} · ${who}</p><div class="areas">${areas}</div>${grades}${notices}${materials}${fam}</section>`;
}

// Attendance and the student record (0154 on): each area is asked for by name, so the parent-rights engine decides and logs it.
function sisFamily(h) {
  const box = $('#sisfamily'); const kids = (h.students || []).filter(k => k.relationship !== 'invited'); if (!box || !kids.length) return;
  box.innerHTML = `<section class="card famcard"><div class="cardhead"><h2>Attendance, report cards, discipline and the bus</h2></div>
    ${kids.map(k => `<div class="gradeclass"><h3>${esc(k.name)}</h3><p><button class="ghost" data-att="${esc(k.id)}">Show attendance</button>
      <button class="ghost" data-absent="${esc(k.id)}" data-name="${esc(k.name)}">Report an absence</button>
      <button class="ghost" data-cards="${esc(k.id)}">Report cards</button> <button class="ghost" data-disc="${esc(k.id)}">Discipline</button>
      <button class="ghost" data-bus="${esc(k.id)}">Bus today</button></p><div id="att-${esc(k.id)}"></div></div>`).join('')}</section>`;
  box.querySelectorAll('[data-disc]').forEach(b => b.addEventListener('click', async () => {
    const out = $('#att-' + b.dataset.disc);
    try { const r = await rpc('family_discipline', { p_student: b.dataset.disc });
      if (r.allowed === false) { out.innerHTML = `<p class="small">${esc(r.reason || 'Not available.')}</p>`; return; }
      out.innerHTML = (r.actions || []).length ? `<table class="worktable"><tbody>${r.actions.map(a => `<tr><td>${esc(day(a.date))}</td><td>${esc(a.behavior || '')}</td><td>${esc(a.action || '')}${Number(a.days) ? `, ${esc(a.days)} days` : ''}</td></tr>`).join('')}</tbody></table>
        <p class="small muted">For the full record, ask the campus office.</p>` : '<p class="small">Nothing in the last year.</p>';
    } catch (e) { toast(e.message, 'bad'); } }));
  // The bus (Transportation, 0243): the server decides whether this guardian sees it, and what of it.
  box.querySelectorAll('[data-bus]').forEach(b => b.addEventListener('click', async () => {
    try { $('#att-' + b.dataset.bus).innerHTML = familyBus(await rpc('tr_family_bus', { p_student: b.dataset.bus })); } catch (e) { toast(e.message, 'bad'); } }));
  box.querySelectorAll('[data-cards]').forEach(b => b.addEventListener('click', async () => {
    const out = $('#att-' + b.dataset.cards);
    try { const r = await rpc('family_report_cards', { p_student: b.dataset.cards });
      if (r.allowed === false) { out.innerHTML = `<p class="small">${esc(r.reason || 'Not available.')}</p>`; return; }
      out.innerHTML = (r.cards || []).map(c => `<h3>${esc(c.period)}</h3><table class="worktable"><tbody>${(c.grades || []).map(g => `<tr><td>${esc(g.course)}<div class="small muted">${esc(g.teacher || '')}</div></td>
        <td><b class="${g.grade != null && g.grade < r.passing ? 'bad' : ''}">${g.grade ?? 'No grade'}</b></td><td class="small">${esc(g.comment || '')}</td></tr>`).join('')}</tbody></table>
        <p class="small">Absences: ${c.absences} · Tardies: ${c.tardies}</p>`).join('') || '<p class="small">No report card has been sent yet.</p>';
    } catch (e) { toast(e.message, 'bad'); } }));
  box.querySelectorAll('[data-att]').forEach(b => b.addEventListener('click', async () => {
    const out = $('#att-' + b.dataset.att);
    try { const r = await rpc('family_attendance', { p_student: b.dataset.att });
      if (r.allowed === false) { out.innerHTML = `<p class="small">${esc(r.reason || 'Not available.')}</p>`; return; }
      out.innerHTML = (r.days || []).length ? `<table class="worktable"><tbody>${r.days.map(d => `<tr><td>${esc(day(d.day))}</td><td>${pill(d.label, d.kind === 'absent' && !d.excused ? 'bad' : d.kind === 'tardy' ? 'warn' : '')}</td></tr>`).join('')}</tbody></table>`
        : '<p class="small">No absences or tardies in the last four months.</p>';
      if ((r.notes || []).length) out.innerHTML += `<p class="small">Notes you sent: ${r.notes.map(n => `${esc(day(n.from))} (${esc(n.status.toLowerCase())})`).join(', ')}</p>`;
      if ((r.letters || []).length) out.innerHTML += `<h3>Letters to you</h3>${r.letters.map(l => `<details><summary>${esc(l.title)}, ${esc(day(l.on))}</summary><p data-own style="white-space:pre-wrap">${esc(l.body)}</p></details>`).join('')}`;
    } catch (e) { toast(e.message, 'bad'); } }));
  box.querySelectorAll('[data-absent]').forEach(b => b.addEventListener('click', () => {
    const dlg = $('#dlg');
    dlg.innerHTML = `<div class="dlghead"><h2>Report an absence: ${esc(b.dataset.name)}</h2><button class="x" aria-label="Close">×</button></div><div class="dlgbody">
      <form id="af" class="grid2"><label>First day<input name="f" type="date" required></label><label>Last day<input name="t" type="date"></label>
      <label class="full">Reason<textarea name="r" rows="3" required></textarea></label>
      <p class="full small muted">The campus office reads the note and decides whether the absence is excused.</p>
      <div class="full formactions"><button class="primary">Send</button></div></form></div>`;
    dlg.querySelector('.x').addEventListener('click', () => dlg.close());
    dlg.querySelector('#af').addEventListener('submit', async e => { e.preventDefault(); const f = e.target;
      try { const r = await rpc('report_absence', { p_student: b.dataset.absent, p_from: f.f.value, p_to: f.t.value || f.f.value, p_reason: f.r.value });
        if (r.allowed === false) return toast(r.reason, 'bad'); dlg.close(); toast('Sent to the campus office.', 'ok'); } catch (err) { toast(err.message, 'bad'); } });
    if (!dlg.open) dlg.showModal();
  }));
}

// Registration (0153): what the campus office is waiting on, yearly re-registration to confirm, and a new child.
async function registrationCard() {
  const box = $('#regcard'); if (!box) return;
  let r; try { r = await rpc('my_registrations'); } catch (e) { return partFailed(box, e, registrationCard, 'Registration'); }
  if (box.querySelector('[data-redo]')) box.innerHTML = '';
  if (!r || !r.allowed) return;
  const regs = r.registrations || [];
  if (!regs.length && !r.open) return;
  const TONE = { Draft: 'warn', Submitted: '', Approved: 'ok', Denied: 'bad' };
  box.innerHTML = `<section class="card famcard"><div class="cardhead"><h2>Registration</h2></div>
    ${regs.map(x => `<div class="gradeclass"><h3>${esc(x.student)} <span class="small muted">${esc(x.year || '')} · ${esc(x.campus || '')}</span> ${pill(x.status === 'Draft' ? 'Needs you' : x.status, TONE[x.status])}</h3>
      ${(x.documents || []).length ? `<p class="small">Documents: ${x.documents.map(q => `${esc(q.label)} ${q.status === 'Missing' ? '<span class="bad">missing</span>' : '✓'}`).join(' · ')}. Bring missing ones to the campus office.</p>` : ''}
      ${x.decision_note && x.status === 'Denied' ? `<p class="small">${esc(x.decision_note)}</p>` : ''}
      ${x.status === 'Draft' ? `<form class="grid2" data-reg="${esc(x.id)}"><label>Phone<input name="adult_phone" value="${esc(x.adult_phone || '')}"></label>
        <label>Email<input name="adult_email" type="email" value="${esc(x.adult_email || '')}"></label>
        <label class="full">Home address<input name="address" value="${esc(x.address || '')}"></label>
        <div class="full formactions"><button class="primary">These are right. Send it in</button></div></form>` : ''}</div>`).join('')}
    ${r.open ? `<details><summary>Register another child</summary><form class="grid2" id="newreg">
        <label>First name<input name="first_name" required></label><label>Last name<input name="last_name" required></label>
        <label>Date of birth<input name="birth_date" type="date" required></label><label>Grade<input name="grade" placeholder="K, 1, 2 ..."></label>
        <label class="full">Campus<select name="campus" required>${(r.campuses || []).map(c => `<option value="${esc(c.id)}">${esc(c.name)}</option>`).join('')}</select></label>
        <div class="full formactions"><button class="primary">Start registration</button></div></form></details>` : ''}</section>`;
  box.querySelectorAll('form[data-reg]').forEach(f => f.addEventListener('submit', async e => { e.preventDefault();
    try { const p = Object.fromEntries(new FormData(f).entries());
      let x = await rpc('update_registration', { p_id: f.dataset.reg, p }); if (x.allowed === false) return toast(x.reason, 'bad');
      x = await rpc('submit_registration', { p_id: f.dataset.reg }); if (x.allowed === false) return toast(x.reason, 'bad');
      toast('Sent to the campus office.', 'ok'); registrationCard(); } catch (err) { toast(err.message, 'bad'); } }));
  box.querySelector('#newreg')?.addEventListener('submit', async e => { e.preventDefault();
    try { const x = await rpc('start_registration', { p: Object.fromEntries(new FormData(e.target).entries()) });
      if (x.allowed === false) return toast(x.reason, 'bad'); toast('Started. Check the details and send it in.', 'ok'); registrationCard(); } catch (err) { toast(err.message, 'bad'); } });
}

function scopeForm(title, selected, extra, onSave) {
  const dlg = $('#dlg');
  dlg.innerHTML = `<div class="dlghead"><h2>${esc(title)}</h2><button class="x" aria-label="Close">×</button></div><div class="dlgbody">
    <form id="sf" class="grid2">${extra}<fieldset class="full"><legend>What they can see</legend>
      ${Object.entries(SCOPES).map(([v, l]) => `<label class="check"><input type="checkbox" name="scope" value="${v}" ${selected.includes(v) ? 'checked' : ''}> ${esc(l)}</label>`).join('')}</fieldset>
    <p class="full small muted">You can change or remove this any time. It never changes a parent's or guardian's own rights.</p>
    <div class="full formactions"><button type="button" class="ghost" id="sfx">Cancel</button><button class="primary">Save</button></div></form></div>`;
  dlg.querySelector('.x').addEventListener('click', () => dlg.close());
  dlg.querySelector('#sfx').addEventListener('click', () => dlg.close());
  dlg.querySelector('#sf').addEventListener('submit', e => { e.preventDefault(); const f = e.target;
    onSave(f, [...f.querySelectorAll('input[name=scope]:checked')].map(x => x.value)); });
  if (!dlg.open) dlg.showModal();
}

// Work as a family or student sees it: a score once released, otherwise what is happening. Never a zero for ungraded work.
const WORK = { missing: ['Missing', 'bad'], submitted: ['Turned in, not graded yet', 'warn'], submitted_late: ['Turned in late, not graded yet', 'warn'],
  not_graded: ['Not graded yet', 'warn'], excused: ['Excused', ''], returned: ['Sent back to fix', 'warn'], draft: ['Started', ''], not_started: ['Not started', ''], not_open: ['Not open yet', ''] };
function workLabel(w) {
  const got = Number(w.counts ?? w.score), notes = `${+w.late_percent ? `<div class="small muted">${Number(w.score)} before ${+w.late_percent}% off for lateness</div>` : ''}${w.dropped ? '<div class="small muted">Left out of the average</div>' : ''}`;
  if (w.state === 'graded' && w.score != null) return Number(w.points) > 0
    ? `<b>${Math.round(got / Number(w.points) * 1000) / 10}%</b> <span class="small muted">${esc(got)} of ${esc(Number(w.points))}</span>${notes}`
    : `<b>${esc(Number(w.score))}</b>`;
  if (w.state === 'graded') return 'Graded';
  const [t, tone] = WORK[w.state] || [w.state, ''];
  return `${pill(t, tone)}${w.grading_overdue ? ` <span class="small bad">waiting ${w.days_waiting} days for the teacher</span>` : ''}`;
}
const missingWords = c => { const n = (c.work || []).filter(w => w.state === 'missing').length; return n ? ` · ${n} ${n === 1 ? 'piece of work is' : 'pieces of work are'} missing` : ''; };
// d: the student's own list, with links. Without it a family reads the same list, and each piece opens in a dialog.
function classTables(classes, passing, d) {
  const at = d && `#/d/${esc(d.slug)}/student`;
  return (classes || []).map(c => `<div class="gradeclass"><h3>${esc(c.name)} <span class="small muted">${esc(c.teacher || '')}</span></h3>
    <p>${d ? `<a href="${at}/class/${esc(c.id)}">Class page</a>` : `<button class="linkbtn" data-fclass="${esc(c.id)}">Class updates and page</button>`}</p>
    <p class="small">Average: <b class="${c.average != null && c.average < passing ? 'bad' : ''}">${c.average ?? 'no grades yet'}${c.letter ? ` ${esc(c.letter)}` : ''}</b>${(c.leaves_out || []).length ? ` · leaves out the lowest ${c.leaves_out.map(x => `${+x.count} in ${esc(x.category)}`).join(', ')}` : ''}
      ${c.updated ? ` · last updated by the teacher ${esc(day(c.updated))}` : ''}${missingWords(c)}${c.waiting ? ` · ${c.waiting} not graded yet (not counted)` : ''}
      ${c.waiting_overdue ? ` · <span class="bad">${c.waiting_overdue} waiting more than a week</span>` : ''}</p>
    <table class="worktable"><tbody>${(c.work || []).map(w => `<tr><td>${d ? `<a href="${at}/${w.kind === 'quiz' ? 'quiz' : 'work'}/${esc(w.assignment)}">${esc(w.title)}</a>` : `<button class="linkbtn" data-fwork="${esc(w.assignment)}">${esc(w.title)}</button>`}${w.category ? `<div class="small muted">${esc(w.category)}</div>` : ''}${(w.links || []).length ? `<div class="small">${linkList(w.links)}</div>` : ''}</td>
      <td class="small">${w.due_at ? 'Due ' + esc(day(w.due_at)) : ''}</td><td>${workLabel(w)}</td></tr>`).join('') || '<tr><td>No work posted yet.</td></tr>'}</tbody></table>
    ${(c.mastery || []).length ? `<p class="small">TEKS mastery: ${c.mastery.map(m => `<span title="${esc(m.statement)}">${esc(m.code)} ${esc(m.level)}</span>`).join(' · ')}</p>` : ''}</div>`).join('');
}

function bindFamily(d, h) {
  registrationCard();
  import('./family-forms.js').then(m => m.formsCard($('#formscard'), { rpc, esc, day, pill, toast }));
  import('./family-transfers.js').then(m => m.transferCard($('#transfercard'), { rpc, esc, day, pill, toast }));
  import('./family-items.js').then(m => m.itemsCard($('#itemscard'), { rpc, esc, day, pill }));
  sisFamily(h);
  document.querySelectorAll('[data-grades]').forEach(b => b.addEventListener('click', async () => {
    const box = document.getElementById('g-' + b.dataset.grades);
    if (box.innerHTML) { box.innerHTML = ''; return; }
    try { const r = await rpc('family_grades', { p_student: b.dataset.grades });
      if (r.allowed === false) { box.innerHTML = `<p class="small">${esc(r.reason)}</p>`; return; }
      box.innerHTML = classTables(r.classes, r.passing) + `<p class="small muted">Only grades the teacher has entered and released count. Work not graded yet is never counted as a zero.${r.opened_said ? ` ${esc(r.opened_said)}` : ''}</p>`;
      const open = (attr, fn) => box.querySelectorAll(`[data-${attr}]`).forEach(x => x.addEventListener('click', async () => { try { await (await import('./student-class.js'))[fn](b.dataset.grades, x.dataset[attr]); } catch (e) { toast(e.message, 'bad'); } }));
      open('fwork', 'familyWork'); open('fclass', 'familyClass');
    } catch (e) { toast(e.message, 'bad'); }
  }));
  document.querySelectorAll('[data-materials]').forEach(b => b.addEventListener('click', async () => {
    const box = document.getElementById('m-' + b.dataset.materials);
    if (box.innerHTML) { box.innerHTML = ''; return; }
    await showMaterials(box, b.dataset.materials, '');
  }));
  document.querySelectorAll('[data-notices]').forEach(b => b.addEventListener('click', async () => {
    const box = document.getElementById('n-' + b.dataset.notices);
    if (box.innerHTML) { box.innerHTML = ''; return; }
    await showNotices(box, b.dataset.notices);
  }));
  const reload = () => family(d);
  const run = async (fn, params, ok) => {
    try { const r = await rpc(fn, params); if (r.allowed === false) return toast(r.reason, 'bad'); toast(ok, 'ok'); $('#dlg')?.close(); reload(); }
    catch (e) { toast(e.message, 'bad'); }
  };
  document.querySelectorAll('[data-invite]').forEach(b => b.addEventListener('click', () =>
    scopeForm(`Invite someone to follow ${b.dataset.name}`, ['grades', 'attendance'],
      `<label class="full">Their email<input name="email" type="email" required></label>
       <label class="full">How they're related<input name="rel" required placeholder="Grandparent, sitter, tutor…"></label>`,
      (f, scopes) => run('invite_family', { p_student: b.dataset.invite, p_email: f.email.value, p_relationship: f.rel.value, p_scopes: scopes },
        'Invitation sent. It works once and expires in a week.'))));
  document.querySelectorAll('[data-change]').forEach(b => b.addEventListener('click', () =>
    scopeForm('Change what they can see', b.dataset.scopes.split(','), '', (f, scopes) =>
      run('change_family_access', { p_grant: b.dataset.change, p_scopes: scopes }, scopes.length ? 'Saved.' : 'Removed.'))));
  document.querySelectorAll('[data-remove]').forEach(b => b.addEventListener('click', () => {
    if (confirm('Remove this person\'s access? They stop seeing anything right away.')) run('change_family_access', { p_grant: b.dataset.remove, p_scopes: [] }, 'Removed.');
  }));
  document.querySelectorAll('[data-cancel]').forEach(b => b.addEventListener('click', () => run('cancel_family_invitation', { p_id: b.dataset.cancel }, 'Invitation cancelled.')));
}

// ---------------------------------------------------------------- teaching materials (TEC §26.006) and review requests (§26.0061)
async function showMaterials(box, sid, q) {
  let r; try { r = await rpc('family_materials', { p_student: sid, p_q: q || null }); } catch (e) { box.innerHTML = e.kind === 'denied' ? `<p class="small">${esc(e.message)}</p>` : partLine(e); box.querySelector('[data-redo]')?.addEventListener('click', () => showMaterials(box, sid, q)); return; }
  const cls = r.classes || [];
  box.innerHTML = `<p class="small">${esc(r.basis)}</p>
    ${r.open ? `<p><input type="search" class="matq" aria-label="Search materials" placeholder="Search materials" value="${esc(q || '')}"></p>` : `<p>Materials open ${esc(day(r.opens))} and stay open until ${esc(day(r.closes))}.</p>`}
    ${cls.map(c => `<div class="gradeclass"><h3>${esc(c.class)}</h3>${(c.materials || []).length ? `<ol class="matlist">${c.materials.map(m => `<li><b>${esc(m.title)}</b>
        <span class="small muted">${esc(m.kind.replace(/_/g, ' '))}${m.sboe_approved ? ' · SBOE approved' : ''}${(m.teks || []).length ? ' · TEKS ' + m.teks.map(esc).join(', ') : ''}</span>
        ${m.summary ? `<div class="small">${esc(m.summary)}</div>` : ''}${(m.links || []).map(l => ` ${outLink(l.url, l.label || 'Open', { cls: 'small' })}`).join('')}</li>`).join('')}</ol>`
      : '<p class="small">Nothing posted for this class yet.</p>'}</div>`).join('')}
    <p class="small">To review materials in person: ${esc(r.hours || 'contact the campus office')}.</p>
    ${(r.my_requests || []).length ? `<p class="small"><b>Your review requests:</b> ${r.my_requests.map(x => `No. ${esc(x.no)} ${esc(x.subject)}: ${esc(x.status)}${x.outcome ? ' (' + esc(x.outcome) + ')' : ''}`).join('; ')}</p>` : ''}
    <p><button class="ghost" data-askreview>Ask the board to review materials</button></p>`;
  box.querySelector('.matq')?.addEventListener('change', e => showMaterials(box, sid, e.target.value.trim()));
  box.querySelector('[data-askreview]').addEventListener('click', () => {
    const dlg = $('#dlg');
    dlg.innerHTML = `<div class="dlghead"><h2>Request a review of instructional materials</h2><button class="x" aria-label="Close">×</button></div><div class="dlgbody">
      <form id="rv" class="grid2"><p class="full small">Texas law lets one parent ask the board for a review of the materials for a subject and grade your student is in (TEC §26.0061). The board decides and tells you.</p>
        <label class="full">Subject<select name="s" required>${(r.subjects || []).map(x => `<option>${esc(x)}</option>`).join('')}</select></label>
        <label class="full">What concerns you (optional)<textarea name="w" rows="3"></textarea></label>
        <div class="full formactions"><button type="button" class="ghost" id="rvx">Cancel</button><button class="primary">Send the request</button></div></form></div>`;
    dlg.querySelector('.x').addEventListener('click', () => dlg.close());
    dlg.querySelector('#rvx').addEventListener('click', () => dlg.close());
    dlg.querySelector('#rv').addEventListener('submit', async e => { e.preventDefault();
      try { const x = await rpc('request_material_review', { p_student: sid, p_subject: e.target.s.value, p_reason: e.target.w.value || null });
        toast(x.reviewed_this_year ? `Request No. ${x.request_no} received. These materials were already reviewed this school year; the board will tell you how it handles your request.` : `Request No. ${x.request_no} received. The board will decide and let you know.`, 'ok');
        dlg.close(); showMaterials(box, sid, q);
      } catch (err) { toast(err.message, 'bad'); } });
    if (!dlg.open) dlg.showModal();
  });
}

// ---------------------------------------------------------------- progress notices (TEC §28.022): read, then sign electronically or on paper
async function showNotices(box, sid) {
  let r; try { r = await rpc('family_notices', { p_student: sid }); } catch (e) { return toast(e.message, 'bad'); }
  if (r.allowed === false) { box.innerHTML = `<p class="small">${esc(r.reason)}</p>`; return; }
  const ns = r.notices || [];
  box.innerHTML = (ns.length ? ns.map(n => `<div class="noticebox">
      <h3>${n.kind === 'twelve_week' ? '12-week progress notice' : `Progress notice: ${esc(n.snapshot?.class || '')}`} <span class="small muted">No. ${esc(n.no)}</span></h3>
      <p class="small">Sent ${esc(day(n.sent_at))}${n.average != null ? ` · average <b class="bad">${esc(n.average)}</b> (the district's line is ${esc(n.snapshot?.threshold ?? 70)})` : ''}</p>
      ${(n.snapshot?.missing || []).length ? `<p class="small">Missing work: ${n.snapshot.missing.map(esc).join(', ')}</p>` : ''}
      ${n.comment ? `<p>"${esc(n.comment)}"<span class="small muted"> (teacher)</span></p>` : ''}
      <p class="small muted">${esc(n.snapshot?.basis || '')}</p>
      ${n.status === 'acknowledged' ? `<p>${pill('Signed', 'ok')} ${esc(n.signed_by || '')} · ${esc(day(n.ack_at))} (${esc(n.ack_method === 'electronic' ? 'electronic signature' : 'paper')})</p>`
        : `<p>${r.esign ? `<button class="primary" data-sign="${esc(n.id)}">Sign electronically</button> ` : ''}<button class="ghost" data-print="${esc(n.id)}">Print to sign by hand</button></p>`}
    </div>`).join('') : '<p class="small">No progress notices.</p>') +
    `<p class="small muted">Texas law asks a parent to sign and return each notice (TEC §28.022(b)). You can sign here or by hand; both count (§28.022(e)).</p>`;
  box.querySelectorAll('[data-sign]').forEach(b => b.addEventListener('click', () => signDialog(ns.find(n => n.id === b.dataset.sign), () => { box.innerHTML = ''; showNotices(box, sid); })));
  box.querySelectorAll('[data-print]').forEach(b => b.addEventListener('click', () => printNotice(ns.find(n => n.id === b.dataset.print))));
}
function signDialog(n, done) {
  const dlg = $('#dlg');
  dlg.innerHTML = `<div class="dlghead"><h2>Sign notice No. ${esc(n.no)}</h2><button class="x" aria-label="Close">×</button></div><div class="dlgbody">
    <form id="sg" class="grid2"><p class="full">By typing your name you sign that you received this notice. The school keeps a record of when and how you signed.</p>
      <label class="full">Your full name<input name="nm" required autocomplete="name"></label>
      <label class="check full"><input type="checkbox" name="conf"> I'd like a conference with the teacher</label>
      <label class="full">Comment for the teacher (optional)<textarea name="cm" rows="3"></textarea></label>
      <div class="full formactions"><button type="button" class="ghost" id="sgx">Cancel</button><button class="primary">Sign</button></div></form></div>`;
  dlg.querySelector('.x').addEventListener('click', () => dlg.close());
  dlg.querySelector('#sgx').addEventListener('click', () => dlg.close());
  dlg.querySelector('#sg').addEventListener('submit', async e => { e.preventDefault(); const f = e.target;
    try { const r = await rpc('acknowledge_progress_notice', { p_id: n.id, p_typed_name: f.nm.value, p_comment: f.cm.value || null, p_conference: f.conf.checked,
        p_client: { user_agent: navigator.userAgent, signed_at_client: new Date().toISOString() } });
      if (r.allowed === false) return toast(r.reason, 'bad');
      toast('Signed. Thank you.', 'ok'); dlg.close(); done();
    } catch (err) { toast(err.message, 'bad'); } });
  if (!dlg.open) dlg.showModal();
}
function printNotice(n) {
  const w = window.open('', '_blank'); if (!w) return toast('Allow pop-ups to print the notice.', 'bad');
  w.document.write(`<!doctype html><title>Progress notice ${esc(n.no)}</title><body style="font:16px system-ui;max-width:680px;margin:40px auto">
    <h1>${n.kind === 'twelve_week' ? '12-week progress notice' : 'Progress notice'}</h1><p>No. ${esc(n.no)} · sent ${esc(day(n.sent_at))}</p>
    ${n.snapshot?.class ? `<p>Class: ${esc(n.snapshot.class)}${n.average != null ? `. Average: ${esc(n.average)}` : ''}</p>` : ''}
    ${n.comment ? `<p>Teacher's comment: ${esc(n.comment)}</p>` : ''}<p style="font-size:13px">${esc(n.snapshot?.basis || '')}</p>
    <p>☐ I'd like a conference with the teacher.</p><p style="margin-top:48px">Parent or guardian signature: ______________________ Date: __________</p>
    <p style="font-size:13px">Return this page to the school (TEC §28.022(b)).</p></body>`);
  w.document.close();
  w.print(); // called from here: the browser policy allows no inline script
}

// Learning tools the student can open from their classes (LTI 1.3, under the district's contract with the maker)
async function studentTools(classes) {
  const rows = []; let gone = null;
  for (const c of classes) {
    try { const r = await rpc('class_tools', { p_class: c.id }); for (const l of r.links || []) rows.push({ ...l, cls: c.name }); } catch (e) { if (e.kind !== 'denied') gone = e; }
  }
  const box = document.getElementById('stools');
  if (!box || !rows.length && !gone) return;
  box.hidden = false;
  document.getElementById('stoollist').innerHTML = `${gone ? partLine(gone) : ''}<table class="worktable"><tbody>${rows.map(l => `<tr><td><b>${esc(l.title)}</b><div class="small muted">${esc(l.cls)} · ${esc(l.tool)}</div></td>
    <td><button class="ghost sm" data-tool="${esc(l.id)}">Open</button></td></tr>`).join('')}</tbody></table>`;
  box.querySelector('[data-redo]')?.addEventListener('click', () => studentTools(classes));
  box.querySelectorAll('[data-tool]').forEach(b => b.addEventListener('click', async () => {
    try { openTool(await rpc('lti_begin_launch', { p_link: b.dataset.tool })); } catch (e) { toast(e.message, 'bad'); }
  }));
}

// ---------------------------------------------------------------- the student portal
// ---------------------------------------------------------------- the teacher portal
// A front door, not a second gradebook: the classes a teacher has and how much work is waiting, then straight into
// the app to do the marking. Teachers link by email through the link_staff_account trigger, so there is no claim step.
async function teacherPortal(d) {
  const s = await realSession();
  if (!s) {
    shell(d, `<section class="hero"><div class="eyebrow">${esc(d.district)}</div><h1>Teachers</h1>
      <p>Your classes, and what is waiting to be graded.</p>${signInBox('Sign in with your district email.')}</section>`);
    return wireSignIn(() => teacherPortal(d));
  }
  let h;
  h = await rpc('teacher_home');
  if (!h.registered) return shell(d, `<section class="hero"><h1>${esc(h.name ? `Hi, ${h.name}` : 'We couldn\'t open your classes')}</h1>
    <p>${esc(h.reason || '')}</p></section>`, s);
  const cls = h.classes || [], waiting = Number(h.to_grade || 0);
  shell(d, `<section class="hero"><div class="eyebrow">${esc(d.district)} \u00b7 Teachers</div><h1>Hi, ${esc(h.name)}</h1>
      <p>${cls.length ? `${cls.length} class${cls.length === 1 ? '' : 'es'}${waiting ? `, and ${waiting} piece${waiting === 1 ? '' : 's'} of work waiting to be graded` : ', and nothing waiting to be graded'}.` : 'No active classes right now.'}</p>
      ${h.app ? `<p><a class="primary big" href="${esc(h.app)}">Open the gradebook</a></p>` : ''}</section>
    <section class="card"><h2>My classes</h2>${cls.length ? `<table class="worktable"><tbody>${cls.map(c => `<tr>
        <td><b>${esc(c.name)}</b><div class="small muted">${esc([c.period ? `Period ${c.period}` : '', c.campus].filter(Boolean).join(' \u00b7 '))}</div></td>
        <td class="small">${esc(String(c.students ?? 0))} student${Number(c.students) === 1 ? '' : 's'}</td>
        <td>${Number(c.to_grade) ? `<span class="pill warn">${esc(String(c.to_grade))} to grade</span>` : '<span class="pill ok">Up to date</span>'}</td>
      </tr>`).join('')}</tbody></table>`
      : '<p class="small muted">Nothing yet. Once the campus office puts you on a class it shows here.</p>'}</section>
    <p class="small muted">Grading, assignments and TEKS mastery all happen in the gradebook, so there is only ever one copy of a grade.</p>`, s);
}

async function studentPortal(d, inner, id) {
  const visitor = await demoLens(d, 'student'), s = visitor || await realSession();
  if (!s) {
    shell(d, `<section class="hero"><div class="eyebrow">${esc(d.district)}</div><h1>Students</h1>
      <p>Your to-do list across every class, turning in work, and your grades.</p>${signInBox('Sign in with your school account.')}</section>`);
    const w = await rpc('public_sign_in_ways', { p_district: d.slug }).catch(() => null);
    return wireSignIn(() => studentPortal(d, inner, id), w?.on ? w.ways : null);
  }
  if (!visitor) try { await rpc('link_student_account', { p_district: d.slug }); } catch { /* shown below */ }
  const tabs = inner ? null : await (await import('./portal-family.js')).studentTabs({ d, s, shell, visitor: !!visitor });
  if (tabs?.drawn) return;
  let h;
  h = await rpc('student_home');
  if (inner && h.registered) return (await import('./student-class.js')).studentPage({ d, s, shell }, inner, id);
  if (!h.registered) return shell(d, `<section class="hero"><h1>We couldn't find your student account</h1><p>${esc(h.reason || '')}</p></section>`, s);
  const todo = h.todo || [];
  shell(d, `<section class="hero"><div class="eyebrow">${esc(d.district)} · Students</div><h1>Hi, ${esc(h.name)}</h1>
      <p>${todo.length ? `${todo.length} thing${todo.length === 1 ? '' : 's'} to do.` : 'You\'re all caught up.'}</p></section>${tabs?.bar || ''}
    <section class="card"><h2>To do</h2><table class="worktable"><tbody>${todo.map(w => `<tr><td><b>${esc(w.title)}</b><div class="small muted">${esc(w.class_name)}</div></td>
      <td class="small">${w.due_at ? 'Due ' + esc(when(w.due_at)) : ''}</td><td>${workLabel(w)}</td>
      <td><a class="btn ghost sm" href="#/d/${esc(d.slug)}/student/${w.kind === 'quiz' ? 'quiz' : 'work'}/${esc(w.assignment)}">${w.kind === 'quiz' ? (w.state === 'draft' ? 'Go on with it' : 'Take the quiz') : w.state === 'returned' ? 'Fix it' : (w.submission_type || 'online') === 'online' ? 'Turn in' : 'Open'}</a></td></tr>`).join('') || '<tr><td>Nothing due.</td></tr>'}</tbody></table></section>
    <section class="card"><h2>My classes</h2>${classTables(h.classes, h.passing, d)}</section>
    <section class="card" id="stools" hidden><h2>Learning tools</h2><div id="stoollist"></div></section>
    <p class="small muted">Work your teacher hasn't graded yet never counts against you.${h.opened_said ? ` ${esc(h.opened_said)}` : ''}</p>`, s);
  studentTools(h.classes || []);
  keptWork(d, s, () => studentPortal(d));
}
/** Work this browser kept while there was no signal: sent now if it was pressed, and shown until the school has it. */
async function keptWork(d, s, again) {
  const uid = s?.user?.id, k = await import('./work-keep.js'), mine = () => k.allKept(uid); if (!uid || !mine().length) return;
  const here = location.hash, hero = document.querySelector('.hero'); if (!hero) return;
  const el = document.createElement('section'); el.className = 'card'; el.id = 'kept'; el.setAttribute('role', 'status'); hero.after(el);
  const draw = () => { el.hidden = !mine().length; el.innerHTML = `<h2>Kept on this computer. Not turned in yet.</h2><ul class="cfiles">${mine().map(r => `<li><a href="#/d/${esc(d.slug)}/student/work/${esc(r.assignment)}">${esc(r.title || 'Your work')}</a> <span class="small muted">${r.refused ? esc(r.refused) : r.pressed ? `Pressed ${esc(when(r.pressed))}. It goes in when there is a signal.` : `Written ${esc(when(r.at))}. You have not pressed Turn it in.`}</span></li>`).join('')}</ul>`; };
  draw(); let sent = 0; await k.sendWaiting(uid, (r, out) => { if (out.state === 'in') { sent++; toast(`${r.title || 'Your work'}: turned in${out.reply.late ? ', late' : ''}. Receipt ${out.reply.receipt}`, 'ok'); } });
  if (!el.isConnected || location.hash !== here) return; if (sent) again(); else draw();
}
