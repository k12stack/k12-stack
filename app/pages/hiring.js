// Hiring, in the Human Resource Stack: job descriptions, postings that fill budgeted vacancies (position control),
// applicants from the K12 Stack job board, screening, the hiring manager's review, interviews with one guide for every
// candidate, references, the offer and the hire. Every write is a server function (supabase/migrations/0023_hr_hiring.sql).
// Letters and emails come from the district's templates and brand, which the Communications Stack will own once it ships.
import '../hiring-style.js';
import { sigStrip } from '../sigsend.js';
import { sb, main, esc, money, day, when, sel, rpc, act, bind, pill, table, kpis, head, card, tabs, records, formDialog, openDialog, closeDialog, toast, problem, whyNot } from '../ui.js';
import { partFailed, unlessRefused } from '../parts.js';
import { todayIso, districtIso } from '../today.js';

const strip = s => String(s ?? '').replace(' (demo)', '').replace(' (synthetic)', '');
const list = v => Array.isArray(v) ? v : [];
const BOARD = 'https://www.k12stack.org/jobs';
const CATEGORIES = ['Teaching', 'Special education', 'Campus leadership', 'Central office', 'Professional support', 'Paraprofessional', 'Auxiliary', 'Transportation', 'Substitute', 'Athletics and coaching', 'Other'];
const TYPES = ['Full time', 'Part time', 'Substitute', 'Seasonal', 'Stipend'];
const ATTACH = ['Resume', 'Letter of intent', 'Certificate', 'Transcript', 'Other'];
// What the staff record can hold (hr_employees): the same lists as Hire into a position in hr.js
const HIRE_AS = ['Full time', 'Part time', 'Substitute', 'Temporary'], PAY_TYPES = ['Salaried', 'Hourly'];
const SUB_KINDS = ['Teacher', 'Special education teacher', 'Instructional aide', 'Custodian', 'Cafeteria', 'Office', 'Nurse', 'Bus driver'];
// An offer says what its pay is for (0782). One made before that was always for a year.
const offerPay = o => o?.pay || (o?.salary != null ? `${money(o.salary)} a year` : '');
const dayStart = () => new Date(districtIso(`${todayIso()}T00:00`));
const STAGES = ['Submitted', 'HR screening', 'Manager review', 'Interview', 'References', 'Recommended', 'Offer', 'Hired', 'Not selected', 'Withdrawn'];
const STATUS_TONE = s => /Open|Hired|Approved|Received|Completed|Recommended|Accepted/.test(s) ? 'ok' : /Pending|Draft|Submitted|screening|review|Requested|Offer|Interview|Scheduled/i.test(s) ? 'warn'
  : /Cancelled|Not selected|Declined|Withdrawn|No show|Retired/.test(s) ? 'bad' : '';
const st = s => pill(s || '', STATUS_TONE(s || ''));
let tab = 'Postings', SLUG = 'demo';
const setSlug = me => { SLUG = me?.org?.kind === 'district' && me.org.slug ? me.org.slug : 'demo'; };
const AFFIDAVIT = ['Previously or currently employed by, or a service provider for, a public or private school', 'Consents to the release of employment records',
  'Ever terminated, non-renewed or discharged by a school', 'Ever resigned in lieu of termination', 'Ever investigated, charged, adjudicated or convicted for misconduct involving a student or minor',
  'Ever investigated by a licensing authority or had a license sanctioned for that conduct', 'Currently the subject of an inquiry or investigation for alleged misconduct',
  'Ever listed on the TEA Do Not Hire Registry'];

async function people() {
  const rows = await sel('people', 'id,full_name,title');
  const by = Object.fromEntries(rows.map(p => [p.id, p]));
  by.$name = id => strip(by[id]?.full_name || '');
  by.$opts = () => rows.slice().sort((a, b) => a.full_name.localeCompare(b.full_name)).map(p => ({ value: p.id, label: `${strip(p.full_name)}${p.title ? ' · ' + p.title : ''}` }));
  return by;
}
async function brandAndTemplates() {
  try { await rpc('ensure_hiring_defaults'); } catch { /* employees can't add defaults; reading is enough */ }
  const [b] = await sel('brand_kits', '*');
  const t = await sel('doc_templates', '*', q => q.order('name'));
  return { brand: b || {}, templates: t };
}

// ---------- templates: merge fields, the district letterhead, print and email ----------
const fill = (text, ctx) => String(text || '').replace(/\{\{\s*([a-z_.]+)\s*\}\}/gi, (m, k) => { const v = k.split('.').reduce((o, p) => o?.[p], ctx); return v == null || v === '' ? m : String(v); });
const nl = s => esc(s).replace(/\n/g, '<br>');
function letterhead(brand, title, bodyText) {
  const c = brand.primary_color || '#1F4E79', a = brand.accent_color || '#C8102E';
  return `<article class="letter" style="--lc:${esc(c)};--la:${esc(a)}"><header>${brand.logo ? `<img src="${esc(brand.logo)}" alt="">` : ''}<div><b>${esc(brand.display_name || '')}</b>
    <small>${esc([brand.address, brand.phone, brand.website].filter(Boolean).join(' · '))}</small></div></header>
    ${title ? `<h3>${esc(title)}</h3>` : ''}<div class="letterbody">${nl(bodyText)}</div></article>`;
}
function printLetter(html) {
  const w = window.open('', '_blank', 'noopener=no');
  if (!w) return toast('Allow pop-ups to print.', 'bad');
  w.document.write(`<!doctype html><title>Letter</title><style>body{font:15px/1.6 Georgia,serif;margin:48px;color:#111}.letter header{display:flex;gap:16px;align-items:center;border-bottom:4px solid var(--lc);padding-bottom:12px;margin-bottom:28px}
    .letter header img{max-height:64px}.letter header b{display:block;font:700 20px system-ui;color:var(--lc)}.letter header small{color:#555;font:13px system-ui}.letter h3{font:600 17px system-ui}</style>${html}`);
  w.document.close(); w.focus(); setTimeout(() => w.print(), 300);
}
function contextFor(app, job, brand, P, extra = {}) {
  const s = app?.snapshot || {};
  const name = strip(s.full_name || '');
  return {
    candidate: { name, first_name: name.split(' ')[0] || name, email: s.email || '' },
    job: { title: job?.title || '', no: job?.job_no || '', type: job?.employment_type || '', summary: job?.summary || '',
      pay: job?.salary_min ? `${money(job.salary_min)}${job.salary_max ? ' to ' + money(job.salary_max) : ''}` : (job?.salary_note || job?.pay_grade || ''), link: `${BOARD}/${SLUG}/${job?.job_no || ''}` },
    district: { name: brand.display_name || '' }, campus: extra.campus || '', application: { date: day(app?.submitted_at), no: app?.app_no || '' },
    manager: { name: P ? P.$name(job?.hiring_manager) : '' }, today: day(new Date().toISOString()),
    signature: [brand.signer_name, brand.signer_title, brand.display_name, brand.email_signature].filter(Boolean).join('\n'),
    offer: app?.offer ? { pay: offerPay(app.offer), salary: (app.offer.per || 'year') === 'year' ? money(app.offer.salary) : offerPay(app.offer), start: day(app.offer.start), respond_by: day(app.offer.respond_by) } : {}, ...extra,
  };
}
function composeDialog(templates, brand, ctx, onSend, preset) {
  const usable = templates.filter(t => t.active);
  const pick = usable.find(t => t.key === preset) || usable[0];
  if (!pick) return toast('No templates yet. Add them under Brand and templates.', 'bad');
  openDialog('Send from a template', `<label>Template<select id="tpl">${usable.map(t => `<option value="${esc(t.key)}" ${t.key === pick.key ? 'selected' : ''}>${esc(t.name)} (${esc(t.kind)})</option>`).join('')}</select></label>
    <label>Subject<input id="subj"></label><label>Message<textarea id="body" rows="12"></textarea></label>
    <p class="small muted">Merge fields are filled in from the application. Anything still in {{braces}} needs your attention. The candidate sees what you send under My applications.</p>
    <div id="prev"></div><div class="formactions"><button class="ghost" id="print">Print on letterhead</button><button class="ghost" id="mail">Open in email</button><button class="primary" id="send">Record as sent</button></div>`, d => {
    const load = () => { const t = usable.find(x => x.key === d.querySelector('#tpl').value); d.querySelector('#subj').value = fill(t.subject, ctx); d.querySelector('#body').value = fill(t.body, ctx); draw(); };
    const draw = () => { d.querySelector('#prev').innerHTML = letterhead(brand, d.querySelector('#subj').value, d.querySelector('#body').value); };
    d.querySelector('#tpl').addEventListener('change', load); d.querySelector('#body').addEventListener('input', draw); d.querySelector('#subj').addEventListener('input', draw);
    d.querySelector('#print').addEventListener('click', () => printLetter(letterhead(brand, d.querySelector('#subj').value, d.querySelector('#body').value)));
    d.querySelector('#mail').addEventListener('click', () => { location.href = `mailto:${encodeURIComponent(ctx.to || ctx.candidate?.email || '')}?subject=${encodeURIComponent(d.querySelector('#subj').value)}&body=${encodeURIComponent(d.querySelector('#body').value)}`; });
    d.querySelector('#send').addEventListener('click', () => onSend(d.querySelector('#tpl').value, d.querySelector('#subj').value, d.querySelector('#body').value));
    load();
  });
}

