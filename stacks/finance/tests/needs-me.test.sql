-- UX-02 What needs me today (0124).
-- Run: core/tests/run.sh stacks/finance/tests/needs-me.test.sql
--
-- Mike requests purchases in Maintenance. Ana: Accounts Payable, Clerk. Tess: Manager. Ray: Specialist. Pia:
-- Purchasing, Specialist. Paul: Purchasing, Manager. The CFO is the chief over Accounts Payable.
\set MIKE '00000000-0000-0000-0000-000000000006'
\set ANA  '00000000-0000-0000-0000-000000000012'
\set TESS '00000000-0000-0000-0000-000000000013'
\set RAY  '00000000-0000-0000-0000-000000000014'
\set PIA  '00000000-0000-0000-0000-000000000015'
\set PAUL '00000000-0000-0000-0000-000000000010'
\set CFO  '00000000-0000-0000-0000-000000000003'
set role authenticated;

-- Work in flight: two invoices to approve (one entered by Tess herself), one ready to pay and nearly late,
-- a draft journal entry Tess wrote, one Ray wrote, a requisition with no coding rule, new bank details.
select set_config('request.jwt.claim.sub', :'ANA', false);
select (enter_invoice('V-LONESTAR', 'NM-1', current_date - 3, 210, 0, null, 'Legal services', 'LEGAL')) ->> 'id' as i1 \gset
select (enter_invoice('V-LONESTAR', 'NM-3', current_date - 25, 90, 0, null, 'Legal services', 'LEGAL')) ->> 'id' as i3 \gset
select set_config('request.jwt.claim.sub', :'TESS', false);
select (enter_invoice('V-LONESTAR', 'NM-2', current_date - 3, 330, 0, null, 'Legal services', 'LEGAL')) ->> 'id' as i2 \gset
select t_ok(t_allowed(approve_invoice(:'i3')), 'One invoice is approved and waits to be paid');
reset role;
update invoices set received = current_date - 25 where id = :'i3';   -- it arrived 25 days ago
set role authenticated;
select set_config('request.jwt.claim.sub', :'TESS', false);
select t_ok((create_journal_entry(current_date, 'Reclass a coding error', '[{"account":"LEGAL","debit":10},{"account":"SUP","credit":10}]'::jsonb)) ? 'id', 'Tess drafts a journal entry');
select set_config('request.jwt.claim.sub', :'RAY', false);
select t_ok((create_journal_entry(current_date, 'Correct a duplicate charge', '[{"account":"SUP","debit":5},{"account":"LEGAL","credit":5}]'::jsonb)) ? 'id', 'and so does Ray');
select set_config('request.jwt.claim.sub', :'MIKE', false);
select (submit_purchase_request('Library books', 'maintenance', 'Library books', 'Riverbend', 'Local', 'V-LONESTAR', 150)) ->> 'id' as rq \gset
select set_config('request.jwt.claim.sub', :'PIA', false);
select t_ok(t_allowed(enter_vendor_bank_details('V-COASTAL', 'Gulf Coast State Bank', 'checking', '7731', null)), 'Pia enters a vendor''s bank details');

-- ===== Tess, an Accounts Payable manager =====
select set_config('request.jwt.claim.sub', :'TESS', false);
select t_ok(exists (select 1 from needs_me() where kind = 'Approve an invoice' and id = :'i1'), 'Tess is asked to approve the invoice Ana entered');
select t_ok(not exists (select 1 from needs_me() where id = :'i2'), 'but not the one she entered herself');
select t_ok(exists (select 1 from needs_me() where kind = 'Post a journal entry' and title = 'Correct a duplicate charge')
        and not exists (select 1 from needs_me() where kind = 'Post a journal entry' and title = 'Reclass a coding error'),
  'She is asked to post Ray''s entry, never her own');
select t_ok(exists (select 1 from needs_me() where kind = 'Code a requisition' and id = :'rq'), 'and to code the requisition no rule covers');
select t_ok(not exists (select 1 from needs_me() where kind = 'Verify bank details'), 'Bank details are Purchasing''s to verify, not hers');
select t_ok((select days_left from needs_me() where id = :'i1') = (select coalesce((select (value #>> '{}')::int from settings where key = 'prompt_pay_days'), 30)
          + (select greatest(invoice_date, coalesce(received, invoice_date)) - current_date from invoices where id = :'i1')),
  'An invoice counts down to the district''s prompt-payment day, from the later of its date and when it was received');

-- ===== Ray, the specialist who builds payment runs =====
select set_config('request.jwt.claim.sub', :'RAY', false);
select t_ok(exists (select 1 from needs_me() where kind = 'Pay before it is late' and id = :'i3' and days_left <= 10),
  'Ray is told an invoice ready to pay is close to its prompt-payment day');
select t_ok(not exists (select 1 from needs_me() where kind = 'Approve an invoice'), 'and is not asked to approve: a specialist cannot');

-- ===== Paul, the purchasing manager =====
select set_config('request.jwt.claim.sub', :'PAUL', false);
select t_ok(exists (select 1 from needs_me() where kind = 'Verify bank details' and id = 'V-COASTAL'), 'Paul is asked to verify the bank details Pia entered');
select set_config('request.jwt.claim.sub', :'PIA', false);
select t_ok(not exists (select 1 from needs_me() where kind = 'Verify bank details'), 'Pia is not asked to verify her own entry');

-- ===== Nobody is shown what they may not decide =====
select set_config('request.jwt.claim.sub', :'MIKE', false);
select t_ok(not exists (select 1 from needs_me() where id = :'rq'), 'Mike is not asked to code his own request');
reset role;
create temp table _people as select unnest(array[:'MIKE', :'ANA', :'TESS', :'RAY', :'PIA', :'PAUL', :'CFO']::uuid[]) p;
do $$ declare p uuid; n int; bad int := 0; begin
  for p in select * from _people loop
    perform set_config('request.jwt.claim.sub', p::text, false);
    select count(*) into n from needs_me() x
     where (x.kind in ('Approve an invoice', 'Second approval', 'Resolve an exception') and exists (select 1 from invoices i where i.id = x.id and p in (i.entered_by, i.approved_by)))
        or (x.kind = 'Post a journal entry' and exists (select 1 from journal_entries e where e.id = x.id and e.created_by = p))
        or (x.kind in ('Approve a requisition', 'Code a requisition') and exists (select 1 from requisitions q where q.id = x.id and q.requested_by = p))
        or (x.kind = 'Verify bank details' and exists (select 1 from vendor_bank_details d join records v on v.id = d.vendor where v.key = x.id and d.status = 'Entered' and p in (d.entered_by, v.created_by)));
    bad := bad + n;
  end loop;
  if bad = 0 then raise notice 'ok - Nobody is shown their own work to decide';
  else raise exception 'not ok - % items asked someone to decide their own work', bad; end if;
end $$;

-- ===== Chiefs keep the tiles =====
set role authenticated;
select set_config('request.jwt.claim.sub', :'CFO', false);
select t_ok(finance_chief(), 'The chief over Accounts Payable keeps the tiles');
select set_config('request.jwt.claim.sub', :'TESS', false);
select t_ok(not finance_chief(), 'A manager gets the list');
reset role;
