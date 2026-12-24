// The candidate side of hiring: one K12 Stack profile for every district, the application, My applications, and the
// reference form a reference opens from a link. Jobs are listed on k12stack.org/jobs; this page shows one job and takes
// the application. Real districts need a verified sign-in (Google, or a code emailed to the candidate); the sample district
// runs in your private demo sandbox, and its application is filled in with a made-up person so nobody types real details into it.
import './careers-style.js';
import { sb, $, esc, day, when, money, rpc, toast, pill, problem, trouble } from './ui.js';
import { providerButtons, wireProviders } from './signin.js';

const BOARD = 'https://www.k12stack.org/jobs';
const strip = s => String(s ?? '').replace(' (demo)', '').replace(' (synthetic)', '');
const list = v => Array.isArray(v) ? v : [];
const nl = s => esc(s).replace(/\n/g, '<br>');
const STATUS_TONE = s => /Hired|Accepted|Received/.test(s) ? 'ok' : /Not selected|Withdrawn|Declined/.test(s) ? 'bad' : 'warn';
const AFFIDAVIT = [
  'Have you previously been, or are you currently, employed by or a service provider for a public or private school?',
  'Do you consent to the release of your employment records?',
  'Have you ever been terminated, non-renewed or discharged by a public or private school?',
  'Have you ever resigned from a public or private school in lieu of being terminated or discharged?',
  'Have you ever been investigated by law enforcement or child protective services for, or charged with, adjudicated for, or convicted of, misconduct involving a student or minor (abuse or other unlawful acts, a romantic or sexual relationship or contact, inappropriate communications, or failing to maintain professional boundaries)?',
  'Have you ever been investigated by a licensing authority, or had a license, certificate or permit denied, suspended, revoked or otherwise sanctioned in Texas or another state, for that same kind of conduct?',
  'Are you currently the subject of an inquiry, disciplinary action, review or investigation for alleged misconduct by a school, a teacher licensing agency, law enforcement or a court, in Texas or another state?',
  'Have you ever been listed on the Texas Education Agency’s Do Not Hire Registry?'];

let H = { logo: () => 'K12 Stack', themeBtn: '' };
const shell = (inner, me) => {
  document.body.className = 'launch careers';
  $('#app').innerHTML = `<div class="launch-wrap"><header class="lnav"><a class="logo" href="${BOARD}" title="K12 Stack jobs">${H.logo()}</a>${H.themeBtn}
    <span class="lnav-r"><a href="${BOARD}">All jobs</a> · <a href="#/careers/profile">My profile</a> · <a href="#/careers/me">My applications</a>${me?.email ? ` · ${esc(me.email)} · <button class="linkbtn" id="cout">Sign out</button>` : ''}</span></header>
    ${inner}<footer class="lfoot">One profile for every district on K12 Stack. <a href="https://k12stack.org/privacy" target="_blank" rel="noopener">Privacy</a> · <a href="https://k12stack.org/terms" target="_blank" rel="noopener">Terms</a></footer></div>`;
  $('#cout')?.addEventListener('click', async () => { await sb.auth.signOut(); location.hash = '#/careers/me'; });
};
const session = async () => (await sb.auth.getSession()).data.session;
const identity = s => s ? { email: s.user?.email || '', anonymous: !!s.user?.is_anonymous } : null;
async function fillProviders() {
  const box = document.querySelector('.signin-box .providers');
  if (!box) return;
  box.innerHTML = await providerButtons();
  wireProviders(box, () => { try { sessionStorage.setItem('k12.after', location.hash); } catch { /* ignore */ } });
}
const signInBox = why => `<div class="signin-box"><p>${esc(why)}</p><span class="providers"></span>
  <div class="or"><span>or use any email</span></div>
  <form id="otp" class="otp" novalidate><label>Email<input type="email" name="email" autocomplete="email" required placeholder="you@example.com"></label>
    <button class="big" type="submit">Email me a sign-in code</button></form>
  <p class="small muted">Your profile, résumé and references are saved once and used for every district on K12 Stack. Districts see an application only when you send it.</p></div>`;

// Email sign-in: Supabase sends a one-time code, so the account is verified the moment the code is entered.
function wireSignIn() {
  fillProviders();
  const f = $('#otp');
  if (!f) return;
  let email = '';
  f.addEventListener('submit', async e => {
    e.preventDefault();
    const btn = f.querySelector('button[type=submit]');
    btn.disabled = true;
    try {
      if (!email) {
        const typed = String(f.email.value || '').trim().toLowerCase();
        if (!/^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(typed)) { toast('Enter a whole email address, like name@example.com.', 'bad'); return; }
        // a demo visitor's anonymous session would be converted; start a separate, verified account instead
        if ((await session())?.user?.is_anonymous) await sb.auth.signOut();
        const { error } = await sb.auth.signInWithOtp({ email: typed, options: { shouldCreateUser: true } });
        if (error) { toast(/rate|seconds/i.test(error.message) ? 'Please wait a minute before asking for another code.' : "We couldn't send a code just now. Try again in a moment.", 'bad'); return; }
        email = typed;
        f.innerHTML = `<p>We sent a sign-in code to <b>${esc(email)}</b>. It works for one hour. Check your spam folder if it isn’t there in a minute.</p>
          <label>Code<input name="code" inputmode="numeric" autocomplete="one-time-code" maxlength="10" required></label>
          <button class="primary big" type="submit">Sign in</button> <button type="button" class="linkbtn" id="otpback">Use a different email</button>`;
        f.code.focus();
        $('#otpback').addEventListener('click', () => careersRoute(H));
        return;
      }
      const token = String(f.code.value || '').replace(/\D/g, '');
      if (token.length < 6) { toast('Enter the code from the email.', 'bad'); return; }
      const { error } = await sb.auth.verifyOtp({ email, token, type: 'email' });
      if (error) { toast(/expired|invalid/i.test(error.message) ? 'That code didn’t work or has expired. Check it, or use a different email to get a new one.' : "We couldn't check that code just now. Try again in a moment.", 'bad'); return; }
      toast('Signed in.', 'ok');
      careersRoute(H);
    } finally { const b = f.querySelector('button[type=submit]'); if (b) b.disabled = false; }
  });
}

