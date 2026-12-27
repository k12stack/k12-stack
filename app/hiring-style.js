// The Hiring desk's styles load when it is opened, not with the first page (first-load budget,
// app/tests/budget.test.mjs). Same pattern as app/it-style.js: wait for the file, give up after a moment.
if (typeof document !== 'undefined' && !document.querySelector('link[data-hiring]')) {
  const l = document.createElement('link');
  l.rel = 'stylesheet'; l.href = '/app/hiring.css'; l.dataset.hiring = '1';
  await new Promise(done => { l.onload = l.onerror = done; setTimeout(done, 2000); document.head.appendChild(l); });
}
