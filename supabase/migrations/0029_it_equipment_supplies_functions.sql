-- Applied to the dev project on 2026-11-28 as migration 20261128193108_it_equipment_supplies_functions.

create or replace function has_capability(p_person uuid, p_cap text) returns boolean
language plpgsql stable security definer set search_path to 'public' as $$
declare app text; eff text;
begin
  select app_id into app from capabilities where key = p_cap;
  if app is null or p_person is null then return false; end if;
  if not exists (select 1 from people where id = p_person and active and level between 1 and 5) then return false; end if;
  select effect into eff from person_capabilities
   where person_id = p_person and capability = p_cap and (ends is null or ends >= current_date);
  if eff = 'deny' then return false; end if;
  if eff = 'grant' then return true; end if;
  return exists (select 1 from role_assignments a join roles r on r.name = a.role
                   join role_capabilities rc on rc.base in (r.base, r.name) and rc.capability = p_cap
                  where a.person_id = p_person and assignment_active(a) and a.department_id = any (app_departments(app)))
      or exists (select 1 from unnest(app_departments(app)) d(id)
                  where chief_over(p_person, d.id)
                    and exists (select 1 from role_capabilities rc where rc.base = 'Director' and rc.capability = p_cap));
end $$;

create or replace function capability_matrix(p_person uuid, p_app text) returns jsonb
language plpgsql stable security definer set search_path to 'public' as $$
declare me uuid := current_person_id(); lvl int := current_level(); out jsonb;
begin
  if me is null then return jsonb_build_object('allowed', false, 'reason', 'Sign in first.'); end if;
  if p_person <> me and coalesce(lvl, 0) <> 6 and not has_capability(me, p_app || '.team.manage') then
    return jsonb_build_object('allowed', false, 'reason', 'Only the System Architect or someone who manages this team can see another person''s access.');
  end if;
  select coalesce(jsonb_agg(jsonb_build_object(
      'key', c.key, 'area', c.area, 'label', c.label, 'description', c.description, 'sensitive', c.sensitive,
      'from_role', exists (select 1 from role_assignments a join roles r on r.name = a.role
                             join role_capabilities rc on rc.base in (r.base, r.name) and rc.capability = c.key
                            where a.person_id = p_person and assignment_active(a) and a.department_id = any (app_departments(p_app)))
                   or exists (select 1 from unnest(app_departments(p_app)) d(id) where chief_over(p_person, d.id)
                                and exists (select 1 from role_capabilities rc where rc.base = 'Director' and rc.capability = c.key)),
      'override', pc.effect, 'reason', pc.reason, 'by', (select full_name from people where id = pc.granted_by),
      'effective', has_capability(p_person, c.key)) order by c.sort), '[]')
    into out
  from capabilities c
  left join person_capabilities pc on pc.person_id = p_person and pc.capability = c.key and (pc.ends is null or pc.ends >= current_date)
  where c.app_id = p_app;
  return jsonb_build_object('allowed', true, 'person', p_person,
    'roles', (select coalesce(jsonb_agg(jsonb_build_object('department', a.department_id, 'role', a.role, 'base', r.base)), '[]')
                from role_assignments a join roles r on r.name = a.role where a.person_id = p_person and assignment_active(a)),
    'capabilities', out);
end $$;

create or replace function fy_of(d date) returns int language sql immutable as $$ select extract(year from d + interval '6 months')::int $$;

