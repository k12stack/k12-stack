// Elevate Stack, phases 2 and 3 (0186, 0187): educator appraisal and professional growth as the district's record of
// instructional practice. Frameworks are data with versions; a State framework is adopted from a library and approved
// with the district's governance record; coaching visits stay apart from appraisal; evidence sits under dimensions
// without being copied; a rating is the assigned appraiser's judgment with its reason; the employee sees and answers.
// The screens hold no rubric, no day count and no score, and decide nothing. No model is used.
import { districtIso, nowBox } from '../today.js';
import { main, esc, day, when, num, rpc, act, head, card, kpis, table, pill, bind, formDialog as uiFormDialog, toast, noAccess, belongsTo } from '../ui.js';
import { addNeed } from './elevate-growth.js';
import { sharedPage } from '../shared-screen.js';
import { visitFormCard, bindVisitForm } from '../elevate-walk.js';
import { yearCards, bindYear, visitHelp, trackingPage, visitFilesCard, bindVisitFiles } from './elevate-year.js';

// Students are never named in an evaluation (owner decision, 0207): every box someone writes about a teacher says so.
const NO_NAMES = 'Never name a student. Write "a student".';
const RECORD_FIELDS = new Set(['names', 'description', 'expected', 'note']);
const formDialog = (title, fields, ...rest) => uiFormDialog(title, (fields || []).map(f => f.type === 'textarea' && !RECORD_FIELDS.has(f.name)
  ? { ...f, help: f.help ? `${f.help} ${/name students|student/i.test(f.help) ? '' : NO_NAMES}`.trim() : NO_NAMES } : f), ...rest);

const soft = async (p, d) => { try { const v = await p; return v ?? d; } catch { return d; } };
const SAMPLE = pill('Sample data', 'warn');
const qp = () => new URLSearchParams(location.hash.split('?')[1] || '');
const here = (view, params) => { const s = new URLSearchParams(params).toString(); return `#/elevate/${view}${s ? '?' + s : ''}`; };
const plural = (n, one, many) => `${num(n)} ${n === 1 ? one : many}`;
const nowLocal = () => nowBox();
const iso = v => v ? districtIso(v) : '';
const ETONE = { Assigned: 'warn', 'In progress': '', 'Summative shared': 'warn', Acknowledged: 'ok', Closed: 'ok' };
const FTONE = { Draft: 'warn', Active: 'ok', Retired: '' };
const FLABEL = { Draft: 'Draft', Active: 'Approved', Retired: 'Retired' };
const STONE = { 'In effect': 'ok', Proposed: 'warn', Guidance: '', Pilot: 'warn' };
const SOURCES = ['Conference', 'Student work', 'Assessment data', 'Other documentation'];
const GOAL_KINDS = ['Professional growth', 'Student growth'];
const CONFERENCES = ['Goal setting', 'Pre-conference', 'Pre-evaluation', 'Post-conference', 'Mid-year', 'End of year', 'Other'];
const PRIORITY_KINDS = ['Instructional priority', 'Instructional model', 'Curriculum expectation', 'Campus improvement priority', 'District strategic goal'];
const FEEDBACK = [['observed', 'What was observed', 'What the teacher and the students said and did. No names of students.'], ['shows', 'What the evidence shows', ''], ['matters', 'Why it matters for students', ''],
  ['working', 'What is working well', ''], ['improve', 'What could be improved', ''], ['support', 'The action or support that fits', 'What you or the district will do, not only what the teacher should do.'],
  ['review_plan', 'How progress will be looked at', '']];
const purpose = o => o.purpose === 'Formal appraisal' ? pill('Formal appraisal', '') : o.in_appraisal ? pill('Coaching, marked as appraisal evidence', 'warn') : pill('Formative coaching', 'ok');
const notYours = title => noAccess(title, belongsTo('Educator Effectiveness'), `<p><a href="${here('overview')}">Elevate overview</a></p>`);
const dimOptions = dims => dims.map(d => ({ value: d.code, label: `${d.code} ${d.name}` }));

// ------------------------------------------------------------------ one appraisal
function goalsCard(o, open) {
  const me = o.role, can = open && (me === 'employee' || me === 'appraiser');
  return card('Goals', table(o.goals, [{ h: 'Goal', html: g => `<b>${esc(g.kind)}</b><div>${esc(g.statement)}</div>${g.measure ? `<div class="small muted">Measured by: ${esc(g.measure)}</div>` : ''}${g.reflection ? `<div class="small"><b>Reflection:</b> ${esc(g.reflection)}</div>` : ''}` },
      { h: 'Status', html: g => pill(g.status === 'Draft' ? 'Waiting to be agreed' : g.status, g.status === 'Draft' ? 'warn' : g.status === 'Not met' ? 'bad' : 'ok') + (g.by ? `<div class="small muted">Written by ${esc(g.by)}</div>` : '') },
      { h: '', html: g => !can ? '' : me === 'appraiser' ? (g.status === 'Draft' ? `<button class="ghost" data-agree="${esc(g.id)}">Agree</button>` : g.status === 'Agreed' ? `<button class="ghost" data-outcome="${esc(g.id)}">Record outcome</button>` : '')
          + (g.status === 'Agreed' ? ` <button class="ghost" data-plan="${esc(g.id)}">Add to growth plan</button>` : '')
          : `<button class="ghost" data-reflect="${esc(g.id)}">${g.reflection ? 'Change reflection' : 'Add reflection'}</button>${g.status === 'Agreed' ? ` <button class="ghost" data-plan="${esc(g.id)}">Add to growth plan</button>` : ''}` }], { search: false, empty: 'No goals yet. The employee and the appraiser write them together.' }) +
    '<p class="small muted">A professional growth goal is about the educator\'s own practice. A student growth goal is about how far students move from where they started. They are different things and are kept apart.' + (o.kind === 'Principal' ? ' A principal\'s goals are about their own practice or the campus; at least one is about practice (19 TAC 150.1022(c)).' : '') + '</p>',
    can ? '<button class="ghost" id="goal">Write a goal</button>' : '');
}

function dimensionRows(o, open) {
  const appraiser = o.role === 'appraiser';
  return (o.domains || []).map(d => card(`${d.code}. ${d.name}`, table(d.dimensions, [
    { h: 'Dimension', html: m => `<b>${esc(m.code)} ${esc(m.name)}</b>${m.applies_note ? `<div class="small muted">${esc(m.applies_note)}</div>` : ''}
        ${(m.priorities || []).map(p => `<div class="small">${pill('District context', '')} ${esc(p)}</div>`).join('')}` },
    { h: 'Evidence filed here', html: m => (m.evidence || []).length ? m.evidence.map(v => `<div class="small" style="margin-bottom:.4rem">${pill(v.source, '')} ${v.draft ? pill('On a draft visit', 'warn') : v.counts ? '' : pill('Coaching only', 'ok')}
          ${esc(v.body)} <span class="muted">${esc(day(v.noted_at))}${(v.also || []).length ? `. Also under ${esc(v.also.join(', '))}` : ''}</span>${v.visit ? ` <a href="${here('visits', { o: v.visit })}">visit</a>` : ''}</div>`).join('')
        : '<span class="small muted">Nothing filed yet.</span>' },
    { h: 'Rating', html: m => m.rating ? `${m.rating.not_applicable ? pill('Does not apply', '') : pill(m.rating.level, '')}<div class="small">${esc(m.rating.rationale)}</div>`
        : `<span class="small muted">${appraiser || ['Summative shared', 'Acknowledged', 'Closed'].includes(o.status) ? 'Not rated' : 'Shown when the summative is shared'}</span>` },
    { h: '', html: m => appraiser && open ? `<button class="ghost" data-rate="${esc(m.code)}">${m.rating ? 'Change' : 'Rate'}</button>` : '' }], { search: false })) ).join('');
}

