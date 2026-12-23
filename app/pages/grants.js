// Planning and Funding Stack: grants and compliance (0221, docs/design/planning-funding.md). The model is the requirement,
// not the folder: who is responsible, for which campus, by when, with what filed against it and who reviewed it. Screens
// read server functions only. "Accepted" is a reviewer's decision about documentation. Nothing here says compliant.
import '../planning-style.js';
import { main, esc, day, money, rpc, sb, act, head, card, kpis, table, status, pill, bind, openDialog, closeDialog, formDialog, fileDocument, toast, stackOn } from '../ui.js';

const soft = async (p, d) => { try { const v = await p; return v ?? d; } catch { return d; } };
const go = (v, n) => `<a href="#/planning_funding/${v}">${n}</a>`;
const SAMPLE = pill('Sample data', 'warn');
const NOT_YOURS = 'Nothing here is assigned to you, and your role does not include Federal Programs.';
const LIMIT = 'A requirement is <b>accepted</b> when a reviewer in this district accepts its documentation. That is administrative completion. Whether the district met the law is for the agency or an auditor to decide.';
const q = k => decodeURIComponent((location.hash.split('?' + k + '=')[1] || '').split('&')[0]);
const tone = s => s === 'Accepted' ? 'ok' : s === 'Returned' ? 'bad' : s === 'Assigned' || s === 'In progress' ? '' : 'warn';
const st = r => `<span class="pill ${tone(r.status)}">${esc(r.status)}</span>` + (r.flag === 'Overdue' ? ' ' + pill('Overdue', 'bad') : r.flag === 'Due soon' ? ' ' + pill('Due soon', 'warn') : '');
const reqLink = (r, n) => go('evidence?requirement=' + encodeURIComponent(r.id), n);
const where = r => esc(r.unit_name || 'District');
const reqCols = extra => [{ h: 'Requirement', html: r => reqLink(r, `<b>${esc(r.name)}</b>`) + `<div class="muted small">${esc(r.topic)}${r.citation ? ' · ' + esc(r.citation) : ''}</div>` },
  { h: 'For', html: where }, ...(extra || []), { h: 'Responsible', k: 'responsible_name' }, { h: 'Due', v: r => day(r.due_on) }, { h: 'Files', num: true, k: 'files' }, { h: 'Status', html: st }];
const awardOptions = list => (list || []).map(a => ({ value: a.id, label: `${a.id}, ${a.name}, ${money(a.amount)}` }));
const who = list => (list || []).map(p => ({ value: p.id, label: p.name + (p.title ? ', ' + p.title : '') }));

async function openFile(path) {
  try { const { data, error } = await sb.storage.from('district-documents').createSignedUrl(path, 120); if (error) throw new Error(error.message); window.open(data.signedUrl, '_blank', 'noopener'); }
  catch (e) { toast(e.message || 'This file could not be opened.', 'bad'); }
}