create or replace view it_equipment with (security_invoker = true) as
  select 'device'::text as source, r.id as ref, r.key as tag, r.name, coalesce(r.data ->> 'category', 'Device') as category,
         coalesce(l.name, r.data ->> 'location') as site, (r.data ->> 'purchased')::date as purchased, (r.data ->> 'warranty_ends')::date as warranty_ends,
         (r.data ->> 'cost')::numeric as cost, coalesce((r.data ->> 'replacement_cost')::numeric, (r.data ->> 'cost')::numeric, 0) as replacement_cost,
         coalesce((r.data ->> 'life_years')::int, 4) as life_years, coalesce(r.data ->> 'status', 'In service') as status,
         case when r.data ->> 'category' in ('Network', 'Phone') then 3 else 2 end as criticality,
         r.data ->> 'model' as model, r.data ->> 'serial' as serial, r.data ->> 'assigned' as assigned,
         coalesce((select sum(c.labor_cost + c.supply_cost) from it_tickets t join it_ticket_costs c on c.ticket = t.id where t.device = r.id), 0)::numeric as repairs
    from records r left join records l on l.kind = 'location' and l.key = r.data ->> 'location'
   where r.kind = 'device'
  union all
  select 'network', n.id, n.hostname, coalesce(n.model, n.kind),
         case n.kind when 'Access point' then 'Wireless' when 'UPS' then 'Power' when 'Server' then 'Server' else 'Network' end,
         s.name, n.purchased, n.warranty_ends, n.cost, coalesce(n.replacement_cost, n.cost, 0), coalesce(n.life_years, 7), n.status, n.criticality,
         n.model, n.serial, n.closet, 0::numeric
    from net_nodes n join net_sites s on s.id = n.site;
grant select on it_equipment to k12_app, authenticated;

create or replace function _it_can_see_equipment() returns boolean language sql stable security definer set search_path to 'public' as $$
  select has_capability(current_person_id(), 'technology.ticket.view') or has_capability(current_person_id(), 'technology.device.manage')
      or has_capability(current_person_id(), 'technology.reports.view') or has_capability(current_person_id(), 'technology.network.view')
$$;

create or replace function _it_equipment_scored() returns table (
  source text, ref uuid, tag text, name text, category text, site text, purchased date, warranty_ends date, cost numeric, replacement_cost numeric,
  life_years int, status text, criticality int, model text, serial text, assigned text, repairs numeric,
  age numeric, due date, due_fy int, score numeric)
language sql stable security definer set search_path to 'public' as $$
  select e.source, e.ref, e.tag, e.name, e.category, e.site, e.purchased, e.warranty_ends, e.cost, e.replacement_cost, e.life_years, e.status, e.criticality,
         e.model, e.serial, e.assigned, e.repairs,
         round(((current_date - e.purchased) / 365.25)::numeric, 1),
         (e.purchased + make_interval(years => e.life_years))::date,
         fy_of((e.purchased + make_interval(years => e.life_years))::date),
         least(100, round((
             least(coalesce((current_date - e.purchased) / 365.25 / nullif(e.life_years, 0), 0), 1.5) * 40
           + case when e.warranty_ends < current_date then 15 else 0 end
           + coalesce(least(e.repairs / nullif(e.replacement_cost, 0), 1), 0) * 25
           + e.criticality * 4
           + case when e.status in ('Down', 'Degraded') then 10 else 0 end)::numeric))
    from it_equipment e
   where e.purchased is not null and e.status not in ('Retired', 'Disposed')
$$;

create or replace function equipment_search(p_q text default null, p_category text default null, p_site text default null, p_flag text default null,
  p_sort text default 'score', p_limit int default 50, p_offset int default 0) returns jsonb
