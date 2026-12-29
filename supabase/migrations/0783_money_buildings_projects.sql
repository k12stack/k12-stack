-- 0783: finance, purchasing, rentals, energy, construction, work orders and planning say and do what is true (rivals audit,
-- December 2026).
-- Finance     Accepting a price difference, or saying a bill is not a duplicate, needs the person's own reason, and it stays on the bill.
--             Words a person reads no longer name a builder's document code, or say a public rule "has not been supplied".
-- Purchasing  The two disclosures cite the sections 0311 checked against the public code site on December 22, 2026.
-- Checks: stacks/finance/tests/plain_reasons.test.sql.
create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text, p_times int default 1) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> p_times then raise exception '0783: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;
-- Words only: where the sentence is gone already, there is nothing to do
create or replace function pg_temp.words(p_name text, p_from text, p_to text) returns void language plpgsql as $$
declare f regprocedure;
begin
  for f in select oid from pg_proc where proname = p_name and pronamespace = 'public'::regnamespace and position(p_from in prosrc) > 0 loop
    execute replace(replace(pg_get_functiondef(f), E'\r', ''), p_from, p_to);
  end loop;
end $$;

-- ---------------------------------------------------------------- a bill that didn't match: the reason is the person's own
do $$ begin
  perform pg_temp.swap('resolve_invoice(text,text,text)', $x$  if p_how = 'hold' then
    update$x$, $x$  if p_how in ('accept_variance', 'not_duplicate') and i.status in ('Match exception', 'Possible duplicate') and length(trim(coalesce(p_note, ''))) < 3 then
    return refuse('finance.match.resolve', case p_how when 'accept_variance' then 'Say why the difference is right to pay. An auditor reads it on the bill.'
      else 'Say what you compared and how the two bills differ. An auditor reads it on the bill.' end, i.id);
  end if;
  if p_how = 'hold' then
    update$x$);
  -- The match writes its own note, so the reason goes on after it
  perform pg_temp.swap('resolve_invoice(text,text,text)', $x$    perform match_invoice(i.id);
$x$, $x$    perform match_invoice(i.id);
    update invoices set note = concat_ws(' ', note, 'Not a duplicate: ' || trim(p_note)) where id = i.id;
    perform write_audit('finance.match.resolve', 'Allowed', i.id || ' is not a duplicate: ' || trim(p_note));
$x$);
end $$;

-- ---------------------------------------------------------------- words
do $$ begin
  perform pg_temp.words('receipt_account_check', 'closing the year (BF-20)', 'closing the year');
  perform pg_temp.words('vendor_payments_by_year', '(IRS instructions for information returns, V-14 in the source pack, not yet supplied)', '(the IRS instructions for information returns)');
  perform pg_temp.words('audit_working_papers', 'the AFR data feed specification has not been supplied.', 'K12 Stack has not loaded TEA''''s layout for the annual financial report yet.');
  perform pg_temp.words('check_investment', 'Not encoded: the statute text has not been supplied (UNVERIFIED', 'The system does not check this against the statute (UNVERIFIED');
  perform pg_temp.words('comm_overview', 'the texting rules (C-01) are not supplied', 'the law on school texts has not been checked yet');
  perform pg_temp.words('_gc_compose_action', '(the texting rules, C-01, are not supplied)', '(the law on school texts has not been checked yet)');
  perform pg_temp.words('draft_message', 'directory information policy (C-01) have not been supplied', 'directory information policy have not been checked yet');
  -- Payroll: the sentences only. What a run figures and what it refuses are the same.
  perform pg_temp.words('save_deduction_code', 'comes only from P-01 and P-03.', 'comes only from the IRS and TRS rules.');
  perform pg_temp.words('set_trs_membership', 'comes only from P-03.', 'comes only from the TRS rules.');
  perform pg_temp.words('enter_election_for', 'comes only from IRS Publication 15-T (P-01), which is not supplied. Nothing was saved.', 'comes only from IRS Publication 15-T. Nothing was saved.');
  perform pg_temp.words('record_withholding_order', 'come only from P-06.', 'come only from the law, which has not been read into the system yet.');
  perform pg_temp.words('payroll_period_totals', '(P-03, P-04, P-05) are not supplied', 'have not been loaded');
  perform pg_temp.words('_payroll_build', 'come only from P-06.', 'come only from the law, which has not been read into the system yet.');
  perform pg_temp.words('_payroll_build', 'Pause and confirm (P-01, P-03).', 'Pause and confirm: it comes only from the IRS and TRS rules.');
  -- 0311 read both sections on December 22, 2026. The W-9 instructions are still not read
  perform pg_temp.words('vendor_compliance_gaps', 'have not been read (V-14).', 'have not been checked yet.');
  perform pg_temp.words('vendor_compliance_gaps', 'Pause and confirm: Local Gov''''t Code ch. 176 has not been read (V-07).', 'Tex. Local Gov''''t Code § 176.006, checked December 22, 2026.');
  perform pg_temp.words('vendor_compliance_gaps', 'Pause and confirm: the law on certificates of interested parties has not been read (V-08).', 'Tex. Gov''''t Code § 2252.908, checked December 22, 2026.');
end $$;
-- ---------------------------------------------------------------- end of finance and purchasing

select _hand_functions_to_app();
