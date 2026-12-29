// Check-out (0378): devices, books and materials handed to students and taken back, what is lost or damaged, and the
// yearly count. One screen for the campus office (Student Records) and for Technology (Information Technology); each
// sees only its own campuses. A keyboard scanner types the tag and presses Enter, so every scan box is a plain text box.
import { main, esc, day, money, num, rpc, bind, toast, pill, table, kpis, head, card, formDialog, openDialog, closeDialog, $, problem, belongsTo, noAccess } from '../ui.js';

const pick = (rows, label = x => x.name) => rows.map(x => ({ value: x.id, label: label(x) }));
const st = { campus: null, q: '' };
let O = null;   // the last overview
const call = async (fn, params) => { try { const r = await rpc(fn, params); if (r?.allowed === false) { toast(r.reason, 'bad'); return null; } return r; } catch (e) { toast(e.message, 'bad'); return null; } };
const send = async (fn, params, ok, again) => { const r = await call(fn, params); if (!r) return; closeDialog(); toast(typeof ok === 'function' ? ok(r) : ok, 'ok'); again(); };
const item = x => `<b>${esc(x.name || 'Item')}</b>${x.qty > 1 ? ` × ${num(x.qty)}` : ''}<div class="small muted">${esc(x.code)}${x.accessories?.length ? ` · with ${esc(x.accessories.join(', '))}` : ''}</div>`;
const due = x => x.overdue ? pill(`Was due ${day(x.due_on)}`, 'bad') : x.due_on ? esc(day(x.due_on)) : '<span class="muted">No date</span>';
const jump = (n, id) => `<button type="button" class="linkbtn" data-jump="${id}">${num(n)}</button>`;