async function oneRequirement(id) {
  const r = await soft(rpc('fp_requirement', { p_id: id }), null);
  if (!r) { main().innerHTML = head('Requirement', 'This requirement is not one you can open, or it does not exist. ' + go('evidence', 'Back to your list')); return; }
  const L = r.library_item, ev = r.evidence || [], hist = r.history || [], last = [...hist].reverse().find(h => h.became === 'Returned');
  main().innerHTML = head(r.name, `${esc(r.grant_name)} · ${where(r)} · ${st(r)} ${go('grants?grant=' + r.grant, 'The grant')}`,
      [r.can_work ? '<button id="file" class="primary">File a document</button>' : '', r.can_work && ev.length ? '<button id="submit">Submit for review</button>' : '',
       r.can_review ? '<button id="accept" class="primary">Accept</button> <button id="return">Return for correction</button>' : '',
       r.can_assign && !['Accepted', 'Archived'].includes(r.status) ? '<button id="assign">Assign</button> <button id="na">Not applicable</button> <button id="link">Link to the plan</button>' : ''].join(' ')) +
    (r.status === 'Returned' && last ? `<div class="banner bad"><b>Returned by ${esc(last.by || '')}.</b> ${esc(last.note || '')}</div>` : '') +
    (r.status === 'Not applicable' ? `<div class="banner"><b>Marked not applicable.</b> ${esc(r.not_applicable_reason || '')}</div>` : '') +
    card('What it asks', `<p>${esc(r.asks || 'The district added this requirement. It has no description yet.')}</p>` +
      (L ? `<p class="muted small"><b>${esc(L.item)}</b> of the ${esc(L.template_name)}, ${esc(L.version)}. ${pill(L.standing, 'warn')} This is the agency's guidance, read on ${day(L.source?.read_on)}. It is not the statute.
          ${r.citation ? `It cites ${esc(r.citation)}.` : 'It prints no section of the Act.'} ${L.law ? `<a href="${esc(L.law.url)}" target="_blank" rel="noopener">${esc(L.law.citation)}</a>, read ${day(L.law.read_on)}.` : 'The law it points to was not read for K12 Stack.'}</p>
        ${L.note ? `<p class="small"><b>Where the guide and the statute differ.</b> ${esc(L.note)}</p>` : ''}
        <p class="small"><b>Documentation the guide lists.</b> ${(L.evidence || []).map(esc).join('; ')}. The guide says a district may have other documentation, and that agency or audit staff decide whether it is enough.</p>
        ${L.not_applicable ? `<p class="small"><b>The only reason the guide accepts for "not applicable".</b> ${esc(L.not_applicable)}</p>` : ''}`
        : `<p class="muted small">Added by the district${r.citation ? `, citing ${esc(r.citation)}` : ''}. It is not from a published library.</p>`) +
      `<p class="small">Responsible: <b>${esc(r.responsible_name || 'no one yet')}</b>${r.due_on ? ` · due ${day(r.due_on)}` : ' · no due date'}${r.plan_link ? ` · supports ${go('plans?plan=' + r.plan_link.plan, esc(r.plan_link.plan_title))}: ${esc(r.plan_link.strategy || r.plan_link.objective)}` : ''}</p>`) +
    card('Documentation on file', table(ev, [{ h: 'File', html: e => `<b>${esc(e.title)}</b>${e.note ? `<div class="muted small">${esc(e.note)}</div>` : ''}${(e.also_answers || []).length ? `<div class="muted small">Also answers: ${e.also_answers.map(a => esc(a.name) + (a.unit_name && a.unit_name !== 'District' ? ' (' + esc(a.unit_name) + ')' : '')).join('; ')}</div>` : ''}` },
        { h: 'Dated', v: e => day(e.dated_on) }, { h: 'Filed', html: e => `${day(e.added_at)}<div class="muted small">${esc(e.added_by || '')}</div>` }, { h: 'Fingerprint', html: e => `<span class="small">${esc(e.sha256)}</span>` },
        { h: '', html: e => e.path ? `<button data-open="${esc(e.path)}">Open</button>` : '' }], { empty: 'Nothing filed yet.', search: false }) +
      '<p class="muted small">A file is stored once and linked wherever it answers a requirement. A newer file is added beside the older one; nothing filed is removed. Do not name a student in a title or a note.</p>') +
    card('History', table(hist, [{ h: 'When', v: h => day(h.at) }, { h: 'Who', k: 'by' }, { h: 'Change', html: h => h.was && h.was !== h.became ? `${esc(h.was)} → <b>${esc(h.became)}</b>` : `<b>${esc(h.became)}</b>` }, { h: 'Note', k: 'note' }], { search: false }));
  bind('[data-open]', 'click', (e, b) => openFile(b.dataset.open));
  bind('#file', 'click', () => formDialog('File a document', [
    { name: 'file', label: 'A new file', type: 'file', full: true },
    ...((r.my_files || []).length ? [{ name: 'doc', label: 'Or a file already on this grant', type: 'select', blank: 'Choose a file', options: r.my_files.map(f => ({ value: f.document, label: f.title })), full: true }] : []),
    { name: 'title', label: 'Title', full: true, help: 'Leave blank to use the file\'s name.' }, { name: 'dated_on', label: 'Date of the document', type: 'date' }, { name: 'note', label: 'Note', full: true }], 'File it',
    async f => { try {
      let doc = f.doc || null;
      if (f.file && f.file.name) doc = (await fileDocument(f.file, { title: f.title || f.file.name, kind: 'compliance_evidence' })).id;
      if (!doc) return toast('Choose a file.', 'bad');
      await act('fp_attach_evidence', { p_requirement: id, p_document: doc, p_title: f.title || null, p_note: f.note || null, p_dated_on: f.dated_on || null }, x => x.also_answers ? 'Filed. The same file answers ' + x.also_answers + ' other requirement' + (x.also_answers > 1 ? 's' : '') + '.' : 'Filed');
    } catch (err) { toast(err.message, 'bad'); } }, 'The same file can answer several requirements. It is stored once.'));
  bind('#submit', 'click', () => formDialog('Submit for review', [{ name: 'note', label: 'Note to the reviewer', full: true }], 'Submit', f => act('fp_submit', { p_requirement: id, p_note: f.note || null }, 'Submitted'),
    'Someone other than you reviews it. You can add a file again only if it is returned.'));
  bind('#accept', 'click', () => formDialog('Accept this documentation', [{ name: 'note', label: 'Note', full: true }], 'Accept', f => act('fp_review', { p_requirement: id, p_accept: true, p_note: f.note || null }, 'Accepted'),
    'You are accepting the documentation as this district\'s reviewer. It records your decision and your name. It is not a finding that the district met the law.'));
  bind('#return', 'click', () => formDialog('Return for correction', [{ name: 'note', label: 'What is missing or wrong', type: 'textarea', required: true, full: true }], 'Return it', f => act('fp_review', { p_requirement: id, p_accept: false, p_note: f.note }, 'Returned'),
    'The person who submitted it reads this.'));
  bind('#assign', 'click', () => formDialog('Assign this requirement', [{ name: 'responsible', label: 'Responsible', type: 'select', blank: 'No one yet', options: who(r.people), value: r.responsible || '' }, { name: 'due_on', label: 'Due', type: 'date', value: r.due_on || '' }], 'Save',
    f => act('fp_save_requirement', { p_grant: null, p_id: id, p_fields: { responsible: f.responsible || null, due_on: f.due_on || null } }, 'Saved'), 'The due date is the district\'s own. The guide sets none.'));
  bind('#na', 'click', () => formDialog('Mark not applicable', [{ name: 'reason', label: 'Reason', type: 'textarea', required: true, full: true, value: L?.not_applicable || '' }], 'Mark it', f => act('fp_mark_not_applicable', { p_requirement: id, p_reason: f.reason }, 'Marked'),
    L?.not_applicable ? 'The guide prints the only reason it accepts for this item. It is filled in above; confirm it is true of this district.' : 'The guide prints no "not applicable" reason for this item. The reason is the district\'s own and is kept with your name.'));
  bind('#link', 'click', () => formDialog('Link to the improvement plan', [{ name: 'objective', label: 'Objective this supports', type: 'select', blank: 'None', options: (r.objectives || []).map(o => ({ value: o.id, label: o.label })), full: true }], 'Save',
    f => act('fp_link_plan', { p_requirement: id, p_objective: f.objective || null, p_strategy: null }, 'Linked'), 'One record, not a copy: the plan stays where it is and this requirement points at it.'));
}

