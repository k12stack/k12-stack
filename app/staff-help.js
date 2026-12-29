// Help for every employee (0358, 0359): the tickets they sent to IT, how-to guides, the staff directory, and the list of
// links to the district's other systems that Technology keeps. The Employee Stack's screens and Technology's Links screen
// read these pages; the App's home shows the links. Every write is a server function that checks who you are.
import { main, $, esc, day, when, rpc, act, bind, pill, status, table, head, card, tabs, formDialog, openDialog, closeDialog, toast, problem } from './ui.js';
import { outLink } from './parts.js';
import { track, ticketSteps } from './progress.js';

const list = v => Array.isArray(v) ? v : [];
const strip = s => String(s || '').replace(/ \((synthetic|demo)\)/g, '');
const param = k => new URLSearchParams(location.hash.split('?')[1] || '').get(k);
const people = n => +n === 1 ? '1 person' : `${+n || 0} people`;

// Plain text as steps: a run of numbered or dashed lines becomes a list, and everything else stays a line
export function steps(text) {
  const out = []; let open = null;
  const shut = () => { if (open) { out.push(`</${open}>`); open = null; } };
  for (const line of String(text || '').split('\n')) {
    const n = line.match(/^\s*\d+[.)]\s+(.*)/), d = line.match(/^\s*[-•*]\s+(.*)/), kind = n ? 'ol' : d ? 'ul' : null;
    if (!kind) { shut(); if (line.trim()) out.push(`<p>${esc(line)}</p>`); continue; }
    if (open !== kind) { shut(); out.push(`<${kind}>`); open = kind; }
    out.push(`<li>${esc((n || d)[1])}</li>`);
  }
  shut();
  return out.join('');
}
const linkOut = (address, words) => /^https:\/\//i.test(address || '') ? outLink(address, words, { extra: '<span class="tsr"> (opens another site)</span>' }) : '';

// ------------------------------------------------------------------ guides offered while a request is written
const solved = (g, before) => rpc('mark_guide', { p_id: g.id, p_helped: true, p_before_ticket: before });
export function offerGuides(stack) {
  const form = $('#dlgform'), title = form?.elements.t; if (!title) return;
  const box = document.createElement('div'); box.className = 'full'; box.setAttribute('role', 'status');
  title.closest('label').after(box);
  let asked = '', timer = null;
  const ask = async () => {
    const words = [title.value, form.elements.dt?.value, form.elements.d?.value].filter(Boolean).join(' ').trim();
    if (words === asked) return; asked = words;
    let found = []; try { found = words.length > 3 ? list(await rpc('guides_for_request', { p_words: words, p_stack: stack })) : []; } catch { /* the form works without them */ }
    if (words !== asked) return;
    box.innerHTML = found.length ? `<p class="small"><b>This may fix it now</b></p>${found.map((g, i) => `<details><summary>${esc(g.title)}${+g.helped ? ` <span class="small muted">helped ${people(g.helped)}</span>` : ''}</summary>
      ${steps(g.body)}${g.link ? `<p>${linkOut(g.link, 'Watch or read more')}</p>` : ''}<p><button type="button" class="ghost sm" data-solved="${i}">This helped, I don't need to send it</button></p></details>`).join('')}` : '';
    box.querySelectorAll('[data-solved]').forEach(b => b.addEventListener('click', async () => {
      try { await solved(found[b.dataset.solved], true); closeDialog(); toast('Glad that worked. Nothing was sent.', 'ok'); } catch (e) { toast(e.message, 'bad'); } }));
  };
  const soon = () => { clearTimeout(timer); timer = setTimeout(ask, 500); };
  form.addEventListener('input', soon); title.addEventListener('change', ask);
}

// ------------------------------------------------------------------ my tickets
export const thread = replies => list(replies).length ? `<ul class="plain">${list(replies).map(r => `<li><b>${esc(strip(r.who))}</b> <span class="small muted">${esc(when(r.at))}</span><div style="white-space:pre-wrap">${esc(r.body)}</div></li>`).join('')}</ul>`
  : '<p class="muted">No replies yet.</p>';

