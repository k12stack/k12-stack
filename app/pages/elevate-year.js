// Elevate Stack, phases 4 and 6 to 12 (0191 to 0198): the Texas rules counted on each appraisal, student growth,
// principals, notices and the report, calibration, the Teacher Incentive Allotment workspace, drafting help, and how
// the records are kept. The pieces of one appraisal are exported to elevate.js; the rest are screens of their own.
// Every date and number shown comes from the server, which reads it from the legal baseline. Nothing here scores anyone.
import { zone } from '../today.js';
import { main, esc, day, num, rpc, act, head, card, table, pill, bind, formDialog as uiFormDialog, sb, toast, noAccess, belongsTo, problem, trouble, plainError, loadWords } from '../ui.js';
import { part, partFailed, outLink } from '../parts.js';
import { callFunction } from '../cloud.js';

// Students are never named in an evaluation (owner decision, 0207): every box someone writes about a teacher says so.
const NO_NAMES = 'Never name a student. Write "a student".';
const RECORD_FIELDS = new Set(['names', 'description', 'expected', 'note']);
const formDialog = (title, fields, ...rest) => uiFormDialog(title, (fields || []).map(f => f.type === 'textarea' && !RECORD_FIELDS.has(f.name)
  ? { ...f, help: f.help ? `${f.help} ${/name students|student/i.test(f.help) ? '' : NO_NAMES}`.trim() : NO_NAMES } : f), ...rest);

const soft = async (p, d) => { try { const v = await p; return v ?? d; } catch { return d; } };
const SAMPLE = pill('Sample data', 'warn');
const here = (view, params) => { const s = new URLSearchParams(params || {}).toString(); return `#/elevate/${view}${s ? '?' + s : ''}`; };
const DTONE = { Met: 'ok', Late: 'bad', Overdue: 'bad', 'Due soon': 'warn', Open: '', Closed: '', 'Not counted': 'warn' };
const cite = r => r ? `<a class="small" href="${esc(r.url || '#')}" target="_blank" rel="noopener">${esc(r.citation)}</a>` : '';
const yesNo = ['No', 'Yes'];
const levelOptions = levels => (levels || []).map(l => ({ value: String(l.rank), label: l.name }));
const codesOf = text => String(text || '').split(/[\s,]+/).map(s => s.trim()).filter(Boolean);

// The dates the rules set for one appraisal, counted on the district's instructional calendar.
function datesCard(o) {
  const d = o.deadlines || {};
  return card('Dates the rules set', (d.calendar ? `<p class="small muted">Counted on the ${esc(d.school_year || '')} instructional calendar.</p>`
      : '<p>The district\'s instructional calendar does not cover this cycle yet, so no date is counted. Load School years and School calendar days on Import. It is the one calendar everyone uses. Where the district has Student Records, that office keeps it.</p>') +
    table(d.items || [], [{ h: 'Step', html: x => `<b>${esc(x.what)}</b>${x.note ? `<div class="small muted">${esc(x.note)}</div>` : ''}` }, { h: 'Who', v: x => x.who },
      { h: 'Date', html: x => x.due ? `${x.window ? 'Open until' : 'By'} ${esc(day(x.due))}` : '<span class="muted">Not counted</span>' },
      { h: 'Done', html: x => x.done ? esc(day(x.done)) : '' }, { h: '', html: x => pill(x.status, DTONE[x.status] || '') }, { h: 'Rule', html: x => cite(x.rule) }], { search: false, empty: 'Nothing is counted yet.' }) +
    `<p class="small muted">${esc(d.working_day || '')} A late step is marked, never refused.</p>`);
}

// The Educator Effectiveness office tracking an appraisal it may not open (setting elevate_office_reads, Educ. Code 21.355).
export function trackingPage(o, back) {
  main().innerHTML = head(`Appraisal: ${esc(o.employee)}`, `${esc(o.framework.short)}, version ${esc(o.framework.version)}. ${esc(o.cycle)}. Appraiser: ${esc(o.appraiser)}${o.campus ? `. ${esc(o.campus)}` : ''}.`, `<a class="btn" href="${back}">Back</a>`) +
    `<p class="small muted">${esc(o.says)}</p>` +
    card('Where it stands', `<p>${pill(o.status, o.status === 'Closed' ? 'ok' : '')} ${o.scope === 'Less frequent' ? pill('Less-frequent year', '') : ''}</p>` +
      `<p class="small">Summative shared: ${o.summative_shared_at ? esc(day(o.summative_shared_at)) : 'not yet'}. Receipt acknowledged: ${o.acknowledged_at ? esc(day(o.acknowledged_at)) : 'not yet'}. Closed: ${o.closed_at ? esc(day(o.closed_at)) : 'not yet'}.</p>` +
      (o.orientation?.needed ? `<p class="small">T-TESS orientation: ${o.orientation.held_on ? esc(day(o.orientation.held_on)) : pill('Not recorded', 'warn')}</p>` : '')) +
    (o.rulebook === 'T-TESS' ? datesCard(o) : '') +
    ((o.second_appraisals || []).length ? card('Second appraisals', table(o.second_appraisals, [{ h: 'Of', v: x => x.scope }, { h: 'Asked', html: x => `${esc(day(x.requested_at))} ${x.late ? pill('After the window', 'warn') : ''}` },
      { h: 'Second appraiser', v: x => x.second_appraiser || 'Not yet assigned' }, { h: '', html: x => pill(x.status, '') }], { search: false }) + '<p class="small muted">Assign a second appraiser on Calendar.</p>') : '') +
    card('Releases', table(o.releases || [], [{ h: 'Released to', html: r => `<b>${esc(r.to_name)}</b><div class="small muted">${esc(r.basis)}</div>` }, { h: 'Asked', v: r => day(r.requested_on) }, { h: 'Released', v: r => day(r.released_at) }],
      { search: false, empty: 'Never released. An evaluation is confidential.' }), o.can_release ? '<button class="ghost" id="y-release">Release it</button>' : '');
  bindYear(o, o.id);
}

