// Signature templates, one document sent to many people, and a signer put right after sending (migration 0843). The
// Signatures screen (app/pages/signatures.js) shows these; the server decides who may do what and how many go in a day.
import { main, esc, rpc, sel, head, card, kpis, table, pill, status, bind, toast, openDialog, closeDialog, formDialog, formData, act, when, day, problem, working } from './ui.js';

const newKey = () => crypto.randomUUID();
const count = (n, one, many = `${one}s`) => `${n} ${n === 1 ? one : many}`;
const TONE = { Sending: 'warn', 'Out for signature': 'warn', Finished: 'ok', Stopped: 'bad', Signed: 'ok', 'Not sent': 'bad', Declined: 'bad', Expired: 'bad', Voided: 'bad' };
const staffList = () => sel('people', 'id,full_name,email,title,active', q => q.eq('active', true).order('full_name')).then(l => l.filter(p => p.email)).catch(() => []);
const staffOptions = (people, value = '') => `<option value="">Someone outside the district</option>${people.map(p => `<option value="${esc(p.id)}" ${p.id === value ? 'selected' : ''}>${esc(p.full_name)}${p.title ? ` · ${esc(p.title)}` : ''}</option>`).join('')}`;

/** A sheet's rows as [{name, email}], whatever its two columns are called. */
export function namesFrom(rows) {
  const keys = [...new Set(rows.flatMap(r => Object.keys(r)))], find = re => keys.find(k => re.test(k.trim()));
  const email = find(/^(work |district |school )?e-?mail( address)?$/i) || find(/e-?mail/i) || keys.find(k => rows.some(r => /^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(r[k] || '')));
  const first = find(/^first( name)?$/i), last = find(/^(last|sur|family)( ?name)?$/i), full = find(/^(full |employee |staff )?name$/i) || (first ? null : keys.find(k => k !== email && /name/i.test(k)));
  if (!email) return { list: [], missing: 'email' };
  if (!full && !first && !last) return { list: [], missing: 'name' };
  const list = rows.map(r => ({ name: (full ? r[full] : [r[first], r[last]].filter(Boolean).join(' ')) || '', email: r[email] || '' })).filter(x => x.name || x.email);
  return { list, missing: null };
}

// ---------------------------------------------------------------- the two lists on the Signatures screen
export function templateCards(r, base) {
  if (!r?.allowed) return '';
  const many = r.may_many;
  return card('Templates', table(r.templates, [
      { h: 'Template', html: t => `<b>${esc(t.name)}</b>${t.shared ? '' : ' ' + pill('Only you')}${t.sample ? ' ' + pill('Demo') : ''}<div class="small muted">${esc(t.file.name || '')}, ${count(t.file.pages, 'page')}</div>` },
      { h: 'Who signs', html: t => t.roles.map(x => `${esc(x.name)}${x.person_name ? `: ${esc(x.person_name)}` : ''}${x.role === 'Copy' ? ' (copy)' : ''}`).join('<br>') },
      { h: 'Made by', k: 'from' },
      { h: '', html: t => `<div class="actionsrow"><button class="primary sm" data-use="${t.id}">Use it</button>${many ? `<button class="ghost sm" data-many="${t.id}">Send to many</button>` : ''}${t.mine || t.may_take_out ? `<button class="ghost sm" data-change="${t.id}">${t.mine ? 'Change' : 'Take out'}</button>` : ''}</div>` }],
      { empty: 'No templates yet. Open an envelope of yours, then choose Save as a template. The next time, you only fill in who signs.' })) +
    (r.sends.length ? card('Sent to many people', table(r.sends, [
      { h: 'Document', html: b => `<a href="${base}?b=${b.id}"><b>${esc(b.title)}</b></a><div class="small muted">${esc(b.for_whom)}</div>` },
      { h: 'Signed', v: b => `${b.signed} of ${b.people}` }, { h: 'Waiting to go', v: b => b.waiting || '' },
      { h: 'State', html: b => pill(b.state, TONE[b.state]) }, { h: 'From', k: 'from' }, { h: 'Started', v: b => day(b.at) }])) : '');
}
export function wireTemplates(r, go) {
  const find = id => r.templates.find(t => t.id === id);
  bind('[data-use]', 'click', (ev, b) => useTemplate(find(b.dataset.use), go));
  bind('[data-many]', 'click', (ev, b) => sendToMany(find(b.dataset.many), go));
  bind('[data-change]', 'click', (ev, b) => changeTemplate(find(b.dataset.change)));
}

