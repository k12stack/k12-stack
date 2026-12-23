-- 0380 Dashboards tied to goals (docs/work-orders/2026-12-22-goal-dashboards.md; docs/design/goal-dashboards.md).
--
-- The owner, 2026-12-22: "I need KPI measures for dashboards for all employees. I can't have the dashboards blank. They
-- need to tie to their goals. Chiefs may have KPI's across their multiple departments but no more than 9 or 10."
--
-- 0209 gave the App a Dashboard and only two stacks ever filled it, so most people opened a blank page. This file
-- changes what a measure is, so every stack can publish for every role (0381 to 0383 publish them):
--
--   * goal_library      the starter goals, one or two for each module. Universal: the same text for every district.
--   * measure_library   what each measure counts, in plain words, the goal it serves, whether more or less is better,
--                       the number a law or a district rule already sets, and a published figure to compare with.
--   * district_goals    the district's own wording of a goal, who owns it and which district priority it serves (the
--                       priorities of the improvement plans, pf_priorities: there is no second list).
--   * measure_targets   the district's target for a measure, or its choice not to use one.
--
-- What is deliberately not here:
--   * No table holds a person's numbers. A person's own measures are worked out from the records when they open the
--     page and are kept nowhere, so nothing builds up about anyone.
--   * No function returns one person's own measures to anybody else, and none compares or ranks people. A leader sees
--     their department's or campus's totals, and the records they could already open.
--   * No measure counts a person's absences or a teacher's discipline referrals (Educ. Code 21.352(a-1); the
--     sources are in docs/design/goal-dashboards.md), and nothing here writes to an appraisal (Elevate stays the only place for one).

