// The family portal: asking for another campus (0374). The district's own rules come first; the answer and its reason come
// back here; nobody moves until the adult who asked says yes. An adult sees only the requests they sent themselves.
import { partFailed } from './parts.js';
const SAID = { Asked: ['Sent. The district is reading it', 'warn'], Offered: ['A place is offered', 'ok'], 'Not approved': ['Not approved', 'bad'], Accepted: ['You said yes', 'ok'], Declined: ['You said no', ''], Withdrawn: ['Taken back', ''],
  Expired: ['The day to answer has passed', 'bad'], Moved: ['Your student has moved', 'ok'], Stopped: ['Contact the campus office', 'bad'] };

export async function transferCard(box, { rpc, esc, day, pill, toast }) {
  if (!box) return;
  let r; try { r = await rpc('my_transfers'); } catch (e) { return partFailed(box, e, () => transferCard(box, { rpc, esc, day, pill, toast }), 'Asking for another campus'); }
  const reqs = r?.requests || [], kids = r?.students || [];
  if (!r?.allowed || (!reqs.length && !(r.open && kids.length))) { if (box.querySelector?.('[data-redo]')) box.innerHTML = ''; return; }
  const again = () => transferCard(box, { rpc, esc, day, pill, toast });
  const send = async (fn, params, said) => { try { const x = await rpc(fn, params); if (x.allowed === false) return toast(x.reason, 'bad'); toast(said(x), 'ok'); again(); } catch (e) { toast(e.message, 'bad'); } };
  const busy = kids.length && kids.every(k => reqs.some(q => q.student === k.name && ['Asked', 'Offered', 'Accepted'].includes(q.status)));
  box.innerHTML = `<section class="card famcard"><div class="cardhead"><h2>Asking for another campus</h2></div>
    ${reqs.map(q => { const [t, tone] = SAID[q.status] || [q.status, '']; return `<div class="gradeclass"><h3>${esc(q.student)} <span class="small muted">to <span data-own>${esc(q.to)}, ${esc(q.year)}</span></span> ${pill(t, tone)}</h3>
      ${q.decision ? `<p class="small">${esc(q.decision)}</p>` : ''}${q.starts_on && ['Offered', 'Accepted'].includes(q.status) ? `<p class="small">First day at the new campus: ${esc(day(q.starts_on))}.${q.status === 'Offered' && q.answer_by ? ` Answer by ${esc(day(q.answer_by))}.` : ''}</p>` : ''}
      ${q.status === 'Offered' ? `<p><button class="primary" data-yes="${esc(q.id)}">Yes, move ${esc(q.student)}</button> <button class="ghost" data-no="${esc(q.id)}">No, stay where we are</button></p>` : ''}
      ${['Asked', 'Accepted'].includes(q.status) ? `<p><button class="linkbtn" data-back="${esc(q.id)}">Take this request back</button></p>` : ''}</div>`; }).join('')}
    ${r.open && kids.length && !busy ? `<details><summary>Ask for another campus</summary><h3>The district’s rules</h3><p class="small rules">${esc(r.rules).replace(/\n/g, '<br>')}</p>
      <form class="grid2" id="tform"><label>Student<select name="s" required>${kids.map(k => `<option value="${esc(k.id)}">${esc(k.name)}</option>`).join('')}</select></label>
        <label>School year<select name="y" required>${(r.years || []).map(y => `<option value="${esc(y.id)}">${esc(y.name)}</option>`).join('')}</select></label>
        <label class="full">Campus you are asking for<select name="c" required>${(r.campuses || []).map(c => `<option value="${esc(c.id)}">${esc(c.name)}</option>`).join('')}</select></label>
        <label class="full">Why you are asking<textarea name="w" rows="4" required></textarea></label>
        <p class="full small muted">Only the people who decide can open what you write, and each opening is recorded. It is not shown to anyone else on this student’s account. Nothing changes until you say yes to an offer.</p>
        <div class="full formactions"><button class="primary">Send the request</button></div></form></details>` : ''}</section>`;
  box.querySelector('#tform')?.addEventListener('submit', e => { e.preventDefault(); const f = Object.fromEntries(new FormData(e.target).entries());
    send('ask_transfer', { p_student: f.s, p_campus: f.c, p_year: f.y, p_reason: f.w }, () => 'Sent. The answer comes back here.'); });
  const on = (a, fn) => box.querySelectorAll(`[data-${a}]`).forEach(b => b.addEventListener('click', () => fn(b.dataset[a])));
  on('yes', id => send('answer_transfer', { p_id: id, p_accept: true }, x => x.status === 'Moved' ? 'Done. The enrollment has moved.' : `Done. The move happens on ${day(x.starts_on)}.`));
  on('no', id => send('answer_transfer', { p_id: id, p_accept: false }, () => 'The district is told.'));
  on('back', id => send('withdraw_transfer', { p_id: id }, () => 'Taken back.'));
}