export async function checkoutPage() {
  let r; try { r = await rpc('checkout_overview', { p_campus: st.campus, p_q: st.q || null }); } catch (e) { r = { allowed: false, reason: e.message, failed: e.kind !== 'denied' && e }; }
  if (r?.failed) { main().innerHTML = head('Check-out') + problem(r.failed); return; }
  if (r?.allowed === false && st.campus) { st.campus = null; return checkoutPage(); }
  if (!r?.allowed) { if (r?.reason) main().innerHTML = head('Check-out') + `<div class="notice">${esc(r.reason)}</div>`; else noAccess('Check-out', belongsTo('Technology')); return; }
  O = r; st.campus = r.campus;
  const again = checkoutPage, t = r.totals || {}, open = r.counts.filter(c => c.status === 'Open');
  if (!r.campuses.length) {
    main().innerHTML = head('Check-out', 'Devices, books and materials, by student.', r.can_setup ? '<button class="primary" id="lists">Titles, prices and campuses</button>' : '') +
      `<div class="notice">No campus is named for you yet, so no student shows here. ${r.can_setup ? 'Someone else names yours: nobody names their own.' : 'A Technology manager names the campuses you cover.'}</div>`;
    bind('#lists', 'click', listsPage); return;
  }
  main().innerHTML = head('Check-out', `Devices, books and materials students have at ${esc(r.campus_name)}. Scan a tag, or type it.`,
      '<button class="ghost" id="lists">Titles and prices</button> <button class="ghost" id="count">Count</button> <button class="ghost" id="in">Check in</button> <button class="primary" id="out">Check out</button>') +
    `<div class="filterbar"><label>Campus<select id="cocampus">${r.campuses.map(c => `<option value="${esc(c.id)}" ${c.id === r.campus ? 'selected' : ''}>${esc(c.name)}</option>`).join('')}</select></label>
      <label class="grow">Find a student, a tag or a title<input id="coq" type="search" value="${esc(st.q)}" placeholder="Name, student number, tag or title"></label></div>` +
    kpis([{ label: 'Items out', value: jump(t.out, 'coitems'), sub: `with ${num(t.students)} students` }, { label: 'Past their date', value: jump(t.overdue, 'coitems'), tone: t.overdue ? 'warn' : 'ok' },
      { label: 'Students leaving with items', value: jump(r.returns.length, 'coreturns'), tone: r.returns.length ? 'bad' : 'ok' }, { label: 'Lost or damaged', value: jump(r.losses.length, 'colosses') }]) +
    `<div id="coreturns">${card('To collect: students who left', table(r.returns, [{ h: 'Student', html: x => `<b>${esc(x.name)}</b><div class="small muted">Grade ${esc(x.grade || '?')}</div>` }, { h: 'Last day', v: x => day(x.left_on) }, { h: 'Items', num: true, v: x => x.items },
      { h: '', html: x => `<button class="primary sm" data-student="${esc(x.student)}" aria-label="Collect items from ${esc(x.name)}">Collect</button>` }], { empty: 'Nobody has left with an item.' }))}</div>` +
    `<div id="coitems">${card(st.q ? `Out, matching “${st.q}”` : 'Out now', table(r.items, [{ h: 'Student', html: x => `<b>${esc(x.student_name)}</b><div class="small muted">${esc(x.student_no)} · grade ${esc(x.grade || '?')}${x.leaving ? ' · left' : ''}</div>` }, { h: 'Item', html: item }, { h: 'Kind', v: x => x.what }, { h: 'Out since', v: x => day(x.out_on) },
      { h: 'Due', html: due }, { h: '', html: x => `<button class="ghost sm" data-student="${esc(x.student)}" aria-label="Open ${esc(x.student_name)}">Open</button>` }], { empty: st.q ? 'Nothing out matches that.' : 'Nothing is checked out.' }) +
      (r.items.length >= 500 ? '<p class="small muted">The first 500. Search for a student, a tag or a title to see others.</p>' : ''))}</div>` +
    `<div id="colosses">${card('Lost and damaged', table(r.losses, [{ h: 'Item', html: x => `<b>${esc(x.name)}</b><div class="small muted">${esc(x.code)}</div>` }, { h: 'What', html: x => pill(x.kind, x.kind === 'Lost' ? 'bad' : 'warn') }, { h: 'Student', v: x => x.student_name }, { h: 'Recorded', v: x => day(x.recorded_on) },
      { h: 'Proposed amount', num: true, html: x => x.amount == null ? '<span class="muted">No price chosen</span>' : `${money(x.amount, true)}<div class="small muted">${esc(x.label || '')}</div>` },
      { h: 'Repair', html: x => x.ticket ? esc(x.ticket) : x.may_repair ? `<button class="ghost sm" data-repair="${esc(x.id)}" aria-label="Open a repair ticket for ${esc(x.code)}">Open a repair ticket</button>` : '' },
      { h: '', html: x => `<button class="ghost sm" data-back="${esc(x.id)}" data-kind="${esc(x.kind)}" aria-label="Take back the record for ${esc(x.code)}">${x.kind === 'Lost' ? 'It was found' : 'Take back'}</button>` }], { empty: 'Nothing recorded.' }) +
      '<p class="small muted">The amount comes from the district’s own price list. Nothing is charged here, and families are not shown it.</p>')}</div>` +
    `<div id="cocounts">${card('Counts', table(r.counts, [{ h: 'What', html: x => `<b>${esc(x.kind)}</b>` }, { h: 'Started', html: x => `${esc(day(x.started_on))}<div class="small muted">${esc(x.started_by || '')}</div>` }, { h: 'Scanned', num: true, v: x => x.scanned },
      { h: 'Status', html: x => x.status === 'Open' ? pill('Open', 'warn') : pill('Closed', 'ok') + `<div class="small muted">${esc(day(x.closed_on))}, ${esc(x.closed_by || '')}</div>` }, { h: '', html: x => `<button class="ghost sm" data-count="${esc(x.id)}" aria-label="Open the count of ${esc(x.kind.toLowerCase())} started ${esc(day(x.started_on))}">Open</button>` }], { empty: 'No count yet. Start one with Count.' }))}</div>`;
  $('#cocampus').addEventListener('change', e => { st.campus = e.target.value; st.q = ''; again(); });
  $('#coq').addEventListener('change', e => { st.q = e.target.value.trim(); again(); });
  bind('[data-jump]', 'click', (e, b) => document.getElementById(b.dataset.jump)?.scrollIntoView({ behavior: 'smooth', block: 'start' }));
  bind('#out', 'click', outPage); bind('#in', 'click', inPage); bind('#lists', 'click', listsPage);
  bind('#count', 'click', () => open.length === 2 ? countPage(open[0].id) : formDialog('Start a count', [{ name: 'k', label: 'What to count', type: 'select', options: ['Devices', 'Books and materials'].filter(k => !open.some(o => o.kind === k)) }], 'Start',
    async f => { const x = await call('start_item_count', { p_campus: r.campus, p_kind: f.k }); if (x) { closeDialog(); countPage(x.id); } }, 'Scan everything that is there. The count says what is missing or belongs somewhere else, and someone who didn’t count closes it.'));
  bind('[data-count]', 'click', (e, b) => countPage(b.dataset.count));
  bind('[data-student]', 'click', (e, b) => studentDialog(b.dataset.student, again));
  bind('[data-repair]', 'click', (e, b) => send('open_repair_ticket', { p_loss: b.dataset.repair }, r => `${r.id} is open with Technology. It names the device, not the student.`, again));
  bind('[data-back]', 'click', (e, b) => formDialog(b.dataset.kind === 'Lost' ? 'It was found' : 'Take this record back', [], 'Save', () => send('take_back_item_loss', { p_id: b.dataset.back }, 'Saved', again), b.dataset.kind === 'Lost' ? 'The item goes back on the list as in service at its campus.' : 'The damage record comes off this list.'));
}

