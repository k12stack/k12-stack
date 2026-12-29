// Business and Finance: Budget book and Monthly picture (0841). The server describes both screens once and the phone draws the same
// answer; printing and the spreadsheet are made here from the same figures.
import { sharedPage } from '../shared-screen.js';
import { bind, rpc, toast } from '../ui.js';

const book = async (j, then) => { try { const r = await rpc('budget_book', { p_version: j.version }); await then(r, await import('../budget-book.js')); } catch (e) { toast(e.message, 'bad'); } };
export default {
  'Budget book': sharedPage('business_office', 'Budget book', {
    before: j => j.version ? '<p class="ssbar"><button class="ghost" id="bbprint">Print the book or save it as a PDF</button> <button class="ghost" id="bbsheet">Download the spreadsheet</button></p>' : '',
    wire: j => {
      bind('#bbprint', 'click', () => book(j, (b, m) => { if (!m.printPage(m.bookPage(b))) toast('Your browser stopped the new window. Allow it for this site, then print again.', 'bad'); }));
      bind('#bbsheet', 'click', () => book(j, async (b, m) => { const l = await rpc('budget_book_lines', { p_version: j.version }); await (await import('../sheet.js')).saveBook(m.fileName(b), m.sheets(b, l.rows)); }));
    } }),
  'Monthly picture': sharedPage('business_office', 'Monthly picture', {
    before: () => '<p class="ssbar"><button class="ghost" id="mpprint">Print the page or save it as a PDF</button></p>',
    wire: j => bind('#mpprint', 'click', async () => { const m = await import('../budget-book.js'); if (!m.printPage(m.picturePage(j.picture))) toast('Your browser stopped the new window. Allow it for this site, then print again.', 'bad'); }) }),
};
