-- 0548: the demo and practice districts take our made-up files only (docs/design/start-your-district.md, "A visitor's own file").
--
-- A visitor to the demo could load a real export into their private copy, or store a real document there. Now nothing of
-- theirs is kept, whatever the website or the phone sends:
--   1. no file is stored for a visitor, in any bucket;
--   2. a sheet loads only when every row is one of our made-up rows, or the template's own example;
--   3. the screens that read a whole file (a schedule, attendance areas, captions, a course, a bank or card statement,
--      a roster, a list to compare) refuse one there.
-- Our own sample papers still work everywhere: they are served with the website, known by their fingerprint, and never stored.
-- A district that signed up is not touched by any of this.

create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text, p_times int default 1) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> p_times then raise exception 'demo files: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;
-- The same line first in a function
create or replace function pg_temp.first_line(p_fn regprocedure, p_line text) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); at int := position(E'\nbegin\n' in def);
begin
  if at = 0 then raise exception 'demo files: % has no body to guard; update this migration', p_fn; end if;
  execute overlay(def placing E'\nbegin\n' || p_line || E'\n' from at for 7);
end $$;

-- True for every visitor: a temporary demo sign-in, and anyone inside the demo, a private copy of it or a practice district.
-- load_sample turns it off for our own rows, inside its one call.
create function demo_files_closed() returns boolean language sql stable security definer set search_path = public as $$
  select coalesce(current_setting('k12.sample', true), '') <> 'on'
     and (coalesce((auth.jwt() ->> 'is_anonymous')::boolean, false) or exists (select 1 from organizations where id = current_org() and kind <> 'district'))
$$;
create function _demo_files_say() returns jsonb language sql immutable set search_path = public as $$
  select jsonb_build_object('allowed', false, 'made_up_only', true,
    'reason', 'The demo takes our made-up files only, so nobody''s real records end up here. Nothing from your file was kept. In a practice district you can check your own file on your device.')
$$;

