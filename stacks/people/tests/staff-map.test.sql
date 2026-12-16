-- 0232 Staff location, shared by choice. PERSONAL LOCATION. A person's last position, sent by their phone only while
-- they share and only in work hours, shown only to the people above them in their own reporting line.
-- Run: core/tests/run.sh stacks/people/tests/staff-map.test.sql
--
-- Tom reports to Mike, who reports to Dana (Director of Maintenance), who reports to Owen (COO). Sara also reports to
-- Mike. Rex directs Facility Rentals, outside the maintenance line.
\set TOM  '00000000-0000-0000-0000-000000000011'
\set SARA '00000000-0000-0000-0000-000000000008'
\set MIKE '00000000-0000-0000-0000-000000000006'
\set DANA '00000000-0000-0000-0000-000000000005'
\set OWEN '00000000-0000-0000-0000-000000000004'
\set REX  '00000000-0000-0000-0000-000000000017'
\set TIA  '00000000-0000-0000-0000-000000000009'
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);

select t_ok((select value from settings where key = 'staff_location_sharing') = 'true'::jsonb
            and (select owner from settings where key = 'staff_location_sharing') = 'department:human_resources',
  'The district switch is on, and Human Resources owns it');
-- All day, every day, so the test does not depend on the clock. The hours are tested below.
update settings set value = '0' where key = 'staff_location_start_hour';
update settings set value = '24' where key = 'staff_location_end_hour';
update settings set value = 'true' where key = 'staff_location_weekends';

-- ===== Off until the person turns it on =====
set role authenticated;
select set_config('request.jwt.claim.sub', :'TOM', false);
select t_ok(not (my_location_sharing() ->> 'on')::boolean and (my_location_sharing() ->> 'supervisor') = 'Mike Lowe',
  'Tom is not sharing, and the phone can tell him who would see him');
select t_ok((share_my_location(29.6, -95.6, 10) ->> 'reason') like 'Location sharing is off for you%'
            and (share_my_location(29.6, -95.6, 10) ->> 'sharing_off')::boolean, 'His phone cannot send a position before he chooses to, and is told sharing is off');
select t_ok(t_allowed(share_location_with_supervisors(true)) and (my_location_sharing() ->> 'on')::boolean, 'Tom turns sharing on');
reset role;
select t_ok(exists (select 1 from audit_log where actor = :'TOM' and action = 'people.location.share' and detail like 'Turned on%'),
  'and the choice is logged');
set role authenticated;
select t_ok(t_allowed(share_my_location(29.61234567, -95.61234567, 12)), 'His phone sends where he is');
select t_ok((select count(*) from staff_locations) = 1, 'He can read his own row, and only his own');
select set_config('request.jwt.claim.sub', :'MIKE', false);
select t_ok(not exists (select 1 from staff_locations), 'His supervisor cannot read the table directly, only through the map');

-- ===== Who sees him =====
select set_config('request.jwt.claim.sub', :'MIKE', false);
select staff_map() as m \gset
select t_ok(t_allowed(:'m'::jsonb) and jsonb_array_length(:'m'::jsonb -> 'staff') = 1
            and (:'m'::jsonb -> 'staff' -> 0 ->> 'name') = 'Tom Vu' and (:'m'::jsonb -> 'staff' -> 0 ->> 'lat')::numeric = 29.6123,
  'Mike, his supervisor, sees Tom on the map, to about 10 metres');
select t_ok((:'m'::jsonb ->> 'in_line')::int = 3 and (:'m'::jsonb ->> 'sharing')::int = 1, 'and that 1 of the 3 people in his line shares');
reset role;
select t_ok(exists (select 1 from audit_log where actor = :'MIKE' and action = 'people.location.view'), 'Looking is logged');
set role authenticated;
select set_config('request.jwt.claim.sub', :'DANA', false);
select t_ok(jsonb_array_length(staff_map() -> 'staff') = 1, 'Dana, above Mike, sees him too');
select set_config('request.jwt.claim.sub', :'OWEN', false);
select t_ok(jsonb_array_length(staff_map() -> 'staff') = 1, 'and so does the COO at the top of the line');
select set_config('request.jwt.claim.sub', :'REX', false);
select t_ok(jsonb_array_length(staff_map() -> 'staff') = 0, 'Rex, a director in another line, does not');
select set_config('request.jwt.claim.sub', :'SARA', false);
select t_ok(not t_allowed(staff_map()), 'Sara, his co-worker, has no map: no one reports to her');
select set_config('request.jwt.claim.sub', :'TIA', false);
select t_ok(not t_allowed(staff_map()), 'A trustee has no map');
select t_ok(not t_allowed(share_location_with_supervisors(true)), 'and cannot share');

