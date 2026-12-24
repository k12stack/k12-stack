// The district's own counts and limits (0366, 0367), on Attendance and on Discipline. A person enters what the law or the
// district's policy says and where it was read; someone else confirms it. Nothing here knows a number by itself.
import { zone } from './today.js';
import { esc, day, rpc, bind, toast, pill, table, card, openDialog, closeDialog, formDialog } from './ui.js';

export const list = v => Array.isArray(v) ? v : [];
export const today = () => new Date().toLocaleDateString('en-CA', { timeZone: zone.tz });
export const days = n => `${n} ${Number(n) === 1 ? 'day' : 'days'}`;
export const UNVERIFIED = 'UNVERIFIED — LEGAL REVIEW REQUIRED';
/** Calls the server, says what it answered, and refreshes the screen. A refusal is shown and the form stays open. */
export async function send(fn, params, ok, again) {
  try {
    const x = await rpc(fn, params);
    if (x?.allowed === false) { toast(x.reason, 'bad'); return x; }
    closeDialog(); toast(x?.note || ok, 'ok'); again?.(x); return x;
  } catch (e) { toast(e.message, 'bad'); return null; }
}

export function limitsCard(title, d, lead) {
  return card(title, `<p class="small">${lead}</p>` + table(list(d.limits), [
    { h: 'Limit', html: l => `<b>${esc(l.words)}</b>${l.effect ? `<div class="small muted">${l.effect === 'refuse' ? 'Past it: refused' : `Past it: ${esc(l.office === 'Principal' ? 'the principal' : l.office)} decides`}</div>` : ''}` },
    { h: 'Where it is written', html: l => `${l.url ? `<a href="${esc(l.url)}" target="_blank" rel="noopener">${esc(l.basis)}</a>` : esc(l.basis)}<div class="small muted">${esc(l.source)}, read ${esc(day(l.read_on))}${l.counsel ? `. Counsel: ${esc(l.counsel)}` : ''}</div>` },
    { h: 'Status', html: l => l.status === 'Confirmed' ? `${pill('In force', 'ok')}<div class="small muted">${esc(l.confirmed_by || '')}, ${esc(day(l.confirmed_on))}${l.coming_out ? '. Someone asked to take it out' : ''}</div>` : `${pill('Not in force', 'warn')}<div class="small muted">${esc(l.mark || '')}</div>` },
    { h: '', html: l => !d.can_rules && !d.can_confirm ? '' : `${l.status !== 'Confirmed' ? (l.mine ? '<span class="small muted">Someone else confirms it</span> ' : `<button class="ghost sm" data-lok="${l.id}" aria-label="Confirm: ${esc(l.words)}">Confirm</button> `) : ''}<button class="ghost sm" data-lout="${l.id}" aria-label="Take out: ${esc(l.words)}">Take out</button>` }],
    { search: false, empty: 'None entered. Nothing is built in, because the official text has to be read and confirmed first.' }),
    d.can_rules ? '<button class="ghost sm" id="newlimit">Add</button>' : '');
}

