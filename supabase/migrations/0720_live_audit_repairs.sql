-- 0720: what the live audit of Dec 24 found on the server side (docs/work-orders/2026-12-24-live-audit-repairs.md).
-- Each part has a check in core/tests/live_audit.test.sql or core/tests/live_audit_demo.test.sql.
create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text, p_times int default 1) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n = 0 or (p_times > 0 and n <> p_times) then raise exception '0720: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;

-- ------------------------------------------------------------------ the whole server going quiet during a release
-- After every migration the server rereads its catalog (nearly 1,000 tables and 4,400 functions). On Dec 24 that took 24
-- seconds while the release was running, past the 8 second limit on the role that reads it, and every request was refused
-- (503) for 75 seconds until a try got through. Only that role's own reading gets longer: a person's request keeps the
-- limits on anon and authenticated.
do $$ begin
  if exists (select 1 from pg_roles where rolname = 'authenticator') then
    execute 'alter role authenticator set statement_timeout = ''60s''';
  end if;
exception when insufficient_privilege then raise notice 'The authenticator role keeps its own time limit here.'; end $$;
notify pgrst, 'reload config';

-- ------------------------------------------------------------------ the district's clock, for every screen
do $do$ begin
  perform pg_temp.swap('whoami()', $x$'demo_mode', demo_mode(),$x$, $x$'demo_mode', demo_mode(), 'time_zone', _tz(),$x$);

-- ------------------------------------------------------------------ "demo" is the demo, not a practice district
-- A visitor who had started a practice district and then came back to the demo was shown the practice district's pages at
-- #/d/demo/student and #/d/demo/family, which has none ("This portal isn't open"): the newest private copy won, whichever it was.
  perform pg_temp.swap('_hire_orgs(text)', $x$o.kind = 'sandbox' and o.status = 'Active'$x$, $x$o.kind = 'sandbox' and not coalesce(o.practice, false) and o.status = 'Active'$x$);

-- ------------------------------------------------------------------ a parent's first page
-- It said "Missing work 2" and, under it, "Nothing needs you right now."
  perform pg_temp.swap('_fs_home(uuid,uuid)', $x$case when m > 0 then 'bad' else 'ok' end, null, '{"screen":"Grades"}'); end if;$x$,
    $x$case when m > 0 then 'bad' else 'ok' end, null, '{"screen":"Grades"}');
    if m > 0 then need := need || _gc_row(jsonb_build_object('id', 'missing', 'title', case when m = 1 then 'One assignment is missing' else m || ' assignments are missing' end, 'detail', 'See which under Grades', 'status', 'Needs you', 'tone', 'warn', 'open', '{"screen":"Grades"}'::jsonb)); end if; end if;$x$);
end $do$;

