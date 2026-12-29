// Communications Stack (Wave 1, CM-02 to CM-06; 0816 to 0818). Messages to an audience, approvals, delivery reports, family
// languages and emergency alerts. Audiences come from the stacks that own the people; the server gives the list of who a person
// may write to, says each one in words, and decides again who may send.
import { districtIso } from '../today.js';
import { main, esc, day, when, sel, rpc, act, head, card, kpis, table, status, pill, bind, openDialog, closeDialog, formDialog, peopleNames, toast, loadWords } from '../ui.js';
import { unlessRefused } from '../parts.js';

const go = (v, n) => `<a href="#/communications/${v}">${n}</a>`;
const KINDS = [
  { value: 'staff_all', label: 'All staff' }, { value: 'staff_department', label: 'A department\'s staff' },
  { value: 'staff_campus', label: 'A campus\'s staff' }, { value: 'guardians_campus', label: 'A campus\'s families' },
  { value: 'guardians_class', label: 'A class\'s families' }, { value: 'guardians_student', label: 'One student\'s family' }];
// Only the audiences this district can reach now: a class needs class lists
const canUse = o => KINDS.filter(k => k.value !== 'guardians_class' || o.classes !== false);
const NO_FAMILIES = 'No family is on file yet. A principal or campus office loads Students, then Parents and guardians, on <a href="#/communications/import">Import</a>. It is the one list everyone uses, so it is never loaded twice.';
const LANG = { en: 'English', es: 'Spanish' }, lang = l => LANG[l] || l;
const HOW = { inapp: 'In the app', push: 'Phone or browser', email: 'Email', sms: 'Text' };
const TONE = { Sent: 'ok', Waiting: 'warn', 'Not sent': 'bad', 'Not known': '' };
const words = (title, body) => `<div class="saying"><b>${esc(title)}</b><p>${esc(body).replace(/\n/g, '<br>')}</p></div>`;
const refused = r => ({ messages: [], reason: r?.reason });

// Who it goes to, from the server's list. A value is "kind|which one".
const split = v => { const i = String(v || '').indexOf('|'); return i < 0 ? { kind: v, ref: null } : { kind: v.slice(0, i), ref: v.slice(i + 1) || null }; };
const choices = async (saved = true) => { const r = await unlessRefused(rpc('comm_choices', { p_q: null, p_saved: saved }), null); if (r?.allowed === false) toast(r.reason, 'bad'); return r?.options || []; };
const toField = (options, value, label = 'Who it goes to') => ({ name: 'to', label, type: 'select', required: true, blank: 'Pick from the list', options, value, full: true });
const texts = [{ name: 'title', label: 'Title', required: true, full: true }, { name: 'body', label: 'What it says', type: 'textarea', rows: 6, required: true, full: true }];
const WAYS = 'Messages go by email, in the app, and to a phone or browser where the person turned notices on. Texts are off: the law on school texts has not been checked yet.';

async function saveDraft(f, to) {
  const { kind, ref } = split(to);
  const r = await act('draft_message', { p_title: f.title, p_body: f.body, p_audience: kind, p_ref: ref }, 'Draft saved. Send it from Messages.');
  if (r?.allowed) location.hash = '#/communications/messages';
}
async function compose() {
  const [options, o] = await Promise.all([choices(), unlessRefused(rpc('comm_overview'), {})]);
  formDialog('New message', [...texts, toField(options)], 'Save the draft', f => saveDraft(f, f.to), (o?.families === false ? NO_FAMILIES + ' ' : '') + WAYS);
}
// One student's family: by name for someone who may see the campus's students, by student number for anyone else
async function composeFamily() {
  const c = await unlessRefused(rpc('comm_choices', { p_q: '' }), {});
  formDialog('One student\'s family', [{ name: 'q', label: c?.by_name ? 'Student\'s name or number' : 'Student number', required: true, full: true }], 'Find', async f => {
    const r = await rpc('comm_choices', { p_q: f.q }).catch(err => ({ allowed: false, reason: loadWords(err) }));
    if (r?.allowed === false) return toast(r.reason, 'bad');
    if (!r?.students?.length) return toast('No enrolled student you may write about fits that.', 'bad');
    formDialog('New message', [toField(r.students, r.students.length === 1 ? r.students[0].value : ''), ...texts], 'Save the draft', g => saveDraft(g, g.to), WAYS);
  }, c?.by_name ? '' : 'Your role does not show students\' names here, so type the exact student number.');
}
const NEW = '<button class="primary" id="new">New message</button><button class="ghost" id="family">One student\'s family</button>';
const bindNew = () => { bind('#new', 'click', () => compose()); bind('#family', 'click', () => composeFamily()); };

