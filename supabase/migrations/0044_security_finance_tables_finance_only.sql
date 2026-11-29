-- Applied to the dev project on 2026-11-28 as migration 20261128215944_security_finance_tables_finance_only.

create or replace function public.finance_staff(p_person uuid default null) returns boolean language sql stable security definer set search_path to 'public' as $$
  select coalesce(
    person_rank(coalesce(p_person, current_person_id()), 'accounts_payable') >= 1
    or person_rank(coalesce(p_person, current_person_id()), 'purchasing') >= 1
    or chief_over(coalesce(p_person, current_person_id()), 'accounts_payable')
    or (select level from people where id = coalesce(p_person, current_person_id()) and active) = 5, false)
$$;
revoke execute on function public.finance_staff(uuid) from public, anon;
grant execute on function public.finance_staff(uuid) to authenticated, k12_app;
alter function public.finance_staff(uuid) owner to k12_app;

-- The general ledger and payment runs are finance records: only finance staff, the CFO line and the superintendent read them
drop policy if exists ledger_staff on ledger;
create policy ledger_staff on ledger for select to authenticated using ((select finance_staff()));
drop policy if exists payment_runs_staff on payment_runs;
create policy payment_runs_staff on payment_runs for select to authenticated using ((select finance_staff()));