/** A photo that goes with a new ticket (0824): the field, and what sends it once the ticket has its number. */
export const photoField = { name: 'photo', label: 'A photo, if it helps', type: 'file', accept: 'image/*', full: true, help: 'It is made smaller first, and where and when it was taken is left out. Leave students out of it.' };
export async function withPhoto(r, file) {
  if (!r?.id || !file?.size) return r;
  const said = await (await import('./photo-up.js')).addPhoto(r.id, file, 'The photo didn\'t go through. Your ticket did, and you can add the photo to it.');
  toast(said === true ? 'Your photo is with it.' : said, said === true ? 'ok' : 'bad'); return r;
}
const photosOn = (id, d) => import('./wo-job.js').then(m => m.showPhotos(id, d)).catch(() => {});
export async function openMyTicket(id) {
  let t;
  try { t = list((await rpc('my_it_tickets')).sent).find(x => x.id === id); } catch (e) { return toast(e.message, 'bad'); }
  if (!t) return toast(`${id} isn't one of the tickets you sent.`, 'bad');
  openDialog(`${t.id} · ${t.title}`, `${track(ticketSteps(t))}<div class="facts"><div><span>Status</span>${status(t.status)}</div><div><span>Sent</span>${esc(when(t.created_at))}</div>
      ${t.place ? `<div><span>Where</span>${esc(t.place)}</div>` : ''}${t.category ? `<div><span>Kind</span>${esc(t.category)}</div>` : ''}</div>
    <p><b>${esc(strip(t.next))}</b></p>${t.detail ? `<p style="white-space:pre-wrap">${esc(t.detail)}</p>` : ''}${t.resolution ? `<p>What was done: ${esc(t.resolution)}</p>` : ''}<div id="wophotos"></div>
    <h3>Replies</h3>${thread(t.replies)}
    ${t.may_reply ? `<form id="reply" class="grid2"><label class="full">${t.may_reopen ? 'Add something, or say what still happens' : 'Your reply'}<textarea name="b" rows="3" maxlength="4000"></textarea></label>
      <div class="full formactions">${t.may_close ? `<button type="button" class="ghost" id="closeit">${t.may_reopen ? 'It\'s fixed, close it' : 'I don\'t need this any more'}</button>` : ''}
        ${t.may_reopen ? '<button type="button" class="ghost" id="notfixed">It isn\'t fixed</button>' : ''}<button class="primary">Send reply</button></div></form>
      <p class="small muted">Never put a password in a reply.</p>` : ''}`, d => {
    photosOn(t.id, d);
    const words = () => d.querySelector('#reply [name=b]').value.trim();
    const send = async then => { if (!words()) return toast(then ? 'Say what still happens, so IT knows where to look.' : 'Write your reply first.', 'bad');
      if (await act('reply_it_ticket', { p_id: t.id, p_body: words(), p_then: then }, then ? 'Opened again. IT was told.' : 'Sent to IT.')) openMyTicket(t.id); };
    d.querySelector('#reply')?.addEventListener('submit', e => { e.preventDefault(); send(null); });
    d.querySelector('#notfixed')?.addEventListener('click', () => send('Reopen'));
    d.querySelector('#closeit')?.addEventListener('click', () => act('close_my_ticket', { p_id: t.id, p_note: words() || null }, `${t.id} is closed.`));
  });
}
let asked = null;   // the ticket an address opened, so it opens once
export function myTicketsPage(newTicket) {
  return async () => {
    let r; try { r = await rpc('my_it_tickets'); } catch (e) { main().innerHTML = head('My tickets') + problem(e); return; }
    const sent = list(r.sent), open = sent.filter(t => t.open), done = sent.filter(t => !t.open), waiting = open.filter(t => t.waiting_on_me);
    const cols = [{ h: 'Ticket', html: t => `<button class="linkbtn" data-tk="${esc(t.id)}">${esc(t.id)}</button><div><b>${esc(t.title)}</b></div>${t.place ? `<div class="small muted">${esc(t.place)}</div>` : ''}` },
      { h: 'Where it stands', html: t => `${status(t.status)}<div class="small">${esc(strip(t.next))}</div>` }, { h: 'Replies', num: true, html: t => list(t.replies).length ? `<button class="linkbtn" data-tk="${esc(t.id)}" aria-label="${list(t.replies).length} replies on ${esc(t.id)}">${list(t.replies).length}</button>` : '' },
      { h: 'Sent', v: t => day(t.created_at) }];
    main().innerHTML = head('My tickets', 'What you asked IT for, where each one stands, and what was said. You are told when IT answers or fixes it.', '<button class="primary" id="newtk">New tech ticket</button>') +
      (waiting.length ? `<p><b>IT is waiting on your answer:</b> ${waiting.map(t => `<button class="linkbtn" data-tk="${esc(t.id)}">${esc(t.id)}</button>`).join(', ')}</p>` : '') +
      card('Open', table(open, cols, { empty: 'Nothing open.' })) + card('Fixed or closed', table(done, cols, { empty: 'None yet.' })) +
      `<p class="small muted">${r.works_tickets ? 'Tickets you work are in Technology, under My work. ' : ''}<a href="#/campus/how-to-guides">How-to guides</a> may have the answer already. Repairs to rooms and buildings go in Work Orders.</p>`;
    bind('#newtk', 'click', newTicket);
    bind('[data-tk]', 'click', (e, b) => openMyTicket(b.dataset.tk));
    const want = param('t'); if (want && asked !== location.hash) { asked = location.hash; openMyTicket(want); }
  };
}