language plpgsql stable security definer set search_path to 'public' as $$
declare q text := nullif(trim(coalesce(p_q, '')), ''); out jsonb; cfy int := fy_of(current_date);
begin
  if not _it_can_see_equipment() then return refuse('technology.equipment.view', 'Seeing equipment needs a technology permission.', null); end if;
  with s as (select * from _it_equipment_scored()),
  f as (
    select s.*,
      case when s.due_fy <= cfy then 'Past expected life' when s.due_fy = cfy + 1 then 'Due next year'
           when s.warranty_ends < current_date then 'Warranty expired' when s.warranty_ends < current_date + 90 then 'Warranty ends in 90 days' else 'OK' end as flag
    from s
    where (q is null or s.tag ilike '%' || q || '%' or s.name ilike '%' || q || '%' or coalesce(s.model, '') ilike '%' || q || '%'
           or coalesce(s.serial, '') ilike '%' || q || '%' or coalesce(s.site, '') ilike '%' || q || '%' or coalesce(s.assigned, '') ilike '%' || q || '%')
  ),
  g as (select * from f where (p_category is null or f.category = p_category) and (p_site is null or f.site = p_site)
          and (p_flag is null or f.flag = p_flag or (p_flag = 'Down or degraded' and f.status in ('Down', 'Degraded'))))
  select jsonb_build_object('allowed', true,
    'total', (select count(*) from g),
    'summary', (select jsonb_build_object('count', count(*), 'value', coalesce(sum(replacement_cost), 0),
                  'past_life', count(*) filter (where due_fy <= cfy), 'past_life_cost', coalesce(sum(replacement_cost) filter (where due_fy <= cfy), 0),
                  'due_next', count(*) filter (where due_fy = cfy + 1), 'due_next_cost', coalesce(sum(replacement_cost) filter (where due_fy = cfy + 1), 0),
                  'warranty_expired', count(*) filter (where warranty_ends < current_date),
                  'warranty_90', count(*) filter (where warranty_ends between current_date and current_date + 90)) from g),
    'facets', jsonb_build_object(
       'category', (select coalesce(jsonb_agg(jsonb_build_object('v', category, 'n', n) order by n desc), '[]') from (select category, count(*) n from f group by 1) x),
       'site', (select coalesce(jsonb_agg(jsonb_build_object('v', site, 'n', n) order by site), '[]') from (select site, count(*) n from f where site is not null group by 1) x),
       'flag', (select coalesce(jsonb_agg(jsonb_build_object('v', flag, 'n', n)), '[]') from (select flag, count(*) n from f group by 1) x)),
    'rows', (select coalesce(jsonb_agg(to_jsonb(r)), '[]') from (
        select * from g order by
          case when p_sort = 'score' then -g.score end, case when p_sort = 'age' then -g.age end,
          case when p_sort = 'warranty' then g.warranty_ends end, case when p_sort = 'cost' then -g.replacement_cost end,
          case when p_sort = 'tag' then g.tag end, g.tag
        limit least(greatest(p_limit, 1), 500) offset greatest(p_offset, 0)) r),
    'current_fy', cfy) into out;
  return out;
end $$;

create or replace function replacement_forecast(p_years int default 5) returns jsonb
language plpgsql stable security definer set search_path to 'public' as $$
declare cfy int := fy_of(current_date); out jsonb;
begin
  if not _it_can_see_equipment() then return refuse('technology.equipment.view', 'Seeing the forecast needs a technology permission.', null); end if;
  with s as (select * from _it_equipment_scored()),
  yrs as (select generate_series(cfy, cfy + greatest(p_years, 1) - 1) fy)
  select jsonb_build_object('allowed', true, 'current_fy', cfy,
    'backlog', (select jsonb_build_object('count', count(*), 'cost', coalesce(sum(replacement_cost), 0),
                    'critical', count(*) filter (where criticality >= 4)) from s where due_fy < cfy),
    'years', (select jsonb_agg(jsonb_build_object('fy', y.fy,
                 'count', (select count(*) from s where s.due_fy = y.fy), 'cost', (select coalesce(sum(replacement_cost), 0) from s where s.due_fy = y.fy),
                 'by_category', (select coalesce(jsonb_object_agg(category, c), '{}') from (select category, sum(replacement_cost) c from s where s.due_fy = y.fy group by 1) z))
               order by y.fy) from yrs y),
    'backlog_by_category', (select coalesce(jsonb_object_agg(category, c), '{}') from (select category, sum(replacement_cost) c from s where s.due_fy < cfy group by 1) z),
    'categories', (select coalesce(jsonb_agg(distinct category), '[]') from s),
    'by_site', (select coalesce(jsonb_agg(x order by x.backlog_cost desc), '[]') from (
                  select site, coalesce(sum(replacement_cost) filter (where due_fy < cfy), 0) backlog_cost, count(*) filter (where due_fy < cfy) backlog,
                         coalesce(sum(replacement_cost) filter (where due_fy between cfy and cfy + p_years - 1), 0) due_cost
                    from s group by site having count(*) filter (where due_fy < cfy + p_years) > 0 order by 2 desc limit 20) x),
    'top_risk', (select coalesce(jsonb_agg(to_jsonb(t) - 'ref'), '[]') from (select * from s order by score desc, replacement_cost desc limit 12) t)
  ) into out;
  return out;
