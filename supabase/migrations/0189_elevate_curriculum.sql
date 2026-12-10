-- 0189 Elevate Stack: the district's standards (TEKS) and adopted instructional materials beside its professional
-- learning (docs/work-orders/2026-12-09-elevate.md; design in docs/design/elevate.md, "Curriculum links").
--
-- Teaching and Learning owns standards and the curriculum library (0076, 0079). Until now it announced neither, so
-- Elevate had nothing to link a resource or a growth plan line to. Here:
--   * Teaching and Learning announces a standard when it is saved (learning.standard.saved) and an instructional
--     material when the district adopts it or stops using it (learning.material.adopted, learning.material.retired).
--     "Adopted" is the library's own record: a district-tier item whose source is "adopted" and that is active.
--   * Elevate listens and keeps a small reference to each: the code and words of a standard, the title of a material.
--     It never reads Teaching and Learning's tables, and Teaching and Learning never reads Elevate's.
--   * A resource in the professional learning library, and a line in a growth plan, can name standards and adopted
--     materials. They are context for the learning, never a rating criterion.
-- What a standard says is the district's own loaded copy (0076: "District-loaded, never invented here").

-- ------------------------------------------------------------------ Teaching and Learning announces
-- In a trigger the session may not yet know which district it is in (a seed, a bulk load), so the district of the row
-- is set for the announcement and put back afterwards.
create or replace function _learning_announce(p_org uuid, p_name text, p_payload jsonb) returns void language plpgsql security definer set search_path = public as $$
declare was text := coalesce(current_setting('k12.org', true), '');
begin
  perform set_config('k12.org', p_org::text, true);
  perform _publish(p_name, p_payload, null);
  perform set_config('k12.org', was, true);
end $$;
revoke all on function _learning_announce(uuid, text, jsonb) from public, anon, authenticated;

create or replace function _learning_standard_saved() returns trigger language plpgsql security definer set search_path = public as $$
begin
  if current_setting('k12.cloning', true) = 'on' then return new; end if;   -- a demo sandbox being copied (0180): the copy brings Elevate's references with it
  if tg_op = 'UPDATE' and (new.framework, new.code, new.statement, new.subject, new.grade, new.active) is not distinct from (old.framework, old.code, old.statement, old.subject, old.grade, old.active) then return new; end if;
  perform _learning_announce(new.org_id, 'learning.standard.saved', jsonb_build_object('standard', new.id, 'framework', new.framework, 'code', new.code,
    'statement', new.statement, 'subject', new.subject, 'grade', new.grade, 'active', new.active));
  return new;
end $$;
create trigger standards_announce after insert or update on standards for each row execute function _learning_standard_saved();

create or replace function _learning_material_changed() returns trigger language plpgsql security definer set search_path = public as $$
declare now_adopted boolean := new.source = 'adopted' and new.tier = 'district' and new.status = 'active';
        was_adopted boolean := tg_op = 'UPDATE' and old.source = 'adopted' and old.tier = 'district' and old.status = 'active';
begin
  if current_setting('k12.cloning', true) = 'on' then return new; end if;
  if now_adopted and (not was_adopted or (new.title, new.subject, new.grade_levels, new.sboe_approved) is distinct from (old.title, old.subject, old.grade_levels, old.sboe_approved)) then
    perform _learning_announce(new.org_id, 'learning.material.adopted', jsonb_build_object('item', new.id, 'title', new.title, 'kind', new.kind, 'subject', new.subject,
      'grade_levels', to_jsonb(new.grade_levels), 'sboe_approved', new.sboe_approved));
  elsif was_adopted and not now_adopted then
    perform _learning_announce(new.org_id, 'learning.material.retired', jsonb_build_object('item', new.id));
  end if;
  return new;
end $$;
create trigger curriculum_items_announce after insert or update on curriculum_items for each row execute function _learning_material_changed();
revoke all on function _learning_standard_saved(), _learning_material_changed() from public, anon, authenticated;

