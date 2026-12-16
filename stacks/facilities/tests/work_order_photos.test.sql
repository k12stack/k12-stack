-- Photos on a work order (0234): who may add one, where it goes, who may see it.
-- Run: core/tests/run.sh stacks/facilities/tests/work_order_photos.test.sql
\set MIKE '00000000-0000-0000-0000-000000000006'
\set TOM  '00000000-0000-0000-0000-000000000011'
\set PAUL '00000000-0000-0000-0000-000000000010'
\set SHA  'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa'
\set SHB  'bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb'
set role authenticated;

-- Paul, outside Facilities, reports a leak and shares a photo of it.
select set_config('request.jwt.claim.sub', :'PAUL', false);
select (create_work_order('Water on the floor in the library', null, 'RBE')) ->> 'id' as wo \gset
select work_order_photo_path(:'wo', :'SHA') ->> 'path' as path \gset
select t_ok(:'path' = current_org()::text || '/' || :'wo' || '/' || :'SHA' || '.jpg', 'The server names the folder: the district, then the work order');
select t_ok(work_order_photo_access(:'path', true), 'The person who opened it may store a photo there');
select t_ok(t_allowed(add_work_order_photo(:'wo', :'path', :'SHA', 2048)), 'and it is recorded');
select t_ok((add_work_order_photo(:'wo', :'path', :'SHA', 2048) ->> 'already')::boolean, 'Sending it again records it once');
select t_ok(not t_allowed(add_work_order_photo(:'wo', 'elsewhere/' || :'SHA' || '.jpg', :'SHA', 2048)), 'A photo stored elsewhere is not taken');
select t_ok(not t_allowed(add_work_order_photo(:'wo', :'path', :'SHA', 0)), 'nor one with no bytes');
select t_ok(jsonb_array_length(work_order_photos(:'wo') -> 'photos') = 1 and (work_order_photos(:'wo') -> 'photos' -> 0 ->> 'mine')::boolean,
            'It is listed on the work order');
select t_ok(not work_order_photo_access('other-org/' || :'wo' || '/' || :'SHA' || '.jpg', false), 'Another district''s folder is never readable');
select t_ok(not work_order_photo_access(:'path' || '.exe', false), 'nor a name that is not a photo');

-- Tom isn't assigned, so he can see it but not add to it. Mike manages Facilities and can.
select set_config('request.jwt.claim.sub', :'TOM', false);
select t_ok(work_order_photo_access(:'path', false), 'Facilities staff can see the photo');
select t_ok(not t_allowed(work_order_photo_path(:'wo', :'SHB')), 'but only its people add to it');
select set_config('request.jwt.claim.sub', :'MIKE', false);
select t_ok(t_allowed(work_order_photo_path(:'wo', :'SHB')), 'A Facilities manager may add one');
select t_ok(not t_allowed(work_order_photo_path(:'wo', 'not-a-hash')), 'The name must be the photo''s fingerprint');
select t_ok(not t_allowed(work_order_photo_path(:'wo', :'SHB', 'exe')), 'and the photo a photo');
select t_ok(t_allowed(update_work_order(:'wo', 'Completed', null, 'Mopped and fixed the supply line.')), 'Mike closes it');
select t_ok(not t_allowed(work_order_photo_path(:'wo', :'SHB')), 'A completed work order takes no more photos');
select t_ok(not (work_order_photos(:'wo') ->> 'may_add')::boolean, 'and says so');

select set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-0000000000ff', false);
select t_ok(not t_allowed(work_order_photos(:'wo')) and not work_order_photo_access(:'path', false), 'Someone not on staff sees nothing');
reset role;
select t_ok(not has_table_privilege('authenticated', 'work_order_photos', 'select'), 'The table is read only through the functions');
