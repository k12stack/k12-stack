// Core › Signatures: get a real signature on a document, not only an approval (migration 0204, docs/design/signatures.md).
// Upload a PDF, name who signs and in what order, place the fields, send. Signers open a link (no account) and type or
// draw; when the last one signs, the sealed copy with its certificate is filed once in documents. The server decides
// everything; this screen only shows it. A stack can open a draft for one of its records with newSignatureDraft().
import '../decide.js';
import { sb, main, esc, rpc, sel, act, head, card, kpis, table, pill, status, bind, toast, openDialog, closeDialog, formDialog, decide, when, day, problem, trouble } from '../ui.js';
import { templateCards, wireTemplates, batchPage, saveAsTemplate, fixSigner } from '../signature-templates.js';
import { KINDS, SIZE, COLORS, openPdf, pageSizes, renderPages, place, fieldLabel, sha256 } from '../sigkit.js';

const BUCKET = 'signature-files';
// Signatures opens by link (the to-do list, the emails, a record's Signatures button; no stack's menu has it since 0299):
// stay in the stack the person is working in.
const base = () => `#/${(location.hash.match(/^#\/([a-z_]+)/) || [])[1] || 'core'}/signatures`;
const go = (id, k = 'e') => { location.hash = `${base()}${id ? `?${k}=${id}` : ''}`; };
const param = k => new URLSearchParams(location.hash.split('?')[1] || '').get(k);
const TONE = { Draft: '', Sent: 'warn', Completed: 'ok', Declined: 'bad', Voided: 'bad', Expired: 'bad' };
const VERIFY = { Link: 'The emailed link', 'Access code': 'Link + access code you give them', 'Email code': 'Link + emailed code', 'Sign-in': 'Link + their district sign-in' };

/** Open a draft for a record in any stack, then go to it: newSignatureDraft({title, source_stack, source_kind, source_id, source_ref}). */
export async function newSignatureDraft(fields) {
  const r = await rpc('signature_envelope_save', { p_fields: fields });
  go(r.id);
  return r.id;
}

async function pdfBytes(e) {
  const path = e.sealed?.path && e.status === 'Completed' ? e.sealed.path : e.file.path;
  if (!path) return null;
  if (path.startsWith('sample:')) { const r = await fetch(`/app/samples/${path.slice(7)}`); return r.ok ? r.arrayBuffer() : null; }
  const { data, error } = await sb.storage.from(BUCKET).download(path);
  if (error) throw trouble(error);
  return data.arrayBuffer();
}

