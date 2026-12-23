// The Release screen's styles load with it, not with the first page (app/tests/budget.test.mjs), as app/sig-style.js does.
if (typeof document !== 'undefined' && !document.querySelector('link[data-pir]')) {
  const l = document.createElement('link');
  l.rel = 'stylesheet'; l.href = '/app/pir.css'; l.dataset.pir = '1';
  await new Promise(done => { l.onload = l.onerror = done; setTimeout(done, 2000); document.head.appendChild(l); });
}
