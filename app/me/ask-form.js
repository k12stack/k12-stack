// One short form for anything a person can ask for: time off, a repair, tech help, a bus, a purchase. The questions are the
// stack's own (my_processes, Core 0211), so nothing about any one of them is written here. Pressing Send runs the stack's
// checks first. When they all pass it goes; when one needs a second look the form says why and waits for Send again; when one
// stops it, nothing is sent. What a person typed stays on the form if the server doesn't answer.
import { rpc, esc, openDialog, closeDialog, loadWords, rec, working } from '../ui.js';
import { track, whoHas } from '../progress.js';

const CLOCK = new Set(['leaves', 'returns']);   // asked for in words ("9:00 AM"); a clock field fills them in
const clock = v => { const [h, m] = String(v).split(':').map(Number); return `${h % 12 || 12}:${String(m).padStart(2, '0')} ${h < 12 ? 'AM' : 'PM'}`; };
const today = () => { const d = new Date(); return `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}-${String(d.getDate()).padStart(2, '0')}`; };
const strip = s => String(s || '').replace(/ \((demo|synthetic)\)/g, '');

function field(x, choices, known) {
  const v = known[x.key] ?? '', need = x.optional ? '' : ' required aria-required="true"', id = `ask-${x.key}`;
  const input = x.kind === 'choice' ? `<select id="${id}" name="${esc(x.key)}"${need}>${choices.length === 1 && !x.optional ? '' : '<option value="">Choose one</option>'}${choices.map(c => `<option value="${esc(c.value)}"${String(c.value) === String(v) ? ' selected' : ''}>${esc(strip(c.label))}</option>`).join('')}</select>`
    : CLOCK.has(x.key) ? `<input id="${id}" name="${esc(x.key)}" type="time"${need}>`
    : x.kind === 'date' ? `<input id="${id}" name="${esc(x.key)}" type="date" min="${today()}" value="${esc(v)}"${need}>`
    : x.kind === 'number' ? `<input id="${id}" name="${esc(x.key)}" type="text" inputmode="decimal" value="${esc(v)}"${need}>`
    : `<input id="${id}" name="${esc(x.key)}" type="text" maxlength="200" value="${esc(v)}"${need}>`;
  return `<label class="full" for="${id}">${esc(x.kind === 'choice' || CLOCK.has(x.key) || x.key === 'room' ? x.label : x.ask)}${input}</label>`;
}
/** The facts on the form, as the stack reads them. */
export function factsOf(proc, form) {
  const f = {};
  for (const x of proc.facts) { const v = String(form.elements[x.key]?.value ?? '').trim(); if (!v) continue;
    f[x.key] = CLOCK.has(x.key) && /^\d{2}:\d{2}/.test(v) ? clock(v) : x.kind === 'number' ? v.replace(/[$,\s]/g, '') : v; }
  return f;
}

/** Opens the form. known: what is already known (their own room, or the room from the last request; from: which). photo: 'on' when a photo may go with it,
 *  'off' where it would but the demo takes nobody's files (0548). sent(): after
 *  it was sent, so the page can show it. */
