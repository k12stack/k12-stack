// Core › Reporting: the state reporting service (Wave 1, SR-02 and SR-03). Each stack supplies its own rows; Core
// builds, checks, collects one signature per part, seals and records the receipt. The server decides who may do what.
import '../decide.js';
import { main, esc, day, sel, rpc, act, head, card, kpis, table, status, pill, bind, decide, formDialog, peopleNames } from '../ui.js';
import { todayIso } from '../today.js';

const soft = async (p, d) => { try { const v = await p; return v ?? d; } catch { return d; } };
const go = h => `<a href="#/core/reporting${h}">`;

const pages = {
  async 'Reporting'() {
    const show = (location.hash.split('?')[1] || '');
    const [ov, runs, finds, signs, P] = await Promise.all([
      soft(rpc('reporting_overview'), {}), soft(sel('report_runs', 'id,collection,as_of,status,built_by,built_at,sha256,receipt', q => q.order('built_at', { ascending: false })), []),
      soft(sel('report_findings', 'id,run,collection,rule_source,severity,record_type,record_key,source_ref,message,opened_at', q => q.is('closed_at', null).order('opened_at', { ascending: false })), []),
      soft(sel('report_signoffs', 'run,feed_key,department,signed_by,signed_at'), []), soft(peopleNames(), {})]);
    const cols = Array.isArray(ov.collections) ? ov.collections : [];
    const today = (Array.isArray(finds) ? finds : []).filter(f => !f.run);
    const errs = today.filter(f => f.severity === 'error'), warns = today.filter(f => f.severity === 'warning');
    const C = Object.fromEntries(cols.map(c => [c.id, c]));
    main().innerHTML = head('Reporting', 'State reports, built from what each stack already holds. Each department signs its own part (a Manager or above, never whoever built the run), then the file is sealed with its hash and the agency\'s receipt is recorded.') +
      kpis([{ label: 'Would fail today', value: `${go('?f=error')}${errs.length}</a>`, tone: errs.length ? 'bad' : 'ok', sub: 'state checks' },
            { label: 'District checks', value: `${go('?f=warning')}${warns.length}</a>`, tone: warns.length ? 'warn' : '', sub: 'warn only' },
            { label: 'Collections loaded', value: `${go('')}${cols.length}</a>` },
            { label: 'Runs', value: `${go('?runs')}${(runs || []).length}</a>` }]) +
      (cols.length ? card('Collections', table(cols, [
          { h: 'Collection', html: c => `<b>${esc(c.name)}</b><div class="small muted">${esc(c.agency)} · layout ${esc(c.layout_version)}</div>` },
          { h: 'Parts and who signs', html: c => (c.parts || []).map(p => `${esc(p.label)} <span class="muted">(${esc(p.department)})</span>`).join('<br>') },
          { h: 'Source', html: c => c.verified ? `${esc(c.source_id)} <span class="muted small">checked ${esc(day(c.verified))}</span>` : pill('Pause and confirm', 'warn') },
          { h: '', html: c => c.unready ? pill(c.unready, 'warn') : `<button class="sm" data-build="${esc(c.id)}">Build a run</button>` }]))
        : card('Collections', `<p class="pad">${pill('Pause and confirm', 'warn')} <b>Layout not loaded.</b> No state collection is loaded yet. Record layouts, code tables and
            checks come only from the agency's own published standards (TEA's Texas Education Data Standards). K12 Stack has not loaded them yet; there is nothing for you to send.
            Nothing here is built from memory.</p>`)) +
      (show.startsWith('f=') || today.length ? card(show === 'f=warning' ? 'District checks (warn only)' : 'Would fail today', table(
          today.filter(f => !show.startsWith('f=') || f.severity === show.slice(2)), [
          { h: 'Check', html: f => `${f.rule_source === 'district' ? pill('District check') : status(f.severity === 'error' ? 'Fail' : 'Warning')}` },
          { h: 'Record', html: f => f.source_ref ? `<a href="${esc(f.source_ref)}">${esc(f.record_type)} ${esc(f.record_key)}</a>` : `${esc(f.record_type)} ${esc(f.record_key)}` },
          { h: 'What is wrong', k: 'message' }, { h: 'Collection', v: f => C[f.collection]?.name || f.collection }], { empty: 'Nothing would fail today.' })) : '') +
      card('Runs', table(runs || [], [
        { h: 'Collection', v: r => C[r.collection]?.name || r.collection }, { h: 'As of', v: r => day(r.as_of) }, { h: 'Status', html: r => status(r.status) },
        { h: 'Signed', html: r => (signs || []).filter(s => s.run === r.id).map(s => `${esc(s.department)}: ${esc(P[s.signed_by] || '')}`).join('<br>') || '<span class="muted">None yet</span>' },
        { h: 'Built by', v: r => P[r.built_by] || '' }, { h: 'Hash', html: r => r.sha256 ? `<code class="small">${esc(r.sha256.slice(0, 12))}…</code>` : '' },
        { h: '', html: r => r.status === 'Checked' ? `<button class="sm" data-sign="${esc(r.id)}">Sign a part</button>`
            : r.status === 'Signed' ? `<button class="sm primary" data-seal="${esc(r.id)}">Seal</button>`
            : r.status === 'Sealed' ? `<button class="sm" data-submit="${esc(r.id)}">Record receipt</button>` : esc(r.receipt || '') }], { empty: 'No runs yet.' }));

    bind('[data-build]', 'click', (e, b) => formDialog('Build a run', [{ name: 'as_of', label: 'As of', type: 'date', value: todayIso(), required: true }],
      'Build and check', f => act('build_report_run', { p_collection: b.dataset.build, p_as_of: f.as_of }, r => `Built: ${r.rows} rows, ${r.errors} failing, ${r.warnings} warnings`)));
    bind('[data-sign]', 'click', (e, b) => { const r = runs.find(x => x.id === b.dataset.sign), c = C[r.collection] || { parts: [] };
      const open = (c.parts || []).filter(p => !(signs || []).some(s => s.run === r.id && s.feed_key === p.feed));
      const errsHere = (finds || []).filter(f => f.run === r.id && f.severity === 'error').length;
      decide(`${c.name || r.collection}: sign a part`, { facts: [['As of', day(r.as_of)], ['Built by', esc(P[r.built_by] || '')], ['Failing checks', String(errsHere)]],
        rec: errsHere ? { verdict: 'Do not sign yet', tone: 'bad', summary: 'State checks fail on this run. Fix the records and build a new run: a run with a failing check cannot be sealed.' }
          : { verdict: 'Sign your department\'s part', tone: 'ok', summary: 'Every state check passes. Sign only the part your department feeds, after checking its rows.' },
        basis: [{ kind: 'Owner decision', cite: 'Decision 0003, G5', verified: 'built-in', text: 'Each feeding department signs its own part: a Manager or above in that department, never whoever built the run.' }],
        options: open.map(p => ({ label: `Sign: ${p.label}`, what: `Signs for ${p.department}.`, when: 'you have checked these rows against your records.',
          run: () => act('sign_report_part', { p_run: r.id, p_feed: p.feed }, 'Signed') })) }); });
    bind('[data-seal]', 'click', (e, b) => decide('Seal the run', { facts: [['Run', esc(b.dataset.seal.slice(0, 8))]],
      rec: { verdict: 'Seal', tone: 'ok', summary: 'Every part is signed. Sealing stores the file once with its hash and files it as a document; a change after this means a new run.' },
      basis: [{ kind: 'Built-in control', cite: 'Checked on the server', verified: 'built-in', text: 'A run seals only when every part is signed and no state check fails, and never by whoever built it.' }],
      options: [{ label: 'Seal', primary: true, what: 'Stores the file and its hash.', when: 'it is ready to send to the agency.', run: () => act('seal_report_run', { p_run: b.dataset.seal }, 'Sealed') }] }));
    bind('[data-submit]', 'click', (e, b) => formDialog('Record the agency\'s receipt', [{ name: 'receipt', label: 'Confirmation number or receipt', required: true, full: true }],
      'Mark submitted', f => act('mark_report_submitted', { p_run: b.dataset.submit, p_receipt: f.receipt }, 'Marked submitted')));
  },
};
export default pages;
