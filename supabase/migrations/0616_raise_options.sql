-- 0616: raise options side by side (docs/work-orders/2026-12-24-wages-raises-benefits.md). Up to six ways to raise pay for next year,
-- each worked out person by person on this year's adopted pay plans (0571) and set beside the others. One becomes next year's draft
-- plans. Its cost, by account and with no one's name, goes to Finance, who may add it to next year's working budget and take it out again.
create table raise_options (
  id uuid primary key default gen_random_uuid(), school_year text not null check (school_year ~ '^\d{4}-\d{4}$'), name text not null check (length(trim(name)) between 2 and 60),
  share_percent numeric(5,2) check (share_percent between 0 and 60), status text not null default 'Open' check (status in ('Open', 'Chosen', 'Taken out')),
  created_by uuid references people(id) deferrable, created_at timestamptz not null default clock_timestamp(), chosen_by uuid references people(id) deferrable, chosen_at timestamptz, shared_by uuid references people(id) deferrable, shared_at timestamptz);
comment on table raise_options is 'A way to raise pay next year, to compare with others before anyone chooses (0616).';
select _org_table('raise_options');
create unique index raise_options_name on raise_options (org_id, school_year, lower(name)) where status <> 'Taken out';
create table raise_option_plans (
  id bigserial primary key, option uuid not null references raise_options(id) on delete cascade deferrable, plan uuid not null references pay_plans(id) on delete cascade deferrable,
  percent numeric(6,3) not null default 0 check (percent between 0 and 50), flat numeric(10,2) not null default 0 check (flat >= 0), step_up boolean not null default true, unique (option, plan));
comment on table raise_option_plans is 'What an option does to one pay plan: a percent, a flat amount in the plan''s own unit, and whether people move up a step (0616).';
select _org_table('raise_option_plans');
create table raise_notices (
  id uuid primary key default gen_random_uuid(), option uuid references raise_options(id) on delete set null deferrable, fiscal_year int not null, name text not null, people int not null, pay numeric(14,2) not null, share numeric(14,2) not null default 0, lines jsonb not null, no_account numeric(14,2) not null default 0,
  version text, added jsonb, added_total numeric(14,2), added_by uuid references people(id) deferrable, added_at timestamptz, received_at timestamptz not null default now(), withdrawn_at timestamptz, withdrawn text);
comment on table raise_notices is 'The cost of a raise Human Resources shared: totals by account, and no names (0616). added is what went into the working budget, so it can come out again. withdrawn says what Human Resources did to the option since they sent it.';
select _org_table('raise_notices');
create unique index raise_notices_option on raise_notices (org_id, option);
select _legal_hold_guard_on(t) from unnest(array['raise_options', 'raise_option_plans', 'raise_notices']::regclass[]) t;
create policy hr_reads on raise_options for select to authenticated using ((select hr_staff()));
create policy hr_reads on raise_option_plans for select to authenticated using ((select hr_staff()));
create policy finance_reads on raise_notices for select to authenticated using ((select finance_staff()));
create policy superintendent_reads on raise_options for select to authenticated using ((select reads_all()));
create policy superintendent_reads on raise_option_plans for select to authenticated using ((select reads_all()));
create policy superintendent_reads on raise_notices for select to authenticated using ((select reads_all()));

create function _year_before(p text) returns text language sql immutable set search_path = public as $$ select (left(p, 4)::int - 1) || '-' || left(p, 4) $$;

-- Everyone on this year's adopted plans under every option: what they are paid now, and what they would be. A step goes to the next one the
-- plan has. A range moves with its raise, and the person's pay stays inside it, the way copy_pay_plan and place_people do it.
create function _raise_people(p_year text, p_option uuid default null) returns table (option uuid, plan uuid, person uuid, was numeric, now_ numeric, floor_ numeric)
language sql stable security definer set search_path = public set enable_nestloop = off set jit = off as $$
  with b as (select id, kind, basis, raise_of from pay_plans where org_id = current_org() and status = 'Approved' and school_year = _year_before(p_year)),
  ppl as materialized (select b.id as plan, b.kind, b.basis, b.raise_of, x.person, x.grade, x.step, x.amount, x.fte, x.days, x.hours, x.extra, x.new_year, x.floor_ from b cross join lateral _pay_plan_people(b.id) x where x.amount is not null and x.new_year is not null),
  ln as (select l.plan, l.grade, l.step, lead(l.amount) over (partition by l.plan, l.grade order by l.step) as next_, l.low, l.middle, l.high from pay_plan_lines l where l.plan in (select id from b)),
  o as (select r.id, z.plan, z.percent, z.flat, z.step_up from raise_options r join raise_option_plans z on z.option = r.id where r.org_id = current_org() and r.school_year = p_year and case when p_option is null then r.status <> 'Taken out' else r.id = p_option end)
  select o.id, p.plan, p.person, p.new_year, _yearly(p.basis, k.amount, p.fte, p.days, p.hours) + p.extra, p.floor_
    from ppl p join o on o.plan = p.plan left join ln on ln.plan = p.plan and ln.grade = p.grade and ln.step is not distinct from p.step
    cross join lateral (select case p.basis when 'Yearly' then 0 else 2 end as d) q
    cross join lateral (select case p.kind when 'Steps' then round(coalesce(case when o.step_up then ln.next_ end, p.amount) * (1 + o.percent / 100) + o.flat, q.d)
        else least(round(greatest(ln.high, p.amount) * (1 + o.percent / 100) + o.flat, q.d), greatest(round(ln.low * (1 + o.percent / 100) + o.flat, q.d), round(p.amount + case p.raise_of when 'Their own pay' then p.amount else ln.middle end * o.percent / 100 + o.flat, 2))) end as amount) k $$;

