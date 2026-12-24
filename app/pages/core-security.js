// Core › Security (the second sign-in step: the district's rules and resets for a lost phone, 0288) and
// Core › Backups (the district's own records, sealed so only the district can open them, 0289).
// docs/design/backups-and-mfa.md. The server decides who sees and does what; these screens show only what it allows and
// every action is checked again on the server. Sensitive actions need a fresh code: withCode() asks for one and retries.
import { districtIso } from '../today.js';
import { $, main, esc, rpc, sel, toast, pill, table, kpis, head, card, opts, formDialog, openDialog, closeDialog, bind, when, num } from '../ui.js';
import { withCode, actWithCode } from '../mfa.js';

const soft = async (p, d) => { try { return await p; } catch { return d; } };
const refused = (title, lead, e) => { main().innerHTML = head(title, lead) + `<div class="notice">${esc(e.message || e)}</div>`; };
const HOW = { in_person: 'In person', video_call: 'On a video call', call_back: 'Called back the number on file' };
const RESET = { requested: 'Waiting for a second approval', approved: 'Approved', declined: 'Declined', done: 'Done', expired: 'Expired' };

// ======================================================================= Core › Security
async function Security(ctx) {
  const redraw = () => Security(ctx);
  let rules = null, rulesErr = null;
  try { rules = await rpc('mfa_rules'); } catch (e) { rulesErr = e.message; }
  const resets = await soft(rpc('mfa_resets_list'), []);
  const enrollBy = rules?.enroll_by ? new Date(rules.enroll_by) : null;
  const dateVal = enrollBy && enrollBy > new Date() ? enrollBy.toLocaleDateString('en-CA', { timeZone: 'America/Chicago' }) : '';
  main().innerHTML = head('Security', 'A second sign-in step: after signing in, staff enter a 6-digit code from an authenticator app on their phone. The server checks it on every request, not only this screen (docs/security.md, Second sign-in step).',
      '<a class="btn ghost" href="#/me/security">Your own sign-in security</a>') +
    (rules ? kpis([{ label: 'Turned on', value: num(rules.turned_on), sub: 'people use a second sign-in step' },
                   { label: 'Still to set up', value: num(rules.must_but_not_on), sub: 'must use it and have not set it up', tone: rules.must_but_not_on ? 'warn' : '' },
                   { label: 'Set up by', value: enrollBy ? (enrollBy > new Date() ? esc(enrollBy.toLocaleDateString('en-US', { timeZone: 'America/Chicago', month: 'short', day: 'numeric' })) : 'Now') : 'Now', sub: enrollBy && enrollBy > new Date() ? 'until then people may wait' : 'required at sign-in' }]) : '') +
    card('Who must use a second sign-in step', rules ? `<form id="mfarules" class="mfarules">
        <fieldset class="pickgroup"><legend class="small muted">Staff in any checked group must use it. Anyone who turns it on for themselves keeps it on.</legend>
        ${(rules.groups || []).map(g => `<label class="pick"><input type="checkbox" name="group" value="${esc(g.id)}" ${(rules.require_groups || []).includes(g.id) || g.locked ? 'checked' : ''} ${g.locked ? 'disabled' : ''}>
          <span><b>${esc(g.label)}</b>${g.locked ? ' ' + pill('Always on') : ''}<small>${esc(g.help)}</small></span></label>`).join('')}</fieldset>
        <div class="grid2">
          <label>Set it up by<input type="date" name="enroll_by" value="${esc(dateVal)}"><small>Until this day, people who must use it are asked at every sign-in and may wait. Leave it blank to require it now. At most 90 days ahead.</small></label>
          <label>Ask for a new code after (minutes)<input type="number" name="fresh" min="5" max="60" step="1" value="${esc(String(rules.fresh_minutes ?? 15))}" required>
            <small>Sensitive steps, like changing these rules or downloading a backup, need a code entered this recently. 5 to 60.</small></label>
        </div>
        <div class="formactions"><button class="primary" type="submit">Save the rules</button></div></form>`
      : `<p>${esc(rulesErr || 'Only administrators see the sign-in rules.')}</p>`) +
    card('Resets for a lost phone', `<p>Someone who lost their phone and has no spare app can't sign in. Two different administrators reset it:
        one asks, a second approves. Neither may be the person. Check who the person is first, in person, on a video call, or by calling back the number on file.
        After the reset they set up a new app at their next sign-in. A request older than a day must be made again.</p>
      <div class="row"><button class="primary" id="askreset">Ask for a reset</button></div>
      ${table(resets, [
        { h: 'Person', html: r => `<b>${esc(r.person)}</b>` },
        { h: 'Why', k: 'reason' },
        { h: 'Identity checked', v: r => HOW[r.checked_how] || r.checked_how },
        { h: 'Asked by', html: r => `${esc(r.requested_by)}<div class="small muted">${esc(when(r.requested_at))}</div>` },
        { h: 'Status', html: r => pill(RESET[r.status] || r.status, r.status === 'requested' ? 'warn' : r.status === 'declined' || r.status === 'expired' ? '' : 'ok') },
        { h: 'Decided by', html: r => r.decided_by ? `${esc(r.decided_by)}<div class="small muted">${esc(when(r.decided_at))}</div>` : '' },
        { h: '', html: r => r.can_decide ? `<button class="primary sm" data-approve="${esc(r.id)}">Approve</button> <button class="ghost sm" data-decline="${esc(r.id)}">Decline</button>`
            : r.mine && r.status === 'requested' ? '<span class="small muted">Another administrator approves</span>' : '' }],
        { empty: 'No resets in the last 90 days.' })}`);

  bind('#mfarules', 'submit', (e, f) => {
    const groups = [...f.querySelectorAll('input[name=group]:checked')].map(i => i.value);
    const d = f.elements.namedItem('enroll_by').value;
    actWithCode(() => rpc('save_mfa_rules', { p_groups: groups, p_enroll_by: d ? districtIso(d + 'T23:59:00') : null,
      p_fresh_minutes: +f.elements.namedItem('fresh').value }),
      'Sign-in rules saved', redraw);
  });
  bind('#askreset', 'click', async () => {
    const people = (await soft(sel('people', 'id,full_name,level,active', q => q.eq('active', true).order('full_name')), []))
      .filter(p => p.level >= 1 && p.id !== ctx?.me?.person?.id);
    formDialog('Ask for a reset', [
      { name: 'person', label: 'Whose second sign-in step', type: 'select', blank: 'Choose a person', required: true, full: true, options: people.map(p => ({ value: p.id, label: p.full_name })) },
      { name: 'how', label: 'How you checked who they are', type: 'select', required: true, full: true, blank: 'Choose one',
        options: Object.entries(HOW).map(([value, label]) => ({ value, label })) },
      { name: 'reason', label: 'Why', type: 'textarea', required: true, full: true, help: 'A sentence, for example "Phone lost on a field trip; no spare app."' },
    ], 'Ask for the reset', f => actWithCode(() => rpc('mfa_reset_request', { p_person: f.person, p_reason: f.reason, p_checked_how: f.how }),
      'Asked. A second administrator must approve it.', redraw),
    'A second administrator approves it. They are told now.');
  });
  bind('[data-approve]', 'click', (e, b) => {
    const r = resets.find(x => x.id === b.dataset.approve);
    if (!confirm(`Approve the reset for ${r?.person || 'this person'}? Their authenticator apps are removed, and they set up a new one at their next sign-in.`)) return;
    actWithCode(() => rpc('mfa_reset_decide', { p_reset: b.dataset.approve, p_approve: true }), 'Approved. They set up a new app at their next sign-in.', redraw);
  });
  bind('[data-decline]', 'click', (e, b) => actWithCode(() => rpc('mfa_reset_decide', { p_reset: b.dataset.decline, p_approve: false }), 'Declined.', redraw));
}

