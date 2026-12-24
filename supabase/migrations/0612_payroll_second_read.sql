-- 0612: what a second reader found in the payroll money code (0600 to 0603, 0608), money first.
-- docs/work-orders/2026-12-23-erp-second-read.md. Each fault has a check in stacks/payroll/tests/second_read.test.sql.
create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text, p_times int default 1) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> p_times then raise exception '0612: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;

-- ------------------------------------------------------------------ nobody is paid twice
-- A run remembers when it was worked out, and for a person worked out again by themselves, when that was. If anyone on it was
-- paid by another run since, or had a check voided, its amounts are out of date and it can't be released.
alter table pay_runs add column built_at timestamptz, add column rebuilt jsonb not null default '{}', add column reissue_of text references paychecks(id) deferrable;
alter table paychecks add column voided_at timestamptz;
update pay_runs set built_at = drafted_at;
update pay_runs r set reissue_of = c.id from paychecks c where c.reissued_as = r.id;

-- Whether a run pays the regular check: a payday's run does, and so does a reissue of one of its checks. An off-cycle run for a
-- whole group pays only what was approved and is still waiting: adjustments, hours, extra duty, a last check.
create function _payroll_regular(p_run text) returns boolean language sql stable security definer set search_path = public as $$
  with recursive u as (select kind, reissue_of from pay_runs where id = p_run
                       union all select r.kind, r.reissue_of from u join paychecks c on c.id = u.reissue_of join pay_runs r on r.id = c.run)
  select coalesce(bool_or(kind = 'regular'), false) from u $$;

-- the pay in effect for one person on a day, the same choice _payroll_people_on makes for everyone
create function _payroll_pay_on(p_person uuid, p_date date) returns table (first_check date) language sql stable security definer set search_path = public as $$
  select coalesce((select n.first_check from payroll_next_pay n where n.person = p.person and n.first_check <= p_date order by n.first_check desc limit 1), p.first_check) from payroll_people p where p.person = p_person $$;

-- The payday a check belongs to: its own, or for a reissue the one it was first made for.
create function _check_payday(p_paycheck text) returns date language sql stable security definer set search_path = public as $$
  with recursive u as (select c.pay_date, r.reissue_of from paychecks c join pay_runs r on r.id = c.run where c.id = p_paycheck
                       union all select c.pay_date, r.reissue_of from u join paychecks c on c.id = u.reissue_of join pay_runs r on r.id = c.run)
  select pay_date from u where reissue_of is null limit 1 $$;
-- Two regular checks closer than this belong to one payday that was moved, so the second is left out. A little further apart it
-- can be either (an early payday before a holiday, or a mistake), so both are paid and the run says so.
create function _payday_window(p_group text, p_note boolean default false) returns int language sql stable security definer set search_path = public as $$
  select case (select frequency from pay_groups where id = p_group) when 'monthly' then case when p_note then 20 else 8 end when 'semimonthly' then case when p_note then 10 else 3 end
              when 'biweekly' then case when p_note then 10 else 7 end else case when p_note then 5 else 3 end end $$;
-- The regular checks people hold for a payday near a day, reissues among them. A check drafted for one person counts for its own
-- day only, unless the caller asks for those too.
create function _payday_checks(p_day date, p_window int, p_person uuid default null, p_alone boolean default false) returns table (person uuid, paycheck text, run text, payday date) language sql stable security definer set search_path = public as $$
  select c.person, c.id, c.run, c.pay_date from paychecks c join pay_runs x on x.id = c.run
   where c.status = 'Issued' and x.reissue_of is null and x.kind = 'regular' and c.pay_date > p_day - p_window and c.pay_date < p_day + p_window and (p_alone or x.only_person is null or c.pay_date = p_day) and (p_person is null or c.person = p_person)
     and exists (select 1 from pay_run_lines l where l.run = c.run and l.person = c.person and l.code = 'REG' and l.inputs ? 'check_no')
  union all
  select c.person, c.id, c.run, d.payday from pay_runs x join paychecks c on c.run = x.id cross join lateral (select _check_payday(c.id) as payday) d
   where x.reissue_of is not null and c.status = 'Issued' and (p_person is null or c.person = p_person) and x.pay_date > p_day - p_window - 31 and d.payday > p_day - p_window and d.payday < p_day + p_window
     and exists (select 1 from pay_run_lines l where l.run = c.run and l.person = c.person and l.code = 'REG' and (l.inputs ? 'check_no' or l.inputs ? 'old_check_no')) $$;
-- What stands for the payday of a voided check: for one person's own check only that day, for a payday's check anything near it.
create function _payday_stands(p_paycheck text) returns table (person uuid, paycheck text, run text, payday date) language sql stable security definer set search_path = public as $$
  with recursive u as (select c.person, r.pay_group, r.only_person, r.reissue_of from paychecks c join pay_runs r on r.id = c.run where c.id = p_paycheck
                       union all select u.person, r.pay_group, r.only_person, r.reissue_of from u join paychecks c on c.id = u.reissue_of join pay_runs r on r.id = c.run)
  select d.* from u cross join lateral _payday_checks(_check_payday(p_paycheck), case when u.only_person is null then _payday_window(u.pay_group) else 1 end, u.person, true) d where u.reissue_of is null $$;

-- Whether a person was paid by the hour on a day, from the pay that was replaced and the pay in effect now.
create function _payroll_was_hourly(p_person uuid, p_day date) returns boolean language plpgsql stable security definer set search_path = public as $$
begin
  return coalesce((select x.t = 'Hourly' from (select b.pay ->> 'pay_type' as t, (b.pay ->> 'pay_from')::date as f, b.id as o from payroll_past_pay b where b.person = p_person
                                               union all select w.pay_type, w.pay_from, 9223372036854775807 from payroll_people w where w.person = p_person) x
                    where x.f <= p_day or x.f is null order by x.f desc nulls last, x.o desc limit 1), false);
end $$;

create or replace function _payroll_run_stale(p_run text) returns text language sql stable security definer set search_path = public as $$
  with x as (select * from pay_runs where id = p_run),
       pr as materialized (select distinct person from pay_run_lines where run = p_run),
       w as (select l.person, (t.v)::uuid as ts from pay_run_lines l, jsonb_array_elements_text(case when jsonb_typeof(l.inputs -> 'weeks') = 'array' then l.inputs -> 'weeks' else '[]' end) t(v) where l.run = p_run),
       reg as materialized (select person, max((inputs ->> 'check_no')::int) as n from pay_run_lines where run = p_run and code = 'REG' and inputs ? 'check_no' group by 1),
       bad as (
         select distinct w.person from w where not exists (select 1 from pay_hours h where h.timesheet = w.ts and h.status = 'Approved' and h.paid_run is null)
         -- a week reopened and approved again with other hours is another amount
         union select a.person from (select person, sum(hours * rate) as v from pay_run_lines where run = p_run and jsonb_typeof(inputs -> 'weeks') = 'array' group by 1) a
                join (select t.person, sum(h.regular_hours * h.regular_rate + h.overtime_hours * h.overtime_rate) as v from (select distinct person, ts from w) t join pay_hours h on h.timesheet = t.ts and h.status = 'Approved' and h.paid_run is null
                        join _payroll_people_on((select pay_date from x)) p on p.person = t.person where p.pay_type = 'Hourly' or h.beyond_salary or (h.week_start < p.pay_from and _payroll_was_hourly(t.person, h.week_start)) group by 1) b on b.person = a.person where abs(a.v - b.v) > 0.01
         union select l.person from pay_run_lines l where l.run = p_run and l.inputs ? 'item'
                and not exists (select 1 from pay_items i where i.source = l.inputs ->> 'item' and i.part = (l.inputs ->> 'part')::int and i.status = 'Approved' and i.paid_run is null and i.amount = l.amount)
         union select l.person from pay_run_lines l join payroll_people w on w.person = l.person join pay_runs x on x.id = l.run
                where l.run = p_run and l.code = 'REG' and l.inputs ? 'check_no' and w.final_pay is not null and w.ends <= x.pay_date
         union select l.person from pay_run_lines l join pay_runs x on x.id = l.run where l.run = p_run and l.code = 'REG' and l.inputs ? 'final'
                group by l.person, x.pay_date having sum(l.amount) is distinct from (_payroll_final_due(l.person, x.pay_date) ->> 'due')::numeric
         union select l.person from pay_run_lines l where l.run = p_run and l.code = 'DOCK' and not exists (select 1 from pay_docks d where d.source = l.inputs ->> 'source' and d.status = 'Open' and d.paid_run is null and d.amount = -l.amount)
         union select l.person from pay_run_lines l where l.run = p_run and l.inputs ? 'adjustment'
                and not exists (select 1 from pay_adjustments j where j.id = (l.inputs ->> 'adjustment')::uuid and j.status = 'Approved' and j.paid_run is null and j.amount = l.amount)
         -- the regular check it holds must still be the next one of the contract
         union select g.person from reg g, x, lateral (select first_check from _payroll_pay_on(g.person, x.pay_date)) p
                where g.n <> 1 + (select count(distinct l.run) from pay_run_lines l join pay_runs r on r.id = l.run where l.person = g.person and l.code = 'REG' and l.inputs ? 'check_no' and r.status = 'Released' and r.pay_date >= coalesce(p.first_check, r.pay_date)
                                   and not exists (select 1 from paychecks c where c.run = l.run and c.person = l.person and c.status = 'Voided'))
         -- paid by another run, or a check of theirs voided, since this was worked out
         union select pr.person from pr, x, lateral (select coalesce((x.rebuilt ->> pr.person::text)::timestamptz, x.built_at, x.drafted_at) as at) b
                where exists (select 1 from paychecks c join pay_runs r on r.id = c.run where c.person = pr.person and c.run <> p_run and (r.released_at > b.at or c.voided_at > b.at)))
  select case when count(*) > 0 then format('Something changed since this run was built, for %s %s: they were paid by another run, or what they are owed changed. Send it back to Draft and build it again.', count(*), case when count(*) = 1 then 'person' else 'people' end) end from bad $$;
