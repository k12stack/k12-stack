// The family and student pages of a district's portal, #/d/<district>/family and /student (0553). The server says which
// screens this person has for this child and describes each one; the phone draws the same answer, so neither has something the
// other lacks. Nothing is decided here: every screen and every step is checked again on the server.
import { esc, rpc, toast, problem } from './ui.js';
import { drawScreen } from './shared-screen.js';
import { readButton } from './read-aloud.js';
import { keepLanguage } from './brand.js';
import { deviceRow } from './class-push.js';

const slug = s => s.toLowerCase().replace(/[^a-z0-9]+/g, '-');
const query = () => new URLSearchParams(location.hash.split('?')[1] || '');
const heading = j => (x, acts) => `<div class="cphead">${x.title || j ? `<h2>${esc(x.title || j)}</h2>` : ''}${x.intro ? `<p class="muted">${esc(x.intro)}</p>` : ''}${acts ? `<div>${acts}</div>` : ''}</div>`;
const nav = (label, tabs, now, href) => `<a class="skip" href="#" data-skip>Skip to the page</a><nav class="cptabs" aria-label="${esc(label)}">${tabs.map(t => `<a href="${href(t)}" ${t.screen === now ? 'aria-current="page"' : ''}>${esc(t.screen)}${t.count ? ` <span class="pill warn">${esc(String(t.count))}</span>` : ''}</a>`).join('')}</nav>`;
/** The page, or what went wrong where it would have been */
const put = (j, screen, ctx) => { const at = document.querySelector('#cpage'); if (j.failed) at.innerHTML = `<h2>${esc(screen)}</h2>${problem(j.failed)}`; else drawScreen(at, j, ctx); };
const VISITOR = `You are looking at a made-up person in your own copy of the demo. <a href="#/">Change user</a>`;

// The hash is this page's address, so the link moves the keyboard itself
if (typeof document !== 'undefined') document.addEventListener('click', e => { if (!e.target.closest?.('[data-skip]')) return; e.preventDefault(); (document.querySelector('#cpage') || document.querySelector('.hero ~ *'))?.focus(); });

