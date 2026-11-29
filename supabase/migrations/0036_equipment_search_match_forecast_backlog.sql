-- Applied to the dev project on 2026-11-28 as migration 20261128201836_equipment_search_match_forecast_backlog.

do $$ declare d text := pg_get_functiondef('public.equipment_search'::regproc); begin
  d := replace(d, $a$case when s.due_fy <= cfy then 'Past expected life' when s.due_fy = cfy + 1 then 'Due next year'$a$, $a$case when s.due_fy < cfy then 'Past expected life' when s.due_fy = cfy then 'Due this year'$a$);
  d := replace(d, 's.due_fy <= cfy as c_past, s.due_fy = cfy + 1 as c_next', 's.due_fy < cfy as c_past, s.due_fy = cfy as c_next');
  d := replace(d, $a$(p_flag = 'Due next year' and c_next)$a$, $a$(p_flag = 'Due this year' and c_next)$a$);
  d := replace(d, $a$jsonb_build_object('v', 'Due next year'$a$, $a$jsonb_build_object('v', 'Due this year'$a$);
  if d like '%Due next year%' or d like '%<= cfy%' then raise exception 'replace incomplete'; end if;
  execute d;
end $$;
select _hand_functions_to_app();