end $$;

create or replace function create_replacement_plan(p_name text, p_annual_budget numeric, p_years int default 5, p_strategy text default 'Risk first') returns jsonb
language plpgsql security definer set search_path to 'public' as $$
declare me uuid := current_person_id(); cfy int := fy_of(current_date); remaining numeric[]; i int; placed int; pid text;
  r record; tot numeric := 0; unf_n int := 0; unf_c numeric := 0; crit_unf int := 0; backlog_last int := null; backlog_unf int := 0;
  per jsonb := '[]'; need numeric; reasons jsonb := '[]'; verdict text; tone text; summ text; cat jsonb;
begin
  if not has_capability(me, 'technology.plan.manage') then return refuse('technology.plan.manage', 'Building replacement plans needs "Build replacement plans".', p_name); end if;
  if coalesce(trim(p_name), '') = '' then return jsonb_build_object('allowed', false, 'reason', 'Name the plan.'); end if;
  if p_annual_budget is null or p_annual_budget < 0 then return jsonb_build_object('allowed', false, 'reason', 'Enter the yearly budget for replacements.'); end if;
  p_years := least(greatest(coalesce(p_years, 5), 1), 10);
  remaining := array_fill(p_annual_budget, array[p_years]);
  insert into it_replacement_plans (name, start_fy, horizon_years, annual_budget, strategy, created_by)
    values (trim(p_name), cfy, p_years, p_annual_budget, coalesce(p_strategy, 'Risk first'), me) returning id into pid;
  for r in select * from _it_equipment_scored() s where s.due_fy <= cfy + p_years - 1
            order by case when p_strategy = 'Oldest first' then s.due end, s.score desc, s.due loop
    tot := tot + r.replacement_cost;
    placed := null;
    for i in greatest(r.due_fy - cfy + 1, 1) .. p_years loop
      if remaining[i] >= r.replacement_cost then remaining[i] := remaining[i] - r.replacement_cost; placed := cfy + i - 1; exit; end if;
    end loop;
    if placed is null then
      unf_n := unf_n + 1; unf_c := unf_c + r.replacement_cost;
      if r.criticality >= 4 then crit_unf := crit_unf + 1; end if;
      if r.due_fy < cfy then backlog_unf := backlog_unf + 1; end if;
    elsif r.due_fy < cfy then backlog_last := greatest(coalesce(backlog_last, placed), placed);
    end if;
    insert into it_replacement_plan_lines (plan, source, tag, name, category, site, due_fy, fy, cost, score, reason)
      values (pid, r.source, r.tag, r.name, r.category, r.site, r.due_fy, placed, r.replacement_cost, r.score,
              concat_ws('; ', case when r.due_fy < cfy then format('%s years past its %s-year life', round(r.age - r.life_years, 1), r.life_years) else format('reaches its %s-year life in FY%s', r.life_years, r.due_fy) end,
                        case when r.warranty_ends < current_date then 'warranty expired' end,
                        case when r.repairs > 0 then format('%s in repairs', money_text(r.repairs)) end,
                        case when r.criticality >= 4 then 'critical to the network' end,
                        case when r.status in ('Down', 'Degraded') then lower(r.status) || ' now' end));
  end loop;
  for i in 1 .. p_years loop
    per := per || jsonb_build_object('fy', cfy + i - 1, 'budget', p_annual_budget, 'planned', p_annual_budget - remaining[i],
             'count', (select count(*) from it_replacement_plan_lines where plan = pid and fy = cfy + i - 1));
  end loop;
  need := ceil(tot / p_years / 1000) * 1000;
  select coalesce(jsonb_object_agg(category, c), '{}') into cat from (select category, sum(cost) c from it_replacement_plan_lines where plan = pid and fy is null group by 1) z;
  reasons := reasons || jsonb_build_object('ok', p_annual_budget >= need, 'text',
               format('Budget: %s a year against %s due over %s years (%s a year to keep pace).', money_text(p_annual_budget), money_text(tot), p_years, money_text(need)));
  if backlog_unf = 0 then
    reasons := reasons || jsonb_build_object('ok', true, 'text', case when backlog_last is null then 'Backlog: nothing is past its expected life.'
                          else format('Backlog: everything already past its life is replaced by FY%s.', backlog_last) end);
  else
    reasons := reasons || jsonb_build_object('ok', false, 'text', format('Backlog: %s items already past their life stay unfunded through FY%s.', backlog_unf, cfy + p_years - 1));
  end if;
  reasons := reasons || jsonb_build_object('ok', unf_n = 0, 'text', case when unf_n = 0 then 'Coverage: every item that comes due in the plan is funded.'
               else format('Coverage: %s items (%s) are left unfunded, mostly %s.', unf_n, money_text(unf_c),
                           coalesce((select string_agg(lower(k), ' and ') from (select key k from jsonb_each(cat) order by value::numeric desc limit 2) z), 'mixed')) end);
  if crit_unf > 0 then reasons := reasons || jsonb_build_object('ok', false, 'text', format('Risk: %s unfunded items are core network or power equipment. A failure there takes a whole campus offline.', crit_unf)); end if;
  if unf_n = 0 then verdict := 'Adopt'; tone := 'ok'; summ := 'Fully funded. Adopt it.';
  elsif unf_c <= tot * 0.25 and crit_unf = 0 then verdict := 'Review'; tone := 'warn'; summ := format('Mostly funded. %s is left over; raise the budget to %s a year or accept the gap.', money_text(unf_c), money_text(need));
  else verdict := 'Underfunded'; tone := 'bad'; summ := format('Raise the yearly budget to about %s, or %s of replacements go unfunded.', money_text(need), money_text(unf_c)); end if;
  update it_replacement_plans set
    summary = jsonb_build_object('total', tot, 'funded', tot - unf_c, 'unfunded', unf_c, 'unfunded_count', unf_n, 'needed_per_year', need,
                                 'backlog_cleared_fy', case when backlog_unf = 0 then backlog_last end, 'years', per, 'unfunded_by_category', cat,
                                 'items', (select count(*) from it_replacement_plan_lines where plan = pid)),
    recommendation = jsonb_build_object('verdict', verdict, 'tone', tone, 'summary', summ, 'reasons', reasons)
   where id = pid;
  perform write_audit('technology.plan.create', 'Allowed', pid);
  return jsonb_build_object('allowed', true, 'plan', pid);
