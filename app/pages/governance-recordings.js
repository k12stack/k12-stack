// Board and Governance Stack, phase 4 (0170): recordings, captions and closed sessions.
// A transcript is a convenience; the minutes the Board approves are the official record. Captions are loaded from a file a person
// chooses, so this works with no transcription provider. Captions that fall inside a closed session are left out on the server,
// and the text of a closed session is never stored, searched or sent anywhere. For a closed meeting only a fingerprint of the
// record and the place the original is kept are filed here, and every look at it is logged.
import { main, esc, day, when, num, rpc, act, head, card, kpis, table, pill, bind, openDialog, formDialog, toast } from '../ui.js';
import { parseCaptions, clock, seconds, linkAt } from '../captions.js';
import '../gov-style.js';

const soft = async (p, d) => { try { const v = await p; return v ?? d; } catch { return d; } };
const SAMPLE = pill('Sample data', 'warn');
const qp = () => new URLSearchParams(location.hash.split('?')[1] || '');
const here = (view, params) => { const s = new URLSearchParams(params).toString(); return `#/governance/${view}${s ? '?' + s : ''}`; };
const length = s => s ? clock(s) : '';
const sha256 = async file => [...new Uint8Array(await crypto.subtle.digest('SHA-256', await file.arrayBuffer()))].map(b => b.toString(16).padStart(2, '0')).join('');
const plural = (n, one, many) => `${num(n)} ${n === 1 ? one : many}`;

