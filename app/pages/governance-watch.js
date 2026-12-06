// Board and Governance Stack, phase 6 (0172): changes in law, impact assessments and the policy audit.
// Nothing here watches the internet or reads the law. A person records a change after reading it at its source; a second
// person verifies it there. A person writes what it means; legal review is recorded by someone else. The policy audit is a
// word search and says so: every result is "possible" until a person records counsel's answer. No model is used.
import '../gov-style.js';
import { main, esc, day, num, rpc, act, head, card, kpis, table, pill, bind, formDialog } from '../ui.js';

const soft = async (p, d) => { try { const v = await p; return v ?? d; } catch { return d; } };
const SAMPLE = pill('Sample data', 'warn');
const qp = () => new URLSearchParams(location.hash.split('?')[1] || '');
const here = (view, params) => { const s = new URLSearchParams(params).toString(); return `#/governance/${view}${s ? '?' + s : ''}`; };
const plural = (n, one, many) => `${num(n)} ${n === 1 ? one : many}`;
const noRole = title => { main().innerHTML = head(title, 'Your role does not include Board Services.'); };
const list = s => (s || '').split(/[,\n]/).map(x => x.trim()).filter(Boolean);
const KINDS = ['Proposed legislation', 'Enacted law', 'Adopted rule', 'Agency guidance', 'Court decision', 'Model policy update'];
// What a kind is, in the words a reader needs before acting on it
const WEIGHT = { 'Proposed legislation': 'Not law. It may change or fail.', 'Enacted law': 'Law, from its effective date.', 'Adopted rule': 'An agency rule, from its effective date.',
  'Agency guidance': 'Guidance. Ask counsel how much weight it carries.', 'Court decision': 'A court\'s decision. Ask counsel whether and how it binds the district.',
  'Model policy update': 'An association\'s suggestion. Not law.' };
const kindPill = c => pill(c.kind, c.binding ? 'ok' : '');
const statePill = s => pill(s, s === 'Verified' ? 'ok' : s === 'Set aside' ? '' : 'warn');
const eff = c => c.effective_on ? `${esc(day(c.effective_on))}${c.days != null && c.status !== 'Set aside' ? ` <span class="small muted">${c.days < 0 ? `${-c.days} days ago` : c.days === 0 ? 'today' : `in ${c.days} days`}</span>` : ''}` : '<span class="muted">Not on file</span>';
const policyLink = p => `<a href="#/governance/policies?p=${esc(p.policy || p.id)}"><b>${esc(p.code)}</b> ${esc(p.title)}</a>`;
const quote = (passage, term) => passage ? `<div class="small muted">“…${esc(passage)}…”${term ? ` Matched on the words “${esc(term)}”.` : ''}</div>` : '';

const changeFields = (c, sources) => [
  { name: 'kind', label: 'What it is', type: 'select', required: true, value: c?.kind || 'Enacted law', options: KINDS.map(k => ({ value: k, label: k })) },
  { name: 'source', label: 'Where you read it', type: 'select', blank: 'Another source (name it below)', value: c?.source || '', full: true,
    options: sources.map(s => ({ value: s.key, label: s.name + (s.official ? '' : ' (not official)') })), help: 'Only a change read at a listed official source can be verified.' },
  { name: 'other_source', label: 'Other source, if not listed', value: c?.other_source || '', full: true },
  { name: 'reference', label: 'Reference', required: true, value: c?.reference || '', help: 'The bill number, code section or docket, as the source gives it.' },
  { name: 'title', label: 'Title', required: true, value: c?.title || '', full: true },
  { name: 'source_url', label: 'Address where you read it (https)', required: true, value: c?.source_url || '', full: true },
  { name: 'read_on', label: 'Day you read it', type: 'date', required: true, value: c?.read_on || '' },
  { name: 'effective_on', label: 'Effective date, from the source', type: 'date', value: c?.effective_on || '', help: 'Needed before an enacted law or adopted rule is verified.' },
  { name: 'summary', label: 'What it says, in your words', type: 'textarea', value: c?.summary || '', full: true },
  { name: 'terms', label: 'Words to look for in adopted policies', value: (c?.match_terms || []).join(', '), full: true, help: 'Separate with commas, for example: 551.043, Education Code 44.031. The policy audit is a word search for these.' },
  { name: 'topics', label: 'Topics', value: (c?.topics || []).join(', '), full: true, help: 'For example: Open meetings, Purchasing, Finance.' }];