// ======================================================================= Core › Backups
const size = b => b == null ? '' : b >= 1e9 ? `${(b / 1e9).toFixed(1)} GB` : b >= 1e6 ? `${(b / 1e6).toFixed(1)} MB` : `${Math.max(1, Math.round(b / 1e3))} KB`;
const SCHEDULE = { off: 'Off', daily: 'Every day', weekly: 'Every week, early Sunday' };
const KIND = { backup_computer: 'Backup computer (USB drive or network folder)', s3: 'S3-compatible storage', google_drive: 'Google Drive', onedrive: 'OneDrive' };
const PLACE = { needs_key: ['Needs its key', 'warn'], needs_sign_in: ['Needs a sign-in', 'warn'], needs_approval: ['Waiting for a second person', 'warn'],
  paused: ['Paused', ''], failing: ['Last copy failed', 'bad'], ok: ['Working', 'ok'], waiting: ['Ready, no copy yet', ''] };
const STATUS = { queued: ['Waiting to start', 'warn'], running: ['Running', 'warn'], ready: ['Ready', 'ok'], failed: ['Failed', 'bad'], deleted: ['Deleted', ''] };
const ACTION = { copy_requested: 'Asked for a full copy', copy_approved: 'Full copy approved', copy_refused: 'Full copy refused', copy_downloaded: 'Full copy downloaded', requested: 'Asked for a backup', started: 'Started', ready: 'Finished', finished: 'Finished', failed: 'Failed', downloaded: 'Downloaded',
  copied: 'Copied to the district\'s storage', copy_failed: 'Copy to storage failed', deleted: 'Old copy deleted', settings: 'Settings saved',
  storage_key: 'Storage access key saved', storage_approved: 'Storage place approved', key_added: 'Key added', key_approved: 'Key approved', key_retired: 'Key retired',
  place_added: 'Place added', place_changed: 'Place changed', place_key: 'Key saved for a place', place_approved: 'Place approved', place_paused: 'Place paused',
  place_resumed: 'Place resumed', place_removed: 'Place removed', place_sign_in_started: 'Sign-in started', place_signed_in: 'Signed in for the district' };
