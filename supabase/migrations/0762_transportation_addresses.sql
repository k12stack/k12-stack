-- 0762 Transportation Stack: addresses into points, and homes placed a campus at a time (docs/work-orders/2026-12-24-transportation-real-roads.md).
-- Module `transportation`.
--
-- What this is: an address book a district loads (the address points its 9-1-1 district or the State publishes, free),
-- a lookup in this database, and one button that gives every rider of a campus a home point from the address Student
-- Records already shares.
--
-- Rules of the stack, set here:
--   * No address leaves. The book comes to the addresses: nothing here calls a map company or any outside service.
--   * Transportation keeps no address. The lookup reads it, keeps the point it stands for, and forgets it. What is
--     kept beside the point is whether it was found and why not, in words that name no street.
--   * An address a family asked to keep confidential is not shared by Student Records, so it is never looked up. The
--     list says "no address is shared" for it and for a missing one alike.
--   * A point a person entered is never replaced by a lookup.
--   * A house number the book does not have is placed between its neighbors and marked for a person to look at.

-- ------------------------------------------------------------------ tables
create table tr_address_files (
  id uuid primary key default gen_random_uuid(), source text not null check (length(trim(source)) between 3 and 120), made_on date, credit text check (length(credit) <= 200),
  state text not null default 'Loading' check (state in ('Loading', 'Ready', 'In use', 'Replaced')), streets int not null default 0, points int not null default 0,
  worker uuid references tr_workers(id) on delete set null, started_at timestamptz not null default now(), ready_at timestamptz,
  used_by uuid references people(id), used_at timestamptz, sample boolean not null default false
);
-- One street in one ZIP code with its house numbers in order, and each one's point in millionths of a degree. One row holds a whole street, so 300,000 addresses take a few megabytes.
create table tr_address_streets (
  id uuid primary key default gen_random_uuid(), file uuid not null references tr_address_files(id) on delete cascade,
  key text not null, core text not null, name text not null, city text, zip text, numbers int[] not null, lats int[] not null, lngs int[] not null,
  check (cardinality(numbers) = cardinality(lats) and cardinality(lats) = cardinality(lngs))
);
create table tr_home_lookups (
  rider uuid primary key references tr_riders(id) on delete cascade, result text not null check (result in ('Placed', 'Look at this', 'Not found', 'No address')),
  why text, mark text, looked_by uuid references people(id), looked_at timestamptz not null default now()      -- mark: tells a changed address from the same one. Never the address.
);
select _org_table(t) from unnest(array['tr_address_files', 'tr_address_streets', 'tr_home_lookups']::regclass[]) t;
select _legal_hold_guard_on(t) from unnest(array['tr_address_files', 'tr_home_lookups']::regclass[]) t;
create unique index tr_address_files_in_use on tr_address_files (org_id) where state = 'In use';
create index on tr_address_files (worker);
create index on tr_address_files (used_by);
create index on tr_home_lookups (looked_by);
create index on tr_address_streets (file, key);
create index on tr_address_streets (file, core);
revoke select on tr_address_files, tr_address_streets, tr_home_lookups from authenticated;

alter table tr_riders drop constraint tr_riders_home_source_check;
alter table tr_riders add constraint tr_riders_home_source_check check (home_source in ('Entered by a person', 'Imported with the address', 'Address lookup', 'Made up for the demo'));

