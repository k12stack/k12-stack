-- 0205 The App, phase 3: my measures (docs/work-orders/2026-12-10-app.md; docs/design/app.md, Dashboard).
--
-- The App's dashboard shows numbers, and the App computes none of them. A stack that has measures worth watching
-- registers a `measure` provider (0144); my_measures() calls the providers of the stacks the district has turned on.
--
--   measure   f(p_args jsonb) returns table (key text, label text, value text, tone text, link text, starter boolean)
--
-- A provider answers for the signed-in person only and returns only the measures that person may see, by its stack's
-- own rule, so a role's dashboard follows the role without Core knowing any role. `value` is already formatted.
-- `tone` is the stack's own reading ('', 'ok', 'warn', 'bad'). `link` opens the records behind the number (CLAUDE.md:
-- any number on screen clicks through). `starter` marks the measures a stack suggests before a person has chosen.
-- Like a todo provider it must not write.
--
-- What a person chooses to show is theirs: kept here, behind the organization wall, not in the browser.

alter table core_providers drop constraint core_providers_kind_check;
alter table core_providers add constraint core_providers_kind_check
  check (kind in ('report_feed', 'audience', 'sync_import', 'records_search', 'todo', 'measure'));

create or replace function _provider_shape(p_kind text) returns text language sql immutable set search_path = public as $$
  select case p_kind
    when 'report_feed' then 'TABLE(record_type text, record_key text, source_ref text, data jsonb)'
    when 'audience'    then 'TABLE(person uuid, channel_hints jsonb)'
    when 'sync_import' then 'jsonb'
    when 'records_search' then 'TABLE(ref text, title text, kind text, at timestamp with time zone, held_by text, dup_key text, meta jsonb)'
    when 'todo'        then 'TABLE(key text, title text, detail text, due date, link text)'
    when 'measure'     then 'TABLE(key text, label text, value text, tone text, link text, starter boolean)' end
$$;

-- A person's own choice of measures. One row a person; an id is '<provider key>:<measure key>'.
create table person_measures (
  person   uuid primary key references people(id) on delete cascade,
  ids      text[] not null check (cardinality(ids) <= 12),
  saved_at timestamptz not null default now()
);
select _org_table('person_measures');

-- How many suggested measures show before a person has chosen. The district's choice (settings registry).
insert into settings (org_id, key, value, basis, category, label, value_type, owner, min_value, max_value)
select o.id, 'app_measures_start', '4'::jsonb, 'District practice.', 'District',
       'Measures shown on the App dashboard before a person chooses their own', 'number', 'architect', 0, 12
  from organizations o
on conflict do nothing;

-- ---------------------------------------------------------------- Work Order: the numbers its Overview shows
-- For anyone with a role in the department that runs work orders, and the chief over it.
create or replace function facilities_measures(p_args jsonb) returns table (key text, label text, value text, tone text, link text, starter boolean)
language sql stable security definer set search_path = public as $$
  with o as (select w.*, s.sla from work_orders w join work_order_sla s on s.work_order = w.id where w.status <> 'Completed'),
       n as (select count(*) as open_n,
                    count(*) filter (where priority in ('Emergency', 'High')) as urgent_n,
                    count(*) filter (where sla = 'Breached') as late_n,
                    count(*) filter (where status = 'Open' and assigned_to is null) as free_n from o)
  select m.key, m.label, m.value, m.tone, '#/work_orders/work-orders', m.starter
    from n, lateral (values
      ('open',       'Open work orders',            n.open_n::text,   '',                                              true),
      ('past',       'Past deadline',               n.late_n::text,   case when n.late_n > 0 then 'bad' else 'ok' end,   true),
      ('urgent',     'Emergency and high priority', n.urgent_n::text, case when n.urgent_n > 0 then 'warn' else '' end,  true),
      ('unassigned', 'Waiting to be assigned',      n.free_n::text,   case when n.free_n > 0 then 'warn' else 'ok' end,  true)
    ) m (key, label, value, tone, starter)
   where person_rank(current_person_id(), dept_for('facilities')) >= 1 or chief_over(current_person_id(), dept_for('facilities'))
$$;
revoke all on function facilities_measures(jsonb) from public, anon, authenticated;
select _register_provider('measure', 'facilities.work', 'facilities', 'facilities_measures(jsonb)', 'Work orders');

