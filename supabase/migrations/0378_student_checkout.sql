-- 0378: devices, books and materials checked out to students (docs/work-orders/2026-12-23-student-checkout.md).
-- Module `technology`, shared by the Information Technology Stack and the campus office.
--
-- What was wrong, each reproduced on a copy of the demo before this file:
--   - a device's "assigned to" is typed text (save_device), so nothing ties a device to a student;
--   - there was no book, no copy and no stock by campus, so nothing could be handed out or taken back;
--   - withdraw_student ended an enrollment and nobody was told what the student still had;
--   - nothing counted what is really on the shelf.
--
-- One engine for devices and books. Technology does it for the campuses named for each person; the campus office does it for
-- its own (student_campus_scope). A student's name comes only from these server functions, and only for those campuses.
-- A name in Technology's hands is a new thing here, so nobody in Technology sees one until someone else names their campuses.
-- A student who leaves (student.enrollment.ended) gets a return list and the campus a to-do; no name is in either notice.
-- A yearly count compares what was scanned with what is on the list. It changes no record; a second person closes it.
-- Lost or damaged is written down with an amount from the district's own price list. Nothing is charged: family fees are a
-- separate gap, and technology.item.lost and technology.item.damaged are there for it to read.
-- Not here, on purpose: what a district may charge a family, when it may hold a record, and a signed agreement. UNVERIFIED —
-- LEGAL REVIEW REQUIRED.

create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text, p_times int default 1) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> p_times then raise exception '0378: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;

insert into capabilities (key, app_id, area, label, description, sensitive, sort, record_class) values
  ('technology.checkout.manage', 'technology', 'Equipment', 'Check devices and books out to students', 'Check items out and in, record a loss and count, at the campuses named for the person. It shows the names of students at those campuses. With no campus named, it shows none.', true, 60, 'student'),
  ('technology.checkout.setup', 'technology', 'Equipment', 'Keep book titles, prices and campuses for check-out', 'Keep the list of books and materials, the price list, and which campuses each person in Technology covers. Nobody names their own campuses.', false, 61, null),
  ('sis.checkout.manage', 'student_records', 'Devices and books', 'Check devices and books out to students', 'Check items out and in, record a loss and count, at your own campuses.', true, 95, 'student')
on conflict (key) do nothing;
insert into sis_role_defaults (base, capability)
  select b, 'sis.checkout.manage' from unnest(array['Administrative Assistant', 'Attendance Clerk', 'Assistant Principal', 'Principal', 'Specialist', 'Manager', 'Assistant Director', 'Director']) b on conflict do nothing;
select _sis_setup(id) from organizations;
select set_config('k12.org', '', false);
insert into role_capabilities (org_id, base, capability)
  select o.id, b, c from organizations o, (values ('Specialist', 'technology.checkout.manage'), ('Manager', 'technology.checkout.manage'), ('Assistant Director', 'technology.checkout.manage'), ('Director', 'technology.checkout.manage'),
    ('Manager', 'technology.checkout.setup'), ('Assistant Director', 'technology.checkout.setup'), ('Director', 'technology.checkout.setup')) v(b, c) on conflict do nothing;
insert into settings (org_id, key, value, basis, category, label, description, value_type, owner)
select o.id, v.key, v.value::jsonb, 'District choice.', 'Technology', v.label, v.said, v.kind, 'department:technology'
  from organizations o, (values
    ('checkout_accessories', '["Charger", "Case"]', 'What goes out with a device', 'Shown as boxes to tick when a device goes out and comes back.', 'list'),
    ('checkout_family_view', 'true', 'Families see what their student has', 'In the family portal: each device, book and material checked out to their student, and when it is due.', 'boolean')) v(key, value, label, said, kind)
on conflict do nothing;

-- ================================================================== tables
create table material_titles (
  id uuid primary key default gen_random_uuid(), code text not null check (trim(code) <> '' and length(code) <= 60), name text not null check (trim(name) <> ''),
  kind text not null default 'Book' check (kind in ('Book', 'Material')), numbered boolean not null default false, active boolean not null default true,
  created_by uuid references people(id), created_at timestamptz not null default now()
);
comment on column material_titles.numbered is 'True: each copy has its own tag. False: each campus keeps a count.';
create table material_stock (title uuid not null references material_titles(id), campus uuid not null references records(id), qty int not null check (qty between 0 and 100000), set_by uuid references people(id), set_at timestamptz not null default now());
create table material_copies (
  id uuid primary key default gen_random_uuid(), title uuid not null references material_titles(id), campus uuid not null references records(id), tag text not null check (trim(tag) <> '' and length(tag) <= 120),
  status text not null default 'In service' check (status in ('In service', 'Lost', 'Retired')), added_by uuid references people(id), added_at timestamptz not null default now()
);
create table checkout_prices (
  id uuid primary key default gen_random_uuid(), label text not null check (trim(label) <> ''), title uuid references material_titles(id), amount numeric(10, 2) not null check (amount between 0 and 100000),
  active boolean not null default true, set_by uuid references people(id), set_at timestamptz not null default now()
);
create table checkout_campuses (person uuid not null references people(id), campus uuid not null references records(id), named_by uuid references people(id), named_at timestamptz not null default now());
create table checkouts (
  id uuid primary key default gen_random_uuid(), student uuid not null references students(id), campus uuid not null references records(id),
  device uuid references records(id), copy uuid references material_copies(id), title uuid references material_titles(id), qty int not null default 1 check (qty between 1 and 1000),
  accessories text[] not null default '{}', condition_out text not null default 'Good' check (condition_out in ('New', 'Good', 'Worn', 'Damaged')), out_on date not null, out_by uuid references people(id), due_on date,
  closed_on date, closed_by uuid references people(id), closed_as text check (closed_as in ('Returned', 'Lost')), condition_in text check (condition_in in ('New', 'Good', 'Worn', 'Damaged')), not_back text[] not null default '{}',
  check (num_nonnulls(device, copy, title) = 1), check ((closed_on is null) = (closed_as is null)), check (qty = 1 or title is not null)
);
comment on table checkouts is 'One item, or a number of one title, with one student. There is no free text, so no note about a student is kept here.';
create table checkout_losses (
  id uuid primary key default gen_random_uuid(), checkout uuid not null references checkouts(id), student uuid not null references students(id), campus uuid not null references records(id),
  kind text not null check (kind in ('Lost', 'Damaged')), price uuid references checkout_prices(id), label text, amount numeric(10, 2), status text not null default 'Recorded' check (status in ('Recorded', 'Taken back')),
  recorded_by uuid references people(id), recorded_at timestamptz not null default now(), taken_back_by uuid references people(id), taken_back_at timestamptz
);
comment on column checkout_losses.amount is 'Proposed, from the district''s own price list on the day it was recorded. Nothing is charged here (0378).';
create table checkout_returns (id uuid primary key default gen_random_uuid(), student uuid not null references students(id), campus uuid not null references records(id), left_on date not null, made_at timestamptz not null default now(), closed_at timestamptz, closed_how text);
create table checkout_counts (
  id uuid primary key default gen_random_uuid(), campus uuid not null references records(id), kind text not null check (kind in ('Devices', 'Books and materials')), status text not null default 'Open' check (status in ('Open', 'Closed')),
  started_by uuid references people(id), started_at timestamptz not null default now(), closed_by uuid references people(id), closed_at timestamptz, check (closed_by is null or closed_by <> started_by)
);
create table checkout_count_lines (
  id uuid primary key default gen_random_uuid(), count_id uuid not null references checkout_counts(id) on delete cascade, code text not null, device uuid references records(id), copy uuid references material_copies(id), title uuid references material_titles(id),
  name text, seen boolean not null default true, qty int not null default 1 check (qty between 0 and 100000), expected int, result text, by_person uuid references people(id), at timestamptz not null default now()
);
select _org_table(t) from unnest(array['material_titles', 'material_stock', 'material_copies', 'checkout_prices', 'checkout_campuses', 'checkouts', 'checkout_losses', 'checkout_returns', 'checkout_counts', 'checkout_count_lines']::regclass[]) t;
select _legal_hold_guard_on(t) from unnest(array['material_titles', 'material_stock', 'material_copies', 'checkouts', 'checkout_losses', 'checkout_returns', 'checkout_counts', 'checkout_count_lines']::regclass[]) t;
alter table material_stock add primary key (org_id, title, campus);
alter table checkout_campuses add primary key (org_id, person, campus);
create unique index material_titles_code on material_titles (org_id, lower(code));
create unique index material_copies_tag on material_copies (org_id, lower(tag));
create index material_copies_campus on material_copies (campus, title);
create unique index checkouts_device_out on checkouts (org_id, device) where closed_on is null and device is not null;
create unique index checkouts_copy_out on checkouts (org_id, copy) where closed_on is null and copy is not null;
create index checkouts_student on checkouts (student, closed_on);
create index checkouts_title_out on checkouts (campus, title) where closed_on is null and title is not null;
create unique index checkout_losses_one on checkout_losses (org_id, checkout, kind) where status = 'Recorded';
create index checkout_losses_campus on checkout_losses (campus, recorded_at desc);
create unique index checkout_returns_open on checkout_returns (org_id, student) where closed_at is null;
create unique index checkout_counts_open on checkout_counts (org_id, campus, kind) where status = 'Open';
create unique index checkout_count_lines_code on checkout_count_lines (org_id, count_id, lower(code));
create index records_device_serial on records (org_id, lower(data ->> 'serial')) where kind = 'device';
revoke all on material_titles, material_stock, material_copies, checkout_prices, checkout_campuses, checkouts, checkout_losses, checkout_returns, checkout_counts, checkout_count_lines from anon, authenticated;   -- read through the functions below
insert into sis_fields (tbl, col, class, label, mask) values
  ('checkouts', 'device', 'education', 'Device checked out to the student', 'none'), ('checkouts', 'copy', 'education', 'Book checked out to the student', 'none'), ('checkouts', 'title', 'education', 'Material checked out to the student', 'none'),
  ('checkout_losses', 'amount', 'education', 'Proposed amount for a lost or damaged item', 'none')