// The hour is kept in UTC; show it in Central time as well (it moves an hour with daylight saving).
const hourLabel = h => `${new Date(Date.UTC(2026, 0, 15, h)).toLocaleTimeString('en-US', { timeZone: 'America/Chicago', hour: 'numeric' })} Central (${String(h).padStart(2, '0')}:00 UTC)`;

// The district-backup Edge Function, as the signed-in person (the server checks everything again)
async function edge(path, body) {
  const { callFunction } = await import('../cloud.js');
  let r;
  try { r = await callFunction('district-backup', path, body); }
  catch (e) { throw new Error(e.detail?.reason || e.message); }
  if (r && r.allowed === false) throw new Error(r.reason || 'Not allowed');
  return r;
}
const download = (href, name) => { const a = Object.assign(document.createElement('a'), { href, download: name, rel: 'noopener' }); document.body.appendChild(a); a.click(); a.remove(); };
const copyBtn = t => `<button type="button" class="ghost sm" data-copy="${esc(t)}">Copy</button>`;

async function Backups(ctx) {
  const redraw = () => Backups(ctx);
  let o;
  try { o = await rpc('backup_overview'); } catch (e) { return refused('Backups', 'Copies of the district\'s own records.', e); }
  const can = o.can || {}, s = o.settings || {}, keys = o.keys || [], list = o.backups || [], places = o.destinations || [];
  const approved = keys.filter(k => k.approved_at);
  const lastGood = list.find(b => b.status === 'ready');
  const kept = list.filter(b => b.status === 'ready').length;
  const failing = places.filter(d => d.state === 'failing');
  const back = new URLSearchParams((location.hash.split('?')[1]) || '');

  main().innerHTML = head('Backups', 'A copy of the district\'s own records, sealed so that only the district can open it. Only the district can open these backups. K12 Stack keeps the public key only. The whole database is backed up separately by the hosting platform or the district\'s own server (docs/security.md, Backups).',
      can.run ? `<button class="primary" id="runnow" ${o.ready_to_run ? '' : 'disabled title="Add a backup key and have a second person approve it first"'}>Run a backup now</button>` : '') +
    (o.ready_to_run ? '' : `<div class="notice">Backups can't run yet. Add a backup key below, then have a second person approve it.</div>`) +
    (back.get('signed_in') ? `<div class="notice ok">Signed in for the district. A second person approves the place before copies go there.</div>` : '') +
    (back.get('sign_in_failed') ? `<div class="notice bad">The sign-in did not finish: ${esc(back.get('sign_in_failed'))}</div>` : '') +
    (failing.length ? `<div class="notice bad">${failing.length === 1 ? `The last copy to <b>${esc(failing[0].label)}</b> failed: ${esc(failing[0].last_error || '')}` : `${failing.length} places had a failed copy. See Where copies go.`}</div>` : '') +
    kpis([{ label: 'Last good backup', value: lastGood ? esc(when(lastGood.finished_at || lastGood.requested_at)) : 'None yet', tone: lastGood ? 'ok' : 'warn' },
          { label: 'Copies on the server', value: `<a href="#" id="tohist">${kept} of ${esc(num(s.keep_count))}</a>`, sub: 'older ones are deleted' },
          { label: 'Places copies go', value: `${places.filter(d => ['ok', 'waiting'].includes(d.state)).length} working`, tone: failing.length ? 'bad' : places.length ? 'ok' : 'warn',
            sub: places.length ? `${places.length} set up` : 'none yet: download by hand' },
          { label: 'Backup keys approved', value: `${approved.length}`, sub: keys.length > approved.length ? `${keys.length - approved.length} waiting for a second person` : 'only these can open a backup' },
          { label: 'Schedule', value: esc(SCHEDULE[s.schedule] || s.schedule), sub: s.schedule === 'off' ? 'run by hand only' : esc(hourLabel(s.run_hour_utc ?? 8)) }]) +
    `<div class="cols">` +
    card('Settings', `<table class="tbl"><tbody>
        <tr><th>How often</th><td>${esc(SCHEDULE[s.schedule] || s.schedule)}</td></tr>
        <tr><th>Time</th><td>${esc(hourLabel(s.run_hour_utc ?? 8))}</td></tr>
        <tr><th>Copies kept on the server</th><td>${esc(String(s.keep_count ?? 8))}</td></tr></tbody></table>
      <p class="small muted">Run by hand at most four times a day. Each place keeps its own number of copies, set below.</p>
      ${can.set_up ? '<div class="row"><button class="ghost" id="editset">Change settings</button></div>' : ''}`) +
    card('What a backup holds', `<p>The district's records, its sign-in accounts (names, email addresses, when they last signed in) and the files in its own folder.</p>
      <p><b>Not in a backup:</b></p><ul class="small">${(o.not_included || []).map(t => `<li>${esc(t)}</li>`).join('')}</ul>`) +
    `</div>` +
    card('Where copies go', `<p>Every backup is sealed with the district's keys before it leaves the server, so a place only ever holds a file nobody can read without the district's private key. A district can use several places, and each one waits for a second person to approve it.</p>
      ${places.length ? places.map(d => placeBlock(d, can)).join('') : '<p class="muted">No places yet. Until one is set up and approved, someone who may download backups saves each copy by hand.</p>'}
      ${can.set_up ? '<div class="row"><button class="primary" id="addplace">Add a place</button></div>' : ''}
      <table class="tbl"><thead><tr><th>Way</th><th>Automatic or by hand</th><th>How it works</th></tr></thead><tbody>
        ${(o.methods || []).map(m => `<tr><td>${esc(m.label)}</td><td>${m.automatic ? pill('Automatic', 'ok') : pill('By hand or on its own computer', '')}</td><td class="small">${esc(m.how)}</td></tr>`).join('')}
      </tbody></table>
      <p class="small muted">A web browser can't save to a USB drive on a schedule. To have copies land on a USB drive or network folder by themselves, use a backup computer: a small program on a district computer that fetches each new copy.</p>`) +
    card('Backup keys', `<p>Each backup is sealed to every approved key. Only someone with a key's private file can open it. A new key works only after a second person approves it.</p>
      ${table(keys, [
        { h: 'Key', html: k => `<b>${esc(k.label)}</b><div class="small"><code>${esc(k.fingerprint)}</code></div>` },
        { h: 'Added', html: k => `${esc(k.added_by)}<div class="small muted">${esc(when(k.added_at))}</div>` },
        { h: 'Approved', html: k => k.approved_at ? `${esc(k.approved_by)}<div class="small muted">${esc(when(k.approved_at))}</div>` : pill('Waiting for a second person', 'warn') },
        { h: '', html: k => `${k.can_approve ? `<button class="primary sm" data-approvekey="${esc(k.id)}">Approve</button> ` : ''}${can.set_up ? `<button class="ghost sm" data-retire="${esc(k.id)}">Retire</button>` : ''}` }],
        { empty: 'No backup keys yet.', search: false })}
      ${can.set_up ? '<div class="row"><button class="primary" id="makekey">Make a backup key</button><button class="ghost" id="addkey">Add a key you already have</button></div>' : ''}`) +
    `<div id="bkhistory">` + card('Backups', table(list, [
      { h: 'Asked for', html: b => `${esc(when(b.requested_at))}<div class="small muted">${b.kind === 'scheduled' ? 'On the schedule' : `By hand${b.requested_by ? ', ' + esc(b.requested_by) : ''}`}</div>` },
      { h: 'Status', html: b => pill(...(STATUS[b.status] || [b.status, ''])) },
      { h: 'Finished', v: b => when(b.finished_at) },
      { h: 'Size', num: true, v: b => size(b.bytes) },
      { h: 'Rows', num: true, html: b => b.rows == null ? '' : `${num(b.rows)}<div class="small muted">${num(b.tables)} tables</div>` },
      { h: 'Fingerprint (SHA-256)', html: b => b.sha256 ? `<code title="${esc(b.sha256)}">${esc(b.sha256.slice(0, 12))}…</code> ${copyBtn(b.sha256)}` : '' },
      { h: 'Copies sent', html: b => `${b.copies_ok ? `${num(b.copies_ok)} sent` : ''}${b.copies_failed ? ` ${pill(`${num(b.copies_failed)} failed`, 'bad')}` : ''}${b.copy_error ? `<div class="small">${esc(b.copy_error)}</div>` : ''}${b.downloads ? `<div class="small muted">Downloaded ${num(b.downloads)} ${b.downloads === 1 ? 'time' : 'times'}</div>` : ''}` },
      { h: 'Problem', v: b => b.error || '' },
      { h: '', html: b => can.download && b.status === 'ready' ? `<button class="ghost sm" data-download="${esc(b.id)}">Download</button>` : '' }],
      { empty: 'No backups yet.' })) + `</div>` +
    card('Recent events', table(o.events || [], [
      { h: 'When', v: e => when(e.at) }, { h: 'What', v: e => ACTION[e.action] || String(e.action || '').replace(/_/g, ' ') },
      { h: 'Who', v: e => e.who || 'K12 Stack' }, { h: 'Detail', k: 'detail' }], { empty: 'Nothing yet.' })) + '<div id="copies"></div>';
  import('../core-copies.js').then(m => m.copies($('#copies'))).catch(() => {});   // a full copy and the reporting copy (0368)

  bind('[data-copy]', 'click', async (e, b) => { try { await navigator.clipboard.writeText(b.dataset.copy); toast('Copied.', 'ok'); } catch { toast(b.dataset.copy); } });
  bind('#tohist', 'click', () => document.getElementById('bkhistory')?.scrollIntoView({ behavior: 'smooth', block: 'start' }));
  bind('#runnow', 'click', () => actWithCode(() => edge('?do=request', {}), 'Backup started. It shows in the list when it is done.', redraw));
  bind('#editset', 'click', () => settingsDialog(s, redraw));
  bind('#addplace', 'click', () => placeDialog(null, redraw));
  bind('[data-place-edit]', 'click', (e, b) => placeDialog(places.find(d => d.id === b.dataset.placeEdit), redraw));
  bind('[data-place-approve]', 'click', (e, b) => {
    const d = places.find(x => x.id === b.dataset.placeApprove);
    if (!confirm(`Approve "${d?.label}" (${KIND[d?.kind] || d?.kind}) as a place for the district's backup copies?`)) return;
    actWithCode(() => rpc('approve_backup_destination', { p_id: d.id }), 'Place approved. The next backup goes there too.', redraw);
  });
  bind('[data-place-pause]', 'click', (e, b) => {
    const d = places.find(x => x.id === b.dataset.placePause);
    actWithCode(() => rpc('set_backup_destination_enabled', { p_id: d.id, p_enabled: !d.enabled }), d.enabled ? 'Paused.' : 'Resumed.', redraw);
  });
  bind('[data-place-remove]', 'click', (e, b) => {
    const d = places.find(x => x.id === b.dataset.placeRemove);
    if (!confirm(`Remove "${d?.label}"? Nothing more goes there and its key or sign-in is deleted. Copies already there stay where they are.`)) return;
    actWithCode(() => rpc('remove_backup_destination', { p_id: d.id }), r => r?.note || 'Removed.', redraw);
  });
  bind('[data-place-key]', 'click', (e, b) => formDialog('Access key for the storage', [
      { name: 'id', label: 'Access key ID', required: true, full: true },
      { name: 'secret', label: 'Secret access key', type: 'password', required: true, full: true, help: 'Encrypted before it is saved. Nobody can see it again, not even you.' }],
    'Save the access key', f => actWithCode(() => edge('?do=place-key', { place: b.dataset.placeKey, access_key_id: f.id.trim(), secret_access_key: f.secret.trim() }),
      'Access key saved. A second person must approve it before copies go there.', redraw),
    'Make a key that can add, list and delete files in this bucket only (K12 Stack deletes only its own old copies). Nothing else.'));
  bind('[data-place-signin]', 'click', async (e, b) => {
    try { const r = await withCode(() => edge('?do=connect', { place: b.dataset.placeSignin })); location.assign(r.url); }
    catch (err) { toast(err.message, 'bad'); }
  });
  bind('[data-place-fetchkey]', 'click', async (e, b) => {
    const d = places.find(x => x.id === b.dataset.placeFetchkey);
    if (d?.state !== 'needs_key' && !confirm('Make a new fetch key? The backup computer stops fetching until it has the new key and a second person approves it again.')) return;
    try {
      const r = await withCode(() => rpc('new_backup_fetch_key', { p_id: d.id }));
      if (r?.allowed === false) throw new Error(r.reason);
      fetchKeyDialog(r.fetch_key, d);
      await redraw();
    } catch (err) { toast(err.message, 'bad'); }
  });
  bind('#addkey', 'click', () => addKeyDialog('', redraw));
  bind('#makekey', 'click', () => formDialog('Make a backup key', [
      { name: 'label', label: 'Name for this key', value: 'IT safe', required: true, full: true, help: 'Where its private file will be kept, for example "IT safe, sealed envelope".' }],
    'Make the key', f => makeKey(f.label.trim() || 'Backup key', redraw),
    'The key is made in this browser. Its private file downloads to this computer and is never sent anywhere.'));
  bind('[data-approvekey]', 'click', (e, b) => {
    const k = keys.find(x => x.id === b.dataset.approvekey);
    if (!confirm(`Approve the key "${k?.label}" (${k?.fingerprint})? Check the fingerprint with the person who made it.`)) return;
    actWithCode(() => rpc('approve_backup_key', { p_key: b.dataset.approvekey }), 'Key approved.', redraw);
  });
  bind('[data-retire]', 'click', (e, b) => {
    const k = keys.find(x => x.id === b.dataset.retire);
    if (!confirm(`Retire the key "${k?.label}"? New backups are no longer sealed to it. Backups already made still open with it.`)) return;
    actWithCode(() => rpc('retire_backup_key', { p_key: b.dataset.retire }), r => r?.warning || 'Key retired.', redraw);
  });
  bind('[data-download]', 'click', async (e, b) => {
    try {
      const r = await withCode(() => edge('?do=download', { backup: b.dataset.download }));
      download(r.url, r.name);
      openDialog('Check the download', `<p>The download of <b>${esc(r.name)}</b>${r.bytes ? ` (${esc(size(r.bytes))})` : ''} has started. The link works for one minute.</p>
        <p>To be sure the file arrived whole, its SHA-256 fingerprint must be:</p><p><code>${esc(r.sha256)}</code> ${copyBtn(r.sha256)}</p>
        <p class="small muted">On a Mac or Linux: <code>shasum -a 256 ${esc(r.name)}</code>. On Windows, in PowerShell: <code>Get-FileHash ${esc(r.name)}</code>.</p>
        <p>Keep it where the district keeps its backups. It opens only with one of the district's backup key files, with <code>node scripts/backup-open.mjs</code>.</p>
        <div class="formactions"><button class="primary" type="button" id="dlgcancel">Done</button></div>`, d => {
        d.querySelector('#dlgcancel').addEventListener('click', closeDialog);
        d.querySelectorAll('[data-copy]').forEach(x => x.addEventListener('click', async () => { try { await navigator.clipboard.writeText(x.dataset.copy); toast('Copied.', 'ok'); } catch { toast(x.dataset.copy); } }));
      });
      await redraw();
    } catch (err) { toast(err.message, 'bad'); }
  });
}

