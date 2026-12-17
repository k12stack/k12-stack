-- 0257 Payroll: the official tax and TRS rates, each with its publisher, as payroll's source of truth.
--
-- The owner asked (2026-12-17) for the real public rates in place of the demo's made-up practice figures, read at the
-- publisher and used as the source of truth. Every number below was read on the publisher's own site on 2026-12-17 and
-- confirmed on a second official page; payroll_rate_sources records both, with the dates each rate applies to.
--
--   Federal income tax withholding   IRS Publication 15-T (2026 and 2027): Worksheet 1A and the Annual Percentage
--                                    Method tables. Confirmed against the IRS's yearly inflation adjustments.
--   Social Security and Medicare     IRS Publication 15 (2026 and 2027). Wage base confirmed with the SSA.
--   Additional Medicare Tax          IRS Q&A on the Additional Medicare Tax; confirmed by IRS Tax Topic 560.
--   TRS contributions                TRS of Texas, Reporting Contribution Rates (2025-26, 2026-27). Member rate
--                                    confirmed on TRS's Member Contributions page. 2027-28 is not published yet.
--   Texas income tax                 None. Texas.gov "Texas Taxes"; confirmed by the Texas Legislative Council.
--   TEA                              TEA sets none of these. It publishes the state minimum salary schedule, which TRS
--                                    uses only for the statutory minimum contribution (not figured here).
--
-- What this replaces: the first version of 0257 (never applied anywhere) added a `sample` flag and let a demo load
-- made-up rates. That is gone. A demo and a real district read the same official rows.
--
-- What holds, by construction:
--   * A rate is a row only where its publisher has published it. A period that is not published yet is a row in
--     payroll_rate_sources with status not_published and no rate, and a run on that date says so and is blocked.
--   * Every tax and TRS row names its payroll_rate_sources row (foreign key), so every pay line can say where its
--     number came from.
--   * Global tables: written only by migrations. Updating a rate is a new migration that follows
--     docs/knowledge-base/business-finance-sources/payroll-rates-update.md.

-- ------------------------------------------------------------------ where every rate comes from
create table payroll_rate_sources (
  id             text primary key,
  kind           text not null check (kind in ('federal_withholding', 'fica', 'additional_medicare', 'medicare_coverage', 'trs', 'state_income_tax')),
  covers         text not null,              -- the tax year (2027), the TRS school year (2026-27), or 'standing'
  status         text not null check (status in ('published', 'not_published')),
  publisher      text not null,
  document       text not null,
  edition        text,
  url            text not null,
  where_in       text,                       -- the worksheet, table or page the figures were read from
  effective_from date,
  effective_to   date,
  confirmed_by   text,                       -- the second official page the figures were checked against
  checked        date not null,              -- the day someone read the publisher's page
  next_check     date,                       -- when to look for the next edition or a change
  checker        text not null default 'Director of Payroll',
  note           text,
  check (status = 'not_published' or (effective_from is not null and confirmed_by is not null))
);
alter table payroll_rate_sources enable row level security;
create policy payroll_rate_sources_read on payroll_rate_sources for select to authenticated using (true);
grant select on payroll_rate_sources to authenticated, k12_app;
comment on table payroll_rate_sources is 'Global. Where each payroll rate comes from: publisher, document, address, dates, the day it was checked and who checks it next. Written only by migrations.';

