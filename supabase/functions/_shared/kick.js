// Only the database may start a send run (Wave 1, CM-01; was a backlog item, docs/security.md › Edge Functions).
// The database sends the shared secret in the x-k12-kick header (from Vault, secret k12_kick_secret); the function
// compares it with its own KICK_SECRET. While KICK_SECRET is unset the check is off, so deploying this changes nothing
// until the owner sets the same value in both places.
export function kickAllowed(headers, secret) {
  if (!secret) return true;
  const got = (headers && typeof headers.get === 'function' ? headers.get('x-k12-kick') : headers?.['x-k12-kick']) || '';
  if (got.length !== secret.length) return false;
  let diff = 0;
  for (let i = 0; i < secret.length; i++) diff |= got.charCodeAt(i) ^ secret.charCodeAt(i);
  return diff === 0;
}
