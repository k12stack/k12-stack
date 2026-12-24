-- 0617: benefits sign-up (docs/work-orders/2026-12-24-wages-raises-benefits.md). Human Resources sets a plan year, its plans and what each costs.
-- Employees choose on the website or their phone in the sign-up window, when they are hired, and after a change in their life. A second person
-- checks what they sent, and Payroll's deductions follow by themselves. What a life event allows, how long people have and the words they agree
-- to are the district's own, from its plan papers. A family member's Social Security number is never asked for or kept.
insert into authority_rules (org_id, action, role_min, note) select o.id, x.a, x.r, x.n from organizations o cross join (values
  ('people.benefits.set', 'Specialist', 'Set up a plan year, its plans and their prices'),
  ('people.benefits.open', 'Director', 'Open sign-up to employees, or close it; never prices you changed last'),
  ('people.benefits.check', 'Specialist', 'Accept or send back what an employee chose; never your own')) x(a, r, n)
 where not exists (select 1 from authority_rules y where y.org_id = o.id and y.action = x.a);

create table benefit_years (
  id uuid primary key default gen_random_uuid(), name text not null check (length(trim(name)) between 2 and 60), starts date not null, ends date not null, check (ends > starts and ends < starts + 400),
  sign_up_from date not null, sign_up_to date not null, check (sign_up_to >= sign_up_from),
  days_to_choose int not null check (days_to_choose between 1 and 366), new_hire_starts text not null default 'The first of the next month' check (new_hire_starts in ('The day they start', 'The first of the next month')),
  cover_ends text not null default 'The end of that month' check (cover_ends in ('The last day worked', 'The end of that month')), no_answer text not null default 'Keep what they have' check (no_answer in ('Keep what they have', 'No coverage')),
  words text, priced_by uuid[] not null default '{}', changed_by uuid references people(id) deferrable, changed_at timestamptz not null default now(), opened_by uuid references people(id) deferrable, opened_at timestamptz, kept_by uuid references people(id) deferrable, kept_at timestamptz);
comment on table benefit_years is 'A year of benefits: when it runs, when people sign up, and the words they agree to (0617).';
select _org_table('benefit_years');
create unique index benefit_years_starts on benefit_years (org_id, starts);
create table benefit_plans (
  id uuid primary key default gen_random_uuid(), year uuid not null references benefit_years(id) on delete cascade deferrable, kind text not null check (kind in ('Medical', 'Dental', 'Vision', 'Life insurance', 'Disability', 'Health savings', 'Flexible spending', 'Dependent care', 'Other')),
  name text not null check (length(trim(name)) between 2 and 80), carrier text, about text, code text, district_code text, offered_to text not null default 'Full time' check (offered_to in ('Full time', 'Everyone')),
  most_yearly numeric(10,2) check (most_yearly > 0), minimum_value boolean, self_insured boolean, follows uuid references benefit_plans(id) deferrable, taken_out_at timestamptz);
comment on table benefit_plans is 'A plan offered in a benefit year (0617). most_yearly is set when the employee picks the amount. minimum_value and self_insured are for the 1095-C.';
select _org_table('benefit_plans');
create unique index benefit_plans_name on benefit_plans (org_id, year, lower(name)) where taken_out_at is null;
create table benefit_prices (
  id bigserial primary key, plan uuid not null references benefit_plans(id) on delete cascade deferrable, covers text not null check (covers in ('Employee only', 'Employee and spouse', 'Employee and children', 'Employee and family')),
  total numeric(10,2) not null check (total >= 0), employee numeric(10,2) not null check (employee >= 0), check (employee <= total), unique (plan, covers));
comment on table benefit_prices is 'What a plan costs a month, and the employee''s part of it (0617).';
select _org_table('benefit_prices');
create table benefit_family (
  id uuid primary key default gen_random_uuid(), person uuid not null references people(id) on delete cascade deferrable, name text not null check (length(trim(name)) between 2 and 120), relation text not null check (relation in ('Spouse', 'Child')), born date not null,
  added_at timestamptz not null default now(), removed_at timestamptz, seen text, checked_by uuid references people(id) deferrable, checked_at timestamptz, asked jsonb);
comment on column benefit_family.asked is 'A correction the employee asked for to someone who is covered: the name and birth date, and why it was turned down (0617).';
comment on table benefit_family is 'Family members an employee covers (0617). A name, a birth date, and what paper Human Resources saw. No Social Security number and no copy of the paper.';
select _org_table('benefit_family');
create index benefit_family_person on benefit_family (person);
create table benefit_choices (
  id uuid primary key default gen_random_uuid(), person uuid not null references people(id) on delete cascade deferrable, year uuid not null references benefit_years(id) on delete cascade deferrable,
  why text not null check (why in ('Sign-up', 'New hire', 'Life event', 'Kept from before', 'From a file')), event text, event_on date, starts date not null,
  status text not null default 'Started' check (status in ('Started', 'Sent', 'Sent back', 'Accepted', 'Dropped')), signed_name text, signed_words text, sent_at timestamptz, decided_by uuid references people(id) deferrable, decided_at timestamptz, decided_why text, loaded_by uuid references people(id) deferrable, ended date, at timestamptz not null default clock_timestamp());
comment on table benefit_choices is 'Everything one person chose at one time (0617). Within a year, the one decided last is what they have from the day it starts. ended is set when they leave.';
select _org_table('benefit_choices');
create unique index benefit_choices_one on benefit_choices (person, year) where status in ('Started', 'Sent', 'Sent back');
create index benefit_choices_person on benefit_choices (person, starts);
create index benefit_choices_year on benefit_choices (year, status);
create table benefit_choice_lines (
  id bigserial primary key, choice uuid not null references benefit_choices(id) on delete cascade deferrable, kind text not null, plan uuid references benefit_plans(id) deferrable, covers text, family uuid[] not null default '{}', yearly numeric(10,2),
  employee numeric(10,2) not null default 0, district numeric(10,2) not null default 0, unique (choice, kind));
comment on table benefit_choice_lines is 'One kind of benefit in a choice: the plan and who is covered, or no plan when they turned it down (0617). Amounts are a month.';
select _org_table('benefit_choice_lines');
select _legal_hold_guard_on(t) from unnest(array['benefit_years', 'benefit_plans', 'benefit_prices', 'benefit_family', 'benefit_choices', 'benefit_choice_lines']::regclass[]) t;
do $$ declare t text; begin
  foreach t in array array['benefit_years', 'benefit_plans', 'benefit_prices', 'benefit_family', 'benefit_choices', 'benefit_choice_lines'] loop
    execute format('create policy hr_reads on %I for select to authenticated using ((select hr_staff()))', t);
    execute format('create policy superintendent_reads on %I for select to authenticated using ((select reads_all()))', t);
  end loop;
end $$;

