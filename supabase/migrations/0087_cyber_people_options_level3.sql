-- 0087: the cybersecurity coordinator can be picked only from people at level 3 and up.
-- Owner decision, 2026-11-29 (docs/audits/2026-11-schema-drift.md, sections 3.3 and 7).
-- 0042 already says level 3, but production has a level-2 version from a production-only change, and no later
-- migration redefines the function. Restating it here makes production match when the migrations are applied.

create or replace function cyber_people_options() returns jsonb language plpgsql security definer set search_path to 'public' as $$
begin
  if not _cy_can_manage() then return refuse('technology.cyber.manage', 'Changing the coordinator needs "Manage cybersecurity compliance".', null); end if;
  return (select coalesce(jsonb_agg(jsonb_build_object('id', id, 'full_name', full_name) order by full_name), '[]') from people where active and level >= 3);
end $$;
select _hand_functions_to_app();
