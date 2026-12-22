-- 0292: the Elevate Stack's website screens on the phone (batch 4 of the native rebuild, 2026-12-21).
-- Overview, Command center, Visits, Calendar, Growth plan, Resources, Student growth, Calibration, Instruction,
-- Frameworks, Assignments, Incentive allotment, Reports and Rules, each rebuilt for the phone. My appraisal was already
-- on the phone (0191). No new reader: every screen reads the same server function the website reads (elevate_home,
-- elevate_command_center, elevate_observations, elevate_calendar, elevate_office, elevate_plan, elevate_resources,
-- elevate_growth, elevate_calibration, elevate_instruction, elevate_frameworks, elevate_framework, elevate_coaches,
-- elevate_tia, elevate_trends, elevate_retention, elevate_esc_summary, elevate_rules), and those functions already
-- return only what the person sees on the website: an appraiser their own people, a teacher their own appraisal and
-- plan, the office stages and dates but not content (Educ. Code 21.355). Every change is the stack's own function,
-- which checks the person's authority again.
--
-- Kept on the website on purpose: everything that changes the Teacher Incentive Allotment (a designation decides
-- teacher pay and its record goes to TEA), and approving a framework or editing its governance record, levels and
-- parts (the district's adoption record, with the board's document). The phone shows both.
--
-- Student growth shows measures and counts only. No student is named in Elevate, and none of these screens is offered
-- to Siri, Spotlight or a widget.

-- Who sees each screen in the phone's Areas list. The website's menu (0281) decides first. Overview, Resources and Rules
-- have no needs on the website's menu, where they open for everyone the stack opens for; _app_menu_may gives a screen
-- with no needs only to the stack's own staff and the cabinet, so here Resources and Rules open for every member of
-- staff, and the Overview for anyone who plays a part in an appraisal or in coaching (elevate_roles), as the website's
-- Overview is led by those parts. Then, as Transportation does (0286), a screen whose reader would only say "not yours"
-- is left out: Student growth, Frameworks and Reports read nothing without elevate.office.view, the Incentive allotment
-- nothing without elevate.tia.manage, and Assignments nothing outside the Educator Effectiveness office. Command
-- center, Visits, Calendar and Growth plan are the person's own work, so they need one of the parts the menu names
-- (the superintendent, who reads every screen, has none of the four on the phone: there is nothing of theirs in them).
create or replace function _el_app_may(p_stack text, p_screen text) returns boolean
language plpgsql stable security definer set search_path = public as $$
declare roles jsonb;
begin
  if p_stack is distinct from 'elevate' or current_person_id() is null then return false; end if;
  if p_screen in ('Resources', 'Rules') then
    return coalesce(_answer_staff(), false) or coalesce(_app_menu_may(p_stack, p_screen), false);
  end if;
  roles := coalesce(elevate_roles(), '[]');
  if p_screen = 'Overview' then
    return jsonb_array_length(roles) > 0 or coalesce(_app_menu_may(p_stack, p_screen), false);
  end if;
  if not coalesce(_app_menu_may(p_stack, p_screen), false) then return false; end if;
  -- A person's own work: the superintendent reads every screen on the website, but these four hold only what the
  -- person appraises, coaches, is appraised on or is due, so on the phone they need one of the parts the menu names.
  if p_screen in ('Command center', 'Visits', 'Calendar', 'Growth plan') then
    return exists (select 1 from app_menu_screens m, unnest(m.needs) x
                    where m.stack = p_stack and m.screen = p_screen and x like 'role:%' and roles ? substr(x, 6));
  end if;
  if p_screen in ('Student growth', 'Frameworks', 'Reports') then return coalesce(_elv_can('elevate.office.view'), false); end if;
  if p_screen = 'Incentive allotment' then return coalesce(_elv_can('elevate.tia.manage'), false); end if;
  if p_screen = 'Assignments' then return roles ? 'office'; end if;
  return true;
end $$;
revoke all on function _el_app_may(text, text) from public, anon, authenticated;

-- The screens, in the website's menu order. My appraisal (0191) opens from Home and the to-do list.
select _register_app_screen('elevate', 'Overview', 'Elevate', 'Elevate overview', 'rectangle.3.group', '_el_app_may(text,text)', 10);
select _register_app_screen('elevate', 'Command center', 'Elevate', 'Command center', 'person.3.sequence', '_el_app_may(text,text)', 30);
select _register_app_screen('elevate', 'Visits', 'Elevate', 'Visits', 'eye', '_el_app_may(text,text)', 40);
select _register_app_screen('elevate', 'Calendar', 'Elevate', 'Appraisal calendar', 'calendar', '_el_app_may(text,text)', 50);
select _register_app_screen('elevate', 'Growth plan', 'Elevate', 'Growth plan', 'leaf', '_el_app_may(text,text)', 60);
select _register_app_screen('elevate', 'Resources', 'Elevate', 'Learning resources', 'books.vertical', '_el_app_may(text,text)', 70);
select _register_app_screen('elevate', 'Student growth', 'Elevate', 'Student growth measures', 'chart.line.uptrend.xyaxis', '_el_app_may(text,text)', 80);
select _register_app_screen('elevate', 'Calibration', 'Elevate', 'Calibration', 'scope', '_el_app_may(text,text)', 90);
select _register_app_screen('elevate', 'Instruction', 'Elevate', 'Instruction', 'graduationcap', '_el_app_may(text,text)', 100);
select _register_app_screen('elevate', 'Frameworks', 'Elevate', 'Frameworks', 'square.stack.3d.up', '_el_app_may(text,text)', 110);
select _register_app_screen('elevate', 'Assignments', 'Elevate', 'Assignments', 'person.2.badge.gearshape', '_el_app_may(text,text)', 120);
select _register_app_screen('elevate', 'Incentive allotment', 'Elevate', 'Incentive allotment', 'rosette', '_el_app_may(text,text)', 130);
select _register_app_screen('elevate', 'Reports', 'Elevate', 'Reports', 'doc.text.magnifyingglass', '_el_app_may(text,text)', 140);
select _register_app_screen('elevate', 'Rules', 'Elevate', 'What the rules ask', 'books.vertical.fill', '_el_app_may(text,text)', 150);

select _hand_functions_to_app();