// ---------------------------------------------------------------- one student
async function studentDialog(id, again) {
  const s = await call('checkout_student', { p_student: id }); if (!s) return;
  const reopen = () => { again(); studentDialog(id, again); };
  openDialog(`${s.name}: what they have`, `<p class="small muted">${esc(s.number)} · grade ${esc(s.grade || '?')} · ${esc(s.campus_name)}${s.leaving ? ' · has left' : ''}</p>` +
    table(s.held, [{ h: 'Item', html: item }, { h: 'Due', html: due }, { h: '', html: x => `<button class="primary sm" data-cin="${esc(x.id)}" aria-label="Check in ${esc(x.code)}">Check in</button> <button class="ghost sm" data-loss="${esc(x.id)}" aria-label="Record ${esc(x.code)} lost or damaged">Lost or damaged</button>` }], { empty: 'Nothing is out.', search: false }) +
    (s.past.length ? `<details><summary>Earlier (${s.past.length})</summary>${table(s.past, [{ h: 'Item', html: item }, { h: 'Out', v: x => day(x.out_on) }, { h: 'Back', html: x => `${esc(day(x.closed_on))} ${pill(x.closed_as, x.closed_as === 'Lost' ? 'bad' : 'ok')}` }, { h: 'Condition', html: x => `${esc(x.condition_in || '')}${x.not_back?.length ? `<div class="small bad">Not back: ${esc(x.not_back.join(', '))}</div>` : ''}` },
      { h: '', html: x => x.closed_as === 'Returned' && !x.losses.length ? `<button class="ghost sm" data-loss="${esc(x.id)}" data-only="1" aria-label="Record damage to ${esc(x.code)}">Record damage</button>` : '' }], { search: false })}</details>` : ''), d => {
    bind('[data-cin]', 'click', (e, b) => { const x = s.held.find(h => h.id === b.dataset.cin);
      formDialog(`Check in ${x.code}`, [...(x.qty > 1 ? [{ name: 'n', label: `How many of ${x.qty}`, type: 'number', min: 1, value: x.qty, required: true }] : []), { name: 'c', label: 'Condition', type: 'select', options: O.conditions, value: 'Good' },
        ...x.accessories.map((a, i) => ({ name: 'a' + i, label: `${a} came back`, type: 'select', options: ['Yes', 'No'] }))], 'Check in',
        async f => { const r = await call('check_in', { p_campus: O.campus, p_lines: [{ checkout: x.id, qty: +f.n || x.qty, condition: f.c, accessories: x.accessories.filter((a, i) => f['a' + i] === 'Yes') }] }); if (!r) return;
          const y = r.results[0]; if (!y.ok) return toast(y.reason, 'bad'); toast('Checked in', 'ok'); f.c === 'Damaged' ? (again(), lossDialog(y.checkout, true, reopen)) : reopen(); }); }, d);
    bind('[data-loss]', 'click', (e, b) => lossDialog(b.dataset.loss, !!b.dataset.only, reopen), d);
  });
}
function lossDialog(checkout, damageOnly, again) {
  formDialog(damageOnly ? 'Record the damage' : 'Lost or damaged', [{ name: 'k', label: 'What happened', type: 'select', options: damageOnly ? ['Damaged'] : ['Lost', 'Damaged'] },
    { name: 'p', label: 'Price from the district’s list', type: 'select', options: [{ value: '', label: 'No price' }, ...O.prices.map(p => ({ value: p.id, label: `${p.name}: ${money(p.amount, true)}` }))], full: true }], 'Record',
    f => send('record_item_loss', { p_checkout: checkout, p_kind: f.k, p_price: f.p || null }, r => r.amount == null ? 'Recorded, with no price.' : `Recorded. Proposed amount ${money(r.amount, true)}. Nothing is charged.`, again),
    'The amount is a proposal. Nothing is charged and the family is not sent anything.');
}