insert into payroll_rate_sources (id, kind, covers, status, publisher, document, edition, url, where_in, effective_from, effective_to, confirmed_by, checked, next_check, note) values
  ('IRS-15T-2026', 'federal_withholding', '2026', 'published', 'Internal Revenue Service', 'Publication 15-T, Federal Income Tax Withholding Methods',
   'For use in 2026. Cat. No. 32112B, dated Dec 3, 2025', 'https://www.irs.gov/pub/irs-prior/p15t--2026.pdf',
   'Section 1: Worksheet 1A and the Annual Percentage Method tables (standard and Form W-4 Step 2 checkbox)', '2026-01-01', '2026-12-31',
   'IRS news release IR-2025-103 (Rev. Proc. 2025-32): 2026 standard deductions of $16,100, $32,200 and $24,150, and the 2026 brackets. Each table row is the bracket plus the Worksheet 1A adjustment.',
   '2026-12-17', null, null),
  ('IRS-15T-2027', 'federal_withholding', '2027', 'published', 'Internal Revenue Service', 'Publication 15-T, Federal Income Tax Withholding Methods',
   'For use in 2027. Cat. No. 32112B, dated Dec 2, 2026', 'https://www.irs.gov/pub/irs-pdf/p15t.pdf',
   'Section 1: Worksheet 1A and the Annual Percentage Method tables (standard and Form W-4 Step 2 checkbox)', '2027-01-01', '2027-12-31',
   'IRS news release IR-2026-133 (Rev. Proc. 2026-35, https://www.irs.gov/pub/irs-drop/rp-26-35.pdf): 2027 standard deductions of $16,600, $33,200 and $24,925, and the 2027 brackets.',
   '2026-12-17', '2027-12-15', 'This address always holds the newest edition. When the 2028 edition appears there, this one moves to irs-prior.'),
  ('IRS-15-2026', 'fica', '2026', 'published', 'Internal Revenue Service', 'Publication 15 (Circular E), Employer''s Tax Guide',
   'For use in 2026. Cat. No. 10000W, dated Dec 15, 2025', 'https://www.irs.gov/pub/irs-prior/p15--2026.pdf',
   'What''s New and Reminders, pages 2 and 3: Social Security 6.2% each for employer and employee on wages up to $184,500; Medicare 1.45% each, no limit', '2026-01-01', '2026-12-31',
   'Social Security Administration, Contribution and Benefit Base (https://www.ssa.gov/OACT/cola/cbbdet.html): $184,500 for 2026.',
   '2026-12-17', null, null),
  ('IRS-15-2027', 'fica', '2027', 'published', 'Internal Revenue Service', 'Publication 15 (Circular E), Employer''s Tax Guide',
   'For use in 2027', 'https://www.irs.gov/pub/irs-pdf/p15.pdf',
   'What''s New: Social Security 6.2% each on wages up to $192,300; Medicare 1.45% each, unchanged from 2026', '2027-01-01', '2027-12-31',
   'Social Security Administration, Contribution and Benefit Base (https://www.ssa.gov/OACT/cola/cbbdet.html): $192,300 for 2027.',
   '2026-12-17', '2027-10-31', 'SSA announces the next wage base in October; the IRS prints it in the next Publication 15 in December.'),
  ('IRS-ADMT', 'additional_medicare', 'standing', 'published', 'Internal Revenue Service', 'Questions and Answers for the Additional Medicare Tax',
   null, 'https://www.irs.gov/ADMTfaqs',
   'An employer withholds 0.9% on Medicare wages paid to an employee over $200,000 in a calendar year, whatever the filing status. There is no employer match.', '2013-01-01', null,
   'IRS Tax Topic 560, Additional Medicare Tax (https://www.irs.gov/taxtopics/tc560), last reviewed Nov 25, 2026.',
   '2026-12-17', '2027-12-15', 'The rate and the $200,000 are set in law (IRC 3101(b)(2), 3102(f)) and are not adjusted for inflation.'),
  ('SSA-MEDICARE-1986', 'medicare_coverage', 'standing', 'published', 'Social Security Administration', 'Mandatory Medicare Coverage (State and Local Government Employers)',
   null, 'https://www.ssa.gov/slge/mand_med_cov.htm',
   'State and local employees hired or rehired after March 31, 1986 are covered by Medicare whether or not the employer takes part in Social Security. The exception is continuous employment with the same employer since before April 1, 1986.', '1986-04-01', null,
   'IRS Publication 15 (2026): questions about Social Security coverage under a section 218 agreement go to the state''s Social Security administrator.',
   '2026-12-17', null, 'Why Medicare is withheld even where the district does not take part in Social Security. The pre-April 1986 exception is not modeled.'),
  ('TRS-2025-26', 'trs', '2025-26', 'published', 'Teacher Retirement System of Texas', 'Reporting Contribution Rates FY2018-Present',
   'Fiscal year 2025-26', 'https://trs.texas.gov/employers/contribution-resources/rates',
   'The FY 2025-26 rates, effective with compensation paid on or after September 1, 2025', '2025-09-01', '2026-08-31',
   'TRS, Member Contributions (https://trs.texas.gov/pension-benefits/know-benefits/understand-benefits/member-contributions): member contributions are deducted pre-tax. FY 2024-25 shows the same rates on the same page.',
   '2026-12-17', null, null),
  ('TRS-2026-27', 'trs', '2026-27', 'published', 'Teacher Retirement System of Texas', 'Reporting Contribution Rates FY2018-Present',
   'Fiscal year 2026-27', 'https://trs.texas.gov/employers/contribution-resources/rates',
   'The FY 2026-27 rates, effective with compensation paid on or after September 1, 2026', '2026-09-01', '2027-08-31',
   'TRS, Member Contributions (https://trs.texas.gov/pension-benefits/know-benefits/understand-benefits/member-contributions): 8.25% for FY 2026-27, deducted pre-tax.',
   '2026-12-17', null, null),
  ('TRS-2027-28', 'trs', '2027-28', 'not_published', 'Teacher Retirement System of Texas', 'Reporting Contribution Rates FY2018-Present',
   null, 'https://trs.texas.gov/employers/contribution-resources/rates',
   'The page lists FY 2026-27 as its newest year', null, null, null,
   '2026-12-17', '2027-07-01', 'Not published as of 2026-12-17. A run paid on or after September 1, 2027 is blocked until a migration loads the rates TRS publishes.'),
  ('TX-NO-INCOME-TAX', 'state_income_tax', 'standing', 'published', 'State of Texas (Texas.gov)', 'Texas Taxes',
   null, 'https://www.texas.gov/business-taxes/taxes',
   '"Texas does not have a state personal income tax"', '1876-01-01', null,
   'Texas Legislative Council, Texas Taxes: Overview and Glossary (March 2013, https://tlc.texas.gov/docs/policy/TX_taxes_overview.pdf): "Texas does not have a personal income tax."',
   '2026-12-17', null, 'So Texas payroll withholds no state income tax and files no state withholding return. Pay for work done in another state is not handled.');

-- ------------------------------------------------------------------ the tax tables: one row per table the IRS prints
alter table tax_tables drop constraint tax_tables_pkey;
alter table tax_tables drop constraint tax_tables_kind_check;
alter table tax_tables add constraint tax_tables_kind_check check (kind in ('federal_withholding', 'federal_worksheet', 'fica'));
alter table tax_tables add column schedule text not null default 'any' check (schedule in ('standard', 'checkbox', 'any'));
alter table tax_tables add primary key (tax_year, kind, frequency, filing_status, schedule);
alter table tax_tables add constraint tax_tables_source_fk foreign key (source_id) references payroll_rate_sources(id);
comment on column tax_tables.rows is 'federal_withholding: the annual table, [{over, base, rate}] = columns A, C and D. federal_worksheet: the Worksheet 1A amounts. fica: {ss_rate, ss_wage_base, medicare_rate, addl_medicare_rate, addl_medicare_threshold}.';
comment on column tax_tables.schedule is 'federal_withholding: standard, or checkbox for a 2020-or-later Form W-4 with Step 2 checked.';
comment on column tax_tables.source_id is 'The payroll_rate_sources row it was read from.';

