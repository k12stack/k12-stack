-- 0357: grants. Spending counted right, two award years in one fund, and one record instead of two
-- (docs/work-orders/2026-12-23-grants-and-plans.md; the gap review's rows on grants).
--
-- What was wrong, each reproduced on a copy of the demo before this file:
--   - reversing a posted $1,000 entry took $2,000 off what may be drawn. A reversed entry's status becomes 'Reversed' and
--     its mirror is 'Posted'; 0137 added up 'Posted' alone, so the mirror stayed and the entry it cancels went. 0110 fixed
--     this for the statements with journal_in_books(), and the grant worksheet was missed;
--   - closing a fiscal year took the whole year's spending off the award. The closing entry credits every 6xxx account
--     (0113), and the worksheet counted it as if the money had come back. An award that runs past June lost its first year;
--   - a second award in the same fund failed with "duplicate key value violates unique constraint". Two years of one
--     program share a fund for the months the earlier one can still be spent, so the second year could not be recorded;
--   - the award in Business and Finance and the grant in Planning and Funding shared only an id that a person typed.
--
-- How spending finds its award. The state account code has a one-digit fiscal year between the organization and the program
-- intent (FASRG Exhibit A.1, read for 0090). K12 Stack printed the current year there and threw away the digit a district
-- typed, so nothing on an account said which award year it was for. From here an account MAY keep that digit, and an award
-- may say which digit is its own. A cost belongs to the award of its fund that covers the cost's date, and the digit
-- decides when two awards cover the same day. A reversal belongs where the entry it reverses belongs, on that entry's date.
-- Where one fund holds two different programs in the same year, local option code 1 (this stack's `sub`) can tell them
-- apart the same way. When nothing tells two awards apart, the cost is counted on NEITHER and both worksheets say so with
-- the amount: money is never offered for drawing twice, and never guessed.
--   UNVERIFIED: that the state intends the digit to hold a grant's award year for a grant account. The guide's page was
--   not read again for this file. Using it is the district's choice, and an account without it works as before.
--
-- One record. Each side keeps what is its own and hears the rest: Business and Finance owns the award (number, period,
-- amount, budget, draws) and says finance.grant.saved; Planning and Funding owns the compliance record (program, school
-- year, who answers for it, requirements) and says federal_programs.grant.saved. Whichever is entered first, the other
-- side is offered it filled in. Once linked, the award's facts come from Business and Finance and are not typed here.

create function pg_temp.swap(p_fn regprocedure, p_from text, p_to text, p_times int default 1) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> p_times then raise exception 'grants: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;

-- ================================================================== the account's own award year
do $$ begin
  perform pg_temp.swap('fasrg_check(jsonb)', $x$  if jsonb_array_length(bad) > 0 then
    return jsonb_build_object('ok', false, 'edition', ed, 'combination_checked', false, 'refusals', bad);$x$,
  $x$  if p_fasrg ->> 'year' is not null and p_fasrg ->> 'year' !~ '^[0-9]$' then
    bad := bad || jsonb_build_object('segment', 'fiscal_year', 'value', p_fasrg ->> 'year', 'rule', 'Exhibit A.1',
      'reason', 'The award year is one digit, the last digit of the year. Leave it out unless this account belongs to one award year.');
  end if;
  if jsonb_array_length(bad) > 0 then
    return jsonb_build_object('ok', false, 'edition', ed, 'combination_checked', false, 'refusals', bad);$x$);
  perform pg_temp.swap('fasrg_code(jsonb,integer)', $x$coalesce(right(coalesce(p_fiscal_year, fiscal_year())::text, 1), '')$x$,
    $x$coalesce(p_fasrg ->> 'year', right(coalesce(p_fiscal_year, fiscal_year())::text, 1), '')$x$);
end $$;

drop function save_account_code(text, text, text, text, text, text, text, text, bigint);
create function save_account_code(p_key text, p_name text, p_fund text, p_function text, p_object text, p_org text, p_pic text,
  p_sub text default null, p_caused_by bigint default null, p_year text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare fasrg jsonb; res jsonb; a jsonb; bad jsonb; saved jsonb; r records; y text := trim(p_year); was text;
begin
  a := authorize('finance.account.save', dept_for('accounts_payable'), null, array[]::uuid[]);
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into r from records where kind = 'account_code' and key = p_key;
  was := r.data -> 'fasrg' ->> 'year';
  y := case when y is null then was else nullif(y, '') end;      -- not said: it stays as it is. Empty: take it off.
  if was is distinct from y and was is not null and exists (select 1 from journal_lines where account = r.id) then
    return refuse('finance.account.save', format('%s already has entries for award year %s, and changing the year would move them to another award. Open a new account for the new award year.', p_key, was), p_key);
  end if;
  fasrg := jsonb_strip_nulls(jsonb_build_object('fund', p_fund, 'function', p_function, 'object', p_object,
                                                'sub', nullif(p_sub, ''), 'org', p_org, 'pic', p_pic, 'year', y));
  res := fasrg_check(fasrg);
  if not (res ->> 'ok')::boolean then
    bad := (res -> 'refusals') -> 0;
    return refuse('finance.account.save',
                  format('%s (%s). Fix the code and save it again.', bad ->> 'reason', bad ->> 'rule'),
                  format('%s: %s = %s', p_key, bad ->> 'segment', coalesce(bad ->> 'value', 'missing')));
  end if;
  saved := save_record('account_code', p_key, p_name, jsonb_build_object('fasrg', fasrg), 'finance', p_caused_by);
  if not (saved ->> 'allowed')::boolean then return saved; end if;
  return saved || jsonb_build_object('code', fasrg_code(fasrg), 'class', res ->> 'class', 'year', y,
                                     'combination_checked', false);
end $$;

do $$ begin
  perform pg_temp.swap('_import_row(text,jsonb)', $x$f ->> 'org', f ->> 'pic', f ->> 'sub'));
      return 'Saved account '$x$, $x$f ->> 'org', f ->> 'pic', f ->> 'sub', p_year => _cell(r,'award_year')));
      return 'Saved account '$x$);
end $$;
update import_kinds set columns = columns || jsonb_build_array(jsonb_build_object('name', 'award_year', 'required', false, 'type', '1 digit',
    'help', 'Only for a grant account that belongs to one award year: the last digit of that year. Leave it out for every other account.', 'example', ''))
 where kind = 'account_codes' and not columns @> '[{"name": "award_year"}]';