-- ===== Outside work hours nothing is sent, kept or shown =====
reset role;
update settings set value = '0' where key = 'staff_location_end_hour';
set role authenticated;
select set_config('request.jwt.claim.sub', :'TOM', false);
select t_ok((share_my_location(29.6, -95.6, 10) ->> 'outside_hours')::boolean, 'Outside work hours his phone''s position is refused');
reset role;
select t_ok((select lat from staff_locations where person_id = :'TOM') is null, 'and his last position is taken back');
update settings set value = '24' where key = 'staff_location_end_hour';
set role authenticated;
select t_ok(t_allowed(share_my_location(29.6, -95.6, 10)), 'In hours again, it is sent');
reset role;
update settings set value = '0' where key = 'staff_location_end_hour';
select t_ok(purge_staff_locations_all() = 1, 'The hourly sweep deletes positions once work hours end');
update settings set value = '24' where key = 'staff_location_end_hour';

-- ===== Old positions go; turning it off deletes his =====
set role authenticated;
select set_config('request.jwt.claim.sub', :'TOM', false);
select t_ok(t_allowed(share_my_location(29.6, -95.6, 10)), 'He shares again');
reset role;
update staff_locations set updated_at = now() - interval '13 hours';
select set_config('request.jwt.claim.sub', :'MIKE', false);
set role authenticated;
select t_ok(jsonb_array_length(staff_map() -> 'staff') = 0, 'A position older than 12 hours is not shown');
reset role;
select t_ok(purge_staff_locations_all() = 1, 'and the sweep deletes it');
set role authenticated;
select set_config('request.jwt.claim.sub', :'TOM', false);
select t_ok(t_allowed(share_my_location(29.6, -95.6, 10)), 'He shares again');
select t_ok(t_allowed(clear_my_location()), 'At home his phone takes its position back');
reset role;
select t_ok((select lat from staff_locations where person_id = :'TOM') is null, 'and nothing is left');
set role authenticated;
select t_ok(t_allowed(share_my_location(29.6, -95.6, 10)), 'He shares again');
select t_ok(not (share_location_with_supervisors(false) ->> 'on')::boolean, 'Tom turns sharing off');
reset role;
select t_ok((select lat is null and line_since is null from staff_locations where person_id = :'TOM'),
  'and his position and his choice are gone');

-- ===== Technology's own choice is separate =====
set role authenticated;
select t_ok(t_allowed(set_location_sharing(true, 2)) and t_allowed(report_location(29.6, -95.6, 10)), 'Tom shares with the Technology screen for two hours instead');
select set_config('request.jwt.claim.sub', :'MIKE', false);
select t_ok(jsonb_array_length(staff_map() -> 'staff') = 0, 'That does not put him on his supervisor''s map');
select set_config('request.jwt.claim.sub', :'TOM', false);
select t_ok(not (share_location_with_supervisors(false) ->> 'on')::boolean, 'Turning the supervisor sharing off');
reset role;
select t_ok((select lat from staff_locations where person_id = :'TOM') is not null, 'leaves the position Technology''s choice still holds');
select t_ok(purge_staff_locations_all() = 0, 'and the sweep leaves it too');
set role authenticated;
select t_ok(t_allowed(set_location_sharing(false)), 'He ends the Technology sharing');

-- ===== The district can turn it all off =====
set role authenticated;
select t_ok(t_allowed(share_location_with_supervisors(true)) and t_allowed(share_my_location(29.6, -95.6, 10)), 'Tom shares again');
reset role;
update settings set value = 'false' where key = 'staff_location_sharing';
select purge_staff_locations_all() >= 0;
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
select t_ok(not exists (select 1 from staff_locations where lat is not null or line_since is not null),
  'With the district switch off, every shared position and choice is gone');
set role authenticated;
select set_config('request.jwt.claim.sub', :'MIKE', false);
select t_ok((staff_map() ->> 'reason') like 'Your district has turned location sharing off%', 'and the map says so');

reset role;
select t_ok(not exists (select 1 from information_schema.columns where table_name = 'staff_locations'
                          and column_name not in ('person_id', 'org_id', 'sharing', 'sharing_until', 'lat', 'lng', 'accuracy_m', 'source', 'updated_at', 'line_since')),
  'A position is only the last where and when: no history, no home, no speed');
select t_ok((select count(*) from pg_indexes where tablename = 'staff_locations' and indexdef like '%UNIQUE%person_id%') >= 1, 'One row a person');
select t_ok(not has_function_privilege('anon', 'staff_map()', 'execute') and not has_function_privilege('anon', 'share_my_location(numeric, numeric, numeric)', 'execute')
            and not has_function_privilege('authenticated', 'purge_staff_locations_all()', 'execute'),
  'A visitor cannot reach the map or send a position, and no one signed in runs the sweep');
