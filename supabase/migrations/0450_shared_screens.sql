-- 0450: One description of a screen for the website and the phone (the gap plan of 2026-12-22, merges 2 to 4).
--
-- Thomas, 2026-12-19: "I never want anything to be available on the web and not the app. I need them both to be in sync
-- always." The screens of the last three merges are described once, by a server function, and drawn from that by the
-- website (app/shared-screen.js) and by the phone (GovernanceScreenView, which already draws this shape since 0301). A
-- tile, a record or a step added to a screen's function shows in both places the same day.
--
--   shared_screen(stack, screen, ref, q, web)   what a screen says and which steps the signed-in person may take
--   A provider of kind 'screen' answers for one screen: f(p_args jsonb) returns jsonb, with label 'stack/Screen'. The
--   menu rule (app_menu_screens) is applied here, once; the function reads only what its own part of K12 Stack holds.
--   Business and Finance is view only on the phone (Thomas, 2026-12-21, "View only on phone"): asked without p_web, its
--   screens come back without their steps, and say the work is done on the website.
--
--   A provider of kind 'import_row' loads one row of one bulk-import file, with label = the import kind. _import_row asks
--   for one before its own list, so a new import no longer rewrites that function.

alter table core_providers drop constraint core_providers_kind_check;
alter table core_providers add constraint core_providers_kind_check
  check (kind in ('report_feed', 'audience', 'sync_import', 'records_search', 'todo', 'measure', 'review', 'process', 'answer', 'screen', 'import_row'));

do $do$
declare def text := pg_get_functiondef('_provider_shape(text)'::regprocedure); was text := $s$    when 'answer'      then 'jsonb' end$s$;
begin
  if position(was in def) = 0 then raise exception '0450: _provider_shape is not the function this migration expects'; end if;
  execute replace(def, was, $s$    when 'answer'      then 'jsonb'
    when 'screen'      then 'jsonb'
    when 'import_row'  then 'jsonb' end$s$);
  def := pg_get_functiondef('_import_row(text,jsonb)'::regprocedure); was := $s$begin
  case p_kind
$s$;
  if position(was in def) = 0 then raise exception '0450: _import_row is not the function this migration expects'; end if;
  execute replace(def, was, $s$begin
  if exists (select 1 from core_providers where kind = 'import_row' and label = p_kind) then
    return _ok(call_provider('import_row', (select key from core_providers where kind = 'import_row' and label = p_kind), r)) ->> 'said';
  end if;
  case p_kind
$s$);
  -- A screen and a row loader are called by K12 Stack, never by a browser
  def := pg_get_functiondef('_internal_function(oid)'::regprocedure); was := $s$      or p.proname ~ '_on_' or p.proname ~ 'sweep'$s$;
  if position(was in def) = 0 then raise exception '0450: _internal_function is not the function this migration expects'; end if;
  execute replace(def, was, was || $s$
      or exists (select 1 from core_providers c where c.fn = p.oid and c.kind in ('screen', 'import_row'))$s$);
end $do$;

-- The same screen with nothing to press, for a stack whose work stays on the website
create or replace function _shared_view_only(p jsonb) returns jsonb language sql immutable set search_path = public as $$
  select (p - 'actions') || case when jsonb_typeof(p -> 'sections') = 'array' then jsonb_build_object('sections',
    (select coalesce(jsonb_agg((s - 'actions') || case when jsonb_typeof(s -> 'rows') = 'array' then jsonb_build_object('rows',
         (select coalesce(jsonb_agg(r - 'actions' order by n), '[]') from jsonb_array_elements(s -> 'rows') with ordinality y(r, n))) else '{}' end order by o), '[]')
       from jsonb_array_elements(p -> 'sections') with ordinality x(s, o))) else '{}' end
$$;

