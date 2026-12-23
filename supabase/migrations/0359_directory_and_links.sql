-- 0359: a staff directory, and links to the district's other systems (docs/work-orders/2026-12-23-help-desk-guides-directory.md).
--
-- What was wrong, each checked on a copy of the demo before this file:
--   - nobody could look a coworker up. The only staff list is a principal's own campus (campus_staff_list), which refuses
--     everyone else, and no work phone or room is kept anywhere: the one phone number on file is private to Human Resources;
--   - the App's home led only to K12 Stack's own stacks. A district had nowhere to put the address of a system it keeps.
--
-- What is built:
--   1. Directory: any employee finds a coworker by name, job, department or campus, and sees work email, work phone and place.
--      Nothing from home is in it, and nothing on file at Human Resources is read. Human Resources can leave a person out.
--      Substitutes, students, families and trustees don't see it, and someone whose access has ended gets nothing (0350).
--   2. Links: Technology keeps a list of the district's other systems, each for everyone or for some departments, campuses or
--      jobs. They show on the App's home, on the web and the phone. https only.
--   3. Sheets for work phones, guides and links, and the screens these files need on the website's and the phone's menus.
-- Not here: reading extensions out of the phone system. That needs a read-only account on it inside the district's network.

create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text, p_times int default 1) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> p_times then raise exception 'directory: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;

-- ================================================================== 1. the directory
create table staff_contacts (
  person      uuid primary key references people(id) on delete cascade,
  work_phone  text check (work_phone ~ '^[0-9+(). -]{7,25}$'),
  extension   text check (extension ~ '^[0-9]{1,10}$'),
  room        text check (length(room) <= 80),
  updated_by  uuid references people(id) deferrable,
  updated_at  timestamptz not null default now()
);
-- Left out by Human Resources. No reason is asked for or kept: that someone is on this list is already enough to protect.
create table staff_directory_left_out (
  person   uuid primary key references people(id) on delete cascade,
  by_      uuid references people(id) deferrable,
  at       timestamptz not null default now()
);
select _org_table('staff_contacts');
select _org_table('staff_directory_left_out');
revoke all on staff_contacts, staff_directory_left_out from anon, authenticated;   -- read through staff_directory()

insert into authority_rules (org_id, action, role_min, department, note)
select o.id, r.a, r.m, r.d, r.n from organizations o cross join (values
  ('employee.directory.edit', 'Specialist', 'human_resources', 'Keep work phones and rooms in the directory'),
  ('employee.directory.edit', 'Specialist', 'technology', 'Keep work phones and rooms in the directory'),
  ('employee.directory.leave_out', 'Specialist', 'human_resources', 'Leave a person out of the directory, or put them back'),
  ('technology.link.manage', 'Manager', 'technology', 'Keep the links to the district''s other systems')) r(a, m, d, n)
where exists (select 1 from org_units u where u.org_id = o.id and u.id = r.d)
  and not exists (select 1 from authority_rules x where x.org_id = o.id and x.action = r.a and x.department = r.d);

create function _directory_editor() returns text      -- the department this person keeps phones and rooms for, or null
language sql stable security definer set search_path = public as $$
  select case when current_person_id() is null then null
              when check_authority(current_person_id(), 'employee.directory.edit', 'human_resources') is null then 'human_resources'
              when check_authority(current_person_id(), 'employee.directory.edit', 'technology') is null then 'technology' end
$$;

-- The departments and campuses a person belongs to: their roles, and the position they hold
create function _person_units(p_person uuid) returns text[]
language sql stable security definer set search_path = public as $$
  select coalesce(array_agg(distinct x), '{}') from (
    select a.department_id x from role_assignments a where a.person_id = p_person and assignment_active(a)
    union select p.department_id from position_assignments h join positions p on p.id = h.position where h.person = p_person and h.ends is null and p.department_id is not null
    union select u.id from position_assignments h join positions p on p.id = h.position join org_units u on u.kind = 'campus' and u.location = p.campus where h.person = p_person and h.ends is null) y
$$;

