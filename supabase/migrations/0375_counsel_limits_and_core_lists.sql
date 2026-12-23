-- 0375: counsel confirms a limit in K12 Stack, and Core's four lists on the phone
-- (docs/work-orders/2026-12-23-web-and-phone-in-step.md). Modules `student` (the limits and the to-do), `governance` (the
-- screen, beside counsel's Legal holds and Grievances), `core` and `finance` (an award's entries).
--
-- What was wrong, reproduced on a copy of the demo before this file:
--   - decide_student_limit (0366) lets the district's counsel confirm an attendance count or a discipline limit, and no menu
--     took counsel to either list. Attendance and Discipline ask for a capability counsel does not hold, on the website and
--     the phone. A district with one person in Student Services could enter a limit and nobody could confirm it, so nothing
--     was ever in force;
--   - nobody was told that a limit was waiting;
--   - the org chart, job titles, approval paths and stacks of Core were on the website only. app_screens held no row for Core,
--     so the phone had no list to read or to share;
--   - an award on the phone showed what was spent and not the entries behind the number, which the website opens (0357).
--
-- What is built: Board and Governance > Limits to confirm, one server answer drawn by the website and the iPhone. It holds
-- the district's own entries, where each is written and who entered it. No student is on it. The rules are 0366's and do
-- not change: whoever entered a limit never confirms it, and two people take one out. The superintendent may read it.

create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text, p_times int default 1) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> p_times then raise exception '0375: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;

-- ================================================================== who it is for
-- 'counsel' is anyone who holds a legal role, the records officer too (0281). Only the lawyer answers a limit.
do $$ begin
  perform pg_temp.swap('_stack_parts_stack_now(text)', $x$    union select 'manager' from r where rnk >= 3 or chief$x$,
    $x$    union select 'lawyer' from me where p_stack = 'governance' and _holds_legal_role(me.id, 'legal_counsel')
    union select 'manager' from r where rnk >= 3 or chief$x$);
end $$;
insert into app_menu_screens (stack, screen, needs) values
  ('governance', 'Limits to confirm', array['part:lawyer']::text[]);
select _register_app_screen('governance', 'Limits to confirm', 'Board and Governance', 'Limits to confirm', 'checkmark.seal', '_app_menu_may(text,text)', 178);

