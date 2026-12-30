// New hire papers, the I-9 and personnel files (0870 to 0874) on the website: what the server describes is what the page can do.
import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { buildArgs, missing } from '../screen-forms.js';
import { SCREENS } from './shared-screen-fixtures.js';
const read = p => readFileSync(new URL('../../' + p, import.meta.url), 'utf8');
const steps = (j, out = []) => { if (Array.isArray(j)) j.forEach(x => steps(x, out)); else if (j && typeof j === 'object') { if (j.call && j.fields) out.push(j); Object.values(j).forEach(x => steps(x, out)); } return out; };
const MINE = ['campus/My papers', 'hr/New hires', 'hr/I-9 forms', 'hr/Personnel files'];

test('the W-4 is sent as the person answered it, and exempt sends no filing status', () => {
  const a = steps(SCREENS['campus/My papers']).find(x => x.call === 'file_w4'), base = { year: '2026', p_signed_name: 'Demo Teacher' };
  const sent = buildArgs(a, { ...base, exempt: 'No', status: 'single', two: 'No', children: '2000' });
  assert.equal(sent.p_how, 'self'); assert.equal(sent.p_person, null); assert.equal(sent.p_signed_name, 'Demo Teacher');
  assert.deepEqual(sent.p_form, { form_year: '2026', exempt: 'No', filing_status: 'single', step2_checkbox: 'No', step3_children: '2000' });
  assert.deepEqual(buildArgs(a, { ...base, exempt: 'Yes', status: 'single' }).p_form, { form_year: '2026', exempt: 'Yes' });
  assert.deepEqual(missing(a.fields, { ...base, exempt: 'No' }), ['Step 1(c). Filing status']);
  assert.ok(a.fields.flatMap(f => f.options || []).every(o => typeof o === 'string' || o.value), 'every choice has a value to send');
});
test('no screen asks for a whole Social Security or account number', () => {
  for (const k of MINE) for (const s of steps(SCREENS[k])) for (const f of s.fields) assert.ok(!/social security|account number|routing/i.test(f.label), `${k}: ${f.label}`);
  assert.ok(!/\b\d{3}-\d{2}-\d{4}\b/.test(JSON.stringify(MINE.map(k => SCREENS[k]))));
});
test('the page opens a private paper, takes a file, and leads to the document to sign', () => {
  const js = read('app/shared-screen.js');
  for (const s of MINE.flatMap(k => steps(SCREENS[k]))) assert.ok(!s.kind || js.includes(`'${s.kind}'`), `${s.kind} is drawn on the website`);
  assert.ok(/o\.screen === 'Sign' \? `#\/signatures\?e=\$\{encodeURIComponent\(o\.ref\)\}`/.test(js));
  assert.ok(SCREENS['campus/My papers'].sections[0].rows.some(r => r.open?.screen === 'Sign' && r.open.ref));
  assert.ok(/place\.kind === 'personnel'/.test(read('app/gov-screens.js')));
});
test('a paper is signed on My papers, never ticked off beside it', () => {
  const hr = read('app/pages/hr.js');
  assert.ok(hr.includes("i.paper ? '<a href=\"#/campus/my-papers\">Open My papers</a>' : i.owner === 'employee'"));
  assert.ok(hr.includes("i.paper ? '<a href=\"#/hr/new-hires\">New hires</a>'"));
});