-- ---------- our own papers ----------
create table made_up_files (sha256 text primary key check (sha256 ~ '^[0-9a-f]{64}$'), file text not null unique);
alter table made_up_files enable row level security;
create policy anyone_reads on made_up_files for select to authenticated, k12_app using (true);
revoke all on made_up_files from anon, authenticated, k12_app, service_role;
grant select on made_up_files to authenticated, k12_app, service_role;
-- One line for each file in app/samples (app/tests/demo-files.test.mjs compares them)
insert into made_up_files (sha256, file) values
  ('1275d35c8956838b63f8d75f1f2531ca7fffbb4e9a34ab9a83938fb93fa2ade2', 'a-101-2.pdf'),
  ('185718cfecdaedc3007a3770a1cf4822ffa3b32e5a2f007b2e5e412f95512c56', 'a-101.pdf'),
  ('d5a8aa515369d8b8f1124b4cfedff627917d96469c137101f16b7bb63f3abbaa', 'board-boundary-study.pdf'),
  ('da4c42ed801ba0ddace123b1d6b871d19cbf286d5904a7d813c65ca17de2d6ab', 'board-closed-memo.pdf'),
  ('4545f3c80c7abdfd1e6d807c69f59b7abc19fd6c8cf493c50668bbf7291a051d', 'board-financial-report.pdf'),
  ('3f90206be21bb8dba338156750cee08b86f8e04d19e4c0df10c929f381bb93a2', 'c-100.pdf'),
  ('3297a090b53c9097dcb255f8965de3a3ca172a09ca411b618b268f160aa61e98', 'class-fractions-worksheet.pdf'),
  ('4a438f49764756019c6383fef0e6c6e92631dc4b05f74e58dacb4f44fbf50b68', 'class-work-explain.jpg'),
  ('9615c6cb5bfd65953124a5ba02fbc77103358409696c0545f5941215bc3acea4', 'class-work-mixed-up.jpg'),
  ('4fdad082f0442d3fb5e1aa2fff4b561845d0786fcb64340cddc120701b418199', 'class-work-number-lines.jpg'),
  ('b80f5a6ba58c5a6cbca298cd4337644b4909bb54594dda8d3a2c08bbacb645b6', 'e-101.pdf'),
  ('93cd3341384778ffecc47fe6532023859c0a9a3ec34e27adc3169a96d2f81877', 'permission-slip.pdf'),
  ('1ba71f1d197be94538f282bb16b7bb71a7d1fddf1a80a10f6ac5add8fc2f3f9c', 'pir-bus-stop-notes-released.pdf'),
  ('2a360c6888b355381602c38afc63b31d022fc5b731c9a73ece796c6655ec6210', 'pir-bus-stop-notes.pdf'),
  ('0520109e3a29bc7b94b03e28575ef0a9de8733244cf216f8077540f0610919de', 'pir-routing-email.pdf'),
  ('e3d5c54a00d89da47fce0a1e49042e29f1564ce24770a951a93b86f346228a9e', 'pir-salary-schedule.pdf'),
  ('dc01fbe521b4e548e6f1be8105e9820bcb58ba6538b76ddb94c89d676e69d4ae', 'sample-contract-draft.docx'),
  ('52d155f1c009832e55ea3b1636acc53589d2326822923e564bddfba8e7a8a24f', 'sample-contract.pdf'),
  ('e9aa0e1ef6b58c09c14dfd5f8ac79566d8cca67aae5244908f352e28c24d1fba', 'sample-invoice.pdf'),
  ('0d0cba3d3a2797715766893f2d4f5d041241c1256313d8db75319f6101a2fcc7', 'sample-packing-slip.xlsx'),
  ('3e599d3f8e455a445e602fbfee96294270033f744802c284318d2cfa07f3628d', 'sample-quote.pdf'),
  ('44089f573a32e766f850e0fd58eeb8edfd0f46ca2b985f055c19083fa630f12b', 'sample-receipt.png'),
  ('433ac3d8f97324d7e0a949322da752f7f6beea43367b4063ef89dda96f98d1ab', 'vendor-agreement.pdf');

-- Is a file where it should be: stored, or one of ours, which is never stored
create function _file_there(p_bucket text, p_path text) returns boolean language plpgsql stable security definer set search_path = public as $$
declare there boolean := true;
begin
  if demo_files_closed() and exists (select 1 from made_up_files where sha256 = substring(p_path from '([0-9a-f]{64})\.[a-z0-9]+$')) then return true; end if;
  if to_regclass('storage.objects') is not null then execute 'select exists (select 1 from storage.objects where bucket_id = $1 and name = $2)' into there using p_bucket, p_path; end if;
  return there;
end $$;
do $do$ declare f text; n int := 0; begin
  for f in select oid::regprocedure::text from pg_proc where pronamespace = 'public'::regnamespace and proname <> '_file_there'
             and prosrc like '%select exists (select 1 from storage.objects where bucket_id = $1 and name = $2)%' loop
    perform pg_temp.swap(f::regprocedure, 'select exists (select 1 from storage.objects where bucket_id = $1 and name = $2)', 'select public._file_there($1, $2)'); n := n + 1;
  end loop;
  -- A copy the app makes of one of our papers, with words blacked out, stays in the visitor's own browser: the record says it was made
  perform pg_temp.swap('pir_released_copy(uuid,jsonb)', 'if not _pir_stored(path) then', 'if not _pir_stored(path) and not demo_files_closed() then');
  if n < 8 then raise exception 'demo files: only % functions look for a stored file; update this migration', n; end if;
end $do$;

-- ---------- 1. nothing is stored ----------
do $do$ begin
  if to_regclass('storage.objects') is not null then
    execute 'create policy a_visitor_stores_nothing on storage.objects as restrictive for insert to authenticated with check (not (select public.demo_files_closed()))';
  end if;
end $do$;

