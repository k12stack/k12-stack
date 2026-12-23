// The App's Dashboard (docs/design/goal-dashboards.md): the person's goals, and the measures under each. The App
// computes no number: my_measures(), my_measure() and goals_board() answer (Core 0380). Which measures show is the
// person's own choice, kept in Core. A goal or a target is the district's, set by its Director, chief or superintendent.
import { $, esc, rpc, toast, day, openDialog, closeDialog } from '../ui.js';

const strip = s => String(s || '').replace(/ \(synthetic\)| \(demo\)/g, '');
const ICON = {
  ok: '<svg viewBox="0 0 16 16" aria-hidden="true"><path d="m3 8.5 3.2 3.2L13 5" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/></svg>',
  up: '<svg viewBox="0 0 16 16" aria-hidden="true"><path d="M8 13V3.5M3.8 7.5 8 3.3l4.2 4.2" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/></svg>',
  aim: '<svg viewBox="0 0 16 16" aria-hidden="true"><circle cx="8" cy="8" r="5.5" fill="none" stroke="currentColor" stroke-width="2"/><circle cx="8" cy="8" r="1.6" fill="currentColor"/></svg>',
  bad: '<svg viewBox="0 0 16 16" aria-hidden="true"><path d="M8 3v6" stroke="currentColor" stroke-width="2.2" stroke-linecap="round"/><circle cx="8" cy="12.4" r="1.3" fill="currentColor"/></svg>' };

/** The word beside a number, so its color never stands alone. Said about the work, never about the person. */
export function standing(x) {
  if (!x.has) return null;
  if (x.met === true) return ['ok', 'ok', 'At target'];
  if (x.tone === 'bad') return ['bad', 'bad', 'Needs attention'];
  if (x.met === false) return x.move === 'better' ? ['go', 'up', 'Getting closer'] : ['go', 'aim', 'Not at target yet'];
  if (x.move === 'better') return ['ok', 'up', 'Better'];
  if (x.tone === 'ok') return ['ok', 'ok', 'Caught up'];
  return null;
}
const chip = x => { const s = standing(x); return s ? `<span class="me-chip ${s[0]}">${ICON[s[1]]}${esc(s[2])}</span>` : ''; };
const meter = x => x.has && x.progress != null && x.target ? `<span class="me-meter${x.met ? ' ok' : ''}" role="img" aria-label="Target ${esc(x.target)}"><i style="width:${Math.max(2, Math.round(x.progress * 100))}%"></i></span>` : '';
// A screen the person may open; a total from another office's records has no button.
const opens = (me, link) => { const app = String(link || '').split('/')[1]; return !app ? null : app === 'me' ? '/me' : app === 'core' || app === 'campus' || (me?.apps || []).includes(app) ? '/' + link : null; };

/** Measures under their goals, in the order the person's measures come. */
export function byGoal(m) {
  const shown = (m.items || []).filter(x => x.shown), seen = [];
  for (const x of shown) if (!seen.includes(x.goal)) seen.push(x.goal);
  return seen.map(k => ({ goal: (m.goals || []).find(g => g.key === k) || { key: k, title: '' }, items: shown.filter(x => x.goal === k) }));
}