end $$;

create or replace function adopt_replacement_plan(p_plan text, p_note text default null) returns jsonb
language plpgsql security definer set search_path to 'public' as $$
declare me uuid := current_person_id(); p it_replacement_plans;
begin
  if not has_capability(me, 'technology.requisition.approve') then return refuse('technology.plan.adopt', 'Adopting a plan needs "Approve department purchases".', p_plan); end if;
  select * into p from it_replacement_plans where id = p_plan;
  if not found then return jsonb_build_object('allowed', false, 'reason', 'That plan no longer exists.'); end if;
  if p.recommendation ->> 'verdict' = 'Underfunded' and coalesce(trim(p_note), '') = '' then
    return jsonb_build_object('allowed', false, 'reason', 'The recommendation is not to adopt this plan as funded. Write a note saying why you are adopting it anyway.');
  end if;
  update it_replacement_plans set status = 'Archived' where status = 'Adopted' and id <> p_plan;
  update it_replacement_plans set status = 'Adopted', adopted_by = me, adopted_at = now() where id = p_plan;
  perform write_audit('technology.plan.adopt', 'Allowed', concat_ws(': ', p_plan, nullif(trim(p_note), '')));
  return jsonb_build_object('allowed', true);
end $$;

create or replace function archive_replacement_plan(p_plan text) returns jsonb
language plpgsql security definer set search_path to 'public' as $$
declare me uuid := current_person_id();
begin
  if not has_capability(me, 'technology.plan.manage') then return refuse('technology.plan.manage', 'Archiving plans needs "Build replacement plans".', p_plan); end if;
  update it_replacement_plans set status = 'Archived' where id = p_plan;
  perform write_audit('technology.plan.archive', 'Allowed', p_plan);
  return jsonb_build_object('allowed', true);
