// Public Information Stack, phase 6 (0179): Review. A person decides, item by item, what is responsive. Beside each
// item is a suggestion, a draft from keyword rules or from a model the district has approved, with its reason and how
// sure it is. A suggestion decides nothing; a flag withholds nothing.
import { main, esc, day, num, rpc, act, head, card, kpis, table, pill, bind, formDialog, toast } from '../ui.js';
import { callFunction } from '../cloud.js';

const soft = async (p, d) => { try { const v = await p; return v ?? d; } catch { return d; } };
const SAMPLE = pill('Sample data', 'warn');
const qp = () => new URLSearchParams(location.hash.split('?')[1] || '');
const here = (view, params) => { const s = new URLSearchParams(params).toString(); return `#/public_information/${view}${s ? '?' + s : ''}`; };
const plural = (n, one, many) => `${num(n)} ${n === 1 ? one : many}`;
const again = () => window.dispatchEvent(new HashChangeEvent('hashchange'));
const noRole = () => { main().innerHTML = head('Review', 'Your role does not include the Public Information Office.') +
  `<p>A records search the office has asked of you or your department is under <a href="${here('department-work')}">Department work</a>.</p>`; };
const SRC = { 'k12:core.documents': 'K12 Stack: filed documents', 'microsoft_365:mail': 'Microsoft 365: mail', 'microsoft_365:files': 'Microsoft 365: files' };
export const madeBy = s => s.made_by === 'model' ? pill(`Model: ${s.model}`, '') : pill('Keyword rules', '');
const VERDICT = { Responsive: 'ok', 'Not responsive': '', Unsure: 'warn' };
const asDecision = v => v === 'Likely responsive' ? 'Responsive' : v === 'Likely not responsive' ? 'Not responsive' : 'Unsure';

// Ask for suggestions. The drafting service uses a model only where the district allows; if it does not answer,
// keyword rules in the database make the suggestion instead. Either way the result says who made it.
export async function askFor(request, kind) {
  let r;
  try { r = await callFunction('pir-assist', '/suggest', { request, kind }); }
  catch { try { r = { ...(await rpc('pir_suggest', { p_request: request, p_kind: kind })), made_by: 'rules', why: 'The drafting service did not answer.' }; } catch (e) { toast(e.message, 'bad'); return; } }
  const n = (r.kept || 0) + (r.by_rules ?? r.made ?? 0);
  toast(`${kind === 'reading' ? 'A reading was drafted' : plural(n, 'item was given a first look', 'items were given a first look')} by ${r.made_by === 'model' ? 'a model' + (r.by_rules ? ' and keyword rules' : '') : 'keyword rules'}.${r.why ? ' ' + r.why : ''}`, '');
  again();
}

