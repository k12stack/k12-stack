// Communications Stack (Wave 1, CM-02 to CM-06). Messages to an audience, approvals, delivery reports, family
// languages and emergency alerts. Audiences come from the stacks that own the people; the server decides who may send.
import { main, esc, day, sel, rpc, act, head, card, kpis, table, status, pill, bind, decide, formDialog, peopleNames, toast } from '../ui.js';
import { audienceOptions } from '../comms-audiences.js';

const soft = async (p, d) => { try { const v = await p; return v ?? d; } catch { return d; } };
const go = (v, n) => `<a href="#/communications/${v}">${n}</a>`;
const KINDS = [
  { value: 'staff_all', label: 'All staff' }, { value: 'staff_department', label: 'A department\'s staff' },
  { value: 'staff_campus', label: 'A campus\'s staff' }, { value: 'guardians_campus', label: 'A campus\'s families' },
  { value: 'guardians_class', label: 'A class\'s families' }, { value: 'guardians_student', label: 'One student\'s family' },
  { value: 'guardians_riders', label: 'Bus riders\' families' }];
// Only the audiences this district can reach now: a class needs class lists
const canUse = o => KINDS.filter(k => k.value !== 'guardians_class' || o.classes !== false);
const NO_FAMILIES = 'No family is on file yet. A principal or campus office loads Students, then Parents and guardians, on <a href="#/communications/import">Import</a>. It is the one list every stack uses, so it is never loaded twice.';
const kindLabel = k => KINDS.find(x => x.value === k)?.label || k;
const TEXTS = { kind: 'Law not yet supplied', cite: 'C-01: the federal telephone consumer protection law, the FCC ruling on school texts, and the district\'s directory information policy', verified: null,
  text: 'Texts are off until these are supplied. UNVERIFIED — LEGAL REVIEW REQUIRED.' };

async function compose(prefill = {}) {
  const [all, c, o] = await Promise.all([soft(sel('comm_audiences', 'id,name,kind,ref', q => q.order('name')), []), soft(rpc('comm_audience_choices'), {}), soft(rpc('comm_overview'), {})]);
  const to = audienceOptions(c), typed = Object.values(c.typed || {});
  const auds = c.everyone ? all : all.filter(a => to.some(o => o.value === `${a.kind}|${a.ref ?? ''}`));
  formDialog('New message', [
    { name: 'title', label: 'Title', value: prefill.title || '', required: true, full: true },
    { name: 'body', label: 'What it says', type: 'textarea', value: prefill.body || '', required: true, full: true },
    ...(auds.length ? [{ name: 'saved', label: 'A saved audience', type: 'select', blank: 'Choose below instead', options: auds.map(a => ({ value: a.id, label: a.name })) }] : []),
    { name: 'to', label: auds.length ? 'Or: who it goes to' : 'Who it goes to', type: 'select', options: to, value: to.find(o => o.value.startsWith('staff_department|'))?.value },
    ...(typed.length ? [{ name: 'which', label: 'Which class or student (its id)', help: typed.join(' ') }] : []),
  ], 'Save the draft', async f => {
    const a = auds.find(x => x.id === f.saved), [kind, ref] = (f.to || '').split('|');
    if (!a && !kind) return toast('There is no one you may message from here. Ask the Communications department.');
    const r = await act('draft_message', { p_title: f.title, p_body: f.body, p_audience: a ? a.kind : kind, p_ref: a ? a.ref : (ref || f.which || null) }, 'Draft saved');
    if (r?.allowed) location.hash = '#/communications/messages';
  }, (o.families === false ? NO_FAMILIES + ' ' : '') + 'Messages go by email and in the app. Texts: Pause and confirm (the texting rules, C-01, are not supplied).' +
     (c.everyone ? '' : ' You can message families and staff of your own campus or department; the Communications department sends to others.'));
}

