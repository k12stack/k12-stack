-- 0144 Wave 1, SR-01: the Core provider registry (decision 0003, G3).
--
-- Core sometimes needs rows a stack owns: a state report's staff records, the guardians of a campus for a message, a
-- synced batch handed to the stack that keeps it. Stacks still never call each other. The registry is the one narrow
-- path the owner approved: **Core** calls a function a stack registered here by migration, of a known kind and return
-- shape, and nothing else. The function belongs to the stack, is SECURITY DEFINER, applies the organization wall and
-- the stack's own rules itself, and takes one jsonb argument.
--
--   report_feed  f(p_args jsonb) returns table (record_type text, record_key text, source_ref text, data jsonb)
--   audience     f(p_args jsonb) returns table (person uuid, channel_hints jsonb)
--   sync_import  f(p_args jsonb) returns jsonb         -- p_args: {rows, apply}; answers {allowed, results}
--
-- Global (CLAUDE.md, global or per-district): the list of functions is code, the same for every district, written only
-- by migrations through _register_provider, which refuses a function of the wrong shape.

create table core_providers (
  kind     text not null check (kind in ('report_feed', 'audience', 'sync_import')),
  key      text not null check (key ~ '^[a-z][a-z0-9_]*\.[a-z0-9_.]+$'),   -- module.thing, e.g. people.staff
  module   text not null,                                              -- 'core' or a stacks.id
  fn       regprocedure not null,
  label    text not null,
  contract int not null default 1,
  primary key (kind, key)
);
alter table core_providers enable row level security;
create policy core_providers_read on core_providers for select to authenticated using (true);
grant select on core_providers to authenticated, k12_app;

create or replace function _provider_shape(p_kind text) returns text language sql immutable set search_path = public as $$
  select case p_kind
    when 'report_feed' then 'TABLE(record_type text, record_key text, source_ref text, data jsonb)'
    when 'audience'    then 'TABLE(person uuid, channel_hints jsonb)'
    when 'sync_import' then 'jsonb' end
$$;

-- Migrations only (no grant): register or re-register a provider, refusing the wrong shape.
create or replace function _register_provider(p_kind text, p_key text, p_module text, p_fn regprocedure, p_label text)
returns void language plpgsql set search_path = public as $$
declare got text; args text;
begin
  select pg_get_function_result(p_fn), pg_get_function_identity_arguments(p_fn) into got, args;
  if got is distinct from _provider_shape(p_kind) or args <> 'p_args jsonb' then
    raise exception 'Provider % (%) must be f(p_args jsonb) returning %; it is f(%) returning %',
      p_key, p_fn, _provider_shape(p_kind), args, got;
  end if;
  if not (select prosecdef from pg_proc where oid = p_fn) then
    raise exception 'Provider % must be SECURITY DEFINER and apply the organization wall itself', p_key;
  end if;
  if p_module <> 'core' and not exists (select 1 from stacks where id = p_module) then
    raise exception 'Unknown module % for provider %', p_module, p_key;
  end if;
  if split_part(p_key, '.', 1) <> p_module then
    raise exception 'Provider key % must start with its module %', p_key, p_module;
  end if;
  insert into core_providers (kind, key, module, fn, label) values (p_kind, p_key, p_module, p_fn, p_label)
    on conflict (kind, key) do update set module = excluded.module, fn = excluded.fn, label = excluded.label;
end $$;
revoke all on function _register_provider(text, text, text, regprocedure, text) from public;

-- Core's only way to run one. Rows come back as a jsonb array (or the sync answer as is). Server-side only: no grant
-- to the browser; Core's own functions call it and do their own authorize() first.
create or replace function call_provider(p_kind text, p_key text, p_args jsonb default '{}') returns jsonb
language plpgsql security definer set search_path = public as $$
declare f regprocedure; out jsonb;
begin
  select fn into f from core_providers where kind = p_kind and key = p_key;
  if f is null then
    raise exception 'No % provider is registered as %', replace(p_kind, '_', ' '), p_key using errcode = 'P0002';
  end if;
  if p_kind = 'sync_import' then
    execute format('select %s($1)', f::regproc) into out using coalesce(p_args, '{}');
  else
    execute format('select coalesce(jsonb_agg(to_jsonb(x)), ''[]'') from %s($1) x', f::regproc) into out using coalesce(p_args, '{}');
  end if;
  return out;
end $$;
revoke all on function call_provider(text, text, jsonb) from public, anon, authenticated;

-- Core's own audience provider: staff. {"scope":"all"} | {"scope":"department","id":...} | {"scope":"campus","id":...}
-- A campus's staff are those with a role at that campus org unit. Only active people; the wall applies.
create or replace function core_staff_audience(p_args jsonb) returns table (person uuid, channel_hints jsonb)
language sql stable security definer set search_path = public as $$
  select p.id, jsonb_strip_nulls(jsonb_build_object('email', p.email))
    from people p
   where p.active and p.level between 1 and 5
     and case coalesce(p_args ->> 'scope', 'all')
           when 'all' then true
           when 'department' then exists (select 1 from role_assignments a where a.person_id = p.id and a.department_id = p_args ->> 'id' and assignment_active(a))
           when 'campus' then exists (select 1 from role_assignments a join org_units u on u.id = a.department_id
                                       where a.person_id = p.id and u.kind = 'campus' and u.id = p_args ->> 'id' and assignment_active(a))
           else false end
$$;
revoke all on function core_staff_audience(jsonb) from public, anon, authenticated;
select _register_provider('audience', 'core.staff', 'core', 'core_staff_audience(jsonb)', 'Staff: everyone, a department, or a campus');

select _hand_functions_to_app();