export async function askForm(proc, { title = proc.title, known = {}, from = 'last', photo = '', sent = () => {} } = {}) {
  const steps = { d: null };
  openDialog(title, '<p class="loading" role="status">Getting the form…</p>', d => { steps.d = d; });
  const d = steps.d, here = () => d.open && d.querySelector('[data-ask]')?.dataset.ask !== undefined;
  const body = d.querySelector('.dlgbody'); body.insertAdjacentHTML('afterbegin', '<span data-ask hidden></span>');
  const choices = {};
  try {
    await Promise.all(proc.facts.filter(x => x.kind === 'choice').map(async x => {
      choices[x.key] = (await rpc('process_step', { p_key: proc.key, p_op: 'choices', p_args: { fact: x.key } })).answer || []; }));
  } catch (e) {
    if (!here()) return;
    body.innerHTML = `<span data-ask hidden></span><div class="notice problem" role="alert"><p>${esc(loadWords(e))}</p><button type="button" class="ghost" id="ask-again">Try again</button></div>`;
    d.querySelector('#ask-again').addEventListener('click', () => askForm(proc, { title, known, from, photo, sent })); return;
  }
  if (!here()) return;
  // Their campus, where they have one and nothing else says the place (0770)
  if (!known.location_key && proc.facts.some(x => x.key === 'room')) { const c = (choices.location_key || []).filter(c => c.mine); if (c.length === 1) { known = { ...known, location_key: c[0].value }; from = 'campus'; } }
  const must = proc.facts.filter(x => !x.optional), may = proc.facts.filter(x => x.optional && (x.kind !== 'choice' || choices[x.key]?.length));
  const filled = proc.facts.some(x => known[x.key]);
  body.innerHTML = `<span data-ask hidden></span><form class="grid2 me-form" id="askform" novalidate>
    ${must.map(x => field(x, choices[x.key] || [], known)).join('')}
    ${photo === 'on' ? '<label class="full" for="ask-photo">Photo (optional)<input id="ask-photo" name="photo_" type="file" accept="image/*"></label>' : photo === 'off' ? '<p class="full small muted" id="ask-photo-off">You can add a photo in your own district. Photos are off in the demo, because everybody shares it.</p>' : ''}
    ${may.length ? `<details class="full me-more"><summary>Add more (optional)</summary><div class="grid2">${may.map(x => field(x, choices[x.key] || [], known)).join('')}</div></details>` : ''}
    ${filled ? `<p class="full small muted">${from === 'mine' ? 'This is your own room.' : from === 'campus' ? 'This is your campus.' : 'The place is from your last request.'} Change it if this is somewhere else.</p>` : ''}
    <div class="full" id="ask-said" aria-live="polite"></div>
    <div class="full me-cardact"><button type="submit" class="primary" id="ask-send">Send</button><button type="button" class="ghost" id="ask-no">Cancel</button></div></form>`;
  const form = d.querySelector('#askform'), said = d.querySelector('#ask-said'), send = d.querySelector('#ask-send');
  let looked = '';   // the answers whose checks the person has already read
  const tell = html => { said.innerHTML = html; said.scrollIntoView?.({ block: 'nearest' }); };
  const wants = names => { tell(`<div class="notice problem" role="alert"><p>${esc(names.length > 1 ? `Still needed: ${names.map(k => proc.facts.find(x => x.key === k)?.label || k).join(', ')}.` : `Still needed: ${proc.facts.find(x => x.key === names[0])?.label || names[0]}.`)}</p></div>`);
    form.elements[names[0]]?.setAttribute('aria-invalid', 'true'); form.elements[names[0]]?.focus(); };
  form.addEventListener('input', e => { e.target.removeAttribute('aria-invalid'); if (looked) { looked = ''; send.textContent = 'Send'; said.innerHTML = ''; } });
  d.querySelector('#ask-no').addEventListener('click', closeDialog);
  form.addEventListener('submit', e => { e.preventDefault(); if (send.disabled) return; working(send, go()); });

  async function go() {
    const facts = factsOf(proc, form), miss = must.filter(x => !facts[x.key]).map(x => x.key);
    if (miss.length) return wants(miss);
    send.disabled = true; const words = send.textContent; send.textContent = 'Sending…';
    try {
      if (looked !== JSON.stringify(facts)) {
        const p = (await rpc('process_step', { p_key: proc.key, p_op: 'preview', p_args: { facts } })).answer || {};
        const open = (p.missing || []).filter(k => proc.facts.some(x => x.key === k)); if (open.length) { send.textContent = words; return wants(open); }
        const r = p.review?.rec;
        if (r && r.tone !== 'ok') {
          const stop = r.tone === 'bad';
          tell(rec(r, stop ? 'It can\'t be sent like this' : 'Before you send'));
          looked = stop ? '' : JSON.stringify(facts); send.textContent = stop ? 'Send' : 'Send it anyway'; return;
        }
      }
      const r = await rpc('process_step', { p_key: proc.key, p_op: 'submit', p_args: { facts, said: facts.title || facts.purpose || title } });
      if (r?.allowed === false && !r.id) { send.textContent = 'Send'; looked = ''; return tell(`<div class="notice problem" role="alert"><p>It wasn't sent. ${esc(r.reason || r.note || '')}</p></div>`); }
      await done(r, form.elements.photo_?.files?.[0]);
    } catch (e) { send.textContent = words; tell(`<div class="notice problem" role="alert"><p>${esc(loadWords(e))} What you typed is still here.</p></div>`); }
    finally { send.disabled = false; }
  }
  async function done(r, file) {
    body.innerHTML = `<span data-ask hidden></span><div class="me-sent" role="status"><p><b>Sent.</b> You can see where it stands under Requests.</p><div id="ask-track"></div><p id="ask-photo-said" class="small"></p></div>
      <div class="me-cardact"><button type="button" class="primary" id="ask-done">Done</button></div>`;
    const b = d.querySelector('#ask-done'); b.addEventListener('click', closeDialog); b.focus();
    if (file) { const at = d.querySelector('#ask-photo-said'), put = async () => { at.textContent = 'Adding your photo…'; const ok = await (await import('../photo-up.js')).addPhoto(String(r.id), file);
      if (ok === true) at.textContent = 'Your photo is with it.'; else { at.innerHTML = `${esc(ok)} <button type="button" class="ghost sm">Try the photo again</button>`; at.querySelector('button').addEventListener('click', put); } }; await put(); }
    const item = await Promise.resolve(sent(r)).catch(() => null);
    if (item && d.open && d.querySelector('#ask-track')) d.querySelector('#ask-track').innerHTML = `${track(item)}<p class="track-who">${esc(whoHas(item))}</p>`;
  }
}