-- ------------------------------------------------------------------ Elevate's references
create table elv_standard_refs (
  id uuid primary key default gen_random_uuid(),
  standard uuid not null,                -- Teaching and Learning's id for it, as announced
  framework text not null, code text not null, statement text not null, subject text, grade text, active boolean not null default true,
  event bigint, updated_at timestamptz not null default now()
);
create table elv_material_refs (
  id uuid primary key default gen_random_uuid(),
  item uuid not null,                    -- Teaching and Learning's id for it, as announced
  title text not null, kind text, subject text, grade_levels text[] not null default '{}', sboe_approved boolean not null default false,
  adopted boolean not null default true, event bigint, updated_at timestamptz not null default now()
);
create table elv_resource_standards (
  resource uuid not null references elv_resources(id), standard uuid not null references elv_standard_refs(id), primary key (resource, standard)
);
create table elv_resource_materials (
  resource uuid not null references elv_resources(id), material uuid not null references elv_material_refs(id), primary key (resource, material)
);
select _org_table(t) from unnest(array['elv_standard_refs', 'elv_material_refs', 'elv_resource_standards', 'elv_resource_materials']::regclass[]) t;
create unique index elv_standard_refs_one on elv_standard_refs (org_id, standard);
create unique index elv_material_refs_one on elv_material_refs (org_id, item);
create index on elv_standard_refs (org_id, code);
revoke select on elv_standard_refs, elv_material_refs, elv_resource_standards, elv_resource_materials from authenticated;

alter table elv_plan_items add column standard uuid references elv_standard_refs(id), add column material uuid references elv_material_refs(id);

-- The handlers read only the event they are given, and write in the district the event belongs to.
create or replace function elevate_on_standard(p_event bigint) returns void language plpgsql security definer set search_path = public as $$
declare e events;
begin
  select * into e from events where id = p_event;
  insert into elv_standard_refs (org_id, standard, framework, code, statement, subject, grade, active, event)
    values (e.org_id, (e.payload ->> 'standard')::uuid, coalesce(e.payload ->> 'framework', 'TEKS'), e.payload ->> 'code', e.payload ->> 'statement',
            e.payload ->> 'subject', e.payload ->> 'grade', coalesce((e.payload ->> 'active')::boolean, true), p_event)
  on conflict (org_id, standard) do update set framework = excluded.framework, code = excluded.code, statement = excluded.statement, subject = excluded.subject,
    grade = excluded.grade, active = excluded.active, event = excluded.event, updated_at = now();
end $$;
create or replace function elevate_on_material(p_event bigint) returns void language plpgsql security definer set search_path = public as $$
declare e events;
begin
  select * into e from events where id = p_event;
  if e.name = 'learning.material.retired' then
    update elv_material_refs set adopted = false, event = p_event, updated_at = now() where org_id = e.org_id and item = (e.payload ->> 'item')::uuid;
    return;
  end if;
  insert into elv_material_refs (org_id, item, title, kind, subject, grade_levels, sboe_approved, adopted, event)
    values (e.org_id, (e.payload ->> 'item')::uuid, e.payload ->> 'title', e.payload ->> 'kind', e.payload ->> 'subject',
            array(select jsonb_array_elements_text(coalesce(e.payload -> 'grade_levels', '[]'))), coalesce((e.payload ->> 'sboe_approved')::boolean, false), true, p_event)
  on conflict (org_id, item) do update set title = excluded.title, kind = excluded.kind, subject = excluded.subject, grade_levels = excluded.grade_levels,
    sboe_approved = excluded.sboe_approved, adopted = true, event = excluded.event, updated_at = now();
end $$;
revoke all on function elevate_on_standard(bigint), elevate_on_material(bigint) from public, anon, authenticated;
insert into subscriptions (stack, pattern, purpose, handler) values
  ('elevate', 'learning.standard.saved', 'Keep a reference to each standard, so professional learning and growth plans can name it', 'elevate_on_standard'),
  ('elevate', 'learning.material.adopted', 'Keep a reference to each adopted instructional material, so professional learning and growth plans can name it', 'elevate_on_material'),
  ('elevate', 'learning.material.retired', 'Mark a material the district no longer uses, so it is not offered for a new link', 'elevate_on_material')
on conflict (stack, pattern) do update set purpose = excluded.purpose, handler = excluded.handler;

-- What is already in the library is announced once, district by district.
do $$
declare o uuid; s standards; c curriculum_items;
begin
  for o in select id from organizations loop
    for s in select * from standards where org_id = o loop
      perform _learning_announce(o, 'learning.standard.saved', jsonb_build_object('standard', s.id, 'framework', s.framework, 'code', s.code, 'statement', s.statement, 'subject', s.subject, 'grade', s.grade, 'active', s.active));
    end loop;
    for c in select * from curriculum_items where org_id = o and source = 'adopted' and tier = 'district' and status = 'active' loop
      perform _learning_announce(o, 'learning.material.adopted', jsonb_build_object('item', c.id, 'title', c.title, 'kind', c.kind, 'subject', c.subject, 'grade_levels', to_jsonb(c.grade_levels), 'sboe_approved', c.sboe_approved));
    end loop;
  end loop;