// ---------------------------------------------------------------- the list
async function listPage() {
  let r;
  let t = null;
  try { [r, t] = await Promise.all([rpc('signature_envelopes'), rpc('signature_templates').catch(() => null)]); } catch (e) { main().innerHTML = head('Signatures') + problem(e); return; }
  const all = r.envelopes || [];
  const show = param('f') || 'All';
  const groups = { 'Waiting on you': x => x.my_turn, 'Out for signature': x => x.status === 'Sent', Completed: x => x.status === 'Completed',
    Drafts: x => x.status === 'Draft', Closed: x => ['Declined', 'Voided', 'Expired'].includes(x.status), All: () => true };
  const rows = all.filter(groups[show] || groups.All);
  const k = (label, f, tone) => ({ label, value: `<a href="${base()}?f=${encodeURIComponent(label)}">${all.filter(groups[label]).length}</a>`, tone: f ? tone : '' });
  main().innerHTML = head('Signatures', 'Get a signature on a document, not just an approval: contracts, offer letters, plans, permission forms. Signers need no account. Every step is recorded and can\'t be changed, and the signed copy is sealed and filed once.',
      '<button class="ghost" id="seal">District seal</button><button class="primary" id="new">New envelope</button>') +
    kpis([k('Waiting on you', true, 'warn'), k('Out for signature', true, ''), k('Completed', true, 'ok'), k('Drafts', true, ''), k('Closed', false, '')]) +
    card(show === 'All' ? (r.oversee ? 'Every envelope in the district' : 'Your envelopes') : show, table(rows, [
      { h: 'Document', html: x => `<a href="${base()}?e=${x.id}"><b>${esc(x.title)}</b></a>${x.source?.ref ? ` <a class="small" href="${esc(x.source.ref)}">${esc(x.source.kind || 'record')} ${esc(x.source.id || '')}</a>` : ''}${x.sample ? ' ' + pill('Demo') : ''}` },
      { h: 'Status', html: x => pill(x.status, TONE[x.status]) + (x.my_turn ? ' ' + pill('Your turn', 'warn') : '') },
      { h: 'Signed', v: x => x.signers ? `${x.signed} of ${x.signers}` : '' },
      { h: 'Waiting on', v: x => (x.waiting_on || []).join(', ') },
      { h: 'From', k: 'from' },
      { h: 'Sent', v: x => day(x.sent_at) }], { empty: 'Nothing here yet. Choose New envelope to send a PDF for signature.' }), show !== 'All' ? `<a class="small" href="${base()}">Show all</a>` : '') + (show === 'All' ? templateCards(t, base()) : '');
  if (t?.allowed) wireTemplates(t, go);
  bind('#seal', 'click', async () => {
    let c; try { c = await rpc('signature_seal_certificate'); } catch (x) { return toast(x.message, 'bad'); }
    openDialog('The district\'s digital seal', c.subject ? `<p>Every signed copy is sealed with this certificate. PDF readers check the seal and show any change made after it.</p>
      <dl class="facts"><div><dt>Name</dt><dd>${esc(c.subject)}</dd></div><div><dt>Good until</dt><dd>${esc(day(c.not_after))}</dd></div>
        <div><dt>Certificate fingerprint</dt><dd class="mono small">${esc(c.fingerprint)}</dd></div></dl>
      <p class="small">It is the district's own certificate, so a reader says the signature is intact but the signer is not yet trusted. To trust it on district computers, add this certificate to Adobe's trusted certificates (Preferences, Signatures, Identities and trusted certificates) or have IT push it to every device.</p>
      <p><button class="primary" id="cer">Download the certificate</button></p>` : `<p>${esc(c.says)}</p>`, d => d.querySelector('#cer')?.addEventListener('click', () => {
        const a = document.createElement('a'); a.href = URL.createObjectURL(new Blob([c.cert_pem], { type: 'application/x-pem-file' })); a.download = 'district-document-seal.cer'; a.click(); }));
  });
  bind('#new', 'click', () => formDialog('New envelope', [
    { name: 'title', label: 'What is being signed', required: true, full: true, placeholder: 'Vendor agreement: Acme HVAC' },
    { name: 'message', label: 'Message to signers (optional)', type: 'textarea', full: true }], 'Create draft',
    async f => { try { const x = await rpc('signature_envelope_save', { p_fields: f }); closeDialog(); go(x.id); } catch (e) { toast(e.message, 'bad'); } }));
}