drop function draft_pay_run(text, date, text);
create function draft_pay_run(p_group text, p_pay_date date, p_kind text default 'regular', p_person uuid default null) returns jsonb language plpgsql security definer set search_path = public set statement_timeout = '90s' as $$
declare a jsonb; id_ text; k text := coalesce(p_kind, 'regular'); had pay_runs;
begin
  a := authorize('payroll.run.draft', 'payroll');
  if not (a ->> 'allowed')::boolean then return a; end if;
  if not exists (select 1 from pay_groups where id = p_group) then return refuse('payroll.run.draft', format('There is no pay group %s.', p_group)); end if;
  if p_pay_date is null then return refuse('payroll.run.draft', 'Choose the pay date.'); end if;
  if k not in ('regular', 'off_cycle') then return refuse('payroll.run.draft', 'A run is regular or off-cycle.'); end if;
  if p_person is not null then
    if k <> 'regular' then return refuse('payroll.run.draft', 'An off-cycle run already pays only people with something waiting. Draft it for the group.'); end if;
    if not exists (select 1 from payroll_people where person = p_person and pay_group = p_group) then return refuse('payroll.run.draft', 'That person is not in this pay group. Check their group on the People screen.'); end if;
    if exists (select 1 from pay_runs r join pay_run_lines l on l.run = r.id and l.person = p_person and l.code = 'REG' and l.inputs ? 'check_no' where r.pay_date = p_pay_date and r.kind = 'regular' and r.only_person is null and r.status in ('Draft', 'Submitted', 'Approved')) then
      return refuse('payroll.run.draft', 'A run that is not released yet already has them for that payday. Finish that one instead.'); end if;
    if exists (select 1 from pay_runs r where r.pay_date = p_pay_date and r.kind = 'regular' and r.only_person = p_person and r.status in ('Submitted', 'Approved'))
       or exists (select 1 from _payday_checks(p_pay_date, 1, p_person)) then
      return refuse('payroll.run.draft', 'They already have a check, or a run on its way, for that payday. Look at their paychecks first.'); end if;
  elsif k = 'regular' then
    -- one payday, one regular run. If every check of a released one was voided, the payday can be run again.
    select * into had from pay_runs r where r.pay_group = p_group and r.pay_date = p_pay_date and r.kind = 'regular' and r.only_person is null
       and (r.status in ('Submitted', 'Approved') or (r.status = 'Released' and exists (select 1 from paychecks c where c.run = r.id and c.status = 'Issued'))) order by r.id desc limit 1;
    if found then
      return refuse('payroll.run.draft', format('%s already pays %s on %s, and it is %s. %s', had.id, p_group, to_char(p_pay_date, 'FMMon FMDD, YYYY'), lower(had.status),
        case when had.status = 'Released' then 'To pay someone it left out, draft the regular check for that one person, or reissue their voided check. For extra pay, draft an off-cycle run.' else 'Send it back to Draft to change it.' end), had.id);
    end if;
  end if;
  select id into id_ from pay_runs where pay_group = p_group and pay_date = p_pay_date and kind = k and only_person is not distinct from p_person and reissue_of is null and status = 'Draft';
  if id_ is null then
    insert into pay_runs (pay_group, pay_date, kind, only_person, drafted_by) values (p_group, p_pay_date, k, p_person, current_person_id()) returning id into id_;
  end if;
  perform _payroll_build(id_);
  perform write_audit('payroll.run.draft', 'Allowed', format('%s for %s on %s%s', id_, p_group, p_pay_date, case when k = 'off_cycle' then ', off-cycle' when p_person is not null then ', for one person it left out' else '' end));
  return a || jsonb_build_object('id', id_, 'gross', (select gross from pay_runs where id = id_), 'net', (select net from pay_runs where id = id_),
    'blocking', (select count(*) from pay_run_exceptions where run = id_ and blocking), 'exceptions', (select count(*) from pay_run_exceptions where run = id_));
end $$;

