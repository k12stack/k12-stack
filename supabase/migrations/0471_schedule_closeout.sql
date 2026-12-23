-- 0471: Project schedules and closeout, in Project Management (the gap plan of 2026-12-22, merge 4b).
--
-- A schedule stays in the tool the contractor builds it in. The district loads the file it is sent, from Microsoft Project
-- (XML) or Primavera P6 (XER), and K12 Stack draws it, keeps each load, and says what moved since the first one. Closeout is a
-- list of what a finished building owes the district: papers, training, warranties and the equipment itself. Equipment accepted
-- here is handed to Maintenance by an event, so Projects never writes in Maintenance's records.

create table schedule_loads (
  id uuid primary key default gen_random_uuid(), project text not null references capital_projects(id) deferrable, file_name text not null, tool text not null check (tool in ('Microsoft Project', 'Primavera P6')), as_of date not null, tasks int not null, skipped int not null default 0, current boolean not null default true, loaded_by uuid references people(id) deferrable, loaded_at timestamptz not null default now()
);
select _org_table('schedule_loads');
create index on schedule_loads (project);
create table schedule_tasks (
  id uuid primary key default gen_random_uuid(), load uuid not null references schedule_loads(id) on delete cascade, sort int not null, ref text not null, wbs text, name text not null, starts date, ends date not null, base_ends date, done_pct numeric check (done_pct between 0 and 100), milestone boolean not null default false, summary boolean not null default false, critical boolean not null default false, after text[] not null default '{}', unique (load, ref)
);
select _org_table('schedule_tasks');
create table schedule_key_dates (project text not null references capital_projects(id) deferrable, ref text not null, note text, saved_by uuid references people(id) deferrable, saved_at timestamptz not null default now());
select _org_table('schedule_key_dates');
alter table schedule_key_dates add primary key (org_id, project, ref);
create table closeout_items (
  id uuid primary key default gen_random_uuid(), project text not null references capital_projects(id) deferrable, cc text references construction_contracts(id) deferrable, kind text not null check (kind in ('Papers', 'Drawings', 'Warranty', 'Training', 'Inspection', 'Equipment', 'Payment', 'Other')), title text not null, help text, due_on date,
  status text not null default 'Waiting' check (status in ('Waiting', 'Received', 'Accepted', 'Not needed')), note text, warranty_starts date, warranty_ends date, created_by uuid references people(id) deferrable, created_at timestamptz not null default now(), received_at timestamptz, decided_by uuid references people(id) deferrable, decided_at timestamptz, check (warranty_ends is null or warranty_starts is null or warranty_ends > warranty_starts), check (status <> 'Not needed' or note is not null)
);
select _org_table('closeout_items');
create index on closeout_items (project);
create table handover_equipment (
  id uuid primary key default gen_random_uuid(), project text not null references capital_projects(id) deferrable, location uuid not null references records(id) deferrable, tag text not null, name text not null, category text, make text, model text, serial text, installed_on date, life_years int check (life_years > 0), cost numeric(14,2) check (cost >= 0), pm_every_days int check (pm_every_days > 0), warranty_ends date,
  status text not null default 'Listed' check (status in ('Listed', 'With Maintenance')), saved_by uuid references people(id) deferrable, saved_at timestamptz not null default now(), sent_by uuid references people(id) deferrable, sent_at timestamptz
);
select _org_table('handover_equipment');
alter table handover_equipment add constraint handover_equipment_one_tag unique (org_id, tag);
select _legal_hold_guard_on(t) from unnest(array['schedule_loads', 'schedule_tasks', 'schedule_key_dates', 'closeout_items', 'handover_equipment']::regclass[]) t;
do $$ declare t text; begin
  foreach t in array array['schedule_loads', 'schedule_tasks', 'schedule_key_dates', 'closeout_items', 'handover_equipment'] loop
    execute format('create policy site_read on %I for select to authenticated using ((select current_level()) between 1 and 5 and (select app_staff(''projects'', ''business_office'')))', t);
    execute format('create policy superintendent_reads on %I for select to authenticated using ((select reads_all()))', t);
    execute format('grant select on %I to authenticated', t);
  end loop;
end $$;

