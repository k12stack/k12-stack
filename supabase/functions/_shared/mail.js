// What email-send decides for each email before it goes: whose address it comes from, what the footer says about replies, and
// which emails go first. Kept apart from the sender so it can be tested (mail.test.mjs).

// Emergency alerts leave before anything else in the queue (the database never holds one back either: _mail_is_alert, 0817)
export const ALERT_KINDS = ['communications:alert', 'notification:communications.alert'];

// Hiring and substitute mail keep their own addresses, so people can filter and trust them. Everything else is a district
// notice. With no notice address set, notices come from the hiring address, as they did before.
const HIRING = ['candidate_update', 'reference_request'];
export function senderFor(kind, { hiring, subs, notices }) {
  const k = String(kind ?? '');
  if (k.startsWith('sub_')) return subs;
  return HIRING.includes(k) ? hiring : notices || hiring;
}

// "Reply to this email" only where a reply reaches somebody
export const replyLine = replyTo => String(replyTo ?? '').trim() ? 'Reply to this email to reach the district.' : 'Replies to this email are not read.';

// The mail service takes only letters, numbers, dashes and underscores in a tag, and refuses the whole email for anything else.
// Our kinds have a colon and a dot in them (notification:core.notice).
export const tagFor = kind => String(kind ?? '').replace(/[^A-Za-z0-9_-]/g, '_').slice(0, 256) || 'other';

// Alerts first, then the oldest; never more than one run can send
export const inOrder = (alerts, others, most) => [...(alerts ?? []), ...(others ?? [])].slice(0, most);