end $$;

create or replace function recommend_supply_actions() returns jsonb
language plpgsql stable security definer set search_path to 'public' as $$
declare out jsonb := '[]'; r record; daily numeric; cover numeric; lead int; reasons jsonb; verdict text; tone text; summ text; action text; target_rp numeric;
begin
  if not _it_can_see_equipment() then return refuse('technology.supply.view', 'Seeing supplies needs a technology permission.', null); end if;
  for r in
    select it.id, it.key, it.name, it.data, i.on_hand, i.reorder_point, i.reorder_qty, i.unit_cost,
           coalesce((select sum(s.qty) from it_ticket_supplies s where s.item = it.id and s.used_at > now() - interval '90 days'), 0) as used90,
           (select r2.id from requisition_lines l join requisitions r2 on r2.id = l.requisition left join purchase_orders o on o.requisition = r2.id
             where l.item = it.id and r2.status in ('Awaiting department approval', 'Pending approval', 'PO issued') and coalesce(o.status, 'Issued') in ('Issued', 'Ordered')
             order by r2.created_at desc limit 1) as open_req
      from records it join inventory i on i.item = it.id
     where it.kind = 'item' and it.data ->> 'department' = 'technology'
     order by it.name
  loop
    daily := r.used90 / 90.0;
    lead := coalesce((r.data ->> 'lead_days')::int, 10);
    cover := case when daily > 0 then round(r.on_hand / daily) end;
    target_rp := ceil(daily * lead * 1.5);
    reasons := jsonb_build_array(
      jsonb_build_object('ok', null, 'text', format('Use: %s in the last 90 days%s.', trim_scale(r.used90),
                         case when daily > 0 then format(', about %s a week', trim_scale(round(daily * 7, 1))) else '' end)),
      jsonb_build_object('ok', coalesce(cover, 999) > lead, 'text', case when cover is null then format('Cover: %s on hand and no recent use.', trim_scale(r.on_hand))
                         else format('Cover: %s on hand lasts about %s days; delivery takes about %s days.', trim_scale(r.on_hand), cover, lead) end));
    action := null;
    if r.open_req is not null then
      verdict := 'On order'; tone := 'ok'; summ := format('Already on %s. Nothing to do.', r.open_req);
      reasons := reasons || jsonb_build_object('ok', true, 'text', format('Order: %s is in progress.', r.open_req));
    elsif r.on_hand <= r.reorder_point then
      verdict := 'Reorder now'; tone := 'bad'; action := 'restock';
      summ := format('At or below the reorder point of %s. Request %s.', trim_scale(r.reorder_point), trim_scale(r.reorder_qty));
      reasons := reasons || jsonb_build_object('ok', false, 'text', format('Stock: %s on hand, reorder point %s.', trim_scale(r.on_hand), trim_scale(r.reorder_point)))
                         || jsonb_build_object('ok', null, 'text', format('Cost: %s x %s = %s, checked against the budget when the request is drafted.', trim_scale(r.reorder_qty), money_text(r.unit_cost), money_text(r.reorder_qty * r.unit_cost)));
    elsif cover is not null and cover <= lead * 1.5 then
      verdict := 'Reorder soon'; tone := 'warn'; action := 'restock';
      summ := format('Stock will run low before a new order could arrive. Request %s now and raise the reorder point to %s.', trim_scale(r.reorder_qty), trim_scale(target_rp));
      reasons := reasons || jsonb_build_object('ok', false, 'text', format('Reorder point: %s is too low for this pace; %s covers delivery time with a safety margin.', trim_scale(r.reorder_point), trim_scale(target_rp)));
    elsif target_rp > r.reorder_point then
      verdict := 'Raise reorder point'; tone := 'warn'; action := 'adjust';
      summ := format('Use has picked up. Raise the reorder point from %s to %s.', trim_scale(r.reorder_point), trim_scale(target_rp));
      reasons := reasons || jsonb_build_object('ok', false, 'text', format('Reorder point: at this pace, %s covers delivery time with a safety margin.', trim_scale(target_rp)));
    elsif cover is not null and cover > 365 and r.on_hand > r.reorder_qty * 2 then
      verdict := 'Overstocked'; tone := 'warn'; action := 'adjust';
      summ := 'More than a year of stock. Lower the order quantity next time.';
      reasons := reasons || jsonb_build_object('ok', null, 'text', format('Money: %s is sitting on the shelf.', money_text(r.on_hand * r.unit_cost)));
    else
      verdict := 'Healthy'; tone := 'ok'; summ := 'Stock and reorder point fit how fast it is used.';
    end if;
    out := out || jsonb_build_object('item', r.id, 'key', r.key, 'name', r.name, 'on_hand', r.on_hand, 'reorder_point', r.reorder_point, 'reorder_qty', r.reorder_qty,
             'unit_cost', r.unit_cost, 'used90', r.used90, 'cover_days', cover, 'lead_days', lead, 'open_req', r.open_req, 'action', action, 'suggested_reorder_point', target_rp,
             'rec', jsonb_build_object('verdict', verdict, 'tone', tone, 'summary', summ, 'reasons', reasons));
  end loop;
  return jsonb_build_object('allowed', true, 'items', out);
