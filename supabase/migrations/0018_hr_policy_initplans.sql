-- 0018 Human Resource Stack: the read policies follow 0012's rule. current_level() looks up the organization, so a
-- policy that calls it once per row is slow (calendar_summary timed out on the demo project). Wrapped in a sub-select,
-- Postgres evaluates it once per query. Same rules, same protection.
alter policy staff_read on credential_types using ((select current_level()) between 1 and 5);
alter policy staff_read on work_calendars using ((select current_level()) between 1 and 5);
alter policy staff_read on calendar_workdays using ((select current_level()) between 1 and 5);
alter policy staff_read on pay_dates using ((select current_level()) between 1 and 5);
alter policy staff_read on positions using ((select current_level()) between 1 and 5);
alter policy staff_read on onboarding_templates using ((select hr_staff()));

-- Any HR policy still calling a per-person function once per row gets the same treatment (as 0012 did for Core)
do $$
declare p record; q text;
begin
  for p in select tablename, policyname, qual from pg_policies
      where schemaname = 'public' and qual is not null and with_check is null
        and tablename in ('credential_types', 'work_calendars', 'calendar_workdays', 'pay_dates', 'positions', 'onboarding_templates',
          'hr_employees', 'position_assignments', 'employee_credentials', 'credential_alerts', 'background_checks', 'onboarding_items', 'pay_rates')
        and qual ~ '(current_level|current_person_id|current_org|hr_staff)\(\)'
        and qual !~ '\(\s*SELECT\s+(current_level|current_person_id|current_org|hr_staff)\(' loop
    q := regexp_replace(p.qual, '\m(current_level|current_person_id|current_org|hr_staff)\(\)', '(SELECT \1())', 'g');
    execute format('alter policy %I on %I using (%s)', p.policyname, p.tablename, q);
  end loop;
end $$;