insert into tax_tables (tax_year, kind, frequency, filing_status, schedule, rows, source_id, source_ref, verified) values
  (2026, 'federal_withholding', 'annual', 'married_jointly', 'standard',
   '[{"over": 0, "base": 0, "rate": 0}, {"over": 19300, "base": 0, "rate": 0.1}, {"over": 44100, "base": 2480, "rate": 0.12}, {"over": 120100, "base": 11600, "rate": 0.22}, {"over": 230700, "base": 35932, "rate": 0.24}, {"over": 422850, "base": 82048, "rate": 0.32}, {"over": 531750, "base": 116896, "rate": 0.35}, {"over": 788000, "base": 206583.5, "rate": 0.37}]',
   'IRS-15T-2026', 'Pub. 15-T (2026), Annual Percentage Method table, standard withholding, married jointly', '2026-12-17'),
  (2026, 'federal_withholding', 'annual', 'single', 'standard',
   '[{"over": 0, "base": 0, "rate": 0}, {"over": 7500, "base": 0, "rate": 0.1}, {"over": 19900, "base": 1240, "rate": 0.12}, {"over": 57900, "base": 5800, "rate": 0.22}, {"over": 113200, "base": 17966, "rate": 0.24}, {"over": 209275, "base": 41024, "rate": 0.32}, {"over": 263725, "base": 58448, "rate": 0.35}, {"over": 648100, "base": 192979.25, "rate": 0.37}]',
   'IRS-15T-2026', 'Pub. 15-T (2026), Annual Percentage Method table, standard withholding, single', '2026-12-17'),
  (2026, 'federal_withholding', 'annual', 'head_of_household', 'standard',
   '[{"over": 0, "base": 0, "rate": 0}, {"over": 15550, "base": 0, "rate": 0.1}, {"over": 33250, "base": 1770, "rate": 0.12}, {"over": 83000, "base": 7740, "rate": 0.22}, {"over": 121250, "base": 16155, "rate": 0.24}, {"over": 217300, "base": 39207, "rate": 0.32}, {"over": 271750, "base": 56631, "rate": 0.35}, {"over": 656150, "base": 191171, "rate": 0.37}]',
   'IRS-15T-2026', 'Pub. 15-T (2026), Annual Percentage Method table, standard withholding, head of household', '2026-12-17'),
  (2026, 'federal_withholding', 'annual', 'married_jointly', 'checkbox',
   '[{"over": 0, "base": 0, "rate": 0}, {"over": 16100, "base": 0, "rate": 0.1}, {"over": 28500, "base": 1240, "rate": 0.12}, {"over": 66500, "base": 5800, "rate": 0.22}, {"over": 121800, "base": 17966, "rate": 0.24}, {"over": 217875, "base": 41024, "rate": 0.32}, {"over": 272325, "base": 58448, "rate": 0.35}, {"over": 400450, "base": 103291.75, "rate": 0.37}]',
   'IRS-15T-2026', 'Pub. 15-T (2026), Annual Percentage Method table, W-4 Step 2 checkbox withholding, married jointly', '2026-12-17'),
  (2026, 'federal_withholding', 'annual', 'single', 'checkbox',
   '[{"over": 0, "base": 0, "rate": 0}, {"over": 8050, "base": 0, "rate": 0.1}, {"over": 14250, "base": 620, "rate": 0.12}, {"over": 33250, "base": 2900, "rate": 0.22}, {"over": 60900, "base": 8983, "rate": 0.24}, {"over": 108938, "base": 20512, "rate": 0.32}, {"over": 136163, "base": 29224, "rate": 0.35}, {"over": 328350, "base": 96489.63, "rate": 0.37}]',
   'IRS-15T-2026', 'Pub. 15-T (2026), Annual Percentage Method table, W-4 Step 2 checkbox withholding, single', '2026-12-17'),
  (2026, 'federal_withholding', 'annual', 'head_of_household', 'checkbox',
   '[{"over": 0, "base": 0, "rate": 0}, {"over": 12075, "base": 0, "rate": 0.1}, {"over": 20925, "base": 885, "rate": 0.12}, {"over": 45800, "base": 3870, "rate": 0.22}, {"over": 64925, "base": 8077.5, "rate": 0.24}, {"over": 112950, "base": 19603.5, "rate": 0.32}, {"over": 140175, "base": 28315.5, "rate": 0.35}, {"over": 332375, "base": 95585.5, "rate": 0.37}]',
   'IRS-15T-2026', 'Pub. 15-T (2026), Annual Percentage Method table, W-4 Step 2 checkbox withholding, head of household', '2026-12-17'),
  (2027, 'federal_withholding', 'annual', 'married_jointly', 'standard',
   '[{"over": 0, "base": 0, "rate": 0}, {"over": 20300, "base": 0, "rate": 0.1}, {"over": 45900, "base": 2560, "rate": 0.12}, {"over": 124350, "base": 11974, "rate": 0.22}, {"over": 238550, "base": 37098, "rate": 0.24}, {"over": 436950, "base": 84714, "rate": 0.32}, {"over": 549400, "base": 120698, "rate": 0.35}, {"over": 813950, "base": 213290.5, "rate": 0.37}]',
   'IRS-15T-2027', 'Pub. 15-T (2027), Annual Percentage Method table, standard withholding, married jointly', '2026-12-17'),
  (2027, 'federal_withholding', 'annual', 'single', 'standard',
   '[{"over": 0, "base": 0, "rate": 0}, {"over": 8000, "base": 0, "rate": 0.1}, {"over": 20800, "base": 1280, "rate": 0.12}, {"over": 60025, "base": 5987, "rate": 0.22}, {"over": 117125, "base": 18549, "rate": 0.24}, {"over": 216325, "base": 42357, "rate": 0.32}, {"over": 272550, "base": 60349, "rate": 0.35}, {"over": 669375, "base": 199237.75, "rate": 0.37}]',
   'IRS-15T-2027', 'Pub. 15-T (2027), Annual Percentage Method table, standard withholding, single', '2026-12-17'),
  (2027, 'federal_withholding', 'annual', 'head_of_household', 'standard',
   '[{"over": 0, "base": 0, "rate": 0}, {"over": 16325, "base": 0, "rate": 0.1}, {"over": 34575, "base": 1825, "rate": 0.12}, {"over": 85975, "base": 7993, "rate": 0.22}, {"over": 125425, "base": 16672, "rate": 0.24}, {"over": 224625, "base": 40480, "rate": 0.32}, {"over": 280875, "base": 58480, "rate": 0.35}, {"over": 677675, "base": 197360, "rate": 0.37}]',
   'IRS-15T-2027', 'Pub. 15-T (2027), Annual Percentage Method table, standard withholding, head of household', '2026-12-17'),
  (2027, 'federal_withholding', 'annual', 'married_jointly', 'checkbox',
   '[{"over": 0, "base": 0, "rate": 0}, {"over": 16600, "base": 0, "rate": 0.1}, {"over": 29400, "base": 1280, "rate": 0.12}, {"over": 68625, "base": 5987, "rate": 0.22}, {"over": 125725, "base": 18549, "rate": 0.24}, {"over": 224925, "base": 42357, "rate": 0.32}, {"over": 281150, "base": 60349, "rate": 0.35}, {"over": 413425, "base": 106645.25, "rate": 0.37}]',
   'IRS-15T-2027', 'Pub. 15-T (2027), Annual Percentage Method table, W-4 Step 2 checkbox withholding, married jointly', '2026-12-17'),
  (2027, 'federal_withholding', 'annual', 'single', 'checkbox',
   '[{"over": 0, "base": 0, "rate": 0}, {"over": 8300, "base": 0, "rate": 0.1}, {"over": 14700, "base": 640, "rate": 0.12}, {"over": 34313, "base": 2993.5, "rate": 0.22}, {"over": 62863, "base": 9274.5, "rate": 0.24}, {"over": 112463, "base": 21178.5, "rate": 0.32}, {"over": 140575, "base": 30174.5, "rate": 0.35}, {"over": 338988, "base": 99618.88, "rate": 0.37}]',
   'IRS-15T-2027', 'Pub. 15-T (2027), Annual Percentage Method table, W-4 Step 2 checkbox withholding, single', '2026-12-17'),
  (2027, 'federal_withholding', 'annual', 'head_of_household', 'checkbox',
   '[{"over": 0, "base": 0, "rate": 0}, {"over": 12463, "base": 0, "rate": 0.1}, {"over": 21588, "base": 912.5, "rate": 0.12}, {"over": 47288, "base": 3996.5, "rate": 0.22}, {"over": 67013, "base": 8336, "rate": 0.24}, {"over": 116613, "base": 20240, "rate": 0.32}, {"over": 144738, "base": 29240, "rate": 0.35}, {"over": 343138, "base": 98680, "rate": 0.37}]',
   'IRS-15T-2027', 'Pub. 15-T (2027), Annual Percentage Method table, W-4 Step 2 checkbox withholding, head of household', '2026-12-17')