do $do$
declare f regprocedure := '_payroll_build(text, uuid)';
begin
  perform pg_temp.swap(f, 'declare ntrs int; r pay_runs;', 'declare at_ timestamptz := clock_timestamp(); regular_ boolean := _payroll_regular(p_run); was paychecks; soon_ uuid[]; ntrs int; r pay_runs;');
  perform pg_temp.swap(f, '  select * into g from pay_groups where id = r.pay_group;', '  select * into g from pay_groups where id = r.pay_group;
  if r.reissue_of is not null then select * into was from paychecks where id = r.reissue_of; end if;
  -- a payday moved by a day, or a person moved between two groups, is not a second regular check for the same period
  if r.kind = ''regular'' and r.only_person is null then
    select array_agg(distinct d.person) into soon_ from _payday_checks(r.pay_date, _payday_window(r.pay_group)) d where d.run <> p_run;
  end if;');
  -- an off-cycle run takes in only people with something waiting; a reissue always takes in its person
  perform pg_temp.swap(f, '              and (first_check is null or first_check <= r.pay_date or (final_pay is not null and ends <= r.pay_date)) order by person loop',
    '              and (first_check is null or first_check <= r.pay_date or (final_pay is not null and ends <= r.pay_date) or was.id is not null)
              and (regular_ or exists (select 1 from pay_adjustments j where j.person = payroll_people.person and j.status = ''Approved'' and j.paid_run is null)
                   or exists (select 1 from pay_hours h where h.person = payroll_people.person and h.status = ''Approved'' and h.paid_run is null and h.week_end <= r.pay_date)
                   or exists (select 1 from pay_items i where i.person = payroll_people.person and i.status = ''Approved'' and i.paid_run is null and i.day <= r.pay_date)
                   or (final_pay is not null and ends <= r.pay_date and (_payroll_final_due(person, r.pay_date) ->> ''due'')::numeric > 0)) order by person loop');
  perform pg_temp.swap(f, '              and (status = ''Active'' or (ends is not null', '              and (status = ''Active'' or was.id is not null or (ends is not null');
  -- a check reissued after the pay it belongs to was replaced is paid from its own lines, and is not a check of the new contract
  perform pg_temp.swap(f, '    elsif pp.pay_type = ''Salaried'' and coalesce(pp.check_amount, 0) > 0 and n_paid', '    elsif was.id is not null and (pp.first_check > was.pay_date or pp.pay_type is distinct from ''Salaried'' or exists (select 1 from pay_run_lines where run = was.run and person = pp.person and inputs ? ''old_check_no'')) then
      insert into pay_run_lines (run, person, kind, code, amount, hours, rate, account, inputs, explanation)
        select p_run, person, kind, code, amount, hours, rate, account, l.inputs - ''check_no'' || jsonb_build_object(''old_check_no'', coalesce(l.inputs -> ''old_check_no'', l.inputs -> ''check_no''), ''for_date'', coalesce(l.inputs ->> ''for_date'', was.pay_date::text)),
               rtrim(split_part(explanation, '' Reissued'', 1), ''.'') || format(''. Reissued for voided check %s of %s.'', was.id, to_char(was.pay_date, ''FMMon FMDD, YYYY''))
          from pay_run_lines l where run = was.run and person = pp.person and kind = ''earning'' and code = ''REG'' and (inputs ? ''check_no'' or inputs ? ''old_check_no'');
    elsif pp.person = any (soon_) then
      insert into pay_run_exceptions (run, person, kind, blocking, message)
        select p_run, pp.person, ''paid_already'', false, format(''They already hold a regular check for the %s payday, %s, so this run leaves the next one out. If they are owed both, draft the regular check for this one person.'', to_char(d.payday, ''FMMon FMDD''), d.paycheck)
          from _payday_checks(r.pay_date, _payday_window(r.pay_group), pp.person) d where d.run <> p_run order by abs(d.payday - r.pay_date) limit 1;
    elsif pp.pay_type = ''Salaried'' and regular_
          and (was.id is null or (exists (select 1 from pay_run_lines where run = was.run and person = pp.person and code = ''REG'' and inputs ? ''check_no'')
                                  -- the payday was run again after this check was voided, so its regular pay went out then
                                  and not exists (select 1 from _payday_stands(was.id))))
          and coalesce(pp.check_amount, 0) > 0 and n_paid');
  -- an early check reissued after the contract's last one is an ordinary check: the last amount went out already
  perform pg_temp.swap(f, 'case when n_paid + 1 = pp.checks then', 'case when n_paid + 1 = pp.checks and not (was.id is not null and exists (select 1 from pay_run_lines l join paychecks c on c.run = l.run and c.person = l.person where l.person = pp.person and l.code = ''REG'' and c.status = ''Issued'' and c.pay_date >= pp.first_check and (l.inputs ->> ''check_no'')::int = pp.checks)) then');
  perform pg_temp.swap(f, 'format(''the week of %s, paid in %s'', to_char(week_start, ''FMMon FMDD''), paid_run) as what', 'format(''the week of %s, paid in %s'', to_char(week_start, ''FMMon FMDD''), coalesce(paid_run, ''a check since voided'')) as what');
  -- hours worked while they were still paid by the hour are paid after they go on a salary
  perform pg_temp.swap(f, '(pp.pay_type = ''Hourly'' or beyond_salary)', '(pp.pay_type = ''Hourly'' or beyond_salary or (week_start < pp.pay_from and _payroll_was_hourly(pp.person, week_start)))', 2);
  -- days docked come out of a regular check or a last one, not out of a stipend paid between paydays
  perform pg_temp.swap(f, 'from pay_docks d where d.person = pp.person', 'from pay_docks d where exists (select 1 from pay_run_lines where run = p_run and person = pp.person and code = ''REG'' and (inputs ? ''check_no'' or inputs ? ''old_check_no'' or inputs ? ''final'')) and d.person = pp.person');
  perform pg_temp.swap(f, '    if exists (select 1 from pay_hours where person = pp.person and status = ''Held'' and paid_run is null) then', '    if pp.pay_type is distinct from ''Hourly'' and pp.status <> ''Active'' and exists (select 1 from pay_docks d where d.person = pp.person and d.status = ''Open'' and d.paid_run is null)
       and not exists (select 1 from pay_run_lines where run = p_run and person = pp.person and code = ''DOCK'') then
      insert into pay_run_exceptions (run, person, kind, blocking, message) values (p_run, pp.person, ''dock_waiting'', false, ''Days docked are still open, and there is no regular check left to take them from. The district decides how it is settled.'');
    end if;
    -- hours nobody is about to pay are never left out quietly
    if pp.pay_type is distinct from ''Hourly'' and exists (select 1 from pay_hours where person = pp.person and status = ''Approved'' and paid_run is null and week_end <= r.pay_date and regular_hours * regular_rate + overtime_hours * overtime_rate > 0
         and not (beyond_salary or (week_start < pp.pay_from and _payroll_was_hourly(pp.person, week_start)))) then
      insert into pay_run_exceptions (run, person, kind, blocking, message) values (p_run, pp.person, ''hours_left_out'', false, ''Approved hours from a week their salary covers are not paid here. If they were paid by the hour that week, add an adjustment for it.'');
    end if;
    if exists (select 1 from pay_hours where person = pp.person and status = ''Held'' and paid_run is null) then');
  -- a set amount, like insurance, comes out of the regular check once; an off-cycle check takes only what is a share of its pay
  perform pg_temp.swap(f, 'where d.person = pp.person and d.starts <= r.pay_date', 'where d.person = pp.person and ((regular_ and not coalesce(pp.person = any (soon_), false)) or d.amount is null) and d.starts <= r.pay_date');
  perform pg_temp.swap(f, '   where id = p_run;
end $function$', '   where id = p_run;
  -- a reissue without the regular pay its voided check had says why
  if was.id is not null and exists (select 1 from pay_run_lines where run = was.run and person = was.person and code = ''REG'' and inputs ? ''check_no'')
     and not exists (select 1 from pay_run_lines where run = p_run and person = was.person and code = ''REG'' and (inputs ? ''check_no'' or inputs ? ''old_check_no'')) then
    insert into pay_run_exceptions (run, person, kind, blocking, message)
      select p_run, was.person, ''paid_already'', false, format(''The regular pay on the voided check is not in this one, because they hold %s for the %s payday.'', d.paycheck, to_char(d.payday, ''FMMon FMDD'')) from _payday_stands(was.id) d limit 1;
  end if;
  if r.kind = ''regular'' or was.id is not null then
    insert into pay_run_exceptions (run, person, kind, blocking, message)
      select p_run, z.person, ''close_payday'', false, format(''Another regular check of theirs is for %s, %s days away (%s). If that is the same payday, take this one out: send the run back to Draft.'', to_char(z.payday, ''FMMon FMDD''), abs(z.payday - z.day), z.paycheck)
        from (select distinct on (d.person) d.person, d.payday, d.paycheck, d.run, y.day from (select case when was.id is null then r.pay_date else _check_payday(was.id) end as day) y,
                lateral _payday_checks(y.day, _payday_window(r.pay_group, true), coalesce(p_person, r.only_person), true) d
               where d.run <> p_run and exists (select 1 from pay_run_lines l where l.run = p_run and l.person = d.person and l.code = ''REG'' and (l.inputs ? ''check_no'' or l.inputs ? ''old_check_no'')) order by d.person, abs(d.payday - y.day)) z
        join pay_runs x on x.id = z.run where r.only_person is not null or x.only_person is not null or x.pay_group <> r.pay_group;
    if p_person is null and r.only_person is null then
      insert into pay_run_exceptions (run, kind, blocking, message)
        select p_run, ''close_payday'', false, format(''%s paid this group on %s, %s days away. If that is the same payday, leave this run in Draft.'', x.id, to_char(x.pay_date, ''FMMon FMDD''), abs(x.pay_date - r.pay_date)) from pay_runs x
         where x.pay_group = r.pay_group and x.kind = ''regular'' and x.only_person is null and x.status = ''Released'' and x.id <> p_run and abs(x.pay_date - r.pay_date) < _payday_window(r.pay_group, true)
           and exists (select 1 from paychecks c where c.run = x.id and c.status = ''Issued'') order by abs(x.pay_date - r.pay_date) limit 1;
    end if;
  end if;
  if p_person is null then
    update pay_runs set built_at = at_, rebuilt = ''{}'' where id = p_run;
    if r.only_person is null then
      insert into pay_run_exceptions (run, person, kind, blocking, message)
        select p_run, w.person, ''hours_waiting'', false, format(''They have approved hours, but their pay rate says the first check is %s, so this run leaves them out. If that is wrong, HR corrects the rate.'', to_char(w.first_check, ''FMMon FMDD, YYYY''))
          from _payroll_people_on(r.pay_date) w where w.pay_group = r.pay_group and w.first_check > r.pay_date and not (w.final_pay is not null and w.ends <= r.pay_date)
           and exists (select 1 from pay_hours h where h.person = w.person and h.status = ''Approved'' and h.paid_run is null and h.week_end <= r.pay_date);
    end if;
  else update pay_runs set rebuilt = rebuilt || jsonb_build_object(p_person::text, at_) where id = p_run; end if;
end $function$');
  perform pg_temp.swap('release_pay_run(text)', 'released_at = now()', 'released_at = clock_timestamp()');
  perform pg_temp.swap('release_pay_run(text)', '  bad := _payroll_run_stale(p_run);', '  if not exists (select 1 from pay_run_lines where run = p_run) then return refuse(''payroll.run.release'', ''This run pays no one. Send it back to Draft, or leave it.'', p_run); end if;
  bad := _payroll_run_stale(p_run);');
  perform pg_temp.swap('void_paycheck(text, text)', 'voided_by = current_person_id(), void_reason', 'voided_at = clock_timestamp(), voided_by = current_person_id(), void_reason');
end $do$;

-- ------------------------------------------------------------------ pay HR approves early, and pay it replaces
-- Pay approved before its first payday waits its turn for hourly staff too, and for a change from one to the other. A newer
-- decision for the same school year takes the place of an older one still waiting that starts no earlier; next year's pay keeps
-- waiting, and approving next year's leaves this year's raise in its place.
create or replace function payroll_on_pay_rate(p_event bigint) returns void language plpgsql security definer set search_path = public as $$
declare e events; p jsonb; had payroll_people; pay_ jsonb; who uuid; fc date;
begin
  select * into e from events where id = p_event; p := e.payload; who := (p ->> 'person')::uuid; fc := (p ->> 'first_check')::date;
  perform _payroll_person(who);
  select * into had from payroll_people where person = who;
  pay_ := jsonb_build_object('employee_id', coalesce(p ->> 'employee_id', had.employee_id), 'pay_type', p ->> 'pay_type', 'check_amount', p -> 'check_amount', 'checks', p -> 'checks', 'pay_schedule', p ->> 'pay_schedule',
    'hourly_rate', p -> 'hourly_rate', 'daily_rate', p -> 'daily_rate', 'from_file', false, 'first_check', fc, 'last_check', p -> 'last_check', 'account', coalesce(p ->> 'account', had.account::text),
    'contract_amount', p -> 'contract_amount', 'calendar', p ->> 'calendar', 'school_year', p ->> 'school_year', 'pay_from', p ->> 'effective', 'trace', p_event);
  -- the same year's older decision goes when this one starts no later than it; one that starts earlier is still paid until then
  delete from payroll_next_pay n where n.person = who and n.event < p_event and coalesce(n.pay ->> 'school_year', '') = coalesce(p ->> 'school_year', '')
     and (n.first_check >= fc or (n.pay ->> 'pay_from')::date >= (p ->> 'effective')::date);
  if had.status = 'Active' and (had.check_amount > 0 or had.hourly_rate > 0) and fc > current_date and fc > coalesce(had.first_check, '-infinity') then
    insert into payroll_next_pay (person, first_check, event, pay) values (who, fc, p_event, pay_) on conflict (org_id, person, first_check) do update set event = excluded.event, pay = excluded.pay, sent_at = now();
  else
    delete from payroll_next_pay where person = who and first_check <= fc;
    perform _payroll_set_pay(who, pay_);
  end if;
end $$;

-- What a contract was before the pay that replaced it, so pay earned under it isn't forgotten.
create table payroll_past_pay (id bigserial primary key, person uuid not null references people(id) on delete cascade deferrable, pay jsonb not null, kept_at timestamptz not null default now());
select _org_table('payroll_past_pay');
create index payroll_past_pay_person on payroll_past_pay (person);
create policy payroll_staff on payroll_past_pay for select to authenticated using ((select payroll_staff()));
create policy superintendent_reads on payroll_past_pay for select to authenticated using ((select reads_all()));
grant select on payroll_past_pay to authenticated;

create or replace function _payroll_set_pay(p_person uuid, p_pay jsonb) returns void language sql security definer set search_path = public as $$
  insert into payroll_past_pay (person, pay)
    select p.person, jsonb_build_object('pay_type', p.pay_type, 'contract_amount', p.contract_amount, 'check_amount', p.check_amount, 'calendar', p.calendar, 'school_year', p.school_year, 'first_check', p.first_check, 'pay_from', p.pay_from, 'account', p.account, 'trace', p.trace)
      from payroll_people p where p.person = p_person and (p.pay_from is not null or p.pay_type = 'Hourly' and p.hourly_rate > 0)
       and (p.pay_from, p.contract_amount, p.school_year, p.pay_type) is distinct from ((p_pay ->> 'pay_from')::date, (p_pay ->> 'contract_amount')::numeric, p_pay ->> 'school_year', p_pay ->> 'pay_type');
  update payroll_people p set (employee_id, pay_type, check_amount, checks, pay_schedule, hourly_rate, daily_rate, from_file, first_check, last_check, account, contract_amount, calendar, school_year, pay_from, trace, updated_at)
    = (select n.employee_id, n.pay_type, n.check_amount, n.checks, n.pay_schedule, n.hourly_rate, n.daily_rate, n.from_file, n.first_check, n.last_check, n.account, n.contract_amount, n.calendar, n.school_year, n.pay_from, n.trace, now()
         from jsonb_populate_record(p, p_pay) n)
   where p.person = p_person $$;

-- Every salaried contract payroll knows for a person, in order: the ones replaced, the one in effect, the one waiting. Each is
-- earned from its first day until the day the next one takes over, and paid by the regular checks between their first paydays.
create function _payroll_contracts(p_as_of date, p_only_past boolean default false) returns table (person uuid, src int, trace bigint, account uuid, contract numeric, school_year text, first_check date, pay_from date, until_day date, until_check date,
    of_days int, held_days int, days int, earned numeric, paid numeric, checks int, last_no int, first_one boolean) language sql stable security definer set search_path = public set jit = off set enable_nestloop = off as $$
  with who as (select w.person from payroll_people w where w.status = 'Active' and (not p_only_past or exists (select 1 from payroll_past_pay b where b.person = w.person))),
       src as (select b.person, 0 as src, b.id as ord, b.pay from payroll_past_pay b join who using (person)
               union all select w.person, 1, w.trace, jsonb_build_object('pay_type', w.pay_type, 'contract_amount', w.contract_amount, 'calendar', w.calendar, 'school_year', w.school_year, 'first_check', w.first_check, 'pay_from', w.pay_from, 'account', w.account, 'trace', w.trace)
                           from payroll_people w join who using (person)
               union all select n.person, 2, n.event, n.pay from payroll_next_pay n join who using (person)),
       c as (select s.person, s.src, (s.pay ->> 'trace')::bigint as trace, (s.pay ->> 'account')::uuid as account, s.pay ->> 'pay_type' as pay_type, (s.pay ->> 'contract_amount')::numeric as contract, s.pay ->> 'calendar' as calendar, s.pay ->> 'school_year' as school_year,
                    (s.pay ->> 'first_check')::date as first_check, (s.pay ->> 'pay_from')::date as pay_from,
                    min((s.pay ->> 'pay_from')::date) over w as until_day, min((s.pay ->> 'first_check')::date) over w as until_check,
                    row_number() over (partition by s.person order by coalesce(s.pay ->> 'school_year', ''), s.src, s.ord) as nth
               from src s window w as (partition by s.person order by coalesce(s.pay ->> 'school_year', ''), s.src, s.ord rows between 1 following and unbounded following)),
       -- what the old system paid belongs to the first contract with a day in it; one replaced from its own first day has none
       d as (select c.*, k.*, c.nth = min(c.nth) filter (where k.held_days > 0) over (partition by c.person) as first_one from c join payroll_calendars y on y.code = c.calendar and y.school_year = c.school_year
              cross join lateral (select count(*)::int as of_days, (count(*) filter (where c.until_day is null or x < c.until_day))::int as held_days, (count(*) filter (where x <= p_as_of and (c.until_day is null or x < c.until_day)))::int as days
                                    from unnest(y.days) x where x >= c.pay_from) k
              where c.pay_type = 'Salaried' and c.contract > 0 and c.pay_from <= p_as_of),
       p as materialized (select l.person, l.run, coalesce((l.inputs ->> 'for_date')::date, x.pay_date) as on_, max(coalesce((l.inputs ->> 'check_no')::int, (l.inputs ->> 'old_check_no')::int)) as no, sum(l.amount) as amount
                            from pay_run_lines l join who using (person) join pay_runs x on x.id = l.run where l.code = 'REG' and l.kind = 'earning' and (l.inputs ? 'check_no' or l.inputs ? 'old_check_no') and x.status = 'Released' and x.pay_date <= p_as_of
                             and not exists (select 1 from paychecks q where q.run = l.run and q.person = l.person and q.status = 'Voided') group by 1, 2, 3)
  select d.person, d.src, d.trace, d.account, d.contract, d.school_year, d.first_check, d.pay_from, d.until_day, d.until_check, d.of_days, d.held_days, d.days, round(d.contract * d.days / nullif(d.of_days, 0), 2),
         coalesce(sum(p.amount), 0), count(p.run)::int, max(p.no), d.first_one
    from d left join p on p.person = d.person and p.on_ >= d.first_check and (d.until_check is null or p.on_ < d.until_check)
   group by d.person, d.src, d.trace, d.account, d.contract, d.school_year, d.first_check, d.pay_from, d.until_day, d.until_check, d.of_days, d.held_days, d.days, d.first_one $$;

-- ------------------------------------------------------------------ back pay, counted check by check
-- Each adjustment for back pay keeps which checks, weeks or earlier contracts it covers and how much for each, so a second
-- change to the rate, or a notice given and taken back, never adds the same money again. When a rate changes during the year,
-- HR's new checks pay only the days from then on; what was earned before that and never paid is owed here too.
alter table pay_adjustments add column back_pay_covers jsonb;
drop function _back_pay(uuid);
create function _back_pay(p_person uuid default null) returns table (person uuid, trace bigint, since date, checks int, paid numeric, should numeric, already numeric, words text, covers jsonb) language sql stable security definer set search_path = public set jit = off as $$
  with pp as (select w.*, coalesce(w.pay_from, (e.payload ->> 'effective')::date, w.first_check) as since from payroll_people w left join events e on e.id = w.trace
               where w.status = 'Active' and not w.from_file and w.trace is not null and (p_person is null or w.person = p_person)),
       cov as materialized (select j.person, k.key, sum(k.value::numeric) as amount from pay_adjustments j, jsonb_each_text(j.back_pay_covers) k where j.back_pay_covers is not null group by 1, 2),
       sal as (select p.person, 's' as k, l.run as key, sum(l.amount) as paid, max(case when (l.inputs ->> 'check_no')::int = p.checks then coalesce(p.last_check, p.check_amount) else p.check_amount end) as should,
                      bool_or((l.inputs ->> 'check_amount')::numeric is distinct from p.check_amount) as moved
                 from pp p join pay_run_lines l on l.person = p.person and l.code = 'REG' and l.inputs ? 'check_no' join pay_runs x on x.id = l.run
                where p.pay_type = 'Salaried' and p.check_amount > 0 and x.status = 'Released' and x.pay_date >= p.first_check
                  and not exists (select 1 from paychecks c where c.run = l.run and c.person = l.person and c.status = 'Voided')
                group by p.person, l.run),
       hr as (select p.person, 'h' as k, h.timesheet::text as key, round(sum(h.regular_hours * h.regular_rate + h.overtime_hours * h.overtime_rate), 2) as paid,
                     round(sum((h.regular_hours * h.regular_rate + h.overtime_hours * h.overtime_rate) * p.hourly_rate / nullif(h.regular_rate, 0)), 2) as should, true as moved
                from pp p join pay_hours h on h.person = p.person
               where p.pay_type = 'Hourly' and p.hourly_rate > 0 and h.paid_run is not null and h.week_start >= p.since and h.code = 'REG' and h.regular_rate > 0 and h.regular_rate <> p.hourly_rate
                 -- only hours paid at an earlier approved rate of this same person: another job has its own rate
                 and exists (select 1 from events o where o.name = 'people.pay_rate.approved' and o.id < p.trace and (o.payload ->> 'person')::uuid = p.person and (o.payload ->> 'hourly_rate')::numeric = h.regular_rate)
               group by p.person, h.timesheet),
       -- a voided check of that contract that can still be reissued pays the money itself, so it is not back pay as well
       wait_ as (select distinct c.person, c.pay_date from paychecks c where c.status = 'Voided' and not exists (select 1 from pay_runs r where r.id = c.reissued_as and r.status = 'Released')
                    and exists (select 1 from pay_run_lines l where l.run = c.run and l.person = c.person and l.code = 'REG' and (l.inputs ? 'check_no' or l.inputs ? 'old_check_no'))
                    and not exists (select 1 from _payday_stands(c.id))),
       -- an earlier contract the present one took over from, when payroll paid all of its checks until then
       old as (select c.person, 'c' as k, 'contract:' || c.trace as key, c.until_day, c.earned as should,
                      c.paid + coalesce((select sum(o.amount) from payroll_ytd_opening o where c.first_one and o.employee_id = p.employee_id and o.code = 'CONTRACT_PAID' and o.tax_year >= extract(year from c.first_check)), 0)
                        + coalesce((select sum(v.amount) from cov v join pay_runs x on x.id = v.key where v.person = c.person and x.pay_date >= c.first_check and (c.until_check is null or x.pay_date < c.until_check)), 0) as paid
                 from _payroll_contracts('9999-12-31', true) c join pp p on p.person = c.person
                where not exists (select 1 from wait_ z where z.person = c.person and z.pay_date >= c.first_check and (c.until_check is null or z.pay_date < c.until_check))
                  and c.src = 0 and c.held_days > 0 and c.until_day is not null and c.until_day <= greatest(current_date, p.pay_from)
                  and (c.last_no = c.checks or c.first_check >= c.until_check or exists (select 1 from payroll_ytd_opening o where c.first_one and o.employee_id = p.employee_id and o.code = 'CONTRACT_PAID'))),
       -- a check that got back pay and was then voided: that money is still out
       gone as (select v.person, v.key from cov v join pp p on p.person = v.person join pay_runs x on x.id = v.key
                 where x.pay_date >= p.first_check and exists (select 1 from paychecks c where c.run = v.key and c.person = v.person and c.status = 'Voided')),
       u as (select i.*, coalesce(v.amount, 0) as already from (select s.person, s.k, s.key, s.paid, s.should, s.moved, null::date as until_day from sal s union all select h.person, h.k, h.key, h.paid, h.should, h.moved, null from hr h
                union all select o.person, o.k, o.key, o.paid, o.should, true, o.until_day from old o where abs(o.should - o.paid) >= 1 union all select g.person, 'v', g.key, 0, 0, true, null from gone g) i
               left join cov v on v.person = i.person and v.key = i.key),
       t as (select * from u where (u.moved and u.should <> u.paid) or u.already <> 0)
  select t.person, p.trace, p.since, count(*)::int, sum(t.paid), sum(t.should), sum(t.already),
         concat_ws('; ',
           case when count(*) filter (where t.k in ('s', 'h')) > 0 then format('%s paid %s since %s and should have paid %s', case when p.pay_type = 'Hourly' then _n_words(count(*) filter (where t.k = 'h'), 'week', 'weeks') else _n_words(count(*) filter (where t.k = 's'), 'check', 'checks') end,
                money_text(sum(t.paid) filter (where t.k in ('s', 'h'))), to_char(p.since, 'FMMon FMDD'), money_text(sum(t.should) filter (where t.k in ('s', 'h')))) end,
           case when count(*) filter (where t.k = 'c') > 0 then format('the pay before it earned %s through %s and paid %s', money_text(sum(t.should) filter (where t.k = 'c')), to_char(max(t.until_day) - 1, 'FMMon FMDD, YYYY'), money_text(sum(t.paid) filter (where t.k = 'c'))) end),
         jsonb_object_agg(t.key, t.should - t.paid - t.already)
    from t join pp p on p.person = t.person group by t.person, p.trace, p.since, p.pay_type
  having sum(t.should) - sum(t.paid) - sum(t.already) <> 0 or sum(t.should) <> sum(t.paid) $$;

do $do$
declare f regprocedure := '_payroll_final_due(uuid, date)';
begin
  perform pg_temp.swap('add_back_pay(uuid[])', 'entered_by, back_pay_for)', 'entered_by, back_pay_for, back_pay_covers)');
  perform pg_temp.swap('add_back_pay(uuid[])', 'current_person_id(), b.trace);', 'current_person_id(), b.trace, b.covers);');
  -- the last check counts back pay that was paid, or is approved and waiting, as pay already given
  perform pg_temp.swap(f, '(l.inputs ? ''check_no'' or l.inputs ? ''final'')', '(l.inputs ? ''check_no'' or l.inputs ? ''final'' or l.inputs ? ''old_check_no'')');
  perform pg_temp.swap(f, 'x.pay_date >= p.first', 'coalesce((l.inputs ->> ''for_date'')::date, x.pay_date) >= p.first');
  perform pg_temp.swap(f, '  old as (select sum(o.amount) as amount', '  back as (select coalesce(sum(j.amount), 0) as amount from p join pay_adjustments j on j.person = p.person and j.back_pay_for is not null and j.status in (''Approved'', ''Paid'')
            where j.paid_run is null or exists (select 1 from pay_runs x where x.id = j.paid_run and x.pay_date >= p.first)),
  old as (select sum(o.amount) as amount');
  perform pg_temp.swap(f, 'from p, paid, old, due', 'from p, paid, back, old, due');
  perform pg_temp.swap(f, '''paid'', paid.amount + coalesce(old.amount, 0),', '''paid'', paid.amount + back.amount + coalesce(old.amount, 0),');
  perform pg_temp.swap(f, '- paid.amount - coalesce(old.amount, 0),', '- paid.amount - back.amount - coalesce(old.amount, 0),');
end $do$;

-- ------------------------------------------------------------------ a check paid again is the same check
create or replace function reissue_paycheck(p_paycheck text, p_pay_date date default current_date) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; c paychecks; g text; id_ text; got numeric;
begin
  select * into c from paychecks where id = p_paycheck for update;   -- two people pressing Reissue together make one run
  if not found then return jsonb_build_object('allowed', false, 'reason', 'There is no such paycheck.'); end if;
  a := authorize('payroll.run.draft', 'payroll', null, array[c.person]);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if c.status <> 'Voided' then return refuse('payroll.run.draft', 'Only a voided paycheck is reissued.', p_paycheck); end if;
  if c.reissued_as is not null then return refuse('payroll.run.draft', format('It was already reissued in %s.', c.reissued_as), p_paycheck); end if;
  select pay_group into g from pay_runs where id = c.run;
  begin
    insert into pay_runs (pay_group, pay_date, kind, only_person, drafted_by, reissue_of) values (g, coalesce(p_pay_date, current_date), 'off_cycle', c.person, current_person_id(), p_paycheck)
      returning id into id_;
    perform _payroll_build(id_);
    select sum(amount) into got from pay_run_lines where run = id_ and kind = 'earning';
    if got is null then raise exception 'nothing to pay' using errcode = 'P0612'; end if;
  exception when sqlstate 'P0612' then
    return refuse('payroll.run.draft', 'Nothing it paid is waiting to be paid. Another run may have paid it already, or HR may have taken back the hours, so look at the person''s last checks first.', p_paycheck);
  end;
  update paychecks set reissued_as = id_ where id = p_paycheck;
  perform write_audit('payroll.run.draft', 'Allowed', format('%s drafted to reissue %s', id_, p_paycheck));
  return a || jsonb_build_object('id', id_, 'gross', (select gross from pay_runs where id = id_));
end $$;

do $do$
begin
  -- a person with only a contribution the district pays still gets it posted, to their own account, and the run releases
  perform pg_temp.swap('_payroll_journal(text, uuid, boolean)', '  e as (select person, acct, sum(amount) as amount from l where kind = ''earning'' group by person, acct),',
    '  e as (select person, acct, sum(amount) as amount from l where kind = ''earning'' group by person, acct
        union all select person, (array_agg(acct))[1], 0::numeric from l group by person having bool_or(kind = ''employer'') and not bool_or(kind = ''earning'')),');
  -- days docked can take more from one account than the pay charged to it: that is a credit there, not a debit below zero, which
  -- the books refuse, and the run went out with no entry
  perform pg_temp.swap('_payroll_journal(text, uuid, boolean)', '''debit'', case when p_reverse then cr else dr end, ''credit'', case when p_reverse then dr else cr end,',
    '''debit'', case when p_reverse then greatest(cr, 0) + greatest(-dr, 0) else greatest(dr, 0) + greatest(-cr, 0) end, ''credit'', case when p_reverse then greatest(dr, 0) + greatest(-cr, 0) else greatest(cr, 0) + greatest(-dr, 0) end,');
  perform pg_temp.swap('_payroll_owed_funds(text)', '(x ->> ''credit'')::numeric as v', '(x ->> ''credit'')::numeric - (x ->> ''debit'')::numeric as v');
  perform pg_temp.swap('_payroll_owed_funds(text)', '-(x ->> ''credit'')::numeric from', '(x ->> ''debit'')::numeric - (x ->> ''credit'')::numeric from');
  perform pg_temp.swap('release_pay_run(text)', 'select l.person, sum(amount) filter (where kind = ''earning'') gross,', 'select l.person, coalesce(sum(amount) filter (where kind = ''earning''), 0) gross,');
  perform pg_temp.swap('release_pay_run(text)', 'sum(amount) filter (where kind = ''earning'') - coalesce(', 'coalesce(sum(amount) filter (where kind = ''earning''), 0) - coalesce(');
  -- a retiree's surcharge on a voided check was never owed, so the check that takes its place carries it
  perform pg_temp.swap('_trs_shares(text, uuid, date, text)', 'l.code = ''TRS_CARE_SUR'' and x.status = ''Released'' and x.id <> p_run and date_trunc(''month'', x.pay_date) = m0)',
    'l.code = ''TRS_CARE_SUR'' and x.status = ''Released'' and x.id <> p_run and date_trunc(''month'', x.pay_date) = m0 and not exists (select 1 from paychecks c where c.run = l.run and c.person = l.person and c.status = ''Voided''))');
  -- saving TRS details changes only what was sent
  perform pg_temp.swap('save_trs_people(jsonb)', $x$position_code = excluded.position_code, employment_type = excluded.employment_type, starts = excluded.starts, contract_from = excluded.contract_from, contract_to = excluded.contract_to, full_time_hours = excluded.full_time_hours, hours_week = excluded.hours_week,
          short_week = excluded.short_week, state_minimum = excluded.state_minimum, first_day = excluded.first_day, retired_on = excluded.retired_on, care_enrolled = excluded.care_enrolled, over_limit = excluded.over_limit,$x$,
    $x$position_code = case when x ? 'position_code' then excluded.position_code else t.position_code end, employment_type = case when x ? 'employment_type' then excluded.employment_type else t.employment_type end,
          starts = case when x ? 'starts' then excluded.starts else t.starts end, contract_from = case when x ? 'contract_from' then excluded.contract_from else t.contract_from end, contract_to = case when x ? 'contract_to' then excluded.contract_to else t.contract_to end,
          full_time_hours = case when x ? 'full_time_hours' then excluded.full_time_hours else t.full_time_hours end, hours_week = case when x ? 'hours_week' then excluded.hours_week else t.hours_week end,
          short_week = case when x ? 'short_week' then excluded.short_week else t.short_week end, state_minimum = case when x ? 'state_minimum' then excluded.state_minimum else t.state_minimum end, first_day = case when x ? 'first_day' then excluded.first_day else t.first_day end,
          retired_on = case when x ? 'retired_on' then excluded.retired_on else t.retired_on end, care_enrolled = case when x ? 'care_enrolled' then excluded.care_enrolled else t.care_enrolled end, over_limit = case when x ? 'over_limit' then excluded.over_limit else t.over_limit end,$x$);
end $do$;

-- ------------------------------------------------------------------ what is owed to others, after a void
-- What was already sent for a check that is then voided is money the payee holds for the district. It is listed as a credit
-- against them, and comes off the next amount recorded for them.
alter table payroll_liabilities add column id bigserial primary key, add column credit_of bigint references payroll_liabilities(id) deferrable;
create index payroll_liabilities_credit_of on payroll_liabilities (credit_of) where credit_of is not null;
create index pay_runs_reissue_of on pay_runs (reissue_of) where reissue_of is not null;

-- each payee's open amount in a run, by the funds that paid the people it was withheld from
create function _payroll_payee_funds(p_run text, p_payee text) returns table (fund text, amount numeric) language sql stable security definer set search_path = public as $$
  with o as (select paycheck, sum(amount) as amount from payroll_liabilities where run = p_run and payee = p_payee and status = 'Open' group by 1),
       e as (select o.paycheck, r.data -> 'fasrg' ->> 'fund' as fund, coalesce(sum(l.amount) filter (where l.kind = 'earning'), 0) as part
               from o join paychecks c on c.id = o.paycheck join pay_run_lines l on l.run = p_run and l.person = c.person left join payroll_people w on w.person = c.person left join records r on r.id = coalesce(l.account, w.account)
              where l.kind = 'earning' or not exists (select 1 from pay_run_lines z where z.run = p_run and z.person = c.person and z.kind = 'earning') group by 1, 2),
       s as (select o.paycheck, e.fund, o.amount, coalesce(round(o.amount * e.part / nullif(sum(e.part) over (partition by o.paycheck), 0), 2), 0) as share, row_number() over (partition by o.paycheck order by e.part desc, e.fund) as rn from o join e using (paycheck))
  select fund, sum(v) from (select fund, share + case when rn = 1 then amount - sum(share) over (partition by paycheck) else 0 end as v from s) y group by fund having sum(v) <> 0 $$;

-- the two sides of money sent, or taken back, by fund: the bank and accounts payable
create function _payroll_owed_entry(p_funds jsonb, p_memo text, p_undo boolean) returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_agg(jsonb_build_object('account', control_account(k.kind, s.fund), 'fund', s.fund, 'debit', case when ((k.kind = 'ap') <> p_undo) = (s.v > 0) then abs(s.v) else 0 end,
           'credit', case when ((k.kind = 'ap') <> p_undo) = (s.v > 0) then 0 else abs(s.v) end, 'memo', p_memo) order by k.kind, s.fund)
    from (select e.key as fund, sum((e.value ->> 0)::numeric) as v from jsonb_each(p_funds) r, jsonb_each(r.value) e group by e.key) s, (values ('cash'), ('ap')) k(kind) where s.v <> 0 $$;

create or replace function record_payroll_owed(p_runs text[], p_payee text, p_paid_on date, p_method text, p_reference text) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; id_ text; run_ text; amt numeric; total numeric; funds_ jsonb := '{}'; one jsonb; ap jsonb; first_ date;
begin
  -- It records what the law or a deduction already obliges the district to send, so the board's purchasing limit does not apply.
  a := authorize('payroll.owed.record', 'payroll');
  if not (a ->> 'allowed')::boolean then return a; end if;
  perform 1 from pay_runs where id = any (p_runs) order by id for update;   -- two people recording the same payment: the second finds nothing left
  select sum(l.amount) into total from payroll_liabilities l where l.run = any (p_runs) and l.payee = p_payee and l.status = 'Open';
  if total is null then return refuse('payroll.owed.record', 'Nothing is owed to them for those runs. It may have been recorded already.'); end if;
  if total <= 0 then return refuse('payroll.owed.record', format('%s already holds %s from a voided check, which covers what is ticked. Tick it together with a later run that owes them more, and the credit comes off that amount.', p_payee, money_text(-(select sum(l.amount) from payroll_liabilities l where l.run = any (p_runs) and l.payee = p_payee and l.status = 'Open' and l.amount < 0)))); end if;
  if p_paid_on is null or p_paid_on > current_date then return refuse('payroll.owed.record', 'Give the day it was paid. It can''t be in the future.'); end if;
  select min(pay_date) into first_ from pay_runs where id = any (p_runs);
  if p_paid_on < first_ - 31 then return refuse('payroll.owed.record', format('Those runs pay from %s, and %s is more than a month before that. Check the year.', to_char(first_, 'FMMon FMDD, YYYY'), to_char(p_paid_on, 'FMMon FMDD, YYYY'))); end if;
  if coalesce(p_method, '') not in ('Electronic', 'Wire', 'Check') then return refuse('payroll.owed.record', 'Say how it was paid: Electronic, Wire or Check.'); end if;
  if length(trim(coalesce(p_reference, ''))) < 3 then return refuse('payroll.owed.record', 'Give the confirmation or check number, so the bank reconciliation can match it.'); end if;
  if trim(p_reference) ~ '\d{9,}' and p_method <> 'Electronic' then return refuse('payroll.owed.record', 'That looks like an account number. Give the check or wire confirmation number.'); end if;
  if exists (select 1 from pay_runs where id = any (p_runs) and entry is null) then return refuse('payroll.owed.record', 'One of those runs has not posted to the books yet. Finance looks at its entry first.'); end if;

  -- each payee's amount comes from the funds that paid the people it was withheld from; the last payee of a run takes exactly what is left in each fund
  for run_ in select distinct x from unnest(p_runs) x order by 1 loop
    select sum(l.amount) into amt from payroll_liabilities l where l.run = run_ and l.payee = p_payee and l.status = 'Open';
    if amt is null then continue; end if;
    select jsonb_object_agg(x.fund, jsonb_build_array(x.amount)) into ap from _payroll_owed_funds(run_) x;
    if not exists (select 1 from payroll_liabilities l where l.run = run_ and l.payee <> p_payee and l.status = 'Open') and (select coalesce(sum(x.amount), 0) from _payroll_owed_funds(run_) x) = amt then one := ap;
    else select jsonb_object_agg(x.fund, jsonb_build_array(x.amount)) into one from _payroll_payee_funds(run_, p_payee) x; end if;
    funds_ := funds_ || jsonb_build_object(run_, coalesce(one, '{}'));
  end loop;
  insert into payroll_remittances (payee, amount, runs, paid_on, method, reference, funds, recorded_by)
    values (p_payee, total, p_runs, p_paid_on, p_method, trim(p_reference), funds_, current_person_id()) returning id into id_;
  update payroll_liabilities set status = 'Paid', remittance = id_ where run = any (p_runs) and payee = p_payee and status = 'Open';
  perform _publish('payroll.owed.paid', jsonb_build_object('remittance', id_, 'payee', p_payee, 'amount', total, 'paid_on', p_paid_on, 'reference', trim(p_reference), 'runs', to_jsonb(p_runs), 'lines', _payroll_owed_entry(funds_, 'Paid to ' || p_payee, false)), null);
  perform write_audit('payroll.owed.record', 'Allowed', format('MONEY: %s, %s to %s, %s %s', id_, total, p_payee, p_method, trim(p_reference)));
  return a || jsonb_build_object('id', id_, 'amount', total, 'entry', (select entry from payroll_remittances where id = id_));
end $$;

create or replace function undo_payroll_owed(p_id text, p_reason text) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; m payroll_remittances;
begin
  select * into m from payroll_remittances where id = p_id for update;
  if not found then return jsonb_build_object('allowed', false, 'reason', 'There is no such payment.'); end if;
  a := authorize('payroll.owed.record', 'payroll');
  if not (a ->> 'allowed')::boolean then return a; end if;
  if m.status <> 'Paid' then return refuse('payroll.owed.record', 'It is already undone.', p_id); end if;
  if length(trim(coalesce(p_reason, ''))) < 5 then return refuse('payroll.owed.record', 'Say what was wrong. It stays on the record.', p_id); end if;
  perform 1 from pay_runs where id = any (m.runs) order by id for update;
  update payroll_remittances set status = 'Undone', undone_by = current_person_id(), undone_reason = trim(p_reason) where id = p_id;
  -- a check voided since is not owed again: its amount and the credit that stood against it both go. If that credit was already
  -- taken off a later payment, the later payment was short by it, so it is owed.
  update payroll_liabilities k set status = 'Voided' from payroll_liabilities l where l.remittance = p_id and l.amount > 0 and k.credit_of = l.id and k.status = 'Open';
  update payroll_liabilities l set status = case when exists (select 1 from payroll_liabilities k where k.credit_of = l.id and k.status = 'Voided') then 'Voided' else 'Open' end, remittance = null where l.remittance = p_id;
  perform _publish('payroll.owed.undone', jsonb_build_object('remittance', p_id, 'payee', m.payee, 'amount', m.amount, 'reason', trim(p_reason), 'lines', _payroll_owed_entry(m.funds, 'Undone: ' || m.payee, true)), null);
  perform write_audit('payroll.owed.record', 'Allowed', format('MONEY: %s undone: %s', p_id, trim(p_reason)));
  return a || jsonb_build_object('id', p_id, 'status', 'Undone');
end $$;

do $do$
begin
  -- a week HR reopened, or changed with the difference still unsettled, goes back as HR last sent it, not as it was paid
  perform pg_temp.swap('void_paycheck(text, text)', 'declare a jsonb; c paychecks; r pay_runs;', 'declare a jsonb; c paychecks; r pay_runs; again bigint[];');
  perform pg_temp.swap('void_paycheck(text, text)', '  update pay_hours set paid_run = null where person = c.person and paid_run = c.run;', '  select array_agg(e.id) into again from (select distinct on (h.timesheet) h.timesheet, h.changed_after_paid, v.id, v.name from pay_hours h join events v on v.name in (''people.timesheet.approved'', ''people.timesheet.reopened'') and v.payload ->> ''timesheet'' = h.timesheet::text
     where h.person = c.person and h.paid_run = c.run order by h.timesheet, v.id desc) e where e.name = ''people.timesheet.reopened'' or e.changed_after_paid
     -- an adjustment on its way may be for that very difference, so the week goes back as it was paid and the change is still shown
     and not exists (select 1 from pay_adjustments j where j.person = c.person and j.status in (''Pending'', ''Approved'') and j.paid_run is null and j.back_pay_for is null);
  update pay_hours set paid_run = null where person = c.person and paid_run = c.run;');
  perform pg_temp.swap('void_paycheck(text, text)', 'update pay_hours set changed_after_paid = false where person = c.person and paid_run is null and changed_after_paid;', 'update pay_hours set changed_after_paid = false where person = c.person and paid_run is null and changed_after_paid
     and not exists (select 1 from pay_adjustments j where j.person = c.person and j.status in (''Pending'', ''Approved'') and j.paid_run is null and j.back_pay_for is null);');
  perform pg_temp.swap('void_paycheck(text, text)', '  update pay_adjustments set paid_run = null, status = ''Approved''', '  perform payroll_on_timesheet(x) from unnest(again) x;
  update pay_adjustments set paid_run = null, status = ''Approved''');
  perform pg_temp.swap('void_paycheck(text, text)', '  update payroll_liabilities set status = ''Voided'' where paycheck = p_paycheck and status = ''Open'';',
    '  insert into payroll_liabilities (run, paycheck, code, payee, amount, credit_of) select run, paycheck, code, payee, -amount, id from payroll_liabilities where paycheck = p_paycheck and status = ''Paid'' and amount > 0;
  update payroll_liabilities set status = ''Voided'' where paycheck = p_paycheck and status = ''Open'' and credit_of is null;');
end $do$;
-- checks voided before this, after what was withheld from them had been sent
insert into payroll_liabilities (org_id, run, paycheck, code, payee, amount, credit_of)
  select l.org_id, l.run, l.paycheck, l.code, l.payee, -l.amount, l.id from payroll_liabilities l join paychecks c on c.id = l.paycheck where c.status = 'Voided' and l.status = 'Paid' and l.amount > 0;

-- ------------------------------------------------------------------ pay earned and not yet paid
-- Each contract in force up to the day counts for the days it covers: this year's after next year's checks have begun, the pay
-- before a change during the year, and the pay waiting for its first payday. Back pay already paid is part of what was paid.
create or replace function _summer_pay(p_as_of date) returns table (person uuid, account uuid, days int, of_days int, contract numeric, earned numeric, paid numeric, owed numeric, share numeric) language sql stable security definer set search_path = public set jit = off as $$
  with c as materialized (select * from _payroll_contracts(p_as_of)),
       now_ as (select distinct on (c.person) c.person, c.account, c.school_year from c where c.until_day is null or c.until_day > p_as_of order by c.person, c.pay_from desc),
       -- a contract of an earlier year is over once the next one's checks have begun by that day
       k as (select c.* from c join now_ n using (person) where c.school_year is not distinct from n.school_year or c.until_check is null or c.until_check > p_as_of),
       s as (select k.person, sum(k.days)::int as days, sum(k.held_days)::int as of_days, sum(round(k.contract * k.held_days / nullif(k.of_days, 0), 2)) as contract, sum(k.earned) as earned, sum(k.paid) as paid, min(k.first_check) as since, min(k.pay_from) as from_, bool_or(k.first_one) as first_one from k group by 1),
       bp as materialized (select l.person, x.pay_date, sum(l.amount) as amount from pay_adjustments j join pay_run_lines l on l.run = j.paid_run and l.person = j.person and l.inputs ->> 'adjustment' = j.id::text join pay_runs x on x.id = l.run
               where j.back_pay_for is not null and x.status = 'Released' and x.pay_date <= p_as_of and not exists (select 1 from paychecks c where c.run = l.run and c.person = l.person and c.status = 'Voided') group by 1, 2),
       last_ as materialized (select distinct on (c.person) c.person, c.run, c.gross from paychecks c where c.status = 'Issued' order by c.person, c.pay_date desc, c.number desc),
       top as materialized (select l.person, sum(l.amount) / nullif(max(z.gross), 0) as rate from last_ z join pay_run_lines l on l.run = z.run and l.person = z.person and l.kind = 'employer' group by 1),
       y as (select s.*, s.paid + coalesce((select sum(b.amount) from bp b where b.person = s.person and b.pay_date >= s.since), 0)
                    + coalesce((select sum(o.amount) from payroll_ytd_opening o join payroll_people w on w.employee_id = o.employee_id where s.first_one and w.person = s.person and o.code = 'CONTRACT_PAID' and o.tax_year >= extract(year from s.since)), 0) as paid_ from s)
  select y.person, n.account, y.days, y.of_days, y.contract, y.earned, y.paid_, y.earned - y.paid_, round(greatest(y.earned - y.paid_, 0) * coalesce(t.rate, 0), 2)
    from y join now_ n on n.person = y.person left join top t on t.person = y.person where y.earned is not null $$;

-- the same, by the accounts each person's pay is charged to on that day
create function _summer_pay_split(p_as_of date) returns table (person uuid, account uuid, owed numeric, share numeric) language sql stable security definer set search_path = public set jit = off as $$
  with s as materialized (select * from _summer_pay(p_as_of) x where x.owed > 0),
       v as (select s.person, z.v -> 'splits' as splits from s join payroll_people p on p.person = s.person
              cross join lateral (select t.v from jsonb_array_elements(coalesce(p.splits, '[]')) t(v) where (t.v ->> 'starts')::date <= p_as_of order by t.v ->> 'starts' desc limit 1) z where jsonb_array_length(coalesce(z.v -> 'splits', '[]')) > 0),
       w as (select s.person, coalesce(r.id, s.account) as account, s.owed, s.share, i.n = count(*) over (partition by s.person) as last_, round(s.owed * (i.x ->> 'percent')::numeric / 100, 2) as o, round(s.share * (i.x ->> 'percent')::numeric / 100, 2) as h
               from s join v on v.person = s.person cross join lateral jsonb_array_elements(v.splits) with ordinality i(x, n) left join records r on r.kind = 'account_code' and r.key = i.x ->> 'account')
  select w.person, w.account, sum(case when w.last_ then w.owed - (select coalesce(sum(q.o), 0) from w q where q.person = w.person and not q.last_) else w.o end), sum(case when w.last_ then w.share - (select coalesce(sum(q.h), 0) from w q where q.person = w.person and not q.last_) else w.h end) from w group by 1, 2
  union all select s.person, s.account, s.owed, s.share from s where not exists (select 1 from v where v.person = s.person) $$;

do $do$
declare f regprocedure := 'draft_summer_pay(date)';
begin
  perform pg_temp.swap('summer_pay_owed(date, text, integer)', 'count(*) as people from s left join records r on r.id = s.account where s.owed > 0 group by 1, 2, 3)', 'count(distinct s.person) as people from _summer_pay_split(p_as_of) s left join records r on r.id = s.account group by 1, 2, 3)');
  perform pg_temp.swap('summer_pay_owed(date, text, integer)', 'e.source = ''summer_pay:'' || p_as_of and e.status <> ''Void''', 'e.source = ''summer_pay:'' || p_as_of and e.reverses is null and e.status in (''Draft'', ''Posted'')');
  perform pg_temp.swap(f, '_summer_pay(p_as_of) s', '_summer_pay_split(p_as_of) s', 3);
  -- a reversed entry leaves the day free to be drafted again, once the entry that took it back is out of the books too
  perform pg_temp.swap(f, 'where source = src and status in (''Draft'', ''Posted'')) then', 'where source = src and reverses is null and status in (''Draft'', ''Posted'')) then');
  perform pg_temp.swap(f, '  if exists (select 1 from _summer_pay_split(p_as_of) s left join', '  if exists (select 1 from journal_entries where source = ''summer_pay_back:'' || p_as_of and reverses is null and status in (''Draft'', ''Posted'')) then
    return refuse(''finance.journal.enter'', format(''%s still takes back an entry that is no longer in the books. Reverse it, or remove the draft, and then draft this day again.'', (select min(id) from journal_entries where source = ''summer_pay_back:'' || p_as_of and reverses is null and status in (''Draft'', ''Posted''))), src); end if;
  if exists (select 1 from _summer_pay_split(p_as_of) s left join');
  perform pg_temp.swap('reverse_journal_entry(text, text)', '  return a || jsonb_build_object(''id'', je, ''reverses'', p_entry);', '  return a || jsonb_build_object(''id'', je, ''reverses'', p_entry, ''with'', _summer_twin(p_entry, trim(p_reason)));');
end $do$;

-- Pay earned and not yet paid is two entries, one for the day and one that takes it back the next day. Reversing one alone
-- would leave the other in the books, so the pair goes together.
create function _summer_twin(p_entry text, p_reason text) returns text language plpgsql security definer set search_path = public as $$
declare e journal_entries; t journal_entries; je text;
begin
  select * into e from journal_entries where id = p_entry;
  if coalesce(e.source, '') not like 'summer\_pay%:%' or e.reverses is not null then return null; end if;
  select * into t from journal_entries where source = case when e.source like 'summer\_pay\_back:%' then replace(e.source, 'summer_pay_back:', 'summer_pay:') else replace(e.source, 'summer_pay:', 'summer_pay_back:') end
     and reverses is null and status in ('Draft', 'Posted') order by created_at desc, id desc limit 1 for update;
  if not found then return null; end if;
  if t.status = 'Draft' then
    perform write_audit('finance.journal.drop', 'Allowed', format('%s dropped before posting, with %s reversed: %s', t.id, p_entry, p_reason));
    delete from journal_entries where id = t.id;
    return t.id;
  end if;
  insert into journal_entries (entry_date, period, source, description, reverses, created_by, trace)
    values (current_date, date_trunc('month', current_date)::date, t.source, format('Reverses %s, with %s: %s', t.id, p_entry, p_reason), t.id, current_person_id(), t.trace) returning id into je;
  insert into journal_lines (entry, account, fund, debit, credit, memo)
    select je, l.account, l.fund, l.credit, l.debit, format('Reversal of %s', t.id) from journal_lines l where l.entry = t.id;
  update journal_entries set status = 'Posted', posted_by = current_person_id(), posted_at = now() where id = je;
  update journal_entries set status = 'Reversed', reversed_by = je where id = t.id;
  perform write_audit('finance.journal.reverse', 'Allowed', format('%s reversed by %s, with %s: %s', t.id, je, p_entry, p_reason));
  return je;
end $$;

select _hand_functions_to_app();