-- ---------------------------------------------------------------- reading a schedule file
create function _sched_date(t text) returns date language plpgsql immutable set search_path = public as $$ begin return left(nullif(trim(t), ''), 10)::date; exception when others then return null; end $$;
create function _read_schedule(p_text text) returns table (sort int, ref text, wbs text, name text, starts date, ends date, base_ends date, done_pct numeric, milestone boolean, summary boolean, critical boolean, after text[]) language plpgsql stable set search_path = public as $$
declare x xml;
begin
  if p_text ~ '^\s*\ufeff?\s*<' then
    begin x := regexp_replace(ltrim(p_text, E'\ufeff \n\r\t'), '^<\?xml[^>]*\?>', '')::xml; exception when others then raise exception 'That file is not a whole XML file.' using errcode = 'P0001'; end;
    return query select t.ord::int, t.uid, nullif(t.wbs, ''), left(t.nm, 300), _sched_date(t.st), _sched_date(t.fi), _sched_date(t.bf), least(100, greatest(0, coalesce(t.pct, 0)))::numeric, coalesce(t.ms, '0') in ('1', 'true'), coalesce(t.su, '0') in ('1', 'true'), coalesce(t.cr, '0') in ('1', 'true'), coalesce((select array_agg(q::text) from unnest(t.pr) q), '{}')
      from xmltable(xmlnamespaces('http://schemas.microsoft.com/project' as p), '/p:Project/p:Tasks/p:Task' passing x columns ord for ordinality, uid text path 'p:UID', wbs text path 'p:OutlineNumber', nm text path 'p:Name', st text path 'p:Start', fi text path 'p:Finish', bf text path 'p:Baseline[p:Number="0"]/p:Finish', pct numeric path 'p:PercentComplete', ms text path 'p:Milestone', su text path 'p:Summary', cr text path 'p:Critical', pr0 xml path 'p:PredecessorLink/p:PredecessorUID') t0
        cross join lateral (select t0.*, (select array_agg(m[1]) from regexp_matches(coalesce(t0.pr0::text, ''), '>([0-9]+)<', 'g') m) pr) t
      where nullif(trim(t.nm), '') is not null and t.uid <> '0' and _sched_date(t.fi) is not null;
    return;
  end if;
  if p_text !~ '^\s*\ufeff?ERMHDR' then raise exception 'K12 Stack reads a Microsoft Project XML file or a Primavera P6 XER file. In Microsoft Project, choose Save As, then XML.' using errcode = 'P0001'; end if;
  -- P6 rewrites its planned dates as the work moves, so the file holds no baseline to trust: the first one loaded is the baseline (_sched_now)
  return query with l as materialized (select q.o, string_to_array(q.t, E'\t') f from string_to_table(replace(p_text, E'\r', ''), E'\n') with ordinality q(t, o)),
      h as materialized (select l.o, l.f, l.f[1] k, count(*) filter (where l.f[1] = '%T') over (order by l.o) tn from l),
      r as materialized (select h.o, b.f[2] tbl, (select jsonb_object_agg(z.c, z.v) from unnest(c.f, h.f) z(c, v) where z.c is not null and z.c <> '%F') y from h join h b on b.tn = h.tn and b.k = '%T' and b.f[2] in ('TASK', 'TASKPRED') join h c on c.tn = h.tn and c.k = '%F' where h.k = '%R'),
      pr as materialized (select y ->> 'task_id' t, array_agg(y ->> 'pred_task_id' order by o) p from r where tbl = 'TASKPRED' and y ->> 'pred_task_id' is not null group by 1)
    select row_number() over (order by o)::int, y ->> 'task_id', nullif(y ->> 'task_code', ''), left(y ->> 'task_name', 300), _sched_date(coalesce(nullif(y ->> 'act_start_date', ''), nullif(y ->> 'early_start_date', ''), y ->> 'target_start_date')), _sched_date(coalesce(nullif(y ->> 'act_end_date', ''), nullif(y ->> 'early_end_date', ''), y ->> 'target_end_date')), null::date,
      case when y ->> 'status_code' = 'TK_Complete' then 100 else (select least(100, greatest(0, z.pct)) from (select round(case y ->> 'complete_pct_type'
          when 'CP_Drtn' then 100 * (1 - nullif(y ->> 'remain_drtn_hr_cnt', '')::numeric / nullif(nullif(y ->> 'target_drtn_hr_cnt', '')::numeric, 0))
          when 'CP_Units' then 100 * coalesce(nullif(y ->> 'act_work_qty', '')::numeric, 0) / nullif(coalesce(nullif(y ->> 'act_work_qty', '')::numeric, 0) + coalesce(nullif(y ->> 'remain_work_qty', '')::numeric, 0), 0)
          else nullif(y ->> 'phys_complete_pct', '')::numeric end, 1) as pct) z where z.pct is not null) end, y ->> 'task_type' in ('TT_Mile', 'TT_FinMile'), y ->> 'task_type' = 'TT_WBS', coalesce(nullif(y ->> 'total_float_hr_cnt', '')::numeric <= 0 and y ->> 'status_code' <> 'TK_Complete', false), coalesce(pr.p, '{}')
    from r left join pr on pr.t = y ->> 'task_id' where tbl = 'TASK' and nullif(trim(y ->> 'task_name'), '') is not null and _sched_date(coalesce(nullif(y ->> 'act_end_date', ''), nullif(y ->> 'early_end_date', ''), y ->> 'target_end_date')) is not null;