export async function dashboard(state, shell) {
  if (state.goals) return goalsView(state, shell);
  // The thank-yous are extra: if they fail to load, the Dashboard still opens.
  const thanks = state.edit ? null : rpc('my_thanks').catch(() => null);
  let m; try { m = await rpc('my_measures'); } catch (e) { $('#pane').innerHTML = `<div class="notice">${esc(e.message)}</div>`; return; }
  if (m.allowed === false) { $('#pane').innerHTML = `<div class="notice">${esc(m.reason)}</div>`; return; }
  const all = Array.isArray(m.items) ? m.items : [], shown = all.filter(x => x.shown), max = Number(m.max) || 12, groups = byGoal(m), about = all.find(x => x.id === m.focus?.id)?.label;
  const th = await thanks, got = th?.allowed && Array.isArray(th.received) ? th.received : [], team = th?.allowed && Array.isArray(th.people) ? th.people : [];
  const note = t => `<blockquote class="me-thanks"><p>${esc(t.about)}</p><footer>${esc(strip(t.from))}${t.title ? ', ' + esc(strip(t.title)) : ''} · ${esc(day(t.on))}</footer></blockquote>`;
  const tile = x => `<button type="button" class="me-tile" data-measure="${esc(x.id)}"><span class="me-tl">${esc(x.label)}</span>${x.who ? `<span class="me-who">${esc(strip(x.who))}</span>` : '<span class="me-who">Yours</span>'}
      <b class="${x.has ? '' : 'none'}">${esc(x.value)}</b>${meter(x)}${x.target && x.has ? `<span class="me-aim">Target ${esc(x.target)}</span>` : ''}${chip(x)}
      <span class="me-note">${esc(x.has ? x.change || '' : x.waiting || '')}</span></button>`;
  $('#pane').innerHTML = `
    ${(m.unavailable || []).length ? `<div class="notice">Not shown right now: ${esc(m.unavailable.map(u => u.label).join('; '))}.</div>` : ''}
    ${state.edit ? `<div class="me-row me-dashhead"><span class="small muted">Choose up to ${max}. Your choice is saved to your account. Take them all off to go back to the starting set.</span>
        <button type="button" class="ghost sm" id="customize">Done</button></div>
        ${all.map(x => `<div class="me-row"><span><b>${esc(x.label)}</b><span class="small muted"> · ${esc(x.who ? strip(x.who) : 'Yours')}</span></span>
          <button type="button" class="ghost sm" data-pick="${esc(x.id)}" aria-pressed="${!!x.shown}">${x.shown ? 'Remove' : 'Add'}</button></div>`).join('')}`
    : `<div class="me-lead"><h2>${esc(m.says || '')}</h2>
        ${m.focus?.text ? `<button type="button" class="me-focus" data-measure="${esc(m.focus.id)}"><span>A good next step${about ? ': ' + esc(about) : ''}</span><b>${esc(strip(m.focus.text))}</b></button>` : ''}</div>
      ${got.length ? `<section class="me-thankbox"><h3 class="me-gh">Thank you</h3>${note(got[0])}${got.length > 1 ? `<details><summary>Earlier thank-yous (${got.length - 1})</summary>${got.slice(1).map(note).join('')}</details>` : ''}</section>` : ''}
      <div class="me-goals">${groups.map(({ goal, items }) => `<section class="me-goal${items.length > 1 ? ' many' : ''}"><h3>${esc(goal.title)}</h3>${goal.serves ? `<p class="small muted">Helps carry out: ${esc(goal.serves)}</p>` : ''}
        <div class="me-tiles">${items.map(tile).join('')}</div></section>`).join('')}</div>
      <p class="small muted me-private">${esc(m.private || '')}</p>
      <div class="me-picks">${all.length ? '<button type="button" class="ghost" id="customize">Choose my measures</button>' : ''}
        <button type="button" class="ghost" id="goals">${m.can_set_goals ? 'Goals and targets' : 'All the district\'s goals'}</button>
        ${team.length ? '<button type="button" class="ghost" id="thank">Thank someone</button>' : ''}</div>`}`;
  $('#thank')?.addEventListener('click', () => thankSomeone(team));
  $('#customize')?.addEventListener('click', () => { state.edit = !state.edit; shell(); });
  $('#goals')?.addEventListener('click', () => { state.goals = true; shell(); });
  document.querySelectorAll('[data-measure]').forEach(b => b.addEventListener('click', () => detail(b.dataset.measure, state, shell)));
  document.querySelectorAll('[data-pick]').forEach(b => b.addEventListener('click', async () => {
    const ids = shown.map(x => x.id), id = b.dataset.pick, next = ids.includes(id) ? ids.filter(x => x !== id) : [...ids, id];
    let r; try { r = await rpc('save_my_measures', { p_ids: next }); } catch (e) { return toast(e.message, 'bad'); }
    if (r?.allowed === false) toast(r.reason, 'bad');
    shell();
  }));
}

