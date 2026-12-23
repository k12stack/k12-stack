// Forms (0376), a Core service every department uses, on the Employee Stack's Forms screen. Fill in what was sent to you, approve
// what waits for you, make a form, and read who answered. The server decides who sees a form, a name or an answer; student answers
// have no download. A form that needs a signature goes through Signatures instead.
import { main, esc, day, when, sb, rpc, act, bind, pill, table, head, card, kpis, formDialog, openDialog, closeDialog, decide, toast } from './ui.js';
import { questions, answersIn, live, missing, allQuestions, hide } from './form-fill.js';

const list = v => Array.isArray(v) ? v : [];
const strip = s => String(s || '').replace(/ \((synthetic|demo)\)/g, '');
const base = () => `#/${(location.hash.match(/^#\/([a-z_]+)/) || [])[1] || 'campus'}/forms`;
const go = q => { const to = base() + (q ? `?${q}` : ''); if (location.hash === to) formsPage(); else location.hash = to; };
const back = '<a class="btn ghost" href="#/campus/forms">All forms</a>';
const KINDS = { short: 'Short answer', long: 'Long answer', choice: 'One choice from a list', yesno: 'Yes or no', date: 'Date', number: 'Number', file: 'A file (staff only)' };
const ROLES = { supervisor: 'Their supervisor', principal: 'The principal', department_head: 'The head of the department that sent the form' };
const TONE = { Open: 'ok', Approved: 'ok', Received: 'ok', Yes: 'ok', Answered: 'ok', 'Sent back': 'bad', 'Two answers': 'bad', Draft: '', Closed: '', Waiting: 'warn', 'Waiting for approval': 'warn', 'No answer': 'warn' };
const state = s => pill(s, TONE[s] ?? '');
const saidNo = s => s === false ? 'No' : s === true ? 'Yes' : '';
const stop = e => { main().innerHTML = head('Forms', '', back) + `<div class="notice">${esc(e.message)}</div>`; };

export async function formsPage() {
  const p = new URLSearchParams(location.hash.split('?')[1] || '');
  try {
    if (p.get('f')) return await fill(p.get('f'), p.get('again'));
    if (p.get('a')) return await answer(p.get('a'));
    if (p.get('v')) return await version(p.get('v'));
    if (p.get('r')) return await results(p.get('r'));
    return await home();
  } catch (e) { stop(e); }
}