end $$;
create function load_schedule(p_project text, p_as_of date, p_text text, p_file text default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare v uuid; n int; k int; words text;
begin
  if not capital_staff() then return refuse('capital.schedule.load', 'Only Construction staff load a schedule.', p_project); end if;
  if not exists (select 1 from capital_projects where org_id = current_org() and id = p_project) then return jsonb_build_object('allowed', false, 'reason', 'That project is not in this district.'); end if;
  if p_as_of is null or p_as_of > _gov_today() then return jsonb_build_object('allowed', false, 'reason', 'Enter the day the schedule was drawn up.'); end if;
  if coalesce(length(p_text), 0) < 50 then return jsonb_build_object('allowed', false, 'reason', 'That file is empty.'); end if;
  if length(p_text) > 12000000 then return jsonb_build_object('allowed', false, 'reason', 'That file is larger than 12 MB. Ask for one project''s schedule by itself.'); end if;
  if exists (select 1 from schedule_loads where org_id = current_org() and project = p_project and as_of > p_as_of) then return jsonb_build_object('allowed', false, 'reason', 'A newer schedule is already loaded for this project. Load them oldest first.'); end if;
  begin
    update schedule_loads set current = false where org_id = current_org() and project = p_project and current;
    insert into schedule_loads (project, file_name, tool, as_of, tasks, loaded_by) values (p_project, left(coalesce(nullif(trim(p_file), ''), 'Schedule'), 200), case when p_text ~ '^\s*\ufeff?ERMHDR' then 'Primavera P6' else 'Microsoft Project' end, p_as_of, 0, current_person_id()) returning id into v;
    with i as (select * from _read_schedule(p_text)), ins as (insert into schedule_tasks (load, sort, ref, wbs, name, starts, ends, base_ends, done_pct, milestone, summary, critical, after) select v, i.sort, i.ref, i.wbs, i.name, i.starts, i.ends, i.base_ends, i.done_pct, i.milestone, i.summary, i.critical, i.after from i on conflict (load, ref) do nothing returning 1)
      select (select count(*) from i), (select count(*) from ins) into n, k;
    if n = 0 then raise exception 'No tasks with a name and a finish date were found in that file.' using errcode = 'P0001'; end if;
    if n > 8000 then raise exception '%', format('That file has %s tasks. K12 Stack takes up to 8,000.', _sc_int(n)) using errcode = 'P0001'; end if;
    update schedule_loads set tasks = k, skipped = n - k where id = v;
  exception when raise_exception then get stacked diagnostics words = message_text; return jsonb_build_object('allowed', false, 'reason', words); when others then return jsonb_build_object('allowed', false, 'reason', 'K12 Stack could not read that schedule. Save it again from the tool it came from.'); end;
  perform _publish('capital.schedule.loaded', jsonb_build_object('project', p_project, 'load', v), null);
  return jsonb_build_object('allowed', true, 'id', v, 'tasks', k, 'say', format('%s loaded.', _n_words(k, 'task', 'tasks')));
end $$;
create function mark_key_date(p_project text, p_ref text, p_note text default null, p_off boolean default false) returns jsonb language plpgsql security definer set search_path = public as $$
begin
  if not capital_staff() then return refuse('capital.schedule.load', 'Only Construction staff mark key dates.', p_project); end if;
  if p_off then delete from schedule_key_dates where org_id = current_org() and project = p_project and ref = p_ref; return jsonb_build_object('allowed', true); end if;
  if not exists (select 1 from schedule_tasks t join schedule_loads l on l.id = t.load where l.org_id = current_org() and l.project = p_project and l.current and t.ref = p_ref) then return jsonb_build_object('allowed', false, 'reason', 'That task is not on the newest schedule.'); end if;
  insert into schedule_key_dates (project, ref, note, saved_by) values (p_project, p_ref, nullif(trim(p_note), ''), current_person_id()) on conflict (org_id, project, ref) do update set note = excluded.note, saved_by = excluded.saved_by, saved_at = now();
  return jsonb_build_object('allowed', true);
end $$;
-- each task on the newest schedule beside the date it had on the first one (or the file's own baseline, when it carries one)
create function _sched_now(p_project text) returns table (ref text, sort int, wbs text, name text, starts date, ends date, was date, done_pct numeric, milestone boolean, summary boolean, critical boolean, key boolean, moved int, late boolean, note text) language sql stable security definer set search_path = public as $$
  with l as (select id, as_of from schedule_loads where org_id = current_org() and project = p_project and current), f as (select id from schedule_loads where org_id = current_org() and project = p_project order by as_of, loaded_at limit 1)
  select t.ref, t.sort, t.wbs, t.name, t.starts, t.ends, coalesce(t.base_ends, o.ends), t.done_pct, t.milestone, t.summary, t.critical, k.ref is not null, t.ends - coalesce(t.base_ends, o.ends), coalesce(t.done_pct, 0) < 100 and t.ends < _gov_today() and not t.summary, k.note
    from schedule_tasks t join l on l.id = t.load left join schedule_tasks o on o.load = (select id from f) and o.ref = t.ref left join schedule_key_dates k on k.org_id = current_org() and k.project = p_project and k.ref = t.ref $$;
create function _days_words(n int) returns text language sql immutable set search_path = public as $$ select case when n is null then null when n = 0 then 'On its first date' when n > 0 then _n_words(n, 'day', 'days') || ' later' else _n_words(-n, 'day', 'days') || ' sooner' end $$;
create function capital_schedule_screen(p_args jsonb) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare v text := _site_project(p_args ->> 'ref'); may boolean := capital_staff(); p capital_projects; l schedule_loads; fin date; mv int; late int; nx record; z text := nullif(trim(p_args ->> 'q'), '');
begin
  if not _site_reads() then return null; end if;
  if v is null then return jsonb_build_object('intro', 'What each project''s schedule says, and what moved.', 'empty', 'There are no projects yet.', 'tiles', '[]'::jsonb, 'sections', '[]'::jsonb, 'actions', '[]'::jsonb); end if;
  select * into p from capital_projects where id = v; select * into l from schedule_loads where org_id = current_org() and project = v and current;
  select max(s.ends) filter (where not s.summary), count(*) filter (where s.late) into fin, late from _sched_now(v) s;
  select s.name, s.ends into nx from _sched_now(v) s where (s.key or s.milestone) and coalesce(s.done_pct, 0) < 100 and s.ends >= _gov_today() order by s.ends, s.sort limit 1;
  return jsonb_strip_nulls(jsonb_build_object('pick', jsonb_build_object('label', 'Project', 'ref', v, 'options', _site_projects()), 'search', case when l.id is not null then jsonb_build_object('prompt', 'Find a task', 'q', z) end,
      'chart', case when l.id is not null and z is null then (select jsonb_build_object('kind', 'timeline', 'title', 'Key dates and the work around them', 'from', min(least(coalesce(b.starts, b.ends), coalesce(b.was, b.ends))), 'to', max(greatest(b.ends, coalesce(b.was, b.ends))), 'today', _gov_today(),
          'bars', jsonb_agg(jsonb_strip_nulls(jsonb_build_object('label', b.name, 'from', coalesce(b.starts, b.ends), 'to', b.ends, 'was', b.was, 'done', b.done_pct, 'point', b.milestone, 'tone', case when b.late then 'bad' when b.moved > 14 then 'warn' else 'ok' end)) order by b.ends, b.sort)) from (select * from _sched_now(v) s where s.key or s.milestone or s.critical or s.late order by s.key desc, s.milestone desc, s.late desc, s.ends limit 24) b having count(*) > 0) end)) || jsonb_build_object(
    'intro', case when l.id is null then 'No schedule is loaded for this project yet. Load the file the contractor sends: Microsoft Project saved as XML, or a Primavera P6 XER file.' else format('%s, as of %s, from %s. %s.', l.file_name, _gc_day(l.as_of), l.tool, _n_words(l.tasks, 'task', 'tasks')) end,
    'actions', case when may then jsonb_build_array(_gc_a('load', case when l.id is null then 'Load a schedule' else 'Load a newer schedule' end, 'load_schedule', jsonb_build_object('p_project', v), jsonb_build_array(_gc_f('p_as_of', 'The day it was drawn up', 'date', true)), '{"kind":"textfile","accept":".xml,.xer","file_label":"Schedule file","done":"{say}","style":"primary"}')) else '[]'::jsonb end,
    'tiles', case when l.id is null then '[]'::jsonb else jsonb_build_array(_gc_tile('The schedule finishes', _gc_day(fin), case when fin > p.substantial_completion then 'bad' else 'ok' end), _gc_tile('Completion on the project', coalesce(_gc_day(p.substantial_completion), 'Not entered'), null, case when p.substantial_completion is not null then case when fin > p.substantial_completion then _n_words(fin - p.substantial_completion, 'day', 'days') || ' past it' else 'Inside it' end end),
        _gc_tile('Late today', late::text, case when late > 0 then 'bad' else 'ok' end, 'Past their finish and not done'), _gc_tile('Next key date', coalesce(_gc_day(nx.ends), 'None'), null, nx.name)) end,
    'sections', case when l.id is null then '[]'::jsonb when z is not null then jsonb_build_array(_gc_sec('Found', (select jsonb_agg(_sched_row(v, s, may) order by s.sort) from (select * from _sched_now(v) q where q.name ilike '%' || replace(replace(z, '\', ''), '%', '\%') || '%' or q.wbs = z order by q.sort limit 100) s), 'No task has those words.'))
      else jsonb_build_array(_gc_sec('Key dates', (select jsonb_agg(_sched_row(v, s, may) order by s.ends, s.sort) from (select * from _sched_now(v) q where q.key or q.milestone order by q.ends limit 60) s), 'None yet. Find a task and mark it as a key date.'),
        _gc_sec('Late today', (select jsonb_agg(_sched_row(v, s, may) order by s.ends) from (select * from _sched_now(v) q where q.late order by q.ends limit 60) s), 'Nothing is late.'),
        _gc_sec('Moved the most', (select jsonb_agg(_sched_row(v, s, may) order by s.moved desc) from (select * from _sched_now(v) q where q.moved > 0 and not q.summary and coalesce(q.done_pct, 0) < 100 order by q.moved desc, q.ends limit 20) s), 'Nothing has moved later.', '{"footer":"Beside the baseline in the file, or the first schedule loaded when the file has none."}'),
        _gc_sec('Coming up in six weeks', (select jsonb_agg(_sched_row(v, s, may) order by s.starts, s.sort) from (select * from _sched_now(v) q where not q.summary and coalesce(q.done_pct, 0) < 100 and coalesce(q.starts, q.ends) between _gov_today() and _gov_today() + 42 order by q.starts limit 60) s), 'Nothing starts in the next six weeks.'),
        _gc_sec('Schedules loaded', (select jsonb_agg(_gc_row(jsonb_build_object('id', h.id, 'title', h.file_name, 'detail', concat_ws(' · ', 'As of ' || _gc_day(h.as_of), h.tool, _site_name(h.loaded_by, null)), 'value', 'Finishes ' || _gc_day((select max(ends) from schedule_tasks where load = h.id and not summary)), 'status', case when h.current then 'Newest' end)) order by h.as_of desc, h.loaded_at desc) from schedule_loads h where h.org_id = current_org() and h.project = v))) end);
end $$;
create function _sched_row(p_project text, s record, p_may boolean) returns jsonb language plpgsql stable security definer set search_path = public as $$
begin
  return _gc_row(jsonb_build_object('id', s.ref, 'title', s.name, 'value', _gc_day(s.ends), 'detail', concat_ws(' · ', s.wbs, case when s.starts is not null and s.starts < s.ends then 'Starts ' || _gc_day(s.starts) end, _sc_pct(s.done_pct, 0) || ' done', s.note), 'status', case when s.done_pct >= 100 then 'Done' when s.late then 'Late' when s.moved > 0 then _days_words(s.moved) when s.critical then 'Nothing to spare' end, 'tone', case when s.done_pct >= 100 then 'ok' when s.late then 'bad' when s.moved > 0 or s.critical then 'warn' end,
    'facts', jsonb_build_array(jsonb_build_array('First date', _gc_day(s.was)), jsonb_build_array('Moved', _days_words(s.moved)), jsonb_build_array('On the critical path', case when s.critical then 'Yes' end)),
    'actions', case when p_may then jsonb_build_array(case when s.key then _gc_a('off', 'Take off key dates', 'mark_key_date', jsonb_build_object('p_project', p_project, 'p_ref', s.ref, 'p_off', true), '[]', '{"done":"Taken off."}') else _gc_a('key', 'Mark as a key date', 'mark_key_date', jsonb_build_object('p_project', p_project, 'p_ref', s.ref), jsonb_build_array(_gc_f('p_note', 'Why it matters', 'text')), '{"done":"Marked."}') end) end));
end $$;
select _register_provider('screen', 'capital.schedule', 'capital', 'capital_schedule_screen(jsonb)', 'projects/Schedule');

-- ---------------------------------------------------------------- closeout
create function _closeout_list() returns table (kind text, title text, help text) language sql immutable set search_path = public as $$
  values ('Drawings', 'Record drawings', 'The drawings as the building was built.'), ('Papers', 'Operation and maintenance manuals', 'One set for each system.'), ('Papers', 'Approved submittals and finish schedule', 'What was put in, with colors and models.'), ('Papers', 'Test and balance report', 'Heating and cooling, signed by the firm that tested it.'), ('Papers', 'Keys and access cards', 'Counted and signed for.'), ('Papers', 'Spare parts and extra materials', 'What the contract asks the contractor to leave.'),
         ('Warranty', 'General warranty', 'From the contractor, for all the work.'), ('Warranty', 'Roof warranty', 'From the maker, when there is roof work.'), ('Warranty', 'Equipment warranties', 'From each maker.'), ('Training', 'Train the building''s staff', 'Who came, the day, and the recording if there is one.'), ('Inspection', 'Certificate of occupancy or final inspection', 'From the city or county.'), ('Inspection', 'Fire alarm and sprinkler tests', 'Signed by the firm that tested them.'),
         ('Equipment', 'Equipment list for Maintenance', 'Every piece Maintenance will look after. Load it on this screen.'), ('Payment', 'Subcontractors'' lien releases', 'From every subcontractor and supplier.'), ('Payment', 'The surety''s consent to final payment', 'Before retainage is let go.') $$;
create function start_closeout(p_project text) returns jsonb language plpgsql security definer set search_path = public as $$
declare n int; c text;
begin
  if not capital_staff() then return refuse('capital.closeout.save', 'Only Construction staff work on closeout.', p_project); end if;
  if not exists (select 1 from capital_projects where org_id = current_org() and id = p_project) then return jsonb_build_object('allowed', false, 'reason', 'That project is not in this district.'); end if;
  if exists (select 1 from closeout_items where org_id = current_org() and project = p_project) then return jsonb_build_object('allowed', false, 'reason', 'This project already has its list.'); end if;
  select id into c from construction_contracts where org_id = current_org() and project = p_project and kind = 'Construction' order by id limit 1;
  insert into closeout_items (project, cc, kind, title, help, due_on, created_by) select p_project, c, l.kind, l.title, l.help, (select substantial_completion + 30 from capital_projects where id = p_project), current_person_id() from _closeout_list() l;
  get diagnostics n = row_count;
  return jsonb_build_object('allowed', true, 'items', n);
end $$;
create function save_closeout_item(p_project text, p_title text, p_kind text, p_due_on date default null, p_cc text default null, p_id uuid default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare v uuid := p_id;
begin
  if not capital_staff() then return refuse('capital.closeout.save', 'Only Construction staff work on closeout.', p_project); end if;
  if length(trim(coalesce(p_title, ''))) < 3 or p_kind is null or p_kind not in ('Papers', 'Drawings', 'Warranty', 'Training', 'Inspection', 'Equipment', 'Payment', 'Other') then return jsonb_build_object('allowed', false, 'reason', 'Name it and choose its kind.'); end if;
  if not exists (select 1 from capital_projects where org_id = current_org() and id = p_project) or (p_cc is not null and not exists (select 1 from construction_contracts where org_id = current_org() and id = p_cc and project = p_project)) then return jsonb_build_object('allowed', false, 'reason', 'That contract is not on this project.'); end if;
  if v is null then insert into closeout_items (project, cc, kind, title, due_on, created_by) values (p_project, p_cc, p_kind, trim(p_title), p_due_on, current_person_id()) returning id into v;
  else update closeout_items set title = trim(p_title), kind = p_kind, due_on = p_due_on, cc = p_cc where org_id = current_org() and id = v and project = p_project; if not found then return jsonb_build_object('allowed', false, 'reason', 'That is no longer on the list.'); end if; end if;
  return jsonb_build_object('allowed', true, 'id', v);
end $$;
create function decide_closeout_item(p_id uuid, p_how text, p_note text default null, p_starts date default null, p_ends date default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare i closeout_items;
begin
  if not capital_staff() then return refuse('capital.closeout.save', 'Only Construction staff work on closeout.', p_id::text); end if;
  select * into i from closeout_items where org_id = current_org() and id = p_id;
  if i.id is null then return jsonb_build_object('allowed', false, 'reason', 'That is no longer on the list.'); end if;
  if p_how is null or p_how not in ('Received', 'Accepted', 'Not needed', 'Waiting') then return jsonb_build_object('allowed', false, 'reason', 'Choose what happened.'); end if;
  if p_how in ('Not needed', 'Waiting') and length(trim(coalesce(p_note, ''))) < 3 then return jsonb_build_object('allowed', false, 'reason', case p_how when 'Waiting' then 'Say what is missing, so the firm can fix it.' else 'Say why it is not needed.' end); end if;
  if p_how = 'Accepted' and i.kind = 'Warranty' and (p_ends is null or p_ends <= coalesce(p_starts, '1900-01-01')) then return jsonb_build_object('allowed', false, 'reason', 'Enter the day the warranty starts and the day it ends.'); end if;
  update closeout_items set status = p_how, note = coalesce(nullif(trim(p_note), ''), note), received_at = case when p_how = 'Waiting' then null else coalesce(received_at, now()) end, decided_by = current_person_id(), decided_at = now(), warranty_starts = coalesce(p_starts, warranty_starts), warranty_ends = coalesce(p_ends, warranty_ends) where id = p_id;
  return jsonb_build_object('allowed', true);
end $$;
create function save_handover_equipment(p_project text, p_tag text, p_name text, p_location uuid default null, p_category text default null, p_make text default null, p_model text default null, p_serial text default null, p_installed_on date default null, p_life_years int default null, p_cost numeric default null, p_pm_every_days int default null, p_warranty_ends date default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare v_loc uuid := coalesce(p_location, (select location from capital_projects where org_id = current_org() and id = p_project));
begin
  if not capital_staff() then return refuse('capital.closeout.save', 'Only Construction staff list equipment to hand over.', p_project); end if;
  if not exists (select 1 from capital_projects where org_id = current_org() and id = p_project) then return jsonb_build_object('allowed', false, 'reason', 'That project is not in this district.'); end if;
  if length(trim(coalesce(p_tag, ''))) < 2 or length(trim(coalesce(p_name, ''))) < 2 then return jsonb_build_object('allowed', false, 'reason', 'Each piece needs its tag and its name.'); end if;
  if v_loc is null or not exists (select 1 from records where id = v_loc and org_id = current_org() and kind = 'location') then return jsonb_build_object('allowed', false, 'reason', 'Choose the building it is in.'); end if;
  if _rec_id('asset', trim(p_tag)) is not null then return jsonb_build_object('allowed', false, 'reason', format('Maintenance already has equipment tagged %s. Give this piece its own tag.', trim(p_tag))); end if;
  insert into handover_equipment (project, location, tag, name, category, make, model, serial, installed_on, life_years, cost, pm_every_days, warranty_ends, saved_by) values (p_project, v_loc, trim(p_tag), trim(p_name), nullif(trim(p_category), ''), nullif(trim(p_make), ''), nullif(trim(p_model), ''), nullif(trim(p_serial), ''), p_installed_on, p_life_years, p_cost, p_pm_every_days, p_warranty_ends, current_person_id())
    on conflict (org_id, tag) do update set location = excluded.location, name = excluded.name, category = excluded.category, make = excluded.make, model = excluded.model, serial = excluded.serial, installed_on = excluded.installed_on, life_years = excluded.life_years, cost = excluded.cost, pm_every_days = excluded.pm_every_days, warranty_ends = excluded.warranty_ends, saved_by = excluded.saved_by, saved_at = now() where handover_equipment.status = 'Listed' and handover_equipment.project = excluded.project;
  if not found then return jsonb_build_object('allowed', false, 'reason', format('%s is already listed on another project.', trim(p_tag))); end if;
  return jsonb_build_object('allowed', true, 'said', trim(p_tag));
end $$;
create function capital_equipment_row(p_args jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare v_loc uuid := _rec_id('location', _cell(p_args, 'campus'));
begin
  if _cell(p_args, 'campus') is not null and v_loc is null then return jsonb_build_object('allowed', false, 'reason', 'There is no campus or building ' || _cell(p_args, 'campus') || '.'); end if;
  return save_handover_equipment(_cell(p_args, 'project'), _cell(p_args, 'tag'), _cell(p_args, 'name'), v_loc, _cell(p_args, 'category'), _cell(p_args, 'make'), _cell(p_args, 'model'), _cell(p_args, 'serial'), _cell(p_args, 'installed_on')::date, _cell(p_args, 'life_years')::int, _cell(p_args, 'cost')::numeric, _cell(p_args, 'pm_every_days')::int, _cell(p_args, 'warranty_ends')::date);
end $$;
select _register_provider('import_row', 'capital.handover_equipment', 'capital', 'capital_equipment_row(jsonb)', 'handover_equipment');
create function hand_over_equipment(p_project text) returns jsonb language plpgsql security definer set search_path = public as $$
declare x record; n int := 0;
begin
  if not capital_staff() then return refuse('capital.closeout.save', 'Only Construction staff hand equipment over.', p_project); end if;
  for x in select * from handover_equipment where org_id = current_org() and project = p_project and status = 'Listed' order by tag for update loop
    if x.installed_on is null or x.life_years is null then return jsonb_build_object('allowed', false, 'reason', format('%s needs the day it went in and how long it should last, in years. Maintenance plans its work from both.', x.tag)); end if;
    if _rec_id('asset', x.tag) is not null then return jsonb_build_object('allowed', false, 'reason', format('Maintenance already has equipment tagged %s. Change the tag here first.', x.tag)); end if;
  end loop;
  -- every piece is ready before any of them goes
  for x in select * from handover_equipment where org_id = current_org() and project = p_project and status = 'Listed' order by tag loop
    update handover_equipment set status = 'With Maintenance', sent_by = current_person_id(), sent_at = now() where id = x.id;
    perform _publish('capital.equipment.handed_over', jsonb_build_object('equipment', x.id, 'project', p_project, 'tag', x.tag), null);
    n := n + 1;
  end loop;
  if n = 0 then return jsonb_build_object('allowed', false, 'reason', 'There is no equipment waiting to be handed over.'); end if;
  return jsonb_build_object('allowed', true, 'sent', n, 'say', format('%s handed to Maintenance.', _n_words(n, 'piece', 'pieces')));
end $$;
-- Maintenance takes each piece on, with its preventive work, from the event
create function facilities_on_equipment_handed_over(p_event bigint) returns void language plpgsql security definer set search_path = public as $$
declare e events; x handover_equipment; a uuid; tr bigint := p_event;
begin
  select * into e from events where id = p_event;
  select * into x from handover_equipment where id = (e.payload ->> 'equipment')::uuid and org_id = current_org();
  if x.id is null then raise exception 'No such equipment'; end if;
  if _rec_id('asset', x.tag) is not null then return; end if;
  insert into records (kind, key, name, data, owner_stack, trace, created_by) values ('asset', x.tag, x.name, jsonb_strip_nulls(jsonb_build_object('from_project', x.project, 'warranty_ends', x.warranty_ends)), 'facilities', tr, x.sent_by) returning id into a;
  insert into asset_details (asset, location, cost, acquired, life_years, source, category, make, model, serial, pm_interval_days, next_pm) values (a, x.location, x.cost, x.installed_on, x.life_years, 'Handed over from project ' || x.project, x.category, x.make, x.model, x.serial, x.pm_every_days, case when x.pm_every_days is not null then greatest(_gov_today(), x.installed_on + x.pm_every_days) end);
end $$;
revoke execute on function facilities_on_equipment_handed_over(bigint) from public, anon, authenticated;
insert into subscriptions (stack, pattern, purpose, handler) values ('facilities', 'capital.equipment.handed_over', 'Take on equipment a finished project hands over, with its preventive work', 'facilities_on_equipment_handed_over');

create function capital_closeout_screen(p_args jsonb) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare v text := _site_project(p_args ->> 'ref'); may boolean := capital_staff(); p capital_projects; tot int; acc int; wait int; listed int; af jsonb; locs jsonb;
begin
  if not _site_reads() then return null; end if;
  if v is null then return jsonb_build_object('intro', 'What a finished building still owes the district.', 'empty', 'There are no projects yet.', 'tiles', '[]'::jsonb, 'sections', '[]'::jsonb, 'actions', '[]'::jsonb); end if;
  if p_args ->> 'ref' is null then v := coalesce((select c.id from capital_projects c join closeout_items i on i.project = c.id where c.org_id = current_org() and c.phase in ('Closeout', 'Construction') group by c.id, c.phase order by c.phase = 'Closeout' desc, c.id limit 1), v); end if;
  select * into p from capital_projects where id = v;
  select count(*) filter (where status <> 'Not needed'), count(*) filter (where status = 'Accepted'), count(*) filter (where status = 'Waiting') into tot, acc, wait from closeout_items where org_id = current_org() and project = v;
  select count(*) into listed from handover_equipment where org_id = current_org() and project = v and status = 'Listed';
  select jsonb_agg(jsonb_build_object('value', id, 'label', name) order by name) into locs from records where org_id = current_org() and kind = 'location';
  af := jsonb_build_array(_gc_f('p_tag', 'Tag', 'text', true, null, '{"help":"The number on the equipment."}'), _gc_f('p_name', 'What it is', 'text', true), _gc_f('p_location', 'Building', 'choice', p.location is null, p.location::text, jsonb_build_object('options', locs, 'none', 'The project''s building')), _gc_f('p_category', 'Kind', 'text', false, null, '{"help":"Like HVAC or Electrical."}'), _gc_f('p_make', 'Maker', 'text'), _gc_f('p_model', 'Model', 'text'), _gc_f('p_serial', 'Serial number', 'text'), _gc_f('p_installed_on', 'Went in on', 'date', false), _gc_f('p_life_years', 'Should last, in years', 'number', false, null, '{"as":"int"}'), _gc_f('p_cost', 'Cost', 'number', false, null, '{"as":"number"}'), _gc_f('p_pm_every_days', 'Preventive work every, in days', 'number', false, null, '{"as":"int"}'), _gc_f('p_warranty_ends', 'Warranty ends', 'date', false));
  return jsonb_build_object('pick', jsonb_build_object('label', 'Project', 'ref', v, 'options', _site_projects()), 'intro', format('%s: %s, done %s. What the building still owes the district.', p.name, lower(p.phase), coalesce(_gc_day(p.substantial_completion), 'on a day not entered yet')),
    'tiles', case when tot = 0 then '[]'::jsonb else jsonb_build_array(_gc_tile('Accepted', format('%s of %s', acc, tot), case when acc = tot then 'ok' end), _gc_tile('Still waiting', wait::text, case when wait > 0 then 'warn' else 'ok' end), _gc_tile('To hand to Maintenance', listed::text, case when listed > 0 then 'warn' end, 'Pieces of equipment')) end,
    'actions', case when not may then '[]'::jsonb else case when tot = 0 and not exists (select 1 from closeout_items where org_id = current_org() and project = v) then jsonb_build_array(_gc_a('start', 'Start the closeout list', 'start_closeout', jsonb_build_object('p_project', v), '[]', '{"confirm":"Start with the usual list of 15? You can add to it and mark what is not needed.","done":"Started.","style":"primary"}')) else '[]'::jsonb end
      || jsonb_build_array(_gc_a('add', 'Add to the list', 'save_closeout_item', jsonb_build_object('p_project', v), jsonb_build_array(_gc_f('p_title', 'What is owed', 'text', true), _gc_f('p_kind', 'Kind', 'choice', true, 'Papers', jsonb_build_object('options', _gc_words(array['Papers', 'Drawings', 'Warranty', 'Training', 'Inspection', 'Equipment', 'Payment', 'Other']))), _gc_f('p_due_on', 'Due', 'date', false), _gc_f('p_cc', 'Who owes it', 'choice', false, null, jsonb_build_object('options', _site_firms(v), 'none', 'The district'))), '{"done":"Added."}'),
        _gc_a('equip', 'List a piece of equipment', 'save_handover_equipment', jsonb_build_object('p_project', v), af, '{"done":"Listed."}'))
      || case when listed > 0 then jsonb_build_array(_gc_a('hand', 'Hand the equipment to Maintenance', 'hand_over_equipment', jsonb_build_object('p_project', v), '[]', jsonb_build_object('confirm', format('Hand %s to Maintenance, with the preventive work listed? After this, Maintenance keeps the records.', _n_words(listed, 'piece', 'pieces')), 'done', '{say}'))) else '[]'::jsonb end end,
    'sections', jsonb_build_array(_gc_sec('Waiting', (select jsonb_agg(_closeout_row(i, may) order by i.due_on nulls last, i.kind, i.title) from closeout_items i where i.org_id = current_org() and i.project = v and i.status = 'Waiting'), case when tot = 0 then 'The list has not been started.' else 'Nothing is waiting.' end), _gc_sec('Received, to check', (select jsonb_agg(_closeout_row(i, may) order by i.received_at) from closeout_items i where i.org_id = current_org() and i.project = v and i.status = 'Received'), 'Nothing is waiting for a check.'),
      _gc_sec('Warranties', (select jsonb_agg(_gc_row(jsonb_build_object('id', 'w' || i.id, 'title', i.title, 'detail', format('From %s to %s', _gc_day(i.warranty_starts), _gc_day(i.warranty_ends)), 'status', case when i.warranty_ends < _gov_today() then 'Over' when i.warranty_ends < _gov_today() + 60 then 'Ends soon' else 'In force' end, 'tone', case when i.warranty_ends < _gov_today() then null when i.warranty_ends < _gov_today() + 60 then 'bad' else 'ok' end)) order by i.warranty_ends) from closeout_items i where i.org_id = current_org() and i.project = v and i.warranty_ends is not null and i.status = 'Accepted'), 'No warranty is on file yet.', '{"footer":"Construction gets a task 60 days before one ends, in time to walk the building and claim what is wrong."}'),
      _gc_sec('Equipment', (select jsonb_agg(_gc_row(jsonb_build_object('id', q.id, 'title', q.tag || ' ' || q.name, 'detail', concat_ws(' · ', l.name, q.make, q.model), 'status', case q.status when 'Listed' then case when q.installed_on is null or q.life_years is null then 'Needs its dates' else 'Ready to hand over' end else 'With Maintenance' end, 'tone', case when q.status = 'With Maintenance' then 'ok' when q.installed_on is null or q.life_years is null then 'bad' else 'warn' end, 'facts', jsonb_build_array(jsonb_build_array('Serial number', q.serial), jsonb_build_array('Went in', _gc_day(q.installed_on)), jsonb_build_array('Should last', _n_words(q.life_years, 'year', 'years')), jsonb_build_array('Preventive work', 'Every ' || q.pm_every_days || ' days'), jsonb_build_array('Warranty ends', _gc_day(q.warranty_ends))))) order by q.status, q.tag) from handover_equipment q join records l on l.id = q.location where q.org_id = current_org() and q.project = v), 'None listed. Add one here, or load the contractor''s list from Import.'),
      _gc_sec('Accepted or not needed', (select jsonb_agg(_closeout_row(i, may) order by i.decided_at desc) from closeout_items i where i.org_id = current_org() and i.project = v and i.status in ('Accepted', 'Not needed')), 'None yet.')));
end $$;
create function _closeout_row(i closeout_items, p_may boolean) returns jsonb language sql stable security definer set search_path = public as $$
  select _gc_row(jsonb_build_object('id', i.id, 'title', i.title, 'detail', concat_ws(' · ', i.kind, _site_firm(i.cc), 'Due ' || _gc_day(i.due_on)), 'status', case when i.status = 'Waiting' and i.due_on < _gov_today() then 'Late' else i.status end, 'tone', case when i.status = 'Accepted' then 'ok' when i.status = 'Waiting' and i.due_on < _gov_today() then 'bad' when i.status in ('Waiting', 'Received') then 'warn' end, 'body', i.help, 'files', _site_files('closeout', i.id::text), 'facts', jsonb_build_array(jsonb_build_array('Note', i.note), jsonb_build_array('Decided by', _site_name(i.decided_by, null))),
    'actions', case when not p_may then '[]'::jsonb when i.status in ('Waiting', 'Received') then jsonb_build_array(_gc_a('ok', 'Accept it', 'decide_closeout_item', jsonb_build_object('p_id', i.id, 'p_how', 'Accepted'), case when i.kind = 'Warranty' then jsonb_build_array(_gc_f('p_starts', 'Starts', 'date', true), _gc_f('p_ends', 'Ends', 'date', true)) else '[]'::jsonb end || jsonb_build_array(_gc_f('p_note', 'Note', 'text')), '{"done":"Accepted.","style":"primary"}'),
        _gc_a('file', 'Attach a file', 'add_project_file', jsonb_build_object('p_about', 'closeout', 'p_ref', i.id), jsonb_build_array(_gc_f('p_caption', 'What it is', 'text')), '{"kind":"attach","document_kind":"closeout","done":"Added."}'))
      || case when i.status = 'Received' then jsonb_build_array(_gc_a('back', 'Send it back', 'decide_closeout_item', jsonb_build_object('p_id', i.id, 'p_how', 'Waiting'), jsonb_build_array(_gc_f('p_note', 'What is missing', 'long', true)), '{"done":"Sent back."}')) else '[]'::jsonb end || jsonb_build_array(_gc_a('skip', 'Not needed', 'decide_closeout_item', jsonb_build_object('p_id', i.id, 'p_how', 'Not needed'), jsonb_build_array(_gc_f('p_note', 'Why', 'text', true)), '{"done":"Marked."}'))
      else jsonb_build_array(_gc_a('undo', 'Open it again', 'decide_closeout_item', jsonb_build_object('p_id', i.id, 'p_how', 'Waiting'), jsonb_build_array(_gc_f('p_note', 'Why', 'text', true)), '{"done":"Opened again."}')) end)) $$;
select _register_provider('screen', 'capital.closeout', 'capital', 'capital_closeout_screen(jsonb)', 'projects/Closeout');

-- a file on a closeout item marks it received, whoever adds it
create or replace function _add_project_file(p_about text, p_ref text, p_document uuid, p_caption text, p_person uuid, p_contact uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare v_project text; v_cc text; locked boolean := false;
begin
  if not exists (select 1 from documents where id = p_document and org_id = current_org()) then return jsonb_build_object('allowed', false, 'reason', 'The file did not arrive. Try again.'); end if;
  case p_about when 'report' then select project, cc, status = 'Signed' into v_project, v_cc, locked from field_reports where org_id = current_org() and id = p_ref;
               when 'item' then select project, cc into v_project, v_cc from field_items where org_id = current_org() and id = p_ref;
               when 'question' then select project, cc into v_project, v_cc from rfis where org_id = current_org() and id = p_ref;
               when 'submittal' then select project, cc into v_project, v_cc from submittals where org_id = current_org() and id = p_ref;
               when 'meeting' then select project, null into v_project, v_cc from site_meetings where org_id = current_org() and id = p_ref;
               when 'material' then select project, cc into v_project, v_cc from site_materials where org_id = current_org() and id::text = p_ref;
               when 'pay_app' then select c.project, c.id into v_project, v_cc from pay_apps a join construction_contracts c on c.id = a.cc where a.org_id = current_org() and a.id = p_ref;
               when 'closeout' then select project, cc into v_project, v_cc from closeout_items where org_id = current_org() and id::text = p_ref;
               else null; end case;
  if v_project is null then return jsonb_build_object('allowed', false, 'reason', 'That record is no longer there.'); end if;
  if locked then return jsonb_build_object('allowed', false, 'reason', 'That report is signed, so nothing more goes on it. Add the photo to a site item, or add a note.'); end if;
  insert into project_files (project, cc, about, ref, document, caption, added_by, added_by_contact) values (v_project, v_cc, p_about, p_ref, p_document, nullif(trim(p_caption), ''), p_person, p_contact) on conflict do nothing;
  if p_about = 'closeout' then update closeout_items set status = 'Received', received_at = now() where org_id = current_org() and id::text = p_ref and status = 'Waiting'; end if;
  return jsonb_build_object('allowed', true, 'id', p_ref);
end $$;

-- ---------------------------------------------------------------- what waits for a person
create function capital_closeout_todo(p_args jsonb) returns table (key text, title text, detail text, due date, link text) language sql stable security definer set search_path = public as $$
  select 'closeout:' || i.id, 'Check ' || i.title, p.name, (i.received_at at time zone _tz())::date + 5, '#/projects/closeout?ref=' || p.id from closeout_items i join capital_projects p on p.id = i.project where i.org_id = current_org() and i.status = 'Received' and capital_staff() and coalesce(p.manager, current_person_id()) = current_person_id()
  union all select 'warranty:' || i.id, i.title || ' ends soon', p.name || ': walk the building and claim what is wrong', i.warranty_ends - 30, '#/projects/closeout?ref=' || p.id from closeout_items i join capital_projects p on p.id = i.project where i.org_id = current_org() and i.status = 'Accepted' and i.warranty_ends between _gov_today() and _gov_today() + 60 and capital_staff() and coalesce(p.manager, current_person_id()) = current_person_id() $$;
select _register_provider('todo', 'capital.closeout', 'capital', 'capital_closeout_todo(jsonb)', 'Closeout and warranties');
revoke execute on function capital_closeout_todo(jsonb) from public, anon, authenticated;
select _hand_functions_to_app();