function settingsDialog(s, redraw) {
  openDialog('Backup settings', `<form class="grid2" id="bkset">
      <label>How often<select name="schedule">${opts(Object.keys(SCHEDULE), s.schedule || 'weekly', k => SCHEDULE[k])}</select></label>
      <label>Time<select name="hour">${opts([...Array(24).keys()].map(String), String(s.run_hour_utc ?? 8), h => hourLabel(+h))}</select></label>
      <label>Copies kept on the server<input type="number" name="keep" min="1" max="60" value="${esc(String(s.keep_count ?? 8))}" required><small>1 to 60. Older copies are deleted. Each place keeps its own number.</small></label>
      <div class="full formactions"><button type="button" class="ghost" id="dlgcancel">Cancel</button><button class="primary">Save settings</button></div></form>`, d => {
    const form = d.querySelector('#bkset'), f = n => form.elements.namedItem(n);
    d.querySelector('#dlgcancel').addEventListener('click', closeDialog);
    form.addEventListener('submit', e => {
      e.preventDefault();
      actWithCode(() => rpc('save_backup_settings', { p_schedule: f('schedule').value, p_keep_count: +f('keep').value, p_local_copy: 'download',
          p_run_hour_utc: +f('hour').value }), 'Backup settings saved.', redraw);
    });
  });
}