create function staff_directory(p_words text default null, p_unit text default null, p_from int default 0) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id(); words text[]; hr boolean; n int; rows jsonb;
begin
  if me is null or coalesce(current_level(), 0) not between 1 and 5 or _campus_app_is_sub() then
    return jsonb_build_object('allowed', false, 'reason', 'The directory is for district employees. Sign in with your own staff account.'); end if;
  hr := check_authority(me, 'employee.directory.leave_out', 'human_resources') is null;
  words := array_remove(regexp_split_to_array(lower(left(trim(coalesce(p_words, '')), 100)), '[\s,]+'), '');
  with listed as materialized (
    select p.id, regexp_replace(p.full_name, ' \((synthetic|demo)\)$', '') as name, p.title, p.email
      from people p
     where p.active and p.level between 1 and 5 and p.belongs_to is null
       and not exists (select 1 from staff_directory_left_out x where x.person = p.id)
       and not exists (select 1 from staff_departures d where d.person = p.id and d.status in ('Planned', 'Ended') and d.ends_at <= now())
       -- A substitute is reached through Sub jobs, by the office that needs one
       and not (exists (select 1 from role_assignments a join roles r on r.name = a.role where a.person_id = p.id and assignment_active(a) and r.base = 'Substitute')
                and not exists (select 1 from role_assignments a join roles r on r.name = a.role where a.person_id = p.id and assignment_active(a) and r.base <> 'Substitute'))),
  at_ as (
    select a.person_id as person, a.department_id as unit from role_assignments a where assignment_active(a)
    union select h.person, p.department_id from position_assignments h join positions p on p.id = h.position where h.ends is null and p.department_id is not null
    union select h.person, u.id from position_assignments h join positions p on p.id = h.position join org_units u on u.kind = 'campus' and u.location = p.campus where h.ends is null
    union select u.head_person, u.id from org_units u where u.kind = 'chief' and u.head_person is not null),
  where_ as (select a.person, array_agg(distinct a.unit) units, array_agg(distinct u.name order by u.name) names from at_ a join org_units u on u.id = a.unit group by a.person),
  hit as (
    select l.*, w.units, coalesce(w.names, '{}') names from listed l left join where_ w on w.person = l.id
     where (p_unit is null or p_unit = any (w.units))
       and not exists (select 1 from unnest(words) t where position(t in lower(concat_ws(' ', l.name, l.title, l.email, array_to_string(w.names, ' ')))) = 0))
  select (select count(*) from hit),
         (select coalesce(jsonb_agg(jsonb_build_object('id', x.id, 'name', x.name, 'title', coalesce(x.title, ''), 'where', to_jsonb(x.names), 'email', x.email,
                    'phone', c.work_phone, 'extension', c.extension, 'room', c.room) order by lower(x.name), x.id), '[]')
            from (select * from hit order by lower(name), id offset greatest(coalesce(p_from, 0), 0) limit 50) x left join staff_contacts c on c.person = x.id)
    into n, rows;
  return jsonb_build_object('allowed', true, 'count', n, 'from', greatest(coalesce(p_from, 0), 0), 'people', rows,
    'units', case when coalesce(p_from, 0) = 0 then (select coalesce(jsonb_agg(jsonb_build_object('id', u.id, 'name', u.name, 'kind', u.kind) order by u.kind, u.name), '[]') from org_units u where u.kind in ('department', 'campus')) end,
    'may_edit', _directory_editor() is not null, 'may_leave_out', hr,
    'im_left_out', exists (select 1 from staff_directory_left_out where person = me),
    'left_out', case when hr then (select coalesce(jsonb_agg(jsonb_build_object('id', p.id, 'name', p.full_name, 'title', coalesce(p.title, '')) order by p.full_name), '[]')
                                     from staff_directory_left_out x join people p on p.id = x.person where p.active) end);
end $$;