-- ---------------------------------------------------------------- setting up a year
create function save_benefit_year(p_id uuid, p_name text, p_starts date, p_ends date, p_from date, p_to date, p_days int, p_new_hire text default 'The first of the next month', p_cover_ends text default 'The end of that month', p_no_answer text default 'Keep what they have', p_words text default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('people.benefits.set', 'human_resources'); y benefit_years; id_ uuid;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if p_id is not null then
    select * into y from benefit_years where id = p_id and org_id = current_org() for update;
    if y.id is null then return refuse('people.benefits.set', 'That plan year is not on file any more. Open Benefits again.'); end if;
    if y.opened_at is not null and (p_starts, p_ends, p_words) is distinct from (y.starts, y.ends, y.words) then return refuse('people.benefits.set', 'People have already agreed to these words and dates. Change when sign-up ends, or start another year.', y.name); end if;
  end if;
  if length(trim(coalesce(p_name, ''))) < 2 or p_starts is null or p_ends is null or p_from is null or p_to is null then return refuse('people.benefits.set', 'A plan year needs a name, the days it starts and ends, and the days sign-up runs. Fill in what is missing and save again.'); end if;
  if p_ends <= p_starts or p_ends >= p_starts + 400 or p_to < p_from then return refuse('people.benefits.set', 'Those dates are out of order, or the year is longer than a year. Check when it starts and ends and when sign-up runs.'); end if;
  if coalesce(p_days, 0) not between 1 and 366 then return refuse('people.benefits.set', 'Say how many days a new employee has to choose, and anyone after a change in their life. Your plan papers give the number.'); end if;
  if exists (select 1 from benefit_years where org_id = current_org() and id is distinct from p_id and starts <= p_ends and ends >= p_starts) then return refuse('people.benefits.set', 'Another plan year already covers some of those days. Two can''t run at once, so change the dates.'); end if;
  if p_id is null then
    insert into benefit_years (name, starts, ends, sign_up_from, sign_up_to, days_to_choose, new_hire_starts, cover_ends, no_answer, words, changed_by, priced_by)
      values (trim(p_name), p_starts, p_ends, p_from, p_to, p_days, coalesce(p_new_hire, 'The first of the next month'), coalesce(p_cover_ends, 'The end of that month'), coalesce(p_no_answer, 'Keep what they have'), nullif(trim(p_words), ''), current_person_id(), array[current_person_id()]) returning id into id_;
    -- Last year's plans come along at last year's prices, so only what changed is typed
    with last_ as (select id from benefit_years where org_id = current_org() and ends < p_starts order by ends desc limit 1),
      p as (insert into benefit_plans (year, kind, name, carrier, about, code, district_code, offered_to, most_yearly, minimum_value, self_insured, follows)
              select id_, kind, name, carrier, about, code, district_code, offered_to, most_yearly, minimum_value, self_insured, id from benefit_plans where year = (select id from last_) and taken_out_at is null returning id, follows)
    insert into benefit_prices (plan, covers, total, employee) select p.id, b.covers, b.total, b.employee from p join benefit_prices b on b.plan = p.follows order by b.id;
  else
    update benefit_years set name = trim(p_name), starts = p_starts, ends = p_ends, sign_up_from = p_from, sign_up_to = p_to, days_to_choose = p_days, new_hire_starts = coalesce(p_new_hire, new_hire_starts), cover_ends = coalesce(p_cover_ends, cover_ends),
      no_answer = coalesce(p_no_answer, no_answer), words = nullif(trim(p_words), ''), changed_by = current_person_id(), changed_at = now() where id = p_id returning id into id_;
  end if;
  return a || jsonb_build_object('id', id_);
end $$;

create function _benefit_year_open(p_year uuid, out a jsonb, out y benefit_years) language plpgsql security definer set search_path = public as $$
begin
  a := authorize('people.benefits.set', 'human_resources');
  if not (a ->> 'allowed')::boolean then return; end if;
  select * into y from benefit_years where id = p_year and org_id = current_org() for update;
  if y.id is null then a := refuse('people.benefits.set', 'That plan year is not on file any more. Open Benefits again.');
  elsif y.opened_at is not null then a := refuse('people.benefits.set', 'Sign-up is open, and people are choosing at these prices. A plan or a price can''t change now.', y.name); end if;
end $$;
-- p_prices: {"Employee only": {"total": 612, "employee": 140}, ...}
create function save_benefit_plan(p_id uuid, p_year uuid, p jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare e record; id_ uuid; k text; v jsonb; bad text; n int := 0; own boolean := nullif(p ->> 'most_yearly', '') is not null;
begin
  if p_id is not null then select year into p_year from benefit_plans where id = p_id and org_id = current_org(); end if;
  select * into e from _benefit_year_open(p_year);
  if not (e.a ->> 'allowed')::boolean then return e.a; end if;
  if coalesce(p ->> 'kind', '') not in ('Medical', 'Dental', 'Vision', 'Life insurance', 'Disability', 'Health savings', 'Flexible spending', 'Dependent care', 'Other') or length(trim(coalesce(p ->> 'name', ''))) < 2 then return refuse('people.benefits.set', 'A plan needs a kind and the name people know it by. Fill them in and save again.'); end if;
  if own and (p ->> 'most_yearly')::numeric <= 0 then return refuse('people.benefits.set', 'The most a person can set aside has to be more than zero. Leave it empty if the plan has set prices.', p ->> 'name'); end if;
  for k, v in select * from jsonb_each(coalesce(p -> 'prices', '{}')) loop
    continue when nullif(v ->> 'total', '') is null and nullif(v ->> 'employee', '') is null;
    if nullif(v ->> 'employee', '') is null then bad := format('%s has a full cost and no employee part. Put 0 if the district pays all of it.', k);
    elsif least((v ->> 'employee')::numeric, coalesce(nullif(v ->> 'total', '')::numeric, (v ->> 'employee')::numeric)) < 0 or (v ->> 'employee')::numeric > coalesce(nullif(v ->> 'total', '')::numeric, (v ->> 'employee')::numeric) then bad := format('%s: the employee''s part can''t be more than the full cost, and neither is below zero.', k); end if;
    n := n + 1;
  end loop;
  if bad is not null then return refuse('people.benefits.set', bad || ' Nothing was saved.', p ->> 'name'); end if;
  if n = 0 and not own then return refuse('people.benefits.set', 'The plan has no price yet. Give at least one, or say the most a person can set aside in a year.', p ->> 'name'); end if;
  if n > 0 and own then return refuse('people.benefits.set', 'A plan has set prices, or each person picks an amount. It can''t have both, so clear one of them.', p ->> 'name'); end if;
  begin
    if p_id is null then
      insert into benefit_plans (year, kind, name, carrier, about, code, district_code, offered_to, most_yearly, minimum_value, self_insured)
        values (p_year, p ->> 'kind', trim(p ->> 'name'), nullif(trim(p ->> 'carrier'), ''), nullif(trim(p ->> 'about'), ''), nullif(upper(trim(p ->> 'code')), ''), nullif(upper(trim(p ->> 'district_code')), ''), coalesce(nullif(p ->> 'offered_to', ''), 'Full time'), nullif(p ->> 'most_yearly', '')::numeric, (p ->> 'minimum_value')::boolean, (p ->> 'self_insured')::boolean) returning id into id_;
    else
      update benefit_plans set kind = p ->> 'kind', name = trim(p ->> 'name'), carrier = nullif(trim(p ->> 'carrier'), ''), about = nullif(trim(p ->> 'about'), ''), code = nullif(upper(trim(p ->> 'code')), ''), district_code = nullif(upper(trim(p ->> 'district_code')), ''),
        offered_to = coalesce(nullif(p ->> 'offered_to', ''), offered_to), most_yearly = nullif(p ->> 'most_yearly', '')::numeric, minimum_value = (p ->> 'minimum_value')::boolean, self_insured = (p ->> 'self_insured')::boolean where id = p_id and taken_out_at is null returning id into id_;
      if id_ is null then return refuse('people.benefits.set', 'That plan was taken out. Add it again if you offer it after all.'); end if;
    end if;
  exception when unique_violation then return refuse('people.benefits.set', 'A plan by that name is in this year already. Give this one another name.', p ->> 'name'); end;
  delete from benefit_prices where plan = id_;
  insert into benefit_prices (plan, covers, total, employee) select id_, x.key, coalesce(nullif(x.value ->> 'total', '')::numeric, (x.value ->> 'employee')::numeric), (x.value ->> 'employee')::numeric from jsonb_each(coalesce(p -> 'prices', '{}')) x where nullif(x.value ->> 'employee', '') is not null order by array_position(array['Employee only', 'Employee and spouse', 'Employee and children', 'Employee and family'], x.key);
  update benefit_years set changed_by = current_person_id(), changed_at = now(), priced_by = array_remove(priced_by, current_person_id()) || current_person_id() where id = p_year;
  return e.a || jsonb_build_object('id', id_);
end $$;
create function take_out_benefit_plan(p_id uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare e record;
begin
  select * into e from _benefit_year_open((select year from benefit_plans where id = p_id and org_id = current_org()));
  if not (e.a ->> 'allowed')::boolean then return e.a; end if;
  update benefit_plans set taken_out_at = now() where id = p_id and taken_out_at is null;
  update benefit_years set changed_by = current_person_id(), changed_at = now(), priced_by = array_remove(priced_by, current_person_id()) || current_person_id() where id = (e.y).id;
  return e.a;
end $$;
create function open_benefit_year(p_id uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('people.benefits.open', 'human_resources'); y benefit_years; bad text;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into y from benefit_years where id = p_id and org_id = current_org() for update;
  if y.id is null or y.opened_at is not null then return refuse('people.benefits.open', 'That year is open already, or it is not on file any more. Open Benefits again.'); end if;
  if current_person_id() = any (y.priced_by || y.changed_by) then return refuse('people.benefits.open', 'You set up or changed some of these plans, so someone else opens them. They check the prices against the plan papers first.', y.name); end if;
  if y.words is null then return refuse('people.benefits.open', 'There are no words for people to agree to. Add them to the plan year, because a deduction needs the person''s own yes.', y.name); end if;
  select string_agg(name, ', ' order by name) into bad from benefit_plans p where p.year = p_id and p.taken_out_at is null and p.code is null and (p.most_yearly is not null or exists (select 1 from benefit_prices b where b.plan = p.id and b.employee > 0));
  if bad is not null then return refuse('people.benefits.open', format('These plans cost employees something and have no deduction code: %s. Payroll gives the code, and nothing can be taken from a check without it.', bad), y.name); end if;
  if not exists (select 1 from benefit_plans where year = p_id and taken_out_at is null) then return refuse('people.benefits.open', 'The year has no plans in it yet. Add them, then open it.', y.name); end if;
  update benefit_years set opened_by = current_person_id(), opened_at = now() where id = p_id;
  return a;
end $$;

-- ---------------------------------------------------------------- what a person has, and when they may choose
create function _benefit_start(y benefit_years, p_hired date) returns date language sql immutable set search_path = public as $$
  select greatest(y.starts, case y.new_hire_starts when 'The day they start' then p_hired else (date_trunc('month', p_hired) + interval '1 month')::date end) $$;
-- What each accepted choice covers, and when. Each one holds every kind, so within a year the one decided last wins from the day it starts.
create function _benefit_spans(p_person uuid default null) returns table (person uuid, choice uuid, year uuid, first_ date, last_ date) language sql stable security definer set search_path = public as $$
  select q.person, q.id, q.year, q.starts, q.e from (
    select c.person, c.id, c.year, c.starts, least(y.ends, c.ended, min(c.starts) over (partition by c.person, c.year order by c.decided_at desc, c.at desc, c.id rows between unbounded preceding and 1 preceding) - 1) as e
      from (select * from benefit_choices where org_id = current_org() and p_person is null union all select * from benefit_choices where person = p_person) c join benefit_years y on y.id = c.year where c.status = 'Accepted') q where q.e >= q.starts $$;
create function _benefits_on(p_person uuid, p_day date) returns uuid language sql stable security definer set search_path = public as $$
  select choice from _benefit_spans(p_person) where p_day between first_ and last_ limit 1 $$;
-- The plans someone may have: what is offered to people like them, and what they already have this year
create function _benefit_offered(p_person uuid, p_year uuid) returns setof benefit_plans language sql stable security definer set search_path = public as $$
  select p.* from benefit_plans p join hr_employees h on h.person = p_person and h.status <> 'Terminated' where p.year = p_year and p.taken_out_at is null
     and (p.offered_to = 'Everyone' or h.employment_type = 'Full time' or exists (select 1 from _benefit_spans(p_person) s join benefit_choice_lines l on l.choice = s.choice and l.plan = p.id where s.year = p_year and s.last_ >= current_date)) $$;
create function _months_in(p_from date, p_to date) returns int language sql immutable set search_path = public as $$
  select greatest(0, (extract(year from p_to + 1) * 12 + extract(month from p_to + 1) - extract(year from p_from) * 12 - extract(month from p_from))::int) $$;
-- A yearly amount is spread over the months left, less what earlier choices this year already set aside
create function _benefit_set_aside(p_choice uuid, p_kind text) returns numeric language sql stable security definer set search_path = public as $$
  select coalesce(sum(l.employee * _months_in(s.first_, least(s.last_, c.starts - 1))), 0) from benefit_choices c join _benefit_spans(c.person) s on s.year = c.year and s.choice <> c.id and s.first_ < c.starts
    join benefit_choice_lines l on l.choice = s.choice and l.kind = p_kind and l.yearly is not null where c.id = p_choice $$;
create function _benefit_spread(p_choice uuid) returns void language sql security definer set search_path = public as $$
  update benefit_choice_lines l set employee = greatest(0, round((l.yearly - _benefit_set_aside(l.choice, l.kind)) / greatest(1, _months_in(c.starts, y.ends)), 2))
    from benefit_choices c join benefit_years y on y.id = c.year where c.id = p_choice and l.choice = c.id and l.yearly is not null $$;
-- Something sent back can always be sent again for this long, even when sign-up has ended
create function _benefit_answer_by(c benefit_choices) returns date language sql stable set search_path = public as $$ select case when c.status = 'Sent back' then (c.decided_at at time zone _tz())::date + 14 end $$;
create function _benefit_windows(p_person uuid) returns table (year uuid, why text, starts date, until date, choice uuid) language sql stable security definer set search_path = public as $$
  with h as (select * from hr_employees where person = p_person and status <> 'Terminated'),
    y as (select b.* from benefit_years b where b.org_id = current_org() and b.opened_at is not null and b.ends >= current_date),
    o as (select c.* from benefit_choices c where c.person = p_person and c.status in ('Started', 'Sent', 'Sent back'))
  select y.id, coalesce(o.why, w.why), coalesce(o.starts, w.starts), greatest(case when o.why = 'Life event' then o.event_on + y.days_to_choose else w.until end, _benefit_answer_by(o.*::benefit_choices)), o.id from y cross join h left join o on o.year = y.id
    left join lateral (select 'Sign-up' as why, _benefit_start(y, h.hire_date) as starts, y.sign_up_to as until where current_date between y.sign_up_from and y.sign_up_to
        union all select 'New hire', _benefit_start(y, h.hire_date), h.hire_date + y.days_to_choose where current_date <= h.hire_date + y.days_to_choose and _benefit_start(y, h.hire_date) between y.starts and y.ends and not exists (select 1 from benefit_choices c where c.person = p_person and c.year = y.id and c.status = 'Accepted' and c.ended is null) order by 1 desc limit 1) w on true
   where (w.why is not null or o.id is not null) and exists (select 1 from _benefit_offered(p_person, y.id)) $$;
-- Copies what someone has into another choice: the same plan, or the one that follows it, at today's price
create function _benefit_carry(p_from uuid, p_to uuid) returns void language sql security definer set search_path = public as $$
  insert into benefit_choice_lines (choice, kind, plan, covers, family, yearly, employee, district)
    select t.id, q.kind, q.id, case when q.most_yearly is null then l.covers end, l.family, l.yearly, coalesce(b.employee, round(l.yearly / 12, 2), 0), coalesce(b.total - b.employee, 0)
      from benefit_choices t join benefit_choice_lines l on l.choice = p_from cross join lateral _benefit_offered(t.person, t.year) q left join benefit_prices b on b.plan = q.id and b.covers = l.covers
     where t.id = p_to and (q.id = l.plan or q.follows = l.plan) and (b.id is not null or (q.most_yearly is not null and l.yearly <= q.most_yearly)) and not exists (select 1 from benefit_family f where f.id = any (l.family) and f.removed_at is not null)
  on conflict (choice, kind) do nothing ;
  -- What they turned down stays turned down within the same year. A new year asks again.
  insert into benefit_choice_lines (choice, kind) select t.id, l.kind from benefit_choices t join benefit_choices c on c.id = p_from and c.year = t.year join benefit_choice_lines l on l.choice = c.id and l.plan is null where t.id = p_to on conflict (choice, kind) do nothing;
  select _benefit_spread(p_to) $$;
create function _benefit_draft(p_person uuid, p_year uuid, out id uuid, out no text) language plpgsql security definer set search_path = public as $$
declare w record; from_ uuid;
begin
  select * into w from _benefit_windows(p_person) x where x.year = p_year;
  if w.year is null then no := 'You can''t choose for that year right now. Sign-up opens once a year, when you are hired, and after a change in your life.'; return; end if;
  if w.until < current_date then no := format('The time to choose ended %s. Ask Human Resources what you can still do.', _gc_day(w.until)); return; end if;
  if w.choice is not null then
    id := w.choice;
    if (select status from benefit_choices c where c.id = w.choice) = 'Sent' then update benefit_choices c set status = 'Started', sent_at = null, signed_name = null where c.id = w.choice; end if;
    return;
  end if;
  insert into benefit_choices (person, year, why, starts) values (p_person, p_year, w.why, w.starts) returning benefit_choices.id into id;
  from_ := coalesce(_benefits_on(p_person, w.starts - 1), _benefits_on(p_person, w.starts));
  if from_ is not null then perform _benefit_carry(from_, id); end if;
end $$;

create function _family_covered(p_person uuid, p_id uuid) returns boolean language sql stable security definer set search_path = public as $$
  select exists (select 1 from _benefit_spans(p_person) s join benefit_choice_lines l on l.choice = s.choice and p_id = any (l.family) where s.last_ >= current_date) $$;
create function save_my_family(p_id uuid, p_name text, p_relation text, p_born date) returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); id_ uuid;
begin
  if not exists (select 1 from hr_employees where person = me and status <> 'Terminated') then return refuse('people.benefits.mine', 'Only someone who works here keeps a list of family members. Ask Human Resources if that is a mistake.'); end if;
  if length(trim(coalesce(p_name, ''))) < 2 or coalesce(p_relation, '') not in ('Spouse', 'Child') or p_born is null or p_born > current_date or p_born < date '1900-01-01' then return refuse('people.benefits.mine', 'Give their name, whether they are your spouse or your child, and their birth date. Check the date if it was turned down.'); end if;
  if _long_number(p_name) then return refuse('people.benefits.mine', 'That name has a long number in it. Leave Social Security numbers out, because this list never holds one.'); end if;
  if p_relation = 'Spouse' and exists (select 1 from benefit_family where person = me and relation = 'Spouse' and removed_at is null and id is distinct from p_id) then return refuse('people.benefits.mine', 'Your spouse is on the list already. Take that name off first if it changed.'); end if;
  if p_id is null then insert into benefit_family (person, name, relation, born) values (me, trim(p_name), p_relation, p_born) returning id into id_;
  elsif exists (select 1 from benefit_family where id = p_id and person = me and checked_at is not null) and _family_covered(me, p_id) then
    -- Someone who is covered was checked against a paper, so a correction is checked against one too
    if exists (select 1 from benefit_family where id = p_id and relation <> p_relation) then return refuse('people.benefits.mine', 'They are covered as your spouse or your child, so that can''t change here. Add the other person as a new name, and tell Human Resources what changed.'); end if;
    update benefit_family set asked = jsonb_build_object('name', trim(p_name), 'born', p_born) where id = p_id and (name, born) is distinct from (trim(p_name), p_born) returning id into id_;
    return jsonb_build_object('allowed', true, 'id', p_id, 'say', case when id_ is null then 'Nothing was different.' else 'Sent to Human Resources. They look at a paper before it changes.' end);
  else update benefit_family set name = trim(p_name), relation = p_relation, born = p_born, checked_at = null, checked_by = null, seen = null where id = p_id and person = me and removed_at is null returning id into id_; end if;
  return jsonb_build_object('allowed', id_ is not null, 'id', id_, 'reason', case when id_ is null then 'That name isn''t on your list any more.' end);
end $$;
create function take_off_my_family(p_id uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id();
begin
  if _family_covered(me, p_id) or exists (select 1 from benefit_choice_lines l join benefit_choices c on c.id = l.choice where c.person = me and p_id = any (l.family) and c.status in ('Started', 'Sent', 'Sent back')) then return refuse('people.benefits.mine', 'They are covered by something you have or are choosing now. Change who that plan covers first.'); end if;
  update benefit_family set removed_at = now() where id = p_id and person = me and removed_at is null;
  return jsonb_build_object('allowed', found, 'reason', case when not found then 'That name isn''t on your list any more.' end);
end $$;

create function check_family_change(p_id uuid, p_yes boolean, p_seen text default null, p_why text default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; f benefit_family;
begin
  select * into f from benefit_family where id = p_id and org_id = current_org() and asked is not null and not asked ? 'no' for update;
  a := authorize('people.benefits.check', 'human_resources', null, array[f.person]);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if f.id is null then return refuse('people.benefits.check', 'That correction was changed or answered already. Open Benefits again.'); end if;
  if _long_number(p_seen) then return refuse('people.benefits.check', 'That has a long number in it. Say what kind of paper you saw and leave its number out.'); end if;
  if p_yes then
    if length(trim(coalesce(p_seen, ''))) < 3 then return refuse('people.benefits.check', 'Say what paper shows it, like a birth certificate. If they have not brought one, leave it as it is and say why.'); end if;
    update benefit_family set name = asked ->> 'name', born = (asked ->> 'born')::date, seen = trim(p_seen), checked_by = current_person_id(), checked_at = now(), asked = null where id = p_id;
  else
    if length(trim(coalesce(p_why, ''))) < 3 then return refuse('people.benefits.check', 'Say what they need to bring or fix. They see your words on their own screen.'); end if;
    update benefit_family set asked = asked || jsonb_build_object('no', trim(p_why)) where id = p_id;
  end if;
  return a;
end $$;

create function start_my_life_event(p_event text, p_on date) returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); y benefit_years; s date; id_ uuid; from_ uuid;
begin
  if not exists (select 1 from hr_employees where person = me and status <> 'Terminated') then return refuse('people.benefits.mine', 'Only someone who works here can change benefits. Ask Human Resources if that is a mistake.'); end if;
  if length(trim(coalesce(p_event, ''))) < 3 or p_on is null or p_on > current_date + 60 then return refuse('people.benefits.mine', 'Say what changed and the day it happened. If it is more than 60 days away, come back closer to it.'); end if;
  -- A new child is covered from the day they arrive. Anything else starts the first of the month after.
  s := case when p_event = 'Birth or adoption' then p_on else (date_trunc('month', greatest(p_on, current_date)) + interval '1 month')::date end;
  select * into y from benefit_years where org_id = current_org() and opened_at is not null and s between starts and ends;
  if y.id is null then return refuse('people.benefits.mine', 'No plan year is set up for that day yet. Ask Human Resources, and tell them what changed.'); end if;
  if current_date > p_on + y.days_to_choose then return refuse('people.benefits.mine', format('You had %s days after it happened. Ask Human Resources whether anything can still be done, or wait for the next sign-up.', y.days_to_choose)); end if;
  if exists (select 1 from benefit_choices where person = me and year = y.id and status in ('Started', 'Sent', 'Sent back')) then return refuse('people.benefits.mine', 'You have choices for that year in progress already. Finish them, or drop them first.'); end if;
  insert into benefit_choices (person, year, why, event, event_on, starts) values (me, y.id, 'Life event', trim(p_event), p_on, s) returning id into id_;
  from_ := _benefits_on(me, y.ends);   -- the newest, so a change that is still to come is not lost
  if from_ is not null then perform _benefit_carry(from_, id_); end if;
  return jsonb_build_object('allowed', true, 'id', id_);
end $$;
create function drop_my_choices(p_id uuid) returns jsonb language plpgsql security definer set search_path = public as $$
begin
  update benefit_choices set status = 'Dropped' where id = p_id and person = current_person_id() and status in ('Started', 'Sent', 'Sent back');
  return jsonb_build_object('allowed', found, 'reason', case when not found then 'Those choices are already accepted, or gone.' end);
end $$;

-- Who a level covers comes from the family list. p_leave names anyone on it to leave out.
create function _benefit_pick(p_choice uuid, p_kind text, p_plan text, p_covers text, p_leave uuid[], p_yearly numeric) returns text language plpgsql security definer set search_path = public as $$
declare c benefit_choices; p benefit_plans; b benefit_prices; f uuid[] := '{}'; sp int; ch int;
begin
  select * into c from benefit_choices where id = p_choice;
  if p_plan = 'none' then
    insert into benefit_choice_lines (choice, kind) values (p_choice, p_kind) on conflict (choice, kind) do update set plan = null, covers = null, family = '{}', yearly = null, employee = 0, district = 0;
    return null;
  end if;
  begin select * into p from _benefit_offered(c.person, c.year) x where x.id = p_plan::uuid and x.kind = p_kind; exception when invalid_text_representation then null; end;
  if p.id is null then return 'That plan isn''t offered to you this year. Choose one from the list.'; end if;
  if p.most_yearly is not null then
    if coalesce(p_yearly, 0) <= 0 or p_yearly > p.most_yearly then return format('Say how much to set aside for the year, up to %s. The amount comes out a little from each check.', _sc_money(p.most_yearly)); end if;
    if p_yearly < _benefit_set_aside(p_choice, p_kind) then return format('%s of this year''s amount came from your pay already. Choose at least that much, or say no, thank you.', _sc_money(_benefit_set_aside(p_choice, p_kind))); end if;
    insert into benefit_choice_lines (choice, kind, plan, yearly) values (p_choice, p_kind, p.id, p_yearly) on conflict (choice, kind) do update set plan = excluded.plan, covers = null, family = '{}', yearly = excluded.yearly, district = 0;
    perform _benefit_spread(p_choice);
    return null;
  end if;
  select * into b from benefit_prices where plan = p.id and covers = p_covers;
  if b.id is null then return 'Choose who the plan covers. Each choice on the list shows its price.'; end if;
  if p_covers <> 'Employee only' then
    select coalesce(array_agg(x.id order by x.added_at), '{}'), count(*) filter (where relation = 'Spouse'), count(*) filter (where relation = 'Child') into f, sp, ch from benefit_family x
     where x.person = c.person and x.removed_at is null and x.id <> all (coalesce(p_leave, '{}')) and (p_covers = 'Employee and family' or relation = case p_covers when 'Employee and spouse' then 'Spouse' else 'Child' end);
    if (p_covers in ('Employee and spouse', 'Employee and family') and sp = 0) or (p_covers in ('Employee and children', 'Employee and family') and ch = 0) then return format('%s needs %s on your family list. Add them first, then choose it again.', p_covers, case p_covers when 'Employee and spouse' then 'your spouse' when 'Employee and children' then 'a child' else 'your spouse and a child' end); end if;
  end if;
  insert into benefit_choice_lines (choice, kind, plan, covers, family, employee, district) values (p_choice, p_kind, p.id, p_covers, f, b.employee, b.total - b.employee)
    on conflict (choice, kind) do update set plan = excluded.plan, covers = excluded.covers, family = excluded.family, yearly = null, employee = excluded.employee, district = excluded.district;
  return null;
end $$;
create function choose_my_benefit(p_year uuid, p_kind text, p_plan text, p_covers text default null, p_leave uuid[] default null, p_yearly numeric default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare d record; why text;
begin
  select * into d from _benefit_draft(current_person_id(), p_year);
  why := coalesce(d.no, _benefit_pick(d.id, p_kind, p_plan, p_covers, p_leave, p_yearly));
  if why is not null then return refuse('people.benefits.mine', why); end if;
  return jsonb_build_object('allowed', true, 'id', d.id);
end $$;
create function send_my_benefits(p_id uuid, p_name text) returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); c benefit_choices; y benefit_years; w record; bad text;
begin
  select * into c from benefit_choices where id = p_id and person = me and status in ('Started', 'Sent back') for update;
  if c.id is null then return refuse('people.benefits.mine', 'There is nothing of yours to send here. Open My benefits again to see where it stands.'); end if;
  select * into y from benefit_years where id = c.year; select * into w from _benefit_windows(me) x where x.choice = p_id;
  if w.until is null or w.until < current_date then return refuse('people.benefits.mine', 'The time to choose has ended. Ask Human Resources what you can still do.'); end if;
  select string_agg(distinct p.kind, ', ') into bad from _benefit_offered(me, c.year) p where not exists (select 1 from benefit_choice_lines l where l.choice = p_id and l.kind = p.kind);
  if bad is not null then return refuse('people.benefits.mine', format('Still to choose: %s. Pick a plan or turn it down, so nothing is left out by mistake.', bad)); end if;
  if lower(regexp_replace(trim(coalesce(p_name, '')), '\s+', ' ', 'g')) <> lower(trim(regexp_replace((select full_name from people where id = me), '\s*\((synthetic|demo)\)', '', 'g'))) then return refuse('people.benefits.mine', 'Type your full name the way it shows on your profile. That is how you agree to it.'); end if;
  -- A change that is not a new child starts after it is sent, so one that sat for a month moves to the next first
  update benefit_choices set starts = case when why = 'Life event' and event <> 'Birth or adoption' and starts <= current_date then (date_trunc('month', current_date) + interval '1 month')::date else starts end, status = 'Sent', sent_at = now(), signed_name = trim(p_name), signed_words = y.words, decided_why = null, decided_by = null, decided_at = null where id = p_id;
  perform _benefit_spread(p_id);
  perform write_audit('people.benefits.mine', 'Allowed', p_id::text);
  return jsonb_build_object('allowed', true);
end $$;

-- ---------------------------------------------------------------- the second person, and what Payroll is told
-- Each person's whole timeline goes along, so Payroll never has to put changes together in the order they happened
create function _publish_benefits(p_people uuid[]) returns void language plpgsql security definer set search_path = public as $$
begin
  perform _publish('people.benefits.accepted', jsonb_build_object(
    'codes', (select coalesce(jsonb_agg(distinct k), '[]') from benefit_plans p, unnest(array[p.code, p.district_code]) k where p.org_id = current_org() and k is not null),
    'people', (select coalesce(jsonb_agg(jsonb_build_object('person', q.person, 'spans', q.spans)), '[]') from (
      select s.person, jsonb_agg(jsonb_build_object('from', s.first_, 'to', s.last_, 'lines', (select coalesce(jsonb_agg(jsonb_build_object('code', z.k, 'monthly', z.m)), '[]') from (select k.k, sum(k.m) m from benefit_choice_lines l join benefit_plans p on p.id = l.plan, lateral (values (p.code, l.employee), (p.district_code, l.district)) k(k, m) where l.choice = s.choice and k.k is not null and k.m > 0 group by 1) z)) order by s.first_) as spans
        from unnest(p_people) u cross join lateral _benefit_spans(u) s group by 1) q)), null);
end $$;
-- When someone leaves, what they have ends on the day the plan year says, and anything half chosen is dropped. Being hired again starts fresh.
create function _benefits_leaving() returns trigger language plpgsql security definer set search_path = public as $$
declare n int;
begin
  if new.last_day is null or not exists (select 1 from benefit_choices where person = new.person) then return null; end if;
  update benefit_choices set status = 'Dropped' where person = new.person and status in ('Started', 'Sent', 'Sent back');
  update benefit_choices c set ended = least(c.ended, case y.cover_ends when 'The last day worked' then new.last_day else (date_trunc('month', new.last_day) + interval '1 month')::date - 1 end) from benefit_years y
   where y.id = c.year and c.person = new.person and c.status = 'Accepted' and y.ends >= new.last_day;
  get diagnostics n = row_count;
  if n > 0 then perform _publish_benefits(array[new.person]); end if;
  return null;
end $$;
create trigger benefits_leaving after update of status on hr_employees for each row when (new.status = 'Terminated' and old.status <> 'Terminated') execute function _benefits_leaving();
create function check_benefits(p_id uuid, p_yes boolean, p_starts date default null, p_seen text default null, p_why text default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; c benefit_choices; y benefit_years; new_ text; f uuid[];
begin
  select * into c from benefit_choices where id = p_id and org_id = current_org() and status = 'Sent' for update;
  a := authorize('people.benefits.check', 'human_resources', null, array[c.person]);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if c.id is null then return refuse('people.benefits.check', 'Those choices were changed or answered already. Open Benefits again.'); end if;
  if p_yes and c.loaded_by = current_person_id() then return refuse('people.benefits.check', 'You loaded these from a file, so someone else accepts them. That way a second person looks before pay changes.'); end if;
  if p_yes and not exists (select 1 from hr_employees where person = c.person and status <> 'Terminated') then return refuse('people.benefits.check', 'They don''t work here any more, so there is nothing to accept. Send it back if it is still showing.'); end if;
  if not p_yes then
    if length(trim(coalesce(p_why, ''))) < 3 then return refuse('people.benefits.check', 'Say what they need to fix or bring. They see your words on their own screen.'); end if;
    update benefit_choices set status = 'Sent back', decided_why = trim(p_why), decided_by = current_person_id(), decided_at = now() where id = p_id;
    return a;
  end if;
  select * into y from benefit_years where id = c.year;
  p_starts := coalesce(p_starts, c.starts);
  if p_starts not between y.starts and y.ends then return refuse('people.benefits.check', format('%s runs from %s to %s, so this has to start inside it. Check the day.', y.name, _gc_day(y.starts), _gc_day(y.ends))); end if;
  select array_agg(x.id), string_agg(x.name, ', ' order by x.name) into f, new_ from benefit_family x where x.checked_at is null and x.id in (select unnest(l.family) from benefit_choice_lines l where l.choice = p_id);
  if f is not null and length(trim(coalesce(p_seen, ''))) < 3 then return refuse('people.benefits.check', format('No one has checked a paper for %s yet. Say what you saw, like a birth certificate, or send it back and ask for one.', new_)); end if;
  if _long_number(p_seen) then return refuse('people.benefits.check', 'That has a long number in it. Say what kind of paper you saw and leave its number out.'); end if;
  update benefit_family set seen = trim(p_seen), checked_by = current_person_id(), checked_at = now() where id = any (f);
  update benefit_choices set starts = p_starts where id = p_id and starts <> p_starts;
  perform _benefit_spread(p_id);
  update benefit_choices set status = 'Accepted', decided_by = current_person_id(), decided_at = clock_timestamp(), decided_why = nullif(trim(p_why), '') where id = p_id;
  perform _publish_benefits(array[c.person]);
  return a;
end $$;
-- Everyone whose choices need no paper, in one go. Life events, and anyone who covers someone new, are looked at one by one.
create function accept_plain_benefits(p_year uuid) returns jsonb language plpgsql security definer set search_path = public set statement_timeout = '60s' as $$
declare a jsonb := authorize('people.benefits.check', 'human_resources'); ids uuid[]; left_ int;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select array_agg(c.id) into ids from benefit_choices c where c.year = p_year and c.org_id = current_org() and c.status = 'Sent' and c.why <> 'Life event' and c.person <> current_person_id() and c.loaded_by is distinct from current_person_id()
    and not exists (select 1 from benefit_choice_lines l join benefit_family f on f.id = any (l.family) and f.checked_at is null where l.choice = c.id);
  if ids is null then return refuse('people.benefits.check', 'None of the ones waiting can be accepted together. Each needs a paper, follows a change in someone''s life, is your own, or came from a file you loaded.'); end if;
  perform _benefit_spread(l.choice) from (select distinct choice from benefit_choice_lines where choice = any (ids) and yearly is not null) l;
  update benefit_choices set status = 'Accepted', decided_by = current_person_id(), decided_at = clock_timestamp() where id = any (ids);
  perform _publish_benefits(array(select person from benefit_choices where id = any (ids)));
  select count(*) into left_ from benefit_choices where year = p_year and status = 'Sent';
  return a || jsonb_build_object('n', cardinality(ids), 'say', format('%s accepted.%s', _n_words(cardinality(ids), 'person''s choices', 'people''s choices'), case when left_ > 0 then format(' %s still need a look.', left_) else '' end));
end $$;
create function close_benefit_sign_up(p_id uuid) returns jsonb language plpgsql security definer set search_path = public set statement_timeout = '90s' as $$
declare a jsonb := authorize('people.benefits.open', 'human_resources'); y benefit_years; ids uuid[]; none_ int; x record;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into y from benefit_years where id = p_id and org_id = current_org() for update;
  if y.id is null or y.opened_at is null then return refuse('people.benefits.open', 'Sign-up for that year never opened. There is nothing to close.'); end if;
  if y.sign_up_to >= current_date then return refuse('people.benefits.open', format('Sign-up runs through %s, so people can still choose. Change that date first if it ended early.', _gc_day(y.sign_up_to)), y.name); end if;
  -- Sent back, and the days to send it again ran out: they didn't answer
  update benefit_choices c set status = 'Dropped' where c.year = p_id and c.status = 'Sent back' and c.why <> 'Life event' and _benefit_answer_by(c) < current_date;
  if y.no_answer = 'Keep what they have' then
    create temp table bk_ on commit drop as
      select gen_random_uuid() as id, h.person, _benefits_on(h.person, y.starts - 1) as had, _benefit_start(y, h.hire_date) as starts from hr_employees h
       where h.org_id = current_org() and h.status <> 'Terminated' and h.hire_date <= y.starts and not exists (select 1 from benefit_choices c where c.person = h.person and c.year = p_id and (c.status in ('Sent', 'Sent back') or c.status = 'Accepted' and c.ended is null));
    delete from bk_ where had is null;
    update benefit_choices set status = 'Dropped' where year = p_id and status = 'Started' and why <> 'Life event' and person in (select person from bk_);
    insert into benefit_choices (id, person, year, why, starts, status, decided_at) select id, person, p_id, 'Kept from before', starts, 'Accepted', clock_timestamp() from bk_;
    for x in select id, had from bk_ loop perform _benefit_carry(x.had, x.id); end loop;
    -- Nothing they had is offered to them any more, so there is nothing to keep
    delete from bk_ where not exists (select 1 from benefit_choice_lines l where l.choice = bk_.id and l.plan is not null);
    delete from benefit_choices c where c.year = p_id and c.why = 'Kept from before' and not exists (select 1 from benefit_choice_lines l where l.choice = c.id and l.plan is not null);
    select array_agg(id) into ids from bk_;
    drop table bk_;
    if ids is not null then perform _publish_benefits(array(select person from benefit_choices where id = any (ids))); end if;
  end if;
  select count(*) into none_ from hr_employees h where h.org_id = current_org() and h.status <> 'Terminated' and h.hire_date <= y.starts and not exists (select 1 from benefit_choices c where c.person = h.person and c.year = p_id and (c.status in ('Sent', 'Sent back') or c.status = 'Accepted' and c.ended is null)) and exists (select 1 from _benefit_offered(h.person, p_id));
  update benefit_years set sign_up_to = least(sign_up_to, current_date - 1), kept_at = now(), kept_by = current_person_id() where id = p_id;
  return a || jsonb_build_object('kept', coalesce(cardinality(ids), 0), 'none', none_, 'say', format('%s kept what they had. %s with nothing.', _n_words(coalesce(cardinality(ids), 0), 'person', 'people'), _n_words(none_, 'person is', 'people are')));
end $$;

create function _cents(n numeric) returns text language sql immutable set search_path = public as $$ select to_char(n, 'FM$999,999,990.00') $$;

-- ---------------------------------------------------------------- Payroll's side: deductions start, change and end by themselves
create table benefit_pay_notes (
  id bigserial primary key, person uuid references people(id) on delete cascade deferrable, code text not null, what text not null check (what in ('No code', 'No pay group', 'Checks already paid')), amount numeric(12,2), since date not null, checks int, made_at timestamptz not null default now(), done_by uuid references people(id) deferrable, done_at timestamptz);
comment on table benefit_pay_notes is 'What Payroll has to do by hand after a benefit choice: a code it lacks, or checks already paid at the old amount (0617).';
select _org_table('benefit_pay_notes');
select _legal_hold_guard_on('benefit_pay_notes');
create policy payroll_staff on benefit_pay_notes for select to authenticated using ((select payroll_staff()));
create policy superintendent_reads on benefit_pay_notes for select to authenticated using ((select reads_all()));
-- The newest timeline Human Resources sent for each person. Every deduction for a benefit code is written again from it, so the order things arrive in,
-- or hearing one twice, changes nothing. basis is how many checks a year they get, and from when, so a new pay group leaves earlier checks alone.
create table benefit_pay_plans (
  id bigserial primary key, person uuid not null unique references people(id) on delete cascade deferrable, event bigint not null, codes text[] not null, spans jsonb not null, basis jsonb not null default '[]', updated_at timestamptz not null default now());
comment on table benefit_pay_plans is 'What each person has, from Human Resources, that benefit deductions are worked out from (0617).';
select _org_table('benefit_pay_plans');
select _legal_hold_guard_on('benefit_pay_plans');
create policy payroll_staff on benefit_pay_plans for select to authenticated using ((select payroll_staff()));
create policy superintendent_reads on benefit_pay_plans for select to authenticated using ((select reads_all()));
alter table person_deductions add column from_benefits boolean not null default false;
comment on column person_deductions.from_benefits is 'Written from an accepted benefit choice, and written again when that changes (0617).';
create function _checks_a_year(p_frequency text) returns int language sql immutable set search_path = public as $$ select case p_frequency when 'monthly' then 12 when 'semimonthly' then 24 when 'biweekly' then 26 when 'weekly' then 52 end $$;
create function _benefit_deductions(p_people uuid[]) returns void language plpgsql security definer set search_path = public set jit = off as $$
begin
  update benefit_pay_plans b set basis = case when l.paid is null or b.basis = '[]' then jsonb_build_array(jsonb_build_object('checks', l.n))
      else (select coalesce(jsonb_agg(e order by e ->> 'from' nulls first), '[]') from jsonb_array_elements(b.basis) e where not e ? 'from' or (e ->> 'from')::date <= l.paid) || jsonb_build_array(jsonb_build_object('from', l.paid + 1, 'checks', l.n)) end
    from (select w.person, _checks_a_year(g.frequency) as n, (select max(u.pay_date) from pay_run_lines x join pay_runs u on u.id = x.run where x.person = w.person and u.status = 'Released') as paid
            from payroll_people w join pay_groups g on g.id = w.pay_group and g.org_id = w.org_id where w.person = any (p_people)) l
   where b.person = l.person and (b.basis -> -1 ->> 'checks')::int is distinct from l.n;
  create temp table bd_ on commit drop as
    select b.person, l.code, greatest(z."from", coalesce(k.f, z."from")) as f, least(z."to", coalesce(k.t, z."to")) as t, l.monthly, k.n
      from benefit_pay_plans b cross join lateral jsonb_to_recordset(b.spans) z("from" date, "to" date, lines jsonb) cross join lateral jsonb_to_recordset(z.lines) l(code text, monthly numeric)
      left join lateral (select (e ->> 'from')::date as f, lead((e ->> 'from')::date) over (order by o) - 1 as t, (e ->> 'checks')::int as n from jsonb_array_elements(b.basis) with ordinality q(e, o)) k on coalesce(k.f, z."from") <= z."to" and coalesce(k.t, z."to") >= z."from"
     where b.person = any (p_people);
  create temp table bw_ on commit drop as select b.person, b.codes, min((z ->> 'from')::date) as f, max((z ->> 'to')::date) as t from benefit_pay_plans b left join lateral jsonb_array_elements(b.spans) z on true where b.person = any (p_people) group by b.person, b.codes;
  delete from benefit_pay_notes where person = any (p_people) and done_at is null;
  insert into benefit_pay_notes (code, what, since) select b.code, 'No code', min(b.f) from bd_ b where not exists (select 1 from deduction_codes d where d.code = b.code) and not exists (select 1 from benefit_pay_notes n where n.code = b.code and n.what = 'No code' and n.done_at is null) group by 1;
  insert into benefit_pay_notes (person, code, what, amount, since) select b.person, b.code, 'No pay group', (array_agg(b.monthly order by b.f desc))[1], min(b.f) from bd_ b join deduction_codes d on d.code = b.code where b.n is null group by 1, 2;
  -- What was entered by hand for these codes stops where the choices begin
  delete from person_deductions x using bw_ w where x.person = w.person and x.code = any (w.codes) and (x.from_benefits or x.starts between w.f and w.t);
  update person_deductions x set ends = w.f - 1 from bw_ w where x.person = w.person and x.code = any (w.codes) and x.starts < w.f and (x.ends is null or x.ends >= w.f);
  insert into person_deductions (person, code, amount, starts, ends, from_benefits) select b.person, b.code, round(b.monthly * 12 / b.n, 2), b.f, b.t, true from bd_ b join deduction_codes d on d.code = b.code where b.n is not null and round(b.monthly * 12 / b.n, 2) > 0;
  -- Checks already paid: what they took, beside what the deductions now say, less what Payroll settled before
  create temp table br_ on commit drop as select u.id, u.pay_date, _payroll_regular(u.id) as regular from pay_runs u where u.org_id = current_org() and u.status = 'Released' and u.pay_date >= (select min(f) from bw_);
  create temp table bl_ on commit drop as
    select l.person, r.pay_date, r.regular, coalesce(jsonb_object_agg(l.code, l.amount) filter (where l.kind = 'deduction'), '{}') as took
      from (select l.run, l.person, l.kind, l.code, sum(l.amount) as amount from bw_ w join pay_run_lines l on l.person = w.person group by 1, 2, 3, 4) l join br_ r on r.id = l.run join bw_ w on w.person = l.person and r.pay_date >= w.f
     where not exists (select 1 from paychecks c where c.run = l.run and c.person = l.person and c.status = 'Voided') group by l.run, l.person, r.pay_date, r.regular;
  analyze bw_; analyze bl_;
  insert into benefit_pay_notes (person, code, what, amount, since, checks)
    with one as (select l.person, d.code, d.annual_limit, l.pay_date, coalesce(sum(x.amount) filter (where l.regular), 0) as due, coalesce((l.took ->> d.code)::numeric, 0) as taken
                   from bl_ l join bw_ w on w.person = l.person join deduction_codes d on d.code = any (w.codes) and d.side = 'employee' and d.org_id = current_org() left join person_deductions x on x.person = l.person and x.code = d.code and l.pay_date between x.starts and coalesce(x.ends, l.pay_date)
                  where exists (select 1 from benefit_pay_plans b where b.person = l.person and b.basis <> '[]') group by l.person, d.code, d.annual_limit, l.pay_date, l.regular, l.took, l.ctid),
      yr as (select o.person, o.code, o.annual_limit, extract(year from o.pay_date) as y, sum(o.due) as due, sum(o.taken) as taken, min(o.pay_date) filter (where o.due <> o.taken) as since, count(*) filter (where o.due <> o.taken) as n from one o group by 1, 2, 3, 4),
      al as (select r.person, r.code, sum(least(r.due, coalesce(r.annual_limit - coalesce((select sum(z.amount) from payroll_ytd_opening z join payroll_people pp on pp.employee_id = z.employee_id where pp.person = r.person and z.tax_year = r.y and z.code = r.code), 0), r.due)) - r.taken) as off, min(r.since) as since, sum(r.n)::int as n from yr r group by 1, 2),
      st as (select n.person, n.code, sum(n.amount) as amt from benefit_pay_notes n join bw_ w on w.person = n.person where n.what = 'Checks already paid' and n.done_at is not null group by 1, 2)
    select al.person, al.code, 'Checks already paid', round(al.off - coalesce(st.amt, 0), 2), al.since, al.n from al left join st on st.person = al.person and st.code = al.code where al.n > 0 and abs(al.off - coalesce(st.amt, 0)) >= 0.01;
  drop table bd_, bw_, br_, bl_;
end $$;
create function payroll_on_benefits(p_event bigint) returns void language plpgsql security definer set search_path = public as $$
declare e jsonb; who uuid[];
begin
  select payload into e from events where id = p_event;
  with n as (insert into benefit_pay_plans (person, event, codes, spans) select (x ->> 'person')::uuid, p_event, array(select jsonb_array_elements_text(e -> 'codes')), x -> 'spans' from jsonb_array_elements(e -> 'people') x
      on conflict (person) do update set event = excluded.event, codes = excluded.codes, spans = excluded.spans, updated_at = now() where benefit_pay_plans.event <= excluded.event returning person)
  select array_agg(person) into who from n;
  if who is not null then perform _benefit_deductions(who); end if;
end $$;
create function _benefit_pay_group() returns trigger language plpgsql security definer set search_path = public as $$
begin
  if exists (select 1 from benefit_pay_plans where person = new.person) then perform _benefit_deductions(array[new.person]); end if;
  return null;
end $$;
create trigger benefit_pay_group after update of pay_group on payroll_people for each row when (new.pay_group is not null and new.pay_group is distinct from old.pay_group) execute function _benefit_pay_group();
insert into subscriptions (stack, pattern, purpose, handler) values ('payroll', 'people.benefits.accepted', 'Payroll: start, change and end the deductions an accepted benefit choice calls for', 'payroll_on_benefits') on conflict do nothing;
create function settle_benefit_note(p_id bigint) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; n benefit_pay_notes; e bigint;
begin
  select * into n from benefit_pay_notes where id = p_id and org_id = current_org() for update;
  a := authorize('payroll.setup', 'payroll', null, array[n.person]);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if n.id is null or n.done_at is not null then return refuse('payroll.setup', 'That one is settled already. Open the list again.'); end if;
  if n.what = 'No code' then
    if not exists (select 1 from deduction_codes where code = n.code) then return refuse('payroll.setup', format('There is still no deduction code %s. Add it under Payroll setup, then settle this and the deductions start.', n.code)); end if;
  end if;
  if n.what = 'No pay group' and not exists (select 1 from payroll_people where person = n.person and pay_group is not null) then return refuse('payroll.setup', 'This person still has no pay group. Give them one under Payroll setup, and the deductions start by themselves.'); end if;
  update benefit_pay_notes set done_by = current_person_id(), done_at = now() where id = p_id;
  if n.what = 'No pay group' then perform _benefit_deductions(array[n.person]);
  elsif n.what = 'No code' then perform _benefit_deductions(array(select person from benefit_pay_plans where org_id = current_org() and n.code = any (codes))); end if;
  return a;
end $$;
create function payroll_benefits_screen(p_args jsonb) returns jsonb language plpgsql stable security definer set search_path = public set jit = off as $$
declare web boolean := coalesce((p_args ->> 'web')::boolean, false); may boolean := check_authority(current_person_id(), 'payroll.setup', 'payroll') is null; n int; d numeric; r numeric; ppl int;
begin
  if not coalesce(payroll_staff() or reads_all(), false) then return null; end if;
  select count(*) into n from benefit_pay_notes where org_id = current_org() and done_at is null;
  select count(distinct x.person), coalesce(sum(x.amount * k.per / 12) filter (where c.side = 'employee'), 0), coalesce(sum(x.amount * k.per / 12) filter (where c.side = 'employer'), 0) into ppl, d, r from person_deductions x join deduction_codes c on c.code = x.code join payroll_people w on w.person = x.person join pay_groups g on g.id = w.pay_group
    cross join lateral (select case g.frequency when 'monthly' then 12 when 'semimonthly' then 24 when 'biweekly' then 26 else 52 end as per) k where current_date between x.starts and coalesce(x.ends, current_date) and x.amount is not null and x.code in (select unnest(array[p.code, p.district_code]) from benefit_plans p where p.org_id = current_org());
  return jsonb_build_object('intro', 'Deductions for benefits start, change and end by themselves when Human Resources accepts what someone chose.', 'private', true,
    'tiles', jsonb_build_array(_gc_tile('To settle', _sc_int(n), case when n > 0 then 'warn' else 'ok' end), _gc_tile('People with benefits', _sc_int(ppl)), _gc_tile('From employees'' pay, a month', _sc_money(d)), _gc_tile('The district''s part, a month', _sc_money(r))),
    'sections', jsonb_build_array(_gc_sec('To settle by hand', (select jsonb_agg(_gc_row(jsonb_build_object('id', q.id, 'title', coalesce(_payroll_name(q.person), 'Deduction code ' || q.code), 'value', case when q.amount is not null then _cents(abs(q.amount)) end,
          'detail', case q.what when 'No code' then 'Plans use this code and Payroll has none by that name. Add it, then settle this.' when 'No pay group' then format('%s starts %s. They have no pay group yet.', q.code, _gc_day(q.since))
             else format('%s: %s paid since %s %s.', q.code, _n_words(q.checks, 'check', 'checks'), _gc_day(q.since), case when q.amount > 0 then 'took too little. Enter an adjustment for the rest' else 'took too much. Enter an adjustment to give it back' end) end,
          'actions', case when may and web then jsonb_build_array(_gc_a('done', 'Settle it', 'settle_benefit_note', jsonb_build_object('p_id', q.id), '[]', case when q.what = 'Checks already paid' then '{"confirm":"Is the adjustment entered, or is there nothing to correct?","done":"Settled."}'::jsonb else '{"done":"Settled. The deductions are in place."}' end)) else '[]'::jsonb end)) order by q.what, q.since, q.id)
        from (select * from benefit_pay_notes where org_id = current_org() and done_at is null order by what, since, id limit 100) q), 'Nothing to settle. Every accepted choice is in the deductions.', case when n > 100 then format('{"footer":"The first 100 of %s."}', n)::jsonb else '{}'::jsonb end),
      _gc_sec('By deduction code', (select jsonb_agg(_gc_row(jsonb_build_object('id', q.code, 'title', q.name, 'value', _sc_money(q.t) || ' a month', 'detail', concat_ws(' · ', q.code, _n_words(q.n, 'person', 'people'), case when q.side = 'employer' then 'the district pays it' end))) order by q.t desc, q.code)
        from (select c.code, c.name, c.side, count(distinct x.person) n, sum(x.amount * k.per / 12) t from person_deductions x join deduction_codes c on c.code = x.code join payroll_people w on w.person = x.person join pay_groups g on g.id = w.pay_group cross join lateral (select case g.frequency when 'monthly' then 12 when 'semimonthly' then 24 when 'biweekly' then 26 else 52 end as per) k
               where current_date between x.starts and coalesce(x.ends, current_date) and x.amount is not null and c.code in (select unnest(array[p.code, p.district_code]) from benefit_plans p where p.org_id = current_org()) group by 1, 2, 3) q), 'No benefit deductions are running today.')));
end $$;
create function payroll_benefits_todo(p_args jsonb) returns table (key text, title text, detail text, due date, link text) language sql stable security definer set search_path = public as $$
  select 'benefits', 'Settle: ' || _n_words(count(*), 'benefit deduction', 'benefit deductions'), 'A code or pay group is missing, or a check went out at the old amount', min(made_at)::date + 7, '#/business_office/benefit-deductions'
    from benefit_pay_notes where org_id = current_org() and done_at is null and current_person_id() is not null and payroll_staff() having count(*) > 0 $$;
-- Payroll's codes, as choices for Human Resources: names only
create function _payroll_codes(p_side text) returns jsonb language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object('value', code, 'label', name || ' (' || code || ')') order by name), '[]') from deduction_codes where org_id = current_org() and side = p_side $$;

-- ---------------------------------------------------------------- My benefits: the employee's screen
create function _benefit_line_words(l benefit_choice_lines) returns text language sql stable security definer set search_path = public as $$
  select case when l.plan is null then 'No, thank you' else (select concat_ws(', ', p.name, lower(left(l.covers, 1)) || substr(l.covers, 2), case when l.yearly is not null then _sc_money(l.yearly) || ' a year' end) from benefit_plans p where p.id = l.plan) end $$;
create function _benefit_lines(p_choice uuid) returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_agg(_gc_row(jsonb_build_object('id', l.id, 'title', l.kind, 'detail', _benefit_line_words(l), 'value', case when l.plan is not null then _cents(l.employee) || ' a month' end,
    'facts', jsonb_build_array(jsonb_build_array('Covers', (select string_agg(f.name, ', ' order by f.added_at) from benefit_family f where f.id = any (l.family))), jsonb_build_array('The district pays', case when l.district > 0 then _cents(l.district) || ' a month' end)))) order by l.id) from benefit_choice_lines l where l.choice = p_choice $$;
create function people_my_benefits_screen(p_args jsonb) returns jsonb language plpgsql stable security definer set search_path = public set jit = off as $$
declare me uuid := current_person_id(); h hr_employees; w record; y benefit_years; c benefit_choices; now_ uuid; next_ uuid; secs jsonb := '[]'; acts jsonb := '[]'; fam jsonb; leave_ jsonb; rows_ jsonb; left_ text; note_ text; mine numeric; open_ boolean := false; fields jsonb;
begin
  select * into h from hr_employees where person = me;
  if h.person is null or h.status = 'Terminated' then return case when me is not null then jsonb_build_object('intro', 'Your health plan and other benefits.', 'empty', 'Human Resources hasn''t added your employment record yet.', 'sections', '[]'::jsonb, 'actions', '[]'::jsonb) end; end if;
  fields := jsonb_build_array(_gc_f('p_name', 'Name', 'text', true), _gc_f('p_relation', 'They are my', 'choice', true, null, '{"options":[{"value":"Spouse","label":"Spouse"},{"value":"Child","label":"Child"}]}'), _gc_f('p_born', 'Birth date', 'date', true));
  select jsonb_agg(_gc_row(jsonb_build_object('id', f.id, 'title', f.name, 'detail', concat_ws(' · ', f.relation, 'born ' || _gc_day(f.born), case when f.asked ? 'no' then 'Human Resources left it as it was: ' || (f.asked ->> 'no') when f.asked is not null then format('you asked for %s, born %s', f.asked ->> 'name', _gc_day((f.asked ->> 'born')::date)) end), 'status', case when f.checked_at is null then 'Paper needed' when f.asked is not null and not f.asked ? 'no' then 'Being checked' end, 'tone', 'warn',
      'actions', jsonb_build_array(_gc_a('edit', 'Correct it', 'save_my_family', jsonb_build_object('p_id', f.id), jsonb_build_array(_gc_f('p_name', 'Name', 'text', true, f.name), fields -> 1 || jsonb_build_object('value', f.relation), _gc_f('p_born', 'Birth date', 'date', true, f.born::text)), case when f.checked_at is not null and _family_covered(me, f.id) then '{"done":"{say}","intro":"They are covered, so Human Resources looks at a paper before this changes."}'::jsonb else '{"done":"Saved."}' end),
        _gc_a('off', 'Take off the list', 'take_off_my_family', jsonb_build_object('p_id', f.id), '[]', '{"style":"destructive","confirm":"Take them off your list?","done":"Taken off."}')))) order by f.added_at),
    jsonb_agg(_gc_f('leave_' || replace(f.id::text, '-', ''), 'Leave ' || split_part(f.name, ' ', 1) || ' out', 'yesno', false, 'No', jsonb_build_object('arg', 'p_leave', 'as', 'flag', 'item', f.id)) order by f.added_at) into fam, leave_ from benefit_family f where f.person = me and f.removed_at is null;
  for w in select * from _benefit_windows(me) x order by x.starts loop
    select * into y from benefit_years where id = w.year; c := null; select * into c from benefit_choices where id = w.choice; open_ := true;
    if w.choice is null then select * into c from benefit_choices where id = coalesce(_benefits_on(me, w.starts - 1), _benefits_on(me, w.starts)); c.status := null; end if;
    select string_agg(k, ', ' order by k), jsonb_agg(row_ order by o) into left_, rows_ from (
      select case when l.id is null and w.choice is not null then p.kind when w.choice is null then p.kind end as k, min(array_position(array['Medical', 'Dental', 'Vision', 'Life insurance', 'Disability', 'Health savings', 'Flexible spending', 'Dependent care', 'Other'], p.kind)) as o,
        _gc_row(jsonb_build_object('id', y.id || ':' || p.kind, 'title', p.kind, 'detail', case when l.id is null then 'Not chosen yet' else _benefit_line_words(l) end, 'value', case when l.plan is not null then _cents(l.employee) || ' a month' end, 'status', case when l.id is null then 'To choose' end, 'tone', 'warn',
          'facts', jsonb_build_array(jsonb_build_array('Covers', (select string_agg(f.name, ', ' order by f.added_at) from benefit_family f where f.id = any (l.family)))),
          'actions', case when w.until >= current_date then jsonb_build_array(_gc_a('choose', case when l.id is null then 'Choose' else 'Change' end, 'choose_my_benefit', jsonb_build_object('p_year', y.id, 'p_kind', p.kind),
            jsonb_build_array(_gc_f('pick', p.kind, 'choice', true, case when l.id is null then null when l.plan is null then 'none|' else l.plan || '|' || coalesce(l.covers, '') end, jsonb_build_object('arg', 'p_plan,p_covers', 'as', 'pair', 'options',
                (select jsonb_agg(jsonb_build_object('value', z.id || '|' || coalesce(z.covers, ''), 'label', case when z.covers is null then z.name else format('%s, %s: %s a month', z.name, lower(left(z.covers, 1)) || substr(z.covers, 2), _cents(z.employee)) end) order by z.name, z.n)
                   from (select q.id, q.name, b.covers, b.employee, b.id as n from _benefit_offered(me, y.id) q left join benefit_prices b on b.plan = q.id where q.kind = p.kind) z) || jsonb_build_array(jsonb_build_object('value', 'none|', 'label', 'No, thank you')))))
              || case when bool_or(p.most_yearly is not null) then jsonb_build_array(_gc_f('p_yearly', 'How much for the year', 'number', false, trim_scale(max(l.yearly))::text, jsonb_build_object('as', 'number', 'help', format('Up to %s.', _sc_money(max(p.most_yearly)))))) else '[]'::jsonb end
              || case when bool_or(exists (select 1 from benefit_prices b where b.plan = p.id and b.covers <> 'Employee only')) then coalesce(leave_, '[]') else '[]'::jsonb end,
            jsonb_strip_nulls(jsonb_build_object('done', 'Saved. Send your choices when you are finished.', 'intro', case when leave_ is null and bool_or(exists (select 1 from benefit_prices b where b.plan = p.id and b.covers <> 'Employee only')) then 'To cover your family, add them to your list first.' end, 'style', case when l.id is null then 'primary' end)))) else '[]'::jsonb end)) as row_
        from _benefit_offered(me, y.id) p left join benefit_choice_lines l on l.choice = w.choice and l.kind = p.kind group by p.kind, l.id, l.*) t;
    select coalesce(sum(employee), 0) into mine from benefit_choice_lines where choice = w.choice;
    secs := secs || jsonb_build_array(_gc_sec(case when w.why = 'Life event' then format('Your change: %s', c.event) else 'Choose for ' || y.name end, rows_, null, jsonb_strip_nulls(jsonb_build_object('id', 'choose-' || y.id,
      'footer', concat_ws(' ', format('It starts %s.', _gc_day(w.starts)), case when w.until < current_date then format('The time to choose ended %s.', _gc_day(w.until)) when c.status = 'Sent' then 'Human Resources has it. Changing anything takes it back, and you send it again.' else format('Send it by %s.', _gc_day(w.until)) end,
        case when mine > 0 then format('%s a month comes from your pay.', _cents(mine)) end, case when c.status is null and y.no_answer = 'Keep what they have' and w.why = 'Sign-up' and c.id is not null then 'If you do nothing, you keep what you have.' when c.status is null and w.why <> 'Life event' then 'If you do nothing, you go without.' end)))));
    if c.status = 'Sent back' then note_ := concat_ws(' ', note_, 'Human Resources sent your choices back: ' || c.decided_why); end if;
    if c.status in ('Started', 'Sent back') and left_ is null and w.until >= current_date then acts := acts || jsonb_build_array(_gc_a('send-' || y.id, 'Send my choices', 'send_my_benefits', jsonb_build_object('p_id', c.id), jsonb_build_array(_gc_f('p_name', 'Type your full name', 'text', true)), jsonb_build_object('intro', y.words, 'done', 'Sent to Human Resources.', 'style', 'primary'))); end if;
    if c.status in ('Started', 'Sent', 'Sent back') then acts := acts || jsonb_build_array(_gc_a('drop-' || y.id, case when w.why = 'Life event' then 'Drop this change' else 'Start over' end, 'drop_my_choices', jsonb_build_object('p_id', c.id), '[]', '{"style":"destructive","confirm":"Clear these choices? What you have today stays.","done":"Cleared."}')); end if;
  end loop;
  now_ := _benefits_on(me, current_date);
  select x.choice into next_ from _benefit_spans(me) x where x.first_ > current_date order by x.first_ limit 1;
  secs := secs || jsonb_build_array(_gc_sec('What I have now', _benefit_lines(now_), 'Nothing through the district today.'));
  if next_ is not null then secs := secs || jsonb_build_array(_gc_sec('Starting ' || (select _gc_day(starts) from benefit_choices where id = next_), _benefit_lines(next_), null)); end if;
  secs := secs || jsonb_build_array(_gc_sec('My family', fam, 'No one yet. Add your spouse and children here if you want to cover them.', '{"footer":"Only you, Human Resources and the superintendent see this list. Never put a Social Security number on it."}'));
  if open_ then secs := secs || jsonb_build_array(_gc_sec('About the plans', (select jsonb_agg(_gc_row(jsonb_build_object('id', p.id, 'title', p.name, 'detail', concat_ws(' · ', p.kind, p.carrier), 'body', p.about,
      'facts', (select jsonb_agg(jsonb_build_array(b.covers, _cents(b.employee) || ' a month' || case when b.total > b.employee then format('. The district pays %s', _cents(b.total - b.employee)) else '' end) order by b.id) from benefit_prices b where b.plan = p.id))) order by array_position(array['Medical', 'Dental', 'Vision'], p.kind), p.kind, p.name)
        from _benefit_windows(me) x, _benefit_offered(me, x.year) p), null)); end if;
  acts := acts || jsonb_build_array(_gc_a('family', 'Add someone in my family', 'save_my_family', jsonb_build_object('p_id', null), fields, '{"intro":"Their name and birth date only. Human Resources will ask to see a paper, like a birth or marriage certificate.","done":"Added."}'));
  if exists (select 1 from benefit_years where org_id = current_org() and opened_at is not null and ends >= current_date) then acts := acts || jsonb_build_array(_gc_a('event', 'Something changed in my life', 'start_my_life_event', '{}', jsonb_build_array(
      _gc_f('p_event', 'What changed', 'choice', true, null, '{"options":["Marriage","Divorce","Birth or adoption","My family lost other coverage","My family gained other coverage","A death in my family","My hours changed","Something else"]}'), _gc_f('p_on', 'The day it happened', 'date', true)), '{"intro":"This lets you change your benefits outside sign-up. Human Resources checks a paper about it.","done":"Now change what you need below, then send it."}')); end if;
  return _gc_strip(jsonb_build_object('intro', 'Your health plan and other benefits: what you have, and what you can change now.', 'private', true, 'note', note_, 'actions', acts, 'sections', secs,
    'tiles', jsonb_build_array(_gc_tile('From my pay each month', _cents(coalesce((select sum(employee) from benefit_choice_lines where choice = now_), 0))), _gc_tile('The district pays each month', _cents(coalesce((select sum(district) from benefit_choice_lines where choice = now_), 0))),
      _gc_tile('Family covered', (select count(distinct f)::text from benefit_choice_lines l, unnest(l.family) f where l.choice = now_)))));
end $$;

-- ---------------------------------------------------------------- Benefits: Human Resources' screen
create function people_benefits_screen(p_args jsonb) returns jsonb language plpgsql stable security definer set search_path = public set jit = off as $$
declare y benefit_years; ed boolean := check_authority(current_person_id(), 'people.benefits.set', 'human_resources') is null; op boolean := check_authority(current_person_id(), 'people.benefits.open', 'human_resources') is null; me uuid := current_person_id();
  acts jsonb := '[]'; secs jsonb := '[]'; yf jsonb; t record; plain int; words_help text := 'Your counsel or benefits adviser gives you these. They say the person agrees to the deductions and that what they told you is true.'; ec jsonb; dc jsonb;
begin
  if not _hr_sees() then return null; end if;
  if nullif(p_args ->> 'ref', '') is not null then begin select * into y from benefit_years where id = (p_args ->> 'ref')::uuid and org_id = current_org(); exception when invalid_text_representation then return null; end; end if;
  if y.id is null then select * into y from benefit_years where org_id = current_org() order by (opened_at is not null and current_date between sign_up_from and sign_up_to) desc, (current_date between starts and ends) desc, starts desc limit 1; end if;
  yf := jsonb_build_array(_gc_f('p_name', 'Name', 'text', true, null, '{"help":"Like 2026-2027."}'), _gc_f('p_starts', 'Benefits start', 'date', true), _gc_f('p_ends', 'Benefits end', 'date', true), _gc_f('p_from', 'Sign-up opens', 'date', true), _gc_f('p_to', 'Sign-up ends', 'date', true),
    _gc_f('p_days', 'Days to choose when hired, or after a life event', 'number', true, null, '{"as":"int","help":"Your plan papers give the number."}'), _gc_f('p_new_hire', 'A new employee''s benefits start', 'choice', true, 'The first of the next month', '{"options":["The first of the next month","The day they start"]}'),
    _gc_f('p_cover_ends', 'When someone leaves, coverage lasts until', 'choice', true, 'The end of that month', '{"options":["The end of that month","The last day worked"]}'), _gc_f('p_no_answer', 'Someone who doesn''t answer', 'choice', true, 'Keep what they have', '{"options":[{"value":"Keep what they have","label":"Keeps what they have"},{"value":"No coverage","label":"Goes without"}]}'),
    _gc_f('p_words', 'What people agree to when they send it', 'long', false, null, jsonb_build_object('help', words_help)));
  if ed then acts := acts || jsonb_build_array(_gc_a('year', case when y.id is null then 'Set up a plan year' else 'Start another plan year' end, 'save_benefit_year', jsonb_build_object('p_id', null), yf, jsonb_strip_nulls(jsonb_build_object('done', 'Added.', 'intro', case when y.id is not null then 'Last year''s plans come along at the same prices, so you only change what is different.' end, 'style', case when y.id is null then 'primary' end)))); end if;
  if y.id is null then return jsonb_build_object('intro', 'Plan years, what each plan costs, and what employees chose.', 'private', true, 'empty', 'No plan year yet. Set one up, add its plans, and someone else opens it for sign-up.', 'actions', acts, 'sections', '[]'::jsonb); end if;
  if ed then
    acts := acts || jsonb_build_array(_gc_a('dates', case when y.opened_at is null then 'Change this year''s dates and words' else 'Change when sign-up ends' end, 'save_benefit_year', jsonb_build_object('p_id', y.id), (select jsonb_agg(f || jsonb_strip_nulls(jsonb_build_object('value', case f ->> 'name' when 'p_name' then y.name when 'p_starts' then y.starts::text when 'p_ends' then y.ends::text when 'p_from' then y.sign_up_from::text when 'p_to' then y.sign_up_to::text
      when 'p_days' then y.days_to_choose::text when 'p_new_hire' then y.new_hire_starts when 'p_cover_ends' then y.cover_ends when 'p_no_answer' then y.no_answer else y.words end)) order by n) from jsonb_array_elements(yf) with ordinality g(f, n)), '{"done":"Saved."}'));
  end if;
  if op and y.opened_at is null then acts := acts || jsonb_build_array(_gc_a('open', 'Open it to employees', 'open_benefit_year', jsonb_build_object('p_id', y.id), '[]', jsonb_build_object('confirm', format('Did you check every price against the plan papers? People see them from %s, and they can''t change after this.', _gc_day(y.sign_up_from)), 'done', 'Open.', 'style', 'primary')));
  elsif op and y.sign_up_to < current_date and (y.kept_at is null or exists (select 1 from benefit_choices c where c.year = y.id and c.status = 'Sent back' and c.why <> 'Life event' and _benefit_answer_by(c) < current_date)) then acts := acts || jsonb_build_array(_gc_a('close', 'Finish sign-up', 'close_benefit_sign_up', jsonb_build_object('p_id', y.id), '[]', jsonb_build_object('confirm', case y.no_answer when 'Keep what they have' then 'Everyone who didn''t answer keeps what they had, at this year''s price. Go ahead?' else 'Everyone who didn''t answer goes without. Go ahead?' end, 'done', '{say}', 'style', 'primary'))); end if;
  with e as (select h.person from hr_employees h where h.org_id = current_org() and h.status <> 'Terminated' and exists (select 1 from benefit_plans p where p.year = y.id and p.taken_out_at is null and (p.offered_to = 'Everyone' or h.employment_type = 'Full time'))),
    c as (select distinct on (x.person) x.person, x.status, x.id from benefit_choices x where x.year = y.id and x.status <> 'Dropped' order by x.person, array_position(array['Sent', 'Accepted', 'Sent back', 'Started'], x.status), x.at desc)
  select (select count(*) from e)::int as able, (select count(*) from benefit_choices where org_id = current_org() and status = 'Sent')::int as sent, count(*) filter (where c.status in ('Sent', 'Accepted') and e.person is not null)::int as done_, (select count(*) from benefit_choices where year = y.id and status = 'Accepted')::int as acc into t from c left join e on e.person = c.person;
  select count(*) into plain from benefit_choices c where c.year = y.id and c.status = 'Sent' and c.why <> 'Life event' and c.person <> me and c.loaded_by is distinct from me and not exists (select 1 from benefit_choice_lines l join benefit_family f on f.id = any (l.family) and f.checked_at is null where l.choice = c.id);
  if ed and plain > 1 then acts := acts || jsonb_build_array(_gc_a('plain', format('Accept the %s that need no paper', plain), 'accept_plain_benefits', jsonb_build_object('p_year', y.id), '[]', '{"confirm":"Accept them all? Their deductions start by themselves. Life events and new family members stay for you to look at.","done":"{say}","style":"primary"}')); end if;
  if y.opened_at is not null or t.sent > 0 then secs := secs || jsonb_build_array(_gc_sec('To check', (select jsonb_agg(_gc_row(jsonb_build_object('id', q.id, 'title', _time_name(q.person), 'value', _cents(q.mine) || ' a month', 'detail', concat_ws(' · ', case when q.why = 'Life event' then q.event || ', ' || _gc_day(q.event_on) else q.why end, 'starts ' || _gc_day(q.starts), case when q.year <> y.id then (select z.name from benefit_years z where z.id = q.year) end, 'sent ' || _gc_day((q.sent_at at time zone _tz())::date)), 'status', case when q.new_ is not null then 'Paper needed' when q.why = 'Life event' then 'Life event' end, 'tone', 'warn',
          'facts', (select coalesce(jsonb_agg(jsonb_build_array(l.kind, _benefit_line_words(l) || coalesce(': ' || (select string_agg(f.name, ', ' order by f.added_at) from benefit_family f where f.id = any (l.family)), '')) order by l.id), '[]') from benefit_choice_lines l where l.choice = q.id) || jsonb_build_array(jsonb_build_array('No paper seen yet for', q.new_)),
          'actions', case when ed and q.person <> me then jsonb_build_array(_gc_a('yes', 'Accept', 'check_benefits', jsonb_build_object('p_id', q.id, 'p_yes', true), case when q.new_ is not null or q.why = 'Life event' then jsonb_build_array(_gc_f('p_seen', 'What paper did you see?', 'text', q.new_ is not null, null, '{"help":"Like a birth certificate. Leave its number out, and don''t keep a copy here."}'), _gc_f('p_starts', 'Starts', 'date', true, q.starts::text)) else '[]'::jsonb end, '{"done":"Accepted. Payroll''s deductions follow.","style":"primary"}'),
              _gc_a('no', 'Send it back', 'check_benefits', jsonb_build_object('p_id', q.id, 'p_yes', false), jsonb_build_array(_gc_f('p_why', 'What to fix or bring', 'long', true)), '{"done":"Sent back."}')) else '[]'::jsonb end)) order by (q.why = 'Life event') desc, q.sent_at)
        from (select c.*, (select sum(l.employee) from benefit_choice_lines l where l.choice = c.id) as mine, (select string_agg(distinct f.name, ', ') from benefit_choice_lines l join benefit_family f on f.id = any (l.family) and f.checked_at is null where l.choice = c.id) as new_ from benefit_choices c where c.org_id = current_org() and c.status = 'Sent' order by (c.why = 'Life event') desc, c.sent_at limit 60) q), 'Nothing is waiting.', case when t.sent > 60 then format('{"footer":"The 60 that waited longest, of %s."}', t.sent)::jsonb else '{}'::jsonb end));
  end if;
  if exists (select 1 from benefit_family f where f.org_id = current_org() and f.asked is not null and not f.asked ? 'no' and f.removed_at is null) then secs := secs || jsonb_build_array(_gc_sec('Family corrections', (select jsonb_agg(_gc_row(jsonb_build_object('id', q.id, 'title', _time_name(q.person), 'detail', format('%s, born %s, should be %s, born %s', q.name, _gc_day(q.born), q.asked ->> 'name', _gc_day((q.asked ->> 'born')::date)), 'status', 'Paper needed', 'tone', 'warn',
          'actions', case when ed and q.person <> me then jsonb_build_array(_gc_a('yes', 'Change it', 'check_family_change', jsonb_build_object('p_id', q.id, 'p_yes', true), jsonb_build_array(_gc_f('p_seen', 'What paper did you see?', 'text', true, null, '{"help":"Like a birth certificate. Leave its number out, and don''t keep a copy here."}')), '{"done":"Changed.","style":"primary"}'),
              _gc_a('no', 'Leave it as it is', 'check_family_change', jsonb_build_object('p_id', q.id, 'p_yes', false), jsonb_build_array(_gc_f('p_why', 'What to bring or fix', 'long', true)), '{"done":"They see your words."}')) else '[]'::jsonb end)) order by q.added_at)
        from (select * from benefit_family f where f.org_id = current_org() and f.asked is not null and not f.asked ? 'no' and f.removed_at is null order by f.added_at limit 60) q), null)); end if;
  if y.opened_at is not null then secs := secs || jsonb_build_array(_gc_sec('Haven''t answered', (select jsonb_agg(_gc_row(jsonb_build_object('id', q.person, 'title', _time_name(q.person), 'detail', concat_ws(' · ', q.st, 'hired ' || _gc_day(q.hire_date)))) order by q.full_name)
        from (select h.person, h.hire_date, p.full_name, coalesce((select case c.status when 'Sent back' then 'Sent back to them' else 'Started, not sent' end from benefit_choices c where c.person = h.person and c.year = y.id and c.status in ('Started', 'Sent back') limit 1), 'Not started') as st from hr_employees h join people p on p.id = h.person
               where h.org_id = current_org() and h.status <> 'Terminated' and not exists (select 1 from benefit_choices c where c.person = h.person and c.year = y.id and (c.status = 'Sent' or c.status = 'Accepted' and c.ended is null)) and exists (select 1 from benefit_plans b where b.year = y.id and b.taken_out_at is null and (b.offered_to = 'Everyone' or h.employment_type = 'Full time')) order by p.full_name limit 60) q), 'Everyone has answered.',
      jsonb_build_object('footer', case when t.able - t.done_ > 60 then format('The first 60 of %s. ', t.able - t.done_) else '' end || 'It is on each person''s My day until they send it.')));
  end if;
  ec := _payroll_codes('employee'); dc := _payroll_codes('employer');
  secs := secs || jsonb_build_array(_gc_sec('Plans for ' || y.name, (select jsonb_agg(_gc_row(jsonb_build_object('id', p.id, 'title', p.name, 'value', _n_words(coalesce(n.n, 0), 'person', 'people'), 'detail', concat_ws(' · ', p.kind, p.carrier, case when p.offered_to = 'Everyone' then 'everyone' else 'full time only' end, coalesce('code ' || p.code, 'no deduction code')), 'body', p.about,
          'facts', coalesce((select jsonb_agg(jsonb_build_array(b.covers, _cents(b.employee) || ' from pay' || case when b.total > b.employee then format(', %s from the district', _cents(b.total - b.employee)) else '' end) order by b.id) from benefit_prices b where b.plan = p.id), '[]')
             || jsonb_build_array(jsonb_build_array('Most a person can set aside', case when p.most_yearly is not null then _sc_money(p.most_yearly) || ' a year' end), jsonb_build_array('For the 1095-C', case when p.kind = 'Medical' then concat_ws(', ', case when p.minimum_value then 'meets minimum value' when p.minimum_value is null then 'minimum value not answered yet' else 'below minimum value' end, case when p.self_insured then 'self-insured' end) end)),
          'actions', case when ed and y.opened_at is null then jsonb_build_array(_gc_a('edit', 'Change it', 'save_benefit_plan', jsonb_build_object('p_id', p.id, 'p_year', y.id), _benefit_plan_fields(p.id, ec, dc), '{"done":"Saved."}'), _gc_a('out', 'Take it out', 'take_out_benefit_plan', jsonb_build_object('p_id', p.id), '[]', '{"style":"destructive","confirm":"Take this plan out of the year?","done":"Taken out."}')) else '[]'::jsonb end)) order by array_position(array['Medical', 'Dental', 'Vision'], p.kind), p.kind, p.name)
      from benefit_plans p left join lateral (select count(distinct c.person)::int n from benefit_choices c join benefit_choice_lines l on l.choice = c.id and l.plan = p.id where c.year = y.id and c.status = 'Accepted' and c.id = _benefits_on(c.person, greatest(current_date, c.starts))) n on true where p.year = y.id and p.taken_out_at is null), 'No plans yet. Add the medical plan first.'));
  if ed and y.opened_at is null then acts := jsonb_build_array(_gc_a('plan', 'Add a plan', 'save_benefit_plan', jsonb_build_object('p_id', null, 'p_year', y.id), _benefit_plan_fields(null, ec, dc), '{"done":"Added."}')) || acts; end if;
  secs := secs || jsonb_build_array(_gc_sec('Plan years', (select jsonb_agg(_gc_row(jsonb_build_object('id', z.id, 'title', z.name, 'detail', format('%s to %s, sign-up %s to %s', _gc_day(z.starts), _gc_day(z.ends), _gc_day(z.sign_up_from), _gc_day(z.sign_up_to)), 'status', case when z.opened_at is null then 'Being set up' when current_date between z.sign_up_from and z.sign_up_to then 'Sign-up is open' when current_date between z.starts and z.ends then 'This year' end, 'tone', case when z.opened_at is null then 'warn' else 'ok' end, 'open', case when z.id <> y.id then jsonb_build_object('ref', z.id) end)) order by z.starts desc) from benefit_years z where z.org_id = current_org()), null));
  return _gc_strip(jsonb_build_object('intro', format('%s: what each plan costs, and what employees chose.', y.name), 'private', true, 'note', case when y.opened_at is null then format('Employees don''t see this year yet. %s', case when me = any (y.priced_by || y.changed_by) then 'You set up or changed some of it, so someone else checks the prices and opens it.' else 'Check the prices against the plan papers, then open it.' end) when y.kept_at is null and y.sign_up_to < current_date and op then 'Sign-up is over. Finish it, so those who didn''t answer are settled.' end,
    'tiles', jsonb_build_array(_gc_tile('Answered', format('%s of %s', t.done_, t.able)), _gc_tile('To check', t.sent::text, case when t.sent > 0 then 'warn' else 'ok' end),
      _gc_tile('The district pays, a month', _sc_money((select coalesce(sum(l.district), 0) from benefit_choices c join benefit_choice_lines l on l.choice = c.id where c.year = y.id and c.status = 'Accepted' and c.id = _benefits_on(c.person, greatest(current_date, c.starts))))), _gc_tile('Sign-up', case when current_date < y.sign_up_from then 'Opens ' || _gc_day(y.sign_up_from) when current_date <= y.sign_up_to then 'Ends ' || _gc_day(y.sign_up_to) else 'Ended ' || _gc_day(y.sign_up_to) end)),
    'actions', acts, 'sections', secs));
end $$;
create function _benefit_plan_fields(p_plan uuid, p_codes jsonb, p_district jsonb) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare p benefit_plans; f jsonb; c text; k text; i int := 0;
begin
  select * into p from benefit_plans where id = p_plan;
  f := jsonb_build_array(_gc_f('kind', 'Kind', 'choice', true, p.kind, '{"arg":"p.kind","options":["Medical","Dental","Vision","Life insurance","Disability","Health savings","Flexible spending","Dependent care","Other"]}'), _gc_f('name', 'Name', 'text', true, p.name, '{"arg":"p.name"}'), _gc_f('carrier', 'Company', 'text', false, p.carrier, '{"arg":"p.carrier"}'),
    _gc_f('about', 'What to know about it', 'long', false, p.about, '{"arg":"p.about","help":"The deductible, the doctors it covers, or where to read more."}'), _gc_f('offered_to', 'Who can have it', 'choice', true, coalesce(p.offered_to, 'Full time'), '{"arg":"p.offered_to","options":[{"value":"Full time","label":"Full-time employees"},{"value":"Everyone","label":"Every employee"}]}'));
  foreach c in array array['Employee only', 'Employee and spouse', 'Employee and children', 'Employee and family'] loop
    i := i + 1; k := 'p.prices.' || c;
    f := f || jsonb_build_array(_gc_f('t' || i, c || ', full cost a month', 'number', false, (select trim_scale(total)::text from benefit_prices where plan = p_plan and covers = c), jsonb_build_object('arg', k || '.total', 'as', 'number')), _gc_f('e' || i, c || ', the employee pays', 'number', false, (select trim_scale(employee)::text from benefit_prices where plan = p_plan and covers = c), jsonb_build_object('arg', k || '.employee', 'as', 'number')));
  end loop;
  return f || jsonb_build_array(_gc_f('most', 'Or the most a person can set aside in a year', 'number', false, trim_scale(p.most_yearly)::text, '{"arg":"p.most_yearly","as":"number","help":"For savings and spending accounts, where each person picks the amount. Leave the prices empty."}'),
    _gc_f('code', 'Deduction code', case when p_codes = '[]' then 'text' else 'choice' end, false, p.code, jsonb_build_object('arg', 'p.code', 'help', 'Payroll''s code for the employee''s part.') || case when p_codes = '[]' then '{}'::jsonb else jsonb_build_object('options', p_codes, 'none', 'Not set yet') end),
    _gc_f('dcode', 'District''s code', case when p_district = '[]' then 'text' else 'choice' end, false, p.district_code, jsonb_build_object('arg', 'p.district_code', 'help', 'Payroll''s code for the part the district pays. Without one, it isn''t on the pay run.') || case when p_district = '[]' then '{}'::jsonb else jsonb_build_object('options', p_district, 'none', 'Not set yet') end),
    _gc_f('mv', 'Medical: does it meet minimum value?', 'choice', false, case p.minimum_value when true then 'Yes' when false then 'No' end, '{"arg":"p.minimum_value","as":"bool","options":["Yes","No"],"help":"The insurer tells you. The 1095-C needs it."}'),
    _gc_f('si', 'Medical: does the district insure it itself?', 'choice', false, case p.self_insured when true then 'Yes' when false then 'No' end, '{"arg":"p.self_insured","as":"bool","options":["Yes","No"],"help":"If so, the 1095-C lists everyone covered."}'));
end $$;

create function people_benefits_todo(p_args jsonb) returns table (key text, title text, detail text, due date, link text) language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id();
begin
  if me is null then return; end if;
  return query select 'choose:' || w.year, 'Choose: your benefits for ' || y.name, case when c.status = 'Sent back' then 'Human Resources sent it back: ' || c.decided_why when c.id is null then case when y.no_answer = 'Keep what they have' then 'Pick your plans, or turn them down' else 'If you do nothing, you go without' end else 'Started, not sent yet' end, w.until, '#/campus/my-benefits'
    from _benefit_windows(me) w join benefit_years y on y.id = w.year left join benefit_choices c on c.id = w.choice where w.until >= current_date and coalesce(c.status, '') <> 'Sent' and not (w.why = 'Sign-up' and c.id is null and exists (select 1 from benefit_choices x where x.person = me and x.year = w.year and x.status = 'Accepted'));
  if check_authority(me, 'people.benefits.check', 'human_resources') is null then
    return query select 'check:' || y.id, 'Check: ' || _n_words(count(*), 'benefit choice', 'benefit choices'), y.name || ', sent by employees', min((c.sent_at at time zone _tz())::date) + 7, '#/hr/benefits' from benefit_choices c join benefit_years y on y.id = c.year where y.org_id = current_org() and c.status = 'Sent' and c.person <> me group by y.id, y.name;
  end if;
  if check_authority(me, 'people.benefits.check', 'human_resources') is null then
    return query select 'family', 'Check: ' || _n_words(count(*), 'family correction', 'family corrections'), 'A name or birth date of someone who is covered', current_date + 7, '#/hr/benefits' from benefit_family f where f.org_id = current_org() and f.asked is not null and not f.asked ? 'no' and f.removed_at is null and f.person <> me having count(*) > 0;
  end if;
  if check_authority(me, 'people.benefits.open', 'human_resources') is null then
    return query select 'open:' || y.id, 'Open: benefits sign-up for ' || y.name, 'Check the prices, then open it to employees', y.sign_up_from, '#/hr/benefits' from benefit_years y where y.org_id = current_org() and y.opened_at is null and not (me = any (y.priced_by || y.changed_by)) and y.sign_up_from <= current_date + 14 and exists (select 1 from benefit_plans p where p.year = y.id and p.taken_out_at is null);
    return query select 'finish:' || y.id, 'Finish: benefits sign-up for ' || y.name, 'Settle those who didn''t answer', y.sign_up_to + 3, '#/hr/benefits' from benefit_years y where y.org_id = current_org() and y.opened_at is not null and y.kept_at is null and y.sign_up_to < current_date and y.ends >= current_date;
  end if;
end $$;

-- ---------------------------------------------------------------- what people have in the system a district is leaving
create function people_benefit_family_row(p_args jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare who uuid := (select id from people where employee_id = _cell(p_args, 'employee_id') and level between 1 and 5 order by active desc limit 1); a jsonb := authorize('people.benefits.set', 'human_resources'); id_ uuid;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if who is null then return jsonb_build_object('allowed', false, 'reason', format('No employee has the ID %s.', _cell(p_args, 'employee_id'))); end if;
  if _long_number(_cell(p_args, 'name')) then return jsonb_build_object('allowed', false, 'reason', 'The name has a long number in it. Leave Social Security numbers out of this file.'); end if;
  if coalesce(_cell(p_args, 'relation'), '') not in ('Spouse', 'Child') then return jsonb_build_object('allowed', false, 'reason', 'Relation is Spouse or Child.'); end if;
  if who = current_person_id() then return jsonb_build_object('allowed', false, 'reason', 'This is your own family. Add them under My benefits, so someone else checks the paper.'); end if;
  select id into id_ from benefit_family where person = who and lower(name) = lower(_cell(p_args, 'name')) and removed_at is null;
  if id_ is null then insert into benefit_family (person, name, relation, born, seen, checked_by, checked_at) values (who, _cell(p_args, 'name'), _cell(p_args, 'relation'), _cell(p_args, 'born')::date, 'Checked in the old system', current_person_id(), now());
  else update benefit_family set relation = _cell(p_args, 'relation'), born = _cell(p_args, 'born')::date where id = id_; end if;
  return a || jsonb_build_object('said', _cell(p_args, 'employee_id') || ', ' || _cell(p_args, 'name'));
end $$;
create function people_benefit_choice_row(p_args jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare who uuid := (select id from people where employee_id = _cell(p_args, 'employee_id') and level between 1 and 5 order by active desc limit 1); a jsonb := authorize('people.benefits.set', 'human_resources'); p benefit_plans; y benefit_years; c benefit_choices; why text;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if who is null then return jsonb_build_object('allowed', false, 'reason', format('No employee has the ID %s.', _cell(p_args, 'employee_id'))); end if;
  select q.* into p from benefit_plans q join benefit_years z on z.id = q.year where z.org_id = current_org() and lower(z.name) = lower(_cell(p_args, 'plan_year')) and lower(q.name) = lower(_cell(p_args, 'plan')) and q.taken_out_at is null;
  if p.id is null then return jsonb_build_object('allowed', false, 'reason', format('%s has no plan called %s. Set it up under Benefits first.', _cell(p_args, 'plan_year'), _cell(p_args, 'plan'))); end if;
  select * into y from benefit_years where id = p.year;
  select * into c from benefit_choices x where x.person = who and x.year = p.year and x.status in ('Started', 'Sent', 'Sent back');
  if c.id is null then
    if exists (select 1 from benefit_choices x where x.person = who and x.year = p.year and x.status = 'Accepted' and x.ended is null) then return jsonb_build_object('allowed', false, 'reason', 'Their choices for that year are accepted already, so a file can''t change them.'); end if;
    insert into benefit_choices (person, year, why, starts, status, sent_at, loaded_by) values (who, p.year, 'From a file', greatest(coalesce(_cell(p_args, 'starts')::date, y.starts), y.starts), 'Sent', now(), current_person_id()) returning * into c;
  elsif c.why <> 'From a file' then return jsonb_build_object('allowed', false, 'reason', 'They are choosing for themselves already. Leave their row out.'); end if;
  why := _benefit_pick(c.id, p.kind, p.id::text, coalesce(_cell(p_args, 'covers'), case when p.most_yearly is null then 'Employee only' end), null, _cell(p_args, 'yearly')::numeric);
  if why is not null then return jsonb_build_object('allowed', false, 'reason', why); end if;
  return a || jsonb_build_object('said', concat_ws(', ', _cell(p_args, 'employee_id'), p.name) || ', waiting for a second person');
end $$;

select _register_provider('todo', 'people.benefits', 'people', 'people_benefits_todo(jsonb)', 'Benefits to choose, check or open');
select _register_provider('todo', 'payroll.benefits', 'payroll', 'payroll_benefits_todo(jsonb)', 'Benefit deductions to settle by hand');
select _register_provider('screen', 'people.my_benefits', 'people', 'people_my_benefits_screen(jsonb)', 'campus/My benefits');
select _register_provider('screen', 'people.benefits', 'people', 'people_benefits_screen(jsonb)', 'hr/Benefits');
select _register_provider('screen', 'payroll.benefits', 'payroll', 'payroll_benefits_screen(jsonb)', 'business_office/Benefit deductions');
select _register_provider('import_row', 'people.benefit_family', 'people', 'people_benefit_family_row(jsonb)', 'benefit_family');
select _register_provider('import_row', 'people.benefit_choices', 'people', 'people_benefit_choice_row(jsonb)', 'benefit_choices');
insert into app_menu_screens (stack, screen, needs) values
  ('campus', 'My benefits', array[]::text[]), ('hr', 'Benefits', array[]::text[]), ('business_office', 'Benefit deductions', array['part:work:payroll']::text[]);
create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text, p_times int default 1) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> p_times then raise exception '0617: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;
select pg_temp.swap('_campus_app_may(text,text)', $x$'My job',$x$, $x$'My job', 'My benefits',$x$);
-- A run with no pay for someone takes no benefits from them, and says so, instead of a check below zero
select pg_temp.swap('_payroll_build(text,uuid)', E'      amt := round(coalesce(ded.amount, v_gross * ded.percent), 2);\n', E'      if ded.from_benefits and v_gross <= 0 then\n        insert into pay_run_exceptions (run, person, kind, blocking, message) values (p_run, pp.person, \'no_pay\', false,\n          format(\'No pay this time, so %s of %s was not %s. Settle it with an adjustment on another check if it is owed.\', to_char(ded.amount, \'FM$999,990.00\'), ded.code, case ded.side when \'employer\' then \'counted for the district\' else \'taken\' end));\n        continue;\n      end if;\n      amt := round(coalesce(ded.amount, v_gross * ded.percent), 2);\n');
select _register_app_screen('campus', 'My benefits', 'Employee', 'My benefits', 'heart.text.square', '_campus_app_may(text,text)', 23);
select _register_app_screen('hr', 'Benefits', 'Human Resources', 'Benefits', 'heart.text.square', '_app_menu_may(text,text)', 47);
select _register_app_screen('business_office', 'Benefit deductions', 'Payroll', 'Benefit deductions', 'heart.text.square', '_app_menu_may(text,text)', 40);
insert into app_stack_imports (stack, kind) values
  ('hr', 'benefit_family'),
  ('hr', 'benefit_choices')
on conflict do nothing;
insert into import_kinds (kind, title, description, who, columns, sort) values
  ('benefit_family', 'Family members on benefits', 'The spouse and children your employees cover today, one row each. Load Employees first. A name and a birth date only: leave Social Security numbers out.', 'Human Resources (Specialist and above)', '[{"name": "employee_id", "required": true, "type": "text", "help": "HR id.", "example": "E10442"}, {"name": "name", "required": true, "type": "text", "help": "", "example": "Pat Sample"}, {"name": "relation", "required": true, "type": "Spouse | Child", "help": "", "example": "Child"}, {"name": "born", "required": true, "type": "date YYYY-MM-DD", "help": "", "example": "2015-04-02"}]'::jsonb, 180),
  ('benefit_choices', 'Benefits people have now', 'What each employee has in the system you are leaving, one row for each plan. Set up the plan year under Benefits and load Family members first. A second person accepts them, and then the deductions start.', 'Human Resources (Specialist and above)', '[{"name": "employee_id", "required": true, "type": "text", "help": "HR id.", "example": "E10442"}, {"name": "plan_year", "required": true, "type": "text", "help": "The name you gave it under Benefits.", "example": "2026-2027"}, {"name": "plan", "required": true, "type": "text", "help": "Written the way it is under Benefits.", "example": "Sample Health HD"}, {"name": "covers", "required": false, "type": "Employee only | Employee and spouse | Employee and children | Employee and family", "help": "Blank means Employee only.", "example": "Employee and children"}, {"name": "yearly", "required": false, "type": "number", "help": "For a savings or spending account: the amount for the year.", "example": ""}, {"name": "starts", "required": false, "type": "date YYYY-MM-DD", "help": "Blank means the first day of the plan year.", "example": "2026-09-01"}]'::jsonb, 181)
on conflict (kind) do update set title = excluded.title, description = excluded.description, who = excluded.who, columns = excluded.columns, sort = excluded.sort;
update import_kinds set in_pieces = true where kind in ('benefit_family', 'benefit_choices');
revoke all on function people_my_benefits_screen(jsonb), people_benefits_screen(jsonb), payroll_benefits_screen(jsonb), payroll_benefits_todo(jsonb), people_benefits_todo(jsonb), payroll_on_benefits(bigint), _benefit_deductions(uuid[]), _publish_benefits(uuid[]), _benefit_spans(uuid), people_benefit_family_row(jsonb), people_benefit_choice_row(jsonb) from public, anon, authenticated;
select _hand_functions_to_app();