;
insert into tax_tables (tax_year, kind, frequency, filing_status, schedule, rows, source_id, source_ref, verified)
select y, 'federal_worksheet', 'any', 'any', 'any',
       '{"line_1g_married_jointly": 12900, "line_1g_other": 8600, "allowance": 4300,
         "periods": {"semiannual": 2, "quarterly": 4, "monthly": 12, "semimonthly": 24, "biweekly": 26, "weekly": 52, "daily": 260}}',
       'IRS-15T-' || y, 'Pub. 15-T (' || y || '), Worksheet 1A: line 1g, line 1k and the table of pay periods', date '2026-12-17'
  from unnest(array[2026, 2027]) y;
insert into tax_tables (tax_year, kind, frequency, filing_status, schedule, rows, source_id, source_ref, verified) values
  (2026, 'fica', 'any', 'any', 'any', '{"ss_rate": 0.062, "ss_wage_base": 184500, "medicare_rate": 0.0145, "addl_medicare_rate": 0.009, "addl_medicare_threshold": 200000}',
   'IRS-15-2026', 'Pub. 15 (2026), pages 2 and 3; Additional Medicare from the IRS Q&A', '2026-12-17'),
  (2027, 'fica', 'any', 'any', 'any', '{"ss_rate": 0.062, "ss_wage_base": 192300, "medicare_rate": 0.0145, "addl_medicare_rate": 0.009, "addl_medicare_threshold": 200000}',
   'IRS-15-2027', 'Pub. 15 (2027), What''s New; Additional Medicare from the IRS Q&A', '2026-12-17');

-- ------------------------------------------------------------------ TRS: every contribution TRS lists for a district
alter table trs_rates
  add column member_care_rate       numeric(6,5) not null,
  add column employer_care_rate     numeric(6,5) not null,
  add column state_rate             numeric(6,5) not null,
  add column federal_care_rate      numeric(6,5) not null,
  add column pension_surcharge_rate numeric(6,5) not null,
  add column care_surcharge_monthly numeric(8,2) not null,
  add column effective_from         date not null,
  add column effective_to           date not null;
alter table trs_rates add constraint trs_rates_source_fk foreign key (source_id) references payroll_rate_sources(id);
comment on column trs_rates.member_rate is 'Member retirement contribution, withheld before federal income tax (not before Social Security or Medicare).';
comment on column trs_rates.employer_rate is 'Public Education Employer contribution, paid by the district on every member''s pay.';
comment on column trs_rates.member_care_rate is 'Member TRS-Care contribution. Not tax-sheltered: withheld after tax.';
comment on column trs_rates.employer_care_rate is 'Reporting entity TRS-Care contribution, paid by the district.';
comment on column trs_rates.state_rate is 'State contribution rate. The district pays it for a new member''s first 90 days, on federal or private grant pay, and on pay above the state minimum (statutory minimum). Not figured yet.';
insert into trs_rates (school_year, member_rate, employer_rate, member_care_rate, employer_care_rate, state_rate, federal_care_rate,
                       pension_surcharge_rate, care_surcharge_monthly, effective_from, effective_to, source_id, source_ref, verified) values
  ('2025-26', 0.0825, 0.02, 0.0065, 0.0075, 0.0825, 0.0125, 0.165, 535, '2025-09-01', '2026-08-31', 'TRS-2025-26', 'Reporting Contribution Rates, FY 2025-26', '2026-12-17'),
  ('2026-27', 0.0825, 0.02, 0.0065, 0.0075, 0.0825, 0.0125, 0.165, 535, '2026-09-01', '2027-08-31', 'TRS-2026-27', 'Reporting Contribution Rates, FY 2026-27', '2026-12-17');

-- ------------------------------------------------------------------ the rules that read them
-- TRS rates change with compensation paid on or after September 1.
create or replace function _trs_school_year(p_date date) returns text language sql immutable set search_path = public as $$
  select case when extract(month from p_date) >= 9 then extract(year from p_date)::int || '-' || right((extract(year from p_date)::int + 1)::text, 2)
              else (extract(year from p_date)::int - 1) || '-' || right(extract(year from p_date)::text, 2) end
$$;

-- What a payroll run says when a period has no rate: not published yet, or published and not loaded.
create or replace function _payroll_rate_gap(p_kind text, p_covers text) returns text language sql stable security definer set search_path = public as $$
  select coalesce(
    (select format('%s has not published it yet (checked %s; next check %s, by the %s).', s.publisher, to_char(s.checked, 'Mon FMDD, YYYY'),
                   coalesce(to_char(s.next_check, 'Mon FMDD, YYYY'), 'not set'), s.checker)
       from payroll_rate_sources s where s.kind = p_kind and s.covers = p_covers and s.status = 'not_published' order by s.checked desc limit 1),
    'It is not loaded. Loading it is a migration (docs/knowledge-base/business-finance-sources/payroll-rates-update.md).')
$$;

-- A W-4 field that holds a number, or an error when it holds something else.
create or replace function _w4_amount(p_form jsonb, p_key text) returns numeric language sql immutable set search_path = public as $$
  select case when coalesce(p_form ->> p_key, '') = '' then 0
              when (p_form ->> p_key) ~ '^\s*\$?\d{1,9}(,\d{3})*(\.\d+)?\s*$' then replace(replace(p_form ->> p_key, '$', ''), ',', '')::numeric end
$$;

-- Federal income tax withholding: IRS Publication 15-T, Worksheet 1A (the Annual Percentage Method), for a Form W-4
-- from 2020 or later and for one from before 2020. p_wage is the period's wages after the deductions that come before
-- federal income tax (the TRS member contribution among them). p_form is the W-4 as the employee wrote it; null means
-- no W-4 was furnished, which Publication 15-T says to treat as Single (or Married filing separately) with no entries.
--   2020 or later: filing_status (single, married_separately, married_jointly, qualifying_surviving_spouse,
--     head_of_household), step2_checkbox, step3_amount, step4a_other_income, step4b_deductions, step4c_extra.
--   Before 2020 (form_year before 2020, or allowances present): filing_status (single, married, married_single_rate),
--     allowances, extra_withholding.
-- Returns null when the year has no table, and {error} when the form cannot be read. Never guesses.
drop function calc_federal_withholding(numeric, int, text, text);
create or replace function calc_federal_withholding(p_wage numeric, p_year int, p_frequency text, p_form jsonb default null)
returns jsonb language plpgsql stable security definer set search_path = public as $$
declare ws tax_tables; t tax_tables; r jsonb; per numeric; raw text; st text; sch text := 'standard'; pre boolean; w4 text;
        l1c numeric; l1d numeric := 0; l1f numeric := 0; l1g numeric := 0; allow numeric := 0; adj numeric; l2g numeric; l2h numeric;
        l3b numeric := 0; l4a numeric := 0; amt numeric; bad text;
