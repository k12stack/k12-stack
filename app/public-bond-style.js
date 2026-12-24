// The public bond dashboard's styles load when it is opened, not with the first page (first-load budget,
// app/tests/budget.test.mjs). Same pattern as app/it-style.js: wait for the file, give up after a moment.
if (typeof document !== 'undefined' && !document.querySelector('link[data-bond]')) {
  const l = document.createElement('link');
  l.rel = 'stylesheet'; l.href = '/app/public-bond.css'; l.dataset.bond = '1';
  await new Promise(done => { l.onload = l.onerror = done; setTimeout(done, 2000); document.head.appendChild(l); });
}
