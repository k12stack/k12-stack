// Student Records Stack (app id `student_records`, module `student`; its own stack in 0099, default chief the CAO).
// Students, families and custody -- the records a student keeps across every class and every year, which is why
// they are not inside the LMS. This is where the SIS grows: attendance, discipline, fees, scheduling, immunisations,
// special programs, PEIMS and transcripts are not built. The parent-rights engine (0073) already defines portal
// areas for several of them and only grades has data behind it, in Teaching and Learning.
import { $, main, esc, day, when, sel, act, rpc, bind, toast, pill, status, table, kpis, head, card,
         formDialog, closeDialog } from '../ui.js';

const link = (page, html) => `<a href="#/student_records/${page}">${html}</a>`;
const soft = async (p, d) => { try { return await p; } catch { return d; } };
// the server returns jsonb arrays that may arrive as a string, as elsewhere in the app
const list = v => Array.isArray(v) ? v : (typeof v === 'string' ? JSON.parse(v || '[]') : []);

// Every student the district holds, with who may see what behind each one.
async function studentsPage() {
  const [kids, gl] = await Promise.all([
    soft(sel('students', '*', q => q.order('last_name').order('first_name')), []),
    soft(sel('student_guardians', 'student,guardian,is_primary,identity_verified,pickup'), [])]);
  const guardians = Object.fromEntries((await soft(sel('guardians', 'id,full_name,email'), [])).map(g => [g.id, g]));
  const forStudent = s => gl.filter(x => x.student === s.id);
  main().innerHTML = head('Students',
      'The district\'s students, and the adults recorded against each one. Who may see what is decided by the parent-rights engine and logged every time it is read, so this screen shows the record rather than deciding anything.') +
    kpis([{ label: 'Students', value: kids.length },
          { label: 'Adults on file', value: Object.keys(guardians).length },
          { label: 'Verified in person', value: gl.filter(x => x.identity_verified).length, tone: 'ok',
            sub: 'identity checked by the campus office' },
          { label: 'Not cleared for pickup', value: gl.filter(x => !x.pickup).length,
            tone: gl.some(x => !x.pickup) ? 'warn' : 'ok', sub: 'by court order or district record' }]) +
    card('Students', table(kids, [
      { h: 'Student', html: s => `<b>${esc(s.first_name)} ${esc(s.last_name)}</b><div class="small muted">${esc(s.local_id || '')}</div>` },
      { h: 'Grade', k: 'grade' },
      { h: 'Adults on file', html: s => forStudent(s).map(x =>
          `${esc(guardians[x.guardian]?.full_name || 'someone')}${x.is_primary ? ' ' + pill('Primary') : ''}${x.pickup ? '' : ' ' + pill('No pickup', 'warn')}`).join('<br>') || '<span class="muted">None recorded</span>' },
      { h: 'Portal', html: s => link('families', 'Families') }],
      { empty: 'No students loaded yet. Bring them in from Import, or the SIS once it is connected.' })) +
    `<p class="muted small">Attendance, discipline, fees, scheduling and transcripts are not built. What exists today is the student, the adults around them, and what each adult may see.</p>`;
}

const REG_TONE = { Registered: 'ok', 'Welcome sent': 'warn', 'Link expired': 'bad', 'Not invited yet': '' };
async function familiesPage(only = null) {
  let r;
  try { r = await rpc('family_registration_status'); } catch (e) { main().innerHTML = head('Families') + `<div class="notice">${esc(e.message)}</div>`; return; }
  if (r.allowed === false) { main().innerHTML = head('Families') + `<div class="notice">${esc(r.reason)}</div>`; return; }
  const all = list(r.families);
  const fams = only ? all.filter(f => f.status === only) : all;
  const n = st => all.filter(f => f.status === st).length;
  const k = st => `<a href="#" data-only="${esc(st)}">${n(st)}</a>`;
  const MODE = { off: 'Off', manual: 'Sent by the office', on_verification: 'Sent when a parent is verified' };
  main().innerHTML = head('Families', 'Verified parents and guardians, and whether they have registered for the family portal. Welcome emails carry a one-time link; parents can also sign in with the email on file.',
      `<button class="primary" id="welcome" ${r.mode === 'off' ? 'disabled' : ''}>Send welcome emails</button>`) +
    kpis([{ label: 'Registered', value: k('Registered') }, { label: 'Welcome sent', value: k('Welcome sent') },
          { label: 'Link expired', value: k('Link expired'), tone: n('Link expired') ? 'warn' : '' }, { label: 'Not invited yet', value: k('Not invited yet') }]) +
    `<div class="cols">${card('Family portal link', `<p class="small">Put this on the campus and district websites.</p><p><code>${esc(r.link)}</code>
        <button class="ghost sm" id="copylink">Copy</button></p>`)}
      ${card('Welcome emails', `<p class="small">Now: <b>${esc(MODE[r.mode] || r.mode)}</b>.</p>
        <label class="small">Change <select id="mode">${Object.entries(MODE).map(([v, l]) => `<option value="${v}" ${v === r.mode ? 'selected' : ''}>${esc(l)}</option>`).join('')}</select></label>
        <p class="small muted">Set by Campus Services. Links expire after the number of days in Settings › Parent portal.</p>`)}</div>` +
    card(only ? `Families: ${only}` : 'Families', table(fams, [{ h: 'Parent or guardian', html: x => `<b>${esc(x.name)}</b><div class="small muted">${esc(x.email)}</div>` },
      { h: 'Students', v: x => x.students }, { h: 'Campus', v: x => x.campus }, { h: 'Status', html: x => pill(x.status, REG_TONE[x.status]) },
      { h: 'Last email', v: x => x.last_sent ? when(x.last_sent) : '' },
      { h: '', html: x => x.status !== 'Registered' && r.mode !== 'off' ? `<button class="ghost sm" data-one="${esc(x.guardian)}">${x.last_sent ? 'Send a new link' : 'Send welcome'}</button>` : '' }],
      { empty: 'No verified families yet. Verify parents on enrollment, or load them from Import › Parents and guardians.' }));
  bind('[data-only]', 'click', (e, el) => familiesPage(only === el.dataset.only ? null : el.dataset.only));
  bind('#copylink', 'click', async () => { try { await navigator.clipboard.writeText(r.link); toast('Copied.', 'ok'); } catch { toast(r.link); } });
  bind('#mode', 'change', (e, el) => act('set_setting', { p_key: 'family_welcome_mode', p_value: el.value }, 'Saved'));
  bind('[data-one]', 'click', (e, b) => act('send_family_welcome', { p_guardian: b.dataset.one }, 'Welcome email sent'));
  bind('#welcome', 'click', () => openDialog('Send welcome emails', `<p>Every verified parent at your campuses who hasn't registered gets an email with a one-time link to the family portal.
      Parents whose link is still good are skipped.</p><p class="small muted">${n('Not invited yet') + n('Link expired')} parents will get one.</p>
      <p class="formactions"><button class="ghost" id="wx">Cancel</button><button class="primary" id="wgo">Send</button></p>`, dlg => {
    dlg.querySelector('#wx').addEventListener('click', closeDialog);
    dlg.querySelector('#wgo').addEventListener('click', async () => {
      try { const x = await rpc('send_family_welcomes', {}); if (x.allowed === false) return toast(x.reason, 'bad');
        closeDialog(); toast(`${x.queued} welcome email${x.queued === 1 ? '' : 's'} sent.`, 'ok'); familiesPage(); }
      catch (err) { toast(err.message, 'bad'); }
    });
  }));
}

const pages = { Students: studentsPage, Families: () => familiesPage() };
export default pages;
