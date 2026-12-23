-- 0375: counsel confirms a limit in K12 Stack (docs/work-orders/2026-12-23-web-and-phone-in-step.md). Modules `student`
-- (the limits and the to-do) and `governance` (the screen, beside counsel's Legal holds and Grievances).
--
-- What was wrong, reproduced on a copy of the demo before this file:
--   - decide_student_limit (0366) lets the district's counsel confirm an attendance count or a discipline limit, and no menu
--     took counsel to either list. Attendance and Discipline ask for a capability counsel does not hold, on the website and
--     the phone. A district with one person in Student Services could enter a limit and nobody could confirm it, so nothing
--     was ever in force;
--   - nobody was told that a limit was waiting.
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

revoke all on function _gov_desk_limits(), student_limits_todo(jsonb) from public, anon, authenticated;
select _hand_functions_to_app();