-- ================================================================== which award a cost belongs to
alter table grants add column year_code text check (year_code ~ '^[0-9]$'), add column local_code text check (local_code ~ '^[0-9]{1,2}$');
comment on column grants.year_code is 'The award year digit its accounts carry in the state account code (0357). Needed when two awards of one fund cover the same days.';
comment on column grants.local_code is 'Local option code 1 on its accounts, for a fund that holds two programs in the same year (0357).';
drop index grants_one_active_per_fund;
create index grants_fund on grants (org_id, fund, period_start);

create function _award_for(p_fund text, p_year text, p_sub text, p_on date) returns text
language sql stable security definer set search_path = public as $$
  with c as (select g.id, coalesce(g.year_code = p_year, false)::int + coalesce(ltrim(g.local_code, '0') = ltrim(p_sub, '0'), false)::int as hits
               from grants g
              where g.fund = p_fund and p_on between g.period_start and g.period_end
                and (g.year_code is null or p_year is null or g.year_code = p_year)
                and (g.local_code is null or coalesce(ltrim(p_sub, '0'), '') = '' or ltrim(g.local_code, '0') = ltrim(p_sub, '0')))
  select case when count(*) = 1 then min(id) end from c where hits = (select max(hits) from c)
$$;

-- The day a cost counts from. A reversal cancels its entry, so it counts on that entry's day, however late it is posted.
create function _cost_date(p_entry text) returns date
language sql stable security definer set search_path = public as $$
  with recursive up as (
    select e.reverses, e.entry_date, 1 as n from journal_entries e where e.id = p_entry
    union all select e.reverses, e.entry_date, up.n + 1 from up join journal_entries e on e.id = up.reverses where up.n < 50)
  select entry_date from up order by n desc limit 1
$$;

-- Every cost in a fund, with the award it belongs to: entries in the books, never the year-end closing entry
create function _grant_costs(p_fund text) returns table (entry text, account uuid, object text, cost_date date, amount numeric, award text)
language sql stable security definer set search_path = public as $$
  with l as (select je.id, jl.account, r.data -> 'fasrg' as f, case when je.reverses is null then je.entry_date else _cost_date(je.id) end as d, sum(jl.debit - jl.credit) as amt
               from journal_lines jl join journal_entries je on je.id = jl.entry join records r on r.id = jl.account
              where jl.fund = p_fund and left(r.data -> 'fasrg' ->> 'object', 1) = '6' and journal_in_books(je.status) and not journal_is_closing(je.source)
              group by je.id, jl.account, r.data),
       w as (select x.y, x.s, x.d, _award_for(p_fund, x.y, x.s, x.d) as award from (select distinct f ->> 'year' as y, f ->> 'sub' as s, d from l) x)
  select l.id, l.account, l.f ->> 'object', l.d, l.amt, w.award
    from l join w on w.y is not distinct from l.f ->> 'year' and w.s is not distinct from l.f ->> 'sub' and w.d = l.d
$$;

create or replace function _grant_budget_to_actual_rows(p_grant text)
returns table (object text, budget numeric, actual numeric, remaining numeric)
language sql stable security definer set search_path = public as $$
  with act as (select c.object, sum(c.amount) as actual from grants g, _grant_costs(g.fund) c where g.id = p_grant and c.award = p_grant group by 1)
  select coalesce(b.object, act.object), coalesce(b.amount, 0), coalesce(act.actual, 0), coalesce(b.amount, 0) - coalesce(act.actual, 0)
    from (select object, amount from grant_budget_lines where grant_id = p_grant) b full join act on act.object = b.object
   where (select coalesce(current_level(), 0) between 1 and 5)
   order by 1
$$;

create or replace function grant_reimbursement(p_grant text, p_through date default current_date)
returns jsonb language plpgsql stable security definer set search_path = public as $$
declare g grants; spent numeric; asked numeric; got numeric; loose numeric; loose_n int; upto date;
begin
  select * into g from grants where id = p_grant;
  if not found or not finance_staff() then return jsonb_build_object('allowed', false, 'reason', 'That grant is not one you can see. Ask finance.'); end if;
  upto := least(g.period_end, p_through);
  select coalesce(sum(c.amount) filter (where c.award = g.id), 0), coalesce(sum(c.amount) filter (where c.award is null), 0), count(distinct c.entry) filter (where c.award is null)
    into spent, loose, loose_n from _grant_costs(g.fund) c where c.cost_date between g.period_start and upto;
  select coalesce(sum(amount), 0), coalesce(sum(amount) filter (where received_on is not null), 0) into asked, got from grant_draws where grant_id = p_grant;
  return jsonb_build_object('allowed', true, 'grant', g.id, 'through', p_through, 'spent', spent, 'requested', asked, 'received', got,
    'request_now', greatest(least(spent, g.award_amount) - asked, 0), 'requested_over', greatest(asked - least(spent, g.award_amount), 0),
    'award', g.award_amount, 'period_start', g.period_start, 'period_end', g.period_end,
    'no_award', loose, 'no_award_entries', loose_n,
    'outside_period', p_through > g.period_end, 'note', 'The period of availability is shown, not enforced. The award''s own terms decide what may be charged.');
end $$;

-- The entries behind the worksheet's numbers. p_award false: the ones no award could be told for.
create function grant_costs(p_grant text, p_award boolean default true, p_through date default null) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare g grants;
begin
  select * into g from grants where id = p_grant;
  if not found or not finance_staff() then return jsonb_build_object('allowed', false, 'reason', 'That grant is not one you can see. Ask finance.'); end if;
  return jsonb_build_object('allowed', true, 'grant', g.id, 'rows', (select coalesce(jsonb_agg(jsonb_build_object('entry', c.entry, 'date', c.cost_date, 'account', r.key, 'account_name', r.name, 'object', c.object,
      'amount', c.amount, 'what', je.description, 'status', je.status, 'reverses', je.reverses) order by c.cost_date desc, c.entry desc), '[]')
    from _grant_costs(g.fund) c join records r on r.id = c.account join journal_entries je on je.id = c.entry
   where c.cost_date between g.period_start and least(g.period_end, coalesce(p_through, g.period_end)) and case when p_award then c.award = g.id else c.award is null end));