async function auditPackage(grant, unit) {
  const p = await soft(rpc('fp_audit_package', { p_grant: grant, p_unit: unit || null }), null);
  if (!p) return toast('The audit package is for Federal Programs staff.', 'bad');
  const rq = p.requirements || [], out = rq.filter(r => !['Accepted', 'Archived', 'Not applicable'].includes(r.status));
  openDialog('Audit package', `<div id="fppack"><h3>${esc(p.grant.name)}, ${esc(p.grant.school_year)}${p.unit_name ? ' · ' + esc(p.unit_name) : ''} ${p.grant.sample ? SAMPLE : ''}</h3>
    <p class="small">${esc(p.grant.program)}${p.grant.agency ? ' · ' + esc(p.grant.agency) : ''}${p.grant.identifier ? ' · ' + esc(p.grant.identifier) : ''}. Award as entered here: ${esc(money(p.grant.current))}. Made ${day(p.made_at)} by ${esc(p.made_by || '')}.</p>
    <p class="small"><b>${rq.length - out.length} of ${rq.length}</b> requirements are accepted or not applicable. <b>${out.length}</b> are outstanding${out.length ? ': ' + out.slice(0, 12).map(r => esc(r.name) + (r.unit_name !== 'District' ? ' (' + esc(r.unit_name) + ')' : '')).join('; ') + (out.length > 12 ? '; and more' : '') : ''}.</p>
    ${rq.map(r => `<div class="pf-row"><b>${esc(r.name)}</b> <span class="muted small">${esc(r.topic)}${r.citation ? ' · ' + esc(r.citation) : ''} · ${esc(r.unit_name)}</span> ${st(r)}
      ${r.not_applicable_reason ? `<div class="small">Not applicable: ${esc(r.not_applicable_reason)}</div>` : ''}
      ${(r.files || []).map(f => `<div class="small">${esc(f.title)}${f.dated_on ? ', dated ' + day(f.dated_on) : ''} · filed ${day(f.added_at)} by ${esc(f.added_by || '')} · SHA-256 ${esc(f.sha256)}</div>`).join('') || '<div class="muted small">No file.</div>'}
      ${r.reviewed_by ? `<div class="small">Reviewed by ${esc(r.reviewed_by)} on ${day(r.reviewed_at)}; submitted by ${esc(r.submitted_by || '')} on ${day(r.submitted_at)}.</div>` : ''}
      ${(r.history || []).filter(h => h.note).map(h => `<div class="muted small">${day(h.at)} ${esc(h.by || '')}: ${esc(h.became)}. ${esc(h.note)}</div>`).join('')}</div>`).join('')}
    <p class="muted small">This index lists what is on file and who decided what. It is not a finding of compliance.</p></div>
    <div class="formactions"><button type="button" class="ghost" id="fpclose">Close</button><button type="button" id="fpprint">Print</button><button class="primary" id="fpfiles">Download the list and its files</button></div>`, d => {
    d.querySelector('#fpfiles').addEventListener('click', async e => { const b = e.target; b.disabled = true; try { await (await import('../paper.js')).downloadPackage(grant, unit, t => (b.textContent = t)); closeDialog(); } catch (err) { toast(err.message, 'bad'); b.disabled = false; b.textContent = 'Download the list and its files'; } });
    d.querySelector('#fpclose').addEventListener('click', closeDialog); d.querySelector('#fpprint').addEventListener('click', () => window.print()); });
}