async function evaluationPage(id, back) {
  const o = await soft(rpc('elevate_evaluation', { p_id: id }), null);
  if (!o || o.allowed === false) return notYours('Appraisal');
  if (o.role === 'tracker') return trackingPage(o, back);
  const me = o.role, fw = o.framework, levels = fw.levels || [], dims = (o.domains || []).flatMap(d => d.dimensions);
  const open = ['Assigned', 'In progress'].includes(o.status), live = o.status !== 'Closed';
  const actions = [me === 'appraiser' && open ? `<a class="btn" href="${here('visits', { new: id })}">Record a visit</a>` : '',
    me === 'appraiser' && open ? '<button class="ghost" id="summative">Share the summative</button>' : '',
    me === 'appraiser' && ['Summative shared', 'Acknowledged'].includes(o.status) ? '<button class="ghost" id="close">Close the appraisal</button>' : '',
    me === 'employee' && o.status === 'Summative shared' ? '<button class="primary" id="ack">Acknowledge receipt</button>' : '', `<a class="btn" href="${back}">Back</a>`].join(' ');
  main().innerHTML = head(me === 'employee' ? `My appraisal, ${o.cycle}` : `${o.employee}, ${o.cycle}`,
      `${pill(o.status, ETONE[o.status] || '')} ${o.sample ? SAMPLE : ''} ${esc(o.role_label || '')}${o.campus ? `, ${esc(o.campus)}` : ''}. Appraiser: <b>${esc(o.appraiser)}</b>.`, actions) +
    card('The framework', `<p><b>${esc(fw.name)}</b> (${esc(fw.short)}), version <b>${esc(fw.version)}</b>. ${fw.rubric_url ? `<a href="${esc(fw.rubric_url)}" target="_blank" rel="noopener">The published rubric</a>` : ''}</p>
      <p class="small muted">This appraisal keeps this version from start to finish. Fingerprint of the approved framework: <code>${esc((fw.fingerprint || '').slice(0, 16))}</code>. Levels, highest first: ${esc(levels.map(l => l.name).join(', '))}.</p>`) +
    card('Where it stands', table(o.steps, [{ h: 'Step', v: s => s.step }, { h: 'Who', v: s => s.who }, { h: '', html: s => pill(s.done ? 'Done' : 'Not yet', s.done ? 'ok' : 'warn') }, { h: 'Detail', v: s => s.detail }], { search: false }) +
      `<p class="small muted">${esc(o.note)}</p>`) +
    yearCards(o) +
    goalsCard(o, open) +
    card('Visits', table(o.visits, [{ h: 'Visit', html: v => `<a href="${here('visits', { o: v.id })}"><b>${esc(v.kind)}</b></a> <span class="small muted">${esc(when(v.started_at))}, by ${esc(v.observer)}</span>` },
        { h: 'For', html: v => purpose(v) + (v.in_appraisal_reason ? `<div class="small muted">${esc(v.in_appraisal_reason)}</div>` : '') },
        { h: '', html: v => v.status === 'Draft' ? pill('Draft, not shared', 'warn') : `<span class="small muted">Shared ${esc(day(v.shared_at))}</span>` }], { search: false, empty: 'No visit has been shared yet.' }) +
      '<p class="small muted">A coaching visit is for growth and is not appraisal evidence unless the district allows it and the appraiser marks that one visit, with a reason shown here.</p>') +
    card('Conferences', table(o.conferences, [{ h: 'Conference', v: k => k.kind }, { h: 'When', html: k => k.held_at ? `Held ${esc(day(k.held_at))}` : `${pill('Scheduled', 'warn')} ${esc(when(k.scheduled_at))}` },
        { h: 'Notes', v: k => k.notes || '' }, { h: '', html: k => me === 'appraiser' && live && !k.held_at ? `<button class="ghost" data-held="${esc(k.id)}">Record as held</button>` : '' }], { search: false, empty: 'No conference is recorded.' }),
      me === 'appraiser' && live ? '<button class="ghost" id="conf">Add a conference</button>' : '') +
    `<div class="pagehead"><div><h2>Evidence, by dimension</h2><p class="lead">Each piece of evidence is kept once and can sit under several dimensions. ${me === 'employee' ? 'You see everything a rating may rest on.' : ''}</p></div>
      <div class="actions">${live && (me === 'employee' || me === 'appraiser') ? `<button class="ghost" id="evidence">${me === 'employee' ? 'Add my evidence' : 'Add evidence'}</button>` : ''}</div></div>` +
    dimensionRows(o, open) +
    ((o.unfiled || []).length ? card('Evidence not filed under a dimension', table(o.unfiled, [{ h: 'Evidence', html: v => `${pill(v.source, '')} ${esc(v.body)} <span class="small muted">${esc(day(v.noted_at))}</span>` },
        { h: '', html: v => open && (v.mine || me === 'appraiser') ? `<button class="ghost" data-file="${esc(v.id)}">File under a dimension</button>` : '' }], { search: false })) : '') +
    card(me === 'employee' ? 'My answers' : 'The employee\'s answers', table(o.responses, [{ h: 'When', v: r => when(r.at) }, { h: 'Answer', html: r => `${esc(r.body)}${r.visit ? ` <a class="small" href="${here('visits', { o: r.visit })}">on a visit</a>` : ''}` }],
        { search: false, empty: 'No answer has been written.' }) + '<p class="small muted">An answer is kept exactly as written and is part of the record.</p>',
      me === 'employee' && live ? '<button class="ghost" id="answer">Write an answer</button>' : '') +
    card('History', table(o.history, [{ h: 'When', v: h => when(h.at) }, { h: 'What', html: h => `<b>${esc(h.kind)}</b> <span class="small">${esc(h.detail)}</span>` }, { h: 'By', v: h => h.by || '' }], { search: false, limit: 30 }) +
      '<p class="small muted">The history only grows. No entry is edited or removed.</p>');

  bindYear(o, id);
  bind('#goal', 'click', () => formDialog('Write a goal', [{ name: 'kind', label: 'Kind of goal', type: 'select', required: true, options: o.kind === 'Principal' ? ['Principal practice', 'Campus goal'] : GOAL_KINDS },
      { name: 'statement', label: 'The goal', type: 'textarea', required: true, full: true }, { name: 'measure', label: 'How progress will be seen', full: true }], 'Save the goal',
    v => act('elevate_goal_save', { p_id: null, p_fields: { ...v, evaluation: id } }, 'Saved. It waits for the appraiser to agree it.')));
  bind('[data-agree]', 'click', (e, b) => act('elevate_goal_save', { p_id: b.dataset.agree, p_fields: { status: 'Agreed' } }, 'Agreed under your name.'));
  bind('[data-plan]', 'click', (e, b) => { const g = o.goals.find(x => x.id === b.dataset.plan);
    addNeed({ employee: o.employee_id, goal: g.id, need: g.statement, dims: dims.map(m => ({ code: m.code, name: m.name })) }, () => { location.hash = here('growth-plan', o.role === 'employee' ? {} : { p: o.employee_id }); }); });
  bind('[data-outcome]', 'click', (e, b) => formDialog('Record the outcome of this goal', [{ name: 'status', label: 'Outcome', type: 'select', required: true, blank: 'Choose', options: ['Met', 'Partly met', 'Not met'] }], 'Record',
    v => act('elevate_goal_save', { p_id: b.dataset.outcome, p_fields: v }, 'Recorded under your name.'), 'This is your judgment, made with the employee, from the evidence. It is not calculated.'));
  bind('[data-reflect]', 'click', (e, b) => { const g = o.goals.find(x => x.id === b.dataset.reflect);
    formDialog('My reflection on this goal', [{ name: 'reflection', label: 'Reflection', type: 'textarea', full: true, required: true, value: g.reflection || '' }], 'Save', v => act('elevate_goal_save', { p_id: g.id, p_fields: v }, 'Saved.')); });
  bind('#conf', 'click', () => formDialog('Add a conference', [{ name: 'kind', label: 'Conference', type: 'select', required: true, options: CONFERENCES },
      { name: 'observation', label: 'For a post-conference: the formal observation it follows', type: 'select', blank: 'Not a post-conference',
        options: (o.visits || []).filter(v => v.kind === 'Formal observation' && v.status === 'Shared').map(v => ({ value: v.id, label: `Formal observation of ${day(v.started_at)}` })) },
      { name: 'scheduled_at', label: 'Scheduled for', type: 'datetime-local' }, { name: 'held_at', label: 'Or, already held on', type: 'datetime-local' }, { name: 'notes', label: 'Notes the employee can read', type: 'textarea', full: true }], 'Save',
    v => act('elevate_conference_save', { p_id: null, p_fields: { ...v, observation: v.observation || null, evaluation: id, scheduled_at: iso(v.scheduled_at), held_at: iso(v.held_at) } }, 'Saved.'),
    o.rulebook === 'T-TESS' ? 'Under T-TESS a post-conference is held within 10 working days of the observation (19 TAC 150.1003(b)(5)); its date shows under "Dates the rules set".' : 'Which conferences your district holds, and by when, come from the adopted rule and district policy.'));
  bind('[data-held]', 'click', (e, b) => formDialog('Record the conference as held', [{ name: 'held_at', label: 'Held on', type: 'datetime-local', required: true, value: nowLocal() }, { name: 'notes', label: 'Notes the employee can read', type: 'textarea', full: true }], 'Record',
    v => act('elevate_conference_save', { p_id: b.dataset.held, p_fields: { held_at: iso(v.held_at), notes: v.notes } }, 'Recorded.')));
  bind('#evidence', 'click', () => formDialog(me === 'employee' ? 'Add my evidence' : 'Add evidence', [
      ...(me === 'employee' ? [] : [{ name: 'source', label: 'Where it comes from', type: 'select', required: true, options: SOURCES, help: 'What you saw in a classroom goes on a visit instead.' }]),
      { name: 'body', label: 'The evidence', type: 'textarea', required: true, full: true, help: 'Describe it. Never name a student: write "a student".' },
      { name: 'code', label: 'File under', type: 'select', blank: 'Not yet filed', options: dimOptions(dims) },
      ...(me === 'employee' ? [] : [{ name: 'learned_on', label: 'When you learned of it, if earlier than today', type: 'date', help: 'Documentation that will affect the summative is shared within 10 working days of learning of it (19 TAC 150.1003(b)(6)).' }])], 'Add',
    v => act('elevate_evidence_add', { p_fields: { evaluation: id, source: v.source, body: v.body, codes: v.code ? [v.code] : [], learned_on: v.learned_on || null } }, 'Added. It is kept as written.'),
    me === 'employee' ? 'This is marked as provided by you. Your appraiser sees it, and it may be filed under more dimensions.' : 'The employee sees this evidence.'));
  bind('[data-file]', 'click', (e, b) => formDialog('File under a dimension', [{ name: 'code', label: 'Dimension', type: 'select', required: true, blank: 'Choose', options: dimOptions(dims) }], 'File',
    v => act('elevate_evidence_tag', { p_evidence: b.dataset.file, p_code: v.code, p_on: true }, 'Filed. The evidence itself was not copied.')));
  bind('[data-rate]', 'click', (e, b) => { const m = dims.find(x => x.code === b.dataset.rate), n = (m.evidence || []).filter(v => v.counts).length;
    formDialog(`${m.code} ${m.name}`, [{ name: 'rank', label: 'Performance level', type: 'select', required: !m.applies_note, blank: m.applies_note ? 'Does not apply to this teacher' : 'Choose', value: m.rating?.rank ? String(m.rating.rank) : '',
          options: levels.map(l => ({ value: String(l.rank), label: l.name })) },
        { name: 'rationale', label: 'The reason, pointing at the evidence', type: 'textarea', required: true, full: true, value: m.rating?.rationale || '' }], 'Record my rating',
      v => act('elevate_rate', { p_evaluation: id, p_code: m.code, p_rank: v.rank ? Number(v.rank) : null, p_rationale: v.rationale, p_not_applicable: !v.rank }, 'Recorded under your name. The employee sees it when you share the summative.'),
      `${plural(n, 'piece', 'pieces')} of appraisal evidence ${n === 1 ? 'is' : 'are'} filed under this dimension. The rating is your judgment against the published descriptors; nothing here suggests or calculates it.${m.applies_note ? ' ' + esc(m.applies_note) : ''}`); });
  bind('#summative', 'click', () => formDialog('Share the summative', [], 'Share with the employee', () => act('elevate_summative_share', { p_evaluation: id }, 'Shared. The employee can now read every rating and its reason.'),
    'The employee will see every rating with its reason. Ratings are not changed from this screen afterwards. There is no overall score: each dimension stands with its own evidence.'));
  bind('#close', 'click', () => formDialog('Close the appraisal', o.status === 'Acknowledged' ? [] : [{ name: 'reason', label: 'Why it is closed without the employee\'s acknowledgment', type: 'textarea', full: true, required: true }], 'Close',
    v => act('elevate_close', { p_evaluation: id, p_reason: v.reason || null }, 'Closed. It stays in the employee\'s record with its framework version.'), 'A closed appraisal is not changed.'));
  bind('#ack', 'click', () => formDialog('Acknowledge receipt', [], 'I have received it', () => act('elevate_acknowledge', { p_evaluation: id }, 'Acknowledged.'),
    'Acknowledging says you received the summative. It does not say you agree. You can write an answer before or after, and it is kept with the record.'));
  bind('#answer', 'click', () => formDialog('Write an answer', [{ name: 'body', label: 'Your answer', type: 'textarea', required: true, full: true }], 'Save my answer',
    v => act('elevate_respond', { p_fields: { evaluation: id, body: v.body } }, 'Saved as written.'), 'Your answer is kept exactly as written and stays with this appraisal.'));
}

