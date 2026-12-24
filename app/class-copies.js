// A copy of a Google or Microsoft file for each student (0688): the teacher's window, the line on the grading desk, and the student's own
// copy. The server function class-copies talks to Google and Microsoft; this file only asks it, and only after the database says the district
// has it on. The iPhone app has the same (ClassCopies.swift, ClassCopiesViews.swift).
import { esc, rpc, toast, openDialog, when } from './ui.js';
import { callFunction } from './cloud.js';

const list = v => Array.isArray(v) ? v : [];
const nameOf = p => p === 'microsoft_files' ? 'Microsoft' : 'Google';
const go = (what, body) => callFunction('class-copies', `?do=${what}`, body);
const out = (url, words) => `<a class="btn ghost" href="${esc(url)}" target="_blank" rel="noopener noreferrer">${esc(words)}</a>`;

/** How far it is, in words */
export const howFar = c => !c ? '' : c.made < c.total ? `${c.made} of ${c.total} made` : c.left ? `All ${c.total} made. ${c.left} change${c.left === 1 ? '' : 's'} to who can open them still to do.` : `All ${c.total} made and shared`;
/** What each student can do with a copy right now, as Google or Microsoft last answered */
export const access = s => s.access === 'edit' ? s.want === 'edit' ? 'Can work in it' : 'Can still change it' : s.access === 'view' ? 'Can read it' : s.want === 'none' ? 'Not shared yet' : 'Waiting to be shared';

let running = null;                                                 // the work this page is going through now: closing the window stops only this page

