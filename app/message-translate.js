// A family message in the reader's own language (0597). The district turns this on (family_translate_in_browser), and it shows only in
// a browser that has a translator of its own (Translator, in Chrome and Edge on a computer). The words are worked on in that
// browser: nothing is sent to K12 Stack, to the district or to an outside service, and nothing is kept. What was sent always
// stays above, and the other words say a computer made them. The iPhone app does the same on the phone (MessageTranslateView).
export const SAYS = {
  es: { ask: 'Read it in Spanish', wait: 'Translating. The first time can take a minute.' }, en: { ask: 'Read it in English', wait: 'Translating. The first time can take a minute.' },
  note: 'A computer translated this, and it can be wrong. The words above are what was sent.', failed: 'Your browser could not translate this. The words above are what was sent.' };

/** Whether this browser can do it by itself. */
export async function able(from, to, T = globalThis.Translator) {
  if (typeof T?.availability !== 'function' || !/^(en|es)$/.test(from) || !/^(en|es)$/.test(to) || from === to) return false;
  try { return (await T.availability({ sourceLanguage: from, targetLanguage: to })) !== 'unavailable'; } catch { return false; }
}
/** The same words, paragraph by paragraph, so the lines stay where they were. */
export async function inWords(text, from, to, T = globalThis.Translator) {
  const t = await T.create({ sourceLanguage: from, targetLanguage: to }), out = [];
  try { for (const line of String(text).split('\n')) out.push(line.trim() ? await t.translate(line) : ''); } finally { t.destroy?.(); }
  if (!out.join('').trim()) throw new Error(SAYS.failed);
  return out.join('\n');
}
/** Puts the button under each message that has one coming, in `root`. */
export async function offerTranslation(root) {
  for (const box of root.querySelectorAll('[data-translate]')) {
    const [from, to] = box.dataset.translate.split('-'), body = box.parentElement.querySelector('.ssbody');
    if (!body || box.firstChild || !await able(from, to)) continue;
    const b = document.createElement('button'); b.type = 'button'; b.className = 'ghost sm'; b.textContent = SAYS[to].ask; box.append(b);
    b.addEventListener('click', async () => {
      const say = document.createElement('p'); say.className = 'small muted'; say.setAttribute('role', 'status'); say.textContent = SAYS[to].wait; b.replaceWith(say);
      try { const w = document.createElement('div'); w.className = 'ssbody'; w.lang = to; w.textContent = await inWords(body.textContent, from, to); say.before(w); say.textContent = SAYS.note; }
      catch { say.textContent = SAYS.failed; }
    });
  }
}