// ------------------------------------------------------------------ one visit: the observation workspace
function newVisit(people, preset) {
  formDialog('Record a visit', [{ name: 'employee', label: 'Who', type: 'select', required: true, blank: 'Choose', value: preset || '', options: people.map(p => ({ value: p.id, label: `${p.name}${p.title ? `, ${p.title}` : ''}` })) },
      { name: 'purpose', label: 'What the visit is for', type: 'select', required: true, blank: 'Choose', options: ['Formative coaching', 'Formal appraisal'], help: 'This cannot be changed afterwards.' },
      { name: 'kind', label: 'Kind of visit', type: 'select', required: true, blank: 'Choose', options: ['Walkthrough', 'Informal visit', 'Coaching conversation', 'Formal observation'] },
      { name: 'started_at', label: 'When it began', type: 'datetime-local', required: true, value: nowLocal() }, { name: 'minutes', label: 'Minutes', type: 'number', min: 1 },
      { name: 'setting', label: 'Class and lesson', full: true, placeholder: 'Grade 4 math: fraction equivalence' }], 'Start',
    async v => { const r = await act('elevate_observation_save', { p_id: null, p_fields: { ...v, started_at: iso(v.started_at) } }, 'Started. It is saved as a draft only you can see.'); if (r?.id) location.hash = here('visits', { o: r.id }); },
    'A formal appraisal visit is recorded only by the assigned appraiser. A coaching visit is for growth and is kept apart from appraisal.');
}

async function visitPage(id) {
  const o = await soft(rpc('elevate_observation', { p_id: id }), null);
  if (!o || o.allowed === false) return notYours('Visit');
  const mine = o.role === 'observer', draft = o.status === 'Draft', f = o.feedback || {}, dims = o.dimensions || [], label = Object.fromEntries(dims.map(d => [d.code, d.name]));
  const actions = [mine && draft ? '<button class="primary" id="share">Share with the employee</button> <button class="ghost" id="discard">Set the draft aside</button>' : '',
    mine && !draft && !o.in_appraisal && o.may_mark && o.evaluation ? '<button class="ghost" id="use">Mark as appraisal evidence</button>' : '',
    o.role === 'employee' ? '<button class="primary" id="answer">Write an answer</button>' : '',
    o.can_plan ? '<button class="ghost" id="plan">Add to growth plan</button>' : '',
    o.evaluation ? `<a class="btn" href="${here(o.role === 'employee' ? 'my-appraisal' : 'command-center', { e: o.evaluation })}">The appraisal</a>` : '', `<a class="btn" href="${here('visits')}">Visits</a>`].join(' ');
  main().innerHTML = head(`${o.kind}: ${o.role === 'employee' ? `by ${o.observer}` : o.employee}`,
      `${purpose(o)} ${draft ? pill('Draft, only you can see it', 'warn') : pill(`Shared ${day(o.shared_at)}`, 'ok')} ${o.sample ? SAMPLE : ''} ${esc(when(o.started_at))}${o.minutes ? `, ${num(o.minutes)} minutes` : ''}${o.setting ? `. ${esc(o.setting)}` : ''}`, actions) +
    (o.in_appraisal_reason ? `<p class="small">Marked as appraisal evidence: ${esc(o.in_appraisal_reason)}</p>` : '') +
    (o.coach_visit ? '<p class="small">A coaching visit. It is not attached to the appraisal: the appraiser does not see it, and it is never appraisal evidence.</p>' : '') +
    card('Evidence', table(o.evidence, [{ h: 'When', v: v => when(v.noted_at) }, { h: 'Evidence', html: v => `${pill(v.source, '')} ${esc(v.body)}${v.replaces ? ' <span class="small muted">(a corrected entry; the earlier one is kept)</span>' : ''}` },
        { h: 'Filed under', html: v => (v.codes || []).length ? v.codes.map(c => `<div class="small">${esc(c)} ${esc(label[c] || '')}</div>`).join('') : '<span class="small muted">Not filed</span>' },
        { h: '', html: v => mine ? `<button class="ghost" data-also="${esc(v.id)}">File under</button> <button class="ghost" data-fix="${esc(v.id)}">Correct</button>` : '' }], { search: false, empty: 'No evidence is recorded for this visit.' }) +
      (mine ? `<form id="quick" class="grid2" style="margin-top:1rem"><label class="full">Quick note: what you see and hear, as it happens. Never name a student.<textarea name="body" rows="2" required placeholder="Teacher asked..., students..."></textarea><small>Saved with the time. Do not name students.</small></label>
          <label>Source<select name="source"><option>Direct observation</option><option>Student work</option><option>Assessment data</option></select></label>
          <label>File under<select name="code"><option value="">Not yet filed</option>${dims.map(d => `<option value="${esc(d.code)}">${esc(d.code)} ${esc(d.name)}</option>`).join('')}</select></label>
          <div class="full formactions"><button class="primary">Add evidence</button></div></form>${o.framework ? `<p class="small muted">Dimensions are from ${esc(o.framework)}.</p>` : '<p class="small muted">This employee has no open appraisal, so there is no framework to file under.</p>'}` : '')) +
    visitFilesCard(o) + visitFormCard(o) +
    (mine && draft ? card('Feedback', `<p class="small muted">Students are never named in an evaluation: write "a student".</p><form id="fb" class="grid2">${FEEDBACK.map(([k, l, h]) => `<label class="full">${esc(l)}<textarea name="${k}" rows="2">${esc(f[k] || '')}</textarea>${h ? `<small>${esc(h)}</small>` : ''}</label>`).join('')}
          <label>Look at progress on<input type="date" name="review_on" value="${esc(f.review_on || '')}"></label>
          <div class="full formactions"><button class="primary">Save the draft</button></div></form>
        <p class="small muted">The draft is saved on the server each time you save, so it is there on your phone and your desk. The district aims to share feedback within ${num(o.target_days)} days of a visit; that is a district target, not a statutory date.</p>`) +
        card('Before you share', (o.notes || []).length ? `<ul>${o.notes.map(n => `<li>${esc(n)}</li>`).join('')}</ul><p class="small muted">A fixed list of plain checks, not a model. It advises and blocks nothing; the feedback is yours.</p>`
          : '<p>The checks find nothing to add. The feedback is yours.</p>')
      : card('Feedback', FEEDBACK.filter(([k]) => f[k]).map(([k, l]) => `<p><b>${esc(l)}</b><br>${esc(f[k]).replace(/\n/g, '<br>')}</p>`).join('') + (f.review_on ? `<p class="small muted">Progress will be looked at on ${esc(day(f.review_on))}.</p>` : '')
          || '<p class="muted">No written feedback.</p>')) +
    (draft ? '' : card(o.role === 'employee' ? 'My answers' : 'The employee\'s answers', table(o.responses, [{ h: 'When', v: r => when(r.at) }, { h: 'Answer', v: r => r.body }], { search: false, empty: 'No answer yet.' }))) +
    (mine && draft ? '<div id="elv-help"></div>' : '');
  if (mine && draft) visitHelp(id);
  bindVisitFiles(o); bindVisitForm(o);

  const body = form => Object.fromEntries(new FormData(form).entries());
  bind('#quick', 'submit', e => { e.preventDefault(); const v = body(e.target); act('elevate_evidence_add', { p_fields: { observation: id, source: v.source, body: v.body, codes: v.code ? [v.code] : [] } }, 'Added with the time.'); });
  bind('#fb', 'submit', e => { e.preventDefault(); act('elevate_observation_save', { p_id: id, p_fields: { feedback: body(e.target) } }, 'Draft saved.'); });
  bind('[data-also]', 'click', (e, b) => formDialog('File under a dimension', [{ name: 'code', label: 'Dimension', type: 'select', required: true, blank: 'Choose', options: dimOptions(dims) }], 'File',
    v => act('elevate_evidence_tag', { p_evidence: b.dataset.also, p_code: v.code, p_on: true }, 'Filed. The evidence itself was not copied.'), 'One piece of evidence can sit under several dimensions.'));
  bind('[data-fix]', 'click', (e, b) => { const v0 = o.evidence.find(x => x.id === b.dataset.fix);
    formDialog('Correct this evidence', [{ name: 'body', label: 'The corrected entry', type: 'textarea', required: true, full: true, value: v0.body }], 'Save the correction',
      v => act('elevate_evidence_add', { p_fields: { observation: id, source: v0.source, body: v.body, supersedes: v0.id } }, 'Corrected. The earlier entry is kept.'), 'Evidence is never edited. Your correction replaces it on the screens, and the earlier entry is kept.'); });
  bind('#share', 'click', () => formDialog('Share this visit', [], 'Share with the employee', () => act('elevate_observation_share', { p_id: id }, 'Shared. The employee can read and answer it.'),
    `${esc(o.employee)} will see the evidence and the feedback and can answer in their own words. A shared visit is not reworked; evidence can still be added or corrected.`));
  bind('#discard', 'click', () => formDialog('Set the draft aside', [{ name: 'reason', label: 'Why', required: true, full: true }], 'Set aside',
    async v => { const r = await act('elevate_observation_discard', { p_id: id, p_reason: v.reason }, 'Set aside.'); if (r) location.hash = here('visits'); }));
  bind('#use', 'click', () => formDialog('Mark this coaching visit as appraisal evidence', [{ name: 'reason', label: 'Why this visit counts toward the appraisal', type: 'textarea', required: true, full: true }], 'Mark it',
    v => act('elevate_observation_use', { p_id: id, p_reason: v.reason }, 'Marked. The employee sees the reason.'), 'Your district allows this one visit at a time, by the assigned appraiser. The employee sees that it was marked and why.'));
  bind('#answer', 'click', () => formDialog('Write an answer', [{ name: 'body', label: 'Your answer', type: 'textarea', required: true, full: true }], 'Save my answer',
    v => act('elevate_respond', { p_fields: { observation: id, body: v.body } }, 'Saved as written.'), 'Your answer is kept exactly as written, beside this visit.'));
  bind('#plan', 'click', () => { const codes = [...new Set((o.evidence || []).flatMap(v => v.codes || []))];
    addNeed({ employee: o.employee_id, observation: id, need: f.improve || '', action: f.support || '', dims, code: codes.length === 1 ? codes[0] : '' },
      () => { location.hash = here('growth-plan', o.role === 'employee' ? {} : { p: o.employee_id }); }); });
}