create function save_staff_contact(p_person uuid, p_phone text, p_extension text, p_room text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb; why text; ph text := nullif(trim(p_phone), ''); ex text := nullif(trim(p_extension), ''); rm text := nullif(trim(p_room), '');
begin
  a := authorize('employee.directory.edit', coalesce(_directory_editor(), 'human_resources'));
  if not (a ->> 'allowed')::boolean then return a || jsonb_build_object('reason', 'Human Resources and Technology keep work phones and rooms.'); end if;
  if not exists (select 1 from people where id = p_person and active and level between 1 and 5) or exists (select 1 from staff_directory_left_out where person = p_person) then why := 'That person isn''t in the directory.';
  elsif ph is not null and (ph !~ '^[0-9+(). -]{7,25}$' or length(regexp_replace(ph, '\D', '', 'g')) not between 7 and 15) then why := 'Enter the work phone with its area code, digits only or like (555) 555-0100.';
  elsif ex is not null and ex !~ '^[0-9]{1,10}$' then why := 'An extension is digits only.';
  elsif length(coalesce(rm, '')) > 80 then why := 'Keep the room or office under 80 letters.'; end if;
  if why is not null then return refuse('employee.directory.edit', why, p_person::text); end if;
  insert into staff_contacts (person, work_phone, extension, room, updated_by) values (p_person, ph, ex, rm, current_person_id())
    on conflict (person) do update set work_phone = excluded.work_phone, extension = excluded.extension, room = excluded.room, updated_by = excluded.updated_by, updated_at = now();
  return a;
end $$;

create function leave_out_of_directory(p_person uuid, p_out boolean) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb;
begin
  a := authorize('employee.directory.leave_out', 'human_resources');
  if not (a ->> 'allowed')::boolean then return a || jsonb_build_object('reason', 'Human Resources decides who is left out of the directory.'); end if;
  if not exists (select 1 from people where id = p_person and level between 1 and 5) then return refuse('employee.directory.leave_out', 'Choose a person on staff.', null); end if;
  if coalesce(p_out, true) then
    insert into staff_directory_left_out (person, by_) values (p_person, current_person_id()) on conflict do nothing;
  else
    delete from staff_directory_left_out where person = p_person;
  end if;
  perform write_audit('employee.directory.leave_out', 'Allowed', case when coalesce(p_out, true) then 'left out ' else 'put back ' end || p_person);
  return a || jsonb_build_object('left_out', coalesce(p_out, true));
end $$;

-- ================================================================== 2. links to other systems
create table district_links (
  id           uuid primary key default gen_random_uuid(),
  name         text not null check (length(name) between 2 and 60),
  address      text not null check (address ~* '^https://'),
  about        text check (length(about) <= 160),
  departments  text[] not null default '{}',   -- org unit ids. An empty list asks for nothing;
  campuses     text[] not null default '{}',   -- a list that is filled has to match, and each of them has to
  jobs         text[] not null default '{}',   -- job titles
  sort         int not null default 100,
  active       boolean not null default true,
  saved_by     uuid references people(id) deferrable,
  saved_at     timestamptz not null default now()
);
select _org_table('district_links');
create unique index district_links_name on district_links (org_id, lower(name));
revoke all on district_links from anon, authenticated;   -- read through my_links() and links_kept()

create function my_links() returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id(); units text[]; jobs_ text[];
begin
  if me is null or coalesce(current_level(), 0) not between 1 and 5 then return '[]'; end if;
  units := _person_units(me);
  select array_agg(distinct lower(j)) into jobs_ from (
    select a.role j from role_assignments a where a.person_id = me and assignment_active(a)
    union select r.base from role_assignments a join roles r on r.name = a.role where a.person_id = me and assignment_active(a)
    union select p.title from position_assignments h join positions p on p.id = h.position where h.person = me and h.ends is null
    union select title from people where id = me) x where j is not null;
  return (select coalesce(jsonb_agg(jsonb_build_object('id', l.id, 'name', l.name, 'address', l.address, 'about', coalesce(l.about, ''),
                    'host', substring(lower(l.address) from '^https://([^/:?#]+)')) order by l.sort, lower(l.name)), '[]')
            from district_links l where l.active
             and (l.departments = '{}' or l.departments && units) and (l.campuses = '{}' or l.campuses && units)
             and (l.jobs = '{}' or exists (select 1 from unnest(l.jobs) j where lower(j) = any (jobs_))));
end $$;

create function links_kept() returns jsonb
language plpgsql stable security definer set search_path = public as $$
begin
  if current_person_id() is null or (check_authority(current_person_id(), 'technology.link.manage', 'technology') is not null and not coalesce(reads_all(), false)) then
    return jsonb_build_object('allowed', false, 'reason', 'A manager in Technology keeps these links.'); end if;
  return jsonb_build_object('allowed', true, 'may_edit', check_authority(current_person_id(), 'technology.link.manage', 'technology') is null,
    'links', (select coalesce(jsonb_agg(jsonb_build_object('id', l.id, 'name', l.name, 'address', l.address, 'about', coalesce(l.about, ''), 'departments', to_jsonb(l.departments), 'campuses', to_jsonb(l.campuses),
                  'jobs', to_jsonb(l.jobs), 'sort', l.sort, 'active', l.active, 'saved_by', p.full_name, 'saved_at', l.saved_at,
                  'who', coalesce(nullif(concat_ws('; ', (select string_agg(u.name, ' or ' order by u.name) from org_units u where u.id = any (l.departments)),
                                                         (select string_agg(u.name, ' or ' order by u.name) from org_units u where u.id = any (l.campuses)), nullif(array_to_string(l.jobs, ' or '), '')), ''), 'All staff')) order by l.active desc, l.sort, lower(l.name)), '[]')
                from district_links l left join people p on p.id = l.saved_by),
    'departments', (select coalesce(jsonb_agg(jsonb_build_object('id', u.id, 'name', u.name) order by u.name), '[]') from org_units u where u.kind = 'department'),
    'campuses', (select coalesce(jsonb_agg(jsonb_build_object('id', u.id, 'name', u.name) order by u.name), '[]') from org_units u where u.kind = 'campus'),
    'jobs', (select coalesce(jsonb_agg(r.name order by r.name), '[]') from roles r));
end $$;

create function save_link(p_id uuid, p_name text, p_address text, p_about text default null, p_departments text[] default '{}', p_campuses text[] default '{}', p_jobs text[] default '{}', p_sort int default 100, p_active boolean default true)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; why text; nm text := trim(p_name); id_ uuid; bad text;
begin
  a := authorize('technology.link.manage', 'technology');
  if not (a ->> 'allowed')::boolean then return a || jsonb_build_object('reason', 'A manager in Technology keeps these links.'); end if;
  if length(coalesce(nm, '')) not between 2 and 60 then why := 'Give the link a name of 2 to 60 letters.';
  else why := _https_problem(p_address); end if;
  if why is null and length(coalesce(p_about, '')) > 160 then why := 'Keep the description under 160 letters.'; end if;
  if why is null then
    select x into bad from unnest(coalesce(p_departments, '{}')) x where not exists (select 1 from org_units u where u.id = x and u.kind = 'department') limit 1;
    if bad is not null then why := format('There is no department "%s".', bad); end if;
    select x into bad from unnest(coalesce(p_campuses, '{}')) x where why is null and not exists (select 1 from org_units u where u.id = x and u.kind = 'campus') limit 1;
    if why is null and bad is not null then why := format('There is no campus "%s".', bad); end if;
  end if;
  if why is null and exists (select 1 from district_links l where lower(l.name) = lower(nm) and l.id is distinct from p_id) then why := format('There is already a link named %s.', nm); end if;
  if why is null and p_id is not null and not exists (select 1 from district_links where id = p_id) then why := 'That link isn''t on the list any more.'; end if;
  if why is not null then return refuse('technology.link.manage', why, nm); end if;
  if p_id is null then
    insert into district_links (name, address, about, departments, campuses, jobs, sort, active, saved_by)
      values (nm, trim(p_address), nullif(trim(p_about), ''), coalesce(p_departments, '{}'), coalesce(p_campuses, '{}'), coalesce(p_jobs, '{}'), coalesce(p_sort, 100), coalesce(p_active, true), current_person_id()) returning id into id_;
  else
    update district_links set name = nm, address = trim(p_address), about = nullif(trim(p_about), ''), departments = coalesce(p_departments, '{}'), campuses = coalesce(p_campuses, '{}'), jobs = coalesce(p_jobs, '{}'),
      sort = coalesce(p_sort, 100), active = coalesce(p_active, true), saved_by = current_person_id(), saved_at = now() where id = p_id returning id into id_;
  end if;
  perform write_audit('technology.link.manage', 'Allowed', nm || ' ' || trim(p_address) || case when p_active then '' else ' (off)' end);
  return a || jsonb_build_object('id', id_);
end $$;

-- ================================================================== 3. sheets
-- "Purchasing; Payroll" as org unit ids, by id, name or (for a campus) its key
create function _units_named(p_list text, p_kind text) returns text[] language plpgsql stable security definer set search_path = public as $$
declare w text; id_ text; out_ text[] := '{}';
begin
  for w in select trim(x) from unnest(string_to_array(coalesce(p_list, ''), ';')) x where trim(x) <> '' loop
    select u.id into id_ from org_units u left join records r on r.id = u.location
     where u.kind = p_kind and (u.id = w or lower(u.name) = lower(w) or (p_kind = 'campus' and lower(r.key) = lower(w))) limit 1;
    if id_ is null then raise exception 'There is no % "%".', p_kind, w; end if;
    out_ := out_ || id_;
  end loop;
  return out_;
end $$;

do $do$ begin
  perform pg_temp.swap('_import_row(text,jsonb)', $x$  when 'employees' then$x$, $x$  when 'staff_guides' then return _load_guide(r);
  when 'staff_contacts' then
    v := (select id from people where active and level between 1 and 5 and lower(email) = lower(_cell(r,'email')));
    if v is null then raise exception 'There is no one on staff with the email %.', _cell(r,'email'); end if;
    perform _ok(save_staff_contact(v, _cell(r,'work_phone'), _cell(r,'extension'), _cell(r,'room')));
    return 'Work phone and place for ' || _cell(r,'email');
  when 'district_links' then
    perform _ok(save_link((select l.id from district_links l where lower(l.name) = lower(_cell(r,'name'))), _cell(r,'name'), _cell(r,'address'), _cell(r,'about'),
      _units_named(_cell(r,'departments'), 'department'), _units_named(_cell(r,'campuses'), 'campus'),
      (select coalesce(array_agg(trim(x)), '{}') from unnest(string_to_array(coalesce(_cell(r,'jobs'), ''), ';')) x where trim(x) <> ''),
      coalesce(_cell(r,'order')::int, 100), coalesce(lower(_cell(r,'in_use')), 'yes') not in ('no', 'false', 'n')));
    return 'Link ' || _cell(r,'name');
  when 'employees' then$x$);
end $do$;

insert into import_kinds (kind, title, description, who, columns, sort) values
  ('staff_guides', 'How-to guides', 'How-to guides staff can search. Every guide waits until a second person in the department approves it. The same department and title is the same guide: a changed row becomes its next version, and a row already on file is left alone.', 'Anyone in the department; a second person in it approves', '[{"name": "department", "required": true, "type": "department or campus", "help": "Its name or short id.", "example": "Information Technology"}, {"name": "title", "required": true, "type": "text", "help": "The way someone would ask for it, up to 120 letters.", "example": "Connect a laptop to a classroom projector"}, {"name": "steps", "required": true, "type": "text", "help": "Plain text, a step to a line. In a CSV, a | also starts a new line.", "example": "1. Plug in the HDMI cable.|2. Press the Windows key and P.|3. Choose Duplicate."}, {"name": "other_names", "required": false, "type": "text", "help": "Other words people use for it, with commas between.", "example": "screen, display, HDMI, board"}, {"name": "link", "required": false, "type": "https address", "help": "A video or a longer page.", "example": ""}]'::jsonb, 96),
  ('staff_contacts', 'Work phones and rooms', 'What the staff directory shows beside a person''s work email. Work numbers only: never a home or personal phone, or a home address. A row replaces what is on file for that person, and a blank cell clears it.', 'Human Resources or Technology (Specialist and above)', '[{"name": "email", "required": true, "type": "email", "help": "Their work email, as on Staff and accounts.", "example": "dana.reyes@district.example"}, {"name": "work_phone", "required": false, "type": "phone", "help": "With the area code.", "example": "(555) 555-0100"}, {"name": "extension", "required": false, "type": "digits", "help": "", "example": "4410"}, {"name": "room", "required": false, "type": "text", "help": "Room or office, up to 80 letters.", "example": "Front office"}]'::jsonb, 97),
  ('district_links', 'Links to other systems', 'Links to the district''s other systems, shown on the App''s home. Leave departments, campuses and jobs blank for everyone. Each one filled in has to match. The same name is the same link.', 'Technology (Manager and above)', '[{"name": "name", "required": true, "type": "text", "help": "What staff call it.", "example": "Library catalog"}, {"name": "address", "required": true, "type": "https address", "help": "The page staff start on. https only.", "example": "https://library.district.example/"}, {"name": "about", "required": false, "type": "text", "help": "A few words, up to 160 letters.", "example": "Find and hold books"}, {"name": "departments", "required": false, "type": "departments, with ; between", "help": "Names or short ids.", "example": ""}, {"name": "campuses", "required": false, "type": "campuses, with ; between", "help": "Names, short ids or location keys.", "example": "RBE; LMS"}, {"name": "jobs", "required": false, "type": "job titles, with ; between", "help": "As on Job titles.", "example": "Teacher"}, {"name": "order", "required": false, "type": "number", "help": "Low numbers come first. Blank means 100.", "example": "10"}, {"name": "in_use", "required": false, "type": "Yes | No", "help": "Blank means Yes.", "example": "Yes"}]'::jsonb, 98)
on conflict (kind) do update set title = excluded.title, description = excluded.description, who = excluded.who, columns = excluded.columns, sort = excluded.sort;
update import_kinds set in_pieces = true where kind in ('staff_guides', 'staff_contacts', 'district_links');
insert into app_stack_imports (stack, kind) values
  ('technology', 'staff_guides'),
  ('technology', 'district_links'),
  ('hr', 'staff_contacts')
on conflict do nothing;

-- ================================================================== 4. the screens
insert into app_menu_screens (stack, screen, needs) values
  ('campus', 'My tickets', array[]::text[]),
  ('campus', 'How-to guides', array[]::text[]),
  ('campus', 'Directory', array[]::text[]),
  ('technology', 'Links', array['part:manager']::text[]);
do $do$ begin
  perform pg_temp.swap('_campus_app_may(text,text)', $x$if p_screen in ('My day', 'My HR', 'Absences') then return true; end if;$x$,
    $x$if p_screen in ('My day', 'My HR', 'Absences', 'My tickets', 'How-to guides', 'Directory') then return true; end if;$x$);
end $do$;
select _register_app_screen('campus', 'My tickets', 'Employee', 'My tickets', 'ticket', '_campus_app_may(text,text)', 36);
select _register_app_screen('campus', 'How-to guides', 'Employee', 'How-to guides', 'questionmark.circle', '_campus_app_may(text,text)', 37);
select _register_app_screen('campus', 'Directory', 'Employee', 'Directory', 'person.crop.rectangle.stack', '_campus_app_may(text,text)', 38);
select _register_app_screen('technology', 'Links', 'Technology', 'Links to other systems', 'link', '_app_menu_may(text,text)', 115);

revoke all on function _directory_editor(), _person_units(uuid), _units_named(text, text) from public, anon, authenticated;
revoke all on function staff_directory(text, text, int), save_staff_contact(uuid, text, text, text), leave_out_of_directory(uuid, boolean), my_links(), links_kept(),
  save_link(uuid, text, text, text, text[], text[], text[], int, boolean) from public, anon;
grant execute on function staff_directory(text, text, int), save_staff_contact(uuid, text, text, text), leave_out_of_directory(uuid, boolean), my_links(), links_kept(),
  save_link(uuid, text, text, text, text[], text[], text[], int, boolean) to authenticated;

select _hand_functions_to_app();
