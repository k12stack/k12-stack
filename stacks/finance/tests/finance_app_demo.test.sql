-- Business and Finance on the phone (0254), on the demo district: Accounts Payable codes a requisition no rule covers
-- and resolves an invoice exception through Finance's own functions; each card says who is on first and what each
-- choice would do; the clerk who may not resolve and a teacher get nothing; and the review card covers the asks the
-- phone now decides on the card itself (a budget transfer, a journal entry, paying before it is late).
-- Run: core/tests/run.sh stacks/finance/tests/finance_app_demo.test.sql
\i supabase/seed/demo.sql

select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
insert into auth.users (id, is_anonymous) select md5('fn' || key)::uuid, true from demo_personas where person is not null;
insert into demo_sessions (auth_user_id, persona) select md5('fn' || key)::uuid, key from demo_personas where person is not null;
create function fn_as(p_persona text) returns void language sql as $$
  select set_config('request.jwt.claim.sub', md5('fn' || p_persona)::uuid::text, false) $$;
select id as req from requisitions where title = 'Library books, Riverbend (demo)' \gset
select id as mismatch from invoices where status = 'Match exception' order by id limit 1 \gset
select id as dup from invoices where status = 'Possible duplicate' order by id limit 1 \gset
set role authenticated;

-- ===== Coding a requisition =====
select fn_as('bo_ap_manager');
select t_ok((requisition_coding_card(:'req') ->> 'allowed')::boolean, 'The AP manager can open the coding card');
select t_ok(requisition_coding_card(:'req') ->> 'status' = 'Needs coding', 'It needs coding');
select t_ok((requisition_coding_card(:'req') -> 'next' ->> 'mine')::boolean
            and requisition_coding_card(:'req') -> 'next' ->> 'text' like 'Choose the account%', 'The card says it is theirs: choose the account');
select t_ok(jsonb_array_length(requisition_coding_card(:'req') -> 'accounts') > 1, 'Every account is offered');
select t_ok(exists (select 1 from jsonb_array_elements(requisition_coding_card(:'req') -> 'accounts') a where (a ->> 'goes_on')::boolean),
            'At least one account would send it on to its approver');
select t_ok(not exists (select 1 from jsonb_array_elements(requisition_coding_card(:'req') -> 'accounts') a
                        where (a ->> 'goes_on')::boolean <> (a ->> 'status' = 'Pending approval')),
            'Each account says what coding it there would do');
select t_ok(requisition_coding_card(:'req') -> 'review' -> 'rec' ->> 'verdict' = 'Choose the account', 'The card recommends choosing the account');
select t_ok(jsonb_array_length(requisition_coding_card(:'req') -> 'review' -> 'rec' -> 'reasons') = 3, 'Three checks are shown');

select (select a ->> 'key' from jsonb_array_elements(requisition_coding_card(:'req') -> 'accounts') a
        where (a ->> 'goes_on')::boolean limit 1) as acct \gset
select t_ok((code_requisition(:'req', :'acct', false, null) ->> 'allowed')::boolean, 'Code it to an account that passes');
reset role;
select t_ok((select status from requisitions where id = :'req') = 'Pending approval', 'It goes on to its approver');
set role authenticated;
select fn_as('bo_ap_manager');
select t_ok(requisition_coding_card(:'req') -> 'review' -> 'rec' -> 'reasons' @> '[{"name": "Status", "ok": true}]',
            'The card now says it already has an account');
select t_ok(not (requisition_coding_card(:'req') -> 'next' ->> 'mine')::boolean
            and requisition_coding_card(:'req') -> 'next' ->> 'who' = 'Its approver', 'The card says its approver has it now');

-- ===== Resolving a match exception =====
select t_ok((invoice_exception_card(:'mismatch') ->> 'allowed')::boolean, 'The AP manager can open the exception card');
select t_ok(invoice_exception_card(:'mismatch') -> 'ways' @> '[{"how": "pay_po_price"}, {"how": "accept_variance"}]',
            'Both ways to resolve it are offered');