begin
  select * into ws from tax_tables where tax_year = p_year and kind = 'federal_worksheet';
  if ws.tax_year is null then return null; end if;
  per := (ws.rows -> 'periods' ->> p_frequency)::numeric;
  if per is null then return jsonb_build_object('error', format('Publication 15-T has no pay period called %s.', p_frequency)); end if;
  if p_form is null or p_form = '{}'::jsonb then
    w4 := 'none'; st := 'single'; pre := false;
  else
    raw := lower(trim(coalesce(p_form ->> 'filing_status', '')));
    if coalesce(p_form ->> 'form_year', '') !~ '^(\d{4})?$' then
      return jsonb_build_object('error', format('The W-4''s form year (%s) is not a year. Pause and confirm.', p_form ->> 'form_year'));
    end if;
    pre := coalesce(nullif(p_form ->> 'form_year', '')::int < 2020, p_form ? 'allowances');
    w4 := case when pre then 'before_2020' else '2020_or_later' end;
    st := case when pre then case raw when 'married' then 'married_jointly' when 'single' then 'single' when 'married_single_rate' then 'single' end
               else case raw when 'single' then 'single' when 'married_separately' then 'single' when 'married_jointly' then 'married_jointly'
                             when 'qualifying_surviving_spouse' then 'married_jointly' when 'head_of_household' then 'head_of_household' end end;
    if st is null then
      return jsonb_build_object('error', format('The W-4 on file has a filing status Payroll cannot read (%s). Pause and confirm.', coalesce(nullif(raw, ''), 'blank')));
    end if;
    select string_agg(k, ', ') into bad from unnest(array['step3_amount', 'step4a_other_income', 'step4b_deductions', 'step4c_extra', 'allowances', 'extra_withholding']) k
     where _w4_amount(p_form, k) is null;
    if bad is not null then return jsonb_build_object('error', format('The W-4 on file has an amount Payroll cannot read (%s). Pause and confirm.', bad)); end if;
    if not pre and lower(coalesce(p_form ->> 'step2_checkbox', '')) in ('true', 'yes', '1', 'checked', 'x') then sch := 'checkbox'; end if;
  end if;

  l1c := p_wage * per;                                                              -- 1a x 1b
  if pre then
    allow := _w4_amount(p_form, 'allowances') * (ws.rows ->> 'allowance')::numeric;  -- 1j x $4,300 = 1k
    adj := greatest(0, l1c - allow);                                                 -- 1l
    l4a := _w4_amount(p_form, 'extra_withholding');                                  -- line 6 of the old form
  else
    l1d := _w4_amount(p_form, 'step4a_other_income');
    l1f := _w4_amount(p_form, 'step4b_deductions');
    l1g := case when sch = 'checkbox' then 0 when st = 'married_jointly' then (ws.rows ->> 'line_1g_married_jointly')::numeric else (ws.rows ->> 'line_1g_other')::numeric end;
    adj := greatest(0, l1c + l1d - (l1f + l1g));                                      -- 1i
    l3b := _w4_amount(p_form, 'step3_amount') / per;                                 -- 3a / 1b
    l4a := _w4_amount(p_form, 'step4c_extra');
  end if;
  select * into t from tax_tables where tax_year = p_year and kind = 'federal_withholding' and frequency = 'annual' and filing_status = st and schedule = sch;
  if t.tax_year is null then return jsonb_build_object('error', format('The %s table for %s, %s, is not loaded. Pause and confirm.', p_year, st, sch)); end if;
  select x into r from jsonb_array_elements(t.rows) x where (x ->> 'over')::numeric <= adj order by (x ->> 'over')::numeric desc limit 1;
  l2g := (r ->> 'base')::numeric + (r ->> 'rate')::numeric * (adj - (r ->> 'over')::numeric);
  l2h := l2g / per;
  amt := round(greatest(0, l2h - l3b) + l4a, 2);                                     -- 3c + 4a = 4b
  return jsonb_build_object('amount', amt, 'w4', w4, 'filing_status', st, 'schedule', sch, 'periods', per,
    'lines', jsonb_build_object('1c', round(l1c, 2), '1d', l1d, '1f', l1f, '1g', l1g, '1k', allow, 'adjusted_annual_wage', round(adj, 2),
                                'row', r, '2g', round(l2g, 2), '2h', round(l2h, 2), '3b', round(l3b, 2), '4a', l4a),
    'source', t.source_id, 'source_ref', t.source_ref);
end $$;

-- Social Security and Medicare for one paycheck. p_ytd is the person's Medicare wages already paid this calendar year;
-- Social Security stops at the wage base, and Additional Medicare starts above the threshold (employee only).
create or replace function calc_fica(p_wage numeric, p_ytd numeric, p_year int, p_social_security boolean)
returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object(
    'wage', p_wage, 'ytd', p_ytd, 'ss_wage', s.ssw, 'ss', round(s.ssw * (f.rows ->> 'ss_rate')::numeric, 2),
    'medicare', round(p_wage * (f.rows ->> 'medicare_rate')::numeric, 2),
    'addl_wage', s.aw, 'addl', round(s.aw * (f.rows ->> 'addl_medicare_rate')::numeric, 2),
    'ss_rate', (f.rows ->> 'ss_rate')::numeric, 'ss_wage_base', (f.rows ->> 'ss_wage_base')::numeric, 'medicare_rate', (f.rows ->> 'medicare_rate')::numeric,
    'addl_rate', (f.rows ->> 'addl_medicare_rate')::numeric, 'addl_threshold', (f.rows ->> 'addl_medicare_threshold')::numeric,
    'source', f.source_id)
    from tax_tables f,
         lateral (select case when p_social_security then greatest(0, least(p_wage, (f.rows ->> 'ss_wage_base')::numeric - coalesce(p_ytd, 0))) else 0 end ssw,
                         greatest(0, least(p_wage, coalesce(p_ytd, 0) + p_wage - (f.rows ->> 'addl_medicare_threshold')::numeric)) aw) s
   where f.tax_year = p_year and f.kind = 'fica'
$$;

