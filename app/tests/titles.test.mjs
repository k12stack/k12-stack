// Every address names its own tab the moment it opens (live audit, Dec 24).
import test from 'node:test';
import assert from 'node:assert/strict';
import { titleFor } from '../titles.js';
import { MENUS, STACK_NAMES } from '../stacks.js';

const slug = v => v.toLowerCase().replace(/[^a-z0-9]+/g, '-');
test('every screen of every stack has a title that names the screen and the stack', () => {
  let n = 0;
  for (const id of Object.keys(STACK_NAMES)) for (const v of MENUS[id] || []) { n++; assert.equal(titleFor(`#/${id}/${slug(v)}`), `${v} · ${STACK_NAMES[id].replace(/ Stack$/, '')} · K12 Stack`); }
  assert.ok(n > 150, String(n));
  assert.equal(titleFor('#/hr'), `${MENUS.hr[0]} · ${STACK_NAMES.hr.replace(/ Stack$/, '')} · K12 Stack`);
});
test('every page outside the stacks has its own title', () => {
  const pages = ['', '#/all', '#/start', '#/setup/new', '#/setup', '#/setup/lists', '#/api', '#/public', '#/careers/demo/J-1', '#/careers/profile', '#/careers/me', '#/reference/x', '#/sign/x', '#/verify/x', '#/me/security',
    ...['family', 'student', 'teacher', 'jobs', 'rentals', 'records', 'board', 'policies', 'grievance', 'trustee', 'plans', 'contractor', 'bids', ''].map(p => '#/d/demo/' + p)];
  const t = pages.map(titleFor);
  assert.equal(new Set(t).size, t.length, t.join('\n'));
  assert.ok(t.every(x => /^[A-Z].* · K12 Stack$/.test(x)), t.join('\n'));
  assert.equal(titleFor('#/'), titleFor('')); assert.equal(titleFor('#/d/demo/family?s=1&t=grades'), 'Family page · K12 Stack'); assert.equal(titleFor('#/nowhere'), 'K12 Stack');
});
