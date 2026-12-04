-- 0160 SIS wave: two findings from the review before merging (docs/work-orders/2026-12-04-sis-summary.md).
--
-- 1. Discipline fields classed "restricted" (the behavior, a student's part, the action, days removed, restraint or
--    time-out) could be shown one at a time by anyone with "Reveal a masked field" over that student, such as the
--    campus office, with a reason. Discipline is read only by the administrators who handle it (0157). The fields
--    are now highly restricted, and a highly restricted field is never revealed one at a time: it is opened on its
--    own screen, by the people that screen allows.
-- 2. The Data protection screen listed every export in the district to any campus staff member. It now lists your
--    own, the ones you could approve, and all of them only to whoever manages data protection.

update sis_fields set class = 'high' where tbl in ('discipline_incidents', 'discipline_students', 'discipline_actions', 'restraint_log');

create or replace function reveal_student_field(p_tbl text, p_col text, p_row uuid, p_reason text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare f sis_fields; sid uuid; camp uuid; v text; ok boolean; me uuid := current_person_id();
begin
  select * into f from sis_fields where tbl = p_tbl and col = p_col;
  if not found then return jsonb_build_object('allowed', false, 'reason', 'That is not a field that can be revealed here.'); end if;
  if f.class = 'high' then
    perform write_audit('sis.reveal', 'Denied', format('%s.%s for %s (highly restricted)', p_tbl, p_col, p_row));
    return jsonb_build_object('allowed', false, 'reason', 'Highly restricted records are opened on their own screen, by the people named for them.');
  end if;
  if p_tbl = 'students' then sid := p_row;
  elsif p_tbl = 'guardians' then select sg.student into sid from student_guardians sg where sg.guardian = p_row and _student_staff(sg.student, 'sis.reveal') limit 1;
  elsif exists (select 1 from information_schema.columns where table_schema = 'public' and table_name = p_tbl and column_name = 'student') then
    execute format('select student from %I where id = $1', p_tbl) into sid using p_row;
  end if;
  if sid is null and exists (select 1 from information_schema.columns where table_schema = 'public' and table_name = p_tbl and column_name = 'campus') then
    execute format('select campus from %I where id = $1', p_tbl) into camp using p_row;
  end if;
  ok := case when sid is not null then _student_staff(sid, 'sis.reveal') when camp is not null then _sis_campus_ok(camp, 'sis.reveal') else false end;
  if not coalesce(ok, false) then
    perform write_audit('sis.reveal', 'Denied', format('%s.%s for %s', p_tbl, p_col, p_row));
    return jsonb_build_object('allowed', false, 'reason', 'You don''t have this student in your campuses, or revealing this field isn''t part of your role.');
  end if;
  if coalesce((_setting('sis_reveal_reason_required') #>> '{}')::boolean, true) and coalesce(trim(p_reason), '') = '' then
    return jsonb_build_object('allowed', false, 'reason', 'Say why you need it. The reason is kept with the log.');
  end if;
  execute format('select %I::text from %I where id = $1', p_col, p_tbl) into v using p_row;
  insert into sensitive_access_log (person, student, action, field, reason, detail)
    values (me, sid, 'reveal', p_tbl || '.' || p_col, nullif(trim(p_reason), ''), jsonb_build_object('row', p_row));
  return jsonb_build_object('allowed', true, 'value', v, 'label', f.label);
end $$;

do $$ declare d text; a text := 'from (select * from sis_exports order by requested_at desc limit 50) e)';
begin
  d := pg_get_functiondef('sis_protection_overview()'::regprocedure);
  if position(a in d) = 0 then raise exception 'sis_protection_overview is not the 0152 version'; end if;
  execute replace(d, a, 'from (select x.* from sis_exports x where sis_protector() or x.requested_by = current_person_id()
                          or (has_capability(current_person_id(), ''sis.export.approve'')
                              and not exists (select 1 from sis_export_students es join students s on s.id = es.student
                                               where es.export = x.id and not s.campus = any (student_campus_scope(current_person_id()))))
                        order by x.requested_at desc limit 50) e)');
end $$;
select _hand_functions_to_app();