const boxes = (name, legend, options) => options.length ? `<fieldset class="full"><legend>${esc(legend)}</legend>${options.map(o => `<label class="check"><input type="checkbox" name="${name}" value="${esc(o.code)}"> ${esc(o.label)}</label>`).join('')}</fieldset>` : '';
const pick = (name, label, options, help = '') => `<label>${esc(label)}<select name="${name}">${options.map(o => `<option value="${esc(o[0])}">${esc(o[1] ?? o[0])}</option>`).join('')}</select>${help ? `<small>${esc(help)}</small>` : ''}</label>`;
const box = (name, label, type = 'text', more = '', help = '') => `<label>${esc(label)}<input name="${name}" type="${type}" ${more}>${help ? `<small>${esc(help)}</small>` : ''}</label>`;
const EFFECT = [['refuse', 'It is refused'], ['office', 'An office decides']], OFFICE = [['Student Services'], ['Principal']], KIND = [['school', 'School days'], ['calendar', 'Calendar days']];
const KINDS = {
  attendance: { mark: 'A number of unexcused absences', paper: 'A paper the referral file must hold' },
  discipline: { longest: 'The longest a removal may be', grades: 'Grades where an action is limited', paper: 'What must exist before an action', due: 'A reminder with a date' },
};
function fieldsFor(area, kind, d) {
  const actions = boxes('actions', 'Which actions? None picked means every removal', list(d.actions)), grades = box('grades', 'Grades, with commas', 'text', kind === 'grades' ? 'required placeholder="PK, K, 1"' : 'placeholder="Every grade"');
  if (kind === 'mark') return box('absences', 'Unexcused absences', 'number', 'min="1" required') + box('within_days', 'In how many calendar days', 'number', 'min="1"', 'Blank counts the whole school year.')
    + pick('step', 'The step it asks for', [['Notice', 'Notice to the parent'], ['Call'], ['Meeting'], ['Prevention plan'], ['Referral review']]) + box('due_days', 'Within how many days', 'number', 'min="0"', 'Blank if none is given.') + pick('day_kind', 'Counted in', KIND);
  if (kind === 'longest') return box('label', 'Short name', 'text', 'required') + box('days', 'Days at most', 'number', 'min="0.5" step="0.5" required') + pick('per', 'Counted over', [['incident', 'One incident'], ['year', 'The school year']])
    + pick('effect', 'Past it', EFFECT) + pick('office', 'If an office decides, which', OFFICE) + grades + actions;
  if (kind === 'grades') return box('label', 'Short name', 'text', 'required') + grades + pick('effect', 'In those grades', EFFECT) + pick('office', 'If an office decides, which', OFFICE) + actions + boxes('behaviors', 'Behaviors this does not limit', list(d.behaviors));
  if (kind === 'due') return box('label', 'What is due', 'text', 'required') + pick('step', 'It is a', [['Conference'], ['Notice to the parent'], ['Review'], ['Other']]) + box('due_days', 'Days', 'number', 'min="0" required') + pick('day_kind', 'Counted in', KIND)
    + pick('due_from', 'Counted from', [['decided', 'The decision'], ['first day', 'The first day'], ['last day', 'The last day']]) + pick('repeats', 'Comes back while the removal lasts', [['', 'No'], ['1', 'Yes']]) + grades + actions;
  return box('label', 'What must exist', 'text', 'required') + (area === 'discipline' ? grades + actions : '');
}
function limitForm(area, d, again) {
  const show = kind => openDialog('Add a limit', `<p class="muted">Enter what you read at its source. It counts nothing until someone else confirms it.</p><form id="limform" class="grid2">
    <label class="full">What is it?<select name="kind">${Object.entries(KINDS[area]).map(([v, l]) => `<option value="${v}" ${v === kind ? 'selected' : ''}>${esc(l)}</option>`).join('')}</select></label>
    ${fieldsFor(area, kind, d)}
    ${pick('source', 'It comes from', [['District policy'], ['Law']])}${box('read_on', 'The day you read it', 'date', `value="${today()}" max="${today()}" required`)}
    ${box('basis', 'Where it is written', 'text', 'required', 'The section, or the policy and the day it was adopted.')}${box('url', 'Official page, for the law', 'url', 'placeholder="https://statutes.capitol.texas.gov/..."')}
    <div class="full formactions"><button type="button" class="ghost" id="limx">Cancel</button><button class="primary">Add</button></div></form>`, dlg => {
    const f = dlg.querySelector('#limform');
    f.kind.addEventListener('change', () => show(f.kind.value));
    dlg.querySelector('#limx').addEventListener('click', closeDialog);
    f.addEventListener('submit', e => { e.preventDefault(); const v = new FormData(f), p = { area };
      for (const [k, x] of v) if (!['actions', 'behaviors', 'grades', 'repeats'].includes(k) && x !== '') p[k] = x;
      if (!p.due_days) delete p.day_kind;
      p.actions = v.getAll('actions'); p.behaviors = v.getAll('behaviors'); p.grades = String(v.get('grades') || '').split(',').map(g => g.trim()).filter(Boolean); p.repeats = !!v.get('repeats');
      send('save_student_limit', { p }, 'Added', again); });
  });
  show(Object.keys(KINDS[area])[0]);
}
export function bindLimits(area, d, again) {
  bind('#newlimit', 'click', () => limitForm(area, d, again));
  bind('[data-lok]', 'click', (e, b) => { const l = d.limits.find(x => x.id === b.dataset.lok), law = l.source === 'Law';
    formDialog('Confirm this limit', law ? [{ name: 'c', label: 'Who in counsel confirmed it, when, and where the answer is kept', full: true, required: true }] : [], 'Confirm',
      f => send('decide_student_limit', { p_id: l.id, p_decision: 'Confirmed', p_counsel: f.c || null }, 'In force', again),
      `${esc(l.words)}. Read it yourself first: ${esc(l.basis)}. Once confirmed, K12 Stack follows it.`); });
  bind('[data-lout]', 'click', (e, b) => { const l = d.limits.find(x => x.id === b.dataset.lout);
    formDialog('Take this limit out', [], 'Take it out', () => send('decide_student_limit', { p_id: l.id, p_decision: 'Retired' }, 'Taken out', again),
      `${esc(l.words)}.${l.status === 'Confirmed' ? ' Two people take out a limit that is in force. It stays until the second one agrees.' : ''}`); });
}
