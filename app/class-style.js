// Class pages, grading and quizzes: styles that load with those screens, not with the first page (as app/gov-style.js).
if (typeof document !== 'undefined' && !document.querySelector('link[data-class]')) {
  const l = document.createElement('link');
  l.rel = 'stylesheet'; l.href = '/app/class.css'; l.dataset.class = '1';
  await new Promise(done => { l.onload = l.onerror = done; setTimeout(done, 2000); document.head.appendChild(l); });
}
