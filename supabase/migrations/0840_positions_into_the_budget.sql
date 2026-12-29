-- 0840: the positions reach next year's budget, and a line keeps what was asked, recommended and decided.
--
-- 1. A budget line had one figure. A campus's ask wrote over it, in the roll-up too, and nothing kept what it was before. Now a
--    line keeps where it started, the ask, finance's recommendation and the decision, each with who and when. Only a decision
--    moves the figure the budget adds up.
-- 2. Filled, vacant and approved new positions, with the district's part of benefits and its retirement cost, go into the
--    working (or proposed) budget in one press. The person sees every line before and after, chooses line by line, and accepts.
--    It can be pressed again after Human Resources changes something: only the difference moves, so nothing counts twice.
-- 3. A health plan costs a flat amount for each person, not a share of their pay. Finance asks Human Resources by an event and
--    Human Resources answers with totals by account and the average for one full-time person. No one's name goes, and nobody's
--    choice of plan is tied to a position. A position with no approved pay rate yet gets the yearly amount of its place on the pay
--    plan, or the middle of its pay grade when it is empty.
create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text, p_times int default 1) returns void language plpgsql as $$
declare d text := pg_get_functiondef(p_fn); n int;
begin
  n := (length(d) - length(replace(d, p_from, ''))) / length(p_from);
  if n <> p_times then raise exception '% has % places to change in %, expected %', p_fn, n, left(p_from, 60), p_times; end if;
  execute replace(d, p_from, p_to);
end $$;

-- ---------------------------------------------------------------- 1. a line's own history
alter table budget_version_lines
  add column starting numeric(14,2), add column asked numeric(14,2),
  add column recommended numeric(14,2), add column recommended_by uuid references people(id), add column recommended_at timestamptz, add column recommend_note text,
  add column decided numeric(14,2), add column decided_by uuid references people(id), add column decided_at timestamptz, add column decide_note text,
  add column includes text;
comment on column budget_version_lines.amount is 'The figure the budget adds up: where the line started until someone decides, then the decision (0840).';
comment on column budget_version_lines.starting is 'Where the line started. Empty on a line from before 0840 whose start nobody kept.';
comment on column budget_version_lines.includes is 'What finance added as a block, like a raise.';
-- What can be known about the lines already here: this year's adopted figure, when the version started from it. The figure in force stays.
alter table budget_version_lines disable trigger budget_version_lines_locked;
update budget_version_lines l set asked = case when l.requested_by is not null and l.justification is not null and l.justification !~ '^Raise: ' then l.amount end,
       starting = case when l.requested_by is null then l.amount when v.built_from = 'adopted' then (select b.amount from budget_lines b where b.org_id = l.org_id and b.account = l.account and b.fiscal_year = v.fiscal_year - 1) when v.built_from = 'zero' then 0 end
  from budget_versions v where v.org_id = l.org_id and v.id = l.version;
alter table budget_version_lines enable trigger budget_version_lines_locked;

insert into authority_rules (action, role_min, note, org_id)
select 'finance.budget.decide', 'Director', 'Accounts Payable: decide what a line in next year''s budget will be, and which proposed positions go in; never your own ask', o.id
  from organizations o where not exists (select 1 from authority_rules r where r.org_id = o.id and r.action = 'finance.budget.decide');

do $$ begin
  perform pg_temp.swap('start_budget(integer,text)', $x$  get diagnostics n = row_count;$x$, $x$  get diagnostics n = row_count;
  update budget_version_lines set starting = amount where version = vid;$x$);
  perform pg_temp.swap('propose_budget(text)', $x$insert into budget_version_lines (version, account, organization, amount, justification, requested_by, requested_at)
    select pid, account, organization, amount, justification, requested_by, requested_at from budget_version_lines where version = v.id;$x$,
    $x$insert into budget_version_lines (version, account, organization, amount, justification, requested_by, requested_at, starting, asked, recommended, recommended_by, recommended_at, recommend_note, decided, decided_by, decided_at, decide_note, includes)
    select pid, account, organization, amount, justification, requested_by, requested_at, starting, asked, recommended, recommended_by, recommended_at, recommend_note, decided, decided_by, decided_at, decide_note, includes from budget_version_lines where version = v.id;
  -- What the positions put in goes along, so putting them in again moves only the difference
  insert into budget_position_runs (version, basis, rest_account, people, before_total, after_total, not_placed, done_by, done_at) select pid, basis, rest_account, people, before_total, after_total, not_placed, done_by, done_at from budget_position_runs where version = v.id;
  insert into budget_position_lines (version, account, put, took, pay, benefits, retirement, filled, vacant, new_, fte, was, became) select pid, account, put, took, pay, benefits, retirement, filled, vacant, new_, fte, was, became from budget_position_lines where version = v.id;$x$);
  -- The ask sits beside the figure. It used to replace it.
  perform pg_temp.swap('save_budget_request(text,text,numeric,text)', $x$insert into budget_version_lines (version, account, organization, amount, justification, requested_by, requested_at)
    values (p_version, acct.id, o, p_amount, trim(p_justification), me, now())
  on conflict (org_id, version, account) do update set amount = excluded.amount, justification = excluded.justification,
    requested_by = excluded.requested_by, requested_at = excluded.requested_at;$x$,
    $x$insert into budget_version_lines (version, account, organization, amount, starting, asked, justification, requested_by, requested_at)
    values (p_version, acct.id, o, 0, 0, p_amount, trim(p_justification), me, clock_timestamp())
  on conflict (org_id, version, account) do update set asked = excluded.asked, justification = excluded.justification,
    requested_by = excluded.requested_by, requested_at = excluded.requested_at, recommended = null, recommended_by = null, recommended_at = null, recommend_note = null;$x$);
  perform pg_temp.swap('save_budget_request(text,text,numeric,text)', $x$jsonb_build_object('allowed', true, 'version', p_version, 'account', p_account_key, 'amount', p_amount)$x$,
    $x$jsonb_build_object('allowed', true, 'version', p_version, 'account', p_account_key, 'asked', p_amount, 'amount', (select amount from budget_version_lines where version = p_version and account = acct.id))$x$);
  -- A raise says so on the line without taking the place of a campus's own ask
  perform pg_temp.swap('add_raise_to_budget(uuid,text)', $x$insert into budget_version_lines (version, account, organization, amount, justification, requested_by, requested_at)
    select v.id, r.id, r.data -> 'fasrg' ->> 'org', (x ->> 'amount')::numeric, 'Raise: ' || n.name, current_person_id(), now() from$x$,
    $x$insert into budget_version_lines (version, account, organization, amount, starting, includes)
    select v.id, r.id, r.data -> 'fasrg' ->> 'org', (x ->> 'amount')::numeric, 0, 'Raise: ' || n.name from$x$);
  perform pg_temp.swap('add_raise_to_budget(uuid,text)', $x$, justification = concat_ws('. ', nullif(budget_version_lines.justification, ''), excluded.justification), requested_by = excluded.requested_by, requested_at = excluded.requested_at;$x$,
    $x$, includes = concat_ws('. ', nullif(budget_version_lines.includes, ''), excluded.includes);$x$);
  perform pg_temp.swap('take_raise_from_budget(uuid)', $x$justification = nullif(regexp_replace(replace(b.justification, 'Raise: ' || n.name, ''), '\. $', ''), ''), requested_by = current_person_id(), requested_at = now()$x$,
    $x$includes = nullif(regexp_replace(regexp_replace(replace(b.includes, 'Raise: ' || n.name, ''), '\. $', ''), '^\. ', ''), ''), justification = nullif(regexp_replace(replace(b.justification, 'Raise: ' || n.name, ''), '\. $', ''), '')$x$);
