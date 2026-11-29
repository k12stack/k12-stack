-- Applied to the dev project on 2026-11-28 as migration 20261128205536_it_cyber_audit_dpa_wording.

do $$ declare d text := pg_get_functiondef('public._cy_audit'::regproc); old text; new text; begin
old := $o$             string_agg(name || case when dpa_signed_on is null then ' (no agreement)' when dpa_expires_on < today then ' (expired ' || to_char(dpa_expires_on, 'FMMon FMDD') || ')' else ' (expires ' || to_char(dpa_expires_on, 'FMMon FMDD') || ')' end, ', ' order by name)
               filter (where dpa_signed_on is null or dpa_expires_on < today + 60)
        into n, m, days, x, names from cyber_apps where status = 'Approved' and student_data;
      if n + m > 0 then st := 'Not met'; det := (n + m) || ' of ' || x || ' apps that receive student data lack a current agreement: ' || names || '.';
      elsif days > 0 then st := 'At risk'; det := 'All ' || x || ' apps have agreements, but ' || names || ' expire soon.';$o$;
new := $o$             string_agg(name || case when dpa_signed_on is null then ' (no agreement)' else ' (expired ' || to_char(dpa_expires_on, 'FMMon FMDD') || ')' end, ', ' order by name)
               filter (where dpa_signed_on is null or dpa_expires_on < today),
             string_agg(name || ' (' || to_char(dpa_expires_on, 'FMMon FMDD') || ')', ', ' order by name) filter (where dpa_signed_on is not null and dpa_expires_on between today and today + 60)
        into n, m, days, x, names, t from cyber_apps where status = 'Approved' and student_data;
      if n + m > 0 then st := 'Not met'; det := (n + m) || ' of ' || x || ' apps that receive student data lack a current agreement: ' || names || '.' || coalesce(' Expiring within 60 days: ' || t || '.', '');
      elsif days > 0 then st := 'At risk'; det := 'All ' || x || ' apps have agreements, but these expire within 60 days: ' || t || '.';$o$;
if position(old in d) = 0 then raise exception 'pattern not found'; end if;
execute replace(d, old, new);
end $$;
select _hand_functions_to_app();