// ---------------------------------------------------------------- one envelope
async function envelopePage(id) {
  let e;
  try { e = await rpc('signature_envelope', { p_id: id }); } catch (x) { main().innerHTML = head('Signatures') + `${problem(x)}<p><a href="${base()}">Back to Signatures</a></p>`; return; }
  if (e.status === 'Draft' && e.mine) return draftPage(e);
  const signers = e.recipients.filter(r => r.role === 'Signer');
  const color = Object.fromEntries(signers.map((r, i) => [r.id, COLORS[i % COLORS.length]]));
  const btns = [e.my_turn ? '<button class="primary" id="signnow">Sign now</button>' : '',
    e.status === 'Sent' && e.mine ? '<button class="ghost" id="remind">Send a reminder</button>' : '',
    e.status === 'Sent' ? '<button class="ghost" id="void">Void</button>' : '',
    e.mine ? '<button class="ghost" id="astpl">Save as a template</button>' : '',
    `<button class="ghost" id="dl">${e.sealed?.path ? 'Download signed copy' : 'Download document'}</button>`].join('');
  main().innerHTML = head(e.title, `From ${esc(e.from)} · ${pill(e.status, TONE[e.status])}${e.source?.ref ? ` · for <a href="${esc(e.source.ref)}">${esc(e.source.kind || 'record')} ${esc(e.source.id || '')}</a>` : ''}${e.batch && e.mine ? ` · <a href="${base()}?b=${e.batch}">one of many</a>` : ''}`, btns) +
    (e.close_reason ? `<div class="notice">${esc(e.close_reason)}</div>` : '') +
    (e.status === 'Completed' && !e.sealed?.path ? `<div class="notice warn">Everyone signed. The sealed copy is being built${e.sealed?.error ? `; the last try failed (${esc(e.sealed.error)}) and will be retried` : ''}.</div>` : '') +
    `<div class="cols">` +
    card('Recipients', table(e.recipients, [
      { h: '', html: r => r.role === 'Signer' ? `<span class="sigdot" style="background:${color[r.id]}"></span>` : '' },
      { h: 'Who', html: r => `<b>${esc(r.name)}</b>${r.title ? ` <span class="muted">${esc(r.title)}</span>` : ''}<div class="small muted">${esc(r.email)}</div>` },
      { h: 'Step', v: r => r.role === 'Signer' ? r.step : 'Copy' },
      { h: 'Check', v: r => r.role === 'Signer' ? VERIFY[r.verify] : '' },
      { h: 'Status', html: r => r.role === 'Copy' ? '' : status(r.status) + `<div class="small muted">${esc(when(r.signed_at || r.declined_at || r.viewed_at || r.notified_at))}</div>` },
      { h: 'Signature', html: r => r.signature_png ? `<img class="sigthumb" alt="Signature of ${esc(r.name)}" src="${r.signature_png}">`
        : e.mine && e.status === 'Sent' && r.status !== 'Declined' ? `<button class="ghost sm" data-fix="${r.id}">Change who signs</button>` : '' }], { search: false })) +
    card('Facts', `<dl class="facts">
      <div><dt>Sent</dt><dd>${esc(when(e.sent_at))}</dd></div><div><dt>Signing closes</dt><dd>${esc(when(e.expires_at))}</dd></div>
      ${e.completed_at ? `<div><dt>Completed</dt><dd>${esc(when(e.completed_at))}</dd></div>` : ''}
      <div><dt>Original</dt><dd>${esc(e.file.name || '')}<div class="small muted mono">SHA-256 ${esc(e.file.sha256 || '')}</div></dd></div>
      ${e.sealed?.sha256 ? `<div><dt>Sealed copy</dt><dd>${esc(when(e.sealed.at))}<div class="small muted mono">SHA-256 ${esc(e.sealed.sha256)}</div></dd></div>
        <div><dt>Digital seal</dt><dd>${e.sealed.digital ? `${pill('Sealed', 'ok')} ${esc(e.sealed.subject || '')}<div class="small muted mono">Certificate fingerprint ${esc(e.sealed.fingerprint)}</div>`
          : pill('Not applied', 'warn') + '<div class="small muted">The district\'s encryption key is not set up, so the copy has its fingerprint and signing history but no digital seal.</div>'}</dd></div>` : ''}
      <div><dt>Signing history</dt><dd>${e.chain_ok ? pill('Intact', 'ok') : pill('Does not check out', 'bad')} <span class="small muted">${e.events.length} entries, each holding the hash of the one before</span></dd></div></dl>`) +
    `</div>` +
    card('Signing history', table(e.events, [{ h: '#', k: 'seq', num: true }, { h: 'When', v: x => when(x.at) }, { h: 'What', html: x => `<b>${esc(x.event)}</b>` },
      { h: 'By', k: 'by' }, { h: 'Detail', k: 'detail' }, { h: 'From', k: 'ip' }, { h: 'Fingerprint', html: x => `<code class="small">${esc(x.hash.slice(0, 12))}…</code>` }], { search: false, limit: 500 })) +
    card('Document', '<div id="doc" class="sigdoc"><p class="loading">Opening the document…</p></div>');
  bind('#signnow', 'click', async () => { try { const r = await rpc('signature_sign_link', { p_envelope: e.id }); location.hash = `#/sign/${r.token}`; } catch (x) { toast(x.message, 'bad'); } });
  bind('[data-fix]', 'click', (ev, b) => fixSigner(e.recipients.find(r => r.id === b.dataset.fix)));
  bind('#astpl', 'click', () => saveAsTemplate(e, e.recipients));
  bind('#remind', 'click', () => act('signature_remind', { p_envelope: e.id }, r => `Reminded ${r.reminded}. Each got a fresh link.`));
  bind('#void', 'click', () => decide('Void this envelope', { facts: [['Document', esc(e.title)], ['Signed so far', `${e.signed} of ${e.signers}`]],
    rec: { verdict: 'Void only if it should not be signed', tone: 'warn', summary: 'Voiding stops signing for good; the links say it was voided, with your reason. Signatures already given stay in the signing history. If only a name or an email is wrong, choose Change who signs instead. Otherwise send a corrected copy as a new envelope.' },
    basis: [{ kind: 'Built-in control', cite: 'Checked by K12 Stack every time', verified: 'built-in', text: 'The sender voids their own envelope; a chief or the superintendent may void any in the district.' }],
    options: [{ label: 'Void', primary: true, what: 'Stops it and emails everyone who was asked to sign.', when: 'the document is wrong, or no longer needed.',
      run: () => formDialog('Why is it being voided?', [{ name: 'reason', label: 'Reason (signers see it)', required: true, full: true }], 'Void', f => act('signature_void', { p_envelope: e.id, p_reason: f.reason }, 'Voided')) }] }));
  bind('#dl', 'click', async () => {
    try { const b = await pdfBytes(e); const a = document.createElement('a'); a.href = URL.createObjectURL(new Blob([b], { type: 'application/pdf' }));
      a.download = (e.file.name || 'document.pdf').replace(/\.pdf$/i, '') + (e.sealed?.path ? ' (signed).pdf' : '.pdf'); a.click(); } catch (x) { toast(x.message, 'bad'); }
  });
  try {
    const host = document.getElementById('doc');
    const doc = await openPdf(await pdfBytes({ ...e, sealed: {} }));
    const pages = await renderPages(doc, host);
    for (const f of e.fields) {
      const p = pages[f.page - 1]; if (!p) continue;
      const el = document.createElement('div'); el.className = 'sigfield locked'; el.style.borderColor = color[f.recipient]; place(el, f);
      const who = e.recipients.find(r => r.id === f.recipient);
      el.innerHTML = f.kind === 'Signature' && who?.signature_png ? `<img alt="" src="${who.signature_png}">` : esc(f.value && f.kind !== 'Initials' ? (f.kind === 'Checkbox' ? '✓' : f.value) : `${fieldLabel(f)} · ${who?.name || ''}`);
      p.layer.appendChild(el);
    }
  } catch (x) { document.getElementById('doc').innerHTML = problem(x); }
}

