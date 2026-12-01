// Light is the default. The visitor's choice is applied before paint, and any
// [data-theme-toggle] button switches it. k12stack.org passes its theme as ?theme=
// so moving from the website to the demo keeps the same look.
(function () {
  try {
    var q = (location.search.match(/[?&]theme=(light|dark)/) || [])[1];
    if (q) localStorage.setItem('theme', q);
  } catch (e) {}
  try { var t = localStorage.getItem('theme'); if (t === 'light' || t === 'dark') document.documentElement.setAttribute('data-theme', t); } catch (e) {}
  document.addEventListener('click', function (e) {
    var b = e.target.closest && e.target.closest('[data-theme-toggle]');
    if (!b) return;
    var next = document.documentElement.getAttribute('data-theme') === 'dark' ? 'light' : 'dark';
    document.documentElement.setAttribute('data-theme', next);
    try { localStorage.setItem('theme', next); } catch (err) {}
  });
})();