// A signed-in parent's choice of language is kept on their own record too, so the school's emails and their phone follow it (0683)
let parentHere = false;
if (typeof document !== 'undefined') document.addEventListener('k12:lang', e => { if (parentHere && /^#\/d\/[^/]+\/family/.test(location.hash)) e.detail.wait.push(rpc('set_family_language', { p_language: e.detail.lang })); });

/** A parent's page. Answers false when this address asks for the whole record on one page, or the person has no child here yet. */
export async function familyPage({ d, s, shell, visitor }) {
  const q = query(); if (q.get('t') === 'all') return false;
  let a; try { a = await rpc('family_app'); } catch (e) { if (['busy', 'broken'].includes(e.kind)) throw e; return false; }
  const kids = a?.students || []; if (!a?.allowed || !kids.length) return false;
  keepLanguage(a.language); parentHere = true;
  const here = location.hash, page = here.split('?')[0], again = () => location.hash.split('?')[0] === page ? familyPage({ d, s, shell, visitor }) : undefined;
  const kid = kids.find(k => k.id === q.get('s')) || kids[0], news = (a.general || []).map(g => g.screen);
  // Class and Work open from Grades and have no tab of their own
  const all = [...(kid.screens || []).map(x => x.screen), ...news, 'Class', 'Work'], screen = all.find(x => slug(x) === q.get('t')) || 'Home', on = ['Class', 'Work'].includes(screen) ? 'Grades' : screen;
  const href = o => { const p = new URLSearchParams(); if (kids.length > 1) p.set('s', o.kid || kid.id); const t = o.screen || screen; if (t !== 'Home') p.set('t', slug(t)); if (o.ref) p.set('ref', o.ref); return `#/d/${d.slug}/family${[...p].length ? '?' + p : ''}`; };
  const tabs = [...(kid.screens || []).map(x => ({ screen: x.screen, count: x.screen === 'Messages' ? kid.unread : 0 })), ...news.map(n => ({ screen: n }))];
  let j; try { j = await rpc('family_screen', { p_student: news.includes(screen) ? null : kid.id, p_screen: screen, p_ref: q.get('ref'), p_q: q.get('q') }); }
  catch (e) { j = { title: screen, failed: e, sections: [] }; }
  if (location.hash !== here) return true;   // a slow answer never draws over the page someone has moved on to
  if (j.allowed === false) j = { title: screen, intro: j.reason, sections: [] };
  shell(d, `<section class="hero"><div class="eyebrow">${esc(a.district || d.district)}</div><h1>Hello, ${esc(String(a.name || '').split(' ')[0])}</h1>${visitor ? `<p>${VISITOR}</p>` : ''}
      ${kids.length > 1 ? `<div class="kidpick" role="group" aria-label="Your children">${kids.map(k => `<a class="${k.id === kid.id ? 'primary' : 'ghost'} btn" href="${href({ kid: k.id, screen: all.includes(screen) && !['Class', 'Work'].includes(screen) ? screen : on })}" ${k.id === kid.id ? 'aria-current="true"' : ''}>${esc(k.first)}${k.unread ? ` <span class="pill warn">${esc(String(k.unread))} new</span>` : ''}</a>`).join('')}</div>` : ''}</section>
    ${nav(`${kid.first}'s pages`, tabs, on, t => href({ screen: t.screen }))}<div id="cpage" tabindex="-1"></div>
    <p class="small muted"><a href="#/d/${esc(d.slug)}/family?t=all">Everything on one page</a>, with notices to print. What you can see follows federal and Texas law and any court order on file.</p>`, visitor ? null : s);
  // The pages the teacher marked open over this one, with the drawing and the comments on them (student-class.js)
  document.querySelector('#cpage').addEventListener('click', async e => { const a = e.target.closest('a[href*="t=marked-work"]'); if (!a) return; e.preventDefault();
    try { await (await import('./student-class.js')).familyWork(kid.id, new URLSearchParams(a.getAttribute('href').split('?')[1]).get('ref')); } catch (x) { toast(x.message, 'bad'); } });
  put(j, screen, { redraw: again, href, heading: heading(screen), aloud: readButton, go: (k, v) => { const p = query(); v ? p.set(k, v) : p.delete(k); location.hash = `${page.replace(/^#?/, '#')}${[...p].length ? '?' + p : ''}`; } });
  if (screen === 'Class notices') deviceRow(document.querySelector('#cpage'), 'family', !!visitor);
  return true;
}

/** The student's calendar, books and, at 18, money. To do, classes and work keep their own pages (portal.js, student-class.js). */
export async function studentTabs({ d, s, shell, visitor }) {
  let a; try { a = await rpc('student_app'); } catch (e) { if (['busy', 'broken'].includes(e.kind)) throw e; return { bar: '', drawn: false }; }
  if (!a?.allowed || !a.screens?.length) return { bar: '', drawn: false };
  const q = query(), mine = (a.screens || []).filter(x => x.screen !== 'Classes'), screen = mine.map(x => x.screen).find(x => slug(x) === q.get('t')) || 'To do', here = location.hash, page = here.split('?')[0];
  const href = o => o.screen === 'Work' ? `#/d/${d.slug}/student/work/${o.ref}` : o.screen === 'Class' ? `#/d/${d.slug}/student/class/${o.ref}` : `#/d/${d.slug}/student${(o.screen || screen) === 'To do' ? '' : '?t=' + slug(o.screen || screen)}`;
  const bar = nav('Your pages', mine.map(x => ({ screen: x.screen })), screen, t => href({ screen: t.screen })) + (visitor ? `<p class="small muted">${VISITOR}</p>` : '');
  if (screen === 'To do') return { bar, drawn: false };
  let j; try { j = await rpc('student_screen', { p_screen: screen, p_ref: q.get('ref'), p_q: q.get('q') }); } catch (e) { j = { title: screen, failed: e, sections: [] }; }
  if (location.hash !== here) return { bar, drawn: true };
  shell(d, `<section class="hero"><div class="eyebrow">${esc(a.district || d.district)} · Students</div><h1>Hi, ${esc(a.name)}</h1></section>${bar}<div id="cpage" tabindex="-1"></div>`, visitor ? null : s);
  put(j, screen, { redraw: () => location.hash.split('?')[0] === page ? studentTabs({ d, s, shell, visitor }) : undefined, href, heading: heading(screen), aloud: readButton, go: (k, v) => { const p = query(); v ? p.set(k, v) : p.delete(k); location.hash = `${page}?${p}`; } });
  if (screen === 'Class notices') deviceRow(document.querySelector('#cpage'), 'student', !!visitor);
  return { bar, drawn: true };
}