// ------------------------------------------------------------------ the first screen
async function home() {
  const r = await rpc('forms_home'), due = list(r.fill).filter(f => !f.many && !f.mine), wait = [...list(r.decide), ...list(r.approve)];
  main().innerHTML = head('Forms', 'Fill in a form, approve one, or make one for your department. A second person approves a form before it goes out.', list(r.build).length ? '<button class="primary" id="new">New form</button>' : '') +
    (wait.length ? card('Waiting for you', table(wait, [{ h: 'What', html: x => x.version ? `<a href="${base()}?v=${esc(x.version)}"><b>Approve a form: ${esc(x.title)}</b></a>` : `<a href="${base()}?a=${esc(x.id)}"><b>Approve an answer: ${esc(x.title)}</b></a>` },
      { h: 'From', v: x => strip(x.from || x.unit_name) }, { h: '', html: x => x.flags ? pill('Asks for private facts', 'warn') : '' }], { download: false })) : '') +
    card('For you to fill in', table(list(r.fill), [{ h: 'Form', html: f => `<a href="${base()}?f=${esc(f.form)}"><b>${esc(f.title)}</b></a>` }, { h: 'From', k: 'unit_name' }, { h: 'Answer by', v: f => day(f.closes_on) },
      { h: 'You', html: f => f.many ? '<span class="muted">When you need it</span>' : f.mine ? state(f.mine === 'Received' ? 'Answered' : f.mine) : pill('No answer yet', 'warn') }], { empty: 'Nobody has sent you a form.', download: false }), due.length ? pill(`${due.length} to answer`, 'warn') : '') +
    (list(r.sent).length ? card('What you sent', table(r.sent, [{ h: 'Form', html: a => `<a href="${base()}?a=${esc(a.id)}">${esc(a.title)}</a>` }, { h: 'Sent', v: a => when(a.at) }, { h: 'Where it stands', html: a => a.replaced ? '<span class="muted">Replaced by a newer answer</span>' : state(a.status) + (a.with ? ` <span class="small muted">with ${esc(strip(a.with))}</span>` : '') + (a.status === 'Sent back' && a.note ? `<div class="small">${esc(a.note)}</div>` : '') },
      { h: '', html: a => a.status === 'Sent back' && !a.replaced ? `<a class="btn ghost sm" href="${base()}?f=${esc(a.form)}&again=${esc(a.id)}">Fix and send again</a>` : '' }], { download: false })) : '') +
    (list(r.forms).length || list(r.build).length ? card('Forms your departments send', table(list(r.forms), [{ h: 'Form', html: f => `<a href="${base()}?v=${esc(f.version)}"><b>${esc(f.title)}</b></a><div class="small muted">${esc(f.unit_name)}, version ${esc(f.no)}</div>` }, { h: 'Status', html: f => state(f.state) },
      { h: 'Who answers', v: f => ({ staff: 'Staff', families: 'Families', both: 'Staff and families' })[f.audience] }, { h: 'Answers', num: true, html: f => f.live ? `<a href="${base()}?r=${esc(f.form)}">${esc(f.answers)}<span class="tsr"> answers to ${esc(f.title)}</span></a>` : '' }, { h: 'By', v: f => strip(f.by) }], { empty: 'No forms yet. Choose New form.', download: false })) : '');
  bind('#new', 'click', () => r.build.length === 1 ? build(null, r.build[0].id) : formDialog('New form', [{ name: 'u', label: 'Which department or campus is it from?', type: 'select', options: r.build.map(u => ({ value: u.id, label: u.name })) }], 'Start', f => { closeDialog(); build(null, f.u); }));
}

// ------------------------------------------------------------------ filling one in
/** Keep a file in the district's own folder, where the server says, and hand back what the server functions take. */
async function keep(file) {
  const sha256 = [...new Uint8Array(await crypto.subtle.digest('SHA-256', await file.arrayBuffer()))].map(b => b.toString(16).padStart(2, '0')).join(''), ext = (file.name.split('.').pop() || '').toLowerCase();
  const path = await rpc('document_upload_path', { p_sha256: sha256, p_ext: ext });
  if (!path) throw new Error('This file could not be stored: only district staff can file documents.');
  const { error } = await sb.storage.from('district-documents').upload(path, file, { contentType: file.type || 'application/octet-stream', upsert: false });
  if (error && !/exists|Duplicate/i.test(error.message)) throw new Error('The file could not be stored. Use a PDF, a photo, or a Word, Excel or PowerPoint file.');
  return { sha256, ext, name: file.name };
}
const consentAsk = text => text ? `<fieldset class="full"><legend>${esc(text)}</legend><label class="check"><input type="radio" name="says" value="yes" required> Yes</label><label class="check"><input type="radio" name="says" value="no"> No</label></fieldset>` : '';
async function fill(id, again) {
  const f = await rpc('form_to_answer', { p_form: id }), last = f.last;
  main().innerHTML = head(f.title, `From ${esc(f.unit)}.${f.closes_on ? ` Answer by ${esc(day(f.closes_on))}.` : ''}`, back) +
    (last && !f.many ? `<div class="notice">You answered on ${esc(day(last.at))}. ${last.status === 'Sent back' ? `It was sent back: ${esc(last.note || '')}` : 'Answer again only to change it. Both answers are kept.'}</div>` : '') +
    (!f.open ? '<div class="notice">This form is closed.</div>' : card('', `${f.intro ? `<p>${esc(f.intro).replace(/\n/g, '<br>')}</p>` : ''}<form class="grid2" id="fill">${consentAsk(f.consent)}<div class="full grid2" data-rest>${questions(f.sections, esc)}</div>
      ${list(f.route).length ? `<p class="full small muted">After you send it: ${esc(f.route.map(x => ROLES[x].replace('Their', 'your').replace('The ', 'the ')).join(', then '))}.</p>` : ''}
      ${f.private ? '<p class="full small muted">Some of these questions are private. Your answers are stored locked, and each time someone opens them it is recorded.</p>' : ''}<div class="full formactions"><button class="primary">Send</button></div></form>`));
  const el = main().querySelector('#fill'); if (!el) return;
  const no = () => !!f.consent && el.elements.says?.value === 'no';
  live(el, f.sections, 'q', () => hide(el.querySelector('[data-rest]'), no()));
  el.addEventListener('submit', async e => { e.preventDefault(); const a = no() ? {} : answersIn(el, f.sections), gap = no() ? null : missing(f.sections, a), b = el.querySelector('.primary');
    if (gap) return toast(gap, 'bad');
    b.disabled = true;
    try { for (const k of Object.keys(a)) if (a[k] instanceof File) a[k] = await keep(a[k]);
      const r = await rpc('send_form_answer', { p_form: f.form, p_answers: a, p_says: f.consent ? !no() : null, p_replaces: again || null });
      toast(r.goes_to ? `Sent. ${strip(r.goes_to)} looks at it next.` : 'Sent.', 'ok'); go(''); }
    catch (x) { toast(x.message, 'bad'); b.disabled = false; } });
}