on conflict do nothing;

-- ================================================================== who may
-- The campuses whose students a person may see here. The campus office: the ones Student Records already gives them.
-- Technology: only the ones someone else named for them.
create function _checkout_scope(p_person uuid) returns uuid[] language sql stable security definer set search_path = public as $$
  select coalesce(array_agg(distinct c), '{}') from (
    select unnest(student_campus_scope(p_person)) c where has_capability(p_person, 'sis.checkout.manage')
    union select campus from checkout_campuses where person = p_person and has_capability(p_person, 'technology.checkout.manage')) x
$$;
create function _checkout_ok(p_campus uuid) returns boolean language sql stable security definer set search_path = public as $$
  select coalesce(p_campus = any (_checkout_scope(current_person_id())), false) $$;
-- The title list and the prices are one list for the district: Technology's managers, or whoever covers every campus.
create function _checkout_setup_ok() returns boolean language sql stable security definer set search_path = public as $$
  select coalesce(has_capability(current_person_id(), 'technology.checkout.setup') or (has_capability(current_person_id(), 'sis.checkout.manage')
    and exists (select 1 from org_units where kind = 'campus' and location is not null)
    and not exists (select 1 from org_units u where u.kind = 'campus' and u.location is not null and not u.location = any (student_campus_scope(current_person_id())))), false) $$;
create function _checkout_campus_name(p uuid) returns text language sql stable security definer set search_path = public as $$
  select coalesce((select u.name from org_units u where u.kind = 'campus' and u.location = p order by u.id limit 1), (select name from records where id = p)) $$;

-- ================================================================== items
-- What a tag, a serial number or a title code is
create function _checkout_find(p_code text) returns table (what text, id uuid, code text, name text, kind text, campus uuid, status text)
language plpgsql stable security definer set search_path = public as $$
declare c text := btrim(coalesce(p_code, ''));
begin
  if c = '' or length(c) > 120 then return; end if;
  return query select 'Device', r.id, r.key, r.name, coalesce(r.data ->> 'category', 'Device'), (select l.id from records l where l.kind = 'location' and l.key = r.data ->> 'location'), coalesce(r.data ->> 'status', 'In service')
    from records r where r.kind = 'device' and r.key in (c, upper(c), lower(c)) order by (r.key = c) desc limit 1;
  if found then return; end if;
  return query select 'Copy', m.id, m.tag, t.name, t.kind, m.campus, m.status from material_copies m join material_titles t on t.id = m.title where lower(m.tag) = lower(c);
  if found then return; end if;
  return query select 'Title', t.id, t.code, t.name, t.kind, null::uuid, case when t.active then 'In service' else 'Retired' end from material_titles t where lower(t.code) = lower(c) and not t.numbered;
  if found then return; end if;
  return query select 'Device', r.id, r.key, r.name, coalesce(r.data ->> 'category', 'Device'), (select l.id from records l where l.kind = 'location' and l.key = r.data ->> 'location'), coalesce(r.data ->> 'status', 'In service')
    from records r where r.kind = 'device' and lower(r.data ->> 'serial') = lower(c) limit 1;
end $$;
create function _checkout_json(c checkouts) returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('id', c.id, 'what', case when c.device is not null then 'Device' else coalesce(t.kind, 'Book') end, 'code', coalesce(d.key, m.tag, t.code), 'name', coalesce(d.name, t.name), 'qty', c.qty,
    'accessories', to_jsonb(c.accessories), 'condition_out', c.condition_out, 'out_on', c.out_on, 'due_on', c.due_on, 'overdue', c.closed_on is null and c.due_on < _access_today(),
    'closed_on', c.closed_on, 'closed_as', c.closed_as, 'condition_in', c.condition_in, 'not_back', to_jsonb(c.not_back),
    'losses', (select coalesce(jsonb_agg(jsonb_build_object('id', l.id, 'kind', l.kind, 'label', l.label, 'amount', l.amount, 'on', (l.recorded_at at time zone _tz())::date) order by l.recorded_at), '[]') from checkout_losses l where l.checkout = c.id and l.status = 'Recorded'))
  from (select 1) one left join records d on d.id = c.device left join material_copies m on m.id = c.copy left join material_titles t on t.id = coalesce(c.title, m.title)
$$;
create function _checkout_list_done(p_student uuid, p_how text) returns void language sql security definer set search_path = public as $$
  update checkout_returns set closed_at = now(), closed_how = p_how where student = p_student and closed_at is null and not exists (select 1 from checkouts c where c.student = p_student and c.closed_on is null) $$;

-- Hand items out. Each line is one item for one student; a line that can't go says why and the others still go.
create function check_out(p_campus uuid, p_lines jsonb, p_due date default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); l jsonb; s students; i record; why text; n int; have int; held checkouts; out_ jsonb := '[]'; done int := 0; cid uuid; list text[]; cond text;
begin
  if not _checkout_ok(p_campus) then return refuse('technology.checkout.out', 'Checking items out at that campus isn''t part of your role. Technology staff need the campus named for them first.', p_campus::text); end if;
  if jsonb_typeof(p_lines) is distinct from 'array' or jsonb_array_length(p_lines) not between 1 and 200 then return jsonb_build_object('allowed', false, 'reason', 'Scan between 1 and 200 items at a time.'); end if;
  if p_due < _access_today() then return jsonb_build_object('allowed', false, 'reason', 'The due date can''t be in the past.'); end if;
  list := array(select jsonb_array_elements_text(coalesce(_setting('checkout_accessories'), '[]')));
  for l in select * from jsonb_array_elements(p_lines) loop
    why := null; i := null; s := null; held := null; n := 1; cond := coalesce(nullif(l ->> 'condition', ''), 'Good');
    select * into s from students where campus = p_campus and status = 'enrolled' and (id::text = l ->> 'student' or lower(local_id) = lower(btrim(l ->> 'student')));
    select * into i from _checkout_find(l ->> 'code');
    if coalesce(l ->> 'qty', '1') ~ '^\d{1,4}$' then n := coalesce(l ->> 'qty', '1')::int; else n := 0; end if;
    if s.id is null then why := 'No student enrolled at this campus has that number.';
    elsif i.id is null then why := 'That tag isn''t on the list of devices, books or materials.';
    elsif cond not in ('New', 'Good', 'Worn', 'Damaged') then why := 'Choose a condition from the list.';
    elsif i.status <> 'In service' then why := format('It is listed as %s. Change that before it goes out.', lower(i.status));
    elsif i.what <> 'Title' and i.campus is distinct from p_campus then why := format('It is on the list at %s, not here.', coalesce(_checkout_campus_name(i.campus), 'no campus'));
    elsif i.what <> 'Title' then
      perform pg_advisory_xact_lock(hashtextextended(i.id::text, 378));
      select * into held from checkouts c where c.closed_on is null and i.id in (c.device, c.copy);
      if held.id is not null then why := case when held.student = s.id then 'This student already has it.' else 'It is checked out to another student. Check it in first.' end; end if;
    elsif n not between 1 and 1000 then why := 'Enter how many, from 1 to 1000.';
    else
      perform pg_advisory_xact_lock(hashtextextended(i.id::text || p_campus::text, 378));
      have := coalesce((select qty from material_stock where title = i.id and campus = p_campus), 0) - coalesce((select sum(qty) from checkouts where title = i.id and campus = p_campus and closed_on is null), 0);
      if n > have then why := format('Only %s left at this campus.', greatest(have, 0)); end if;
    end if;
    if why is null then
      insert into checkouts (student, campus, device, copy, title, qty, accessories, condition_out, out_on, out_by, due_on)
        values (s.id, p_campus, case when i.what = 'Device' then i.id end, case when i.what = 'Copy' then i.id end, case when i.what = 'Title' then i.id end, case when i.what = 'Title' then n else 1 end,
          case when i.what = 'Device' then array(select a from unnest(list) a where coalesce(l -> 'accessories', '[]') ? a) else '{}' end, cond, _access_today(), me, p_due) returning id into cid;
      perform _publish('technology.item.checked_out', jsonb_build_object('checkout', cid, 'student', s.id, 'campus', p_campus, 'what', i.what), null);
      done := done + 1;
    end if;
    out_ := out_ || jsonb_strip_nulls(jsonb_build_object('code', coalesce(i.code, l ->> 'code'), 'name', i.name, 'student', case when s.id is not null then s.first_name || ' ' || s.last_name end, 'ok', why is null, 'reason', why));
  end loop;
  perform write_audit('technology.checkout.out', 'Allowed', format('%s of %s at %s', done, jsonb_array_length(p_lines), p_campus));
  return jsonb_build_object('allowed', true, 'done', done, 'results', out_);
