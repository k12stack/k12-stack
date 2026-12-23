-- 0521: the Human Resource Stack, used by itself (work order 2026-12-23, start a district; findings in alone/hr.json).
--
-- A new district had no new hire checklist and no way to make one, so hiring someone started nothing and did not say so. The
-- Do Not Hire Registry checks a district already made could only be typed one at a time. Work calendars and the Substitutes
-- sheet are in 0520, because the Employee Stack needs them too.

create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text, p_times int default 1) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> p_times then raise exception 'hr alone: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;

-- ---------- the new hire checklist: read it, and add, change or take away a step ----------
create function onboarding_checklist(p_template text default 'new_hire') returns jsonb language plpgsql stable security definer set search_path = public as $$
declare t onboarding_templates;
begin
  if not hr_staff() then return jsonb_build_object('allowed', false, 'reason', 'The checklist is for Human Resources.'); end if;
  select * into t from onboarding_templates where id = p_template;
  return jsonb_build_object('allowed', true, 'template', p_template, 'name', coalesce(t.name, 'New hire'),
    'can_change', check_authority(current_person_id(), 'people.catalog.save', 'human_resources') is null,
    'steps', (select coalesce(jsonb_agg(jsonb_build_object('key', i ->> 'key', 'title', i ->> 'label', 'who', coalesce(i ->> 'owner', 'hr'), 'days', coalesce((i ->> 'days')::int, 0),
                                                           'closes_itself', i ->> 'key' in ('clearance', 'credential', 'registry')) order by coalesce((i ->> 'days')::int, 0), o), '[]')
                from jsonb_array_elements(coalesce(t.items, '[]')) with ordinality x(i, o)));
end $$;

-- Who may: whoever keeps Human Resources' own lists (Manager and above). People already on a checklist keep the steps they have
create function save_onboarding_step(p_key text, p_title text, p_who text default 'hr', p_days int default 0, p_remove boolean default false) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('people.catalog.save', 'human_resources'); k text; items_ jsonb; w text;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  w := case lower(trim(coalesce(p_who, 'hr'))) when 'hr' then 'hr' when 'human resources' then 'hr' when 'employee' then 'employee' when 'the employee' then 'employee' end;
  if w is null then return refuse('people.catalog.save', 'A step belongs to HR or to the employee.', p_who); end if;
  k := left(trim(both '_' from regexp_replace(lower(coalesce(nullif(trim(p_key), ''), p_title, '')), '[^a-z0-9]+', '_', 'g')), 40);
  if k = '' then return refuse('people.catalog.save', 'Give the step a title.', p_title); end if;
  if not p_remove and coalesce(trim(p_title), '') = '' then return refuse('people.catalog.save', 'Give the step a title.', k); end if;
  if coalesce(p_days, 0) not between -365 and 365 then return refuse('people.catalog.save', 'Days are counted from the first day of work, from 365 before to 365 after.', k); end if;
  insert into onboarding_templates (id, name, items) values ('new_hire', 'New hire', '[]') on conflict do nothing;
  select items into items_ from onboarding_templates where id = 'new_hire' for update;
  if p_remove and not exists (select 1 from jsonb_array_elements(items_) i where i ->> 'key' = k) then return refuse('people.catalog.save', 'That step is not on the checklist.', k); end if;
  items_ := coalesce((select jsonb_agg(case when i ->> 'key' = k then jsonb_build_object('key', k, 'label', trim(p_title), 'owner', w, 'days', coalesce(p_days, 0)) else i end order by o)
                        from jsonb_array_elements(items_) with ordinality x(i, o) where not (p_remove and i ->> 'key' = k)), '[]');
  if not p_remove and not exists (select 1 from jsonb_array_elements(items_) i where i ->> 'key' = k) then
    items_ := items_ || jsonb_build_object('key', k, 'label', trim(p_title), 'owner', w, 'days', coalesce(p_days, 0)); end if;
  update onboarding_templates set items = items_ where id = 'new_hire';
  return a || jsonb_build_object('key', k, 'steps', jsonb_array_length(items_));
end $$;

do $do$ begin
  -- An empty checklist says what to do, in place of a code name
  perform pg_temp.swap('start_onboarding(uuid,text,date)', $x$'No onboarding checklist ' || p_template || '.'$x$, $x$'There is no new hire checklist yet. Load the New hire checklist sheet, or add a step on Onboarding.'$x$);
  perform pg_temp.swap('_import_row(text,jsonb)', $x$  case p_kind
  when 'work_calendars' then$x$, $x$  case p_kind
  when 'onboarding_steps' then
    perform _ok(save_onboarding_step(_cell(r, 'step'), _cell(r, 'title'), coalesce(_cell(r, 'who_does_it'), 'HR'), coalesce(_cell(r, 'due_days_from_start')::int, 0)));
    return 'Step ' || coalesce(_cell(r, 'title'), '');
  when 'registry_checks' then
    v := _hr_person(_cell(r, 'employee_id'));
    if exists (select 1 from registry_checks c where c.person = v and c.checked_on = _cell(r, 'checked_on')::date and c.result = _cell(r, 'result'))
       and check_authority(current_person_id(), 'people.clearance.record', 'human_resources') is null then return 'Already on file'; end if;
    res := _ok(record_registry_check(v, _cell(r, 'checked_on')::date, _cell(r, 'result')));
    return 'Checked ' || _cell(r, 'employee_id') || '.' || coalesce(' ' || (res ->> 'warning'), '');
  when 'work_calendars' then$x$);
end $do$;
-- sheets: onboarding_steps registry_checks
insert into import_kinds (kind, title, description, who, columns, sort, in_pieces) values
  ('onboarding_steps', 'New hire checklist', 'The steps every new hire goes through, who does each one and when it is due. A step with the same key is replaced. The steps clearance, registry and credential close by themselves when HR records them.', 'Human Resources (Manager and above)', '[{"name": "step", "required": true, "type": "text", "help": "A short key that never changes.", "example": "handbook"}, {"name": "title", "required": true, "type": "text", "help": "What the person reads.", "example": "Read and acknowledge the employee handbook"}, {"name": "who_does_it", "required": false, "type": "HR | Employee", "help": "Blank means HR.", "example": "Employee"}, {"name": "due_days_from_start", "required": false, "type": "number", "help": "Days after the first day of work. Less than 0 means before it. Blank means the first day.", "example": "5"}]'::jsonb, 98, true),
  ('registry_checks', 'Do Not Hire Registry checks', 'The date and result of each registry check your district already made (TEC 22A.151). It never holds anything else from the registry.', 'Human Resources (Specialist and above)', '[{"name": "employee_id", "required": true, "type": "text", "help": "HR id.", "example": "E10442"}, {"name": "checked_on", "required": true, "type": "date YYYY-MM-DD", "help": "", "example": "2026-07-15"}, {"name": "result", "required": true, "type": "Not listed | Listed", "help": "", "example": "Not listed"}]'::jsonb, 99, true)
on conflict (kind) do update set title = excluded.title, description = excluded.description, who = excluded.who, columns = excluded.columns, sort = excluded.sort, in_pieces = excluded.in_pieces;
-- end sheets
insert into app_stack_imports (stack, kind) values
  ('hr', 'onboarding_steps'), ('hr', 'registry_checks')
on conflict do nothing;

revoke all on function onboarding_checklist(text), save_onboarding_step(text, text, text, int, boolean) from public, anon;
grant execute on function onboarding_checklist(text), save_onboarding_step(text, text, text, int, boolean) to authenticated;
select _hand_functions_to_app();