function changeTemplate(t) {
  if (!t.mine) return takeOut(t);
  formDialog('Change the template', [
    { name: 'name', label: 'Name', required: true, full: true, value: t.name },
    { name: 'title', label: 'What is being signed', required: true, full: true, value: t.title },
    { name: 'message', label: 'Message to signers', type: 'textarea', full: true, value: t.message || '' },
    { name: 'link_days', label: 'Days to sign (3 to 90)', type: 'number', min: 3, value: t.link_days },
    { name: 'reminder_days', label: 'Remind every N days (0 = off)', type: 'number', min: 0, value: t.reminder_days },
    { name: 'shared', label: 'Who may use it', type: 'select', full: true, options: [{ value: 'false', label: 'Only me' }, { value: 'true', label: 'Any member of staff' }], value: String(t.shared) }], 'Save',
  f => act('signature_template_save', { p_fields: { ...f, id: t.id } }, 'Saved'), 'To change the document or its boxes, use the template, keep it as a draft, change the draft and save it as a new template.');
  const row = document.querySelector('#dlgform .formactions');
  row?.insertAdjacentHTML('afterbegin', '<button type="button" class="ghost" id="outit">Take it out</button>');
  bind('#outit', 'click', () => takeOut(t));
}
const takeOut = t => formDialog('Take the template out', [], 'Take it out', () => act('signature_template_take_out', { p_template: t.id }, 'Taken out'),
  `No one can start from ${esc(t.name)} after this. Envelopes already made from it stay as they are.`);

// ---------------------------------------------------------------- roles filled in
const roleRows = (roles, people) => roles.map(x => `<fieldset class="full sigrole" data-role="${esc(x.key)}"><legend>${esc(x.name)}${x.role === 'Copy' ? ' (gets a copy; may be left empty)' : ''}</legend>
  <div class="grid2"><label class="full">Member of staff<select data-f="person">${staffOptions(people, x.person_name ? x.person : '')}</select></label>
  <label data-out ${x.person_name ? 'hidden' : ''}>Full name<input data-f="name"></label><label data-out ${x.person_name ? 'hidden' : ''}>Email<input data-f="email" type="email"></label>
  ${x.verify === 'Access code' ? '<label class="full">Access code<input data-f="access_code" autocomplete="off"><small>At least 4 characters. Tell it to them yourself, not by email.</small></label>' : ''}</div></fieldset>`).join('');
function wireRoles(d) {
  d.querySelectorAll('.sigrole select').forEach(s => s.addEventListener('change', () => s.closest('.sigrole').querySelectorAll('[data-out]').forEach(l => { l.hidden = !!s.value; })));
}
const rolesOf = d => [...d.querySelectorAll('.sigrole')].map(el => {
  const v = k => el.querySelector(`[data-f="${k}"]`)?.value.trim() || '';
  return { role: el.dataset.role, ...(v('person') ? { person: v('person') } : { name: v('name'), email: v('email') }), ...(v('access_code') ? { access_code: v('access_code') } : {}) };
});

export async function useTemplate(t, go) {
  const people = await staffList(), key = newKey();
  openDialog(t.name, `<form id="usetpl" class="grid2">
    <label class="full">What is being signed<input name="title" required maxlength="200" value="${esc(t.title)}"></label>
    <label class="full">Message to signers<textarea name="message" rows="3">${esc(t.message || '')}</textarea></label>${roleRows(t.roles, people)}
    <p class="full small muted">Check each address. A link goes to whoever holds it. The first to sign is emailed as soon as you send.</p>
    <div class="full formactions"><button type="button" class="ghost" id="draftit">Keep as a draft</button><button class="primary">Send for signature</button></div></form>`, d => {
    wireRoles(d);
    const form = d.querySelector('#usetpl');
    const make = async send => {
      try {
        const r = await rpc('signature_from_template', { p_template: t.id, p_fields: { ...formData(form), people: rolesOf(d), send, key } });
        closeDialog(); toast(r.sent ? 'Sent' : 'Draft made. Look it over, then send it.', 'ok'); go(r.id);
      } catch (x) { toast(x.message, 'bad'); }
    };
    form.addEventListener('submit', ev => { ev.preventDefault(); working(form.querySelector('.primary'), make(true)); });
    bind('#draftit', 'click', () => make(false), d);
  });
}

