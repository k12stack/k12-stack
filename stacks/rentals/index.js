// Facility Rentals stack: renters register, request venues (one date or a series), staff verify, approve,
// take payment and close out. Facilities gets setup work and HVAC times; Finance gets the money.
// Server functions: supabase/migrations/0006_facility_rentals.sql
import { call, rows } from '../shared.js';

const REPEATS = ['once', 'weekly', 'biweekly', 'monthly'];
const METHODS = ['Check', 'ACH', 'Card (processor)', 'Cash', 'Purchase order'];

export function rentals(sb) {
  return {
    // Renters
    register: ({ orgName, contactName, email, phone = null }) =>
      call(sb, 'register_renter', { p_org_name: orgName, p_contact_name: contactName, p_email: email, p_phone: phone }),
    availability: (venueId, from, to) => call(sb, 'venue_availability', { p_venue: venueId, p_from: from, p_to: to }),
    /** Returns { series, dates: [{ starts, created, id?, total?, reason? }] }. Dates that fail say why. */
    request: ({ venueId, eventName, starts, ends, attendance, layout = 'As is', tables = 0, chairs = 0,
                equipment = {}, description = null, repeat = 'once', count = 1, orgId = null }) => {
      if (!REPEATS.includes(repeat)) throw new Error(`Repeat must be one of ${REPEATS.join(', ')}`);
      return call(sb, 'request_reservation', { p_venue: venueId, p_event_name: eventName, p_starts: starts, p_ends: ends,
        p_attendance: attendance, p_layout: layout, p_tables: tables, p_chairs: chairs, p_equipment: equipment,
        p_description: description, p_repeat: repeat, p_count: count, p_org: orgId });
    },
    cancel: (id, reason = null) => call(sb, 'cancel_reservation', { p_id: id, p_reason: reason }),
    comment: (id, body) => call(sb, 'add_reservation_comment', { p_id: id, p_body: body }),

    // Staff
    saveVenue: ({ locationKey, name, kind, capacity, rates, deposit = 100, custodialRate = 40, hvacZone = null, active = true }) =>
      call(sb, 'save_venue', { p_location_key: locationKey, p_name: name, p_kind: kind, p_capacity: capacity, p_rates: rates,
        p_deposit: deposit, p_custodial_rate: custodialRate, p_hvac_zone: hvacZone, p_active: active }),
    blackout: ({ starts, ends, reason, locationKey = null, venueId = null }) =>
      call(sb, 'save_blackout', { p_starts: starts, p_ends: ends, p_reason: reason, p_location_key: locationKey, p_venue: venueId }),
    verifyOrg: (orgId, { rateClass, insuranceExpires, insuranceDoc = null, status = 'Verified' }) =>
      call(sb, 'verify_rental_org', { p_org: orgId, p_rate_class: rateClass, p_insurance_expires: insuranceExpires,
        p_insurance_doc: insuranceDoc, p_status: status }),
    approve: id => call(sb, 'approve_reservation', { p_id: id }),
    deny: (id, reason) => call(sb, 'deny_reservation', { p_id: id, p_reason: reason }),
    waive: (id, amount, publicPurpose) => call(sb, 'waive_rental_fee', { p_id: id, p_amount: amount, p_public_purpose: publicPurpose }),
    /** reference: a check number or the payment processor's receipt id. Never a card number. */
    recordPayment: (id, amount, method, reference = null) => {
      if (!METHODS.includes(method)) throw new Error(`Method must be one of ${METHODS.join(', ')}`);
      if (reference && /\d{13,19}/.test(reference.replace(/[\s-]/g, ''))) throw new Error('That looks like a card number. Use the receipt id.');
      return call(sb, 'record_rental_payment', { p_id: id, p_amount: amount, p_method: method, p_reference: reference });
    },
    complete: (id, damage = 0, note = null) => call(sb, 'complete_reservation', { p_id: id, p_damage: damage, p_note: note }),
    /** Staff bulk import: rows from parseCSV or parseICS, already matched to a venue and organization. */
    async importRows(list) {
      const results = [];
      for (const r of list) {
        try { results.push({ row: r, result: await this.request(r) }); }
        catch (e) { results.push({ row: r, error: e.message }); }
      }
      return results;
    },

    // Reads (row-level security decides what comes back)
    venues: () => rows(sb.from('venues').select('*').order('name')),
    equipment: () => rows(sb.from('rental_equipment').select('*').order('name')),
    reservations: (status = null) => rows(sb.from('reservations').select('*').order('during'), { status }),
    balances: () => rows(sb.from('reservation_balances').select('*')),
    revenue: () => rows(sb.from('rental_revenue').select('*').order('month')),
  };
}

/** Parse CSV text with a header row. Handles quoted fields with commas and doubled quotes. */
export function parseCSV(text) {
  const out = [];
  let row = [], field = '', q = false;
  const s = String(text ?? '').replace(/\r\n?/g, '\n');
  for (let i = 0; i < s.length; i++) {
    const c = s[i];
    if (q) {
      if (c === '"' && s[i + 1] === '"') { field += '"'; i++; }
      else if (c === '"') q = false;
      else field += c;
    } else if (c === '"') q = true;
    else if (c === ',') { row.push(field); field = ''; }
    else if (c === '\n') { row.push(field); out.push(row); row = []; field = ''; }
    else field += c;
  }
  if (field || row.length) { row.push(field); out.push(row); }
  const [head, ...body] = out.filter(r => r.some(v => v.trim()));
  if (!head) return [];
  const keys = head.map(h => h.trim());
  return body.map(r => Object.fromEntries(keys.map((k, i) => [k, (r[i] ?? '').trim()])));
}

/** Parse an .ics calendar into { summary, location, starts, ends } (ISO strings). Unfolds long lines. */
export function parseICS(text) {
  const lines = String(text ?? '').replace(/\r\n?/g, '\n').replace(/\n[ \t]/g, '').split('\n');
  const events = [];
  let cur = null;
  const iso = v => {
    const m = /^(\d{4})(\d{2})(\d{2})(?:T(\d{2})(\d{2})(\d{2})(Z)?)?$/.exec(v.trim());
    if (!m) return null;
    const [, y, mo, d, h = '00', mi = '00', se = '00', z] = m;
    return `${y}-${mo}-${d}T${h}:${mi}:${se}${z ? 'Z' : ''}`;
  };
  const unescape = v => v.replace(/\\n/gi, '\n').replace(/\\([,;\\])/g, '$1');
  for (const line of lines) {
    if (line === 'BEGIN:VEVENT') cur = {};
    else if (line === 'END:VEVENT') { if (cur?.starts) events.push(cur); cur = null; }
    else if (cur) {
      const i = line.indexOf(':');
      if (i < 0) continue;
      const name = line.slice(0, i).split(';')[0].toUpperCase();
      const value = line.slice(i + 1);
      if (name === 'SUMMARY') cur.summary = unescape(value);
      else if (name === 'LOCATION') cur.location = unescape(value);
      else if (name === 'DTSTART') cur.starts = iso(value);
      else if (name === 'DTEND') cur.ends = iso(value);
    }
  }
  return events;
}
