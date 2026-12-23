-- 0454: Similar districts, in Business and Finance (the gap plan of 2026-12-22, merge 2c).
--
-- What this district spends for each student beside districts like it, from the files the State publishes. Each district
-- loads the files itself; nothing is fetched and no copy is shared between districts. The year and whether the figures are
-- a budget or actual spending are on every screen, and the two are never mixed. A group picked by hand says why.

create table peer_districts (
  number text not null check (number ~ '^[0-9]{6}$'), year int not null, name text not null, region text, enrollment int not null check (enrollment > 0),
  value_per_student numeric, teachers numeric, teacher_pay numeric, fund_balance numeric, source text not null, saved_by uuid references people(id) deferrable, saved_at timestamptz not null default now()
);
select _org_table('peer_districts');
alter table peer_districts add primary key (org_id, number, year);
create table peer_money (
  number text not null, year int not null, basis text not null check (basis in ('Budget', 'Actual')), function text not null check (function ~ '^[0-9]{2}$'), grp text not null, object text not null default '', amount numeric(16,2) not null, source text not null,
  saved_by uuid references people(id) deferrable, saved_at timestamptz not null default now()
);
select _org_table('peer_money');
alter table peer_money add primary key (org_id, number, year, basis, function, grp, object);
create table peer_groups (
  id uuid primary key default gen_random_uuid(), name text not null, picked_by text not null check (picked_by in ('Enrollment', 'Region', 'Property value', 'By hand')), within numeric, members text[] not null default '{}', reason text,
  created_by uuid references people(id) deferrable, created_at timestamptz not null default now()
);
select _org_table('peer_groups');
select _legal_hold_guard_on(t) from unnest(array['peer_districts', 'peer_money', 'peer_groups']::regclass[]) t;
do $$ declare t text; begin
  foreach t in array array['peer_districts', 'peer_money', 'peer_groups'] loop
    execute format('create policy peer_read on %I for select to authenticated using ((select finance_staff()))', t);
    execute format('create policy superintendent_reads on %I for select to authenticated using ((select reads_all()))', t);
    execute format('grant select on %I to authenticated', t);
  end loop;
end $$;
insert into settings (org_id, key, value, basis, category, label, value_type, owner)
select o.id, 'district_number', '""', 'The six-digit number the State gives your district. It says which row in the State''s files is yours.', 'Finance', 'Your district''s six-digit state number', 'text', 'department:accounts_payable'
  from organizations o on conflict do nothing;