const changeBody = v => ({ kind: v.kind, source: v.source || '', other_source: v.other_source || '', reference: v.reference, title: v.title, source_url: (v.source_url || '').trim(),
  read_on: v.read_on, effective_on: v.effective_on || '', summary: v.summary || '', match_terms: list(v.terms), topics: list(v.topics) });

// ------------------------------------------------------------------ one change
async function changePage(id) {
  const c = await soft(rpc('governance_law_change', { p_id: id }), null);
  if (!c || c.allowed === false) { main().innerHTML = head('Change in law', `That change is not available. <a href="${here('law-changes')}">All changes</a>`); return; }
  const i = c.impact, open = c.status !== 'Set aside';
  const src = await soft(rpc('governance_law_changes'), { sources: [] });
  main().innerHTML = head(`${c.reference}: ${c.title}`, `${kindPill(c)} ${statePill(c.status)} ${c.sample ? SAMPLE : ''} <a href="${here('law-changes')}">All changes</a>`) +
    `<div class="govnote"><b>${esc(c.kind)}.</b> ${esc(WEIGHT[c.kind] || '')} K12 Stack does not say what it requires of the district; a person writes that below and legal review is recorded.</div>` +
    card('The record', `<p>${c.summary ? esc(c.summary) : '<span class="muted">No summary written.</span>'}</p>
      <p class="small">Source: <b>${esc(c.source_name || '')}</b>${c.listed ? (c.official ? '' : ' ' + pill('Not an official source', 'warn')) : ' ' + pill('Not a listed source', 'warn')} ·
        <a href="${esc(c.source_url)}" target="_blank" rel="noopener">Read it at the source</a> · read on ${esc(day(c.read_on))} by ${esc(c.recorded_by || 'someone')}</p>
      <p class="small">Effective: ${eff(c)} · Words searched in policies: ${(c.match_terms || []).length ? c.match_terms.map(esc).join(', ') : '<span class="muted">none given</span>'}${(c.topics || []).length ? ' · Topics: ' + c.topics.map(esc).join(', ') : ''}</p>
      ${c.status === 'Verified' ? `<p class="small">Verified at the source by ${esc(c.verified_by || '')} on ${esc(day(c.verified_at))}. A verified change is not edited.</p>` : ''}
      ${c.status === 'Set aside' ? `<p class="small">Set aside: ${esc(c.set_aside_reason || '')}</p>` : ''}`,
      (c.status === 'Recorded' && c.can_record ? '<button id="edit">Edit</button> ' : '') + (c.status === 'Recorded' && c.can_verify && !c.mine ? '<button class="primary" id="verify">I read the source: verify</button> ' : '') +
      (open && c.can_verify ? '<button id="aside">Set aside</button>' : '')) +
    (c.status === 'Recorded' && c.can_verify && c.mine ? '<p class="small muted">Someone other than the person who recorded a change verifies it.</p>' : '') +
    card('Impact assessment', !i
      ? `<div class="empty">No one has written what this means for the district.${open && c.can_record ? '' : ''}</div>`
      : `<p>${pill(i.status === 'Legal review' ? 'With legal review' : i.status, i.status === 'Reviewed' ? 'ok' : i.status === 'Closed' ? '' : 'warn')} <span class="small muted">Written by ${esc(i.drafted_by || 'someone')}</span></p>
        <p>${i.assessment ? esc(i.assessment) : '<span class="muted">Nothing written yet.</span>'}</p>
        ${i.recommended ? `<p><b>Recommended.</b> ${esc(i.recommended)}</p>` : ''}
        <p class="small">Board action needed: <b>${esc(i.board_action)}</b> · Departments: ${(i.departments || []).length ? i.departments.map(esc).join(', ') : '<span class="muted">none named</span>'}${i.workflows ? ' · Work affected: ' + esc(i.workflows) : ''}</p>
        ${i.legal_note ? `<div class="govnote"><b>Legal review, recorded by ${esc(i.legal_reviewed_by || '')} on ${esc(day(i.legal_reviewed_at))}.</b> ${esc(i.legal_note)}</div>` : ''}
        ${i.closed_note ? `<p class="small">Closed: ${esc(i.closed_note)}</p>` : ''}
        ${i.obligation ? `<p class="small">On the governance calendar: <a href="#/governance/calendar">${esc(i.obligation.title)}</a>, due ${esc(day(i.obligation.due_on))}.</p>` : ''}
        <h3>Policies it may touch</h3>` +
        table(i.policies || [], [{ h: 'Policy', html: p => policyLink(p) + quote(p.passage, p.matched) }, { h: 'How it got here', html: p => pill(p.how, p.how === 'Chosen by a person' ? 'ok' : '') },
          { h: '', html: p => i.status === 'Draft' && c.can_record ? `<button class="sm" data-rm="${esc(p.id)}">Remove</button>` : '' }],
          { empty: 'None. The word search found no adopted policy using the words given, and no one has added one.', search: false }),
      !open ? '' : !i ? (c.can_record ? '<button class="primary" id="assess">Write the assessment</button>' : '')
        : (i.status === 'Draft' && c.can_record ? '<button id="assess">Edit</button> <button id="addpol">Add a policy</button> <button class="primary" id="tolegal">Send to legal review</button> ' : '') +
          (i.status === 'Legal review' && c.can_legal && !i.mine ? '<button class="primary" id="reviewed">Record the legal review</button> ' : '') +
          (i.status !== 'Draft' && i.status !== 'Closed' && c.can_record ? '<button id="todraft">Back to draft</button> ' : '') +
          (i.status === 'Reviewed' && !i.obligation && c.binding && c.status === 'Verified' && c.can_prepare ? '<button id="cal">Add a calendar entry</button> ' : '') +
          (i.status !== 'Closed' && c.can_record ? '<button id="close">Close</button>' : '')) +
    (i && i.status === 'Legal review' && c.can_legal && i.mine ? '<p class="small muted">Someone other than the author records the legal review.</p>' : '') +
    (i && i.status === 'Reviewed' && !c.binding ? `<p class="small muted">${esc(c.kind)} puts nothing on the governance calendar from here. Only a verified enacted law or adopted rule does.</p>` : '') +
    card('Possible policy findings from this change', table(c.findings || [], [{ h: 'Policy', html: f => policyLink(f) + quote(f.passage, f.matched) }, { h: 'Status', html: f => pill(f.status, f.status === 'Confirmed' ? 'bad' : f.status === 'Possible' ? 'warn' : '') }],
      { empty: c.status === 'Verified' ? (c.kind === 'Proposed legislation' ? 'A proposed bill is not searched against adopted policies.' : 'The word search found no adopted policy using these words.') : 'Policies are searched once the change is verified.', search: false }),
      (c.findings || []).length ? `<a href="${here('policy-audit')}">Open the policy audit</a>` : '');

  bind('#edit', 'click', () => formDialog('Edit the record', changeFields(c, src.sources || []), 'Save', v => act('save_law_change', { p_id: id, p_fields: changeBody(v) }, 'Saved.')));
  bind('#verify', 'click', () => formDialog('Verify this change', [], 'I read it: verify',
    () => act('verify_law_change', { p_id: id }, r => `Verified. The word search found ${plural(r.policies_found || 0, 'adopted policy', 'adopted policies')} using the words given.`),
    `Open the source and check that the reference, what it is and the effective date here are what the source says. Verifying records that you did. <a href="${esc(c.source_url)}" target="_blank" rel="noopener">Open the source</a>`));
  bind('#aside', 'click', () => formDialog('Set this change aside', [{ name: 'why', label: 'Why', type: 'textarea', required: true, full: true, help: 'For example: it did not pass, it was recorded wrongly, it does not apply to the district.' }], 'Set aside',
    v => act('set_aside_law_change', { p_id: id, p_reason: v.why }, 'Set aside. Its open findings and assessment are closed.')));
  bind('#assess', 'click', () => formDialog('Impact assessment', [
    { name: 'assessment', label: 'What changes for the district, in your words', type: 'textarea', required: true, full: true, value: i?.assessment || '' },
    { name: 'recommended', label: 'What you recommend', type: 'textarea', full: true, value: i?.recommended || '' },
    { name: 'board_action', label: 'Does the Board need to act?', type: 'select', value: i?.board_action || 'Not known', options: ['Yes', 'No', 'Not known'].map(x => ({ value: x, label: x })) },
    { name: 'departments', label: 'Departments affected', value: (i?.departments || []).join(', '), help: 'Separate with commas.' },
    { name: 'workflows', label: 'Work affected', value: i?.workflows || '', full: true }], 'Save',
    v => act('save_impact', { p_change: id, p_fields: { assessment: v.assessment, recommended: v.recommended || '', board_action: v.board_action, departments: list(v.departments), workflows: v.workflows || '' } }, 'Saved.'),
    'A person writes this. K12 Stack does not draft it and does not say what the law requires.'));
  bind('#addpol', 'click', () => formDialog('Add a policy', [{ name: 'p', label: 'Policy', type: 'select', required: true, full: true, options: (c.policy_choices || []).map(p => ({ value: p.id, label: p.label })) }], 'Add',
    v => act('set_impact_policy', { p_change: id, p_policy: v.p, p_on: true }, 'Added.')));
  bind('[data-rm]', 'click', (e, b) => act('set_impact_policy', { p_change: id, p_policy: b.dataset.rm, p_on: false }, 'Removed.'));
  bind('#tolegal', 'click', () => formDialog('Send to legal review', [], 'Send',
    () => act('move_impact', { p_change: id, p_to: 'Legal review' }, 'Sent. A legal review task went to the district\'s counsel, or to the head of Board Services if no counsel is named.'),
    'The assessment cannot be changed while it is with legal review.'));
  bind('#reviewed', 'click', () => formDialog('Record the legal review', [{ name: 'note', label: 'Who reviewed it and what they concluded', type: 'textarea', required: true, full: true }], 'Record',
    v => act('move_impact', { p_change: id, p_to: 'Reviewed', p_note: v.note }, 'Recorded.'), 'K12 Stack records the review; it does not perform one.'));
  bind('#todraft', 'click', () => act('move_impact', { p_change: id, p_to: 'Draft' }, 'Back to draft. Any recorded legal review is cleared.'));
  bind('#close', 'click', () => formDialog('Close the assessment', [{ name: 'note', label: 'Why', type: 'textarea', required: true, full: true, help: 'Done, or no action needed.' }], 'Close',
    v => act('move_impact', { p_change: id, p_to: 'Closed', p_note: v.note }, 'Closed.')));
  bind('#cal', 'click', () => formDialog('Add a governance calendar entry', [{ name: 'title', label: 'What has to be done', required: true, full: true },
    { name: 'due', label: 'By when', type: 'date', required: true, value: c.effective_on || '' }], 'Add',
    v => act('add_impact_obligation', { p_change: id, p_title: v.title, p_due: v.due }, 'Added to the governance calendar.'), 'The entry names this change and its source.'));
}

