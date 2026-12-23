// What a signing link may open, asked the way the person holding it would ask: with their own sign-in when they sent one,
// never as the service. A staff signer proves who they are by being signed in (public_signature_file, 0204), so without
// their sign-in the database refuses them. Plain JavaScript with the client passed in, so Node can test it.

/** The headers the database call carries: where the reader is, and the sign-in the caller sent, if any. */
export function linkHeaders(headers, withSignIn = true) {
  const auth = withSignIn ? headers.get('authorization') ?? '' : '';
  return { 'x-forwarded-for': headers.get('x-forwarded-for') ?? '', 'user-agent': headers.get('user-agent') ?? '',
    ...(/^Bearer \S+$/i.test(auth) ? { Authorization: auth } : {}) };
}

/** Which file the link may open: { status, file } or { status, error }. `ask(headers, token)` calls public_signature_file
 *  and answers { data, error, status }. A sign-in the database no longer accepts must not shut out a link that needs none:
 *  the link is asked again without it, and only if that is refused does the answer say to sign in again (401). */
export async function fileForLink(ask, headers, token) {
  const signedIn = !!linkHeaders(headers).Authorization;
  let r = await ask(linkHeaders(headers), token), stale = false;
  if (r.error && signedIn && r.status === 401) { stale = true; r = await ask(linkHeaders(headers, false), token); }
  if (r.error) return { status: 400, error: r.error.message };
  if (r.data?.allowed) return { status: 200, file: r.data };
  return stale ? { status: 401, error: 'Your sign-in has expired. Sign in again, then open the document.' } : { status: 403, error: r.data?.reason ?? 'Not allowed' };
}