// ---------------------------------------------------------------- handing out
const results = (r, verb) => card(`${verb}: ${r.done} of ${r.results.length}`, table(r.results, [{ h: 'Tag', html: x => `<b>${esc(x.code)}</b><div class="small muted">${esc(x.name || '')}</div>` }, { h: 'Student', v: x => x.student || '' },
  { h: 'Result', html: x => x.ok ? pill('Done', 'ok') + (x.belongs_to ? `<div class="small">Belongs to ${esc(x.belongs_to)}. Send it back there.</div>` : '') + (x.not_back ? `<div class="small bad">Not back: ${esc(x.not_back.join(', '))}</div>` : '') : pill('Not done', 'bad') + `<div class="small">${esc(x.reason)}</div>` },
  { h: '', html: x => x.damaged ? `<button class="ghost sm" data-dam="${esc(x.checkout)}" aria-label="Record the damage to ${esc(x.code)}">Record the damage</button>` : '' }], { search: false }));

function outPage() {
  const S = { who: null, kids: [], lines: [], at: 0, due: '', result: '' };
  const next = () => S.kids.findIndex((k, i) => i >= S.at && !S.lines.some(l => l.student === k.id));
  const draw = focus => {
    const cur = S.kids.length ? S.kids[next()] : S.who, done = S.kids.length && !cur;
    main().innerHTML = head('Check out', `At ${esc(O.campus_name)}. Choose one student and scan everything they take, or choose a class and scan one item for each student in turn.`, '<button class="ghost" id="cback">Back to Check-out</button>') + S.result +
      card('1. Who', `<div class="filterbar"><label>A class or cart<select id="cls"><option value="">Choose a class</option>${O.classes.map(c => `<option value="${esc(c.id)}" ${c.id === S.cls ? 'selected' : ''}>${esc(c.name)}</option>`).join('')}</select></label>
        <label class="grow">Or one student: name, or scan the number<input id="who" autocomplete="off" placeholder="Name or student number, then Enter"></label></div><div id="found" aria-live="polite"></div>`) +
      card('2. What', `<p aria-live="polite">${cur ? `Next scan goes to <b>${esc(cur.name)}</b>${cur.has ? ` <span class="small muted">who has ${num(cur.has)} already</span>` : ''}${S.kids.length ? ' <button class="ghost sm" id="skip">Skip this student</button>' : ''}` : done ? 'Every student in the class has an item in the list below.' : 'Choose a student or a class first.'}</p>
        <form class="filterbar" id="scan"><label class="grow">Tag, barcode or title code<input id="tag" autocomplete="off" ${cur ? '' : 'disabled'} placeholder="Scan, or type and press Enter"></label><label>How many<input id="qty" type="number" min="1" value="1"></label><label>Condition<select id="cond">${O.conditions.map(c => `<option ${c === 'Good' ? 'selected' : ''}>${esc(c)}</option>`).join('')}</select></label>
          ${O.accessories.map((a, i) => `<label class="check"><input type="checkbox" data-acc="${esc(a)}" id="acc${i}" ${S.acc && !S.acc.includes(a) ? '' : 'checked'}> ${esc(a)}</label>`).join('')}<button class="ghost">Add</button>${S.kids.length ? '<button type="button" class="ghost" id="all">Give one to every student left</button>' : ''}</form>${S.kids.length ? '<p class="small muted">For a title kept by count, type its code and give one to every student left.</p>' : ''}` +
        table(S.lines, [{ h: 'Student', v: l => l.name }, { h: 'Tag', html: l => `<b>${esc(l.code)}</b>${l.qty > 1 ? ` × ${num(l.qty)}` : ''}` }, { h: 'Condition', v: l => l.condition }, { h: 'With', v: l => l.accessories.join(', ') }, { h: '', html: l => `<button class="ghost sm" data-rm="${S.lines.indexOf(l)}" aria-label="Remove ${esc(l.code)}">Remove</button>` }], { empty: 'Nothing scanned yet.', search: false })) +
      card('3. Finish', `<div class="filterbar"><label>Due back<input id="due" type="date" min="${esc(O.today)}" value="${esc(S.due)}"></label><button class="primary" id="go" ${S.lines.length ? '' : 'disabled'}>Check out ${num(S.lines.length)}</button></div><p class="small muted">A date is optional. Accessories are kept for devices only.</p>`);
    bind('#cback', 'click', checkoutPage);
    $('#due').addEventListener('change', e => { S.due = e.target.value; });
    $('#cls').addEventListener('change', async e => { S.cls = e.target.value; S.who = null; S.at = 0; S.kids = []; if (S.cls) { const r = await call('checkout_students', { p_campus: O.campus, p_class: S.cls }); S.kids = r?.students || []; } draw('tag'); });
    $('#who').addEventListener('keydown', async e => { if (e.key !== 'Enter') return; e.preventDefault(); const q = e.target.value.trim(); if (!q) return;
      const r = await call('checkout_students', { p_campus: O.campus, p_q: q }); if (!r) return; const k = r.students, exact = k.length === 1 ? k[0] : k.find(x => x.number.toLowerCase() === q.toLowerCase());
      const take = x => { S.who = x; S.kids = []; S.cls = ''; draw('tag'); };
      if (exact) return take(exact);
      $('#found').innerHTML = k.length ? table(k, [{ h: 'Student', v: x => x.name }, { h: 'Number', v: x => x.number }, { h: 'Grade', v: x => x.grade }, { h: 'Has', num: true, v: x => x.has }, { h: '', html: x => `<button class="ghost sm" data-take="${esc(x.id)}" aria-label="Choose ${esc(x.name)}">Choose</button>` }], { search: false }) : '<p class="small">No student at this campus matches. Type at least two letters.</p>';
      bind('[data-take]', 'click', (ev, b) => take(k.find(x => x.id === b.dataset.take))); });
    bind('#skip', 'click', () => { S.at = next() + 1; draw('tag'); });
    const line = (k, code) => ({ student: k.id, name: k.name, code, qty: +$('#qty').value || 1, condition: $('#cond').value, accessories: S.acc });
    const read = () => { S.acc = [...document.querySelectorAll('[data-acc]')].filter(x => x.checked).map(x => x.dataset.acc); S.result = ''; return $('#tag').value.trim(); };
    $('#scan').addEventListener('submit', e => { e.preventDefault(); const code = read(); if (!code || !cur) return;
      if (S.lines.some(l => l.code.toLowerCase() === code.toLowerCase() && (S.kids.length || l.student === cur.id))) return toast('Already in the list.', 'bad');
      S.lines.push(line(cur, code)); draw('tag'); });
    bind('#all', 'click', () => { const code = read(); if (!code) return toast('Type the title’s code first.', 'bad'); S.lines.push(...S.kids.filter((k, i) => i >= S.at && !S.lines.some(l => l.student === k.id)).map(k => line(k, code))); draw('tag'); });
    bind('[data-rm]', 'click', (e, b) => { S.lines.splice(+b.dataset.rm, 1); draw('tag'); });
    bind('#go', 'click', async () => { const r = await call('check_out', { p_campus: O.campus, p_due: S.due || null, p_lines: S.lines.map(({ student, code, qty, condition, accessories }) => ({ student, code, qty, condition, accessories })) }); if (!r) return;
      S.lines = S.lines.filter((l, i) => !r.results[i]?.ok); S.result = results(r, 'Checked out'); toast(`${r.done} checked out`, r.done === r.results.length ? 'ok' : 'bad'); draw('tag'); });
    if (focus) $('#' + focus)?.focus();
  };
  draw('who');
}

