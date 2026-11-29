-- Applied to the dev project on 2026-11-29 as migration 20261129003758_email_strip_demo_tags.

do $do$
declare src text;
begin
  select pg_get_functiondef('public._email_on_event()'::regprocedure) into src;
  src := replace(src, 'who := ap.snapshot->>''full_name'';', 'who := regexp_replace(ap.snapshot->>''full_name'', ''\s*\((synthetic|demo)\)'', '''', ''g'');');
  execute src;
  select pg_get_functiondef('public._email_on_reference()'::regprocedure) into src;
  src := replace(src, 'who := coalesce(ap.snapshot->>''full_name'', ''A candidate'');', 'who := coalesce(regexp_replace(ap.snapshot->>''full_name'', ''\s*\((synthetic|demo)\)'', '''', ''g''), ''A candidate'');');
  execute src;
end $do$;
select proname, prosrc like '%synthetic|demo%' ok, pg_get_userbyid(proowner) from pg_proc where proname in ('_email_on_event','_email_on_reference');