// ---------- one application: everything the reader may see, and what they may do next ----------
async function fileLink(path) {
  if (String(path).startsWith('demo/')) return toast('Demo applicants have sample file names only. Real uploads open here.', '');
  const { data, error } = await sb.storage.from('candidate-files').createSignedUrl(path, 300);
  if (error) return toast("We couldn't open that file. Try again in a moment.", 'bad');
  window.open(data.signedUrl, '_blank', 'noopener');
}
async function applicationDialog(id, ctxIn = {}) {
  const [[a]] = await Promise.all([sel('applications', '*', q => q.eq('id', id))]);
  if (!a) return toast(whyNot('That application isn’t yours to see.'), 'bad');
  const [[job], events, refs, ivs, aff, P, R, kit] = await Promise.all([sel('job_postings', '*', q => q.eq('id', a.posting)),
    sel('application_events', '*', q => q.eq('application', id).order('entered_at', { ascending: false })), sel('application_references', '*', q => q.eq('application', id)),
    sel('interviews', '*', q => q.eq('application', id).order('starts_at')), sel('application_affidavits', '*', q => q.eq('application', id)), people(), records(['location']), brandAndTemplates()]);
  const scores = ivs.length ? await sel('interview_scores', '*', q => q.in('interview', ivs.map(i => i.id))) : [];
  const me = ctxIn.me?.person?.id;
  const s = a.snapshot || {};
  const campus = strip(R.$name(job?.campus));
  const ctx = contextFor(a, job, kit.brand, P, { campus });
  const open = !['Hired', 'Not selected', 'Withdrawn'].includes(a.status);
  const hr = !!ctxIn.hr;
  const exp = list(s.experience), edu = list(s.education);
  const qs = list(job?.questions);
  const f = aff[0];
  const facts = [['Status', st(a.status)], ['Job', `${esc(job?.job_no || '')} ${esc(job?.title || '')}`], ['Campus', esc(campus)], ['Submitted', esc(day(a.submitted_at))],
    a.internal && ['Applicant', pill('Current employee', 'ok')], a.knockout && ['Screening', pill('A screening answer missed the posted requirement', 'bad')],
    ['Minimum qualifications', a.meets_minimum == null ? '<span class="muted">Not checked yet</span>' : a.meets_minimum ? pill('Meets', 'ok') : pill('Does not meet', 'bad')],
    a.rating && ['Rating', esc(`${a.rating} of 5`)], a.offer && ['Offer', esc(`${offerPay(a.offer)} · starts ${day(a.offer.start)}${a.offer.response ? ' · ' + a.offer.response : ` · answer by ${day(a.offer.respond_by)}`}`)]].filter(Boolean);
  const ivHtml = ivs.map(i => { const sc = scores.filter(x => x.interview === i.id); const avg = sc.length ? (sc.reduce((t, x) => t + +x.total, 0) / sc.length).toFixed(1) : null;
    return `<li><b>${esc(when(i.starts_at))}</b> · ${esc(i.mode)}${i.location ? ' · ' + esc(i.location) : ''} ${st(i.status)}<br><span class="small">Panel: ${esc(i.panel.map(P.$name).join(', '))}</span>
      ${sc.length ? `<div class="small">Average ${avg} of 5 · ${sc.map(x => `${esc(P.$name(x.panelist))}: ${esc(x.recommendation)}${x.comments ? ` (“${esc(x.comments)}”)` : ''}`).join(' · ')}</div>` : ''}
      <div class="row">${i.panel.includes(me) ? `<button class="ghost sm" data-score="${i.id}">${sc.some(x => x.panelist === me) ? 'Change my scores' : 'Score this interview'}</button>` : ''}
      ${i.status === 'Scheduled' ? `<button class="ghost sm" data-ivst="${i.id}" data-to="Completed">Mark completed</button><button class="ghost sm" data-ivst="${i.id}" data-to="No show">No show</button><button class="ghost sm" data-ivst="${i.id}" data-to="Cancelled">Cancel</button>` : ''}</div></li>`; }).join('');
  const refHtml = refs.map(r => `<li><b>${esc(r.name)}</b>${r.title || r.organization ? ` · ${esc([r.title, r.organization].filter(Boolean).join(', '))}` : ''}${r.supervisor ? ' ' + pill('Supervisor', '') : ''} ${st(r.status)}
    <div class="small muted">${esc([r.relationship, r.email, r.phone].filter(Boolean).join(' · '))}</div>
    ${r.status === 'Received' ? `<div class="small">${r.rating ? `Rated ${r.rating} of 5. ` : ''}${r.responses ? Object.entries(r.responses).filter(([k]) => !['by_phone', 'rating'].includes(k)).map(([k, v]) => `<b>${esc(k)}</b>: ${esc(v)}`).join(' · ') : ''}${r.notes ? ' ' + esc(r.notes) : ''}</div>` : ''}
    ${open && r.status !== 'Received' ? `<div class="row"><button class="ghost sm" data-refreq="${r.id}">${r.status === 'Requested' ? 'Copy the link again' : 'Request by link'}</button><button class="ghost sm" data-refrec="${r.id}">Record a phone check</button></div>` : ''}</li>`).join('');
  const recv = refs.filter(r => r.status === 'Received').length;
  openDialog(`${a.app_no} · ${strip(s.full_name)}`, `<dl class="facts">${facts.map(([k, v]) => `<dt>${esc(k)}</dt><dd>${v}</dd>`).join('')}</dl>
    ${open ? `<div class="row actionsrow">
      ${hr ? `<button class="ghost" id="screen">Screen</button>` : `<button class="ghost" id="rate">Rate</button>`}
      <select id="moveto" aria-label="Move this applicant to"><option value="">Move to…</option>${(hr ? ['HR screening', 'Manager review', 'Interview', 'References', 'Recommended'] : ['Interview', 'References', 'Recommended']).filter(x => x !== a.status).map(x => `<option>${x}</option>`).join('')}</select>
      <button class="ghost" id="ivw">Schedule interview</button><button class="ghost" id="send">Send from a template</button>
      ${hr && a.status === 'Recommended' ? '<button class="primary" id="offer">Make offer</button>' : ''}
      ${hr && a.status === 'Offer' && a.offer?.response === 'Accepted' ? '<button class="primary" id="hire">Hire</button>' : ''}
      <button class="ghost danger" id="reject">Not selected</button></div>` : ''}
    ${hr && a.offer ? sigStrip({ title: `Offer letter: ${strip(s.full_name)}, ${job?.title || ''}`, stack: 'people', kind: 'offer', id: a.id, ref: '#/hr/hiring',
        label: 'Send the offer letter for signature', why: 'The candidate signs the offer letter; attach the letter as a PDF.',
        recipients: s.email ? [{ name: strip(s.full_name), email: s.email, title: 'Candidate', step: 2, verify: 'Email code' }] : [] }) : ''}
    <div class="cols2">
      <section><h3>Candidate</h3><p><b>${esc(strip(s.full_name))}</b>${s.headline ? ` · ${esc(s.headline)}` : ''}<br><span class="small">${esc([s.email, s.phone, [s.city, s.state].filter(Boolean).join(', ')].filter(Boolean).join(' · '))}</span></p>
        ${s.certifications ? `<p class="small"><b>Certification:</b> ${esc(s.certifications)}</p>` : ''}${s.years_experience != null ? `<p class="small"><b>Experience:</b> ${esc(s.years_experience)} years</p>` : ''}
        ${exp.length ? `<h4>Work history</h4><ul class="plain">${exp.map(x => `<li><b>${esc(x.title || '')}</b>, ${esc(x.employer || '')} <span class="small muted">${esc(x.from || '')} to ${esc(x.to || 'now')}</span>${x.duties ? `<div class="small">${esc(x.duties)}</div>` : ''}${x.reason_left ? `<div class="small muted">Reason for leaving: ${esc(x.reason_left)}</div>` : ''}</li>`).join('')}</ul>` : ''}
        ${edu.length ? `<h4>Education</h4><ul class="plain">${edu.map(x => `<li>${esc([x.degree, x.field].filter(Boolean).join(', '))} · ${esc(x.school || '')} ${esc(x.year || '')}</li>`).join('')}</ul>` : ''}
        <h4>Files</h4>${list(a.files).length ? `<ul class="plain">${list(a.files).map(x => `<li><a href="#" data-file="${esc(x.path)}">${esc(x.name)}</a> <span class="small muted">${esc(x.kind)}</span></li>`).join('')}</ul>` : '<p class="muted small">None.</p>'}
        ${a.letter ? `<h4>Letter of intent</h4><p class="small">${nl(a.letter)}</p>` : ''}
        ${qs.length ? `<h4>Screening answers</h4><ul class="plain">${qs.map(q => `<li><span class="small muted">${esc(q.q)}</span><br>${esc(a.answers?.[q.id] ?? '')}</li>`).join('')}</ul>` : ''}
        ${f ? `<h4>Pre-employment affidavit <span class="small muted">(HR only, TEC 22A.055)</span></h4>${f.any_yes ? pill('A yes answer needs review', 'bad') : pill('No disclosures', 'ok')} ${f.reviewed_at ? pill('Reviewed ' + day(f.reviewed_at), 'ok') : ''}
          <ul class="plain small">${AFFIDAVIT.map((t, i) => `<li>${esc(t)}: <b>${f.answers?.['q' + (i + 1)] ? 'Yes' : 'No'}</b></li>`).join('')}</ul>${f.facts ? `<p class="small"><b>Facts given:</b> ${esc(f.facts)}</p>` : ''}
          <p class="small muted">Signed “${esc(f.signed_name)}” ${esc(day(f.signed_at))}. Check the Do Not Hire Registry and SBEC before an offer.</p>${!f.reviewed_at ? '<button class="ghost sm" id="affrev">Record HR review</button>' : ''}` : ''}
      </section>
      <section><h3>Interviews</h3>${ivs.length ? `<ul class="plain">${ivHtml}</ul>` : '<p class="muted small">None scheduled.</p>'}
        <h3>References <span class="small muted">${recv} of ${refs.length} received</span></h3>${refs.length ? `<ul class="plain">${refHtml}</ul>` : '<p class="muted small">None listed.</p>'}${open ? '<button class="ghost sm" id="addref">Add a reference</button>' : ''}
        <h3>Emails</h3><div id="emails"><p class="muted small">Loading…</p></div>
        <h3>Record</h3><ol class="explain">${events.map(e => `<li><b>${esc(e.kind)}</b> · ${esc(day(e.entered_at))}${e.entered_by ? ' · ' + esc(P.$name(e.entered_by)) : ''}${e.visible_to_candidate ? ' · <span class="small muted">candidate sees this</span>' : ''}<br>${nl(e.body)}</li>`).join('')}</ol>
        <button class="ghost sm" id="note">Add a note</button></section></div>`, d => {
    const q = s2 => d.querySelector(s2);
    const emails = () => { rpc('application_emails', { p_id: id }).then(r => { const el = q('#emails'); if (!el) return; const em = list(r.emails);
      el.innerHTML = em.length ? `<ul class="plain emails">${em.map(m => `<li>${pill(m.status, m.status === 'Sent' ? 'ok' : m.status === 'Failed' ? 'bad' : m.status === 'Skipped' ? '' : 'warn')} ${esc(m.subject)}<br><span class="small muted">To ${esc(m.name ? m.name + ', ' : '')}${esc(m.to)} · ${esc(when(m.sent || m.created))}${m.error ? ' · ' + esc(m.error) : ''}</span></li>`).join('')}</ul>`
        : '<p class="muted small">None yet. Candidates get an email for each update they can see; references get theirs when you request them.</p>'; }).catch(e => partFailed(q('#emails'), e, emails)); };
    emails();
    bind('[data-file]', 'click', (e, el) => fileLink(el.dataset.file), d);
    q('#note')?.addEventListener('click', () => formDialog('Add a note', [{ name: 'b', label: 'Note (the candidate doesn’t see notes)', type: 'textarea', required: true, full: true }], 'Add',
      v => act('add_application_note', { p_id: id, p_body: v.b }, 'Added')));
    q('#screen')?.addEventListener('click', () => formDialog('Screen the application', [
      { name: 'm', label: 'Meets the posted minimum qualifications and certification', type: 'select', options: [{ value: '', label: 'Not decided' }, { value: 'true', label: 'Yes' }, { value: 'false', label: 'No' }], value: a.meets_minimum == null ? '' : String(a.meets_minimum) },
      { name: 'r', label: 'Rating', type: 'select', blank: 'No rating', options: ['5', '4', '3', '2', '1'], value: a.rating ? String(a.rating) : '' }, { name: 'n', label: 'Note', type: 'textarea', full: true }],
      'Save', v => act('screen_application', { p_id: id, p_meets: v.m === '' ? null : v.m === 'true', p_rating: v.r ? +v.r : null, p_note: v.n || null }, 'Saved'),
      'Then move qualified applicants to Manager review. A yes on the affidavit is reviewed by HR first.'));
    q('#rate')?.addEventListener('click', () => formDialog('Rate the application', [{ name: 'r', label: 'Rating', type: 'select', options: ['5', '4', '3', '2', '1'], value: a.rating ? String(a.rating) : '3' },
      { name: 'n', label: 'Note', type: 'textarea', full: true }], 'Save', v => act('screen_application', { p_id: id, p_meets: null, p_rating: +v.r, p_note: v.n || null }, 'Saved')));
    q('#moveto')?.addEventListener('change', e => { const to = e.target.value; if (to) act('move_application', { p_id: id, p_status: to, p_note: null }, `Moved to ${to}`); });
    q('#reject')?.addEventListener('click', () => formDialog('Not selected', [{ name: 'n', label: 'Why (for the record; the candidate doesn’t see this)', type: 'textarea', required: true, full: true }], 'Close the application',
      v => act('move_application', { p_id: id, p_status: 'Not selected', p_note: v.n }, 'Closed. Send the “Not selected” template so the candidate isn’t left waiting.')));
    q('#ivw')?.addEventListener('click', () => formDialog('Schedule an interview', [
      { name: 's', label: 'Date and time', type: 'datetime-local', required: true }, { name: 'm', label: 'Minutes', type: 'number', value: 30, min: 5 },
      { name: 'k', label: 'Format', type: 'select', options: ['In person', 'Video', 'Phone'] }, { name: 'l', label: 'Where (in person)', value: campus ? `${campus}, main office` : '' },
      { name: 'v', label: 'Video link (https://...)', full: true }, { name: 'p1', label: 'Interviewer', type: 'select', options: P.$opts(), value: job?.hiring_manager || me, full: true },
      { name: 'p2', label: 'Second interviewer', type: 'select', blank: 'None', options: P.$opts(), full: true }, { name: 'p3', label: 'Third interviewer', type: 'select', blank: 'None', options: P.$opts(), full: true }],
      'Schedule', v => act('schedule_interview', { p_application: id, p_starts: districtIso(v.s), p_minutes: +v.m || 30, p_mode: v.k, p_location: v.l || null, p_link: v.v || null,
        p_panel: [v.p1, v.p2, v.p3].filter(Boolean) }, 'Scheduled. Each interviewer has a task, and the candidate sees the time under My applications.'),
      `Every candidate for this job is asked the same ${list(job?.interview_guide).length || ''} questions from the posting's interview guide.`));
    bind('[data-ivst]', 'click', (e, b) => act('update_interview', { p_id: b.dataset.ivst, p_status: b.dataset.to }, 'Updated'), d);
    bind('[data-score]', 'click', (e, b) => { const iv = ivs.find(i => i.id === b.dataset.score); const mine = scores.find(x => x.interview === iv.id && x.panelist === me);
      const guide = list(iv.questions).length ? list(iv.questions) : [{ q: 'Overall' }];
      formDialog('Score the interview', [...guide.map((g, i) => ({ name: 'q' + i, label: g.q, type: 'select', options: ['5', '4', '3', '2', '1'], value: String(mine?.scores?.[i] ?? 3), full: true })),
        { name: 'r', label: 'Recommendation', type: 'select', options: ['Strongly recommend', 'Recommend', 'Do not recommend'], value: mine?.recommendation || 'Recommend' },
        { name: 'c', label: 'Comments', type: 'textarea', full: true, value: mine?.comments || '' }], 'Submit scores',
        v => act('score_interview', { p_interview: iv.id, p_scores: Object.fromEntries(guide.map((g, i) => [String(i), +v['q' + i]])), p_recommendation: v.r, p_comments: v.c || null },
          r => `Scores saved. Your average: ${r.average}.`), '5 is outstanding, 1 is poor. Score on what you heard, not on the résumé.'); }, d);
    bind('[data-refreq]', 'click', async (e, b) => { try { const r = await rpc('request_reference', { p_id: b.dataset.refreq }); const ref = refs.find(x => x.id === b.dataset.refreq);
      const link = `${location.origin}/#/reference/${r.token}`;
      try { await navigator.clipboard.writeText(link); } catch { /* not allowed */ }
      const how = !ref.email ? `No email on file for ${ref.name}. The link is copied; send it another way or call them.`
        : r.email_status === 'Skipped' ? `Reference requested. ${r.email_error || 'This email wasn’t sent.'} The link is copied.`
        : `Reference requested. We emailed ${ref.name} at ${ref.email}; the link is also copied. It works once, without an account.`;
      toast(how, ref.email && r.email_status !== 'Skipped' ? 'ok' : ''); applicationDialog(id, ctxIn);
    } catch (err) { toast(err.message, 'bad'); } }, d);
    bind('[data-refrec]', 'click', (e, b) => formDialog('Record a phone reference', [{ name: 's', label: 'Result', type: 'select', options: ['Received', 'Declined', 'Unable to reach'] },
      { name: 'r', label: 'Rating', type: 'select', blank: 'No rating', options: ['5', '4', '3', '2', '1'] },
      { name: 'm', label: 'Asked: was the candidate ever investigated for or found to have engaged in misconduct involving a student or minor?', type: 'select', options: ['No', 'Yes', 'I don\'t know'], full: true },
      { name: 'n', label: 'What they said', type: 'textarea', full: true }], 'Save', v => act('record_reference', { p_id: b.dataset.refrec, p_status: v.s, p_rating: v.r ? +v.r : null, p_notes: v.n || null, p_misconduct: v.m }, 'Recorded')), d);
    q('#addref')?.addEventListener('click', () => formDialog('Add a reference', [{ name: 'n', label: 'Name', required: true }, { name: 't', label: 'Title' }, { name: 'o', label: 'Organization' },
      { name: 'r', label: 'Relationship' }, { name: 'e', label: 'Email', type: 'email' }, { name: 'p', label: 'Phone' }, { name: 's', label: 'Supervisor', type: 'select', options: [{ value: '', label: 'No' }, { value: 'true', label: 'Yes' }] }],
      'Add', v => act('add_reference', { p_application: id, p: { name: v.n, title: v.t, organization: v.o, relationship: v.r, email: v.e, phone: v.p, supervisor: v.s === 'true' } }, 'Added')));
    q('#affrev')?.addEventListener('click', () => formDialog('Record the affidavit review', [{ name: 'n', label: 'What you checked and decided (Do Not Hire Registry, SBEC, the facts given)', type: 'textarea', required: true, full: true }],
      'Record review', v => act('review_affidavit', { p_id: id, p_note: v.n }, 'Reviewed')));
    q('#send')?.addEventListener('click', () => composeDialog(kit.templates, kit.brand, ctx, (key, subj, body) => act('log_communication', { p_id: id, p_template: key, p_subject: subj, p_body: body, p_to_candidate: true }, r => r.email_status === 'Skipped' ? `Recorded. The candidate sees it under My applications. ${r.email_error || ''}` : 'Sent. The candidate gets it by email and under My applications.'),
      a.status === 'Interview' ? 'interview_invite' : a.status === 'Not selected' ? 'not_selected' : a.status === 'Offer' ? 'offer_letter' : 'application_received'));
    q('#offer')?.addEventListener('click', () => formDialog('Make an offer', [{ name: 'u', label: 'Pay is for', type: 'select', options: [{ value: 'year', label: 'A year' }, { value: 'hour', label: 'An hour' }, { value: 'day', label: 'A day' }],
        value: job?.category === 'Substitute' ? 'day' : job?.salary_min && +job.salary_min < 500 ? 'hour' : 'year' },
      { name: 's', label: 'Amount', type: 'number', step: '0.01', min: 0, required: true, value: job?.salary_min || '' },
      { name: 'b', label: 'Start date', type: 'date', required: true, value: job?.start_date || '' }, { name: 'r', label: 'Answer by', type: 'date', required: true }, { name: 'n', label: 'Note to the candidate. Outside the posted pay: why, for the person who approves it', type: 'textarea', full: true }],
      'Make offer', v => act('make_offer', { p_id: id, p_salary: +v.s, p_start: v.b, p_respond_by: v.r, p_note: v.n || null, p_per: v.u }, r => r.waiting ? r.note : 'Offer made. Send the offer letter from a template; the candidate accepts under My applications.'),
      'Offers need a recommended finalist with references checked and the affidavit reviewed by HR.'));
    const poolSub = !job?.position && (job?.category === 'Substitute' || job?.employment_type === 'Substitute');
    q('#hire')?.addEventListener('click', () => formDialog('Hire', [{ name: 's', label: 'Start date', type: 'date', required: true, value: a.offer?.start || '' },
      ...(job?.position ? [] : [{ name: 'p', label: 'Position code (this was a pool posting)', help: 'Leave it empty for a substitute.' }]),
      { name: 't', label: 'Employment', type: 'select', options: HIRE_AS, value: poolSub ? 'Substitute' : HIRE_AS.includes(job?.employment_type) ? job.employment_type : job?.employment_type === 'Seasonal' ? 'Temporary' : 'Full time' },
      { name: 'y', label: 'Pay type', type: 'select', options: PAY_TYPES, value: (a.offer?.per || 'year') === 'year' ? 'Salaried' : 'Hourly', help: 'Someone paid by the day is kept as Hourly.' },
      { name: 'f', label: 'FLSA', type: 'select', options: ['Exempt', 'Nonexempt'], value: (a.offer?.per || 'year') === 'year' ? 'Exempt' : 'Nonexempt' },
      ...(job?.position ? [] : [{ name: 'k', label: 'A substitute can take (separate with commas)', full: true, value: 'Teacher', help: SUB_KINDS.join(', ') },
        { name: 'c', label: 'A substitute with a Texas teaching certificate', type: 'select', options: [{ value: '', label: 'No' }, { value: 'yes', label: 'Yes' }] }])],
      'Hire', v => act('hire_applicant', { p_id: id, p_starts: v.s, p_position_code: v.p || null, p_employment_type: v.t, p_pay_type: v.y, p_flsa: v.f,
        p_sub_kinds: v.k ? v.k.split(',').map(x => x.trim()).filter(Boolean) : null, p_sub_certified: v.c === 'yes' },
        r => r.pool ? `Hired as ${r.employee_id}, and in the substitute pool.` : `Hired as ${r.employee_id}. Onboarding has started.`),
      `The employee number comes from the district’s sequence. Two checks must be on file before the start date: a cleared fingerprint check (TEC 22.0833) and a Do Not Hire Registry check (TEC 22A.151). If one is missing, the record is created; record both in Clearances, then hire again.${job?.position ? '' : ' A substitute needs no position and goes into the substitute pool. Anyone else takes a vacant position.'}`));
  });
}