end $$;

-- Take items back: by tag, or by the line on a student's list (a title with no tags needs the line).
create function check_in(p_campus uuid, p_lines jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); l jsonb; i record; c checkouts; why text; out_ jsonb := '[]'; done int := 0; n int; cond text; miss text[]; s students; home uuid; j jsonb;
begin
  if not _checkout_ok(p_campus) then return refuse('technology.checkout.in', 'Checking items in at that campus isn''t part of your role. Technology staff need the campus named for them first.', p_campus::text); end if;
  if jsonb_typeof(p_lines) is distinct from 'array' or jsonb_array_length(p_lines) not between 1 and 200 then return jsonb_build_object('allowed', false, 'reason', 'Scan between 1 and 200 items at a time.'); end if;
  for l in select * from jsonb_array_elements(p_lines) loop
    why := null; c := null; s := null; home := null; miss := '{}'; select * into i from _checkout_find(null); cond := coalesce(nullif(l ->> 'condition', ''), 'Good');
    if nullif(l ->> 'checkout', '') is not null then
      select * into c from checkouts where id::text = l ->> 'checkout' and closed_on is null for update;
      -- By its line only where the person covers the student's campus: the line itself names the student
      if c.id is null or not _checkout_ok((select campus from students where id = c.student)) then c := null; why := 'That is already back, or isn''t yours to take back.'; end if;
    else
      select * into i from _checkout_find(l ->> 'code');
      if i.id is null then why := 'That tag isn''t on the list of devices, books or materials.';
      elsif i.what = 'Title' then why := 'Books with no tag of their own come back from the student''s list.';
      else
        select * into c from checkouts x where x.closed_on is null and i.id in (x.device, x.copy) for update;
        if c.id is null then why := case when i.status = 'Lost' then 'It is listed as lost. Open the loss and choose Found.' else 'It isn''t checked out to anyone.' end; end if;
        home := i.campus;
      end if;
    end if;
    if why is null and cond not in ('New', 'Good', 'Worn', 'Damaged') then why := 'Choose a condition from the list.'; end if;
    n := case when coalesce(l ->> 'qty', '') ~ '^\d{1,4}$' then (l ->> 'qty')::int else c.qty end;
    if why is null and n not between 1 and c.qty then why := format('The student has %s.', c.qty); end if;
    if why is null then
      select * into s from students where id = c.student;
      j := _checkout_json(c);
      if l ? 'accessories' then miss := array(select a from unnest(c.accessories) a where not (l -> 'accessories' ? a)); end if;
      if n < c.qty then
        update checkouts set qty = qty - n where id = c.id;
        insert into checkouts (student, campus, title, qty, condition_out, out_on, out_by, due_on, closed_on, closed_by, closed_as, condition_in) values (c.student, c.campus, c.title, n, c.condition_out, c.out_on, c.out_by, c.due_on, _access_today(), me, 'Returned', cond) returning id into c.id;
      else update checkouts set closed_on = _access_today(), closed_by = me, closed_as = 'Returned', condition_in = cond, not_back = miss where id = c.id; end if;
      perform _publish('technology.item.checked_in', jsonb_build_object('checkout', c.id, 'student', c.student, 'campus', p_campus, 'condition', cond), null);
      perform _checkout_list_done(c.student, 'Everything is back');
      done := done + 1;
    end if;
    out_ := out_ || jsonb_strip_nulls(jsonb_build_object('checkout', c.id, 'code', coalesce(i.code, j ->> 'code', l ->> 'code'), 'name', coalesce(i.name, j ->> 'name'), 'ok', why is null, 'reason', why,
      'student', case when s.id is not null then case when _checkout_ok(s.campus) then s.first_name || ' ' || s.last_name else 'A student at another campus' end end,
      'damaged', case when why is null and cond = 'Damaged' then true end, 'not_back', case when cardinality(miss) > 0 then to_jsonb(miss) end, 'belongs_to', case when why is null and home is distinct from p_campus then _checkout_campus_name(home) end));
    j := null;
  end loop;
  perform write_audit('technology.checkout.in', 'Allowed', format('%s of %s at %s', done, jsonb_array_length(p_lines), p_campus));
  return jsonb_build_object('allowed', true, 'done', done, 'results', out_);
end $$;

-- ================================================================== what the screens read
create function _checkout_rows(p_campus uuid, p_q text, p_limit int) returns jsonb language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(x.j order by x.late desc, x.last_name, x.first_name, x.code), '[]') from (
    select _checkout_json(c) || jsonb_build_object('student', s.id, 'student_name', s.first_name || ' ' || s.last_name, 'student_no', s.local_id, 'grade', s.grade, 'leaving', s.status <> 'enrolled') j,
           coalesce(c.due_on < _access_today(), false) or s.status <> 'enrolled' late, s.last_name, s.first_name, coalesce(d.key, m.tag, t.code) code
      from checkouts c join students s on s.id = c.student left join records d on d.id = c.device left join material_copies m on m.id = c.copy left join material_titles t on t.id = coalesce(c.title, m.title)
     where c.closed_on is null and s.campus = p_campus
       and (p_q is null or s.first_name || ' ' || s.last_name || ' ' || s.local_id || ' ' || coalesce(d.key, m.tag, t.code) || ' ' || coalesce(d.name, t.name) ilike '%' || p_q || '%')
     order by 2 desc, s.last_name, s.first_name, 5 limit p_limit) x