-- ------------------------------------------------------------------ a notification starts with a capital
-- "a deposit back for RES-5017 is waiting": a title that begins with a word from the event kept that word's small letter.
do $do$ begin
  perform pg_temp.swap('notify(uuid,text,jsonb,bigint)', $x$  body := _mask_numbers($x$, $x$  title := upper(left(title, 1)) || substr(title, 2);
  body := _mask_numbers($x$);
end $do$;
update notifications set title = upper(left(title, 1)) || substr(title, 2) where title ~ '^[a-z]';

-- ------------------------------------------------------------------ the audit log, newest first
-- Core's Overview and Audit read the newest lines of one district. The old index found every line the district ever wrote,
-- to sort them; this one starts at the newest. It covers what the old one did.
create index if not exists audit_log_newest on audit_log (org_id, id desc);
drop index if exists audit_log_org_id_idx;

-- ------------------------------------------------------------------ dates in a visitor's copy of the demo
-- A copy moves the demo's dates forward by the whole weeks since it was first loaded (0181). Rows added by a later load are
-- already dated by that day, so moving them too put things that had happened into January: 392 of the 791 lines in the audit
-- log, a purchase order "released Jan 5, 2027". Now what is over in the demo is over in the copy: a time that would land past
-- now falls within the last hour instead, in the same order, and a day falls on today. Days still to come (due, ends,
-- scheduled) move as before. A day's roll or a meter reading, one to a day or an hour, is left out when it would be tomorrow's.
create or replace function _clone_over(p_tbl regclass, p_col text) returns boolean language sql stable set search_path = public as $$
  select (p_tbl::text || '.' || p_col = any ('{attendance_changes.day,absence_notes.day_from,absence_notes.day_to,cleanliness_inspections.day,ss_inspections.day,tr_drills.day,tr_inspections.day,tr_vehicle_readings.day}')
          or p_col ~ '^(at|dated|since|issued|received|verified|checked|purchased|invoice_date|statement_date|deposit_date|posted_date|run_date|sale_date|notice_date|date_initiated|status_since|opened_on|last_[a-z_]+|first_seen|late_at|left_on)$|(ed|en|ld|nt|id|de|ne|ade|eard|ead|ought|uck|awn|new|set|built|found|health|aware|kept|ok|notice)_(at|on)$')
     and p_col !~ '^(event_on|planned|scheduled|needed|expected|in_effect|paused|last_day|last_pm)'
     and not exists (select 1 from pg_index i join pg_attribute a on a.attrelid = i.indrelid and a.attnum = any (i.indkey::int2[])
                      where i.indrelid = p_tbl and (i.indisunique or i.indisexclusion) and a.attname = p_col) $$;
comment on function _clone_over(regclass, text) is 'Whether a date column says when something happened, so a demo copy keeps it out of the future';
create or replace function _clone_time(p_at timestamptz, p_shift interval) returns timestamptz language sql stable set search_path = public as $$
  select case when p_at > now() or p_at + p_shift <= now() - interval '1 hour' then p_at + p_shift
              else now() - interval '1 hour' * (extract(epoch from now() - p_at) / extract(epoch from p_shift + interval '1 hour'))::float8 end $$;
create or replace function _clone_day(p_day date, p_shift interval) returns date language sql stable set search_path = public as $$
  select case when p_day <= _access_today() then least((p_day + p_shift)::date, _access_today()) else (p_day + p_shift)::date end $$;
comment on function _clone_time(timestamptz, interval) is 'A time in a demo copy: moved forward, and never past now when it is past in the demo';
comment on function _clone_day(date, interval) is 'A day in a demo copy: moved forward, and never past today when it is past in the demo';
revoke all on function _clone_over(regclass, text), _clone_time(timestamptz, interval), _clone_day(date, interval) from public, anon, authenticated;
do $do$ begin
  perform pg_temp.swap('_clone_org(uuid,uuid,interval)', $x$          expr := format('t.%I + %L::interval', a.attname, p_shift);$x$,
$x$          expr := format('t.%I + %L::interval', a.attname, p_shift);
          if p_shift > interval '0' and _clone_over(t.tbl, a.attname) then expr := format('_clone_time(t.%I, %L::interval)', a.attname, p_shift); end if;$x$);
  perform pg_temp.swap('_clone_org(uuid,uuid,interval)', $x$          expr := format('(t.%I + %L::interval)::date', a.attname, p_shift);
        elsif$x$,
$x$          expr := format('(t.%I + %L::interval)::date', a.attname, p_shift);
          if p_shift > interval '0' and _clone_over(t.tbl, a.attname) then expr := format('_clone_day(t.%I, %L::interval)', a.attname, p_shift); end if;
        elsif$x$);
  perform pg_temp.swap('_clone_org(uuid,uuid,interval)', $x$from %s t where t.org_id = $1 order by 1', t.tbl, cols, sel, t.tbl) using p_from;$x$,
$x$from %s t where t.org_id = $1%s order by 1', t.tbl, cols, sel, t.tbl,
      case when t.relname in ('attendance', 'attendance_rolls', 'tr_late_runs', 'tr_stop_visits', 'work_order_arrivals', 'weather_days')
             then format(' and (t.day + %L::interval)::date <= greatest(t.day, _access_today())', p_shift)
           when t.relname in ('meter_readings', 'point_readings') then format(' and t.at + %L::interval <= greatest(t.at, now())', p_shift) else '' end) using p_from;$x$);
  -- The title of a rental's setup work names its day and hour, which move with the booking; and it is tied to the booking's
  -- number, which is new in the copy
  perform pg_temp.swap('_clone_org(uuid,uuid,interval)', $x$      if t.relname = 'people' and a.attname = 'auth_user_id' then$x$,
$x$      if t.relname = 'work_orders' and a.attname = 'title' then
        expr := format('coalesce((select format(''Event setup: %%s, %%s'', v.name, to_char((lower(r.during) + %L::interval) at time zone _tz(), ''Mon DD HH12:MI AM'')) from reservations r join venues v on v.id = r.venue
                          where t.kind = ''Event setup'' and t.client_ref = ''res:'' || r.id and r.org_id = t.org_id), t.title)', p_shift);
      end if;
      if t.relname = 'work_orders' and a.attname = 'client_ref' then
        expr := 'coalesce((select ''res:'' || m.new from _clone_map m where m.tbl = ''reservations''::regclass and t.client_ref like ''res:%'' and m.old = substr(t.client_ref, 5)), t.client_ref)';
      end if;
      if t.relname = 'people' and a.attname = 'auth_user_id' then$x$);
end $do$;

-- Copies made ahead of time still have the old dates: they are thrown away and made again (ops.keep_demo_ready)
update organizations set expires_at = now() where spare and expires_at > now();

select _hand_functions_to_app();