/** A signed thank-you to one person on the leader's own team (Core 0384). The person writes it; nothing sends one by itself. */
function thankSomeone(team) {
  openDialog('Thank someone', `<p class="small muted">It shows on their Dashboard with your name. Nobody else sees it.</p><form id="thform" class="me-form">
    <label for="thp">Who</label><select id="thp" required><option value="">Choose a person</option>${team.map(p => `<option value="${esc(p.id)}">${esc(strip(p.name))}${p.title ? ', ' + esc(strip(p.title)) : ''}</option>`).join('')}</select>
    <label for="tha">What they did</label><textarea id="tha" rows="3" minlength="10" maxlength="280" required placeholder="You had the gym leak fixed before first bell."></textarea>
    <p class="small muted">One thing they did, in a sentence. Leave out students' names.</p>
    <div class="me-cardact"><button type="submit" class="primary">Send the thank-you</button></div></form>`, d => d.querySelector('#thform').addEventListener('submit', async e => { e.preventDefault();
    let r; try { r = await rpc('send_thanks', { p_person: $('#thp').value, p_about: $('#tha').value }); } catch (x) { return toast(x.message, 'bad'); }
    if (r?.allowed === false) return toast(r.reason, 'bad'); closeDialog(); toast('Sent.'); }));
}

/** Six four-week bars, the latest in the brand color, with the target as a dashed line. */
export function bars(points, target, kind) {
  const vals = points.map(p => p.value == null ? null : Number(p.value)), top = Math.max(kind === 'share' ? 100 : 1, ...vals.filter(v => v != null), Number(target) || 0);
  if (vals.filter(v => v != null).length < 2) return '';
  const W = 320, H = 130, base = 106, room = 84, slot = W / points.length, y = v => base - (v / top) * room;
  const short = d => new Date(d + 'T12:00:00').toLocaleDateString('en-US', { month: 'short', day: 'numeric' });
  return `<figure class="me-bars"><svg viewBox="0 0 ${W} ${H}" role="img" aria-label="${esc(points.map(p => `${short(p.from)}: ${p.value == null ? 'nothing to count' : p.says}`).join('. '))}">
    <line x1="0" x2="${W}" y1="${base}" y2="${base}" class="ax"/>
    ${points.map((p, i) => { const x = i * slot + (slot - 24) / 2, v = vals[i], last = i === points.length - 1, h = v == null ? 0 : Math.max(2, base - y(v));
      return `<g><title>${esc(short(p.from))} to ${esc(short(p.to))}: ${esc(p.value == null ? 'nothing to count' : p.says)}</title><rect x="${i * slot}" y="0" width="${slot}" height="${base}" fill="transparent"/>
        ${h ? `<path class="${last ? 'now' : 'was'}" d="M${x} ${base}V${base - h + Math.min(4, h)}q0 -${Math.min(4, h)} ${Math.min(4, h)} -${Math.min(4, h)}h${24 - 2 * Math.min(4, h)}q${Math.min(4, h)} 0 ${Math.min(4, h)} ${Math.min(4, h)}V${base}Z"/>` : ''}
        ${last && h ? `<text x="${x + 12}" y="${base - h - 6}" text-anchor="middle" class="val">${esc(p.says)}</text>` : ''}
        <text x="${x + 12}" y="${H - 6}" text-anchor="middle">${esc(short(p.from))}</text></g>`; }).join('')}
    ${Number(target) > 0 ? `<line x1="0" x2="${W}" y1="${y(Number(target))}" y2="${y(Number(target))}" class="tg"/>` : ''}</svg>
    <figcaption class="small muted">Each bar is four weeks.${Number(target) > 0 ? ' The dashed line is the target.' : ''}</figcaption>
    <details><summary>See the numbers</summary><table><tbody>${points.map(p => `<tr><th scope="row">${esc(short(p.from))} to ${esc(short(p.to))}</th><td>${esc(p.value == null ? 'Nothing to count' : p.says)}</td></tr>`).join('')}</tbody></table></details></figure>`;
}

