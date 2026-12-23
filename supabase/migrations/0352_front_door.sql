-- 0352: The public front door (docs/work-orders/2026-12-22-front-door.md).
--
-- 0330 let a visitor find a district again: the job board, the portals, the Board page, the spending page, family,
-- student and trustee sign-in, and the signature check all start with that lookup. core/tests/front_door.test.sql now
-- walks each of them in a real district, as a visitor who belongs to none, because the older tests set the district
-- first and so never saw the door was shut.
--
-- What was still wrong:
--   - a district's bond page showed the demo district's numbers. The page never said which district it was for, and the
--     function answers with the demo when nobody says;
--   - a district could not publish its bond page at all. Its setting (public_bond_dashboard) was one switch, and a
--     second one on the organization, which no screen turns on, was the one the page looked at;
--   - every public page first made an anonymous sign-in. A campus shares one internet address, and the sign-in service
--     limits those by address, so a busy school could find the district's own page "not found".
--   - a district that signs up starts with a copy of the demo district's settings, and with them the demo's answers: its
--     Board page and bond page on, a made-up address allowed to send its alerts, and the demo's choices on Social
--     Security, state broadcasting and more. A district now starts with those unanswered, as a district's own server does.

-- The district's setting is the switch, read behind that district's own wall (_public_bond_dashboard, 0011). Named: that
-- district or nothing. Not named: the visitor's own district if they have one, and the demo only if they have none.
create or replace function public_bond_dashboard(p_org text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare o uuid; mine uuid := current_org(); slug_ text := lower(nullif(trim(coalesce(p_org, '')), ''));
begin
  if slug_ is null then
    select id into o from organizations where id = mine and status = 'Active';
    if o is null then   -- a server with one district is that district's; the shared one shows the demo
      select id into o from organizations where status = 'Active' and kind in ('demo', 'district')
        and (kind = 'demo' or (select count(*) from organizations where status = 'Active' and kind in ('demo', 'district')) = 1) order by created_at limit 1;
    end if;
  elsif slug_ = 'demo' then     -- a visitor's own copy of the demo, when they have opened one
    select id into o from organizations where status = 'Active' and (id = mine and kind = 'sandbox' or kind = 'demo') order by (kind = 'sandbox') desc, created_at limit 1;
  else
    select id into o from organizations where status = 'Active' and kind <> 'sandbox' and slug = slug_;
  end if;
  if o is null then return jsonb_build_object('enabled', false); end if;
  perform set_config('k12.org', o::text, true);
  return _public_bond_dashboard();
end $$;
comment on column organizations.public_slug_dashboard is 'Not read since 0352: the district''s own setting public_bond_dashboard is the switch.';

do $$ declare def text := replace(pg_get_functiondef('_district_portals()'::regprocedure), E'\r', ''); begin
  if position($x$'name', 'Bond dashboard', 'open', o.public_slug_dashboard,$x$ in def) = 0 then raise exception 'front door: _district_portals changed; update this migration'; end if;
  execute replace(def, $x$'open', o.public_slug_dashboard,$x$, $x$'open',
        coalesce((select (value #>> '{}')::boolean from settings where key = 'public_bond_dashboard'), false),$x$);
end $$;

-- The same directory as district_portals, for a visitor with no sign-in at all. It says what the district's web page
-- would: its name and colors and which doors are open. One district, found by its web name, read behind its own wall.
create function public_portals(p_district text) returns jsonb
language plpgsql stable security definer set search_path = public as $$
begin
  return district_portals(p_district);
end $$;
revoke all on function public_portals(text) from public;
grant execute on function public_portals(text) to anon, authenticated;

-- ------------------------------------------------------------------ a new district starts with its own answers
-- What the demo's seed files answer for the demo. Each goes back to the value its migration gave it.
create function _settings_start_unanswered() returns void language sql security definer set search_path = public as $$
  update settings s set value = v.value::jsonb from (values
    ('public_bond_dashboard', 'false'), ('public_finance_page', 'false'), ('public_register_vendor_names', 'false'),
    ('governance_public_mode', '"unconfirmed"'), ('governance_public_url', '""'), ('governance_broadcast_applies', '"unconfirmed"'),
    ('comm_alert_senders', '[]'), ('elevate_tia_participates', '"no"'), ('payroll_social_security', '"unknown"'),
    ('rental_revenue_account', 'null'), ('sis_attendance_excused_code', '""'), ('sis_attendance_official_period', '""'),
    ('transportation_driver_credentials', '[]'), ('transportation_measuring_standard', '""'), ('vendor_compliance_required', '[]')) v(key, value)
   where s.key = v.key and s.org_id = current_org() and s.value is distinct from v.value::jsonb
$$;
do $$ declare def text := replace(pg_get_functiondef('create_organization(text,text[],boolean)'::regprocedure), E'\r', ''); a text := $x$  update settings set value = 'false' where key = 'demo_mode';$x$; begin
  if position(a in def) = 0 then raise exception 'front door: create_organization changed; update this migration'; end if;
  def := replace(def, a, a || E'\n  perform _settings_start_unanswered();');
  -- Its three answers went to every district in the database: the function's owner is past the district wall, and the
  -- lines named no district. A sign-up renamed them all and turned the demo off.
  foreach a in array array['district_name', 'district_short', 'demo_mode'] loop
    if position('where key = ''' || a || ''';' in def) = 0 then raise exception 'front door: create_organization changed; update this migration'; end if;
    def := replace(def, 'where key = ''' || a || ''';', 'where org_id = o and key = ''' || a || ''';');
  end loop;
  execute def;
end $$;

-- Districts that signed up before this file. Their bond page was closed whatever the setting said, so it stays closed
-- until they choose. An alert sender with a made-up demo address was never theirs.
update settings s set value = 'false' from organizations o
 where o.id = s.org_id and o.kind = 'district' and not o.public_slug_dashboard and s.key = 'public_bond_dashboard' and s.value = 'true';
update settings s set value = '[]' from organizations o
 where o.id = s.org_id and o.kind = 'district' and s.key = 'comm_alert_senders' and s.value::text like '%@demo.example%';

select _hand_functions_to_app();