create function _raise_check(p_id uuid, out a jsonb, out r raise_options) language plpgsql security definer set search_path = public as $$
begin
  a := authorize('people.pay_plan.edit', 'human_resources');
  if not (a ->> 'allowed')::boolean then return; end if;
  select * into r from raise_options where id = p_id and org_id = current_org() for update;
  if r.id is null or r.status = 'Taken out' then a := refuse('people.pay_plan.edit', 'That option is not on the list any more. Open Raise options again.');
  elsif r.status = 'Chosen' then a := refuse('people.pay_plan.edit', 'That option was chosen, so it stays as it is. Change next year''s plans under Pay plans.', r.name); end if;
end $$;

-- Figures Finance was given stop being true when the option changes, so Finance is told, and can't add them until they are sent again
create function _raise_unshare(p_id uuid, p_what text) returns void language plpgsql security definer set search_path = public as $$
begin
  if not exists (select 1 from raise_options where id = p_id and shared_at is not null) then return; end if;
  update raise_options set shared_at = null, shared_by = null where id = p_id;
  perform _publish('people.raise_option.withdrawn', jsonb_build_object('option', p_id, 'what', p_what), null);
end $$;

-- One raise for every plan. set_raise_for_plan changes it for one of them.
create function save_raise_option(p_id uuid, p_name text, p_school_year text, p_percent numeric default 0, p_flat_year numeric default 0, p_flat_day numeric default 0, p_flat_hour numeric default 0, p_step boolean default true, p_share numeric default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; e record; id_ uuid;
begin
  if p_id is not null then select * into e from _raise_check(p_id); a := e.a; p_school_year := coalesce((e.r).school_year, p_school_year); else a := authorize('people.pay_plan.edit', 'human_resources'); end if;
  if not (a ->> 'allowed')::boolean then return a; end if;
  if length(trim(coalesce(p_name, ''))) < 2 then return refuse('people.pay_plan.edit', 'The option has no name. Give it a short one, like 3 percent.'); end if;
  if coalesce(p_school_year, '') !~ '^\d{4}-\d{4}$' then return refuse('people.pay_plan.edit', 'Write the school year the raise starts in like 2027-2028. Then save it again.'); end if;
  if not exists (select 1 from pay_plans where org_id = current_org() and status = 'Approved' and school_year = _year_before(p_school_year)) then return refuse('people.pay_plan.edit', format('No pay plan is adopted for %s, so there is nothing to raise. Approve this year''s plans under Pay plans first.', _year_before(p_school_year))); end if;
  if coalesce(p_percent, 0) not between 0 and 50 or least(coalesce(p_flat_year, 0), coalesce(p_flat_day, 0), coalesce(p_flat_hour, 0)) < 0 or coalesce(p_share, 0) not between 0 and 60 then return refuse('people.pay_plan.edit', 'A raise is 0 to 50 percent, and no amount is below zero. The district''s share is 0 to 60 percent of the extra pay.'); end if;
  if p_id is null and (select count(*) from raise_options where org_id = current_org() and school_year = p_school_year and status <> 'Taken out') >= 6 then return refuse('people.pay_plan.edit', 'Six options are here already, which is what fits side by side. Take one out first.'); end if;
  begin
    if p_id is null then insert into raise_options (school_year, name, share_percent, created_by) values (p_school_year, trim(p_name), p_share, current_person_id()) returning id into id_;
    else update raise_options set name = trim(p_name), share_percent = p_share where id = p_id returning id into id_; perform _raise_unshare(id_, 'changed it'); end if;
  exception when unique_violation then return refuse('people.pay_plan.edit', 'An option by that name is here already. Give this one another name.', p_name);
    when check_violation then return refuse('people.pay_plan.edit', 'That name is too long. Keep it to 60 letters.', left(p_name, 80)); end;
  insert into raise_option_plans (option, plan, percent, flat, step_up)
    select id_, id, coalesce(p_percent, 0), coalesce(case basis when 'Yearly' then p_flat_year when 'Daily' then p_flat_day else p_flat_hour end, 0), coalesce(p_step, true) from pay_plans where org_id = current_org() and status = 'Approved' and school_year = _year_before(p_school_year)
    on conflict (option, plan) do update set percent = excluded.percent, flat = excluded.flat, step_up = excluded.step_up;
  return a || jsonb_build_object('id', id_);
end $$;
create function set_raise_for_plan(p_id uuid, p_plan uuid, p_percent numeric, p_flat numeric default 0, p_step boolean default true) returns jsonb language plpgsql security definer set search_path = public as $$
declare e record;
begin
  select * into e from _raise_check(p_id);
  if not (e.a ->> 'allowed')::boolean then return e.a; end if;
  if coalesce(p_percent, 0) not between 0 and 50 or coalesce(p_flat, 0) < 0 then return refuse('people.pay_plan.edit', 'A raise is 0 to 50 percent, and no amount is below zero. Fix it and save again.', (e.r).name); end if;
  update raise_option_plans set percent = coalesce(p_percent, 0), flat = coalesce(p_flat, 0), step_up = coalesce(p_step, true) where option = p_id and plan = p_plan;
  if not found then return refuse('people.pay_plan.edit', 'That pay plan is not in this comparison. Choose one that is adopted for this year.', (e.r).name); end if;
  perform _raise_unshare(p_id, 'changed it');
  return e.a;
end $$;
create function take_out_raise_option(p_id uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare e record;
begin
  select * into e from _raise_check(p_id);
  if not (e.a ->> 'allowed')::boolean then return e.a; end if;
  update raise_options set status = 'Taken out' where id = p_id;
  perform _raise_unshare(p_id, 'took it off the list');
  return e.a;
end $$;

-- Next year's plans from an option: a draft copy of each plan with its raise, and everyone placed. Nobody is paid from it until the Board
-- adopts it and a Director approves it, as with any plan.
create function choose_raise_option(p_id uuid) returns jsonb language plpgsql security definer set search_path = public set enable_nestloop = off as $$
declare e record; z record; r jsonb; n int := 0; placed int := 0; id_ uuid; old text;
begin
  select * into e from _raise_check(p_id);
  if not (e.a ->> 'allowed')::boolean then return e.a; end if;
  select string_agg(q.name, ' and ' order by q.name) into old from raise_option_plans o join pay_plans b on b.id = o.plan join pay_plans q on q.org_id = b.org_id and lower(q.name) = lower(b.name) and q.school_year = (e.r).school_year and q.status <> 'Put away' where o.option = p_id;
  if old is not null then return refuse('people.pay_plan.edit', format('%s already has a plan for %s. Put it away under Pay plans first, so there is only one.', old, (e.r).school_year), (e.r).name); end if;
  for z in select o.*, b.kind, b.name, b.raise_of, case b.basis when 'Yearly' then 0 else 2 end as d from raise_option_plans o join pay_plans b on b.id = o.plan where o.option = p_id and b.status = 'Approved' order by b.name loop
    r := copy_pay_plan(z.plan, (e.r).school_year, z.percent, z.flat);
    if not (r ->> 'allowed')::boolean then raise exception 'raise_option' using hint = r ->> 'reason'; end if;
    id_ := (r ->> 'id')::uuid; n := n + 1;
    r := place_people(id_);
    placed := placed + coalesce((r ->> 'placed')::int, 0);
    -- place_people works a range from the pay rate on file, where there is one. This starts from the pay this year's plan gives, as the comparison did.
    if z.kind = 'Ranges' then update pay_placements p set amount = least(round(greatest(o.high, b.amount) * (1 + z.percent / 100) + z.flat, z.d), greatest(l.low, round(b.amount + case z.raise_of when 'Their own pay' then b.amount else o.middle end * z.percent / 100 + z.flat, 2)))
      from pay_placements b, pay_plan_lines l, pay_plan_lines o where p.plan = id_ and b.plan = z.plan and b.person = p.person and b.grade = p.grade and l.plan = id_ and l.grade = p.grade and o.plan = z.plan and o.grade = p.grade; end if;
    if not z.step_up then update pay_placements p set step = b.step, why = 'Same step: this raise moves no one up' from pay_placements b where p.plan = id_ and b.plan = z.plan and b.person = p.person and b.grade = p.grade and b.step < p.step; end if;
  end loop;
  if n = 0 then return refuse('people.pay_plan.edit', 'None of this option''s pay plans is adopted any more. Open Pay plans to see what changed.', (e.r).name); end if;
  update raise_options set status = 'Chosen', chosen_by = current_person_id(), chosen_at = now() where id = p_id;
  return e.a || jsonb_build_object('plans', n, 'placed', placed, 'say', format('%s for %s, with %s placed. Check them under Pay plans.', _n_words(n, 'draft plan', 'draft plans'), (e.r).school_year, _n_words(placed, 'person', 'people')));
end $$;

-- To Finance: totals by the account each position is paid from. No one's name or pay goes.
create function share_raise_option(p_id uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('people.pay_plan.apply', 'human_resources'); r raise_options; t record;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into r from raise_options where id = p_id and org_id = current_org() for update;
  if r.id is null or r.status = 'Taken out' then return refuse('people.pay_plan.apply', 'That option is not on the list any more. Open Raise options again.'); end if;
  with x as (select y.person, y.now_ - y.was as more from _raise_people(r.school_year, p_id) y),
    seat as (select distinct on (q.person) q.person, p.account from position_assignments q join positions p on p.id = q.position where q.org_id = current_org() and q.ends is null order by q.person, q.starts desc),
    s as (select seat.account, sum(x.more) as amt, count(*) as n from x left join seat on seat.person = x.person group by 1)
  select coalesce(sum(n), 0)::int as people, coalesce(sum(amt), 0) as pay, coalesce(jsonb_agg(jsonb_build_object('account', account, 'pay', amt) order by amt desc) filter (where account is not null and amt <> 0), '[]') as lines, coalesce(sum(amt) filter (where account is null), 0) as none_ into t from s;
  if t.people = 0 then return refuse('people.pay_plan.apply', 'No one is counted in this option, so there is nothing to send. Place people on this year''s plans first.', r.name); end if;
  perform _publish('people.raise_option.shared', jsonb_build_object('option', p_id, 'school_year', r.school_year, 'fiscal_year', right(r.school_year, 4)::int, 'name', r.name, 'people', t.people, 'pay', t.pay, 'share', round(t.pay * coalesce(r.share_percent, 0) / 100, 2), 'lines', t.lines, 'no_account', t.none_), null);
  update raise_options set shared_by = current_person_id(), shared_at = now() where id = p_id;
  return a || jsonb_build_object('people', t.people, 'pay', t.pay);
end $$;

-- ---------------------------------------------------------------- the screen, for the website and the phone
create function people_raise_options_screen(p_args jsonb) returns jsonb language plpgsql stable security definer set search_path = public set jit = off as $$
declare y text := coalesce(p_args ->> 'ref', _next_year()); ed boolean := _hr_at_least(2); may_share boolean := check_authority(current_person_id(), 'people.pay_plan.apply', 'human_resources') is null; acts jsonb := '[]'; secs jsonb; plans jsonb; t record; fields jsonb; bases text[]; o jsonb; names text[]; web boolean := coalesce((p_args ->> 'web')::boolean, false);
begin
  if not _hr_sees() then return null; end if;
  if y !~ '^\d{4}-\d{4}$' then return null; end if;
  select coalesce(jsonb_agg(jsonb_build_object('value', id, 'label', name) order by name), '[]'), coalesce(array_agg(distinct basis), '{}') into plans, bases from pay_plans where org_id = current_org() and status = 'Approved' and school_year = _year_before(y);
  if plans = '[]' then return jsonb_build_object('intro', 'Compare ways to raise pay before anyone chooses one.', 'private', true, 'empty', format('No pay plan is adopted for %s yet. Approve this year''s plans under Pay plans, then compare raises here.', _year_before(y)), 'tiles', '[]'::jsonb, 'sections', '[]'::jsonb, 'actions', '[]'::jsonb); end if;
  with p as materialized (select * from _raise_people(y)),
    s as (select r.*, x.* from raise_options r left join lateral (select count(*)::int n, coalesce(sum(was), 0) was, coalesce(sum(now_), 0) now_, min(now_ - was) lo, max(now_ - was) hi, avg(now_ - was) av, count(*) filter (where now_ < floor_)::int under, count(*) filter (where now_ <= was)::int same from p where p.option = r.id) x on true where r.org_id = current_org() and r.school_year = y and r.status <> 'Taken out'),
    c as (select s.*, now_ - was as more, round((now_ - was) * coalesce(share_percent, 0) / 100, 2) as extra from s)
  select jsonb_agg(jsonb_build_object('id', id, 'name', name, 'status', status, 'share_percent', share_percent, 'n', n, 'was', was, 'more', more, 'extra', extra, 'all', more + extra, 'lo', lo, 'hi', hi, 'av', av, 'under', under, 'same', same, 'shared', shared_at,
      'plans', (select jsonb_agg(jsonb_build_object('plan', z.plan, 'name', q.name, 'basis', q.basis, 'kind', q.kind, 'percent', z.percent, 'flat', z.flat, 'step', z.step_up, 'cost', (select coalesce(sum(now_ - was), 0) from p where p.option = c.id and p.plan = z.plan)) order by q.name) from raise_option_plans z join pay_plans q on q.id = z.plan where z.option = c.id)) order by created_at), array_agg(name order by created_at)
    into o, names from c;
  o := coalesce(o, '[]');
  select count(distinct x.person) into t from pay_placements x join pay_plans q on q.id = x.plan where q.org_id = current_org() and q.status = 'Approved' and q.school_year = _year_before(y);
  fields := jsonb_build_array(_gc_f('p_name', 'Name', 'text', true, null, '{"help":"Short, like 3 percent, or Steps only."}'), _gc_f('p_percent', 'Raise, percent', 'number', false, '0', '{"as":"number"}'))
    || case when 'Yearly' = any (bases) then jsonb_build_array(_gc_f('p_flat_year', 'And a flat amount a year', 'number', false, '0', '{"as":"number","help":"For pay set by the year."}')) else '[]'::jsonb end
    || case when 'Daily' = any (bases) then jsonb_build_array(_gc_f('p_flat_day', 'And a flat amount a day', 'number', false, '0', '{"as":"number","help":"For pay set by the day."}')) else '[]'::jsonb end
    || case when 'Hourly' = any (bases) then jsonb_build_array(_gc_f('p_flat_hour', 'And a flat amount an hour', 'number', false, '0', '{"as":"number","help":"For pay set by the hour."}')) else '[]'::jsonb end
    || jsonb_build_array(_gc_f('p_step', 'Does everyone move up a step?', 'yesno', false, 'Yes', '{"as":"bool"}'), _gc_f('p_share', 'District''s share on the extra pay, percent', 'number', false, null, '{"as":"number","help":"Retirement, Medicare and workers'' compensation that follow pay. Ask Payroll. Leave it empty to count pay alone."}'));
  if ed then acts := jsonb_build_array(_gc_a('new', 'Add an option', 'save_raise_option', jsonb_build_object('p_id', null, 'p_school_year', y), fields, '{"done":"Added.","style":"primary"}')); end if;
  secs := jsonb_build_array(_gc_sec('Side by side', (select jsonb_agg(_gc_row(jsonb_build_object('id', x ->> 'id', 'title', x ->> 'name', 'value', _sc_money((x ->> 'all')::numeric),
        'detail', concat_ws(' · ', case when (x ->> 'was')::numeric > 0 then _sc_pct(100 * (x ->> 'more')::numeric / (x ->> 'was')::numeric) || ' more pay' end, 'average ' || _sc_money((x ->> 'av')::numeric), case when (x ->> 'under')::int > 0 then _n_words((x ->> 'under')::int, 'person', 'people') || ' under the State''s minimum' end),
        'status', case when x ->> 'status' = 'Chosen' then 'Chosen' when x ->> 'shared' is not null then 'Sent to Finance' end, 'tone', case when x ->> 'status' = 'Chosen' then 'ok' end,
        'facts', jsonb_build_array(jsonb_build_array('More pay', _sc_money((x ->> 'more')::numeric)), jsonb_build_array('District''s share on it', case when x ->> 'share_percent' is not null then format('%s, at %s percent', _sc_money((x ->> 'extra')::numeric), trim_scale((x ->> 'share_percent')::numeric)) else 'Not counted' end), jsonb_build_array('Smallest raise', _sc_money((x ->> 'lo')::numeric)), jsonb_build_array('Largest raise', _sc_money((x ->> 'hi')::numeric)), jsonb_build_array('No raise at all', case when (x ->> 'same')::int > 0 then _n_words((x ->> 'same')::int, 'person', 'people') end))
          || (select jsonb_agg(jsonb_build_array(q ->> 'name', concat_ws(', ', case when (q ->> 'percent')::numeric > 0 then trim_scale((q ->> 'percent')::numeric) || ' percent' end, case when (q ->> 'flat')::numeric > 0 then _pay_amount(q ->> 'basis', (q ->> 'flat')::numeric) || case when q ->> 'basis' = 'Yearly' then ' each' else '' end end, case when q ->> 'kind' = 'Steps' then case when (q ->> 'step')::boolean then 'a step up' else 'the same step' end end, 'costs ' || _sc_money((q ->> 'cost')::numeric)))) from jsonb_array_elements(x -> 'plans') q),
        'actions', case when ed and x ->> 'status' = 'Open' then
             jsonb_build_array(_gc_a('choose', 'Make next year''s plans', 'choose_raise_option', jsonb_build_object('p_id', x ->> 'id'), '[]', jsonb_build_object('confirm', format('Start draft pay plans for %s with this raise and place everyone on them? Nobody''s pay changes until the Board adopts them.', y), 'done', '{say}')))
             || case when jsonb_array_length(plans) > 1 then jsonb_build_array(_gc_a('one', 'Change it for one pay plan', 'set_raise_for_plan', jsonb_build_object('p_id', x ->> 'id'), jsonb_build_array(_gc_f('p_plan', 'Pay plan', 'choice', true, null, jsonb_build_object('options', plans)), _gc_f('p_percent', 'Raise, percent', 'number', false, '0', '{"as":"number"}'), _gc_f('p_flat', 'And a flat amount', 'number', false, '0', '{"as":"number","help":"By the year, day or hour, the way that plan pays."}'), _gc_f('p_step', 'Do they move up a step?', 'yesno', false, 'Yes', '{"as":"bool"}')), '{"done":"Saved."}')) else '[]'::jsonb end
             || jsonb_build_array(_gc_a('edit', 'Change it for everyone', 'save_raise_option', jsonb_build_object('p_id', x ->> 'id', 'p_school_year', y), (select jsonb_agg(case f ->> 'name' when 'p_name' then f || jsonb_build_object('value', x ->> 'name') when 'p_percent' then f || jsonb_build_object('value', trim_scale((x -> 'plans' -> 0 ->> 'percent')::numeric)::text) when 'p_share' then f || jsonb_strip_nulls(jsonb_build_object('value', trim_scale((x ->> 'share_percent')::numeric)::text))
                 when 'p_step' then f || jsonb_build_object('value', case when (x -> 'plans' -> 0 ->> 'step')::boolean then 'Yes' else 'No' end) else f || jsonb_build_object('value', coalesce((select trim_scale(max((q ->> 'flat')::numeric))::text from jsonb_array_elements(x -> 'plans') q where q ->> 'basis' = case f ->> 'name' when 'p_flat_year' then 'Yearly' when 'p_flat_day' then 'Daily' else 'Hourly' end), '0')) end order by n) from jsonb_array_elements(fields) with ordinality g(f, n)), '{"done":"Saved."}'),
             _gc_a('out', 'Take it out', 'take_out_raise_option', jsonb_build_object('p_id', x ->> 'id'), '[]', '{"style":"destructive","done":"Taken out."}')) else '[]'::jsonb end
          || case when may_share then jsonb_build_array(_gc_a('share', case when x ->> 'shared' is null then 'Send the cost to Finance' else 'Send it to Finance again' end, 'share_raise_option', jsonb_build_object('p_id', x ->> 'id'), '[]', '{"confirm":"Finance gets the total for each account, and no names. Send it?","done":"Sent to Finance."}')) else '[]'::jsonb end)) order by n)
      from jsonb_array_elements(o) with ordinality w(x, n)), 'No option yet. Add two or three and they show side by side.',
      case when jsonb_array_length(o) > 0 then jsonb_build_object('footer', 'Pay for a full year, before benefits, for people on this year''s adopted plans. A person whose year is too short to count keeps their step in the plan itself.',
        'table', _sc_table(array['Each option'] || names, (select jsonb_agg(z.r order by z.k) from (
            select v.k, jsonb_build_array(v.label) || (select jsonb_agg(case v.k when 1 then _sc_money((x ->> 'more')::numeric) when 2 then case when x ->> 'share_percent' is null then 'Not counted' else _sc_money((x ->> 'extra')::numeric) end when 3 then _sc_money((x ->> 'all')::numeric) when 4 then case when (x ->> 'was')::numeric > 0 then _sc_pct(100 * (x ->> 'more')::numeric / (x ->> 'was')::numeric) else '' end
                when 5 then _sc_money((x ->> 'av')::numeric) when 6 then _sc_money((x ->> 'lo')::numeric) when 7 then _sc_money((x ->> 'hi')::numeric) else x ->> 'under' end order by n) from jsonb_array_elements(o) with ordinality w(x, n)) as r
              from (values (1, 'More pay'), (2, 'District''s share on it'), (3, 'In all'), (4, 'Pay goes up'), (5, 'Average raise'), (6, 'Smallest raise'), (7, 'Largest raise'), (8, 'Under the State''s minimum')) v(k, label)) z)))
      else '{}'::jsonb end));
  if jsonb_array_length(o) > 0 then
    -- What someone would earn: the pay grade with the most people on each stepped plan, at the start and after 5, 10, 15 and 20 years
    secs := secs || jsonb_build_array(_gc_sec('What a person would earn', (select jsonb_agg(_gc_row(jsonb_build_object('id', g.plan || ':' || g.step, 'title', format('%s, step %s', g.grade, g.step), 'value', _pay_amount(g.basis, g.amount), 'detail', 'now',
          'facts', (select jsonb_agg(jsonb_build_array(x ->> 'name', _pay_amount(g.basis, round(coalesce(case when (q ->> 'step')::boolean then g.next_ end, g.amount) * (1 + (q ->> 'percent')::numeric / 100) + (q ->> 'flat')::numeric, case g.basis when 'Yearly' then 0 else 2 end))) order by n) from jsonb_array_elements(o) with ordinality w(x, n), jsonb_array_elements(x -> 'plans') q where q ->> 'plan' = g.plan::text))) order by g.name, g.step)
        from (select l.*, q.name, q.basis, lead(l.amount) over (partition by l.plan, l.grade order by l.step) next_ from pay_plans q join pay_plan_lines l on l.plan = q.id
               where q.org_id = current_org() and q.status = 'Approved' and q.school_year = _year_before(y) and q.kind = 'Steps' and l.grade = (select z.grade from pay_placements z where z.plan = q.id group by 1 order by count(*) desc, 1 limit 1)) g where g.step in (0, 5, 10, 15, 20)), 'These plans have no steps.', '{"footer":"The pay grade with the most people on each plan. Next year they are a step further on, unless the option holds steps."}'));
  end if;
  return jsonb_build_object('intro', format('Compare ways to raise pay for %s before anyone chooses one.', y), 'private', true,
    'note', case when exists (select 1 from raise_options where org_id = current_org() and school_year = y and status = 'Chosen') then format('Next year''s draft plans came from %s. Change them under Pay plans.', (select name from raise_options where org_id = current_org() and school_year = y and status = 'Chosen' order by chosen_at desc limit 1)) end,
    'tiles', jsonb_build_array(_gc_tile('People on this year''s plans', _sc_int(t.count)), _gc_tile('Not on an adopted plan', _sc_int(greatest((select count(*) from hr_employees where org_id = current_org() and status <> 'Terminated') - t.count, 0)), null, 'No option counts them'),
      _gc_tile('Lowest cost', case when jsonb_array_length(o) > 0 then _sc_money((select min((x ->> 'all')::numeric) from jsonb_array_elements(o) x)) else 'None yet' end), _gc_tile('Highest cost', case when jsonb_array_length(o) > 0 then _sc_money((select max((x ->> 'all')::numeric) from jsonb_array_elements(o) x)) else 'None yet' end)),
    'actions', acts, 'sections', secs);
end $$;
select _register_provider('screen', 'people.raise_options', 'people', 'people_raise_options_screen(jsonb)', 'hr/Raise options');
insert into app_menu_screens (stack, screen, needs) values
  ('hr', 'Raise options', array[]::text[]);
select _register_app_screen('hr', 'Raise options', 'Human Resources', 'Raise options', 'arrow.up.right.circle', '_app_menu_may(text,text)', 45);
update app_screens set sort = 46 where stack = 'hr' and screen = 'Service records';

-- ---------------------------------------------------------------- what Finance does with it
create function finance_on_raise_option(p_event bigint) returns void language plpgsql security definer set search_path = public as $$
declare e events;
begin
  select * into e from events where id = p_event;
  -- One already in the budget stays as it was added, so taking it out takes out the same amounts
  insert into raise_notices (option, org_id, fiscal_year, name, people, pay, share, lines, no_account, received_at)
    select (e.payload ->> 'option')::uuid, e.org_id, (e.payload ->> 'fiscal_year')::int, e.payload ->> 'name', (e.payload ->> 'people')::int, (e.payload ->> 'pay')::numeric, (e.payload ->> 'share')::numeric, e.payload -> 'lines', (e.payload ->> 'no_account')::numeric, now()
  on conflict (org_id, option) do update set fiscal_year = excluded.fiscal_year, name = excluded.name, people = excluded.people, pay = excluded.pay, share = excluded.share, lines = excluded.lines, no_account = excluded.no_account, received_at = excluded.received_at, withdrawn_at = null, withdrawn = null;
end $$;
create function finance_on_raise_withdrawn(p_event bigint) returns void language sql security definer set search_path = public as $$
  update raise_notices n set withdrawn_at = now(), withdrawn = e.payload ->> 'what' from events e where e.id = p_event and n.org_id = e.org_id and n.option = (e.payload ->> 'option')::uuid $$;
insert into subscriptions (stack, pattern, purpose, handler) values ('finance', 'people.raise_option.shared', 'What a raise would cost, by account and with no names, for next year''s budget', 'finance_on_raise_option'),
  ('finance', 'people.raise_option.withdrawn', 'Human Resources changed a raise it had sent, or took it back', 'finance_on_raise_withdrawn') on conflict do nothing;

-- The raise goes on the accounts that pay people now. The district's share goes on the benefit account with the same fund, function and
-- campus where there is one (6141 to 6149), and otherwise on the account Finance names.
create function add_raise_to_budget(p_id uuid, p_share_account text default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('finance.budget.prepare', dept_for('accounts_payable')); n raise_notices; v budget_versions; rest uuid; put jsonb; gone int; left_ numeric;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into n from raise_notices where id = p_id and org_id = current_org() for update;
  if n.id is null then return refuse('finance.budget.prepare', 'Human Resources has not sent that raise. Open the forecast again to see what they sent.'); end if;
  if n.withdrawn_at is not null then return refuse('finance.budget.prepare', format('Human Resources %s after sending it, so these figures are old. Ask them to send it again.', n.withdrawn), n.name); end if;
  select * into v from budget_versions where org_id = current_org() and fiscal_year = n.fiscal_year and kind = 'Working' and status = 'Open' order by created_at desc limit 1;
  if v.id is null then return refuse('finance.budget.prepare', format('There is no working budget for fiscal year %s. Start one under Next year''s budget, then add the raise.', n.fiscal_year), n.name); end if;
  -- One that went into an earlier version, now proposed or locked, can go into this one too
  if n.version = v.id then return refuse('finance.budget.prepare', format('%s is in %s already. Take it out first if the figures changed.', n.name, n.version), n.name); end if;
  if exists (select 1 from raise_notices where org_id = current_org() and version = v.id) then return refuse('finance.budget.prepare', 'Another raise is in next year''s budget already, and two would count twice. Take that one out first.', n.name); end if;
  if nullif(trim(p_share_account), '') is not null then
    rest := record_id('account_code', trim(p_share_account));
    if rest is null then return refuse('finance.budget.prepare', format('There is no account %s. Choose one from the chart of accounts.', trim(p_share_account)), n.name); end if;
  end if;
  with l as (select (x ->> 'account')::uuid as account, (x ->> 'pay')::numeric as pay from jsonb_array_elements(n.lines) x),
    known as (select l.*, r.data -> 'fasrg' as f from l join records r on r.id = l.account and r.kind = 'account_code'),
    share as (select coalesce(b.id, rest) as account, sum(round(k.pay * case when n.pay <> 0 then n.share / n.pay else 0 end, 2)) as amt from known k
                left join lateral (select r.id from records r where r.kind = 'account_code' and r.data -> 'fasrg' ->> 'object' between '6141' and '6149' and r.data -> 'fasrg' ->> 'fund' = k.f ->> 'fund' and r.data -> 'fasrg' ->> 'function' = k.f ->> 'function' and r.data -> 'fasrg' ->> 'org' = k.f ->> 'org' order by r.data -> 'fasrg' ->> 'object', r.key limit 1) b on true group by 1),
    al as (select account, sum(amt) as amt from (select account, pay as amt from known union all select account, amt from share where account is not null) q group by 1 having sum(amt) <> 0)
  select jsonb_agg(jsonb_build_object('account', account, 'amount', amt)), n.pay + n.share - coalesce(sum(amt), 0) into put, left_ from al;
  if put is null then return refuse('finance.budget.prepare', 'None of the positions in this raise has an account yet, so nothing was added. Set each position''s account in Human Resources first.', n.name); end if;
  if exists (select 1 from jsonb_array_elements(put) x left join budget_version_lines b on b.version = v.id and b.account = (x ->> 'account')::uuid where coalesce(b.amount, 0) + (x ->> 'amount')::numeric < 0) then return refuse('finance.budget.prepare', 'That would take a line below zero. Check the raise with Human Resources before adding it.', n.name); end if;
  insert into budget_version_lines (version, account, organization, amount, justification, requested_by, requested_at)
    select v.id, r.id, r.data -> 'fasrg' ->> 'org', (x ->> 'amount')::numeric, 'Raise: ' || n.name, current_person_id(), now() from jsonb_array_elements(put) x join records r on r.id = (x ->> 'account')::uuid
  on conflict (org_id, version, account) do update set amount = budget_version_lines.amount + excluded.amount, justification = concat_ws('. ', nullif(budget_version_lines.justification, ''), excluded.justification), requested_by = excluded.requested_by, requested_at = excluded.requested_at;
  update raise_notices set version = v.id, added = put, added_total = n.pay + n.share, added_by = current_person_id(), added_at = now() where id = p_id;
  perform write_audit('finance.budget.prepare', 'Allowed', format('%s: %s added to %s, %s not placed', n.name, n.pay + n.share - left_, v.id, left_));
  return a || jsonb_build_object('version', v.id, 'left', left_, 'say', format('Added to %s.', v.id) || case when left_ >= 0.01 then format(' %s has no account, so add it by hand.', _sc_money(left_)) else '' end);
end $$;
create function take_raise_from_budget(p_id uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('finance.budget.prepare', dept_for('accounts_payable')); n raise_notices;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into n from raise_notices where id = p_id and org_id = current_org() for update;
  if n.version is null then return refuse('finance.budget.prepare', 'That raise is not in a budget. Nothing was changed.'); end if;
  if not exists (select 1 from budget_versions where id = n.version and status = 'Open') then return refuse('finance.budget.prepare', format('%s is locked, so the raise stays in it. Change the next version instead.', n.version), n.name); end if;
  if exists (select 1 from jsonb_array_elements(n.added) x left join budget_version_lines b on b.version = n.version and b.account = (x ->> 'account')::uuid where coalesce(b.amount, 0) < (x ->> 'amount')::numeric) then return refuse('finance.budget.prepare', 'A line was cut below what the raise put there, so it can''t come out by itself. Change those lines by hand.', n.name); end if;
  update budget_version_lines b set amount = b.amount - (x ->> 'amount')::numeric, justification = nullif(regexp_replace(replace(b.justification, 'Raise: ' || n.name, ''), '\. $', ''), ''), requested_by = current_person_id(), requested_at = now()
    from jsonb_array_elements(n.added) x where b.version = n.version and b.account = (x ->> 'account')::uuid;
  update raise_notices set version = null, added = null, added_total = null, added_by = null, added_at = null where id = p_id;
  perform write_audit('finance.budget.prepare', 'Allowed', format('%s taken out of %s', n.name, n.version));
  return a;
end $$;

-- The forecast screen is where Finance prices raises already. It shows what Human Resources sent, with or without a forecast.
alter function finance_forecast_screen(jsonb) rename to _finance_forecast_base;
create function finance_forecast_screen(p_args jsonb) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare j jsonb := _finance_forecast_base(p_args); web boolean := coalesce((p_args ->> 'web')::boolean, false); may boolean := check_authority(current_person_id(), 'finance.budget.prepare', dept_for('accounts_payable')) is null; rows_ jsonb;
begin
  if j is null then return null; end if;
  select jsonb_agg(_gc_row(jsonb_build_object('id', n.id, 'title', n.name, 'value', _sc_money(n.pay + n.share), 'detail', format('%s, sent %s for %s', _n_words(n.people, 'person', 'people'), _gc_day((n.received_at at time zone _tz())::date), _fy(n.fiscal_year)), 'status', case when n.version is not null then 'In ' || n.version when n.withdrawn_at is not null then 'Out of date' end, 'tone', case when n.withdrawn_at is not null or n.version is not null and n.added_total <> n.pay + n.share then 'warn' else 'ok' end,
      'body', case when n.withdrawn_at is not null then format('Human Resources %s after sending it. Ask them to send it again.', n.withdrawn) when n.version is not null and n.added_total <> n.pay + n.share then 'Human Resources sent new figures since. Take it out of the budget and add it again.' end,
      'facts', jsonb_build_array(jsonb_build_array('In the budget', case when n.version is not null then _sc_money((select sum((x ->> 'amount')::numeric) from jsonb_array_elements(n.added) x)) end), jsonb_build_array('More pay', _sc_money(n.pay)), jsonb_build_array('District''s share on it', _sc_money(n.share)), jsonb_build_array('Positions with no account', case when n.no_account > 0 then _sc_money(n.no_account) end), jsonb_build_array('Next', case when may and not web then 'Finance adds it to the working budget on the K12 Stack website.' end)),
      'actions', case when not (may and web) or (n.version is null and n.withdrawn_at is not null) then '[]'::jsonb when n.version is null or not exists (select 1 from budget_versions v where v.id = n.version and v.status = 'Open') then jsonb_build_array(_gc_a('add', 'Add it to next year''s budget', 'add_raise_to_budget', jsonb_build_object('p_id', n.id), jsonb_build_array(_gc_f('p_share_account', 'Account for any of the district''s share that has none', 'text', false, null, '{"help":"The share goes on the benefit account beside each salary account. Name one here for the rest, or leave it empty."}')), '{"done":"{say}","style":"primary"}'))
        else jsonb_build_array(_gc_a('take', 'Take it out of the budget', 'take_raise_from_budget', jsonb_build_object('p_id', n.id), '[]', '{"confirm":"Take the same amounts back out of the working budget?","done":"Taken out."}')) end)) order by n.fiscal_year desc, n.received_at desc) into rows_
    from raise_notices n where n.org_id = current_org();
  if rows_ is null then return j; end if;
  return j || jsonb_build_object('sections', coalesce(j -> 'sections', '[]') || jsonb_build_array(_gc_sec('Raises Human Resources sent', rows_, null, '{"footer":"Totals by account. No one''s name or pay comes with them."}')));
end $$;
select _register_provider('screen', 'finance.forecast', 'finance', 'finance_forecast_screen(jsonb)', 'business_office/Forecast');
revoke all on function _year_before(text), _raise_people(text, uuid), _raise_check(uuid), people_raise_options_screen(jsonb), finance_on_raise_option(bigint), finance_on_raise_withdrawn(bigint), _raise_unshare(uuid, text), _finance_forecast_base(jsonb), finance_forecast_screen(jsonb) from public, anon, authenticated;
select _hand_functions_to_app();
