// Parts in more than one place (0360): the warehouse, a campus stockroom, a truck. Staff move parts between them and count
// them; a count that differs waits for a second person. Procurement owns the numbers, so each move and count is an event.
import { main, rpc, act, bind, esc, money, num, day, when, pill, status, table, kpis, head, card, opts, formData, formDialog, openDialog, toast, records } from './ui.js';

let place = '';
const KIND = { Truck: 'Truck', Stockroom: 'Stockroom', Warehouse: 'Warehouse' };
/** The form's filled boxes as lines: q:P-FILTER = "3" becomes { item: 'P-FILTER', [key]: 3 }. Blank boxes are left out. */
export const linesFrom = (f, key) => Object.keys(f).filter(k => k.startsWith('q:') && String(f[k]).trim() !== '').map(k => ({ item: k.slice(2), [key]: +f[k] }));
export const stockHtml = (r, at = '', desk = {}) => { const here = r.places.find(p => p.key === at), rows = r.stock, low = rows.filter(s => s.low);
  return head('Parts', 'What is on hand in each place. Using a part on a work order takes it out of the place it came from and adds it to the job\'s cost.',
    `${r.may_move ? '<button class="primary" id="move">Move parts</button><button class="ghost" id="count">Count a place</button>' : ''}${desk.may ? '<button class="ghost" id="addpart">Add a part</button>' : ''}${r.may_manage ? '<button class="ghost" id="newplace">Add a place</button>' : ''}`) +
  kpis([{ label: 'Places', value: `<a href="#places">${num(r.places.length)}</a>` }, { label: 'Value on hand', value: money(r.places.reduce((a, p) => a + +p.value, 0)) }, { label: 'At or under the reorder point', value: `<a href="#stock">${num(low.length)}</a>`, tone: low.length ? 'warn' : 'ok' },
    { label: 'Counts waiting', value: `<a href="#counts">${num(r.counts.filter(c => c.status === 'Waiting').length)}</a>` }]).replace(/href="#(\w+)"/g, 'href="#" data-jump="$1"') +
  `<div id="places">${card('Places', table(r.places, [{ h: 'Place', html: p => `<a href="#" data-place="${esc(p.key)}"><b>${esc(p.name)}</b></a><div class="small muted">${esc([p.key, p.campus].filter(Boolean).join(' · '))}</div>` }, { h: 'Kind', html: p => `${esc(KIND[p.kind] || p.kind)}${p.active ? '' : ' ' + pill('Closed')}` },
    { h: 'Answers for it', html: p => `${esc(p.holder_name || '')}${p.mine ? ' ' + pill('Yours', 'ok') : ''}` }, { h: 'Parts', num: true, v: p => num(p.parts) }, { h: 'Low', num: true, v: p => num(p.low) }, { h: 'Value', num: true, v: p => money(p.value) }, { h: 'Last counted', v: p => p.counted_at ? day(p.counted_at) : 'Never' },
    { h: '', html: p => r.may_manage && p.kind !== 'Warehouse' ? `<button class="ghost sm" data-editplace="${esc(p.key)}" aria-label="Change ${esc(p.name)}">Change</button>` : '' }], { search: false }))}</div>
  <div id="stock">${card(here ? `On hand: ${here.name}` : 'On hand, every place', table(rows, [{ h: 'Part', html: s => `${esc(s.name)}<div class="small muted">${esc(s.item)}</div>` }, { h: 'Place', k: 'place' }, { h: 'On hand', num: true, v: s => num(s.on_hand) }, { h: 'Reorder at', num: true, v: s => +s.reorder_point ? num(s.reorder_point) : '' },
    { h: 'Each', num: true, v: s => money(s.unit_cost, true) }, { h: '', html: s => s.low ? pill('Reorder', 'bad') : pill('OK', 'ok') }], { empty: desk.may ? 'Nothing is kept here yet. Press Add a part, or load Parts on hand from Import.' : 'Nothing is kept here yet.' }), here ? '<button class="ghost sm" id="allplaces">Every place</button>' : '')}</div>
  <div id="counts">${card('Counts', table(r.counts, [{ h: 'Place', k: 'place' }, { h: 'Counted', html: c => `${esc(c.by)}<div class="small muted">${when(c.at)}</div>` }, { h: 'What differed', html: c => c.lines.length ? c.lines.map(l => `${esc(l.name)}: ${num(l.expected)} on record, ${num(l.counted)} counted (${money(l.value, true)})`).join('<br>') : 'Nothing' },
    { h: '', html: c => status(c.status) + (c.decision_note ? `<div class="small muted">${esc(c.decision_note)}</div>` : '') }, { h: '', html: c => c.may_decide ? `<button class="primary sm" data-yes="${c.id}">Approve</button> <button class="ghost sm" data-no="${c.id}">Send back</button>` : '' }], { empty: 'No counts yet.', search: false }))}</div>` +
  card('Moves', table(r.moves, [{ h: 'Part', k: 'name' }, { h: 'Qty', num: true, v: m => num(m.qty) }, { h: 'From', k: 'from' }, { h: 'To', k: 'to' }, { h: 'By', html: m => `${esc(m.by || '')}${m.note ? `<div class="small muted">${esc(m.note)}</div>` : ''}` }, { h: 'When', v: m => when(m.at) }], { empty: 'Nothing has moved yet.' })); };

