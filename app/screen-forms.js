// Turns a step a screen describes into the call it makes, the way the phone does (GovernanceScreens.swift): each field
// says where its answer goes (a path into the call's arguments) and how it is sent. Tested in app/tests/shared-screen.test.mjs.
import { districtIso } from './today.js';
const blank = v => !String(v ?? '').trim();
const set = (o, path, v) => { const k = path.split('.'); let at = o; while (k.length > 1) { const x = k.shift(); if (!at[x] || typeof at[x] !== 'object') at[x] = {}; at = at[x]; } at[k[0]] = v; };
const get = (o, path) => path.split('.').reduce((a, k) => a?.[k], o);

export const asked = (f, values) => !f.when || String(values[f.when.field] ?? '') === String(f.when.is ?? '');
export const missing = (fields, values) => fields.filter(f => f.required && asked(f, values) && blank(values[f.name])).map(f => f.label);

/** The step with "{new}" made into a mark of this one attempt, so pressing its button again after a lost reply does it once. */
export const once = action => ({ ...action, args: Object.fromEntries(Object.entries(action.args || {}).map(([k, v]) => [k, v === '{new}' ? crypto.randomUUID() : v])) });

/** The call's arguments: the step's own, with each answer where its field says. Throws in words a person can act on. */
export function buildArgs(action, values) {
  const args = structuredClone(action.args || {});
  for (const k of Object.keys(args)) if (args[k] === '{new}') args[k] = crypto.randomUUID();
  for (const f of action.fields || []) {
    const raw = asked(f, values) ? String(values[f.name] ?? '').trim() : '', arg = f.arg || f.name, as = f.as || 'text';
    if (!raw) { if (as === 'flag' || as === 'push' || f.blank === 'omit') continue; for (const n of arg.split(',')) set(args, n.trim(), f.blank === 'empty' ? '' : null); continue; }
    if (as === 'number' || as === 'int') {
      const n = Number(raw.replace(/[,$]/g, ''));
      if (!Number.isFinite(n) || (as === 'int' && !Number.isInteger(n))) throw new Error(`${f.label}: write a ${as === 'int' ? 'whole ' : ''}number.`);
      set(args, arg, n);
    } else if (as === 'iso') { const d = new Date(raw); if (Number.isNaN(+d)) throw new Error(`${f.label}: choose a day and a time.`); set(args, arg, districtIso(raw));
    } else if (as === 'bool') set(args, arg, /^(true|yes|y)$/i.test(raw));
    else if (as === 'list') set(args, arg, raw.split(/[,\n]/).map(x => x.trim()).filter(Boolean));
    else if (as === 'flag') { if (/^(yes|true)$/i.test(raw)) set(args, arg, [...(get(args, arg) || []), f.item]); }
    else if (as === 'push') set(args, arg, [...(get(args, arg) || []), { ...(f.item || {}), [f.key || 'value']: raw }]);
    else if (as === 'pair') { const [a, ...b] = raw.split('|'); const n = arg.split(','); set(args, n[0].trim(), a.trim() || null); if (n[1]) set(args, n[1].trim(), b.join('|').trim() || null); }
    else set(args, arg, raw);
  }
  return args;
}

/** "{say}" and "{years}" from the server's reply; "{=field}" from an answer */
export const fill = (t, reply = {}, values = {}, fields = []) => String(t || '').replace(/\{(=?)([^}]+)\}/g, (_, mine, k) => {
  if (!mine) return reply?.[k] ?? '';
  const v = values[k] ?? '', o = (fields.find(f => f.name === k)?.options || []).find(x => (x.value ?? x) === v); return o?.label ?? v; }).replace(/ {2,}/g, ' ').trim();