end $$;
grant execute on function grant_costs(text, boolean, date) to authenticated;

-- ================================================================== the award, and the grant record it answers to
-- What Planning and Funding announced about its own grant record. Only finance_on_program_grant and save_grant write here.
create table grant_program_records (
  record uuid primary key references fp_grants(id),
  name text not null, program text, school_year text, agency text, identifier text, period_start date, period_end date, amount numeric(16,2),
  director uuid references people(id), status text not null default 'Active', award text, heard_at timestamptz not null default now()
);
select _org_table('grant_program_records');
select _legal_hold_guard_on('grant_program_records');
alter table grant_program_records add foreign key (org_id, award) references grants (org_id, id);
create unique index grant_program_records_award on grant_program_records (org_id, award) where award is not null;

drop function save_grant(text, text, text, text, date, date, numeric, text, text, text, date, numeric, text, text, jsonb);
create function save_grant(p_id text, p_name text, p_fund text, p_funding_source text, p_period_start date, p_period_end date, p_award_amount numeric,
  p_agency text default null, p_listing_number text default null, p_award_number text default null, p_award_date date default null,
  p_indirect_rate numeric default null, p_rule_set text default null, p_allowability text default null, p_budget jsonb default '{}',
  p_year_code text default null, p_local_code text default null, p_record uuid default null, p_closed boolean default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; k text; v text; tot numeric := 0; gid text := upper(trim(p_id)); yc text := nullif(trim(p_year_code), ''); lc text := nullif(trim(p_local_code), ''); o grants; g grants; rec grant_program_records;
begin
  a := authorize('finance.grant.manage', dept_for('accounts_payable'));
  if not (a ->> 'allowed')::boolean then return a; end if;
  if coalesce(gid, '') !~ '^[A-Z0-9-]{2,24}$' or coalesce(trim(p_name), '') = '' or coalesce(p_fund, '') !~ '^[0-9]{3}$'
     or p_period_start is null or p_period_end is null or p_period_end < p_period_start or coalesce(p_award_amount, 0) <= 0 then
    return jsonb_build_object('allowed', false, 'reason', 'A grant needs a code, a name, its three-digit fund, the period in order and the award amount. Fill in each one from the award.');
  end if;
  if p_funding_source is null or p_funding_source not in ('Federal', 'Federal through the state', 'State', 'Local', 'Private') then
    return jsonb_build_object('allowed', false, 'reason', 'The funding source is not one of the choices. Choose federal, federal through the state, state, local or private.');
  end if;
  if yc !~ '^[0-9]$' then return jsonb_build_object('allowed', false, 'reason', 'The award year is one digit, the last digit of the year, as it is on the grant''s accounts. Look at the accounts, or leave it empty.'); end if;
  if lc !~ '^[0-9]{1,2}$' then return jsonb_build_object('allowed', false, 'reason', 'The local code is one or two digits, as it is on the grant''s accounts. Look at the accounts, or leave it empty.'); end if;
  for k, v in select * from jsonb_each_text(coalesce(p_budget, '{}')) loop
    if k !~ '^6[0-9]{3}$' or v::numeric < 0 then
      return jsonb_build_object('allowed', false, 'reason', format('Budget line %s is not a 6xxx object with an amount of zero or more. Correct it.', k));
    end if;
    tot := tot + v::numeric;
  end loop;
  if tot > p_award_amount then
    return jsonb_build_object('allowed', false, 'reason', format('The budget lines add to $%s, more than the $%s award. Correct the budget.', to_char(tot, 'FM999,999,990.00'), to_char(p_award_amount, 'FM999,999,990.00')));
  end if;
  perform pg_advisory_xact_lock(hashtext('grant fund ' || current_org()::text || p_fund));
  select * into o from grants x where x.fund = p_fund and x.id <> gid and daterange(x.period_start, x.period_end, '[]') && daterange(p_period_start, p_period_end, '[]')
     and not coalesce(x.year_code <> yc, false) and not coalesce(ltrim(x.local_code, '0') <> ltrim(lc, '0'), false) order by x.period_start desc limit 1;
  if o.id is not null then
    return jsonb_build_object('allowed', false, 'other', o.id, 'reason', format('%s (%s) is in fund %s for some of the same days, %s to %s, and nothing tells their spending apart. %s', o.id, o.name, p_fund,
      to_char(greatest(o.period_start, p_period_start), 'FMMonth FMDD, YYYY'), to_char(least(o.period_end, p_period_end), 'FMMonth FMDD, YYYY'),
      case when o.year_code is null then format('Open %s first and give it its award year, then give this one a different year. The accounts of each award carry the same digit.', o.id)
           else format('%s has award year %s. Give this one a different year. If both are for the same year, give each a different local code.', o.id, o.year_code) end));
  end if;
  if p_record is not null then
    select * into rec from grant_program_records where record = p_record for update;
    if rec.record is null then return jsonb_build_object('allowed', false, 'reason', 'Planning and Funding has no such grant record. Choose one from the list, or leave it unlinked.'); end if;
    if rec.award is not null and rec.award <> gid then return jsonb_build_object('allowed', false, 'reason', format('That grant record already belongs to award %s. Choose another record, or unlink that award first.', rec.award)); end if;
    if exists (select 1 from grant_program_records where award = gid and record <> p_record) then return jsonb_build_object('allowed', false, 'reason', format('%s already belongs to another grant record in Planning and Funding. Choose another record, or ask Planning and Funding to unlink it.', gid)); end if;
  end if;
  insert into grants (id, name, fund, funding_source, agency, listing_number, award_number, award_date, period_start, period_end, award_amount, indirect_rate, rule_set, allowability, saved_by, year_code, local_code, status)
    values (gid, trim(p_name), p_fund, p_funding_source, nullif(trim(p_agency), ''), nullif(trim(p_listing_number), ''), nullif(trim(p_award_number), ''), p_award_date,
            p_period_start, p_period_end, p_award_amount, p_indirect_rate, nullif(trim(p_rule_set), ''), nullif(trim(p_allowability), ''), current_person_id(), yc, lc, case when p_closed then 'Closed' else 'Active' end)
  on conflict (org_id, id) do update set name = excluded.name, fund = excluded.fund, funding_source = excluded.funding_source, agency = excluded.agency,
    listing_number = excluded.listing_number, award_number = excluded.award_number, award_date = excluded.award_date, period_start = excluded.period_start,
    period_end = excluded.period_end, award_amount = excluded.award_amount, indirect_rate = excluded.indirect_rate, rule_set = excluded.rule_set,
    allowability = excluded.allowability, saved_by = excluded.saved_by, saved_at = now(), year_code = excluded.year_code, local_code = excluded.local_code,
    status = case when p_closed is null then grants.status else excluded.status end
  returning * into g;
  delete from grant_budget_lines where grant_id = gid;
  insert into grant_budget_lines (grant_id, object, amount) select gid, k2, v2::numeric from jsonb_each_text(coalesce(p_budget, '{}')) as t(k2, v2);
  if p_record is not null then update grant_program_records set award = gid where record = p_record; end if;
  perform write_audit('finance.grant.manage', 'Allowed', format('Grant %s saved: fund %s%s, %s to %s, %s', gid, p_fund, coalesce(', award year ' || yc, ''), p_period_start, p_period_end, p_award_amount));
  perform _publish('finance.grant.saved', jsonb_build_object('award', g.id, 'name', g.name, 'funding_source', g.funding_source, 'agency', g.agency, 'listing_number', g.listing_number, 'award_number', g.award_number,
    'period_start', g.period_start, 'period_end', g.period_end, 'amount', g.award_amount, 'status', g.status, 'record', (select record from grant_program_records where award = g.id)), null);
  return a || jsonb_build_object('id', gid);
end $$;

-- For a purchase or a time record: the award an account's money comes from on a day
create or replace function purchase_thresholds_for(p_account uuid)
returns jsonb language plpgsql stable security definer set search_path = public as $$
declare g grants; f jsonb; also int;
begin
  select data -> 'fasrg' into f from records where id = p_account;
  select * into g from grants where id = _award_for(f ->> 'fund', f ->> 'year', f ->> 'sub', _access_today()) and status = 'Active';
  if g.id is null then
    -- two awards share the fund and the account does not say which, or the period is over: the fund is still a grant's fund
    select * into g from grants x where x.fund = f ->> 'fund' and x.status = 'Active' order by (x.funding_source like 'Federal%') desc, x.period_end desc limit 1;
    select count(*) into also from grants x where x.fund = f ->> 'fund' and x.status = 'Active';
  end if;
  if g.id is null or g.funding_source not in ('Federal', 'Federal through the state') then
    return jsonb_build_object('grant', null, 'federal', false);
  end if;
  return jsonb_build_object('grant', case when coalesce(also, 1) = 1 then g.id end, 'grant_name', case when coalesce(also, 1) = 1 then g.name else 'More than one award in this fund' end, 'federal', true,
    'rule_set', case when coalesce(also, 1) = 1 then g.rule_set end,
    'micro_purchase', federal_threshold('micro_purchase'), 'simplified_acquisition', federal_threshold('simplified_acquisition'),
    'note', 'The thresholds in force today. If the award''s own rule set fixes a different figure, the award governs; the system does not apply a newer figure to an older award on its own.');
end $$;

drop function _grant_of_account(text);
create function _grant_of_account(p_key text, p_on date default null) returns text
language sql stable security definer set search_path = public as $$
  select coalesce((select g.name from grants g where g.id = _award_for(r.data -> 'fasrg' ->> 'fund', r.data -> 'fasrg' ->> 'year', r.data -> 'fasrg' ->> 'sub', coalesce(p_on, _access_today())) and g.funding_source like 'Federal%'),
                  -- more than one award could be meant: name each one, so nobody signs for the wrong one
                  (select string_agg(g.name, ' or ' order by g.period_end desc) from grants g where g.fund = r.data -> 'fasrg' ->> 'fund' and g.funding_source like 'Federal%'
                      and coalesce(p_on, _access_today()) between g.period_start and g.period_end and (g.year_code is null or r.data -> 'fasrg' ->> 'year' is null or g.year_code = r.data -> 'fasrg' ->> 'year')),
                  (select g.name from grants g where g.fund = r.data -> 'fasrg' ->> 'fund' and g.funding_source like 'Federal%' order by g.period_end desc limit 1),
                  (select r.name from budget_lines b where b.account = r.id and b.is_grant limit 1))
    from records r where r.kind = 'account_code' and r.key = p_key
$$;
do $$ begin perform pg_temp.swap('_grant_time_lines(uuid,date,date)', '_grant_of_account(a.account)', '_grant_of_account(a.account, p_to)', 2); end $$;

-- Business and Finance hears of a grant record
create function finance_on_program_grant(p_event bigint) returns void
language plpgsql security definer set search_path = public as $$
declare e jsonb; aw text;
begin
  select payload into e from events where id = p_event;
  select id into aw from grants where id = e ->> 'award' and not exists (select 1 from grant_program_records where award = e ->> 'award' and record <> (e ->> 'record')::uuid);
  insert into grant_program_records (record, name, program, school_year, agency, identifier, period_start, period_end, amount, director, status, award)
    values ((e ->> 'record')::uuid, e ->> 'name', e ->> 'program', e ->> 'school_year', e ->> 'agency', e ->> 'identifier', (e ->> 'period_start')::date, (e ->> 'period_end')::date, (e ->> 'amount')::numeric,
            (e ->> 'director')::uuid, coalesce(e ->> 'status', 'Active'), aw)
  on conflict (record) do update set name = excluded.name, program = excluded.program, school_year = excluded.school_year, agency = excluded.agency, identifier = excluded.identifier, period_start = excluded.period_start,
    period_end = excluded.period_end, amount = excluded.amount, director = excluded.director, status = excluded.status, award = excluded.award, heard_at = now();
end $$;

create function finance_grant_records() returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object('allowed', true, 'opens', _app_menu_may('planning_funding', 'Grants'),
    'can_manage', check_authority(current_person_id(), 'finance.grant.manage', dept_for('accounts_payable')) is null,
    'records', (select coalesce(jsonb_agg(jsonb_build_object('record', r.record, 'name', r.name, 'program', r.program, 'school_year', r.school_year, 'agency', r.agency, 'identifier', r.identifier, 'period_start', r.period_start,
      'period_end', r.period_end, 'amount', r.amount, 'director_name', (select full_name from people where id = r.director), 'status', r.status, 'award', r.award) order by r.school_year desc, r.name), '[]') from grant_program_records r))
   where (select coalesce(current_level(), 0)) between 1 and 5 and (select app_staff('business_office', 'planning_funding') or reads_all())
$$;
grant execute on function finance_grant_records() to authenticated;

-- ================================================================== Planning and Funding: what Finance announced
create table fp_awards (
  id text not null, name text not null, funding_source text, agency text, listing_number text, award_number text, period_start date, period_end date,
  amount numeric(16,2), status text not null default 'Active', heard_at timestamptz not null default now()
);
select _org_table('fp_awards');
select _legal_hold_guard_on('fp_awards');
alter table fp_awards add primary key (org_id, id);
comment on table fp_awards is 'What Business and Finance last said about each award (finance.grant.saved). Nobody types here (0357).';

-- A linked record takes the award's number, agency, period and amount. A change of amount is an amendment, so what it was stays.
create function _fp_take_award(p_grant uuid) returns void
language plpgsql security definer set search_path = public as $$
declare g fp_grants; w fp_awards; cur numeric;
begin
  select * into g from fp_grants where id = p_grant and status = 'Active';
  select * into w from fp_awards where id = g.grant_ref;
  if g.id is null or w.id is null then return; end if;
  cur := g.award + coalesce((select sum(change) from fp_amendments where grant_id = g.id), 0);
  update fp_grants set agency = coalesce(w.agency, agency), identifier = coalesce(w.award_number, identifier), period_start = coalesce(w.period_start, period_start), period_end = coalesce(w.period_end, period_end),
         award = coalesce(award, w.amount) where id = g.id;
  if cur <> w.amount then
    insert into fp_amendments (grant_id, on_date, change, note, entered_by) values (g.id, _pf_today(), w.amount - cur, 'Business and Finance has this award at ' || money_text(w.amount), current_person_id());
  end if;
end $$;

create function _fp_say(p_grant uuid) returns void
language sql security definer set search_path = public as $$
  select _publish('federal_programs.grant.saved', jsonb_build_object('record', g.id, 'name', g.name, 'program', g.program, 'school_year', g.school_year, 'agency', g.agency, 'identifier', g.identifier,
    'period_start', g.period_start, 'period_end', g.period_end, 'amount', g.award + coalesce((select sum(change) from fp_amendments m where m.grant_id = g.id), 0), 'director', g.director, 'status', g.status, 'award', g.grant_ref), null)
    from fp_grants g where g.id = p_grant
$$;

create function federal_on_award_saved(p_event bigint) returns void
language plpgsql security definer set search_path = public as $$
declare e jsonb; g uuid;
begin
  select payload into e from events where id = p_event;
  insert into fp_awards (id, name, funding_source, agency, listing_number, award_number, period_start, period_end, amount, status)
    values (e ->> 'award', e ->> 'name', e ->> 'funding_source', e ->> 'agency', e ->> 'listing_number', e ->> 'award_number', (e ->> 'period_start')::date, (e ->> 'period_end')::date, (e ->> 'amount')::numeric, coalesce(e ->> 'status', 'Active'))
  on conflict (org_id, id) do update set name = excluded.name, funding_source = excluded.funding_source, agency = excluded.agency, listing_number = excluded.listing_number, award_number = excluded.award_number,
    period_start = excluded.period_start, period_end = excluded.period_end, amount = excluded.amount, status = excluded.status, heard_at = now();
  if e ->> 'record' is not null then
    update fp_grants set grant_ref = e ->> 'award' where id = (e ->> 'record')::uuid and grant_ref is null and not exists (select 1 from fp_grants x where x.grant_ref = e ->> 'award');
  end if;
  select id into g from fp_grants where grant_ref = e ->> 'award';
  if g is not null then perform _fp_take_award(g); end if;
end $$;

-- A grant id typed by hand before this file that is no award of Business and Finance was only a note. It is kept as one.
update fp_grants g set restrictions = concat_ws(' ', g.restrictions, format('Grant id typed here before the two records were linked: %s.', g.grant_ref)), grant_ref = null
 where g.grant_ref is not null and not exists (select 1 from grants a where a.org_id = g.org_id and a.id = upper(trim(g.grant_ref)));
update fp_grants set grant_ref = upper(trim(grant_ref)) where grant_ref is not null;
update fp_grants g set restrictions = concat_ws(' ', g.restrictions, format('Award %s was typed on more than one grant record; the newest one keeps it.', g.grant_ref)), grant_ref = null
 where g.grant_ref is not null and exists (select 1 from fp_grants x where x.org_id = g.org_id and x.grant_ref = g.grant_ref and (x.created_at, x.id) > (g.created_at, g.id));
create unique index fp_grants_award on fp_grants (org_id, grant_ref) where grant_ref is not null;
insert into fp_awards (org_id, id, name, funding_source, agency, listing_number, award_number, period_start, period_end, amount, status)
  select org_id, id, name, funding_source, agency, listing_number, award_number, period_start, period_end, award_amount, status from grants;
insert into grant_program_records (org_id, record, name, program, school_year, agency, identifier, period_start, period_end, amount, director, status, award)
  select g.org_id, g.id, g.name, g.program, g.school_year, g.agency, g.identifier, g.period_start, g.period_end, g.award + coalesce((select sum(change) from fp_amendments m where m.grant_id = g.id), 0), g.director, g.status, g.grant_ref from fp_grants g;

create or replace function fp_save_grant(p_id uuid, p_fields jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('federal.grant.manage', 'federal_programs'); f jsonb := coalesce(p_fields, '{}'); id_ uuid; dir uuid; ref text; w fp_awards; nm text;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  -- a field that was not sent stays as it is, so linking an award never wipes who answers for the grant
  f := coalesce((select to_jsonb(g) from fp_grants g where g.id = p_id), '{}') || f;
  dir := nullif(f ->> 'director', '')::uuid;
  ref := nullif(upper(trim(f ->> 'grant_ref')), '');
  if ref is not null then
    select * into w from fp_awards where id = ref;
    if w.id is null then return refuse('federal.grant.manage', format('Business and Finance has no award %s. Choose one from the list, or leave it out: Business and Finance is offered this record when it sets the award up.', ref)); end if;
    if exists (select 1 from fp_grants where grant_ref = ref and id is distinct from p_id) then return refuse('federal.grant.manage', format('Award %s already has a grant record here: %s.', ref, (select name || ', ' || school_year from fp_grants where grant_ref = ref))); end if;
  end if;
  nm := coalesce(nullif(trim(f ->> 'name'), ''), w.name);
  if length(coalesce(nm, '')) < 3 then return refuse('federal.grant.manage', 'Give the grant a name.'); end if;
  if length(trim(coalesce(f ->> 'program', ''))) < 2 then return refuse('federal.grant.manage', 'Name the program, for example Title I, Part A.'); end if;
  if coalesce(f ->> 'school_year', '') !~ '^[0-9]{4}-[0-9]{2}$' then return refuse('federal.grant.manage', 'Write the school year like 2026-27.'); end if;
  if dir is not null and not exists (select 1 from people where id = dir and active) then return refuse('federal.grant.manage', 'Choose a current staff member as the responsible administrator.'); end if;
  if nullif(f ->> 'period_end', '')::date < nullif(f ->> 'period_start', '')::date then return refuse('federal.grant.manage', 'The grant period ends after it starts.'); end if;
  if exists (select 1 from fp_grants where lower(name) = lower(nm) and school_year = f ->> 'school_year' and id is distinct from p_id) then
    return refuse('federal.grant.manage', 'There is already a grant with that name for ' || (f ->> 'school_year') || '.'); end if;
  if p_id is null then
    insert into fp_grants (name, program, agency, identifier, grant_ref, school_year, period_start, period_end, award, restrictions, director, created_by)
      values (nm, trim(f ->> 'program'), nullif(trim(f ->> 'agency'), ''), nullif(trim(f ->> 'identifier'), ''), ref, f ->> 'school_year',
              nullif(f ->> 'period_start', '')::date, nullif(f ->> 'period_end', '')::date, case when ref is null then nullif(f ->> 'award', '')::numeric end, nullif(trim(f ->> 'restrictions'), ''), dir, current_person_id())
      returning id into id_;
  elsif ref is not null then   -- the award's own facts come from Business and Finance, whatever was sent
    update fp_grants set name = nm, program = trim(f ->> 'program'), grant_ref = ref, school_year = f ->> 'school_year', restrictions = nullif(trim(f ->> 'restrictions'), ''), director = dir
     where id = p_id and status = 'Active' returning id into id_;
  else
    update fp_grants set name = nm, program = trim(f ->> 'program'), agency = nullif(trim(f ->> 'agency'), ''), identifier = nullif(trim(f ->> 'identifier'), ''),
           grant_ref = null, school_year = f ->> 'school_year', period_start = nullif(f ->> 'period_start', '')::date, period_end = nullif(f ->> 'period_end', '')::date,
           award = nullif(f ->> 'award', '')::numeric, restrictions = nullif(trim(f ->> 'restrictions'), ''), director = dir
     where id = p_id and status = 'Active' returning id into id_;
  end if;
  if id_ is null then return refuse('federal.grant.manage', 'No such grant, or it is closed.'); end if;
  perform _fp_take_award(id_);
  perform _fp_say(id_);
  return a || jsonb_build_object('id', id_);
exception when invalid_text_representation or invalid_datetime_format or datetime_field_overflow or check_violation then
  return refuse('federal.grant.manage', 'The award is a number of zero or more, and the dates are dates.');
end $$;

-- What the grant's page says of its award, and the awards still without a record
create function _fp_award(p_ref text) returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object('id', w.id, 'name', w.name, 'funding_source', w.funding_source, 'agency', w.agency, 'listing_number', w.listing_number, 'award_number', w.award_number, 'period_start', w.period_start,
    'period_end', w.period_end, 'amount', w.amount, 'status', w.status, 'heard_at', w.heard_at, 'opens', _app_menu_may('business_office', 'Grants')) from fp_awards w where w.id = p_ref
$$;
create function _fp_free_awards(p_grant uuid) returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(_fp_award(w.id) order by w.period_start desc, w.name), '[]') from fp_awards w
   where _fp_can('federal.grant.manage') and (w.status = 'Active' and not exists (select 1 from fp_grants g where g.grant_ref = w.id) or w.id = (select grant_ref from fp_grants where id = p_grant))
$$;
do $$ begin
  perform pg_temp.swap('fp_grant(uuid)', $x$    'amendments', (select$x$, $x$    'award_record', case when _fp_can('federal.view') then _fp_award(g.grant_ref) end, 'awards', _fp_free_awards(g.id),
    'amendments', (select$x$);
  perform pg_temp.swap('fp_grant_list()', $x$    'grants', (select$x$, $x$    'awards', _fp_free_awards(null),
    'grants', (select$x$);
  perform pg_temp.swap('fp_grant_list()', $x$'school_year', g.school_year, 'status', g.status,$x$, $x$'school_year', g.school_year, 'grant_ref', g.grant_ref, 'status', g.status,$x$);
  perform pg_temp.swap('fp_add_amendment(uuid,date,numeric,text)', $x$  if p_on is null$x$,
    $x$  if (select grant_ref from fp_grants where id = p_grant) is not null then return refuse('federal.grant.manage', 'This award is kept in Business and Finance. When its amount changes there, the change is listed here by itself.'); end if;
  if p_on is null$x$);
  perform pg_temp.swap('fp_add_amendment(uuid,date,numeric,text)', $x$  return a || jsonb_build_object('id', p_grant);$x$, $x$  perform _fp_say(p_grant);
  return a || jsonb_build_object('id', p_grant);$x$);
  perform pg_temp.swap('fp_close_grant(uuid)', $x$  update fp_grants set status = 'Closed' where id = p_grant;$x$, $x$  update fp_grants set status = 'Closed' where id = p_grant;
  perform _fp_say(p_grant);$x$);
end $$;

insert into subscriptions (stack, pattern, purpose, handler) values
  ('federal_programs', 'finance.grant.saved', 'Offer the award to its grant record, and keep the number, period and amount in step', 'federal_on_award_saved'),
  ('finance', 'federal_programs.grant.saved', 'Offer the grant record when the award is set up, and show who answers for it', 'finance_on_program_grant');

-- ================================================================== the phone: the same, in both places
create or replace function _pp_fp_grant_fields(g jsonb, people jsonb) returns jsonb
language sql stable set search_path = public as $$
  select jsonb_build_array(
    _pp_f('p_fields.grant_ref', 'Award in Business and Finance', 'select', false, coalesce(g -> 'grant_ref', '""'), '[{"value": "", "label": "Not set up there yet"}]'::jsonb
      || coalesce((select jsonb_agg(jsonb_build_object('value', w ->> 'id', 'label', concat_ws(', ', w ->> 'id', w ->> 'name', _pp_m(w -> 'amount')))) from jsonb_array_elements(coalesce(g -> 'awards', '[]')) w), '[]'),
      'Its number, agency, period and amount come from there.'),
    _pp_f('p_fields.name', 'Name', 'text', true, g -> 'name'), _pp_f('p_fields.program', 'Program', 'text', true, coalesce(g -> 'program', '"Title I, Part A"')),
    _pp_f('p_fields.school_year', 'School year', 'text', true, g -> 'school_year', null, 'Written like 2026-27.'))
  || case when g ->> 'grant_ref' is null then jsonb_build_array(
    _pp_f('p_fields.agency', 'Awarding agency', 'text', false, g -> 'agency'), _pp_f('p_fields.identifier', 'Award or application number', 'text', false, g -> 'identifier'),
    _pp_f('p_fields.period_start', 'Period starts', 'date', false, g -> 'period_start'), _pp_f('p_fields.period_end', 'Period ends', 'date', false, g -> 'period_end'),
    _pp_f('p_fields.award', 'Award, as entered', 'number', false, g -> 'award')) else '[]' end
  || jsonb_build_array(
    _pp_f('p_fields.director', 'Responsible administrator', 'select', false, coalesce(g -> 'director', '""'), '[{"value": "", "label": "Not set"}]'::jsonb || _pp_people(people)),
    _pp_f('p_fields.restrictions', 'Restrictions', 'long', false, g -> 'restrictions'))
$$;

do $$ begin
  perform pg_temp.swap('_pp_fp_grants(jsonb)', $x$_pp_fp_grant_fields(jsonb_build_object('school_year', o ->> 'this_year'), o -> 'people')$x$,
    $x$_pp_fp_grant_fields(jsonb_build_object('school_year', o ->> 'this_year', 'awards', o -> 'awards'), o -> 'people')$x$);
  perform pg_temp.swap('_pp_fp_grants(jsonb)', $x$where f ->> 'key' in ('p_fields.name',$x$, $x$where f ->> 'key' in ('p_fields.grant_ref', 'p_fields.name',$x$);
  perform pg_temp.swap('_pp_fp_grants(jsonb)', $x$'This is the compliance record. Enter the award for reference; the award of record stays in Business and Finance.'$x$,
    $x$'If Business and Finance has the award, choose it and nothing about it is typed again. If not, enter what you know: Business and Finance is offered this record when it sets the award up.'$x$);
  perform pg_temp.swap('_pp_fp_grants(jsonb)', $x$    'sections', jsonb_build_array(_pp_s('Grants',$x$, $x$    'sections', coalesce((select jsonb_build_array(_pp_s('Awards with no grant record yet', jsonb_agg(
        _pp_r('award:' || (w ->> 'id'), w ->> 'name', concat_ws(' · ', w ->> 'id', w ->> 'award_number', _pp_d(w -> 'period_start') || ' to ' || _pp_d(w -> 'period_end')), _pp_m(w -> 'amount'))
        || jsonb_build_object('actions', jsonb_build_array(_pp_a('start:' || (w ->> 'id'), 'Start the grant record', 'fp_save_grant', jsonb_build_object('p_id', null, 'p_fields', jsonb_build_object('grant_ref', w ->> 'id')),
             jsonb_build_array(_pp_f('p_fields.name', 'Name', 'text', true, w -> 'name'), _pp_f('p_fields.program', 'Program', 'text', true, '"Title I, Part A"'),
               _pp_f('p_fields.school_year', 'School year', 'text', true, o -> 'this_year', null, 'Written like 2026-27.'),
               _pp_f('p_fields.director', 'Responsible administrator', 'select', false, '""', '[{"value": "", "label": "Not set"}]'::jsonb || _pp_people(o -> 'people'))),
             'The number, agency, period and amount come from Business and Finance.', 'Started.', null, 'primary') || jsonb_build_object('opens', jsonb_build_object('screen', 'Grants', 'key', 'grant', 'from', 'id'))))),
        'Nothing here.', 'Recorded by Business and Finance.')) from jsonb_array_elements(coalesce(o -> 'awards', '[]')) w having count(*) > 0), '[]') || jsonb_build_array(_pp_s('Grants',$x$);
  perform pg_temp.swap('_pp_fp_grant(jsonb)', $x$'The amount is what you enter for the compliance record. The award of record stays in Business and Finance.'$x$,
    $x$case when g ->> 'grant_ref' is null then 'The amount is what you enter until Business and Finance sets the award up. Choose the award once it has.' else 'The number, agency, period and amount come from Business and Finance.' end$x$);
  perform pg_temp.swap('_pp_fp_grant(jsonb)', $x$,
      _pp_a('amend', 'Record an amendment', 'fp_add_amendment', jsonb_build_object('p_grant', id_),
            jsonb_build_array(_pp_f('p_on', 'Date', 'date', true), _pp_f('p_change', 'Change to the award (a minus sign for a decrease)', 'number', true), _pp_f('p_note', 'Note')),
            'An amendment is added. Earlier amounts are kept. It records the award as entered; it moves no money.', 'Recorded.'));$x$,
  $x$);
    if g ->> 'grant_ref' is null then acts := acts || jsonb_build_array(
      _pp_a('amend', 'Record an amendment', 'fp_add_amendment', jsonb_build_object('p_grant', id_),
            jsonb_build_array(_pp_f('p_on', 'Date', 'date', true), _pp_f('p_change', 'Change to the award (a minus sign for a decrease)', 'number', true), _pp_f('p_note', 'Note')),
            'An amendment is added. Earlier amounts are kept. It records the award as entered; it moves no money.', 'Recorded.'));
    end if;$x$);
  perform pg_temp.swap('_pp_fp_grant(jsonb)', $x$'Award as entered here', case$x$, $x$case when g ->> 'grant_ref' is null then 'Award as entered here' else 'Award, from Business and Finance' end, case$x$);
  perform pg_temp.swap('_pp_fp_grant(jsonb)', $x$'Grant in Business and Finance', g ->> 'grant_ref', $x$, $x$'Award in Business and Finance', g ->> 'grant_ref', 'Funding', g #>> '{award_record,funding_source}', 'Assistance listing', g #>> '{award_record,listing_number}', $x$);
  perform pg_temp.swap('_pp_fp_grant(jsonb)', $x$'Nothing here.', 'The award of record, its budget and what has been spent are in Business and Finance. They are not connected to this screen yet.')$x$,
    $x$'Nothing here.', case when g ->> 'grant_ref' is null then 'Business and Finance has not set this award up yet. When it does, its number, period and amount come here by themselves.' else 'The award''s budget, spending and draws are in Business and Finance.' end)$x$);
  perform pg_temp.swap('_pp_fp_grant(jsonb)', $x$                              'lines', coalesce((select jsonb_agg(_pp_l(coalesce(x ->> 'unit_name', 'Campus')$x$,
    $x$                              'open', case when (g #>> '{award_record,opens}')::boolean then _pp_open('Grants', jsonb_build_object('grant', g ->> 'grant_ref')) || '{"stack": "business_office", "label": "Open the award"}' end,
                              'lines', coalesce((select jsonb_agg(_pp_l(coalesce(x ->> 'unit_name', 'Campus')$x$);

  perform pg_temp.swap('business_app_screen(text)', $x$intro := 'Each award with its period, budget by object and funding source. Budget to actual comes from the journal for the grant''s fund.';$x$,
    $x$intro := 'Each award with its period, budget by object and funding source. What was spent comes from the journal: the fund, the date and, where two awards share a fund, the award year on the account.';
    j := finance_grant_records();$x$);
  perform pg_temp.swap('business_app_screen(text)', $x$jsonb_build_array('Fund', gr.fund),$x$, $x$jsonb_build_array('Fund', gr.fund), jsonb_build_array('Award year on its accounts', gr.year_code), jsonb_build_array('Local code on its accounts', gr.local_code),
                                     jsonb_build_array('Grant record', (select concat_ws(', ', x ->> 'name', x ->> 'school_year') from jsonb_array_elements(j -> 'records') x where x ->> 'award' = gr.id)),
                                     jsonb_build_array('Who answers for it', (select x ->> 'director_name' from jsonb_array_elements(j -> 'records') x where x ->> 'award' = gr.id)),$x$);
  perform pg_temp.swap('business_app_screen(text)', $x$from grant_draws d where d.grant_id = gr.id)))),$x$, $x$from grant_draws d where d.grant_id = gr.id))))
                    || coalesce((select jsonb_build_array(jsonb_build_array('Spent to date', business_app_money((w ->> 'spent')::numeric)), jsonb_build_array('Can be requested now', business_app_money((w ->> 'request_now')::numeric)),
                                     jsonb_build_array('Requested over what was spent', business_app_money(nullif((w ->> 'requested_over')::numeric, 0))), jsonb_build_array('In this fund, counted on no award', business_app_money(nullif((w ->> 'no_award')::numeric, 0))))
                                   from grant_reimbursement(gr.id) w where (w ->> 'allowed')::boolean), '[]'),$x$);
  perform pg_temp.swap('business_app_screen(text)', $x$          'lines', (select jsonb_agg(jsonb_build_object('title', 'Object ' || b.object,$x$,
    $x$          'open', case when (j ->> 'opens')::boolean then (select jsonb_build_object('stack', 'planning_funding', 'screen', 'Grants', 'label', 'Open the grant record', 'args', jsonb_build_object('grant', x ->> 'record')) from jsonb_array_elements(j -> 'records') x where x ->> 'award' = gr.id) end,
          'lines', (select jsonb_agg(jsonb_build_object('title', 'Object ' || b.object,$x$);
  perform pg_temp.swap('business_app_screen(text)', $x$order by gr.status, gr.period_end)
        from grants gr), '[]')));$x$, $x$order by gr.status, gr.period_end)
        from grants gr), '[]')))
      || case when exists (select 1 from jsonb_array_elements(j -> 'records') x where x ->> 'award' is null and x ->> 'status' = 'Active') then jsonb_build_array(jsonb_build_object('title', 'Recorded by Planning and Funding, no award yet', 'empty', '',
           'rows', (select jsonb_agg(jsonb_strip_nulls(jsonb_build_object('id', 'record:' || (x ->> 'record'), 'title', x ->> 'name', 'detail', concat_ws(' · ', x ->> 'school_year', x ->> 'agency', x ->> 'identifier'),
             'value', business_app_money((x ->> 'amount')::numeric), 'next', 'Next step: the Business Office sets the award up on the K12 Stack website, with this filled in.')))
             from jsonb_array_elements(j -> 'records') x where x ->> 'award' is null and x ->> 'status' = 'Active'))) else '[]' end;$x$);
end $$;

revoke all on function _award_for(text, text, text, date), _cost_date(text), _grant_costs(text), _grant_of_account(text, date), finance_on_program_grant(bigint), _fp_take_award(uuid), _fp_say(uuid),
  federal_on_award_saved(bigint), _fp_award(text), _fp_free_awards(uuid) from public, anon, authenticated;
revoke all on function save_grant(text, text, text, text, date, date, numeric, text, text, text, date, numeric, text, text, jsonb, text, text, uuid, boolean),
  save_account_code(text, text, text, text, text, text, text, text, bigint, text), grant_costs(text, boolean, date), finance_grant_records() from public, anon;
grant execute on function save_grant(text, text, text, text, date, date, numeric, text, text, text, date, numeric, text, text, jsonb, text, text, uuid, boolean),
  save_account_code(text, text, text, text, text, text, text, text, bigint, text), grant_costs(text, boolean, date), finance_grant_records() to authenticated;

select _hand_functions_to_app();

-- Records that already named a real award take its facts now, one district at a time and behind its wall
do $$ declare g record; begin
  for g in select org_id, id from fp_grants where grant_ref is not null and status = 'Active' loop
    perform set_config('k12.org', g.org_id::text, true);
    perform _fp_take_award(g.id), _fp_say(g.id);
  end loop;
  perform set_config('k12.org', '', true);
end $$;