// ------------------------------------------------------------------ one framework
const GOV = [['policy_reference', 'Adopted policy that names this appraisal system', 'For example DNA(LOCAL).'], ['board_action', 'Board action', 'Meeting date and agenda item.'],
  ['district_committee', 'How the district-level planning and decision-making committee took part', ''], ['campus_committees', 'How the campus-level planning and decision-making committees took part', ''],
  ['criteria_statement', 'What the criteria cover', 'For a teacher system: discipline management and the performance of the teacher\'s students.'],
  ['superintendent_recommendation', 'Superintendent\'s recommendation', ''], ['esc_submission', 'Submission to the regional education service center', ''],
  ['pilot_participant', 'For a pilot framework: how TEA named the district a pilot system', '']];

async function frameworkPage(id) {
  const o = await soft(rpc('elevate_framework', { p_id: id }), null);
  if (!o || o.allowed === false) return notYours('Framework');
  const draft = o.status === 'Draft', g = o.governance || {}, local = o.origin === 'Local', levels = o.levels || [];
  const fields = GOV.filter(([k]) => local ? k !== 'pilot_participant' : !['district_committee', 'campus_committees', 'criteria_statement', 'superintendent_recommendation', 'esc_submission'].includes(k) || g[k]);
  main().innerHTML = head(`${o.short}, version ${o.version}`, `${pill(FLABEL[o.status], FTONE[o.status])} ${o.sample ? SAMPLE : ''} ${esc(o.name)}. For: ${esc(o.kind.toLowerCase())}. ${local ? 'A local framework.' : 'Adopted from the State library.'}`,
      [draft && o.can_approve ? '<button class="primary" id="approve">Approve</button>' : '', draft && o.can_draft ? '<button class="ghost" id="gov">Governance record</button>' : '',
       o.status === 'Active' && o.can_approve ? '<button class="ghost" id="retire">Set its last day</button>' : '', o.status !== 'Draft' && local && o.can_draft ? '<button class="ghost" id="version">Start a new version</button>' : '',
       `<a class="btn" href="${here('frameworks')}">Frameworks</a>`].join(' ')) +
    (o.library ? `<p class="small">${pill(o.library.status, STONE[o.library.status])} ${esc(o.library.note)} <a href="${esc(o.library.url)}" target="_blank" rel="noopener">${esc(o.library.source)}</a></p>` : '') +
    (draft ? card('Before it can be approved', (o.gaps || []).length ? `<ul>${o.gaps.map(x => `<li>${esc(x)}</li>`).join('')}</ul>` : '<p>Nothing is missing. Someone other than the person who drafted it approves it.</p>') +
        (o.who_approves ? `<p><b>${esc(o.who_approves)}</b></p>` : '') +
        `<p class="small muted">Drafted by ${esc(o.drafted_by || '')}. A draft decides no rating. Approving it is the district's own record that it adopted this system; it is not a legal certification.</p>`
      : card('Approved and sealed', `<p>Approved by <b>${esc(o.approved_by || '')}</b> on ${esc(day(o.approved_at))}. In effect from ${esc(day(o.effective_from))}${o.effective_to ? ` to ${esc(day(o.effective_to))}` : ''}. Used by ${plural(o.appraisals, 'appraisal', 'appraisals')}.</p>
          <p class="small muted">Fingerprint (SHA-256): <code>${esc(o.fingerprint)}</code>. An approved framework is never edited. A change is a new version, and appraisals already under this one finish under it.</p>`)) +
    card('Governance record', table(fields.map(([k, l]) => ({ l, v: g[k] })).concat([{ l: 'Takes effect', v: o.effective_from ? day(o.effective_from) : '' }, { l: 'The board\'s adopted document', v: o.board_document?.title }]),
        [{ h: 'Item', v: r => r.l }, { h: 'On record', html: r => r.v ? esc(r.v) : '<span class="small muted">Not entered</span>' }], { search: false })) +
    card('Performance levels', levels.length ? `<p>${levels.map(l => pill(l.name, '')).join(' ')}</p><p class="small muted">Highest first.</p>` : '<p class="muted">None entered.</p>',
      draft && local && o.can_draft ? '<button class="ghost" id="levels">Set the levels</button>' : '') +
    (o.structure || []).map(d => card(`${d.code}. ${d.name}`, table(d.dimensions, [{ h: 'Dimension', html: m => `<b>${esc(m.code)} ${esc(m.name)}</b>${m.guiding ? `<div class="small">${esc(m.guiding)}</div>` : ''}${m.applies_note ? `<div class="small muted">${esc(m.applies_note)}</div>` : ''}` },
        { h: 'Indicators', html: m => (m.indicators || []).length ? m.indicators.map(i => `<div class="small">${esc(i.name)}</div>`).join('') : '' },
        { h: 'Descriptors', html: m => { const n = Object.keys(m.descriptors || {}).length; return n ? `<span class="small">Entered for ${plural(n, 'level', 'levels')}</span>` : '<span class="small muted">Not loaded. Read them in the published rubric.</span>'; } }], { search: false }))).join('') +
    (draft && local && o.can_draft ? card('Add a part', '<p class="small muted">A domain first, then its dimensions, then any indicators.</p>', '<button class="ghost" id="part">Add a domain, dimension or indicator</button>') : '');

  bind('#gov', 'click', () => formDialog('Governance record', [...fields.map(([k, l, h]) => ({ name: k, label: l, help: h, full: true, value: g[k] || '' })), { name: 'effective_from', label: 'Takes effect', type: 'date', value: o.effective_from || '' }], 'Save',
    v => act('elevate_framework_save', { p_id: id, p_fields: v }, 'Saved.'), 'Enter what the district did, in the district\'s own words, with dates. Which steps the law requires for your system is a question for the district\'s counsel: pause and confirm.'));
  bind('#approve', 'click', () => formDialog('Approve this framework', [], 'Approve and seal', () => act('elevate_framework_approve', { p_id: id }, 'Approved and sealed.'),
    'From approval it can be used for appraisals and can never be edited. You are recording that the district adopted it as its governance record says.'));
  bind('#retire', 'click', () => formDialog('Set its last day', [{ name: 'on', label: 'Last day it is used for new appraisals', type: 'date', required: true }], 'Save', v => act('elevate_framework_retire', { p_id: id, p_on: v.on }, 'Saved.'),
    'Appraisals already under this version finish under it. A new version is never applied to them.'));
  bind('#version', 'click', () => formDialog('Start a new version', [{ name: 'version', label: 'Version label', required: true }], 'Start a draft',
    async v => { const r = await act('elevate_framework_new_version', { p_id: id, p_version: v.version }, 'A draft copy was made.'); if (r?.id) location.hash = here('frameworks', { f: r.id }); }));
  bind('#levels', 'click', () => formDialog('Performance levels', [{ name: 'names', label: 'One per line, lowest first', type: 'textarea', required: true, full: true, value: [...levels].reverse().map(l => l.name).join('\n') }], 'Save',
    v => act('elevate_framework_levels', { p_framework: id, p_names: v.names.split('\n').map(s => s.trim()).filter(Boolean) }, 'Saved.')));
  bind('#part', 'click', () => formDialog('Add a part', [{ name: 'kind', label: 'Part', type: 'select', required: true, options: [{ value: 'domain', label: 'Domain' }, { value: 'dimension', label: 'Dimension' }, { value: 'indicator', label: 'Indicator' }] },
      { name: 'code', label: 'Code', required: true, placeholder: 'A, A1, A1.1' }, { name: 'parent', label: 'Sits in (code of the domain or dimension)' }, { name: 'name', label: 'Name', required: true, full: true },
      { name: 'guiding', label: 'Guiding question', full: true }], 'Add', v => act('elevate_framework_item', { p_framework: id, p_fields: v }, 'Added.')));
}