// ---------------------------------------------------------------- one document to many people
async function sendToMany(t, go) {
  let g, people; try { [g, people] = await Promise.all([rpc('signature_groups'), staffList()]); } catch (x) { return toast(x.message, 'bad'); }
  const signers = t.roles.filter(x => x.role === 'Signer'), key = newKey(), of = kind => g.units.filter(u => u.kind === kind);
  let sheet = null;
  const group = (label, list) => list.length ? `<optgroup label="${label}">${list.join('')}</optgroup>` : '';
  openDialog(`Send to many: ${t.name}`, `<form id="manytpl" class="grid2"><p class="full muted">Each person gets an envelope of their own. Up to ${g.limit} people in one send.</p>
    <label>Who signs many times<select name="role">${signers.map(x => `<option value="${esc(x.key)}" ${x.person_name ? '' : 'selected'}>${esc(x.name)}</option>`).join('')}</select></label>
    <label>Send it to<select name="to"><option value="sheet">A sheet of names and emails</option><option value="all">Everyone who works here (${g.everyone})</option>${group('Campuses', of('campus').map(u => `<option value="unit:${esc(u.id)}">${esc(u.name)}</option>`))}${group('Departments', of('department').map(u => `<option value="unit:${esc(u.id)}">${esc(u.name)}</option>`))}${group('Job titles', g.titles.map(x => `<option value="title:${esc(x.title)}">${esc(x.title)} (${x.people})</option>`))}</select></label>
    <label class="full" id="sheetrow">The sheet (CSV or Excel)<input type="file" id="namesheet" accept=".csv,.xlsx,.xls"><small id="sheetsays">It needs a column for the name and one for the email. The file stays on your computer; only those two columns are sent.</small></label>
    <label class="full">What is being signed<input name="title" required maxlength="200" value="${esc(t.title)}"></label>
    <label class="full">Message to signers<textarea name="message" rows="3">${esc(t.message || '')}</textarea></label>
    <div class="full" id="otherroles"></div>
    <label class="full check"><input type="checkbox" name="skip" checked> Leave out anyone who was sent this template in the last year and has it waiting or signed</label>
    <div class="full" id="looked" role="status"></div>
    <div class="full formactions"><button type="button" class="ghost" id="lookit">Check the list</button><button class="primary" disabled>Send</button></div></form>`, d => {
    const form = d.querySelector('#manytpl'), send = form.querySelector('.primary'), looked = d.querySelector('#looked');
    const others = () => { d.querySelector('#otherroles').innerHTML = roleRows(t.roles.filter(x => x.key !== form.elements.role.value), people); wireRoles(d); };
    const stale = () => { send.disabled = true; send.textContent = 'Send'; looked.innerHTML = ''; };
    others();
    form.elements.role.addEventListener('change', others);
    form.elements.to.addEventListener('change', () => { d.querySelector('#sheetrow').hidden = form.elements.to.value !== 'sheet'; });
    form.addEventListener('input', stale); form.addEventListener('change', stale);
    d.querySelector('#namesheet').addEventListener('change', async ev => {
      const file = ev.target.files[0], says = d.querySelector('#sheetsays'); sheet = null; if (!file) return;
      try {
        const { readSheet } = await import('./import-page.js'), got = namesFrom(await readSheet(file));
        if (got.missing) { says.textContent = `That sheet has no column for the ${got.missing}. Add one and choose it again.`; return; }
        sheet = { name: file.name, list: got.list }; says.textContent = `${count(got.list.length, 'row')} read.`;
      } catch (x) { says.textContent = 'That file could not be read. Save it as CSV or Excel and choose it again.'; }
    });
    const args = () => {
      const f = formData(form), [scope, ...rest] = f.to.split(':');
      return { role: f.role, title: f.title, message: f.message, others: rolesOf(d), leave_out_done: !!f.skip, key, ...(f.to === 'sheet' ? { list: sheet?.list || [], sheet: sheet?.name } : { group: { scope, id: rest.join(':') } }) };
    };
    bind('#lookit', 'click', async () => {
      if (form.elements.to.value === 'sheet' && !sheet) return toast('Choose the sheet of names first.', 'bad');
      try {
        const r = await rpc('signature_batch_start', { p_template: t.id, p_fields: { ...args(), look: true } });
        const notes = [r.no_email_count ? `${count(r.no_email_count, 'person has', 'people have')} no email address, or no name, and will not get it: ${r.no_email.map(esc).join(', ')}${r.no_email_count > r.no_email.length ? ' and more' : ''}.` : '',
          r.twice ? `${count(r.twice, 'address was', 'addresses were')} on the list twice and get it once.` : '', r.done ? `${count(r.done, 'person has', 'people have')} it already and ${r.done === 1 ? 'is' : 'are'} left out.` : '',
          r.people > r.today ? `${r.today} go today. The rest go in the days after, so the district's other emails still get out.` : ''].filter(Boolean);
        looked.innerHTML = `<div class="notice ${r.people ? '' : 'warn'}"><b>${esc(r.for_whom)}: ${count(r.people, 'person', 'people')} will get it.</b>${notes.map(n => `<br>${n}`).join('')}</div>`;
        send.disabled = !r.people; send.textContent = r.people ? `Send to ${count(r.people, 'person', 'people')}` : 'Send';
      } catch (x) { stale(); toast(x.message, 'bad'); }
    }, d);
    form.addEventListener('submit', ev => { ev.preventDefault(); if (send.disabled) return; working(send, (async () => {
      try { const r = await rpc('signature_batch_start', { p_template: t.id, p_fields: args() }); closeDialog(); go(r.id, 'b'); } catch (x) { toast(x.message, 'bad'); } })()); });
  });
}

