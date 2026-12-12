// Public Information Stack, phase 5 (0178): Discovery (where the district looked for a request's records, and what each
// place returned) and Connectors (the outside systems a search can reach, and the places a person searches).
// A search finds where records are. It collects nothing, and this screen never says a search found everything.
// No model is used.
import { main, esc, day, when, num, rpc, act, head, card, kpis, table, pill, bind, formDialog, toast } from '../ui.js';
import { callFunction } from '../cloud.js';
import { askFor, madeBy } from './public-information-review.js';

const soft = async (p, d) => { try { const v = await p; return v ?? d; } catch { return d; } };
const SAMPLE = pill('Sample data', 'warn');
const qp = () => new URLSearchParams(location.hash.split('?')[1] || '');
const here = (view, params) => { const s = new URLSearchParams(params).toString(); return `#/public_information/${view}${s ? '?' + s : ''}`; };
const plural = (n, one, many) => `${num(n)} ${n === 1 ? one : many}`;
const again = () => window.dispatchEvent(new HashChangeEvent('hashchange'));
const noRole = title => { main().innerHTML = head(title, 'Your role does not include the Public Information Office.') +
  `<p>A records search the office has asked of you or your department is under <a href="${here('department-work')}">Department work</a>.</p>`; };
const STATE = { Searched: 'ok', 'Searched by a person': 'ok', 'Not searched': '', Open: 'warn', 'Search running': 'warn', 'Search failed': 'bad', 'Waiting for the department': 'warn' };
const SRC = { 'k12:core.documents': 'K12 Stack: filed documents', 'microsoft_365:mail': 'Microsoft 365: mail', 'microsoft_365:files': 'Microsoft 365: files' };
const flags = s => (s.simulated ? ' ' + pill('Simulator', 'warn') : '') + (s.unverified ? ' ' + pill('Connector not proven', 'warn') : '') + (s.truncated ? ' ' + pill('Cut short', 'warn') : '');
const dates = s => s.date_from || s.date_to ? `, ${s.date_from ? esc(day(s.date_from)) : 'any date'} to ${s.date_to ? esc(day(s.date_to)) : 'any date'}` : '';
const size = n => n == null ? '' : n < 1024 ? `${n} B` : n < 1048576 ? `${Math.round(n / 1024)} KB` : `${(n / 1048576).toFixed(1)} MB`;

// Ask a connector to search, then ask the connector service to run it. If the service does not answer, the search waits.
async function runConnector(id, c, part, v) {
  let q;
  try { q = await rpc('pir_queue_search', { p_request: id, p_connector: c.id, p_part: part, p_terms: v.terms, p_from: v.from || null, p_to: v.to || null,
    p_custodians: (v.mailboxes || '').split(/[\s,;]+/).filter(Boolean) }); }
  catch (e) { toast(e.message, 'bad'); return; }
  document.querySelector('#dlg')?.close();
  toast('Asked. Waiting for the connector.', '');
  try {
    const r = await callFunction('pir-discovery', '/run', { search: q.id });
    toast(r.status === 'Done' ? `${plural(r.found, 'item', 'items')} found, ${num(r.added)} new to this request.` : 'The search failed. Nothing from it was kept.', r.status === 'Done' ? 'ok' : 'bad');
  } catch (e) { toast(`The connector service did not answer (${e.message}). The search is waiting; cancel it if it stays that way.`, 'bad'); }
  again();
}

