-- 0531: Elevate used alone (0530 lets it keep the school year its dates are counted on).
--   - while the district asks for an authorization, no assignment sheet loaded until every appraiser was typed in by hand;
--   - a teacher appraised under T-TESS for years, in another program, was counted as new to it;
--   - the first Director drafts the framework and can't approve it, and no screen said who can.

create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text, p_times int default 1) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> p_times then raise exception 'stacks alone: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;

-- The last appraisal each educator had before the district came here: the day and who, never a rating
create table elv_past_appraisals (
  id uuid primary key default gen_random_uuid(),
  person uuid not null references people(id),
  framework_short text not null,
  cycle text not null check (length(trim(cycle)) > 0),
  closed_on date not null,
  appraiser text, their_reference text,
  recorded_by uuid references people(id),
  created_at timestamptz not null default now()
);
select _org_table('elv_past_appraisals');
create unique index elv_past_appraisals_one on elv_past_appraisals (org_id, person, framework_short, cycle);
revoke all on elv_past_appraisals from anon, authenticated;   -- read only through Elevate's own functions
select _legal_hold_guard_on('elv_past_appraisals');

create function _elv_import_appraiser(r jsonb) returns text language plpgsql security definer set search_path = public as $$
declare who uuid := (select id from people where lower(email) = lower(_cell(r, 'appraiser_email')) and active and level between 1 and 5 limit 1);
begin
  perform _ok(authorize('elevate.office.manage', 'educator_effectiveness'));
  if who is null then raise exception 'There is no active person with the email %. Load Staff and accounts first.', _cell(r, 'appraiser_email'); end if;
  if exists (select 1 from elv_appraisers where person = who and framework_short = _cell(r, 'framework') and certified_on = _cell(r, 'certified_on')::date and expires_on is not distinct from _cell(r, 'expires_on')::date) then
    return 'Already on file'; end if;
  perform _ok(elevate_appraiser_save(jsonb_build_object('person', who, 'framework_short', _cell(r, 'framework'), 'credential', _cell(r, 'credential'), 'certified_on', _cell(r, 'certified_on'), 'expires_on', _cell(r, 'expires_on'))));
  return _cell(r, 'appraiser_email') || ' may appraise under ' || _cell(r, 'framework');
end $$;

create function _elv_import_past_appraisal(r jsonb) returns text language plpgsql security definer set search_path = public as $$
declare who uuid := (select id from people where lower(email) = lower(_cell(r, 'employee_email')) and active and level between 1 and 5 limit 1); d date := _cell(r, 'closed_on')::date;
begin
  perform _ok(authorize('elevate.office.manage', 'educator_effectiveness'));
  if who is null then raise exception 'There is no active person with the email %. Load Staff and accounts first.', _cell(r, 'employee_email'); end if;
  if who = current_person_id() then raise exception 'Someone else enters your own appraisal.'; end if;
  if not exists (select 1 from elv_frameworks where short = _cell(r, 'framework')) then raise exception 'Name one of the district''s frameworks. Make a draft copy on the Frameworks screen first.'; end if;
  if d > _elv_today() then raise exception 'That day has not happened yet.'; end if;
  insert into elv_past_appraisals (person, framework_short, cycle, closed_on, appraiser, their_reference, recorded_by)
    values (who, _cell(r, 'framework'), _cell(r, 'cycle'), d, _cell(r, 'appraiser'), _cell(r, 'their_reference'), current_person_id())
    on conflict (org_id, person, framework_short, cycle) do update set closed_on = excluded.closed_on, appraiser = excluded.appraiser, their_reference = excluded.their_reference, recorded_by = excluded.recorded_by;
  perform write_audit('elevate.office.manage', 'Allowed', format('Past appraisal, %s %s', who, _cell(r, 'cycle')));
  return format('%s, last appraised %s', _cell(r, 'employee_email'), d);
end $$;

do $do$
begin
  perform pg_temp.swap('_import_row(text,jsonb)', $x$  case p_kind
  when 'attendance_history' then$x$, $x$  case p_kind
  when 'elevate_appraisers' then return _elv_import_appraiser(r);
  when 'elevate_past_appraisals' then return _elv_import_past_appraisal(r);
  when 'attendance_history' then$x$);
  -- Appraised under T-TESS in this district before, wherever that was kept
  perform pg_temp.swap('_elv_needs_orientation(uuid)', $x$_elv_rulebook(x.framework) = 'T-TESS' and cx.starts < c.starts)$x$, $x$_elv_rulebook(x.framework) = 'T-TESS' and cx.starts < c.starts)
      and not exists (select 1 from elv_past_appraisals x where x.person = e.employee and x.closed_on < c.starts
                       and exists (select 1 from elv_frameworks f where f.short = x.framework_short and _elv_rulebook(f.id) = 'T-TESS'))$x$);
  perform pg_temp.swap('elevate_calendar()', $x$(select max(e.closed_at)::date from elv_evaluations e join elv_frameworks f on f.id = e.framework where e.employee = p.id and e.status = 'Closed' and f.kind in ('Principal', 'Campus administrator')) last_closed$x$,
    $x$greatest((select max(e.closed_at)::date from elv_evaluations e join elv_frameworks f on f.id = e.framework where e.employee = p.id and e.status = 'Closed' and f.kind in ('Principal', 'Campus administrator')),
                      (select max(x.closed_on) from elv_past_appraisals x where x.person = p.id and exists (select 1 from elv_frameworks f where f.short = x.framework_short and f.kind in ('Principal', 'Campus administrator')))) last_closed$x$);