/** How far a send to many is. While it is open it asks for the next few, as many as the district allows in a day. */
export async function batchPage(id, base) {
  let b; try { b = await rpc('signature_batch', { p_id: id }); } catch (x) { main().innerHTML = head('Signatures') + `${problem(x)}<p><a href="${base}">Back to Signatures</a></p>`; return; }
  main().innerHTML = head(b.title, `${esc(b.for_whom)} · from ${esc(b.from)}, ${esc(day(b.at))} · ${pill(b.state, TONE[b.state])}`, `${b.waiting ? '<button class="ghost" id="stopit">Stop the rest</button>' : ''}<button class="ghost" id="getlist">Download the list</button>`) +
    (b.stop_reason ? `<div class="notice">${esc(b.stop_reason)}</div>` : '') +
    (b.waiting ? `<div class="notice" role="status">${b.today && b.mine ? `Sending. ${count(b.waiting, 'person is', 'people are')} next. You can close this page; the rest go on their own.` : `${count(b.waiting, 'person waits', 'people wait')}. The district sends up to ${b.daily} of these in a day, and stops sooner when half of its daily emails are used. The rest go on their own.`}</div>` : '') +
    kpis([{ label: 'Signed', value: String(b.signed), tone: 'ok' }, { label: 'Out for signature', value: String(b.out), tone: 'warn' }, { label: 'Waiting to go', value: String(b.waiting) }, { label: 'Closed without signing', value: String(b.closed), tone: 'bad' }, { label: 'Not sent', value: String(b.not_sent), tone: 'bad' }]) +
    card('Each person', table(b.list, [
      { h: 'Name', html: x => (x.envelope ? `<a href="${base}?e=${x.envelope}"><b>${esc(x.name)}</b></a>` : `<b>${esc(x.name)}</b>`) + `<div class="small muted">${esc(x.email || '')}</div>` },
      { h: 'Status', html: x => status(x.status) }, { h: 'Waiting on', v: x => x.waiting_on || '' }, { h: 'Sent', v: x => day(x.sent_at) }, { h: 'Signed', v: x => day(x.signed_at) }, { h: 'Why', v: x => x.why || '' }]));
  bind('#getlist', 'click', async () => { const { saveSheet } = await import('./sheet.js'); saveSheet(`${b.title}.csv`, [['Name', 'Email', 'Status', 'Waiting on', 'Sent', 'Signed', 'Why'], ...b.list.map(x => [x.name, x.email, x.status, x.waiting_on || '', day(x.sent_at), day(x.signed_at), x.why || ''])]); });
  bind('#stopit', 'click', () => formDialog('Stop the rest', [{ name: 'reason', label: 'Why', required: true, full: true }], 'Stop', f => act('signature_batch_stop', { p_batch: b.id, p_reason: f.reason }, r => `${count(r.stopped, 'person')} will not get it.`),
    'What has gone out stays out for signature. To take one back, open it and choose Void.'));
  if (b.mine && b.waiting && b.today && b.state === 'Sending') {
    const here = location.hash;
    setTimeout(async () => {
      if (location.hash !== here || document.querySelector('dialog[open]')) return;
      try { const r = await rpc('signature_batch_more', { p_batch: b.id }); if (r.sent && location.hash === here && !document.querySelector('dialog[open]')) await batchPage(id, base); } catch { /* the hourly timer sends the rest */ }
    }, 1500);
  }
}