async function oneGrant(id) {
  const g = await soft(rpc('fp_grant', { p_id: id }), null);
  if (!g) { main().innerHTML = head('Grant', 'This grant is not one you can open, or it does not exist. ' + go('grants', 'All grants')); return; }
  const rq = g.requirements || [], live = rq.filter(r => !['Not applicable', 'Archived'].includes(r.status)), acc = live.filter(r => r.status === 'Accepted').length;
  const A = g.award_record, topics = [...new Set(rq.map(r => r.topic))], units = [...new Set(rq.map(r => r.unit_name || 'District'))], view = q('by') || 'topic';
  const groups = view === 'campus' ? units.map(u => [u, rq.filter(r => (r.unit_name || 'District') === u)]) : topics.map(t => [t, rq.filter(r => r.topic === t)]);
  main().innerHTML = head(g.name, `${esc(g.program)}, ${esc(g.school_year)}. ${g.sample ? SAMPLE : ''} ${status(g.status)} ${go('grants', 'All grants')}`,
      [g.can_manage ? '<button id="tmpl" class="primary">Turn on a compliance template</button> <button id="edit">Edit</button> <button id="alloc">Campus allocation</button>' + (A ? '' : ' <button id="amend">Amendment</button>') : '',
       g.can_assign ? '<button id="addreq">Add a requirement</button>' : '', g.office ? '<button id="pack">Audit package</button> <button id="files">Download the list and its files</button>' : ''].join(' ')) +
    kpis([{ label: 'Requirements', value: live.length, sub: `${rq.length - live.length} not applicable or archived` }, { label: 'Accepted', value: acc, tone: 'ok', sub: 'documentation accepted by a reviewer' },
      { label: 'Waiting for review', value: live.filter(r => ['Submitted', 'Resubmitted', 'Under review'].includes(r.status)).length, tone: 'warn' },
      { label: 'Overdue', value: live.filter(r => r.flag === 'Overdue').length, tone: live.some(r => r.flag === 'Overdue') ? 'bad' : 'ok' }]) +
    `<p class="muted small">${LIMIT}</p>` +
    card('The award', `<p class="small">${g.agency ? esc(g.agency) + ' · ' : ''}${g.identifier ? esc(g.identifier) + ' · ' : ''}${g.period_start ? day(g.period_start) + ' to ' + day(g.period_end) + ' · ' : ''}Responsible: <b>${esc(g.director_name || 'not set')}</b></p>
      ${g.office ? `<p>${A ? 'Award' : 'Award as entered here'}: <b>${esc(money(g.current))}</b>${(g.amendments || []).length ? ` (${esc(money(g.award))} and ${g.amendments.length} amendment${g.amendments.length > 1 ? 's' : ''})` : ''}.
        <span class="muted small">${A ? `From Business and Finance, award ${A.opens ? `<a href="#/business_office/grants?grant=${encodeURIComponent(A.id)}">${esc(A.id)}</a>` : esc(A.id)}: ${esc(A.funding_source || '')}${A.listing_number ? `, listing ${esc(A.listing_number)}` : ''}. Its budget, spending and draws are kept there.`
          : stackOn('business_office') ? `Business and Finance has not set this award up${(g.awards || []).length && g.can_manage ? ', or this record is not linked to it yet. <button class="linkbtn" id="linkaward">Link it to an award</button>' : ' yet. When it does, its number, period and amount come here by themselves.'}` : 'The award of record is kept in your finance program.'}</span></p>` : ''}
      ${g.restrictions ? `<p class="small"><b>Restrictions.</b> ${esc(g.restrictions)}</p>` : ''}` +
      ((g.allocations || []).length ? table(g.allocations, [{ h: 'Campus', k: 'unit_name' }, { h: 'Allocation, as entered', num: true, v: a => money(a.amount) }, { h: 'Note', k: 'note' }], { search: false }) : '')) +
    `<div class="tabs"><a class="btn ${view === 'topic' ? 'on' : ''}" href="#/planning_funding/grants?grant=${id}">By requirement area</a> <a class="btn ${view === 'campus' ? 'on' : ''}" href="#/planning_funding/grants?grant=${id}&by=campus">By campus</a></div>` +
    (rq.length ? groups.map(([name, list]) => card(`${name} <span class="muted small">${list.filter(r => r.status === 'Accepted').length} of ${list.filter(r => !['Not applicable', 'Archived'].includes(r.status)).length} accepted</span>`,
        table(list, view === 'campus' ? reqCols().filter(c => c.h !== 'For') : reqCols(), { search: false, limit: 200 }))).join('')
      : card('Requirements', `<div class="empty">No requirements yet. ${g.can_manage ? 'Turn on a compliance template, or add a requirement of the district\'s own.' : ''}</div>`));
  const fields = x => [{ name: 'grant_ref', label: 'Award in Business and Finance', type: 'select', blank: stackOn('business_office') ? 'Not set up there yet' : 'Business and Finance is off', options: awardOptions(x?.awards), value: x?.grant_ref || '', full: true, help: 'Its number, agency, period and amount come from there and are not typed here.' }, { name: 'name', label: 'Name', required: true, value: x?.name, full: true }, { name: 'program', label: 'Program', required: true, value: x?.program || 'Title I, Part A' }, { name: 'school_year', label: 'School year', required: true, value: x?.school_year, placeholder: '2026-27' },
    ...(x?.grant_ref ? [] : [{ name: 'agency', label: 'Awarding agency', value: x?.agency }, { name: 'identifier', label: 'Award or application number', value: x?.identifier }, { name: 'period_start', label: 'Period starts', type: 'date', value: x?.period_start }, { name: 'period_end', label: 'Period ends', type: 'date', value: x?.period_end },
    { name: 'award', label: 'Award, as entered', type: 'number', step: '0.01', min: 0, value: x?.award }]),
    { name: 'director', label: 'Responsible administrator', type: 'select', blank: 'Not set', options: who(g.people), value: x?.director || '' }, { name: 'restrictions', label: 'Restrictions', type: 'textarea', full: true, value: x?.restrictions }];
  bind('#edit', 'click', () => formDialog('Edit the grant', fields(g), 'Save', f => act('fp_save_grant', { p_id: id, p_fields: f }, 'Saved'), A ? 'The number, agency, period and amount come from Business and Finance.' : 'The amount is what you enter until Business and Finance sets the award up. Choose the award once it has.'));
  bind('#linkaward', 'click', () => formDialog('Link this record to its award', [{ name: 'grant_ref', label: 'Award in Business and Finance', type: 'select', required: true, blank: 'Choose an award', options: awardOptions(g.awards), full: true }], 'Link them',
    f => act('fp_save_grant', { p_id: id, p_fields: { grant_ref: f.grant_ref } }, 'Linked. The two are one grant now.'), 'This record takes the award\'s number, agency, period and amount. What was entered here before is kept in the list of amendments.'));
  bind('#files', 'click', async (e, b) => { const was = b.textContent; b.disabled = true; try { await (await import('../paper.js')).downloadPackage(id, null, t => (b.textContent = t)); } catch (err) { toast(err.message, 'bad'); } b.disabled = false; b.textContent = was; });
  bind('#amend', 'click', () => formDialog('Record an amendment', [{ name: 'on', label: 'Date', type: 'date', required: true }, { name: 'change', label: 'Change to the award (use a minus sign for a decrease)', type: 'number', step: '0.01', required: true }, { name: 'note', label: 'Note', full: true }], 'Record',
    f => act('fp_add_amendment', { p_grant: id, p_on: f.on, p_change: f.change, p_note: f.note || null }, 'Recorded'), 'An amendment is added. Earlier amounts are kept.'));
  bind('#alloc', 'click', () => formDialog('Campus allocation', [{ name: 'unit', label: 'Campus', type: 'select', options: (g.units || []).map(u => ({ value: u.id, label: u.name })), required: true }, { name: 'amount', label: 'Allocation', type: 'number', step: '0.01', min: 0, required: true }, { name: 'note', label: 'Note', full: true }], 'Save',
    f => act('fp_set_allocation', { p_grant: id, p_unit: f.unit, p_amount: f.amount, p_note: f.note || null }, 'Saved'), 'Entered by a person. The system does not rank campuses or work out an allocation.'));
  bind('#addreq', 'click', () => formDialog('Add a requirement', [{ name: 'name', label: 'Name', required: true, full: true }, { name: 'topic', label: 'Area', value: 'Added by the district' }, { name: 'citation', label: 'Citation, if any', help: 'Write it as the source prints it.' },
    { name: 'asks', label: 'What it asks', type: 'textarea', full: true }, { name: 'unit', label: 'Campus', type: 'select', blank: 'District', options: (g.units || []).map(u => ({ value: u.id, label: u.name })) },
    { name: 'responsible', label: 'Responsible', type: 'select', blank: 'No one yet', options: who(g.people) }, { name: 'due_on', label: 'Due', type: 'date' }], 'Add',
    f => act('fp_save_requirement', { p_grant: id, p_id: null, p_fields: f }, 'Added'), 'This is the district\'s own requirement. It is shown as added by the district, not as part of a published library.'));
  bind('#pack', 'click', () => view === 'campus' && (g.units || []).length ? formDialog('Audit package', [{ name: 'unit', label: 'For', type: 'select', blank: 'The whole grant', options: g.units.filter(u => units.includes(u.name)).map(u => ({ value: u.id, label: u.name })) }], 'Open', f => { closeDialog(); auditPackage(id, f.unit); }) : auditPackage(id, null));
  bind('#tmpl', 'click', () => { const T = g.templates || [], campuses = g.units || [];
    openDialog('Turn on a compliance template', `<form id="fptmpl">${T.map((t, i) => `<label class="pf-row"><input type="radio" name="t" value="${esc(t.id)}" ${i ? '' : 'checked'}> <b>${esc(t.name)}</b> <span class="muted small">${esc(t.version)} · ${esc(t.standing)} · ${t.items} items, ${t.campus_items} of them for each campus</span></label>`).join('')}
      <p class="muted small">This is the agency's guidance, not the statute. It calls its items a selection, not a full list. Turning it on makes one requirement for each district item and one for each campus you tick. Nothing is made twice.</p>
      <p><b>Campuses this grant serves</b></p><div class="pf-pick">${campuses.map(u => `<label><input type="checkbox" name="u" value="${esc(u.id)}"><span>${esc(u.name)}</span></label>`).join('')}</div>
      <div class="grid2"><label>Due date for all of them<input type="date" name="due"></label></div>
      <p class="muted small">A campus requirement goes to the campus's leader, a district one to the grant's administrator. Change any of them afterwards. The due date is the district's own.</p>
      <div class="formactions"><button type="button" class="ghost" id="fpcancel">Cancel</button><button class="primary">Turn it on</button></div></form>`, d => {
      d.querySelector('#fpcancel').addEventListener('click', closeDialog);
      d.querySelector('#fptmpl').addEventListener('submit', ev => { ev.preventDefault(); const fd = new FormData(ev.target);
        act('fp_activate_template', { p_grant: id, p_template: fd.get('t'), p_units: fd.getAll('u'), p_due_on: fd.get('due') || null, p_responsible: null }, x => `${x.made} requirement${x.made === 1 ? '' : 's'} made`); }); }); });
}