// Highlight the searched words in a caption. The words are escaped first, so a caption can never add markup.
function mark(text, q) {
  const words = [...new Set(String(q || '').replace(/["()]/g, ' ').split(/\s+/).filter(w => w.length >= 2 && !/^(or|and|not)$/i.test(w) && !w.startsWith('-')))];
  const safe = esc(text);
  if (!words.length) return safe;
  const re = new RegExp('(' + words.map(w => esc(w).replace(/[.*+?^${}()|[\]\\]/g, '\\$&')).join('|') + ')', 'gi');
  return safe.replace(re, '<mark>$1</mark>');
}

const NOT_RECORD = 'A transcript is a convenience. It is not the official record: the minutes, approved by the Board, are.';

function archiveCard(b) {
  const src = b.source ? ` <a href="${esc(b.source)}" target="_blank" rel="noopener">Read the law</a>` : '';
  if (b.applies === 'yes') return card('Online archive rule', `<p>${pill('Applies', 'ok')} The district has confirmed it. The archived recording goes online not later than seven days after it was made. The days are counted from the recording date, or the meeting date when none is filed. <span class="small muted">${esc(b.authority || "Tex. Gov't Code §551.128")}.</span>${src}</p>`);
  if (b.applies === 'no') return card('Online archive rule', `<p>${pill('Marked as not applying')} The district has said the archived-recording rule does not apply to it. <span class="small muted">${esc(b.authority || "Tex. Gov't Code §551.128")}.</span>${src}</p>`);
  return card('Online archive rule', `<p>${pill('Not confirmed', 'warn')} An elected school board of a district with 10,000 or more students must post archived recordings online (${esc(b.authority || "Tex. Gov't Code §551.128")}).${src}
    The system does not decide whether this district is covered. Ask counsel, then set “The archived-recording rule applies to this district” in Core › Settings to yes or no. Until then no deadline is counted.</p>`);
}

function archiveCell(m, applies) {
  if (m.online_on) return pill(`Online ${day(m.online_on)}`, 'ok');
  if (applies !== 'yes') return m.recordings ? '<span class="small muted">Not online yet</span>' : '';
  if (m.days_to_due < 0) return pill(`${-m.days_to_due} day${m.days_to_due === -1 ? '' : 's'} late`, 'bad');
  return pill(`Due ${day(m.due)}`, m.days_to_due <= 3 ? 'warn' : '');
}

// ------------------------------------------------------------------ one recording
async function recordingPage(id, at) {
  const o = await soft(rpc('governance_recording', { p_id: id }), null);
  if (!o) { main().innerHTML = head('Recording', `That recording is not available. <a href="${here('recordings')}">All recordings</a>`); return; }
  const r = o.recording, tr = o.transcript, segs = o.segments || [], marks = o.marks || [], canClosedRange = o.can_closed;
  const needsMark = r.has_closed && !r.closed_marked;
  const nearest = at != null ? segs.filter(s => +s.start <= at).pop() : null;
  const markRow = k => `<tr><td><a href="${esc(here('recordings', { r: r.id, t: k.at }))}">${esc(clock(k.at))}${k.to != null ? ' to ' + esc(clock(k.to)) : ''}</a></td><td>${pill(k.kind, k.kind === 'Closed session' ? 'warn' : '')}</td><td>${esc(k.label || '')}</td>
    <td>${o.can_manage && (k.kind !== 'Closed session' || canClosedRange) ? `<button class="sm" data-strike="${esc(k.id)}">Strike</button>` : ''}</td></tr>`;

  main().innerHTML = head(r.title, `${esc(r.kind)} recording of the ${esc(day(r.meeting_date))} ${esc(r.meeting_kind)} meeting. ${r.sample ? SAMPLE : ''} <a href="${here('recordings')}">All recordings</a>`,
    o.can_manage ? '<button id="ed">Change details</button> <button id="am">Add a timestamp</button> <button class="primary" id="lc">Load a caption file</button>' : '') +
    `<div class="govnote">${esc(NOT_RECORD)}</div>` +
    card('The recording', `<p>${r.source_url ? `<a href="${esc(r.source_url)}" target="_blank" rel="noopener">Open the recording</a>${at != null ? ` · <a href="${esc(linkAt(r.source_url, at))}" target="_blank" rel="noopener">Open it at ${esc(clock(at))}</a>` : ''}` : 'Filed as a document.'}
      ${r.duration ? ` · ${esc(length(r.duration))} long` : ''} · recorded ${esc(day(r.recorded_on))} · ${r.online_on ? `online since ${esc(day(r.online_on))}` : 'not online yet'}</p>
      ${r.note ? `<p class="small">${esc(r.note)}</p>` : ''}`) +
    card('Timestamps', (needsMark ? `<div class="govblock"><b>This meeting had a closed session, and no closed range is marked on this recording.</b> Mark where the Board went into and came out of closed session before you load captions. Otherwise say, when you load them, that the recording stops when the closed session begins.</div>` : '')
      + (marks.length ? `<table class="govfixed"><thead><tr><th>At</th><th>Kind</th><th>What</th><th></th></tr></thead><tbody>${marks.map(markRow).join('')}</tbody></table>` : '<p class="muted">No timestamps yet. Mark where each agenda item and motion starts so the transcript can be read by item.</p>')
      + '<p class="small muted">A closed range tells the system to leave out every caption inside it. A mark entered in error is struck, with the reason, and stays on file.</p>') +
    card('Transcript', tr
      ? `<p>${pill('Not the official record')} ${tr.edited ? pill(plural(tr.edited, 'caption corrected', 'captions corrected'), 'warn') : ''} ${tr.open_only ? pill('Open part only') : ''} ${tr.sample ? SAMPLE : ''}
          <span class="small muted">Loaded ${esc(when(tr.loaded_at))} by ${esc(tr.loaded_by || '')}${tr.format ? ' from a ' + esc(tr.format) + ' file' : ''}. ${plural(tr.cues, 'caption', 'captions')}${tr.left_out ? `; ${plural(tr.left_out, 'caption', 'captions')} left out inside a closed session` : ''}.</span></p>
        ${tr.note ? `<p class="small">${esc(tr.note)}</p>` : ''}
        <label class="small">Find in this transcript <input type="search" id="tf" placeholder="Words" style="max-width:260px"></label>
        <div id="cues">${segs.map(s => `<div class="govcue ${nearest && nearest.id === s.id ? 'on' : ''}" data-body="${esc((s.speaker || '') + ' ' + s.body)}">
          <a class="govt" href="${r.source_url ? esc(linkAt(r.source_url, +s.start)) : '#'}" ${r.source_url ? 'target="_blank" rel="noopener"' : ''} title="Open the recording at this time">${esc(clock(s.start))}</a>
          <div><div class="small muted">${[s.speaker, s.item ? 'Item: ' + s.item : ''].filter(Boolean).map(esc).join(' · ')} ${s.edited ? pill('Corrected', 'warn') : ''}</div><div>${esc(s.body)}</div></div>
          ${o.can_manage ? `<button class="sm" data-fix="${esc(s.id)}">Correct</button>` : '<span></span>'}</div>`).join('')}</div>
        <p class="small muted" id="tfn"></p>`
      : `<p class="muted">No captions are loaded. Export a caption file (WebVTT or SubRip) from the meeting host or the video service and load it here. It works with no transcription provider.</p>${o.can_manage ? '<button class="primary" id="lc2">Load a caption file</button>' : ''}`);

  document.querySelector('.govcue.on')?.scrollIntoView({ block: 'center' });
  const segById = Object.fromEntries(segs.map(s => [s.id, s]));
  const hms = 'For example 1:02:05.';

  const detailForm = () => formDialog('Change the recording', [
    { name: 'title', label: 'Title', required: true, full: true, value: r.title }, { name: 'source_url', label: 'Link to the recording', type: 'url', full: true, value: r.source_url, help: 'Must start with https://.' },
    { name: 'duration', label: 'Length', value: r.duration ? clock(r.duration) : '', help: hms }, { name: 'online_on', label: 'Day it went online', type: 'date', value: r.online_on || '' },
    { name: 'note', label: 'Note', type: 'textarea', full: true, value: r.note }], 'Save', f => {
      const d = f.duration.trim() ? seconds(f.duration) : null;
      if (f.duration.trim() && d == null) return toast('Write the length as hours:minutes:seconds, such as 2:05:30.', 'bad');
      return act('save_recording', { p_id: r.id, p_fields: { title: f.title, source_url: f.source_url, duration_seconds: d, online_on: f.online_on || null, note: f.note } }, 'Saved'); });
  bind('#ed', 'click', detailForm);

  bind('#am', 'click', () => formDialog('Add a timestamp', [
    { name: 'kind', label: 'What it marks', type: 'select', options: ['Item', 'Motion', 'Closed session', 'Note'], value: 'Item' },
    { name: 'at', label: 'Starts at', required: true, help: hms },
    { name: 'to', label: 'For a closed session: comes back to open session at', help: 'The captions between the two times are left out.' },
    { name: 'item', label: 'For an item: which one', type: 'select', blank: 'Not an item', options: o.items || [], full: true },
    { name: 'motion', label: 'For a motion: which one', type: 'select', blank: 'Not a motion', options: o.motions || [], full: true },
    { name: 'label', label: 'Words for the note (optional for the others)', full: true }], 'Add', f => {
      const a = seconds(f.at), t = f.to.trim() ? seconds(f.to) : null;
      if (a == null) return toast('Write the start as hours:minutes:seconds, such as 1:02:05.', 'bad');
      if (f.to.trim() && t == null) return toast('Write the end as hours:minutes:seconds, such as 1:45:00.', 'bad');
      return act('save_mark', { p_recording: r.id, p_kind: f.kind, p_at: a, p_to: t, p_item: f.kind === 'Item' ? f.item || null : null, p_motion: f.kind === 'Motion' ? f.motion || null : null, p_label: f.label || null },
        x => x.blanked ? `Added. ${plural(x.blanked, 'caption', 'captions')} inside the closed range ${x.blanked === 1 ? 'was' : 'were'} blanked.` : 'Added'); },
    'A closed session is marked here only as a time range. Nothing said in it is written down on this screen.'));

  bind('[data-strike]', 'click', (e, b) => formDialog('Strike this mark', [{ name: 'why', label: 'What was wrong with it', type: 'textarea', required: true, full: true }], 'Strike',
    f => act('strike_mark', { p_mark: b.dataset.strike, p_reason: f.why }, x => x.note || 'Struck. It stays on file.'), 'The mark stays on file with your reason.'));

  const loadForm = () => {
    openDialog('Load a caption file', `<p class="muted">Choose the caption file from the meeting host or the video service. It is read in your browser; only the captions are sent. A new file replaces the current transcript. The earlier one is kept but never shown or searched.</p>
      <form class="grid2" id="lf"><label class="full">Caption file (.vtt, .srt or .txt)<input type="file" name="file" accept=".vtt,.srt,.txt,text/vtt,text/plain" required></label>
        <div class="full small" id="lp" aria-live="polite">Choose a file to see what is in it.</div>
        ${needsMark ? `<label class="full">This meeting had a closed session<select name="oo" required><option value="">Choose one</option><option value="y">This recording stops when the Board goes into closed session</option></select>
          <small>Otherwise close this and mark where the closed session runs on the recording. K12 Stack will not load captions that may include it.</small></label>` : ''}
        <label class="full">Where the captions came from (optional)<input name="note" placeholder="For example: exported from the meeting host"></label>
        <div class="full formactions"><button type="button" class="ghost" id="lcancel">Cancel</button><button class="primary" id="lgo" disabled>Load the captions</button></div></form>`, d => {
      let parsed = null;
      d.querySelector('#lcancel').addEventListener('click', () => d.close());
      d.querySelector('input[type=file]').addEventListener('change', async e => {
        const file = e.target.files[0]; const box = d.querySelector('#lp'), go = d.querySelector('#lgo'); parsed = null; go.disabled = true;
        if (!file) { box.textContent = 'Choose a file to see what is in it.'; return; }
        parsed = parseCaptions(await file.text());
        if (!parsed.cues.length) { box.innerHTML = `${pill('No captions found', 'bad')} That file has no timed captions. WebVTT, SubRip and a list of timestamps and lines are read.`; parsed = null; return; }
        const c = parsed.cues; box.innerHTML = `${pill(parsed.format, 'ok')} ${plural(c.length, 'caption', 'captions')}, from ${esc(clock(c[0].start))} to ${esc(clock(c[c.length - 1].end))}${parsed.skipped ? `. ${plural(parsed.skipped, 'block', 'blocks')} that were not captions ${parsed.skipped === 1 ? 'was' : 'were'} skipped` : ''}.`;
        go.disabled = false; });
      d.querySelector('#lf').addEventListener('submit', e => { e.preventDefault(); if (!parsed) return; const f = new FormData(e.target);
        act('load_transcript', { p_recording: r.id, p_cues: parsed.cues, p_format: parsed.format, p_note: f.get('note') || null, p_open_only: f.get('oo') === 'y' },
          x => `${plural(x.cues, 'caption', 'captions')} loaded${x.left_out ? `; ${plural(x.left_out, 'caption', 'captions')} left out because ${x.left_out === 1 ? 'it falls' : 'they fall'} inside a closed session` : ''}${x.blank ? `; ${plural(x.blank, 'caption', 'captions')} had no text` : ''}.`); }); }); };
  bind('#lc', 'click', loadForm); bind('#lc2', 'click', loadForm);

  bind('[data-fix]', 'click', (e, b) => { const s = segById[b.dataset.fix];
    formDialog('Correct a caption', [{ name: 'body', label: `Caption at ${clock(s.start)}`, type: 'textarea', required: true, full: true, value: s.body }], 'Save',
      f => act('correct_segment', { p_segment: s.id, p_body: f.body }, 'Corrected. The original wording is kept.'), 'The original wording is kept with the correction. The transcript still is not the official record.'); });

  bind('#tf', 'input', (e, el) => { const q = el.value.trim().toLowerCase(); let n = 0;
    document.querySelectorAll('.govcue').forEach(c => { const hit = !q || c.dataset.body.toLowerCase().includes(q); c.style.display = hit ? '' : 'none'; if (hit) n++; });
    document.getElementById('tfn').textContent = q ? `${plural(n, 'caption matches', 'captions match')}.` : ''; });
}

// ------------------------------------------------------------------ the list, with search
const pages = {
  async 'Recordings'() {
    const p = qp();
    if (p.get('r')) return recordingPage(p.get('r'), p.get('t') != null ? +p.get('t') : null);
    const q = (p.get('q') || '').trim(), f = p.get('f') || '';
    const o = await soft(rpc('governance_recordings'), null);
    if (!o) { main().innerHTML = head('Recordings', 'Your role does not include Board Services.'); return; }
    const s = q ? await soft(rpc('search_transcripts', { p_q: q }), null) : null;
    const applies = o.broadcast.applies;
    const mt = o.meetings || [], rc = o.recordings || [];
    const withRec = mt.filter(m => m.recordings > 0), late = mt.filter(m => !m.online_on && applies === 'yes' && m.days_to_due < 0);
    const withTx = rc.filter(r => (r.cues || 0) > 0);
    const shown = f === 'rec' ? withRec : f === 'late' ? late : f === 'tx' ? mt.filter(m => withTx.some(r => r.meeting === m.id)) : f === 'none' ? mt.filter(m => !m.recordings) : mt;
    const label = { rec: 'Meetings with a recording', late: 'Meetings whose archive is late', tx: 'Meetings with a transcript', none: 'Meetings with no recording' }[f];
    const prov = o.provider || {};

    main().innerHTML = head('Recordings and transcripts', `Where each Board meeting's recording is, what was said when, and whether the archive is online on time. ${mt.some(m => m.sample) ? SAMPLE : ''}`,
      o.can_manage ? '<button class="primary" id="nr">File a recording</button>' : '') +
      `<div class="govnote">${esc(NOT_RECORD)} Captions inside a closed session are left out, and the text of a closed session is never kept here.</div>` +
      kpis([{ label: 'Meetings held', value: `<a href="${here('recordings')}">${num(mt.length)}</a>`, sub: 'in the last 13 months' },
        { label: 'With a recording', value: `<a href="${here('recordings', { f: 'rec' })}">${num(withRec.length)}</a>` },
        { label: 'With no recording', value: `<a href="${here('recordings', { f: 'none' })}">${num(mt.length - withRec.length)}</a>`, tone: mt.length - withRec.length ? 'warn' : 'ok' },
        { label: 'With a transcript', value: `<a href="${here('recordings', { f: 'tx' })}">${num(new Set(withTx.map(r => r.meeting)).size)}</a>` },
        ...(applies === 'yes' ? [{ label: 'Archive late', value: `<a href="${here('recordings', { f: 'late' })}">${num(late.length)}</a>`, tone: late.length ? 'bad' : 'ok', sub: 'not online within seven days' }] : [])]) +
      archiveCard(o.broadcast) +
      card('Transcription', `<p>${prov.provider ? pill(`Provider: ${prov.provider}`, prov.allowed ? 'ok' : 'warn') : pill('No provider connected')} ${esc(prov.reason || '')}</p>
        <p class="small muted">Sending audio to a provider is not part of this screen. A caption file works with any provider, or none. Closed-session material is never sent to a provider.</p>`) +
      card('Search what was said', `<form id="sq" style="display:flex;flex-wrap:wrap;gap:8px;align-items:end;margin-bottom:8px"><label class="small">Words <input type="search" name="q" value="${esc(q)}" placeholder="bond, “tax rate”" style="min-width:260px"></label> <button class="primary">Search</button>${q ? ` <a href="${here('recordings')}">Clear</a>` : ''}</form>` +
        (s ? (s.too_short ? '<p class="muted">Type at least two letters.</p>'
            : !s.total ? `<p class="muted">No caption has those words. Closed sessions are not searched, and a meeting with no transcript has nothing to search.</p>`
            : `<p class="small muted">${s.total > s.hits.length ? `Showing the latest ${num(s.hits.length)} of ${num(s.total)} captions. Narrow the words to see the rest.` : plural(s.total, 'caption', 'captions')}. Each time opens the recording at that moment. This is not the official record.</p>`
              + s.hits.map(h => `<div class="govhit"><div class="small muted"><a href="${here('recordings', { r: h.recording, t: h.start })}">${esc(day(h.date))} · ${esc(h.kind)} meeting · ${esc(h.title)} · ${esc(clock(h.start))}</a>${h.speaker ? ' · ' + esc(h.speaker) : ''}${h.item ? ' · Item: ' + esc(h.item) : ''}</div><div>${mark(h.body, q)}</div></div>`).join(''))
          : '<p class="small muted">Searches the captions of open meetings. Closed sessions are not in the index.</p>')) +
      card(label || 'Meetings', table(shown, [
        { h: 'Meeting', html: m => `<a href="#/governance/meetings?m=${esc(m.id)}">${esc(day(m.date))}</a> ${m.sample ? SAMPLE : ''}` }, { h: 'Kind', v: m => m.kind },
        { h: 'Recordings', html: m => m.recordings ? `<a href="${here('recordings', { r: (rc.find(r => r.meeting === m.id) || {}).id })}">${num(m.recordings)}</a>` : pill('None', 'warn') },
        { h: 'Closed session', v: m => m.has_closed ? 'Yes' : '', html: m => m.has_closed ? `<a href="${here('closed-sessions')}">Yes</a>` : '' },
        { h: 'Online archive', html: m => archiveCell(m, applies) }], { empty: label ? 'None.' : 'No Board meeting has been held in the last 13 months.', search: false }) + (label ? `<p><a href="${here('recordings')}">All meetings</a></p>` : '')) +
      card('Recordings', table(rc, [
        { h: 'Title', html: r => `<a href="${here('recordings', { r: r.id })}"><b>${esc(r.title)}</b></a> ${r.sample ? SAMPLE : ''}` }, { h: 'Meeting', v: r => day(r.meeting_date) }, { h: 'Kind', v: r => r.kind },
        { h: 'Length', v: r => length(r.duration) }, { h: 'Online', html: r => r.online_on ? esc(day(r.online_on)) : '<span class="muted">Not yet</span>' },
        { h: 'Captions', html: r => r.cues ? `${num(r.cues)}${r.left_out ? ` <span class="small muted">(${num(r.left_out)} left out)</span>` : ''}` : '<span class="muted">None</span>' }], { empty: 'No recording is filed yet.' }));

    bind('#sq', 'submit', (e, form) => { const v = new FormData(form).get('q').trim(); location.hash = here('recordings', v ? { q: v } : {}); });
    bind('#nr', 'click', () => formDialog('File a recording', [
      { name: 'meeting', label: 'Meeting', type: 'select', required: true, full: true, options: mt.map(m => ({ value: m.id, label: `${day(m.date)} · ${m.kind}${m.recordings ? ` · ${m.recordings} filed` : ''}` })) },
      { name: 'kind', label: 'Audio or video', type: 'select', options: ['Video', 'Audio'] }, { name: 'title', label: 'Title', required: true, placeholder: 'For example: Regular meeting, full video' },
      { name: 'source_url', label: 'Link to the recording', type: 'url', required: true, full: true, help: 'Where it is kept or streamed. Must start with https://.' },
      { name: 'duration', label: 'Length (optional)', help: 'For example 2:05:30.' }, { name: 'recorded_on', label: 'Recorded on (optional)', type: 'date', help: 'Blank means the meeting day.' },
      { name: 'online_on', label: 'Day it went online (optional)', type: 'date', help: 'Fill this in when the archive is posted.' }, { name: 'note', label: 'Note (optional)', type: 'textarea', full: true }], 'File',
      f => { const d = f.duration.trim() ? seconds(f.duration) : null;
        if (f.duration.trim() && d == null) return toast('Write the length as hours:minutes:seconds, such as 2:05:30.', 'bad');
        return act('save_recording', { p_id: null, p_fields: { meeting: f.meeting, kind: f.kind, title: f.title, source_url: f.source_url, duration_seconds: d, recorded_on: f.recorded_on || null, online_on: f.online_on || null, note: f.note || null } }, 'Filed'); },
      'File the link to a recording of a meeting that has been held. This screen does not store the recording itself.'));
  },

  // ---------------------------------------------------------------- closed sessions
  async 'Closed sessions'() {
    const o = await soft(rpc('governance_closed_records'), null);
    if (!o) { main().innerHTML = head('Closed sessions', 'Your role does not include closed-session records.'); return; }
    const f = qp().get('f') || '';
    const all = o.sections || [], need = x => !x.attorney_only, filed = x => x.records.length > 0;
    const missing = all.filter(x => need(x) && !filed(x)), attorney = all.filter(x => x.attorney_only), withRec = all.filter(filed), pending = all.filter(x => x.records.some(r => r.action_pending));
    const shown = f === 'missing' ? missing : f === 'attorney' ? attorney : f === 'rec' ? withRec : f === 'pending' ? pending : all;
    const label = { missing: 'Closed sections with no record', attorney: 'Consultations with the attorney', rec: 'Closed sections with a record', pending: 'Records with an action pending' }[f];
    const sec = id => all.find(x => x.section === id);

    main().innerHTML = head('Closed sessions', 'The record the law requires for each closed meeting. Only a fingerprint of the file and the place the original is kept are filed here.',
      '') +
      `<div class="govnote">K12 Stack never holds a closed-session recording or certified agenda, and nothing said in a closed session goes to an AI provider. Who else may see a closed-session record, and when, is a legal question this screen does not answer: ask counsel.</div>` +
      kpis([{ label: 'Closed sections', value: `<a href="${here('closed-sessions')}">${num(all.length)}</a>`, sub: 'meetings held, last 13 months' },
        { label: 'No record on file', value: `<a href="${here('closed-sessions', { f: 'missing' })}">${num(missing.length)}</a>`, tone: missing.length ? 'bad' : 'ok' },
        { label: 'With a record', value: `<a href="${here('closed-sessions', { f: 'rec' })}">${num(withRec.length)}</a>` },
        { label: 'Attorney consultation', value: `<a href="${here('closed-sessions', { f: 'attorney' })}">${num(attorney.length)}</a>`, sub: 'no record required' },
        { label: 'Action pending', value: `<a href="${here('closed-sessions', { f: 'pending' })}">${num(pending.length)}</a>`, tone: pending.length ? 'warn' : '' }]) +
      card('What the law says', `<p>A certified agenda or a recording is required for each closed meeting, except a private consultation with the attorney (${esc(o.authority_record || "Tex. Gov't Code §551.103")}). It is kept for at least two years after the meeting (${esc(o.authority_keep || "Tex. Gov't Code §551.104")}), and longer while an action about the session is pending.
        <span class="small muted">This is not legal advice. Which section a closed session was held under is named on the agenda by a person.</span></p>`) +
      card(label || 'Closed sections', table(shown, [
        { h: 'Meeting', html: x => `<a href="#/governance/meetings?m=${esc(x.meeting)}">${esc(day(x.date))}</a> <span class="small muted">${esc(x.meeting_kind)}</span> ${x.sample ? SAMPLE : ''}` },
        { h: 'Closed section', html: x => `<b>${esc(x.title)}</b><div class="small muted">${x.closed_under ? 'Held under ' + esc(x.closed_under) : 'Section not named on the agenda'}</div>` },
        { h: 'Record', html: x => x.records.length ? x.records.map(r => `<div>${pill(r.kind, 'ok')} <span class="small">kept until ${esc(day(r.kept_until))}${r.action_pending ? ' ' + pill('Action pending', 'warn') : ''}</span>
              <div class="small muted">Filed ${esc(when(r.filed_at))} by ${esc(r.filed_by || '')}${r.opens ? ` · opened ${plural(r.opens, 'time', 'times')}` : ''}</div>
              <div>${o.can_manage ? `<button class="sm" data-chg="${esc(r.id)}" data-sec="${esc(x.section)}">Change</button>` : ''} ${o.can_read ? `<button class="sm" data-open="${esc(r.id)}">Open</button>` : ''}</div></div>`).join('')
            : x.attorney_only ? `${pill('No record required')}<div class="small muted">A private consultation with the attorney, as named on the agenda (${esc(o.authority_record || "Tex. Gov't Code §551.103")}).</div>` : pill('No record on file', 'bad') },
        { h: '', html: x => o.can_manage ? `<button class="sm ${x.records.length || x.attorney_only ? '' : 'primary'}" data-file="${esc(x.section)}">File a record</button>` : '' }],
        { empty: label ? 'None.' : 'No closed session has been held in the last 13 months.', search: false }) + (label ? `<p><a href="${here('closed-sessions')}">All closed sections</a></p>` : '')) +
      (o.can_read ? card('Who has looked', `<p class="small muted">Every filing, change and look is logged, and the log cannot be edited. The last 100 entries are shown.</p>` + table(o.log || [], [
        { h: 'When', v: l => when(l.at) }, { h: 'Who', v: l => l.who }, { h: 'What', html: l => pill(l.action, l.action === 'Opened' ? 'warn' : '') },
        { h: 'Record', v: l => `${day(l.date)} · ${l.section} · ${l.kind}` }, { h: 'Reason', v: l => l.purpose || '' }], { empty: 'Nothing has been logged.', search: false })) : '');

    bind('[data-file]', 'click', (e, b) => { const x = sec(b.dataset.file);
      formDialog('File the record', [
        { name: 'kind', label: 'Kind of record', type: 'select', options: ['Certified agenda', 'Recording'], full: true },
        { name: 'file', label: 'The file', type: 'file', full: true, help: 'Its fingerprint is worked out in your browser. The file is not uploaded.' },
        { name: 'sha', label: 'Or paste its fingerprint (SHA-256, 64 characters)', full: true, help: 'For a file too large to choose here.' },
        { name: 'kept_at', label: 'Where the original is kept', required: true, full: true, help: 'The place only, such as a locked cabinet or a vault shelf. Not the contents.' },
        { name: 'kept_until', label: 'Keep until (optional)', type: 'date', help: `Blank means ${day(x.least_until)}, two years after the meeting. That is the least the law allows.` },
        { name: 'note', label: 'Note (optional)', type: 'textarea', full: true, help: 'Do not write anything that was said in the session.' }], 'File',
        async v => { let h = '';
          try { h = v.file && v.file.size ? await sha256(v.file) : (v.sha || '').trim().toLowerCase(); } catch { return toast('That file could not be read here. Paste its fingerprint instead.', 'bad'); }
          return act('file_closed_record', { p_section: x.section, p_kind: v.kind, p_sha256: h, p_kept_at: v.kept_at, p_kept_until: v.kept_until || null, p_note: v.note || null }, r => `Filed. Kept until ${day(r.kept_until)}.`); },
        `${esc(x.title)}, ${esc(day(x.date))}. Only the fingerprint and the place are kept. The file never leaves where it is.`); });

    bind('[data-chg]', 'click', (e, b) => { const x = sec(b.dataset.sec), rec = x.records.find(r => r.id === b.dataset.chg);
      formDialog('Change the record', [
        { name: 'kept_until', label: 'Keep until', type: 'date', value: rec.kept_until, help: 'It can only be moved later.' },
        { name: 'kept_at', label: 'New place the original is kept (optional)', full: true, help: 'Leave blank to keep the place as it is.' },
        { name: 'action', label: 'An action about this session', type: 'select', full: true, options: [{ value: '', label: 'No change' }, { value: 'pending', label: 'One is pending, so the record is kept until it ends' }, { value: 'ended', label: 'It has ended' }], value: '' },
        { name: 'action_note', label: 'What the action is, or how it ended', type: 'textarea', full: true, help: 'Needed when you change the action.' },
        { name: 'note', label: 'Note (optional)', type: 'textarea', full: true }], 'Save', v => {
          const p = {}; if (v.kept_until && v.kept_until !== rec.kept_until) p.kept_until = v.kept_until; if (v.kept_at.trim()) p.kept_at = v.kept_at;
          if (v.action) { p.action_pending = v.action === 'pending'; p.action_note = v.action_note; } if (v.note.trim()) p.note = v.note;
          if (!Object.keys(p).length) return toast('Nothing was changed.', 'bad');
          return act('change_closed_record', { p_id: rec.id, p_fields: p }, 'Saved. The change is logged.'); },
        `${esc(x.title)}, ${esc(day(x.date))}.`); });

    bind('[data-open]', 'click', (e, b) => formDialog('Open the record', [{ name: 'why', label: 'Why you are opening it', type: 'textarea', required: true, full: true, help: 'At least eight characters. The reason is logged with your name.' }], 'Open',
      async v => { const r = await act('open_closed_record', { p_id: b.dataset.open, p_purpose: v.why }, 'Opened. The look is logged.'); if (!r) return;
        openDialog('The record', `<table class="govfixed"><tbody><tr><th>Kind</th><td>${esc(r.kind)}</td></tr><tr><th>Where the original is kept</th><td>${esc(r.kept_at)}</td></tr><tr><th>Fingerprint (SHA-256)</th><td style="word-break:break-all">${esc(r.sha256)}</td></tr>
          <tr><th>Kept until</th><td>${esc(day(r.kept_until))}</td></tr><tr><th>Action pending</th><td>${r.action_pending ? esc(r.action_note || 'Yes') : 'No'}</td></tr>${r.note ? `<tr><th>Note</th><td>${esc(r.note)}</td></tr>` : ''}</tbody></table>
          <label class="full">Check a file against the fingerprint <input type="file" data-local id="chk"></label><p id="chkr" class="small" aria-live="polite"></p><p class="small muted">The file is read in your browser and goes nowhere. This look was logged.</p>`, d => {
          d.querySelector('#chk').addEventListener('change', async e => { const file = e.target.files[0], out = d.querySelector('#chkr'); if (!file) { out.textContent = ''; return; }
            const h = await sha256(file); out.innerHTML = h === r.sha256 ? `${pill('Matches', 'ok')} This is the file that was filed.` : `${pill('Does not match', 'bad')} This is not the file that was filed.`; }); }); },
      'Opening a closed-session record is limited and logged. Who may see it is a question for counsel.'));
  },
};

export default pages;