async function detail(id, state, shell) {
  let r; try { r = await rpc('my_measure', { p_id: id }); } catch (e) { return toast(e.message, 'bad'); }
  if (r?.allowed === false) return toast(r.reason, 'bad');
  const x = r.item, g = r.goal || {}, href = opens(state.me, x.link);
  openDialog(x.label, `<p class="small muted">${esc(x.who ? strip(x.who) : 'Your own work')}</p>
    <p class="me-big"><b>${esc(x.value)}</b> ${chip(x)}</p>${meter(x)}
    ${x.change ? `<p>${esc(x.change)}</p>` : ''}${!x.has ? `<p>${esc(x.waiting || '')}</p>` : ''}
    ${x.next ? `<p class="me-next"><span>A good next step</span><b>${esc(strip(x.next))}</b></p>` : ''}
    ${(r.points || []).length ? bars(r.points, x.better === 'none' ? null : x.target_num, x.kind) : ''}
    <dl class="facts">
      ${g.title ? `<div><dt>The goal it serves</dt><dd>${esc(g.title)}${g.serves ? `<br><span class="small muted">Helps carry out: ${esc(g.serves)}</span>` : ''}${g.owner ? `<br><span class="small muted">Led by ${esc(strip(g.owner))}</span>` : ''}</dd></div>` : ''}
      ${r.feeds ? `<div><dt>What your work adds to</dt><dd>${esc(r.feeds)}</dd></div>` : ''}
      ${x.aim ? `<div><dt>What to aim for</dt><dd>${esc(x.aim)}${r.target_note ? `<br><span class="small muted">${esc(r.target_note)}</span>` : ''}${r.target_by ? `<br><span class="small muted">Set by ${esc(strip(r.target_by))}${r.target_on ? ', ' + esc(day(r.target_on)) : ''}</span>` : ''}</dd></div>` : ''}
      <div><dt>How it is counted</dt><dd>${esc(x.counts)}${r.partly ? ` ${esc(r.partly)}` : ''}</dd></div>
      ${r.published ? `<div><dt>For comparison: ${esc(r.published.says)}</dt><dd>${esc(r.published.basis)} <a href="${esc(r.published.url)}" target="_blank" rel="noopener">Read the report</a>. It is not a target.</dd></div>` : ''}
    </dl><p class="small muted">${esc(r.private || '')}</p>
    ${href ? `<div class="me-cardact"><a class="me-go" href="${esc(href)}">${href === '/me' ? 'Open my to-dos' : 'Open the records'}</a></div>` : ''}`,
    d => d.querySelector('a.me-go')?.addEventListener('click', e => { if (href !== '/me') return; e.preventDefault(); closeDialog(); state.tab = 'todo'; shell(); }));
}