// ---------- a posting: details, applicants, and the next step ----------
const POOL = 'Pool (no single position)';
function postingForm(job, ctx) {
  const { P, R, pos, jds } = ctx;
  const vac = pos.filter(p => p.status === 'Vacant' || p.id === job?.position);
  const qs = list(job?.questions).map(q => `${q.q}${q.options ? ' | ' + q.options.join(' / ') : ''}${q.knockout ? ' | must not be: ' + q.knockout : ''}`).join('\n');
  const guide = list(job?.interview_guide).map(g => g.q).join('\n');
  formDialog(job ? `Edit ${job.job_no}` : 'New posting', [
    { name: 'pos', label: 'Vacant position', type: 'select', full: true, value: pos.find(p => p.id === job?.position)?.code || '', blank: POOL,
      options: vac.map(p => ({ value: p.code, label: `${p.code} ${p.title}${p.campus ? ' · ' + strip(R.$name(p.campus)) : ''}` })) },
    { name: 'jd', label: 'Job description', type: 'select', blank: 'Use the position’s', options: jds.map(j => ({ value: j.id, label: `${j.code} ${j.title}${j.status !== 'Approved' ? ' (draft)' : ''}` })), value: job?.job_description || '', full: true },
    { name: 'title', label: 'Title (blank: the position’s)', value: job?.title || '', full: true },
    { name: 'cat', label: 'Category', type: 'select', options: CATEGORIES, value: job?.category || 'Teaching' }, { name: 'type', label: 'Employment', type: 'select', options: TYPES, value: job?.employment_type || 'Full time' },
    { name: 'vis', label: 'Who can apply', type: 'select', options: [{ value: 'Both', label: 'Employees and the public' }, { value: 'External', label: 'The public' }, { value: 'Internal', label: 'Current employees only' }], value: job?.visibility || 'Both' },
    { name: 'list', label: 'Where it is listed', type: 'select', options: [{ value: 'Global', label: 'K12 Stack job board and our district page' }, { value: 'Local', label: 'Our district page only' }], value: job?.listing || 'Global' },
    { name: 'mgr', label: 'Hiring manager', type: 'select', blank: 'The position’s supervisor', options: P.$opts(), value: job?.hiring_manager || '', full: true },
    { name: 'open', label: 'Opens', type: 'date', value: job?.opens_on || todayIso() }, { name: 'close', label: 'Closes (blank: until filled)', type: 'date', value: job?.closes_on || '' },
    { name: 'year', label: 'School year', value: job?.school_year || '' }, { name: 'start', label: 'Start date', type: 'date', value: job?.start_date || '' },
    { name: 'smin', label: 'Pay from (for a year, an hour or a day)', type: 'number', step: '0.01', value: job?.salary_min ?? '' }, { name: 'smax', label: 'Pay to', type: 'number', step: '0.01', value: job?.salary_max ?? '' },
    { name: 'snote', label: 'Pay note (say if it is hourly or daily, and any stipend)', value: job?.salary_note || '', full: true },
    { name: 'openings', label: 'Openings (pools only)', type: 'number', value: job?.openings || 1, min: 1 },
    { name: 'att', label: 'Files to attach (comma separated)', value: (job?.attachments || ['Resume']).join(', '), help: ATTACH.join(', ') },
    { name: 'summary', label: 'About the job (what candidates read first)', type: 'textarea', value: job?.summary || '', full: true },
    { name: 'duties', label: 'Duties', type: 'textarea', value: job?.duties || '', full: true }, { name: 'quals', label: 'Qualifications', type: 'textarea', value: job?.qualifications || '', full: true },
    { name: 'qs', label: 'Screening questions, one per line: question | choice / choice | must not be: answer', type: 'textarea', value: qs, full: true },
    { name: 'guide', label: 'Interview guide: the questions every candidate is asked, one per line', type: 'textarea', value: guide, full: true }],
    job ? 'Save' : 'Save draft', v => {
      const questions = String(v.qs || '').split('\n').map(l => l.trim()).filter(Boolean).map((l, i) => { const [q, choices, ko] = l.split('|').map(x => x.trim());
        const old = list(job?.questions)[i];
        return { id: old?.id || 'q' + (i + 1), q, type: choices ? 'choice' : 'text', required: true, ...(choices ? { options: choices.split('/').map(x => x.trim()) } : {}), ...(ko ? { knockout: ko.replace(/^must not be:\s*/i, '') } : {}) }; });
      return act('save_posting', { p_id: job?.id || null, p: { position_code: v.pos || null, pool: !v.pos, job_description: v.jd || null, title: v.title, category: v.cat, employment_type: v.type,
        visibility: v.vis, listing: v.list, hiring_manager: v.mgr || null, opens_on: v.open, closes_on: v.close || null, school_year: v.year, start_date: v.start || null,
        salary_min: v.smin, salary_max: v.smax, salary_note: v.snote, openings: v.openings, attachments: String(v.att || 'Resume').split(',').map(x => x.trim()).filter(Boolean),
        summary: v.summary, duties: v.duties, qualifications: v.quals, questions, interview_guide: String(v.guide || '').split('\n').map(l => l.trim()).filter(Boolean).map(q => ({ q })) } },
        r => `${r.job_no} saved. Submit it for approval when it’s ready.`);
    }, 'A posting fills one vacant, budgeted position (position control), so a vacancy can’t be posted twice. Substitutes and next-year hiring pools don’t need a position.');
}
async function postingDialog(id, ctx) {
  const [[j]] = await Promise.all([sel('job_postings', '*', q => q.eq('id', id))]);
  const apps = await sel('applications', 'id,app_no,status,rating,meets_minimum,internal,knockout,snapshot,submitted_at', q => q.eq('posting', id).order('submitted_at', { ascending: false }));
  const { P, R, kit } = ctx;
  const link = `${BOARD}/${SLUG}/${j.job_no}`;
  openDialog(`${j.job_no} · ${j.title}`, `<dl class="facts"><dt>Status</dt><dd>${st(j.status)}</dd><dt>Campus</dt><dd>${esc(strip(R.$name(j.campus)) || '')}</dd>
      <dt>Who can apply</dt><dd>${esc(j.visibility === 'Both' ? 'Employees and the public' : j.visibility === 'Internal' ? 'Current employees only' : 'The public')}</dd>
      <dt>Listed</dt><dd>${esc(j.visibility === 'Internal' ? 'Inside the district (My HR › Jobs)' : j.listing === 'Global' ? 'K12 Stack job board and the district page' : 'District page only')}</dd>
      <dt>Hiring manager</dt><dd>${esc(P.$name(j.hiring_manager))}</dd><dt>Open</dt><dd>${esc(day(j.opens_on))} to ${esc(j.closes_on ? day(j.closes_on) : 'until filled')}</dd>
      <dt>Pay</dt><dd>${esc(j.salary_min ? `${money(j.salary_min)}${j.salary_max ? ' to ' + money(j.salary_max) : ''}` : '')} ${esc(j.salary_note || j.pay_grade || '')}</dd>
      <dt>Files</dt><dd>${esc((j.attachments || []).join(', '))}</dd><dt>Requested by</dt><dd>${esc(P.$name(j.requested_by))}${j.approved_by ? ` · approved by ${esc(P.$name(j.approved_by))}` : ''}</dd></dl>
    <div class="row actionsrow">${['Draft', 'Pending approval', 'Open'].includes(j.status) ? '<button class="ghost" id="edit">Edit</button>' : ''}
      ${j.status === 'Draft' ? '<button class="primary" id="submit">Submit for approval</button>' : ''}${j.status === 'Pending approval' ? '<button class="primary" id="approve">Approve and post</button>' : ''}
      ${j.status === 'Open' ? `<button class="ghost" id="copy">Copy job board link</button><button class="ghost" id="flyer">Print flyer</button><button class="ghost" data-close="Closed">Close</button>` : ''}
      ${j.status === 'Closed' ? '<button class="ghost" data-close="Open">Reopen</button>' : ''}${['Draft', 'Pending approval', 'Open', 'Closed'].includes(j.status) ? '<button class="ghost danger" data-close="Cancelled">Cancel</button>' : ''}</div>
    <h3>About the job</h3><p>${nl(j.summary || '')}</p>${j.duties ? `<h4>Duties</h4><p class="small">${nl(j.duties)}</p>` : ''}${j.qualifications ? `<h4>Qualifications</h4><p class="small">${nl(j.qualifications)}</p>` : ''}
    ${list(j.interview_guide).length ? `<h4>Interview guide</h4><ol class="small">${list(j.interview_guide).map(g => `<li>${esc(g.q)}</li>`).join('')}</ol>` : ''}
    <h3>Applicants (${apps.length})</h3>${table(apps, [{ h: 'Applicant', html: a => `<a href="#" data-app="${a.id}"><b>${esc(strip(a.snapshot?.full_name))}</b></a><div class="small muted">${esc(a.app_no)}</div>` },
      { h: 'Status', html: a => st(a.status) }, { h: 'Flags', html: a => [a.internal && pill('Employee', 'ok'), a.knockout && pill('Screening', 'bad'), a.meets_minimum === false && pill('Below minimum', 'bad')].filter(Boolean).join(' ') },
      { h: 'Rating', num: true, v: a => a.rating || '' }, { h: 'Applied', v: a => day(a.submitted_at) }], { empty: 'No applicants yet.' })}`, d => {
    d.querySelector('#edit')?.addEventListener('click', () => postingForm(j, ctx));
    d.querySelector('#submit')?.addEventListener('click', () => act('submit_posting', { p_id: id }, 'Sent for approval'));
    d.querySelector('#approve')?.addEventListener('click', () => act('approve_posting', { p_id: id }, r => r.note || 'Posted'));
    d.querySelector('#copy')?.addEventListener('click', async () => { try { await navigator.clipboard.writeText(link); toast('Link copied.', 'ok'); } catch { toast(link, ''); } });
    d.querySelector('#flyer')?.addEventListener('click', () => { const t = kit.templates.find(x => x.key === 'posting_flyer'); if (!t) return toast('No flyer template.', 'bad');
      const c = contextFor(null, j, kit.brand, P, { campus: strip(R.$name(j.campus)) }); printLetter(letterhead(kit.brand, '', fill(t.body, c))); });
    bind('[data-close]', 'click', (e, b) => b.dataset.close === 'Cancelled'
      ? formDialog('Cancel the posting', [{ name: 'n', label: 'Why', type: 'textarea', required: true, full: true }], 'Cancel posting', v => act('close_posting', { p_id: id, p_status: 'Cancelled', p_note: v.n }, 'Cancelled. Open applications were closed.'))
      : act('close_posting', { p_id: id, p_status: b.dataset.close, p_note: null }, b.dataset.close === 'Open' ? 'Reopened' : 'Closed'), d);
    bind('[data-app]', 'click', (e, a) => applicationDialog(a.dataset.app, ctx), d);
  });
}