const pages = {
  // ---------------------------------------------------------------- law changes
  async 'Law changes'() {
    const p = qp();
    if (p.get('c')) return changePage(p.get('c'));
    const o = await soft(rpc('governance_law_changes'), null);
    if (!o) return noRole('Changes in law');
    const cs = o.changes || [], k = o.counts || {};
    main().innerHTML = head('Changes in law', 'A person records a change after reading it at its source. A second person verifies it there. Nothing here watches the internet, and nothing is acted on until it is verified.',
        o.can_record ? '<button class="primary" id="new">Record a change</button>' : '') +
      kpis([{ label: 'Waiting to be verified', value: num(k.recorded || 0), tone: k.recorded ? 'warn' : '', sub: 'read once, not yet checked by a second person' },
        { label: 'Verified', value: num(k.verified || 0) },
        { label: 'Law or rule with no reviewed assessment', value: num(k.to_assess || 0), tone: k.to_assess ? 'warn' : '', sub: 'verified enacted laws and adopted rules' },
        { label: 'With legal review', value: num(k.in_legal_review || 0) }]) +
      card('Changes', table(cs, [
        { h: 'Change', html: c => `<a href="${here('law-changes', { c: c.id })}"><b>${esc(c.reference)}</b> ${esc(c.title)}</a> ${c.sample ? SAMPLE : ''}<div class="small muted">${esc(c.source || '')}${c.listed ? (c.official ? '' : ' · not an official source') : ' · not a listed source'}</div>` },
        { h: 'What it is', html: c => kindPill(c) + `<div class="small muted">${esc(WEIGHT[c.kind] || '')}</div>` },
        { h: 'Effective', html: eff }, { h: 'Record', html: c => statePill(c.status) },
        { h: 'Assessment', html: c => c.impact ? pill(c.impact === 'Legal review' ? 'With legal review' : c.impact, c.impact === 'Reviewed' ? 'ok' : c.impact === 'Closed' ? '' : 'warn') : '<span class="muted">Not started</span>' },
        { h: 'Policies found', v: c => c.findings || '' }], { empty: 'No change has been recorded. When you read of a new law, rule or ruling at one of the sources below, record it here.' })) +
      card('Named sources', `<p class="small muted">Where law, rules and guidance for a Texas district are published. A change read at an official source can be verified; one read anywhere else can be recorded and assessed, and stays unverified.</p>` +
        table(o.sources || [], [{ h: 'Source', html: s => `<a href="${esc(s.url)}" target="_blank" rel="noopener">${esc(s.name)}</a>` }, { h: 'What it publishes', v: s => s.publishes },
          { h: '', html: s => s.official ? pill('Official', 'ok') : pill('Not official: a suggestion, not law', 'warn') }], { search: false }));
    bind('#new', 'click', () => formDialog('Record a change in law', changeFields(null, o.sources || []), 'Record',
      v => act('save_law_change', { p_id: null, p_fields: changeBody(v) }, 'Recorded. It waits for a second person to verify it at the source.'),
      'Record what you read at the source itself, not what a newsletter or a website says about it.'));
  },

  // ---------------------------------------------------------------- the policy audit
  async 'Policy audit'() {
    const o = await soft(rpc('governance_policy_audit'), null);
    if (!o) return noRole('Policy audit');
    const fs = o.findings || [], k = o.counts || {}, late = o.review_overdue || [], blind = o.not_searchable || [];
    const tone = s => s === 'Confirmed' ? 'bad' : s === 'Possible' || s === 'Legal review' ? 'warn' : '';
    main().innerHTML = head('Policy audit', 'A word search of adopted policies for the words given with each verified change in law. Every result is “possible”. Whether a policy must change is counsel\'s answer, recorded here by a person.',
        (o.can_run ? '<button class="primary" id="run">Run the search</button> ' : '') + (o.can_prepare ? '<button id="raise">Raise a concern</button>' : '')) +
      `<div class="govnote">Searched: ${plural(o.policies_searched || 0, 'adopted policy with text', 'adopted policies with text')} against ${plural(o.changes_searched || 0, 'verified change', 'verified changes')} that have search words. A policy with no text on file cannot be searched${blind.length ? ` (${num(blind.length)} below)` : ''}. A search that finds nothing does not mean a policy is lawful.</div>` +
      kpis([{ label: 'Possible', value: num(k.possible || 0), tone: k.possible ? 'warn' : '', sub: 'found by the search, not yet looked at' }, { label: 'With legal review', value: num(k.legal_review || 0) },
        { label: 'Confirmed by counsel', value: num(k.confirmed || 0), tone: k.confirmed ? 'bad' : '' }, { label: 'Dismissed', value: num(k.dismissed || 0), sub: 'kept, and not raised again' }]) +
      card('Findings', table(fs, [
        { h: 'Policy', html: f => policyLink(f) + ` ${f.sample ? SAMPLE : ''}<div class="small muted">${esc(f.department || '')}</div>` },
        { h: 'What was found', html: f => (f.kind === 'Raised by a person' ? `<div>${esc(f.detail || '')}</div><div class="small muted">Raised by a person</div>` : quote(f.passage, f.matched)) +
            (f.stale ? `<div class="small">${pill('The policy has a newer adopted version', 'warn')}</div>` : '') },
        { h: 'Change', html: f => f.change ? `<a href="${here('law-changes', { c: f.change.id })}">${esc(f.change.reference)}</a><div class="small muted">${esc(f.change.kind)}${f.change.effective_on ? ', effective ' + esc(day(f.change.effective_on)) : ''}</div>` : '' },
        { h: 'Status', html: f => pill(f.status, tone(f.status)) + (f.risk ? ` ${pill(f.risk + ' risk', f.risk === 'High' ? 'bad' : f.risk === 'Medium' ? 'warn' : '')}` : '') + (f.note ? `<div class="small muted">${esc(f.note)}</div>` : '') +
            (f.revision ? `<div class="small"><a href="#/governance/policies?p=${esc(f.policy)}">Revision: ${esc(f.revision.status)}</a></div>` : '') },
        { h: '', html: f => (f.status === 'Possible' && o.can_prepare ? `<button class="sm" data-legal="${esc(f.id)}">Send to legal review</button> ` : '') +
            ((f.status === 'Possible' || f.status === 'Legal review') && o.can_legal && !f.mine ? `<button class="sm primary" data-answer="${esc(f.id)}">Record the answer</button> ` : '') +
            (f.status === 'Confirmed' && o.can_prepare ? (f.revision ? '' : `<button class="sm" data-link="${esc(f.id)}">Tie to a revision</button> `) + `<button class="sm" data-close="${esc(f.id)}">Close</button>` : '') }],
        { empty: 'No findings. Verify a change in law that has search words, or run the search.' })) +
      (late.length ? card('Review overdue', table(late, [{ h: 'Policy', html: policyLink }, { h: 'Review was due', v: p => day(p.next_review_on) }, { h: 'Days late', v: p => p.days_late }], { search: false }) +
        '<p class="small muted">The review cycle is the district\'s own choice. No law is cited for it.</p>') : '') +
      (blind.length ? card('Policies the search cannot read', table(blind, [{ h: 'Policy', html: policyLink }, { h: '', html: () => '<span class="muted">No adopted text on file</span>' }], { search: false })) : '');

    const find = id => fs.find(f => f.id === id);
    bind('#run', 'click', () => act('run_policy_audit', {}, r => r.new_findings ? `The search found ${plural(r.new_findings, 'new possible finding', 'new possible findings')}.` : 'Nothing new. Each policy and change is raised once.'));
    bind('#raise', 'click', () => formDialog('Raise a concern about a policy', [{ name: 'p', label: 'Policy', type: 'select', required: true, full: true, options: (o.policy_choices || []).map(p => ({ value: p.id, label: p.label })) },
      { name: 'detail', label: 'What the concern is', type: 'textarea', required: true, full: true }], 'Raise',
      v => act('raise_policy_finding', { p_policy: v.p, p_detail: v.detail }, 'Raised. Someone else records the answer.')));
    bind('[data-legal]', 'click', (e, b) => act('decide_policy_finding', { p_id: b.dataset.legal, p_to: 'Legal review' }, 'Sent to legal review.'));
    bind('[data-answer]', 'click', (e, b) => formDialog('Record counsel\'s answer', [
      { name: 'to', label: 'The answer', type: 'select', required: true, options: [{ value: 'Confirmed', label: 'Confirmed: the policy needs to change' }, { value: 'Dismissed', label: 'Dismissed: no change needed' }] },
      { name: 'risk', label: 'Risk, as the reviewer sees it (if confirmed)', type: 'select', blank: 'Not set', options: ['Low', 'Medium', 'High'].map(x => ({ value: x, label: x })) },
      { name: 'note', label: 'Who looked at it and what they concluded', type: 'textarea', required: true, full: true }], 'Record',
      v => act('decide_policy_finding', { p_id: b.dataset.answer, p_to: v.to, p_note: v.note, p_risk: v.to === 'Confirmed' ? (v.risk || null) : null }, 'Recorded.'),
      'K12 Stack records the answer; it does not give one. A dismissed finding is kept and is not raised again.'));
    bind('[data-link]', 'click', (e, b) => { const f = find(b.dataset.link);
      (f.revisions || []).length
        ? formDialog('Tie to a revision', [{ name: 'r', label: 'Revision of this policy', type: 'select', required: true, full: true, options: f.revisions.map(r => ({ value: r.id, label: r.label })) }], 'Tie',
            v => act('link_finding_revision', { p_id: f.id, p_revision: v.r }, 'Tied.'), 'A person drafts the revision in the policy library. Nothing here writes policy text.')
        : formDialog('No revision yet', [], 'Open the policy', async () => { location.hash = `#/governance/policies?p=${f.policy}`; },
            'This policy has no open revision. Draft one in the policy library, then tie it here.'); });
    bind('[data-close]', 'click', (e, b) => formDialog('Close the finding', [{ name: 'note', label: 'How it was resolved', type: 'textarea', required: true, full: true }], 'Close',
      v => act('decide_policy_finding', { p_id: b.dataset.close, p_to: 'Closed', p_note: v.note }, 'Closed.')));
  },
};

export default pages;