async function requestDiscovery(id) {
  const o = await soft(rpc('pir_discovery', { p_request: id }), null);
  if (!o) return noRole('Discovery');
  const rd = (await soft(rpc('pir_reading', { p_request: id }), null))?.suggestion || null, plan = rd?.content || {};
  if (o.allowed === false) { main().innerHTML = head('Discovery', esc(o.reason)) + `<p><a href="${here('discovery')}">Discovery</a></p>`; return; }
  const r = o.request, s = o.search || {}, cov = o.coverage || [], openSrc = cov.filter(c => c.open && c.kind !== 'unit'), live = !['Closed', 'Withdrawn'].includes(r.status) && o.can_manage;
  const found = o.found || [];
  const act1 = c => !live ? '' : c.kind === 'k12' ? `<button class="ghost" data-k12>Search</button>`
    : c.kind === 'connector' ? (c.can_search ? `<button class="ghost" data-conn="${esc(c.connector)}" data-part="${esc(c.part)}">Search</button> ` : '') + (c.state === 'Searched' ? '' : `<button class="ghost" data-exp="${esc(c.ref)}">Explain</button>`) +
        (c.state === 'Search running' ? ` <button class="ghost" data-cxl="${esc(c.search)}">Cancel</button>` : '')
    : c.kind === 'source' ? `<button class="ghost" data-exp="${esc(c.ref)}">${c.open ? 'Record' : 'Change'}</button>` : `<a href="${here('requests', { r: r.id })}">The request</a>`;
  const what = c => c.kind === 'unit' ? (c.state === 'Searched by a person' ? `${esc(c.reported || '')}. ${esc(c.explanation || '')}` : `Due ${esc(day(c.due))}`)
    : c.state === 'Searched' || c.state === 'Search running' ? `“${esc(c.terms)}”${dates(c)}${(c.custodians || []).length ? `, ${plural(c.custodians.length, 'mailbox', 'mailboxes')}` : ''}${c.state === 'Searched' ? `: ${plural(c.found || 0, 'item', 'items')}` : ''}${flags(c)}`
    : c.state === 'Search failed' ? `<span class="small">${esc(c.failed || '')}</span>` : c.explanation ? esc(c.explanation) : c.why_not ? `<span class="small muted">${esc(c.why_not)}</span>` : '';
  main().innerHTML = head(`Discovery: ${r.tracking_no}`, esc(r.summary), `<a class="btn" href="${here('requests', { r: r.id })}">The request</a> <a class="btn" href="${here('discovery')}">Discovery</a>`) +
    (r.sample ? `<p>${SAMPLE}</p>` : '') + `<p class="small muted">${esc(o.says)}</p>` +
    kpis([{ label: 'Sources', value: num(s.sources || 0), sub: `${num(s.sources_searched || 0)} searched here, ${num(s.sources_left_out || 0)} not searched, with a reason` },
      { label: 'Neither searched nor explained', value: num(s.sources_unexplained || 0), tone: s.sources_unexplained ? 'bad' : 'ok', sub: s.sources_unexplained ? 'The request cannot be closed as released' : 'Every source is accounted for' },
      { label: 'Departments still to certify', value: num(s.open || 0), tone: s.open ? 'warn' : '', sub: `${num(s.certified || 0)} certified` },
      { label: 'Found', value: num(s.found || 0), sub: `${num(s.duplicates || 0)} of them a copy of another` }]) +
    card('A suggested reading of the request', rd ? `<p>${madeBy(rd)} <span class="small muted">${esc(rd.confidence)} confidence, ${esc(day(rd.at))}</span> ${rd.status === 'Offered' ? pill('A draft', 'warn') : pill(rd.status === 'Dismissed' ? 'Set aside' : rd.status === 'Changed' ? 'Used with changes' : 'Used as it stood', '')}</p>
        ${plan.summary ? `<p>${esc(plan.summary)}</p>` : ''}
        <p><b>Words to try:</b> ${(plan.terms || []).map(t => live ? `<button class="ghost" data-term="${esc(t)}">${esc(t)}</button>` : pill(t, '')).join(' ') || 'none'}${plan.date_from || plan.date_to ? `<br><b>Dates:</b> ${plan.date_from ? esc(day(plan.date_from)) : 'any'} to ${plan.date_to ? esc(day(plan.date_to)) : 'any'}` : ''}</p>
        ${(plan.departments || []).length ? `<p><b>Who might hold records:</b> ${plan.departments.map(d => `${esc(d.name)} <span class="small muted">(${esc(d.why)})</span>`).join('; ')}</p>` : ''}
        ${(plan.questions || []).length ? `<p><b>Possible questions for the requestor:</b> ${plan.questions.map(esc).join(' ')}</p>` : ''}
        <p class="small">${esc(rd.reason)}</p><p class="small muted">${esc(rd.needs)}</p>`
        : '<p class="small muted">None yet. A reading suggests words to search for and who might hold records. It is a draft: nothing is searched until a person runs a search.</p>',
      live ? (rd && rd.status === 'Offered' ? '<button class="ghost" id="rdused">Record how it was used</button> ' : '') + `<button class="ghost" id="rdask">${rd ? 'Suggest again' : 'Suggest a reading'}</button>` : '') +
    card('Coverage report', table(cov, [{ h: 'Source', html: c => `<b>${esc(c.name)}</b><div class="small muted">${esc(c.covers || '')}</div>` },
        { h: 'Where it stands', html: c => pill(c.state, STATE[c.state] || '') }, { h: 'What was done', html: what },
        { h: 'By', html: c => c.by ? `${esc(c.by)}<div class="small muted">${esc(day(c.at))}</div>` : '' }, { h: '', html: act1 }], { search: false, empty: 'No sources.' }),
      live && openSrc.length > 1 ? `<button class="ghost" id="expall">Explain every open source</button>` : '') +
    card(`Found (${num(s.found || 0)})`, (s.found ? `<p><a href="#/public_information/review?r=${esc(r.id)}">Review</a> is where a person decides which of these are responsive.</p>` : '') + (s.found > found.length ? `<p class="small muted">The ${num(found.length)} newest are listed.</p>` : '') +
      table(found, [{ h: 'Item', html: f => `<b>${esc(f.title)}</b>${f.sample ? ' ' + SAMPLE : ''}${f.duplicate_of ? ' ' + pill('Copy of another item', '') : f.copies ? ' ' + pill(plural(f.copies, 'copy', 'copies') + ' elsewhere', '') : ''}
            <div class="small muted">${esc(f.kind || '')}${f.from ? `, from ${esc(f.from)}` : ''}${f.attachments ? ', has attachments' : ''}${f.size ? `, ${size(f.size)}` : ''}</div>` },
        { h: 'Source', v: f => SRC[f.source] || f.source }, { h: 'Held by', html: f => `${esc(f.held_by || '')}<div class="small muted">${esc(f.location || '')}</div>` }, { h: 'Dated', v: f => f.at ? day(f.at) : '' }],
        { empty: 'Nothing found yet.', search: true })) +
    card('Searches', table(o.searches || [], [{ h: 'When', html: q => `${esc(when(q.at))}<div class="small muted">${esc(q.by || '')}</div>` }, { h: 'Source', html: q => esc(q.name) + flags(q) },
        { h: 'Words', html: q => `“${esc(q.terms)}”${dates(q)}${(q.custodians || []).length ? `<div class="small muted">${esc(q.custodians.join(', '))}</div>` : ''}` },
        { h: 'Outcome', html: q => q.status === 'Done' ? `${plural(q.found, 'item', 'items')}, ${num(q.added)} new, ${plural(q.duplicates, 'copy', 'copies')}` : `${pill(q.status, q.status === 'Failed' ? 'bad' : q.status === 'Cancelled' ? '' : 'warn')}<div class="small">${esc(q.detail || '')}</div>` },
        { h: 'Each place', html: q => (q.searched || []).map(p => `<div class="small">${esc(p.where)}: ${p.error ? esc(p.error) : num(p.found)}${p.more ? ', more than listed' : ''}</div>`).join('') }], { search: false, empty: 'No search has been run.' })) +
    '<p class="small muted">A duplicate is marked, not removed: the same message in two mailboxes is two records the district holds. Whether an item is responsive, and what in it may be withheld, is decided by a person in review, not here.</p>';

  const words = { name: 'terms', label: 'Words to search for', required: true, full: true, help: 'Every word must appear. Run a second search for other words.' };
  const range = [{ name: 'from', label: 'From (optional)', type: 'date', value: r.date_from || '' }, { name: 'to', label: 'To (optional)', type: 'date', value: r.date_to || '' }];
  bind('#rdask', 'click', (e, b) => { b.disabled = true; askFor(id, 'reading'); });
  bind('#rdused', 'click', () => formDialog('How was the reading used?', [{ name: 'd', label: 'It was', type: 'select', required: true, options: [{ value: 'Accepted', label: 'Used as it stood' }, { value: 'Changed', label: 'Used with changes' }, { value: 'Dismissed', label: 'Set aside' }] },
      { name: 'note', label: 'What was changed, or why it was set aside (optional)', type: 'textarea', full: true }], 'Record',
    v => act('pir_decide_suggestion', { p_id: rd.id, p_decision: v.d, p_note: v.note || null }, 'Recorded.'), 'This records how useful the draft was. It searches nothing.'));
  bind('[data-term]', 'click', (e, b) => formDialog('Search the records in K12 Stack', [{ ...words, value: b.dataset.term }, { ...range[0], value: plan.date_from || r.date_from || '' }, { ...range[1], value: plan.date_to || r.date_to || '' }], 'Search',
    v => act('pir_search_records', { p_request: id, p_terms: v.terms, p_from: v.from || null, p_to: v.to || null }, x => `${plural(x.found, 'item', 'items')} found, ${num(x.added)} new to this request.`),
    'The word comes from the suggested reading. Change it as you see fit; the search is yours.'));
  bind('[data-k12]', 'click', () => formDialog('Search the records in K12 Stack', [words, ...range], 'Search',
    v => act('pir_search_records', { p_request: id, p_terms: v.terms, p_from: v.from || null, p_to: v.to || null }, x => `${plural(x.found, 'item', 'items')} found, ${num(x.added)} new to this request.${x.truncated ? ' More matched than were listed.' : ''}`),
    'This searches the titles of filed documents, as you: not what is inside a file, and not another stack\'s own records unless that stack has registered a search.'));
  bind('[data-conn]', 'click', (e, b) => { const c = (o.connectors || []).find(x => x.id === b.dataset.conn), part = b.dataset.part;
    formDialog(`Search ${c.name}: ${part}`, [words, ...range, ...(part === 'mail' ? [{ name: 'mailboxes', label: 'Mailboxes to search', type: 'textarea', required: true, full: true, help: 'Email addresses, one to a line. Mail is searched one mailbox at a time.' }] : [])], 'Search',
      v => runConnector(id, c, part, v), `${c.mode === 'simulator' ? 'This is a simulator. It answers with sample data and runs on sample requests only. ' : c.verified ? '' : 'This connector has not been proven against the district\'s tenant; its searches say so. '}It reads; it changes nothing. It brings back where each item is, not the item.`); });
  const explain = (refs, title) => formDialog(title, [{ name: 'decision', label: 'What happened', type: 'select', required: true, options: ['Not searched', 'Searched by a person', 'Open again'] },
      { name: 'why', label: 'Who searched and how, or why it was not searched', type: 'textarea', required: true, full: true }], 'Record',
    v => act('pir_explain_sources', { p_request: id, p_refs: refs, p_decision: v.decision, p_explanation: v.why }, 'Recorded. It is kept with the request.'),
    'This is shown in the coverage report with your name. It does not replace a search: it says why one was not run here.');
  bind('[data-exp]', 'click', (e, b) => explain([b.dataset.exp], `Explain: ${cov.find(c => c.ref === b.dataset.exp)?.name || 'source'}`));
  bind('#expall', 'click', () => explain(openSrc.map(c => c.ref), `Explain ${plural(openSrc.length, 'open source', 'open sources')}`));
  bind('[data-cxl]', 'click', (e, b) => formDialog('Cancel this search', [{ name: 'why', label: 'Why', type: 'textarea', required: true, full: true }], 'Cancel the search',
    v => act('pir_cancel_search', { p_search: b.dataset.cxl, p_reason: v.why }, 'Cancelled.')));
}