// ------------------------------------------------------------------ how-to guides
const G = { q: '', dept: '', tab: 'Find a guide' };
const guideFoot = g => `<p class="small muted">${[g.department_name, g.updated ? 'Approved ' + day(g.updated) : '', +g.helped ? `Helped ${people(g.helped)}` : ''].filter(Boolean).map(esc).join(' · ')}</p>`;
async function readGuide(id) {
  let g; try { g = await rpc('read_guide', { p_id: id }); } catch (e) { return toast(e.message, 'bad'); }
  if (!g.title) return openDialog(g.next.title, `${pill(g.next.status, 'warn')}${steps(g.next.body)}`);
  openDialog(g.title, `<div class="guide">${steps(g.body)}</div>${g.link ? `<p>${linkOut(g.link, 'Watch or read more')}</p>` : ''}${guideFoot(g)}
    <p role="status" id="mark">${g.my_mark === true ? 'You said this helped.' : g.my_mark === false ? 'You said this didn\'t help.' : ''}</p>
    <div class="row"><button class="primary" id="yes" aria-pressed="${g.my_mark === true}">This helped</button><button class="ghost" id="no" aria-pressed="${g.my_mark === false}">It didn't</button>
      ${g.may_edit ? '<button class="ghost" id="edit">Change it</button>' : ''}${g.may_retire ? '<button class="ghost" id="down">Take it down</button>' : ''}</div>
    ${g.next ? `<p class="small muted">A new version by ${esc(strip(g.next.by))} is ${g.next.status === 'Waiting' ? 'waiting for approval' : g.next.status.toLowerCase()}.</p>` : ''}${g.may_edit ? `<p class="small muted">It didn't help ${people(g.not_helped)}. ${people(g.saved_tickets)} read it instead of sending a request.</p>` : ''}`, d => {
    const mark = async ok => { try { await rpc('mark_guide', { p_id: id, p_helped: ok }); } catch (e) { return toast(e.message, 'bad'); }
      d.querySelector('#mark').innerHTML = ok ? 'Thanks. That is counted.' : 'Thanks. The department sees that. <a href="#/campus/my-tickets">Send a tech ticket</a> if you still need a hand.';
      d.querySelector('#mark a')?.addEventListener('click', closeDialog); d.querySelector('#yes').setAttribute('aria-pressed', ok); d.querySelector('#no').setAttribute('aria-pressed', !ok); };
    d.querySelector('#yes').addEventListener('click', () => mark(true)); d.querySelector('#no').addEventListener('click', () => mark(false));
    d.querySelector('#edit')?.addEventListener('click', () => writeGuide(null, { ...(g.next || g), id, department: g.department }));
    d.querySelector('#down')?.addEventListener('click', () => act('retire_guide', { p_id: id }, 'Taken down. Staff no longer see it.'));
  });
}
function writeGuide(departments, g = null) {
  formDialog(g ? 'Change the guide' : 'Write a guide', [
    ...(g ? [] : [{ name: 'dep', label: 'Department', type: 'select', required: true, options: departments.map(d => ({ value: d.id, label: d.name })) }]),
    { name: 't', label: 'Title', required: true, full: true, value: g?.title, placeholder: 'Connect a laptop to a classroom display', help: 'The way someone would ask for it.' },
    { name: 'b', label: 'Steps', type: 'textarea', required: true, full: true, value: g?.body, help: 'Plain text, a step to a line. Start a line with 1. or - to make a list. No passwords, and no names of students.' },
    { name: 'k', label: 'Other words people use for it', full: true, value: g?.keywords, placeholder: 'projector, screen, HDMI' },
    { name: 'l', label: 'A video or longer page (https)', full: true, value: g?.link },
    { name: 's', label: 'Then', type: 'select', value: 'Send for approval', options: ['Send for approval', 'Keep as a draft'] }],
  'Save', f => act('save_guide', { p_id: g?.id || null, p_department: f.dep || null, p_title: f.t, p_body: f.b, p_keywords: f.k || null, p_link: f.l || null, p_send: f.s === 'Send for approval' },
    r => r.status === 'Waiting' ? 'Sent. Someone else in the department approves it before staff see it.' : 'Kept as a draft.'),
  g?.reason ? `Sent back: ${esc(g.reason)}` : 'A second person in the department approves it before staff see it.');
}
async function guideDesk(at) {
  let r; try { r = await rpc('guide_desk'); } catch (e) { at.innerHTML = problem(e); return; }
  const rows = list(r.coming), mine = rows.filter(g => g.may_decide);
  at.innerHTML = card('On the way', `${mine.length > 1 ? `<p><button class="primary sm" id="all">Approve all ${mine.length}</button> <span class="small muted">Open each one first. Any you wrote are left for someone else.</span></p>` : ''}${table(rows, [
      { h: 'Guide', html: g => `<b>${esc(g.title)}</b><div class="small muted">${esc(g.department_name)} · ${esc(strip(g.by))}</div>${g.reason ? `<div class="small">Sent back: ${esc(g.reason)}</div>` : ''}` },
      { h: 'Status', html: g => pill(g.status, g.status === 'Waiting' ? 'warn' : '') },
      { h: '', html: g => `<button class="ghost sm" data-look="${esc(g.version)}">${g.may_decide ? 'Read and decide' : 'Read'}</button>${g.may_edit ? ` <button class="ghost sm" data-fix="${esc(g.version)}">Change</button>` : ''}` }],
    { empty: 'Nothing is waiting.', search: false })}`, list(r.departments).length ? '<button class="primary" id="write">Write a guide</button>' : '');
  const by = id => rows.find(g => g.version === id);
  bind('#write', 'click', () => writeGuide(r.departments));
  bind('#all', 'click', () => act('decide_guides', { p_versions: mine.map(g => g.version).slice(0, 200), p_approve: true }, x => `${x.decided} approved. Staff can find them now.`));
  bind('[data-fix]', 'click', (e, b) => writeGuide(null, by(b.dataset.fix)));
  bind('[data-look]', 'click', (e, b) => { const g = by(b.dataset.look);
    openDialog(g.title, `<div class="guide">${steps(g.body)}</div>${g.link ? `<p>${linkOut(g.link, 'Watch or read more')}</p>` : ''}<p class="small muted">${esc(g.department_name)} · written by ${esc(strip(g.by))}${g.keywords ? ` · also found by: ${esc(g.keywords)}` : ''}</p>
      ${g.may_decide ? `<form id="dec" class="grid2"><label class="full">What to change, if you send it back<input name="r" maxlength="1000"></label><div class="full formactions"><button type="button" class="ghost" id="back">Send back</button><button class="primary">Approve</button></div></form>` : ''}`, d => {
      const go = ok => act('decide_guides', { p_versions: [g.version], p_approve: ok, p_reason: d.querySelector('[name=r]').value || null }, ok ? 'Approved. Staff can find it now.' : 'Sent back to the writer.');
      d.querySelector('#dec')?.addEventListener('submit', e => { e.preventDefault(); go(true); }); d.querySelector('#back')?.addEventListener('click', () => go(false)); }); });
}
export async function guidesPage() {
  let r; try { r = await rpc('find_guides', { p_words: G.q || null, p_department: G.dept || null }); } catch (e) { main().innerHTML = head('How-to guides') + problem(e); return; }
  if (param('desk') && asked !== location.hash) { asked = location.hash; G.tab = 'For your department'; }
  if (!r.may_write) G.tab = 'Find a guide';
  main().innerHTML = head('How-to guides', 'Short answers from the departments, each approved by a second person there.') + (r.may_write ? tabs(['Find a guide', 'For your department'], G.tab) : '') + '<div id="pane"></div>';
  bind('[data-tab]', 'click', (e, b) => { G.tab = b.dataset.tab; guidesPage(); });
  if (G.tab !== 'Find a guide') return guideDesk($('#pane'));
  const show = x => { $('#hits').innerHTML = (list(x.guides).length ? list(x.guides).map(g => `<section class="card"><h2><button class="linkbtn" data-g="${esc(g.id)}">${esc(g.title)}</button></h2><p>${esc(g.summary)}</p>${guideFoot(g)}</section>`).join('')
      : `<div class="empty">No guide matches. Try other words, or <a href="#/campus/my-tickets">send a tech ticket</a>.</div>`) + (x.count > list(x.guides).length ? '<p class="small muted">Showing the first 100. Add a word to narrow it.</p>' : '');
    $('#n').textContent = x.count === 1 ? '1 guide' : `${x.count} guides`; bind('[data-g]', 'click', (e, b) => readGuide(b.dataset.g)); };
  $('#pane').innerHTML = `<form class="row" id="find" role="search"><label>Search the guides<input type="search" name="q" value="${esc(G.q)}" placeholder="projector, password, printer"></label>
      <label>Department<select name="d"><option value="">All departments</option>${list(r.departments).map(d => `<option value="${esc(d.id)}" ${d.id === G.dept ? 'selected' : ''}>${esc(d.name)}</option>`).join('')}</select></label>
      <button class="primary">Search</button><span class="small muted" id="n" role="status"></span></form><div id="hits"></div>`;
  show(r);
  const find = async () => { const f = $('#find'); G.q = f.elements.q.value.trim(); G.dept = f.elements.d.value; try { show(await rpc('find_guides', { p_words: G.q || null, p_department: G.dept || null })); } catch (e) { toast(e.message, 'bad'); } };
  $('#find').addEventListener('submit', e => { e.preventDefault(); find(); }); $('#find').elements.d.addEventListener('change', find);
}