// One place on the Backups page: what it is, whether it works, its last copies, and what this person may do with it.
function placeBlock(d, can) {
  const [label, tone] = PLACE[d.state] || [d.state, ''];
  const where = d.kind === 's3' ? `<code>${esc(d.settings?.endpoint || '')}/${esc(d.settings?.bucket || '')}${d.settings?.prefix ? '/' + esc(d.settings.prefix) : ''}</code>` : esc(KIND[d.kind] || d.kind);
  const next = { needs_key: d.kind === 'backup_computer' ? 'Make its fetch key, then set up the program on the district computer.' : 'Save its access key.',
    needs_sign_in: `Sign in to the district's ${d.kind === 'onedrive' ? 'Microsoft' : 'Google'} account for it.`,
    needs_approval: 'A second person who approves backups approves it here.' }[d.state];
  const last = (d.copies || []).slice(0, 5);
  return `<div class="card" style="margin:8px 0;padding:12px">
    <div class="row" style="justify-content:space-between"><b>${esc(d.label)}</b>${pill(label, tone)}</div>
    <div class="small">${where} · ${d.automatic ? 'automatic after each backup' : 'fetched by the backup computer when it is on'} · keeps ${esc(String(d.keep_count))} ${d.keep_count === 1 ? 'copy' : 'copies'}</div>
    <div class="small muted">Set up by ${esc(d.proposed_by || '')}${d.connected_by ? ` · signed in by ${esc(d.connected_by)}` : ''}${d.approved_by ? ` · approved by ${esc(d.approved_by)} ${esc(when(d.approved_at))}` : ''}</div>
    <div class="small">Last good copy: ${d.last_copy_at ? esc(when(d.last_copy_at)) : 'none yet'}${d.state === 'failing' ? `<br>${pill('Failed', 'bad')} ${esc(when(d.last_error_at))}: ${esc(d.last_error || '')}` : ''}</div>
    ${next ? `<p class="small"><b>Next:</b> ${esc(next)}</p>` : ''}
    ${last.length ? `<div class="small muted">Recent: ${last.map(c => `${c.ok ? '✓' : '✗'} ${esc(when(c.at))}`).join(' · ')}</div>` : ''}
    <div class="row">
      ${d.can_approve ? `<button class="primary sm" data-place-approve="${esc(d.id)}">Approve</button>` : ''}
      ${can.set_up && d.kind === 's3' ? `<button class="ghost sm" data-place-key="${esc(d.id)}">${d.state === 'needs_key' ? 'Save the access key' : 'Replace the access key'}</button>` : ''}
      ${can.set_up && (d.kind === 'google_drive' || d.kind === 'onedrive') ? `<button class="ghost sm" data-place-signin="${esc(d.id)}">${d.connected_at ? 'Sign in again' : 'Sign in'}</button>` : ''}
      ${can.set_up && d.kind === 'backup_computer' ? `<button class="ghost sm" data-place-fetchkey="${esc(d.id)}">${d.state === 'needs_key' ? 'Make the fetch key' : 'New fetch key'}</button>` : ''}
      ${can.set_up ? `<button class="ghost sm" data-place-edit="${esc(d.id)}">Change</button>
        <button class="ghost sm" data-place-pause="${esc(d.id)}">${d.enabled ? 'Pause' : 'Resume'}</button>
        <button class="ghost sm" data-place-remove="${esc(d.id)}">Remove</button>` : ''}
    </div></div>`;
}