async function requestReview(id) {
  const o = await soft(rpc('pir_review', { p_request: id }), null);
  if (!o) return noRole();
  if (o.allowed === false) { main().innerHTML = head('Review', esc(o.reason)) + `<p><a href="${here('review')}">Review</a></p>`; return; }
  const r = o.request, c = o.counts || {}, cats = o.categories || [], label = Object.fromEntries(cats.map(k => [k.key, k.label])), f = qp().get('f') || 'waiting';
  const live = !['Closed', 'Withdrawn'].includes(r.status) && o.can_manage;
  const all = o.items || [], verdict = i => i.review?.responsive || null;
  const rows = all.filter(i => f === 'all' ? true : f === 'responsive' ? verdict(i) === 'Responsive' : f === 'not' ? verdict(i) === 'Not responsive' : f === 'flagged' ? verdict(i) === 'Responsive' && (i.review.categories || []).length : !verdict(i) || verdict(i) === 'Unsure');
  const tab = (k, t, n) => `<a class="btn${f === k ? ' on' : ''}" href="${here('review', { r: id, f: k })}">${t} (${num(n)})</a>`;
  const flags = list => (list || []).map(k => pill(label[k] || k, 'warn')).join(' ');
  main().innerHTML = head(`Review: ${r.tracking_no}`, esc(r.summary), `<a class="btn" href="${here('discovery', { r: id })}">Discovery</a> <a class="btn" href="${here('release', { r: id })}">Release</a> <a class="btn" href="${here('requests', { r: id })}">The request</a> <a class="btn" href="${here('review')}">Review</a>`) +
    (r.sample ? `<p>${SAMPLE}</p>` : '') + `<p class="small muted">${esc(o.says)}</p>` +
    kpis([{ label: 'Waiting for a decision', value: `<a href="${here('review', { r: id, f: 'waiting' })}">${num(c.to_review || 0)}</a>`, tone: c.to_review ? 'warn' : 'ok', sub: c.to_review ? 'The request cannot be closed as released' : 'Every item is decided' },
      { label: 'Responsive', value: `<a href="${here('review', { r: id, f: 'responsive' })}">${num(c.responsive || 0)}</a>`, sub: `${num(c.flagged || 0)} flagged for particular care` },
      { label: 'Not responsive', value: `<a href="${here('review', { r: id, f: 'not' })}">${num(c.not_responsive || 0)}</a>`, sub: 'each with its reason' },
      { label: 'Found', value: `<a href="${here('review', { r: id, f: 'all' })}">${num(c.items || 0)}</a>`, sub: c.no_first_look ? `${num(c.no_first_look)} with no first look yet` : 'each has a suggestion or a decision' }]) +
    card('The request', `<p style="white-space:pre-wrap">${esc(r.request_text)}</p>`) +
    card('Found items', `<p>${tab('waiting', 'Waiting', c.to_review || 0)} ${tab('responsive', 'Responsive', c.responsive || 0)} ${tab('flagged', 'Flagged', c.flagged || 0)} ${tab('not', 'Not responsive', c.not_responsive || 0)} ${tab('all', 'All', c.items || 0)}</p>` +
      table(rows, [{ h: 'Item', html: i => `<b>${esc(i.title)}</b>${i.sample ? ' ' + SAMPLE : ''}${i.duplicate_of ? ' ' + pill('Copy of another item', '') : ''}
            <div class="small muted">${esc(SRC[i.source] || i.source)}${i.kind ? `, ${esc(i.kind)}` : ''}${i.from ? `, from ${esc(i.from)}` : ''}${i.at ? `, ${esc(day(i.at))}` : ''}${i.held_by ? `. Held by ${esc(i.held_by)}` : ''}</div>` },
        { h: 'Suggestion (a draft)', html: i => i.suggestion ? `${pill(i.suggestion.responsive, '')} ${madeBy(i.suggestion)} <span class="small muted">${esc(i.suggestion.confidence)} confidence</span> ${flags(i.suggestion.categories)}
            <div class="small">${esc(i.suggestion.reason)}</div>` : '<span class="small muted">No first look yet.</span>' },
        { h: 'Decision', html: i => i.review ? `${pill(i.review.responsive === 'Unsure' ? 'Not yet sure' : i.review.responsive, VERDICT[i.review.responsive])} ${flags(i.review.categories)}
            <div class="small muted">${esc(i.review.by)}, ${esc(day(i.review.at))}${i.review.note ? `. ${esc(i.review.note)}` : ''}</div>` : pill('Waiting', 'warn') },
        { h: '', html: i => live ? `<button class="ghost" data-decide="${esc(i.id)}">${i.review ? 'Change' : 'Decide'}</button>` : '' }],
        { search: true, empty: f === 'waiting' ? 'Nothing is waiting for a decision.' : 'None.' }),
      live && c.no_first_look ? `<button class="ghost" id="look">Suggest a first look (${num(c.no_first_look)})</button>` : '') +
    card('The flags', table(cats, [{ h: 'Flag', v: k => k.label }, { h: 'What it means', v: k => k.says }], { search: false }) +
      `<p class="small muted">A flag is raised by a listed word or by a model's guess. It names no exception and withholds nothing; taking something out, with its reason and a second person's approval, is on the Release screen.
        ${o.flagged_setting === 'policy' ? 'The district lets its AI policy decide whether a flagged item may be shown to a model.' : 'An item that raises a flag is not shown to a model.'}</p>`);

  bind('#look', 'click', (e, b) => { b.disabled = true; askFor(id, 'item'); });
  bind('[data-decide]', 'click', (e, b) => { const i = all.find(x => x.id === b.dataset.decide), base = i.review || (i.suggestion ? { responsive: asDecision(i.suggestion.responsive), categories: i.suggestion.categories } : { responsive: '', categories: [] });
    formDialog(i.title, [{ name: 'responsive', label: 'Is it responsive to the request?', type: 'select', required: true, value: i.review ? base.responsive : '', blank: 'Choose',
          options: [{ value: 'Responsive', label: 'Responsive' }, { value: 'Not responsive', label: 'Not responsive' }, { value: 'Unsure', label: 'Not yet sure' }] },
        ...cats.map(k => ({ name: `c_${k.key}`, label: k.label, type: 'select', value: (base.categories || []).includes(k.key) ? 'yes' : 'no', options: [{ value: 'no', label: 'No' }, { value: 'yes', label: 'Yes' }] })),
        { name: 'note', label: 'Why (needed when it is not responsive)', type: 'textarea', full: true, value: i.review?.note || '' }], 'Record',
      v => act('pir_review_items', { p_founds: [i.id], p_responsive: v.responsive, p_categories: cats.filter(k => v[`c_${k.key}`] === 'yes').map(k => k.key), p_note: v.note || null }, 'Recorded under your name.'),
      `${i.suggestion ? `Suggested: ${esc(i.suggestion.responsive.toLowerCase())}, by ${i.suggestion.made_by === 'model' ? 'a model' : 'keyword rules'}. ${esc(i.suggestion.reason)} ` : ''}The decision is yours and is kept under your name. The flags start where the suggestion put them; change any that are wrong.`); });
}

