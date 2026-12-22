-- 0296: a principal's Waiting on you stays quick when many time off requests are waiting (2026-12-22).
--
-- The leave to-do (people_absence_todo, 0208) asked campus_may for every waiting request in the district, so the
-- viewer's capability and campus scope were worked out again for each row. With the demo's 31 waiting requests that
-- took about 2 to 2.8 seconds for a principal. Now the viewer, their capability and their campus scope are worked out
-- once per call: about 0.15 seconds. Every demo login gets the same to-dos as before.
create or replace function people_absence_todo(p_args jsonb)
returns table(key text, title text, detail text, due date, link text)
language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id(); may boolean; scope uuid[];
begin
  if me is null then return; end if;
  may := has_capability(me, 'campus.absence.approve');
  scope := case when may then campus_scope(me) else '{}' end;
  return query
  select a.id::text, 'Decide ' || p.full_name || '''s leave request',
         t.name || ' · ' || to_char(a.starts, 'FMMon FMDD') || case when a.ends > a.starts then ' to ' || to_char(a.ends, 'FMMon FMDD') else '' end,
         a.starts, '#/campus/absences'::text
    from absences a join people p on p.id = a.person
    join leave_types t on t.org_id = a.org_id and t.id = a.leave_type
   where a.status = 'Requested' and a.person <> me
     and (hr_supervisor(a.person) = me or (may and campus_of(a.person) = any (scope)));
end $$;

select _hand_functions_to_app();