function placeDialog(d, redraw) {
  const k = d?.kind || 'backup_computer', st = d?.settings || {};
  openDialog(d ? `Change "${d.label}"` : 'Add a place for backup copies', `<form class="grid2" id="plform">
      <label class="full">Kind<select name="kind" ${d ? 'disabled' : ''}>${opts(Object.keys(KIND), k, x => KIND[x])}</select></label>
      <label>Name<input name="label" value="${esc(d?.label || '')}" required maxlength="80" placeholder="Library server, USB drive"></label>
      <label>Copies kept there<input type="number" name="keep" min="1" max="400" value="${esc(String(d?.keep_count ?? 8))}" required><small>Older K12 Stack copies there are deleted. Other files are never touched.</small></label>
      <fieldset class="full" id="s3f" style="border:1px solid var(--line);border-radius:8px;padding:12px"><legend>S3-compatible storage</legend><div class="grid2">
        <label>Address<input name="endpoint" value="${esc(st.endpoint || '')}" placeholder="https://s3.us-east-1.amazonaws.com"><small>Starts with https:// and has no path. A NAS that speaks S3 works too.</small></label>
        <label>Bucket<input name="bucket" value="${esc(st.bucket || '')}" placeholder="district-backups"></label>
        <label>Region<input name="region" value="${esc(st.region || '')}" placeholder="us-east-1"></label>
        <label>Folder (optional)<input name="prefix" value="${esc(st.prefix || '')}" placeholder="k12stack"></label></div></fieldset>
      <p class="full small muted" id="plhelp"></p>
      <div class="full formactions"><button type="button" class="ghost" id="dlgcancel">Cancel</button><button class="primary">${d ? 'Save' : 'Add the place'}</button></div></form>`, dlg => {
    const form = dlg.querySelector('#plform'), f = n => form.elements.namedItem(n);
    const help = { backup_computer: 'Next you make a fetch key and put it in a small program on a district computer (Windows or Mac). That computer saves each new copy to a USB drive or network folder whenever it is on.',
      s3: 'Next you save an access key for the bucket. Amazon S3, Backblaze B2, Wasabi, Cloudflare R2, or a NAS such as Synology, QNAP or TrueNAS with S3 turned on.',
      google_drive: 'Next you sign in to the district\'s Google account. K12 Stack can see only the files it puts there, in a folder named "K12 Stack backups".',
      onedrive: 'Next you sign in to the district\'s Microsoft account. K12 Stack can see only its own app folder there (Apps › K12 Stack).' };
    const show = () => { const kind = f('kind').value; dlg.querySelector('#s3f').hidden = kind !== 's3'; dlg.querySelector('#plhelp').textContent = help[kind] + ' A second person then approves it.'; };
    show(); f('kind').addEventListener('change', show);
    dlg.querySelector('#dlgcancel').addEventListener('click', closeDialog);
    form.addEventListener('submit', e => {
      e.preventDefault();
      const kind = f('kind').value, v = n => f(n).value.trim();
      const settings = kind === 's3' ? { endpoint: v('endpoint'), bucket: v('bucket'), region: v('region') || undefined, prefix: v('prefix') || undefined } : {};
      actWithCode(() => rpc('save_backup_destination', { p_id: d?.id || null, p_kind: kind, p_label: v('label'), p_settings: settings, p_keep_count: +f('keep').value }),
        r => ({ needs_key: 'Saved. Next, its key.', needs_sign_in: 'Saved. Next, sign in for it.', needs_approval: 'Saved. A second person approves it next.' })[r?.state] || 'Saved.', redraw);
    });
  });
}

