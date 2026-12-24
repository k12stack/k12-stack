// The Board stack's steps as plain data (0301, 0362 to 0364): the server answers a screen with its tiles, records and
// steps, and a step says which function to call and where each answer goes. The iPhone app builds the call with the same
// rules (GovernanceScreens.swift). Nothing here touches the page, so app/tests/gov-steps.test.mjs checks it as it is.

import { districtIso } from './today.js';
const words = v => String(v ?? '').trim();
/** Whether a field is asked, given the other answers. */
export const asked = (f, values) => !f.when || words(values[f.when.field]) === words(f.when.is);

const set = (o, path, v) => { const k = path.split('.'), last = k.pop(); for (const p of k) o = o[p] && typeof o[p] === 'object' ? o[p] : (o[p] = {}); o[last] = v; };
const get = (o, path) => path.split('.').reduce((x, k) => x?.[k], o);
const push = (o, path, v) => set(o, path, [...(get(o, path) || []), v]);

/** The call's arguments: the step's own, with each answer put where its field says. */
export function stepArgs(action, values) {
  const args = structuredClone(action.args || {});
  for (const f of action.fields || []) {
    const raw = asked(f, values) ? words(values[f.name]) : '', at = f.arg || f.name, as = f.as || 'text';
    if (!raw) { if (!['flag', 'push', 'add'].includes(as) && f.blank !== 'omit') set(args, at, f.blank === 'empty' ? '' : null); continue; }
    if (as === 'number' || as === 'int') {
      const n = Number(raw.replace(/[$,]/g, ''));
      if (!Number.isFinite(n) || (as === 'int' && !Number.isInteger(n))) throw new Error(`${f.label}: write a ${as === 'int' ? 'whole ' : ''}number.`);
      set(args, at, n);
    } else if (as === 'bool') set(args, at, /^(yes|true)$/i.test(raw));
    else if (as === 'list') set(args, at, raw.split(/[,\n]/).map(x => x.trim()).filter(Boolean));
    else if (as === 'flag') { if (/^(yes|true)$/i.test(raw)) push(args, at, f.item); }
    else if (as === 'add') push(args, at, raw);
    else if (as === 'push') push(args, at, { ...(f.item || {}), [f.key || 'value']: raw });
    else set(args, at, f.kind === 'datetime' ? districtIso(raw) : raw);
  }
  return args;
}

/** The labels of the required fields that are asked and not answered. */
export const missing = (action, values) => (action.fields || []).filter(f => f.required && asked(f, values) && !words(values[f.name])).map(f => f.label);

/** The words said after a step: {key} is filled from the server's reply. */
export const doneWords = (action, reply) => words(String(action.done || 'Done.').replace(/\{([^}]+)\}/g, (_, k) => {
  const v = reply?.[k]; return v == null ? '' : /^\d{4}-\d\d-\d\d$/.test(v) ? new Date(v + 'T12:00:00').toLocaleDateString('en-US', { month: 'short', day: 'numeric', year: 'numeric' }) : String(v); })
  .replace(/ {2,}/g, ' ').replace(/ ([.:])/g, '$1')) || 'Done.';

/** A screen's name as it stands in a web address. */
export const slug = s => String(s).toLowerCase().replace(/[^a-z0-9]+/g, '-');
