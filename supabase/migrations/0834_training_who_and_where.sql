-- 0834: required training for a job title, a position or a person, and who has not finished it by campus (rivals audit, December 2026).
-- Who takes a training is its group (all staff, campus staff, teachers, hourly, or only who is picked) and anyone picked beside the group:
--   a job title   everyone with that title, now and later
--   a position    whoever holds that position
--   a person      that one person
-- Who owes what stays _training_rows (0782), the one list the screen, My day, the staff courses and the notices (0809) read. Someone added by a
-- pick has the same days a new hire has, counted from the day they were picked, so nobody is late the day they are asked.
-- The Required training screen gains a campus to choose, how each campus stands, a finish recorded for anybody found by name, and the list as a
-- spreadsheet file. The file follows the district's switch for downloading lists, and each one is written to the audit log and the export log.
-- The list of trainings Texas requires is NOT loaded: that waits on counsel. A district writes its own, with the law it has read.
-- Space: one small row for each pick. No timed job.
-- Checks: stacks/people/tests/training_who.test.sql.
create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> 1 then raise exception '0834: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;

create table training_picks (
  id uuid primary key default gen_random_uuid(), requirement text not null, title text, position uuid references positions(id) on delete cascade, person uuid references people(id),
  added_on date not null default current_date, added_by uuid references people(id) default current_person_id(),
  check (num_nonnulls(title, position, person) = 1)
);
select _org_table('training_picks');
select _legal_hold_guard_on('training_picks');
alter table training_picks add constraint training_picks_requirement foreign key (org_id, requirement) references training_requirements (org_id, id) on delete cascade;
create unique index training_picks_once on training_picks (org_id, requirement, coalesce(lower(title), position::text, person::text));
create index training_picks_position on training_picks (position); create index training_picks_person on training_picks (person); create index training_picks_added_by on training_picks (added_by);
revoke all on training_picks from anon, authenticated;

-- Everyone the picks reach, and since when
create function _training_picked(p_person uuid default null) returns table(requirement text, person uuid, since date) language sql stable security definer set search_path = public as $$
  select z.requirement, z.person, min(z.added_on) from (
    select k.requirement, k.person, k.added_on from training_picks k where k.person is not null
    union all select k.requirement, p.id, k.added_on from training_picks k join people p on lower(trim(p.title)) = lower(k.title) where k.title is not null and (p_person is null or p.id = p_person)
    union all select k.requirement, x.person, greatest(k.added_on, x.starts) from training_picks k join positions q on q.id = k.position or lower(trim(q.title)) = lower(k.title)
      join position_assignments x on x.position = q.id and x.starts <= current_date and (x.ends is null or x.ends >= current_date) where p_person is null or x.person = p_person) z
   where p_person is null or z.person = p_person group by 1, 2 $$;