// ------------------------------------------------------------------ the directory
const D = { q: '', unit: '' };
export async function directoryPage() {
  let r; try { r = await rpc('staff_directory', { p_words: D.q || null, p_unit: D.unit || null, p_from: 0 }); } catch (e) { main().innerHTML = head('Directory') + problem(e); return; }
  let rows = list(r.people), count = r.count;
  const units = list(r.units), group = k => units.filter(u => u.kind === k).map(u => `<option value="${esc(u.id)}" ${u.id === D.unit ? 'selected' : ''}>${esc(u.name)}</option>`).join('');
  main().innerHTML = head('Directory', 'Find a coworker by name, job, department or campus. Work email, work phone and place only.') +
    (r.im_left_out ? '<div class="notice">You don\'t show in the directory. Human Resources can change that.</div>' : '') +
    card('', `<form class="row" id="find" role="search"><label>Search<input type="search" name="q" value="${esc(D.q)}" placeholder="name, job, department or campus"></label>
      <label>Department or campus<select name="u"><option value="">All of them</option><optgroup label="Campuses">${group('campus')}</optgroup><optgroup label="Departments">${group('department')}</optgroup></select></label><button class="primary">Search</button>
      <span class="small muted" id="n" role="status"></span></form><div id="hits"></div>`) +
    (list(r.left_out).length ? card('Left out of the directory', `<p class="small muted">Only Human Resources sees this list. Names on work itself, such as a ticket or an approval, still show.</p>${table(r.left_out, [{ h: 'Name', v: p => strip(p.name) }, { h: 'Job', v: p => strip(p.title) },
      { h: '', html: p => `<button class="ghost sm" data-back="${esc(p.id)}" aria-label="Put ${esc(strip(p.name))} back">Put back</button>` }], { search: false })}`) : '') +
    `<p class="small muted">${r.may_edit ? 'You keep work phones and rooms. A whole list loads under Import in the Human Resource stack.' : 'Something wrong here? Tell Human Resources or Technology.'}</p>`;
  const phone = p => p.phone ? `<a href="tel:${esc(p.phone.replace(/[^\d+]/g, '') + (p.extension ? ',' + p.extension : ''))}">${esc(p.phone)}</a>${p.extension ? ` ext. ${esc(p.extension)}` : ''}` : p.extension ? `ext. ${esc(p.extension)}` : '';
  const show = () => {
    $('#n').textContent = count === 1 ? '1 person' : `${count} people`;
    $('#hits').innerHTML = table(rows, [{ h: 'Name', html: p => `<b>${esc(p.name)}</b><div class="small muted">${esc(strip(p.title))}</div>` }, { h: 'Department or campus', html: p => `${esc(list(p.where).join(', '))}${p.room ? `<div class="small muted">${esc(p.room)}</div>` : ''}` },
      { h: 'Email', html: p => p.email ? `<a href="mailto:${esc(p.email)}">${esc(p.email)}</a>` : '' }, { h: 'Work phone', html: phone },
      ...(r.may_edit ? [{ h: '', html: p => `<button class="ghost sm" data-edit="${esc(p.id)}" aria-label="Change ${esc(p.name)}">Change</button>` }] : [])], { empty: 'No one matches. Try part of a name, or fewer words.', search: false, limit: 1e4 }) +
      (rows.length < count ? `<p><button class="ghost" id="more">Show more (${count - rows.length} left)</button></p>` : '');
    bind('#more', 'click', async () => { try { rows = rows.concat(list((await rpc('staff_directory', { p_words: D.q || null, p_unit: D.unit || null, p_from: rows.length })).people)); show(); } catch (e) { toast(e.message, 'bad'); } });
    bind('[data-edit]', 'click', (e, b) => editPerson(rows.find(p => p.id === b.dataset.edit), r));
  };
  show();
  const find = async () => { const f = $('#find'); D.q = f.elements.q.value.trim(); D.unit = f.elements.u.value;
    try { const x = await rpc('staff_directory', { p_words: D.q || null, p_unit: D.unit || null, p_from: 0 }); rows = list(x.people); count = x.count; show(); } catch (e) { toast(e.message, 'bad'); } };
  $('#find').addEventListener('submit', e => { e.preventDefault(); find(); }); $('#find').elements.u.addEventListener('change', find);
  bind('[data-back]', 'click', (e, b) => act('leave_out_of_directory', { p_person: b.dataset.back, p_out: false }, 'Back in the directory.'));
}
function editPerson(p, r) {
  formDialog(p.name, [{ name: 'ph', label: 'Work phone', type: 'tel', value: p.phone, placeholder: '(555) 555-0100' }, { name: 'x', label: 'Extension', value: p.extension }, { name: 'rm', label: 'Room or office', full: true, value: p.room }], 'Save',
    f => act('save_staff_contact', { p_person: p.id, p_phone: f.ph || null, p_extension: f.x || null, p_room: f.rm || null }, 'Saved'), 'Work numbers only. Never a home or personal phone, or a home address.');
  if (r.may_leave_out) {
    $('.dlgbody').insertAdjacentHTML('beforeend', `<hr><p>Does it put ${esc(p.name)} at risk to be found here? Leave them out: they won't show to anyone but Human Resources. No reason is asked for or kept.</p><p><button class="ghost" id="out">Leave out of the directory</button></p>`);
    $('#out').addEventListener('click', () => act('leave_out_of_directory', { p_person: p.id, p_out: true }, `${p.name} no longer shows in the directory.`));
  }
}