// ------------------------------------------------------------------ one answer
async function answer(id) {
  const a = await rpc('form_answer', { p_answer: id }); let sec = null;
  main().innerHTML = head(a.title, `${esc(strip(a.from))}${a.student ? ` for ${esc(a.student)}` : ''}, ${esc(when(a.at))}. Version ${esc(a.no)} of the form.`, back) +
    card('The answer', `${a.consent ? `<p><b>${esc(a.consent)}</b> ${pill(saidNo(a.says), a.says ? 'ok' : 'bad')}</p>` : ''}<dl class="facts">${list(a.answers).map(x => { const h = x.section && x.section !== sec ? `</dl><h3 class="dh">${esc(x.section)}</h3><dl class="facts">` : ''; sec = x.section;
      return `${h}<div><dt>${esc(x.label)}</dt><dd>${x.path ? `<button class="linkbtn" data-file="${esc(x.path)}">${esc(x.value)}</button>` : esc(x.kind === 'date' ? day(x.value) : x.value)}${x.private ? ` ${pill('Private')}` : ''}</dd></div>`; }).join('')}</dl>
      <p class="small muted">${esc(a.how || '')}${a.entered_by ? `, entered by ${esc(strip(a.entered_by))}` : ''}. ${a.student ? 'Opening this was logged.' : ''}</p>${list(a.before).length ? `<p class="small">Earlier answers: ${a.before.map(b => `<a href="${base()}?a=${esc(b.id)}">${esc(when(b.at))}${b.says == null ? '' : `, ${b.says ? 'yes' : 'no'}`}</a>`).join(' · ')}</p>` : ''}`, state(a.status)) +
    (list(a.steps).length ? card('Approval', table(a.steps, [{ h: 'Step', k: 'step', num: true }, { h: 'Who', html: s => `${esc(strip(s.person))}<div class="small muted">${esc(ROLES[s.role])}</div>` }, { h: 'Decision', html: s => state(s.status) + (s.note ? `<div class="small">${esc(s.note)}</div>` : '') }, { h: 'When', v: s => when(s.at) }], { search: false, download: false })) : '') +
    (a.may_decide ? card('Your decision', `<form class="grid2" id="dec"><label class="full">A note. Needed when you send it back<textarea name="n" rows="2" maxlength="1000"></textarea></label><div class="full formactions"><button type="button" class="ghost" id="no">Send back</button><button class="primary">Approve</button></div></form>`) : '');
  const say = ok => act('decide_form_answer', { p_answer: id, p_approve: ok, p_note: main().querySelector('[name=n]').value || null }, r => r.next ? `Approved. ${strip(r.next)} looks at it next.` : ok ? 'Approved.' : 'Sent back.');
  bind('#dec', 'submit', () => say(true)); bind('#no', 'click', () => say(false));
  bind('[data-file]', 'click', async (e, b) => { const { data, error } = await sb.storage.from('district-documents').createSignedUrl(b.dataset.file, 120); if (error || !data?.signedUrl) return toast('The file could not be opened.', 'bad'); window.open(data.signedUrl, '_blank', 'noopener'); });
}

