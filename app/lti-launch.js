// Hands a launch to an outside tool. The lti function (supabase/functions/lti/platform.js) sends the browser here with a ticket after the #:
// where to post, the signed launch and the tool's own state. The ticket is signed with the platform's key and good for a minute, and
// this page posts nothing that isn't, so a made-up link can't use it to send anyone or anything elsewhere. No K12 Stack sign-in is
// needed or looked for, so it works the same in the phone's own browser window.
const text = b => new TextDecoder().decode(b);
const bytes = s => Uint8Array.from(atob(s.replace(/-/g, '+').replace(/_/g, '/')), c => c.charCodeAt(0));

/** The ticket's form, or an error. keys: what the platform publishes (/jwks). */
export async function readTicket(ticket, keys, now = Date.now() / 1000) {
  const [h, p, s, more] = String(ticket).split('.');
  if (!s || more !== undefined) throw new Error('not a ticket');
  const head = JSON.parse(text(bytes(h))), said = JSON.parse(text(bytes(p))), jwk = (keys || []).find(k => k.kid === head.kid && k.kty === 'RSA');
  if (head.alg !== 'RS256' || !jwk) throw new Error('not our key');
  const alg = { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' }, key = await crypto.subtle.importKey('jwk', { kty: 'RSA', n: jwk.n, e: jwk.e, alg: 'RS256', ext: true }, alg, false, ['verify']);
  if (!await crypto.subtle.verify(alg, key, bytes(s), new TextEncoder().encode(`${h}.${p}`))) throw new Error('not signed by us');
  if (said.aud !== 'k12-launch-page' || !(said.exp > now - 60)) throw new Error('too old');
  if (!/^https:\/\//i.test(said.action)) throw new Error('not a secure address');
  return { action: said.action, fields: { id_token: said.id_token, ...(said.state ? { state: said.state } : {}) } };
}

const SAY = {
  expired: ['This link has run out', 'Go back to K12 Stack and open the tool again.', 'Este enlace ya venció', 'Vuelve a K12 Stack y abre la herramienta otra vez.'],
  picked: ['Picked', 'Go back to K12 Stack. It waits in Class tools, where you put it on the class page or make it an assignment.', 'Elegido', 'Vuelve a K12 Stack. Te espera en Herramientas de la clase, donde lo pones en la página de la clase o lo conviertes en una tarea.'],
  empty: ['Nothing was picked', 'You can close this and go back to K12 Stack.', 'No se eligió nada', 'Puedes cerrar esto y volver a K12 Stack.'],
  nopick: ['That didn\'t come through', 'The tool\'s answer couldn\'t be checked, so nothing was added. Go back to K12 Stack and pick again.', 'No llegó', 'No se pudo comprobar la respuesta de la herramienta, así que no se agregó nada. Vuelve a K12 Stack y elige otra vez.'],
};
export async function open(doc, hash, base, get, es = false) {
  if (es) doc.documentElement.lang = 'es';
  const say = k => { const [t, p] = SAY[k].slice(es ? 2 : 0); doc.getElementById('c').innerHTML = `<h1>${t}</h1><p role="status">${p}</p>`; doc.title = `K12 Stack · ${t}`; };
  const what = String(hash).slice(1);
  if (!what.startsWith('go=')) return say(SAY[what] ? what : 'expired');
  try {
    const r = await get(`${base}/functions/v1/lti/jwks`), { action, fields } = await readTicket(what.slice(3), (await r.json()).keys);
    const f = doc.createElement('form'); f.method = 'post'; f.action = action;
    for (const [name, value] of Object.entries(fields)) { const i = doc.createElement('input'); i.type = 'hidden'; i.name = name; i.value = value; f.append(i); }
    doc.body.append(f); f.submit();
  } catch { say('expired'); }
}
if (typeof document !== 'undefined' && document.getElementById('c')) {
  const hash = location.hash;
  history.replaceState(null, '', location.pathname);          // the launch doesn't stay in the browser's history
  open(document, hash, (window.K12_CONFIG || {}).supabaseUrl || '', u => fetch(u, { credentials: 'omit' }), /^es/i.test(navigator.language || ''));
}
