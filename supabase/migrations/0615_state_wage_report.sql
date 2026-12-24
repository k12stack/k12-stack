-- 0615: the state's quarterly wage report (docs/work-orders/2026-12-24-wages-raises-benefits.md).
-- Read from the Texas Workforce Commission's own pages and layouts on Dec 24, 2026:
--   * Reporting and Determining Taxable Wages: wages are reported when paid; what an employee gives up from pay is still wages;
--     tax is on the first $9,000 a person is paid in a year; an employer that reimburses the state files the report and owes no tax.
--   * ICESA Format (what QuickFile takes today) and the wage report specifications for the state's new system, TxUS (revised
--     12/15/2026). The state had not said when TxUS opens, so the district picks the layout.
-- Two places in the older layout do not agree with themselves. The file follows the newer one for both, and the screen says to check them:
-- the quarter's wages go in columns 64 to 77, and the quarter is written as its last month and the year.
create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text, p_times int default 1) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> p_times then raise exception '0615: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;

create table state_wage_bases (from_year int primary key, amount numeric(12,2) not null, source_ref text not null);
comment on table state_wage_bases is 'The part of a person''s yearly pay the state taxes for unemployment, from the year it started here (0615). Loaded only by migration.';
alter table state_wage_bases enable row level security;
create policy everyone_reads on state_wage_bases for select to authenticated using (true);
grant select on state_wage_bases to authenticated, k12_app;
insert into state_wage_bases values (2026, 9000, 'Texas Workforce Commission, Reporting and Determining Taxable Wages, read Dec 24, 2026');

create table wage_filing (
  org_id uuid primary key default current_org() references organizations(id) on delete cascade,
  account text not null check (account ~ '^[0-9]{9}$'), pays text not null check (pays in ('Reimburses the state', 'Pays the tax')), rate numeric(6,5) not null default 0 check (rate >= 0 and rate < 1),
  layout text not null default 'QuickFile' check (layout in ('QuickFile', 'TxUS')), naics text not null default '611110' check (naics ~ '^[0-9]{6}$'), county text not null check (county ~ '^[0-9]{3}$'), outside_county int not null default 0 check (outside_county between 0 and 9999999),
  saved_by uuid references people(id), saved_at timestamptz not null default now());
comment on table wage_filing is 'How a district files its state wage report: its employer account, whether it reimburses or pays the tax, and the file layout (0615).';
select _org_table('wage_filing');
create policy office_reads on wage_filing for select to authenticated using ((select payroll_staff()));
create policy superintendent_reads on wage_filing for select to authenticated using ((select reads_all()));

create table wage_report_left_out (
  id bigserial primary key, org_id uuid not null default current_org() references organizations(id) on delete cascade,
  person uuid not null references people(id), from_year int not null, from_quarter int not null check (from_quarter between 1 and 4), reason text not null, set_by uuid references people(id), set_at timestamptz not null default now(), ended_by uuid references people(id), ended_at timestamptz,
  back_year int, back_quarter int);
comment on table wage_report_left_out is 'People whose pay the state wage report does not list, from which quarter, until which one they are back on it, and why (0615). Which work the state exempts is for the district''s counsel.';
create unique index wage_report_left_out_one on wage_report_left_out (person) where ended_at is null;
select _org_table('wage_report_left_out');
create policy office_reads on wage_report_left_out for select to authenticated using ((select payroll_staff()));
create policy superintendent_reads on wage_report_left_out for select to authenticated using ((select reads_all()));
create trigger legal_hold_guard before delete on wage_report_left_out for each row execute function _legal_hold_guard();