// ------------------------------------------------------------------ who answered
async function results(id) {
  const r = await rpc('form_answers_list', { p_form: id }), fam = r.audience !== 'staff', stf = r.audience !== 'families', kids = list(r.students), staff = list(r.staff);
  const f = new URLSearchParams(location.hash.split('?')[1] || '').get('s'), link = (n, s) => n == null ? '<span class="muted">Hidden</span>' : kids.length || !fam ? `<a href="${base()}?r=${esc(id)}&s=${encodeURIComponent(s)}">${esc(n)}</a>` : esc(n);
  const shown = f && f !== 'asked' ? kids.filter(k => f === 'answered' ? k.state !== 'No answer' : k.state === f) : kids, people = f && f !== 'asked' && !fam ? staff.filter(s => f === 'answered' ? s.id : s.status === f) : staff;
  main().innerHTML = head(r.title, `${esc(r.unit_name)}. ${esc(r.state)}.${r.closes_on ? ` Answers by ${esc(day(r.closes_on))}.` : ''}`, back + (r.may_run && r.state === 'Open' ? `${r.many ? '' : '<button class="ghost" id="remind">Remind who hasn\'t answered</button>'}<button class="ghost" id="close">Close the form</button>` : '')) +
    (fam ? kpis([{ label: 'Students asked about', value: link(r.asked, 'asked') }, { label: 'Answered', value: link(r.answered, 'answered') }, ...(r.many ? [] : [{ label: 'No answer', value: link(r.asked - r.answered, 'No answer'), tone: r.asked > r.answered ? 'warn' : '' }]),
        ...(r.consent ? [{ label: 'Yes', value: link(r.yes, 'Yes'), tone: 'ok' }, { label: 'No', value: link(r.no_, 'No') }, { label: 'Two adults, two answers', value: link(r.mixed, 'Two answers'), tone: r.mixed ? 'bad' : '' }] : [])]) +
      (r.counts_hidden ? `<div class="notice">How families chose shows once ${esc(r.small_group)} have answered, so nobody can be picked out.</div>` : '') +
      (kids.length ? card('Students', table(shown, [{ h: 'Student', html: k => `<b>${esc(k.name)}</b><div class="small muted">Grade ${esc(k.grade)}</div>` }, { h: 'Answer', html: k => state(k.state) + (k.check_orders ? ` ${pill('A court order is on file: check it', 'warn')}` : '') },
        { h: 'Who said it, and when', html: k => list(k.said).map(a => `<div><a href="${base()}?a=${esc(a.id)}">${esc(a.by)}</a>${a.says == null ? '' : `: ${a.says ? 'yes' : 'no'}`}, ${esc(when(a.at))}${a.replaced ? ' <span class="muted">(changed since)</span>' : ''}${a.no < r.no ? ` <span class="muted">(to version ${esc(a.no)})</span>` : ''}${/^On paper/.test(a.how || '') ? ' <span class="muted">(on paper)</span>' : ''}</div>`).join('') },
        ...(r.consent && r.state === 'Open' ? [{ h: '', html: k => `<button class="ghost sm" data-paper="${esc(k.id)}" aria-label="Enter a paper answer for ${esc(k.name)}">Paper answer</button>` }] : [])], { download: false }) + '<p class="small muted">Student answers are read here and not downloaded.</p>') : '') +
      (r.hidden_names ? `<p class="small muted">${esc(r.hidden_names)} ${r.hidden_names === 1 ? 'student is' : 'students are'} counted without a name, because their records aren't part of your work.</p>` : '') : '') +
    (stf ? kpis([{ label: 'Staff who may answer', value: fam ? esc(r.staff_asked) : link(r.staff_asked, 'asked') }, { label: 'Staff who answered', value: fam ? esc(r.staff_answered) : link(r.staff_answered, 'answered') }]) +
      (staff.length ? card('Staff', table(people, [{ h: 'Name', html: s => `<b>${esc(strip(s.name))}</b><div class="small muted">${esc(strip(s.title))}</div>` }, { h: 'Answer', html: s => s.id ? `<a href="${base()}?a=${esc(s.id)}">${esc(when(s.at))}</a>${s.says == null ? '' : ` ${s.says ? 'Yes' : 'No'}`}${s.replaced ? ' <span class="muted">(changed since)</span>' : ''}` : '' },
        { h: 'Status', html: s => state(s.status) + (s.with ? ` <span class="small muted">with ${esc(strip(s.with))}</span>` : '') }], { download: false })) : '') : '');
  bind('#remind', 'click', () => act('remind_form', { p_form: id }, x => `${x.told} told.`));
  bind('#close', 'click', () => openDialog('Close the form', '<p>Nobody can answer after this. A family can still take back a yes. The answers stay.</p><div class="formactions"><button class="primary" id="yes">Close it</button></div>', d => d.querySelector('#yes').addEventListener('click', () => act('close_form', { p_form: id }, 'Closed.'))));
  bind('[data-paper]', 'click', (e, b) => paper(id, r, kids.find(k => k.id === b.dataset.paper)));
}
async function paper(form, r, k) {
  let g; try { g = list((await rpc('form_adults', { p_form: form, p_student: k.id })).adults); } catch (e) { return toast(e.message, 'bad'); }
  if (!g.length) return toast('No adult on file may answer for this student. Check the student\'s adults and orders.', 'bad');
  formDialog(`A paper answer for ${k.name}`, [{ name: 'g', label: 'Who signed', type: 'select', options: g.map(x => ({ value: x.id, label: x.name })) }, { name: 'y', label: 'What it says', type: 'select', options: [{ value: 'yes', label: 'Yes' }, { value: 'no', label: 'No' }] },
    { name: 'h', label: 'How it came in', required: true, full: true, placeholder: 'Signed slip, December 12' }], 'Record it', f => act('record_paper_answer', { p_form: form, p_student: k.id, p_guardian: f.g, p_says: f.y === 'yes', p_how: f.h }, 'Recorded. Keep the paper.'), `The form says: ${esc(r.title)}. Your name is kept with it.`);
}