-- ================================================================== the screen
create function _gov_desk_limits() returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id(); lawyer boolean := _holds_legal_role(me, 'legal_counsel'); rows_ jsonb;
begin
  if not (lawyer or coalesce(current_level(), 0) = 5) then return null; end if;
  select coalesce(jsonb_agg(jsonb_build_object('waits', l.status <> 'Confirmed', 'row', _gc_row(jsonb_build_object('id', l.id, 'title', _limit_words(l),
      'detail', concat_ws(' · ', case l.area when 'attendance' then 'Attendance' else 'Discipline' end, l.source, 'Entered by ' || (select _hire_strip(full_name) from people where id = l.entered_by) || ' on ' || _gc_day(l.entered_at::date)),
      'status', case when l.status = 'Confirmed' and l.retire_by is not null then 'In force. Someone asked to take it out' when l.status = 'Confirmed' then 'In force' when l.entered_by = me then 'You entered it. Someone else confirms it' else 'Not in force' end,
      'tone', case when l.status = 'Confirmed' and l.retire_by is null then 'ok' else 'warn' end,
      'link', l.url, 'link_label', case when l.url is not null then 'Open the official page' end,
      'facts', jsonb_build_array(jsonb_build_array('Name', l.label), jsonb_build_array('Where it is written', l.basis), jsonb_build_array('Read there on', _gc_day(l.read_on)),
        jsonb_build_array('Past it', case l.effect when 'refuse' then 'Refused' when 'office' then case l.office when 'Principal' then 'The principal' else l.office end || ' decides' end),
        jsonb_build_array('Confirmed', case when l.status = 'Confirmed' then _gc_day(l.confirmed_at::date) || ' by ' || (select _hire_strip(full_name) from people where id = l.confirmed_by) end),
        jsonb_build_array('Counsel', case when l.counsel is not null then l.counsel when l.source = 'Law' then 'UNVERIFIED — LEGAL REVIEW REQUIRED' end)),
      'actions', case when not lawyer then '[]'::jsonb else
        case when l.status <> 'Confirmed' and l.entered_by <> me then jsonb_build_array(_gc_a('ok', 'Confirm', 'decide_student_limit', jsonb_build_object('p_id', l.id, 'p_decision', 'Confirmed'),
            jsonb_build_array(_gc_f('c', 'Where your answer is kept', 'text', false, null, '{"arg": "p_counsel", "help": "A memo or an email, and its date. Left blank, this records your name and today."}')),
            jsonb_build_object('style', 'primary', 'title', 'Confirm this limit', 'submit', 'Confirm', 'done', 'It is in force now.', 'confirm', 'Read it at its source first: ' || l.basis || '. Once you confirm it, K12 Stack follows it.'))) else '[]'::jsonb end
        || case when l.status = 'Confirmed' and l.retire_by is not null then jsonb_build_array(_gc_a('keep', 'Keep it', 'decide_student_limit', jsonb_build_object('p_id', l.id, 'p_decision', 'Confirmed'), '[]', '{"done": "It stays in force."}')) else '[]'::jsonb end
        || case when l.status = 'Confirmed' and l.retire_by = me then '[]'::jsonb else jsonb_build_array(_gc_a('out', 'Take it out', 'decide_student_limit', jsonb_build_object('p_id', l.id, 'p_decision', 'Retired'), '[]',
            jsonb_build_object('style', 'destructive', 'submit', 'Take it out', 'done', '{note}', 'confirm', case when l.status <> 'Confirmed' then 'It never came into force. Student Services can enter it again.'
              when l.retire_by is not null then 'Someone asked for this. You are the second person, so it comes out now.' else 'Two people take out a limit that is in force. It stays until the second one agrees.' end))) end end))) order by l.area, l.kind, l.absences, l.label), '[]')
    into rows_ from student_limits l where l.status <> 'Retired';
  return jsonb_build_object('title', 'Limits to confirm', 'private', true,
    'intro', 'Counts and limits that Student Services entered from the law or district policy, for attendance and discipline. One counts nothing until someone other than the person who entered it confirms it.',
    'note', 'K12 Stack has not read these laws and suggests no number. Read each one at its source before you confirm it.',
    'tiles', jsonb_build_array(
      _gc_tile('Waiting', (select count(*) from jsonb_array_elements(rows_) x where (x ->> 'waits')::boolean)::text, case when exists (select 1 from jsonb_array_elements(rows_) x where (x ->> 'waits')::boolean) then 'warn' else 'ok' end),
      _gc_tile('In force', (select count(*) from jsonb_array_elements(rows_) x where not (x ->> 'waits')::boolean)::text)),
    'sections', jsonb_build_array(
      _gc_sec('Waiting to be confirmed', (select coalesce(jsonb_agg(x -> 'row' order by o), '[]') from jsonb_array_elements(rows_) with ordinality y(x, o) where (x ->> 'waits')::boolean), 'Nothing is waiting.'),
      _gc_sec('In force', (select coalesce(jsonb_agg(x -> 'row' order by o), '[]') from jsonb_array_elements(rows_) with ordinality y(x, o) where not (x ->> 'waits')::boolean), 'None. Nothing is built in.', '{"footer": "Student Services enters a limit, and corrects one by entering it again, under Attendance and Discipline in Student Records."}')));
end $$;
do $$ begin
  perform pg_temp.swap('_gov_desk(text,text,text)', $x$when 'Legal holds' then _gov_desk_holds(p_ref) end;$x$, $x$when 'Legal holds' then _gov_desk_holds(p_ref) when 'Limits to confirm' then _gov_desk_limits() end;$x$);
  perform pg_temp.swap('governance_app_screen(text,text,text)', $x$'Records', 'Legal holds') then$x$, $x$'Records', 'Legal holds', 'Limits to confirm') then$x$);
end $$;

-- ================================================================== and on counsel's to-do list
create function student_limits_todo(p_args jsonb) returns table (key text, title text, detail text, due date, link text)
language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id(); n int;
begin
  if not _holds_legal_role(me, 'legal_counsel') then return; end if;
  select count(*) into n from student_limits l where (l.status = 'Not confirmed' and l.entered_by <> me) or (l.status = 'Confirmed' and l.retire_by <> me);
  if n > 0 then
    return query select 'student-limits', format('Attendance and discipline limits waiting for you: %s', n), 'A limit counts nothing until someone who didn''t enter it confirms it.', null::date, '#/governance/limits-to-confirm';
  end if;
end $$;
select _register_provider('todo', 'student.limits', 'student', 'student_limits_todo(jsonb)', 'Attendance counts and discipline limits waiting for counsel');

