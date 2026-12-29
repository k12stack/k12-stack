-- The help desk's repairs (0824 to 0827): a photo on a ticket, a loaner that comes back when the repair closes, a due time in
-- working hours, and rules that say who a new ticket goes to.
\i supabase/seed/demo.sql
\i supabase/seed/demo_it.sql
\i supabase/seed/demo_hiring.sql
\i supabase/seed/demo_campus.sql
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
insert into auth.users (id, is_anonymous) values ('d0000000-0000-0000-0000-0000000000fd', true) on conflict do nothing;
create function pg_temp.as_(p text) returns void language plpgsql as $$ begin
  perform set_config('request.jwt.claims', '{"sub": "d0000000-0000-0000-0000-0000000000fd", "role": "authenticated", "is_anonymous": true}', false);
  insert into demo_sessions (auth_user_id, persona) values ('d0000000-0000-0000-0000-0000000000fd', p) on conflict (auth_user_id) do update set persona = excluded.persona; end $$;
create function pg_temp.said(p jsonb) returns text language sql as $$ select coalesce(p ->> 'reason', p::text) $$;
create function pg_temp.who(p text) returns uuid language sql as $$ select person from demo_personas where key = p $$;
create function pg_temp.tk(p_id text) returns it_tickets language sql as $$ select * from it_tickets where id = p_id $$;
\set SHA  'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa'
\set SHB  'bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb'

-- ===== A photo on a ticket (0824) =====
select pg_temp.as_('campus_principal');
select create_it_ticket('Cracked screen', 'Dropped in the hall', 'Device', 'Medium', 'RBE', '104') ->> 'id' as tk \gset
select it_ticket_photo_path(:'tk', :'SHA') ->> 'path' as path \gset
select t_ok(:'path' = 'a0000000-0000-0000-0000-000000000001/' || :'tk' || '/' || :'SHA' || '.jpg' and it_ticket_photo_path(:'tk', :'SHA') ->> 'bucket' = 'work-order-photos', 'The server names the folder, in the store work order photos use');
select t_ok(it_ticket_photo_access(:'path', true) and not work_order_photo_access(:'path', true) and not work_order_photo_access(:'path', false), 'The person who sent it may store a photo there, by the ticket''s rule and not the work order''s');
select t_ok(t_allowed(add_it_ticket_photo(:'tk', :'path', :'SHA', 2048)), 'and it is recorded');
select t_ok((add_it_ticket_photo(:'tk', :'path', :'SHA', 2048) ->> 'already')::boolean and jsonb_array_length(it_ticket_photos(:'tk') -> 'photos') = 1, 'once');
select t_ok(pg_temp.said(add_it_ticket_photo(:'tk', 'elsewhere/' || :'SHA' || '.jpg', :'SHA', 2048)) like 'The photo was not stored%' and pg_temp.said(add_it_ticket_photo(:'tk', replace(:'path', :'SHA', :'SHB'), :'SHB', 20000000)) like '%up to 10 MB%' and not t_allowed(it_ticket_photo_path(:'tk', 'x')) and not t_allowed(it_ticket_photo_path(:'tk', :'SHB', 'exe')), 'One stored elsewhere, too large, or not a photo is refused');
select pg_temp.as_('hr_director');
select t_ok(not t_allowed(it_ticket_photos(:'tk')) and not it_ticket_photo_access(:'path', false) and not t_allowed(it_ticket_photo_path(:'tk', :'SHB')), 'Someone else on staff can''t see it or add one');
select pg_temp.as_('it_tech');
select t_ok(it_ticket_photo_access(:'path', false) and (it_ticket_photos(:'tk') ->> 'may_add')::boolean, 'Technology sees it and may add its own');
select t_ok(bool_and(t_allowed(add_it_ticket_photo(:'tk', replace(:'path', :'SHA', repeat(n::text, 64)), repeat(n::text, 64), 1000))), 'up to') from generate_series(1, 5) n;
select t_ok(pg_temp.said(it_ticket_photo_path(:'tk', :'SHB')) like '%already has 6 photos%', 'six');
select t_ok(t_allowed(update_it_ticket(:'tk', 'Resolved', null, null, 'New screen')), 'Fixed (1)');
select t_ok(not (it_ticket_photos(:'tk') ->> 'may_add')::boolean and not it_ticket_photo_access(:'path', true) and it_ticket_photo_access(:'path', false), 'A fixed ticket keeps its photos and takes no more');
select t_ok(not has_table_privilege('authenticated', 'it_ticket_photos', 'select'), 'The table is read only through the functions');