const pages = {
  async 'Overview'() {
    const o = await soft(rpc('comm_overview'), {});
    main().innerHTML = head('Communications', 'Messages to staff and families, with their approvals and what was delivered. Families are reached through Student Records, with parent rights applied; this stack never reads a student record.',
      '<button class="primary" id="new">New message</button>') +
      kpis([{ label: 'Waiting for approval', value: go('messages?s=Awaiting approval', +o.awaiting || 0), tone: +o.awaiting ? 'warn' : '' },
            { label: 'Scheduled', value: go('messages?s=Scheduled', +o.scheduled || 0) },
            { label: 'Sent in 30 days', value: go('messages?s=Sent', +o.sent_30 || 0) },
            { label: 'Failed deliveries, 30 days', value: go('messages?s=Failed', +o.failed_30 || 0), tone: +o.failed_30 ? 'bad' : 'ok' },
            { label: 'Alerts ready to send', value: go('alerts', +o.alerts_ready || 0) }]) +
      (o.families === false ? `<div class="notice">${NO_FAMILIES}</div>` : '') +
      card('How sending works', `<ul class="plain">
        <li>A message to more than <b>${esc(o.approval_over ?? 25)}</b> people waits for a second person in Communications. The drafter never approves it.</li>
        <li>Each person's own choices are honoured; an emergency alert always reaches the app.</li>
        <li>A family member gets the version in their language only once a person has approved it; until then, the original.</li>
        <li>${pill('Pause and confirm', 'warn')} ${esc(o.texts || 'Texts are off until the texting rules are supplied.')}</li></ul>`);
    bind('#new', 'click', () => compose());
  },

  async 'Compose'() {
    const o = await soft(rpc('comm_overview'), {});
    main().innerHTML = head('Compose', 'Write the message, pick who it goes to, then send it from Messages.', '<button class="primary" id="new">New message</button>') +
      (o.families === false ? `<div class="notice">${NO_FAMILIES}</div>` : '') +
      card('Audiences', table(canUse(o), [{ h: 'Who', k: 'label' }, { h: 'Kind', html: k => `<code>${esc(k.value)}</code>` },
        { h: 'Where the people come from', v: k => k.value.startsWith('staff') ? 'Core (staff)' : k.value === 'guardians_class' ? 'Teaching and Learning, then Student Records'
          : k.value === 'guardians_riders' ? 'Transportation, then Student Records' : 'Student Records' }]));
    bind('#new', 'click', () => compose());
  },

  async 'Messages'() {
    const want = decodeURIComponent((location.hash.split('?s=')[1] || ''));
    const [msgs, dels, vers, P] = await Promise.all([
      soft(sel('comm_messages', 'id,kind,title,body,audience,ref,status,practice,recipients,drafted_by,approved_by,sent_at,send_at,drafted_at', q => q.order('drafted_at', { ascending: false })), []),
      soft(sel('comm_deliveries', 'message,recipient,kind,channel,language,status,reason'), []),
      soft(sel('comm_message_versions', 'message,language,title,body,machine,drafted_by,approved_at'), []), soft(peopleNames(), {})]);
    const failedOf = id => dels.filter(d => d.message === id && d.status === 'Failed');
    const rows = want === 'Failed' ? msgs.filter(m => failedOf(m.id).length) : want ? msgs.filter(m => m.status === want) : msgs;
    main().innerHTML = head('Messages', want ? `Showing: ${esc(want)}. <a href="#/communications/messages">Show all</a>` : 'Every message and what happened to it.', '<button class="primary" id="new">New message</button>') +
      card('', table(rows, [
        { h: 'Message', html: m => `<b>${esc(m.title)}</b>${m.kind === 'alert' ? ' ' + pill(m.practice ? 'Practice alert' : 'Alert', 'warn') : ''}<div class="small muted">${esc(kindLabel(m.audience))}${m.ref ? ' · ' + esc(m.ref) : ''}</div>` },
        { h: 'Status', html: m => status(m.status) }, { h: 'People', num: true, html: m => m.recipients != null ? `<a href="#/communications/messages?d=${esc(m.id)}" data-report="${esc(m.id)}">${m.recipients}</a>` : '' },
        { h: 'Languages', html: m => vers.filter(v => v.message === m.id).map(v => pill(v.language + (v.approved_at ? '' : ' (not approved)'), v.approved_at ? '' : 'warn')).join(' ') },
        { h: 'Drafted by', v: m => P[m.drafted_by] || '' }, { h: 'Sent', v: m => m.sent_at ? day(m.sent_at) : m.send_at ? 'Scheduled ' + day(m.send_at) : '' },
        { h: '', html: m => m.status === 'Draft' ? `<button class="sm primary" data-send="${esc(m.id)}">Send</button> <button class="sm" data-lang="${esc(m.id)}">Add a language</button>`
            : m.status === 'Awaiting approval' ? `<button class="sm primary" data-approve="${esc(m.id)}">Approve</button>` : '' }], { empty: 'No messages yet.' }));
    bind('#new', 'click', () => compose());
    bind('[data-report]', 'click', (e, a) => { const m = msgs.find(x => x.id === a.dataset.report), d = dels.filter(x => x.message === m.id);
      decide(`${m.title}: who got it`, { facts: [['Sent to', String(m.recipients ?? 0)], ['Delivered', String(d.filter(x => x.status !== 'Failed').length)], ['Failed', String(failedOf(m.id).length)]],
        rec: failedOf(m.id).length ? { verdict: 'Some did not arrive', tone: 'warn', summary: 'Each failure has its reason. Fix the address where the person is kept, then send again.' } : { verdict: 'Delivered', tone: 'ok', summary: 'Everyone in the audience was reached.' },
        basis: [], options: [] });
      document.querySelector('#dlg dl.facts')?.insertAdjacentHTML('afterend', table(d, [{ h: 'Recipient', v: x => P[x.recipient] || (x.kind === 'guardian' ? 'A family member' : '') },
        { h: 'Channel', k: 'channel' }, { h: 'Language', k: 'language' }, { h: 'Status', html: x => status(x.status) }, { h: 'Why', k: 'reason' }], { search: false })); });
    bind('[data-send]', 'click', (e, b) => formDialog('Send', [{ name: 'at', label: 'Send later (optional)', type: 'datetime-local' }], 'Send',
      f => act('submit_message', { p_message: b.dataset.send, p_send_at: f.at ? new Date(f.at).toISOString() : null },
        r => r.status === 'Awaiting approval' ? `Waiting for approval: ${r.recipients} people` : r.status === 'Scheduled' ? 'Scheduled' : `Sent to ${r.recipients}`)));
    bind('[data-approve]', 'click', (e, b) => { const m = msgs.find(x => x.id === b.dataset.approve);
      decide(`Approve: ${m.title}`, { facts: [['To', esc(kindLabel(m.audience)) + (m.ref ? ' · ' + esc(m.ref) : '')], ['People', String(m.recipients ?? '')], ['Drafted by', esc(P[m.drafted_by] || '')]],
        rec: { verdict: 'Read it, then approve', tone: 'ok', summary: 'It is over the approval size, so a second person checks it. Approving sends it now, or at its scheduled time.' },
        basis: [{ kind: 'District setting', cite: 'Communications › Messages to more than this many people need approval', verified: 'district', text: 'A district choice. No law sets it.' }, TEXTS],
        options: [{ label: 'Approve and send', primary: true, what: 'Sends it to everyone in the audience.', when: 'it is accurate and right for every recipient.', run: () => act('approve_message', { p_message: m.id }, 'Approved') },
                  { label: 'Cancel it', what: 'Nothing is sent.', when: 'it should not go.', run: () => act('cancel_message', { p_message: m.id }, 'Cancelled') }] }); });
    bind('[data-lang]', 'click', (e, b) => formDialog('Add a language', [
      { name: 'lang', label: 'Language', type: 'select', options: ['es'], value: 'es' }, { name: 'title', label: 'Title', required: true, full: true },
      { name: 'body', label: 'What it says', type: 'textarea', required: true, full: true }], 'Save',
      f => act('save_message_version', { p_message: b.dataset.lang, p_language: f.lang, p_title: f.title, p_body: f.body }, 'Saved. A second person approves it before it is sent.')));
  },

  async 'Alerts'() {
    const [ts, o, P] = await Promise.all([soft(sel('alert_templates', 'id,title,body,written_by,approved_by,approved_at', q => q.order('id')), []), soft(rpc('comm_overview'), {}), soft(peopleNames(), {})]);
    main().innerHTML = head('Emergency alerts', 'Alerts are written and approved ahead of time. In an emergency, the people named in Communications settings send one with no approval step and no quiet hours. Practice mode sends only to you.') +
      card('Alert templates', table(ts, [{ h: 'Alert', html: t => `<b>${esc(t.id)}</b> · ${esc(t.title)}<div class="small">${esc(t.body)}</div>` },
        { h: 'Approved', html: t => t.approved_at ? `${esc(P[t.approved_by] || '')} · ${day(t.approved_at)}` : pill('Not yet', 'warn') },
        { h: '', html: t => t.approved_at ? (o.can_alert ? `<button class="sm" data-practice="${esc(t.id)}">Practice</button> <button class="sm primary" data-alert="${esc(t.id)}">Send</button>` : '<span class="small muted">Only named senders</span>')
            : `<button class="sm" data-approvet="${esc(t.id)}">Approve</button>` }], { empty: 'No alert templates yet. Load them on Import.' }));
    bind('[data-practice]', 'click', (e, b) => act('send_alert', { p_template: b.dataset.practice, p_audience: 'staff_all', p_practice: true }, r => `Practice sent to ${r.recipients}`));
    bind('[data-approvet]', 'click', (e, b) => act('approve_alert_template', { p_id: b.dataset.approvet }, 'Approved'));
    bind('[data-alert]', 'click', (e, b) => formDialog(`Send ${b.dataset.alert}`, [{ name: 'kind', label: 'To', type: 'select', options: canUse(o), value: 'staff_all' },
      { name: 'ref', label: 'Which department, campus or class', help: 'Blank for all staff.' }], 'Send the alert now',
      f => act('send_alert', { p_template: b.dataset.alert, p_audience: f.kind, p_ref: f.ref || null }, r => `Alert sent to ${r.recipients}`)));
  },

  async 'Audiences'() {
    const a = await soft(sel('comm_audiences', 'id,name,kind,ref', q => q.order('name')), []);
    main().innerHTML = head('Audiences', 'Saved audiences. The people in each are worked out when a message is sent, from the stack that keeps them.') +
      card('', table(a, [{ h: 'Name', k: 'name' }, { h: 'Who', v: x => kindLabel(x.kind) }, { h: 'Which', v: x => x.ref || '' },
        { h: 'People now', html: x => `<button class="sm" data-count="${esc(x.id)}">Count</button>` }], { empty: 'None saved yet. Load them on Import.' }));
    bind('[data-count]', 'click', async (e, b) => { const x = a.find(y => y.id === b.dataset.count);
      const r = await rpc('preview_audience', { p_kind: x.kind, p_ref: x.ref }).catch(err => ({ allowed: false, reason: err.message }));
      if (r?.allowed === false) return toast(r.reason, 'bad');
      b.outerHTML = `<b>${esc(r?.count ?? 0)}</b>`; });
  },
};
export default pages;