end $$;

-- ------------------------------------------------------------------ links
-- A resource names the standards and adopted materials it speaks to. By the library's keepers.
create or replace function elevate_resource_curriculum(p_resource uuid, p_kind text, p_ref uuid, p_on boolean default true) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('elevate.resources.manage', 'educator_effectiveness');
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if not exists (select 1 from elv_resources where id = p_resource) then return refuse('elevate.resources.manage', 'No such resource.'); end if;
  if p_kind = 'standard' then
    if not exists (select 1 from elv_standard_refs where id = p_ref and active) then return refuse('elevate.resources.manage', 'No such standard. Standards come from Teaching and Learning.'); end if;
    if coalesce(p_on, true) then insert into elv_resource_standards (resource, standard) values (p_resource, p_ref) on conflict do nothing;
    else delete from elv_resource_standards where resource = p_resource and standard = p_ref; end if;
  elsif p_kind = 'material' then
    if coalesce(p_on, true) and not exists (select 1 from elv_material_refs where id = p_ref and adopted) then return refuse('elevate.resources.manage', 'No such adopted material. Adoption is recorded in Teaching and Learning.'); end if;
    if coalesce(p_on, true) then insert into elv_resource_materials (resource, material) values (p_resource, p_ref) on conflict do nothing;
    else delete from elv_resource_materials where resource = p_resource and material = p_ref; end if;
  else
    return refuse('elevate.resources.manage', 'Link a standard or an adopted material.');
  end if;
  return a;
end $$;

-- What a picker shows: the district's standards and adopted materials, searched by code or words.
create or replace function elevate_curriculum(p_search text default null) returns jsonb language sql stable security definer set search_path = public as $$
  with q as (select nullif(trim(coalesce(p_search, '')), '') s)
  select jsonb_build_object('allowed', true,
    'says', 'Standards and adopted materials come from Teaching and Learning, as the district loaded and adopted them. They are context for learning, never a rating criterion.',
    'standards', (select coalesce(jsonb_agg(jsonb_build_object('id', r.id, 'framework', r.framework, 'code', r.code, 'statement', r.statement, 'subject', r.subject, 'grade', r.grade) order by r.framework, r.code), '[]')
       from (select * from elv_standard_refs where active and ((select s from q) is null or code ilike (select s from q) || '%' or statement ilike '%' || (select s from q) || '%') order by framework, code limit 50) r),
    'materials', (select coalesce(jsonb_agg(jsonb_build_object('id', m.id, 'title', m.title, 'kind', m.kind, 'subject', m.subject, 'grade_levels', m.grade_levels, 'sboe_approved', m.sboe_approved) order by m.title), '[]')
       from (select * from elv_material_refs where adopted and ((select s from q) is null or title ilike '%' || (select s from q) || '%' or coalesce(subject, '') ilike '%' || (select s from q) || '%') order by title limit 50) m))
   where current_person_id() is not null
$$;

-- Each resource, plan line and suggestion carries the standards and materials it names.
create or replace function _elv_curriculum_of(p_resource uuid) returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object(
    'standards', (select coalesce(jsonb_agg(jsonb_build_object('id', s.id, 'code', s.code, 'framework', s.framework, 'statement', s.statement, 'active', s.active) order by s.code), '[]')
                    from elv_resource_standards rs join elv_standard_refs s on s.id = rs.standard where rs.resource = p_resource),
    'materials', (select coalesce(jsonb_agg(jsonb_build_object('id', m.id, 'title', m.title, 'adopted', m.adopted) order by m.title), '[]')
                    from elv_resource_materials rm join elv_material_refs m on m.id = rm.material where rm.resource = p_resource))
$$;
revoke all on function _elv_curriculum_of(uuid) from public, anon, authenticated;

create or replace function pg_temp._elv_patch(p_fn regprocedure, p_from text, p_to text) returns void language plpgsql as $$
declare d text := pg_get_functiondef(p_fn);
begin
  if position(p_from in d) = 0 then raise exception 'The text to change was not found in %', p_fn; end if;
  execute replace(d, p_from, p_to);
end $$;

-- the library: each resource lists its standards and materials, and can be found by a standard's code
select pg_temp._elv_patch('elevate_resources(text, text)'::regprocedure,
  $x$'in_plans', (select count(*) from elv_plan_items i where i.resource = r.id)) order by$x$,
  $x$'in_plans', (select count(*) from elv_plan_items i where i.resource = r.id)) || _elv_curriculum_of(r.id) order by$x$);