// ------------------------------------------------------------------ links to other systems (Technology)
export async function linksPage() {
  let r; try { r = await rpc('links_kept'); } catch (e) { main().innerHTML = head('Links') + problem(e); return; }
  const rows = list(r.links);
  main().innerHTML = head('Links to other systems', 'The systems your district keeps beside K12 Stack. They show on the App\'s home, on the web and the phone, to the people you choose.', r.may_edit ? '<button class="primary" id="add">Add a link</button>' : '') +
    card('', table(rows, [{ h: 'Link', html: l => `<b>${esc(l.name)}</b><div class="small">${linkOut(l.address, l.address)}</div>${l.about ? `<div class="small muted">${esc(l.about)}</div>` : ''}` }, { h: 'Who sees it', v: l => l.who }, { h: 'Shows', html: l => pill(l.active ? 'On' : 'Off', l.active ? 'ok' : '') },
      { h: 'Last changed', html: l => `${esc(day(l.saved_at))}<div class="small muted">${esc(strip(l.saved_by))}</div>` }, ...(r.may_edit ? [{ h: '', html: l => `<button class="ghost sm" data-l="${esc(l.id)}" aria-label="Change ${esc(l.name)}">Change</button>` }] : [])], { empty: 'No links yet. Add the first one, or load a sheet under Import.' })) +
    '<p class="small muted">A link only opens the other system\'s own page. People sign in there as they do today, and K12 Stack sends it nothing.</p>';
  const edit = l => {
    const boxes = (name, title, all, on) => `<fieldset class="full"><legend>${title}</legend>${all.map(o => `<label class="check"><input type="checkbox" name="${name}" value="${esc(o.id)}" ${list(on).includes(o.id) ? 'checked' : ''}> ${esc(o.name)}</label>`).join('')}</fieldset>`;
    openDialog(l ? `Change ${l.name}` : 'Add a link', `<form class="grid2" id="lf"><label>Name<input name="n" required maxlength="60" value="${esc(l?.name)}"></label><label>Address<input name="a" type="url" required pattern="https://.*" placeholder="https://" value="${esc(l?.address)}"></label>
        <label class="full">A few words about it<input name="t" maxlength="160" value="${esc(l?.about)}"></label><label>Order<input name="s" type="number" value="${esc(l?.sort ?? 100)}"><small>Low numbers come first.</small></label>
        <label>Shows<select name="on"><option value="1">On</option><option value="0" ${l && !l.active ? 'selected' : ''}>Off</option></select></label>
        <p class="full small muted">Tick nothing below for all staff. If you tick a campus and a job, a person needs both.</p>
        ${boxes('d', 'Departments', list(r.departments), l?.departments)}${boxes('c', 'Campuses', list(r.campuses), l?.campuses)}${boxes('j', 'Jobs', list(r.jobs).map(j => ({ id: j, name: j })), l?.jobs)}
        <div class="full formactions"><button class="primary">Save</button></div></form>`, d => d.querySelector('#lf').addEventListener('submit', e => { e.preventDefault(); const f = new FormData(e.target);
      act('save_link', { p_id: l?.id || null, p_name: f.get('n'), p_address: f.get('a').trim(), p_about: f.get('t') || null, p_departments: f.getAll('d'), p_campuses: f.getAll('c'), p_jobs: f.getAll('j'), p_sort: +f.get('s') || 0, p_active: f.get('on') === '1' },
        'Saved. It shows the next time someone opens the App.'); }));
  };
  bind('#add', 'click', () => edit(null)); bind('[data-l]', 'click', (e, b) => edit(rows.find(l => l.id === b.dataset.l)));
}
