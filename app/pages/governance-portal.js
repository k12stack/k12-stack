// Board and Governance Stack, phase 5 (0171): board packets, trustee questions, the training tracker and the public page.
// A person builds and publishes every packet. A packet holds the published agenda and the papers for the open items only: a
// closed-session item is left out, and so are its papers. A paper opens from the packet, here and in the trustee portal
// (0362). Staff see how many times each was opened, never who opened it. A trustee's
// question becomes a task for Board Services, and the answer goes to every trustee. Nothing here predicts how anyone will vote.
import '../gov-style.js';
import { main, esc, day, when, money, num, rpc, act, head, card, kpis, table, pill, bind, openDialog, formDialog, toast, noAccess, belongsTo } from '../ui.js';

const soft = async (p, d) => { try { const v = await p; return v ?? d; } catch { return d; } };
const SAMPLE = pill('Sample data', 'warn');
const qp = () => new URLSearchParams(location.hash.split('?')[1] || '');
const here = (view, params) => { const s = new URLSearchParams(params).toString(); return `#/governance/${view}${s ? '?' + s : ''}`; };
const plural = (n, one, many) => `${num(n)} ${n === 1 ? one : many}`;
const told = r => r?.told ? ` ${plural(r.told, 'trustee was', 'trustees were')} told.` : '';
const noRole = title => { noAccess(title, belongsTo('Board Services')); };
const short = h => (h || '').slice(0, 12);
const STATE = { Draft: '', Published: 'ok', Superseded: '', Withdrawn: 'bad' };

// ------------------------------------------------------------------ one packet
async function packetPage(id) {
  const o = await soft(rpc('governance_packet', { p_packet: id }), null);
  if (!o || o.allowed === false) { noAccess('Packet', belongsTo('Board Services'), `<p><a href="${here('packets')}">All packets</a></p>`); return; }
  const items = o.items || [];
  const ck = await soft(rpc('governance_packet_checks', { p_packet: id }), null);
  main().innerHTML = head(`Packet ${o.version}, ${day(o.meeting.date)} ${o.meeting.kind} meeting`,
    `${pill(o.status, STATE[o.status] || '')} Built from agenda version ${esc(o.agenda_version)} on ${esc(day(o.built_at))}. <a href="${here('packets')}">All packets</a>`) +
    (o.agenda_changed ? `<div class="govnote">The agenda has been reopened or published again since this packet was built. Trustees are told it is out of date. Withdraw it, or build and publish a new one.</div>` : '') +
    (o.closed_left_out ? `<div class="govnote">${plural(o.closed_left_out, 'closed-session item is', 'closed-session items are')} left out. Its title and papers are not in this packet.</div>` : '') +
    card('What is in it', table(items, [
      { h: '#', v: i => i.position }, { h: 'Section', v: i => i.section },
      { h: 'Item', html: i => `<b>${esc(i.title)}</b>${i.summary ? `<div class="small muted">${esc(i.summary)}</div>` : ''}` },
      { h: 'Action', v: i => i.action_type }, { h: 'Staff recommendation', v: i => i.recommendation || '' },
      { h: 'Amount', v: i => i.amount != null ? money(i.amount) : '', html: i => i.amount != null ? esc(money(i.amount)) : '' },
      { h: 'Papers', html: i => (i.documents || []).length ? (i.documents || []).map(d => `${esc(d.title)} <span class="small muted">${esc(short(d.sha256))}</span> ${d.file ? `<button type="button" class="ghost sm" data-paper="${esc(d.id)}" aria-label="Open ${esc(d.title)}">Open</button> <span class="small muted">Opened ${plural(d.opens || 0, 'time', 'times')} by trustees</span>` : '<span class="small muted">No file is stored, so trustees see the title only</span>'}`).join('<br>') : '<span class="muted">None</span>' }],
      { empty: 'This packet has no items.', search: false })) +
    (ck && ck.allowed !== false ? card(`Checks: ${ck.passed} of ${ck.checks} pass`, table(ck.list || [], [
        { h: 'Check', html: c => `<b>${esc(c.name)}</b><div class="small muted">${esc(c.why)}</div>` },
        { h: '', html: c => c.ok ? pill('Pass', 'ok') : pill('Look again', 'warn') }, { h: 'Where', html: c => (c.failing || []).map(esc).join('<br>') }], { search: false }) +
      `<p class="small muted">${esc(ck.note)}</p>`) : '') +
    card('Fingerprint', `<p class="small">A packet is sealed when it is built. Its fingerprint, a code only this exact packet gives, is <code>${esc(o.fingerprint || '')}</code>.${o.note ? ` Note: ${esc(o.note)}` : ''}</p>`);
  bind('[data-paper]', 'click', async (e, b) => { b.disabled = true;
    try { const { openPaper } = await import('../gov-screens.js'); await openPaper(await rpc('board_paper', { p_packet: id, p_document: b.dataset.paper })); } catch (x) { toast(x.message, 'bad'); }
    b.disabled = false; });
}

