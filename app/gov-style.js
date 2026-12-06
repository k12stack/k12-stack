// The Board and Governance styles load when a Governance screen or page is opened, not with the first page (first-load budget,
// app/tests/budget.test.mjs). The module waits for the file, so a screen never draws without its styles; it gives up after a
// moment so a slow network never holds a screen back.
if (typeof document !== 'undefined' && !document.querySelector('link[data-gov]')) {
  const l = document.createElement('link');
  l.rel = 'stylesheet'; l.href = '/app/gov.css'; l.dataset.gov = '1';
  await new Promise(done => { l.onload = l.onerror = done; setTimeout(done, 2000); document.head.appendChild(l); });
}