// ---------------------------------------------------------------- taking back
function inPage() {
  const S = { lines: [], result: '' };
  const draw = () => {
    main().innerHTML = head('Check in', `At ${esc(O.campus_name)}. Scan each item, or a whole cart one after another, then finish.`, '<button class="ghost" id="cback">Back to Check-out</button>') + S.result +
      card('Scan', `<form class="filterbar" id="scan"><label class="grow">Tag or barcode<input id="tag" autocomplete="off" placeholder="Scan, or type and press Enter"></label><button class="ghost">Add</button></form>` +
        table(S.lines, [{ h: 'Item', html: l => `<b>${esc(l.name || l.code)}</b><div class="small muted">${esc(l.code)}</div>` }, { h: 'From', html: l => l.holder ? esc(l.holder) : pill(l.found ? 'Not checked out' : 'Not on the list', 'warn') },
          { h: 'Condition', html: l => `<select data-cond="${S.lines.indexOf(l)}" aria-label="Condition of ${esc(l.code)}">${O.conditions.map(c => `<option ${c === l.condition ? 'selected' : ''}>${esc(c)}</option>`).join('')}</select>` },
          { h: 'Came back with', html: l => l.has.map(a => `<label class="check"><input type="checkbox" data-back="${S.lines.indexOf(l)}" value="${esc(a)}" ${l.accessories.includes(a) ? 'checked' : ''}> ${esc(a)}</label>`).join(' ') || '<span class="muted">Nothing went with it</span>' },
          { h: '', html: l => `<button class="ghost sm" data-rm="${S.lines.indexOf(l)}" aria-label="Remove ${esc(l.code)}">Remove</button>` }], { empty: 'Nothing scanned yet.', search: false }) +
        `<p class="formactions"><button class="primary" id="go" ${S.lines.length ? '' : 'disabled'}>Check in ${num(S.lines.length)}</button></p><p class="small muted">Books kept by count have no tag: open the student and check them in there.</p>`);
    bind('#cback', 'click', checkoutPage);
    $('#scan').addEventListener('submit', async e => { e.preventDefault(); const code = $('#tag').value.trim(); if (!code) return;
      if (S.lines.some(l => l.code.toLowerCase() === code.toLowerCase())) { $('#tag').value = ''; return toast('Already in the list.', 'bad'); }
      const x = await call('checkout_item', { p_code: code }); if (!x) return;
      S.lines.unshift({ code: x.code || code, name: x.name, found: x.found, holder: x.holder, has: x.accessories || [], accessories: [...(x.accessories || [])], condition: 'Good' }); S.result = ''; draw(); });
    document.querySelectorAll('[data-cond]').forEach(s => s.addEventListener('change', () => { S.lines[+s.dataset.cond].condition = s.value; }));
    document.querySelectorAll('[data-back]').forEach(b => b.addEventListener('change', () => { const l = S.lines[+b.dataset.back]; l.accessories = b.checked ? [...l.accessories, b.value] : l.accessories.filter(a => a !== b.value); }));
    bind('[data-rm]', 'click', (e, b) => { S.lines.splice(+b.dataset.rm, 1); draw(); });
    bind('[data-dam]', 'click', (e, b) => lossDialog(b.dataset.dam, true, draw));
    bind('#go', 'click', async () => { const r = await call('check_in', { p_campus: O.campus, p_lines: S.lines.map(({ code, condition, accessories }) => ({ code, condition, accessories })) }); if (!r) return;
      S.lines = S.lines.filter((l, i) => !r.results[i]?.ok); S.result = results(r, 'Checked in'); toast(`${r.done} checked in`, r.done === r.results.length ? 'ok' : 'bad'); draw(); });
    $('#tag').focus();
  };
  draw();
}

