// Advice beside Save, for what a teacher is writing (0596): a picture with no words, a link called "here", a heading out of
// order. The server reads the words and the files and answers with what a machine can tell (check_class_words), so the
// website and the iPhone say the same. It never stops a save and never says a page passes.
import { esc, rpc, toast } from './ui.js';
import { fileAddress } from './class-files.js';

/** Does this PDF have words in it, or is it a picture of a page? Read here in the browser; the file goes nowhere. Only yes or no is kept. */
export async function lookAtPdf(f, open = async bytes => (await import('./sigkit.js')).openPdf(bytes)) {
  const got = await fetch(await fileAddress(f)); if (!got.ok) throw new Error('The file could not be opened.');
  const pdf = await open(await got.arrayBuffer()); let letters = 0;
  for (let n = 1; n <= Math.min(pdf.numPages, 5) && letters < 20; n++) letters += (await (await pdf.getPage(n)).getTextContent()).items.reduce((t, i) => t + (i.str || '').replace(/\s/g, '').length, 0);
  const has = letters >= 20;
  await rpc('note_file_text', { p_id: f.id, p_has_text: has });
  return has;
}

const ASK = { picture: 'What does it show?', sound: 'What does it say?', video: 'What does it say?', pdf: 'What does it say?' };
/** One finding, with its one press when there is one. */
export const line = (x, i, fixes) => `<li data-n="${i}"><p>${esc(x.say)} <span class="muted">${esc(x.how)}</span></p>${ASK[x.rule] && x.file ? `<div class="ckfix"><label>${ASK[x.rule]}<textarea rows="2" maxlength="${x.rule === 'picture' ? 500 : 8000}" data-words></textarea></label><button type="button" class="ghost sm" data-keep>Save the words</button>${x.rule === 'picture' ? ' <button type="button" class="linkbtn small" data-plain>It is decoration</button>' : ''}</div>`
  : fixes && (x.rule === 'heading' || x.rule === 'capitals') ? '<button type="button" class="ghost sm" data-fix>Fix it</button>' : ''}</li>`;

/** Puts the advice above a form's buttons and keeps it up to date. from: { cls, text(), put(words)?, files(), links() } */
export function easyCheck(form, from) {
  const box = document.createElement('div'); box.className = 'full ckbox'; box.setAttribute('role', 'status');
  const foot = form.querySelector(':scope > .formactions, .formactions'); foot.before(box);
  let timer = null, seq = 0, last = '', open = false; const tried = new Set();
  const look = async () => {
    const words = from.text?.() || '', files = from.files?.() || [], links = from.links?.() || [], key = JSON.stringify([words, files.map(f => f.id), links]);
    if (key === last || !box.isConnected) return; last = key;
    if (!words.trim() && !files.length && !links.length) { box.innerHTML = ''; return; }
    const mine = ++seq; let r;
    try { r = await rpc('check_class_words', { p_class: from.cls, p_text: words, p_files: files.map(f => ({ id: f.id })), p_links: links }); } catch { return; } if (!Array.isArray(r?.findings)) return;   // advice only: a check that didn't run says nothing
    if (mine !== seq || !box.isConnected) return;
    const unread = r.findings.filter(x => x.rule === 'pdf_look' && !tried.has(x.file)); let again = false;
    for (const x of unread) { tried.add(x.file); const f = files.find(y => y.id === x.file); if (f) try { await lookAtPdf(f); again = true; } catch { /* it stays unchecked */ } }
    if (again && mine === seq) { last = ''; return look(); }
    draw(r);
  };
  const draw = r => {
    const xs = r.findings.filter(x => x.rule !== 'pdf_look');
    if (!xs.length) { box.innerHTML = ''; return; }
    open ||= !!box.querySelector('details[open]');
    box.innerHTML = `<details ${open ? 'open' : ''}><summary>${xs.length === 1 ? '1 thing here would help some students' : `${xs.length} things here would help some students`}</summary><ul>${xs.map((x, i) => line(x, i, !!from.put && r.fixed != null)).join('')}</ul><p class="small muted">You can save without this. It finds only what a machine can tell.</p></details>`;
    box.querySelector('details').addEventListener('toggle', e => { open = e.target.open; });
    const save = async (li, args, b) => { b.disabled = true; try { await rpc('save_file_words', { p_id: xs[+li.dataset.n].file, ...args }); toast('Saved with the file.', 'ok'); last = ''; await look(); box.querySelector('summary, button')?.focus(); } catch (e) { b.disabled = false; toast(e.message, 'bad'); } };
    box.querySelectorAll('[data-keep]').forEach(b => b.addEventListener('click', () => { const li = b.closest('li'); save(li, { p_words: li.querySelector('[data-words]').value }, b); }));
    box.querySelectorAll('[data-plain]').forEach(b => b.addEventListener('click', () => save(b.closest('li'), { p_words: null, p_decorative: true }, b)));
    box.querySelectorAll('[data-fix]').forEach(b => b.addEventListener('click', () => { from.put(r.fixed); toast('Changed here. Read it over before you save.'); last = ''; look(); }));
  };
  const soon = wait => { clearTimeout(timer); timer = setTimeout(look, wait); };
  form.addEventListener('input', e => { if (!box.contains(e.target)) soon(1200); });
  form.addEventListener('gathered', () => soon(50));
  soon(300);
  return { look };
}
