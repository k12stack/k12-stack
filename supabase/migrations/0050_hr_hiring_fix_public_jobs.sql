-- Applied to the dev project on 2026-11-28 as migration 20261128231614_hr_hiring_fix_public_jobs.

create or replace function public_jobs(p_q text default null, p_district text default null, p_category text default null,
  p_type text default null, p_region text default null, p_limit int default 50, p_offset int default 0)
returns jsonb language plpgsql stable security definer set search_path = public as $$
declare q text := nullif(trim(lower(coalesce(p_q, ''))), ''); res jsonb; tot int; facets jsonb;
begin
  with o as (select * from _hire_orgs(p_district)),
  j as (select jp as rw, o.slug o_slug, o.name o_name, o.kind o_kind from job_postings jp join o on o.id = jp.org_id
         where _hire_live(jp) and jp.visibility in ('External', 'Both')
           and (p_district is not null or jp.listing = 'Global')),
  f as (select j.* from j left join brand_kits b on b.org_id = (j.rw).org_id left join records r on r.id = (j.rw).campus
         where (q is null or lower(concat_ws(' ', (j.rw).title, (j.rw).category, j.o_name, r.name, (j.rw).summary, (j.rw).certification, (j.rw).job_no, b.city)) like '%' || q || '%')
           and (p_category is null or (j.rw).category = p_category)
           and (p_type is null or (j.rw).employment_type = p_type)
           and (p_region is null or b.region = p_region or b.city ilike p_region))
  select (select count(*) from f),
         (select coalesce(jsonb_agg(_hire_card(p.rw, p.o_slug, p.o_name, p.o_kind) order by (p.rw).opens_on desc, (p.rw).job_no), '[]')
            from (select * from f order by (f.rw).opens_on desc, (f.rw).job_no limit greatest(1, least(p_limit, 200)) offset greatest(p_offset, 0)) p),
         jsonb_build_object(
           'categories', (select coalesce(jsonb_object_agg(c.category, c.n), '{}') from (select (rw).category, count(*) n from j group by 1) c),
           'types', (select coalesce(jsonb_object_agg(c.employment_type, c.n), '{}') from (select (rw).employment_type, count(*) n from j group by 1) c),
           'districts', (select coalesce(jsonb_agg(jsonb_build_object('slug', d.o_slug, 'name', _hire_strip(d.o_name), 'sample', d.o_kind in ('demo', 'sandbox'), 'jobs', d.n) order by d.o_name), '[]')
                           from (select o_slug, o_name, o_kind, count(*) n from j group by 1, 2, 3) d))
    into tot, res, facets;
  return jsonb_build_object('total', tot, 'jobs', res, 'facets', facets);
end $$;
alter function public_jobs(text, text, text, text, text, int, int) owner to postgres;
grant execute on function public_jobs(text, text, text, text, text, int, int) to anon, authenticated;