end $$;

create function _budget_account(p_key text) returns uuid language sql stable security definer set search_path = public as $$ select id from records where org_id = current_org() and kind = 'account_code' and key = trim(p_key) $$;
create function _budget_open(p_version text, p_action text, out a jsonb, out v budget_versions) language plpgsql security definer set search_path = public as $$
begin
  select * into v from budget_versions where org_id = current_org() and id = p_version for update;
  if v.id is null then a := refuse(p_action, format('There is no budget version %s. Open Next year''s budget again.', p_version));
  elsif v.status <> 'Open' or v.kind not in ('Working', 'Proposed') then a := refuse(p_action, format('%s is %s and %s, so its lines stay as they are.', v.id, lower(v.kind), lower(v.status)), v.id); end if;
end $$;

-- Finance says what it would do with a line. The figure does not move yet.
create function recommend_budget_line(p_version text, p_account_key text, p_amount numeric, p_note text default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('finance.budget.prepare', dept_for('accounts_payable')); e record; acct uuid := _budget_account(p_account_key);
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into e from _budget_open(p_version, 'finance.budget.prepare');
  if e.a is not null then return e.a; end if;
  if p_amount is null or p_amount < 0 then return refuse('finance.budget.prepare', 'The recommendation has no amount, or it is below zero. Enter what the line should be for the year.', p_account_key); end if;
  if length(coalesce(p_note, '')) > 1000 then return refuse('finance.budget.prepare', 'That note is long. Keep it under 1,000 letters.', p_account_key); end if;
  update budget_version_lines set recommended = p_amount, recommended_by = current_person_id(), recommended_at = clock_timestamp(), recommend_note = nullif(trim(p_note), '') where version = p_version and account = acct;
  if not found then return refuse('finance.budget.prepare', format('%s is not in this budget. Ask for it first, then recommend an amount.', p_account_key), p_version); end if;
  perform write_audit('finance.budget.prepare', 'Allowed', format('%s %s: recommended %s', p_version, p_account_key, p_amount));
  return a;
end $$;

-- p_lines: [{"account": "199-11-...", "as": "asked" | "recommended" | "starting" | "amount", "amount": 1200, "note": "..."}], up to 500 at once.
-- All of them are decided, or none is. Nobody decides a line they asked for or recommended.
create function decide_budget_lines(p_version text, p_lines jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; e record; x jsonb; l budget_version_lines; amt numeric; n int := 0; bad text; me uuid := current_person_id();
begin
  a := authorize('finance.budget.decide', dept_for('accounts_payable'));
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into e from _budget_open(p_version, 'finance.budget.decide');
  if e.a is not null then return e.a; end if;
  if coalesce(jsonb_typeof(p_lines), '') <> 'array' or jsonb_array_length(p_lines) not between 1 and 500 then return refuse('finance.budget.decide', 'No lines were sent to decide. Choose them, up to 500 at once.', p_version); end if;
  for x in select * from jsonb_array_elements(p_lines) loop
    select * into l from budget_version_lines where version = p_version and account = _budget_account(x ->> 'account');
    amt := case x ->> 'as' when 'asked' then l.asked when 'recommended' then l.recommended when 'starting' then l.starting when 'amount' then nullif(x ->> 'amount', '')::numeric end;
    if l.account is null then bad := format('%s is not in this budget. Nothing was decided.', x ->> 'account');
    elsif me in (l.requested_by, l.recommended_by) then bad := format('You asked for or recommended %s, so someone else decides it. Nothing was decided.', x ->> 'account');
    elsif amt is null then bad := format('%s has no figure like that to use. Enter an amount instead. Nothing was decided.', x ->> 'account');
    elsif amt < 0 then bad := format('%s can''t be below zero. Nothing was decided.', x ->> 'account'); end if;
    if bad is not null then exit; end if;
    n := n + 1;
  end loop;
  if bad is not null then return refuse('finance.budget.decide', bad, p_version); end if;
  for x in select * from jsonb_array_elements(p_lines) loop
    update budget_version_lines b set decided = q.amt, amount = q.amt, decided_by = me, decided_at = clock_timestamp(), decide_note = nullif(left(trim(x ->> 'note'), 1000), '')
      from (select case x ->> 'as' when 'asked' then z.asked when 'recommended' then z.recommended when 'starting' then z.starting else (x ->> 'amount')::numeric end as amt from budget_version_lines z where z.version = p_version and z.account = _budget_account(x ->> 'account')) q
     where b.version = p_version and b.account = _budget_account(x ->> 'account');
    perform write_audit('finance.budget.decide', 'Allowed', format('%s %s: %s', p_version, x ->> 'account', (select decided from budget_version_lines where version = p_version and account = _budget_account(x ->> 'account'))));
  end loop;
  return a || jsonb_build_object('decided', n, 'say', _n_words(n, 'line', 'lines') || ' decided.');
exception when invalid_text_representation or numeric_value_out_of_range then return refuse('finance.budget.decide', 'One of the amounts isn''t a number. Nothing was decided.', p_version);
end $$;

-- ---------------------------------------------------------------- 2. Human Resources answers what positions cost
-- The plan that takes a plan's place by a given day, following each year's copy
create function _benefit_plan_by(p_plan uuid, p_day date) returns uuid language sql stable security definer set search_path = public as $$
  with recursive f as (select p.id, y.starts, 0 as n from benefit_plans p join benefit_years y on y.id = p.year where p.id = p_plan
    union all select p.id, y.starts, f.n + 1 from f join benefit_plans p on p.follows = f.id and p.taken_out_at is null join benefit_years y on y.id = p.year and y.starts <= p_day where f.n < 5)
  select id from f order by n desc limit 1 $$;

create function _position_costs(p_fiscal_year int) returns jsonb language plpgsql stable security definer set search_path = public set jit = off as $$
declare d date := fiscal_year_start(p_fiscal_year); rates jsonb; ben jsonb; got record;
begin
  with pl as (select id from pay_plans where org_id = current_org() and status = 'Approved' and school_year = (select max(school_year) from pay_plans where org_id = current_org() and status = 'Approved')),
    seat as (select distinct on (q.person) q.person, q.position from position_assignments q where q.org_id = current_org() and q.ends is null order by q.person, q.starts desc),
    placed as (select s.position, max(x.new_year) as yearly from pl cross join lateral _pay_plan_people(pl.id) x join seat s on s.person = x.person group by 1),
    p as (select q.* from positions q where q.org_id = current_org() and q.status in ('Filled', 'Vacant') and not exists (select 1 from pay_rates r where r.position = q.id and r.status = 'Approved'))
  select jsonb_agg(jsonb_build_object('position', code, 'yearly', yearly)) into rates
    from (select p.code, coalesce(case when p.status = 'Filled' then g.yearly end, case when p.pay_grade is not null then _position_cost(p.pay_grade, p.fte, p.calendar_code) end) as yearly from p left join placed g on g.position = p.id) z where yearly > 0;

  -- Each person's own choice, on the day the fiscal year starts if they have one by then, or else today's, at the price of that day's plan year
  with who as (select h.person, h.employment_type = 'Full time' as full_, (select q.account from position_assignments s join positions q on q.id = s.position where s.person = h.person and s.ends is null order by s.starts desc limit 1) as account,
        exists (select 1 from position_assignments s where s.person = h.person and s.ends is null) as seated from hr_employees h where h.org_id = current_org() and h.status <> 'Terminated'),
    pick as (select distinct on (s.person) s.person, s.choice from _benefit_spans() s where s.last_ >= current_date order by s.person, (d between s.first_ and s.last_) desc, s.first_),
    ln as (select k.person, l.plan, coalesce(case when l.yearly is null then b.total - b.employee end, l.district) * 12 as yearly from pick k join benefit_choice_lines l on l.choice = k.choice and l.plan is not null left join benefit_prices b on b.plan = _benefit_plan_by(l.plan, d) and b.covers = l.covers),
    mine as (select w.*, k.choice is not null as chose, coalesce((select sum(yearly) from ln where ln.person = w.person), 0) as yearly from who w left join pick k on k.person = w.person where w.seated),
    av as (select round(avg(yearly) filter (where chose and full_), 2) as each_, count(*) filter (where chose) as chose from mine),
    q as (select m.account, case when m.chose then m.yearly when m.full_ then coalesce(av.each_, 0) else 0 end as yearly, not m.chose and m.full_ as guessed from mine m, av)
  select av.each_, av.chose, (select count(*) from q where guessed) as guessed, (select coalesce(sum(yearly), 0) from q where account is null) as none_,
      (select jsonb_agg(jsonb_build_object('account', account, 'people', n, 'yearly', yearly) order by yearly desc) from (select account, count(*) n, sum(yearly) yearly from q where account is not null group by 1) z) as lines,
      (select jsonb_agg(jsonb_build_object('name', name, 'people', n, 'each', each_) order by n desc) from (select p.name, count(*) n, round(avg(ln.yearly), 2) each_ from ln join benefit_plans p on p.id = ln.plan group by 1 having sum(ln.yearly) > 0) z) as plans into got from av;
  if got.chose > 0 then ben := jsonb_build_object('each', got.each_, 'chose', got.chose, 'guessed', got.guessed, 'no_account', got.none_, 'lines', coalesce(got.lines, '[]'), 'plans', coalesce(got.plans, '[]'), 'priced_for', d); end if;
  return jsonb_build_object('fiscal_year', p_fiscal_year, 'rates', coalesce(rates, '[]'), 'benefits', ben);
end $$;
create function people_on_position_costs_asked(p_event bigint) returns void language plpgsql security definer set search_path = public as $$
declare e events;
begin
  select * into e from events where id = p_event;
  perform _publish('people.position_costs.sent', _position_costs((e.payload ->> 'fiscal_year')::int), p_event);
end $$;
insert into subscriptions (stack, pattern, purpose, handler) values
  ('people', 'finance.position_costs.asked', 'Finance is putting positions into next year''s budget: answer with what each costs, by account and with no names', 'people_on_position_costs_asked'),
  ('finance', 'people.position_costs.sent', 'What benefits cost by account, and a yearly amount for a position with no approved rate, for next year''s budget', 'finance_on_position_costs')
on conflict (stack, pattern) do update set purpose = excluded.purpose, handler = excluded.handler;

-- ---------------------------------------------------------------- 3. Finance keeps the answer, and what it put in
alter table position_budget drop constraint position_budget_rate_source_check;
alter table position_budget add constraint position_budget_rate_source_check check (rate_source in ('approved pay rate', 'finance estimate', 'pay plan'));
alter table position_budget add column decided text check (decided in ('Approved', 'Not approved')), add column decided_by uuid references people(id), add column decided_at timestamptz, add column decided_why text;
comment on column position_budget.decided is 'For a position finance proposed: whether it goes into next year''s budget (0840).';

create table benefit_cost_notices (
  fiscal_year int not null, each_ numeric(12,2), chose int not null, guessed int not null default 0, no_account numeric(14,2) not null default 0, lines jsonb not null default '[]', plans jsonb not null default '[]', received_at timestamptz not null default now());
comment on table benefit_cost_notices is 'What Human Resources said benefits cost the district: totals by account and the average for one person, with no names (0840). One row for each fiscal year, the newest answer.';
select _org_table('benefit_cost_notices');
alter table benefit_cost_notices add primary key (org_id, fiscal_year);
create table budget_position_runs (
  version text not null, basis text not null check (basis in ('flat', 'percent', 'both', 'none')), rest_account uuid references records(id), people jsonb not null default '{}', before_total numeric(14,2) not null, after_total numeric(14,2) not null, not_placed numeric(14,2) not null default 0, done_by uuid references people(id), done_at timestamptz not null default now());
comment on table budget_position_runs is 'The last time positions went into a budget version (0840).';
select _org_table('budget_position_runs');
alter table budget_position_runs add primary key (org_id, version), add foreign key (org_id, version) references budget_versions (org_id, id);
create table budget_position_lines (
  version text not null, account uuid not null references records(id), put numeric(14,2) not null default 0, took numeric(14,2) not null default 0, pay numeric(14,2) not null default 0, benefits numeric(14,2) not null default 0, retirement numeric(14,2) not null default 0,
  filled int not null default 0, vacant int not null default 0, new_ int not null default 0, fte numeric(10,2) not null default 0, was numeric(14,2) not null, became numeric(14,2) not null);
comment on table budget_position_lines is 'What positions put on each budget line, and how much of the starting amount came out for it, so they can go in again without counting twice (0840).';
select _org_table('budget_position_lines');
alter table budget_position_lines add primary key (org_id, version, account), add foreign key (org_id, version) references budget_versions (org_id, id);
select _legal_hold_guard_on(t) from unnest(array['benefit_cost_notices', 'budget_position_runs', 'budget_position_lines']::regclass[]) t;
do $$ declare t text; begin
  foreach t in array array['benefit_cost_notices', 'budget_position_runs', 'budget_position_lines'] loop
    execute format('create policy finance_reads on %I for select to authenticated using ((select finance_staff()))', t);
    execute format('create policy superintendent_reads on %I for select to authenticated using ((select reads_all()))', t);
  end loop;
end $$;

create function finance_on_position_costs(p_event bigint) returns void language plpgsql security definer set search_path = public as $$
declare e events; b jsonb;
begin
  select * into e from events where id = p_event; b := e.payload -> 'benefits';
  update position_budget p set annual_rate = (x ->> 'yearly')::numeric, rate_source = 'pay plan', last_event = p_event, updated_at = now()
    from jsonb_array_elements(e.payload -> 'rates') x where p.org_id = e.org_id and p.position = x ->> 'position' and (p.annual_rate is null or p.rate_source = 'pay plan') and p.annual_rate is distinct from (x ->> 'yearly')::numeric;
  if jsonb_typeof(b) = 'object' then
    insert into benefit_cost_notices (org_id, fiscal_year, each_, chose, guessed, no_account, lines, plans) values (e.org_id, (e.payload ->> 'fiscal_year')::int, (b ->> 'each')::numeric, (b ->> 'chose')::int, (b ->> 'guessed')::int, (b ->> 'no_account')::numeric, b -> 'lines', b -> 'plans')
    on conflict (org_id, fiscal_year) do update set each_ = excluded.each_, chose = excluded.chose, guessed = excluded.guessed, no_account = excluded.no_account, lines = excluded.lines, plans = excluded.plans, received_at = now();
  else delete from benefit_cost_notices where org_id = e.org_id and fiscal_year = (e.payload ->> 'fiscal_year')::int; end if;
end $$;

-- A position finance proposed: does it go into the budget?
create function decide_position_proposal(p_position text, p_ok boolean, p_why text default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; p position_budget;
begin
  select * into p from position_budget where org_id = current_org() and position = p_position and status = 'Proposed' for update;
  a := authorize('finance.budget.decide', dept_for('accounts_payable'), null, array[p.updated_by]);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if p.position is null then return refuse('finance.budget.decide', 'That position is not a proposal any more. Open Next year''s budget again.', p_position); end if;
  if not coalesce(p_ok, false) and nullif(trim(p_why), '') is null then return refuse('finance.budget.decide', 'Say why it is not approved. The person who proposed it reads it.', p_position); end if;
  update position_budget set decided = case when p_ok then 'Approved' else 'Not approved' end, decided_by = current_person_id(), decided_at = now(), decided_why = nullif(trim(p_why), '') where position = p_position;
  return a;
end $$;
-- Once Human Resources makes the position, the proposal steps aside, so it is not paid for twice
create function close_position_proposal(p_position text) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('finance.position.budget', dept_for('accounts_payable'));
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  update position_budget set status = 'Closed', updated_at = now() where org_id = current_org() and position = p_position and status = 'Proposed';
  if not found then return refuse('finance.position.budget', 'That position is not a proposal any more. Open Next year''s budget again.', p_position); end if;
  perform write_audit('finance.position.budget', 'Allowed', p_position || ' closed: Human Resources has the position');
  return a;
end $$;
-- Changing a proposal asks for a new decision
do $$ begin
  perform pg_temp.swap('save_position_proposal(text,text,numeric,numeric,text,text)', $x$annual_rate = excluded.annual_rate, justification = excluded.justification, updated_by = excluded.updated_by, updated_at = now();$x$,
    $x$annual_rate = excluded.annual_rate, justification = excluded.justification, updated_by = excluded.updated_by, updated_at = now(), decided = null, decided_by = null, decided_at = null, decided_why = null;$x$);
end $$;

-- ---------------------------------------------------------------- 4. the figures, before and after
-- How benefits are priced when nobody says: the flat amounts when Human Resources has them, or else the district's percent
create function _position_basis(p_basis text, p_fiscal_year int) returns text language sql stable security definer set search_path = public as $$
  select case when p_basis in ('flat', 'percent', 'both', 'none') then p_basis when exists (select 1 from benefit_cost_notices where org_id = current_org() and fiscal_year = p_fiscal_year) then 'flat' when setting_num('position_benefit_rate') is not null then 'percent' else 'none' end $$;

create function _position_budget_lines(p_version text, p_basis text, p_rest uuid) returns table (account uuid, pay numeric, benefits numeric, retirement numeric, filled int, vacant int, new_ int, fte numeric, unpriced int, put numeric, now_ numeric, starting numeric, was_put numeric, was_took numeric, decided boolean)
language sql stable security definer set search_path = public set jit = off as $$
  with v as (select * from budget_versions where org_id = current_org() and id = p_version),
    r as (select setting_num('position_benefit_rate') / 100 as ben, setting_num('position_retirement_rate') / 100 as ret),
    n as (select b.* from benefit_cost_notices b join v on v.fiscal_year = b.fiscal_year where b.org_id = current_org() and p_basis in ('flat', 'both')),
    p as (select q.account, q.status, q.fte, q.annual_rate from position_budget q where q.org_id = current_org() and (q.status in ('Filled', 'Vacant') or q.status = 'Proposed' and q.decided = 'Approved')),
    s as (select p.account, coalesce(sum(p.annual_rate), 0) as pay, count(*) filter (where p.status = 'Filled')::int as filled, count(*) filter (where p.status = 'Vacant')::int as vacant, count(*) filter (where p.status = 'Proposed')::int as new_, sum(p.fte) as fte,
        count(*) filter (where p.annual_rate is null)::int as unpriced, count(*) filter (where p.status <> 'Filled' and p.fte = 1) as empty_ from p group by 1),
    c as (select s.*, round(coalesce((select sum((x ->> 'yearly')::numeric) from n, jsonb_array_elements(n.lines) x where (x ->> 'account')::uuid = s.account and s.filled > 0), 0) + coalesce((select n.each_ from n), 0) * s.empty_ + case when p_basis in ('percent', 'both') then coalesce(s.pay * r.ben, 0) else 0 end, 2) as ben, round(coalesce(s.pay * r.ret, 0), 2) as ret,
        a.data -> 'fasrg' as f from s cross join r left join records a on a.id = s.account),
    -- Benefits go on the benefit account beside the pay: the same fund, function and organization. One named for it comes first.
    to_ as (select c.*, coalesce(bb.id, p_rest) as ben_at, coalesce(rr.id, p_rest) as ret_at from c
        left join lateral (select x.id from records x where x.kind = 'account_code' and x.data -> 'fasrg' ->> 'object' between '6141' and '6149' and x.data -> 'fasrg' ->> 'fund' = c.f ->> 'fund' and x.data -> 'fasrg' ->> 'function' = c.f ->> 'function' and x.data -> 'fasrg' ->> 'org' = c.f ->> 'org' order by (x.name ~* 'health|insur|benefit') desc, x.data -> 'fasrg' ->> 'object', x.key limit 1) bb on true
        left join lateral (select x.id from records x where x.kind = 'account_code' and x.data -> 'fasrg' ->> 'object' between '6141' and '6149' and x.data -> 'fasrg' ->> 'fund' = c.f ->> 'fund' and x.data -> 'fasrg' ->> 'function' = c.f ->> 'function' and x.data -> 'fasrg' ->> 'org' = c.f ->> 'org' order by (x.name ~* 'retire|trs') desc, x.data -> 'fasrg' ->> 'object', x.key limit 1) rr on true),
    al as (select account, pay, 0::numeric as ben, 0::numeric as ret, filled, vacant, new_, fte, unpriced from to_ union all select ben_at, 0, ben, 0, 0, 0, 0, 0, 0 from to_ where ben <> 0 and account is not null union all select ret_at, 0, 0, ret, 0, 0, 0, 0, 0 from to_ where ret <> 0 and account is not null
        -- Money for positions with no account is on the row with no account
        union all select null, 0, ben, ret, 0, 0, 0, 0, 0 from to_ where account is null and ben + ret <> 0),
    t as (select account, sum(pay) as pay, sum(ben) as ben, sum(ret) as ret, sum(filled)::int as filled, sum(vacant)::int as vacant, sum(new_)::int as new_, sum(fte) as fte, sum(unpriced)::int as unpriced from al group by 1),
    w as (select * from budget_position_lines where org_id = current_org() and version = p_version)
  select coalesce(t.account, w.account), coalesce(t.pay, 0), coalesce(t.ben, 0), coalesce(t.ret, 0), coalesce(t.filled, 0), coalesce(t.vacant, 0), coalesce(t.new_, 0), coalesce(t.fte, 0), coalesce(t.unpriced, 0), coalesce(t.pay + t.ben + t.ret, 0),
      coalesce(l.amount, 0), coalesce(l.starting, 0), coalesce(w.put, 0), coalesce(w.took, 0), coalesce(l.decided_at is not null and w.account is null, false)
    from t full join w on w.account = t.account left join budget_version_lines l on l.org_id = current_org() and l.version = p_version and l.account = coalesce(t.account, w.account) $$;

-- What a line would do by itself: a pay line takes the place of what was carried over, unless someone decided it or part of its pay is unknown
create function _position_line_how(p_decided boolean, p_unpriced int, p_starting numeric, p_was_put numeric, p_was_took numeric) returns text language sql immutable set search_path = public as $$
  select case when p_was_put <> 0 or p_was_took <> 0 then case when p_was_took <> 0 or p_starting = 0 then 'replace' else 'beside' end when p_decided then 'leave' when p_unpriced > 0 and p_starting > 0 then 'leave' else 'replace' end $$;

create function _positions_preview(p_version text, p_basis text, p_rest uuid, p_how jsonb default '{}') returns jsonb language sql stable security definer set search_path = public set jit = off as $$
  with b as (select _position_basis(p_basis, (select fiscal_year from budget_versions where org_id = current_org() and id = p_version)) as basis),
    x as (select q.*, r.key, r.name, r.data -> 'fasrg' ->> 'org' as org, coalesce(nullif(p_how ->> r.key, ''), _position_line_how(q.decided, q.unpriced, q.starting, q.was_put, q.was_took)) as how from b, _position_budget_lines(p_version, b.basis, p_rest) q left join records r on r.id = q.account),
    y as (select x.*, case how when 'replace' then starting when 'leave' then was_took else 0 end as took, case how when 'leave' then was_put else put end as puts from x where account is not null),
    z as (select y.*, now_ - was_put + was_took - took + puts as after from y)
  select jsonb_build_object('version', p_version, 'basis', (select basis from b), 'rows', coalesce((select jsonb_agg(jsonb_build_object('id', account, 'account', key, 'name', name, 'org', org, 'filled', filled, 'vacant', vacant, 'new', new_, 'fte', fte, 'unpriced', unpriced, 'pay', pay, 'benefits', benefits, 'retirement', retirement, 'put', puts, 'took', took, 'starting', starting, 'now', now_, 'after', after, 'how', how,
      'note', concat_ws(' ', case when after < 0 then 'This would take the line below zero.' end, case when unpriced > 0 then _n_words(unpriced, 'position has', 'positions have') || ' no yearly pay yet.' end, case when decided then 'Someone already decided this line.' end, case when was_put <> 0 and pay + benefits + retirement = 0 then 'No position is paid from it any more.' end)) order by key) from z), '[]'),
    'before', (select coalesce(sum(now_), 0) from z), 'after', (select coalesce(sum(after), 0) from z),
    'no_account', (select jsonb_build_object('positions', filled + vacant + new_, 'pay', pay, 'benefits', benefits + retirement, 'amount', put) from x where account is null),
    'new_waiting', (select count(*) from position_budget where org_id = current_org() and status = 'Proposed' and decided is null),
    'benefits', (select jsonb_build_object('each', n.each_, 'chose', n.chose, 'guessed', n.guessed, 'plans', n.plans, 'no_account', n.no_account, 'received_at', n.received_at) from benefit_cost_notices n join budget_versions v on v.org_id = n.org_id and v.fiscal_year = n.fiscal_year where n.org_id = current_org() and v.id = p_version),
    'benefit_rate', setting_num('position_benefit_rate'), 'retirement_rate', setting_num('position_retirement_rate')) $$;
create function _positions_mark(p jsonb) returns text language sql immutable set search_path = public as $$ select encode(sha256(convert_to((p - 'benefits')::text, 'UTF8')), 'hex') $$;

-- Look first: nothing in the budget moves. Human Resources is asked for fresh figures when it is on.
create function look_at_positions_in_budget(p_version text, p_basis text default null, p_rest_account text default null, p_how jsonb default '{}', p_ask boolean default true) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('finance.budget.prepare', dept_for('accounts_payable')); e record; rest uuid; out jsonb;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into e from _budget_open(p_version, 'finance.budget.prepare');
  if e.a is not null then return e.a; end if;
  if nullif(trim(p_rest_account), '') is not null then
    rest := _budget_account(trim(p_rest_account));
    if rest is null then return refuse('finance.budget.prepare', format('There is no account %s. Choose one from the chart of accounts.', trim(p_rest_account)), p_version); end if;
  end if;
  if coalesce(p_ask, true) then perform _publish('finance.position_costs.asked', jsonb_build_object('fiscal_year', (e.v).fiscal_year), null); end if;
  out := _positions_preview(p_version, p_basis, rest, coalesce(p_how, '{}'));
  if out -> 'rows' = '[]' and out -> 'no_account' is not distinct from 'null'::jsonb then return refuse('finance.budget.prepare', 'There are no positions yet. They come from Human Resources, or finance proposes them.', p_version); end if;
  return a || out || jsonb_build_object('mark', _positions_mark(out), 'rest_account', nullif(trim(p_rest_account), ''));
end $$;
-- Accept exactly what was shown. If anything moved since, it says so and nothing changes.
create function put_positions_in_budget(p_version text, p_basis text, p_rest_account text, p_how jsonb, p_mark text) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('finance.budget.prepare', dept_for('accounts_payable')); e record; rest uuid := case when nullif(trim(p_rest_account), '') is not null then _budget_account(trim(p_rest_account)) end; s jsonb; n int;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into e from _budget_open(p_version, 'finance.budget.prepare');
  if e.a is not null then return e.a; end if;
  s := _positions_preview(p_version, p_basis, rest, coalesce(p_how, '{}'));
  if _positions_mark(s) is distinct from p_mark then return refuse('finance.budget.prepare', 'Something changed since you looked, so nothing was put in. Look at the positions again.', p_version); end if;
  if jsonb_path_exists(s, '$.rows[*] ? (@.after < 0)') then return refuse('finance.budget.prepare', 'One of these lines would go below zero. Leave that line alone, or change it by hand first.', p_version); end if;
  if not jsonb_path_exists(s, '$.rows[*] ? (@.how != "leave")') then return refuse('finance.budget.prepare', 'Every line is set to stay as it is, so there is nothing to put in. Choose to take the place of, or add beside, what was carried over on at least one line.', p_version); end if;
  insert into budget_version_lines (version, account, organization, amount, starting) select p_version, (x ->> 'id')::uuid, x ->> 'org', (x ->> 'after')::numeric, 0 from jsonb_array_elements(s -> 'rows') x where x ->> 'how' <> 'leave'
    on conflict (org_id, version, account) do update set amount = excluded.amount;
  insert into budget_position_lines (version, account, put, took, pay, benefits, retirement, filled, vacant, new_, fte, was, became)
    select p_version, (x ->> 'id')::uuid, (x ->> 'put')::numeric, (x ->> 'took')::numeric, (x ->> 'pay')::numeric, (x ->> 'benefits')::numeric, (x ->> 'retirement')::numeric, (x ->> 'filled')::int, (x ->> 'vacant')::int, (x ->> 'new')::int, (x ->> 'fte')::numeric, (x ->> 'now')::numeric, (x ->> 'after')::numeric from jsonb_array_elements(s -> 'rows') x where x ->> 'how' <> 'leave'
    on conflict (org_id, version, account) do update set put = excluded.put, took = excluded.took, pay = excluded.pay, benefits = excluded.benefits, retirement = excluded.retirement, filled = excluded.filled, vacant = excluded.vacant, new_ = excluded.new_, fte = excluded.fte, was = excluded.was, became = excluded.became;
  delete from budget_position_lines where version = p_version and put = 0 and took = 0;
  insert into budget_position_runs (version, basis, rest_account, people, before_total, after_total, not_placed, done_by)
    select p_version, s ->> 'basis', rest, jsonb_build_object('filled', sum((x ->> 'filled')::int), 'vacant', sum((x ->> 'vacant')::int), 'new', sum((x ->> 'new')::int)), (s ->> 'before')::numeric, (s ->> 'after')::numeric, coalesce((s -> 'no_account' ->> 'amount')::numeric, 0), current_person_id() from jsonb_array_elements(s -> 'rows') x where x ->> 'how' <> 'leave'
    on conflict (org_id, version) do update set basis = excluded.basis, rest_account = excluded.rest_account, people = excluded.people, before_total = excluded.before_total, after_total = excluded.after_total, not_placed = excluded.not_placed, done_by = excluded.done_by, done_at = now();
  select count(*) into n from jsonb_array_elements(s -> 'rows') x where x ->> 'how' <> 'leave' and (x ->> 'now')::numeric <> (x ->> 'after')::numeric;
  perform write_audit('finance.budget.prepare', 'Allowed', format('%s: positions put in, %s lines changed, %s to %s', p_version, n, s ->> 'before', s ->> 'after'));
  return a || jsonb_build_object('changed', n, 'say', case when n = 0 then 'The budget already matches the positions.' else _n_words(n, 'line', 'lines') || ' changed.' end);
end $$;
create function take_positions_out_of_budget(p_version text) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('finance.budget.prepare', dept_for('accounts_payable')); e record; n int;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into e from _budget_open(p_version, 'finance.budget.prepare');
  if e.a is not null then return e.a; end if;
  if exists (select 1 from budget_position_lines w join budget_version_lines l on l.org_id = w.org_id and l.version = w.version and l.account = w.account where w.org_id = current_org() and w.version = p_version and l.amount - w.put + w.took < 0) then
    return refuse('finance.budget.prepare', 'A line was cut below what the positions put there, so they can''t come out by themselves. Change that line by hand.', p_version); end if;
  update budget_version_lines l set amount = l.amount - w.put + w.took from budget_position_lines w where w.org_id = current_org() and w.version = p_version and l.org_id = w.org_id and l.version = w.version and l.account = w.account;
  get diagnostics n = row_count;
  if n = 0 then return refuse('finance.budget.prepare', 'No positions are in this budget. Nothing was changed.', p_version); end if;
  delete from budget_position_lines where version = p_version; delete from budget_position_runs where version = p_version;
  perform write_audit('finance.budget.prepare', 'Allowed', p_version || ': positions taken out');
  return a || jsonb_build_object('say', _n_words(n, 'line', 'lines') || ' put back.');
end $$;

-- What the signed-in person may do on this screen, so it offers no step that would be refused
create function budget_year_may() returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('prepare', check_authority(current_person_id(), 'finance.budget.prepare', dept_for('accounts_payable')) is null, 'decide', check_authority(current_person_id(), 'finance.budget.decide', dept_for('accounts_payable')) is null, 'me', current_person_id()) $$;

-- ---------------------------------------------------------------- 5. the same on the phone, view only
do $$ begin
  perform pg_temp.swap('business_app_screen(text,text)', $x$'value', business_app_money(l.amount),
              'next', case when v.status = 'Open' then$x$, $x$'value', business_app_money(l.amount), 'status', case when l.asked is not null and (l.decided_at is null or l.decided_at < l.requested_at) then 'Waiting for a decision' when l.decided_at is not null then 'Decided' end, 'tone', case when l.asked is not null and (l.decided_at is null or l.decided_at < l.requested_at) then 'warn' when l.decided_at is not null then 'ok' end,
              'next', case when v.status = 'Open' then$x$);
  perform pg_temp.swap('business_app_screen(text,text)', $x$jsonb_build_array('Amount', business_app_money(l.amount)), jsonb_build_array('Why', l.justification),$x$,
    $x$jsonb_build_array('In the budget now', business_app_money(l.amount)), jsonb_build_array('Started at', business_app_money(l.starting)), jsonb_build_array('Asked for', business_app_money(l.asked)), jsonb_build_array('Why', l.justification),
                                         jsonb_build_array('Recommended', business_app_money(l.recommended)), jsonb_build_array('Recommended by', (select full_name from people where id = l.recommended_by)), jsonb_build_array('Recommended on', business_app_day((l.recommended_at at time zone (g ->> 'tz'))::date)), jsonb_build_array('Finance says', l.recommend_note),
                                         jsonb_build_array('Decided', business_app_money(l.decided)), jsonb_build_array('Decided by', (select full_name from people where id = l.decided_by)), jsonb_build_array('Decided on', business_app_day((l.decided_at at time zone (g ->> 'tz'))::date)), jsonb_build_array('What they said', l.decide_note), jsonb_build_array('Includes', l.includes),$x$);
  perform pg_temp.swap('business_app_screen(text,text)', $x$        jsonb_build_object('title', 'Roll-up by fund', 'empty', 'The roll-up is for finance.',$x$,
    $x$        jsonb_build_object('title', 'What positions put in', 'empty', 'Positions have not gone into this version, or they are for finance to see. Finance puts them in on the K12 Stack website.',
          'rows', coalesce((select jsonb_agg(jsonb_build_object('id', 'pos:' || w.account, 'title', coalesce(a.name, 'Account'), 'detail', concat_ws(' · ', a.key, case when w.filled + w.vacant + w.new_ > 0 then format('%s filled, %s vacant, %s new', w.filled, w.vacant, w.new_) end), 'value', business_app_money(w.put),
              'facts', jsonb_build_array(jsonb_build_array('Pay', business_app_money(w.pay)), jsonb_build_array('Benefits', business_app_money(w.benefits)), jsonb_build_array('Retirement', business_app_money(w.retirement)), jsonb_build_array('The line before', business_app_money(w.was)), jsonb_build_array('The line after', business_app_money(w.became)))) order by a.key)
            from budget_position_lines w left join records a on a.id = w.account where w.version = v.id), '[]')),
        jsonb_build_object('title', 'Roll-up by fund', 'empty', 'The roll-up is for finance.',$x$);
end $$;

-- A new district starts with no retirement rate, whatever the demo shows (0352)
select pg_temp.swap('_settings_start_unanswered()', $x$('public_bond_dashboard', 'false'),$x$, $x$('public_bond_dashboard', 'false'), ('position_retirement_rate', 'null'),$x$);
update settings set label = 'Benefits that follow pay, as a percent of salary', description = 'Used for each position in next year''s budget. When Human Resources holds your benefit plans, their flat cost for each person comes from there, and this percent is only used if you ask for both. Empty until the district sets it.' where key = 'position_benefit_rate';

revoke all on function _budget_account(text), _budget_open(text, text), recommend_budget_line(text, text, numeric, text), decide_budget_lines(text, jsonb), _benefit_plan_by(uuid, date), _position_costs(int), people_on_position_costs_asked(bigint), finance_on_position_costs(bigint), decide_position_proposal(text, boolean, text), close_position_proposal(text),
  _position_basis(text, int), _position_budget_lines(text, text, uuid), _position_line_how(boolean, int, numeric, numeric, numeric), _positions_preview(text, text, uuid, jsonb), _positions_mark(jsonb), look_at_positions_in_budget(text, text, text, jsonb, boolean), put_positions_in_budget(text, text, text, jsonb, text), take_positions_out_of_budget(text), budget_year_may() from public, anon, authenticated;
grant execute on function recommend_budget_line(text, text, numeric, text), decide_budget_lines(text, jsonb), decide_position_proposal(text, boolean, text), close_position_proposal(text), look_at_positions_in_budget(text, text, text, jsonb, boolean), put_positions_in_budget(text, text, text, jsonb, text), take_positions_out_of_budget(text), budget_year_may() to authenticated;
select _hand_functions_to_app();