// ---------------------------------------------------------------- the draft: document, recipients, fields, send
async function draftPage(e) {
  const people = await sel('people', 'id,full_name,email,title,active', q => q.eq('active', true).order('full_name')).catch(() => []);
  let recips = e.recipients.map(r => ({ key: r.id, person: r.person, name: r.name, email: r.email, role: r.role, step: r.step, title: r.title, verify: r.verify, access_code: '' }));
  let fields = e.fields.map(f => ({ ...f }));
  let active = recips.find(r => r.role === 'Signer')?.key || null;
  const signerList = () => recips.filter(r => r.role === 'Signer' && r.key);
  const colorOf = key => COLORS[Math.max(0, signerList().findIndex(r => r.key === key)) % COLORS.length];

  main().innerHTML = head(e.title, `Draft · ${e.message ? esc(e.message) : 'No message to signers'}`,
      '<button class="ghost" id="edit">Edit title and message</button><button class="ghost" id="astpl">Save as a template</button><button class="ghost" id="del">Delete draft</button><button class="primary" id="send">Send for signature</button>') +
    `<ol class="sigsteps"><li class="${e.file.path ? 'done' : 'on'}">Document</li><li class="${recips.length ? 'done' : ''}">Recipients</li><li class="${fields.length ? 'done' : ''}">Fields</li><li>Send</li></ol>` +
    card('1. Document', `<div class="pad">${e.file.path ? `<p><b>${esc(e.file.name)}</b> · ${e.file.pages.length} page(s) <span class="small muted mono">SHA-256 ${esc(e.file.sha256)}</span></p>` : '<p>Choose the PDF to be signed. It is stored privately for this envelope, with its fingerprint.</p>'}
      <label class="btn ghost"><input type="file" accept="application/pdf,.pdf" id="pdf" hidden>${e.file.path ? 'Replace the PDF' : 'Choose a PDF'}</label>
      ${e.file.path && fields.length ? '<span class="small muted"> Replacing keeps fields on pages the new PDF still has.</span>' : ''}</div>`) +
    card('2. Recipients', `<div class="pad"><p class="small muted">The same step signs at the same time; step 2 starts when everyone in step 1 has signed. District staff sign with their own sign-in. Anyone else gets an emailed link, and you can ask for an access code (you give it to them yourself) or a code we email them.</p>
      <div id="recips"></div><p><button class="ghost sm" id="addstaff">Add district staff</button> <button class="ghost sm" id="addext">Add someone by email</button> <button class="ghost sm" id="addcopy">Add a copy recipient</button>
      <button class="primary sm" id="saverecips">Save recipients</button></p></div>`) +
    card('3. Fields', `<div class="pad"><div class="sigpalette" id="palette"></div><p class="small muted">Pick a signer, then a field type, then click the page where it goes. Drag a field to move it, or its corner to make it bigger or smaller; press Delete or the × to remove it. With the keyboard: choose Place it, then the arrow keys move the field and Shift with an arrow key resizes it. Fields save as you go.</p></div>
      <div id="doc" class="sigdoc">${e.file.path ? '<p class="loading">Opening the document…</p>' : '<p class="pad muted">Add the PDF first.</p>'}</div>`);

  // ---- 1. document
  bind('#edit', 'click', () => formDialog('Title and message', [
    { name: 'title', label: 'What is being signed', required: true, full: true, value: e.title },
    { name: 'message', label: 'Message to signers', type: 'textarea', full: true, value: e.message || '' },
    { name: 'link_days', label: 'Days to sign (3 to 90)', type: 'number', min: 3, value: e.link_days },
    { name: 'reminder_days', label: 'Remind every N days (0 = off)', type: 'number', min: 0, value: e.reminder_days }], 'Save',
    f => act('signature_envelope_save', { p_fields: { ...f, id: e.id } }, 'Saved')));
  bind('#del', 'click', async () => {
    if (!confirm('Delete this draft? Nothing has been sent.')) return;
    try { await rpc('signature_delete_draft', { p_envelope: e.id }); toast('Draft deleted.', 'ok'); go(); } catch (x) { toast(x.message, 'bad'); }
  });
  document.getElementById('pdf').addEventListener('change', async ev => {
    const file = ev.target.files[0]; if (!file) return;
    if (file.size > 25 * 1024 * 1024) return toast('PDFs up to 25 MB.', 'bad');
    try {
      const buf = await file.arrayBuffer();
      const doc = await openPdf(buf.slice(0));
      const pages = await pageSizes(doc);
      const hash = await sha256(buf);
      const path = await rpc('signature_file_path', { p_envelope: e.id, p_sha256: hash });
      if (!path) throw new Error('This draft can\'t take a file.');
      const { error } = await sb.storage.from(BUCKET).upload(path, file, { contentType: 'application/pdf', upsert: false });
      if (error && !/exists|Duplicate/i.test(error.message)) throw trouble(error);
      await rpc('signature_document_set', { p_envelope: e.id, p_fields: { path, sha256: hash, name: file.name, bytes: file.size, pages } });
      toast('PDF added.', 'ok'); envelopePage(e.id);
    } catch (x) { toast(x.message, 'bad'); }
  });

  // ---- 2. recipients
  const drawRecips = () => {
    document.getElementById('recips').innerHTML = recips.length ? `<table class="tbl sigrecips"><thead><tr><th></th><th>Name</th><th>Email</th><th>Signs as</th><th>Step</th><th>Identity check</th><th></th></tr></thead><tbody>${recips.map((r, i) => `<tr data-i="${i}">
      <td>${r.role === 'Signer' && r.key ? `<span class="sigdot" style="background:${colorOf(r.key)}"></span>` : r.role === 'Copy' ? pill('Copy') : ''}</td>
      <td>${r.person ? `<b>${esc(r.name)}</b>` : `<input data-k="name" value="${esc(r.name || '')}" placeholder="Full name" aria-label="Name">`}</td>
      <td>${r.person ? esc(r.email || '') : `<input data-k="email" type="email" value="${esc(r.email || '')}" placeholder="name@example.org" aria-label="Email">`}</td>
      <td>${r.role === 'Signer' ? `<input data-k="title" value="${esc(r.title || '')}" placeholder="e.g. Parent or guardian" aria-label="Signs as">` : ''}</td>
      <td>${r.role === 'Signer' ? `<input data-k="step" type="number" min="1" max="25" value="${r.step || 1}" class="narrow" aria-label="Step">` : ''}</td>
      <td>${r.role === 'Signer' ? `<select data-k="verify" aria-label="Identity check">${(r.person ? ['Sign-in', 'Email code', 'Link'] : ['Link', 'Email code', 'Access code']).map(v => `<option value="${v}" ${v === r.verify ? 'selected' : ''}>${esc(VERIFY[v])}</option>`).join('')}</select>
        ${r.verify === 'Access code' ? `<input data-k="access_code" value="" placeholder="${r.key ? 'Set (type to change)' : 'Access code'}" aria-label="Access code" autocomplete="off">` : ''}` : ''}</td>
      <td><button class="linkbtn" data-rm="${i}" aria-label="Remove">Remove</button></td></tr>`).join('')}</tbody></table>` : '<p class="muted">No one yet.</p>';
    document.querySelectorAll('#recips [data-k]').forEach(inp => inp.addEventListener(inp.tagName === 'SELECT' ? 'change' : 'input', () => {
      const r = recips[+inp.closest('tr').dataset.i]; r[inp.dataset.k] = inp.dataset.k === 'step' ? +inp.value : inp.value; if (inp.dataset.k === 'verify') drawRecips();
    }));
    bind('#recips [data-rm]', 'click', (ev, b) => { recips.splice(+b.dataset.rm, 1); drawRecips(); });
  };
  drawRecips();
  const nextStep = () => Math.max(0, ...recips.filter(r => r.role === 'Signer').map(r => r.step || 1)) + 1;
  bind('#addstaff', 'click', () => formDialog('Add district staff', [{ name: 'person', label: 'Person', type: 'select', required: true, full: true, blank: 'Choose…',
      options: people.filter(p => p.email).map(p => ({ value: p.id, label: `${p.full_name}${p.title ? ` · ${p.title}` : ''}` })) },
    { name: 'role', label: 'Role', type: 'select', options: ['Signer', 'Copy'], value: 'Signer' }], 'Add', f => {
      const p = people.find(x => x.id === f.person); if (!p) return;
      recips.push({ person: p.id, name: p.full_name, email: p.email, role: f.role, step: nextStep(), title: p.title || '', verify: f.role === 'Copy' ? 'Link' : 'Sign-in' });
      closeDialog(); drawRecips();
    }, 'Only staff with an email address are listed.'));
  bind('#addext', 'click', () => { recips.push({ name: '', email: '', role: 'Signer', step: nextStep(), verify: 'Email code' }); drawRecips(); });
  bind('#addcopy', 'click', () => { recips.push({ name: '', email: '', role: 'Copy', step: 1, verify: 'Link' }); drawRecips(); });
  const listed = () => recips.map(x => ({ key: x.key, person: x.person, name: x.name, email: x.email, role: x.role, step: x.step, title: x.title, verify: x.verify, access_code: x.access_code || undefined }));
  let saved = JSON.stringify(listed());
  const saveRecips = async () => {
    const r = await rpc('signature_recipients_save', { p_envelope: e.id, p_list: listed() });
    recips.forEach((x, i) => { x.key = r.ids[i]; x.access_code = ''; });
    fields = fields.filter(f => recips.some(x => x.key === f.recipient && x.role === 'Signer'));
    saved = JSON.stringify(listed());
  };
  bind('#saverecips', 'click', async () => {
    try { await saveRecips(); toast('Recipients saved.', 'ok'); envelopePage(e.id); } catch (x) { toast(x.message, 'bad'); }
  });

  // ---- 3. fields
  let kind = 'Signature', saveTimer = null, redraw = () => {}, placeOn = () => {};
  const palette = () => {
    const s = signerList();
    document.getElementById('palette').innerHTML = s.length ? `<div class="sigwho">${s.map(r => `<button class="chip ${r.key === active ? 'on' : ''}" data-who="${r.key}"><span class="sigdot" style="background:${colorOf(r.key)}"></span>${esc(r.name)}</button>`).join('')}</div>
      <div class="sigkinds">${KINDS.map(k => `<button class="chip ${k === kind ? 'on' : ''}" data-kind="${k}">${esc(k)}</button>`).join('')}</div>
      ${e.file.path ? `<div class="sigkinds"><label class="inline">Page <select id="onpage">${e.file.pages.map((_, i) => `<option value="${i}">${i + 1}</option>`).join('')}</select></label><button class="ghost sm" id="placeit">Place it</button></div>` : ''}` : '<p class="muted">Save at least one signer first.</p>';
    bind('#placeit', 'click', () => placeOn(+document.getElementById('onpage').value));
    bind('#palette [data-who]', 'click', (ev, b) => { active = b.dataset.who; palette(); });
    bind('#palette [data-kind]', 'click', (ev, b) => { kind = b.dataset.kind; palette(); });
  };
  palette();

  // ---- 4. send
  // What is on the page is what goes: anyone added or changed is saved first, and the question shows each address (0787)
  bind('#send', 'click', async () => {
    if (JSON.stringify(listed()) !== saved) {
      try { await saveRecips(); } catch (x) { return toast(`Not sent. ${x.message}`, 'bad'); }
      active = signerList().some(r => r.key === active) ? active : signerList()[0]?.key || null; drawRecips(); palette(); redraw();
    }
    const s = signerList(), check = r => VERIFY[r.verify].toLowerCase();
    decide('Send for signature', { facts: [['Document', esc(e.file.name || 'none yet')], ['Signers', s.map(r => `${esc(r.name)}, ${esc(r.email)}<br><span class="small muted">step ${r.step}, ${esc(check(r))}</span>`).join('<br>') || 'none yet'],
      ['Copies', recips.filter(r => r.role === 'Copy').map(r => `${esc(r.name)}, ${esc(r.email)}`).join('<br>') || 'none'], ['Fields', String(fields.length)], ['Open for', `${e.link_days} days`]],
      rec: s.length && fields.length ? { verdict: 'Send', tone: 'ok', summary: 'Step 1 is emailed now. Check each address above: a link goes to whoever holds the address.' }
        : { verdict: 'Not ready', tone: 'bad', summary: 'Add the PDF, save at least one signer, and place a signature field for each.' },
      basis: [{ kind: 'Law', cite: 'Tex. Bus. & Com. Code 322.007(d)', verified: '2026-12-10', text: 'If a law requires a signature, an electronic signature satisfies the law.' },
        { kind: 'Law', cite: 'Tex. Bus. & Com. Code 322.005', verified: '2026-12-10', text: 'The parties agree to transact electronically. Each signer agrees on the signing page before signing, and their agreement is recorded.' }],
      options: [{ label: 'Send now', primary: true, what: 'Emails step 1 and starts the signing history.', when: 'the document, signers and fields are right.',
        run: async () => { clearTimeout(saveTimer); try { await rpc('signature_fields_save', { p_envelope: e.id, p_list: fields }); } catch { /* the send says what is missing */ } act('signature_send', { p_envelope: e.id }, 'Sent'); } }] });
  });

  // A template keeps what is on the page: the people and boxes are saved first, then each person becomes a role
  bind('#astpl', 'click', async () => {
    try {
      if (JSON.stringify(listed()) !== saved) { await saveRecips(); drawRecips(); palette(); redraw(); }
      clearTimeout(saveTimer); await rpc('signature_fields_save', { p_envelope: e.id, p_list: fields });
      saveAsTemplate(e, recips.map(r => ({ id: r.key, person: r.person, name: r.name, title: r.title })));
    } catch (x) { toast(x.message, 'bad'); }
  });

  if (!e.file.path) return;
  let pages;
  try { pages = await renderPages(await openPdf(await pdfBytes(e)), document.getElementById('doc')); } catch (x) { document.getElementById('doc').innerHTML = problem(x); return; }
  const save = () => { clearTimeout(saveTimer); saveTimer = setTimeout(async () => {
    try { await rpc('signature_fields_save', { p_envelope: e.id, p_list: fields.map(f => ({ recipient: f.recipient, kind: f.kind, page: f.page, x: f.x, y: f.y, w: f.w, h: f.h, required: f.required, label: f.label })) }); }
    catch (x) { toast(x.message, 'bad'); }
  }, 400); };
  const draw = () => {
    pages.forEach(p => (p.layer.innerHTML = ''));
    fields.forEach((f, i) => {
      const p = pages[f.page - 1]; if (!p) return;
      const who = recips.find(r => r.key === f.recipient);
      const el = document.createElement('div'); el.className = 'sigfield edit'; el.tabIndex = 0; el.style.borderColor = colorOf(f.recipient); el.style.background = colorOf(f.recipient) + '22';
      el.setAttribute('role', 'group'); el.setAttribute('aria-label', `${f.kind} for ${who?.name || ''}, page ${f.page}. Arrow keys move it, Shift and an arrow key resize it${f.kind === 'Text' ? ', Enter names it' : ''}, Delete removes it.`); place(el, f);
      el.innerHTML = `<span>${esc(fieldLabel(f))}${f.kind === 'Text' && !f.required ? ' (optional)' : ''}</span>${f.kind === 'Text' ? '<button class="lb" aria-label="Name this field">✎</button>' : ''}<button class="x" aria-label="Remove field">×</button><i class="rs" aria-hidden="true"></i>`;
      el.querySelector('.x').addEventListener('click', ev => { ev.stopPropagation(); fields.splice(i, 1); draw(); save(); });
      const least = [12 / (e.file.pages[f.page - 1]?.w || 612), 10 / (e.file.pages[f.page - 1]?.h || 792)];
      const move = (x, y) => { f.x = Math.min(1 - f.w, Math.max(0, x)); f.y = Math.min(1 - f.h, Math.max(0, y)); place(el, f); };
      const size = (w, h) => { f.w = Math.min(1 - f.x, Math.max(least[0], w)); f.h = Math.min(1 - f.y, Math.max(least[1], h)); place(el, f); };
      const name = () => formDialog('Text field', [{ name: 'label', label: 'Label', value: f.label || '' },
        { name: 'required', label: 'Required', type: 'select', options: ['Yes', 'No'], value: f.required === false ? 'No' : 'Yes' }], 'Save', v => { f.label = v.label; f.required = v.required === 'Yes'; closeDialog(); draw(); save(); });
      const by = { ArrowLeft: [-1, 0], ArrowRight: [1, 0], ArrowUp: [0, -1], ArrowDown: [0, 1] };
      el.addEventListener('keydown', ev => {
        if (ev.target !== el) return;
        if (ev.key === 'Delete' || ev.key === 'Backspace') { ev.preventDefault(); fields.splice(i, 1); draw(); save(); document.getElementById('placeit')?.focus(); }
        else if (ev.key === 'Enter' && f.kind === 'Text') { ev.preventDefault(); name(); }
        else if (by[ev.key]) { ev.preventDefault(); const [dx, dy] = by[ev.key], n = ev.altKey ? 0.002 : 0.01; ev.shiftKey ? size(f.w + dx * n, f.h + dy * n) : move(f.x + dx * n, f.y + dy * n); save(); }
      });
      if (f.kind === 'Text') { el.addEventListener('dblclick', name); el.querySelector('.lb').addEventListener('click', ev => { ev.stopPropagation(); name(); }); }
      el.addEventListener('pointerdown', ev => {
        if (ev.target.matches('.x, .lb')) return;
        ev.preventDefault(); el.focus(); el.setPointerCapture(ev.pointerId);
        const r = p.layer.getBoundingClientRect(), sx = ev.clientX, sy = ev.clientY, at = { ...f }, corner = ev.target.classList.contains('rs');
        const drag = m => { const dx = (m.clientX - sx) / r.width, dy = (m.clientY - sy) / r.height; corner ? size(at.w + dx, at.h + dy) : move(at.x + dx, at.y + dy); };
        const up = () => { el.removeEventListener('pointermove', drag); el.removeEventListener('pointerup', up); save(); };
        el.addEventListener('pointermove', drag); el.addEventListener('pointerup', up);
      });
      p.layer.appendChild(el);
    });
  };
  // cx, cy: the middle of the new field, as fractions of the page
  const add = (i, cx, cy) => {
    if (!active) return toast('Save a signer first, then pick them.', 'bad');
    const size = e.file.pages[i] || { w: 612, h: 792 }, [pw, ph] = SIZE[kind], w = Math.min(1, pw / size.w), h = Math.min(1, ph / size.h);
    const x = Math.min(1 - w, Math.max(0, cx - w / 2)), y = Math.min(1 - h, Math.max(0, cy - h / 2));
    fields.push({ recipient: active, kind, page: i + 1, x: +x.toFixed(5), y: +y.toFixed(5), w: +w.toFixed(5), h: +h.toFixed(5), required: true, label: kind === 'Text' ? 'Text' : null });
    draw(); save();
  };
  pages.forEach((p, i) => p.layer.addEventListener('click', ev => { if (ev.target !== p.layer) return; const r = p.layer.getBoundingClientRect(); add(i, (ev.clientX - r.left) / r.width, (ev.clientY - r.top) / r.height); }));
  // Without a mouse: the field lands in the middle of the page and has the focus, a little lower when one is there already
  placeOn = i => { if (!pages[i]) return; const n = fields.filter(f => f.page === i + 1).length; add(i, 0.5, Math.min(0.9, 0.5 + 0.06 * (n % 6))); if (active) [...pages[i].layer.querySelectorAll('.sigfield')].at(-1)?.focus(); };
  redraw = draw;
  draw();
}

export default {
  async Signatures() {
    const id = param('e'), many = param('b');
    return id ? envelopePage(id) : many ? batchPage(many, base()) : listPage();
  },
};