-- ---------- 2. our rows, and no other ----------
create function _made_up_rows(p_kind text, p_rows jsonb) returns boolean language sql stable security definer set search_path = public as $$
  with cell as (select o, k, v from jsonb_array_elements(p_rows) with ordinality r(x, o) left join lateral jsonb_each_text(case when jsonb_typeof(x) = 'object' then x end) e(k, v) on trim(v) <> ''),
       said as (select o, coalesce(jsonb_object_agg(k, trim(v)) filter (where k is not null), '{}') x from cell group by o),
       ours as (select (select coalesce(jsonb_object_agg(k, trim(v)), '{}') from jsonb_each_text(s) e(k, v) where trim(v) <> '') x from setup_samples, jsonb_array_elements(rows_) s where kind = p_kind
                union all select (select coalesce(jsonb_object_agg(c ->> 'name', trim(c ->> 'example')), '{}') from jsonb_array_elements(columns) c where trim(coalesce(c ->> 'example', '')) <> '') from import_kinds where kind = p_kind)
  select coalesce(bool_and(x in (select x from ours)), false) from said
$$;
-- The made-up rows of one sheet, for the demo's Import screen. Null when there is none.
create function made_up_rows(p_kind text) returns jsonb language sql stable security definer set search_path = public as $$ select rows_ from setup_samples where kind = p_kind $$;
revoke all on function demo_files_closed(), _demo_files_say(), _file_there(text, text), _made_up_rows(text, jsonb), made_up_rows(text) from public, anon, authenticated;
grant execute on function demo_files_closed(), made_up_rows(text) to authenticated;
grant execute on function demo_files_closed(), _demo_files_say(), _file_there(text, text), _made_up_rows(text, jsonb), made_up_rows(text) to k12_app;

do $do$ begin
  perform pg_temp.swap('import_rows(text,jsonb,boolean,text)', $x$  if _practice() and coalesce(current_setting('k12.sample', true), '') <> 'on' then
    return refuse('core.import.practice', 'A practice district loads our made-up rows only. Your file was read on your device and stays there. Start your own district to load it.', p_kind); end if;
  if jsonb_typeof(p_rows) <> 'array'$x$, $x$  if demo_files_closed() and jsonb_typeof(p_rows) = 'array' and not _made_up_rows(p_kind, p_rows) then perform refuse('core.import.practice', 'A visitor''s own file', p_kind); return _demo_files_say(); end if;
  if jsonb_typeof(p_rows) <> 'array'$x$);
  perform pg_temp.swap('start_load(text,integer,text,boolean)', $x$  if _practice() then return refuse('core.import.practice', 'A practice district loads our made-up rows only. Start your own district to load your files.', p_kind); end if;$x$,
    $x$  if demo_files_closed() then perform refuse('core.import.practice', 'A visitor''s own file', p_kind); return _demo_files_say(); end if;$x$);
end $do$;

-- ---------- 3. the screens that read a whole file ----------
do $do$ declare f text; begin
  foreach f in array array['load_schedule(text,date,text,text)', 'load_attendance_areas(text,text,text,text)', 'load_transcript(uuid,jsonb,text,text,boolean)', 'start_course_import(uuid,text,text,jsonb)',
      'import_bank_statement(text,date,numeric,jsonb,numeric,text)', 'import_card_statement(text,date,jsonb)', 'preview_sync(text,jsonb,boolean)', 'compare_students(jsonb)', 'oneroster_import(jsonb,boolean)'] loop
    perform pg_temp.first_line(f::regprocedure, '  if demo_files_closed() then return _demo_files_say(); end if;');
  end loop;
end $do$;

-- Our papers as the phone asks for them (it reads no table)
create function made_up_papers() returns jsonb language sql stable security definer set search_path = public as $$ select coalesce(jsonb_agg(jsonb_build_object('sha256', sha256, 'file', file) order by file), '[]') from made_up_files $$;
revoke all on function made_up_papers() from public, anon, authenticated;
grant execute on function made_up_papers() to authenticated, k12_app;

select _hand_functions_to_app();
