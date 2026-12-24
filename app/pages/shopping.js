// Shopping from agreed prices (0620): an employee's cart, Purchasing's price lists, and who may sign in for a vendor (0619). The server
// describes each screen once and the phone draws the same answer. Leaving for a vendor's own website needs a browser, so that part is here
// alone; it is ready and off until a district opens it (supabase/functions/vendor-shop).
import { sb, esc, toast, bind, card, openDialog, closeDialog } from '../ui.js';
import { sharedPage } from '../shared-screen.js';

const ask = async (what, body) => { const { data, error } = await sb.functions.invoke('vendor-shop/' + what, { body }); if (error || data?.error) throw new Error(data?.error || 'The vendor\'s site did not answer. Try again, or tell Purchasing.'); return data; };
const SAID = { yes: 'Your cart from the vendor is below. Read it, then send it.', some: 'Your cart from the vendor is below. A line with no price or number was left out.', no: 'The cart did not come back. Start again from the vendor\'s button.' };

const visit = {
  before: j => { const back = SAID[new URLSearchParams(location.hash.split('?')[1] || '').get('back')];
    return (back ? `<p class="ssnote">${esc(back)}</p>` : '') + (j.sites?.length ? card('Shop on the vendor\'s own site', `<p class="pad muted">You fill a cart there and it comes back here. Nothing is ordered until your request is approved.</p><div class="ssacts">${j.sites.map(s => `<button type="button" class="ghost" data-site="${esc(s.id)}">${esc(s.name)}</button>`).join('')}</div>`) : ''); },
  wire: () => bind('[data-site]', 'click', async (e, b) => { b.disabled = true; try { const { url } = await ask('start', { site: b.dataset.site }); if (new URL(url).protocol === 'https:') location.assign(url); } catch (x) { toast(x.message, 'bad'); b.disabled = false; } }),
};
const word = {
  before: j => j.sites?.length ? card('Shared words', `<p class="pad muted">Each vendor gives you one with its address. It is kept sealed, and no one can read it back.</p><div class="ssacts">${j.sites.map(s => `<button type="button" class="ghost" data-word="${esc(s.id)}">${esc(s.name)}: ${s.needs ? 'enter it' : 'change it'}</button>`).join('')}</div>`) : '',
  wire: (j, { redraw }) => bind('[data-word]', 'click', (e, b) => openDialog('The vendor\'s shared word', '<form id="swf"><label>Shared word<input name="w" type="password" autocomplete="off" required minlength="4"></label><div class="formactions"><button type="button" class="ghost" data-no>Cancel</button><button class="primary">Keep it</button></div></form>', d => {
    d.querySelector('[data-no]').addEventListener('click', closeDialog);
    d.querySelector('#swf').addEventListener('submit', async v => { v.preventDefault(); const go = d.querySelector('.primary'); go.disabled = true; try { await ask('secret', { site: b.dataset.word, secret: v.target.w.value }); closeDialog(); toast('Kept.', 'ok'); redraw(); } catch (x) { toast(x.message, 'bad'); go.disabled = false; } });
  })),
};

export default {
  Shop: sharedPage('campus', 'Shop', visit),
  'Price lists': sharedPage('business_office', 'Price lists', word),
  'Vendor sign-ins': sharedPage('business_office', 'Vendor sign-ins'),
};