// ------------------------------------------------------------------ reading and approving a version
async function version(id) {
  const v = await rpc('form_version', { p_version: id }), flagged = new Map(list(v.flags).map(f => [f.id, f.why])), label = Object.fromEntries(allQuestions(v.sections).map(q => [q.id, q.label]));
  main().innerHTML = head(v.title, `${esc(v.unit_name)}, version ${esc(v.no)}, written by ${esc(strip(v.by))}.${v.approved_by ? ` Approved by ${esc(strip(v.approved_by))} on ${esc(day(v.approved_at))} and sealed.` : ''}`, back +
      (v.may_change ? `<button class="ghost" id="edit">${v.status === 'Approved' ? 'Start a new version' : 'Change it'}</button>` : '') + (v.may_change && v.status !== 'Approved' ? '<button class="primary" id="send">Send for approval</button>' : '') + (v.status === 'Approved' ? `<a class="btn ghost" href="${base()}?r=${esc(v.form)}">Answers</a>` : '')) +
    (v.status === 'Sent back' && v.note ? `<div class="notice">Sent back: ${esc(v.note)}</div>` : '') +
    card('How it works', `<dl class="facts"><div><dt>Who answers</dt><dd>${esc(v.to_words)}</dd></div><div><dt>How often</dt><dd>${v.many ? 'As many times as they need' : 'One answer each. A change is a new answer beside the old one'}</dd></div>
      <div><dt>Open</dt><dd>${v.opens_on ? esc(day(v.opens_on)) : 'As soon as it is approved'}${v.closes_on ? ` to ${esc(day(v.closes_on))}` : ', with no last day'}</dd></div><div><dt>After an answer</dt><dd>${list(v.route).length ? esc(v.route.map(x => ROLES[x]).join(', then ')) : 'Nobody has to approve it'}</dd></div></dl>`, state(v.state)) +
    card('What people see', `${v.intro ? `<p>${esc(v.intro).replace(/\n/g, '<br>')}</p>` : ''}${v.consent_text ? `<p><b>${esc(v.consent_text)}</b> Yes or no</p>` : ''}${list(v.sections).map(s => `${s.title ? `<h3 class="dh">${esc(s.title)}</h3>` : ''}${table(s.questions, [
      { h: 'Question', html: q => `<b>${esc(q.label)}</b>${q.help ? `<div class="small muted">${esc(q.help)}</div>` : ''}${q.show_if?.q ? `<div class="small muted">Shows only when "${esc(label[q.show_if.q])}" is ${esc(q.show_if.is)}</div>` : ''}` }, { h: 'Answer', html: q => esc(KINDS[q.kind]) + (q.kind === 'choice' ? `<div class="small muted">${esc(q.choices.join(', '))}</div>` : '') },
      { h: '', html: q => (q.required ? pill('Required') : '') + (flagged.has(q.id) ? ' ' + pill(`Private: ${flagged.get(q.id).toLowerCase()}`, 'warn') : '') }], { search: false, download: false })}`).join('')}`) +
    (v.may_decide ? card('Your decision', `<form class="grid2" id="dec">${flagged.size ? `<label class="full check"><input type="checkbox" name="r"> I read the ${flagged.size === 1 ? 'question' : `${flagged.size} questions`} about private facts, and this form needs ${flagged.size === 1 ? 'it' : 'them'}</label>` : ''}
      <label class="full">A note. Needed when you send it back<textarea name="n" rows="2" maxlength="1000"></textarea></label><div class="full formactions"><button type="button" class="ghost" id="no">Send back</button><button class="primary">Approve and send it out</button></div></form>`) : '');
  const say = ok => act('decide_form', { p_version: id, p_approve: ok, p_note: main().querySelector('[name=n]').value || null, p_read_flags: !!main().querySelector('[name=r]')?.checked }, r => ok ? `Approved.${r.told ? ` ${r.told} told.` : ''}` : 'Sent back.');
  bind('#dec', 'submit', () => say(true)); bind('#no', 'click', () => say(false)); bind('#edit', 'click', () => build(v, v.unit));
  bind('#send', 'click', () => act('submit_form', { p_version: id }, r => r.told ? 'Sent. A second person in the department approves it.' : 'Sent, but nobody else here can approve it. Ask your chief, or have the System Architect name a Manager.'));
}