const pick = (r, title, only) => r.places.filter(p => p.active && (!only || +p.parts > 0)).map(p => ({ value: p.key, label: p.name }));
async function boxes(title, from, key, word, more, send) {
  let s; try { s = await rpc('stock_app', { p_place_key: from.key }); } catch (e) { toast(e.message, 'bad'); return; }
  openDialog(title, `<form id="boxes">${more}${table(s.stock, [{ h: 'Part', k: 'name' }, { h: 'On hand', num: true, v: x => num(x.on_hand) }, { h: word, html: x => `<input name="q:${esc(x.item)}" type="number" min="0" step="any" aria-label="${esc(`${word}: ${x.name}`)}" style="width:7em">` }], { limit: 2000 })}
    <label class="full">Note<input name="note" maxlength="300"></label><div class="formactions"><button class="primary">${esc(title)}</button></div></form>`, d => d.querySelector('#boxes').addEventListener('submit', e => { e.preventDefault(); const f = formData(e.target), l = linesFrom(f, key);
    if (!l.length) return toast('Fill in at least one part.', 'bad'); send(f, l); }));
}
export async function stockScreen() {
  let r, desk; try { [r, desk] = await Promise.all([rpc('stock_app', { p_place_key: place || null }), rpc('parts_desk')]); } catch (e) { main().innerHTML = head('Parts') + `<div class="notice">${esc(e.message)}</div>`; return; }
  main().innerHTML = stockHtml(r, place, desk);
  // With Purchasing off, Maintenance keeps its own parts list (0510)
  bind('#addpart', 'click', async () => { const R = await records(['location']); formDialog('Add a part', [{ name: 'k', label: 'Part number', required: true, placeholder: 'P-FILTER' }, { name: 'n', label: 'Name', required: true },
    { name: 'l', label: 'Where it is kept', type: 'select', options: [...new Map([...r.places.filter(p => p.active).map(p => [p.key, p.name]), ...R.$list('location').map(l => [l.key, l.name])])].map(([value, label]) => ({ value, label })), value: place },
    { name: 'q', label: 'On hand', type: 'number', min: 0, required: true }, { name: 're', label: 'Reorder at', type: 'number', min: 0 }, { name: 'c', label: 'Cost of one', type: 'number', step: '0.01', min: 0 }],
    'Add the part', f => act('count_part', { p_item_key: f.k, p_name: f.n, p_location: f.l, p_on_hand: +f.q, p_reorder_point: f.re ? +f.re : 0, p_reorder_qty: 0, p_unit_cost: f.c ? +f.c : 0 }, 'Part added')); });
  bind('[data-jump]', 'click', (e, a) => document.getElementById(a.dataset.jump)?.scrollIntoView({ block: 'start' }));
  bind('[data-place]', 'click', (e, a) => { place = a.dataset.place; stockScreen(); }); bind('#allplaces', 'click', () => { place = ''; stockScreen(); });
  bind('#move', 'click', () => formDialog('Move parts', [{ name: 'a', label: 'From', type: 'select', options: pick(r, '', true), value: place }, { name: 'b', label: 'To', type: 'select', options: pick(r) }], 'Choose the parts', f => { if (f.a === f.b) return toast('Choose two different places.', 'bad');
    boxes('Move them', { key: f.a }, 'qty', 'How many', '', (g, l) => act('move_parts', { p_from_key: f.a, p_to_key: f.b, p_lines: l.filter(x => x.qty > 0), p_note: g.note || null }, x => `${num(x.moved)} part${+x.moved === 1 ? '' : 's'} moved`)); }));
  bind('#count', 'click', () => formDialog('Count a place', [{ name: 'a', label: 'Which place', type: 'select', options: pick(r, '', true), value: place }], 'Start', f => boxes('Send the count', { key: f.a }, 'counted', 'Counted', '<p class="small muted">Leave a part blank if you did not count it. If anything differs, a second person looks before the stock changes.</p>',
    (g, l) => act('record_stock_count', { p_place_key: f.a, p_lines: l, p_note: g.note || null }, x => x.waiting ? `${num(x.different)} differ. A manager will look.` : 'It all matched.'))));
  bind('[data-yes]', 'click', (e, b) => act('decide_stock_count', { p_count: b.dataset.yes, p_approve: true, p_note: null }, 'Approved. The stock is corrected.'));
  bind('[data-no]', 'click', (e, b) => formDialog('Send the count back', [{ name: 'n', label: 'Why', required: true, full: true }], 'Send back', f => act('decide_stock_count', { p_count: b.dataset.no, p_approve: false, p_note: f.n }, 'Sent back')));
  const edit = p => formDialog(p ? `Change ${p.name}` : 'Add a place for parts', [...(p ? [] : [{ name: 'k', label: 'Short code', required: true, placeholder: 'TRUCK-12' }]), { name: 'n', label: 'Name', required: true, value: p?.name || '' }, { name: 't', label: 'Kind', type: 'select', options: ['Stockroom', 'Truck', 'Warehouse'], value: p?.kind },
    { name: 'c', label: 'Campus (for a stockroom)', type: 'select', blank: '(none)', options: r.campuses.map(c => ({ value: c.key, label: c.name })), value: p?.campus_key }, { name: 'h', label: 'Who answers for it', type: 'select', blank: '(no one)', options: r.team.map(t => ({ value: t.id, label: t.name })), value: p?.holder },
    ...(p ? [{ name: 'on', label: 'In use', type: 'select', options: [{ value: 'yes', label: 'Yes' }, { value: 'no', label: 'No, close it' }], value: p.active ? 'yes' : 'no' }] : [])], 'Save', f => act('save_stock_place', { p_key: p?.key || f.k, p_name: f.n, p_kind: f.t, p_campus_key: f.c || null, p_holder: f.h || null, p_active: f.on !== 'no' }, 'Saved'));
  bind('#newplace', 'click', () => edit()); bind('[data-editplace]', 'click', (e, b) => edit(r.places.find(p => p.key === b.dataset.editplace)));
}