// A window with something to read and one thing to do
function readThen(title, body, label, run) {
  openDialog(title, `${body}<div class="formactions"><button type="button" class="ghost" id="dlgcancel">Decide later</button><button type="button" class="primary" id="dlggo">${esc(label)}</button></div>`, d => {
    d.querySelector('#dlgcancel').addEventListener('click', closeDialog);
    d.querySelector('#dlggo').addEventListener('click', run);
  });
}

const pages = {
  async 'Overview'() {
    const o = await unlessRefused(rpc('comm_overview'), {});
    main().innerHTML = head('Communications', 'Messages to staff and families, with their approvals and what was delivered. Families are reached through Student Records, with parent rights applied. Communications never opens a student record.', NEW) +
      kpis([{ label: 'Waiting for approval', value: go('messages?s=Awaiting approval', +o.awaiting || 0), tone: +o.awaiting ? 'warn' : '' },
            { label: 'Scheduled', value: go('messages?s=Scheduled', +o.scheduled || 0) },
            { label: 'Sent in 30 days', value: go('messages?s=Sent', +o.sent_30 || 0) },
            { label: 'Not sent, 30 days', value: go('messages?s=Not sent', +o.failed_30 || 0), tone: +o.failed_30 ? 'bad' : 'ok' },
            { label: 'Alerts ready to send', value: go('alerts', +o.alerts_ready || 0) }]) +
      (o.families === false ? `<div class="notice">${NO_FAMILIES}</div>` : '') +
      card('How sending works', `<ul class="plain">
        <li>A message to more than <b>${esc(o.approval_over ?? 25)}</b> people waits for a second person in Communications. The drafter never approves it.</li>
        <li>Each person's own choices and quiet hours are honoured. An emergency alert always reaches the app, waits for no quiet hours and is never held back by the day's email limit.</li>
        <li>A family member gets the version in their language only once a second person has approved it; until then, the original.</li>
        <li>Replies go to the address set in <a href="#/communications/settings">Settings</a>. Leave it blank and the email says replies are not read.</li>
        <li>${pill('Pause and confirm', 'warn')} ${esc(o.texts || 'Texts are off until the texting rules are supplied.')}</li></ul>`);
    bindNew();
  },

  async 'Compose'() {
    const o = await unlessRefused(rpc('comm_overview'), {});
    main().innerHTML = head('Compose', 'Write the message, pick who it goes to, then send it from Messages.', NEW) +
      (o.families === false ? `<div class="notice">${NO_FAMILIES}</div>` : '') +
      card('Who you can write to', table(canUse(o), [{ h: 'Who', k: 'label' },
        { h: 'Where the people come from', v: k => k.value.startsWith('staff') ? 'Core (staff)' : k.value === 'guardians_class' ? 'Teaching and Learning, then Student Records' : 'Student Records' }]));
    bindNew();
  },

  async 'Messages'() {
    const want = decodeURIComponent((location.hash.split('?s=')[1] || '')).replace(/^Failed$/, 'Not sent');
    const b = await unlessRefused(rpc('comm_messages_board', { p_show: want || null }), refused());
    const msgs = b?.messages || [], find = id => msgs.find(m => m.id === id);
    const reached = m => { const r = m.reached; if (!r) return m.recipients ?? '';
      return `<button class="sm ghost" data-report="${esc(m.id)}">${esc(r.sent)} of ${esc(r.all)} sent</button>${r.waiting ? ' ' + pill(`${r.waiting} waiting`, 'warn') : ''}${r.not_sent ? ' ' + pill(`${r.not_sent} not sent`, 'bad') : ''}`; };
    main().innerHTML = head('Messages', want ? `Showing: ${esc(want)}. <a href="#/communications/messages">Show all</a>` : 'Every message and what happened to it.', NEW) +
      card('', table(msgs, [
        { h: 'Message', html: m => `<b>${esc(m.title)}</b>${m.kind === 'alert' ? ' ' + pill(m.practice ? 'Practice alert' : 'Alert', 'warn') : ''}<div class="small muted">${esc(m.to)}</div>${m.held && m.status === 'Draft' ? `<div class="small">${pill('Not sent', 'bad')} ${esc(m.held)}</div>` : ''}` },
        { h: 'Status', html: m => status(m.status) }, { h: 'People', html: reached },
        { h: 'Languages', html: m => m.versions.map(v => pill(lang(v.language) + (v.approved ? '' : ' (not approved)'), v.approved ? '' : 'warn')).join(' ') },
        { h: 'Drafted by', k: 'drafted_by' }, { h: 'When', v: m => m.sent_at ? 'Sent ' + when(m.sent_at) : m.send_at ? `${m.status === 'Scheduled' ? 'Goes' : 'To go'} ${when(m.send_at)}` : '' },
        { h: '', html: m => [
          m.status === 'Draft' && m.mine ? `<button class="sm primary" data-send="${esc(m.id)}">Send</button>` : '',
          m.status === 'Awaiting approval' ? `<button class="sm primary" data-approve="${esc(m.id)}">Read and approve</button>` : '',
          m.status === 'Draft' ? `<button class="sm" data-lang="${esc(m.id)}">Add a language</button>` : '',
          ['Draft', 'Awaiting approval', 'Scheduled'].includes(m.status) ? m.versions.filter(v => !v.approved && !v.mine).map(v => `<button class="sm" data-version="${esc(m.id)}|${esc(v.language)}">Approve the ${esc(lang(v.language))}</button>`).join(' ') : '',
          ['Draft', 'Awaiting approval', 'Scheduled'].includes(m.status) ? `<button class="sm ghost" data-cancel="${esc(m.id)}">Cancel it</button>` : ''].filter(Boolean).join(' ') }], { empty: b?.reason || 'No messages yet.' }));
    bindNew();
    bind('[data-report]', 'click', async (e, a) => {
      const r = await rpc('comm_message_report', { p_message: a.dataset.report }).catch(err => ({ allowed: false, reason: loadWords(err) }));
      if (r?.allowed === false) return toast(r.reason, 'bad');
      const p = r.people || { all: 0, sent: 0, waiting: 0, not_sent: 0 };
      openDialog(`${r.title}: who got it`, kpis([{ label: 'People', value: esc(p.all) }, { label: 'Sent', value: esc(p.sent) }, { label: 'Waiting', value: esc(p.waiting), tone: p.waiting ? 'warn' : '' }, { label: 'Not sent', value: esc(p.not_sent), tone: p.not_sent ? 'bad' : '' }]) +
        `<p class="small muted">Sent means it left for the person's mail service, phone or browser. It does not say they read it. ${p.not_sent ? 'For an address that does not work, ask the office that keeps the person to correct it, then send again.' : ''}</p>` +
        table(r.ways || [], [{ h: 'How', v: x => HOW[x.channel] || x.channel }, { h: 'Sent', num: true, k: 'sent' }, { h: 'Waiting', num: true, k: 'waiting' }, { h: 'Not sent', num: true, k: 'not_sent' }], { search: false }) +
        table(r.rows || [], [{ h: 'Who', k: 'who' }, { h: 'How', v: x => HOW[x.channel] || x.channel }, { h: 'Language', v: x => lang(x.language) }, { h: 'What happened', html: x => pill(x.state, TONE[x.state]) }, { h: 'Why', k: 'why' }], { search: false })); });
    bind('[data-send]', 'click', (e, x) => { const m = find(x.dataset.send), waits = m.versions.some(v => !v.approved);
      formDialog(`Send: ${m.title}`, [{ name: 'at', label: 'Send later (blank sends it now)', type: 'datetime-local' }], 'Send',
        f => act('submit_message', { p_message: m.id, p_send_at: f.at ? districtIso(f.at) : null },
          r => r.status === 'Awaiting approval' ? `Waiting for approval: ${r.recipients} people` : r.status === 'Scheduled' ? `Scheduled for ${when(districtIso(f.at))}` : `Sent to ${r.recipients}`),
        `To: <b>${esc(m.to)}</b>. ${waits ? 'A language is not approved yet, so those families would get the original.' : ''}`); });
    bind('[data-approve]', 'click', (e, x) => { const m = find(x.dataset.approve);
      readThen('Read it, then approve', `<dl class="facts"><div><dt>To</dt><dd>${esc(m.to)}</dd></div><div><dt>People</dt><dd>${esc(m.recipients ?? '')}</dd></div><div><dt>Drafted by</dt><dd>${esc(m.drafted_by || '')}</dd></div>
        <div><dt>Goes</dt><dd>${m.send_at && new Date(m.send_at) > new Date() ? esc(when(m.send_at)) : 'As soon as you approve'}</dd></div></dl>
        ${words(m.title, m.body)}${m.versions.filter(v => v.language !== m.language).map(v => `<h3 class="dh">${esc(lang(v.language))}${v.approved ? '' : ' ' + pill('Not approved: those families get the original', 'warn')}</h3>${words(v.title, v.body)}`).join('')}
        <p class="small muted">It goes to more people than the district's limit (Settings, Communications), so a second person checks that it is accurate and right for everyone it goes to. It can't be taken back.</p>`,
        'Approve and send', () => act('approve_message', { p_message: m.id }, r => r.status === 'Scheduled' ? `Approved. It goes ${when(m.send_at)}` : `Approved and sent to ${r.recipients}`)); });
    bind('[data-cancel]', 'click', (e, x) => { const m = find(x.dataset.cancel);
      readThen(`Cancel: ${m.title}`, `<p>Nothing is sent${m.status === 'Scheduled' ? `. It was to go ${esc(when(m.send_at))} to ${esc(m.to)}` : ''}. The message is kept, marked cancelled.</p>`, 'Cancel the message', () => act('cancel_message', { p_message: m.id }, 'Cancelled')); });
    bind('[data-lang]', 'click', (e, x) => { const m = find(x.dataset.lang), es = m.versions.find(v => v.language === 'es');
      formDialog('Add a language', [{ name: 'lang', label: 'Language', type: 'select', options: [{ value: 'es', label: 'Spanish' }], value: 'es' }, { name: 'title', label: 'Title', required: true, full: true, value: es?.title },
        { name: 'body', label: 'What it says', type: 'textarea', rows: 6, required: true, full: true, value: es?.body }], 'Save',
        f => act('save_message_version', { p_message: m.id, p_language: f.lang, p_title: f.title, p_body: f.body }, 'Saved. A second person approves it before it is sent.'), `<b>${esc(m.title)}</b><br>${esc(m.body)}`); });
    bind('[data-version]', 'click', (e, x) => { const [id, l] = x.dataset.version.split('|'), m = find(id), v = m.versions.find(y => y.language === l), o = m.versions.find(y => y.language === m.language) || m;
      readThen('Does it say the same?', `<div class="grid2"><div><h3 class="dh">${esc(lang(m.language))}</h3>${words(o.title, o.body)}</div><div><h3 class="dh">${esc(lang(l))}</h3>${words(v.title, v.body)}</div></div>
        <p class="small muted">${v.machine ? 'A machine drafted it. ' : v.by ? `Written by ${esc(v.by)}. ` : ''}Approve it only if you read both and they say the same thing. Families whose language is ${esc(lang(l))} then get this text.</p>`,
        `Approve the ${lang(l)}`, () => act('approve_message_version', { p_message: id, p_language: l }, 'Approved')); });
  },

  async 'Alerts'() {
    const [ts, o, P] = await Promise.all([unlessRefused(sel('alert_templates', 'id,title,body,title_es,body_es,written_by,approved_by,approved_at', q => q.order('id')), []), unlessRefused(rpc('comm_overview'), {}), peopleNames()]);
    const find = id => ts.find(t => t.id === id);
    main().innerHTML = head('Emergency alerts', 'Alerts are written and approved ahead of time. In an emergency, the people named in Communications settings send one with no approval step and no quiet hours. Practice mode sends only to you.', '<button class="ghost" id="newalert">Write an alert</button>') +
      card('Alert templates', table(ts, [{ h: 'Alert', html: t => `<b>${esc(t.id)}</b> · ${esc(t.title)}<div class="small">${esc(t.body)}</div>` },
        { h: 'In Spanish', html: t => t.title_es ? `${esc(t.title_es)}<div class="small">${esc(t.body_es)}</div>` : '<span class="small muted">Not written: those families get the English</span>' },
        { h: 'Approved', html: t => t.approved_at ? `${esc(P[t.approved_by] || '')} · ${day(t.approved_at)}` : pill('Not yet', 'warn') },
        { h: '', html: t => (t.approved_at ? (o.can_alert ? `<button class="sm" data-practice="${esc(t.id)}">Practice</button> <button class="sm primary" data-alert="${esc(t.id)}">Send</button>` : '<span class="small muted">Only named senders</span>')
            : `<button class="sm" data-approvet="${esc(t.id)}">Read and approve</button>`) + ` <button class="sm ghost" data-change="${esc(t.id)}">Change</button>` }], { empty: 'No alert written yet.' }));
    const write = t => formDialog(t ? `Change ${t.id}` : 'Write an alert', [...(t ? [] : [{ name: 'id', label: 'Short name', required: true, help: 'What you call it, such as SHELTER.', full: true }]),
      { name: 'title', label: 'Title', required: true, full: true, value: t?.title }, { name: 'body', label: 'What it says', type: 'textarea', rows: 4, required: true, full: true, value: t?.body },
      { name: 'title_es', label: 'Title in Spanish', full: true, value: t?.title_es }, { name: 'body_es', label: 'What it says in Spanish', type: 'textarea', rows: 4, full: true, value: t?.body_es }], 'Save',
      f => act('save_alert_template', { p_id: t ? t.id : f.id, p_title: f.title, p_body: f.body, p_title_es: f.title_es || null, p_body_es: f.body_es || null, p_new: !t }, 'Saved. A second person approves it.'),
      t?.approved_at ? 'A changed alert needs approval again. Until a second person approves it, nobody can send it.' : 'Say what is happening and what to do. A second person approves it, in both languages, before anyone can send it.');
    bind('#newalert', 'click', () => write()); bind('[data-change]', 'click', (e, b) => write(find(b.dataset.change)));
    bind('[data-practice]', 'click', (e, b) => act('send_alert', { p_template: b.dataset.practice, p_audience: 'staff_all', p_practice: true }, r => `Practice sent to ${r.recipients}`));
    bind('[data-approvet]', 'click', (e, b) => { const t = find(b.dataset.approvet);
      readThen(`Approve ${t.id}`, `${words(t.title, t.body)}${t.title_es ? `<h3 class="dh">Spanish</h3>${words(t.title_es, t.body_es)}` : '<p class="small muted">There is no Spanish version, so every family would get the English.</p>'}
        <p class="small muted">Written by ${esc(P[t.written_by] || 'someone else')}. Once approved, the people the district names can send it with no further approval.</p>`, 'Approve', () => act('approve_alert_template', { p_id: t.id }, 'Approved')); });
    bind('[data-alert]', 'click', async (e, b) => { const t = find(b.dataset.alert), options = await choices();
      formDialog(`Send ${t.id}`, [toField(options, 'staff_all|')], 'Send the alert now',
        f => { const { kind, ref } = split(f.to); return act('send_alert', { p_template: t.id, p_audience: kind, p_ref: ref }, r => `Alert sent to ${r.recipients}`); }, `<b>${esc(t.title)}</b><br>${esc(t.body)}`); });
  },

  async 'Audiences'() {
    const [a, options] = await Promise.all([unlessRefused(sel('comm_audiences', 'id,name,kind,ref', q => q.order('name')), []), choices(false)]);
    const value = x => `${x.kind}|${x.ref || ''}`;
    const who = x => options.find(y => y.value === value(x))?.label || KINDS.find(k => k.value === x.kind)?.label || x.kind;
    main().innerHTML = head('Audiences', 'Saved audiences. The people in each are worked out when a message is sent, from the office that keeps them.', '<button class="ghost" id="newaud">Save an audience</button>') +
      card('', table(a, [{ h: 'Name', k: 'name' }, { h: 'Who', v: who },
        { h: 'People now', html: x => `<button class="sm" data-count="${esc(x.id)}">Count</button>` },
        { h: '', html: x => `<button class="sm ghost" data-edit="${esc(x.id)}">Change</button> <button class="sm ghost" data-remove="${esc(x.id)}">Remove</button>` }], { empty: 'None saved yet.' }));
    const find = id => a.find(y => y.id === id);
    const save = x => formDialog(x ? `Change ${x.name}` : 'Save an audience', [{ name: 'name', label: 'Name', required: true, full: true, value: x?.name }, toField(options, x ? value(x) : '', 'Who is in it')], 'Save',
      f => { const { kind, ref } = split(f.to); return act('save_comm_audience', { p_name: f.name, p_kind: kind, p_ref: ref, p_id: x?.id || null }, 'Saved'); });
    bind('#newaud', 'click', () => save()); bind('[data-edit]', 'click', (e, b) => save(find(b.dataset.edit)));
    bind('[data-remove]', 'click', (e, b) => { const x = find(b.dataset.remove);
      readThen(`Remove ${x.name}`, '<p>Only the shortcut goes. Messages already sent keep who they went to.</p>', 'Remove it', () => act('remove_comm_audience', { p_id: x.id }, 'Removed')); });
    bind('[data-count]', 'click', async (e, b) => { const x = find(b.dataset.count);
      const r = await rpc('preview_audience', { p_kind: x.kind, p_ref: x.ref }).catch(err => ({ allowed: false, reason: loadWords(err) }));
      if (r?.allowed === false) return toast(r.reason, 'bad');
      b.outerHTML = `<b>${esc(r?.count ?? 0)}</b>`; });
  },
};
export default pages;