// ---------- Goals and targets: read by all staff; set by the Director of the department, its chief or the superintendent ----------
async function goalsView(state, shell) {
  let b; try { b = await rpc('goals_board'); } catch (e) { $('#pane').innerHTML = `<div class="notice">${esc(e.message)}</div>`; return; }
  if (b.allowed === false) { $('#pane').innerHTML = `<div class="notice">${esc(b.reason)}</div>`; return; }
  const goals = [...b.goals].sort((x, y) => (y.can_set ? 1 : 0) - (x.can_set ? 1 : 0)), any = goals.some(g => g.can_set);
  $('#pane').innerHTML = `<div class="me-row me-dashhead"><h2 class="me-gh">Goals and targets</h2><button type="button" class="ghost sm" id="back">Back to my Dashboard</button></div>
    <p class="small muted">${any ? 'You set the goals and targets of the work you lead. A goal marked Suggested is a starting point until you save it in your own words.' : 'What each department is working toward. No one\'s own numbers are here.'}</p>
    ${goals.map(g => `<details class="me-gcard" ${g.can_set && any ? 'open' : ''}><summary><span><b>${esc(g.title)}</b><span class="small muted">${esc(g.stack || '')}${g.serves_name ? ' · helps carry out ' + esc(g.serves_name) : ''}${g.owner_name ? ' · led by ' + esc(strip(g.owner_name)) : ''}</span></span>${g.suggested ? '<span class="me-chip go">Suggested</span>' : ''}</summary>
      ${g.can_set ? `<p><button type="button" class="ghost sm" data-goal="${esc(g.key)}">${g.suggested ? 'Make it ours' : 'Change this goal'}</button></p>` : ''}
      ${g.measures.map(x => `<div class="me-row"><span><b>${esc(x.label)}</b><span class="small muted"> · ${x.scope === 'me' ? 'each person\'s own' : 'total'}${x.used === false ? ' · left out' : ''}</span>
          <span class="me-note">${esc(x.target_says ? 'Target ' + x.target_says + (x.note ? '. ' + x.note : '') : x.plan_sets ? 'The improvement plan sets the target.' : x.rule || (x.better === 'none' ? 'A count for information, with no target.' : 'No target yet. People aim to beat their last four weeks.'))}</span></span>
          ${g.can_set && x.better !== 'none' && !x.plan_sets ? `<button type="button" class="ghost sm" data-target="${esc(x.id)}">${x.target == null ? 'Set a target' : 'Change'}</button>` : ''}</div>`).join('')}</details>`).join('')}`;
  $('#back').addEventListener('click', () => { state.goals = false; shell(); });
  const saved = async call => { let r; try { r = await call; } catch (e) { return toast(e.message, 'bad'); }
    if (r?.allowed === false) return toast(r.reason, 'bad'); closeDialog(); toast('Saved.'); shell(); };
  const pick = (id, label, list, now, none) => `<label for="${id}">${label}</label><select id="${id}"><option value="">${none}</option>${list.map(o => `<option value="${esc(o.id)}" ${o.id === now ? 'selected' : ''}>${esc(strip(o.name))}</option>`).join('')}</select>`;
  document.querySelectorAll('[data-goal]').forEach(x => x.addEventListener('click', () => { const g = goals.find(y => y.key === x.dataset.goal);
    openDialog('The goal', `<form id="gform" class="me-form"><label for="gt">In your own words</label><input id="gt" maxlength="160" required value="${esc(g.title)}">
      ${pick('gs', 'The district priority it carries out', b.priorities || [], g.serves, 'None chosen')}${pick('go', 'Who leads it', b.people || [], g.owner, 'No one named')}
      <div class="me-cardact"><button type="submit" class="primary">Save the goal</button></div></form>`, d => d.querySelector('#gform').addEventListener('submit', e => { e.preventDefault();
        saved(rpc('save_goal', { p_goal: g.key, p_fields: { title: $('#gt').value, serves: $('#gs').value, owner: $('#go').value } })); })); }));
  document.querySelectorAll('[data-target]').forEach(b2 => b2.addEventListener('click', () => { const x = goals.flatMap(g => g.measures).find(y => y.id === b2.dataset.target);
    const unit = x.kind === 'share' ? 'percent' : x.kind === 'days' ? 'days' : x.kind === 'money' ? 'dollars' : 'number';
    openDialog(x.label, `<p class="small muted">${esc(x.counts)}</p>${x.rule ? `<div class="notice">${esc(x.rule)}</div>` : ''}
      ${x.published ? `<p class="small">For comparison: ${esc(x.published)}. ${esc(x.published_basis)} <a href="${esc(x.published_url)}" target="_blank" rel="noopener">Read the report</a>.</p>` : ''}
      <form id="tform" class="me-form"><label for="tn">${x.better === 'up' ? 'At least' : 'At most'} (${unit})</label><input id="tn" type="number" inputmode="decimal" min="0" step="any" value="${x.target ?? ''}">
      <label for="tw">Why this number (people see this)</label><input id="tw" maxlength="200" value="${esc(x.note || '')}">
      ${x.always ? '' : `<label for="tu">Does the district use this measure?</label><select id="tu"><option value="yes">Yes, people can see it</option><option value="no" ${x.used === false ? 'selected' : ''}>No, leave it out for everyone</option></select>`}
      <p class="small muted">Leave the number empty for no target. A person's own number is never red, whatever the target.</p>
      <div class="me-cardact"><button type="submit" class="primary">Save</button></div></form>`, d => d.querySelector('#tform').addEventListener('submit', e => { e.preventDefault(); const n = $('#tn').value.trim();
        saved(rpc('save_measure_target', { p_measure: x.id, p_target: n === '' ? null : Number(n), p_note: $('#tw').value, p_used: $('#tu')?.value !== 'no' })); })); }));
}
