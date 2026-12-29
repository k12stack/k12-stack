-- 0783: settling a bill that didn't match needs the person's own reason, and no finance or payroll sentence names a builder's code.
-- Run: core/tests/run.sh stacks/finance/tests/plain_reasons.test.sql
\set DANA '00000000-0000-0000-0000-000000000005'
\set TOM  '00000000-0000-0000-0000-000000000011'
\set ANA  '00000000-0000-0000-0000-000000000012'
\set TESS '00000000-0000-0000-0000-000000000013'
set role authenticated;
select set_config('request.jwt.claim.sub', :'TOM', false);
select (submit_requisition('Paper towels', 'maintenance', 'SUP', 'V-GCPAPER', 1000)) ->> 'id' as r \gset
select set_config('request.jwt.claim.sub', :'DANA', false);
select (approve_requisition(:'r')) ->> 'po' as po \gset
select set_config('request.jwt.claim.sub', :'TOM', false);
select receive_po(:'po') \g /dev/null
select set_config('request.jwt.claim.sub', :'ANA', false);
select enter_invoice('V-GCPAPER', 'GCP-1120', current_date - 8, 1100, 0, :'po') ->> 'id' as over \gset
select enter_invoice('V-BAYOU', 'BLG-3301', current_date - 14, 6750) \g /dev/null
select enter_invoice('V-BAYOU', 'BLG3301-A', current_date - 13, 6750) as d \gset
select t_ok(:'d'::jsonb ->> 'status' = 'Possible duplicate', 'Two bills with nearly the same number are flagged');
select :'d'::jsonb ->> 'id' as dup \gset

select set_config('request.jwt.claim.sub', :'TESS', false);
select t_ok(resolve_invoice(:'over', 'accept_variance') ->> 'reason' like 'Say why the difference is right to pay.%', 'Accepting the difference with no reason is refused');
select t_ok(resolve_invoice(:'over', 'accept_variance', '  ') ->> 'reason' like 'Say why%', 'and blanks are no reason');
select t_ok((select status = 'Match exception' from invoices where id = :'over'), 'The bill has not moved');
select t_ok(t_allowed(resolve_invoice(:'over', 'accept_variance', 'Freight the order left out')), 'With a reason it goes on');
select t_ok((select note like '%Freight the order left out%' and pay_amount = 1100 from invoices where id = :'over'), 'and the reason is on the bill');
select t_ok(resolve_invoice(:'dup', 'not_duplicate') ->> 'reason' like 'Say what you compared%', 'Not a duplicate needs a reason too');
select t_ok(t_allowed(resolve_invoice(:'dup', 'not_duplicate', 'Different months of service')), 'With one it is released');
select t_ok((select status = 'Needs coding' and note like '%Not a duplicate: Different months of service%' from invoices where id = :'dup'), 'and the match does not write over it');
reset role;
select t_ok(exists (select 1 from audit_log where action = 'finance.match.resolve' and detail like '%Different months of service'), 'The reason is in the audit log');

-- Comments may name a work order; a sentence a person reads may not
select t_ok(not exists (select 1 from pg_proc, lateral regexp_split_to_table(prosrc, E'\n') l where pronamespace = 'public'::regnamespace and l !~ '^\s*--'
    and split_part(l, ' -- ', 1) ~ '\m(P-0[1-9]|V-(0[1-9]|1[0-9])|BF-[0-9]{2}|C-01)\M'), 'No sentence names a builder''s document code');
select t_ok((select bool_and(basis like 'Tex. %, checked December 22, 2026.') from (select unnest(regexp_matches(prosrc, '''(Tex[^\n]*2026\.)''', 'g')) basis from pg_proc where proname = 'vendor_compliance_gaps') b),
  'The two vendor disclosures cite the section that was checked');