create function save_wage_filing(p jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare bad text; acct text := _digits(p ->> 'account'); pct numeric;
begin
  if not chief_over(current_person_id(), 'payroll') then return refuse('payroll.setup', 'The chief over Payroll sets this. Ask them to copy it from the state''s letters.'); end if;
  if coalesce(p ->> 'rate', '') ~ '^[0-9]{1,2}(\.[0-9]{1,3})?$' then pct := (p ->> 'rate')::numeric; end if;
  bad := case when length(acct) <> 9 then 'The state''s employer account has nine digits. Copy it from any letter about unemployment, leading zeros included.'
    when coalesce(p ->> 'pays', '') not in ('Reimburses the state', 'Pays the tax') then 'Say how the district pays for unemployment. It either reimburses the state for claims or pays the tax each quarter.'
    when p ->> 'pays' = 'Pays the tax' and coalesce(pct, 0) <= 0 then 'A district that pays the tax has a rate. Copy the percent from this year''s rate notice, like 0.25.'
    when coalesce(p ->> 'county', '') !~ '^[0-9]{3}$' then 'The county is a three-digit code from the state''s list. Find the county where most of the staff work.'
    when coalesce(p ->> 'naics', '') !~ '^[0-9]{6}$' then 'The kind of employer is a six-digit code. For a school district it is usually 611110.'
    when coalesce(p ->> 'outside_county', '0') !~ '^[0-9]{1,6}$' then 'The number who work outside that county has to be a whole number. Put 0 if no one does.'
    when coalesce(p ->> 'layout', '') not in ('QuickFile', 'TxUS') then 'Choose which layout the state takes now. Until it opens its new system, that is QuickFile.' end;
  if bad is not null then return refuse('payroll.setup', bad); end if;
  insert into wage_filing (account, pays, rate, layout, naics, county, outside_county, saved_by)
    values (acct, p ->> 'pays', case when p ->> 'pays' = 'Pays the tax' then pct / 100 else 0 end, p ->> 'layout', p ->> 'naics', p ->> 'county', coalesce(nullif(p ->> 'outside_county', '')::int, 0), current_person_id())
  on conflict (org_id) do update set account = excluded.account, pays = excluded.pays, rate = excluded.rate, layout = excluded.layout, naics = excluded.naics, county = excluded.county, outside_county = excluded.outside_county, saved_by = excluded.saved_by, saved_at = now();
  perform write_audit('payroll.setup', 'Allowed', 'How the district files its state wage report was saved');
  return jsonb_build_object('allowed', true);
end $$;

-- p_reason empty puts them back on the report.
create function leave_off_wage_report(p_person uuid, p_year int, p_quarter int, p_reason text) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('payroll.file.make', 'payroll'); why text := nullif(trim(p_reason), ''); who text;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if p_person = current_person_id() then return refuse('payroll.file.make', 'That is your own pay. Someone else in Payroll who makes the files decides it.'); end if;
  select _payroll_name(person) into who from payroll_people where person = p_person;
  if who is null or p_year is null or p_quarter is null or p_quarter not between 1 and 4 then return refuse('payroll.file.make', 'That person is not on payroll, or the quarter is missing. Open them from the wage report.'); end if;
  if why is null then
    -- Back on from this quarter. The quarters before it stay the way they were reported.
    update wage_report_left_out set ended_by = current_person_id(), ended_at = now(), back_year = p_year, back_quarter = p_quarter where person = p_person and (back_year is null or (back_year, back_quarter) > (p_year, p_quarter));
    if not found then return refuse('payroll.file.make', format('%s is on the report already. Nothing was changed.', who)); end if;
  else
    if length(why) < 10 then return refuse('payroll.file.make', 'Say which rule leaves them off, in a sentence. An auditor will read it.'); end if;
    if _long_number(why) then return refuse('payroll.file.make', 'That reason holds a long number, and it would show on this screen. Say why without the number.'); end if;
    update wage_report_left_out set ended_by = current_person_id(), ended_at = now(), back_year = p_year, back_quarter = p_quarter where person = p_person and (back_year is null or (back_year, back_quarter) > (p_year, p_quarter));
    insert into wage_report_left_out (person, from_year, from_quarter, reason, set_by) values (p_person, p_year, p_quarter, why, current_person_id());
  end if;
  perform write_audit('payroll.file.make', 'Allowed', format('%s %s the state wage report%s', who, case when why is null then 'is back on' else 'is left off' end, case when why is null then ' from ' || p_year || ' Q' || p_quarter else ' from ' || p_year || ' Q' || p_quarter || ': ' || why end));
  return jsonb_build_object('allowed', true);
end $$;

-- One row for each person paid in the quarter. Wages are what was paid by pay date, before anything is taken out. A voided check
-- counts for nothing. A reissued one counts on the date it was paid again.
create function _wage_rows(p_year int, p_quarter int) returns table (person uuid, employee_id text, name text, wages numeric, before numeric, taxable numeric, not_wages numeric, m1 boolean, m2 boolean, m3 boolean, off_why text)
language sql stable security definer set search_path = public set jit = off as $$
  with b as (select make_date(p_year, p_quarter * 3 - 2, 1) as d1, (make_date(p_year, p_quarter * 3 - 2, 1) + interval '3 months')::date as d2, coalesce((select amount from state_wage_bases where from_year <= p_year order by from_year desc limit 1), 0) as cap),
  ln as (select l.person, r.pay_date, l.amount, e.federal_taxable is distinct from false as wage from b, pay_run_lines l join pay_runs r on r.id = l.run left join earning_codes e on e.code = l.code
          where l.kind = 'earning' and r.status = 'Released' and r.pay_date >= make_date(p_year, 1, 1) and r.pay_date < b.d2
            and not exists (select 1 from paychecks c where c.run = l.run and c.person = l.person and c.status = 'Voided')),
  s as (select ln.person, coalesce(sum(amount) filter (where wage and pay_date >= b.d1), 0) as w, coalesce(sum(amount) filter (where wage and pay_date < b.d1), 0) as pre, coalesce(sum(amount) filter (where not wage and pay_date >= b.d1), 0) as nw, bool_or(pay_date >= b.d1) as now_ from ln, b group by 1),
  o as (select w.person, max(y.amount) as amt from payroll_ytd_opening y join payroll_people w on w.employee_id = y.employee_id where y.tax_year = p_year and y.code in ('MED_WAGES', 'SS_WAGES', 'FIT_WAGES') group by 1),
  t as (select s.person, s.w, s.nw, s.pre + coalesce(o.amt, 0) as pre from s left join o on o.person = s.person where s.now_),
  h as (select x.person, bool_or(date_trunc('month', d12) = b.d1) as m1, bool_or(date_trunc('month', d12) = b.d1 + interval '1 month') as m2, bool_or(date_trunc('month', d12) = b.d1 + interval '2 months') as m3
          from b, lateral (select ph.person, make_date(extract(year from ph.week_end)::int, extract(month from ph.week_end)::int, 12) as d12, ph.week_start, ph.week_end from pay_hours ph where ph.week_end >= b.d1 and ph.week_start < b.d2 and ph.regular_hours + ph.overtime_hours > 0
                          union all select ph.person, make_date(extract(year from ph.week_start)::int, extract(month from ph.week_start)::int, 12), ph.week_start, ph.week_end from pay_hours ph where ph.week_end >= b.d1 and ph.week_start < b.d2 and ph.regular_hours + ph.overtime_hours > 0) x
         where x.d12 between x.week_start and x.week_end group by 1),
  mo as (select ln.person, bool_or(date_trunc('month', pay_date) = b.d1) as p1, bool_or(date_trunc('month', pay_date) = b.d1 + interval '1 month') as p2, bool_or(date_trunc('month', pay_date) = b.d1 + interval '2 months') as p3 from ln, b where pay_date >= b.d1 group by 1)
  select t.person, w.employee_id, _payroll_name(t.person), t.w, t.pre, greatest(least(t.w, b.cap - t.pre), 0), t.nw,
         on_.a and case when w.pay_type = 'Hourly' and any_h then coalesce(h.m1, false) else mo.p1 or w.pay_type is distinct from 'Hourly' end,
         on_.b and case when w.pay_type = 'Hourly' and any_h then coalesce(h.m2, false) else mo.p2 or w.pay_type is distinct from 'Hourly' end,
         on_.c and case when w.pay_type = 'Hourly' and any_h then coalesce(h.m3, false) else mo.p3 or w.pay_type is distinct from 'Hourly' end,
         (select x.reason from wage_report_left_out x where x.person = t.person and (x.from_year, x.from_quarter) <= (p_year, p_quarter) and (x.back_year is null or (x.back_year, x.back_quarter) > (p_year, p_quarter)) order by x.id desc limit 1)
    from t cross join b left join payroll_people w on w.person = t.person left join h on h.person = t.person left join mo on mo.person = t.person
      cross join lateral (select exists (select 1 from pay_hours z where z.person = t.person and z.week_end >= b.d1 and z.week_start < b.d2) as any_h) q
      cross join lateral (select coalesce(w.starts <= b.d1 + 11, true) and coalesce(w.ends >= b.d1 + 11, true) as a, coalesce(w.starts <= (b.d1 + interval '1 month')::date + 11, true) and coalesce(w.ends >= (b.d1 + interval '1 month')::date + 11, true) as b,
                                 coalesce(w.starts <= (b.d1 + interval '2 months')::date + 11, true) and coalesce(w.ends >= (b.d1 + interval '2 months')::date + 11, true) as c) on_
$$;

create function wage_report(p_year int, p_quarter int, p_q text default null, p_show text default 'all', p_offset int default 0) returns jsonb language plpgsql stable security definer set search_path = public set jit = off set statement_timeout = '30s' as $$
declare d1 date; d2 date; mode text := _numbers_mode();
begin
  if not payroll_staff() then return jsonb_build_object('allowed', false, 'reason', 'Payroll staff and the chief over Payroll see this.'); end if;
  if p_year is null or p_quarter is null or p_quarter not between 1 and 4 or p_year not between 2000 and 2200 then return jsonb_build_object('allowed', false, 'reason', 'Choose a year and a quarter from 1 to 4.'); end if;
  d1 := make_date(p_year, p_quarter * 3 - 2, 1); d2 := (d1 + interval '3 months')::date;
  return (with r as materialized (select x.*, case when x.off_why is not null then null when x.wages < 0 then 'Pay in the quarter comes to less than zero. The state takes no negative wages, so correct the quarter it belongs to.'
                 when mode <> 'off' and not exists (select 1 from locked_numbers n where n.person = x.person and n.kind = 'tax' and n.status = 'Verified') then 'No verified Social Security number.' end as gap from _wage_rows(p_year, p_quarter) x),
     g as (select * from r where off_why is null and wages > 0),
     f as (select * from r where (nullif(trim(p_q), '') is null or name ilike '%' || trim(p_q) || '%' or employee_id = trim(p_q)) and case p_show when 'gaps' then gap is not null when 'off' then off_why is not null else true end),
     l as (select * from number_files where kind = 'State wages' and source = p_year || ' Q' || p_quarter order by made_at desc limit 1)
    select jsonb_build_object('allowed', true, 'year', p_year, 'quarter', p_quarter, 'from', d1, 'to', d2 - 1, 'due', (d2 + interval '1 month')::date - 1, 'mode', mode, 'open', d2 > current_date,
      'sums', (select jsonb_build_object('people', count(*), 'wages', coalesce(sum(wages), 0), 'taxable', coalesce(sum(taxable), 0), 'm1', count(*) filter (where m1), 'm2', count(*) filter (where m2), 'm3', count(*) filter (where m3)) from g),
      'tax', (select round((select coalesce(sum(taxable), 0) from g) * w.rate, 2) from wage_filing w where w.pays = 'Pays the tax'),
      'gaps', (select count(*) from r where gap is not null), 'off', (select count(*) from r where off_why is not null), 'off_wages', (select coalesce(sum(wages), 0) from r where off_why is not null), 'not_wages', (select coalesce(sum(not_wages), 0) from r),
      'waiting', (select count(*) from pay_runs where status <> 'Released' and pay_date >= d1 and pay_date < d2),
      'before', exists (select 1 from payroll_ytd_opening where tax_year = p_year) and coalesce((select min(pay_date) from pay_runs where status = 'Released' and extract(year from pay_date) = p_year) >= d1, false),
      'changed', (select case when l.total <> (select coalesce(sum(wages), 0) from g) or l.lines <> (select count(*) from g) then jsonb_build_object('id', l.id, 'at', l.made_at, 'was', l.total, 'people', l.lines) end from l),
      'filing', (select to_jsonb(w) - 'org_id' - 'saved_by' from wage_filing w), 'chief', chief_over(current_person_id(), 'payroll'), 'base', (select amount from state_wage_bases where from_year <= p_year order by from_year desc limit 1),
      'total', (select count(*) from f), 'rows', (select coalesce(jsonb_agg(to_jsonb(q)), '[]') from (select * from f order by gap is null, name, person limit 50 offset greatest(coalesce(p_offset, 0), 0)) q)));
end $$;

create function make_wage_file(p_year int, p_quarter int, p_again text default null) returns jsonb language plpgsql security definer set search_path = public set statement_timeout = '90s' set jit = off set work_mem = '64MB' as $$
declare a jsonb; f district_filing; w wage_filing; why text; nl text := chr(13) || chr(10); left_ jsonb; src text := p_year || ' Q' || p_quarter; mon text := lpad((p_quarter * 3)::text, 2, '0'); per text; s record; body text; txt text; new_ boolean;
begin
  a := _file_stop('payroll.file.make', 'payroll');
  if a is not null then return a; end if;
  if _long_number(p_again) then return refuse('payroll.file.make', 'That reason holds a long number, and it would show on this screen. Say why without the number.'); end if;
  if p_year is null or p_quarter is null or p_quarter not between 1 and 4 or p_year not between 2026 and 2200 then return refuse('payroll.file.make', 'Choose a quarter of 2026 or later. The old system paid the ones before it.'); end if;
  if (make_date(p_year, p_quarter * 3 - 2, 1) + interval '3 months')::date > current_date then return refuse('payroll.file.make', 'That quarter is not over. The state takes one whole report after it ends, so make the file then.'); end if;
  if exists (select 1 from pay_runs where status <> 'Released' and extract(year from pay_date) = p_year and extract(quarter from pay_date) = p_quarter) then return refuse('payroll.file.make', 'A pay run in that quarter is not released. Release it or delete the draft, so the report is the whole quarter.'); end if;
  select * into f from district_filing; select * into w from wage_filing;
  if w.account is null then return refuse('payroll.file.make', 'The district''s state employer account is not set. The chief over Payroll adds it on this screen.'); end if;
  why := _made_before('State wages', src);
  if why is not null and coalesce(trim(p_again), '') = '' then return refuse('payroll.file.make', why) || '{"again": true}'; end if;
  new_ := w.layout = 'TxUS'; per := mon || p_year;
  drop table if exists pg_temp.wg_;
  create temp table wg_ on commit drop as
    with r as (select * from _wage_rows(p_year, p_quarter) x where x.off_why is null and x.wages <> 0),
         t as (select * from _open_numbers('tax', 'person', (select array_agg(person) from r))), c as (select * from _open_numbers('facts', 'person', (select array_agg(person) from r)))
    select r.*, t.d ->> 'number' as ssn, c.d as c, case when r.wages < 0 then 'Pay in the quarter comes to less than zero. The state takes no negative wages.' when t.status is distinct from 'Verified' then 'No verified Social Security number.' when c.d is null then 'No legal name.' end as why
      from r left join t on t.owner = r.person left join c on c.owner = r.person;
  select coalesce(jsonb_agg(jsonb_build_object('name', name, 'amount', wages, 'why', wg_.why) order by name), '[]') into left_ from wg_ where wg_.why is not null;
  if jsonb_array_length(left_) > 0 then return refuse('payroll.file.make', 'The state takes one report with everyone in it, so nothing was made. Fill in what these people are missing, or leave them off with the reason.') || jsonb_build_object('left_out', left_); end if;
  select count(*) as n, sum(wages) as wages, sum(taxable) as taxable, count(*) filter (where m1) as m1, count(*) filter (where m2) as m2, count(*) filter (where m3) as m3 into s from wg_;
  if s.n = 0 then return refuse('payroll.file.make', 'No one was paid here in that quarter. The state still wants a report that says so; file that one on its site.'); end if;
  if new_ then
    select string_agg('S' || ssn || _fw(c ->> 'last', 20) || _fw(c ->> 'first', 12) || _fw(left(c ->> 'middle', 1), 1) || '48' || repeat(' ', 18) || _fz(wages, 14) || ' ' || repeat(' ', 69) || repeat(' ', 3) || repeat(' ', 12) || rpad(w.account, 15) || repeat(' ', 35)
             || m1::int || m2::int || m3::int || per || repeat('0', 15) || '  ' || '00' || ' ' || repeat(' ', 5 + 6 + 1 + 1 + 8 + 8 + 5), nl order by c ->> 'last', c ->> 'first', person) into body from wg_;
    txt := rpad(rpad('A    ' || f.ein, 23) || translate(_fw(f.legal_name, 50) || _fw(f.street, 40), '#', ' ') || _fw(f.city, 25) || f.state || repeat(' ', 13) || left(f.zip, 5) || case when length(f.zip) = 9 then '-' || right(f.zip, 4) else repeat(' ', 5) end
             || _fw(f.contact_name, 30) || rpad(f.contact_phone, 10) || repeat(' ', 4) || rpad(left(f.contact_email, 40), 40), 275)
      || nl || rpad(rpad('E' || p_year || f.ein, 23) || translate(_fw(f.legal_name, 50) || _fw(f.street, 40), '#', ' ') || _fw(f.city, 25) || f.state || repeat(' ', 8) || left(f.zip, 5) || case when length(f.zip) = 9 then '-' || right(f.zip, 4) else repeat(' ', 5) end || repeat(' ', 8) || 'UTAX48' || rpad(w.account, 15) || mon || '1', 275)
      || nl || body || nl || rpad(rpad('T' || lpad(s.n::text, 7, '0'), 26) || _fz(s.wages, 14) || _fz(s.wages - s.taxable, 14) || _fz(s.taxable, 14) || repeat(' ', 13) || per || repeat(' ', 139) || lpad(s.m1::text, 7, '0') || lpad(s.m2::text, 7, '0') || lpad(s.m3::text, 7, '0'), 275)
      || nl || rpad(rpad('F' || lpad(s.n::text, 10, '0'), 40) || _fz(s.wages, 15), 275) || nl;
  else
    select string_agg('S' || ssn || _fw(c ->> 'last', 20) || _fw(c ->> 'first', 12) || _fw(left(c ->> 'middle', 1), 1) || '48' || repeat(' ', 18) || _fz(wages, 14) || repeat(' ', 14) || _fz(taxable, 14) || repeat(' ', 37) || 'UTAX' || w.account || w.naics || repeat(' ', 10) || '00000' || repeat(' ', 35)
             || m1::int || m2::int || m3::int || per || repeat(' ', 55), nl order by c ->> 'last', c ->> 'first', person) into body from wg_;
    txt := rpad('A' || p_year || f.ein || 'UTAX' || repeat(' ', 5) || _fw(f.legal_name, 50) || _fw(f.street, 40) || _fw(f.city, 25) || f.state || repeat(' ', 13) || left(f.zip, 5) || case when length(f.zip) = 9 then '-' || right(f.zip, 4) else repeat(' ', 5) end
             || _fw(f.contact_name, 30) || rpad(f.contact_phone, 10) || repeat(' ', 10) || 'Y' || repeat(' ', 28) || to_char(current_date, 'MMDDYYYY'), 275)
      || nl || rpad(rpad('B' || p_year || f.ein, 34) || 'UTAX', 275)
      || nl || rpad('E' || p_year || f.ein || repeat(' ', 9) || _fw(f.legal_name, 50) || _fw(f.street, 40) || _fw(f.city, 25) || f.state || repeat(' ', 8) || case when length(f.zip) = 9 then '-' || right(f.zip, 4) else repeat(' ', 5) end || left(f.zip, 5) || repeat(' ', 8) || 'UTAX48' || w.account || w.naics || mon || '1', 275)
      || nl || body || nl || rpad(rpad('T' || lpad(s.n::text, 7, '0') || 'UTAX', 26) || _fz(s.wages, 14) || repeat(' ', 14) || _fz(s.taxable, 14) || repeat(' ', 13) || '.' || lpad(round(w.rate * 100000)::int::text, 5, '0') || _fz(round(s.taxable * w.rate, 2), 13) || repeat(' ', 126)
             || lpad(s.m1::text, 7, '0') || lpad(s.m2::text, 7, '0') || lpad(s.m3::text, 7, '0') || w.county || lpad(w.outside_county::text, 7, '0'), 275)
      || nl || rpad(rpad('F' || lpad(s.n::text, 10, '0') || '0000000001' || 'UTAX', 40) || _fz(s.wages, 15) || repeat(' ', 15) || _fz(s.taxable, 15), 275) || nl;
  end if;
  return _log_file('State wages', src, 'state_wages_' || p_year || '_q' || p_quarter || '.txt', txt, s.n::int, s.wages, '[]', p_again)
    || jsonb_build_object('note', 'Load it into the state''s own ' || case when new_ then 'system' else 'QuickFile program' end || ', clear what it flags, and submit it there yourself. If the state has this quarter already, change that report on its site instead.');
end $$;

-- The phone's Bank and tax files screen says where the quarter stands. The file itself is made on the website.
select pg_temp.swap('business_app_more(text, text, date)', 'declare h jsonb;', 'declare wr jsonb; h jsonb;');
select pg_temp.swap('business_app_more(text, text, date)', '  return jsonb_build_object(''intro'', case h ->> ''mode'' when ''made-up''', '  wr := wage_report(extract(year from p_today - interval ''3 months'')::int, extract(quarter from p_today - interval ''3 months'')::int, null, ''gaps'', 0);
  return jsonb_build_object(''intro'', case h ->> ''mode'' when ''made-up''');
select pg_temp.swap('business_app_more(text, text, date)', '''detail'', ''Due '' || business_app_day((f ->> ''due'')::date))),', '''detail'', ''Due '' || business_app_day((f ->> ''due'')::date)),
      jsonb_build_object(''label'', format(''State wage report, %s Q%s'', wr ->> ''year'', wr ->> ''quarter''), ''value'', business_app_money(coalesce((wr -> ''sums'' ->> ''wages'')::numeric, 0)),
        ''detail'', format(''%s people, due %s%s'', wr -> ''sums'' ->> ''people'', business_app_day((wr ->> ''due'')::date), case when (wr ->> ''gaps'')::int > 0 then format(''. %s missing something'', wr ->> ''gaps'') else '''' end), ''tone'', case when (wr ->> ''gaps'')::int > 0 then ''warn'' else ''ok'' end)),');

select _hand_functions_to_app();