-- ------------------------------------------------------------------ loading (the worker's door)
-- Rows are [street name, city, zip, [house numbers], [latitudes], [longitudes]], points in millionths of a degree. A street in one ZIP code comes whole, in one row.
create or replace function _tr_address_rows(p_file uuid, p_rows jsonb) returns int language plpgsql security definer set search_path = public as $$
declare n_ int;
begin
  insert into tr_address_streets (file, key, core, name, city, zip, numbers, lats, lngs)
  select p_file, k.key, _tr_street_core(k.key), left(trim(r ->> 0), 80), left(nullif(upper(trim(r ->> 1)), ''), 60), substring(r ->> 2 from '^\d{5}'), p.n, p.la, p.lo
    from jsonb_array_elements(p_rows) r cross join lateral (select _tr_street_key(left(r ->> 0, 80)) as key) k
    cross join lateral (select array_agg(n.v::int order by n.v::int, n.o) n, array_agg(a.v::int order by n.v::int, n.o) la, array_agg(o.v::int order by n.v::int, n.o) lo
                          from jsonb_array_elements_text(r -> 3) with ordinality n(v, o) join jsonb_array_elements_text(r -> 4) with ordinality a(v, o) using (o)
                          join jsonb_array_elements_text(r -> 5) with ordinality o(v, o) using (o)) p
   where k.key is not null and p.n is not null;
  get diagnostics n_ = row_count;
  return n_;
end $$;
create or replace function tr_worker_addresses(p_org uuid, p_worker uuid, p_step text, p_body jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare f tr_address_files; pts int; strs int;
begin
  perform set_config('k12.org', p_org::text, true);
  update tr_workers set last_seen = now() where id = p_worker and org_id = p_org and revoked_at is null;
  if not found then return jsonb_build_object('error', 'Unknown or removed routing worker.'); end if;
  if p_step = 'start' then
    if length(trim(coalesce(p_body ->> 'source', ''))) not between 3 and 120 then return jsonb_build_object('error', 'Say where the addresses come from.'); end if;
    delete from tr_address_files where state <> 'In use';
    insert into tr_address_files (source, made_on, credit, worker) values (trim(p_body ->> 'source'),
      case when p_body ->> 'made_on' ~ '^\d{4}-\d\d-\d\d$' then (p_body ->> 'made_on')::date end, left(nullif(trim(p_body ->> 'credit'), ''), 200), p_worker) returning * into f;
    return jsonb_build_object('file', f.id);
  end if;
  select * into f from tr_address_files where id::text = p_body ->> 'file' and state = 'Loading' for update;
  if not found then return jsonb_build_object('error', 'That address book is not being loaded. Start again.'); end if;
  if p_step = 'rows' then
    if jsonb_typeof(p_body -> 'rows') is distinct from 'array' or jsonb_array_length(p_body -> 'rows') not between 1 and 5000 then return jsonb_build_object('error', 'Send 1 to 5000 streets at a time.'); end if;
    strs := _tr_address_rows(f.id, p_body -> 'rows');
    if (select sum(cardinality(numbers)) from tr_address_streets where file = f.id) > 750000 then                -- a large county's
      delete from tr_address_files where id = f.id;
      return jsonb_build_object('error', 'That is more than 750,000 addresses. Cut the file to the district and a few miles around it.'); end if;
    return jsonb_build_object('kept', strs);
  elsif p_step = 'finish' then
    select count(*), coalesce(sum(cardinality(numbers)), 0) into strs, pts from tr_address_streets where file = f.id;
    if pts = 0 then return jsonb_build_object('error', 'No addresses were loaded.'); end if;
    if (p_body ->> 'points')::int is distinct from pts then return jsonb_build_object('error', format('%s addresses were sent and %s arrived. Start again.', p_body ->> 'points', pts)); end if;
    update tr_address_files set state = 'Ready', ready_at = now(), streets = strs, points = pts where id = f.id;
    return jsonb_build_object('ready', true, 'points', pts);
  end if;
  return jsonb_build_object('error', 'Unknown step.');
end $$;
create or replace function tr_use_address_file(p_book uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('transportation.route.manage', 'transportation'); f tr_address_files;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into f from tr_address_files where id = p_book for update;
  if not found or f.state not in ('Ready', 'Replaced') then return refuse('transportation.route.manage', 'That address book is not ready to use.'); end if;
  update tr_address_files set state = 'Replaced' where state = 'In use';
  update tr_address_files set state = 'In use', used_by = current_person_id(), used_at = now() where id = p_book;
  perform write_audit('transportation.address_book.use', 'Allowed', format('file=%s; source=%s; addresses=%s', p_book, f.source, f.points));
  return a || jsonb_build_object('file', p_book);
end $$;
create or replace function tr_remove_address_file(p_book uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('transportation.route.manage', 'transportation'); h text;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  begin
    delete from tr_address_files where id = p_book;
    if not found then return refuse('transportation.route.manage', 'No such address book.'); end if;
  exception when raise_exception then
    get stacked diagnostics h = pg_exception_hint;
    if h = 'legal_hold' then return refuse('transportation.route.manage', 'A legal hold covers this address book.'); end if;
    raise;
  end;
  perform write_audit('transportation.address_book.remove', 'Allowed', format('file=%s', p_book));
  return a || jsonb_build_object('file', p_book);
end $$;

-- ------------------------------------------------------------------ the lookup
-- "1204 N. Elm Street, Apt 5, Rosewood, TX 77001" into its house number, street, city and ZIP code.
create or replace function _tr_address_parts(p text, out num int, out key text, out city text, out zip text) language plpgsql immutable set search_path = public as $$
declare t text := upper(regexp_replace(trim(coalesce(p, '')), '\s+', ' ', 'g')); st text; w text[]; i int; cut int;
begin
  zip := substring(t from '(\d{5})(?:-\d{4})?\s*$');
  t := trim(both ' ,' from regexp_replace(t, ',?\s*(TX|TEXAS)?\.?,?\s*(\d{5}(-\d{4})?)?\s*$', ''));
  if t ~ '^P\.? ?O\.? ?BOX' then return; end if;
  num := case when t ~ '^\d{1,7}\M' or t ~ '^\d{1,7}[A-Z]?(-\d+)? ' then substring(t from '^\d{1,7}')::int end;
  if num is null then return; end if;
  t := trim(regexp_replace(t, '^\d+[A-Z]?(-\d+)?( 1/2)?[ ,]+', ''));
  st := trim(split_part(t, ',', 1));
  if position(',' in t) > 0 then city := nullif(trim(regexp_replace(t, '^.*,', '')), ''); end if;
  st := trim(regexp_replace(st, '\s*(\mAPT\M|\mAPARTMENT\M|\mUNIT\M|\mSTE\M|\mSUITE\M|\mLOT\M|\mBLDG\M|\mBUILDING\M|\mTRLR\M|\mSPC\M|\mRM\M|#).*$', ''));
  if position(',' in t) = 0 then                                      -- no comma: the street ends at its type, and what follows is the city
    w := string_to_array(st, ' ');
    for i in 2 .. cardinality(w) loop
      if _tr_street_type(w[i]) in ('ST', 'RD', 'DR', 'LN', 'CT', 'CIR', 'BLVD', 'AVE', 'PKWY', 'PL', 'TRL', 'TER', 'CV', 'XING', 'SQ', 'FWY', 'LOOP', 'WAY') then cut := i; end if;
    end loop;
    if cut is not null and cut < cardinality(w) then
      if w[cut + 1] in ('N', 'S', 'E', 'W', 'NORTH', 'SOUTH', 'EAST', 'WEST') then cut := cut + 1; end if;
      city := nullif(array_to_string(w[cut + 1:], ' '), ''); st := array_to_string(w[:cut], ' ');
    end if;
  end if;
  key := _tr_street_key(st);
end $$;
-- Where an address is, from the book in use. how is Exact, Between its neighbors, or empty with why.
create or replace function _tr_address_point(p text, out lat numeric, out lng numeric, out how text, out why text) language plpgsql stable security definer set search_path = public as $$
declare f uuid := (select id from tr_address_files where state = 'In use'); a record; s record; n_ int; i int; lo int; hi int; la numeric; ln numeric; pass int; frac numeric;
begin
  if f is null then why := 'No address book is in use yet.'; return; end if;
  select * into a from _tr_address_parts(p);
  if a.key is null then why := 'This is not a street address with a house number.'; return; end if;
  for pass in 1 .. 2 loop                                               -- the full street name, then the name without its type
    n_ := 0;
    for s in select x.*, coalesce(x.zip = a.zip, false) same_zip, coalesce(x.city = a.city, false) same_city from tr_address_streets x
              where x.file = f and case when pass = 1 then x.key = a.key else x.core = _tr_street_core(a.key) end and a.num = any (x.numbers) loop
      i := array_position(s.numbers, a.num);
      if s.same_zip or (a.zip is null and s.same_city) then
        if n_ > 0 and how is not null and _tr_miles(lat, lng, s.lats[i] / 1e6, s.lngs[i] / 1e6) > 0.1 then lat := null; lng := null; how := null; why := 'More than one place has this address. A person chooses.'; return; end if;
        lat := s.lats[i] / 1e6; lng := s.lngs[i] / 1e6; how := 'Exact'; n_ := n_ + 1;
      elsif how is null then la := s.lats[i] / 1e6; ln := s.lngs[i] / 1e6; n_ := n_ + 1; end if;
    end loop;
    if how is not null then return; end if;
    if n_ = 1 then lat := la; lng := ln; how := case when a.zip is null and a.city is null then 'Exact' else 'Another ZIP code' end;
      if how <> 'Exact' then why := 'The book has this address in another ZIP code. Check it.'; end if; return; end if;
    if n_ > 1 then why := 'More than one place has this address. A person chooses.'; return; end if;
    -- not in the book: between the nearest house numbers on the same side of the same street
    select x.* into s from tr_address_streets x where x.file = f and case when pass = 1 then x.key = a.key else x.core = _tr_street_core(a.key) end and (x.zip = a.zip or (a.zip is null and x.city = a.city))
      and exists (select 1 from unnest(x.numbers) v where v between a.num - 200 and a.num + 200) order by x.id limit 1;
    if found then
      select max(o) filter (where v < a.num), min(o) filter (where v > a.num) into lo, hi from unnest(s.numbers) with ordinality u(v, o) where v % 2 = a.num % 2 and abs(v - a.num) <= 200;
      if lo is not null and hi is not null then
        frac := (a.num - s.numbers[lo])::numeric / (s.numbers[hi] - s.numbers[lo]);
        lat := round((s.lats[lo] + frac * (s.lats[hi] - s.lats[lo])) / 1e6, 6); lng := round((s.lngs[lo] + frac * (s.lngs[hi] - s.lngs[lo])) / 1e6, 6);
        how := 'Between its neighbors'; why := 'The house number is not in the book, so the point is between its neighbors. Check it.'; return;
      end if;
    end if;
  end loop;
  why := case when exists (select 1 from tr_address_streets x where x.file = f and (x.key = a.key or x.core = _tr_street_core(a.key))) then 'The book has the street and not this house number.' else 'The book has no street of that name.' end;
end $$;

-- Where a stop could go: an address, or the corner of two streets ("Elm St and 3rd St").
create or replace function tr_find_place(p_text text) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare q text := trim(coalesce(p_text, '')); m uuid := _tr_road_map(); w text[]; r record; k1 text; k2 text; found_ jsonb;
begin
  if not _tr_can('transportation.route.manage') then return null; end if;
  if length(q) < 3 then return jsonb_build_object('allowed', false, 'reason', 'Type an address, or two streets with "and" between them.'); end if;
  w := regexp_split_to_array(q, '\s+(?:and|at|&)\s+|\s*[&/]\s*', 'i');
  if cardinality(w) = 2 and q !~ '^\d+\s+\D' then
    if m is null then return jsonb_build_object('allowed', false, 'reason', 'A corner is found on the road map, and none is in use yet.'); end if;
    k1 := _tr_street_key(split_part(w[1], ',', 1)); k2 := _tr_street_key(split_part(w[2], ',', 1));
    with one as (select n, name, street, a, b, line from tr_road_segments where map = m and (street = k1 or (_tr_street_core(street) = _tr_street_core(k1) and street like _tr_street_core(k1) || '%'))),
         two as (select n, name, street, a, b from tr_road_segments where map = m and (street = k2 or (_tr_street_core(street) = _tr_street_core(k2) and street like _tr_street_core(k2) || '%'))),
         ends as (select a p, name, line[1] la, line[2] lo from one union select b, name, line[cardinality(line) - 1], line[cardinality(line)] from one),
         hit as (select distinct on (ends.la / 3000, ends.lo / 3000) ends.la / 1e6 lat, ends.lo / 1e6 lng, ends.name || ' and ' || two.name as label from ends join two on ends.p in (two.a, two.b) and two.name <> ends.name)
    select jsonb_agg(jsonb_build_object('lat', round(lat::numeric, 6), 'lng', round(lng::numeric, 6), 'label', label, 'how', 'Corner on the road map')) into found_ from (select * from hit limit 5) h;
    if found_ is null then return jsonb_build_object('allowed', false, 'reason', 'Those two streets do not meet on the road map. Check the names.'); end if;
    return jsonb_build_object('allowed', true, 'places', found_);
  end if;
  select * into r from _tr_address_point(q);
  if r.how is null then return jsonb_build_object('allowed', false, 'reason', r.why); end if;
  return jsonb_build_object('allowed', true, 'places', jsonb_build_array(jsonb_build_object('lat', r.lat, 'lng', r.lng, 'label', q, 'how', r.how, 'note', r.why)));
end $$;

-- ------------------------------------------------------------------ homes, a campus at a time
create or replace function _tr_place(p_rider uuid, p_address text) returns text language plpgsql security definer set search_path = public as $$
declare r tr_riders; f record; res text; mk text := md5(coalesce(upper(regexp_replace(trim(p_address), '\s+', ' ', 'g')), ''));
begin
  select * into r from tr_riders where id = p_rider;
  if nullif(trim(p_address), '') is null then
    insert into tr_home_lookups as x (rider, result, why, mark, looked_by, looked_at) values (p_rider, 'No address', 'No address is shared for this rider. A person enters the home point.', mk, current_person_id(), now())
      on conflict (rider) do update set result = excluded.result, why = excluded.why, mark = excluded.mark, looked_by = excluded.looked_by, looked_at = excluded.looked_at;
    return 'No address';
  end if;
  select * into f from _tr_address_point(p_address);
  res := case when f.how = 'Exact' then 'Placed' when f.how is not null then 'Look at this' else 'Not found' end;
  if f.how is not null then update tr_riders set home_lat = f.lat, home_lng = f.lng, home_source = 'Address lookup' where id = p_rider;
  elsif r.home_source = 'Address lookup' then update tr_riders set home_lat = null, home_lng = null, home_source = null where id = p_rider; end if;      -- an old address's point does not stand for a new address
  insert into tr_home_lookups as x (rider, result, why, mark, looked_by, looked_at) values (p_rider, res, f.why, mk, current_person_id(), now())
    on conflict (rider) do update set result = excluded.result, why = excluded.why, mark = excluded.mark, looked_by = excluded.looked_by, looked_at = excluded.looked_at;
  return res;
end $$;
create or replace function tr_place_homes(p_campus uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('transportation.route.manage', 'transportation'); sh jsonb; r record; t0 timestamptz := clock_timestamp(); c jsonb := '{}'; res text; done int := 0; left_ int := 0;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if p_campus is null or not _tr_campus_ok(p_campus) then return refuse('transportation.route.manage', 'Choose a campus.'); end if;
  if not exists (select 1 from tr_address_files where state = 'In use') then return refuse('transportation.route.manage', 'No address book is in use yet. One is loaded and put in use on the Map screen.'); end if;
  sh := student_share('transportation.riders', jsonb_build_object('campus', p_campus));
  if not (sh ->> 'allowed')::boolean then return refuse('transportation.route.manage', sh ->> 'reason'); end if;
  for r in select k.id, x.j ->> 'address' as address from jsonb_array_elements(sh -> 'rows') x(j) join tr_riders k on k.student::text = x.j ->> 'student' left join tr_home_lookups l on l.rider = k.id
            where k.enrolled and (k.home_lat is null or k.home_source = 'Address lookup')
              and (l.rider is null or l.mark is distinct from md5(coalesce(upper(regexp_replace(trim(x.j ->> 'address'), '\s+', ' ', 'g')), ''))
                   or (l.result in ('Look at this', 'Not found') and l.looked_at < (select used_at from tr_address_files where state = 'In use'))) order by k.id loop
    if clock_timestamp() > t0 + interval '5 seconds' then left_ := left_ + 1; continue; end if;
    res := _tr_place(r.id, r.address); done := done + 1;
    c := c || jsonb_build_object(res, coalesce((c ->> res)::int, 0) + 1);
  end loop;
  if done > 0 then perform write_audit('transportation.homes.place', 'Allowed', format('campus=%s; riders=%s', coalesce(_tr_campus_name(p_campus), p_campus::text), done)); end if;
  return a || jsonb_build_object('looked_up', done, 'left', left_, 'placed', coalesce((c ->> 'Placed')::int, 0), 'look', coalesce((c ->> 'Look at this')::int, 0), 'not_found', coalesce((c ->> 'Not found')::int, 0), 'no_address', coalesce((c ->> 'No address')::int, 0));
end $$;
-- A point a person sets, or says is right, settles what the lookup left open.
create or replace function _tr_home_settled() returns trigger language plpgsql security definer set search_path = public as $$
begin
  if new.home_source is distinct from 'Address lookup' then delete from tr_home_lookups where rider = new.id; end if;
  return new;
end $$;
create trigger tr_home_settled after update of home_lat, home_lng, home_source on tr_riders for each row execute function _tr_home_settled();

-- ------------------------------------------------------------------ homes from a file: where Student Records is off, or to give points a district already has
create or replace function _load_home(r jsonb) returns text language plpgsql security definer set search_path = public as $$
declare rid uuid; la numeric := _cell(r, 'latitude')::numeric; lo numeric := _cell(r, 'longitude')::numeric; res text;
begin
  select k.id into rid from tr_riders k join students s on s.id = k.student where s.local_id = _cell(r, 'student_id');
  if rid is null then raise exception 'Student % is not on the riders list.', _cell(r, 'student_id'); end if;
  if (la is null) <> (lo is null) then raise exception 'Give both the latitude and the longitude, or neither.'; end if;
  if la is not null then
    perform _ok(tr_set_home_point(rid, la, lo, 'Imported with the address'));
    return 'Student ' || _cell(r, 'student_id') || ' has a home point';
  end if;
  if _cell(r, 'address') is null then raise exception 'Give an address, or a latitude and a longitude.'; end if;
  perform _ok(authorize('transportation.route.manage', 'transportation'));
  res := _tr_place(rid, _cell(r, 'address'));
  if res = 'Not found' then raise exception 'The address of student % was not found. %', _cell(r, 'student_id'), (select why from tr_home_lookups where rider = rid); end if;
  return 'Student ' || _cell(r, 'student_id') || case when res = 'Placed' then ' has a home point' else ' has a home point to look at' end;
end $$;

-- ------------------------------------------------------------------ where homes and distances stand
create or replace function tr_homes() returns jsonb language plpgsql stable security definer set search_path = public as $$
declare m uuid := _tr_road_map(); near_ numeric := _tr_setting_num('transportation_close_miles', 0, 0.5, 0.1);
begin
  if not _tr_can('transportation.view') then return null; end if;
  return (with camp as materialized (select u.location as id, _tr_campus_name(u.location) as name, cp.lat, cp.lng, cp.landmark from org_units u cross join lateral _tr_campus_point(u.location) cp where u.kind = 'campus' and u.location is not null),
    x as (select r.id, r.campus, r.home_lat is not null as home, l.result, e.id as e, e.category, e.state, e.measured_how, e.distance_miles, e.recorded_by, y.miles,
                 y.rider is not null and y.map = m and y.campus_lat = c.lat and y.campus_lng = c.lng as fresh, y.problem
            from tr_riders r left join camp c on c.id = r.campus left join tr_home_lookups l on l.rider = r.id left join tr_eligibility e on e.rider = r.id and e.current left join tr_road_measures y on y.rider = r.id where r.enrolled),
    q as (select x.campus, count(*) riders, count(*) filter (where home) homes, count(*) filter (where result = 'Look at this') look, count(*) filter (where result = 'Not found') not_found, count(*) filter (where result = 'No address') no_address,
                 count(*) filter (where fresh) measured, count(*) filter (where fresh and problem is null and x.miles >= 2) two_plus, count(*) filter (where fresh and problem is null and abs(x.miles - 2) <= near_) close_, count(*) filter (where fresh and problem is not null) problems,
                 count(*) filter (where fresh and problem is null and x.miles >= 2 and abs(x.miles - 2) > near_ and (e is null or (state = 'Pause and confirm' and category = 'Two or more miles' and measured_how in ('Built-in estimate', 'Not measured')))) to_record,
                 count(*) filter (where state = 'Pause and confirm' and category = 'Two or more miles' and measured_how = 'Measured on the road map' and fresh and problem is null and x.miles = distance_miles) to_confirm,
                 count(*) filter (where state = 'Pause and confirm' and category = 'Two or more miles' and measured_how = 'Measured on the road map' and fresh and problem is null and x.miles = distance_miles and recorded_by is not distinct from current_person_id()) yours,
                 count(*) filter (where state = 'Confirmed' and fresh and problem is null and abs(x.miles - 2) > near_ and ((category = 'Two or more miles' and x.miles < 2) or (category in ('Hazardous area', 'Not eligible') and x.miles >= 2))) differs
            from x group by x.campus)
  select jsonb_build_object('allowed', true, 'can_place', _tr_can('transportation.route.manage'), 'can_measure', _tr_can('transportation.eligibility.record'), 'can_confirm', _tr_can('transportation.eligibility.confirm'),
      'can_load', _tr_can('transportation.scenario.manage'), 'riders', (select coalesce(sum(riders), 0) from q),
      'road_maps', (select coalesce(jsonb_agg(jsonb_build_object('id', t.id, 'source', t.source, 'made_on', t.made_on, 'credit', t.credit, 'state', t.state, 'roads', t.segments, 'miles', t.miles, 'ready_at', t.ready_at, 'started_at', t.started_at,
                       'used_by', _tr_person(t.used_by), 'used_at', t.used_at, 'sample', t.sample, 'box', case when t.south is not null then jsonb_build_array(t.south, t.west, t.north, t.east) end) order by (t.state = 'In use') desc, t.started_at desc), '[]') from tr_road_maps t),
      'address_books', (select coalesce(jsonb_agg(jsonb_build_object('id', t.id, 'source', t.source, 'made_on', t.made_on, 'credit', t.credit, 'state', t.state, 'addresses', t.points, 'streets', t.streets, 'ready_at', t.ready_at, 'started_at', t.started_at,
                       'used_by', _tr_person(t.used_by), 'used_at', t.used_at, 'sample', t.sample) order by (t.state = 'In use') desc, t.started_at desc), '[]') from tr_address_files t),
      'campuses', (select coalesce(jsonb_agg(jsonb_build_object('id', c.id, 'name', c.name, 'has_point', c.lat is not null, 'landmark', c.landmark, 'riders', q.riders, 'homes', q.homes, 'look', q.look, 'not_found', q.not_found, 'no_address', q.no_address,
                       'measured', q.measured, 'two_plus', q.two_plus, 'close', q.close_, 'problems', q.problems, 'to_record', q.to_record, 'to_confirm', q.to_confirm, 'yours', q.yours, 'differs', q.differs) order by c.name), '[]') from camp c join q on q.campus = c.id),
      'close_miles', near_,
      'note', 'Homes, addresses and roads stay in this district''s own database. Distance runs from the campus landmark to the public road nearest the home, by the shortest way along public roads that a vehicle may drive. A road map can be wrong, so a person records the category and a second person confirms it.',
      'rule', _tr_rule('guide.distance')));
end $$;
-- The riders of a campus a person needs to look at, by name, and why. Never where a home is.
create or replace function tr_homes_to_look(p_campus uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare sh jsonb; names jsonb := '{}'; near_ numeric := _tr_setting_num('transportation_close_miles', 0, 0.5, 0.1);
begin
  if not _tr_can('transportation.view') then return null; end if;
  sh := student_share('transportation.riders', jsonb_build_object('campus', p_campus));
  if (sh ->> 'allowed')::boolean then select coalesce(jsonb_object_agg(x ->> 'student', jsonb_build_object('name', x ->> 'name', 'grade', x ->> 'grade')), '{}') into names from jsonb_array_elements(sh -> 'rows') x; end if;
  return (select jsonb_build_object('allowed', true, 'campus', p_campus, 'campus_name', _tr_campus_name(p_campus), 'riders', coalesce(jsonb_agg(jsonb_build_object('rider', q.id, 'name', names #>> array[q.student::text, 'name'], 'grade', names #>> array[q.student::text, 'grade'],
        'what', q.what, 'why', q.why, 'miles', q.miles) order by q.o, names #>> array[q.student::text, 'name'], q.id), '[]')) from (
    select r.id, r.student, n.miles, w.* from tr_riders r left join tr_home_lookups l on l.rider = r.id left join tr_eligibility e on e.rider = r.id and e.current cross join lateral _tr_measure_now(r.id) n
      cross join lateral (values
        (1, 'Home point', case when r.home_lat is null and l.result in ('Not found', 'No address') then l.why end),
        (2, 'Home point', case when l.result = 'Look at this' then l.why end),
        (3, 'Distance', case when (n.x).problem is not null and n.why is not null then n.why end),
        (4, 'Distance', case when n.close_ and not coalesce(e.state = 'Confirmed' and e.measured_how in ('Measured on a map by a person', 'Driven and read from the odometer'), false) then format('The road map shows %s miles, within %s of two. Measure it by hand.', _tr_fmt_miles(n.miles), near_) end),
        (5, 'Category', case when n.why is null and not n.close_ and e.state = 'Confirmed' and ((e.category = 'Two or more miles' and n.miles < 2) or (e.category in ('Hazardous area', 'Not eligible') and n.miles >= 2))
             then format('Confirmed as %s, and the road map shows %s miles.', e.category, _tr_fmt_miles(n.miles)) end)) w(o, what, why)
     where r.campus = p_campus and r.enrolled and w.why is not null) q);
end $$;
-- A person looked at a point the lookup marked and it is right.
create or replace function tr_home_ok(p_rider uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('transportation.route.manage', 'transportation');
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  update tr_home_lookups set result = 'Placed', why = null, looked_by = current_person_id(), looked_at = now() where rider = p_rider and result = 'Look at this';
  if not found then return refuse('transportation.route.manage', 'Nothing is waiting to be looked at for this rider''s home point.'); end if;
  return a || jsonb_build_object('rider', p_rider);
end $$;

-- ------------------------------------------------------------------ the sheet, as scripts/import_spec.py has it
create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text, p_times int default 1) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> p_times then raise exception 'transportation addresses: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;
select pg_temp.swap('_import_row(text,jsonb)', $x$  when 'transportation_riders' then$x$, $x$  when 'transportation_homes' then return _load_home(r);
  when 'transportation_riders' then$x$);
insert into import_kinds (kind, title, description, who, columns, sort) values
  ('transportation_homes', 'Riders'' home points', 'Where riders live, to measure how far each is from the campus. Give a latitude and a longitude, or an address to look up in the district''s own address book. The address is used to find the point and is not kept. Where Student Records is on, press Place homes on the Riders screen instead: it reads the addresses already there.', 'Transportation (Specialist and above)', '[{"name": "student_id", "required": true, "type": "text", "help": "The district''s student number. The student must already be on the riders list.", "example": "S100245"}, {"name": "address", "required": false, "type": "text", "help": "House number, street, city and ZIP code. Leave blank when you give the point.", "example": "1204 Elm Street, Rosewood, TX 77001"}, {"name": "latitude", "required": false, "type": "number", "help": "In decimal degrees. Both or neither.", "example": ""}, {"name": "longitude", "required": false, "type": "number", "help": "In decimal degrees. West is negative.", "example": ""}]'::jsonb, 122)
on conflict (kind) do update set title = excluded.title, description = excluded.description, who = excluded.who, columns = excluded.columns, sort = excluded.sort;
insert into app_stack_imports (stack, kind) values ('transportation', 'transportation_homes') on conflict do nothing;
update import_kinds set in_pieces = true where kind = 'transportation_homes';

revoke all on function _tr_address_rows(uuid, jsonb), _tr_address_parts(text), _tr_address_point(text), _tr_place(uuid, text), _tr_home_settled(), _load_home(jsonb) from public, anon, authenticated;
revoke all on function tr_worker_addresses(uuid, uuid, text, jsonb) from public, anon, authenticated;
grant execute on function tr_worker_addresses(uuid, uuid, text, jsonb) to service_role;

select _hand_functions_to_app();
