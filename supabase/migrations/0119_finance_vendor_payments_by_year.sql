-- 0119 BF-12: payments to vendors by calendar year. The worksheet only.
--
-- The IRS instructions for information returns (V-14 in the source pack) are not in
-- docs/knowledge-base/business-finance-sources/, so this builds no box mapping, no reporting threshold, no
-- form and no export. It totals what the district actually paid each vendor in a calendar year -- released payments
-- that were not voided, by the date paid -- next to the tax classification and last four of the tax id from the
-- vendor file (0117), and flags what a person must look at. Which vendors and which payments are reportable, and
-- how, is UNVERIFIED -- LEGAL REVIEW REQUIRED.

create or replace function vendor_payments_by_year(p_year int)
returns table (vendor uuid, vendor_key text, vendor_name text, tax_classification text, tax_id_last4 text,
               payments int, total numeric, card_total numeric, flags text, basis text)
language sql stable security definer set search_path = public as $$
  select v.id, v.key, v.name, w.tax_classification, w.tax_id_last4,
         count(*)::int, sum(p.amount), coalesce(sum(p.amount) filter (where p.method = 'card'), 0),
         nullif(concat_ws(' ',
           case when bool_or(p.method = 'card') then 'Includes card payments; whether they are reported here or by the card company is unverified.' end,
           case when w.status is distinct from 'On file' then 'No W-9 on file.' end,
           case when w.status = 'On file' and w.tax_classification is null then 'The W-9''s tax classification is not recorded.' end), ''),
         'Totals are released payments not voided, by the date paid. Which vendors and payments are reportable, and the form, box and threshold, are UNVERIFIED — LEGAL REVIEW REQUIRED (IRS instructions for information returns, V-14 in the source pack, not yet supplied).'
    from payments p
    join records v on v.id = p.vendor
    left join vendor_compliance w on w.vendor = p.vendor and w.kind = 'w9'
   where p.status = 'Issued' and p.paid_on >= make_date(p_year, 1, 1) and p.paid_on < make_date(p_year + 1, 1, 1)
     and finance_staff()
   group by v.id, v.key, v.name, w.tax_classification, w.tax_id_last4, w.status
   order by sum(p.amount) desc, v.name
$$;

select _hand_functions_to_app();