do $do$ begin
  perform pg_temp.swap('_training_rows(uuid)', $x$  select w.id, w.full_name, w.title, w.email, r.id,$x$, $x$  , picked as materialized (select * from _training_picked(p_person))
  select w.id, w.full_name, w.title, w.email, r.id,$x$);
  perform pg_temp.swap('_training_rows(uuid)', $x$    join training_requirements r on r.active and (r.audience = 'All staff' or (r.audience = 'Campus staff' and w.camp) or (r.audience = 'Teachers' and w.teacher) or (r.audience = 'Hourly' and w.hourly))$x$,
    $x$    join training_requirements r on r.active
    cross join lateral (select r.audience = 'All staff' or (r.audience = 'Campus staff' and w.camp) or (r.audience = 'Teachers' and w.teacher) or (r.audience = 'Hourly' and w.hourly) as in_) g
    left join picked k on k.requirement = r.id and k.person = w.id$x$);
  perform pg_temp.swap('_training_rows(uuid)', $x$w.hire_date + y.new_days) as due) dd$x$, $x$w.hire_date + y.new_days, case when not g.in_ then k.since + y.new_days end) as due) dd$x$);
  perform pg_temp.swap('_training_rows(uuid)', $x$else last.completed_on >= make_date(y.sy, 8, 1) end, false) as done) dn$x$, $x$else last.completed_on >= make_date(y.sy, 8, 1) end, false) as done) dn
   where g.in_ or k.person is not null$x$);
  perform pg_temp.swap('save_training_requirement(text,text,text,text,integer,integer,text,boolean)', $x$p_audience not in ('All staff', 'Campus staff', 'Teachers', 'Hourly')$x$, $x$p_audience not in ('All staff', 'Campus staff', 'Teachers', 'Hourly', 'Only who you pick')$x$);
  perform pg_temp.swap('save_training_requirement(text,text,text,text,integer,integer,text,boolean)', $x$'Audience is All staff, Campus staff, Teachers or Hourly.'$x$, $x$'Audience is All staff, Campus staff, Teachers, Hourly or Only who you pick.'$x$);
  -- someone picked in the last two weeks hears that a training was given to them, as a new hire does
  perform pg_temp.swap('_daily_training_notices()', $x$or h.hire_date between today - 14 and today)) as fresh$x$, $x$or h.hire_date between today - 14 and today
              or exists (select 1 from _training_picked(t.person) k where k.requirement = t.id and k.since between today - 14 and today))) as fresh$x$);
end $do$;