-- ---------------------------------------------------------------- Human Resource: for HR staff
create or replace function people_measures(p_args jsonb) returns table (key text, label text, value text, tone text, link text, starter boolean)
language sql stable security definer set search_path = public as $$
  with n as (select (select count(*) from absences where status = 'Requested') as wait_n,
                    (select count(*) from credential_status where status in ('Expired', 'Critical')) as cred_n)
  select m.key, m.label, m.value, m.tone, m.link, true
    from n, lateral (values
      ('leave_waiting', 'Leave requests waiting for a decision', n.wait_n::text, case when n.wait_n > 0 then 'warn' else 'ok' end, '#/hr/leave'),
      ('credentials',   'Credentials expired or about to expire', n.cred_n::text, case when n.cred_n > 0 then 'bad' else 'ok' end, '#/hr/credentials')
    ) m (key, label, value, tone, link)
   where hr_staff(current_person_id())
$$;
revoke all on function people_measures(jsonb) from public, anon, authenticated;
select _register_provider('measure', 'people.hr', 'people', 'people_measures(jsonb)', 'Human Resource');

-- ---------------------------------------------------------------- Core: my measures
-- Every measure the person may see, each marked shown or not. Before they choose, the first N suggested ones show
-- (app_measures_start). A chosen measure the person can no longer see is simply not returned.
create or replace function my_measures() returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); items jsonb := '[]'; p record; got jsonb; off jsonb := '[]'; mine text[];
  n int := coalesce(setting_num('app_measures_start'), 4)::int;
begin
  if me is null or coalesce(current_level(), 6) = 6 then
    return jsonb_build_object('allowed', false, 'reason', 'Sign in with your own staff account to see your measures.');
  end if;
  for p in select c.key, c.module, c.label from core_providers c
            where c.kind = 'measure'
              and (c.module = 'core' or exists (select 1 from org_stacks o where o.org_id = current_org() and o.stack_id = c.module))
            order by c.key loop
    begin
      got := call_provider('measure', p.key, '{}');
      items := items || coalesce((select jsonb_agg(x - 'key' || jsonb_build_object('id', p.key || ':' || (x ->> 'key'), 'stack', p.module, 'group', p.label))
                                    from jsonb_array_elements(got) x), '[]');
    exception when others then
      off := off || jsonb_build_object('source', p.key, 'label', p.label);
    end;
  end loop;
  select ids into mine from person_measures where person = me;
  return jsonb_build_object('allowed', true, 'chosen', mine is not null, 'max', 12, 'unavailable', off,
    'items', (select coalesce(jsonb_agg(x.v || jsonb_build_object('shown',
                 case when mine is not null then (x.v ->> 'id') = any (mine)
                      else coalesce((x.v ->> 'starter')::boolean, false) and x.starter_no <= n end) order by x.ord), '[]')
                from (select v, ord, count(*) filter (where coalesce((v ->> 'starter')::boolean, false)) over (order by ord) as starter_no
                        from jsonb_array_elements(items) with ordinality e (v, ord)) x));
end $$;

-- Save the person's own choice. Only measures they can see now, at most twelve. An empty list shows none.
create or replace function save_my_measures(p_ids text[]) returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); m jsonb; bad text; ids text[] := coalesce(p_ids, '{}');
begin
  m := my_measures();
  if not (m ->> 'allowed')::boolean then return m; end if;
  if cardinality(ids) > 12 then return jsonb_build_object('allowed', false, 'reason', 'Choose twelve measures or fewer.'); end if;
  select i into bad from unnest(ids) i where not exists (select 1 from jsonb_array_elements(m -> 'items') x where x ->> 'id' = i) limit 1;
  if bad is not null then return jsonb_build_object('allowed', false, 'reason', 'That measure is not one you can see: ' || bad); end if;
  insert into person_measures (person, ids) values (me, ids)
    on conflict (person) do update set ids = excluded.ids, saved_at = now();
  return jsonb_build_object('allowed', true);
end $$;
grant execute on function my_measures(), save_my_measures(text[]) to authenticated;
revoke execute on function my_measures(), save_my_measures(text[]) from public, anon;

select _hand_functions_to_app();