// ------------------------------------------------------------------ the parts of one appraisal
export function yearCards(o) {
  const me = o.role, shared = ['Summative shared', 'Acknowledged', 'Closed'].includes(o.status), open = ['Assigned', 'In progress'].includes(o.status);
  const d = o.deadlines || {}, items = d.items || [], g = o.growth || {}, levels = o.framework?.levels || [];
  const out = [];
  if ((o.advice || []).length) out.push(card('Beside every rating', o.advice.map(a => `<p class="small"><b>${esc(a.title)}.</b> ${esc(a.says)} ${cite(a)}</p>`).join('')));
  if (o.rulebook === 'T-TESS') out.push(datesCard(o));
  if (o.rulebook === 'T-TESS' && o.orientation?.needed) out.push(card('T-TESS orientation', `<p class="small">${o.orientation.held_on ? `Held ${esc(day(o.orientation.held_on))}.` : pill('Not recorded', 'warn') + ' This teacher is new to T-TESS in the district, so no formal observation is recorded until two weeks after it (19 TAC 150.1003(d)(1); 150.1006).'}</p>`,
    me === 'appraiser' && !o.orientation.held_on ? '<button class="ghost" id="y-orient">Record the orientation</button>' : ''));
  // written agreements
  if (o.rulebook === 'T-TESS' && (me === 'employee' || me === 'appraiser' || me === 'office')) {
    const seg = (o.consents || []).find(k => k.kind === 'Observation in segments'), lf = (o.consents || []).find(k => k.kind === 'Less-frequent appraisal');
    out.push(card('Written agreements', `<p class="small"><b>Observation in segments.</b> Shorter observations that add up to 45 minutes count only with the written consent of the teacher and the appraiser (19 TAC 150.1003(g)).
        Teacher: ${seg?.employee_at ? esc(day(seg.employee_at)) : 'not yet'}. Appraiser: ${seg?.appraiser_at ? esc(day(seg.appraiser_at)) : 'not yet'}.</p>` +
      (o.less_frequent ? `<p class="small"><b>Less often than every year.</b> ${o.scope === 'Less frequent' ? 'This year is a less-frequent year.' : lf?.employee_at ? `You agreed in writing on ${esc(day(lf.employee_at))}.` : 'The district offers it to teachers who qualify and agree in writing.'}
          ${o.less_frequent.ok ? 'The conditions of 19 TAC 150.1003(l) are met.' : `Not available this year: ${esc((o.less_frequent.why || []).join(' '))}`}</p>` : ''),
      [open && me !== 'office' && !(me === 'employee' ? seg?.employee_at : seg?.appraiser_at) ? '<button class="ghost" data-consent="Observation in segments">Agree to observation in segments</button>' : '',
       open && me === 'employee' && o.less_frequent && !lf?.employee_at ? ' <button class="ghost" data-consent="Less-frequent appraisal">Agree to a less-frequent year</button>' : '',
       open && me === 'office' && o.less_frequent?.ok && lf?.employee_at && o.scope !== 'Less frequent' ? ' <button class="ghost" id="y-lf">Record a less-frequent year</button>' : ''].join('')));
  }
  // student performance or campus growth
  if (g.code) out.push(card(g.label, `<p class="small muted">${esc(g.rule?.says || '')} ${cite(g.rule)}</p>` +
    table(g.results || [], [{ h: 'Measure', html: r => `<b>${esc(r.measure)}</b> ${r.sample ? SAMPLE : ''}<div class="small muted">${esc(r.kind)}. ${esc(r.method)}</div>` },
      { h: 'Students', html: r => `${num(r.met)} of ${num(r.students)} met expected growth${r.small ? `<div class="small">${pill('A small group', 'warn')} Fewer than ${num(g.small_n)} students: a few can move it a long way.</div>` : ''}` },
      { h: 'Period', v: r => r.period }, { h: 'Expected growth means', v: r => r.expected }], { search: false, empty: 'No result is entered yet.' }) +
    (g.rating ? `<p>${pill(g.term_kind === 'expectations' && g.rating.expectation ? g.rating.expectation : g.rating.level, '')}${g.rating.expectation && g.term_kind !== 'expectations' ? ` <span class="small muted">(${esc(g.rating.expectation.toLowerCase())})</span>` : ''}</p><p class="small">${esc(g.rating.rationale)}</p>`
      : `<p class="small muted">${me === 'appraiser' ? 'Not rated yet.' : 'Shown when the summative is shared.'}</p>`) +
    '<p class="small muted">The appraiser rates this beside the results. Nothing calculates it, and no result is turned into a score.</p>',
    me === 'appraiser' && open ? `<button class="ghost" id="y-result">Enter a result</button> <button class="ghost" id="y-sp">${g.rating ? 'Change the rating' : 'Rate'}</button>` : ''));
  // a principal's year
  if (o.kind === 'Principal') out.push(card('The principal\'s year', table(o.principal_steps || [], [{ h: 'Conference', v: s => s.step }, { h: '', html: s => pill(s.done ? 'Held' : 'Not yet', s.done ? 'ok' : 'warn') }], { search: false }) +
      `<p class="small muted">A T-PESS year has a pre-evaluation, a mid-year and an end-of-year conference, at least one goal about the principal's own practice, and each goal rated (19 TAC 150.1022, 150.1023).</p>` +
      ((o.goal_ratings || []).length ? table(o.goal_ratings, [{ h: 'Goal rating', html: r => `${pill(r.level, '')} <span class="small">${esc(r.rationale)}</span>` }], { search: false }) : '') +
      ((o.self_assessments || []).length ? `<p><b>Self-assessment</b></p>${o.self_assessments.map(s => `<p class="small">${esc(s.body)} <span class="muted">${esc(day(s.at))}</span></p>`).join('')}` : ''),
    [me === 'employee' && o.status !== 'Closed' ? '<button class="ghost" id="y-self">Write a self-assessment</button>' : '', me === 'appraiser' && open ? ' <button class="ghost" id="y-goalrate">Rate a goal</button>' : ''].join('')));
  // second appraisals and changed ratings
  if ((o.second_appraisals || []).length || (me === 'employee' && o.status !== 'Closed' && o.rulebook)) out.push(card('Second appraisal', table(o.second_appraisals || [], [
      { h: 'Of', html: s => `<b>${esc(s.scope)}</b> <span class="small muted">asked ${esc(day(s.requested_at))}${s.late ? ', after the window' : ''}</span><div class="small">${esc(s.reason)}</div>` },
      { h: 'Second appraiser', v: s => s.second_appraiser || 'Not yet assigned' }, { h: 'Result', html: s => s.result ? esc(s.result) : pill(s.status, 'warn') },
      { h: '', html: s => s.mine && s.status === 'Assigned' ? `<button class="ghost" data-second="${esc(s.id)}">Record the result</button>` : '' }], { search: false, empty: 'None asked for.' }) +
    '<p class="small muted">A teacher may ask for a second appraisal by a different appraiser (Educ. Code 21.352(c); 19 TAC 150.1004). The district\'s written procedures decide which rating stands; a changed rating is kept beside the earlier one.</p>',
    me === 'employee' && o.status !== 'Closed' ? '<button class="ghost" id="y-ask">Ask for a second appraisal</button>' : ''));
  if ((o.changed || []).length) out.push(card('Ratings changed after the summative', table(o.changed, [{ h: 'Dimension', v: c => c.code }, { h: 'Was', html: c => pill(c.level || 'Does not apply', '') },
      { h: 'Why it changed', v: c => c.basis }, { h: 'Changed', v: c => day(c.replaced_at) }], { search: false })));
  // the report and releases
  if (o.summative_shared_at) out.push(card('The report', `<p class="small">The summative as it stands, with the framework version, a fingerprint of its own, and the confidentiality line of Educ. Code 21.355(a).</p>` +
      table(o.releases || [], [{ h: 'Released to', html: r => `<b>${esc(r.to_name)}</b><div class="small muted">${esc(r.basis)}</div>` }, { h: 'Asked', v: r => day(r.requested_on) }, { h: 'Released', v: r => day(r.released_at) },
        { h: 'Fingerprint', html: r => `<code>${esc(r.fingerprint.slice(0, 16))}</code>` }], { search: false, empty: 'Never released. An evaluation is confidential.' }),
    `<button class="ghost" id="y-print">Print the report</button>${o.can_release ? ' <button class="ghost" id="y-release">Release it</button>' : ''}${(me === 'appraiser' || me === 'second') && ['Summative shared', 'Acknowledged'].includes(o.status) ? ' <button class="ghost" id="y-amend">Change a rating</button>' : ''}`));
  return out.join('');
}

