// The styles of quick requests, the places to go and a request's steps load with the first screen that draws one, not with
// the first page (app/tests/budget.test.mjs). Same pattern as app/it-style.js: wait for the file, give up after a moment.
if (typeof document !== 'undefined' && !document.querySelector('link[data-everyday]')) {
  const l = document.createElement('link');
  l.rel = 'stylesheet'; l.href = '/app/everyday.css'; l.dataset.everyday = '1';
  await new Promise(done => { l.onload = l.onerror = done; setTimeout(done, 2000); document.head.appendChild(l); });
}