const pages = {
  // ---------------------------------------------------------------- packets
  async 'Packets'() {
    const p = qp();
    if (p.get('p')) return packetPage(p.get('p'));
    const o = await soft(rpc('governance_packets'), null);
    if (!o) return noRole('Packets');
    const ms = o.meetings || [], all = ms.flatMap(m => m.packets || []);
    const out = ms.filter(m => !(m.packets || []).some(k => k.status === 'Published'));
    main().innerHTML = head('Board packets', 'The packet is what trustees read before a meeting: the published agenda and the papers for the open items. A person builds it and a person publishes it. Closed-session items are never in it.') +
      kpis([{ label: 'Meetings with an agenda', value: num(ms.length), sub: 'published, last 120 days and ahead' },
        { label: 'Published packets', value: num(all.filter(k => k.status === 'Published').length), sub: 'one per meeting at most' },
        { label: 'Meetings with no published packet', value: num(out.length), tone: out.length ? 'warn' : '', sub: 'trustees have nothing to open' },
        { label: 'Trustees', value: num(o.trustees), sub: 'on the Board now' }]) +
      (ms.length ? ms.map(m => card(`${day(m.date)} ${m.kind}`, `${m.sample ? SAMPLE + ' ' : ''}<p class="small muted">Agenda version ${esc(m.agenda_version ?? 'none')}${o.can_build ? ` · <button class="sm primary" data-build="${esc(m.id)}">Build a packet</button>` : ''}</p>` +
        table(m.packets || [], [
          { h: 'Packet', html: k => `<a href="${here('packets', { p: k.id })}">Version ${esc(k.version)}</a>` },
          { h: 'Status', html: k => pill(k.status, STATE[k.status] || '') + (k.agenda_changed ? ' ' + pill('Agenda changed since', 'warn') : '') + (k.withdrawn_reason ? `<div class="small muted">${esc(k.withdrawn_reason)}</div>` : '') },
          { h: 'Items', v: k => k.items }, { h: 'Closed items left out', v: k => k.closed_left_out },
          { h: 'Built', v: k => when(k.built_at) }, { h: 'Published', v: k => k.published_at ? when(k.published_at) : '' },
          { h: 'Opened by', html: k => k.status === 'Published' ? `${num(k.opened)} of ${plural(o.trustees, 'trustee', 'trustees')}` : '' },
          { h: '', html: k => !o.can_publish ? '' : (k.status === 'Draft' ? `<button class="sm primary" data-pub="${esc(k.id)}">Publish</button> ` : '') +
              (k.status === 'Draft' || k.status === 'Published' ? `<button class="sm" data-wd="${esc(k.id)}">Withdraw</button>` : '') }],
          { empty: 'No packet has been built for this meeting.', search: false }))).join('')
        : card('', '<div class="empty">No meeting has a published agenda yet. Publish an agenda first; a packet is built from it.</div>')) +
      `<p class="small muted">Opening a packet is counted, not named: staff see how many trustees have opened it, never which ones.</p>`;

    bind('[data-build]', 'click', (e, b) => formDialog('Build a packet', [
      { name: 'note', label: 'Note for the trustees (optional)', type: 'textarea', full: true, help: 'It shows at the top of the packet. Do not write anything from a closed session.' }], 'Build',
      v => act('build_board_packet', { p_meeting: b.dataset.build, p_note: v.note || null },
        r => `Built version ${r.version} with ${plural(r.items, 'item', 'items')}. ${r.closed_left_out ? plural(r.closed_left_out, 'closed item was', 'closed items were') + ' left out. ' : ''}It is a draft until a person publishes it.`),
      'The packet is built from the agenda a person published, and only from its open items.'));
    bind('[data-pub]', 'click', (e, b) => formDialog('Publish this packet', [], 'Publish',
      () => act('publish_board_packet', { p_packet: b.dataset.pub }, r => `Published. Trustees who are signed in can open it.${told(r)} An earlier version is marked superseded.`),
      'Publishing makes it visible to every trustee with a sign-in, and each one is told unless the district turned that off. A person does this, not the system.'));
    bind('[data-wd]', 'click', (e, b) => formDialog('Withdraw this packet', [
      { name: 'why', label: 'Why it is withdrawn', type: 'textarea', required: true, full: true, help: 'The reason is kept.' }], 'Withdraw',
      v => act('withdraw_board_packet', { p_packet: b.dataset.wd, p_reason: v.why }, r => `Withdrawn. Trustees can no longer open it.${told(r)}`)));
  },

  // ---------------------------------------------------------------- trustee questions
  async 'Trustee questions'() {
    const o = await soft(rpc('governance_trustee_questions'), null);
    if (!o) return noRole('Trustee questions');
    const qs = o.questions || [];
    main().innerHTML = head('Trustee questions', 'A trustee asks a question in the trustee portal. It becomes a task for Board Services. The answer goes to every trustee, so no trustee has information the others do not.') +
      kpis([{ label: 'Waiting for an answer', value: num(o.waiting), tone: o.waiting ? 'warn' : '', sub: 'oldest first on the command center' },
        { label: 'Answered', value: num(qs.filter(q => q.status === 'Answered').length), sub: 'last 400 days' }]) +
      card('Questions', table(qs, [
        { h: 'Asked by', html: q => `<b>${esc(q.asked_by)}</b> ${q.sample ? SAMPLE : ''}<div class="small muted">${esc(when(q.asked_at))}</div>` },
        { h: 'Question', html: q => `${esc(q.question)}${q.item ? `<div class="small muted">About: ${esc(q.item)}${q.meeting_date ? ', ' + esc(day(q.meeting_date)) + ' meeting' : ''}</div>` : (q.meeting_date ? `<div class="small muted">${esc(day(q.meeting_date))} meeting</div>` : '')}` },
        { h: 'Status', html: q => q.status === 'Asked' ? pill(`Waiting ${plural(q.days, 'day', 'days')}`, q.days > 7 ? 'warn' : '') : pill(q.status, 'ok') },
        { h: 'Answer', html: q => q.answer ? `${esc(q.answer)}<div class="small muted">${esc(q.answered_by || '')} · ${esc(when(q.answered_at))}</div>` : '' },
        { h: '', html: q => o.can_answer && q.status === 'Asked' ? `<button class="sm primary" data-ans="${esc(q.id)}">Answer</button>` : '' }],
        { empty: 'No trustee has asked a question yet.' }));
    bind('[data-ans]', 'click', (e, b) => { const q = qs.find(x => x.id === b.dataset.ans);
      formDialog('Answer the question', [{ name: 'answer', label: 'Your answer', type: 'textarea', required: true, full: true,
        help: 'Every trustee will see it. Do not write anything from a closed session.' }], 'Send the answer',
        v => act('answer_trustee_question', { p_question: q.id, p_answer: v.answer }, 'Answered. Every trustee can see it now.'),
        `${esc(q.asked_by)} asked: ${esc(q.question)}`); });
  },

  // ---------------------------------------------------------------- training
  async 'Training'() {
    const o = await soft(rpc('governance_training'), null);
    if (!o) return noRole('Trustee training');
    const ms = o.members || [], reqs = o.requirements || [];
    const late = ms.filter(m => (m.status || []).some(s => s.status === 'Overdue')).length;
    const mem = id => ms.find(m => m.id === id);
    const label = m => `${m.name}${m.office ? ', ' + m.office : ''}`;
    main().innerHTML = head('Trustee training', 'Each trustee\'s oath date, the training the law and the district require, and what each has completed. A person records every completion; nothing is marked done from a sign-in alone.') +
      (o.law ? card('The law this tracker counts', `<p><b>${esc(o.law.title)}</b> <span class="small muted">${esc(o.law.authority)}</span></p><p>${esc(o.law.requires)}</p>
        <p class="small muted">Read on ${esc(day(o.law.read_on))}. ${o.law.source ? `<a href="${esc(o.law.source)}" target="_blank" rel="noopener">Read the law</a>` : ''}</p>`)
        : `<div class="govnote">The open meetings course is not counted: its rule has not been verified. UNVERIFIED — LEGAL REVIEW REQUIRED.</div>`) +
      `<div class="govnote">${esc(o.not_built)}</div>` +
      kpis([{ label: 'Trustees', value: num(ms.length) }, { label: 'With a training item overdue', value: num(late), tone: late ? 'bad' : '' },
        { label: 'Without an oath date', value: num(ms.filter(m => !m.oath_on).length), tone: ms.some(m => !m.oath_on) ? 'warn' : '', sub: 'no due date can be counted' }]) +
      card('Trustees', table(ms, [
        { h: 'Trustee', html: m => `<b>${esc(m.name)}</b> ${m.sample ? SAMPLE : ''}<div class="small muted">${esc(m.office || '')}</div>` },
        { h: 'Oath of office', html: m => m.oath_on ? esc(day(m.oath_on)) : '<span class="muted">Not entered</span>' },
        { h: 'Portal', html: m => m.linked ? pill('Signed in once', 'ok') : (m.email_set ? pill('Email on file') : pill('No email', 'warn')) },
        { h: 'Training', html: m => (m.status || []).length ? (m.status || []).map(s => `<div>${esc(s.name)} ${pill(s.status, s.status === 'Complete' ? 'ok' : s.status === 'Overdue' ? 'bad' : s.status === 'Due soon' ? 'warn' : '')}${s.due_on && s.status !== 'Complete' ? ` <span class="small muted">due ${esc(day(s.due_on))}</span>` : ''}${s.note ? `<div class="small muted">${esc(s.note)}</div>` : ''}</div>`).join('') : '<span class="muted">Nothing to track</span>' },
        { h: '', html: m => (o.can_manage ? `<button class="sm" data-acc="${esc(m.id)}">Oath date and email</button> ` : '') + (o.can_record ? `<button class="sm primary" data-rec="${esc(m.id)}">Record training</button> ` : '') +
            ((m.records || []).length ? `<button class="sm" data-hist="${esc(m.id)}">Records (${num(m.records.length)})</button>` : '') }],
        { empty: 'No trustee is on the Board in the system yet. Import the board members or add them under Meetings.', search: false })) +
      card('District requirements', `<p class="small muted">Training the district asks of its trustees on top of the law, such as a board policy. The district sets the hours and the days after the oath.</p>` +
        table(reqs, [{ h: 'Requirement', v: r => r.name }, { h: 'Hours', v: r => r.hours }, { h: 'Due after the oath', v: r => r.due_days != null ? `${r.due_days} days` : 'No due date' },
          { h: 'Basis', v: r => r.basis || '' }, { h: 'Counted', html: r => r.active ? pill('Yes', 'ok') : pill('No') },
          { h: '', html: r => o.can_manage ? `<button class="sm" data-req="${esc(r.id)}">Change</button>` : '' }], { empty: 'The district has not added a requirement.', search: false }),
        o.can_manage ? '<button id="nreq">Add a requirement</button>' : '');

    bind('[data-acc]', 'click', (e, b) => { const m = mem(b.dataset.acc);
      formDialog('Oath date and sign-in email', [
        { name: 'email', label: 'Email the trustee signs in with', type: 'email', full: true, help: 'The trustee portal opens only for this email, once the trustee has verified it. Leave it blank to close the portal for this trustee.' },
        { name: 'oath', label: 'Date of the oath of office', type: 'date', value: m.oath_on || '', help: 'The 90 days for the open meetings course count from this date.' }], 'Save',
        v => act('set_trustee_access', { p_member: m.id, p_email: (v.email || '').trim() || null, p_oath_on: v.oath || null }, 'Saved.'), esc(label(m))); });
    bind('[data-rec]', 'click', (e, b) => { const m = mem(b.dataset.rec);
      formDialog('Record training', [
        { name: 'key', label: 'Which requirement', type: 'select', full: true, options: (m.status || []).map(s => ({ value: s.key, label: s.name })) },
        { name: 'done', label: 'Date completed', type: 'date', required: true }, { name: 'hours', label: 'Hours', type: 'number', required: true, step: '0.25', min: '0.25' },
        { name: 'provider', label: 'Who gave the training (optional)', full: true }, { name: 'note', label: 'Note (optional)', type: 'textarea', full: true }], 'Record',
        v => act('record_trustee_training', { p_member: m.id, p_key: v.key, p_fields: { completed_on: v.done, hours: +v.hours, provider: v.provider || null, note: v.note || null } }, 'Recorded.'), esc(label(m))); });
    bind('[data-hist]', 'click', (e, b) => { const m = mem(b.dataset.hist), name = k => ((m.status || []).find(s => s.key === k) || {}).name || k;
      openDialog(`Training records, ${m.name}`, table(m.records, [{ h: 'Requirement', v: r => name(r.key) }, { h: 'Completed', v: r => day(r.completed_on) }, { h: 'Hours', v: r => r.hours },
        { h: 'Provider', v: r => r.provider || '' }, { h: '', html: r => r.struck ? `${pill('Struck', 'bad')} <span class="small muted">${esc(r.struck_reason || '')}</span>` : (o.can_record ? `<button class="sm" data-strike="${esc(r.id)}">Strike</button>` : '') }],
        { search: false }) + '<p class="small muted">A wrong record is struck with a reason, not deleted. The strike is kept.</p>',
        d => bind('[data-strike]', 'click', (e2, b2) => formDialog('Strike this record', [{ name: 'why', label: 'Why it is struck', type: 'textarea', required: true, full: true }], 'Strike',
          v => act('strike_trustee_training', { p_id: b2.dataset.strike, p_reason: v.why }, 'Struck. The reason is kept.')), d)); });
    const reqForm = r => formDialog(r ? 'Change the requirement' : 'Add a requirement', [
      { name: 'name', label: 'Name', required: true, full: true, value: r ? r.name : '' }, { name: 'hours', label: 'Hours', type: 'number', required: true, step: '0.25', min: '0.25', value: r ? r.hours : '' },
      { name: 'due', label: 'Days after the oath it is due (optional)', type: 'number', min: '1', value: r && r.due_days != null ? r.due_days : '' },
      { name: 'basis', label: 'Where it comes from (optional)', full: true, value: r ? r.basis || '' : '', help: 'For example a board policy number. The system does not check it.' },
      { name: 'active', label: 'Counted', type: 'select', options: [{ value: 'yes', label: 'Yes' }, { value: 'no', label: 'No' }], value: r && !r.active ? 'no' : 'yes' }], 'Save',
      v => act('save_training_requirement', { p_id: r ? r.id : null, p_fields: { name: v.name, hours: +v.hours, due_days_after_oath: v.due ? +v.due : null, basis: v.basis || null, active: v.active === 'yes' } }, 'Saved.'));
    bind('#nreq', 'click', () => reqForm(null));
    bind('[data-req]', 'click', (e, b) => reqForm(reqs.find(r => r.id === b.dataset.req)));
  },

  // ---------------------------------------------------------------- the public page
  async 'Public page'() {
    const o = await soft(rpc('governance_public_preview'), null);
    if (!o) return noRole('Public page');
    const pg = o.page || {}, ms = pg.meetings || [], base = o.slug ? `#/d/${o.slug}` : null;
    const mode = { portal: pill('On the K12 Stack page', 'ok'), link: pill('Linked to the district\'s own page', 'ok'), unconfirmed: pill('Not chosen yet', 'warn') }[o.mode] || '';
    main().innerHTML = head('Public page', 'Where the public finds agendas, approved minutes and recordings. The district chooses; until it does, the page is closed.') +
      card('Where it lives', `<p>${mode}</p>` +
        (o.mode === 'portal' ? `<p>Visitors see the Board page on the district's K12 Stack portal.${base ? ` <a href="${esc(base)}/board">Open it</a>` : ''}</p>` : '') +
        (o.mode === 'link' ? `<p>Visitors are sent to the district's own page: ${!o.url ? 'no address set' : /^https:\/\/\S+$/.test(o.url) ? `<a href="${esc(o.url)}" target="_blank" rel="noopener">${esc(o.url)}</a>` : esc(o.url)}. ${pg.open ? '' : pill('The address must start with https://, so the page stays closed', 'warn')}</p>` : '') +
        (o.mode === 'unconfirmed' ? '<p>Choose in <a href="#/governance/settings">Settings</a>: show agendas and minutes on the K12 Stack portal, or link to the district\'s own website. Nothing is public until you choose.</p>' : '') +
        `<p class="small muted">Settings: “Where the public finds agendas and minutes”, and the address when you link out.</p>`) +
      card('What visitors never see', '<p class="small">A closed-session item or its papers, draft minutes, a board packet, a trustee\'s question or a staff answer, or a recording the district has not filed as online. The public page reads only what is published, approved or filed as online.</p>') +
      card('The trustee portal', `<p>${o.portal_open ? pill('Open', 'ok') : pill('Closed', 'warn')} ${o.portal_open ? `Trustees sign in with the email Board Services has on file.${base ? ` <a href="${esc(base)}/trustee">Open it</a>` : ''}` : 'It opens when at least one trustee has an email on file. Add it under Training.'}</p>`) +
      (o.mode === 'portal' ? card('Preview of the public page', table(ms, [
        { h: 'Meeting', html: m => `${esc(day(m.date))} ${esc(m.kind)}` }, { h: 'Agenda', html: m => m.agenda ? `Version ${esc(m.agenda.version)}` : '' },
        { h: 'Minutes', html: m => m.minutes ? pill('Approved', 'ok') : '<span class="muted">Not approved yet</span>' },
        { h: 'Recordings', v: m => (m.recordings || []).length }], { empty: 'No meeting has a published agenda yet.', search: false })) : '');
  },
};

export default pages;