end $do$;

-- Who can approve this draft, by name, or what to do when nobody can yet
create function _elv_who_approves(p_framework uuid) returns text language plpgsql stable security definer set search_path = public as $$
declare f elv_frameworks; who text;
begin
  select * into f from elv_frameworks where id = p_framework;
  if f.status is distinct from 'Draft' then return null; end if;
  select string_agg(w.full_name || coalesce(', ' || w.title, ''), '; ') into who from (select * from _who_may('elevate.framework.approve', 'educator_effectiveness', null, array[f.drafted_by]) limit 4) w;
  return case when who is not null then 'Can approve it: ' || who || '.'
    else 'Nobody can approve this yet. The person who drafted it can''t approve it. Ask your System Architect to add the chief over Educator Effectiveness, or a second Director of Educator Effectiveness.' end;
end $$;
do $do$
begin
  perform pg_temp.swap('elevate_frameworks()', $x$'domains', (select count(*) from elv_framework_items i$x$, $x$'who_approves', _elv_who_approves(f.id), 'domains', (select count(*) from elv_framework_items i$x$);
  perform pg_temp.swap('elevate_framework(uuid)', $x$'governance', f.governance,$x$, $x$'governance', f.governance, 'who_approves', _elv_who_approves(f.id),$x$);
end $do$;

revoke all on function _elv_import_appraiser(jsonb), _elv_import_past_appraisal(jsonb), _elv_who_approves(uuid) from public, anon, authenticated;

insert into import_kinds (kind, title, description, who, columns, sort) values
  ('elevate_appraisers', 'Who may appraise', 'Each appraiser''s certificate or training for a framework. Load this before Who appraises whom: while the district asks for an authorization, nobody is assigned as an appraiser without one. A row already on file is left alone.', 'Educator Effectiveness (Specialist and above)', '[{"name": "appraiser_email", "required": true, "type": "email", "help": "", "example": "paz.principal@district.example"}, {"name": "framework", "required": true, "type": "framework short name", "help": "", "example": "T-TESS"}, {"name": "credential", "required": true, "type": "text", "help": "The certificate or training on file.", "example": "T-TESS appraiser certification"}, {"name": "certified_on", "required": true, "type": "date YYYY-MM-DD", "help": "The day it was earned.", "example": "2026-07-15"}, {"name": "expires_on", "required": false, "type": "date YYYY-MM-DD", "help": "", "example": "2027-07-14"}]'::jsonb, 102),
  ('elevate_past_appraisals', 'Last appraisal before Elevate', 'The day each educator''s last appraisal closed in the old program. It keeps a teacher who was already appraised under T-TESS off the new to T-TESS list, and counts toward an administrator''s last appraisal. No rating goes in this file.', 'Educator Effectiveness (Specialist and above)', '[{"name": "employee_email", "required": true, "type": "email", "help": "", "example": "ana.teacher@district.example"}, {"name": "framework", "required": true, "type": "framework short name", "help": "", "example": "T-TESS"}, {"name": "cycle", "required": true, "type": "text", "help": "The year it was for.", "example": "2025-26"}, {"name": "closed_on", "required": true, "type": "date YYYY-MM-DD", "help": "", "example": "2026-05-08"}, {"name": "appraiser", "required": false, "type": "text", "help": "Who appraised them.", "example": "Paz Hill"}, {"name": "their_reference", "required": false, "type": "text", "help": "The old program''s number for it.", "example": ""}]'::jsonb, 103),
  ('elevate_cycles', 'Appraisal cycles', 'The appraisal years or periods. Appraisals are assigned within a cycle. T-TESS dates are counted from the district''s instructional calendar, which every module shares (load School years, then School calendar days); a cycle keeps only the day its appraisal calendar was given to teachers.', 'Educator Effectiveness (Specialist and above)', '[{"name": "name", "required": true, "type": "text", "help": "", "example": "2027-28"}, {"name": "starts", "required": true, "type": "date", "help": "", "example": "2027-08-01"}, {"name": "ends", "required": true, "type": "date", "help": "", "example": "2028-06-15"}, {"name": "status", "required": false, "type": "Planned | Open", "help": "Default Open.", "example": "Planned"}, {"name": "calendar_given_on", "required": false, "type": "date", "help": "The day the appraisal calendar was given to teachers (19 TAC 150.1003(d)).", "example": "2027-08-20"}]'::jsonb, 80)
on conflict (kind) do update set title = excluded.title, description = excluded.description, who = excluded.who, columns = excluded.columns, sort = excluded.sort;
insert into app_stack_imports (stack, kind) values ('elevate', 'elevate_appraisers'), ('elevate', 'elevate_past_appraisals') on conflict do nothing;
update import_kinds set in_pieces = true where kind in ('elevate_appraisers', 'elevate_past_appraisals');

select _hand_functions_to_app();
