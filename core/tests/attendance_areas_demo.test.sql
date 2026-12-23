-- Attendance areas (0480) on the demo district: students are counted in blocks no one can read, a small group is never given
-- as a number, a what-if moves no one, and a map becomes current only when a person records that the Board adopted it.
\i supabase/seed/demo.sql
\i supabase/seed/demo_hiring.sql
\i supabase/seed/demo_campus.sql
\i supabase/seed/demo_students.sql
\i supabase/seed/demo_learning.sql
\i supabase/seed/demo_sis.sql
\i supabase/seed/demo_transportation.sql
\i supabase/seed/demo_forecast.sql
\i supabase/seed/demo_sites.sql
\i supabase/seed/demo_capital.sql
\i supabase/seed/demo_areas.sql

select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
insert into auth.users (id, is_anonymous) select md5('fd' || key)::uuid, true from demo_personas where person is not null;
insert into demo_sessions (auth_user_id, persona) select md5('fd' || key)::uuid, key from demo_personas where person is not null;
create function fd_as(p text) returns void language sql as $$ select set_config('request.jwt.claim.sub', md5('fd' || p)::uuid::text, false), set_config('request.jwt.claims', json_build_object('sub', md5('fd' || p)::uuid, 'role', 'authenticated')::text, false), set_config('k12.org', '', false); select null::void $$;
create function fd_s(p_screen text, p_ref text default null) returns jsonb language sql as $$ select shared_screen('student_records', 'Attendance areas', p_screen, p_ref, true) $$;
create function fd_find(j jsonb, p_title text) returns jsonb language sql as $$ select r from jsonb_array_elements(j -> 'sections') s, jsonb_array_elements(s -> 'rows') r where r ->> 'title' = p_title limit 1 $$;
create function fd_acts(j jsonb) returns text language sql as $$ select string_agg(a ->> 'id', ',' order by a ->> 'id') from jsonb_array_elements(j -> 'actions') a $$;
create function fd_today() returns date language sql security definer as $$ select _gov_today() $$;
create function fd_shut(p_sql text) returns boolean language plpgsql as $$ declare j jsonb; begin execute p_sql into j; return not coalesce((j ->> 'allowed')::boolean, false); exception when others then return true; end $$;
grant execute on function fd_shut(text) to authenticated;

grant execute on function fd_as(text), fd_s(text, text), fd_find(jsonb, text), fd_acts(jsonb), fd_today() to authenticated;
-- browsers read none of these tables, so the checks look through helpers that can
create function fd_map(p text) returns text language sql security definer as $$ select id from attendance_maps where status = p or id = p limit 1 $$;
create function fd_status(p text) returns text language sql security definer as $$ select status from attendance_maps where id = p $$;
create function fd_room(p text) returns int language sql security definer as $$ select k.students from campus_room k join records r on r.id = k.campus where r.key = p $$;
create function fd_count(p text, l text) returns int language sql security definer as $$ select count(*)::int from attendance_areas where map = p and level = l $$;
grant execute on function fd_map(text), fd_status(text), fd_room(text), fd_count(text, text) to authenticated;
set role authenticated;

-- ===== 1. What the map says =====
select fd_as('student_records_director');
select fd_s(null) as j \gset
select t_ok(:'j'::jsonb -> 'tiles' -> 2 ->> 'value' = '1' and fd_find(:'j', 'Pecan Grove Elementary (demo)') ->> 'tone' = 'bad', 'A campus with more students living in its area than it holds is marked');
select t_ok(jsonb_array_length(:'j'::jsonb -> 'map' -> 'areas') = 3 and jsonb_array_length(:'j'::jsonb -> 'map' -> 'campuses') = 3 and :'j'::jsonb -> 'map' ->> 'draw' is null, 'The map has the areas of one level and its campuses, and the current map is not drawn on');
select t_ok(not (:'j'::jsonb -> 'map')::text ~ 'students|block|home', 'and nothing about students is on it');
select t_ok(fd_room('PGE') = 420, 'How many students a campus holds came from Project Management by an event');
select t_ok((select count(*) from planning_blocks) = 0, 'No browser reads the blocks: one can stand for one home');
select t_ok(fd_find(fd_s(null, 'Elementary'), 'Riverbend Elementary (demo) to Lakeview Middle (demo)') ->> 'value' like '%\%', 'It shows which middle schools each area feeds');