-- Builds (or rebuilds) a draft's lines and exceptions. The same inputs always give the same answer.
-- 0257: figured from the official rates. TRS before federal income tax (the member contribution is withheld before it);
-- the TRS school year starts September 1; Social Security stops at the wage base and Additional Medicare starts at
-- $200,000, both counted over the calendar year; TRS-Care for the member and the district; the W-4's own entries.
create or replace function _payroll_build(p_run text) returns void language plpgsql security definer set search_path = public as $$
declare r pay_runs; g pay_groups; pp record; v_gross numeric; v_net numeric; fed jsonb; fica tax_tables; trs trs_rates; ss text; w4 jsonb; fx jsonb;
        yr int; sy text; ytd numeric; ficaw numeric; trs_member numeric; trs_lines boolean := false; prev_gross numeric; n_paid int; ded record; amt numeric; fw numeric; tw numeric; varpct numeric := coalesce((_setting('payroll_variance_percent') #>> '{}')::numeric, 10);
begin
  select * into r from pay_runs where id = p_run;
  select * into g from pay_groups where id = r.pay_group;
  delete from pay_run_lines where run = p_run;
  delete from pay_run_exceptions where run = p_run;
  yr := extract(year from r.pay_date)::int;
  sy := _trs_school_year(r.pay_date);
  ss := coalesce(_setting('payroll_social_security') #>> '{}', 'unknown');
  select * into fica from tax_tables where tax_year = yr and kind = 'fica' limit 1;
  select * into trs from trs_rates where school_year = sy;
  if not exists (select 1 from tax_tables where tax_year = yr and kind = 'federal_worksheet') then
    insert into pay_run_exceptions (run, kind, blocking, message) values (p_run, 'tax_unverified', true,
      format('Federal withholding for %s: Pause and confirm. IRS Publication 15-T for %s: %s', yr, yr, _payroll_rate_gap('federal_withholding', yr::text)));
  end if;
  if fica.tax_year is null or ss = 'unknown' then
    insert into pay_run_exceptions (run, kind, blocking, message) values (p_run, 'fica_unverified', true,
      case when ss = 'unknown' then 'Social Security and Medicare: the district has not said whether it takes part in Social Security (Payroll settings). Pause and confirm.'
           else format('Social Security and Medicare rates for %s: Pause and confirm. IRS Publication 15 for %s: %s', yr, yr, _payroll_rate_gap('fica', yr::text)) end);
  end if;
  if trs.school_year is null then
    insert into pay_run_exceptions (run, kind, blocking, message) values (p_run, 'trs_unverified', true,
      format('TRS rates for %s: Pause and confirm. TRS of Texas contribution rates for %s: %s', sy, sy, _payroll_rate_gap('trs', sy)));
  end if;

  for pp in select * from payroll_people where pay_group = r.pay_group and (r.only_person is null or person = r.only_person)
              and (status = 'Active' or (ends is not null and ends >= r.pay_date - 31))
              and (first_check is null or first_check <= r.pay_date) order by person loop
    -- earnings: a salaried contract is paid in the number of checks HR approved, the last one carrying the remainder
    select count(*) into n_paid from pay_run_lines l join pay_runs x on x.id = l.run
     where l.person = pp.person and l.code = 'REG' and x.status = 'Released' and x.pay_date >= coalesce(pp.first_check, x.pay_date)
       and not exists (select 1 from paychecks c where c.run = l.run and c.person = l.person and c.status = 'Voided');
    if pp.pay_type = 'Salaried' and coalesce(pp.check_amount, 0) > 0 and n_paid < coalesce(pp.checks, n_paid + 1) then
      insert into pay_run_lines (run, person, kind, code, amount, account, inputs, explanation)
        values (p_run, pp.person, 'earning', 'REG', case when n_paid + 1 = pp.checks then coalesce(pp.last_check, pp.check_amount) else pp.check_amount end,
                pp.account, jsonb_build_object('check_amount', pp.check_amount, 'checks', pp.checks, 'check_no', n_paid + 1, 'last_check', pp.last_check, 'trace', pp.trace),
                format('Regular pay: check %s of %s, the amount HR approved (pay rate, event %s).', n_paid + 1, pp.checks, pp.trace));
    elsif pp.pay_type = 'Hourly' then
      insert into pay_run_lines (run, person, kind, code, amount, hours, rate, account, inputs, explanation)
        select p_run, pp.person, 'earning', x.code, round(x.h * x.rt, 2), x.h, x.rt, pp.account, jsonb_build_object('weeks', x.ts),
               format('%s: %s hours at %s, from the weeks HR approved.', case x.code when 'REG' then 'Regular hours' else 'Overtime' end, x.h, to_char(x.rt, 'FM$990.00##'))
          from (select 'REG' code, sum(regular_hours) h, max(regular_rate) rt, jsonb_agg(timesheet) ts from pay_hours
                 where person = pp.person and status = 'Approved' and paid_run is null and week_end <= r.pay_date having sum(regular_hours) > 0
                union all
                select 'OT', sum(overtime_hours), max(overtime_rate), jsonb_agg(timesheet) from pay_hours
                 where person = pp.person and status = 'Approved' and paid_run is null and week_end <= r.pay_date having sum(overtime_hours) > 0) x;
    end if;
    if pp.account is null then
      insert into pay_run_exceptions (run, person, kind, blocking, message) values (p_run, pp.person, 'no_account', true,
        'No account to charge: HR sets the position''s account, and payroll takes it from HR''s events.');
    end if;
    if not exists (select 1 from pay_run_lines where run = p_run and person = pp.person and kind = 'earning')
       and coalesce(pp.check_amount, pp.hourly_rate) is null then
      insert into pay_run_exceptions (run, person, kind, blocking, message) values (p_run, pp.person, 'no_rate', true, 'No approved pay rate from HR. HR approves a rate first.');
    end if;
    insert into pay_run_lines (run, person, kind, code, amount, account, inputs, explanation)
      select p_run, pp.person, 'earning', 'DOCK', -d.amount, pp.account, jsonb_build_object('source', d.source, 'trace', d.trace),
             format('%s: %s docked at the daily rate HR set (event %s).', case d.kind when 'suspension' then 'Unpaid suspension' else 'Unpaid absence' end,
                    to_char(d.amount, 'FM$999,990.00'), d.trace)
        from pay_docks d where d.person = pp.person and d.status = 'Open' and d.paid_run is null;
    insert into pay_run_lines (run, person, kind, code, amount, account, inputs, explanation)
      select p_run, pp.person, 'earning', 'ADJ', j.amount, pp.account, jsonb_build_object('adjustment', j.id), 'One-time adjustment: ' || j.note
        from pay_adjustments j where j.person = pp.person and j.status = 'Approved' and j.paid_run is null;
    if exists (select 1 from pay_hours where person = pp.person and status = 'Held' and paid_run is null) then
      insert into pay_run_exceptions (run, person, kind, blocking, message) values (p_run, pp.person, 'hours_held', false,
        'A timesheet was reopened, so its hours are held until HR approves the week again.');
    end if;
    if exists (select 1 from withholding_orders where person = pp.person and starts <= r.pay_date and (ends is null or ends >= r.pay_date)) then
      insert into pay_run_exceptions (run, person, kind, blocking, message) values (p_run, pp.person, 'order_on_file', true,
        'Order on file. Pause and confirm. Its limits and priority come only from P-06. UNVERIFIED — LEGAL REVIEW REQUIRED.');
    end if;
    if not exists (select 1 from paychecks where person = pp.person and status = 'Issued') then
      insert into pay_run_exceptions (run, person, kind, blocking, message) values (p_run, pp.person, 'new', false, 'New this run: first paycheck.');
    end if;
    if pp.status = 'Ended' then
      insert into pay_run_exceptions (run, person, kind, blocking, message) values (p_run, pp.person, 'ended', false, format('Employment ended %s: this is a final check.', pp.ends));
    end if;

    select coalesce(sum(amount), 0) into v_gross from pay_run_lines where run = p_run and person = pp.person and kind = 'earning';
    -- deductions, capped at their annual limit
    for ded in select d.*, c.side, c.annual_limit, c.reduces_federal, c.reduces_trs from person_deductions d join deduction_codes c on c.code = d.code
                where d.person = pp.person and d.starts <= r.pay_date and (d.ends is null or d.ends >= r.pay_date) order by d.code loop
      amt := round(coalesce(ded.amount, v_gross * ded.percent), 2);
      if ded.annual_limit is not null then
        select coalesce(sum(l.amount), 0) into ytd from pay_run_lines l join pay_runs x on x.id = l.run
         where l.person = pp.person and l.code = ded.code and x.status = 'Released' and extract(year from x.pay_date) = yr
           and not exists (select 1 from paychecks c where c.run = l.run and c.person = l.person and c.status = 'Voided');
        ytd := ytd + coalesce((select sum(amount) from payroll_ytd_opening where employee_id = pp.employee_id and tax_year = yr and code = ded.code), 0);
        amt := greatest(0, least(amt, ded.annual_limit - ytd));
      end if;
      if amt > 0 then
        insert into pay_run_lines (run, person, kind, code, amount, inputs, explanation)
          values (p_run, pp.person, case ded.side when 'employer' then 'employer' else 'deduction' end, ded.code, amt,
                  jsonb_build_object('amount', ded.amount, 'percent', ded.percent, 'annual_limit', ded.annual_limit),
                  format('%s%s', ded.code, case when ded.annual_limit is not null then format(' (stops at %s a year)', to_char(ded.annual_limit, 'FM$999,990.00')) else '' end));
      end if;
    end loop;

    -- codes whose tax or TRS meaning is not yet set from a source file
    insert into pay_run_exceptions (run, person, kind, blocking, message)
      select distinct p_run, pp.person, 'code_unset', true,
             format('Code %s: whether it counts toward taxable or TRS wages is not set. Pause and confirm (P-01, P-03).', l.code)
        from pay_run_lines l left join earning_codes e on e.code = l.code and l.kind = 'earning'
                             left join deduction_codes d on d.code = l.code and l.kind in ('deduction', 'employer')
       where l.run = p_run and l.person = pp.person
         and ((l.kind = 'earning' and (e.federal_taxable is null or e.trs_creditable is null))
           or (l.kind in ('deduction', 'employer') and (d.reduces_federal is null or d.reduces_trs is null)));

    -- TRS first: the member contribution comes out before federal income tax (TRS: "withheld before taxes"; IRS: an
    -- employer pick-up under section 414(h)(2) is excluded from income tax wages, not from Social Security and Medicare).
    tw := (select coalesce(sum(l.amount), 0) from pay_run_lines l join earning_codes e on e.code = l.code where l.run = p_run and l.person = pp.person and l.kind = 'earning' and e.trs_creditable)
        - coalesce((select sum(l.amount) from pay_run_lines l join deduction_codes d on d.code = l.code
                    where l.run = p_run and l.person = pp.person and l.kind = 'deduction' and d.reduces_trs), 0);
    trs_member := 0;
    if trs.school_year is not null then
      if pp.trs_eligible is null then
        insert into pay_run_exceptions (run, person, kind, blocking, message) values (p_run, pp.person, 'trs_unknown', true,
          'Whether this person is a TRS member has not come from HR. Pause and confirm.');
      elsif pp.trs_eligible and tw > 0 then
        trs_member := round(tw * trs.member_rate, 2);
        trs_lines := true;
        insert into pay_run_lines (run, person, kind, code, amount, inputs, explanation)
          select p_run, pp.person, x.k, x.c, round(tw * x.rate, 2), jsonb_build_object('rate', x.rate, 'wage', tw, 'source', trs.source_id),
                 format('%s: %s%% of %s of TRS pay (TRS of Texas, %s, %s).', x.n, x.rate * 100, to_char(tw, 'FM$999,990.00'), trs.source_ref, trs.source_id)
            from (values ('tax', 'TRS', trs.member_rate, 'TRS member contribution, before federal income tax'),
                         ('tax', 'TRS_CARE', trs.member_care_rate, 'TRS-Care member contribution, after tax'),
                         ('employer', 'TRS_ER', trs.employer_rate, 'TRS Public Education Employer contribution, district share'),
                         ('employer', 'TRS_CARE_ER', trs.employer_care_rate, 'TRS-Care, district share')) x(k, c, rate, n)
           where round(tw * x.rate, 2) > 0;
      end if;
    end if;

    -- federal income tax: Publication 15-T, Worksheet 1A, on taxable pay less the deductions that come before it
    fw := (select coalesce(sum(l.amount), 0) from pay_run_lines l left join earning_codes e on e.code = l.code
            where l.run = p_run and l.person = pp.person and l.kind = 'earning' and e.federal_taxable is distinct from false)
        - coalesce((select sum(l.amount) from pay_run_lines l join deduction_codes d on d.code = l.code
                    where l.run = p_run and l.person = pp.person and l.kind = 'deduction' and d.reduces_federal), 0);
    ficaw := fw;
    fw := fw - trs_member;
    w4 := (select form from tax_elections where person = pp.person and effective <= r.pay_date order by effective desc, entered_at desc limit 1);
    fed := calc_federal_withholding(greatest(fw, 0), yr, g.frequency, w4);
    if fed ? 'error' then
      insert into pay_run_exceptions (run, person, kind, blocking, message) values (p_run, pp.person, 'w4_unreadable', true, fed ->> 'error');
    elsif fed is not null then
      if w4 is null then
        insert into pay_run_exceptions (run, person, kind, blocking, message) values (p_run, pp.person, 'no_w4', false,
          'No W-4 on file: federal income tax is withheld as Single with no other entries, as Publication 15-T says for an employee who gives none.');
      end if;
      if (fed ->> 'amount')::numeric > 0 then
        insert into pay_run_lines (run, person, kind, code, amount, inputs, explanation)
          values (p_run, pp.person, 'tax', 'FIT', (fed ->> 'amount')::numeric, fed || jsonb_build_object('wage', fw),
                  format('Federal income tax on %s of taxable pay%s: %s, %s (IRS Publication 15-T %s, Worksheet 1A; %s).', to_char(fw, 'FM$999,990.00'),
                         case when trs_member > 0 then ' after the TRS member contribution' else '' end,
                         replace(fed ->> 'filing_status', '_', ' '), case fed ->> 'schedule' when 'checkbox' then 'Step 2 checked' else 'standard withholding' end,
                         yr, fed ->> 'source'));
      end if;
    end if;

    -- Social Security and Medicare on the same pay (the TRS member contribution does not lower it), counted over the year
    if fica.tax_year is not null and ss in ('participating', 'not_participating') and ficaw > 0 then
      select coalesce(sum((l.inputs ->> 'wage')::numeric), 0) into ytd from pay_run_lines l join pay_runs x on x.id = l.run
       where l.person = pp.person and l.code = 'MED' and x.status = 'Released' and extract(year from x.pay_date) = yr
         and not exists (select 1 from paychecks c where c.run = l.run and c.person = l.person and c.status = 'Voided');
      ytd := ytd + coalesce((select sum(amount) from payroll_ytd_opening where employee_id = pp.employee_id and tax_year = yr and code = 'MED_WAGES'), 0);
      fx := calc_fica(ficaw, ytd, yr, ss = 'participating');
      insert into pay_run_lines (run, person, kind, code, amount, inputs, explanation) values
        (p_run, pp.person, 'tax', 'MED', (fx ->> 'medicare')::numeric + (fx ->> 'addl')::numeric, fx,
         format('Medicare: %s%% of %s%s (IRS Publication 15 %s, %s).', (fx ->> 'medicare_rate')::numeric * 100, to_char(ficaw, 'FM$999,990.00'),
                case when (fx ->> 'addl')::numeric > 0 then format(', plus Additional Medicare of %s%% on the %s above %s this year', (fx ->> 'addl_rate')::numeric * 100,
                                                                  to_char((fx ->> 'addl_wage')::numeric, 'FM$999,990.00'), to_char((fx ->> 'addl_threshold')::numeric, 'FM$999,990')) else '' end,
                yr, fx ->> 'source')),
        (p_run, pp.person, 'employer', 'MED_ER', (fx ->> 'medicare')::numeric, fx,
         format('Medicare, district share: %s%% of %s (IRS Publication 15 %s). There is no district share of Additional Medicare.', (fx ->> 'medicare_rate')::numeric * 100,
                to_char(ficaw, 'FM$999,990.00'), yr));
      if ss = 'participating' and (fx ->> 'ss')::numeric > 0 then
        insert into pay_run_lines (run, person, kind, code, amount, inputs, explanation)
          select p_run, pp.person, k, c, (fx ->> 'ss')::numeric, fx,
                 format('%s: %s%% of %s%s (IRS Publication 15 %s, %s).', n, (fx ->> 'ss_rate')::numeric * 100, to_char((fx ->> 'ss_wage')::numeric, 'FM$999,990.00'),
                        case when (fx ->> 'ss_wage')::numeric < ficaw then format(', which reaches the %s wage base for the year', to_char((fx ->> 'ss_wage_base')::numeric, 'FM$999,990')) else '' end,
                        yr, fx ->> 'source')
            from (values ('tax', 'SS', 'Social Security'), ('employer', 'SS_ER', 'Social Security, district share')) x(k, c, n);
      end if;
    end if;

    select v_gross - coalesce(sum(amount) filter (where kind in ('deduction', 'tax')), 0) into v_net from pay_run_lines where run = p_run and person = pp.person;
    if v_net < 0 then
      insert into pay_run_exceptions (run, person, kind, blocking, message) values (p_run, pp.person, 'negative_net', true,
        format('Net pay would be %s. Fix the deductions or the adjustment first.', to_char(v_net, 'FM$999,990.00')));
    end if;
    select c.gross into prev_gross from paychecks c where c.person = pp.person and c.status = 'Issued' order by c.pay_date desc limit 1;
    if prev_gross is not null and prev_gross <> 0 and abs(v_gross - prev_gross) / abs(prev_gross) * 100 > varpct then
      insert into pay_run_exceptions (run, person, kind, blocking, message) values (p_run, pp.person, 'variance', false,
        format('Gross pay changes from %s to %s, more than %s%%. Check it.', to_char(prev_gross, 'FM$999,990.00'), to_char(v_gross, 'FM$999,990.00'), varpct));
    end if;
  end loop;
  if trs_lines then
    insert into pay_run_exceptions (run, kind, blocking, message) values (p_run, 'trs_not_figured', false,
      format('TRS: the member, member TRS-Care, Public Education Employer and district TRS-Care contributions are figured (TRS of Texas, %s). Not figured here: '
             'the statutory minimum on pay above the state minimum salary, the district''s payment for a new member''s first 90 days, contributions on '
             'federal or private grant pay, and the surcharges for working retirees. Check them on the TRS report.', trs.source_ref));
  end if;
  update pay_runs set gross = (select coalesce(sum(amount), 0) from pay_run_lines where run = p_run and kind = 'earning'),
                      net = (select coalesce(sum(amount) filter (where kind = 'earning'), 0) - coalesce(sum(amount) filter (where kind in ('deduction', 'tax')), 0)
                               from pay_run_lines where run = p_run)
   where id = p_run;
end $$;

-- What Payroll's screens read on open: the rates for today's tax year and today's TRS school year.
create or replace function payroll_overview() returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('allowed', true,
    'people', (select count(*) from payroll_people where status = 'Active'),
    'no_group', (select count(*) from payroll_people where status = 'Active' and pay_group is null),
    'runs_open', (select count(*) from pay_runs where status in ('Draft', 'Submitted', 'Approved')),
    'blocking', (select count(*) from pay_run_exceptions e join pay_runs r on r.id = e.run where r.status in ('Draft', 'Submitted') and e.blocking),
    'tax_loaded', exists (select 1 from tax_tables where tax_year = extract(year from current_date)::int and kind = 'federal_worksheet')
              and exists (select 1 from tax_tables where tax_year = extract(year from current_date)::int and kind = 'fica'),
    'trs_loaded', exists (select 1 from trs_rates where school_year = _trs_school_year(current_date)),
    'social_security', coalesce(_setting('payroll_social_security') #>> '{}', 'unknown'),
    'release_enabled', coalesce((_setting('payroll_release_enabled') #>> '{}')::boolean, false),
    'demo', (select kind <> 'district' from organizations where id = current_org()),
    'cutover', (select jsonb_build_object('signed_at', signed_at, 'run', compared_run) from payroll_cutover limit 1))
  where payroll_staff()
$$;

revoke all on function _payroll_build(text), _payroll_rate_gap(text, text) from public, anon, authenticated;
grant execute on function calc_federal_withholding(numeric, int, text, jsonb), calc_fica(numeric, numeric, int, boolean) to authenticated;

select _hand_functions_to_app();