// The fetch key, shown once, with how to set up the backup computer.
function fetchKeyDialog(key, d) {
  openDialog('Fetch key for the backup computer', `<div class="notice"><b>Copy this key now. It is shown only once.</b> Whoever has it can download the district's sealed backups (which still open only with a backup key file).</div>
    <p><code style="word-break:break-all">${esc(key)}</code> ${copyBtn(key)}</p>
    <p><b>On the district computer</b> (it needs the USB drive or network folder attached):</p>
    <ol class="small">
      <li>Download <code>district-backup-agent.ps1</code> (Windows) or <code>district-backup-agent.sh</code> (Mac or Linux) from the K12 Stack scripts folder.</li>
      <li>Run it once with this key and the folder to save to. It saves the key so only that computer's account can read it.</li>
      <li>Schedule it (Task Scheduler on Windows, cron or launchd on a Mac) to run every few hours. Each time it fetches any new copy, checks its fingerprint, saves it, and keeps the newest ${esc(String(d?.keep_count ?? 8))}.</li>
    </ol>
    <p class="small muted">Full steps: docs/runbooks/district-backups.md. Then a second person approves "${esc(d?.label || '')}" here.</p>
    <div class="formactions"><button class="primary" type="button" id="dlgcancel">Done</button></div>`, dlg => {
    dlg.querySelector('#dlgcancel').addEventListener('click', closeDialog);
    dlg.querySelectorAll('[data-copy]').forEach(x => x.addEventListener('click', async () => { try { await navigator.clipboard.writeText(x.dataset.copy); toast('Copied.', 'ok'); } catch { toast(x.dataset.copy); } }));
  });
}