// ---------------------------------------------------------------- the count
const TONE = { Here: 'ok', 'With a student': '', Missing: 'bad', Short: 'bad', 'Not counted': 'bad' };
async function countPage(id, only = '') {
  const c = await call('item_count', { p_count: id }); if (!c) return checkoutPage();
  const open = c.status === 'Open', again = () => countPage(id, only), rows = only ? c.rows.filter(x => x.result === only) : c.rows;
  main().innerHTML = head(`Count: ${c.kind.toLowerCase()}`, `${esc(c.campus_name)}. Started ${esc(day(c.started_on))} by ${esc(c.started_by || '')}.${open ? '' : ` Closed ${esc(day(c.closed_on))} by ${esc(c.closed_by || '')}.`}`,
      '<button class="ghost" id="cback">Back to Check-out</button>' + (c.can_close ? ' <button class="primary" id="close">Close the count</button>' : '')) +
    (open && c.counted_by_me ? '<div class="notice">Someone who didn’t count closes this. It is on their to-do list.</div>' : '') +
    `<div class="chips" role="group" aria-label="Show">${['', ...c.totals.map(t => t.result)].map(k => `<button class="chip ${k === only ? 'on' : ''}" aria-pressed="${k === only}" data-only="${esc(k)}">${esc(k || 'All')} <span>${num(k ? c.totals.find(t => t.result === k).n : c.rows.length)}</span></button>`).join('')}</div>` +
    (open ? card('Scan what is there', `<form class="filterbar" id="scan"><label class="grow">Tag, barcode or title code<input id="tag" autocomplete="off" placeholder="Scan, or type and press Enter"></label>${c.kind === 'Devices' ? '' : '<label>How many, for a title kept by count<input id="qty" type="number" min="0" value="1"></label>'}<button class="ghost">Add</button></form><p id="said" aria-live="polite"></p>
      <details><summary>Paste many tags at once</summary><form id="many"><label>One tag on each line<textarea id="tags" rows="6"></textarea></label><p class="formactions"><button class="ghost">Add them</button></p></form></details>`) : '') +
    card(only || 'Everything', table(rows, [{ h: 'Tag', html: x => `<b>${esc(x.code)}</b><div class="small muted">${esc(x.name || '')}</div>` }, { h: 'Result', html: x => pill(x.result, TONE[x.result] ?? 'warn') }, ...(c.kind === 'Devices' ? [] : [{ h: 'On the list', num: true, v: x => x.expected ?? '' }, { h: 'Counted', num: true, v: x => x.qty }])], { empty: 'Nothing here.' }) +
      '<p class="small muted">A count changes no record. An item with a student isn’t missing. Fix a wrong campus on Equipment, and record a loss from the student’s list.</p>');
  bind('#cback', 'click', checkoutPage); bind('[data-only]', 'click', (e, b) => countPage(id, b.dataset.only));
  bind('#close', 'click', () => formDialog('Close the count', [], 'Close it', () => send('close_item_count', { p_count: id }, r => r.missing ? `Closed. ${r.missing} missing or short.` : 'Closed. Nothing is missing.', again), 'It keeps what was found today. Nothing more can be scanned into it.'));
  if (!open) return;
  const add = async lines => { const r = await call('count_items', { p_count: id, p_lines: lines }); if (!r) return null; await countPage(id, only); const x = r.results; const said = $('#said'); if (said) said.textContent = x.length === 1 ? `${x[0].code}: ${x[0].result}` : `${x.length} tags read. ${x.filter(y => y.result !== 'Here').length} to look at.`; $('#tag')?.focus(); return r; };
  $('#scan').addEventListener('submit', e => { e.preventDefault(); const code = $('#tag').value.trim(); if (code) add([{ code, qty: $('#qty') ? +$('#qty').value : 1 }]); });
  $('#many').addEventListener('submit', async e => { e.preventDefault(); const tags = [...new Set($('#tags').value.split(/[\n,;\t]+/).map(s => s.trim()).filter(Boolean))]; for (let i = 0; i < tags.length; i += 500) if (!await add(tags.slice(i, i + 500).map(code => ({ code })))) return; });
  $('#tag').focus();
}

