// The Signatures styles load when a signature screen or the signing page is opened, not with the first page (first-load
// budget, app/tests/budget.test.mjs). Same pattern as app/gov-style.js: wait for the file, give up after a moment.
if (typeof document !== 'undefined' && !document.querySelector('link[data-sig]')) {
  const l = document.createElement('link');
  l.rel = 'stylesheet'; l.href = '/app/sig.css'; l.dataset.sig = '1';
  await new Promise(done => { l.onload = l.onerror = done; setTimeout(done, 2000); document.head.appendChild(l); });
}