-- ---------------------------------------------------------------- picking who
create function training_pick_add(p_requirement text, p_title text default null, p_position text default null, p_person uuid default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare r training_requirements; pos uuid; who text; n int;
begin
  if not _hr_at_least(2) and not _desk_may() then return refuse('people.training.require', 'HR (Specialist or above) sets who takes a training.', p_requirement); end if;
  select * into r from training_requirements where id = p_requirement;
  if r.id is null then return jsonb_build_object('allowed', false, 'reason', 'That training is no longer here.'); end if;
  p_title := nullif(trim(p_title), ''); p_position := nullif(trim(p_position), '');
  if num_nonnulls(p_title, p_position, p_person) <> 1 then return jsonb_build_object('allowed', false, 'reason', 'Choose a job title, a position or a person.'); end if;
  if p_title is not null then
    if not exists (select 1 from people where active and lower(trim(title)) = lower(p_title)) and not exists (select 1 from positions where lower(trim(title)) = lower(p_title)) then return jsonb_build_object('allowed', false, 'reason', 'Nobody has that job title.'); end if;
    who := p_title;
  elsif p_position is not null then
    select id, title || ' (' || code || ')' into pos, who from positions where lower(code) = lower(p_position);
    if pos is null then return jsonb_build_object('allowed', false, 'reason', 'No position has that number. It is on the Positions screen.'); end if;
  else
    select full_name into who from people where id = p_person and active;
    if who is null then return jsonb_build_object('allowed', false, 'reason', 'Choose someone who works here now.'); end if;
  end if;
  insert into training_picks (requirement, title, position, person, added_on) values (p_requirement, p_title, pos, p_person, (now() at time zone _tz())::date) on conflict do nothing;
  get diagnostics n = row_count;
  if n = 0 then return jsonb_build_object('allowed', false, 'reason', who || ' is on it already.'); end if;
  perform write_audit('people.training.require', 'Allowed', format('"%s" is asked of %s', r.title, who));
  return jsonb_build_object('allowed', true, 'say', who || ' added.');
end $$;
create function training_pick_remove(p_id uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare k training_picks;
begin
  if not _hr_at_least(2) and not _desk_may() then return refuse('people.training.require', 'HR (Specialist or above) sets who takes a training.'); end if;
  delete from training_picks where id = p_id returning * into k;
  if k.id is null then return jsonb_build_object('allowed', false, 'reason', 'It was taken off already.'); end if;
  perform write_audit('people.training.require', 'Allowed', format('"%s" is no longer asked of %s', (select title from training_requirements where id = k.requirement), coalesce(k.title, (select code from positions where id = k.position), (select full_name from people where id = k.person))));
  return jsonb_build_object('allowed', true);
exception when sqlstate 'P0001' then return refuse('people.training.require', sqlerrm);
end $$;
create function _training_for(r training_requirements) returns text language sql stable security definer set search_path = public as $$
  select coalesce(nullif(concat_ws(', ', case when r.audience <> 'Only who you pick' then r.audience end, string_agg(k.title, ', ' order by lower(k.title)),
      case when count(k.position) > 0 then _n_words(count(k.position), 'position', 'positions') end, case when count(k.person) > 0 then _n_words(count(k.person), 'person', 'people') end), ''), 'Nobody picked yet')
    from training_picks k where k.requirement = r.id $$;

-- ---------------------------------------------------------------- the list, with where each person works
-- p_requirement and p_campus ('none' for people with no campus) narrow it. Not callable from a browser: the screen and the file ask who may first.
create function _training_status(p_requirement text default null, p_campus text default null) returns table(person uuid, name text, job text, email text, campus uuid, campus_name text, id text, title text, due date, completed_on date, source text, status text)
language sql stable security definer set search_path = public as $$
  with t as materialized (select * from _training_rows() x where p_requirement is null or x.id = p_requirement),
       c as materialized (select z.person, campus_of(z.person) as campus from (select distinct t.person from t) z)
  select t.person, _hire_strip(t.name), t.job, t.email, c.campus, coalesce(r.name, 'No campus'), t.id, t.title, t.due, t.completed_on, t.source, t.status
    from t join c on c.person = t.person left join records r on r.id = c.campus
   where p_campus is null or (p_campus = 'none' and c.campus is null) or c.campus::text = p_campus $$;

create function training_status_file(p_requirement text default null, p_campus text default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare lines text[]; n int; what text;
begin
  if not _hr_sees() then return refuse('people.training.file', 'Human Resources downloads this list.', p_requirement); end if;
  if not coalesce((_setting('list_downloads_on') #>> '{}')::boolean, false) then return refuse('people.training.file', 'Your district has turned off downloading lists.', p_requirement); end if;
  select array_agg(concat_ws(',', _cell_text(s.name), _cell_text(coalesce(s.job, '')), _cell_text(s.campus_name), _cell_text(coalesce(s.email, '')), _cell_text(s.title), to_char(s.due, 'YYYY-MM-DD'),
      case s.status when 'Complete' then 'Finished' when 'Overdue' then 'Past due' else 'Not finished' end, coalesce(to_char(s.completed_on, 'YYYY-MM-DD'), ''), _cell_text(coalesce(s.source, ''))) order by s.title, s.campus_name, s.status = 'Complete', s.name), count(*)
    into lines, n from _training_status(nullif(p_requirement, ''), nullif(p_campus, '')) s;
  if n = 0 then return jsonb_build_object('allowed', false, 'reason', 'Nobody is asked for this, so there is no list.'); end if;
  what := coalesce((select title from training_requirements where id = p_requirement), 'required training');
  insert into export_log (feed, title, by_, rows_, private_columns) values ('screen', 'Human Resources: Required training', current_person_id(), n, '{names staff}');
  perform write_audit('people.training.file', 'Allowed', format('%s: %s rows, as a file', what, n));
  return jsonb_build_object('allowed', true, 'rows', n, 'name', trim(both '-' from regexp_replace(lower(left(what, 40) || '-' || to_char(_access_today(), 'YYYY-MM-DD')), '[^a-z0-9]+', '-', 'g')) || '.csv',
    'text', chr(65279) || _csv_file('Name,Job title,Campus,Email,Training,Due,Status,Last finished,Where they took it', lines));
end $$;

-- ---------------------------------------------------------------- the screen (0782 drew it first). ref: a training, "@campus", or both as "training@campus".
create or replace function people_required_training_screen(p_args jsonb) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare may boolean := _hr_at_least(1); sets boolean := _hr_at_least(2); ref text := p_args ->> 'ref'; rid text := nullif(split_part(coalesce(p_args ->> 'ref', ''), '@', 1), ''); cid text := nullif(split_part(coalesce(p_args ->> 'ref', ''), '@', 2), '');
  raw text := nullif(trim(coalesce(p_args ->> 'q', '')), ''); q text; today date := (now() at time zone _tz())::date;
  req training_requirements; rows_ jsonb; owes jsonb; others jsonb; reqs jsonb; camps jsonb; picks jsonb; titles jsonb; choose jsonb; c record; mo jsonb; fields jsonb; done_f jsonb; which jsonb; here text;
begin
  if not _hr_sees() then return null; end if;
  if rid is not null then select * into req from training_requirements where id = rid; if req.id is null then return null; end if; end if;
  if cid is not null and cid <> 'none' and (cid !~ '^[0-9a-f-]{36}$' or not exists (select 1 from records where id::text = cid)) then return null; end if;
  here := case when cid = 'none' then 'No campus' when cid is not null then (select name from records where id::text = cid) end;
  q := '%' || replace(replace(replace(lower(raw), '\', '\\'), '%', '\%'), '_', '\_') || '%';
  select coalesce(jsonb_agg(jsonb_build_object('p', s.person, 'name', s.name, 'job', s.job, 'c', coalesce(s.campus::text, 'none'), 'cn', s.campus_name, 'id', s.id, 't', s.title, 'due', s.due, 'on', s.completed_on, 's', s.status)), '[]') into rows_ from _training_status(rid) s;
  -- how each campus stands, before one is chosen
  select jsonb_agg(_gc_row(jsonb_build_object('id', x.c, 'title', x.cn, 'value', format('%s of %s done', x.done, x.n), 'status', case when x.late > 0 then _n_words(x.late, 'person past due', 'people past due') when x.done = x.n then 'All done' end,
      'tone', case when x.late > 0 then 'bad' when x.done = x.n then 'ok' end, 'open', jsonb_build_object('screen', 'Required training', 'ref', coalesce(rid, '') || '@' || x.c))) order by x.late = 0, x.cn),
    jsonb_agg(jsonb_build_object('value', coalesce(rid, '') || '@' || x.c, 'label', x.cn) order by x.c = 'none', x.cn) into camps, choose
    from (select r ->> 'c' c, min(r ->> 'cn') cn, count(*) n, count(*) filter (where r ->> 's' = 'Complete') done, count(distinct r ->> 'p') filter (where r ->> 's' = 'Overdue') late from jsonb_array_elements(rows_) r group by 1) x;
  if cid is not null then select coalesce(jsonb_agg(r), '[]') into rows_ from jsonb_array_elements(rows_) r where r ->> 'c' = cid; end if;
  select count(distinct x ->> 'p') filter (where x ->> 's' = 'Overdue') late, count(distinct x ->> 'p') filter (where x ->> 's' = 'Due soon') soon,
         count(*) filter (where x ->> 's' = 'Complete') done, count(*) n, count(*) filter (where x ->> 's' <> 'Complete') owed into c from jsonb_array_elements(rows_) x;
  done_f := jsonb_build_array(_gc_f('p_completed_on', 'Day they finished', 'date', true, today::text), _gc_f('p_source', 'Where they took it, or who provided it', 'text', true));
  select jsonb_agg(_gc_row(jsonb_build_object('id', (x ->> 'p') || '|' || (x ->> 'id'), 'title', x ->> 'name', 'detail', concat_ws(' · ', x ->> 'job', case when cid is null and x ->> 'c' <> 'none' then x ->> 'cn' end, case when rid is null then x ->> 't' end),
      'value', case when x ->> 's' = 'Complete' then 'Done ' || _gc_day((x ->> 'on')::date) else 'Due ' || _gc_day((x ->> 'due')::date) end,
      'status', x ->> 's', 'tone', case x ->> 's' when 'Overdue' then 'bad' when 'Due soon' then 'warn' when 'Complete' then 'ok' end,
      'actions', case when may then jsonb_build_array(_gc_a('done', 'Record a finish', 'record_training', jsonb_build_object('p_person', x ->> 'p', 'p_requirement', x ->> 'id'), done_f, '{"done":"Recorded."}')) end)) order by o) into owes
    from (select x, row_number() over (order by x ->> 's' = 'Complete', x ->> 'due', x ->> 'name') o from jsonb_array_elements(rows_) x
           where case when raw is null then x ->> 's' <> 'Complete' else lower(x ->> 'name') like q end order by 2 limit 100) z;
  -- Anybody else by that name: a training they were not asked for can still be recorded, and here they can be asked for it
  if raw is not null and may then
    select jsonb_agg(jsonb_build_object('value', id, 'label', title) order by title) into which from training_requirements where active;
    select jsonb_agg(_gc_row(jsonb_build_object('id', 'x' || p.id, 'title', _hire_strip(p.full_name), 'detail', concat_ws(' · ', p.title, (select name from records where id = campus_of(p.id))),
        'actions', case when rid is not null then jsonb_build_array(_gc_a('done', 'Record a finish', 'record_training', jsonb_build_object('p_person', p.id, 'p_requirement', rid), done_f, '{"done":"Recorded."}'))
              || case when sets then jsonb_build_array(_gc_a('ask', 'Ask them for it', 'training_pick_add', jsonb_build_object('p_requirement', rid, 'p_person', p.id), '[]', '{"done":"{say}"}')) else '[]'::jsonb end
          when which is not null then jsonb_build_array(_gc_a('done', 'Record a finish', 'record_training', jsonb_build_object('p_person', p.id), jsonb_build_array(_gc_f('p_requirement', 'Training', 'choice', true, null, jsonb_build_object('options', which))) || done_f, '{"done":"Recorded."}')) end)) order by p.full_name) into others
      from (select * from people p where p.active and lower(p.full_name) like q and (exists (select 1 from hr_employees h where h.person = p.id and h.status <> 'Terminated') or exists (select 1 from sub_profiles s where s.person = p.id and s.status = 'Active'))
             and not exists (select 1 from jsonb_array_elements(rows_) r where r ->> 'p' = p.id::text) order by p.full_name limit 20) p;
  end if;
  mo := (select jsonb_agg(jsonb_build_object('value', m::text, 'label', to_char(make_date(2026, m, 1), 'FMMonth')) order by m) from generate_series(1, 12) m);
  fields := jsonb_build_array(_gc_f('p_title', 'Training', 'text', true), _gc_f('p_basis', 'What requires it', 'text', false, null, '{"help":"The law or the district policy. Leave it empty if you haven''t read it."}'),
    _gc_f('p_audience', 'Who takes it', 'choice', true, 'All staff', jsonb_build_object('options', _gc_words(array['All staff', 'Campus staff', 'Teachers', 'Hourly', 'Only who you pick']), 'help', 'You can add job titles, positions and people beside any of these once it is saved.')),
    _gc_f('p_renews', 'How often', 'choice', true, 'Yearly', jsonb_build_object('options', _gc_words(array['Yearly', 'Once', 'Every 2 years']))),
    _gc_f('p_due_month', 'Due month', 'choice', true, '10', jsonb_build_object('as', 'int', 'options', mo)), _gc_f('p_due_day', 'Due day', 'number', true, '1', '{"as":"int"}'));
  if rid is null then
    select jsonb_agg(_gc_row(jsonb_build_object('id', r.id, 'title', r.title, 'detail', concat_ws(' · ', _training_for(r), r.renews, 'Due ' || to_char(make_date(2026, coalesce(r.due_month, 10), least(coalesce(r.due_day, 1), 28)), 'FMMonth FMDD')),
        'value', case when r.active then format('%s of %s done', s.done, s.n) end, 'status', case when not r.active then 'Not asked for now' end, 'open', case when r.active then jsonb_build_object('screen', 'Required training', 'ref', r.id || coalesce('@' || cid, '')) end,
        'facts', jsonb_build_array(jsonb_build_array('What requires it', r.basis)),
        'actions', case when sets and cid is null then jsonb_build_array(_gc_a('edit', 'Change it', 'save_training_requirement', jsonb_build_object('p_id', r.id),
          (select jsonb_agg(case f ->> 'name' when 'p_title' then f || jsonb_build_object('value', r.title) when 'p_basis' then jsonb_strip_nulls(f || jsonb_build_object('value', r.basis)) when 'p_audience' then f || jsonb_build_object('value', r.audience)
              when 'p_renews' then f || jsonb_build_object('value', r.renews) when 'p_due_month' then f || jsonb_build_object('value', coalesce(r.due_month, 10)::text) else f || jsonb_build_object('value', coalesce(r.due_day, 1)::text) end order by o) from jsonb_array_elements(fields) with ordinality z(f, o))
            || jsonb_build_array(_gc_f('p_active', 'Ask for it now?', 'yesno', true, case when r.active then 'Yes' else 'No' end, '{"as":"bool"}')), '{"done":"Saved."}')) end)) order by r.active desc, r.sort, r.title) into reqs
      from training_requirements r left join lateral (select count(*) n, count(*) filter (where x ->> 's' = 'Complete') done from jsonb_array_elements(rows_) x where x ->> 'id' = r.id) s on true
     where cid is null or s.n > 0;
  elsif cid is null then
    select jsonb_agg(_gc_row(jsonb_build_object('id', k.id, 'title', coalesce(k.title, o.title, _hire_strip(p.full_name)), 'detail', case when k.title is not null then 'Everyone with this job title'
          when k.position is not null then concat_ws(' · ', 'Whoever holds position ' || o.code, (select name from records where id = o.campus)) else concat_ws(' · ', 'This person', p.title) end,
        'actions', case when sets then jsonb_build_array(_gc_a('off', 'Take off', 'training_pick_remove', jsonb_build_object('p_id', k.id), '[]', '{"confirm":"Stop asking them for it? What they finished stays on record.","done":"Taken off.","style":"destructive"}')) end))
        order by k.title is null, k.position is null, coalesce(k.title, o.title, p.full_name)) into picks
      from training_picks k left join positions o on o.id = k.position left join people p on p.id = k.person where k.requirement = rid;
    if sets then select jsonb_agg(jsonb_build_object('value', t, 'label', t) order by t) into titles from (select distinct on (lower(t)) t from (select trim(title) t from people where active union select trim(title) from positions) x where t <> '' order by lower(t), t limit 600) y; end if;
  end if;
  return _gc_strip(jsonb_build_object('title', case when rid is not null then concat_ws(', ', req.title, here) else here end, 'intro', case when rid is null then 'Who still owes a required training, and the trainings themselves. Finishing a staff course that counts for one clears it here.' else concat_ws(' · ', _training_for(req), req.renews, req.basis) end, 'private', true,
    'back', case when rid is not null and cid is not null then jsonb_build_object('screen', 'Required training', 'ref', rid, 'label', req.title) when ref is not null then jsonb_build_object('screen', 'Required training', 'label', 'All required training') end,
    'pick', case when jsonb_array_length(coalesce(choose, '[]')) > 1 or cid is not null then jsonb_build_object('label', 'Campus', 'ref', ref, 'none', case when rid is null then 'All campuses' end,
        'options', case when rid is not null then jsonb_build_array(jsonb_build_object('value', rid, 'label', 'All campuses')) else '[]'::jsonb end || coalesce(choose, '[]')) end,
    'search', jsonb_build_object('prompt', 'Find a person, finished or not', 'q', p_args ->> 'q'),
    'tiles', jsonb_build_array(_gc_tile('People overdue', _sc_int(c.late), case when c.late > 0 then 'bad' end), _gc_tile('Due in 30 days', _sc_int(c.soon), case when c.soon > 0 then 'warn' end),
      _gc_tile('Done', case when c.n > 0 then round(100.0 * c.done / c.n) || '%' else 'Nothing asked for' end, null, format('%s of %s', _sc_int(c.done), _sc_int(c.n)))),
    'actions', case when sets and ref is null then jsonb_build_array(_gc_a('new', 'Add a required training', 'save_training_requirement', '{"p_id":null,"p_active":true}', fields, '{"done":"Added. It shows on the page of everyone it is for.","style":"primary"}')) else '[]'::jsonb end
      || case when sets and rid is not null and cid is null then jsonb_build_array(
          _gc_a('title', 'Ask a job title', 'training_pick_add', jsonb_build_object('p_requirement', rid), jsonb_build_array(_gc_f('p_title', 'Job title', 'choice', true, null, jsonb_build_object('options', coalesce(titles, '[]')))), '{"done":"{say}"}'),
          _gc_a('pos', 'Ask a position', 'training_pick_add', jsonb_build_object('p_requirement', rid), jsonb_build_array(_gc_f('p_position', 'Position number', 'text', true, null, '{"help":"Whoever holds it takes the training. The number is on the Positions screen."}')), '{"done":"{say}"}')) else '[]'::jsonb end
      || case when c.n > 0 and coalesce((_setting('list_downloads_on') #>> '{}')::boolean, false) then jsonb_build_array(_gc_a('file', 'Download this list', 'training_status_file', jsonb_strip_nulls(jsonb_build_object('p_requirement', rid, 'p_campus', cid)), '[]', '{"kind":"savefile"}')) else '[]'::jsonb end,
    'sections', jsonb_build_array(_gc_sec(case when raw is null then 'Still to finish' else 'People who match' end, owes, case when raw is null then 'Nobody owes any training.' else 'Nobody by that name is on the list.' end,
        jsonb_build_object('footer', concat_ws(' ', case when raw is null and c.owed > 100 then format('The first 100 of %s, earliest due date first. Find anyone else by name.', _sc_int(c.owed)) end,
          format('Someone new has %s days from the first day, or until everyone''s date if that is later.', hr_setting_int('hr_training_new_hire_days', 30))))))
      || case when others is not null then jsonb_build_array(_gc_sec('Not asked for ' || case when rid is null then 'any training' else 'this one' end, others)) else '[]'::jsonb end
      || case when cid is null and raw is null and camps is not null then jsonb_build_array(_gc_sec('By campus', camps)) else '[]'::jsonb end
      || case when rid is not null and cid is null then jsonb_build_array(_gc_sec('Picked for it', picks, case when req.audience = 'Only who you pick' then 'Nobody yet, so nobody is asked. Add a job title or a position, or find a person by name.' else 'Nobody beside ' || lower(req.audience) || '. Add a job title or a position, or find a person by name.' end)) else '[]'::jsonb end
      || case when rid is null then jsonb_build_array(_gc_sec('Required trainings', reqs, 'No training is asked for yet.')) else '[]'::jsonb end));
end $$;

revoke all on function _training_picked(uuid), _training_for(training_requirements), _training_status(text, text), training_pick_add(text, text, text, uuid), training_pick_remove(uuid), training_status_file(text, text), people_required_training_screen(jsonb) from public, anon, authenticated;
grant execute on function training_pick_add(text, text, text, uuid), training_pick_remove(uuid), training_status_file(text, text) to authenticated;
select _hand_functions_to_app();