select pg_temp._elv_patch('elevate_resources(text, text)'::regprocedure,
  $x$or r.source ilike '%' || trim(p_search) || '%')$x$,
  $x$or r.source ilike '%' || trim(p_search) || '%'
              or exists (select 1 from elv_resource_standards rs join elv_standard_refs s on s.id = rs.standard where rs.resource = r.id and s.code ilike trim(p_search) || '%')
              or exists (select 1 from elv_resource_materials rm join elv_material_refs m on m.id = rm.material where rm.resource = r.id and m.title ilike '%' || trim(p_search) || '%'))$x$);

-- a plan line may name a standard or an adopted material; resources linked to it are suggested beside it
select pg_temp._elv_patch('elevate_plan_item_save(uuid, jsonb)'::regprocedure,
  $x$    insert into elv_plan_items (plan, need, came_from, observation, goal, framework, code, action, resource, due_on, added_by, updated_by)$x$,
  $x$    if nullif(f ->> 'standard', '') is not null and not exists (select 1 from elv_standard_refs where id = (f ->> 'standard')::uuid and active) then return refuse(act, 'No such standard. Standards come from Teaching and Learning.'); end if;
    if nullif(f ->> 'material', '') is not null and not exists (select 1 from elv_material_refs where id = (f ->> 'material')::uuid and adopted) then return refuse(act, 'No such adopted material.'); end if;
    insert into elv_plan_items (plan, need, came_from, observation, goal, framework, code, action, resource, due_on, added_by, updated_by)$x$);
select pg_temp._elv_patch('elevate_plan_item_save(uuid, jsonb)'::regprocedure,
  $x$      returning id into iid;$x$,
  $x$      returning id into iid;
    update elv_plan_items set standard = nullif(f ->> 'standard', '')::uuid, material = nullif(f ->> 'material', '')::uuid where id = iid;$x$);
select pg_temp._elv_patch('elevate_plan_item_save(uuid, jsonb)'::regprocedure,
  $x$      code = coalesce(nullif(f ->> 'code', ''), code), updated_by = me, updated_at = now() where id = p_id;$x$,
  $x$      code = coalesce(nullif(f ->> 'code', ''), code), updated_by = me, updated_at = now() where id = p_id;
  if f ? 'standard' then
    if nullif(f ->> 'standard', '') is not null and not exists (select 1 from elv_standard_refs where id = (f ->> 'standard')::uuid and active) then return refuse(act, 'No such standard.'); end if;
    update elv_plan_items set standard = nullif(f ->> 'standard', '')::uuid where id = p_id;
  end if;
  if f ? 'material' then
    if nullif(f ->> 'material', '') is not null and not exists (select 1 from elv_material_refs where id = (f ->> 'material')::uuid and adopted) then return refuse(act, 'No such adopted material.'); end if;
    update elv_plan_items set material = nullif(f ->> 'material', '')::uuid where id = p_id;
  end if;$x$);
select pg_temp._elv_patch('elevate_plan(uuid)'::regprocedure,
  $x$'suggested', _elv_suggest(i.framework, i.code),$x$,
  $x$'suggested', _elv_suggest(i.framework, i.code) || coalesce((select jsonb_agg(jsonb_build_object('id', r.id, 'title', r.title, 'kind', r.kind, 'source', r.source, 'url', r.url,
            'why', case when exists (select 1 from elv_resource_standards rs where rs.resource = r.id and rs.standard = i.standard) then 'Names standard ' || (select s.code from elv_standard_refs s where s.id = i.standard)
                        else 'Names ' || (select m.title from elv_material_refs m where m.id = i.material) end) order by r.title)
          from elv_resources r where r.status = 'Active' and not exists (select 1 from elv_resource_links l join elv_frameworks f on f.short = l.framework_short where l.resource = r.id and f.id = i.framework and l.code = i.code)
            and (exists (select 1 from elv_resource_standards rs where rs.resource = r.id and rs.standard = i.standard) or exists (select 1 from elv_resource_materials rm where rm.resource = r.id and rm.material = i.material))), '[]'),
          'standard', (select jsonb_build_object('id', s.id, 'code', s.code, 'framework', s.framework, 'statement', s.statement) from elv_standard_refs s where s.id = i.standard),
          'material', (select jsonb_build_object('id', m.id, 'title', m.title, 'adopted', m.adopted) from elv_material_refs m where m.id = i.material),$x$);

grant execute on function elevate_resource_curriculum(uuid, text, uuid, boolean), elevate_curriculum(text) to authenticated;
select _hand_functions_to_app();
