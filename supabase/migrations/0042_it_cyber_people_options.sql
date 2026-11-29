-- Applied to the dev project on 2026-11-28 as migration 20261128210327_it_cyber_people_options.

create or replace function cyber_people_options() returns jsonb language plpgsql security definer set search_path to 'public' as $$
begin
  if not _cy_can_manage() then return refuse('technology.cyber.manage', 'Changing the coordinator needs "Manage cybersecurity compliance".', null); end if;
  return (select coalesce(jsonb_agg(jsonb_build_object('id', id, 'full_name', full_name) order by full_name), '[]') from people where active and level >= 3);
end $$;
select _hand_functions_to_app();