export function bindYear(o, id) {
  const g = o.growth || {}, levels = o.framework?.levels || [], dims = (o.domains || []).flatMap(d => d.dimensions);
  bind('[data-consent]', 'click', (e, b) => formDialog(b.dataset.consent, [], 'I agree in writing', () => act('elevate_consent', { p_evaluation: id, p_kind: b.dataset.consent }, 'Your agreement is recorded with today\'s date.'),
    b.dataset.consent === 'Observation in segments' ? 'Shorter observations that together make 45 minutes will count as the required observation (19 TAC 150.1003(g)). Both of you agree.' : 'You agree to be appraised less often than every year, as 19 TAC 150.1003(l) allows. A full appraisal is still due at least once every five years.'));
  bind('#y-lf', 'click', () => formDialog('Record a less-frequent year', [], 'Record it', () => act('elevate_scope_set', { p_evaluation: id, p_scope: 'Less frequent' }, 'Recorded.'),
    'This year: the goal-setting plan, student performance and a modified end-of-year conference (19 TAC 150.1003(l)).'));
  bind('#y-orient', 'click', () => formDialog('Record the T-TESS orientation', [{ name: 'held_on', label: 'Held on', type: 'date', required: true }, { name: 'how', label: 'How', type: 'select', options: ['Face to face', 'Online', 'Other'] }], 'Record',
    v => act('elevate_orientation_record', { p_employee: o.employee_id, p_framework_short: o.framework.short, p_held_on: v.held_on, p_how: v.how }, 'Recorded.')));
  bind('#y-result', 'click', () => formDialog('Enter a student growth result', [{ name: 'measure', label: 'Measure', type: 'select', required: true, blank: 'Choose', options: (g.measures || []).map(m => ({ value: m.id, label: m.name })) },
      { name: 'students', label: 'How many students', type: 'number', min: 1, required: true }, { name: 'met', label: 'How many met expected growth', type: 'number', min: 0, required: true },
      { name: 'period', label: 'Period it covers', required: true }, { name: 'note', label: 'Note', type: 'textarea', full: true }], 'Enter',
    v => act('elevate_growth_result', { p_fields: { ...v, evaluation: id } }, 'Entered. A correction later replaces it; this entry is kept.'), 'Two counts from the measure\'s source. No student is named in Elevate.'));
  bind('#y-sp', 'click', () => formDialog(g.label, [{ name: 'rank', label: 'Level', type: 'select', required: true, blank: 'Choose',
      options: g.terms ? g.terms.map(t => ({ value: String(t.rank), label: `${t.level} or ${t.expectation.toLowerCase()}` })) : levelOptions(levels) },
      { name: 'rationale', label: 'The reason, pointing at the results', type: 'textarea', required: true, full: true, value: g.rating?.rationale || '' }], 'Record my rating',
    v => act('elevate_rate', { p_evaluation: id, p_code: g.code, p_rank: Number(v.rank), p_rationale: v.rationale, p_not_applicable: false }, 'Recorded.'), 'Your judgment beside the results. Nothing calculates it.'));
  bind('#y-self', 'click', () => formDialog('My self-assessment', [{ name: 'body', label: 'Self-assessment', type: 'textarea', required: true, full: true }], 'Save', v => act('elevate_self_assess', { p_evaluation: id, p_body: v.body }, 'Saved as written.')));
  bind('#y-goalrate', 'click', () => formDialog('Rate a goal', [{ name: 'goal', label: 'Goal', type: 'select', required: true, blank: 'Choose', options: (o.goals || []).filter(x => x.status !== 'Draft').map(x => ({ value: x.id, label: x.statement.slice(0, 80) })) },
      { name: 'rank', label: 'Level', type: 'select', required: true, blank: 'Choose', options: levelOptions(levels) }, { name: 'rationale', label: 'The reason', type: 'textarea', required: true, full: true }], 'Record',
    v => act('elevate_goal_rate', { p_goal: v.goal, p_rank: Number(v.rank), p_rationale: v.rationale }, 'Recorded.')));
  bind('#y-ask', 'click', () => formDialog('Ask for a second appraisal', [{ name: 'observation', label: 'Of', type: 'select', blank: 'The summative', options: (o.visits || []).filter(v => v.status === 'Shared' && v.in_appraisal).map(v => ({ value: v.id, label: `The ${v.kind.toLowerCase()} of ${day(v.started_at)}` })) },
      { name: 'reason', label: 'What you disagree with', type: 'textarea', required: true, full: true }], 'Ask',
    v => act('elevate_second_request', { p_evaluation: id, p_observation: v.observation || null, p_reason: v.reason }, 'Asked. The office assigns a different appraiser.'), 'Ask within 10 working days of receiving the summary or summative (19 TAC 150.1004). A request after that is kept and marked late.'));
  bind('[data-second]', 'click', (e, b) => formDialog('Record the second appraisal', [{ name: 'result', label: 'What the second appraisal found', type: 'textarea', required: true, full: true }], 'Record',
    v => act('elevate_second_record', { p_id: b.dataset.second, p_result: v.result }, 'Recorded.'), 'To change a rating, use "Change a rating" on the report card first. The earlier rating is kept beside it.'));
  bind('#y-amend', 'click', () => formDialog('Change a rating after the summative', [{ name: 'code', label: 'What', type: 'select', required: true, blank: 'Choose', options: [...dims.map(m => ({ value: m.code, label: `${m.code} ${m.name}` })), ...(g.code ? [{ value: g.code, label: g.label }] : [])] },
      { name: 'rank', label: 'Level', type: 'select', required: true, blank: 'Choose', options: levelOptions(levels) }, { name: 'rationale', label: 'Why it changes', type: 'textarea', required: true, full: true }], 'Change it',
    v => act('elevate_rate_amend', { p_evaluation: id, p_code: v.code, p_rank: Number(v.rank), p_rationale: v.rationale }, 'Changed. The earlier rating is kept and the summative goes to the employee again.'),
    'Only documentation gathered after the end-of-year conference (19 TAC 150.1003(k)), or a second appraisal, changes a rating.'));
  bind('#y-release', 'click', () => formDialog('Release the evaluation', [{ name: 'basis', label: 'Under', type: 'select', required: true, blank: 'Choose',
      options: [{ value: 'hiring', label: 'A school where the person applied asked for it (Educ. Code 21.355(c))' }, { value: 'agency', label: 'TEA asked for it for an investigation (Educ. Code 21.355(d))' }] },
      { name: 'to_name', label: 'Who asked', required: true }, { name: 'requested_on', label: 'Asked on', type: 'date', required: true }, { name: 'request_note', label: 'What was asked and how it reached the district', type: 'textarea', required: true, full: true }], 'Release',
    async v => { const r = await act('elevate_release', { p_evaluation: id, p_fields: v }, 'Released and logged. The employee sees the release.'); if (r?.report) printReport(r.report); },
    'An evaluation is confidential and not subject to the Public Information Act (Educ. Code 21.355(a)). It is released only on these two grounds.'));
  bind('#y-print', 'click', async () => { const r = await soft(rpc('elevate_report', { p_evaluation: id }), null); if (r?.allowed) printReport(r); });
}

