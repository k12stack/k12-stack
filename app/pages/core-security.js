// Core › Security (the second sign-in step: the district's rules and resets for a lost phone, 0288) and
// Core › Backups (the district's own records, sealed so only the district can open them, 0289).
// docs/design/backups-and-mfa.md. The server decides who sees and does what; these screens show only what it allows and
// every action is checked again on the server. Sensitive actions need a fresh code: withCode() asks for one and retries.
import { districtIso } from '../today.js';
import { $, main, esc, rpc, sel, toast, pill, table, kpis, head, card, opts, formDialog, openDialog, closeDialog, bind, when, num, problem } from '../ui.js';
import { withCode, actWithCode } from '../mfa.js';

const soft = async (p, d) => { try { return await p; } catch { return d; } };
const refused = (title, lead, e) => { main().innerHTML = head(title, lead) + (e?.kind ? problem(e) : `<div class="notice">${esc(e?.message || e)}</div>`); };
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
const COPY = { download: 'A backup keeper downloads each copy', storage: 'Sent to the district\'s own storage' };
const STATUS = { queued: ['Waiting to start', 'warn'], running: ['Running', 'warn'], ready: ['Ready', 'ok'], failed: ['Failed', 'bad'], deleted: ['Deleted', ''] };
const ACTION = { copy_requested: 'Asked for a full copy', copy_approved: 'Full copy approved', copy_refused: 'Full copy refused', copy_downloaded: 'Full copy downloaded', requested: 'Asked for a backup', started: 'Started', ready: 'Finished', finished: 'Finished', failed: 'Failed', downloaded: 'Downloaded',
  copied: 'Copied to the district\'s storage', copy_failed: 'Copy to storage failed', deleted: 'Old copy deleted', settings: 'Settings saved',
  storage_key: 'Storage access key saved', storage_approved: 'Storage place approved', key_added: 'Key added', key_approved: 'Key approved', key_retired: 'Key retired' };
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
  const can = o.can || {}, s = o.settings || {}, st = s.storage, keys = o.keys || [], list = o.backups || [];
  const approved = keys.filter(k => k.approved_at);
  const lastGood = list.find(b => b.status === 'ready');
  const kept = list.filter(b => b.status === 'ready').length;
  const storageOn = s.local_copy === 'storage';

  main().innerHTML = head('Backups', 'A copy of the district\'s own records, sealed so that only the district can open it. Only the district can open these backups. K12 Stack keeps the public key only. The whole database is backed up separately by the hosting platform or the district\'s own server (docs/security.md, Backups).',
      can.run ? `<button class="primary" id="runnow" ${o.ready_to_run ? '' : 'disabled title="Add a backup key and have a second person approve it first"'}>Run a backup now</button>` : '') +
    (o.ready_to_run ? '' : `<div class="notice">Backups can't run yet. Add a backup key below, then have a second person approve it.</div>`) +
    kpis([{ label: 'Last good backup', value: lastGood ? esc(when(lastGood.finished_at || lastGood.requested_at)) : 'None yet', tone: lastGood ? 'ok' : 'warn' },
          { label: 'Copies on the server', value: `<a href="#" id="tohist">${kept} of ${esc(num(s.keep_count))}</a>`, sub: 'older ones are deleted' },
          { label: 'Backup keys approved', value: `${approved.length}`, sub: keys.length > approved.length ? `${keys.length - approved.length} waiting for a second person` : 'only these can open a backup' },
          { label: 'Schedule', value: esc(SCHEDULE[s.schedule] || s.schedule), sub: s.schedule === 'off' ? 'run by hand only' : esc(hourLabel(s.run_hour_utc ?? 8)) }]) +
    `<div class="cols">` +
    card('Settings', `<table class="tbl"><tbody>
        <tr><th>How often</th><td>${esc(SCHEDULE[s.schedule] || s.schedule)}</td></tr>
        <tr><th>Time</th><td>${esc(hourLabel(s.run_hour_utc ?? 8))}</td></tr>
        <tr><th>Copies kept on the server</th><td>${esc(String(s.keep_count ?? 8))}</td></tr>
        <tr><th>The district's own copy</th><td>${esc(COPY[s.local_copy] || s.local_copy)}</td></tr></tbody></table>
      <p class="small muted">Run by hand at most four times a day. A backup leaves out sign-in secrets, which a restore sets up again, and fields sealed with the district's encryption key stay sealed: keep that key with the backup key.</p>
      ${can.set_up ? '<div class="row"><button class="ghost" id="editset">Change settings</button></div>' : ''}`) +
    card('The district\'s own storage', st ? `<table class="tbl"><tbody>
        <tr><th>Address</th><td><code>${esc(st.endpoint)}</code></td></tr><tr><th>Bucket</th><td><code>${esc(st.bucket)}</code></td></tr>
        <tr><th>Region</th><td>${esc(st.region || 'us-east-1')}</td></tr><tr><th>Folder</th><td>${esc(st.prefix || '(top of the bucket)')}</td></tr>
        <tr><th>Access key</th><td>${st.has_secret ? pill('Saved, encrypted', 'ok') : pill('Not saved yet', 'warn')}</td></tr>
        <tr><th>Set up by</th><td>${esc(st.proposed_by || '')}</td></tr>
        <tr><th>Approved</th><td>${st.approved_by ? `${esc(st.approved_by)} · ${esc(when(st.approved_at))}` : pill('Waiting for a second person', 'warn')}</td></tr></tbody></table>
      ${storageOn ? '' : '<p class="small muted">Saved, but not in use: settings say a backup keeper downloads each copy.</p>'}
      <div class="row">${st.can_approve ? '<button class="primary" id="approvest">Approve this storage place</button>' : ''}
        ${can.set_up ? `<button class="ghost" id="stkey">${st.has_secret ? 'Replace the access key' : 'Save the access key'}</button>` : ''}</div>
      <p class="small muted">Copies go there only after a second person approves the place and its access key. The access key is encrypted before it is saved and is never shown again.</p>`
      : `<p>${storageOn ? 'No storage place saved yet.' : 'Not used. Each copy is downloaded by a backup keeper.'} To send copies automatically to storage the district owns (an S3-compatible bucket on the district's own server or NAS, or a cloud account in the district's name), choose it in the settings.</p>`) +
    `</div>` +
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
      { h: 'District copy', html: b => b.copy_error ? `${pill('Copy failed', 'bad')}<div class="small">${esc(b.copy_error)}</div>`
          : b.copied_at ? `Copied ${esc(when(b.copied_at))}` : b.downloads ? `Downloaded ${num(b.downloads)} ${b.downloads === 1 ? 'time' : 'times'}` : '' },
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
  bind('#stkey', 'click', () => formDialog('Access key for the district\'s storage', [
      { name: 'id', label: 'Access key ID', required: true, full: true },
      { name: 'secret', label: 'Secret access key', type: 'password', required: true, full: true, help: 'Encrypted before it is saved. Nobody can see it again, not even you.' }],
    'Save the access key', f => actWithCode(() => edge('?do=storage-key', { access_key_id: f.id.trim(), secret_access_key: f.secret.trim() }),
      'Access key saved. A second person must approve it before copies go there.', redraw),
    'Make a key that can only write to this bucket, so it can add copies but not read or delete them.'));
  bind('#approvest', 'click', () => {
    if (!confirm(`Approve ${st.endpoint}/${st.bucket} as the place for the district's backup copies?`)) return;
    actWithCode(() => rpc('approve_backup_storage'), 'Storage place approved.', redraw);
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
  const st = s.storage || {};
  openDialog('Backup settings', `<form class="grid2" id="bkset">
      <label>How often<select name="schedule">${opts(Object.keys(SCHEDULE), s.schedule || 'weekly', k => SCHEDULE[k])}</select></label>
      <label>Time<select name="hour">${opts([...Array(24).keys()].map(String), String(s.run_hour_utc ?? 8), h => hourLabel(+h))}</select></label>
      <label>Copies kept on the server<input type="number" name="keep" min="1" max="60" value="${esc(String(s.keep_count ?? 8))}" required><small>1 to 60. Older copies are deleted.</small></label>
      <label>The district's own copy<select name="copy">${opts(Object.keys(COPY), s.local_copy || 'download', k => COPY[k])}</select></label>
      <fieldset class="full" id="stfields" style="border:1px solid var(--line);border-radius:8px;padding:12px">
        <legend>The district's own storage (any S3-compatible bucket)</legend>
        <div class="grid2">
          <label>Address<input name="endpoint" value="${esc(st.endpoint || '')}" placeholder="https://s3.us-east-1.amazonaws.com"><small>Starts with https:// and has no path. A district NAS running MinIO works too.</small></label>
          <label>Bucket<input name="bucket" value="${esc(st.bucket || '')}" placeholder="district-backups"></label>
          <label>Region<input name="region" value="${esc(st.region || '')}" placeholder="us-east-1"></label>
          <label>Folder (optional)<input name="prefix" value="${esc(st.prefix || '')}" placeholder="k12stack"></label>
        </div>
        <p class="small muted">A new or changed place waits for a second person to approve it, and needs its access key saved again.</p>
      </fieldset>
      <div class="full formactions"><button type="button" class="ghost" id="dlgcancel">Cancel</button><button class="primary">Save settings</button></div></form>`, d => {
    const form = d.querySelector('#bkset'), fs = d.querySelector('#stfields'), f = n => form.elements.namedItem(n);
    const show = () => { fs.hidden = f('copy').value !== 'storage' && !f('endpoint').value; };
    show(); f('copy').addEventListener('change', show);
    d.querySelector('#dlgcancel').addEventListener('click', closeDialog);
    form.addEventListener('submit', e => {
      e.preventDefault();
      const v = n => f(n).value.trim() || null;
      actWithCode(() => rpc('save_backup_settings', { p_schedule: f('schedule').value, p_keep_count: +f('keep').value, p_local_copy: f('copy').value,
          p_run_hour_utc: +f('hour').value, p_endpoint: v('endpoint'), p_bucket: v('bucket'), p_region: v('region'), p_prefix: v('prefix') }),
        r => r?.storage_needs_approval ? 'Saved. A second person must approve the new storage place, and its access key must be saved.' : 'Backup settings saved.', redraw);
    });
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