select t_ok(invoice_exception_card(:'mismatch') ->> 'recommend' = 'pay_po_price', 'Paying the PO price is recommended when the bill is over');
select t_ok(invoice_exception_card(:'mismatch') -> 'review' -> 'rec' ->> 'tone' = 'warn', 'A mismatch is a warning, not a stop');
select t_ok((invoice_exception_card(:'mismatch') -> 'next' ->> 'mine')::boolean, 'The card says it is theirs');
select t_ok((resolve_invoice(:'mismatch', 'pay_po_price', null) ->> 'allowed')::boolean, 'Pay the PO price');
select t_ok(not (invoice_exception_card(:'mismatch') ->> 'allowed')::boolean
            and invoice_exception_card(:'mismatch') ->> 'reason' like '%nothing to resolve%', 'Once resolved, the card says there is nothing left');

-- ===== A possible duplicate =====
select t_ok(invoice_exception_card(:'dup') ->> 'recommend' = 'hold', 'A likely duplicate is recommended for hold');
select t_ok(invoice_exception_card(:'dup') -> 'review' -> 'rec' ->> 'tone' = 'bad', 'The duplicate check stops it');
select t_ok(invoice_exception_card(:'dup') -> 'ways' @> '[{"how": "not_duplicate"}]', 'Saying it is not a duplicate is offered');
select t_ok((resolve_invoice(:'dup', 'hold', 'Same bill as the one already paid') ->> 'allowed')::boolean, 'Hold it as a duplicate');
reset role;
select t_ok((select status from invoices where id = :'dup') = 'On hold', 'It is on hold');
set role authenticated;

-- ===== Who may not =====
select fn_as('bo_ap_clerk');
select t_ok(not (invoice_exception_card(:'dup') ->> 'allowed')::boolean, 'The AP clerk can''t resolve an exception');
select fn_as('campus_teacher');
select t_ok(not (requisition_coding_card(:'req') ->> 'allowed')::boolean, 'A teacher can''t code a requisition');
select t_ok(requisition_coding_card(:'req') ->> 'reason' not like '%Library%', 'The refusal gives away nothing about it');

-- ===== Asks decided on the card itself =====
-- A budget transfer: the clerk asks, the finance chief sees it on their list with its checks and decides it.
select fn_as('bo_ap_clerk');
select (request_budget_transfer('INSTR', 'SUP', 100, 'Books for the library') ->> 'id') as bt \gset
select fn_as('bo_finance_chief');
select t_ok((my_work_review('finance.needs_me', 'Decide a budget transfer:' || :'bt') ->> 'allowed')::boolean,
            'The finance chief has the budget transfer on their list');
select t_ok(my_work_review('finance.needs_me', 'Decide a budget transfer:' || :'bt') -> 'review' -> 'rec' ->> 'recommend' = 'approve',
            'With money in the account, approving is recommended');
select t_ok(my_work_review('finance.needs_me', 'Decide a budget transfer:' || :'bt') -> 'review' -> 'rec' -> 'reasons' @> '[{"name": "Budget", "ok": true}]',
            'The budget check says the money is there');
select t_ok((decide_budget_transfer(:'bt', true, null) ->> 'allowed')::boolean, 'Approve the transfer');
select fn_as('bo_ap_clerk');
select t_ok(not (my_work_review('finance.needs_me', 'Decide a budget transfer:' || :'bt') ->> 'allowed')::boolean,
            'Someone it isn''t waiting on gets no card');

-- Paying before it is late, with nothing waiting, says so instead of naming no date.
reset role;
select t_ok(finance_needs_review('{"key": "Pay before it is late:AP-0"}') -> 'rec' -> 'reasons' -> 0 ->> 'text' not like '%due .%',
            'With nothing ready to pay, the prompt payment check names no empty date');

reset role;
select t_ok(not has_function_privilege('anon', 'requisition_coding_card(text)', 'execute'), 'Anonymous callers can''t read a coding card');
select t_ok(not has_function_privilege('anon', 'invoice_exception_card(text)', 'execute'), 'Anonymous callers can''t read an exception card');
select t_ok(not has_function_privilege('authenticated', '_finance_needs_review_0227(jsonb)', 'execute'), 'The old review is private');