create function _peer_ours() returns text language sql stable security definer set search_path = public as $$ select nullif(_setting('district_number') #>> '{}', '') $$;
create function save_peer_district(p_fields jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('finance.forecast.edit', dept_for('accounts_payable')); n text := lpad(regexp_replace(coalesce(p_fields ->> 'number', ''), '\D', '', 'g'), 6, '0');
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if n = '000000' or (p_fields ->> 'year')::int is null or coalesce(p_fields ->> 'name', '') = '' or coalesce((p_fields ->> 'enrollment')::int, 0) <= 0 then return refuse('finance.forecast.edit', 'Something is missing. Each district needs its six-digit number, the year, its name and its enrollment.', p_fields ->> 'number'); end if;
  insert into peer_districts (number, year, name, region, enrollment, value_per_student, teachers, teacher_pay, fund_balance, source, saved_by)
    values (n, (p_fields ->> 'year')::int, p_fields ->> 'name', p_fields ->> 'region', (p_fields ->> 'enrollment')::int, (p_fields ->> 'value_per_student')::numeric, (p_fields ->> 'teachers')::numeric, (p_fields ->> 'teacher_pay')::numeric, (p_fields ->> 'fund_balance')::numeric, coalesce(p_fields ->> 'source', 'Loaded by the district'), current_person_id())
    on conflict (org_id, number, year) do update set name = excluded.name, region = coalesce(excluded.region, peer_districts.region), enrollment = excluded.enrollment, value_per_student = coalesce(excluded.value_per_student, peer_districts.value_per_student), teachers = coalesce(excluded.teachers, peer_districts.teachers),
      teacher_pay = coalesce(excluded.teacher_pay, peer_districts.teacher_pay), fund_balance = coalesce(excluded.fund_balance, peer_districts.fund_balance), source = excluded.source, saved_by = excluded.saved_by, saved_at = now();
  return a || jsonb_build_object('said', format('%s, %s', p_fields ->> 'name', _fy((p_fields ->> 'year')::int)));
end $$;
create function save_peer_money(p_number text, p_year int, p_basis text, p_function text, p_object text, p_amount numeric, p_source text) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('finance.forecast.edit', dept_for('accounts_payable')); n text := lpad(regexp_replace(coalesce(p_number, ''), '\D', '', 'g'), 6, '0'); g text := _fc_group(regexp_replace(coalesce(p_object, ''), '\D', '', 'g')); ob text;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if not exists (select 1 from peer_districts where org_id = current_org() and number = n and year = p_year) then return refuse('finance.forecast.edit', 'That district is not on file for that year. Load it and its enrollment first.', p_number); end if;
  if p_basis is null or p_basis not in ('Budget', 'Actual') then return refuse('finance.forecast.edit', 'The kind of figure is missing. Say whether it is Budget or Actual.', p_basis); end if;
  if not exists (select 1 from _fc_groups() where grp = g and kind = 'spending') then return refuse('finance.forecast.edit', 'That is not a spending object. Enter one from 6100 to 6600.', p_object); end if;
  ob := case when regexp_replace(coalesce(p_object, ''), '\D', '', 'g') ~ '^[0-9]{3}[1-9]$' then regexp_replace(p_object, '\D', '', 'g') else '' end;
  if exists (select 1 from peer_money x where x.org_id = current_org() and x.number = n and x.year = p_year and x.basis = p_basis and x.function = lpad(coalesce(p_function, '00'), 2, '0') and x.grp = g and (x.object = '') <> (ob = '') and x.amount <> 0) then
    return refuse('finance.forecast.edit', 'That group already has a figure loaded the other way: as one total, or by object code. Load one or the other, and enter 0 for the one you do not want.', p_object);
  end if;
  insert into peer_money (number, year, basis, function, grp, object, amount, source, saved_by) values (n, p_year, p_basis, lpad(coalesce(p_function, '00'), 2, '0'), g, ob, coalesce(p_amount, 0), coalesce(nullif(trim(p_source), ''), 'Loaded by the district'), current_person_id())
    on conflict (org_id, number, year, basis, function, grp, object) do update set amount = excluded.amount, source = excluded.source, saved_by = excluded.saved_by, saved_at = now();
  return a || jsonb_build_object('said', format('%s, %s %s, function %s', n, _fy(p_year), lower(p_basis), p_function));
end $$;
create function finance_peer_district_row(p_args jsonb) returns jsonb language sql security definer set search_path = public as $$
  select save_peer_district((select jsonb_object_agg(k, _cell(p_args, k)) from jsonb_object_keys(p_args) k)) $$;
create function finance_peer_money_row(p_args jsonb) returns jsonb language sql security definer set search_path = public as $$
  select save_peer_money(_cell(p_args, 'number'), _cell(p_args, 'year')::int, initcap(_cell(p_args, 'basis')), _cell(p_args, 'function'), _cell(p_args, 'object'), _cell(p_args, 'amount')::numeric, _cell(p_args, 'source')) $$;
select _register_provider('import_row', 'finance.peer_districts', 'finance', 'finance_peer_district_row(jsonb)', 'peer_districts');
select _register_provider('import_row', 'finance.peer_money', 'finance', 'finance_peer_money_row(jsonb)', 'peer_money');

-- Who is in a group for a year: worked out from the figures unless it was picked by hand
create function _peer_members(p_group uuid, p_year int) returns table (number text) language sql stable security definer set search_path = public as $$
  select d.number from peer_groups g join peer_districts d on d.org_id = g.org_id and d.year = p_year left join peer_districts o on o.org_id = g.org_id and o.number = _peer_ours() and o.year = p_year
   where g.org_id = current_org() and g.id = p_group and d.number is distinct from _peer_ours()
     and case g.picked_by when 'By hand' then d.number = any (g.members) when 'Region' then d.region = o.region
                          when 'Enrollment' then abs(d.enrollment - o.enrollment) <= o.enrollment * g.within / 100 else abs(d.value_per_student - o.value_per_student) <= o.value_per_student * g.within / 100 end $$;
create function save_peer_group(p_name text, p_picked_by text, p_within numeric default null, p_members text default null, p_reason text default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('finance.forecast.edit', dept_for('accounts_payable')); ms text[]; bad text;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if length(trim(coalesce(p_name, ''))) < 2 then return refuse('finance.forecast.edit', 'The group has no name. Give it one.'); end if;
  if p_picked_by is null or p_picked_by not in ('Enrollment', 'Region', 'Property value', 'By hand') then return refuse('finance.forecast.edit', 'Nothing was chosen. Choose how the group is picked.'); end if;
  if p_picked_by in ('Enrollment', 'Property value') and coalesce(p_within, 0) not between 1 and 100 then return refuse('finance.forecast.edit', 'The group needs a limit. Say how close: within 1 to 100 percent of your district.'); end if;
  if p_picked_by = 'By hand' then
    ms := array(select lpad(regexp_replace(x, '\D', '', 'g'), 6, '0') from unnest(string_to_array(coalesce(p_members, ''), ',')) x where trim(x) <> '');
    select string_agg(m, ', ') into bad from unnest(ms) m where not exists (select 1 from peer_districts d where d.org_id = current_org() and d.number = m);
    if coalesce(array_length(ms, 1), 0) = 0 or bad is not null then return refuse('finance.forecast.edit', case when bad is null then 'Enter the six-digit numbers, separated by commas.' else 'Not on file: ' || bad || '. Load them first.' end); end if;
    if length(trim(coalesce(p_reason, ''))) < 5 then return refuse('finance.forecast.edit', 'The group has no reason. Say why these districts, so a reader can judge the comparison.'); end if;
  end if;
  insert into peer_groups (name, picked_by, within, members, reason, created_by) values (trim(p_name), p_picked_by, case when p_picked_by in ('Enrollment', 'Property value') then p_within end, coalesce(ms, '{}'), nullif(trim(p_reason), ''), current_person_id());
  return a;
end $$;
create function remove_peer_group(p_id uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('finance.forecast.edit', dept_for('accounts_payable'));
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  delete from peer_groups where org_id = current_org() and id = p_id;
  return a;
end $$;

-- Dollars for each student, ours and the group's middle district, by function ('') or by what it buys
create function _peer_compare(p_group uuid, p_year int, p_basis text, p_by text) returns table (k text, ours numeric, middle numeric, low numeric, high numeric, rank int, n int) language sql stable security definer set search_path = public as $$
  with d as (select x.number, x.enrollment from peer_districts x where x.org_id = current_org() and x.year = p_year and (x.number = _peer_ours() or x.number in (select m.number from _peer_members(p_group, p_year) m)) and exists (select 1 from peer_money m where m.org_id = x.org_id and m.number = x.number and m.year = p_year and m.basis = p_basis)),
       ks as (select distinct case p_by when 'function' then m.function when 'group' then m.grp else 'All' end as k from peer_money m join d using (number) where m.org_id = current_org() and m.year = p_year and m.basis = p_basis),
       v as (select ks.k, d.number, coalesce(sum(m.amount), 0) / d.enrollment as a from ks cross join d left join peer_money m on m.org_id = current_org() and m.number = d.number and m.year = p_year and m.basis = p_basis and case p_by when 'function' then m.function when 'group' then m.grp else 'All' end = ks.k group by ks.k, d.number, d.enrollment)
  select v.k, max(a) filter (where number = _peer_ours()), percentile_cont(0.5) within group (order by a) filter (where number is distinct from _peer_ours()), min(a) filter (where number is distinct from _peer_ours()), max(a) filter (where number is distinct from _peer_ours()),
         (1 + count(*) filter (where a > (select z.a from v z where z.k = v.k and z.number = _peer_ours())))::int, count(*)::int from v group by v.k $$;

create function finance_peers_screen(p_args jsonb) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare may boolean := check_authority(current_person_id(), 'finance.forecast.edit', dept_for('accounts_payable')) is null; ours text := _peer_ours(); g peer_groups; yr int; basis_ text; o peer_districts; acts jsonb := '[]'; all_ record; opts jsonb; staff record; fbal record;
begin
  if not (finance_staff() or reads_all()) then return null; end if;
  if may then acts := jsonb_build_array(_gc_a('group', 'New group', 'save_peer_group', '{}', jsonb_build_array(_gc_f('p_name', 'Name', 'text', true), _gc_f('p_picked_by', 'Picked by', 'choice', true, 'Enrollment', jsonb_build_object('options', _gc_words(array['Enrollment', 'Region', 'Property value', 'By hand']))),
      _gc_f('p_within', 'Within, percent of your district', 'number', false, '25', '{"as":"number","help":"For enrollment and property value."}'), _gc_f('p_members', 'District numbers', 'text', false, null, '{"help":"For a group picked by hand, separated by commas."}'), _gc_f('p_reason', 'Why these districts', 'long', false, null, '{"help":"For a group picked by hand."}')), '{"done":"Saved.","style":"primary"}')); end if;
  select max(m.year) into yr from peer_money m where m.org_id = current_org() and m.number = ours;
  select case when bool_or(m.basis = 'Actual') then 'Actual' else 'Budget' end into basis_ from peer_money m where m.org_id = current_org() and m.number = ours and m.year = yr;
  select * into o from peer_districts where org_id = current_org() and number = ours and year = yr;
  if o.number is null then
    return jsonb_build_object('intro', 'What your district spends for each student, beside districts like it.', 'tiles', '[]'::jsonb, 'sections', '[]'::jsonb, 'actions', '[]'::jsonb,
      'empty', case when ours is null then 'Enter your district''s six-digit state number in Settings, then load the State''s files from Import.' else 'Load the State''s files from Import: Districts to compare with, then Their spending.' end);
  end if;
  select * into g from peer_groups where org_id = current_org() and (id::text = p_args ->> 'ref' or p_args ->> 'ref' is null) order by created_at limit 1;
  select jsonb_agg(jsonb_build_object('value', id, 'label', name) order by created_at) into opts from peer_groups where org_id = current_org();
  if g.id is null then return case when p_args ->> 'ref' is null then jsonb_build_object('intro', 'What your district spends for each student, beside districts like it.', 'empty', 'Make a group of districts to compare with.', 'tiles', '[]'::jsonb, 'sections', '[]'::jsonb, 'actions', acts) end; end if;
  select * into all_ from _peer_compare(g.id, yr, basis_, 'all');
  select o.enrollment / nullif(o.teachers, 0) as mine, percentile_cont(0.5) within group (order by d.enrollment / nullif(d.teachers, 0)) as theirs, percentile_cont(0.5) within group (order by d.teacher_pay) as pay into staff from peer_districts d where d.org_id = current_org() and d.year = yr and d.number in (select number from _peer_members(g.id, yr));
  select o.fund_balance / o.enrollment as mine, percentile_cont(0.5) within group (order by d.fund_balance / d.enrollment) as theirs into fbal from peer_districts d where d.org_id = current_org() and d.year = yr and d.number in (select number from _peer_members(g.id, yr));
  if may then acts := acts || jsonb_build_array(_gc_a('drop', 'Take this group out', 'remove_peer_group', jsonb_build_object('p_id', g.id), '[]', '{"confirm":"Take this group out? The districts'' figures stay on file.","done":"Taken out.","style":"destructive"}')); end if;
  return jsonb_build_object('intro', format('%s, %s. Dollars for each student. "The middle" is the middle district of the group, so one unusual district does not move it.', _fy(yr), case basis_ when 'Actual' then 'actual spending' else 'budgets' end),
    'pick', jsonb_build_object('label', 'Compare with', 'ref', g.id, 'options', opts),
    'tiles', jsonb_build_array(_gc_tile('Spending for each student', _sc_money(all_.ours), null, case when all_.middle is not null then format('%s in the middle district', _sc_money(all_.middle)) else 'No district in this group has figures' end),
      _gc_tile('Where that puts you', case when all_.n > 1 then format('%s of %s', all_.rank, all_.n) else 'Nothing to compare' end, null, 'From the highest'), _gc_tile('Students for each teacher', trim_scale(round(staff.mine, 1))::text, null, case when staff.theirs is not null then trim_scale(round(staff.theirs::numeric, 1))::text || ' in the middle district' end),
      _gc_tile('Average teacher pay', _sc_money(o.teacher_pay), null, case when staff.pay is not null then _sc_money(staff.pay::numeric) || ' in the middle district' end), _gc_tile('Fund balance for each student', _sc_money(fbal.mine), null, case when fbal.theirs is not null then _sc_money(fbal.theirs::numeric) || ' in the middle district' end)),
    'actions', acts, 'sections', jsonb_build_array(
      _gc_sec('By purpose', (select jsonb_agg(_gc_row(jsonb_build_object('id', 'f' || c.k, 'title', coalesce(f.name, 'Function ' || c.k), 'value', _sc_money(c.ours), 'detail', format('%s in the middle district', _sc_money(c.middle)), 'status', case when c.ours > c.middle * 1.1 then 'Above the middle' when c.ours < c.middle * 0.9 then 'Below the middle' else 'Near the middle' end,
            'facts', jsonb_build_array(jsonb_build_array('Lowest in the group', _sc_money(c.low)), jsonb_build_array('Highest in the group', _sc_money(c.high)), jsonb_build_array('The difference across all your students', _sc_money((c.ours - c.middle) * o.enrollment))))) order by abs(c.ours - c.middle) desc)
          from _peer_compare(g.id, yr, basis_, 'function') c left join (select distinct on (code) code, name from fasrg_functions order by code, edition desc) f on f.code = c.k where c.middle is not null), 'No district in this group has figures for the year.',
        jsonb_build_object('footer', 'Biggest differences first. A difference is a question to ask, not a finding.', 'table', _sc_table(array['Purpose', 'You', 'Middle', 'Lowest', 'Highest', 'Difference, all students'], (select jsonb_agg(jsonb_build_array(coalesce(f.name, c.k), _sc_money(c.ours), _sc_money(c.middle), _sc_money(c.low), _sc_money(c.high), _sc_money((c.ours - c.middle) * o.enrollment)) order by abs(c.ours - c.middle) desc)
          from _peer_compare(g.id, yr, basis_, 'function') c left join (select distinct on (code) code, name from fasrg_functions order by code, edition desc) f on f.code = c.k where c.middle is not null)))),
      _gc_sec('By what it buys', (select jsonb_agg(_gc_row(jsonb_build_object('id', 'b' || c.k, 'title', x.label, 'value', _sc_money(c.ours), 'detail', format('%s in the middle district', _sc_money(c.middle)))) order by x.sort) from _peer_compare(g.id, yr, basis_, 'group') c join _fc_groups() x on x.grp = c.k where c.middle is not null)),
      _gc_sec('In this group', (select jsonb_agg(_gc_row(jsonb_build_object('id', d.number, 'title', d.name, 'value', _sc_int(d.enrollment), 'detail', concat_ws(' · ', 'Region ' || d.region, _sc_money(d.value_per_student) || ' of property value for each student'))) order by d.name) from peer_districts d where d.org_id = current_org() and d.year = yr and d.number in (select number from _peer_members(g.id, yr))), 'No district on file fits this group.',
        jsonb_build_object('footer', concat_ws(' ', case g.picked_by when 'By hand' then 'Picked by hand: ' || g.reason when 'Region' then 'Districts in your region.' when 'Enrollment' then format('Within %s of your enrollment.', _sc_pct(g.within)) else format('Within %s of your property value for each student.', _sc_pct(g.within)) end, 'Source: ' || o.source || '.')))),
    'chart', case when all_.middle is not null then jsonb_build_object('kind', 'bar', 'title', 'Dollars for each student', 'unit', 'money', 'x', (select jsonb_agg(left(coalesce(f.name, c.k), 28) order by c.ours desc) from (select * from _peer_compare(g.id, yr, basis_, 'function') order by ours desc nulls last limit 8) c left join (select distinct on (code) code, name from fasrg_functions order by code, edition desc) f on f.code = c.k),
      'series', jsonb_build_array(jsonb_build_object('name', 'You', 'values', (select jsonb_agg(round(c.ours) order by c.ours desc) from (select * from _peer_compare(g.id, yr, basis_, 'function') order by ours desc nulls last limit 8) c)), jsonb_build_object('name', 'Middle', 'values', (select jsonb_agg(round(c.middle::numeric) order by c.ours desc) from (select * from _peer_compare(g.id, yr, basis_, 'function') order by ours desc nulls last limit 8) c)))) end);
end $$;
select _register_provider('screen', 'finance.similar_districts', 'finance', 'finance_peers_screen(jsonb)', 'business_office/Similar districts');

select _hand_functions_to_app();
