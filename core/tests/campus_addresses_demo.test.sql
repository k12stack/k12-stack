-- Demo campus addresses (0233): a demo loaded before the addresses existed gets them when the seed runs again,
-- and an address someone set by hand is kept. The demo's addresses are made up (Houston-area streets no map lists).
\i supabase/seed/demo.sql
\i supabase/seed/demo_it.sql

select t_ok((select count(*) from records where org_id = 'a0000000-0000-0000-0000-000000000001' and kind = 'location'
  and key in ('RBE','LMS','FHS','CCE','OPM','PGE','WH-MAIN','IT-DEPOT') and data ->> 'address' like '%, TX 77%') = 8,
  'A fresh demo has an address on all eight campuses');

-- An older demo: no addresses yet, and one campus a manager already gave an address
update records set data = data - 'address' where org_id = 'a0000000-0000-0000-0000-000000000001' and kind = 'location';
update records set data = data || '{"address":"1 Hand Set Street, Sugar Land, TX 77478"}'
 where org_id = 'a0000000-0000-0000-0000-000000000001' and kind = 'location' and key = 'RBE';
\i supabase/seed/demo_it.sql

select t_ok((select count(*) from records where org_id = 'a0000000-0000-0000-0000-000000000001' and kind = 'location'
  and key in ('LMS','FHS','CCE','OPM','PGE','WH-MAIN','IT-DEPOT') and data ->> 'address' like '%, TX 77%') = 7,
  'Loading the demo again fills in the missing campus addresses');
select t_ok((select data ->> 'address' from records where org_id = 'a0000000-0000-0000-0000-000000000001'
  and kind = 'location' and key = 'RBE') = '1 Hand Set Street, Sugar Land, TX 77478',
  'An address someone set by hand is left alone');
select t_ok((select count(*) from records where org_id = 'a0000000-0000-0000-0000-000000000001' and kind = 'location'
  and key = 'IT-DEPOT') = 1, 'Loading again adds no second depot');
