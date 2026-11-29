-- Applied to the dev project on 2026-11-28 as migration 20261128201607_equipment_search_condition_filters.

CREATE OR REPLACE FUNCTION public.equipment_search(p_q text DEFAULT NULL::text, p_category text DEFAULT NULL::text, p_site text DEFAULT NULL::text, p_flag text DEFAULT NULL::text, p_sort text DEFAULT 'score'::text, p_limit integer DEFAULT 50, p_offset integer DEFAULT 0)
 RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO 'public'
AS $function$
declare q text := nullif(trim(coalesce(p_q, '')), ''); out jsonb; cfy int := fy_of(current_date);
begin
  if not _it_can_see_equipment() then return refuse('technology.equipment.view', 'Seeing equipment needs a technology permission.', null); end if;
  with s as (select * from _it_equipment_scored()),
  f as (
    select s.*,
      case when s.due_fy <= cfy then 'Past expected life' when s.due_fy = cfy + 1 then 'Due next year'
           when s.warranty_ends < current_date then 'Warranty expired' when s.warranty_ends < current_date + 90 then 'Warranty ends in 90 days' else 'OK' end as flag,
      s.due_fy <= cfy as c_past, s.due_fy = cfy + 1 as c_next, coalesce(s.warranty_ends < current_date, false) as c_wexp,
      coalesce(s.warranty_ends between current_date and current_date + 90, false) as c_w90, s.status in ('Down', 'Degraded') as c_down
    from s
    where (q is null or s.tag ilike '%' || q || '%' or s.name ilike '%' || q || '%' or coalesce(s.model, '') ilike '%' || q || '%'
           or coalesce(s.serial, '') ilike '%' || q || '%' or coalesce(s.site, '') ilike '%' || q || '%' or coalesce(s.assigned, '') ilike '%' || q || '%')
  ),
  fc as (select * from f where (p_category is null or f.category = p_category) and (p_site is null or f.site = p_site)),
  g as (select * from fc where p_flag is null
          or (p_flag = 'Past expected life' and c_past) or (p_flag = 'Due next year' and c_next) or (p_flag = 'Warranty expired' and c_wexp)
          or (p_flag = 'Warranty ends in 90 days' and c_w90) or (p_flag = 'Down or degraded' and c_down))
  select jsonb_build_object('allowed', true,
    'total', (select count(*) from g),
    'summary', (select jsonb_build_object('count', count(*), 'value', coalesce(sum(replacement_cost), 0),
                  'past_life', count(*) filter (where c_past), 'past_life_cost', coalesce(sum(replacement_cost) filter (where c_past), 0),
                  'due_next', count(*) filter (where c_next), 'due_next_cost', coalesce(sum(replacement_cost) filter (where c_next), 0),
                  'warranty_expired', count(*) filter (where c_wexp), 'warranty_90', count(*) filter (where c_w90)) from g),
    'facets', jsonb_build_object(
       'category', (select coalesce(jsonb_agg(jsonb_build_object('v', category, 'n', n) order by n desc), '[]') from (select category, count(*) n from f group by 1) x),
       'site', (select coalesce(jsonb_agg(jsonb_build_object('v', site, 'n', n) order by site), '[]') from (select site, count(*) n from f where site is not null group by 1) x),
       'flag', (select jsonb_build_array(
                  jsonb_build_object('v', 'Past expected life', 'n', count(*) filter (where c_past)),
                  jsonb_build_object('v', 'Due next year', 'n', count(*) filter (where c_next)),
                  jsonb_build_object('v', 'Warranty expired', 'n', count(*) filter (where c_wexp)),
                  jsonb_build_object('v', 'Warranty ends in 90 days', 'n', count(*) filter (where c_w90)),
                  jsonb_build_object('v', 'Down or degraded', 'n', count(*) filter (where c_down))) from fc)),
    'rows', (select coalesce(jsonb_agg(to_jsonb(r) - 'c_past' - 'c_next' - 'c_wexp' - 'c_w90' - 'c_down'), '[]') from (
        select * from g order by
          case when p_sort = 'score' then -g.score end, case when p_sort = 'age' then -g.age end,
          case when p_sort = 'warranty' then g.warranty_ends end, case when p_sort = 'cost' then -g.replacement_cost end,
          case when p_sort = 'tag' then g.tag end, g.tag
        limit least(greatest(p_limit, 1), 500) offset greatest(p_offset, 0)) r),
    'current_fy', cfy) into out;
  return out;
end $function$;
select _hand_functions_to_app();