// ---------- router ----------
export async function careersRoute(helpers) {
  H = { ...H, ...helpers };
  const h = location.hash;
  let m;
  if ((m = h.match(/^#\/reference\/([0-9a-f-]{36})/))) return referenceForm(m[1]);
  if ((m = h.match(/^#\/careers\/apply\/([a-z0-9-]+)\/([A-Za-z0-9-]+)/))) return applyPage(m[1], m[2]);
  if (/^#\/careers\/profile/.test(h)) return profilePage();
  if (/^#\/careers\/me/.test(h)) return myApplications();
  if ((m = h.match(/^#\/careers\/([a-z0-9-]+)\/([A-Za-z0-9-]+)/))) return applyPage(m[1], m[2]);
  location.href = BOARD;
}

// ---------- the application ----------
async function applyPage(slug, jobNo) {
  let s = await session();
  // The sample district: apply inside your own private copy of it, so the shared demo never changes
  if (slug === 'demo') {
    if (!s) { const { data, error } = await sb.auth.signInAnonymously(); if (error) return shell(`<section class="hero">${problem(trouble(error))}</section>`); s = data.session; }
  }
  let job;
  try { job = s ? await rpc('careers_job', { p_district: slug, p_job_no: jobNo }) : { ...(await rpc('public_job', { p_district: slug, p_job_no: jobNo })), signed_in: false, anonymous: true, min_references: 3 }; } catch (e) { return shell(`<section class="hero">${['said', 'denied'].includes(e.kind) ? `<h1>Job not found</h1><div class="notice dark">${esc(e.message)}</div>` : problem(e)}</section>`, identity(s)); }
  if (job.needs_sandbox && s?.user?.is_anonymous) {
    try { await rpc('start_demo', { p_persona: 'hr_director' }); job = await rpc('careers_job', { p_district: slug, p_job_no: jobNo }); }
    catch (e) { return shell(`<section class="hero">${problem(e)}</section>`, identity(s)); }
  }
  if (!job.found) return shell(`<section class="hero"><h1>This job isn’t posted</h1><p>It may have closed or been filled. <a href="${BOARD}">See every open job</a>.</p></section>`, identity(s));
  const me = identity(s);
  const facts = [job.campus, job.employment_type, job.pay, job.school_year && `School year ${job.school_year}`, job.start_date && `Starts ${day(job.start_date)}`].filter(Boolean);
  const top = `<section class="hero jobhero" style="--dc:${esc(job.color || '#1F4E79')}">${job.sample ? '<div class="notice"><b>Sample posting.</b> This job isn’t real and nobody is hiring for it. It shows how a district’s listing and application work on K12 Stack.</div>' : ''}
    <div class="eyebrow">${esc(job.district)}${job.city ? ' · ' + esc(job.city) + ', ' + esc(job.state || 'TX') : ''} · ${esc(job.job_no)}</div><h1>${esc(job.title)}</h1>
    <p class="jobfacts">${facts.map(esc).join(' · ')}</p>${job.internal_only ? pill('Current employees only', 'ok') : ''} ${job.closes ? `<span class="small">Apply by ${esc(day(job.closes))}</span>` : '<span class="small">Open until filled</span>'}</section>`;
  const about = `<div class="cols2 jobtext"><section>${job.summary ? `<h2>About the job</h2><p>${nl(job.summary)}</p>` : ''}${job.duties ? `<h3>What you’ll do</h3><p>${nl(job.duties)}</p>` : ''}
    ${job.qualifications ? `<h3>Qualifications</h3><p>${nl(job.qualifications)}</p>` : ''}${job.certification ? `<p><b>Certification:</b> ${esc(job.certification)}</p>` : ''}</section>
    <aside>${job.about ? `<h3>About ${esc(job.district)}</h3><p class="small">${nl(job.about)}</p>` : ''}<p class="small"><b>${job.sample ? 'A real applicant would need:' : 'You’ll need:'}</b> ${esc(list(job.attachments).join(', ') || 'Résumé')}, ${job.min_references || 3} references, and the Texas pre-employment affidavit.</p>
    ${job.website ? `<p class="small"><a href="${esc(job.website)}" target="_blank" rel="noopener">District website</a></p>` : ''}</aside></div>`;
  if (job.applied) return shell(top + `<section class="card"><h2>You applied on ${esc(day(job.applied.submitted_at))}</h2><p>Status: ${pill(job.applied.status, STATUS_TONE(job.applied.status))} <a href="#/careers/me">See My applications</a></p></section>` + about, me);
  if (!job.open) return shell(top + '<div class="notice">This job is no longer taking applications.</div>' + about, me);
  if (job.needs_sandbox) {   // signed in with a real account: the practice application runs in a temporary demo session
    shell(top + about + `<section class="card" id="apply"><h2>Try the sample application</h2><p>You’re signed in with your own account, and a sample job doesn’t take real applications. Sign out to try it with a made-up applicant.</p>
      <button class="primary big" type="button" id="trysample">Sign out and try it</button></section>`, me);
    $('#trysample').addEventListener('click', async () => { await sb.auth.signOut(); applyPage(slug, jobNo); });
    return;
  }
  if (!s || (job.anonymous && !job.sandbox)) {
    shell(top + about + `<section class="card" id="apply">${signInBox('Sign in to apply. It takes about 15 minutes the first time and a few minutes after that.')}</section>`, me);
    wireSignIn(); return;
  }
  if (!job.can_apply) return shell(top + about + `<div class="notice">${job.internal_only && !job.employee ? 'This job is open to current employees only.' : 'You can’t apply for this job.'}</div>`, me);
  if (job.sandbox) {
    shell(top + about + sampleApplication(job), me);
    wireSample(job, slug, jobNo); return;
  }
  let prof;
  try { prof = await rpc('candidate_profile'); } catch (e) { return shell(top + problem(e), me); }
  const p = prof.profile || {};
  shell(top + about + applicationForm(job, p, prof.files || []), me);
  wireForm(job, slug, jobNo, p, prof.files || []);
}

const row = (cls, fields, v = {}) => `<div class="rep ${cls}">${fields.map(([n, l, t]) => t === 'check'
  ? `<label class="chk"><input type="checkbox" name="${n}" ${v[n] ? 'checked' : ''}> ${esc(l)}</label>`
  : `<label>${esc(l)}<input name="${n}" value="${esc(v[n] ?? '')}" ${t ? `type="${t}"` : ''}></label>`).join('')}<button type="button" class="ghost sm rm" aria-label="Remove">Remove</button></div>`;
const EXP = [['employer', 'Employer'], ['title', 'Job title'], ['from', 'From (YYYY-MM)'], ['to', 'To (blank if current)'], ['duties', 'What you did'], ['reason_left', 'Reason for leaving']];
const EDU = [['school', 'School'], ['degree', 'Degree'], ['field', 'Field of study'], ['year', 'Year']];
const REF = [['name', 'Name'], ['title', 'Title'], ['organization', 'Organization'], ['relationship', 'How they know you'], ['email', 'Email', 'email'], ['phone', 'Phone', 'tel'], ['supervisor', 'Was your supervisor', 'check']];
const CRED = [['name', 'Certificate, license or endorsement'], ['kind', 'Type (certificate, license, endorsement)'], ['number', 'Number'], ['issuer', 'Issued by (e.g., Texas SBEC)'], ['expires', 'Expires', 'month']];
const FIELDS = { exp: EXP, edu: EDU, ref: REF, cred: CRED };
const DOC_KINDS = ['Resume', 'Letter of intent', 'Certificate', 'Transcript', 'Service record', 'Other'];
const DOC_LABEL = k => k === 'Resume' ? 'Résumé' : k;
const JOB_TYPES = ['Teaching', 'Special education', 'Campus leadership', 'Central office', 'Professional support', 'Paraprofessional', 'Auxiliary', 'Transportation', 'Substitute', 'Athletics and coaching', 'Other'];
const repsOf = (form, cls) => [...form.querySelectorAll(`.rep.${cls}`)].map(r => Object.fromEntries([...r.querySelectorAll('input')].map(i => [i.name, i.type === 'checkbox' ? i.checked : i.value.trim()])))
  .filter(x => Object.entries(x).some(([k, v]) => k !== 'supervisor' && v));
const refsReady = (refs, min = 3) => list(refs).filter(r => r.name && (r.email || r.phone)).length >= min && list(refs).some(r => r.supervisor);
const aboutReady = p => !!(p.full_name && p.email && p.phone && list(p.experience).some(x => x.employer) && list(p.education).some(x => x.school));

// What a complete profile needs, so most of every application fills in by itself
function readiness(p, files) {
  const has = k => files.some(f => f.kind === k);
  const items = [
    ['Name, email and phone', !!(p.full_name && p.email && p.phone)],
    ['City and state', !!(p.city && p.state)],
    ['Résumé', has('Resume')],
    ['Certifications or licenses', list(p.credentials).length > 0 || !!p.certifications],
    ['Work history', list(p.experience).some(x => x.employer)],
    ['Education', list(p.education).some(x => x.school)],
    ['Three references, one a supervisor', refsReady(p.refs)],
    ['Authorized to work in the U.S.', !!p.work_authorized]];
  return { items, done: items.filter(x => x[1]).length, total: items.length };
}
const readyHtml = r => `<div class="ready"><div class="readybar" role="progressbar" aria-valuemin="0" aria-valuemax="${r.total}" aria-valuenow="${r.done}"><span style="width:${Math.round(100 * r.done / r.total)}%"></span></div>
  <p><b>${r.done} of ${r.total} ready.</b> ${r.done === r.total ? 'Your applications fill in from your profile.' : 'Finish these and most of every application fills in for you.'}</p>
  <ul class="readylist">${r.items.map(([l, ok]) => `<li class="${ok ? 'ok' : ''}"><span aria-hidden="true">${ok ? '✓' : '○'}</span> ${esc(l)}</li>`).join('')}</ul></div>`;
const docsHtml = files => files.length ? `<ul class="plain docs">${files.map(f => `<li><b>${esc(DOC_LABEL(f.kind))}</b> · ${esc(f.name)} <span class="small muted">${f.size ? Math.max(1, Math.round(f.size / 1024)) + ' KB · ' : ''}${esc(day(f.uploaded))}</span>
  <span class="docact"><button type="button" class="linkbtn" data-open="${esc(f.path || '')}">Open</button> <button type="button" class="linkbtn" data-rmfile="${f.id}">Remove</button></span></li>`).join('')}</ul>`
  : '<p class="muted">Nothing yet. Start with your résumé.</p>';

// Upload one file to the candidate's private folder and add it to the profile
async function uploadDoc(f, kind) {
  if (f.size > 5 * 1024 * 1024) throw new Error('Files can be up to 5 MB.');
  const uid = (await session())?.user?.id;
  if (!uid) throw new Error('Sign in again to upload.');
  const path = `${uid}/${crypto.randomUUID()}-${f.name.replace(/[^A-Za-z0-9._-]+/g, '_').slice(-80)}`;
  const { error } = await sb.storage.from('candidate-files').upload(path, f, { contentType: f.type || 'application/octet-stream', upsert: false });
  if (error) throw error;
  const r = await rpc('register_candidate_file', { p_kind: kind, p_name: f.name, p_mime: f.type, p_size: f.size, p_path: path });
  return { id: r.id, kind, name: f.name, size: f.size, path, uploaded: new Date().toISOString() };
}
async function openDoc(path) {
  if (!path) return;
  const { data, error } = await sb.storage.from('candidate-files').createSignedUrl(path, 300);
  if (error) return toast("We couldn't open that file. Try again in a moment.", 'bad');
  window.open(data.signedUrl, '_blank', 'noopener');
}

function applicationForm(job, p, files) {
  const refs = list(p.refs).length ? list(p.refs) : [{}, {}, {}];
  const done = aboutReady(p), refsOk = refsReady(p.refs, job.min_references || 3), r = readiness(p, files);
  const need = list(job.attachments).length ? list(job.attachments) : ['Resume'];
  return `<form id="appform" class="appform" novalidate>
  <section class="card"><h2>1. About you</h2><p class="small muted">Filled in from <a href="#/careers/profile" target="_blank" rel="noopener">your K12 Stack profile</a>. Changes here update it too.</p>
    ${r.done < r.total && !job.anonymous ? `<div class="notice">Your profile is ${r.done} of ${r.total} ready. <a href="#/careers/profile" target="_blank" rel="noopener">Finish it in a new tab</a>, then reload this page, and this application fills in for you.</div>` : ''}
    <details class="fromprofile" ${done ? '' : 'open'}><summary>${done ? `${esc(p.full_name)} · ${esc(p.email)} · ${esc(p.phone)}${p.city ? ' · ' + esc(p.city) : ''} <span class="small muted">Review or change</span>` : 'Your details'}</summary><div class="grid2">
    <label>Full legal name<input name="full_name" required value="${esc(p.full_name || '')}"></label><label>Email<input name="email" type="email" required value="${esc(p.email || '')}"></label>
    <label>Phone<input name="phone" type="tel" required value="${esc(p.phone || '')}"></label><label>City<input name="city" value="${esc(p.city || '')}"></label>
    <label>State<input name="state" maxlength="2" value="${esc(p.state || 'TX')}"></label><label>ZIP<input name="zip" value="${esc(p.zip || '')}"></label>
    <label>Headline<input name="headline" placeholder="Algebra teacher, 6 years" value="${esc(p.headline || '')}"></label><label>Years of experience in schools<input name="years_experience" type="number" min="0" max="70" value="${esc(p.years_experience ?? '')}"></label>
    <label class="full">Certificates and licenses<input name="certifications" placeholder="Mathematics 7-12; ESL Supplemental" value="${esc(p.certifications || '')}"></label>
    <label class="full chk"><input type="checkbox" name="work_authorized" ${p.work_authorized ? 'checked' : ''}> I am authorized to work in the United States.</label></div>
    <h3>Work history</h3><div id="exp">${(list(p.experience).length ? list(p.experience) : [{}]).map(x => row('exp', EXP, x)).join('')}</div><button type="button" class="ghost sm" data-add="exp">Add a job</button>
    <h3>Education</h3><div id="edu">${(list(p.education).length ? list(p.education) : [{}]).map(x => row('edu', EDU, x)).join('')}</div><button type="button" class="ghost sm" data-add="edu">Add a school</button></details></section>
  <section class="card"><h2>2. Résumé and letter</h2><p class="small">This job asks for: <b>${esc(need.join(', '))}</b>. PDF or Word, up to 5 MB.</p>
    <div id="files">${files.map(f => `<label class="chk filerow"><input type="checkbox" name="file" value="${f.id}" ${need.includes(f.kind) ? 'checked' : ''}> ${esc(f.name)} <span class="small muted">${esc(f.kind)} · ${esc(day(f.uploaded))}</span></label>`).join('') || '<p class="muted small">No files yet.</p>'}</div>
    <div class="row"><select id="fkind" aria-label="Kind of file">${DOC_KINDS.map(k => `<option ${k === (need.find(n => !files.some(f => f.kind === n)) || 'Resume') ? 'selected' : ''}>${k}</option>`).join('')}</select>
      <input type="file" id="fup" aria-label="File to attach" accept=".pdf,.doc,.docx,.png,.jpg,.jpeg"><span id="fstat" class="small muted"></span></div>
    ${need.includes('Letter of intent') ? '<label class="full">Or write your letter of intent here<textarea name="letter" rows="6" placeholder="Why this job, why this district, and what you would bring to students."></textarea></label>' : '<label class="full">A note to the hiring team (optional)<textarea name="letter" rows="3"></textarea></label>'}</section>
  <section class="card"><h2>3. References</h2><p class="small">At least ${job.min_references || 3}, with an email or phone for each, and at least one current or former supervisor. Texas schools check with former school employers before hiring.</p>
    <details class="fromprofile" ${refsOk ? '' : 'open'}><summary>${refsOk ? `${list(p.refs).length} references from your profile: ${esc(list(p.refs).map(x => x.name).join(', '))} <span class="small muted">Review or change</span>` : 'Your references'}</summary>
    <div id="ref">${refs.map(x => row('ref', REF, x)).join('')}</div><button type="button" class="ghost sm" data-add="ref">Add a reference</button></details></section>
  ${list(job.questions).length ? `<section class="card"><h2>4. Questions from ${esc(job.district)}</h2>${list(job.questions).map(q => `<label class="full">${esc(q.q)}${q.required ? ' <span class="req">required</span>' : ''}
    ${q.type === 'choice' ? `<select name="q_${esc(q.id)}"><option value="">Choose…</option>${list(q.options).map(o => `<option>${esc(o)}</option>`).join('')}</select>` : `<textarea name="q_${esc(q.id)}" rows="3"></textarea>`}</label>`).join('')}</section>` : ''}
  <section class="card"><h2>${list(job.questions).length ? 5 : 4}. Pre-employment affidavit</h2>
    <p class="small">Texas law requires everyone applying to work in a public school to answer these questions (Texas Education Code §22A.055, on the form adopted by the Texas Education Agency). The affidavit goes to Human Resources only; it is processed separately and not shared with the hiring manager. If offered the job, you may be asked to sign a notarized copy.</p>
    <p class="small muted">“Charged” means a formal criminal charge (a complaint, information or indictment). “Adjudicated” and “convicted” include a guilty or no contest plea, probation, suspension or deferred adjudication.</p>
    <ol class="aff">${AFFIDAVIT.map((q, i) => `<li><span>${esc(q)}</span><span class="yn"><label><input type="radio" name="a${i + 1}" value="yes" required> Yes</label><label><input type="radio" name="a${i + 1}" value="no"> No</label></span></li>`).join('')}</ol>
    <label class="full" id="factswrap" hidden>You answered yes to a question from 3 to 8. Describe all the relevant facts you know, including whether it was determined to be true or false.<textarea name="facts" rows="4"></textarea></label>
    <label class="full">Sign by typing your full legal name<input name="signed_name" autocomplete="off"></label>
    <p class="small">By signing, I affirm that the information in this affidavit is true. Failing to disclose required information is a Class B misdemeanor and grounds for termination.</p></section>
  <div class="submitbar"><span class="small muted" id="savestate"></span><button class="ghost" type="button" id="saveonly">Save my profile</button><button class="primary big" type="submit">Send application</button></div></form>`;
}

// The sample district's application: the same sections, filled in by the server with a made-up person (0330). Nothing to type or upload.
function sampleApplication(job) {
  const a = job.sample_application || {}, p = a.profile || {}, answers = a.affidavit?.answers || {};
  const facts = rows => `<dl class="facts">${rows.filter(x => x[1]).map(([k, v]) => `<dt>${esc(k)}</dt><dd>${esc(v)}</dd>`).join('')}</dl>`;
  const n = list(job.questions).length ? 5 : 4;
  return `<form id="sampleform" class="appform"><div class="notice" id="samplenote"><b>Filled in for you.</b> The applicant below is made up. Don’t enter your own details anywhere on a sample job; there’s nothing to type or upload.</div>
  <section class="card"><h2>1. About the applicant</h2>${facts([['Full legal name', p.full_name], ['Email', p.email], ['Phone', p.phone], ['City', [p.city, p.state].filter(Boolean).join(', ')], ['Headline', p.headline],
    ['Certificates and licenses', p.certifications], ['Work history', list(p.experience).map(x => `${x.title}, ${x.employer}, since ${x.from}`).join('; ')],
    ['Education', list(p.education).map(x => `${x.degree} ${x.field}, ${x.school}, ${x.year}`).join('; ')]])}</section>
  <section class="card"><h2>2. Résumé and letter</h2>${facts([...list(a.files).map(f => [DOC_LABEL(f.kind), f.name]), ['Letter', a.letter]])}</section>
  <section class="card"><h2>3. References</h2>${facts(list(a.refs).map(x => [x.name, `${x.relationship}, ${x.organization}`]))}</section>
  ${n === 5 ? `<section class="card"><h2>4. Questions from ${esc(job.district)}</h2>${facts(list(job.questions).map(q => [q.q, a.answers?.[q.id]]))}</section>` : ''}
  <section class="card"><h2>${n}. Pre-employment affidavit</h2>
    <p class="small">Texas law requires everyone applying to work in a public school to answer these questions (Texas Education Code §22A.055, on the form adopted by the Texas Education Agency). In a real application the affidavit goes to Human Resources only.</p>
    <ol class="aff">${AFFIDAVIT.map((q, i) => `<li><span>${esc(q)}</span><span class="yn"><b>${answers[`q${i + 1}`] ? 'Yes' : 'No'}</b></span></li>`).join('')}</ol>
    <p class="small">Signed: ${esc(a.affidavit?.signed_name || '')}</p></section>
  <div class="submitbar"><span class="small muted">Goes to your private demo copy only.</span><button class="primary big" type="submit">Send the sample application</button></div></form>`;
}
function wireSample(job, slug, jobNo) {
  const form = $('#sampleform');
  form.addEventListener('submit', async e => {
    e.preventDefault();
    const btn = form.querySelector('button[type=submit]'); btn.disabled = true;
    try {
      const r = await rpc('submit_application', { p_district: slug, p_job_no: jobNo, p_answers: null, p_files: null, p_letter: null, p_refs: null, p_affidavit: null });
      shell(`<section class="hero"><div class="eyebrow">${esc(job.district)} · ${esc(job.job_no)}</div><h1>Sample application sent</h1>
        <p>The made-up applicant’s application for <b>${esc(job.title)}</b> (${esc(r.app_no)}) is in your private demo copy. No real school received anything.</p>
        <div class="notice">See the other side: open Hiring as Human Resources to watch it arrive, or switch to “Principal (hiring manager)”.</div>
        <p><a class="cta" href="#/hr/hiring">Open Hiring as HR</a> <a class="btn ghost" href="#/careers/me">What the applicant sees</a> <a class="btn ghost" href="${BOARD}">Back to jobs</a></p></section>`, identity(await session()));
    } catch (err) { btn.disabled = false; toast(err.message, 'bad'); }
  });
}

function collect(form) {
  const fd = new FormData(form);
  const reps = cls => [...form.querySelectorAll(`.rep.${cls}`)].map(r => Object.fromEntries([...r.querySelectorAll('input')].map(i => [i.name, i.type === 'checkbox' ? i.checked : i.value.trim()])))
    .filter(x => Object.entries(x).some(([k, v]) => k !== 'supervisor' && v));
  return {
    profile: { full_name: fd.get('full_name'), email: fd.get('email'), phone: fd.get('phone'), city: fd.get('city'), state: fd.get('state'), zip: fd.get('zip'),
      headline: fd.get('headline'), years_experience: fd.get('years_experience'), certifications: fd.get('certifications'), work_authorized: fd.get('work_authorized') === 'on',
      experience: reps('exp'), education: reps('edu'), refs: reps('ref') },
    files: fd.getAll('file'), letter: fd.get('letter') || '',
    answers: Object.fromEntries([...fd.entries()].filter(([k]) => k.startsWith('q_')).map(([k, v]) => [k.slice(2), v])),
    affidavit: { answers: Object.fromEntries(AFFIDAVIT.map((q, i) => [`q${i + 1}`, fd.get(`a${i + 1}`) == null ? null : fd.get(`a${i + 1}`) === 'yes'])), facts: fd.get('facts') || '', signed_name: fd.get('signed_name') || '' },
  };
}

function wireForm(job, slug, jobNo, p, files) {
  const form = $('#appform');
  form.addEventListener('click', e => {
    const add = e.target.closest('[data-add]');
    if (add) { const k = add.dataset.add; $('#' + k).insertAdjacentHTML('beforeend', row(k, k === 'exp' ? EXP : k === 'edu' ? EDU : REF)); }
    const rm = e.target.closest('.rm'); if (rm) rm.closest('.rep').remove();
  });
  form.addEventListener('change', () => {
    const yes = [3, 4, 5, 6, 7, 8].some(i => form.querySelector(`input[name="a${i}"]:checked`)?.value === 'yes');
    $('#factswrap').hidden = !yes;
  });
  $('#fup').addEventListener('change', async e => {
    const f = e.target.files[0]; if (!f) return;
    const kind = $('#fkind').value;
    $('#fstat').textContent = 'Uploading…';
    try {
      const r = await uploadDoc(f, kind);
      $('#files').querySelector('p')?.remove();
      $('#files').insertAdjacentHTML('beforeend', `<label class="chk filerow"><input type="checkbox" name="file" value="${r.id}" checked> ${esc(f.name)} <span class="small muted">${esc(kind)} · just now</span></label>`);
      $('#fstat').textContent = 'Uploaded.'; e.target.value = '';
    } catch (err) { $('#fstat').textContent = ''; toast(err.message, 'bad'); }
  });
  const save = async v => { await rpc('save_candidate_profile', { p: v.profile }); $('#savestate').textContent = 'Profile saved.'; };
  $('#saveonly').addEventListener('click', async () => { try { await save(collect(form)); toast('Profile saved. Come back any time to finish.', 'ok'); } catch (e) { toast(e.message, 'bad'); } });
  form.addEventListener('submit', async e => {
    e.preventDefault();
    const v = collect(form);
    const btn = form.querySelector('button[type=submit]'); btn.disabled = true;
    try {
      await save(v);
      const r = await rpc('submit_application', { p_district: slug, p_job_no: jobNo, p_answers: v.answers, p_files: v.files, p_letter: v.letter, p_refs: v.profile.refs, p_affidavit: v.affidavit });
      shell(`<section class="hero"><div class="eyebrow">${esc(job.district)} · ${esc(job.job_no)}</div><h1>Application sent</h1>
        <p>${esc(job.district)} received your application for <b>${esc(job.title)}</b> (${esc(r.app_no)}). You’ll see every update here: when it’s reviewed, interviews, and the decision.</p>
        <p><a class="cta" href="#/careers/me">My applications</a> <a class="btn ghost" href="${BOARD}">Find more jobs</a></p></section>`, identity(await session()));
    } catch (err) { btn.disabled = false; toast(err.message, 'bad'); }
  });
}

// ---------- My applications ----------
async function myApplications() {
  const s = await session();
  const me = identity(s);
  if (!s || (me.anonymous && !(await hasSandboxApps()))) {
    shell(`<section class="hero"><div class="eyebrow">K12 Stack jobs</div><h1>My applications</h1>${signInBox('Sign in to see every application you have sent to districts on K12 Stack.')}</section>`, me);
    wireSignIn(); return;
  }
  let r, prof;   // a demo visitor (anonymous) has no profile to keep
  try { [r, prof] = await Promise.all([rpc('my_applications'), me.anonymous ? null : rpc('candidate_profile')]); } catch (e) { return shell(`<section class="hero">${problem(e)}</section>`, me); }
  const apps = list(r.applications);
  shell(`<section class="hero"><div class="eyebrow">K12 Stack jobs</div><h1>My applications</h1><p>${apps.length ? `${apps.length} application${apps.length === 1 ? '' : 's'} across ${new Set(apps.map(a => a.district)).size} district${new Set(apps.map(a => a.district)).size === 1 ? '' : 's'}.` : 'Nothing yet.'} <a href="${BOARD}">Find jobs</a></p></section>
    ${apps.map(a => `<section class="card appcard"><div class="cardhead"><div><div class="small muted">${esc(a.district)}${a.sample ? ' (sample)' : ''} · ${esc(a.job_no)} · ${esc(a.app_no)}</div><h2>${esc(a.title)}</h2>
      <div class="small">${esc(a.campus || '')} · Applied ${esc(day(a.submitted_at))}</div></div>${pill(a.status, STATUS_TONE(a.status))}</div>
      <ol class="steps">${['Received', 'Under review', 'Interview', 'Offer', 'Hired'].map(x => `<li class="${stepState(a.status, x)}">${x}</li>`).join('')}</ol>
      ${list(a.interviews).filter(i => i.status === 'Scheduled').map(i => `<div class="notice ok"><b>Interview:</b> ${esc(when(i.starts_at))} · ${esc(i.mode)}${i.location ? ' · ' + esc(i.location) : ''}${i.link ? ` · <a href="${esc(i.link)}" target="_blank" rel="noopener">Join</a>` : ''}</div>`).join('')}
      ${a.status === 'Offer' && a.offer && !a.offer.response ? `<div class="offerbox"><b>Offer:</b> ${esc(money(a.offer.salary))} a year, starting ${esc(day(a.offer.start))}. Please answer by ${esc(day(a.offer.respond_by))}.${a.offer.note ? `<div class="small">${esc(a.offer.note)}</div>` : ''}
        <div class="row"><button class="primary" data-accept="${a.id}">Accept the offer</button><button class="ghost" data-decline="${a.id}">Decline</button></div></div>` : ''}
      ${list(a.messages).length ? `<details ${a.status !== 'Received' ? 'open' : ''}><summary>Messages and updates (${list(a.messages).length})</summary><ol class="explain">${list(a.messages).map(x => `<li><span class="small muted">${esc(day(x.at))} · ${esc(x.kind)}</span><br>${nl(x.body)}</li>`).join('')}</ol></details>` : ''}
      ${['Received', 'Under review', 'Interview'].includes(a.status) ? `<button class="ghost sm" data-withdraw="${a.id}">Withdraw</button>` : ''}</section>`).join('')}
    ${me.anonymous ? '' : profileCard(prof)}`, me);
  document.querySelectorAll('[data-accept]').forEach(b => b.addEventListener('click', async () => { if (!confirm('Accept this offer?')) return; try { await rpc('respond_offer', { p_id: b.dataset.accept, p_accept: true }); toast('Accepted. HR will be in touch about your start.', 'ok'); myApplications(); } catch (e) { toast(e.message, 'bad'); } }));
  document.querySelectorAll('[data-decline]').forEach(b => b.addEventListener('click', async () => { const why = prompt('Decline the offer? You can add a note for the district (optional).'); if (why === null) return; try { await rpc('respond_offer', { p_id: b.dataset.decline, p_accept: false, p_note: why }); toast('Declined.', 'ok'); myApplications(); } catch (e) { toast(e.message, 'bad'); } }));
  document.querySelectorAll('[data-withdraw]').forEach(b => b.addEventListener('click', async () => { if (!confirm('Withdraw this application? The district will stop considering you for this job.')) return; try { await rpc('withdraw_application', { p_id: b.dataset.withdraw }); toast('Withdrawn.', 'ok'); myApplications(); } catch (e) { toast(e.message, 'bad'); } }));
  document.querySelectorAll('[data-rmfile]').forEach(b => b.addEventListener('click', async () => { try { const r2 = await rpc('remove_candidate_file', { p_id: b.dataset.rmfile }); toast(r2.note || 'Removed', 'ok'); myApplications(); } catch (e) { toast(e.message, 'bad'); } }));
}
async function hasSandboxApps() { try { const r = await rpc('my_applications'); return list(r.applications).length > 0; } catch { return false; } }
function stepState(status, step) {
  const order = ['Received', 'Under review', 'Interview', 'Offer', 'Hired'];
  if (status === 'Not selected' || status === 'Withdrawn') return step === 'Received' ? 'done' : '';
  const i = order.indexOf(status), j = order.indexOf(step);
  return j < i ? 'done' : j === i ? 'on' : '';
}
function profileCard(prof) {
  const p = prof?.profile || {}, files = list(prof?.files), r = readiness(p, files);
  return `<section class="card profcard"><div class="cardhead"><div><h2>My profile</h2><p><b>${esc(p.full_name || 'No name yet')}</b>${p.headline ? ' · ' + esc(p.headline) : ''}</p>
      <p class="small">${esc([p.email, p.phone, [p.city, p.state].filter(Boolean).join(', ')].filter(Boolean).join(' · '))}</p></div>
      <a class="cta" href="#/careers/profile">${r.done === r.total ? 'Edit my profile' : 'Finish my profile'}</a></div>
    ${readyHtml(r)}
    <p class="small">${files.length ? `${files.length} document${files.length === 1 ? '' : 's'}: ${esc([...new Set(files.map(f => DOC_LABEL(f.kind)))].join(', '))}` : 'No documents yet.'}${p.certifications ? ' · ' + esc(p.certifications) : ''}</p>
    <p class="small muted">Your profile fills in every application. Districts see only the applications you send, and keep the copy you sent.</p></section>`;
}

// ---------- My profile: filled in once, used for every district ----------
function collectProfile(form) {
  const fd = new FormData(form), g = k => String(fd.get(k) ?? '').trim();
  return { full_name: g('full_name'), email: g('email'), phone: g('phone'), city: g('city'), state: g('state'), zip: g('zip'), headline: g('headline'),
    summary: g('summary'), years_experience: g('years_experience'), work_authorized: fd.get('work_authorized') === 'on',
    credentials: repsOf(form, 'cred'), experience: repsOf(form, 'exp'), education: repsOf(form, 'edu'), refs: repsOf(form, 'ref'),
    preferences: { job_types: fd.getAll('job_types'), start: g('start'), schedule: g('schedule') } };
}
async function profilePage() {
  const s = await session();
  const me = identity(s);
  if (!s || me.anonymous) {
    shell(`<section class="hero"><div class="eyebrow">K12 Stack jobs</div><h1>My profile</h1>${signInBox('Sign in to build the profile you use for every district on K12 Stack.')}</section>`, me);
    wireSignIn(); return;
  }
  let prof;
  try { prof = await rpc('candidate_profile'); } catch (e) { return shell(`<section class="hero">${problem(e)}</section>`, me); }
  const p = prof.profile || {};
  if (!p.email) p.email = me.email;
  let files = list(prof.files);
  const creds = list(p.credentials).length ? list(p.credentials) : (p.certifications ? p.certifications.split(/;\s*/).map(name => ({ name })) : [{}]);
  const pref = p.preferences || {};
  const v = k => esc(p[k] ?? '');
  shell(`<section class="hero"><div class="eyebrow">K12 Stack jobs</div><h1>My profile</h1>
      <p>Fill this in once. Every application to every district on K12 Stack starts from it, so applying takes minutes. Districts see your information only when you apply.</p>
      <div id="ready">${readyHtml(readiness(p, files))}</div></section>
    <form id="profform" class="appform" novalidate>
    <section class="card"><h2>About you</h2><div class="grid2">
      <label>Full legal name<input name="full_name" autocomplete="name" required value="${v('full_name')}"></label>
      <label>Email<input name="email" type="email" autocomplete="email" required value="${v('email')}"></label>
      <label>Phone<input name="phone" type="tel" autocomplete="tel" required value="${v('phone')}"></label>
      <label>City<input name="city" autocomplete="address-level2" value="${v('city')}"></label>
      <label>State<input name="state" maxlength="2" autocomplete="address-level1" value="${esc(p.state || 'TX')}"></label>
      <label>ZIP<input name="zip" autocomplete="postal-code" value="${v('zip')}"></label>
      <label>Headline<input name="headline" placeholder="Algebra teacher, 6 years" value="${v('headline')}"></label>
      <label>Years of experience in schools<input name="years_experience" type="number" min="0" max="70" value="${esc(p.years_experience ?? '')}"></label>
      <label class="full">A few sentences about you<textarea name="summary" rows="4" placeholder="What you teach or do, what you’re proud of, and what you’re looking for. Districts read this first.">${v('summary')}</textarea></label>
      <label class="full chk"><input type="checkbox" name="work_authorized" ${p.work_authorized ? 'checked' : ''}> I am authorized to work in the United States.</label></div></section>
    <section class="card"><h2>Résumé and documents</h2><p class="small">PDF, Word or a photo, up to 5 MB each. Upload once, then pick which ones go with each application.</p>
      <div id="docs">${docsHtml(files)}</div>
      <div class="row upl"><label>What it is<select id="fkind">${DOC_KINDS.map(k => `<option value="${k}" ${k === (files.some(f => f.kind === 'Resume') ? 'Certificate' : 'Resume') ? 'selected' : ''}>${DOC_LABEL(k)}</option>`).join('')}</select></label>
        <label>File<input type="file" id="fup" accept=".pdf,.doc,.docx,.png,.jpg,.jpeg"></label><span id="fstat" class="small muted" aria-live="polite"></span></div></section>
    <section class="card"><h2>Certifications and licenses</h2><p class="small">Texas certificates, licenses and endorsements, such as “Mathematics 7–12” or “ESL Supplemental”. Upload a copy above as a Certificate.</p>
      <div id="cred">${creds.map(x => row('cred', CRED, x)).join('')}</div><button type="button" class="ghost sm" data-add="cred">Add one</button></section>
    <section class="card"><h2>Work history</h2><p class="small">Most recent first. Include school jobs, substitute work and student teaching.</p>
      <div id="exp">${(list(p.experience).length ? list(p.experience) : [{}]).map(x => row('exp', EXP, x)).join('')}</div><button type="button" class="ghost sm" data-add="exp">Add a job</button></section>
    <section class="card"><h2>Education</h2>
      <div id="edu">${(list(p.education).length ? list(p.education) : [{}]).map(x => row('edu', EDU, x)).join('')}</div><button type="button" class="ghost sm" data-add="edu">Add a school</button></section>
    <section class="card"><h2>References</h2><p class="small">Most districts ask for three, with at least one current or former supervisor. You can change them on any application. A district contacts them only when it requests a reference.</p>
      <div id="ref">${(list(p.refs).length ? list(p.refs) : [{}, {}, {}]).map(x => row('ref', REF, x)).join('')}</div><button type="button" class="ghost sm" data-add="ref">Add a reference</button></section>
    <section class="card"><h2>What you’re looking for</h2><p class="small">Optional.</p>
      <div class="chips">${JOB_TYPES.map(t => `<label class="chk"><input type="checkbox" name="job_types" value="${esc(t)}" ${list(pref.job_types).includes(t) ? 'checked' : ''}> ${esc(t)}</label>`).join('')}</div>
      <div class="grid2"><label>Earliest start date<input type="date" name="start" value="${esc(pref.start || '')}"></label>
        <label>Schedule<select name="schedule">${['', 'Full time', 'Part time', 'Either'].map(o => `<option value="${o}" ${(pref.schedule || '') === o ? 'selected' : ''}>${o || 'No preference'}</option>`).join('')}</select></label></div></section>
    <div class="submitbar"><span class="small muted" id="savestate" aria-live="polite"></span><a class="btn ghost" href="#/careers/me">My applications</a><a class="btn ghost" href="${BOARD}">Find jobs</a><button class="primary big" type="submit">Save my profile</button></div></form>`, me);

  const form = $('#profform');
  let dirty = false;
  const mark = () => { dirty = true; $('#savestate').textContent = 'Unsaved changes'; };
  const refresh = () => { $('#ready').innerHTML = readyHtml(readiness({ ...p, ...collectProfile(form) }, files)); $('#docs').innerHTML = docsHtml(files); };
  form.addEventListener('input', mark);
  form.addEventListener('click', async e => {
    const add = e.target.closest('[data-add]');
    if (add) { const k = add.dataset.add; $('#' + k).insertAdjacentHTML('beforeend', row(k, FIELDS[k])); $('#' + k).lastElementChild.querySelector('input')?.focus(); mark(); }
    const rm = e.target.closest('.rm'); if (rm) { rm.closest('.rep').remove(); mark(); }
    const op = e.target.closest('[data-open]'); if (op) openDoc(op.dataset.open);
    const del = e.target.closest('[data-rmfile]');
    if (del) {
      if (!confirm('Remove this document from your profile? Districts you already applied to keep the copy you sent.')) return;
      try { await rpc('remove_candidate_file', { p_id: del.dataset.rmfile }); files = files.filter(f => f.id !== del.dataset.rmfile); refresh(); toast('Removed.', 'ok'); } catch (err) { toast(err.message, 'bad'); }
    }
  });
  $('#fup').addEventListener('change', async e => {
    const f = e.target.files[0]; if (!f) return;
    const kind = $('#fkind').value;
    $('#fstat').textContent = 'Uploading…';
    try {
      files = [await uploadDoc(f, kind), ...files];
      refresh(); $('#fstat').textContent = `${DOC_LABEL(kind)} added.`; e.target.value = '';
      if (kind === 'Resume') $('#fkind').value = 'Certificate';
    } catch (err) { $('#fstat').textContent = ''; toast(err.message, 'bad'); }
  });
  form.addEventListener('submit', async e => {
    e.preventDefault();
    const val = collectProfile(form);
    const btn = form.querySelector('button[type=submit]'); btn.disabled = true;
    try {
      await rpc('save_candidate_profile', { p: val });
      Object.assign(p, val); dirty = false; refresh();
      $('#savestate').textContent = 'Saved.'; toast('Profile saved. Your next application fills in from it.', 'ok');
    } catch (err) { toast(err.message, 'bad'); } finally { btn.disabled = false; }
  });
  window.onbeforeunload = () => (dirty ? 'You have unsaved changes.' : undefined);
  window.addEventListener('hashchange', () => { window.onbeforeunload = null; }, { once: true });
}

// ---------- the reference form: no account, one use ----------
async function referenceForm(token) {
  let f;
  try { f = await rpc('public_reference_form', { p_token: token }); } catch (e) { f = { found: false }; }
  if (!f.found) return shell('<section class="hero"><h1>This reference link has been used or has expired</h1><p>If you meant to give a reference, contact the district that asked you.</p></section>');
  shell(`<section class="hero" style="--dc:${esc(f.color || '#1F4E79')}">${f.logo ? `<img class="reflogo" src="${esc(f.logo)}" alt="">` : ''}<div class="eyebrow">${esc(f.district)} · Reference</div>
    <h1>${esc(strip(f.candidate))} has applied for ${esc(f.job)}</h1><p>Thank you, ${esc(f.reference)}. These questions take about five minutes. The candidate consented to the release of their employment records, and Texas schools check with former employers before hiring (Texas Education Code §22A.055). Your answers go to the district’s hiring team, not to the candidate.</p></section>
    <form id="rf" class="card appform">${list(f.questions).map(q => `<label class="full">${esc(q.q)}${q.type === 'choice' ? `<select name="${esc(q.id)}"><option value="">Choose…</option>${list(q.options).map(o => `<option>${esc(o)}</option>`).join('')}</select>` : `<textarea name="${esc(q.id)}" rows="3"></textarea>`}</label>`).join('')}
    <div class="submitbar"><button type="button" class="ghost" id="decl">I’d rather not give a reference</button><button class="primary big">Send reference</button></div></form>`);
  const send = async decline => {
    const v = Object.fromEntries(new FormData($('#rf')).entries());
    try { await rpc('public_submit_reference', { p_token: token, p_responses: v, p_decline: decline }); shell(`<section class="hero"><h1>Thank you</h1><p>${decline ? 'We let the district know.' : 'Your reference was sent to the hiring team.'}</p></section>`); }
    catch (e) { toast(e.message, 'bad'); }
  };
  $('#rf').addEventListener('submit', e => { e.preventDefault(); send(false); });
  $('#decl').addEventListener('click', () => { if (confirm('Decline to give a reference?')) send(true); });
}
