-- Approving, receiving and entering in a stack (0621) on the demo district: the same checks one at a time, and the odd ones left with a reason.
\i supabase/seed/demo.sql
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
insert into auth.users (id, is_anonymous) select md5('bs' || key)::uuid, true from demo_personas where person is not null;
insert into demo_sessions (auth_user_id, persona) select md5('bs' || key)::uuid, key from demo_personas where person is not null;
create function bs_as(p text) returns void language sql as $$ select set_config('request.jwt.claim.sub', md5('bs' || p)::uuid::text, false), set_config('request.jwt.claims', json_build_object('sub', md5('bs' || p)::uuid, 'role', 'authenticated')::text, false), set_config('k12.org', '', false); select null::void $$;
create function bs_look(p text) returns text language plpgsql security definer set search_path = public as $$ declare r text; begin perform set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', true); execute 'select (' || p || ')::text' into r; return r; end $$;
grant execute on function bs_as(text), bs_look(text) to authenticated;
create temp table made (n int, id text); grant all on made to authenticated;
-- The demo's own open orders are cleared of the split note, so the stack is about these requests
update settings set value = 'null' where org_id = 'a0000000-0000-0000-0000-000000000001' and key = 'purchase_split_days';
set role authenticated;

select bs_as('pur_requester');
insert into made select g, submit_requisition_lines('Stack ' || g, 'maintenance', 'V-CLEANCO', format('[{"description":"Mop heads","qty":"%s","unit_price":"5"}]', g)::jsonb, 'Custodial supplies') ->> 'id' from generate_series(1, 4) g;
select t_ok((select count(*) from made m where bs_look(format('select status from requisitions where id = %L', m.id)) = 'Pending approval') = 4, 'Four requests wait for approval');
select t_ok(not t_allowed(approve_requisitions(array(select id from made))) and bs_look('select count(*) from requisitions where title like ''Stack %'' and status = ''PO issued''') = '0', 'The person who asked approves none of them');
select bs_as('wo_director');
select approve_requisitions(array(select id from made where n <= 3) || 'REQ-NONE'::text) as r \gset
select t_ok((:'r'::jsonb ->> 'done')::int = 3 and jsonb_array_length(:'r'::jsonb -> 'left') = 1, 'Three are approved in one press, and the one that is not there is named');
select t_ok(not t_allowed(approve_requisitions('{}')) and not t_allowed(approve_requisitions(array(select id from made where n = 1))), 'Nothing ticked does nothing, and one is approved once');
select t_ok(not t_allowed(receive_orders(array(select bs_look(format('select id from purchase_orders where requisition = %L', id)) from made where n <= 3))), 'Whoever approved an order does not receive it');
select bs_as('pur_requester');
select receive_orders(array(select bs_look(format('select id from purchase_orders where requisition = %L', id)) from made where n <= 3)) as r \gset
select t_ok((:'r'::jsonb ->> 'done')::int = 3 and bs_look('select count(*) from purchase_orders p join requisitions r on r.id = p.requisition where r.title like ''Stack %'' and p.status = ''Received''') = '3', 'The department receives all three at once');

-- ===== a chief sees the split note too =====
reset role;
update settings set value = '90' where org_id = 'a0000000-0000-0000-0000-000000000001' and key = 'purchase_split_days';
set role authenticated;
insert into made select 10 + g, submit_requisition_lines('Big ' || g, 'maintenance', 'V-CLEANCO', '[{"description":"Floor machine","qty":"1","unit_price":"24000"}]', 'Custodial supplies') ->> 'id' from generate_series(1, 2) g;
select bs_as('wo_chief');
select approve_requisitions(array(select id from made where n > 10)) as r \gset
select t_ok((:'r'::jsonb ->> 'done')::int = 0 and (:'r'::jsonb -> 'left')::text ~ 'other recent orders', 'Two large ones to one vendor are left for the chief to open');

-- ===== the inbox =====
reset role;
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
insert into documents (id, title, kind, sha256) select md5('bsd' || g)::uuid, 'Bill ' || g, 'invoice', md5('x' || g) || md5('y' || g) from generate_series(1, 4) g;
insert into invoice_inbox (vendor, invoice_no, invoice_date, amount, po, sent_by, document)
  select q.vendor, 'BS-' || m.n, _gov_today(), case when m.n = 3 then 900 else q.amount end, o.id, q.requested_by, case when m.n <> 2 then md5('bsd' || m.n)::uuid end from made m join requisitions q on q.id = m.id and m.n < 10 join purchase_orders o on o.requisition = q.id;
set role authenticated;
select bs_as('pur_requester');
select t_ok(inbox_invoices() = '[]'::jsonb and not t_allowed(enter_inbox_invoices(array[bs_look('select id from invoice_inbox where invoice_no = ''BS-1''')])), 'The inbox is Accounts Payable''s');
select bs_as('bo_ap_clerk');
select t_ok(jsonb_array_length(inbox_invoices()) >= 3 and (select count(*) from jsonb_array_elements(inbox_invoices()) x where x ->> 'invoice_no' like 'BS-%' and x ->> 'look' is null) = 1, 'It says which need a look');
select enter_inbox_invoices(string_to_array(bs_look('select string_agg(id, '','') from invoice_inbox where invoice_no like ''BS-%'''), ',')) as r \gset
select t_ok((:'r'::jsonb ->> 'done')::int = 1 and (:'r'::jsonb ->> 'fit')::int = 1 and (:'r'::jsonb -> 'left')::text ~ 'No paper' and (:'r'::jsonb -> 'left')::text ~ 'more than what is left', 'The one that agrees with its order is entered; one with no paper and one that bills too much are left');
select t_ok(bs_look('select status from invoices where invoice_no = ''BS-1''') = 'Ready for approval', 'and it is matched and ready to approve');