-- ------------------------------------------------------------------------------------------------ the libraries
create table goal_library (
  key    text primary key,                         -- '<module>.<word>'
  module text not null,                            -- stacks.id, or core
  title  text not null,                            -- the goal, as a person would say it
  sort   int not null
);
create table measure_library (
  id          text primary key,                    -- '<provider key>:<measure key>'
  goal        text not null references goal_library(key),
  label       text not null,
  scope       text not null check (scope in ('me', 'unit')),              -- the person's own work, or their department's or campus's
  kind        text not null check (kind in ('share', 'count', 'days', 'average', 'money')),
  better      text not null check (better in ('up', 'down', 'none')),
  span        text not null check (span in ('window', 'now', 'year')),    -- the last four weeks, this moment, this school year
  counts      text not null,                       -- how it is counted, in plain words
  control     text not null default 'yes' check (control in ('yes', 'partly')),  -- can the person who sees it move it
  rank        int,                                 -- order in a starting set (1 first); null is offered in Customize only
  top_rank    int,                                 -- the same for a chief or the superintendent; null is not suggested to them
  feeds       text references measure_library(id), -- the department measure a person's own one adds up to
  min_base    int not null default 1,              -- fewer than this behind a share or an average and no number shows
  limit_num   numeric, limit_basis text,           -- the number a law or a rule already sets, and which
  mark_num    numeric, mark_basis text, mark_url text,   -- a published figure, whose, and where it was read
  own_target  boolean not null default false,      -- each record carries its own target (a plan's objective), so none is set here
  check ((limit_num is null) = (limit_basis is null)),
  check ((mark_num is null) = (mark_basis is null) and (mark_num is null) = (mark_url is null)),
  check ((scope = 'me') or feeds is null)
);
-- Universal data: the same for every district, written only by migrations (CLAUDE.md, Global or per-district).
alter table goal_library enable row level security;
alter table measure_library enable row level security;
create policy goal_library_read on goal_library for select to authenticated using (true);
create policy measure_library_read on measure_library for select to authenticated using (true);
grant select on goal_library, measure_library to authenticated, k12_app;

-- ------------------------------------------------------------------------------------------------ the district's own
create table district_goals (
  id     uuid primary key default gen_random_uuid(),
  goal   text not null references goal_library(key),
  title  text not null check (length(trim(title)) between 5 and 160),
  serves uuid references pf_priorities(id) on delete set null,     -- the district priority it carries out
  owner  uuid references people(id) on delete set null,
  set_by uuid references people(id) on delete set null,
  set_at timestamptz not null default now()
);
select _org_table('district_goals');
create unique index district_goals_one on district_goals (org_id, goal);

create table measure_targets (
  id      uuid primary key default gen_random_uuid(),
  measure text not null references measure_library(id),
  target  numeric check (target >= 0),
  used    boolean not null default true,           -- false: the district leaves this measure out for everyone
  note    text,                                    -- why this number
  set_by  uuid references people(id) on delete set null,
  set_at  timestamptz not null default now()
);
select _org_table('measure_targets');
create unique index measure_targets_one on measure_targets (org_id, measure);

insert into settings (org_id, key, value, basis, category, label, value_type, owner, min_value, max_value)
select o.id, k.key, k.value, 'District practice.', 'District', k.label, 'number', 'architect', k.lo, k.hi
  from organizations o, (values
    ('app_measures_start_lead',  '6'::jsonb, 'Measures shown on a department or campus leader''s Dashboard before they choose their own', 1, 10),
    ('app_measures_start_chief', '9'::jsonb, 'Measures shown on a chief''s or the superintendent''s Dashboard before they choose their own', 1, 10)
  ) k (key, value, label, lo, hi)
on conflict do nothing;
-- A Dashboard is never blank, so the staff number starts at one
update settings set min_value = 1 where key = 'app_measures_start';
update settings set value = '1'::jsonb where key = 'app_measures_start' and value = '0'::jsonb;

-- ------------------------------------------------------------------------------------------------ a measure provider, second shape
-- f(p_args jsonb), p_args {"from": date, "to": date}. A provider answers for the signed-in person only, returns only
-- what that person may see by its stack's own rule, and must not write.
--   key     the measure; its row in measure_library is '<provider key>:<key>'. After a slash comes a record ('objective/<id>').
--   who     whose numbers: null for the person's own, or the name of the department or campus
--   num     what was counted; base what it is out of (null for a plain count or an amount)
--   was     the earlier value, when only the stack knows it (a plan's baseline). Otherwise Core asks for the four weeks before.
--   target  a target the record itself carries (a plan's objective)
--   label   a name of its own, when the library's is too general
--   next    one thing to do next, or null; link opens the records behind the number
create or replace function _provider_shape(p_kind text) returns text language sql immutable set search_path = public as $$
  select case p_kind
    when 'report_feed' then 'TABLE(record_type text, record_key text, source_ref text, data jsonb)'
    when 'audience'    then 'TABLE(person uuid, channel_hints jsonb)'
    when 'sync_import' then 'jsonb'
    when 'records_search' then 'TABLE(ref text, title text, kind text, at timestamp with time zone, held_by text, dup_key text, meta jsonb)'
    when 'todo'        then 'TABLE(key text, title text, detail text, due date, link text)'
    when 'measure'     then 'TABLE(key text, who text, num numeric, base numeric, was numeric, target numeric, label text, next text, link text)'
    when 'process'     then 'jsonb'
    when 'review'      then 'jsonb'
    when 'answer'      then 'jsonb' end
$$;

-- The three providers of the first shape go; 0381 and 0382 publish the same measures, with the same ids, in the second.
delete from core_providers where kind = 'measure';
drop function facilities_measures(jsonb);
drop function facilities_cleanliness_measures(jsonb);
drop function people_measures(jsonb);

-- What every provider starts from: the period as dates and as moments in the district's time zone, and who is asking.
create or replace function _measure_window(p_args jsonb) returns table (d1 date, d2 date, t1 timestamptz, t2 timestamptz, me uuid)
language sql stable security definer set search_path = public as $$
  select d.d1, d.d2, d.d1::timestamp at time zone _tz(), (d.d2 + 1)::timestamp at time zone _tz(), current_person_id()
    from (select coalesce((p_args ->> 'from')::date, (now() at time zone _tz())::date - 27) as d1,
                 coalesce((p_args ->> 'to')::date, (now() at time zone _tz())::date) as d2) d
$$;

-- The campuses a person's own work is at: their campus roles, and the campus of the position they hold. (A custodian
-- has a position at a campus and no role there.) Never more than their own.
create or replace function _measure_my_campuses() returns uuid[] language sql stable security definer set search_path = public as $$
  select coalesce(array_agg(distinct x.location) filter (where x.location is not null), '{}') from (
    select u.location from role_assignments a join org_units u on u.id = a.department_id and u.kind = 'campus'
     where a.person_id = current_person_id() and assignment_active(a)
    union
    select p.campus from position_assignments h join positions p on p.id = h.position
     where h.person = current_person_id() and h.starts <= current_date and (h.ends is null or h.ends >= current_date)) x
$$;

-- "Riverbend Elementary", or "3 campuses"
create or replace function _measure_place(p_campuses uuid[]) returns text language sql stable security definer set search_path = public as $$
  select case when cardinality(p_campuses) = 1 then (select r.name from records r where r.id = p_campuses[1])
              else cardinality(p_campuses) || ' campuses' end
$$;

-- The name of the department that runs a module in this district
create or replace function _measure_dept(p_module text) returns text language sql stable security definer set search_path = public as $$
  select u.name from department_stacks d join org_units u on u.id = d.department_id where d.stack_id = p_module order by u.name limit 1
$$;

-- Whether the person works in the department that runs a module, is the chief over it, or is the superintendent. Narrower
-- than app_staff() for a module whose screens every campus uses.
create or replace function _measure_office(p_module text) returns boolean language sql stable security definer set search_path = public as $$
  select coalesce((select level = 5 from people where id = current_person_id()), false)
      or exists (select 1 from department_stacks d where d.stack_id = p_module and (person_rank(current_person_id(), d.department_id) >= 1 or chief_over(current_person_id(), d.department_id)))
$$;

-- Where a person stands: 'chief' (a chief, or the superintendent), 'lead' (runs a department, a team or a campus), 'staff'
create or replace function _measure_tier() returns text language sql stable security definer set search_path = public as $$
  select case when p.level in (4, 5) then 'chief'
              when p.level = 3 or exists (select 1 from role_assignments a join roles r on r.name = a.role
                                           where a.person_id = p.id and assignment_active(a)
                                             and r.base in ('Manager', 'Assistant Director', 'Director', 'Principal', 'Assistant Principal')) then 'lead'
              else 'staff' end
    from people p where p.id = current_person_id()
$$;

-- ------------------------------------------------------------------------------------------------ the number, as a person reads it
create or replace function _measure_value(p_kind text, p_num numeric, p_base numeric) returns numeric language sql immutable set search_path = public as $$
  select case p_kind when 'share' then 100.0 * p_num / nullif(p_base, 0)
                     when 'days' then p_num / nullif(p_base, 0) when 'average' then p_num / nullif(p_base, 0) else p_num end
$$;
-- A share of fewer than ten is said as a count: "6 of 7" is truer than "86%".
create or replace function _measure_says(p_kind text, p_num numeric, p_base numeric) returns text language sql immutable set search_path = public as $$
  select case p_kind
    when 'share' then case when p_base < 10 then trim_scale(round(p_num, 0)) || ' of ' || trim_scale(round(p_base, 0))
                           when p_num < p_base and round(100.0 * p_num / p_base) = 100 then '99%'
                           else round(100.0 * p_num / p_base) || '%' end
    when 'days'  then case when round(p_num / p_base, 1) = 0 then 'Same day' else trim_scale(round(p_num / p_base, 1)) || case when round(p_num / p_base, 1) = 1 then ' day' else ' days' end end
    when 'average' then trim_scale(round(p_num / p_base, 1))::text
    when 'money' then to_char(round(p_num), 'FM$999,999,999,990')
    else to_char(p_num, 'FM999,999,999,990') end
$$;
-- A target, or a published figure, in the measure's own unit
create or replace function _measure_unit(p_kind text, p_n numeric) returns text language sql immutable set search_path = public as $$
  select case p_kind when 'share' then trim_scale(p_n) || '%' when 'days' then trim_scale(p_n) || case when p_n = 1 then ' day' else ' days' end
                     when 'money' then to_char(p_n, 'FM$999,999,999,990') else trim_scale(p_n)::text end
$$;

-- ------------------------------------------------------------------------------------------------ asking the stacks
-- Every provider of the stacks this district has turned on, for one period. A provider that fails is named and the rest go on.
-- jit off: these are many small questions with big plans, and compiling them costs far more than running them
create or replace function _measure_rows(p_from date, p_to date, p_keys text[] default null) returns jsonb
language plpgsql security definer set search_path = public set jit = off as $$
declare p record; got jsonb; rows jsonb := '[]'; off jsonb := '[]';
begin
  for p in select c.key, c.module, c.label from core_providers c
            where c.kind = 'measure' and (p_keys is null or c.key = any (p_keys))
              and (c.module = 'core' or exists (select 1 from org_stacks o where o.org_id = current_org() and o.stack_id = c.module))
            order by c.key loop
    begin
      got := call_provider('measure', p.key, jsonb_build_object('from', p_from, 'to', p_to));
      rows := rows || coalesce((select jsonb_agg(x || jsonb_build_object('id', p.key || ':' || (x ->> 'key'), 'stack', p.module, 'group', p.label, 'provider', p.key))
                                  from jsonb_array_elements(got) x), '[]');
    exception when others then
      off := off || jsonb_build_object('source', p.key, 'label', p.label);
    end;
  end loop;
  return jsonb_build_object('rows', rows, 'off', off);
end $$;

-- The measures a person may see, each with its number, its target, how it moved and the goal it serves. p_only: one id.
create or replace function _measure_items(p_only text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare d date := (now() at time zone _tz())::date; a jsonb; b jsonb; keys text[]; out jsonb;
begin
  a := _measure_rows(d - 27, d, case when p_only is not null then array[split_part(p_only, ':', 1)] end);
  -- the four weeks before, asked only of the stacks that published something for those weeks
  select array_agg(distinct x ->> 'provider') into keys
    from jsonb_array_elements(a -> 'rows') x join measure_library l on l.id = split_part(x ->> 'id', '/', 1) and l.span = 'window';
  b := case when keys is null then '{"rows": []}'::jsonb else _measure_rows(d - 55, d - 28, keys) end;

  with r as (
    select x ->> 'id' as id, l.*::measure_library as lib, x, (x ->> 'num')::numeric as num, (x ->> 'base')::numeric as base, n
      from jsonb_array_elements(a -> 'rows') with ordinality e (x, n)
      join measure_library l on l.id = split_part(x ->> 'id', '/', 1)
     where p_only is null or x ->> 'id' = p_only),
  z as (
    select r.*, m.target as own_target, m.used, m.note as target_note,
           coalesce(m.target, (r.x ->> 'target')::numeric, (r.lib).limit_num) as target,
           case when m.target is not null then 'district' when r.x ->> 'target' is not null then 'plan' when (r.lib).limit_num is not null then 'rule' end as target_from,
           case when (r.lib).kind in ('share', 'days', 'average') then coalesce(r.base, 0) >= greatest((r.lib).min_base, 1) and r.num is not null else r.num is not null end as has,
           (q.x ->> 'num')::numeric as pnum, (q.x ->> 'base')::numeric as pbase
      from r left join measure_targets m on m.measure = (r.lib).id
             left join lateral (select y as x from jsonb_array_elements(b -> 'rows') y
                                 where (r.lib).span = 'window' and y ->> 'id' = r.id and y ->> 'who' is not distinct from r.x ->> 'who' limit 1) q on true
     where coalesce(m.used, true)),
  v as (
    select z.*, case when has then _measure_value((lib).kind, num, base) end as val,
           case when x ->> 'was' is not null then (x ->> 'was')::numeric
                when (lib).kind in ('share', 'days', 'average') then case when pbase >= greatest((lib).min_base, 1) then _measure_value((lib).kind, pnum, pbase) end
                else pnum end as prev,
           -- with only a handful behind either number a change is chance, so no direction is claimed
           (x ->> 'was' is not null or (lib).kind in ('count', 'money') or (base >= 5 and pbase >= 5)) as sure
      from z),
  w as (
    select v.*, case when val is null or prev is null or not sure or (lib).better = 'none' then null
                     when abs(val - prev) < case (lib).kind when 'share' then 1 when 'money' then 1 when 'count' then 1 else 0.1 end then 'same'
                     when (val > prev) = ((lib).better = 'up') then 'better' else 'worse' end as move,
           case when val is null or target is null or (lib).better = 'none' then null
                when (lib).better = 'up' then round(val, 1) >= target else round(val, 1) <= target end as met
      from v)
  select coalesce(jsonb_agg(jsonb_strip_nulls(jsonb_build_object(
      'id', w.id, 'stack', x ->> 'stack', 'group', x ->> 'group', 'label', coalesce(x ->> 'label', (lib).label), 'scope', (lib).scope,
      'who', x ->> 'who', 'goal', (lib).goal, 'kind', (lib).kind, 'better', (lib).better, 'span', (lib).span, 'rank', (lib).rank, 'top_rank', (lib).top_rank,
      'has', has,
      'value', case when has then _measure_says((lib).kind, num, base) else 'None yet' end,
      -- Red is for a department past a line. A person's own number is never red: it says where to go next instead.
      'tone', case when not has then '' when met then 'ok' when met is false and (lib).scope = 'unit' and (lib).kind = 'count' and target = 0 then 'bad'
                   when met is false then 'warn' when move = 'better' then 'ok'
                   when (lib).kind = 'count' and (lib).better = 'down' and num = 0 then 'ok' else '' end,
      'met', met, 'move', move,
      'change', case when has and (lib).span = 'now' and (lib).kind = 'count' and (lib).better = 'down' and num = 0 then 'All caught up.'
                     when not has or prev is null then case when has and (lib).span = 'window' and (lib).better <> 'none' then 'Nothing to compare with yet.' end
                     when x ->> 'was' is not null then 'Started at ' || _measure_unit((lib).kind, round(prev, 1)) || '.'
                     when move = 'same' then 'Same as the four weeks before.'
                     when move = 'better' then 'Better than the four weeks before: ' || _measure_says((lib).kind, pnum, pbase) || '.'
                     else 'The four weeks before: ' || _measure_says((lib).kind, pnum, pbase) || '.' end,
      'target', case when target is not null then _measure_unit((lib).kind, target) end, 'target_num', target, 'target_from', target_from,
      'aim', case when (lib).better = 'none' then null
                  when target_from = 'district' then 'Target set by your district: ' || case when (lib).better = 'up' then 'at least ' else 'at most ' end || _measure_unit((lib).kind, target) || '.'
                  when target_from = 'plan' then 'Target in the improvement plan: ' || _measure_unit((lib).kind, target) || '.'
                  when target_from = 'rule' then (lib).limit_basis
                  when (lib).span = 'window' then 'No target is set. Aim to do better than your last four weeks.' end,
      'progress', case when val is null or target is null or (lib).better = 'none' then null
                       when x ->> 'was' is not null and target <> prev then round(greatest(0, least(1, (val - prev) / (target - prev))), 2)
                       when (lib).better = 'up' then round(least(1, val / nullif(target, 0)), 2)
                       when val <= target then 1 when target = 0 then 0 else round(target / val, 2) end,
      'waiting', case when not has then case when (lib).min_base > 1 and coalesce(base, 0) > 0 then 'Too few to show a fair number yet.'
                                              when (lib).span = 'window' then 'Nothing to count in the last four weeks.' else 'Nothing recorded yet.' end end,
      'counts', (lib).counts, 'control', (lib).control, 'next', x ->> 'next', 'link', coalesce(x ->> 'link', '#/'), 'n', w.n)) order by w.n), '[]')
    into out from w;
  return jsonb_build_object('items', out, 'off', a -> 'off');
end $$;

-- ------------------------------------------------------------------------------------------------ my Dashboard
-- The starting set, before a person chooses. Staff: their own work first, then a number for the team it adds up to.
-- A leader: their department or campus first, then their own work. A chief: every department takes its turn, most telling
-- measure first, so no department crowds out another. Whatever happens at least one shows: a Dashboard is never blank.
create or replace function _measure_start(p_items jsonb, p_tier text, p_n int) returns text[] language sql stable security definer set search_path = public as $$
  with i as (select x ->> 'id' as id, x ->> 'scope' as scope, x ->> 'stack' as stack, (x ->> 'has')::boolean as has,
                    (x ->> 'rank')::int as rank, (x ->> 'top_rank')::int as top_rank, (x ->> 'n')::int as n, g.sort
               from jsonb_array_elements(p_items) x join goal_library g on g.key = x ->> 'goal'),
       -- chiefs: a turn for each stack
       c as (select id, case when scope = 'me' then 2 when top_rank is null then 1 else 0 end as late,
                    row_number() over (partition by scope, stack order by has desc, top_rank nulls last, rank nulls last, n) as turn, sort, n from i),
       -- everyone else: numbered inside the work of their job, the team's numbers, and the ones every employee has; one
       -- with something to count comes first
       s as (select id, part, row_number() over (partition by part order by has desc, rank, sort, n) as k, sort, n
               from (select *, case when id like 'core.everyone:%' then 'all' when scope = 'me' then 'job' else 'team' end as part from i where rank is not null) x),
       own as (select count(*) as jobs from s where part = 'job'),
       o as (select id, row_number() over (order by late, turn, sort, n) as pos from c where p_tier = 'chief'
             union all
             -- a leader: the team's first, then one of their own work, then the rest
             select id, row_number() over (order by case part when 'team' then case when k <= p_n - 1 then 0 else 3 end when 'job' then case when k = 1 then 1 else 2 end else 2 end, part = 'all', k, sort, n) from s where p_tier = 'lead'
             union all
             -- staff: the work of their job, then the team it adds up to (two when the job has fewer than two of its own), then everyone's
             select s.id, row_number() over (order by case s.part when 'job' then case when s.k <= p_n - 1 then 0 else 3 end when 'team' then case when s.k <= case when own.jobs >= 2 then 1 else 2 end then 1 else 4 end else 2 end, s.k, s.sort, s.n)
               from s, own where p_tier not in ('chief', 'lead'))
  select coalesce(nullif((select array_agg(id order by pos) from o where pos <= p_n), '{}'),
                  (select array_agg(id) from (select id from i order by has desc, n limit greatest(p_n, 1)) any_of), '{}')
$$;

create or replace function my_measures() returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); tier text; m jsonb; items jsonb; ids text[]; mine text[]; n int; cap int; was text := coalesce(current_setting('k12.call_memo', true), '');
  better int; moved int; met int; aimed int; best text; at_target text; focus jsonb; says text;
begin
  if me is null then return jsonb_build_object('allowed', false, 'reason', 'Sign in with your own staff account to see your measures.'); end if;
  if was = '' then perform set_config('k12.call_memo', gen_random_uuid()::text, true); end if;
  tier := case when current_level() = 6 then 'staff' else _measure_tier() end;
  cap := case when tier = 'chief' then 10 else 12 end;
  m := _measure_items(); items := m -> 'items';
  n := case tier when 'chief' then coalesce(setting_num('app_measures_start_chief'), 9) when 'lead' then coalesce(setting_num('app_measures_start_lead'), 6)
                 else coalesce(setting_num('app_measures_start'), 4) end::int;
  select p.ids into mine from person_measures p where p.person = me;
  -- a person's own choice, less what they can no longer see; if nothing of it is left, the starting set
  ids := array(select u.i from unnest(mine) with ordinality u (i, o) where exists (select 1 from jsonb_array_elements(items) x where x ->> 'id' = u.i) order by u.o limit cap);
  if cardinality(ids) = 0 then ids := _measure_start(items, tier, least(greatest(n, 1), cap)); mine := null; end if;
  items := (select coalesce(jsonb_agg((x - 'rank' - 'top_rank' - 'n') || jsonb_build_object('shown', x ->> 'id' = any (ids),
                                       'starter', x ? case when tier = 'chief' then 'top_rank' else 'rank' end)
                                      order by coalesce(array_position(ids, x ->> 'id'), 1000), (x ->> 'n')::int), '[]') from jsonb_array_elements(items) x);

  -- The one line at the top: what went well, said about the work and never about the person
  select count(*) filter (where x ->> 'move' = 'better' and x ->> 'span' = 'window'), count(*) filter (where x ? 'move' and x ->> 'span' = 'window'), count(*) filter (where (x ->> 'met')::boolean), count(*) filter (where x ? 'met'),
         (array_agg(x ->> 'label') filter (where x ->> 'move' = 'better' and x ->> 'span' = 'window'))[1], (array_agg(x ->> 'label') filter (where (x ->> 'met')::boolean))[1]
    into better, moved, met, aimed, best, at_target from jsonb_array_elements(items) x where (x ->> 'shown')::boolean;
  says := case when better > 1 and better = moved then format('%s numbers that can be compared are better than the four weeks before.', case when better = 2 then 'Both' else 'All ' || better end)
               when better > 0 and moved > 1 then format('%s of the %s numbers that can be compared %s better than the four weeks before.', better, moved, case when better = 1 then 'is' else 'are' end)
               when better > 0 then format('%s is better than the four weeks before.', best)
               when met > 0 and aimed > 1 then format('%s of %s targets are met.', met, aimed)
               when met > 0 then format('%s is at its target.', at_target)
               when exists (select 1 from jsonb_array_elements(items) x where (x ->> 'shown')::boolean and (x ->> 'has')::boolean) then 'Here is where the work stands today.'
               else 'These fill in by themselves as the work is recorded. There is nothing to type here.' end;
  -- One next step: the number furthest from where it should be that has something to do about it
  select jsonb_build_object('id', x ->> 'id', 'text', x ->> 'next', 'link', x ->> 'link') into focus
    from jsonb_array_elements(items) x where (x ->> 'shown')::boolean and x ? 'next'
   order by case when (x ->> 'met')::boolean is false then 0 when x ->> 'move' = 'worse' then 1 else 2 end, coalesce((x ->> 'progress')::numeric, 1), array_position(ids, x ->> 'id') limit 1;
  perform set_config('k12.call_memo', was, true);
  return jsonb_build_object('allowed', true, 'chosen', mine is not null, 'max', cap, 'tier', tier, 'unavailable', m -> 'off', 'says', says, 'focus', focus,
    'private', 'Only you see your own numbers here. Your supervisor sees totals for the team.', 'items', items,
    'goals', (select coalesce(jsonb_agg(jsonb_strip_nulls(jsonb_build_object('key', g.key, 'title', coalesce(d.title, g.title), 'suggested', d.id is null,
                       'serves', p.name, 'owner', o.full_name)) order by g.sort), '[]')
                from goal_library g left join district_goals d on d.goal = g.key left join pf_priorities p on p.id = d.serves left join people o on o.id = d.owner
               where g.key in (select x ->> 'goal' from jsonb_array_elements(items) x)),
    'can_set_goals', exists (select 1 from goal_library g where _goal_can_set(g.module)));
end $$;

-- Save the person's own choice, in their order: only measures they can see now, twelve at most, ten for a chief. Choosing
-- none goes back to the starting set, because a Dashboard is never blank.
create or replace function save_my_measures(p_ids text[]) returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); m jsonb; bad text; ids text[] := coalesce(p_ids, '{}'); cap int;
begin
  m := my_measures();
  if not (m ->> 'allowed')::boolean then return m; end if;
  cap := (m ->> 'max')::int;
  if cardinality(ids) > cap then
    return jsonb_build_object('allowed', false, 'reason', format('Choose %s measures or fewer.', case when cap = 10 then 'ten' else 'twelve' end));
  end if;
  select i into bad from unnest(ids) i where not exists (select 1 from jsonb_array_elements(m -> 'items') x where x ->> 'id' = i) limit 1;
  if bad is not null then return jsonb_build_object('allowed', false, 'reason', 'That measure is not one you can see: ' || bad); end if;
  if cardinality(ids) = 0 then
    delete from person_measures where person = me;
  else
    insert into person_measures (person, ids) values (me, ids) on conflict (person) do update set ids = excluded.ids, saved_at = now();
  end if;
  return jsonb_build_object('allowed', true);
end $$;

-- One measure in full: how it is counted, the last six four-week periods, the target and who set it, a published figure.
create or replace function my_measure(p_id text) returns jsonb language plpgsql security definer set search_path = public as $$
declare item jsonb; l measure_library; t measure_targets; g jsonb; d date := (now() at time zone _tz())::date; points jsonb := '[]'; r jsonb; k int;
begin
  if current_person_id() is null then return jsonb_build_object('allowed', false, 'reason', 'Sign in with your own staff account to see your measures.'); end if;
  item := (_measure_items(p_id) -> 'items') -> 0;
  if item is null then return jsonb_build_object('allowed', false, 'reason', 'That measure is not one you can see.'); end if;
  select * into l from measure_library where id = split_part(p_id, '/', 1);
  select * into t from measure_targets where measure = l.id;
  if l.span = 'window' then
    for k in reverse 5..0 loop
      select x into r from jsonb_array_elements(_measure_rows(d - 28 * k - 27, d - 28 * k, array[split_part(p_id, ':', 1)]) -> 'rows') x
       where x ->> 'id' = p_id and x ->> 'who' is not distinct from item ->> 'who' limit 1;
      points := points || jsonb_build_object('from', d - 28 * k - 27, 'to', d - 28 * k,
        'value', case when l.kind in ('count', 'money') or coalesce((r ->> 'base')::numeric, 0) >= greatest(l.min_base, 1) then round(_measure_value(l.kind, (r ->> 'num')::numeric, (r ->> 'base')::numeric), 1) end,
        'says', case when l.kind in ('count', 'money') or coalesce((r ->> 'base')::numeric, 0) >= greatest(l.min_base, 1) then _measure_says(l.kind, (r ->> 'num')::numeric, (r ->> 'base')::numeric) else 'None' end);
      r := null;
    end loop;
  end if;
  select jsonb_strip_nulls(jsonb_build_object('title', coalesce(q.title, b.title), 'suggested', q.id is null, 'serves', p.name, 'serves_says', p.description, 'owner', o.full_name))
    into g from goal_library b left join district_goals q on q.goal = b.key left join pf_priorities p on p.id = q.serves left join people o on o.id = q.owner where b.key = l.goal;
  return jsonb_build_object('allowed', true, 'item', item - 'rank' - 'top_rank' - 'n', 'points', points, 'goal', g,
    'feeds', (select f.label from measure_library f where f.id = l.feeds),
    'partly', case when l.control = 'partly' then 'Other people and events move this number too.' end,
    'target_note', t.note, 'target_by', (select full_name from people where id = t.set_by), 'target_on', case when t.target is not null then (t.set_at at time zone _tz())::date end,
    'published', case when l.mark_num is not null then jsonb_build_object('says', _measure_unit(l.kind, l.mark_num), 'basis', l.mark_basis, 'url', l.mark_url) end,
    'private', case when l.scope = 'me' then 'Only you see this number. It is worked out when you open the page and is not kept.'
                    else 'A total for ' || coalesce(item ->> 'who', 'the district') || '. It names no one.' end);
end $$;

-- ------------------------------------------------------------------------------------------------ goals and targets
-- Who sets a module's goals and targets: the Director of a department that runs it, the chief over that department, and
-- the superintendent. The System Architect sets the structure and never a goal.
create or replace function _goal_can_set(p_module text) returns boolean language sql stable security definer set search_path = public as $$
  select exists (select 1 from people p where p.id = current_person_id() and p.active and p.level between 1 and 5
                   and (p.level = 5 or exists (select 1 from department_stacks d where d.stack_id = p_module
                                                and (person_rank(p.id, d.department_id) >= 5 or chief_over(p.id, d.department_id)))))
$$;

-- Every goal of the stacks this district uses, its measures and their targets. Staff may read all of it: a goal nobody
-- can read is not a goal. It holds no one's numbers.
create or replace function goals_board() returns jsonb language plpgsql stable security definer set search_path = public as $$
begin
  if coalesce(current_level(), 0) not between 1 and 5 then
    return jsonb_build_object('allowed', false, 'reason', 'Goals and targets are for the district''s staff.');
  end if;
  return jsonb_build_object('allowed', true,
    'priorities', (select coalesce(jsonb_agg(jsonb_build_object('id', id, 'name', name, 'says', description) order by sort, name), '[]') from pf_priorities where active),
    'people', case when exists (select 1 from goal_library g where _goal_can_set(g.module))
                   then (select coalesce(jsonb_agg(jsonb_build_object('id', id, 'name', full_name) order by full_name), '[]') from people where active and level between 3 and 5) else '[]' end,
    'goals', (select coalesce(jsonb_agg(jsonb_strip_nulls(jsonb_build_object('key', g.key, 'title', coalesce(d.title, g.title), 'starter', g.title, 'suggested', d.id is null,
        'stack', case g.module when 'core' then 'Everyone' else (select s.name from stacks s where s.id = g.module) end,
        'serves', d.serves, 'serves_name', p.name, 'owner', d.owner, 'owner_name', o.full_name, 'can_set', _goal_can_set(g.module),
        'measures', (select coalesce(jsonb_agg(jsonb_strip_nulls(jsonb_build_object('id', l.id, 'label', l.label, 'scope', l.scope, 'counts', l.counts, 'better', l.better, 'kind', l.kind,
              'used', coalesce(t.used, true), 'target', t.target, 'target_says', case when t.target is not null then _measure_unit(l.kind, t.target) end, 'note', t.note,
              'set_by', s.full_name, 'set_on', case when t.id is not null then (t.set_at at time zone _tz())::date end,
              'rule', l.limit_basis, 'plan_sets', case when l.own_target then true end, 'always', case when l.id like 'core.everyone:%' then true end, 'published', case when l.mark_num is not null then _measure_unit(l.kind, l.mark_num) end, 'published_basis', l.mark_basis, 'published_url', l.mark_url))
              order by (l.scope = 'me'), coalesce(l.rank, 99), l.label), '[]')
            from measure_library l left join measure_targets t on t.measure = l.id left join people s on s.id = t.set_by where l.goal = g.key))) order by g.sort), '[]')
      from goal_library g left join district_goals d on d.goal = g.key left join pf_priorities p on p.id = d.serves left join people o on o.id = d.owner
     where g.module = 'core' or exists (select 1 from org_stacks x where x.org_id = current_org() and x.stack_id = g.module)));
end $$;

create or replace function save_goal(p_goal text, p_fields jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare g goal_library; f jsonb := coalesce(p_fields, '{}'); t text := nullif(trim(p_fields ->> 'title'), ''); s uuid := nullif(p_fields ->> 'serves', '')::uuid; o uuid := nullif(p_fields ->> 'owner', '')::uuid;
begin
  select * into g from goal_library where key = p_goal;
  if g.key is null then return refuse('core.goal.set', 'There is no such goal.', p_goal); end if;
  if not _goal_can_set(g.module) then return refuse('core.goal.set', 'The Director of the department, its chief or the superintendent sets this goal.', p_goal); end if;
  t := coalesce(t, g.title);
  if length(t) not between 5 and 160 then return jsonb_build_object('allowed', false, 'reason', 'Write the goal in 5 to 160 characters.'); end if;
  if s is not null and not exists (select 1 from pf_priorities where id = s and active) then return jsonb_build_object('allowed', false, 'reason', 'Choose one of the district''s priorities.'); end if;
  if o is not null and not exists (select 1 from people where id = o and active and level between 1 and 5) then return jsonb_build_object('allowed', false, 'reason', 'Choose someone on the staff to own it.'); end if;
  insert into district_goals (goal, title, serves, owner, set_by) values (p_goal, t, s, o, current_person_id())
    on conflict (org_id, goal) do update set title = excluded.title, serves = excluded.serves, owner = excluded.owner, set_by = excluded.set_by, set_at = now();
  perform write_audit('core.goal.set', 'Allowed', p_goal || ' = ' || t);
  return jsonb_build_object('allowed', true);
end $$;

-- target null takes the target away; used false leaves the measure out for everyone in the district.
create or replace function save_measure_target(p_measure text, p_target numeric, p_note text default null, p_used boolean default true) returns jsonb
language plpgsql security definer set search_path = public as $$
declare l measure_library; g goal_library; who text := 'The Director of the department, its chief or the superintendent sets this target.';
begin
  select * into l from measure_library where id = p_measure;
  if l.id is null then return refuse('core.measure.target', 'There is no such measure.', p_measure); end if;
  select * into g from goal_library where key = l.goal;
  if not _goal_can_set(g.module) then return refuse('core.measure.target', who, p_measure); end if;
  if p_target is not null then
    if l.own_target then return jsonb_build_object('allowed', false, 'reason', 'The improvement plan sets this target. Change it in the plan.'); end if;
    if l.better = 'none' then return jsonb_build_object('allowed', false, 'reason', 'This one is a count for information. More is not better, so it takes no target.'); end if;
    if p_target < 0 then return jsonb_build_object('allowed', false, 'reason', 'A target is zero or more.'); end if;
    if l.kind = 'share' and p_target > 100 then return jsonb_build_object('allowed', false, 'reason', 'A share is 100% at most.'); end if;
    -- a rule's number is a limit: a district may ask more of itself, never less
    if l.limit_num is not null and ((l.better = 'down' and p_target > l.limit_num) or (l.better = 'up' and p_target < l.limit_num)) then
      return jsonb_build_object('allowed', false, 'reason', l.limit_basis || ' A target can ask for better than that, not worse.');
    end if;
  end if;
  if not coalesce(p_used, true) and l.id like 'core.everyone:%' then
    return jsonb_build_object('allowed', false, 'reason', 'Every employee has this one, so no one''s Dashboard is ever blank. It stays on.');
  end if;
  insert into measure_targets (measure, target, used, note, set_by) values (p_measure, p_target, coalesce(p_used, true), nullif(trim(p_note), ''), current_person_id())
    on conflict (org_id, measure) do update set target = excluded.target, used = excluded.used, note = excluded.note, set_by = excluded.set_by, set_at = now();
  perform write_audit('core.measure.target', 'Allowed', format('%s = %s%s', p_measure, coalesce(p_target::text, 'no target'), case when coalesce(p_used, true) then '' else ', left out' end));
  return jsonb_build_object('allowed', true);
end $$;

revoke all on function _measure_window(jsonb), _measure_my_campuses(), _measure_office(text), _measure_place(uuid[]), _measure_dept(text), _measure_tier(), _measure_value(text, numeric, numeric),
  _measure_says(text, numeric, numeric), _measure_unit(text, numeric), _measure_rows(date, date, text[]), _measure_items(text), _measure_start(jsonb, text, int),
  _goal_can_set(text) from public, anon, authenticated;
revoke execute on function my_measures(), my_measure(text), save_my_measures(text[]), goals_board(), save_goal(text, jsonb), save_measure_target(text, numeric, text, boolean) from public, anon;
grant execute on function my_measures(), my_measure(text), save_my_measures(text[]), goals_board(), save_goal(text, jsonb), save_measure_target(text, numeric, text, boolean) to authenticated;

select _hand_functions_to_app();
