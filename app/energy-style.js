// Energy's exception list styles load when the screen is opened, not with the first page (first-load budget,
// app/tests/budget.test.mjs). Same pattern as app/gov-style.js: wait for the file, give up after a moment.
if (typeof document !== 'undefined' && !document.querySelector('link[data-energy]')) {
  const l = document.createElement('link');
  l.rel = 'stylesheet'; l.href = '/app/energy.css'; l.dataset.energy = '1';
  await new Promise(done => { l.onload = l.onerror = done; setTimeout(done, 2000); document.head.appendChild(l); });
}
