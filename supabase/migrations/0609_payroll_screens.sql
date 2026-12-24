-- 0609: Payroll setup a page at a time, and the Bank and tax files screen.
-- Work order: docs/work-orders/2026-12-23-erp-office-speed.md.

-- Who is paid, 50 at a time. Payroll setup sent every person, deduction and election to the browser before.
create function payroll_people_page(p_q text default null, p_show text default 'all', p_offset int default 0) returns jsonb language plpgsql stable security definer set search_path = public set jit = off as $$
declare mode text := _numbers_mode();
begin
  if not payroll_staff() then return jsonb_build_object('allowed', false, 'reason', 'Payroll staff and the chief over Payroll see this.'); end if;
  return (with r as (select w.person, p.full_name as name, w.employee_id as code, w.pay_group, w.pay_type, w.check_amount, w.checks, w.hourly_rate, w.status, w.trs_eligible, w.trace,
              exists (select 1 from trs_people t where t.person = w.person) as trs_details, exists (select 1 from locked_numbers n where n.person = w.person and n.kind = 'bank' and n.status = 'Verified') as deposit
            from payroll_people w join people p on p.id = w.person),
     f as (select * from r where (nullif(trim(p_q), '') is null or name ilike '%' || trim(p_q) || '%' or code = trim(p_q) or pay_group ilike trim(p_q))
             and case coalesce(p_show, 'all') when 'no_group' then status = 'Active' and pay_group is null when 'trs' then status = 'Active' and (trs_eligible is null or trs_eligible and not trs_details) when 'check' then status = 'Active' and not deposit when 'ended' then status <> 'Active' else true end)
    select jsonb_build_object('allowed', true, 'mode', mode, 'total', (select count(*) from f), 'no_group', (select count(*) from r where status = 'Active' and pay_group is null),
      'rows', (select coalesce(jsonb_agg(to_jsonb(x) || jsonb_build_object('deductions', (select string_agg(distinct d.code, ', ') from person_deductions d where d.person = x.person and (d.ends is null or d.ends >= current_date)))), '[]')
                 from (select * from f order by name, person limit 50 offset greatest(coalesce(p_offset, 0), 0)) x)));
end $$;

insert into app_menu_screens (stack, screen, needs) values
  ('business_office', 'Bank and tax files', array['part:work:payroll']::text[]);

select _hand_functions_to_app();