const pages = {
  // ---------------------------------------------------------------- discovery: how far each request's search has got
  async 'Discovery'() {
    const p = qp();
    if (p.get('r')) return requestDiscovery(p.get('r'));
    const o = await soft(rpc('pir_discovery_overview'), null);
    if (!o) return noRole('Discovery');
    const c = o.counts || {}, f = p.get('f'), rows = (o.requests || []).filter(r => f === 'unexplained' ? r.unexplained > 0 : f === 'covered' ? r.open === 0 : true);
    main().innerHTML = head('Discovery', 'Where the district has looked for each open request\'s records, and what is still to search or explain.') + `<p class="small muted">${esc(o.says)}</p>` +
      kpis([{ label: 'Open requests', value: `<a href="${here('discovery')}">${num(c.open || 0)}</a>`, sub: `${num(c.not_started || 0)} with no search yet` },
        { label: 'A source neither searched nor explained', value: `<a href="${here('discovery', { f: 'unexplained' })}">${num(c.unexplained || 0)}</a>`, tone: c.unexplained ? 'warn' : '' },
        { label: 'Every source accounted for', value: `<a href="${here('discovery', { f: 'covered' })}">${num(c.covered || 0)}</a>`, tone: c.covered ? 'ok' : '' },
        { label: 'Searches waiting or failed', value: num((c.running || 0) + (c.failed || 0)), tone: c.failed ? 'bad' : c.running ? 'warn' : '', sub: `${num(c.running || 0)} waiting, ${num(c.failed || 0)} failed` },
        { label: 'Items found', value: num(c.found || 0), sub: 'on open requests' }]) +
      card(f === 'unexplained' ? 'Requests with a source neither searched nor explained' : f === 'covered' ? 'Requests with every source accounted for' : 'Open requests',
        table(rows, [{ h: 'Request', html: r => `<a href="${here('discovery', { r: r.id })}"><b>${esc(r.tracking_no)}</b></a>${r.sample ? ' ' + SAMPLE : ''}<div class="small muted">${esc(r.summary)}</div>` },
          { h: 'Sources', html: r => `${num(r.sources - r.open)} of ${num(r.sources)} accounted for${r.unexplained ? ` ${pill(plural(r.unexplained, 'to search or explain', 'to search or explain'), 'warn')}` : ''}` },
          { h: 'Found', html: r => `${num(r.found)}${r.duplicates ? `<div class="small muted">${plural(r.duplicates, 'copy', 'copies')}</div>` : ''}` },
          { h: 'Last search', v: r => r.last_search ? day(r.last_search) : 'None' }, { h: 'District\'s next date', v: r => r.next_date ? day(r.next_date) : '' }], { empty: 'No open request.', search: true })) +
      card('Recent searches', table(o.recent || [], [{ h: 'When', v: q => when(q.at) }, { h: 'Request', html: q => `<a href="${here('discovery', { r: q.request })}">${esc(q.tracking_no)}</a>` },
          { h: 'Source', html: q => esc(q.name) + (q.simulated ? ' ' + pill('Simulator', 'warn') : '') }, { h: 'Words', v: q => q.terms },
          { h: 'Outcome', html: q => q.status === 'Done' ? plural(q.found, 'item', 'items') : pill(q.status, q.status === 'Failed' ? 'bad' : 'warn') }, { h: 'By', v: q => q.by }], { search: false, empty: 'No search has been run.' }));
  },

  // ---------------------------------------------------------------- connectors: what a search can reach
  async 'Connectors'() {
    const o = await soft(rpc('pir_connectors_state'), null);
    if (!o) return noRole('Connectors');
    const HEALTH = { Healthy: 'ok', Failing: 'bad', 'Not checked': 'warn', Off: '' };
    const conn = c => { const on = c.status === 'on', soon = c.kind_status === 'coming_soon';
      return card(c.name, `<p>${soon ? pill('Not built', '') : pill(on ? 'On' : 'Off', on ? 'ok' : '')} ${on ? pill(c.health, HEALTH[c.health]) : ''}
          ${on ? (c.mode === 'simulator' ? pill('Simulator: sample data', 'warn') : c.verified_at ? pill('Proven against the tenant', 'ok') : pill('Not proven against a live tenant', 'warn')) : ''} ${c.sample ? SAMPLE : ''}</p>
        <p class="small">${esc(c.note)}</p>
        ${soon ? '' : `<p class="small muted"><b>What it may read.</b> ${esc(c.permissions)}</p>` +
          table(c.parts || [], [{ h: 'Searches', v: p => p.label }, { h: 'What comes back', v: p => p.reads },
            { h: 'Open?', html: p => !c.id ? '<span class="small muted">Off</span>' : (c.part_reasons?.[p.key] || []).length ? `<span class="small">${esc(c.part_reasons[p.key].join(' '))}</span>` : pill('Open', 'ok') }], { search: false }) +
          (on ? `<p class="small">${c.health_at ? `Last heard from ${esc(when(c.health_at))}${c.health_age > 7 ? `, ${num(c.health_age)} days ago` : ''}: ${esc(c.health_detail || '')}` : 'Never checked.'}
              ${num(c.searches)} searches answered, ${num(c.failed)} failed.${c.verified_at ? ` Proven ${esc(day(c.verified_at))} by ${esc(c.verified_by)}: ${esc(c.verified_note)}` : ''}</p>` : '') +
          (c.set_by ? `<p class="small muted">Set by ${esc(c.set_by)}, ${esc(day(c.set_at))}. Policy lists it as “${esc(c.policy_name)}” in ${esc(o.policy_key)}.</p>` : `<p class="small muted">District policy would list it as “${esc(c.policy_name)}” in ${esc(o.policy_key)}, with what it may read: mail, files.</p>`) +
          ((c.checks || []).length ? table(c.checks, [{ h: 'Checked', v: h => when(h.at) }, { h: 'Result', html: h => pill(h.ok ? 'Answered' : 'Failed', h.ok ? 'ok' : 'bad') + (h.simulated ? ' ' + pill('Simulator', 'warn') : '') },
              { h: 'What it said', v: h => h.detail }, { h: 'Asked by', v: h => h.by }], { search: false }) : '')}`,
        soon ? '' : (on ? `<button class="ghost" data-check="${esc(c.id)}">Check now</button> ` : '') + (o.architect ? `<button class="ghost" data-set="${esc(c.kind)}">${on ? 'Change' : 'Turn on'}</button>${on ? ` <button class="ghost" data-off="${esc(c.kind)}">Turn off</button>` : ''}
          ${on && c.mode === 'live' ? ` <button class="ghost" data-cred="${esc(c.id)}">Credentials</button>${c.verified_at ? '' : ` <button class="ghost" data-verify="${esc(c.id)}">Record that it was proven</button>`}` : ''}` : '')); };
    main().innerHTML = head('Connectors', 'The outside systems a search can reach, and the places a person searches. A connector reads; it changes nothing in the system it reaches.') +
      '<p class="small muted">Two keys open a connector: the System Architect turns it on here, and district policy lists it with what it may read (set by the Chief of Staff in Legal settings). Credentials are never kept in the database in the clear, and never shown.</p>' +
      card('Inside K12 Stack', table(o.k12 || [], [{ h: 'Searched through the core', v: k => k.label }, { h: 'Belongs to', v: k => k.module === 'core' ? 'Core' : k.module }], { search: false }) +
        '<p class="small muted">A search runs as the person who asks, and finds what that person may see. A stack\'s own records are covered only where it has registered a search here; until then, ask its department.</p>') +
      (o.connectors || []).map(conn).join('') +
      card('Places a person searches', table(o.sources || [], [{ h: 'Place', html: s => `<b>${esc(s.name)}</b>${s.sample ? ' ' + SAMPLE : ''}${s.retired_at ? ` ${pill('No longer used', '')}<div class="small muted">${esc(s.retired_reason)}</div>` : ''}` },
          { h: 'What is kept there', v: s => s.holds }, { h: 'Kept by', v: s => s.unit_name || '' },
          { h: '', html: s => o.can_sources && !s.retired_at ? `<button class="ghost" data-src="${esc(s.id)}">Change</button> <button class="ghost" data-ret="${esc(s.id)}">No longer used</button>` : '' }],
          { search: false, empty: 'None listed. Paper files, a camera system, a vendor\'s portal: anything no connector reaches.' }) +
        '<p class="small muted">Each place here is a line in every open request\'s coverage report until someone records that it was searched, or why it was not.</p>',
        o.can_sources ? '<button class="ghost" id="addsrc">Add a place</button>' : '');

    const kind = k => (o.connectors || []).find(c => c.kind === k), byId = k => (o.connectors || []).find(c => c.id === k);
    bind('[data-set]', 'click', (e, b) => { const c = kind(b.dataset.set);
      formDialog(`${c.name}`, [{ name: 'mode', label: 'Connect to', type: 'select', required: true, value: c.mode, options: [{ value: 'simulator', label: 'The simulator (sample data)' }, { value: 'live', label: 'The district\'s own tenant' }] },
          ...(c.fields || []).map(f => ({ name: f, label: f.replace(/_/g, ' '), value: c.config?.[f] || '' }))], c.status === 'on' ? 'Save' : 'Turn on',
        v => act('pir_save_connector', { p_kind: c.kind, p_on: true, p_mode: v.mode, p_config: Object.fromEntries((c.fields || []).filter(f => v[f]).map(f => [f, v[f]])) }, 'Saved.'),
        'These are public settings: the tenant id, the application id, the region. The client secret is entered under Credentials and is kept encrypted. A different tenant or application is a different connection: it must be checked and proven again.'); });
    bind('[data-off]', 'click', (e, b) => { const c = kind(b.dataset.off); act('pir_save_connector', { p_kind: c.kind, p_on: false, p_mode: c.mode, p_config: c.config || {} }, 'Turned off.'); });
    bind('[data-check]', 'click', async (e, b) => { b.disabled = true;
      try { const r = await callFunction('pir-discovery', '/check', { connector: b.dataset.check }); toast(r.detail || r.health, r.health === 'Healthy' ? 'ok' : 'bad'); }
      catch (err) { toast(`The connector service did not answer (${err.message}).`, 'bad'); }
      again(); });
    bind('[data-cred]', 'click', (e, b) => formDialog('Credentials', [{ name: 'secret', label: 'Client secret', type: 'password', required: true, full: true }], 'Save',
      async v => { try { await callFunction('pir-discovery', '/credentials', { connector: b.dataset.cred, client_secret: v.secret }); document.querySelector('#dlg')?.close(); toast('Saved, encrypted. It is not shown again.', 'ok'); } catch (err) { toast(err.message, 'bad'); } },
      'It goes to the server, is encrypted there, and is never returned to a browser.'));
    bind('[data-verify]', 'click', (e, b) => formDialog('Record that it was proven', [{ name: 'note', label: 'How it was proven', type: 'textarea', required: true, full: true, help: 'What was searched for, in which mailbox or site, and what a person confirmed came back.' }], 'Record',
      v => act('pir_verify_connector', { p_id: b.dataset.verify, p_note: v.note }, 'Recorded.'), `${esc(byId(b.dataset.verify)?.name || '')} must have passed a check against the tenant first.`));
    const srcForm = s => formDialog(s ? 'Change a place' : 'Add a place', [{ name: 'name', label: 'Place', required: true, value: s?.name || '', placeholder: 'Personnel files, HR vault' },
        { name: 'unit', label: 'Kept by (optional)', type: 'select', blank: 'No one department', value: s?.unit || '', options: (o.units || []).map(u => ({ value: u.id, label: u.name })) },
        { name: 'holds', label: 'What is kept there', type: 'textarea', required: true, full: true, value: s?.holds || '' }], 'Save',
      v => act('pir_save_source', { p_id: s?.id || null, p_fields: { name: v.name, holds: v.holds, unit: v.unit || null } }, 'Saved.'));
    bind('#addsrc', 'click', () => srcForm(null));
    bind('[data-src]', 'click', (e, b) => srcForm((o.sources || []).find(s => s.id === b.dataset.src)));
    bind('[data-ret]', 'click', (e, b) => formDialog('No longer used', [{ name: 'why', label: 'Why it is no longer searched', type: 'textarea', required: true, full: true }], 'Record',
      v => act('pir_retire_source', { p_id: b.dataset.ret, p_reason: v.why }, 'Recorded.'), 'It stays on the requests that already recorded a decision about it.'));
  },
};
export default pages;