-- ================================================================== Core's lists, to read on the phone
-- The four lists the website lets an administrator download (0368), for the superintendent, who reads everything, and the
-- System Architects. To read and to share: changing the structure stays on the website, where the System Architect signs in
-- with a second step.
create function _core_lists_may() returns boolean language sql stable security definer set search_path = public as $$
  select coalesce(current_level() in (5, 6), false)
$$;
create function core_app_screen(p_screen text, p_ref text default null, p_q text default null) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare o jsonb; elsewhere text := 'Changes are made on the K12 Stack website.';
begin
  if p_screen is null or p_screen not in ('Org chart', 'Job titles', 'Approval paths', 'Stacks') then
    return jsonb_build_object('allowed', false, 'reason', 'There is no Core screen by that name.'); end if;
  if not _core_lists_may() then
    return jsonb_build_object('allowed', false, 'reason', 'This is for the superintendent and the System Architects.'); end if;
  o := case p_screen
    when 'Org chart' then jsonb_build_object('intro', 'Who reports to whom, office by office. ' || elsewhere, 'sections',
      (select coalesce(jsonb_agg(_gc_sec(z.name, z.rws, 'Nothing reports here yet.') order by z.o, z.name), '[]') from (
         select h.name, case h.kind when 'board' then 1 when 'superintendent' then 2 else 3 end o,
                (select jsonb_agg(_gc_row(jsonb_build_object('id', u.id, 'title', _hire_strip(u.name), 'detail', initcap(u.kind), 'facts', jsonb_build_array(jsonb_build_array('Reports to', _hire_strip(h.name)),
                    jsonb_build_array('Head', coalesce((select _hire_strip(p.full_name) from people p where p.id = u.head_person), 'Not named'))))) order by u.kind, u.name) from org_units u where u.reports_to = h.id) rws
           from org_units h where h.kind in ('board', 'superintendent', 'chief') or exists (select 1 from org_units u where u.reports_to = h.id)
         union all
         select 'Reports to nobody', 0, (select jsonb_agg(_gc_row(jsonb_build_object('id', u.id, 'title', _hire_strip(u.name), 'detail', initcap(u.kind))) order by u.name) from org_units u where u.reports_to is null)) z))
    when 'Job titles' then jsonb_build_object('intro', 'The district''s own titles. Each works at one base role, which sets what it may do. The finance chief sets approval limits. ' || elsewhere, 'sections',
      (select coalesce(jsonb_agg(_gc_sec(z.base, z.rws) order by z.o, z.base), '[]') from (
         select r.base, min(array_position(array['Clerk', 'Specialist', 'Manager', 'Assistant Director', 'Director', 'Principal', 'Assistant Principal', 'Counselor', 'Administrative Assistant', 'Attendance Clerk', 'Teacher', 'Instructional Aide', 'Substitute'], r.base)) o,
                jsonb_agg(_gc_row(jsonb_build_object('id', r.name, 'title', r.name, 'facts', jsonb_build_array(jsonb_build_array('Base role', r.base), jsonb_build_array('Approval limit', case when coalesce(r.approval_limit, 0) > 0 then _gc_money(r.approval_limit) else 'Default' end)))) order by r.name) rws
           from roles r group by r.base) z))
    when 'Approval paths' then jsonb_build_object('intro', 'Who may take each official action. Approval limits, the board threshold and "no one approves their own work" always apply on top. ' || elsewhere, 'sections',
      (select coalesce(jsonb_agg(_gc_sec(upper(left(z.area, 1)) || replace(substr(z.area, 2), '_', ' '), z.rws) order by z.area), '[]') from (
         select split_part(a.action, '.', 1) area, jsonb_agg(_gc_row(jsonb_build_object('id', a.id::text, 'title', a.action, 'detail', case when a.person_id is not null then coalesce((select _hire_strip(full_name) from people where id = a.person_id), 'A named person')
                  when a.role_min is not null then a.role_min || ' or above' else 'Level ' || a.level_min || ' and above' end,
                'facts', jsonb_build_array(jsonb_build_array('Department', coalesce((select _hire_strip(name) from org_units where id = a.department), 'Any')), jsonb_build_array('Note', a.note)))) order by a.action, a.id) rws
           from authority_rules a group by 1) z))
    else jsonb_build_object('intro', 'Who runs each stack, from the district''s own org chart, and how the stacks work together. ' || elsewhere, 'sections', jsonb_build_array(
      _gc_sec('Who owns what', (select jsonb_agg(_gc_row(jsonb_build_object('id', c.app_id, 'title', c.name, 'status', case when c.status <> 'live' then 'Coming soon' when h.on_ then 'On' else 'Off' end, 'tone', case when c.status = 'live' and h.on_ then 'ok' end,
          'facts', jsonb_build_array(jsonb_build_array('Chief', coalesce((select string_agg(_hire_strip(m.chief_name), ', ') from stack_chiefs() m where m.app_id = c.app_id), (select d.title || ', suggested' from chief_defaults d where d.id = c.default_chief), 'Not assigned')),
            jsonb_build_array('Departments', (select string_agg(x.department_name, ', ' order by x.sort) from catalog_departments x where x.app_id = c.app_id))))) order by c.sort)
          from stack_catalog c cross join lateral (select exists (select 1 from catalog_departments x join org_stacks s on s.stack_id = x.stack_id where x.app_id = c.app_id and s.org_id = current_org()) on_) h)),
      _gc_sec('How the stacks work together', (select jsonb_agg(_gc_row(jsonb_build_object('id', l.event || '>' || l.to_app, 'title', l.from_name, 'detail', l.purpose, 'facts', jsonb_build_array(jsonb_build_array('Announces', l.event), jsonb_build_array('Heard by', l.to_name)))) order by l.from_name, l.event, l.to_name)
          from (select distinct from_app, from_name, to_app, to_name, event, purpose from stack_relationships where from_app <> to_app) l), 'No links yet.', '{"footer": "Stacks never call each other. One announces an event and the other acts on it, inside the same rules and audit log."}'))) end;
  return jsonb_build_object('allowed', true, 'screen', p_screen, 'stack', 'core', 'title', p_screen) || o;