function jdForm(jd, ctx) {
  formDialog(jd ? `Edit ${jd.code}` : 'New job description', [{ name: 'code', label: 'Code', value: jd?.code || '', required: true }, { name: 'title', label: 'Title', value: jd?.title || '', required: true },
    { name: 'cat', label: 'Category', type: 'select', options: CATEGORIES, value: jd?.category || 'Teaching' }, { name: 'cred', label: 'Required certificate', type: 'select', blank: 'None', options: ctx.creds.map(c => ({ value: c.id, label: c.name })), value: jd?.credential_type || '' },
    { name: 'flsa', label: 'FLSA', type: 'select', options: ['Exempt', 'Nonexempt'], value: jd?.flsa || 'Exempt' }, { name: 'grade', label: 'Pay grade', value: jd?.pay_grade || '' },
    { name: 'days', label: 'Work days', type: 'number', value: jd?.work_days ?? '' }, { name: 'rep', label: 'Reports to', value: jd?.reports_to || '' },
    { name: 'summary', label: 'Summary', type: 'textarea', value: jd?.summary || '', full: true }, { name: 'duties', label: 'Essential duties', type: 'textarea', value: jd?.duties || '', full: true, required: true },
    { name: 'quals', label: 'Qualifications', type: 'textarea', value: jd?.qualifications || '', full: true, required: true }, { name: 'phys', label: 'Physical demands and working conditions', type: 'textarea', value: jd?.physical || '', full: true }],
    'Save draft', v => act('save_job_description', { p_id: jd?.id || null, p: { code: v.code, title: v.title, category: v.cat, credential_type: v.cred, flsa: v.flsa, pay_grade: v.grade, work_days: v.days,
      reports_to: v.rep, summary: v.summary, duties: v.duties, qualifications: v.quals, physical: v.phys } }, r => r.note || 'Saved'),
    'Essential duties double as the ADA’s essential functions. Changing an approved description makes a new version that a Manager approves.');
}