function addKeyDialog(publicKey, redraw) {
  formDialog('Add a backup key', [
    { name: 'label', label: 'Name for this key', required: true, full: true, help: 'Where its private file is kept, for example "IT safe, sealed envelope".' },
    { name: 'key', label: 'Public key', type: 'textarea', value: publicKey, required: true, full: true, help: 'It starts with k12bk1: and comes from Make a backup key or node scripts/backup-keys.mjs. Never paste the private key file.' }],
  'Add the key', f => {
    if (/x25519_d|mlkem768_secret|private/i.test(f.key)) return toast('That looks like the private key file. Paste only the public key, which starts with k12bk1:', 'bad');
    actWithCode(() => rpc('add_backup_key', { p_label: f.label.trim(), p_public_key: f.key.trim() }), r => `Key ${r?.fingerprint || ''} added. A second person must approve it.`, redraw);
  });
}

// A new key pair, made here. The private key downloads as a file and is never sent; only the public key goes to the server.
async function makeKey(label, redraw) {
  let kp;
  try { const { makeKeyPair } = await import('../backupcrypto.js'); kp = await makeKeyPair(label); }
  catch (e) { return toast(`This browser could not make a key (${e.message}). Use node scripts/backup-keys.mjs on a computer instead.`, 'bad'); }
  const name = `k12stack-backup-key-${kp.fingerprint}.json`;
  const save = () => { const url = URL.createObjectURL(new Blob([kp.privateKey], { type: 'application/json' })); download(url, name); setTimeout(() => URL.revokeObjectURL(url), 2000); };
  save();
  openDialog('Keep this key file safe', `<p><b>${esc(name)}</b> has downloaded to this computer.</p>
    <div class="notice"><b>Whoever has this file can open every backup of the district's records.</b>
      Keep two copies offline, in two different places, for example a USB key in the IT safe and a sealed envelope at another site.
      Don't email it or put it in a shared folder. K12 Stack never sees this file and can't make another copy. If every copy is lost, backups sealed to this key can't be opened.</div>
    <p>Fingerprint: <code>${esc(kp.fingerprint)}</code>. The person who approves the key checks this with you.</p>
    <form id="mkadd" class="grid2">
      <label class="full">Name for this key<input name="label" value="${esc(label)}" required></label>
      <label class="full">Public key (this is what K12 Stack keeps)<textarea name="key" rows="3" readonly>${esc(kp.publicKey)}</textarea></label>
      <label class="full"><span><input type="checkbox" name="kept" required> I saved the key file and will keep two copies offline.</span></label>
      <div class="full formactions"><button type="button" class="ghost" id="again">Download the file again</button><button class="primary">Add this key</button></div></form>`, d => {
    d.querySelector('#again').addEventListener('click', save);
    d.addEventListener('close', () => { kp.privateKey = null; }, { once: true });
    d.querySelector('#mkadd').addEventListener('submit', e => {
      e.preventDefault();
      actWithCode(() => rpc('add_backup_key', { p_label: e.target.elements.namedItem('label').value.trim() || label, p_public_key: kp.publicKey }),
        r => `Key ${r?.fingerprint || kp.fingerprint} added. A second person must approve it.`, redraw);
    });
  });
}

export default { Security, Backups };
