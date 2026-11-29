-- Applied to the dev project on 2026-11-29 as migration 20261129011422_candidate_profile_credentials.

alter table public.candidates add column if not exists credentials jsonb not null default '[]'::jsonb;

alter table public.candidate_files drop constraint if exists candidate_files_kind_check;
alter table public.candidate_files add constraint candidate_files_kind_check
  check (kind = any (array['Resume', 'Letter of intent', 'Certificate', 'Transcript', 'Service record', 'Other']));

do $do$
declare src text;
begin
  select pg_get_functiondef('public.register_candidate_file(text,text,text,integer,text)'::regprocedure) into src;
  src := replace(src, 'p_kind not in (''Resume'', ''Letter of intent'', ''Certificate'', ''Transcript'', ''Other'')',
                      'p_kind not in (''Resume'', ''Letter of intent'', ''Certificate'', ''Transcript'', ''Service record'', ''Other'')');
  execute src;

  -- certifications: a structured list; the one-line summary HR already shows is built from it
  select pg_get_functiondef('public.save_candidate_profile(jsonb)'::regprocedure) into src;
  if src not like '%credentials%' then
    src := replace(src, 'certifications = nullif(trim(p->>''certifications''), ''''),',
      'certifications = case when jsonb_typeof(p->''credentials'') = ''array'' then
        nullif((select string_agg(trim(x->>''name'') || coalesce('' ('' || nullif(trim(x->>''kind''), '''') || '')'', ''''), ''; '' order by o)
                from jsonb_array_elements(p->''credentials'') with ordinality t(x, o) where coalesce(trim(x->>''name''), '''') <> ''''), '''')
        else nullif(trim(p->>''certifications''), '''') end,
      credentials = case when jsonb_typeof(p->''credentials'') = ''array''
        then (select coalesce(jsonb_agg(x order by o), ''[]'') from jsonb_array_elements(p->''credentials'') with ordinality t(x, o) where coalesce(trim(x->>''name''), '''') <> '''')
        else credentials end,');
    execute src;
  end if;
end $do$;
select pg_get_functiondef('public.save_candidate_profile(jsonb)'::regprocedure) like '%credentials =%' ok;