// ---------------------------------------------------------------- save an envelope as a template
export function saveAsTemplate(e, recipients) {
  formDialog('Save as a template', [
    { name: 'name', label: 'Name of the template', required: true, full: true, value: e.title },
    { name: 'shared', label: 'Who may use it', type: 'select', full: true, options: [{ value: 'false', label: 'Only me' }, { value: 'true', label: 'Any member of staff' }], value: 'false' },
    ...recipients.flatMap((r, i) => [{ name: `role${i}`, label: `Role for ${r.name}`, required: true, full: !r.person, placeholder: 'Employee, Principal, Parent', value: r.person ? '' : r.title || '' },
      ...(r.person ? [{ name: `stays${i}`, label: 'Who fills it next time', type: 'select', options: [{ value: 'no', label: 'Ask each time' }, { value: 'yes', label: `Always ${r.name}` }], value: 'no' }] : [])])], 'Save the template',
  f => act('signature_template_save', { p_fields: { envelope: e.id, name: f.name, shared: f.shared === 'true', roles: recipients.map((r, i) => ({ recipient: r.id, name: f[`role${i}`], stays: f[`stays${i}`] === 'yes' })) } }, 'Saved as a template. It is on the Signatures page.'),
  'It keeps the PDF, the boxes and the message, and turns each person into a role. Use a blank form: whoever may use the template can open its PDF.');
}

// ---------------------------------------------------------------- a signer put right after sending
export async function fixSigner(r) {
  const people = await staffList(), code = r.verify === 'Access code';
  openDialog(`Change who signs: ${r.name}`, `<form id="fixform" class="grid2"><p class="full muted">${r.status === 'Waiting' ? 'Their turn has not come, so nothing has been emailed to them yet.' : 'The link sent to them stops working now, and a new one goes to the right address.'} The change is kept in the signing history.</p>
    <label class="full">Member of staff<select name="person">${staffOptions(people, r.person || '')}</select></label>
    <label data-out ${r.person ? 'hidden' : ''}>Full name<input name="name" value="${esc(r.person ? '' : r.name)}"></label><label data-out ${r.person ? 'hidden' : ''}>Email<input name="email" type="email" value="${esc(r.person ? '' : r.email)}"></label>
    ${code ? '<label class="full">New access code<input name="access_code" autocomplete="off"><small>At least 4 characters. Tell it to them yourself. Leave it empty only if the email stays the same.</small></label>' : ''}
    <div class="full formactions"><button type="button" class="ghost" id="nofix">Cancel</button><button class="primary">${r.status === 'Waiting' ? 'Save' : 'Save and send a new link'}</button></div></form>`, d => {
    const form = d.querySelector('#fixform');
    form.elements.person.addEventListener('change', () => d.querySelectorAll('[data-out]').forEach(l => { l.hidden = !!form.elements.person.value; }));
    bind('#nofix', 'click', closeDialog, d);
    form.addEventListener('submit', ev => { ev.preventDefault(); const f = formData(form);
      working(form.querySelector('.primary'), act('signature_fix_recipient', { p_recipient: r.id, p_fields: f.person ? { person: f.person, access_code: f.access_code } : f }, x => x.sent_to ? `A new link went to ${x.sent_to}.` : 'Saved. They get their link when it is their turn.')); });
  });
}
