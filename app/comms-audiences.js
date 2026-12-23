// Who a new message may go to, on the website's New message form (app/pages/comms.js): only the audiences this person
// may reach, from the server's comm_audience_choices (0560), the same list the phone's form is built from. Families and
// staff: a principal's own campus, a department's own (and bus riders for Transportation); Communications reaches all.
// Each option is "kind|which"; a blank "which" is every route for bus riders, or typed below for a class or a student.
export function audienceOptions(c = {}) {
  const out = [];
  for (const k of c.kinds || []) {
    const list = c.lists?.[k.value] || [];
    if (k.value === 'guardians_riders') out.push({ value: 'guardians_riders|', label: `${k.label}: every route` });
    if (list.length) list.forEach(o => out.push({ value: `${k.value}|${o.value}`, label: `${k.label}: ${o.label}` }));
    else if (k.value !== 'guardians_riders') out.push({ value: `${k.value}|`, label: c.typed?.[k.value] ? `${k.label} (type which below)` : k.label });
  }
  return out;
}