const pages = {
  async 'Review'() {
    const p = qp();
    if (p.get('r')) return requestReview(p.get('r'));
    const o = await soft(rpc('pir_review_overview'), null);
    if (!o) return noRole();
    const c = o.counts || {}, f = p.get('f'), rows = (o.requests || []).filter(r => f === 'waiting' ? r.to_review > 0 : f === 'done' ? r.to_review === 0 : true);
    const WHO = { rules: 'Keyword rules', model: 'Models' };
    main().innerHTML = head('Review', 'What was found for each open request, and what a person has decided about it.') + `<p class="small muted">${esc(o.says)}</p>` +
      kpis([{ label: 'Requests with found items', value: `<a href="${here('review')}">${num(c.requests || 0)}</a>` },
        { label: 'Requests waiting on a decision', value: `<a href="${here('review', { f: 'waiting' })}">${num(c.waiting || 0)}</a>`, tone: c.waiting ? 'warn' : '', sub: `${plural(c.to_review || 0, 'item', 'items')} to decide` },
        { label: 'Requests fully decided', value: `<a href="${here('review', { f: 'done' })}">${num(c.done || 0)}</a>`, tone: c.done ? 'ok' : '' },
        { label: 'Responsive items flagged', value: num(c.flagged || 0), sub: 'for particular care before release' }]) +
      card(f === 'waiting' ? 'Requests waiting on a decision' : f === 'done' ? 'Requests fully decided' : 'Requests with found items',
        table(rows, [{ h: 'Request', html: r => `<a href="${here('review', { r: r.id })}"><b>${esc(r.tracking_no)}</b></a>${r.sample ? ' ' + SAMPLE : ''}<div class="small muted">${esc(r.summary)}</div>` },
          { h: 'To decide', html: r => r.to_review ? `<a href="${here('review', { r: r.id, f: 'waiting' })}">${num(r.to_review)}</a> of ${num(r.items)}` : pill('All decided', 'ok') },
          { h: 'Responsive', html: r => `${num(r.responsive)}${r.flagged ? `<div class="small muted">${num(r.flagged)} flagged</div>` : ''}` }, { h: 'Not responsive', v: r => num(r.not_responsive) },
          { h: 'District\'s next date', v: r => r.next_date ? day(r.next_date) : '' }], { empty: 'No open request has found items.', search: true })) +
      card('How the suggestions have held up', table(o.suggestions || [], [{ h: 'Made by', v: s => WHO[s.made_by] || s.made_by }, { h: 'Kept as suggested', v: s => num(s.kept) },
          { h: 'Changed by a person', v: s => num(s.changed) }, { h: 'Set aside', v: s => num(s.set_aside) }, { h: 'Waiting', v: s => num(s.waiting) }], { search: false, empty: 'No suggestion has been made.' }) +
        '<p class="small muted">Counted from this district\'s own decisions. It measures the suggestions, not the people.</p>');
  },
};
export default pages;