const pages = {
  async Compliance() {
    const o = await soft(rpc('fp_overview'), null);
    if (!o || (!o.office && !o.total)) { main().innerHTML = head('Grant compliance', NOT_YOURS); return; }
    const pct = (a, n) => n ? `<div class="pf-meter"><span style="width:${Math.round(100 * a / n)}%"></span></div><span class="muted small">${a} of ${n} accepted</span>` : '';
    main().innerHTML = head('Grant compliance', `Each requirement, who is responsible, what is on file and who reviewed it. ${o.sample ? SAMPLE + ' These grants, names and files are made up for the demo.' : ''}`,
        o.can_manage ? '<a class="btn primary" href="#/planning_funding/grants">Grants</a>' : '') +
      kpis([{ label: 'Requirements', value: go('grants', o.total), sub: `${o.not_applicable} more marked not applicable` }, { label: 'Accepted', value: go('grants', o.accepted), tone: 'ok', sub: 'documentation accepted by a reviewer' },
        { label: 'Waiting for review', value: go('evidence', o.waiting), tone: o.waiting ? 'warn' : 'ok' }, { label: 'Returned for correction', value: go('evidence', o.returned), tone: o.returned ? 'bad' : 'ok' },
        { label: 'Overdue', value: go('grants', o.overdue), tone: o.overdue ? 'bad' : 'ok', sub: 'open past the district\'s due date' }, { label: 'Due soon', value: go('grants', o.due_soon), tone: o.due_soon ? 'warn' : 'ok' }]) +
      `<p class="muted small">${LIMIT}</p>` +
      card('Needs attention', table(o.attention || [], reqCols([{ h: 'Grant', k: 'grant_name' }]), { empty: 'Nothing is waiting, returned, overdue or due soon.', search: false })) +
      card('By grant', table(o.by_grant || [], [{ h: 'Grant', html: g => go('grants?grant=' + g.grant, `<b>${esc(g.name)}</b>`) + `<div class="muted small">${esc(g.program)}</div>` }, { h: 'Documentation', html: g => pct(g.accepted, g.total) },
        { h: 'Waiting', num: true, k: 'waiting' }, { h: 'Overdue', num: true, k: 'overdue' }], { search: false })) +
      card('By campus', table(o.by_campus || [], [{ h: 'For', v: c => c.unit_name || 'District' }, { h: 'Documentation', html: c => pct(c.accepted, c.total) }, { h: 'Waiting', num: true, k: 'waiting' }, { h: 'Overdue', num: true, k: 'overdue' }], { search: false }));
  },

  async Grants() {
    const id = q('grant'); if (id) return oneGrant(id);
    const o = await soft(rpc('fp_grant_list'), null);
    if (!o || (!o.can_manage && !(o.grants || []).length)) { main().innerHTML = head('Grants', NOT_YOURS); return; }
    main().innerHTML = head('Grants', `The compliance record of each grant. The award, its budget and its spending are kept in ${stackOn('business_office') ? 'Business and Finance' : 'your finance program'}.`, o.can_manage ? '<button id="new" class="primary">Add a grant</button>' : '') +
      ((o.awards || []).length ? card('Awards with no grant record yet', table(o.awards, [{ h: 'Award, from Business and Finance', html: a => `<b>${esc(a.id)}</b> ${esc(a.name)}<div class="muted small">${[a.agency, a.award_number].filter(Boolean).map(esc).join(' · ')}</div>` },
        { h: 'Period', html: a => `${day(a.period_start)} to ${day(a.period_end)}` }, { h: 'Amount', num: true, v: a => money(a.amount) }, { h: '', html: a => `<button class="primary" data-start="${esc(a.id)}">Start the grant record</button>` }], { search: false })) : '') +
      card('Grants', table(o.grants || [], [{ h: 'Grant', html: g => go('grants?grant=' + g.id, `<b>${esc(g.name)}</b>`) + (g.sample ? ' ' + SAMPLE : '') + `<div class="muted small">${esc(g.program)}</div>` }, { h: 'Year', k: 'school_year' },
        { h: 'Responsible', k: 'director_name' }, { h: 'Award', num: true, html: g => g.current == null ? '' : `${esc(money(g.current))}<div class="muted small">${g.grant_ref ? esc(g.grant_ref) : 'as entered'}</div>` }, { h: 'Accepted', num: true, v: g => `${g.accepted} of ${g.requirements}` }, { h: 'Status', html: g => status(g.status) }],
        { empty: 'No grants yet.', search: false }));
    const start = (fields, note) => formDialog('Add a grant', fields, 'Add', async f => { const r = await act('fp_save_grant', { p_id: null, p_fields: f }, 'Added'); if (r?.id) location.hash = '#/planning_funding/grants?grant=' + r.id; }, note);
    bind('[data-start]', 'click', (e, b) => { const a = o.awards.find(x => x.id === b.dataset.start); start([{ name: 'grant_ref', label: 'Award in Business and Finance', type: 'select', options: awardOptions([a]), value: a.id, full: true }, { name: 'name', label: 'Name', required: true, full: true, value: a.name },
      { name: 'program', label: 'Program', required: true, value: 'Title I, Part A' }, { name: 'school_year', label: 'School year', required: true, value: o.this_year }, { name: 'director', label: 'Responsible administrator', type: 'select', blank: 'Not set', options: who(o.people) }],
      'The number, agency, period and amount come from Business and Finance.'); });
    bind('#new', 'click', () => start([{ name: 'name', label: 'Name', required: true, full: true }, { name: 'program', label: 'Program', required: true, value: 'Title I, Part A' }, { name: 'school_year', label: 'School year', required: true, value: o.this_year },
      { name: 'agency', label: 'Awarding agency' }, { name: 'identifier', label: 'Award or application number' }, { name: 'award', label: 'Award, as entered', type: 'number', step: '0.01', min: 0 },
      { name: 'director', label: 'Responsible administrator', type: 'select', blank: 'Not set', options: who(o.people) }],
      (o.awards || []).length ? 'If Business and Finance already has the award, close this and start from the award instead: nothing about it is typed again.' : 'Business and Finance is offered this record when it sets the award up, and the two become one grant.'));
  },

  async Evidence() {
    const id = q('requirement'); if (id) return oneRequirement(id);
    const o = await soft(rpc('fp_my_evidence'), null);
    if (!o) { main().innerHTML = head('Evidence', NOT_YOURS); return; }
    const mine = o.mine || [], open = mine.filter(r => ['Assigned', 'In progress', 'Returned'].includes(r.status));
    main().innerHTML = head('Evidence', `What is assigned to you or to the campus you lead, and what waits for your review. ${o.sample ? SAMPLE : ''}`) +
      ((o.to_review || []).length ? card('Waiting for your review', table(o.to_review, reqCols([{ h: 'Grant', k: 'grant_name' }]), { search: false })) : '') +
      card(`Yours to document <span class="muted small">${open.length} open</span>`, table(mine, reqCols([{ h: 'Grant', k: 'grant_name' }]), { empty: 'Nothing is assigned to you.', limit: 200 })) +
      `<p class="muted small">Open a requirement to see what it asks, file a document and submit it. ${LIMIT}</p>`;
  },

  async 'Requirement library'() {
    const o = await soft(rpc('fp_library_overview'), null);
    if (!o) { main().innerHTML = head('Requirement library', NOT_YOURS); return; }
    const items = o.items || [], topics = [...new Set(items.map(i => i.topic))], t0 = items[0];
    main().innerHTML = head('Requirement library', 'The published compliance items K12 Stack holds, each with its source, its standing and the day it was read. A district cannot change them; it adds requirements of its own on a grant.') +
      (t0 ? `<p class="small"><b>${esc(t0.template_name)}</b>, ${esc(t0.version)}. ${pill(t0.standing, 'warn')} ${items.length} items. The guide calls them a selection, not a full list, and says agency or audit staff decide whether documentation is enough.
        A newer version is added beside this one. Nothing here is overwritten.</p>` : '') +
      topics.map(t => card(t, items.filter(i => i.topic === t).map(i => `<div class="pf-law"><div><b>${esc(i.item)}</b><small>${esc(i.level)}</small></div>
        <div><b>${esc(i.name)}</b><div>${esc(i.asks)}</div><small>${i.citation ? 'The guide cites ' + esc(i.citation) + '. ' : 'The guide prints no section. '}${i.law ? `<a href="${esc(i.law_url)}" target="_blank" rel="noopener">${esc(i.law)}</a>` : 'The law it points to was not read.'}</small>
        ${i.note ? `<small><b>Note.</b> ${esc(i.note)}</small>` : ''}${i.not_applicable ? `<small><b>Not applicable only if:</b> ${esc(i.not_applicable)}</small>` : ''}</div>
        <div class="muted small">${i.in_use ? i.in_use + ' in use' : ''}</div></div>`).join(''))).join('') +
      card('Sources read', table(o.sources || [], [{ h: 'Source', html: s => `<a href="${esc(s.url)}" target="_blank" rel="noopener"><b>${esc(s.citation)}</b></a><div class="muted small">${esc(s.title)}</div>` }, { h: 'Standing', html: s => pill(s.kind, s.kind === 'Statute' || s.kind === 'Regulation' ? '' : 'warn') },
        { h: 'Read', v: s => day(s.read_on) }, { h: 'What was read', html: s => `<span class="small">${esc(s.read || '')}</span>` }], { search: false }) +
        '<p class="muted small">Not read, so nothing is built on them: the rest of the guide (Title II onward), 20 U.S.C. 7901 (maintenance of effort), ESEA section 1119, the McKinney-Vento Act, the Title I, Part A Program Guide, and the rest of 2 CFR part 200.</p>');
  },
};
export default pages;