// ------------------------------------------------------------------ the screens
const pages = {
  async 'Overview'() {
    const o = await soft(rpc('elevate_home'), null);
    if (!o || o.allowed === false) return notYours('Elevate');
    const roles = o.roles || [], STEP = { Overdue: 'bad', 'Due soon': 'warn', 'Past the district target': 'bad', Draft: 'warn', Open: '', Scheduled: '' };
    const link = (href, v) => `<a href="${href}">${num(v)}</a>`;
    const step = s => s.observation ? here('visits', { o: s.observation }) : here('command-center', { e: s.evaluation });
    const PART = { employee: 'Being appraised', appraiser: 'Appraiser', coach: 'Coach', lead: 'Campus leader', instruction: 'Instruction', office: 'Educator Effectiveness office' };
    const sections = [];

    if (o.employee) { const t = o.employee, ev = t.evaluation, myEv = ev ? here('my-appraisal', { e: ev.id }) : here('my-appraisal');
      const todo = [...(t.to_acknowledge ? [{ what: 'Acknowledge your summative (acknowledging is not agreeing)', href: here('my-appraisal', { e: t.to_acknowledge }), status: 'Waiting on you' }] : []),
        ...(t.to_answer || []).map(v => ({ what: `Read and answer: ${v.kind.toLowerCase()} by ${v.observer}`, href: here('visits', { o: v.id }), due: null, status: `Shared ${day(v.shared_at)}` })),
        ...(t.goals_to_agree ? [{ what: `Agree ${t.goals_to_agree === 1 ? 'your goal' : `${t.goals_to_agree} goals`} with your appraiser`, href: myEv, status: 'Draft' }] : []),
        ...(t.steps || []).map(x => ({ what: x.what, href: myEv, due: x.due, status: x.status }))];
      sections.push(kpis([{ label: 'My appraisal', value: ev ? `<a href="${myEv}">${esc(ev.status)}</a>` : `<a href="${myEv}">None open</a>`, sub: ev ? `${esc(ev.framework)}, with ${esc(ev.appraiser)}` : 'No appraisal this cycle' },
          { label: 'Feedback to answer', value: link(here('visits'), (t.to_answer || []).length), sub: 'shared in the last 30 days', tone: (t.to_answer || []).length ? 'warn' : '' },
          { label: 'Growth plan', value: link(here('growth-plan'), t.plan_open), sub: t.plan_due ? `${num(t.plan_due)} due within two weeks` : 'steps in progress', tone: t.plan_due ? 'warn' : '' },
          { label: 'My coach', value: (t.coaches || []).length ? esc(t.coaches.join(', ')) : 'None', sub: (t.coaches || []).length ? (o.coach_visits_to_appraiser ? 'your district lets your appraiser read their visits' : 'what you discuss stays between you') : 'the office assigns coaches' }]) +
        card('What is mine to do', table(todo, [{ h: 'Next', html: x => `<a href="${x.href}"><b>${esc(x.what)}</b></a>` }, { h: 'By', v: x => x.due ? day(x.due) : '' }, { h: '', html: x => pill(x.status, STEP[x.status] || 'warn') }],
          { search: false, empty: 'Nothing is waiting on you. Your appraiser and the dates are under My appraisal.' })));
    }

    if (o.appraiser) { const a = o.appraiser;
      sections.push(card(PART.appraiser, kpis([{ label: 'People I appraise', value: link(here('command-center'), a.people), sub: 'in open appraisals' },
          { label: 'Overdue steps', value: link(here('calendar'), a.overdue), sub: 'by the Texas rules', tone: a.overdue ? 'bad' : '' },
          { label: 'Due soon', value: link(here('calendar'), a.due_soon), sub: 'counted on the school calendar', tone: a.due_soon ? 'warn' : '' },
          { label: 'Draft visits', value: link(here('visits'), a.drafts), sub: a.drafts_late ? `${num(a.drafts_late)} past the ${num(o.target_days)}-day district target` : 'not yet shared', tone: a.drafts_late ? 'bad' : '' },
          { label: 'Waiting on acknowledgment', value: link(here('command-center'), a.awaiting_ack), sub: 'summatives shared' }]) +
        table(a.queue || [], [{ h: 'Do next', html: s => `<a href="${step(s)}"><b>${esc(s.what)}</b></a><div class="small muted">${esc(s.employee)}</div>` },
            { h: 'By', v: s => s.due ? day(s.due) : '' }, { h: '', html: s => pill(s.status, STEP[s.status] || '') }],
          { search: false, empty: 'Nothing is overdue or due soon in the appraisals you do.' }),
        `<a class="btn" href="${here('visits')}">Record a visit</a> <a class="btn" href="${here('command-center')}">Command center</a>`));
    }

    if (o.coach) { const c = o.coach.teachers || [];
      sections.push(card(PART.coach, table(c, [{ h: 'Teacher', html: x => `<b>${esc(x.employee)}</b><div class="small muted">${esc(x.focus || '')}</div>` },
          { h: 'Last visit', html: x => x.last_visit ? `${esc(day(x.last_visit))} <span class="small muted">(${num(x.days)} days)</span>` : pill('Not yet', 'warn') },
          { h: 'Drafts', html: x => x.drafts ? link(here('visits'), x.drafts) : '' }, { h: 'Growth plan steps', html: x => x.plan_open ? link(here('growth-plan', { p: x.employee_id }), x.plan_open) : '' },
          { h: '', html: x => `<a class="btn" href="${here('visits', { new: x.employee_id })}">Record a coaching visit</a>` }], { search: false, empty: 'No one is assigned to you for coaching today.' }) +
        '<p class="small muted">Longest since a visit first. ' + (o.coach_visits_to_appraiser
          ? 'Your district lets the teacher\'s appraiser and campus leader read your visits, so tell the teacher. You see no appraisal, rating or deadline.'
          : 'Coaching stays between you and the teacher: you see no appraisal, rating or deadline, and the appraiser does not see your visits.') + '</p>'));
    }

    if (o.lead) { const l = o.lead, bs = l.by_status || {};
      sections.push(card(`${PART.lead}: ${esc((l.campuses || []).join(', '))}`, kpis([{ label: 'Appraisals this cycle', value: link(here('command-center'), l.total), sub: Object.entries(bs).map(([k, v]) => `${num(v)} ${k.toLowerCase()}`).join(', ') },
          { label: 'Overdue steps', value: link(here('calendar'), l.overdue), sub: 'across the campus', tone: l.overdue ? 'bad' : '' },
          { label: 'Visits shared', value: link(here('instruction'), l.visits_shared_30), sub: 'in the last 30 days' }]) +
        table(l.by_appraiser || [], [{ h: 'Appraiser', html: x => `${esc(x.appraiser)}${x.mine ? ' <span class="small muted">(you)</span>' : ''}` }, { h: 'Appraisals', v: x => num(x.appraisals) },
          { h: 'Overdue steps', html: x => x.overdue ? `<a href="${here('calendar')}">${pill(num(x.overdue), 'bad')}</a>` : pill('None', 'ok') }], { search: false })));
    }

    if (o.instruction) { const c = o.instruction.campuses || [];
      sections.push(card(PART.instruction, table(c, [{ h: 'Campus', v: x => x.campus }, { h: 'Appraisals this cycle', html: x => link(here('instruction'), x.appraisals) },
          { h: 'Visits shared, last 30 days', html: x => link(here('instruction'), x.visits_shared_30) }], { search: false, empty: 'No appraisals in an open cycle.' }) +
        `<p class="small muted">Campuses as groups; no one is named or ranked. <a href="${here('instruction')}">Instruction</a> shows where evidence is gathered, beside the district's priorities.</p>`));
    }

    if (o.office) { const f = o.office, bs = f.by_status || {};
      const needs = [[f.second_appraisals, 'Second appraisals asked for', here('calendar')], [f.orientation_needed, 'Teachers new to T-TESS without an orientation', here('calendar')],
        [f.frameworks_waiting, 'Frameworks waiting for approval', here('frameworks')], [f.measures_waiting, 'Student growth measures waiting for approval', here('student-growth')],
        [f.calendar_not_given, 'Cycles whose appraisal calendar is not recorded as given', here('calendar')]].filter(([n]) => n);
      sections.push(card(PART.office, kpis([{ label: 'Appraisals this cycle', value: link(here('assignments'), f.total), sub: Object.entries(bs).map(([k, v]) => `${num(v)} ${k.toLowerCase()}`).join(', ') },
          { label: 'Appraisals with an overdue step', value: link(here('calendar'), f.appraisals_overdue), sub: `${num(f.overdue_steps)} steps in all`, tone: f.appraisals_overdue ? 'bad' : '' },
          { label: 'Coaching assignments', value: link(here('assignments'), f.coaching), sub: 'active today' }]) +
        (needs.length ? `<ul>${needs.map(([n, t, h]) => `<li><a href="${h}">${esc(t)}: <b>${num(n)}</b></a></li>`).join('')}</ul>` : '<p>Nothing is waiting on the office.</p>') +
        '<p class="small muted">The office tracks each appraisal\'s stage and dates, not its content (Educ. Code 21.355).</p>'));
    }

    main().innerHTML = head(`Elevate${o.name ? `: ${esc(o.name)}` : ''}`, roles.length ? `What needs you, as ${roles.map(r => PART[r] || r).join(', ').toLowerCase()}. ${o.cycle ? `Cycle ${esc(o.cycle.name)}, ${esc(day(o.cycle.starts))} to ${esc(day(o.cycle.ends))}.` : 'No cycle is open.'}`
        : 'You have no part in an appraisal or in coaching. Resources and Rules are open to everyone.') +
      (sections.join('') || card('Where to go', `<ul><li><a href="${here('resources')}"><b>Resources</b></a>: professional learning, filed by dimension.</li><li><a href="${here('rules')}"><b>Rules</b></a>: where each rule comes from.</li></ul>`)) +
      '<p class="small muted">Elevate scores no one: no overall number, no ranking of teachers or campuses. A rating is the appraiser\'s judgment, with its reason and evidence.</p>';
  },

  async 'My appraisal'() {
    const id = qp().get('e');
    if (id) return evaluationPage(id, here('my-appraisal'));
    const o = await soft(rpc('elevate_my'), null);
    if (!o) return notYours('My appraisal');
    const list = o.appraisals || [], cur = list.find(a => a.current);
    if (cur && !qp().get('all')) return evaluationPage(cur.id, here('my-appraisal', { all: 1 }));
    main().innerHTML = head('My appraisal', 'Every appraisal of yours, newest first. Each keeps the framework version it was done under.') +
      card('My appraisals', table(list, [{ h: 'Cycle', html: a => `<a href="${here('my-appraisal', { e: a.id })}"><b>${esc(a.cycle)}</b></a>${a.sample ? ' ' + SAMPLE : ''}` }, { h: 'Framework', v: a => `${a.framework}, version ${a.version}` },
        { h: 'Appraiser', v: a => a.appraiser }, { h: 'Status', html: a => pill(a.status, ETONE[a.status] || '') }, { h: 'Waiting on me', html: a => a.current && a.waiting_on_me ? pill(plural(a.waiting_on_me, 'thing', 'things'), 'warn') : '' }],
        { search: false, empty: 'You have no appraisal on record here. If you expected one, ask your principal or the Educator Effectiveness office.' }));
  },

  async 'Command center'() {
    const id = qp().get('e');
    if (id) return evaluationPage(id, here('command-center'));
    const o = await soft(rpc('elevate_command_center'), null);
    if (!o) { noAccess('Command center', 'This screen is for people who appraise others or lead a campus. Nobody is assigned to you right now.', `<p><a href="${here('my-appraisal')}">My appraisal</a></p>`); return; }
    const c = o.counts || {}, f = qp().get('f'), all = o.people || [];
    const rows = all.filter(r => f === 'late' ? r.late_drafts > 0 : f === 'drafts' ? r.drafts > 0 : f === 'goals' ? r.goals_to_agree > 0 || r.goals === 0 : f === 'novisit' ? !r.last_visit : f === 'ack' ? r.status === 'Summative shared' : f === 'close' ? r.status === 'Acknowledged' : true);
    const k = (label, n, key, tone, sub) => ({ label, value: `<a href="${here('command-center', key ? { f: key } : {})}">${num(n || 0)}</a>`, tone: n ? tone : '', sub });
    main().innerHTML = head('Command center', 'The people you appraise in open cycles, with what needs you first at the top.', `<a class="btn" href="${here('visits', { new: 1 })}">Record a visit</a> <a class="btn" href="${here('visits')}">My visits</a>`) +
      kpis([k('People I appraise', c.people, '', '', 'in open appraisals'), k('Feedback past the target', c.feedback_late, 'late', 'bad', `the district aims for ${num(o.target_days)} days`), k('Draft visits to share', c.feedback_waiting, 'drafts', 'warn', 'not yet seen by the employee'),
        k('Goals to write or agree', (c.goals_to_agree || 0) + (c.no_goals || 0), 'goals', 'warn', `${num(c.no_goals || 0)} with no goal yet`), k('No visit yet', c.no_visit, 'novisit', 'warn', 'this cycle'),
        k('Summatives to finish', (c.awaiting_acknowledgment || 0) + (c.ready_to_close || 0), c.ready_to_close ? 'close' : 'ack', '', `${num(c.awaiting_acknowledgment || 0)} waiting for acknowledgment, ${num(c.ready_to_close || 0)} ready to close`)]) +
      card(f ? 'Filtered' : 'My people', table(rows, [{ h: 'Employee', html: r => `<a href="${here('command-center', { e: r.id })}"><b>${esc(r.employee)}</b></a>${r.sample ? ' ' + SAMPLE : ''}<div class="small muted">${esc(r.role_label || '')}${r.campus ? `, ${esc(r.campus)}` : ''}</div>` },
          { h: 'Stage', html: r => pill(r.status, ETONE[r.status] || '') }, { h: 'Next', html: r => `${esc(r.next)}${r.next_conference ? `<div class="small muted">Conference ${esc(when(r.next_conference))}</div>` : ''}` },
          { h: 'Visits', html: r => `${num(r.appraisal_visits)} appraisal, ${num(r.coaching_visits)} coaching${r.drafts ? `<div class="small">${pill(plural(r.drafts, 'draft', 'drafts'), r.late_drafts ? 'bad' : 'warn')}</div>` : ''}${r.last_visit ? `<div class="small muted">Last ${esc(day(r.last_visit))}</div>` : ''}` },
          { h: 'Rated', v: r => `${num(r.rated)} of ${num(r.dimensions)}` }], { empty: f ? 'No one matches.' : 'You are not assigned to appraise anyone in an open cycle.' }), f ? `<a class="btn" href="${here('command-center')}">Show everyone</a>` : '') +
      ((o.upcoming || []).length ? card('Conferences ahead', table(o.upcoming, [{ h: 'When', v: u => when(u.at) }, { h: 'Conference', v: u => u.kind }, { h: 'With', html: u => `<a href="${here('command-center', { e: u.evaluation })}">${esc(u.employee)}</a>` }], { search: false })) : '') +
      ((o.workload || []).length ? card('How the work is spread at the campuses you lead', table(o.workload, [{ h: 'Appraiser', v: w => w.appraiser }, { h: 'People to appraise', v: w => num(w.people) }, { h: 'Summatives shared', v: w => num(w.summative_shared) }], { search: false }) +
        '<p class="small muted">A count of work, to balance it. It measures no one.</p>') : '');
  },

  async 'Visits'() {
    const p = qp();
    if (p.get('o')) return visitPage(p.get('o'));
    const o = await soft(rpc('elevate_observations'), null);
    if (!o) return notYours('Visits');
    const can = (o.may_visit || []).length > 0;
    main().innerHTML = head('Visits', 'Walkthroughs, coaching visits and formal observations. Each says what it is for when it is made.', can ? '<button class="primary" id="new">Record a visit</button>' : '') +
      (can || (o.recorded || []).length ? card('Visits I recorded', table(o.recorded, [{ h: 'Visit', html: v => `<a href="${here('visits', { o: v.id })}"><b>${esc(v.employee)}</b></a>${v.sample ? ' ' + SAMPLE : ''}<div class="small muted">${esc(v.kind)}, ${esc(when(v.started_at))}</div>` },
          { h: 'For', html: v => purpose(v) }, { h: 'Evidence', v: v => num(v.evidence) },
          { h: '', html: v => v.status === 'Draft' ? pill(v.days > o.target_days ? `Draft, ${num(v.days)} days old` : 'Draft', v.days > o.target_days ? 'bad' : 'warn') : `<span class="small muted">Shared ${esc(day(v.shared_at))}</span>` }], { empty: 'You have not recorded a visit.' }) +
        `<p class="small muted">The district aims to share feedback within ${num(o.target_days)} days. That is a district target, not a statutory date.</p>`) : '') +
      card('Visits shared with me', table(o.shared_with_me, [{ h: 'Visit', html: v => `<a href="${here('visits', { o: v.id })}"><b>${esc(v.kind)}</b></a>${v.sample ? ' ' + SAMPLE : ''}<div class="small muted">${esc(when(v.started_at))}, by ${esc(v.observer)}</div>` },
          { h: 'For', html: v => purpose(v) }, { h: '', html: v => v.answered ? '<span class="small muted">You answered</span>' : '' }], { search: false, empty: 'No visit has been shared with you.' }));
    bind('#new', 'click', () => newVisit(o.may_visit));
    if (p.get('new') && can) newVisit(o.may_visit, (o.may_visit || []).some(x => x.id === p.get('new')) ? p.get('new') : '');
  },

  async 'Instruction'() {
    const o = await soft(rpc('elevate_instruction'), null);
    if (!o) return notYours('Instruction');
    const c = o.counts || {}, f = qp().get('f');
    const camp = f === 'notstarted' ? (o.campuses || []).filter(x => x.not_started) : o.campuses || [];
    const ratings = r => !r ? '' : r.hidden ? `<span class="small muted">Fewer than ${num(o.min_group)} shared. Not shown.</span>` : r.levels.filter(l => l.n).map(l => `<div class="small">${esc(l.level)}: ${num(l.n)}</div>`).join('');
    main().innerHTML = head('Instruction', o.office ? 'Across the district: where appraisers are looking, how feedback is moving, and the district\'s instructional priorities.' : 'For the campus you lead.') + `<p class="small muted">${esc(o.says)}</p>` +
      kpis([{ label: 'Appraisals this cycle', value: `<a href="${here('instruction')}">${num(c.appraisals || 0)}</a>`, sub: `${num(c.summative_shared || 0)} with the summative shared` },
        { label: 'Not started', value: `<a href="${here('instruction', { f: 'notstarted' })}">${num(c.not_started || 0)}</a>`, tone: c.not_started ? 'warn' : '', sub: 'no goal agreed, no visit shared' },
        { label: 'Visits shared', value: `<a href="${here('instruction')}">${num(c.visits || 0)}</a>`, sub: `${num(c.coaching_visits || 0)} of them coaching` },
        { label: 'Shared within the target', value: c.visits ? `${num(Math.round(100 * (c.shared_in_target || 0) / c.visits))}%` : 'No visits', sub: `${num(c.shared_in_target || 0)} of ${num(c.visits || 0)}, target ${num(o.target_days)} days` }]) +
      card(f === 'notstarted' ? 'Campuses with appraisals not started' : 'By campus', table(camp, [{ h: 'Campus', v: x => x.campus }, { h: 'Appraisals', v: x => num(x.appraisals) }, { h: 'Not started', v: x => num(x.not_started) }, { h: 'In progress', v: x => num(x.in_progress) },
          { h: 'Summative shared', v: x => num(x.summative_shared) }, { h: 'Coaching visits', v: x => num(x.coaching_visits) }, { h: 'Appraisal visits', v: x => num(x.appraisal_visits) },
          { h: 'Shared within target', v: x => x.visits ? `${num(x.shared_in_target)} of ${num(x.visits)}` : '' }], { search: false, empty: 'No appraisal is assigned in an open cycle.' }) +
        '<p class="small muted">Listed by name. These are counts of the process, to see where support is needed. They do not rank campuses.</p>', f ? `<a class="btn" href="${here('instruction')}">All campuses</a>` : '') +
      card('By dimension', table(o.dimensions, [{ h: 'Dimension', html: d => `<b>${esc(d.code)} ${esc(d.name)}</b><div class="small muted">${esc(d.domain)}, ${esc(d.framework)}</div>` },
          { h: 'Evidence filed', v: d => num(d.evidence) }, { h: 'Educators with evidence here', v: d => `${num(d.people)} of ${num(d.of)}` },
          { h: 'District context', html: d => (d.priorities || []).map(p => `<div class="small">${esc(p)}</div>`).join('') }, { h: 'Shared ratings', html: d => ratings(d.ratings) }], { empty: 'No appraisal is under way.' }) +
        `<p class="small muted">A dimension with little evidence is one appraisers have not yet looked at closely, which may be where calibration or professional learning should start. Ratings are shown only for ${num(o.min_group)} or more shared summatives, and never for a person.</p>`) +
      card('Instructional priorities', table(o.priorities, [{ h: 'Priority', html: p => `<b>${esc(p.name)}</b>${p.sample ? ' ' + SAMPLE : ''}${p.active ? '' : ' ' + pill('Not active', '')}<div class="small muted">${esc(p.kind)}${p.campus ? `, ${esc(p.campus)}` : ', district'}</div>${p.description ? `<div class="small">${esc(p.description)}</div>` : ''}` },
          { h: 'Beside these dimensions', html: p => (p.links || []).map(l => `<div class="small">${esc(l.label)}</div>`).join('') || '<span class="small muted">None yet</span>' }, { h: 'Evidence under them', v: p => num(p.evidence) },
          { h: '', html: p => o.can_manage ? `<button class="ghost" data-link="${esc(p.id)}">Put beside a dimension</button>` : '' }], { search: false, empty: 'No priority is entered.' }) +
        '<p class="small muted">A priority is context an appraiser and a teacher see beside a dimension. It is never an appraisal criterion: only the approved framework\'s own dimensions are rated.</p>',
        o.can_manage ? '<button class="ghost" id="priority">Add a priority</button>' : '');
    bind('#priority', 'click', () => formDialog('Add an instructional priority', [{ name: 'name', label: 'Priority', required: true, full: true }, { name: 'kind', label: 'Kind', type: 'select', required: true, options: PRIORITY_KINDS },
        { name: 'campus', label: 'For', type: 'select', blank: 'The whole district', options: (o.campus_list || []).map(u => ({ value: u.id, label: u.name })) }, { name: 'description', label: 'Where it comes from', type: 'textarea', full: true }], 'Add',
      v => act('elevate_priority_save', { p_id: null, p_fields: v }, 'Added.'), 'From the district\'s instructional model, its adopted materials, a campus improvement plan or the strategic plan.'));
    bind('[data-link]', 'click', (e, b) => { const fws = o.frameworks || [];
      formDialog('Put this priority beside a dimension', [{ name: 'at', label: 'Dimension', type: 'select', required: true, blank: 'Choose', options: fws.flatMap(fw => (fw.dimensions || []).map(d => ({ value: `${fw.id}|${d.code}`, label: `${fw.label}: ${d.code} ${d.name}` }))) }], 'Put it there',
        v => { const [fw, code] = v.at.split('|'); return act('elevate_priority_link', { p_priority: b.dataset.link, p_framework: fw, p_code: code, p_on: true }, 'Done. It is shown as context only.'); }, 'It adds nothing to what is rated.'); });
  },

  async 'Frameworks'() {
    const id = qp().get('f');
    if (id) return frameworkPage(id);
    const o = await soft(rpc('elevate_frameworks'), null);
    if (!o) return notYours('Frameworks');
    const lib = o.library || [], count = l => (l.structure || []).reduce((n, d) => n + (d.dimensions || []).length, 0);
    const a = lib.find(l => l.key === 'ttess'), b = lib.find(l => l.key === 'ttess2-pilot');
    const side = a && b ? Array.from({ length: Math.max(a.structure.length, b.structure.length) }, (_, i) => ({ a: a.structure[i], b: b.structure[i] })) : [];
    const cell = d => d ? `<b>${esc(d.code)}. ${esc(d.name)}</b>${d.dimensions.map(m => `<div class="small">${esc(m.code)} ${esc(m.name)}</div>`).join('')}` : '';
    main().innerHTML = head('Frameworks', 'The rubrics the district appraises with. Each is data with a version; none is built into the system.', o.can_draft ? '<button class="ghost" id="local">Start a local framework</button>' : '') + `<p class="small muted">${esc(o.says)}</p>` +
      card('The district\'s frameworks', table(o.frameworks, [{ h: 'Framework', html: f => `<a href="${here('frameworks', { f: f.id })}"><b>${esc(f.short)}</b>, version ${esc(f.version)}</a>${f.sample ? ' ' + SAMPLE : ''}<div class="small muted">${esc(f.name)}</div>` },
          { h: 'For', v: f => f.kind }, { h: 'From', v: f => f.origin }, { h: 'Parts', v: f => `${num(f.domains)} domains, ${num(f.dimensions)} dimensions${f.indicators ? `, ${num(f.indicators)} indicators` : ''}` },
          { h: 'Status', html: f => `${pill(FLABEL[f.status], FTONE[f.status])}${f.status === 'Draft' && (f.gaps || []).length ? `<div class="small muted">${plural(f.gaps.length, 'thing', 'things')} before approval</div>` : ''}${f.who_approves ? `<div class="small">${esc(f.who_approves)}</div>` : ''}${f.effective_from && f.status !== 'Draft' ? `<div class="small muted">From ${esc(day(f.effective_from))}${f.effective_to ? ` to ${esc(day(f.effective_to))}` : ''}</div>` : ''}` },
          { h: 'Appraisals', v: f => num(f.appraisals) }], { search: false, empty: 'The district has no framework yet. Adopt one from the library below, or start a local one.' })) +
      card('The State library', table(lib, [{ h: 'Framework', html: l => `<b>${esc(l.short)}</b>, version ${esc(l.version)}<div class="small muted">${esc(l.name)}</div>` }, { h: 'Status', html: l => pill(l.status, STONE[l.status]) },
          { h: 'What was read', html: l => `<div class="small">${esc(l.note)}</div><div class="small"><a href="${esc(l.url)}" target="_blank" rel="noopener">${esc(l.source)}</a>, read ${esc(day(l.read_on))}</div>` },
          { h: '', html: l => l.adopted ? '<span class="small muted">In the district\'s list</span>' : !l.adoptable ? pill('Pause and confirm', 'warn') : o.can_draft ? `<button class="ghost" data-adopt="${esc(l.key)}">Make a draft copy</button>` : '' }], { search: false }) +
        '<p class="small muted">The library holds the names of domains, dimensions and indicators as each source lists them. It does not hold the State\'s descriptor text: read that in the published rubric.</p>') +
      (side.length ? card('T-TESS beside the T-TESS 2 pilot rubric', table(side, [{ h: `${a.short}: ${count(a)} dimensions`, html: r => cell(r.a) }, { h: `${b.short}: ${count(b)} dimensions, as read`, html: r => cell(r.b) }], { search: false }) +
        '<p class="small muted">Side by side, domain by domain, as each source lists them. This is not a mapping of one dimension to another: TEA has not published one here, and none is invented. A rating under one version is never carried to the other.</p>') : '');
    bind('[data-adopt]', 'click', (e, b) => act('elevate_framework_adopt', { p_library: b.dataset.adopt }, 'A draft copy was made. It decides nothing until it is approved.'));
    bind('#local', 'click', () => formDialog('Start a local framework', [{ name: 'name', label: 'Name', required: true, full: true }, { name: 'short', label: 'Short name', required: true }, { name: 'version', label: 'Version', required: true, placeholder: '2026' },
        { name: 'kind', label: 'For', type: 'select', required: true, options: ['Teacher', 'Principal', 'Campus administrator', 'Other employee group'] }], 'Start a draft',
      async v => { const r = await act('elevate_framework_save', { p_id: null, p_fields: v }, 'Draft started.'); if (r?.id) location.hash = here('frameworks', { f: r.id }); },
      'For a local appraisal system, an assistant principal framework, or another employee group such as counselors, librarians or nurses. It is not named T-TESS or T-PESS, and it is approved only with its governance record and the board\'s document.'));
  },

  async 'Assignments'() {
    const o = await soft(rpc('elevate_office'), null);
    if (!o) return notYours('Assignments');
    const co = await soft(rpc('elevate_coaches'), null);
    const active = (o.frameworks || []).filter(f => f.status === 'Active'), openCycles = (o.cycles || []).filter(c => c.status !== 'Closed'), people = (o.people || []).map(p => ({ value: p.id, label: `${p.name}${p.title ? `, ${p.title}` : ''}${p.campus ? ` (${p.campus})` : ''}` }));
    main().innerHTML = head('Assignments', 'Cycles, who is authorized to appraise, and who appraises whom.', o.can_manage ? '<button class="primary" id="assign">Assign an appraisal</button> <button class="ghost" id="appraiser">Record an authorization</button> <button class="ghost" id="cycle">Add a cycle</button>' : '') +
      card('Cycles', table(o.cycles, [{ h: 'Cycle', v: c => c.name }, { h: 'Dates', v: c => `${day(c.starts)} to ${day(c.ends)}` }, { h: 'Status', html: c => pill(c.status, c.status === 'Open' ? 'ok' : '') }, { h: 'Appraisals', v: c => `${num(c.appraisals)}, ${num(c.closed)} closed` }], { search: false, empty: 'No cycle yet.' })) +
      card('Appraisals', table(o.appraisals, [{ h: 'Employee', html: e => `<b>${esc(e.employee)}</b>${e.sample ? ' ' + SAMPLE : ''}<div class="small muted">${esc(e.role || '')}${e.campus ? `, ${esc(e.campus)}` : ''}</div>` }, { h: 'Appraiser', v: e => e.appraiser },
          { h: 'Framework', v: e => e.framework }, { h: 'Cycle', v: e => e.cycle }, { h: 'Status', html: e => pill(e.status, ETONE[e.status] || '') },
          { h: '', html: e => o.can_manage && e.status !== 'Closed' ? `<button class="ghost" data-re="${esc(e.id)}">Change appraiser</button>` : '' }], { empty: 'No appraisal is assigned.' }) +
        '<p class="small muted">The office assigns and tracks. It does not read visits, evidence or ratings from this screen.</p>') +
      card('Authorizations to appraise', table(o.appraisers, [{ h: 'Person', v: a => a.person }, { h: 'Framework', v: a => a.framework }, { h: 'On file', v: a => a.credential }, { h: 'Earned', v: a => day(a.certified_on) },
          { h: '', html: a => a.current ? pill(a.expires_on ? `Current to ${day(a.expires_on)}` : 'Current', 'ok') : pill(`Expired ${day(a.expires_on)}`, 'bad') }, { h: 'Appraising', v: a => num(a.assigned) }], { search: false, empty: 'None on file.' }) +
        `<p class="small muted">${o.require_authorization ? 'The district\'s setting assigns only appraisers with a current authorization on file.' : 'The district\'s setting does not require an authorization on file.'} Who may appraise, and what certification that takes, is set by the adopted rule and district policy: pause and confirm.</p>`) +
      (co ? card('Instructional coaching', table(co.coaching || [], [{ h: 'Coach', v: c => c.coach }, { h: 'Coaches', v: c => c.employee }, { h: 'Focus', v: c => c.focus || '' },
          { h: 'Dates', html: c => `${esc(day(c.starts))}${c.ends ? ` to ${esc(day(c.ends))}` : ''} ${c.current ? pill('Current', 'ok') : pill('Ended', '')}` }, { h: 'Visits shared', v: c => num(c.visits) },
          { h: '', html: c => co.can_assign && c.current ? `<button class="ghost" data-endcoach="${esc(c.id)}">End</button>` : '' }], { search: false, empty: 'No coach is assigned.' }) +
        `<p class="small muted">A coach makes coaching visits for the people they coach, never appraisal visits. ${co.visits_to_appraiser === 'yes' ? 'The district\'s setting lets the appraiser read a coach\'s visits; they are still never appraisal evidence unless the appraiser marks one, where the district allows.' : 'The district\'s setting keeps what a coach sees between the coach and the teacher.'}</p>`,
        co.can_assign ? '<button class="ghost" id="coach">Assign a coach</button>' : '') : '');
    bind('#cycle', 'click', () => formDialog('Add a cycle', [{ name: 'name', label: 'Name', required: true, placeholder: '2027-28' }, { name: 'starts', label: 'First day', type: 'date', required: true }, { name: 'ends', label: 'Last day', type: 'date', required: true }], 'Add',
      v => act('elevate_cycle_save', { p_id: null, p_fields: v }, 'Added.')));
    bind('#appraiser', 'click', () => formDialog('Record an authorization to appraise', [{ name: 'person', label: 'Person', type: 'select', required: true, blank: 'Choose', options: people },
        { name: 'framework_short', label: 'Framework', type: 'select', required: true, blank: 'Choose', options: [...new Set((o.frameworks || []).map(f => f.short))] }, { name: 'credential', label: 'The certificate or training on file', required: true, full: true },
        { name: 'certified_on', label: 'Earned on', type: 'date', required: true }, { name: 'expires_on', label: 'Expires on (if it does)', type: 'date' }], 'Record', v => act('elevate_appraiser_save', { p_fields: v }, 'Recorded.'),
      'Enter what the district holds on file. This screen does not decide what the State requires.'));
    bind('#assign', 'click', () => formDialog('Assign an appraisal', [{ name: 'cycle', label: 'Cycle', type: 'select', required: true, options: openCycles.map(c => ({ value: c.id, label: c.name })) },
        { name: 'employee', label: 'Employee', type: 'select', required: true, blank: 'Choose', options: people }, { name: 'appraiser', label: 'Appraiser', type: 'select', required: true, blank: 'Choose', options: people },
        { name: 'framework', label: 'Framework', type: 'select', required: true, blank: active.length ? 'Choose' : 'No approved framework', options: active.map(f => ({ value: f.id, label: f.label })) }], 'Assign',
      v => act('elevate_assign', { p_cycle: v.cycle, p_employee: v.employee, p_appraiser: v.appraiser, p_framework: v.framework }, 'Assigned. The appraisal keeps this framework version.'),
      'Only an approved framework that is in effect during the cycle can be chosen. A principal framework is not applied to an assistant principal on its own: give them a framework approved for campus administrators.'));
    bind('#coach', 'click', () => formDialog('Assign a coach', [{ name: 'coach', label: 'Coach', type: 'select', required: true, blank: 'Choose', options: people },
        { name: 'employee', label: 'Coaches', type: 'select', required: true, blank: 'Choose', options: people }, { name: 'starts', label: 'From', type: 'date', required: true },
        { name: 'ends', label: 'To (if it ends)', type: 'date' }, { name: 'focus', label: 'Focus', full: true }], 'Assign',
      v => act('elevate_coach_assign', { p_coach: v.coach, p_employee: v.employee, p_starts: v.starts, p_ends: v.ends || null, p_focus: v.focus || null }, 'Assigned.'),
      'The coach can then record coaching visits for this person and add to their growth plan.'));
    bind('[data-endcoach]', 'click', (e, b) => formDialog('End this coaching', [{ name: 'on', label: 'Last day', type: 'date', required: true }], 'End',
      v => act('elevate_coach_end', { p_id: b.dataset.endcoach, p_on: v.on }, 'Ended.')));
    bind('[data-re]', 'click', (e, b) => formDialog('Change the appraiser', [{ name: 'appraiser', label: 'New appraiser', type: 'select', required: true, blank: 'Choose', options: people }, { name: 'reason', label: 'Why', type: 'textarea', required: true, full: true }], 'Change',
      v => act('elevate_assign', { p_cycle: null, p_employee: null, p_appraiser: v.appraiser, p_framework: null, p_evaluation: b.dataset.re, p_reason: v.reason }, 'Changed. The reason is in the history.')));
  },

  'Walkthrough forms': sharedPage('elevate', 'Walkthrough forms'),

  async 'Rules'() {
    const o = await soft(rpc('elevate_rules'), null);
    if (!o) return notYours('Rules');
    main().innerHTML = head('Rules', 'Where each rule behind educator appraisal comes from, whether it is in effect, and what this system actually read.') + `<p class="small muted">${esc(o.says)}</p>` +
      card('T-TESS 2: the three years', table(o.timeline, [{ h: 'School year', v: t => t.year }, { h: 'What TEA says', v: t => t.what }, { h: 'Standing', v: t => t.status }], { search: false }) + `<p class="small muted">Source: ${esc(o.timeline_source)}.</p>`) +
      card('Sources', table(o.sources, [{ h: 'Source', html: s => `<a href="${esc(s.url)}" target="_blank" rel="noopener"><b>${esc(s.citation)}</b></a><div class="small">${esc(s.title)}</div><div class="small muted">${esc(s.applies_to)}</div>` },
          { h: 'Standing', html: s => `${pill(s.status, STONE[s.status])}<div class="small muted">${esc(s.kind)}</div>` },
          { h: 'What was read', html: s => s.read_on ? `<div class="small">${esc(s.read)}</div><div class="small muted">Read ${esc(day(s.read_on))}</div>` : pill('Not read', 'warn') }, { h: 'What the system takes from it', v: s => s.says }], { limit: 50 })) +
      card(`The rules in the legal baseline (${o.baseline || ''})`, table(o.rules || [], [{ h: 'Rule', html: r => `<b>${esc(r.title)}</b> <span class="small muted">${esc(r.rule_id)}</span><div class="small">${esc(r.says)}</div>${r.note ? `<div class="small muted">${esc(r.note)}</div>` : ''}` },
          { h: 'Source', html: r => `<a href="${esc(r.url)}" target="_blank" rel="noopener">${esc(r.citation)}</a><div class="small muted">In force since ${esc(day(r.in_force_since))}; read ${esc(day(r.read_on))}</div>` },
          { h: 'Applies to', v: r => r.applies }, { h: '', html: r => pill(r.counted ? 'Counted' : r.kind === 'gate' || r.kind === 'check' ? 'Enforced' : 'Shown', r.counted ? 'ok' : '') }], { limit: 80 }) +
        '<p class="small muted">Every number Elevate counts comes from these rules, never from code. The rules proposed on December 4, 2026 are not among them: a proposed rule requires nothing. No attorney has reviewed these readings.</p>');
  },
};
export default pages;
