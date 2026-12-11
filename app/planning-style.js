// The Planning and Funding styles load when one of its screens is opened, not with the first page (first-load budget,
// app/tests/budget.test.mjs). The module waits for the file, and gives up after a moment so a slow network never holds a screen back.
if (typeof document !== 'undefined' && !document.querySelector('link[data-pf]')) {
  const l = document.createElement('link');
  l.rel = 'stylesheet'; l.href = '/app/planning.css'; l.dataset.pf = '1';
  await new Promise(done => { l.onload = l.onerror = done; setTimeout(done, 2000); document.head.appendChild(l); });
}
