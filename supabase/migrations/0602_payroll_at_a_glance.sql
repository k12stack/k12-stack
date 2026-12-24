-- 0602: payroll you can check at a glance (docs/work-orders/2026-12-23-erp-office-speed.md).
--   * A run is read against each person's last check: who is new, who is missing, whose pay moved and which line moved it.
--   * One person is fixed and rebuilt without building the whole run again.
--   * Back pay is worked out from the rate HR approved and what was paid since it took effect. Nobody types the amount.
--   * What a run withheld for others (taxes, TRS, each payee) is listed and recorded as paid, and Finance clears it.
-- Payroll still never sets pay, and every amount here is read from a run's own lines.

create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text, p_times int default 1) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> p_times then raise exception '0602: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;

-- ------------------------------------------------------------------ one person, built again
-- The same build, for one person of a run. What concerns the whole run (rates not loaded, the TRS note) is left as it is.
do $do$
declare def text;
begin
  perform pg_temp.swap('_payroll_build(text)', '_payroll_build(p_run text)', '_payroll_build(p_run text, p_person uuid)');
  drop function _payroll_build(text);
  perform pg_temp.swap('_payroll_build(text, uuid)', '  delete from pay_run_lines where run = p_run;
  delete from pay_run_exceptions where run = p_run;', '  delete from pay_run_lines where run = p_run and (p_person is null or person = p_person);
  delete from pay_run_exceptions where run = p_run and (p_person is null or person = p_person);');
  perform pg_temp.swap('_payroll_build(text, uuid)', '  if not exists (select 1 from tax_tables where tax_year = yr and kind = ''federal_worksheet'') then',
                                                     '  if p_person is null and not exists (select 1 from tax_tables where tax_year = yr and kind = ''federal_worksheet'') then');
  perform pg_temp.swap('_payroll_build(text, uuid)', '  if fica.tax_year is null or ss = ''unknown'' then', '  if p_person is null and (fica.tax_year is null or ss = ''unknown'') then');
  perform pg_temp.swap('_payroll_build(text, uuid)', E'  if trs.school_year is null then\n    insert', E'  if p_person is null and trs.school_year is null then\n    insert');
  perform pg_temp.swap('_payroll_build(text, uuid)', 'where pay_group = r.pay_group and (r.only_person is null or person = r.only_person)',
                                                     'where pay_group = r.pay_group and (r.only_person is null or person = r.only_person) and (p_person is null or person = p_person)');
  perform pg_temp.swap('_payroll_build(text, uuid)', '  if trs_lines then', '  if trs_lines and p_person is null then');
end $do$;
create function _payroll_build(p_run text) returns void language sql security definer set search_path = public as $$ select _payroll_build(p_run, null) $$;
revoke all on function _payroll_build(text) from public, anon, authenticated;
revoke all on function _payroll_build(text, uuid) from public, anon, authenticated;

create function rebuild_pay_run_person(p_run text, p_person uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; r pay_runs;
begin
  a := authorize('payroll.run.draft', 'payroll');
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into r from pay_runs where id = p_run for update;
  if not found then return refuse('payroll.run.draft', 'There is no such pay run.', p_run); end if;
  if r.status <> 'Draft' then return refuse('payroll.run.draft', 'Only a draft can be changed. Send the run back to draft first.', p_run); end if;
  if not exists (select 1 from payroll_people where person = p_person and pay_group = r.pay_group) then
    return refuse('payroll.run.draft', 'That person is not in this run''s pay group.', p_run); end if;
  perform _payroll_build(p_run, p_person);
  perform write_audit('payroll.run.draft', 'Allowed', format('%s built again for %s', p_run, _payroll_name(p_person)));
  return a || jsonb_build_object('id', p_run, 'name', _payroll_name(p_person),
    'blocking', (select count(*) from pay_run_exceptions where run = p_run and person = p_person and blocking));
end $$;

-- ------------------------------------------------------------------ a run against each person's last check
-- The run whose checks a person's check is compared with: the last one paid to them before this run's pay date
create function _last_check_run(p_run text, p_person uuid) returns text language sql stable security definer set search_path = public as $$
  select c.run from paychecks c, pay_runs r where r.id = p_run and c.person = p_person and c.status = 'Issued' and c.run <> p_run and c.pay_date <= r.pay_date
   order by c.pay_date desc, c.number desc limit 1 $$;

-- What moved, line by line: "Overtime +$45.00". The biggest first.
create function _pay_moves(p_run text, p_last text, p_person uuid) returns jsonb language sql stable security definer set search_path = public set enable_seqscan = off set jit = off as $$
  with x as (select l.kind, l.code, sum(l.amount) filter (where l.run = p_run) as now, sum(l.amount) filter (where l.run = p_last) as last,
                    sum(l.hours) filter (where l.run = p_run) as hours, sum(l.hours) filter (where l.run = p_last) as last_hours, max(l.explanation) filter (where l.run = p_run) as why
               from pay_run_lines l where l.person = p_person and l.run in (p_run, p_last) group by 1, 2)
  select coalesce(jsonb_agg(jsonb_build_object('kind', x.kind, 'code', x.code, 'name', coalesce(e.name, d.name, case x.code when 'FIT' then 'Federal income tax' when 'MED' then 'Medicare' when 'SS' then 'Social Security'
             when 'TRS' then 'TRS member contribution' when 'TRS_CARE' then 'TRS-Care member contribution' when 'MED_ER' then 'Medicare, district share' when 'SS_ER' then 'Social Security, district share'
             when 'TRS_ER' then 'TRS, district share' when 'TRS_CARE_ER' then 'TRS-Care, district share' end, x.code),
           'now', coalesce(x.now, 0), 'last', coalesce(x.last, 0), 'change', coalesce(x.now, 0) - coalesce(x.last, 0), 'hours', x.hours, 'last_hours', x.last_hours, 'why', x.why)
           order by case x.kind when 'earning' then 0 when 'tax' then 1 when 'deduction' then 2 else 3 end, abs(coalesce(x.now, 0) - coalesce(x.last, 0)) desc, x.code), '[]')
    from x left join earning_codes e on e.code = x.code and x.kind = 'earning' left join deduction_codes d on d.code = x.code and x.kind in ('deduction', 'employer') $$;

create function pay_run_review(p_run text, p_show text default 'attention', p_q text default null, p_offset int default 0, p_limit int default 50) returns jsonb
language plpgsql stable security definer set search_path = public set jit = off set enable_nestloop = off set statement_timeout = '30s' as $$
declare r pay_runs; prior pay_runs; n jsonb; rows_ jsonb; total int; lim int := least(greatest(coalesce(p_limit, 50), 1), 200); q text := lower(nullif(trim(p_q), ''));
begin
  if not payroll_staff() then return jsonb_build_object('allowed', false, 'reason', 'Payroll staff and the chief over Payroll see this.'); end if;
  select * into r from pay_runs where id = p_run;
  if not found then return jsonb_build_object('allowed', false, 'reason', 'There is no such pay run.'); end if;
  select * into prior from pay_runs x where x.pay_group = r.pay_group and x.status = 'Released' and x.kind = 'regular' and x.pay_date < r.pay_date order by x.pay_date desc, x.released_at desc limit 1;

  with now_ as materialized (
         select l.person, coalesce(sum(l.amount) filter (where l.kind = 'earning'), 0) as gross,
                coalesce(sum(l.amount) filter (where l.kind = 'earning'), 0) - coalesce(sum(l.amount) filter (where l.kind in ('deduction', 'tax')), 0) as net
           from pay_run_lines l where l.run = p_run group by l.person),
       last_ as materialized (
         select distinct on (c.person) c.person, c.run, c.gross, c.net, c.pay_date from paychecks c
          where c.status = 'Issued' and c.run <> p_run and c.pay_date <= r.pay_date order by c.person, c.pay_date desc, c.number desc),
       ex as materialized (select e.person, bool_or(e.blocking) as blocks, bool_and(e.kind = 'no_w4') as only_w4, jsonb_agg(jsonb_build_object('blocking', e.blocking, 'message', e.message) order by e.blocking desc, e.kind) as list
                from pay_run_exceptions e where e.run = p_run and e.person is not null and e.kind not in ('new', 'variance') group by e.person),
       who as (select person from now_ union select person from ex
               union select c.person from paychecks c where c.run = prior.id and c.status = 'Issued' and r.kind = 'regular' and r.only_person is null),
       x as materialized (
         select w.person, _p.full_name as name, pp.employee_id, coalesce(o.gross, 0) as gross, coalesce(o.net, 0) as net, l.gross as last_gross, l.net as last_net, l.run as last_run, l.pay_date as last_date,
                coalesce(e.blocks, false) as blocks, coalesce(e.list, '[]') as list, coalesce(e.only_w4, true) as only_w4,
                case when coalesce(e.blocks, false) then 'blocked' when o.person is null then 'missing' when l.person is null then 'new'
                     when o.gross <> l.gross then 'gross' when o.net <> l.net then 'net' else 'same' end as what
           from who w join people _p on _p.id = w.person left join payroll_people pp on pp.person = w.person
                left join now_ o on o.person = w.person left join last_ l on l.person = w.person left join ex e on e.person = w.person),
       f as (select * from x where (q is null or lower(x.name) like '%' || q || '%' or lower(x.employee_id) like q || '%')
                and case coalesce(p_show, 'attention') when 'all' then true when 'attention' then x.what <> 'same' or not x.only_w4 when 'changed' then x.what in ('gross', 'net')
                         when 'review' then x.list <> '[]' and not x.blocks else x.what = p_show end)
  select (select jsonb_build_object('people', count(*) filter (where o.person is not null), 'blocked', count(*) filter (where x.blocks), 'review', count(*) filter (where x.list <> '[]' and not x.blocks),
                   'new', count(*) filter (where o.person is not null and x.last_run is null), 'missing', count(*) filter (where o.person is null and x.last_run is not null),
                   'changed', count(*) filter (where x.what in ('gross', 'net')), 'same', count(*) filter (where x.what = 'same'))
            from x left join now_ o on o.person = x.person),
         (select count(*) from f),
         (select coalesce(jsonb_agg(to_jsonb(p) - 'blocks' - 'only_w4'), '[]') from (select * from f
            order by blocks desc, abs(gross - coalesce(last_gross, 0)) desc, abs(net - coalesce(last_net, 0)) desc, name limit lim offset greatest(coalesce(p_offset, 0), 0)) p)
    into n, total, rows_;

  return jsonb_build_object('allowed', true, 'counts', n, 'total', total, 'shown', coalesce(p_show, 'attention'), 'offset', greatest(coalesce(p_offset, 0), 0),
    'run', jsonb_build_object('id', r.id, 'group', r.pay_group, 'pay_date', r.pay_date, 'status', r.status, 'gross', r.gross, 'net', r.net),
    'prior', case when prior.id is not null then jsonb_build_object('id', prior.id, 'pay_date', prior.pay_date) end,
    'sources', (select coalesce(jsonb_agg(distinct l.inputs ->> 'source'), '[]') from pay_run_lines l where l.run = p_run and l.kind = 'tax' and l.inputs ? 'source'),
    'whole_run', (select coalesce(jsonb_agg(jsonb_build_object('blocking', e.blocking, 'message', e.message) order by e.blocking desc), '[]') from pay_run_exceptions e where e.run = p_run and e.person is null),
    -- the two runs side by side; a voided check is not in the last one
    'totals', (select jsonb_agg(jsonb_build_object('name', t.name, 'now', t.now, 'last', t.last, 'change', t.now - t.last) order by t.o) from (
        select k.o, k.name, coalesce(sum(l.amount) filter (where l.run = p_run), 0) as now, coalesce(sum(l.amount) filter (where l.run = prior.id), 0) as last
          from (values (1, 'Gross pay', array['earning'], null::text), (2, 'Federal income tax', array['tax'], '^FIT$'), (3, 'Social Security and Medicare', array['tax'], '^(SS|MED)$'),
                       (4, 'TRS and TRS-Care, withheld', array['tax'], '^TRS'), (5, 'Other deductions', array['deduction'], null), (6, 'Paid by the district on top', array['employer'], null)) k(o, name, kinds, codes)
               left join pay_run_lines l on l.run in (p_run, prior.id) and l.kind = any (k.kinds) and (k.codes is null or l.code ~ k.codes)
                 and not exists (select 1 from paychecks c where c.run = l.run and c.person = l.person and c.status = 'Voided')
         group by 1, 2) t),
    -- a missing W-4 is the same news every payday, so by itself it does not bring someone to the list
    -- _pay_moves is asked only for the people on this page
    'people', (select coalesce(jsonb_agg(v || jsonb_build_object('moves', (select coalesce(jsonb_agg(m), '[]') from (select m from jsonb_array_elements(_pay_moves(p_run, v ->> 'last_run', (v ->> 'person')::uuid)) m
                        where (m ->> 'change')::numeric <> 0 and m ->> 'kind' <> 'employer' order by abs((m ->> 'change')::numeric) desc limit 4) z)) order by o), '[]') from jsonb_array_elements(rows_) with ordinality t(v, o)));
end $$;

-- One person's check beside their last one, every line and where it came from
create function pay_run_person(p_run text, p_person uuid) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare r pay_runs; l text; c paychecks;
begin
  if not payroll_staff() then return jsonb_build_object('allowed', false, 'reason', 'Payroll staff and the chief over Payroll see this.'); end if;
  select * into r from pay_runs where id = p_run;
  if not found then return jsonb_build_object('allowed', false, 'reason', 'There is no such pay run.'); end if;
  l := _last_check_run(p_run, p_person);
  select * into c from paychecks where run = l and person = p_person and status = 'Issued';
  return jsonb_build_object('allowed', true, 'person', p_person, 'name', _payroll_name(p_person), 'run', p_run, 'pay_date', r.pay_date, 'status', r.status,
    'may_rebuild', r.status = 'Draft' and check_authority(current_person_id(), 'payroll.run.draft', 'payroll') is null,
    'last', case when c.id is not null then jsonb_build_object('run', c.run, 'pay_date', c.pay_date, 'gross', c.gross, 'net', c.net, 'number', c.number) end,
    'lines', _pay_moves(p_run, l, p_person),
    'exceptions', (select coalesce(jsonb_agg(jsonb_build_object('blocking', e.blocking, 'message', e.message) order by e.blocking desc), '[]') from pay_run_exceptions e where e.run = p_run and e.person = p_person));
end $$;

-- ------------------------------------------------------------------ back pay
-- An adjustment that settles a rate change names the pay rate event it settles, so the same change is never paid twice.
alter table pay_adjustments add column back_pay_for bigint;

-- What each person is still owed since their approved pay took effect. A salaried check paid at another amount is owed the
-- difference; an hour is owed the difference between the rate it was paid at and the rate HR approved from that week on.
create function _back_pay(p_person uuid default null) returns table (person uuid, trace bigint, since date, checks int, paid numeric, should numeric, already numeric, words text)
language sql stable security definer set search_path = public set jit = off as $$
  with pp as (select w.*, coalesce((e.payload ->> 'effective')::date, w.first_check) as since from payroll_people w left join events e on e.id = w.trace
               where w.status = 'Active' and not w.from_file and w.trace is not null and (p_person is null or w.person = p_person)),
       sal as (select p.person, p.trace, p.since, l.run, sum(l.amount) as paid, max(case when (l.inputs ->> 'check_no')::int = p.checks then coalesce(p.last_check, p.check_amount) else p.check_amount end) as should
                 from pp p join pay_run_lines l on l.person = p.person and l.code = 'REG' and l.inputs ? 'check_no' join pay_runs x on x.id = l.run
                where p.pay_type = 'Salaried' and p.check_amount > 0 and x.status = 'Released' and x.pay_date >= p.first_check
                  and (l.inputs ->> 'check_amount')::numeric is distinct from p.check_amount
                  and not exists (select 1 from paychecks c where c.run = l.run and c.person = l.person and c.status = 'Voided')
                group by p.person, p.trace, p.since, l.run),
       hr as (select p.person, p.trace, p.since, h.timesheet::text as run, round(sum(h.regular_hours * h.regular_rate + h.overtime_hours * h.overtime_rate), 2) as paid,
                     round(sum((h.regular_hours * h.regular_rate + h.overtime_hours * h.overtime_rate) * p.hourly_rate / nullif(h.regular_rate, 0)), 2) as should
                from pp p join pay_hours h on h.person = p.person
               where p.pay_type = 'Hourly' and p.hourly_rate > 0 and h.paid_run is not null and h.week_start >= p.since and h.code = 'REG' and h.regular_rate > 0 and h.regular_rate <> p.hourly_rate
                 -- only hours paid at an earlier approved rate of this same person: another job has its own rate
                 and exists (select 1 from events o where o.name = 'people.pay_rate.approved' and o.id < p.trace and (o.payload ->> 'person')::uuid = p.person and (o.payload ->> 'hourly_rate')::numeric = h.regular_rate)
               group by p.person, p.trace, p.since, h.timesheet)
  select u.person, u.trace, u.since, count(*)::int, sum(u.paid), sum(u.should), coalesce((select sum(j.amount) from pay_adjustments j where j.person = u.person and j.back_pay_for = u.trace), 0),
         format('%s paid %s since %s and should have paid %s', case when u.k = 's' then _n_words(count(*), 'check', 'checks') else _n_words(count(*), 'week', 'weeks') end,
                money_text(sum(u.paid)), to_char(u.since, 'FMMon FMDD'), money_text(sum(u.should)))
    from (select 's' as k, * from sal union all select 'h', * from hr) u group by u.k, u.person, u.trace, u.since
  having sum(u.should) <> sum(u.paid) $$;

create function back_pay_owed() returns jsonb language plpgsql stable security definer set search_path = public as $$
begin
  if not payroll_staff() then return jsonb_build_object('allowed', false, 'reason', 'Payroll staff and the chief over Payroll see this.'); end if;
  return (select jsonb_build_object('allowed', true, 'may_add', check_authority(current_person_id(), 'payroll.adjust', 'payroll') is null,
      'owed', coalesce(sum(greatest(b.should - b.paid - b.already, 0)), 0),
      'people', coalesce(jsonb_agg(jsonb_build_object('person', b.person, 'name', _payroll_name(b.person), 'since', b.since, 'checks', b.checks, 'paid', b.paid, 'should', b.should,
                                  'already', b.already, 'owed', b.should - b.paid - b.already, 'words', b.words, 'trace', b.trace) order by b.should - b.paid - b.already desc), '[]'))
    from _back_pay() b where b.should - b.paid - b.already <> 0);
end $$;

-- Adds what is owed as one-time adjustments, one a person. Each still needs a second person, as any adjustment does.
-- Someone paid too much is only shown: taking pay back is the district's decision.
create function add_back_pay(p_people uuid[]) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; b record; n int := 0; total numeric := 0; skipped jsonb := '[]'; owed numeric;
begin
  a := authorize('payroll.adjust', 'payroll');
  if not (a ->> 'allowed')::boolean then return a; end if;
  if coalesce(cardinality(p_people), 0) = 0 then return refuse('payroll.adjust', 'Choose at least one person.'); end if;
  perform pg_advisory_xact_lock(hashtext('back_pay:' || current_org()));   -- two people adding at once must not add it twice
  for b in select * from _back_pay() x where x.person = any (p_people) loop
    owed := b.should - b.paid - b.already;
    if owed <= 0 then continue; end if;
    if b.person = current_person_id() then skipped := skipped || jsonb_build_array(jsonb_build_object('name', _payroll_name(b.person), 'reason', 'You can''t add pay for yourself.')); continue; end if;
    insert into pay_adjustments (person, code, amount, note, entered_by, back_pay_for)
      values (b.person, 'ADJ', owed, format('Back pay: %s (pay rate, event %s).', b.words, b.trace), current_person_id(), b.trace);
    n := n + 1; total := total + owed;
  end loop;
  perform write_audit('payroll.adjust', 'Allowed', format('Back pay added for %s people, %s', n, total));
  return a || jsonb_build_object('added', n, 'total', total, 'skipped', skipped);
end $$;

-- Many adjustments approved in one step. Each one is checked by itself; the ones this person can't approve say why.
create function approve_pay_adjustments(p_ids uuid[]) returns jsonb language plpgsql security definer set search_path = public as $$
declare i uuid; x jsonb; ok int := 0; no jsonb := '[]';
begin
  if coalesce(cardinality(p_ids), 0) not between 1 and 5000 then return jsonb_build_object('allowed', false, 'reason', 'Choose between 1 and 5,000 adjustments.'); end if;
  foreach i in array p_ids loop
    x := approve_pay_adjustment(i);
    if (x ->> 'allowed')::boolean then ok := ok + 1; else no := no || jsonb_build_array(jsonb_build_object('id', i, 'reason', x ->> 'reason')); end if;
  end loop;
  return jsonb_build_object('allowed', ok > 0, 'approved', ok, 'refused', no, 'reason', case when ok = 0 then no -> 0 ->> 'reason' end);
end $$;

-- ------------------------------------------------------------------ what a run owes to others
insert into authority_rules (action, role_min, level_min, note, org_id, department)
select 'payroll.owed.record', 'Manager', null, 'Payroll: record that taxes, TRS or a payee was paid what a run withheld', o.id, (select u.id from org_units u where u.org_id = o.id and u.id = 'payroll')
  from organizations o where not exists (select 1 from authority_rules r where r.org_id = o.id and r.action = 'payroll.owed.record');

create sequence payroll_remittance_no start 101;
grant usage on sequence payroll_remittance_no to k12_app;
create table payroll_remittances (
  id text primary key default 'WH-' || nextval('payroll_remittance_no'),
  payee text not null, amount numeric(14,2) not null check (amount > 0),
  runs text[] not null, paid_on date not null,
  method text not null check (method in ('Electronic', 'Wire', 'Check')), reference text not null,
  funds jsonb not null,                       -- what each fund paid, so undoing it puts back exactly that
  status text not null default 'Paid' check (status in ('Paid', 'Undone')),
  recorded_by uuid references people(id) on delete set null deferrable, recorded_at timestamptz not null default now(),
  undone_by uuid references people(id) on delete set null deferrable, undone_reason text,
  entry text
);
select _org_table('payroll_remittances');
create policy payroll_staff on payroll_remittances for select to authenticated using ((select payroll_staff()));
grant select on payroll_remittances to authenticated;
create trigger legal_hold_guard before delete on payroll_remittances for each row execute function _legal_hold_guard();
alter table payroll_liabilities add column remittance text references payroll_remittances(id) on delete set null;
create index on payroll_liabilities (remittance);

-- What is still in accounts payable for one run, by fund: what its entry credited there, less checks voided since and what was already sent
create function _payroll_owed_funds(p_run text) returns table (fund text, amount numeric) language sql stable security definer set search_path = public as $$
  select f, sum(v) from (
    select x ->> 'fund' as f, (x ->> 'credit')::numeric as v from jsonb_array_elements(_payroll_journal(p_run)) x where x ->> 'memo' = 'Withheld and owed'
    union all select x ->> 'fund', -(x ->> 'credit')::numeric from paychecks c, jsonb_array_elements(_payroll_journal(p_run, c.person)) x
     where c.run = p_run and c.status = 'Voided' and x ->> 'memo' = 'Withheld and owed'
    union all select f.key, -(f.value ->> 0)::numeric from payroll_remittances m, jsonb_each(m.funds -> p_run) f where m.status = 'Paid' and m.runs @> array[p_run]) y
   group by f having sum(v) <> 0 $$;

create function payroll_owed() returns jsonb language plpgsql stable security definer set search_path = public as $$
begin
  if not payroll_staff() then return jsonb_build_object('allowed', false, 'reason', 'Payroll staff and the chief over Payroll see this.'); end if;
  return jsonb_build_object('allowed', true, 'may_record', check_authority(current_person_id(), 'payroll.owed.record', 'payroll') is null,
    'open', (select coalesce(jsonb_agg(to_jsonb(o) order by o.pay_date, o.payee), '[]') from (
        select l.run, r.pay_date, r.pay_group, l.payee, sum(l.amount) as amount, count(distinct l.paycheck) as people,
               (select jsonb_agg(jsonb_build_object('code', c.code, 'amount', c.a) order by c.code) from (select i.code, sum(i.amount) as a from payroll_liabilities i
                  where i.run = l.run and i.payee = l.payee and i.status = 'Open' group by i.code) c) as codes
          from payroll_liabilities l join pay_runs r on r.id = l.run where l.status = 'Open' group by l.run, r.pay_date, r.pay_group, l.payee) o),
    'paid', (select coalesce(jsonb_agg(jsonb_build_object('id', m.id, 'payee', m.payee, 'amount', m.amount, 'runs', to_jsonb(m.runs), 'paid_on', m.paid_on, 'method', m.method, 'reference', m.reference,
                 'status', m.status, 'by', _payroll_name(m.recorded_by), 'entry', m.entry, 'undone_reason', m.undone_reason) order by m.paid_on desc, m.id desc), '[]')
               from (select * from payroll_remittances order by paid_on desc, id desc limit 100) m));
end $$;

-- Records money that has already gone: the federal deposit, the TRS payment, a payee's wire or check. It sends nothing.
create function record_payroll_owed(p_runs text[], p_payee text, p_paid_on date, p_method text, p_reference text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb; id_ text; run_ text; amt numeric; open_ numeric; total numeric := 0; funds_ jsonb := '{}'; lines jsonb := '[]'; one jsonb; f record; left_ numeric; ap numeric; share numeric;
begin
  select sum(l.amount) into total from payroll_liabilities l where l.run = any (p_runs) and l.payee = p_payee and l.status = 'Open';
  a := authorize('payroll.owed.record', 'payroll', total);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if coalesce(total, 0) <= 0 then return refuse('payroll.owed.record', 'Nothing is owed to them for those runs. It may have been recorded already.'); end if;
  if p_paid_on is null or p_paid_on > current_date then return refuse('payroll.owed.record', 'Give the day it was paid. It can''t be in the future.'); end if;
  if coalesce(p_method, '') not in ('Electronic', 'Wire', 'Check') then return refuse('payroll.owed.record', 'Say how it was paid: Electronic, Wire or Check.'); end if;
  if length(trim(coalesce(p_reference, ''))) < 3 then return refuse('payroll.owed.record', 'Give the confirmation or check number, so the bank reconciliation can match it.'); end if;
  if trim(p_reference) ~ '\d{9,}' and p_method <> 'Electronic' then return refuse('payroll.owed.record', 'That looks like an account number. Give the check or wire confirmation number.'); end if;
  if exists (select 1 from pay_runs where id = any (p_runs) and entry is null) then return refuse('payroll.owed.record', 'One of those runs has not posted to the books yet. Finance looks at its entry first.'); end if;

  -- each run's amount is taken from its funds in proportion; the last payee of a run takes exactly what is left in each fund
  foreach run_ in array p_runs loop
    perform 1 from pay_runs where id = run_ for update;
    select coalesce(sum(l.amount) filter (where l.payee = p_payee), 0), coalesce(sum(l.amount), 0) into amt, open_ from payroll_liabilities l where l.run = run_ and l.status = 'Open';
    if amt = 0 then continue; end if;
    select coalesce(sum(x.amount), 0) into ap from _payroll_owed_funds(run_) x;
    if ap <= 0 then return refuse('payroll.owed.record', format('%s has nothing left in accounts payable, so this can''t be cleared from the books. Finance looks at its entry first.', run_)); end if;
    left_ := amt; one := '{}';
    for f in select x.fund, x.amount, row_number() over (order by x.amount, x.fund) as rn, count(*) over () as n from _payroll_owed_funds(run_) x order by x.amount, x.fund loop
      share := case when f.rn = f.n then left_ when amt = open_ and ap = open_ then f.amount else round(amt * f.amount / ap, 2) end;
      left_ := left_ - share;
      if share <> 0 then one := one || jsonb_build_object(f.fund, jsonb_build_array(share)); end if;
    end loop;
    funds_ := funds_ || jsonb_build_object(run_, one);
  end loop;
  select jsonb_agg(l) into lines from (
    select jsonb_build_object('account', control_account('ap', s.fund), 'fund', s.fund, 'debit', s.v, 'credit', 0, 'memo', 'Paid to ' || p_payee) as l
      from (select e.key as fund, sum((e.value ->> 0)::numeric) as v from jsonb_each(funds_) r, jsonb_each(r.value) e group by e.key) s
    union all
    select jsonb_build_object('account', control_account('cash', s.fund), 'fund', s.fund, 'debit', 0, 'credit', s.v, 'memo', 'Paid to ' || p_payee)
      from (select e.key as fund, sum((e.value ->> 0)::numeric) as v from jsonb_each(funds_) r, jsonb_each(r.value) e group by e.key) s) y;

  insert into payroll_remittances (payee, amount, runs, paid_on, method, reference, funds, recorded_by)
    values (p_payee, total, p_runs, p_paid_on, p_method, trim(p_reference), funds_, current_person_id()) returning id into id_;
  update payroll_liabilities set status = 'Paid', remittance = id_ where run = any (p_runs) and payee = p_payee and status = 'Open';
  perform _publish('payroll.owed.paid', jsonb_build_object('remittance', id_, 'payee', p_payee, 'amount', total, 'paid_on', p_paid_on, 'reference', trim(p_reference), 'runs', to_jsonb(p_runs), 'lines', lines), null);
  perform write_audit('payroll.owed.record', 'Allowed', format('MONEY: %s, %s to %s, %s %s', id_, total, p_payee, p_method, trim(p_reference)));
  return a || jsonb_build_object('id', id_, 'amount', total, 'entry', (select entry from payroll_remittances where id = id_));
end $$;

-- Recorded by mistake: the entry is reversed and what was owed is owed again. The record stays.
create function undo_payroll_owed(p_id text, p_reason text) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; m payroll_remittances; lines jsonb;
begin
  select * into m from payroll_remittances where id = p_id for update;
  if not found then return jsonb_build_object('allowed', false, 'reason', 'There is no such payment.'); end if;
  a := authorize('payroll.owed.record', 'payroll', m.amount);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if m.status <> 'Paid' then return refuse('payroll.owed.record', 'It is already undone.', p_id); end if;
  if length(trim(coalesce(p_reason, ''))) < 5 then return refuse('payroll.owed.record', 'Say what was wrong. It stays on the record.', p_id); end if;
  select jsonb_agg(l) into lines from (
    select jsonb_build_object('account', control_account(k.kind, s.fund), 'fund', s.fund, 'debit', case k.kind when 'cash' then s.v else 0 end, 'credit', case k.kind when 'ap' then s.v else 0 end, 'memo', 'Undone: ' || m.payee) as l
      from (select e.key as fund, sum((e.value ->> 0)::numeric) as v from jsonb_each(m.funds) r, jsonb_each(r.value) e group by e.key) s, (values ('cash'), ('ap')) k(kind)) y;
  update payroll_remittances set status = 'Undone', undone_by = current_person_id(), undone_reason = trim(p_reason) where id = p_id;
  update payroll_liabilities set status = 'Open', remittance = null where remittance = p_id;
  perform _publish('payroll.owed.undone', jsonb_build_object('remittance', p_id, 'payee', m.payee, 'amount', m.amount, 'reason', trim(p_reason), 'lines', lines), null);
  perform write_audit('payroll.owed.record', 'Allowed', format('MONEY: %s undone: %s', p_id, trim(p_reason)));
  return a || jsonb_build_object('id', p_id, 'status', 'Undone');
end $$;

create function finance_on_payroll_owed(p_event bigint) returns void language plpgsql security definer set search_path = public as $$
declare e events; p jsonb; je text;
begin
  select * into e from events where id = p_event; p := e.payload;
  if e.name = 'payroll.owed.paid' then
    je := _post_lines(p_event, p ->> 'remittance', format('Paid %s what payroll withheld (%s)', p ->> 'payee', p ->> 'reference'), (p ->> 'paid_on')::date, p -> 'lines');
    update payroll_remittances set entry = je where id = p ->> 'remittance';
  else
    perform _post_lines(p_event, p ->> 'remittance', format('%s undone: %s', p ->> 'remittance', p ->> 'reason'), current_date, p -> 'lines');
  end if;
end $$;
insert into subscriptions (stack, pattern, purpose, handler) values
  ('finance', 'payroll.owed.paid', 'Finance: clear accounts payable when withheld pay is sent on', 'finance_on_payroll_owed'),
  ('finance', 'payroll.owed.undone', 'Finance: put it back when that was recorded by mistake', 'finance_on_payroll_owed')
on conflict (stack, pattern) do update set purpose = excluded.purpose, handler = excluded.handler;

-- ------------------------------------------------------------------ the Pay runs screen, a page at a time
-- It used to read every exception and every paycheck the district ever had. At 8,000 people that is 16,000 rows a payday.
create function pay_runs_page() returns jsonb language plpgsql stable security definer set search_path = public as $$
begin
  if not payroll_staff() then return jsonb_build_object('allowed', false, 'reason', 'Payroll staff and the chief over Payroll see this.'); end if;
  return jsonb_build_object('allowed', true, 'runs', (select coalesce(jsonb_agg(jsonb_build_object('id', r.id, 'pay_group', r.pay_group, 'pay_date', r.pay_date, 'kind', r.kind, 'status', r.status, 'gross', r.gross, 'net', r.net,
      'blocking', (select count(*) from pay_run_exceptions e where e.run = r.id and e.blocking), 'owed', (select coalesce(sum(l.amount), 0) from payroll_liabilities l where l.run = r.id and l.status = 'Open')) order by r.pay_date desc, r.id desc), '[]')
    from (select * from pay_runs order by pay_date desc, id desc limit 100) r));
end $$;
create function find_paychecks(p_q text default null, p_offset int default 0, p_show text default 'all') returns jsonb language plpgsql stable security definer set search_path = public as $$
declare q text := lower(nullif(trim(p_q), ''));
begin
  if not payroll_staff() then return jsonb_build_object('allowed', false, 'reason', 'Payroll staff and the chief over Payroll see this.'); end if;
  return (with f as (select c.*, p.full_name as name from paychecks c join people p on p.id = c.person
      where (q is null or lower(p.full_name) like '%' || q || '%' or lower(c.id) = q or lower(c.run) = q or c.number::text = q) and (coalesce(p_show, 'all') = 'all' or c.status = p_show))
    select jsonb_build_object('allowed', true, 'total', (select count(*) from f), 'rows', (select coalesce(jsonb_agg(jsonb_build_object('id', x.id, 'run', x.run, 'person', x.person, 'name', x.name, 'gross', x.gross, 'net', x.net,
        'number', x.number, 'pay_date', x.pay_date, 'status', x.status, 'void_reason', x.void_reason, 'reissued_as', x.reissued_as)), '[]')
      from (select * from f order by pay_date desc, number desc limit 50 offset greatest(coalesce(p_offset, 0), 0)) x)));
end $$;

select _hand_functions_to_app();