create or replace function shared_screen(p_stack text, p_screen text, p_ref text default null, p_q text default null, p_web boolean default false) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); k text; out jsonb; ref text := nullif(trim(coalesce(p_ref, '')), ''); changes boolean; gone boolean := false;
begin
  if me is null then return jsonb_build_object('allowed', false, 'reason', 'Sign in to see this screen.'); end if;
  select key into k from core_providers where kind = 'screen' and label = p_stack || '/' || p_screen;
  if k is null then return jsonb_build_object('allowed', false, 'reason', 'There is no screen by that name.'); end if;
  if not coalesce(_app_menu_may(p_stack, p_screen), false) then
    return refuse('core.screen.view', 'This screen is for the office that does this work. Ask your supervisor if your work needs it.', p_stack || '/' || p_screen);
  end if;
  out := call_provider('screen', k, jsonb_build_object('ref', ref, 'q', nullif(trim(coalesce(p_q, '')), ''), 'web', coalesce(p_web, false)));
  -- A record that was put away, or that this person may not see: the screen opens on its first one and says so
  if out is null and ref is not null then
    out := call_provider('screen', k, jsonb_build_object('ref', null, 'q', nullif(trim(coalesce(p_q, '')), ''), 'web', coalesce(p_web, false)));
    if out is not null then ref := null; gone := true; end if;
  end if;
  if out is null then
    return jsonb_build_object('allowed', false, 'reason', case when ref is not null then 'That record is not available to you, or it is no longer there.' else 'Your role does not include this screen.' end);
  end if;
  if p_stack = 'business_office' and not coalesce(p_web, false) then
    changes := jsonb_path_exists(out, '$.**.actions[*]');
    out := _shared_view_only(out);
    if changes then out := out || jsonb_build_object('note', concat_ws(' ', out ->> 'note', 'Changes are made on the K12 Stack website.')); end if;
  end if;
  if gone and out ->> 'pick' is not null then out := out || jsonb_build_object('note', concat_ws(' ', 'The one you opened is no longer here, or it is not yours to see. This is the first on the list.', out ->> 'note')); end if;
  return jsonb_build_object('allowed', true, 'stack', p_stack, 'screen', p_screen) || out || jsonb_build_object('ref', coalesce(ref, out -> 'pick' ->> 'ref'));
end $$;
revoke all on function _shared_view_only(jsonb) from public, anon, authenticated;
revoke execute on function shared_screen(text, text, text, text, boolean) from public, anon;
grant execute on function shared_screen(text, text, text, text, boolean) to authenticated;

-- ---------------------------------------------------------------- small pieces the screens share
-- $1,234,567 as $1.2 million, for a tile; -$40,000 keeps its sign
create or replace function _sc_money(n numeric) returns text language sql immutable set search_path = public as $$
  select case when n is null then null when abs(n) >= 999995000 then case when n < 0 then '-' else '' end || '$' || trim_scale(round(abs(n) / 1000000000, 2))::text || ' billion'
              when abs(n) >= 1000000 then case when n < 0 then '-' else '' end || '$' || trim_scale(round(abs(n) / 1000000, 2))::text || ' million'
              else case when n < 0 then '-' else '' end || to_char(abs(round(n)), 'FM$999,999,999,990') end
$$;
create or replace function _sc_int(n numeric) returns text language sql immutable set search_path = public as $$ select to_char(round(n), 'FM999,999,999,990') $$;
create or replace function _sc_pct(n numeric, d int default 1) returns text language sql immutable set search_path = public as $$ select trim_scale(round(n, d))::text || '%' $$;
-- A table: columns [{"h","num"}] and rows of words. The website draws it; the phone draws the section's rows.
create or replace function _sc_table(p_cols text[], p_rows jsonb) returns jsonb language sql immutable set search_path = public as $$
  select jsonb_build_object('cols', to_jsonb(p_cols), 'rows', coalesce(p_rows, '[]'))
$$;
do $$ declare f text; begin
  foreach f in array array['_sc_money(numeric)', '_sc_int(numeric)', '_sc_pct(numeric,int)', '_sc_table(text[],jsonb)'] loop
    execute format('revoke all on function %s from public, anon, authenticated', f);
  end loop;
end $$;

select _hand_functions_to_app();