function brandForm(b) {
  openDialog('District brand', `<p class="muted">Used on letters, emails, the job board and your district page. Human Resources keeps it here for now.</p>
    <form class="grid2" id="bf"><label>District name<input name="display_name" value="${esc(b.display_name || '')}"></label><label>Tagline<input name="tagline" value="${esc(b.tagline || '')}"></label>
    <label class="full">About the district (job board)<textarea name="about" rows="3">${esc(b.about || '')}</textarea></label>
    <label>City<input name="city" value="${esc(b.city || '')}"></label><label>Region<input name="region" value="${esc(b.region || '')}" placeholder="Region 4"></label>
    <label>Website<input name="website" value="${esc(b.website || '')}"></label><label>Phone<input name="phone" value="${esc(b.phone || '')}"></label>
    <label class="full">Address<input name="address" value="${esc(b.address || '')}"></label>
    <label>Main color<input name="primary_color" type="color" value="${esc(b.primary_color || '#1F4E79')}"></label><label>Accent color<input name="accent_color" type="color" value="${esc(b.accent_color || '#C8102E')}"></label>
    <label>Letters signed by<input name="signer_name" value="${esc(b.signer_name || '')}"></label><label>Signer's title<input name="signer_title" value="${esc(b.signer_title || '')}"></label>
    <label class="full">Logo (PNG or JPG, under 200 KB)<input type="file" id="logo" accept="image/png,image/jpeg"></label>
    <div class="full formactions"><button type="button" class="ghost" id="nologo">Remove logo</button><button class="primary">Save</button></div></form>`, d => {
    let logo; d.querySelector('#logo').addEventListener('change', e => { const f = e.target.files[0]; if (!f) return; if (f.size > 200000) { toast('Use a logo under 200 KB.', 'bad'); e.target.value = ''; return; }
      const r = new FileReader(); r.onload = () => { logo = r.result; }; r.readAsDataURL(f); });
    d.querySelector('#nologo').addEventListener('click', () => { logo = ''; toast('The logo will be removed when you save.', ''); });
    d.querySelector('#bf').addEventListener('submit', e => { e.preventDefault(); const v = Object.fromEntries(new FormData(e.target).entries());
      act('save_brand_kit', { p: logo === undefined ? v : { ...v, logo } }, 'Brand saved'); });
  });
}
function templateForm(t, kit) {
  formDialog(t ? `Edit “${t.name}”` : 'New template', [{ name: 'k', label: 'Key', value: t?.key || '', required: true, help: 'Lowercase, like interview_invite' }, { name: 'n', label: 'Name', value: t?.name || '', required: true },
    { name: 'kind', label: 'Kind', type: 'select', options: ['Email', 'Letter'], value: t?.kind || 'Email' }, { name: 's', label: 'Subject', value: t?.subject || '' },
    { name: 'b', label: 'Text', type: 'textarea', value: t?.body || '', full: true, required: true }], 'Save', v => act('save_doc_template', { p_key: v.k, p_name: v.n, p_kind: v.kind, p_subject: v.s, p_body: v.b }, 'Template saved'),
    'Merge fields: {{candidate.name}}, {{candidate.first_name}}, {{job.title}}, {{job.no}}, {{job.pay}}, {{job.link}}, {{campus}}, {{district.name}}, {{interview.when}}, {{interview.where}}, {{reference.name}}, {{reference.link}}, {{offer.pay}}, {{offer.start}}, {{offer.respond_by}}, {{today}}, {{signature}}.');
}

