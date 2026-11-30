-- Teaching and Learning: matching TEA's TEKS to the district's courses (docs/design/lms.md).
-- With real TEKS loaded from TEA (app/teks.js), grade-level matching is right for elementary and middle school
-- ("Grade 7" Mathematics) but wrong for high school, where courses share grades (Biology and Chemistry both cover
-- grade 10). High school standards match by their TEKS course title instead (for example "Biology" or "Algebra I").
create or replace function _course_standards(p_course uuid) returns setof standards language sql stable security definer set search_path = public as $$
  select s.* from standards s join courses c on c.id = p_course
   where s.active and (
     lower(trim(s.course_title)) = lower(trim(c.title))
     or (s.subject = c.subject and s.grade = any (c.grade_levels)
         and (s.course_title is null or s.course_title ~* '^(grade [0-9]+|kindergarten|prekindergarten)$'
              or lower(c.title) like '%' || lower(trim(s.course_title)) || '%')))
$$;
revoke all on function _course_standards(uuid) from public, anon, authenticated;
select _hand_functions_to_app();