-- ===== 2. A what-if =====
select fd_map('What if') as w, fd_map('Current') as c \gset
select fd_s(:'w' || ':Elementary') as k \gset
select t_ok(:'k'::jsonb ->> 'note' like '%moves no student%' and fd_find(:'k', 'Pecan Grove Elementary (demo) to Cypress Creek Elementary (demo)') is not null and :'k'::jsonb -> 'tiles' -> 2 ->> 'value' = '0', 'Moving the strip says who would change campus, and that Pecan Grove then fits');
select t_ok(:'k'::jsonb -> 'tiles' -> 0 ->> 'value' = :'j'::jsonb -> 'tiles' -> 0 ->> 'value', 'and no student is gained or lost');
select t_ok(save_attendance_area(:'c', (select id from records where key = 'PGE' and kind = 'location'), 'Elementary', '[[30,-97],[30,-96],[31,-96]]') ->> 'reason' like '%current map does not change by hand%', 'The current map is changed only through a what-if');
select (select id from records where key = 'PGE' and kind = 'location') as pge \gset
select t_ok(save_attendance_area(:'w', :'pge', 'Elementary', '[[30,-97],[30,-96]]') ->> 'reason' like '%three corners%' and save_attendance_area(:'w', :'pge', 'Elementary', '[[3000000,-97],[30,-96],[31,-96]]') ->> 'reason' like '%latitude, up to 90%' and save_attendance_area(:'w', :'pge', 'Elementary', null, E'30.1, -97\nnorth of the creek\n30.2, -97') ->> 'reason' like 'Line 2%', 'An area needs three real corners, and says which line is wrong');
select start_attendance_map('From the map office', extract(year from current_date)::int + 1) ->> 'id' as f \gset
select t_ok(load_attendance_areas(:'f', 'Elementary', '{"type":"FeatureCollection","features":[{"type":"Feature","properties":{"SCHOOL":"PGE"},"geometry":{"type":"Polygon","coordinates":[[[-97.06,30.93],[-97.018,30.93],[-97.018,30.966],[-97.06,30.966],[-97.06,30.93]],[[-97.05,30.94],[-97.04,30.94],[-97.04,30.95],[-97.05,30.94]]]}},{"type":"Feature","properties":{"SCHOOL":"Unknown Elementary"},"geometry":{"type":"Polygon","coordinates":[[[-97,30],[-96,30],[-96,31],[-97,30]]]}}]}')
  ->> 'say' = '1 area loaded. Not matched to a campus: Unknown Elementary. 1 hole inside areas left out: draw the area inside on its own.', 'A GeoJSON file loads, and what did not match is said');
select t_ok(fd_find(fd_s(:'f' || ':Elementary'), 'Pecan Grove Elementary (demo)') ->> 'value' = fd_find(:'j', 'Pecan Grove Elementary (demo)') ->> 'value', 'and counts the same students the drawn one did');
select t_ok((fd_s(:'f' || ':Elementary') -> 'tiles' -> 1 ->> 'tone') = 'bad', 'Students in no area are counted as such');
select t_ok(load_attendance_areas(:'f', 'Middle', '<?xml version="1.0" encoding="UTF-8"?><kml xmlns="http://www.opengis.net/kml/2.2"><Document><Placemark><name>Lakeview Middle (demo)</name><Polygon><outerBoundaryIs><LinearRing><coordinates>-97.06,30.93,0 -96.988,30.93,0 -96.988,30.966,0 -97.06,30.966,0 -97.06,30.93,0</coordinates></LinearRing></outerBoundaryIs></Polygon></Placemark></Document></kml>') ->> 'areas' = '1', 'A KML file loads too');
select t_ok(load_attendance_areas(:'f', 'Elementary', '{"type":"FeatureCollection","features":[{"type":"Feature","properties":{"n":"PGE"},"geometry":{"type":"Polygon","coordinates":[[[3101234.5,13801234.1],[3101934.5,13801234.1],[3101934.5,13802234.1],[3101234.5,13801234.1]]]}}]}') ->> 'reason' like '%WGS 84%' and load_attendance_areas(:'f', 'Elementary', 'PK' || repeat('x', 40)) ->> 'reason' like '%GeoJSON and KML%', 'A file in another map system, or of another kind, is refused in words to pass on');
select t_ok(fd_count(:'f', 'Elementary') = 1, 'and what was there stays');