async function hiringData() {
  const [posts, apps, P, R, pos, jds, creds, kit] = await Promise.all([sel('job_postings', '*', q => q.order('created_at', { ascending: false })),
    sel('applications', 'id,app_no,posting,status,rating,meets_minimum,internal,knockout,snapshot,submitted_at,assigned_to,updated_at'), people(), records(['location']),
    sel('positions', 'id,code,title,campus,status,job_description', q => q.order('code')), sel('job_descriptions', '*', q => q.order('code')), sel('credential_types', 'id,name'), brandAndTemplates()]);
  return { posts, apps, P, R, pos, jds, creds, kit, byPost: Object.fromEntries(posts.map(p => [p.id, p])) };
}
const appRow = ctx => [{ h: 'Applicant', html: a => `<a href="#" data-app="${a.id}"><b>${esc(strip(a.snapshot?.full_name))}</b></a><div class="small muted">${esc(a.app_no)}</div>` },
  { h: 'Job', html: a => `${esc(ctx.byPost[a.posting]?.title || '')}<div class="small muted">${esc(ctx.byPost[a.posting]?.job_no || '')}</div>` },
  { h: 'Campus', v: a => strip(ctx.R.$name(ctx.byPost[a.posting]?.campus)) }, { h: 'Status', html: a => st(a.status) },
  { h: 'Flags', html: a => [a.internal && pill('Employee', 'ok'), a.knockout && pill('Screening', 'bad'), a.meets_minimum === false && pill('Below minimum', 'bad')].filter(Boolean).join(' ') },
  { h: 'Rating', num: true, v: a => a.rating || '' }, { h: 'Applied', v: a => day(a.submitted_at) }];