function printReport(r) {
  const w = window.open('', '_blank'); if (!w) return;
  const rows = (r.ratings || []).map(x => `<tr><td>${esc(x.code)} ${esc(x.name)}</td><td>${esc(x.not_applicable ? 'Does not apply' : x.level || 'Not rated')}</td><td>${esc(x.rationale || '')}</td></tr>`).join('');
  w.document.write(`<!doctype html><html><head><meta charset="utf-8"><title>Summative appraisal, ${esc(r.employee)}</title><style>body{font:14px/1.45 system-ui,sans-serif;margin:2rem;max-width:60rem}table{border-collapse:collapse;width:100%}td,th{border:1px solid currentColor;padding:.3rem .5rem;vertical-align:top;text-align:left}.c{border:2px solid currentColor;padding:.5rem;margin:1rem 0}</style></head><body>
    <p class="c"><b>${esc(r.confidential)}</b></p><h1>Summative appraisal: ${esc(r.employee)}</h1>
    <p>${esc(r.role || '')}${r.campus ? `, ${esc(r.campus)}` : ''}. Cycle: ${esc(r.cycle)}. Appraiser: ${esc(r.appraiser)}. Framework: ${esc(r.framework.name)} (${esc(r.framework.short)}), version ${esc(r.framework.version)}, fingerprint ${esc(r.framework.fingerprint || '')}.</p>
    <table><tr><th>Dimension</th><th>Level</th><th>Reason</th></tr>${rows}</table>
    ${r.growth ? `<h2>${r.growth.code === 'CG' ? 'Campus growth' : 'Student performance'}</h2><p>${esc(r.growth.level)}${r.growth.expectation ? ` (${esc(r.growth.expectation.toLowerCase())})` : ''}. ${esc(r.growth.rationale)}</p>` : ''}
    ${(r.results || []).map(x => `<p>${esc(x.measure)}: ${num(x.met)} of ${num(x.students)} students met expected growth (${esc(x.period)}).</p>`).join('')}
    ${(r.goals || []).length ? `<h2>Goals</h2>${r.goals.map(x => `<p><b>${esc(x.kind)}:</b> ${esc(x.statement)} ${x.level ? `(${esc(x.level)})` : ''}</p>`).join('')}` : ''}
    ${(r.changed || []).length ? `<h2>Ratings changed after the summative</h2>${r.changed.map(x => `<p>${esc(x.code)} was ${esc(x.level || '')}: ${esc(x.basis)}, ${esc(day(x.replaced_at))}</p>`).join('')}` : ''}
    ${(r.responses || []).length ? `<h2>The employee's written response</h2>${r.responses.map(x => `<p>${esc(x.body)}</p>`).join('')}` : ''}
    <p>Shared ${esc(day(r.summative_shared_at))}${r.acknowledged_at ? `; receipt acknowledged ${esc(day(r.acknowledged_at))} (acknowledging is not agreeing)` : ''}.</p>
    <p><small>Fingerprint of this report: ${esc(r.fingerprint)}</small></p></body></html>`);
  w.document.close(); w.focus(); w.print();
}

// ------------------------------------------------------------------ files and voice notes on a visit (0201)
// The bytes go to the private elevate-visit-files bucket, at the place the server names; who may read them is who may
// read the visit. A voice note is recorded in the browser; its transcript is typed (a recording is never sent to a model, 0203).
const sha256 = async blob => [...new Uint8Array(await crypto.subtle.digest('SHA-256', await blob.arrayBuffer()))].map(b => b.toString(16).padStart(2, '0')).join('');
const size = n => n >= 1048576 ? `${(n / 1048576).toFixed(1)} MB` : `${Math.max(1, Math.round(n / 1024))} KB`;
const mins = s => s ? `${Math.floor(s / 60)}:${String(s % 60).padStart(2, '0')}` : '';
const ATTACH = 'application/pdf,image/png,image/jpeg,image/heic,image/webp';

export function visitFilesCard(o) {
  const mine = o.role === 'observer', open = mine && o.status !== 'Discarded', draft = o.status === 'Draft';
  return card('Files and voice notes', table(o.files || [], [
      { h: 'File', html: f => `${pill(f.kind, f.kind === 'Voice note' ? 'warn' : '')} <b>${esc(f.name)}</b><div class="small muted">${esc(size(f.bytes))}${f.seconds ? `, ${esc(mins(f.seconds))}` : ''}</div>` },
      { h: 'Transcript', html: f => f.kind !== 'Voice note' ? '' : f.transcript ? `<div class="small">${esc(f.transcript).replace(/\n/g, '<br>')}</div><div class="small muted">${f.transcript_by === 'model' ? `Drafted by ${esc(f.transcript_model || 'a model')}; check it against the recording` : 'Typed by the observer'}</div>` : '<span class="small muted">None yet</span>' },
      { h: '', html: f => `${f.sample ? '<span class="small muted">Sample: no file stored</span>' : `<button class="ghost" data-open="${esc(f.path)}">Open</button>`}${open && f.kind === 'Voice note' ? ` <button class="ghost" data-tx="${esc(f.id)}">Transcript</button>` : ''}${mine && draft ? ` <button class="ghost" data-rm="${esc(f.id)}" data-path="${esc(f.path)}">Remove</button>` : ''}` }],
      { search: false, empty: 'No file or voice note on this visit.' }) +
    (open ? `<div class="formactions" style="margin-top:1rem"><label class="btn ghost">Attach a PDF or photo<input type="file" id="elv-attach" accept="${ATTACH}" hidden></label>
        <button class="ghost" id="elv-rec">Record a voice note</button> <span id="elv-rec-state" class="small muted"></span></div>
      <p class="small muted">Files stay with the visit: you see them now, and the employee and the appraiser see them once the visit is shared. Do not record or photograph students. A shared visit keeps its files.</p>` : '') +
    (!mine && (o.files || []).length ? '<p class="small muted">Shared with the visit. Files are kept as part of the visit\'s record.</p>' : ''));
}

async function storeVisitFile(o, blob, kind, name, seconds) {
  if (!sb) throw new Error('This isn\'t connected here yet. Tell your technology office.');
  const hash = await sha256(blob);
  const ext = kind === 'Voice note' ? (blob.type.split('/')[1] || 'webm').split(';')[0].slice(0, 5) : (name.split('.').pop() || '').slice(0, 5);
  const path = await rpc('elevate_visit_file_path', { p_observation: o.id, p_sha256: hash, p_ext: ext });
  if (!path) throw new Error('Files are added by the visit\'s observer.');
  const { error } = await sb.storage.from('elevate-visit-files').upload(path, blob, { contentType: blob.type || 'application/octet-stream', upsert: false });
  if (error && !/exists|Duplicate/i.test(error.message)) throw trouble(error);
  return act('elevate_visit_file_add', { p_fields: { observation: o.id, kind, name, path, sha256: hash, mime: blob.type, bytes: blob.size, seconds: seconds || null } },
    kind === 'Voice note' ? 'Voice note saved with the visit.' : 'Attached.');
}

export function bindVisitFiles(o) {
  const files = o.files || [];
  bind('[data-open]', 'click', async (e, b) => {
    if (!sb) return toast('This isn\'t connected here yet. Tell your technology office.', 'bad');
    const { data, error } = await sb.storage.from('elevate-visit-files').createSignedUrl(b.dataset.open, 120);
    if (error || !data?.signedUrl) return toast("We couldn't open that file. Try again in a moment.", 'bad');
    window.open(data.signedUrl, '_blank', 'noopener');
  });
  bind('#elv-attach', 'change', async e => {
    const f = e.target.files?.[0]; if (!f) return;
    if (f.size > 25 * 1048576) return toast('Files up to 25 MB.', 'bad');
    try { await storeVisitFile(o, f, 'Attachment', f.name); } catch (x) { toast(plainError(x), 'bad'); }
  });
  let rec = null, chunks = [], started = 0;
  bind('#elv-rec', 'click', async (e, b) => {
    const state = document.getElementById('elv-rec-state');
    if (rec && rec.state === 'recording') { rec.stop(); b.textContent = 'Record a voice note'; return; }
    if (!navigator.mediaDevices?.getUserMedia || typeof MediaRecorder === 'undefined') return toast('This browser cannot record. Attach a recording instead.', 'bad');
    let stream;
    try { stream = await navigator.mediaDevices.getUserMedia({ audio: true }); } catch { return toast('The microphone was not allowed.', 'bad'); }
    const type = ['audio/webm;codecs=opus', 'audio/webm', 'audio/mp4', 'audio/ogg'].find(t => MediaRecorder.isTypeSupported?.(t)) || '';
    rec = new MediaRecorder(stream, type ? { mimeType: type } : undefined); chunks = []; started = Date.now();
    rec.ondataavailable = ev => { if (ev.data?.size) chunks.push(ev.data); };
    rec.onstop = async () => {
      stream.getTracks().forEach(t => t.stop());
      const seconds = Math.max(1, Math.round((Date.now() - started) / 1000));
      const blob = new Blob(chunks, { type: (rec.mimeType || type || 'audio/webm').split(';')[0] });
      if (state) state.textContent = 'Saving…';
      try { await storeVisitFile(o, blob, 'Voice note', `Voice note, ${new Date(started).toLocaleTimeString([], { timeZone: zone.tz, hour: 'numeric', minute: '2-digit' })}`, seconds); }
      catch (x) { toast(plainError(x), 'bad'); if (state) state.textContent = ''; }
    };
    rec.start(1000); b.textContent = 'Stop and save';
    if (state) state.textContent = 'Recording…';
  });
  bind('[data-tx]', 'click', (e, b) => { const f = files.find(x => x.id === b.dataset.tx);
    formDialog('Transcript', [{ name: 'text', label: 'What the voice note says', type: 'textarea', full: true, value: f?.transcript || '' }], 'Save',
      v => act('elevate_visit_file_transcript', { p_id: b.dataset.tx, p_text: v.text, p_by: 'observer', p_model: null }, 'Saved.'), 'Your working text. It is shared with the visit, as the recording is.'); });
  bind('[data-rm]', 'click', (e, b) => formDialog('Remove this file', [], 'Remove', async () => {
    if (sb) { const { error } = await sb.storage.from('elevate-visit-files').remove([b.dataset.path]); if (error) return toast("We couldn't remove that file. Nothing changed. Try again in a moment.", 'bad'); }
    await act('elevate_visit_file_remove', { p_id: b.dataset.rm }, 'Removed.');
  }, 'It is removed from the draft and from storage. Once a visit is shared, its files are kept.'));
}

// ------------------------------------------------------------------ a person's own AI key (Core, 0201)
export async function myKeyLine() {
  const k = await soft(rpc('ai_my_key_status'), null);
  if (!k || k.allowed === false || !k.district_allows) return '';
  return `<p class="small">${k.has_key ? `Using your own key: ${esc(k.provider === 'anthropic' ? 'Anthropic' : 'OpenAI')}, ${esc(k.model)}, ending ${esc(k.last4)}. ` : 'You can use your own AI key for drafting help.'}
    <button class="ghost" id="elv-key">${k.has_key ? 'Change' : 'Add my key'}</button>${k.has_key ? ' <button class="ghost" id="elv-key-rm">Remove</button>' : ''}</p>`;
}
export function bindMyKey() {
  bind('#elv-key', 'click', () => formDialog('Your own AI key', [
      { name: 'provider', label: 'Provider', type: 'select', required: true, options: [{ value: 'anthropic', label: 'Anthropic' }, { value: 'openai', label: 'OpenAI, or a server that speaks its shape' }] },
      { name: 'model', label: 'Model', required: true, placeholder: 'as your provider spells it' },
      { name: 'key', label: 'API key', type: 'password', required: true, full: true },
      { name: 'base_url', label: 'Server address (OpenAI-shaped servers only)', full: true, placeholder: 'https://… (leave blank for OpenAI)' }], 'Save my key',
    v => act('ai_my_key_save', { p_provider: v.provider, p_model: v.model, p_key: v.key, p_base_url: v.base_url || null }, 'Saved. Your key is encrypted and never shown again.'),
    'Used only when you ask for drafting help. Names, IDs, campuses, emails and phone numbers are removed before anything is sent, and recordings are never sent. Each suggestion names the model that made it.'));
  bind('#elv-key-rm', 'click', () => act('ai_my_key_remove', {}, 'Your key was removed.'));
}

// Drafting help on a visit: the observer's own draft only.
export async function visitHelp(id) {
  const box = document.getElementById('elv-help'); if (!box) return;
  const { v: s, e: gone } = await part(rpc('elevate_suggestions', { p_observation: id }));
  if (gone) return partFailed(box, gone, () => visitHelp(id), 'Drafting help');
  if (!s || s.allowed === false) { box.innerHTML = ''; return; }
  const show = g => g.kind === 'Dimensions' ? `<div class="small">"${esc(g.content.body)}"</div>${(g.content.codes || []).map(c => `<div class="small">${pill(c.code, '')} ${esc(c.name)}</div>`).join('')}`
    : g.kind === 'Organize notes' ? (g.content.pieces || []).map(p => `<div class="small">- ${esc(p.body)} ${(p.codes || []).map(c => pill(c.code, '')).join(' ')}</div>`).join('')
    : ['observed', 'shows', 'matters', 'working', 'improve', 'support'].filter(k => g.content[k]).map(k => `<div class="small"><b>${esc(k)}:</b> ${esc(g.content[k])}</div>`).join('') + (g.content.note ? `<div class="small muted">${esc(g.content.note)}</div>` : '');
  const keyLine = await myKeyLine();
  box.innerHTML = card('Drafting help', `<p class="small muted">${esc(s.says)}</p>` + keyLine + '<p class="small muted">Before anything goes to a model, names, IDs, campuses, emails and phone numbers are taken out, and the visit\'s people become "the teacher" or "the observer". Write "a student", never a student\'s name.</p>' + table(s.pending, [{ h: 'Suggestion', html: g => `<b>${esc(g.kind)}</b> ${pill(g.made_by === 'model' ? `By ${g.model}` : 'By rules', g.made_by === 'model' ? 'warn' : '')}${show(g)}` },
      { h: '', html: g => `<button class="ghost" data-take="${esc(g.id)}">Accept</button> <button class="ghost" data-drop="${esc(g.id)}">Decline</button>` }], { search: false, empty: 'No suggestion waiting.' }),
    '<button class="ghost" data-ask="Dimensions">Suggest dimensions</button> <button class="ghost" data-ask="Organize notes">Organize my notes</button> <button class="ghost" data-ask="Feedback draft">Gather a first draft</button>');
  const ask = async kind => {
    // the drafting service decides whether a model may be used; with no service deployed, the rules in the database answer
    let r = null;
    try { r = await callFunction('elevate-assist', '/suggest', { observation: id, kind }); } catch { r = null; }
    if (!r || r.error) await act('elevate_suggest', { p_observation: id, p_kind: kind, p_note: null }, 'Suggested by rules.'); else await act('elevate_suggestions', { p_observation: id }, r.made_by === 'model' ? `Suggested by ${r.model}.` : 'Suggested by rules.');
  };
  bind('[data-ask]', 'click', (e, b) => ask(b.dataset.ask));
  bindMyKey();
  bind('[data-take]', 'click', (e, b) => act('elevate_suggestion_decide', { p_id: b.dataset.take, p_accept: true }, 'Accepted. Nothing was shared or rated.'));
  bind('[data-drop]', 'click', (e, b) => act('elevate_suggestion_decide', { p_id: b.dataset.drop, p_accept: false }, 'Declined.'));
}

// ------------------------------------------------------------------ screens
const pages = {
  async 'Calendar'() {
    const o = await soft(rpc('elevate_calendar'), null);
    if (!o) { noAccess('Calendar', belongsTo('Educator Effectiveness')); return; }
    const office = await (o.office ? soft(rpc('elevate_office'), null) : null);
    const evLink = x => here(x.mine ? 'my-appraisal' : 'command-center', { e: x.evaluation });
    main().innerHTML = head('Calendar', esc(o.says)) +
      card('What is due', table(o.due || [], [{ h: 'Step', html: x => `<a href="${evLink(x)}"><b>${esc(x.what)}</b></a><div class="small muted">${esc(x.employee)}, appraised by ${esc(x.appraiser)}</div>` },
        { h: 'Who', v: x => x.who }, { h: 'Date', html: x => x.due ? esc(day(x.due)) : '<span class="muted">Not counted</span>' }, { h: '', html: x => pill(x.status, DTONE[x.status] || '') }, { h: 'Rule', html: x => cite(x.rule) }],
        { empty: 'Nothing is due in an open T-TESS appraisal.' })) +
      (o.office ? card('Cycle calendars', table(o.cycles || [], [{ h: 'Cycle', html: c => `<b>${esc(c.name)}</b> <span class="small muted">${esc(day(c.starts))} to ${esc(day(c.ends))}</span>` },
          { h: 'Instructional calendar', html: c => c.school_year ? `${esc(c.school_year.name)}: ${esc(day(c.school_year.first_instruction))} to ${esc(day(c.school_year.last_instruction))}<div class="small muted">${num(c.school_year.instruction_days)} instruction days, ${num(c.school_year.staff_days)} staff days</div>` : pill('Not set up', 'warn') },
          { h: 'Appraisal calendar given to teachers', html: c => c.calendar_given_on ? `${esc(day(c.calendar_given_on))} ${c.calendar_late ? pill('Late', 'bad') : ''}` : c.calendar_due ? `Due by ${esc(day(c.calendar_due))}` : '' },
          { h: '', html: c => `<button class="ghost" data-cal="${esc(c.id)}">Record the day given</button>` }], { search: false }) +
          '<p class="small muted">Dates are counted on the district\'s instructional calendar, the one calendar everyone uses. Load School years and School calendar days on Import, or in Student Records where the district has it. A working day is an instruction or staff day on it. The appraisal calendar is given to teachers within three weeks of the first day of instruction (19 TAC 150.1003(d)).</p>') +
        card('Orientation needed', table(o.orientation || [], [{ h: 'Teacher', v: x => x.employee }, { h: 'Framework', v: x => x.framework }, { h: 'Held', html: x => x.held_on ? esc(day(x.held_on)) : pill('Not recorded', 'warn') },
          { h: '', html: x => x.held_on ? '' : `<button class="ghost" data-orient="${esc(x.evaluation)}">Record</button>` }], { search: false, empty: 'No teacher new to T-TESS this year.' })) +
        card('Second appraisals asked for', table(o.second_appraisals || [], [{ h: 'Employee', html: s => `<a href="${here('command-center', { e: s.evaluation })}">${esc(s.employee)}</a> <span class="small muted">first appraiser ${esc(s.first_appraiser)}</span>` },
          { h: 'Of', html: s => `${esc(s.scope)} ${s.late ? pill('After the window', 'warn') : ''}` }, { h: 'Second appraiser', v: s => s.second_appraiser || '' },
          { h: '', html: s => s.status === 'Requested' ? `<button class="ghost" data-assign="${esc(s.id)}">Assign</button>` : pill(s.status, '') }], { search: false, empty: 'None open.' })) +
        card('Administrators not appraised in 15 months', table(o.administrators || [], [{ h: 'Name', html: x => `<b>${esc(x.name)}</b> <span class="small muted">${esc(x.title || '')}</span>` },
          { h: 'Last closed appraisal', v: x => x.last_closed ? day(x.last_closed) : 'None' }, { h: 'Rule', html: x => cite(x.rule) }], { search: false, empty: 'Every administrator has a closed appraisal in the last 15 months.' }) +
          '<p class="small muted">District funds may not pay an administrator not appraised in the preceding 15 months (Educ. Code 21.354(d)). The list is a check for the office and the chief, not a payroll decision.</p>') : '');
    bind('[data-cal]', 'click', (e, b) => { const c = o.cycles.find(x => x.id === b.dataset.cal);
      formDialog(`Appraisal calendar for ${c.name}`, [{ name: 'given', label: 'Given to teachers on', type: 'date', required: true, value: c.calendar_given_on || '' }], 'Save',
        v => act('elevate_cycle_calendar', { p_cycle: c.id, p_given_on: v.given }, 'Saved.')); });
    bind('[data-orient]', 'click', (e, b) => { const x = o.orientation.find(y => y.evaluation === b.dataset.orient);
      formDialog(`Orientation: ${x.employee}`, [{ name: 'held_on', label: 'Held on', type: 'date', required: true }, { name: 'how', label: 'How', type: 'select', options: ['Face to face', 'Online', 'Other'] }], 'Record',
        async v => { const ev = await soft(rpc('elevate_evaluation', { p_id: x.evaluation }), null); await act('elevate_orientation_record', { p_employee: ev?.employee_id, p_framework_short: x.framework, p_held_on: v.held_on, p_how: v.how }, 'Recorded.'); }); });
    bind('[data-assign]', 'click', (e, b) => formDialog('Assign a second appraiser', [{ name: 'who', label: 'Second appraiser', type: 'select', required: true, blank: 'Choose',
        options: (office?.people || []).map(p => ({ value: p.id, label: `${p.name}${p.title ? `, ${p.title}` : ''}` })) }], 'Assign',
      v => act('elevate_second_assign', { p_id: b.dataset.assign, p_appraiser: v.who }, 'Assigned.'), 'Not the first appraiser and not the employee (Educ. Code 21.352(c)).'));
  },

  async 'Student growth'() {
    const o = await soft(rpc('elevate_growth'), null);
    if (!o) { noAccess('Student growth', belongsTo('Educator Effectiveness')); return; }
    main().innerHTML = head('Student growth', esc(o.says), o.can_manage ? '<button class="primary" id="new">Draft a measure</button>' : '') +
      card('Measures', table(o.measures, [{ h: 'Measure', html: m => `<b>${esc(m.name)}</b> ${m.sample ? SAMPLE : ''}<div class="small muted">${esc(m.kind)}, for ${esc(m.for_kind.toLowerCase())}s${m.applies_to ? `. ${esc(m.applies_to)}` : ''}</div>` },
        { h: 'How growth is determined', html: m => `<div class="small">${esc(m.method)}</div><div class="small muted">Expected growth: ${esc(m.expected)}. Source: ${esc(m.source)}.</div>` },
        { h: 'Status', html: m => `${pill(m.status === 'Active' ? 'Approved' : m.status, m.status === 'Active' ? 'ok' : m.status === 'Draft' ? 'warn' : '')}<div class="small muted">${m.approved_by ? `By ${esc(m.approved_by)}` : `Drafted by ${esc(m.drafted_by || '')}`}</div>` },
        { h: 'Results', v: m => num(m.results) },
        { h: '', html: m => m.status === 'Draft' && o.can_approve && !m.mine ? `<button class="ghost" data-approve="${esc(m.id)}">Approve</button>` : m.status === 'Active' && o.can_approve ? `<button class="ghost" data-retire="${esc(m.id)}">Retire</button>` : '' }],
        { empty: 'No measure yet. Draft one; someone else approves it.' })) +
      card('The terms for student performance', table(o.terms, [{ h: 'Level', v: t => t.level }, { h: 'Or', v: t => t.expectation }, { h: 'Source', v: t => t.citation }], { search: false }) +
        '<p class="small muted">Each teacher is evaluated "using one of the terms" of these five categories (19 TAC 150.1002(g)). The district\'s setting chooses which its screens show.</p>') +
      card('The rules', o.rules.map(r => `<p class="small"><b>${esc(r.title)}.</b> ${esc(r.says)} ${cite(r)}</p>`).join(''));
    bind('#new', 'click', () => formDialog('Draft a growth measure', [{ name: 'name', label: 'Name', required: true },
        { name: 'kind', label: 'Kind', type: 'select', required: true, options: ['District assessment', 'Student learning objective', 'Portfolio', 'Teacher-created assessment', 'Third-party assessment, third-party targets', 'Third-party assessment, district targets', 'Other'] },
        { name: 'for_kind', label: 'For', type: 'select', options: ['Teacher', 'Principal'] }, { name: 'method', label: 'How growth is determined', type: 'textarea', required: true, full: true },
        { name: 'expected', label: 'What "met expected growth" means', type: 'textarea', required: true, full: true }, { name: 'source', label: 'Where the data come from', required: true }, { name: 'applies_to', label: 'Subjects and grades' }], 'Save the draft',
      v => act('elevate_measure_save', { p_id: null, p_fields: v }, 'Saved as a draft. Someone other than you approves it.')));
    bind('[data-approve]', 'click', (e, b) => act('elevate_measure_approve', { p_id: b.dataset.approve }, 'Approved and sealed.'));
    bind('[data-retire]', 'click', (e, b) => act('elevate_measure_retire', { p_id: b.dataset.retire }, 'Retired. Results already entered stay.'));
  },

  async 'Calibration'() {
    const o = await soft(rpc('elevate_calibration'), null);
    if (!o) { noAccess('Calibration', 'Calibration is for people who appraise others. If you do, ask the Educator Effectiveness office to add you.'); return; }
    main().innerHTML = head('Calibration', esc(o.says), o.can_manage ? '<button class="primary" id="new">Build a set</button>' : '') +
      (o.sets.length ? o.sets.map(s => card(s.name, `<p>${esc(s.description)} ${s.url ? outLink(s.url, 'Open it') : ''} ${s.sample ? SAMPLE : ''}</p>
          <p class="small muted">${esc(s.framework)}. ${pill(s.status, s.status === 'Open' ? 'ok' : 'warn')} Expert: ${esc(s.expert || 'not named')}${s.rated ? '' : ', not rated yet'}.${s.people_tried != null ? ` ${num(s.people_tried)} people tried it.` : ''}</p>` +
          (s.my_last ? table(s.my_last, [{ h: 'Dimension', v: x => `${x.code} ${x.name}` }, { h: 'You', v: x => x.mine }, { h: 'Expert', v: x => x.expert }, { h: '', html: x => pill(x.apart, x.apart === 'Same level' ? 'ok' : x.apart === 'One level apart' ? '' : 'warn') }, { h: 'The expert\'s reason', v: x => x.why }], { search: false }) : '') +
          (s.group ? table(s.group, [{ h: 'Dimension', v: x => x.code }, { h: 'Same level', v: x => num(x.same) }, { h: 'One apart', v: x => num(x.one_apart) }, { h: 'Further', v: x => num(x.further) }], { search: false })
            : s.people_tried != null ? `<p class="small muted">How the group did is shown once ${num(o.min_group)} people have tried it.</p>` : ''),
          [s.status === 'Open' && !s.is_expert ? `<button class="ghost" data-try="${esc(s.id)}">${s.my_attempts ? 'Try again' : 'Try it'}</button>` : '', s.is_expert && s.status === 'Draft' ? ` <button class="ghost" data-expert="${esc(s.id)}">Rate it as the expert</button>` : '',
           s.status === 'Draft' && o.can_open && !s.is_expert && !s.built_by_me ? ` <button class="ghost" data-open="${esc(s.id)}">Open it</button>` : '', s.status === 'Open' && o.can_manage ? ` <button class="ghost" data-close="${esc(s.id)}">Close it</button>` : ''].join(''))).join('')
        : '<div class="empty">No set yet.</div>');
    const rateFields = (s, reasons) => s.dimensions.flatMap(d => [{ name: 'r' + d.code, label: `${d.code} ${d.name}`, type: 'select', required: true, blank: 'Choose', options: levelOptions(s.levels) },
      ...(reasons ? [{ name: 'w' + d.code, label: `Why, for ${d.code}`, type: 'textarea', required: true, full: true }] : [])]);
    const pick = (v, p) => Object.fromEntries(Object.entries(v).filter(([k]) => k.startsWith(p)).map(([k, x]) => [k.slice(1), p === 'r' ? Number(x) : x]));
    bind('#new', 'click', () => formDialog('Build a calibration set', [{ name: 'framework', label: 'Framework', type: 'select', required: true, blank: 'Choose', options: o.frameworks.map(f => ({ value: f.id, label: f.label })) },
        { name: 'name', label: 'Name', required: true }, { name: 'description', label: 'What appraisers look at', type: 'textarea', required: true, full: true }, { name: 'url', label: 'Link to the recording or lesson' },
        { name: 'codes', label: 'Dimensions it asks about, by code, separated by commas', required: true }, { name: 'expert', label: 'Expert (an authorized appraiser): leave blank to name later' }], 'Save',
      v => act('elevate_calibration_save', { p_id: null, p_fields: { ...v, codes: codesOf(v.codes), expert: v.expert || null } }, 'Saved. The expert rates it; someone else opens it.')));
    bind('[data-expert]', 'click', (e, b) => { const s = o.sets.find(x => x.id === b.dataset.expert);
      formDialog('Rate the set as the expert', rateFields(s, true), 'Save', v => act('elevate_calibration_expert', { p_set: s.id, p_ratings: pick(v, 'r'), p_reasons: pick(v, 'w') }, 'Saved.')); });
    bind('[data-try]', 'click', (e, b) => { const s = o.sets.find(x => x.id === b.dataset.try);
      formDialog(`Try: ${s.name}`, rateFields(s, false), 'See how it compares', v => act('elevate_calibration_attempt', { p_set: s.id, p_ratings: pick(v, 'r') }, 'Saved. Your attempt is set beside the expert\'s.'), 'Only you see how your attempt compares.'); });
    bind('[data-open]', 'click', (e, b) => act('elevate_calibration_open', { p_set: b.dataset.open }, 'Opened.'));
    bind('[data-close]', 'click', (e, b) => act('elevate_calibration_save', { p_id: b.dataset.close, p_fields: { status: 'Closed' } }, 'Closed.'));
  },

  async 'Incentive allotment'() {
    const { v: o, e: gone, denied: no } = await part(rpc('elevate_tia'));
    if (!o) { main().innerHTML = head('Incentive allotment', gone ? '' : esc(no ? loadWords(no, 'Educator Effectiveness') : belongsTo('Educator Effectiveness'))) + (gone ? problem(gone) : '') + '<p class="small muted">A designation is not an appraisal. Districts with a local designation system approved by TEA keep their records here (Educ. Code 21.3521).</p>'; return; }
    main().innerHTML = head('Incentive allotment', esc(o.says), '<button class="primary" id="new">Start a record</button>') +
      card('The standards', table(o.standards, [{ h: 'Designation', v: s => s.designation }, { h: 'Domains II and III, at least', v: s => s.domain_mean_min }, { h: 'Students meeting growth, at least', v: s => `${s.growth_share_min}%` }], { search: false }) +
        o.rules.map(r => `<p class="small"><b>${esc(r.title)}.</b> ${esc(r.says)} ${cite(r)}</p>`).join('')) +
      card('Records', table(o.records, [{ h: 'Teacher', html: t => `<b>${esc(t.employee)}</b> ${t.sample ? SAMPLE : ''}<div class="small muted">${esc(t.school_year)}, ${esc(t.assignment)}</div>` },
        { h: 'From the latest T-TESS appraisal', html: t => t.appraisal ? `${esc(t.appraisal.mean)} <span class="small muted">over ${num(t.appraisal.ratings)} ratings, ${esc(t.appraisal.cycle)}; ${num(t.appraisal.observed_minutes)} minutes observed</span>` : '<span class="muted">None</span>' },
        { h: 'Students meeting growth', html: t => t.growth_students ? `${esc(t.growth_share)}% <span class="small muted">${num(t.growth_met)} of ${num(t.growth_students)}, ${esc(t.growth_measure || '')}</span>` : '<span class="muted">Not entered</span>' },
        { h: 'Conditions attested', v: t => `${Object.values(t.attested || {}).filter(Boolean).length} of 4` },
        { h: 'Status', html: t => `${pill(t.status, t.status === 'Designated' ? 'ok' : 'warn')}${t.recommendation ? `<div class="small">Recommended: ${esc(t.recommendation)}</div>` : ''}${t.designation ? `<div class="small">${esc(t.designation)} until ${esc(day(t.expires_on))}</div>` : ''}` },
        { h: '', html: t => t.status === 'Draft' ? `<button class="ghost" data-edit="${esc(t.id)}">Data and conditions</button> <button class="ghost" data-rec="${esc(t.id)}">Recommend</button>` : t.status === 'Recommended' ? `<button class="ghost" data-dec="${esc(t.id)}">TEA decided</button>` : '' }],
        { empty: 'No record yet.' }));
    bind('#new', 'click', () => formDialog('Start a designation record', [{ name: 'employee', label: 'Teacher', type: 'select', required: true, blank: 'Choose', options: o.teachers.map(t => ({ value: t.id, label: t.name })) },
        { name: 'school_year', label: 'School year the data come from', required: true, placeholder: '2025-26' }, { name: 'assignment', label: 'Teaching assignment', required: true }], 'Start',
      v => act('elevate_tia_save', { p_id: null, p_fields: v }, 'Started.')));
    bind('[data-edit]', 'click', (e, b) => { const t = o.records.find(x => x.id === b.dataset.edit), a = t.attested || {};
      formDialog('Data and conditions', [{ name: 'growth_measure', label: 'Growth measure', type: 'select', blank: 'Choose', options: o.measures.map(m => ({ value: m.id, label: m.name })) },
          { name: 'growth_students', label: 'Students', type: 'number', min: 1 }, { name: 'growth_met', label: 'Met expected growth', type: 'number', min: 0 },
          ...o.conditions.map(c => ({ name: c.key, label: c.label, type: 'select', options: yesNo, value: a[c.key] ? 'Yes' : 'No' }))], 'Save',
        v => act('elevate_tia_save', { p_id: t.id, p_fields: { ...(v.growth_measure ? { growth_measure: v.growth_measure } : {}), ...(v.growth_students ? { growth_students: v.growth_students, growth_met: v.growth_met } : {}),
          attested: Object.fromEntries(o.conditions.map(c => [c.key, v[c.key] === 'Yes'])) } }, 'Saved.'), 'Each condition is attested by the committee from TSDS and SBEC records, which Elevate does not read.'); });
    bind('[data-rec]', 'click', (e, b) => formDialog('The committee\'s recommendation', [{ name: 'rec', label: 'Recommend', type: 'select', required: true, options: ['Acknowledged', 'Recognized', 'Exemplary', 'Master', 'None'] },
        { name: 'note', label: 'The committee\'s reason', type: 'textarea', required: true, full: true }], 'Record', v => act('elevate_tia_recommend', { p_id: b.dataset.rec, p_recommendation: v.rec, p_note: v.note }, 'Recorded.')));
    bind('[data-dec]', 'click', (e, b) => formDialog('What TEA decided', [{ name: 'designation', label: 'Designation validated', type: 'select', blank: 'None', options: ['Acknowledged', 'Recognized', 'Exemplary', 'Master'] },
        { name: 'on', label: 'Decided on', type: 'date', required: true }], 'Record', v => act('elevate_tia_decide', { p_id: b.dataset.dec, p_designation: v.designation || null, p_decided_on: v.on }, 'Recorded. A designation runs five years.')));
  },

  async 'Reports'() {
    const [t, r, cal] = await Promise.all([soft(rpc('elevate_trends'), null), soft(rpc('elevate_retention'), null), soft(rpc('elevate_calendar'), null)]);
    if (!t && !r) { main().innerHTML = head('Reports', 'Reports are for the Educator Effectiveness office and the chiefs.'); return; }
    const cy = new URLSearchParams(location.hash.split('?')[1] || '').get('c') || cal?.cycles?.[0]?.id;
    const esc1 = cy && cal?.office ? await soft(rpc('elevate_esc_summary', { p_cycle: cy }), null) : null;
    main().innerHTML = head('Reports', 'Group counts for the office and the chiefs, a draft for the service center, and how the records are kept. No total, average or ranking anywhere.') +
      (t ? card('Ratings over the years', `<p class="small muted">${esc(t.says)}</p>` + (t.series.length ? t.series.map(s => s.hidden ? `<p><b>${esc(s.cycle)}, ${esc(s.framework)}</b>: fewer than ${num(t.min_group)} appraisals, not shown.</p>`
          : `<h3>${esc(s.cycle)}, ${esc(s.framework)} <span class="small muted">${num(s.appraisals)} appraisals</span></h3>` + table(s.dimensions || [], [{ h: 'Dimension', v: d => `${d.code} ${d.name}` },
            ...((s.dimensions?.[0]?.levels) || []).map((l, i) => ({ h: l.level, v: d => num(d.levels[i].ratings) }))], { search: false })).join('') : '<div class="empty">No summative has been shared yet.</div>')) : '') +
      (esc1 ? card('Summary for the service center', `<p class="small muted">${esc(esc1.says)} ${cite(esc1.rule)}</p>` +
          `<p><select id="cy" aria-label="Year">${(cal.cycles || []).map(c => `<option value="${esc(c.id)}" ${c.id === cy ? 'selected' : ''}>${esc(c.name)}</option>`).join('')}</select></p>` +
          table(esc1.campuses, [{ h: 'Campus', html: c => `<b>${esc(c.campus)}</b> <span class="small muted">${esc(c.kind)}s, ${num(c.appraisals)} appraisals</span>` },
            { h: 'Ratings by level', v: c => (c.levels || []).map(l => `${l.level}: ${l.ratings}`).join('; ') }], { search: false, empty: 'No summative shared in this cycle.' })) : '') +
      (r ? card('How the records are kept', `<p class="small muted">${esc(r.says)}</p>` + table(r.records, [{ h: 'Record', v: x => x.what }, { h: 'Series', html: x => `<b>${esc(x.series)}</b><div class="small muted">${esc(x.description || '')}</div>` },
          { h: 'Kept for', html: x => `${esc(x.period)}<div class="small muted">${esc(x.note || '')}</div>` }, { h: 'Classified', v: x => num(x.classified) }], { search: false }) + `<p class="small">${esc(r.unmapped)}</p>`) : '');
    bind('#cy', 'change', e => { location.hash = here('reports', { c: e.target.value }); });
  },
};
export default pages;