// ---------------------------------------------------------------- the district's lists
async function listsPage() {
  const L = await call('checkout_lists', {}); if (!L) return;
  const again = listsPage, set = L.can_setup, off = x => x.active ? '' : ' ' + pill('No longer used', '');
  main().innerHTML = head('Titles, prices and campuses', 'What the district hands out besides devices, how many each campus has, and the price list for lost and damaged items. Devices are on Equipment. All of it loads from sheets on Import.',
      '<button class="ghost" id="cback">Back to Check-out</button>' + (set ? ' <button class="ghost" id="nprice">Add a price</button> <button class="primary" id="ntitle">Add a title</button>' : '')) +
    card('Books and materials', table(L.titles, [{ h: 'Title', html: t => `<b>${esc(t.name)}</b>${off(t)}<div class="small muted">${esc(t.code)} · ${esc(t.kind)}</div>` }, { h: 'Kept by', v: t => t.numbered ? 'A tag on each copy' : 'A count' },
      { h: 'Campuses', html: t => t.stock.map(s => `<div class="small">${esc(s.name)}: ${num(s.have)}, ${num(s.out)} out</div>`).join('') || '<span class="muted">None yet</span>' },
      { h: '', html: t => `<button class="ghost sm" data-copies="${esc(t.id)}" aria-label="Enter copies of ${esc(t.name)}">Copies</button>${set ? ` <button class="ghost sm" data-title="${esc(t.id)}" aria-label="Change ${esc(t.name)}">Change</button>` : ''}` }], { empty: 'No titles yet.' })) +
    card('Price list', table(L.prices, [{ h: 'For', html: p => `<b>${esc(p.label)}</b>${off(p)}${p.title ? `<div class="small muted">${esc(p.title)} only</div>` : ''}` }, { h: 'Amount', num: true, v: p => money(p.amount, true) }, ...(set ? [{ h: '', html: p => `<button class="ghost sm" data-price="${esc(p.id)}" aria-label="Change the price for ${esc(p.label)}">Change</button>` }] : [])], { empty: 'No prices yet.' }) +
      '<p class="small muted">The district sets these. What a district may charge a family, and when, is UNVERIFIED — LEGAL REVIEW REQUIRED, so nothing here charges anyone.</p>') +
    (set ? card('Who in Technology covers which campus', table(L.people, [{ h: 'Person', html: p => `<b>${esc(p.name)}</b><div class="small muted">${esc(p.title || '')}</div>` }, { h: 'Campuses', html: p => p.campuses.map(c => `${esc(c.name)} ${p.me ? '' : `<button class="linkbtn" data-off="${esc(p.id)}|${esc(c.id)}" aria-label="Take ${esc(c.name)} away from ${esc(p.name)}">Take away</button>`}`).join('<br>') || '<span class="muted">None: sees no students</span>' },
      { h: '', html: p => p.me ? '<span class="small muted">Someone else names yours</span>' : `<button class="ghost sm" data-on="${esc(p.id)}" aria-label="Name a campus for ${esc(p.name)}">Name a campus</button>` }], { empty: 'Nobody in Technology checks items out.' }) +
      '<p class="small muted">Naming a campus shows that person the names of its students on this screen, and nothing else about them.</p>') : '');
  const T = Object.fromEntries(L.titles.map(t => [t.id, t])), P = Object.fromEntries(L.prices.map(p => [p.id, p])), used = { name: 'on', label: 'In use', type: 'select', options: ['Yes', 'No'] };
  const title = t => formDialog(t ? 'Change this title' : 'Add a title', [{ name: 'c', label: 'Code', required: true, value: t?.code }, { name: 'k', label: 'Kind', type: 'select', options: ['Book', 'Material'], value: t?.kind }, { name: 'n', label: 'Name', required: true, full: true, value: t?.name },
    { name: 'm', label: 'How copies are kept', type: 'select', options: [{ value: 'tags', label: 'A tag on each copy' }, { value: 'count', label: 'A count at each campus' }], value: t && !t.numbered ? 'count' : 'tags' }, ...(t ? [{ ...used, value: t.active ? 'Yes' : 'No' }] : [])], 'Save',
    f => send('save_material_title', { p_id: t?.id || null, p_code: f.c, p_name: f.n, p_kind: f.k, p_numbered: f.m === 'tags', p_active: f.on !== 'No' }, 'Saved', again));
  const price = p => formDialog(p ? 'Change this price' : 'Add a price', [{ name: 'l', label: 'What it is for', required: true, value: p?.label }, { name: 'a', label: 'Amount', type: 'number', step: '0.01', min: 0, required: true, value: p?.amount },
    { name: 't', label: 'Only for one title', type: 'select', options: [{ value: '', label: 'Any item' }, ...pick(L.titles)], value: L.titles.find(t => t.name === p?.title)?.id || '', full: true }, ...(p ? [{ ...used, value: p.active ? 'Yes' : 'No' }] : [])], 'Save',
    f => send('save_checkout_price', { p_id: p?.id || null, p_label: f.l, p_amount: +f.a, p_title: f.t || null, p_active: f.on !== 'No' }, 'Saved', again));
  bind('#cback', 'click', checkoutPage); bind('#ntitle', 'click', () => title()); bind('#nprice', 'click', () => price());
  bind('[data-title]', 'click', (e, b) => title(T[b.dataset.title])); bind('[data-price]', 'click', (e, b) => price(P[b.dataset.price]));
  bind('[data-copies]', 'click', (e, b) => { const t = T[b.dataset.copies];
    formDialog(`Copies of ${t.name}`, [{ name: 'c', label: 'Campus', type: 'select', options: pick(L.campuses), value: st.campus }, t.numbered ? { name: 't', label: 'Tags to add, one on each line', type: 'textarea', rows: 6, required: true, full: true } : { name: 'q', label: 'How many the campus has', type: 'number', min: 0, required: true, help: 'With the ones checked out.' }], 'Save',
      f => send('save_material_copies', { p_title: t.id, p_campus: f.c, p_qty: t.numbered ? null : +f.q, p_tags: t.numbered ? f.t.split(/[\n,;\t]+/).map(s => s.trim()).filter(Boolean) : null }, r => r.taken?.length ? `${r.added} added. Already on something else: ${r.taken.join(', ')}` : 'Saved', again)); });
  bind('[data-on]', 'click', (e, b) => formDialog('Name a campus', [{ name: 'c', label: 'Campus', type: 'select', options: pick(L.campuses) }], 'Save', f => send('set_checkout_campus', { p_person: b.dataset.on, p_campus: f.c, p_on: true }, 'Saved', again), 'They will see the names of that campus’s students on this screen.'));
  bind('[data-off]', 'click', (e, b) => { const [p, c] = b.dataset.off.split('|'); send('set_checkout_campus', { p_person: p, p_campus: c, p_on: false }, 'Taken away', again); });
}

export default { 'Check-out': checkoutPage };