$$;
create function checkout_overview(p_campus uuid default null, p_q text default null) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id(); scope uuid[] := _checkout_scope(me); c uuid; q text := nullif(btrim(coalesce(p_q, '')), ''); setup boolean := _checkout_setup_ok(); today date := _access_today();
begin
  if me is null or not (has_capability(me, 'sis.checkout.manage') or has_capability(me, 'technology.checkout.manage') or setup) then
    return jsonb_build_object('allowed', false, 'reason', 'Check-out is for the campus office and Technology.'); end if;
  if p_campus is not null and not p_campus = any (scope) then return jsonb_build_object('allowed', false, 'reason', 'That campus isn''t one of yours here.'); end if;
  c := coalesce(p_campus, (select x from unnest(scope) x order by _checkout_campus_name(x) limit 1));
  return jsonb_build_object('allowed', true, 'can_setup', setup, 'campus', c, 'campus_name', _checkout_campus_name(c), 'today', today,
    'accessories', coalesce(_setting('checkout_accessories'), '[]'), 'conditions', jsonb_build_array('New', 'Good', 'Worn', 'Damaged'),
    'campuses', (select coalesce(jsonb_agg(jsonb_build_object('id', x, 'name', _checkout_campus_name(x)) order by _checkout_campus_name(x)), '[]') from unnest(scope) x),
    'totals', (select jsonb_build_object('out', count(*), 'students', count(distinct k.student), 'overdue', count(*) filter (where k.due_on < today), 'leaving', count(*) filter (where s.status <> 'enrolled'))
       from checkouts k join students s on s.id = k.student where k.closed_on is null and s.campus = c),
    'items', case when c is null then '[]'::jsonb else _checkout_rows(c, q, 500) end,
    'returns', (select coalesce(jsonb_agg(jsonb_build_object('id', r.id, 'student', s.id, 'name', s.first_name || ' ' || s.last_name, 'grade', s.grade, 'left_on', r.left_on, 'items', (select count(*) from checkouts k where k.student = s.id and k.closed_on is null)) order by r.left_on, s.last_name), '[]')
       from checkout_returns r join students s on s.id = r.student where r.closed_at is null and s.campus = c),
    'losses', (select coalesce(jsonb_agg(to_jsonb(y) order by y.recorded_on desc, y.name), '[]') from (select l.id, l.kind, l.label, l.amount, (l.recorded_at at time zone _tz())::date recorded_on, s.id student, s.first_name || ' ' || s.last_name student_name, j ->> 'code' code, j ->> 'name' as name
       from checkout_losses l join checkouts k on k.id = l.checkout join students s on s.id = l.student, lateral _checkout_json(k) j where l.status = 'Recorded' and s.campus = c order by l.recorded_at desc limit 200) y),
    'prices', (select coalesce(jsonb_agg(jsonb_build_object('id', p.id, 'name', p.label || coalesce(' (' || t.name || ')', ''), 'amount', p.amount) order by p.label), '[]') from checkout_prices p left join material_titles t on t.id = p.title where p.active),
    'classes', (select coalesce(jsonb_agg(jsonb_build_object('id', k.id, 'name', k.name || coalesce(', ' || k.period, '')) order by k.name, k.period), '[]') from classes k where k.campus = c and k.status = 'active' and exists (select 1 from class_enrollments e where e.class = k.id and (e.ends_on is null or e.ends_on >= today))),
    'counts', (select coalesce(jsonb_agg(jsonb_build_object('id', k.id, 'kind', k.kind, 'status', k.status, 'started_on', (k.started_at at time zone _tz())::date, 'started_by', (select full_name from people where id = k.started_by),
         'closed_on', (k.closed_at at time zone _tz())::date, 'closed_by', (select full_name from people where id = k.closed_by), 'scanned', (select count(*) from checkout_count_lines n where n.count_id = k.id and n.seen)) order by k.started_at desc), '[]')
       from (select * from checkout_counts where campus = c order by started_at desc limit 12) k));
end $$;
-- Students to hand something to: a class, or a search by name or number
create function checkout_students(p_campus uuid, p_class uuid default null, p_q text default null) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare q text := nullif(btrim(coalesce(p_q, '')), '');
begin
  if not _checkout_ok(p_campus) then return jsonb_build_object('allowed', false, 'reason', 'That campus isn''t one of yours here.'); end if;
  if p_class is null and length(coalesce(q, '')) < 2 then return jsonb_build_object('allowed', true, 'students', '[]'::jsonb); end if;
  return jsonb_build_object('allowed', true, 'students', (select coalesce(jsonb_agg(jsonb_build_object('id', x.id, 'name', x.last_name || ', ' || x.first_name, 'number', x.local_id, 'grade', x.grade, 'has', x.has) order by x.last_name, x.first_name), '[]')
    from (select s.*, (select count(*) from checkouts c where c.student = s.id and c.closed_on is null) has from students s where s.campus = p_campus and s.status = 'enrolled'
      and (p_class is null or exists (select 1 from class_enrollments e join classes k on k.id = e.class where e.class = p_class and k.campus = p_campus and e.student = s.id and (e.ends_on is null or e.ends_on >= _access_today())))
      and (q is null or s.first_name || ' ' || s.last_name ilike '%' || q || '%' or s.last_name || ', ' || s.first_name ilike '%' || q || '%' or lower(s.local_id) = lower(q)) order by s.last_name, s.first_name limit case when p_class is null then 40 else 400 end) x));
end $$;
create function checkout_student(p_student uuid) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare s students;
begin
  select * into s from students where id = p_student;
  if s.id is null or not _checkout_ok(s.campus) then return jsonb_build_object('allowed', false, 'reason', 'That student isn''t at one of your campuses here.'); end if;
  return jsonb_build_object('allowed', true, 'id', s.id, 'name', s.first_name || ' ' || s.last_name, 'number', s.local_id, 'grade', s.grade, 'campus', s.campus, 'campus_name', _checkout_campus_name(s.campus), 'leaving', s.status <> 'enrolled',
    'held', (select coalesce(jsonb_agg(_checkout_json(c) order by c.out_on desc), '[]') from checkouts c where c.student = s.id and c.closed_on is null),
    'past', (select coalesce(jsonb_agg(_checkout_json(c) order by c.closed_on desc), '[]') from (select * from checkouts where student = s.id and closed_on is not null order by closed_on desc limit 60) c));
end $$;
-- One tag: what it is, and who has it where the person covers that student's campus
create function checkout_item(p_code text) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare i record; c checkouts; s students;
begin
  if current_person_id() is null or cardinality(_checkout_scope(current_person_id())) = 0 then return jsonb_build_object('allowed', false, 'reason', 'Check-out is for the campus office and Technology, at the campuses each covers.'); end if;
  select * into i from _checkout_find(p_code);
  if i.id is null then return jsonb_build_object('allowed', true, 'found', false, 'code', btrim(p_code)); end if;
  if i.what <> 'Title' then select * into c from checkouts x where x.closed_on is null and i.id in (x.device, x.copy); select * into s from students where id = c.student; end if;
  return jsonb_build_object('allowed', true, 'found', true, 'what', i.what, 'code', i.code, 'name', i.name, 'kind', i.kind, 'status', i.status, 'campus', i.campus, 'campus_name', _checkout_campus_name(i.campus), 'out', c.id is not null,
    'student', case when _checkout_ok(s.campus) then s.id end, 'holder', case when c.id is null then null when _checkout_ok(s.campus) then s.first_name || ' ' || s.last_name else 'A student at another campus' end,
    'accessories', to_jsonb(coalesce(c.accessories, '{}')), 'due_on', c.due_on);
end $$;

-- A guardian sees what their own student has. The family portal's own check decides, and logs it (0070).
do $$ begin
  perform pg_temp.swap('_area_category(text)', $x$when 'transportation' then 'receive_information'$x$, $x$when 'transportation' then 'receive_information' when 'devices' then 'receive_information'$x$);
