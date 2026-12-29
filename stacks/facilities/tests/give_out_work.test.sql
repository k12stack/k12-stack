-- Several people on one job, two requests for one problem, and many jobs at once (0828).
\set MIKE '00000000-0000-0000-0000-000000000006'
\set TOM  '00000000-0000-0000-0000-000000000011'
\set PAUL '00000000-0000-0000-0000-000000000010'
create function pg_temp.said(p jsonb) returns text language sql as $$ select coalesce(p ->> 'reason', p::text) $$;
create function pg_temp.as_(p text) returns void language sql as $$ select set_config('request.jwt.claim.sub', p, false) $$;
set role authenticated;
select pg_temp.as_(:'PAUL');
select create_work_order('Sink leaks under the counter', null, 'RBE', null, 'Medium', null, 'Web form', null, 'Plumbing', '104') ->> 'id' as a \gset
select create_work_order('Water from the sink again', null, 'RBE', null, 'High', null, 'Web form', null, 'Plumbing', '106') ->> 'id' as b \gset
select create_work_order('Lights flicker', null, 'RBE', null, 'Low', null, 'Web form', null, 'Electrical', '104') ->> 'id' as c \gset

-- Many at once
select t_ok(not t_allowed(update_many_work_orders(array[:'a', :'c'], :'TOM')) and shared_screen('work_orders', 'Give out work') ->> 'allowed' is distinct from 'true', 'Somebody outside Maintenance can''t give out work');
select pg_temp.as_(:'MIKE');
select t_ok(jsonb_array_length(shared_screen('work_orders', 'Give out work') #> '{actions,0,fields}') >= 5 and shared_screen('work_orders', 'Give out work')::text like '%' || :'a' || ' and ' || :'b' || '%', 'A manager sees what nobody has, and the two that look alike');
select t_ok(pg_temp.said(update_many_work_orders('{}', :'TOM')) like 'Choose between%' and pg_temp.said(update_many_work_orders(array[:'a'])) like 'Choose who%' and pg_temp.said(update_many_work_orders(array[:'a'], :'PAUL')) like 'Choose someone on%', 'It takes some jobs, something to change, and somebody in Maintenance');
select update_many_work_orders(array[:'a', :'c', :'a', 'WO-0'], :'TOM', 'High') as r \gset
select t_ok((:'r'::jsonb ->> 'changed') = '2' and (:'r'::jsonb ->> 'said') like '2 jobs changed. No work order WO-0.' and (select bool_and(assigned_to = :'TOM' and priority = 'High' and status = 'Dispatched') from work_orders where id in (:'a', :'c')), 'Two go to one person, and it says which one it couldn''t find');
select t_ok(jsonb_array_length(shared_screen('work_orders', 'Give out work', 'who:' || :'TOM') #> '{sections,0,rows}') >= 2, 'and his list has both');

-- Several people
select t_ok(pg_temp.said(set_work_order_crew(:'b', :'TOM')) like 'Give the job to somebody first%' and pg_temp.said(set_work_order_crew(:'a', :'TOM')) like 'They already lead%' and pg_temp.said(set_work_order_crew(:'a', :'PAUL')) like 'Choose someone on%', 'A job has a lead first, once, from Maintenance');
select t_ok(t_allowed(update_work_order(:'c', null, :'MIKE')), 'Mike takes the lights (1)');
select t_ok(t_allowed(set_work_order_crew(:'c', :'TOM')), 'and Tom goes with him (1)');
select pg_temp.as_(:'TOM');
select t_ok((select (x ->> 'mine')::boolean and not (x ->> 'lead')::boolean and (x ->> 'may_update')::boolean and x -> 'crew' = '["Tom Vu"]' from jsonb_array_elements(my_work_orders() -> 'mine') x where x ->> 'id' = :'c') and exists (select 1 from jsonb_array_elements(my_work() -> 'items') x where x ->> 'title' like :'c' || '%')
  and exists (select 1 from jsonb_array_elements(work_orders_list('{"assigned": "me"}') -> 'rows') x where x ->> 'id' = :'c'), 'It is in Tom''s list, his to-dos and his filter');
select t_ok(t_allowed(update_work_order(:'c', 'In progress')) and t_allowed(plan_work_order(:'c', now() + interval '1 day')) and t_allowed(work_order_photo_path(:'c', repeat('a', 64))), 'and he works it as the lead does');
select t_ok(not t_allowed(set_work_order_crew(:'c', :'TOM', false)) and not t_allowed(join_work_orders(:'a', :'b')), 'but a technician doesn''t say who is on it, or join two');
select pg_temp.as_(:'MIKE');
select t_ok(t_allowed(set_work_order_crew(:'c', :'TOM', false)), 'Taken off (1)');
select pg_temp.as_(:'TOM');
select t_ok(not t_allowed(update_work_order(:'c', 'On hold')), 'he can''t change it any more');

-- Two requests for one problem
select t_ok(t_allowed(log_work_order_labor(:'a', 30)), 'Tom has put time on the first (1)');
select pg_temp.as_(:'MIKE');
select t_ok(shared_screen('work_orders', 'Give out work', :'a')::text like '%Join it to ' || :'a' || '%' and shared_screen('work_orders', 'Give out work', :'c')::text like '%No other open request%', 'One job''s page offers the one that looks alike, and only that');
select t_ok(pg_temp.said(join_work_orders(:'b', :'a')) like '%Keep that one%' and pg_temp.said(join_work_orders(:'a', :'a')) like 'Choose two%', 'The one with work on it is the one to keep');
select t_ok(t_allowed(join_work_orders(:'a', :'b')), 'Joined (1)');
select t_ok((select joined_into = :'a' and status = 'Completed' from work_orders where id = :'b') and work_order_job(:'a') #>> '{joined,0,id}' = :'b', 'and the one that stays says so');
select pg_temp.as_(:'PAUL');
select t_ok((select x ->> 'stage' from jsonb_array_elements(my_requests() -> 'requests') x where x ->> 'id' = :'b') = 'Joined with ' || :'a' || ', the same problem', 'Whoever sent it doesn''t read Done while it isn''t');
reset role;
select t_ok((select count(*) from notifications where person = :'PAUL' and topic = 'facilities.request_update' and title || body like '%' || :'b' || '%') = 1, 'and is told, once');
set role authenticated;
select pg_temp.as_(:'TOM');
select t_ok(t_allowed(update_work_order(:'a', 'Completed', null, 'New trap')), 'Fixed (1)');
reset role;
select t_ok((select count(*) from notifications where person = :'PAUL' and topic = 'facilities.request_update' and title || body like '%' || :'b' || '%') = 2, 'and told again when the other is done');
set role authenticated;
select pg_temp.as_(:'PAUL');
select t_ok((select x ->> 'stage' from jsonb_array_elements(my_requests() -> 'requests') x where x ->> 'id' = :'b') = 'Done', 'Now it reads Done');
select t_ok(t_allowed(reopen_work_order(:'b', 'Still wet in 106')), 'If theirs isn''t fixed it opens again (1)');
select t_ok((select joined_into is null and status = 'Open' from work_orders where id = :'b'), 'on its own');
