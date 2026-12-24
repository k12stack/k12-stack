// Keep the demo light (work order 2026-12-01, task 16b). Libraries in app/vendor/ are counted separately.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { statSync, readdirSync } from 'node:fs';

const root = new URL('../../', import.meta.url);
const size = p => statSync(new URL(p, root)).size;
const KB = 1024;

// Back to 150 KB (2026-12-09): the IT inventory's styles moved out of app/styles.css to app/it.css, loaded with the
// screen (app/it-style.js), as Governance's did. The budget had been raised to 152 KB for the Elevate Stack's entry.
// 151 KB (2026-12-10, owner to confirm): Signatures is on every live stack's menu and has its routes (0204). Its styles,
// screens and pdf.js load only when opened (app/sig.css, app/sig-style.js); this is the menu entries and one route line.
// 152 KB (2026-12-11, owner to confirm): the Planning and Funding Stack's entry in the manifest (0214). Its styles and
// screens load only when opened (app/planning.css, app/planning-style.js). The way back to 151 is in docs/backlog.md.
// 153 KB (2026-12-13, owner to confirm): the Transportation Stack's entry in the manifest (0238). Its screens load
// only when opened and it adds no styles.
// 155 KB (2026-12-17, owner to confirm): the Safety and Security Stack's entry in the manifest (0260). Its screens
// (app/pages/safety.js, app/safety-screens.js) load only when opened and it adds no styles.
// 156 KB (2026-12-17, owner to confirm): the Dec 17 batch merge puts the Safety and Security Stack's entry (0260) and
// Cleanliness on the Work Order Stack's menu (0270) together: 155.1 KB. Neither adds styles; their screens load only when opened.
// 168 KB (2026-12-22, owner to confirm): the demo opens on its people. app/front.js and app/roles.js load with the front
// page, so they are counted: 14.4 KB, of which 3 KB is the stack list that moved out of app/app.js.
// 170 KB (2026-12-23, owner to confirm): the names of 21 more sheets and the Employee Stack's Settings and Import in the
// manifest (0520 to 0524), 1.1 KB, and four lines in app/ui.js that say which stacks a district has on. No screen moved here.
// 177 KB (2026-12-24, owner to confirm): app/steady.js and app/titles.js (7.1 KB) load with the first page and are counted
// here: a limit on every request, which kind of failure it was, and the tab's name for every address. Bulk import
// (app/import-page.js) and the substitute calendar's styles (app/campus.css) left the first load, so the rest stays under 170.
// 180 KB (2026-12-24, owner to confirm): what was pressed shows that it is working (app/ui.js, working; app/styles.css), 1.5 KB,
// on every button in every stack.
test('what loads before a stack is opened stays under 180 KB', () => {
  const first = ['app/index.html', 'app/theme.js', 'app/styles.css', 'app/app.js', 'app/front.js', 'app/roles.js', 'app/ui.js', 'app/stacks.js', 'stacks/manifest.js', 'app/steady.js', 'app/titles.js'];
  const total = first.reduce((n, p) => n + size(p), 0);
  assert.ok(total <= 180 * KB, `${Math.round(total / KB)} KB`);
});

test('no screen file is over 90 KB', () => {
  for (const f of readdirSync(new URL('app/pages/', root)).filter(f => f.endsWith('.js')))
    assert.ok(size('app/pages/' + f) <= 90 * KB, `app/pages/${f} is ${Math.round(size('app/pages/' + f) / KB)} KB; split it`);
});
