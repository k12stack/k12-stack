// Opening a class of young children on this device (0692). The teacher is signed out here first, so the only thing left on a device
// children share is the word that shows the class's pictures. If signing out doesn't finish, the class isn't opened here.
import { sb } from '../ui.js';

export async function openHere(r) {
  if (!/^[0-9a-f]{96}$/.test(r?.device || '')) throw new Error('The class didn\'t open. Try again.');
  // Only a visitor to the demo, who has no sign-in to lose, stays. A teacher in a practice district is signed out like anyone
  if (!(await sb.auth.getSession()).data.session?.user?.is_anonymous) {
    const { error } = await sb.auth.signOut({ scope: 'local' });
    if (error || (await sb.auth.getSession()).data.session) { await sb.rpc('public_picture_bye', { p_session: r.device }); throw new Error('You are still signed in here, so the class wasn\'t opened. Sign out, or try again.'); }
  }
  localStorage.setItem('k12.class.device', r.device);
  location.href = '/class';
}