end $$;
create function my_student_items() returns jsonb
language plpgsql security definer set search_path = public as $$
declare g uuid := current_guardian_id(); s students; out_ jsonb := '[]';
begin
  if g is null then return jsonb_build_object('allowed', false, 'reason', 'Sign in to the family portal.'); end if;
  if not coalesce((_setting('checkout_family_view') #>> '{}')::boolean, false) then return jsonb_build_object('allowed', true, 'students', out_); end if;
  for s in select x.* from students x join student_guardians sg on sg.student = x.id where sg.guardian = g and sg.active and sg.identity_verified
      and (exists (select 1 from checkouts c where c.student = x.id and c.closed_on is null) or exists (select 1 from checkout_losses l where l.student = x.id and l.status = 'Recorded')) order by x.first_name loop
    continue when not (portal_view(s.id, 'devices') ->> 'allowed')::boolean;
    out_ := out_ || jsonb_build_object('id', s.id, 'name', s.first_name, 'leaving', s.status <> 'enrolled',
      'items', (select coalesce(jsonb_agg(jsonb_build_object('what', j ->> 'what', 'code', j ->> 'code', 'name', j ->> 'name', 'qty', c.qty, 'accessories', to_jsonb(c.accessories), 'out_on', c.out_on, 'due_on', c.due_on, 'overdue', (j ->> 'overdue')::boolean) order by c.out_on desc), '[]') from checkouts c, lateral _checkout_json(c) j where c.student = s.id and c.closed_on is null),
      'lost', (select coalesce(jsonb_agg(jsonb_build_object('kind', l.kind, 'name', j ->> 'name', 'on', (l.recorded_at at time zone _tz())::date) order by l.recorded_at desc), '[]') from checkout_losses l join checkouts c on c.id = l.checkout, lateral _checkout_json(c) j where l.student = s.id and l.status = 'Recorded'));
  end loop;
  return jsonb_build_object('allowed', true, 'students', out_);
end $$;

-- ================================================================== lost and damaged
create function _checkout_item_status(c checkouts, p_status text) returns void language plpgsql security definer set search_path = public as $$
begin
  if c.device is not null then update records set data = data || jsonb_build_object('status', p_status), updated_by = current_person_id(), updated_at = now() where id = c.device and kind = 'device'; end if;
  if c.copy is not null then update material_copies set status = p_status where id = c.copy; end if;
  if c.title is not null then update material_stock set qty = greatest(qty + case when p_status = 'Lost' then -c.qty else c.qty end, 0) where title = c.title and campus = c.campus; end if;
end $$;
create function record_item_loss(p_checkout uuid, p_kind text, p_price uuid default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare c checkouts; s students; pr checkout_prices; lid uuid;
begin
  select * into c from checkouts where id = p_checkout for update; select * into s from students where id = c.student;
  if c.id is null or not _checkout_ok(s.campus) then return refuse('technology.checkout.loss', 'Recording a loss for that student isn''t part of your role.', p_checkout::text); end if;
  if coalesce(p_kind, '') not in ('Lost', 'Damaged') then return jsonb_build_object('allowed', false, 'reason', 'Choose lost or damaged.'); end if;
  if p_kind = 'Lost' and c.closed_on is not null then return jsonb_build_object('allowed', false, 'reason', 'It is already back or already recorded as lost.'); end if;
  if p_price is not null then
    select * into pr from checkout_prices where id = p_price and active;
    if pr.id is null or (pr.title is not null and pr.title is distinct from coalesce(c.title, (select title from material_copies where id = c.copy))) then return jsonb_build_object('allowed', false, 'reason', 'Choose a price for this item from the district''s list.'); end if;
  end if;
  if exists (select 1 from checkout_losses where checkout = c.id and kind = p_kind and status = 'Recorded') then return jsonb_build_object('allowed', false, 'reason', 'That is already recorded.'); end if;
  insert into checkout_losses (checkout, student, campus, kind, price, label, amount, recorded_by) values (c.id, c.student, s.campus, p_kind, pr.id, pr.label, pr.amount * case when p_kind = 'Lost' then c.qty else 1 end, current_person_id()) returning id into lid;
  if p_kind = 'Lost' then
    update checkouts set closed_on = _access_today(), closed_by = current_person_id(), closed_as = 'Lost' where id = c.id;
    perform _checkout_item_status(c, 'Lost');
    perform _checkout_list_done(c.student, 'Everything is back or recorded as lost');
  end if;
  perform _publish(case when p_kind = 'Lost' then 'technology.item.lost' else 'technology.item.damaged' end, jsonb_build_object('loss', lid, 'checkout', c.id, 'student', c.student, 'campus', s.campus, 'proposed_amount', pr.amount * case when p_kind = 'Lost' then c.qty else 1 end), null);
  perform write_audit('technology.checkout.loss', 'Allowed', format('%s %s', p_kind, c.id));
  return jsonb_build_object('allowed', true, 'id', lid, 'amount', pr.amount * case when p_kind = 'Lost' then c.qty else 1 end);
end $$;
-- It turned up, or it was recorded by mistake
create function take_back_item_loss(p_id uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare l checkout_losses; c checkouts;
begin
  select * into l from checkout_losses where id = p_id for update;
  if l.id is null or not _checkout_ok((select campus from students where id = l.student)) then return refuse('technology.checkout.found', 'Changing that record isn''t part of your role.', p_id::text); end if;
  if l.status <> 'Recorded' then return jsonb_build_object('allowed', false, 'reason', 'That was already taken back.'); end if;
  select * into c from checkouts where id = l.checkout;
  update checkout_losses set status = 'Taken back', taken_back_by = current_person_id(), taken_back_at = now() where id = l.id;
  if l.kind = 'Lost' then update checkouts set closed_as = 'Returned' where id = c.id; perform _checkout_item_status(c, 'In service'); end if;
  perform _publish('technology.item.loss_taken_back', jsonb_build_object('loss', l.id, 'checkout', c.id, 'student', l.student, 'campus', l.campus), null);
  perform write_audit('technology.checkout.found', 'Allowed', l.id::text);
  return jsonb_build_object('allowed', true);
end $$;

-- ================================================================== a student leaves
create function technology_on_student(p_event bigint) returns void
language plpgsql security definer set search_path = public as $$
declare e events; s uuid; n int; rid uuid;
begin
  select * into e from events where id = p_event;
  s := nullif(e.payload ->> 'student', '')::uuid;
  if s is null then return; end if;
  if e.name = 'student.enrollment.started' then update checkout_returns set closed_at = now(), closed_how = 'The student came back' where student = s and closed_at is null; return; end if;
  select count(*) into n from checkouts where student = s and closed_on is null;
  if n = 0 then return; end if;
  insert into checkout_returns (student, campus, left_on) values (s, coalesce(nullif(e.payload ->> 'campus', '')::uuid, (select campus from students where id = s)), coalesce(nullif(e.payload ->> 'on', '')::date, _access_today())) on conflict do nothing returning id into rid;
  if rid is not null then perform _publish('technology.returns.listed', jsonb_build_object('list', rid, 'student', s, 'campus', e.payload ->> 'campus', 'items', n), p_event); end if;
end $$;
insert into subscriptions (stack, pattern, purpose, handler) values
  ('technology', 'student.enrollment.ended', 'List what a student who left still has', 'technology_on_student'),
  ('technology', 'student.enrollment.started', 'Close the return list of a student who came back', 'technology_on_student')
on conflict (stack, pattern) do update set purpose = excluded.purpose, handler = excluded.handler;

-- The to-do list, on the website and the phone. No student is named.
create function technology_checkout_todo(p_args jsonb) returns table (key text, title text, detail text, due date, link text)
language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id(); scope uuid[]; n int; d date; at_ text;
begin
  if me is null or reads_all('student') then return; end if;
  scope := _checkout_scope(me); if cardinality(scope) = 0 then return; end if;
  at_ := case when has_capability(me, 'sis.checkout.manage') then '#/student_records/check-out' else '#/technology/check-out' end;
  select count(*), min(r.left_on) into n, d from checkout_returns r join students s on s.id = r.student where r.closed_at is null and s.campus = any (scope);
  if n > 0 then return query select 'checkout-returns', format('Collect devices and books: %s', case when n = 1 then '1 student is leaving' else n || ' students are leaving' end), 'They still have items checked out. Open Check-out to see who and what.', d, at_; end if;
  select count(*) into n from checkout_counts k where k.status = 'Open' and k.campus = any (scope) and k.started_by <> me and not exists (select 1 from checkout_count_lines l where l.count_id = k.id and l.by_person = me) and exists (select 1 from checkout_count_lines l where l.count_id = k.id);
  if n > 0 then return query select 'checkout-counts', format('Counts to check and close: %s', n), 'Someone else is counting. Open Check-out to see what is missing, then close it.', null::date, at_; end if;
end $$;
select _register_provider('todo', 'technology.checkout', 'technology', 'technology_checkout_todo(jsonb)', 'Devices and books to collect, and counts to close');

-- ================================================================== the yearly count
create function start_item_count(p_campus uuid, p_kind text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare k uuid;
begin
  if not _checkout_ok(p_campus) then return refuse('technology.checkout.count', 'Counting at that campus isn''t part of your role.', p_campus::text); end if;
  if coalesce(p_kind, '') not in ('Devices', 'Books and materials') then return jsonb_build_object('allowed', false, 'reason', 'Choose devices, or books and materials.'); end if;
  if exists (select 1 from checkout_counts where campus = p_campus and kind = p_kind and status = 'Open') then return jsonb_build_object('allowed', false, 'reason', 'A count of those is already open at this campus. Add to that one.'); end if;
  insert into checkout_counts (campus, kind, started_by) values (p_campus, p_kind, current_person_id()) returning id into k;
  perform write_audit('technology.checkout.count', 'Allowed', format('started %s', k));
  return jsonb_build_object('allowed', true, 'id', k);
end $$;
-- What the count says about one line, against the list as it is now
create function _count_result(k checkout_counts, l checkout_count_lines) returns text language sql stable security definer set search_path = public as $$
  select case when l.title is not null then case when l.expected is null then null when l.qty < l.expected then 'Short' when l.qty > l.expected then 'More than listed' else 'Here' end
    when l.device is null and l.copy is null then 'Not on the list'
    when (select i.status from _checkout_find(l.code) i) = 'Lost' then 'Found: listed as lost'
    when exists (select 1 from checkouts c where c.closed_on is null and coalesce(l.device, l.copy) in (c.device, c.copy)) then 'Here, still checked out'
    when (select i.campus from _checkout_find(l.code) i) is distinct from k.campus then 'Belongs somewhere else' else 'Here' end $$;
create function _count_expected_title(p_campus uuid, p_title uuid) returns int language sql stable security definer set search_path = public as $$
  select greatest(coalesce((select qty from material_stock where title = p_title and campus = p_campus), 0) - coalesce((select sum(qty)::int from checkouts where title = p_title and campus = p_campus and closed_on is null), 0), 0) $$;
create function count_items(p_count uuid, p_lines jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare k checkout_counts; l jsonb; i record; x checkout_count_lines; out_ jsonb := '[]'; c text; n int;
begin
  select * into k from checkout_counts where id = p_count for update;
  if k.id is null or not _checkout_ok(k.campus) then return refuse('technology.checkout.count', 'Counting at that campus isn''t part of your role.', p_count::text); end if;
  if k.status <> 'Open' then return jsonb_build_object('allowed', false, 'reason', 'That count is closed.'); end if;
  if jsonb_typeof(p_lines) is distinct from 'array' or jsonb_array_length(p_lines) not between 1 and 500 then return jsonb_build_object('allowed', false, 'reason', 'Send between 1 and 500 tags at a time.'); end if;
  for l in select * from jsonb_array_elements(p_lines) loop
    c := left(btrim(coalesce(l ->> 'code', '')), 120); continue when c = '';
    i := null; select * into i from _checkout_find(c);
    if i.id is not null and (i.what = 'Device') <> (k.kind = 'Devices') then
      out_ := out_ || jsonb_build_object('code', i.code, 'name', i.name, 'ok', false, 'result', case when i.what = 'Device' then 'That is a device. This count is books and materials.' else 'That is a book or material. This count is devices.' end); continue; end if;
    n := case when coalesce(l ->> 'qty', '1') ~ '^\d{1,6}$' then least(coalesce(l ->> 'qty', '1')::int, 100000) else 1 end;
    insert into checkout_count_lines (count_id, code, device, copy, title, name, qty, expected, by_person)
      values (k.id, coalesce(i.code, c), case when i.what = 'Device' then i.id end, case when i.what = 'Copy' then i.id end, case when i.what = 'Title' then i.id end, i.name, case when i.what = 'Title' then n else 1 end, case when i.what = 'Title' then _count_expected_title(k.campus, i.id) end, current_person_id())
      on conflict (org_id, count_id, lower(code)) do update set qty = excluded.qty, expected = excluded.expected, by_person = excluded.by_person, at = now() returning * into x;
    out_ := out_ || jsonb_build_object('code', x.code, 'name', x.name, 'ok', true, 'result', _count_result(k, x));
  end loop;
  return jsonb_build_object('allowed', true, 'results', out_);
end $$;
-- Everything the count found, and everything on the list it did not
create function _count_lines(k checkout_counts) returns table (code text, name text, result text, seen boolean, qty int, expected int, device uuid, copy uuid, title uuid)
language sql stable security definer set search_path = public as $$
  select l.code, l.name, _count_result(k, l), true, l.qty, case when l.title is not null then _count_expected_title(k.campus, l.title) end, l.device, l.copy, l.title from checkout_count_lines l where l.count_id = k.id and l.seen
  union all
  select r.key, r.name, case when c.id is not null then 'With a student' else 'Missing' end, false, 0, 1, r.id, null, null
    from records r left join checkouts c on c.device = r.id and c.closed_on is null
   where k.kind = 'Devices' and r.kind = 'device' and r.data ->> 'location' = (select key from records where id = k.campus) and coalesce(r.data ->> 'status', 'In service') not in ('Retired', 'Disposed', 'Lost')
     and not exists (select 1 from checkout_count_lines l where l.count_id = k.id and l.device = r.id)
  union all
  select m.tag, t.name, case when c.id is not null then 'With a student' else 'Missing' end, false, 0, 1, null, m.id, null
    from material_copies m join material_titles t on t.id = m.title left join checkouts c on c.copy = m.id and c.closed_on is null
   where k.kind <> 'Devices' and m.campus = k.campus and m.status = 'In service' and not exists (select 1 from checkout_count_lines l where l.count_id = k.id and l.copy = m.id)
  union all
  select t.code, t.name, 'Not counted', false, 0, _count_expected_title(k.campus, t.id), null, null, t.id
    from material_stock st join material_titles t on t.id = st.title
   where k.kind <> 'Devices' and st.campus = k.campus and not t.numbered and _count_expected_title(k.campus, t.id) > 0 and not exists (select 1 from checkout_count_lines l where l.count_id = k.id and l.title = t.id)
$$;
create function item_count(p_count uuid) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare k checkout_counts; rows_ jsonb; me uuid := current_person_id(); hands boolean;
begin
  select * into k from checkout_counts where id = p_count;
  if k.id is null or not _checkout_ok(k.campus) then return jsonb_build_object('allowed', false, 'reason', 'That count isn''t at one of your campuses here.'); end if;
  if k.status = 'Open' then select coalesce(jsonb_agg(jsonb_build_object('code', x.code, 'name', x.name, 'result', x.result, 'seen', x.seen, 'qty', x.qty, 'expected', x.expected) order by x.result = 'Here', x.result, x.code), '[]') into rows_ from _count_lines(k) x;
  else select coalesce(jsonb_agg(jsonb_build_object('code', x.code, 'name', x.name, 'result', x.result, 'seen', x.seen, 'qty', x.qty, 'expected', x.expected) order by x.result = 'Here', x.result, x.code), '[]') into rows_ from checkout_count_lines x where x.count_id = k.id; end if;
  hands := k.started_by = me or exists (select 1 from checkout_count_lines where count_id = k.id and by_person = me);
  return jsonb_build_object('allowed', true, 'id', k.id, 'campus', k.campus, 'campus_name', _checkout_campus_name(k.campus), 'kind', k.kind, 'status', k.status, 'started_by', (select full_name from people where id = k.started_by), 'started_on', (k.started_at at time zone _tz())::date,
    'closed_by', (select full_name from people where id = k.closed_by), 'closed_on', (k.closed_at at time zone _tz())::date, 'can_close', k.status = 'Open' and not hands and not reads_all('student'), 'counted_by_me', hands, 'rows', rows_,
    'totals', (select coalesce(jsonb_agg(jsonb_build_object('result', r, 'n', n) order by r), '[]') from (select v ->> 'result' r, count(*) n from jsonb_array_elements(rows_) v group by 1) z));
end $$;
create function close_item_count(p_count uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare k checkout_counts; me uuid := current_person_id(); n int; m int; x record;
begin
  select * into k from checkout_counts where id = p_count for update;
  if k.id is null or not _checkout_ok(k.campus) then return refuse('technology.checkout.count_close', 'Closing a count at that campus isn''t part of your role.', p_count::text); end if;
  if k.status <> 'Open' then return jsonb_build_object('allowed', false, 'reason', 'That count is already closed.'); end if;
  if k.started_by = me or exists (select 1 from checkout_count_lines where count_id = k.id and by_person = me) then return refuse('technology.checkout.count_close', 'You counted here, so someone else closes it.', p_count::text); end if;
  select count(*) into n from checkout_count_lines where count_id = k.id;
  if n = 0 then return jsonb_build_object('allowed', false, 'reason', 'Nothing has been counted yet.'); end if;
  m := 0;
  for x in select * from _count_lines(k) loop
    if x.seen then update checkout_count_lines set result = x.result, expected = x.expected where count_id = k.id and lower(code) = lower(x.code);
    else insert into checkout_count_lines (count_id, code, name, result, seen, qty, expected, device, copy, title) values (k.id, x.code, x.name, x.result, false, 0, x.expected, x.device, x.copy, x.title); end if;
    if x.result in ('Missing', 'Short', 'Not counted') then m := m + 1; end if;
  end loop;
  update checkout_counts set status = 'Closed', closed_by = me, closed_at = now() where id = k.id;
  perform _publish('technology.count.closed', jsonb_build_object('count', k.id, 'campus', k.campus, 'kind', k.kind, 'missing', m), null);
  perform write_audit('technology.checkout.count_close', 'Allowed', format('%s, %s missing or short', k.id, m));
  return jsonb_build_object('allowed', true, 'missing', m);
end $$;

-- ================================================================== the lists the district keeps
create function checkout_lists(p_campus uuid default null) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id(); scope uuid[] := _checkout_scope(me); setup boolean := _checkout_setup_ok();
begin
  if me is null or not (setup or cardinality(scope) > 0) then return jsonb_build_object('allowed', false, 'reason', 'These lists are for the campus office and Technology.'); end if;
  return jsonb_build_object('allowed', true, 'can_setup', setup,
    'campuses', (select coalesce(jsonb_agg(jsonb_build_object('id', u.location, 'name', u.name) order by u.name), '[]') from org_units u where u.kind = 'campus' and u.location is not null and (setup or u.location = any (scope))),
    'titles', (select coalesce(jsonb_agg(jsonb_build_object('id', t.id, 'code', t.code, 'name', t.name, 'kind', t.kind, 'numbered', t.numbered, 'active', t.active,
         'stock', (select coalesce(jsonb_agg(jsonb_build_object('campus', q.campus, 'name', _checkout_campus_name(q.campus), 'have', q.have, 'out', q.out_) order by _checkout_campus_name(q.campus)), '[]') from (
            select st.campus, st.qty have, coalesce((select sum(c.qty) from checkouts c where c.title = t.id and c.campus = st.campus and c.closed_on is null), 0) out_ from material_stock st where st.title = t.id and not t.numbered
            union all select m.campus, count(*)::int, count(c.id) from material_copies m left join checkouts c on c.copy = m.id and c.closed_on is null where m.title = t.id and m.status = 'In service' group by m.campus) q
            where (setup or q.campus = any (scope)) and (p_campus is null or q.campus = p_campus))) order by t.active desc, t.name), '[]') from material_titles t),
    'prices', (select coalesce(jsonb_agg(jsonb_build_object('id', p.id, 'label', p.label, 'amount', p.amount, 'active', p.active, 'title', t.name) order by p.active desc, p.label), '[]') from checkout_prices p left join material_titles t on t.id = p.title),
    'people', case when setup then (select coalesce(jsonb_agg(jsonb_build_object('id', p.id, 'name', p.full_name, 'title', p.title, 'me', p.id = me, 'campuses', (select coalesce(jsonb_agg(jsonb_build_object('id', k.campus, 'name', _checkout_campus_name(k.campus)) order by _checkout_campus_name(k.campus)), '[]') from checkout_campuses k where k.person = p.id)) order by p.full_name), '[]')
       from people p where p.active and exists (select 1 from role_assignments a where a.person_id = p.id and assignment_active(a) and a.department_id = any (app_departments('technology'))) and has_capability(p.id, 'technology.checkout.manage')) else '[]' end);
end $$;
create function save_material_title(p_id uuid, p_code text, p_name text, p_kind text default 'Book', p_numbered boolean default false, p_active boolean default true) returns jsonb
language plpgsql security definer set search_path = public as $$
declare t material_titles; k uuid := p_id;
begin
  if not _checkout_setup_ok() then return refuse('technology.checkout.title', 'The list of books and materials is the same for every campus, so Technology''s managers keep it.', p_code); end if;
  if coalesce(trim(p_code), '') = '' or coalesce(trim(p_name), '') = '' or coalesce(p_kind, 'Book') not in ('Book', 'Material') then return jsonb_build_object('allowed', false, 'reason', 'Enter a code, a name, and whether it is a book or a material.'); end if;
  select * into t from material_titles where case when p_id is null then lower(code) = lower(trim(p_code)) else id = p_id end;
  if p_id is not null and t.id is null then return jsonb_build_object('allowed', false, 'reason', 'That title isn''t on the list.'); end if;
  if exists (select 1 from material_titles where lower(code) = lower(trim(p_code)) and id is distinct from t.id) then return jsonb_build_object('allowed', false, 'reason', 'Another title has that code.'); end if;
  if t.id is not null and t.numbered <> coalesce(p_numbered, false) and (exists (select 1 from material_stock where title = t.id and qty > 0) or exists (select 1 from material_copies where title = t.id) or exists (select 1 from checkouts where title = t.id and closed_on is null)) then
    return jsonb_build_object('allowed', false, 'reason', 'This title already has copies, so how they are kept can''t change.'); end if;
  if t.id is null then insert into material_titles (code, name, kind, numbered, active, created_by) values (trim(p_code), left(trim(p_name), 200), coalesce(p_kind, 'Book'), coalesce(p_numbered, false), coalesce(p_active, true), current_person_id()) returning id into k;
  else k := t.id; update material_titles set code = trim(p_code), name = left(trim(p_name), 200), kind = coalesce(p_kind, 'Book'), numbered = coalesce(p_numbered, false), active = coalesce(p_active, true) where id = t.id; end if;
  perform write_audit('technology.checkout.title', 'Allowed', k::text);
  return jsonb_build_object('allowed', true, 'id', k);
end $$;
-- Copies at a campus: a number for a title kept by count, or tags for one kept by copy
create function save_material_copies(p_title uuid, p_campus uuid, p_qty int default null, p_tags text[] default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare t material_titles; g text; m material_copies; added int := 0; clash text[] := '{}'; out_ int;
begin
  if not (_checkout_ok(p_campus) or (_checkout_setup_ok() and exists (select 1 from org_units where kind = 'campus' and location = p_campus))) then return refuse('technology.checkout.copies', 'Entering copies at that campus isn''t part of your role.', p_campus::text); end if;
  select * into t from material_titles where id = p_title;
  if t.id is null then return jsonb_build_object('allowed', false, 'reason', 'Choose a title from the list.'); end if;
  if not t.numbered then
    out_ := coalesce((select sum(qty) from checkouts where title = t.id and campus = p_campus and closed_on is null), 0);
    if p_qty is null or p_qty not between 0 and 100000 then return jsonb_build_object('allowed', false, 'reason', 'This title is kept by count. Enter how many this campus has, with the ones checked out.'); end if;
    if p_qty < out_ then return jsonb_build_object('allowed', false, 'reason', format('%s are checked out, so the count can''t be lower than that.', out_)); end if;
    insert into material_stock (title, campus, qty, set_by) values (t.id, p_campus, p_qty, current_person_id()) on conflict (org_id, title, campus) do update set qty = excluded.qty, set_by = excluded.set_by, set_at = now();
    added := p_qty;
  else
    if coalesce(cardinality(p_tags), 0) not between 1 and 2000 then return jsonb_build_object('allowed', false, 'reason', 'Each copy of this title has its own tag. Enter the tags.'); end if;
    foreach g in array p_tags loop
      g := btrim(coalesce(g, '')); continue when g = '' or length(g) > 120;
      select * into m from material_copies where lower(tag) = lower(g);
      if m.id is null and exists (select 1 from records where kind = 'device' and key in (g, upper(g), lower(g))) or (m.id is not null and (m.title <> t.id or m.campus <> p_campus)) then clash := clash || g; continue; end if;
      if m.id is null then insert into material_copies (title, campus, tag, added_by) values (t.id, p_campus, g, current_person_id()); added := added + 1; end if;
    end loop;
  end if;
  perform write_audit('technology.checkout.copies', 'Allowed', format('%s at %s: %s', t.id, p_campus, added));
  return jsonb_build_object('allowed', true, 'added', added, 'taken', to_jsonb(clash));
end $$;
create function save_checkout_price(p_id uuid, p_label text, p_amount numeric, p_title uuid default null, p_active boolean default true) returns jsonb
language plpgsql security definer set search_path = public as $$
declare k uuid := p_id;
begin
  if not _checkout_setup_ok() then return refuse('technology.checkout.price', 'The price list is the same for every campus, so Technology''s managers keep it.', p_label); end if;
  if coalesce(trim(p_label), '') = '' or p_amount is null or p_amount not between 0 and 100000 then return jsonb_build_object('allowed', false, 'reason', 'Say what the price is for, and an amount.'); end if;
  if k is null then select id into k from checkout_prices where lower(label) = lower(trim(p_label)) and title is not distinct from p_title; end if;
  if k is null then insert into checkout_prices (label, title, amount, active, set_by) values (left(trim(p_label), 120), p_title, p_amount, coalesce(p_active, true), current_person_id()) returning id into k;
  else update checkout_prices set label = left(trim(p_label), 120), title = p_title, amount = p_amount, active = coalesce(p_active, true), set_by = current_person_id(), set_at = now() where id = k; end if;
  perform write_audit('technology.checkout.price', 'Allowed', k::text);
  return jsonb_build_object('allowed', true, 'id', k);
end $$;
-- Naming a campus for someone in Technology shows them its students' names here, so nobody names their own
create function set_checkout_campus(p_person uuid, p_campus uuid, p_on boolean) returns jsonb
language plpgsql security definer set search_path = public as $$
begin
  if not _checkout_setup_ok() then return refuse('technology.checkout.campus', 'Naming campuses for Technology staff isn''t part of your role.', p_person::text); end if;
  if p_on and p_person = current_person_id() then return refuse('technology.checkout.campus', 'Someone else names your campuses.', p_campus::text); end if;
  if p_on then
    if not has_capability(p_person, 'technology.checkout.manage') or not exists (select 1 from org_units where kind = 'campus' and location = p_campus) then return jsonb_build_object('allowed', false, 'reason', 'Choose someone in Technology who checks items out, and a campus.'); end if;
    insert into checkout_campuses (person, campus, named_by) values (p_person, p_campus, current_person_id()) on conflict do nothing;
  else delete from checkout_campuses where person = p_person and campus = p_campus; end if;
  perform write_audit('technology.checkout.campus', 'Allowed', format('%s %s %s', p_person, p_campus, case when p_on then 'added' else 'removed' end));
  return jsonb_build_object('allowed', true);
end $$;

-- ================================================================== sheets
do $$ begin
  perform pg_temp.swap('_import_row(text,jsonb)', $x$    when 'meter_readings' then return _load_reading(r);$x$, $x$    when 'meter_readings' then return _load_reading(r);
    when 'book_titles' then
      perform _ok(save_material_title(null, _cell(r,'code'), _cell(r,'name'), coalesce(initcap(_cell(r,'kind')), 'Book'), lower(coalesce(_cell(r,'own_tags'), 'no')) in ('yes', 'true')));
      return format('%s: %s', _cell(r,'code'), _cell(r,'name'));
    when 'book_copies' then return _load_copy(r);
    when 'checkout_prices' then
      if _cell(r,'title_code') is not null and not exists (select 1 from material_titles where lower(code) = lower(_cell(r,'title_code'))) then raise exception 'No title with the code %', _cell(r,'title_code'); end if;
      perform _ok(save_checkout_price(null, _cell(r,'label'), _cell(r,'amount')::numeric, (select id from material_titles where lower(code) = lower(_cell(r,'title_code')))));
      return format('%s: %s', _cell(r,'label'), _cell(r,'amount'));
    when 'student_checkouts' then return _load_checkout(r);$x$);
end $$;
create function _load_copy(r jsonb) returns text language plpgsql security definer set search_path = public as $$
declare t material_titles; c uuid := (select id from records where kind = 'location' and key = _cell(r,'location_key')); x jsonb;
begin
  select * into t from material_titles where lower(code) = lower(_cell(r,'title_code'));
  if t.id is null then raise exception 'No title with the code %', _cell(r,'title_code'); end if;
  if c is null then raise exception 'No campus with the key %', _cell(r,'location_key'); end if;
  x := _ok(save_material_copies(t.id, c, _cell(r,'count')::int, case when _cell(r,'tag') is not null then array[_cell(r,'tag')] end));
  if jsonb_array_length(x -> 'taken') > 0 then raise exception 'The tag % is already on something else', _cell(r,'tag'); end if;
  return format('%s at %s: %s', t.code, _cell(r,'location_key'), coalesce(_cell(r,'tag'), _cell(r,'count')));
end $$;
create function _load_checkout(r jsonb) returns text language plpgsql security definer set search_path = public as $$
declare s students; x jsonb;
begin
  select * into s from students where lower(local_id) = lower(_cell(r,'student_id'));
  if s.id is null then raise exception 'No student with the number %', _cell(r,'student_id'); end if;
  x := _ok(check_out(s.campus, jsonb_build_array(jsonb_build_object('student', s.id, 'code', _cell(r,'tag'), 'qty', coalesce(_cell(r,'count'), '1'), 'condition', coalesce(initcap(_cell(r,'condition')), 'Good'))), _cell(r,'due_on')::date)) -> 'results' -> 0;
  if not (x ->> 'ok')::boolean and x ->> 'reason' <> 'This student already has it.' then raise exception '%', x ->> 'reason'; end if;
  return format('%s to student %s', _cell(r,'tag'), _cell(r,'student_id'));
end $$;
insert into import_kinds (kind, title, description, who, columns, sort) values
  ('book_titles', 'Books and materials', 'Titles the district hands out to students. Load these first, then the copies each campus has. A code already on file is replaced by its row.', 'Technology (Manager and above), or whoever covers every campus in Student Records', '[{"name": "code", "required": true, "type": "text", "help": "The district''s own number for the title, or the number printed on the book.", "example": "BK-0301"}, {"name": "name", "required": true, "type": "text", "help": "", "example": "Grade 3 mathematics, student book"}, {"name": "kind", "required": false, "type": "Book | Material", "help": "Blank means Book.", "example": "Book"}, {"name": "own_tags", "required": false, "type": "yes | no", "help": "Yes when every copy has its own barcode. No keeps a count at each campus.", "example": "yes"}]'::jsonb, 96),
  ('book_copies', 'Copies at each campus', 'For a title with its own tags, one row for each copy. For a title kept by count, one row for each campus with how many it has. Load Books and materials first.', 'The campus office for its campus, or Technology', '[{"name": "title_code", "required": true, "type": "title code", "help": "From the Books and materials sheet.", "example": "BK-0301"}, {"name": "location_key", "required": true, "type": "location key", "help": "The campus.", "example": "RBE"}, {"name": "tag", "required": false, "type": "text", "help": "The copy''s barcode. Leave it blank for a title kept by count.", "example": "BK-0301-0001"}, {"name": "count", "required": false, "type": "number", "help": "For a title kept by count: all the campus has, with the ones checked out.", "example": ""}]'::jsonb, 97),
  ('checkout_prices', 'Prices for lost and damaged items', 'The district''s own price list. A lost or damaged item is recorded with a proposed amount from it. Nothing is charged.', 'Technology (Manager and above), or whoever covers every campus in Student Records', '[{"name": "label", "required": true, "type": "text", "help": "What the price is for.", "example": "Charger"}, {"name": "amount", "required": true, "type": "money", "help": "", "example": "30.00"}, {"name": "title_code", "required": false, "type": "title code", "help": "Only when the price is for one book or material.", "example": ""}]'::jsonb, 98),
  ('student_checkouts', 'Items students already have', 'What is already out when a district moves over. Load students, devices, titles and copies first. A row already on file is left as it is, except for a title kept by count.', 'The campus office for its campus, or Technology for the campuses named for each person', '[{"name": "student_id", "required": true, "type": "student number", "help": "The local student number.", "example": "S-1001"}, {"name": "tag", "required": true, "type": "text", "help": "The device''s tag, the copy''s barcode, or the code of a title kept by count.", "example": "CB-RBE-0412"}, {"name": "count", "required": false, "type": "number", "help": "For a title kept by count. Blank means 1.", "example": ""}, {"name": "condition", "required": false, "type": "New | Good | Worn | Damaged", "help": "Blank means Good.", "example": "Good"}, {"name": "due_on", "required": false, "type": "date YYYY-MM-DD", "help": "Today or later. Blank means no date.", "example": ""}]'::jsonb, 99)
on conflict (kind) do update set title = excluded.title, description = excluded.description, who = excluded.who, columns = excluded.columns, sort = excluded.sort;
insert into app_stack_imports (stack, kind) values ('technology', 'book_titles'), ('technology', 'book_copies'), ('technology', 'checkout_prices'), ('student_records', 'student_checkouts'), ('technology', 'student_checkouts'), ('student_records', 'book_copies') on conflict do nothing;

-- ================================================================== menus and grants
insert into app_menu_screens (stack, screen, needs) values
  ('technology', 'Check-out', array['cap:technology.checkout.manage', 'cap:technology.checkout.setup']::text[]),
  ('student_records', 'Check-out', array['cap:sis.checkout.manage']::text[]);
select _register_app_screen('technology', 'Check-out', 'Technology', 'Check-out', 'barcode.viewfinder', '_app_menu_may(text,text)', 45);
select _register_app_screen('student_records', 'Check-out', 'Student Records', 'Check-out', 'barcode.viewfinder', '_app_menu_may(text,text)', 87);

revoke all on function _checkout_scope(uuid), _checkout_ok(uuid), _checkout_setup_ok(), _checkout_campus_name(uuid), _checkout_find(text), _checkout_json(checkouts), _checkout_list_done(uuid, text), _checkout_rows(uuid, text, int), _checkout_item_status(checkouts, text), technology_on_student(bigint),
  technology_checkout_todo(jsonb), _count_result(checkout_counts, checkout_count_lines), _count_expected_title(uuid, uuid), _count_lines(checkout_counts), _load_copy(jsonb), _load_checkout(jsonb) from public, anon, authenticated;
do $$ declare f text; begin
  foreach f in array array['check_out(uuid,jsonb,date)', 'check_in(uuid,jsonb)', 'checkout_overview(uuid,text)', 'checkout_students(uuid,uuid,text)', 'checkout_student(uuid)', 'checkout_item(text)', 'my_student_items()', 'record_item_loss(uuid,text,uuid)', 'take_back_item_loss(uuid)',
    'start_item_count(uuid,text)', 'count_items(uuid,jsonb)', 'item_count(uuid)', 'close_item_count(uuid)', 'checkout_lists(uuid)', 'save_material_title(uuid,text,text,text,boolean,boolean)', 'save_material_copies(uuid,uuid,int,text[])', 'save_checkout_price(uuid,text,numeric,uuid,boolean)', 'set_checkout_campus(uuid,uuid,boolean)'] loop
    execute format('revoke all on function %s from public, anon', f); execute format('grant execute on function %s to authenticated', f);
  end loop;
end $$;

select _hand_functions_to_app();