end $$;

create or replace function request_restock(p_item_key text, p_qty numeric default null) returns jsonb
language plpgsql security definer set search_path to 'public' as $$
declare me uuid := current_person_id(); it records; inv inventory; rid text; ven uuid; acct uuid; ev bigint; qty numeric;
begin
  if not (has_capability(me, 'technology.requisition.submit') or has_capability(me, 'technology.inventory.adjust')) then
    return refuse('technology.requisition.submit', 'Requesting a restock needs "Request purchases".', p_item_key);
  end if;
  select * into it from records where kind = 'item' and key = p_item_key;
  if not found then return jsonb_build_object('allowed', false, 'reason', 'That supply no longer exists.'); end if;
  select * into inv from inventory where item = it.id order by on_hand limit 1;
  if exists (select 1 from requisition_lines l join requisitions r on r.id = l.requisition left join purchase_orders o on o.requisition = r.id
              where l.item = it.id and r.status in ('Awaiting department approval', 'Pending approval', 'PO issued') and coalesce(o.status, 'Issued') in ('Issued', 'Ordered')) then
    return jsonb_build_object('allowed', false, 'reason', 'This supply is already on order.');
  end if;
  qty := coalesce(p_qty, inv.reorder_qty);
  if qty is null or qty <= 0 then return jsonb_build_object('allowed', false, 'reason', 'Enter a quantity.'); end if;
  ven := record_id('vendor', it.data ->> 'vendor'); acct := record_id('account_code', it.data ->> 'account');
  insert into requisitions (title, department, account, vendor, amount, status, note, requested_by, source)
    values (format('Restock: %s x%s', it.name, trim_scale(qty)), it.data ->> 'department', acct, ven, qty * inv.unit_cost, 'Awaiting department approval',
            format('Requested from the supply recommendation with %s on hand (reorder point %s).', trim_scale(inv.on_hand), trim_scale(inv.reorder_point)), me, 'Recommendation')
    returning id into rid;
  insert into requisition_lines (requisition, item, location, qty, unit_cost) values (rid, it.id, inv.location, qty, inv.unit_cost);
  ev := _publish('procurement.requisition.drafted', jsonb_build_object('requisition', rid, 'item', it.id, 'qty', qty, 'department', it.data ->> 'department'), null);
  update requisitions set trace = ev where id = rid;
  perform recommend_requisition(rid);
  return jsonb_build_object('allowed', true, 'requisition', rid);
end $$;

select _hand_functions_to_app();