end $$;
select _register_app_screen('core', 'Org chart', 'Core', 'Org chart', 'person.3.sequence', '_core_lists_may()', 30);
select _register_app_screen('core', 'Job titles', 'Core', 'Job titles', 'person.text.rectangle', '_core_lists_may()', 40);
select _register_app_screen('core', 'Approval paths', 'Core', 'Approval paths', 'arrow.triangle.branch', '_core_lists_may()', 50);
select _register_app_screen('core', 'Stacks', 'Core', 'Stacks', 'square.stack.3d.up', '_core_lists_may()', 60);

-- ================================================================== the entries behind an award's spending, on the phone too
-- The website opens them from the number (0357, grant_costs, which checks who asks). On the phone they are lines of the award, newest first.
create function grant_cost_lines(p_grant text) returns jsonb language sql stable security definer set search_path = public as $$
  with c as (select w.mine, x.r, row_number() over (partition by w.mine order by x.o) n, count(*) over (partition by w.mine) of_
               from (values (true), (false)) w(mine), jsonb_array_elements(coalesce(grant_costs(p_grant, w.mine) -> 'rows', '[]')) with ordinality x(r, o))
  select coalesce(jsonb_agg(jsonb_build_object('title', case when mine then 'Entry ' else 'Counted on no award: entry ' end || (r ->> 'entry') || ', ' || to_char((r ->> 'date')::date, 'FMMon FMDD, YYYY'),
      'detail', concat_ws(' · ', (r ->> 'account') || ' ' || (r ->> 'account_name'), r ->> 'what', 'reverses ' || (r ->> 'reverses'), case when r ->> 'status' = 'Reversed' then 'reversed' end,
        case when n = 50 and of_ > 50 then format('%s older entries are on the K12 Stack website', of_ - 50) end),
      'value', business_app_money((r ->> 'amount')::numeric)) order by mine desc, n), '[]') from c where n <= 50
$$;
do $$ begin
  perform pg_temp.swap('business_app_screen(text)', $x$'lines', (select jsonb_agg(jsonb_build_object('title', 'Object ' || b.object, 'detail', format('Budget %s, spent %s', business_app_money(b.budget), business_app_money(b.actual)),
                                                        'value', business_app_money(b.remaining) || ' left') order by b.object)
                      from grant_budget_to_actual(gr.id) b)))$x$,
    $x$'lines', (select coalesce(jsonb_agg(jsonb_build_object('title', 'Object ' || b.object, 'detail', format('Budget %s, spent %s', business_app_money(b.budget), business_app_money(b.actual)),
                                                        'value', business_app_money(b.remaining) || ' left') order by b.object), '[]') || grant_cost_lines(gr.id)
                      from grant_budget_to_actual(gr.id) b)))$x$);
end $$;

revoke all on function _gov_desk_limits(), student_limits_todo(jsonb), _core_lists_may() from public, anon, authenticated;
revoke all on function core_app_screen(text, text, text), grant_cost_lines(text) from public, anon; grant execute on function core_app_screen(text, text, text), grant_cost_lines(text) to authenticated;
select _hand_functions_to_app();