-- ===== 3. Small groups, and homes on file =====
select save_attendance_area(:'f', :'pge', 'High', '[[30.9295,-97.0605],[30.9295,-97.0535],[30.9365,-97.0535],[30.9365,-97.0605]]');
reset role; select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
update planning_blocks set students = 4 where block = 'B-001';
set role authenticated; select fd_as('student_records_director');
select t_ok(fd_find(fd_s(:'f' || ':High'), 'Pecan Grove Elementary (demo)') ->> 'value' = 'Fewer than 10' and fd_find(fd_s(:'f' || ':High'), 'Pecan Grove Elementary (demo)') ->> 'status' is null, 'A group under ten is never given as a number, nor as a share of anything');
select t_ok(count_homes_into_blocks() ->> 'reason' like '%not replaced%', 'The district''s own file of blocks is not replaced by the homes on file');
reset role; select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
delete from planning_blocks;
set role authenticated; select fd_as('student_records_director');
select t_ok(count_homes_into_blocks() ->> 'say' like '%counted in%', 'Without one, the homes Transportation keeps are counted');
reset role; select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
select t_ok((select sum(students) from planning_blocks) = (select count(*) from tr_riders r join students s on s.id = r.student where r.org_id = current_org() and r.home_lat is not null and s.status = 'enrolled' and _aa_level(s.grade) is not null) and not exists (select 1 from planning_blocks b join tr_riders r on r.home_lat = b.lat and r.home_lng = b.lng), 'every one once, and no block sits on a home');
select t_ok(not has_function_privilege('authenticated', 'transportation_home_blocks()', 'execute') and not has_function_privilege('anon', 'student_attendance_areas_screen(jsonb)', 'execute'), 'and no browser can ask for the homes');
create temp table campus_before as select id, campus from students;

-- ===== 4. Adopting =====
set role authenticated;
select fd_as('student_records_office');
select t_ok(coalesce(adopt_attendance_map(:'w', fd_today()) ->> 'allowed', 'false') = 'false', 'Only the director records an adopted map');
select fd_as('student_records_director');
select t_ok(not t_allowed(adopt_attendance_map(:'w', fd_today() + 1)) and t_allowed(adopt_attendance_map(:'w', fd_today())), 'on the day the Board did');
select t_ok(fd_status(:'w') = 'Current' and fd_status(:'c') = 'Past', 'It is the current map, and the one before it is kept');
reset role;
select t_ok(not exists (select 1 from students s join campus_before b using (id) where s.campus is distinct from b.campus), 'and no student''s campus changed');
set role authenticated;
select fd_as('student_records_principal');
select t_ok(fd_s(null) ->> 'allowed' = 'false' and (select count(*) from attendance_maps) = 0 and not t_allowed(start_attendance_map('Mine', 2027)), 'A principal does not plan areas');
select fd_as('supt_student_records');
select t_ok(not jsonb_path_exists(fd_s(null), '$.**.actions[*]') and not t_allowed(start_attendance_map('Theirs', 2027)) and not t_allowed(adopt_attendance_map(:'f', fd_today())), 'The superintendent changes nothing');
reset role;
