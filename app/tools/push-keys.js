// Makes one VAPID key pair (P-256) in the browser for the owner to paste into the push-send function's secrets
// (docs/deploy.md, Phone notifications). Nothing is stored and nothing is sent.
const b64u = buf => btoa(String.fromCharCode(...new Uint8Array(buf))).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
document.getElementById('make').addEventListener('click', async () => {
  const k = await crypto.subtle.generateKey({ name: 'ECDSA', namedCurve: 'P-256' }, true, ['sign', 'verify']);
  document.getElementById('pub').value = b64u(await crypto.subtle.exportKey('raw', k.publicKey));
  document.getElementById('priv').value = (await crypto.subtle.exportKey('jwk', k.privateKey)).d;
  document.getElementById('out').hidden = false;
});
document.querySelectorAll('[data-copy]').forEach(b => b.addEventListener('click', async () => {
  try { await navigator.clipboard.writeText(document.getElementById(b.dataset.copy).value); b.textContent = 'Copied'; } catch { document.getElementById(b.dataset.copy).select(); }
}));