// ------------------------------------------------------------------ making one
async function build(v, unit) {
  let o; try { o = await rpc('form_choices', { p_unit: unit }); } catch (e) { return toast(e.message, 'bad'); }
  const d = v ? { title: v.title, intro: v.intro || '', consent: v.consent_text || '', audience: v.audience, many: v.many, opens_on: v.opens_on || '', closes_on: v.closes_on || '', staff_to: v.staff_to || {}, family_to: v.family_to || {}, route: list(v.route), sections: structuredClone(list(v.sections)) }
    : { title: '', intro: '', consent: '', audience: 'staff', many: false, opens_on: '', closes_on: '', staff_to: { everyone: true }, family_to: { campuses: o.campuses.length === 1 ? [o.campuses[0].id] : [] }, route: [], sections: [{ title: '', questions: [{ id: 'q1', kind: 'short', label: '', required: true }] }] };
  let n = allQuestions(d.sections).reduce((m, q) => Math.max(m, +(/^q(\d+)$/.exec(q.id)?.[1] || 0)), 0);
  const val = name => main().querySelector(`[name="${name}"]`)?.value ?? '', ticks = name => [...main().querySelectorAll(`[name="${name}"]:checked`)].map(x => x.value);
  // What is typed goes back into d before each redraw, so nothing is lost when a question is added or moved
  const read = () => { Object.assign(d, { title: val('title'), intro: val('intro'), consent: val('consent'), audience: val('audience'), many: val('many') === 'yes', opens_on: val('opens'), closes_on: val('closes'), route: [val('r1'), val('r2')].filter((x, i, a) => x && a.indexOf(x) === i),
      staff_to: val('staff') === 'all' ? { everyone: true } : { units: ticks('su'), jobs: ticks('sj') }, family_to: { campuses: ticks('fc'), grades: ticks('fg'), classes: ticks('fk') } });
    d.sections.forEach((s, i) => { s.title = val(`s${i}t`); s.questions.forEach((q, j) => { const p = `s${i}q${j}`; q.label = val(p + 'l'); q.kind = val(p + 'k'); q.help = val(p + 'h'); q.required = !!main().querySelector(`[name="${p}r"]`)?.checked;
      if (q.kind === 'choice') q.choices = val(p + 'c').split('\n').map(x => x.trim()).filter(Boolean); else delete q.choices;
      const w = val(p + 'w'); if (w) { const [a, ...b] = w.split('='); q.show_if = { q: a, is: b.join('=') }; } else delete q.show_if; }); }); };
  const pick = (name, label, items, on) => items.length ? `<fieldset class="full"><legend>${esc(label)}</legend>${items.map(x => `<label class="check"><input type="checkbox" name="${name}" value="${esc(x.id)}" ${list(on).includes(x.id) ? 'checked' : ''}> ${esc(x.name)}</label>`).join('')}</fieldset>` : '';
  const sel = (name, label, options, now, extra = '') => `<label ${extra}>${esc(label)}<select name="${name}">${options.map(([a, b]) => `<option value="${esc(a)}" ${a === now ? 'selected' : ''}>${esc(b)}</option>`).join('')}</select></label>`;
  const draw = () => { const seen = [], fam = d.audience !== 'staff', stf = d.audience !== 'families', words = x => x.map(y => ({ id: y, name: y })), roles = Object.entries(ROLES).filter(([k]) => !fam || k !== 'supervisor');
    main().innerHTML = head(v ? `Change ${v.title}` : 'New form', `From ${esc(o.units.find(u => u.id === unit)?.name || '')}. It goes out only after a second person approves it.`, back) + `<form id="build">` +
      card('About the form', `<div class="grid2"><label class="full">Title<input name="title" value="${esc(d.title)}" maxlength="160" required></label><label class="full">What people should know first<textarea name="intro" rows="3" maxlength="4000">${esc(d.intro)}</textarea></label>
        <label class="full">A sentence to say yes or no to, if you need permission<input name="consent" value="${esc(d.consent)}" maxlength="1000" placeholder="My student may go on this trip."><small>A yes is a record of the answer, not a signature. When you need a signature, send a PDF under <a href="#/signatures">Signatures</a>.</small></label></div>`) +
      card('Who answers', `<div class="grid2">${sel('audience', 'Who', [['staff', 'Staff'], ...(o.families_on ? [['families', 'Families, for one of their children'], ['both', 'Staff and families']] : [])], d.audience)}${sel('many', 'How often', [['no', 'One answer each'], ['yes', 'As many as they need']], d.many ? 'yes' : 'no')}
        <label>First day (empty means right away)<input type="date" name="opens" value="${esc(d.opens_on)}"></label><label>Last day (empty means none)<input type="date" name="closes" value="${esc(d.closes_on)}"></label>
        ${stf ? sel('staff', 'Which staff', [['all', 'Everyone on staff'], ['some', 'Departments, campuses or jobs I choose']], d.staff_to.everyone ? 'all' : 'some', 'class="full"') + (d.staff_to.everyone ? '' : pick('su', 'Departments and campuses', o.units, d.staff_to.units) + pick('sj', 'Jobs (none ticked means every job there)', words(o.jobs), d.staff_to.jobs)) : ''}
        ${fam ? pick('fc', 'Families at', o.campuses, d.family_to.campuses) + (o.own_classes_only ? '' : pick('fg', 'Grades (none ticked means every grade)', words(o.grades), d.family_to.grades)) + pick('fk', o.own_classes_only ? 'Which of your classes' : 'Only these classes', o.classes, d.family_to.classes) : ''}
        ${o.families_on ? '' : '<p class="full small muted">Forms to families are turned off. The Director of Student Services turns them on in Settings.</p>'}</div>`) +
      card('After someone answers', `<div class="grid2">${sel('r1', 'Who approves the answer first', [['', 'Nobody has to'], ...roles], d.route[0] || '')}${sel('r2', 'and then', [['', 'Nobody else'], ...roles], d.route[1] || '')}</div><p class="small muted">Nobody approves their own answer. It goes to the next person up instead.</p>`) +
      d.sections.map((s, i) => card(`Section ${i + 1}`, `<div class="grid2"><label class="full">Section title<input name="s${i}t" value="${esc(s.title || '')}" maxlength="160"></label></div>${s.questions.map((q, j) => { const p = `s${i}q${j}`, num = seen.length + 1, when_ = seen.filter(x => x.kind === 'yesno' || x.kind === 'choice').flatMap(x => (x.kind === 'yesno' ? ['Yes', 'No'] : list(x.choices)).map(c => [`${x.id}=${c}`, `"${x.label || 'the question above'}" is ${c}`])); seen.push(q);
          return `<fieldset class="grid2"><legend>Question ${num}</legend><label class="full">The question<input name="${p}l" value="${esc(q.label)}" maxlength="300"></label>${sel(p + 'k', 'Kind of answer', Object.entries(KINDS).filter(([k]) => k !== 'file' || !fam), q.kind)}<label class="check"><input type="checkbox" name="${p}r" ${q.required ? 'checked' : ''}> They must answer it</label>
            ${q.kind === 'choice' ? `<label class="full">The choices, one on each line<textarea name="${p}c" rows="3">${esc(list(q.choices).join('\n'))}</textarea></label>` : ''}<label class="full">Help under the question<input name="${p}h" value="${esc(q.help || '')}" maxlength="600"></label>
            ${when_.length ? sel(p + 'w', 'Show it', [['', 'Always'], ...when_.map(([a, b]) => [a, `Only when ${b}`])], q.show_if?.q ? `${q.show_if.q}=${q.show_if.is}` : '', 'class="full"') : ''}
            <div class="full formactions">${j ? `<button type="button" class="ghost sm" data-up="${i},${j}" aria-label="Move question ${num} up">Move up</button>` : ''}<button type="button" class="ghost sm" data-drop="${i},${j}" aria-label="Take out question ${num}">Take out</button></div></fieldset>`; }).join('')}
        <p><button type="button" class="ghost" data-add="${i}">Add a question</button></p>`)).join('') +
      `<p><button type="button" class="ghost" id="addsec">Add a section</button></p><p class="small muted">A form never collects a Social Security number, a bank account, a card or a password. Questions about health, immigration and other private facts are marked for the person who approves the form.</p><div class="formactions"><button class="primary">Save the draft</button></div></form>`;
    const redo = fn => (e, b) => { read(); fn(b); draw(); };
    bind('[name=audience], [name=staff], select[name$=k]', 'change', redo(() => {}));
    bind('[data-add]', 'click', redo(b => d.sections[+b.dataset.add].questions.push({ id: `q${++n}`, kind: 'short', label: '', required: false })));
    bind('#addsec', 'click', redo(() => d.sections.push({ title: '', questions: [{ id: `q${++n}`, kind: 'short', label: '', required: false }] })));
    bind('[data-drop]', 'click', redo(b => { const [i, j] = b.dataset.drop.split(',').map(Number), [gone] = d.sections[i].questions.splice(j, 1); if (!d.sections[i].questions.length) d.sections.splice(i, 1); for (const q of allQuestions(d.sections)) if (q.show_if?.q === gone.id) delete q.show_if; }));
    bind('[data-up]', 'click', redo(b => { const [i, j] = b.dataset.up.split(',').map(Number), qs = d.sections[i].questions; [qs[j - 1], qs[j]] = [qs[j], qs[j - 1]]; }));
    bind('#build', 'submit', async () => { read(); try { const r = await rpc('save_form', { p_version: v?.version || null, p: { ...d, unit } }); toast(list(r.flags).length ? `Saved. ${r.flags.length} marked as private for the approver.` : 'Saved. Read it, then send it for approval.', 'ok'); go(`v=${r.version}`); } catch (e) { toast(e.message, 'bad'); } });
  };
  draw();
}