const pages = {
  async Hiring(c) {
    setSlug(c.me); const ctx = await hiringData(); ctx.me = c.me; ctx.hr = true;
    const { posts, apps, P, R, jds, kit } = ctx;
    const count = id => apps.filter(a => a.posting === id && !['Withdrawn'].includes(a.status)).length;
    const newApps = apps.filter(a => a.status === 'Submitted').length;
    const weekAhead = Date.now() + 7 * 864e5;
    const ivs = await unlessRefused(sel('interviews', 'id,starts_at,status'), []);
    main().innerHTML = head('Hiring', `Job descriptions, postings that fill budgeted vacancies, and every applicant from <a href="${BOARD}" target="_blank" rel="noopener">the K12 Stack job board</a>. HR screens, the hiring manager reviews, references and interviews come before any offer.`,
      `<a class="btn ghost" href="${BOARD}/${SLUG}" target="_blank" rel="noopener">Our district page</a><button class="primary" id="newpost">New posting</button>`) +
      kpis([{ label: 'Open postings', value: posts.filter(p => p.status === 'Open').length, sub: `${posts.filter(p => p.status === 'Pending approval').length} waiting for approval` },
        { label: 'New applications', value: newApps, tone: newApps ? 'warn' : '' }, { label: 'With hiring managers', value: apps.filter(a => a.status === 'Manager review').length },
        { label: 'Interviews this week', value: ivs.filter(i => i.status === 'Scheduled' && new Date(i.starts_at) >= dayStart() && new Date(i.starts_at) < weekAhead).length },
        { label: 'Offers out', value: apps.filter(a => a.status === 'Offer').length }, { label: 'Hired', value: apps.filter(a => a.status === 'Hired').length, tone: 'ok' },
        { label: 'Affidavits to review', value: (await sel('application_affidavits', 'application,any_yes,reviewed_at')).filter(f => f.any_yes && !f.reviewed_at).length, sub: 'TEC 22A.055' }]) +
      tabs(['Postings', 'Applicants', 'Job descriptions', 'Brand and templates'], tab) + '<div id="tabbody"></div>';
    const body = document.getElementById('tabbody');
    if (tab === 'Postings') {
      body.innerHTML = table(posts, [{ h: 'Job', html: p => `<a href="#" data-post="${p.id}"><b>${esc(p.title)}</b></a><div class="small muted">${esc(p.job_no)}</div>` },
        { h: 'Campus', v: p => strip(R.$name(p.campus)) || (p.category === 'Substitute' ? 'All campuses' : '') }, { h: 'Category', k: 'category' }, { h: 'Status', html: p => st(p.status) },
        { h: 'Who can apply', v: p => p.visibility === 'Both' ? 'Employees and public' : p.visibility === 'Internal' ? 'Employees only' : 'Public' },
        { h: 'Listed', v: p => p.visibility === 'Internal' ? 'Internal' : p.listing === 'Global' ? 'Job board' : 'District page' },
        { h: 'Applicants', num: true, v: p => count(p.id) }, { h: 'Hiring manager', v: p => P.$name(p.hiring_manager) }, { h: 'Closes', v: p => p.closes_on ? day(p.closes_on) : 'Until filled' }],
        { empty: 'No postings yet. Start with New posting.' });
    } else if (tab === 'Applicants') {
      body.innerHTML = table(apps.slice().sort((a, b) => STAGES.indexOf(a.status) - STAGES.indexOf(b.status) || String(b.submitted_at).localeCompare(a.submitted_at)), appRow(ctx), { empty: 'No applications yet.' });
    } else if (tab === 'Job descriptions') {
      body.innerHTML = `<div class="row"><button class="primary" id="newjd">New job description</button></div>` + table(jds, [{ h: 'Job description', html: j => `<a href="#" data-jd="${j.id}"><b>${esc(j.title)}</b></a><div class="small muted">${esc(j.code)} · version ${j.version}</div>` },
        { h: 'Category', k: 'category' }, { h: 'Certificate', v: j => ctx.creds.find(c => c.id === j.credential_type)?.name || '' }, { h: 'FLSA', k: 'flsa' }, { h: 'Pay grade', k: 'pay_grade' },
        { h: 'Positions', num: true, v: j => ctx.pos.filter(p => p.job_description === j.id).length }, { h: 'Status', html: j => st(j.status) },
        { h: '', html: j => j.status === 'Draft' ? `<button class="ghost sm" data-jdok="${j.id}">Approve</button>` : '' }], { empty: 'No job descriptions yet.' });
    } else {
      const b = kit.brand;
      body.innerHTML = card('Brand', `<div class="brandrow">${b.logo ? `<img class="brandlogo" src="${esc(b.logo)}" alt="">` : '<div class="brandlogo none">No logo</div>'}<div><b>${esc(b.display_name || '')}</b><div class="small">${esc(b.tagline || '')}</div>
          <div class="small muted">${esc([b.city, b.region, b.website].filter(Boolean).join(' · '))}</div><div class="swatches"><i style="background:${esc(b.primary_color)}"></i><i style="background:${esc(b.accent_color)}"></i></div></div></div>
          <p class="small muted">Human Resources keeps the district brand here for now, and every template uses it.</p>`, '<button class="ghost sm" id="editbrand">Edit brand</button>') +
        card('Templates', table(kit.templates, [{ h: 'Template', html: t => `<a href="#" data-tpl="${t.id}"><b>${esc(t.name)}</b></a><div class="small muted">${esc(t.key)}</div>` }, { h: 'Kind', k: 'kind' },
          { h: 'Subject', k: 'subject' }, { h: 'Updated', v: t => day(t.updated_at) }, { h: '', html: t => `<button class="ghost sm" data-prev="${t.id}">Preview</button>` }]), '<button class="ghost sm" id="newtpl">New template</button>');
    }
    bind('[data-tab]', 'click', async (e, b) => { tab = b.dataset.tab; await pages.Hiring(c); });
    document.getElementById('newpost').addEventListener('click', () => postingForm(null, ctx));
    bind('[data-post]', 'click', (e, a) => postingDialog(a.dataset.post, ctx));
    bind('[data-app]', 'click', (e, a) => applicationDialog(a.dataset.app, ctx));
    bind('[data-jd]', 'click', (e, a) => jdForm(jds.find(j => j.id === a.dataset.jd), ctx));
    bind('[data-jdok]', 'click', (e, b) => act('approve_job_description', { p_id: b.dataset.jdok }, 'Approved'));
    document.getElementById('newjd')?.addEventListener('click', () => jdForm(null, ctx));
    document.getElementById('editbrand')?.addEventListener('click', () => brandForm(kit.brand));
    document.getElementById('newtpl')?.addEventListener('click', () => templateForm(null, kit));
    bind('[data-tpl]', 'click', (e, a) => templateForm(kit.templates.find(t => t.id === a.dataset.tpl), kit));
    bind('[data-prev]', 'click', (e, b) => { const t = kit.templates.find(x => x.id === b.dataset.prev); const j = posts.find(p => p.status === 'Open') || posts[0];
      const a = apps.find(x => x.posting === j?.id); const cx = contextFor(a, j, kit.brand, P, { campus: strip(R.$name(j?.campus)), interview: { when: 'Thursday at 3:30 PM', where: 'Main office', mode: 'In person', date: 'Thursday' }, reference: { name: 'Pat Reference', link: location.origin + '/#/reference/example' } });
      openDialog(`Preview: ${t.name}`, letterhead(kit.brand, fill(t.subject, cx), fill(t.body, cx)) + '<p class="small muted">Filled with a sample applicant. Anything left in {{braces}} has no value yet.</p>'); });
  },

  // The hiring manager and interview panels: only the applicants and interviews that are theirs
  async 'My hiring'(c) {
    setSlug(c.me); const ctx = await hiringData(); ctx.me = c.me; ctx.hr = false;
    const me = c.me?.person?.id;
    const mine = ctx.posts.filter(p => p.hiring_manager === me);
    const ivs = await unlessRefused(sel('interviews', '*', q => q.order('starts_at')), []);
    const panel = ivs.filter(i => (i.panel || []).includes(me) && i.status === 'Scheduled');
    const past = i => new Date(i.starts_at) < dayStart(), over = l => l.filter(past).length;
    panel.sort((x, y) => past(x) - past(y));
    const apps = ctx.apps.filter(a => !['Submitted', 'HR screening'].includes(a.status) || a.assigned_to === me);
    main().innerHTML = head('My hiring', 'Applicants HR sent you, the interviews you sit on, and the jobs you’re hiring for. Ask every candidate the same questions; check references before you recommend anyone.') +
      kpis([{ label: 'Jobs I’m hiring for', value: mine.filter(p => p.status === 'Open').length }, { label: 'Waiting on my review', value: apps.filter(a => a.status === 'Manager review').length, tone: apps.some(a => a.status === 'Manager review') ? 'warn' : '' },
        { label: 'My upcoming interviews', value: panel.length - over(panel) }, { label: 'Recommended', value: apps.filter(a => a.status === 'Recommended').length, tone: 'ok' }]) +
      card('My interviews', table(panel, [{ h: 'When', html: i => `${esc(when(i.starts_at))}${past(i) ? '<div class="small muted">Over, and not marked completed yet</div>' : ''}` }, { h: 'Candidate', html: i => { const a = ctx.apps.find(x => x.id === i.application); return a ? `<a href="#" data-app="${a.id}"><b>${esc(strip(a.snapshot?.full_name))}</b></a>` : '<span class="muted">Applicant</span>'; } },
        { h: 'Job', v: i => { const a = ctx.apps.find(x => x.id === i.application); return a ? ctx.byPost[a.posting]?.title || '' : ''; } }, { h: 'Format', v: i => `${i.mode}${i.location ? ' · ' + i.location : ''}` }],
        { empty: 'No interviews on your calendar.' })) +
      card('My applicants', table(apps.sort((a, b) => STAGES.indexOf(a.status) - STAGES.indexOf(b.status)), appRow(ctx), { empty: 'No applicants have been sent to you yet. HR screens new applications first.' })) +
      (mine.length ? card('Jobs I’m hiring for', table(mine, [{ h: 'Job', html: p => `<b>${esc(p.title)}</b><div class="small muted">${esc(p.job_no)}</div>` }, { h: 'Status', html: p => st(p.status) },
        { h: 'Applicants', num: true, v: p => ctx.apps.filter(a => a.posting === p.id).length }, { h: 'Closes', v: p => p.closes_on ? day(p.closes_on) : 'Until filled' }])) : '');
    bind('[data-app]', 'click', (e, a) => applicationDialog(a.dataset.app, ctx));
  },

  // Employees: jobs open inside their own district, and one place to apply
  async Jobs() {
    let jobs = []; try { jobs = await rpc('internal_jobs'); } catch (e) { main().innerHTML = head('Jobs') + problem(e); return; }
    main().innerHTML = head('Jobs in our district', 'Openings for current employees, including some posted inside the district before the public sees them. Your K12 Stack profile fills in the application.',
      `<a class="btn ghost" href="#/careers/me">My applications</a><a class="btn ghost" href="${BOARD}" target="_blank" rel="noopener">All jobs on K12 Stack</a>`) +
      (jobs.length ? `<div class="jobgrid">${jobs.map(j => `<article class="jobcard"><div class="small muted">${esc(j.job_no)} · ${esc(j.category)}</div><h3>${esc(j.title)}</h3>
        <div class="small">${esc([j.campus, j.employment_type, j.pay].filter(Boolean).join(' · '))}</div>${j.visibility === 'Internal' ? pill('Employees only', 'ok') : ''}
        <p class="small">${esc(j.summary)}</p>${j.applied ? pill('You applied', 'ok') : `<a class="btn primary sm" href="#/careers/apply/${esc(j.district_slug)}/${esc(j.job_no)}">Apply</a>`}</article>`).join('')}</div>`
        : '<div class="empty">No internal openings right now.</div>');
  },
};

export default pages;
export { applicationDialog, letterhead, fill };