/** Everything about the copies of one assignment. work: { id, title } */
export async function copiesDialog(work, start = null) {
  let r = start; if (!r) { try { r = await rpc('class_copies_state', { p_assignment: work.id }); } catch (e) { return toast(e.message, 'bad'); } }
  const c = r.copies, mark = running = {};
  openDialog(`A copy for each student: ${work.title}`, `<div id="cpy"></div>`, d => {
    const box = d.querySelector('#cpy'), here = () => running === mark && box.isConnected;
    const again = async () => { try { const x = await rpc('class_copies_state', { p_assignment: work.id }); if (here()) { r = x; draw(); } } catch (e) { toast(e.message, 'bad'); } };
    const signIn = async (provider, b) => { b.disabled = true; try { location.assign((await go('start', { assignment: work.id, provider, from: 'web' })).url); } catch (e) { b.disabled = false; toast(e.message, 'bad'); } };
    const run = async () => { let idle = 0;
      while (here() && r.copies && !r.copies.paused && r.copies.left && idle < 3) {
        try { const x = await go('go', { assignment: work.id }); if (!here()) return; r = x; draw(true); if (x.done) idle = 0; else { idle++; await new Promise(ok => setTimeout(ok, 5000)); } } catch (e) { if (here()) { toast(e.message, 'bad'); await again(); } return; } }
      if (here()) draw(); };
    const set = async (what, said) => { try { r = await rpc('class_copies_set', { p_assignment: work.id, p_do: what }); toast(said, 'ok'); await again(); if (what === 'go') run(); if (what === 'remove') go('go', { assignment: work.id }).catch(() => {}); } catch (e) { toast(e.message, 'bad'); } };

    function chooser() {
      const open = list(r.services).filter(s => s.open), shut = list(r.services).filter(s => !s.open);
      box.innerHTML = `<p>Choose a Doc, a Sheet, Slides, or a Word, Excel or PowerPoint file. Each student this work is for gets a copy of their own, and a group shares one. Only the students it is for and you can open it.</p>
        ${r.not_here ? `<div class="notice">${esc(r.not_here)}</div>` : ''}
        ${r.not_here ? '' : open.map(s => `<section class="card"><h3>${esc(s.name)}</h3><p class="small">${esc(s.sends)}</p><p class="small muted">The copies are kept in your own ${esc(s.name)} drive, in one folder. K12 Stack keeps only where each one is. They stay in your district's ${esc(s.name)} when the class ends.</p>
          <div class="formactions">${s.signed_in ? `<button type="button" class="ghost" data-out="${esc(s.provider)}">Disconnect ${esc(s.name)}</button>` : ''}<button type="button" class="primary" data-in="${esc(s.provider)}">Choose a file from ${esc(s.name)}</button></div></section>`).join('')}
        ${r.not_here ? '' : shut.map(s => `<p class="small muted"><b>${esc(s.name)}</b> <span>${esc(s.why)}</span></p>`).join('')}<div id="cfiles"></div>`;
      box.querySelectorAll('[data-in]').forEach(b => b.addEventListener('click', () => { const s = open.find(x => x.provider === b.dataset.in); if (s.provider === 'microsoft_files' && s.signed_in) files(b); else signIn(s.provider, b); }));
      wireOut();
    }
    const wireOut = () => box.querySelectorAll('[data-out]').forEach(b => b.addEventListener('click', async () => { b.disabled = true; try { await rpc('disconnect_provider', { p_provider: b.dataset.out }); toast('Disconnected', 'ok'); await again(); } catch (e) { b.disabled = false; toast(e.message, 'bad'); } }));

    // Microsoft has no picker that works the same on a phone, so K12 Stack lists the teacher's own files by name and keeps none of it
    async function files(b, q = '') { if (b) b.disabled = true;
      const at = box.querySelector('#cfiles'); at.innerHTML = '<p role="status">Looking in your files…</p>';
      let x; try { x = await go('files', { assignment: work.id, q }); } catch (e) { if (b) b.disabled = false; at.innerHTML = ''; if (e.detail?.why === 'sign_in') return signIn('microsoft_files', b || document.createElement('button')); return toast(e.message, 'bad'); }
      if (!here()) return;
      at.innerHTML = `<form id="cfind" class="gatherbar"><label>Find a file by name<input name="q" maxlength="100" value="${esc(q)}"></label><button class="ghost">Find</button></form>
        ${list(x.files).length ? `<ul class="uitems">${x.files.map(f => `<li><div class="what"><b>${esc(f.name)}</b><div class="small muted">${f.at ? `Changed ${esc(when(f.at))}` : ''}</div></div><button type="button" class="ghost sm" data-pick="${esc(f.id)}" aria-label="Use ${esc(f.name)}">Use this one</button></li>`).join('')}</ul>` : '<p class="muted">No Word, Excel or PowerPoint file here by that name.</p>'}`;
      at.querySelector('#cfind').addEventListener('submit', e => { e.preventDefault(); files(null, e.target.q.value.trim()); });
      at.querySelectorAll('[data-pick]').forEach(p => p.addEventListener('click', async () => { at.querySelectorAll('button').forEach(z => { z.disabled = true; });
        try { await go('choose', { assignment: work.id, provider: 'microsoft_files', file: p.dataset.pick }); await again(); run(); } catch (e) { toast(e.message, 'bad'); at.querySelectorAll('button').forEach(z => { z.disabled = false; }); } }));
      at.querySelector('input').focus(); }

    function draw(busy = false) {
      const k = r.copies; if (!k) return chooser();
      const stuck = list(k.items).some(i => i.stuck || i.why || list(i.students).some(s => s.why));
      box.innerHTML = `<p><b>${esc(k.source)}</b> <span class="small muted">${esc(nameOf(k.provider))}</span></p><p id="cfar" role="status">${esc(howFar(k))}${busy && k.left ? ' <span class="muted">Working…</span>' : ''}</p>
        ${k.why ? `<div class="notice">${esc(k.why)}</div>` : ''}${k.paused ? '<div class="notice">Making copies is paused. Copies that are there still open and close with the work.</div>' : ''}${!r.posted ? '<p class="small muted">Students can open their copies once you post this work.</p>' : ''}
        <div class="formactions">${k.sign_in ? `<button type="button" class="primary" data-in="${esc(k.provider)}">Sign in to ${esc(nameOf(k.provider))}</button>` : k.paused ? '<button type="button" class="primary" id="cgo">Go on</button>' : k.left && !busy ? `<button type="button" class="primary" id="cgo">${stuck ? 'Try again' : 'Go on'}</button>` : ''}
          ${!k.paused && k.made < k.total ? '<button type="button" class="ghost" id="cwait">Pause</button>' : ''}${k.mine && k.folder_url ? out(k.folder_url, 'Open the folder') : ''}</div>
        ${k.left && !k.paused ? '<p class="small muted">You can close this. It goes on by itself, a few every five minutes.</p>' : ''}
        <ul class="uitems">${list(k.items).map(i => `<li><div class="what"><b>${i.group ? esc(i.group) : esc(list(i.students)[0]?.name || '')}</b> <span class="small muted">Copy ${i.number}</span>${i.why ? `<div class="small bad">${esc(i.why)}</div>` : i.state !== 'made' ? '<div class="small muted">Not made yet</div>' : ''}
          ${i.state === 'made' ? list(i.students).map(s => `<div class="small">${i.group ? `${esc(s.name)} · ` : ''}<span>${esc(access(s))}</span>${s.why ? ` · <span class="bad">${esc(s.why)}</span>` : ''}</div>`).join('') : ''}</div>${i.url ? `<a class="btn ghost sm" href="${esc(i.url)}" target="_blank" rel="noopener noreferrer" aria-label="Open copy ${i.number}">Open</a>` : ''}</li>`).join('')}</ul>
        <p class="small muted">${k.mine ? 'The copies are in your own drive.' : `The copies are in ${esc(k.owner)}'s own drive.`} They stay there if you stop using them here.</p>
        <div class="formactions">${k.mine && !k.sign_in ? `<button type="button" class="ghost" data-out="${esc(k.provider)}">Disconnect ${esc(nameOf(k.provider))}</button>` : ''}<button type="button" class="ghost" id="cstop">Stop using these copies</button></div>`;
      wireOut(); box.querySelector('[data-in]')?.addEventListener('click', e => signIn(k.provider, e.target));
      box.querySelector('#cgo')?.addEventListener('click', () => set('go', 'Going on')); box.querySelector('#cwait')?.addEventListener('click', () => set('pause', 'Paused'));
      box.querySelector('#cstop').addEventListener('click', () => { box.innerHTML = `<p>Students can no longer open their copies. The files stay in the drive they are in. You can choose another file afterwards.</p><div class="formactions"><button type="button" class="ghost" id="ckeep">Keep them</button><button type="button" class="primary" id="cyes">Stop using these copies</button></div>`;
        box.querySelector('#ckeep').addEventListener('click', () => draw()); box.querySelector('#cyes').addEventListener('click', () => set('remove', 'Stopped')); box.querySelector('#ckeep').focus(); });
    }
    draw(); if (c && start?.fresh) run();
  });
}

const RESULT = { closed: 'You closed the sign-in, so nothing was changed.', nofile: 'No file was chosen, so nothing was changed.', failed: 'The sign-in didn\'t finish. Try again.' };
/** Back from Google or Microsoft: what came back is in the address once, and is taken out of it before anything else */
export async function comeBack(id, title) {
  const [clean, q] = location.hash.split('?'), p = new URLSearchParams(q || ''), handle = p.get('handle');
  history.replaceState(null, '', location.pathname + location.search + clean);
  if (!handle) return p.get('result') ? toast(RESULT[p.get('result')] || RESULT.failed, 'bad') : undefined;
  try {
    const r = await go('finish', { handle }), s = await rpc('class_copies_state', { p_assignment: r.assignment });
    await copiesDialog({ id: r.assignment, title: s.title || title || '' }, { ...s, fresh: true });
    if (r.choose) document.querySelector('#cpy [data-in="microsoft_files"]')?.click();
  } catch (e) { toast(e.message, 'bad'); if (id) copiesDialog({ id, title: title || '' }); }
}

/** On the grading desk: the student's copy and how it stands */
export const deskCopy = w => { const c = w.copy; if (!c?.said) return '';
  return `<div class="${c.behind ? 'notice' : 'notice ok'}"><b data-own>${esc(c.name)}</b><p>${esc(c.said)}</p>${c.url ? `<p>${out(c.url, 'Open the copy')}</p>` : ''}</div>`; };
/** On the student's page, and in words for their family */
export const studentCopy = w => { const c = w.copy; if (!c?.said) return '';
  return `<section class="card"><h2>${w.viewer === 'family' ? 'The file they work in' : c.shared ? 'Your group\'s copy' : 'Your copy'}</h2><p><b data-own>${esc(c.name)}</b></p><p>${esc(c.said)}</p>${c.url ? `<p><a class="btn" href="${esc(c.url)}" target="_blank" rel="noopener noreferrer">Open your copy</a></p>` : ''}</section>`; };
