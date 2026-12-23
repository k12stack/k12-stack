// A returning demo visitor goes straight to their to-dos, before the front page loads its code or asks the server
// anything (app/demo-keep.js). Only at the bare address: the list of people (#/), a stack's own address and a sign-in
// coming back all open what they name. /me asks the server who this is, and sends them back here if nobody is.
(function () {
  try {
    if (location.pathname !== '/' || location.hash || !/^(\?theme=(light|dark))?$/.test(location.search)) return;
    if (sessionStorage.getItem('k12.after') || sessionStorage.getItem('k12.after.path')) return;
    var k = JSON.parse(localStorage.getItem('k12.demo.me') || 'null');
    if (k && k.uid && k.me && k.me.person) location.replace('/me');
  } catch (e) { /* storage is off: the front page opens as usual */ }
})();
