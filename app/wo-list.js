// The district's work orders, a page at a time (0360): the server filters, sorts and counts, so a district with 50,000 on
// file opens as fast as one with fifty. A person keeps the filters they use by name.
import { main, rpc, act, bind, esc, num, day, when, ago, pill, status, table, tabs, head, opts, formData, formDialog, toast } from './ui.js';
import { dueStatus, dueClass, dueWord, dueStyles } from './due.js';
import { prioPill } from './wo-job.js';

let state = { filter: {}, page: 1 };
/** Open the list already narrowed: a number on the overview goes to the records behind it. */
export const showOnly = f => { state = { filter: f, page: 1 }; if (location.hash === '#/work_orders/work-orders') return; location.hash = '#/work_orders/work-orders'; };
const due = w => w.status === 'Completed' ? null : dueStatus(w.due_at);
export const listHtml = r => { const f = r.filter || {}, sel = (name, label, all, items) => `<label class="inline">${label} <select data-f="${name}"><option value="">${all}</option>${items}</select></label>`;
  return `<div class="toolbar">${tabs(r.tabs, f.tab || 'Open')}</div><form class="toolbar" id="wofind" role="search"><label class="inline">Find <input type="search" name="q" value="${esc(f.q || '')}" placeholder="Problem, number or room"></label>
    ${sel('campus', 'Campus', 'All campuses', opts(r.campuses, f.campus, c => c.name, c => c.key))}${sel('category', 'Category', 'All', opts(r.categories, f.category))}${sel('priority', 'Priority', 'All', opts(r.priorities, f.priority))}
    ${r.whole ? sel('assigned', 'Assigned to', 'Anyone', `<option value="me" ${f.assigned === 'me' ? 'selected' : ''}>Me</option>${opts(r.team, f.assigned, t => t.name, t => t.id)}`) : ''}<label class="inline">Order <select data-f="sort"><option value="">Due first</option><option ${f.sort === 'Newest' ? 'selected' : ''}>Newest</option></select></label><button class="ghost sm">Find</button></form>
    <p class="small">${r.views.map(v => `<span class="chip"><button class="linkbtn" data-view="${v.id}">${esc(v.name)}</button> <button class="linkbtn" data-unview="${v.id}" aria-label="Remove the saved filter ${esc(v.name)}">×</button></span>`).join(' ')} <button class="ghost sm" id="keep">Save this filter</button></p>
    <p class="small muted" aria-live="polite">${num(r.total)} work order${+r.total === 1 ? '' : 's'}${r.pages > 1 ? `, page ${num(r.page)} of ${num(r.pages)}` : ''}${r.whole ? '' : '. You see the ones you asked for or are assigned.'}</p>` +
  table(r.rows, [{ h: 'Id', html: w => `<a href="#" data-wo="${esc(w.id)}"><b>${esc(w.id)}</b></a>` }, { h: 'Problem', html: w => `<a href="#" data-wo="${esc(w.id)}">${esc(w.title)}</a><div class="small muted">${esc(w.kind)} · ${esc(w.category)}</div>${dueWord(due(w))}` },
    { h: 'Where', html: w => `${esc(w.place)}<div class="small muted">${esc(w.room)}</div>` }, { h: 'Priority', html: w => prioPill(w.priority) }, { h: 'Status', html: w => `${status(w.status)}${w.waiting_on ? `<div class="small muted">on ${esc(w.waiting_on.toLowerCase())}</div>` : w.scheduled_for && w.status !== 'Completed' ? `<div class="small muted">${when(w.scheduled_for)}</div>` : ''}` },
    { h: 'Assigned', v: w => w.assignee || '' }, { h: 'Opened', v: w => ago(w.created_at) }, { h: 'Deadline', html: w => w.sla && w.sla !== 'Not tracked' ? status(w.sla) : '<span class="muted small">—</span>' }],
    { empty: 'No work orders match.', search: false, rowAttr: w => due(w) ? `class="${dueClass(due(w))}"` : '' }) +
  (r.pages > 1 ? `<div class="formactions"><button class="ghost" id="prev" ${r.page <= 1 ? 'disabled' : ''}>Previous page</button><button class="ghost" id="next" ${r.page >= r.pages ? 'disabled' : ''}>Next page</button></div>` : ''); };

export async function listScreen({ open, create }) {
  dueStyles();
  let r; try { r = await rpc('work_orders_list', { p_filter: state.filter, p_page: state.page, p_size: 50 }); } catch (e) { main().innerHTML = head('Work orders') + `<div class="notice">${esc(e.message)}</div>`; return; }
  main().innerHTML = head('Work orders', 'Click a work order to update it, plan it, add hours and parts, or send it to a vendor.', '<button class="primary" id="new">New work order</button>') + listHtml(r);
  const go = (f, page = 1) => { state = { filter: Object.fromEntries(Object.entries(f).filter(([, v]) => v)), page }; return listScreen({ open, create }); };
  bind('.tabs button', 'click', (e, b) => go({ ...state.filter, tab: b.dataset.tab }));
  bind('[data-f]', 'change', (e, s) => go({ ...state.filter, [s.dataset.f]: s.value }));
  main().querySelector('#wofind').addEventListener('submit', e => { e.preventDefault(); go({ ...state.filter, q: formData(e.target).q.trim() }); });
  bind('[data-view]', 'click', (e, b) => go(r.views.find(v => v.id === b.dataset.view).filter));
  bind('[data-unview]', 'click', (e, b) => act('delete_work_order_view', { p_view: b.dataset.unview }, 'Filter removed'));
  bind('#keep', 'click', () => formDialog('Save this filter', [{ name: 'n', label: 'Name', required: true, full: true, placeholder: 'High priority at my campus' }], 'Save', f => act('save_work_order_view', { p_name: f.n, p_filter: state.filter }, 'Saved')));
  bind('#prev', 'click', () => go(state.filter, state.page - 1)); bind('#next', 'click', () => go(state.filter, state.page + 1));
  bind('[data-wo]', 'click', (e, a) => open(a.dataset.wo));
  bind('#new', 'click', create);
}
