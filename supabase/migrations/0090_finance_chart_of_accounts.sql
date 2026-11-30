-- BF-01 Chart of accounts with every FASRG segment (Business and Finance work order, rev. 2).
--
-- Accounts are shared `records` of kind 'account_code'. Before this migration the state account code lived in the
-- record's name as free text, and `data.fasrg` was optional: the demo seed patched segments onto seven of nine
-- accounts and every other stack's fixture created account codes with none. A ledger (BF-02) cannot be built on
-- that, so this migration makes the segments required, classifies every account from its object code, and refuses
-- a segment the state does not define.
--
-- ============================ WHAT WAS VERIFIED ============================
-- Edition: TEA Financial Accountability System Resource Guide, **Version 20** (title page: "Financial
-- Accountability System Resource Guide, Update 20", Texas Education Agency, 2026). Version 20 is the adopted
-- version: 19 Tex. Admin. Code § 109.41 (SBOE) and § 109.5001 (commissioner) as currently in effect both adopt it
-- by reference; § 109.5001 was amended effective June 21, 2026 (51 TexReg 3900). TEA's FASRG landing page still
-- says in places that Version 19 is adopted; that page is stale. Read 2026-11-30 from
-- tea.texas.gov/finance-and-grants/financial-accountability/fasrg/fasrg20-module1-farappendices.pdf.
--
--   * Code segments and widths              Module 1 FAR Appendices, Exhibit A.1 (A.1)
--     Fund 3, function 2, object 4, organization 3, fiscal year 1, program intent 2, and local option codes 1-5,
--     which are OPTIONAL and of VARIABLE WIDTH. The stack's `sub` segment is local option code 1 -- not a
--     required state segment, which is what the work order said before revision 2.
--     Exhibit A.1 defines the function code as "A required two-digit code used for a cost to identify the
--     purpose of the transaction."
--   * Object code first digit               Module 1 FAR Appendices, Exhibit A.4 (A.4)
--     1xxx assets, 2xxx liabilities, 3xxx fund balances or net position, 4xxx clearing accounts, 5xxx revenues,
--     6xxx expenditures or expenses, 7xxx other resources and nonoperating revenues, 8xxx other uses and
--     nonoperating expenses. A.4.9 is "Unavailable or Reserved", so a 9xxx or 0xxx object is refused.
--   * Fund groups and ranges                Module 1 FAR Appendices, A.2          (loaded into fasrg_funds)
--   * Function codes                        Module 1 FAR Appendices, A.3, A.3.1   (loaded into fasrg_functions)
--   * Program intent codes                  Module 1 FAR Appendices, A.8, A.8.5   (loaded into fasrg_program_intents)
--
-- ============================ WHAT IS NOT VERIFIED ============================
-- Two things, and the screen says so rather than passing silently. Do not approximate either from examples.
--   * UNVERIFIED -- LEGAL REVIEW REQUIRED: the state-defined ORGANIZATION CODE list (Appendix A.5 was not read).
--     The organization code is therefore checked for three digits and nothing else. Campus numbers are district
--     data in any case.
--   * UNVERIFIED -- LEGAL REVIEW REQUIRED: the ACCOUNT CODE MATRICES in Appendix B, which say which fund,
--     function, object and program intent codes are allowed TOGETHER. fasrg_check validates segment by segment
--     and reports combination_checked = false. Nothing in this migration refuses or allows a combination.
--   * One inference, named as one: FASRG defines the function code for a COST (Exhibit A.1), so a non-cost
--     account -- asset, liability, fund balance, clearing, revenue, other resource -- has no function to carry.
--     This stack records 00 for those, which is what the demo and the existing screens already do. Function 00
--     is NOT in the A.3 list, so allowing it for non-cost classes is this stack's reading, not a verified rule.
--
-- No district table is added: fasrg_* are global, read-only reference tables loaded by this migration, following
-- the pattern approved for the legal baseline in 0067. So `_org_table`, `_legal_hold_guard_on` and
-- `classify_record` do not apply to them -- they hold no district records and cannot be deleted by anyone.
--
-- ============================ GLOBAL, UNDER THE RULE ============================
-- Universal data is global; district-specific data is per-district (owner decision, 2026-11-30; CLAUDE.md and
-- docs/organizations.md). These five hold TEA's own code lists -- the same for every district, and not a
-- district's to change -- so they are global, read-only to staff and server functions, written only by
-- migrations, and listed in core/tests/orgs.test.sql's global-tables list. A district's own choices about them
-- are district data and stay behind the wall: the accounts it opens are `records` of kind 'account_code', and
-- the edition it validates against is a `settings` row.

-- ---------------------------------------------------------------- 1. reference tables

create table fasrg_editions (
  edition     text primary key,                 -- 'v20'
  title       text not null,                    -- as printed on the title page
  year        int  not null,
  adopted_by  text not null,                    -- the rule that adopts it by reference
  source_url  text not null,
  read_on     date not null                     -- the day someone read the primary source
);

create table fasrg_funds (
  edition   text not null references fasrg_editions(edition),
  low       int  not null,                       -- inclusive
  high      int  not null,                       -- inclusive
  group_code int not null,                       -- 100, 200, 500, 700, 800 ...
  name      text not null,
  basis     text not null,                       -- where the range was read, and how exactly
  primary key (edition, low, high),
  check (low between 100 and 899 and high between low and 899)
);

create table fasrg_functions (
  edition   text not null references fasrg_editions(edition),
  code      text not null check (code ~ '^[0-9]{2}$'),
  name      text not null,
  area_code text not null check (area_code ~ '^[0-9]{2}$'),
  area_name text not null,
  available boolean not null default true,       -- A.3.1 marks 92 "Unavailable"
  primary key (edition, code)
);

create table fasrg_object_classes (
  edition     text not null references fasrg_editions(edition),
  first_digit text not null check (first_digit ~ '^[0-9]$'),
  class       text not null,                     -- the short name this stack uses on screen
  name        text not null,                     -- as printed in Exhibit A.4
  primary key (edition, first_digit)
);

create table fasrg_program_intents (
  edition text not null references fasrg_editions(edition),
  low     int  not null,
  high    int  not null,
  name    text not null,
  status  text not null check (status in ('available', 'esc_only', 'unavailable', 'reserved')),
  primary key (edition, low, high),
  check (low between 0 and 99 and high between low and 99)
);

-- Read-only to everyone signed in; written only by migrations (the table owner). Same shape as 0067.
do $$
declare t text;
begin
  foreach t in array array['fasrg_editions', 'fasrg_funds', 'fasrg_functions', 'fasrg_object_classes',
                           'fasrg_program_intents'] loop
    execute format('alter table %I enable row level security', t);
    execute format('create policy %I on %I for select to authenticated using (true)', t || '_read', t);
    execute format('revoke all on %I from public, anon', t);
    execute format('revoke insert, update, delete, truncate on %I from k12_app, authenticated', t);
    execute format('grant select on %I to authenticated, k12_app', t);
  end loop;
end $$;

-- ---------------------------------------------------------------- 2. the Version 20 code lists

insert into fasrg_editions (edition, title, year, adopted_by, source_url, read_on) values
  ('v20', 'Financial Accountability System Resource Guide, Update 20', 2026,
   '19 Tex. Admin. Code § 109.41 (SBOE) and § 109.5001 (commissioner, amended eff. June 21, 2026, 51 TexReg 3900)',
   'https://tea.texas.gov/finance-and-grants/financial-accountability/fasrg/fasrg20-module1-farappendices.pdf',
   '2026-11-30');

-- A.2. Ranges read verbatim where A.2 prints them; where only the group header was read, the basis says so and
-- the whole group is accepted. A district picks its own numbers inside a locally defined range.
insert into fasrg_funds (edition, low, high, group_code, name, basis) values
  ('v20', 101, 101, 100, 'Food Service',                                      'A.2, listed individually'),
  ('v20', 102, 102, 100, 'ESC State Support',                                 'A.2, listed individually'),
  ('v20', 161, 198, 100, 'General Fund, locally defined',                     'A.2, range as printed'),
  ('v20', 199, 199, 100, 'General Fund',                                      'A.2, listed individually'),
  ('v20', 201, 289, 200, 'Special Revenue, Federal Programs',                 'A.2, range as printed'),
  ('v20', 291, 379, 300, 'Shared Services Arrangements, Federally Funded',    'A.2, range as printed'),
  ('v20', 381, 429, 400, 'Special Revenue, State-Funded Programs',            'A.2, range as printed'),
  ('v20', 431, 459, 400, 'Shared Services Arrangements, State or Locally Funded', 'A.2, range as printed'),
  ('v20', 461, 499, 400, 'Special Revenue, Local Programs',                   'A.2, range as printed'),
  ('v20', 500, 599, 500, 'Debt Service Funds',                                'A.2 group header "500 Debt Service Funds"; the individual fund numbers inside the group were not read, so the whole group is accepted'),
  ('v20', 600, 699, 600, 'Capital Projects Funds',                            'A.2 group header "600 Capital Projects Funds"; the individual fund numbers inside the group were not read, so the whole group is accepted'),
  ('v20', 701, 749, 700, 'Enterprise Funds',                                  'A.2, range as printed'),
  ('v20', 751, 799, 700, 'Internal Service Funds',                            'A.2, range as printed'),
  ('v20', 811, 829, 800, 'Private-Purpose Trust Funds',                       'A.2, range as printed'),
  ('v20', 831, 849, 800, 'Investment Trust Funds',                            'A.2, range as printed'),
  ('v20', 851, 859, 800, 'Pension and Other Employee Benefit Trust Funds',    'A.2, range as printed'),
  ('v20', 861, 899, 800, 'Custodial Funds',                                   'A.2, range as printed');

-- A.3, with the nine major areas from A.3.1. Names as printed.
insert into fasrg_functions (edition, code, name, area_code, area_name, available) values
  ('v20', '11', 'Instruction',                                                    '10', 'Instruction and Instruction-Related Services', true),
  ('v20', '12', 'Instructional Resources and Media Services',                     '10', 'Instruction and Instruction-Related Services', true),
  ('v20', '13', 'Curriculum Development and Instructional Staff Development',     '10', 'Instruction and Instruction-Related Services', true),
  ('v20', '21', 'Instructional Leadership',                                       '20', 'Instructional and School Leadership', true),
  ('v20', '23', 'School Leadership',                                              '20', 'Instructional and School Leadership', true),
  ('v20', '31', 'Guidance, Counseling, and Evaluation Services',                  '30', 'Student Support Services', true),
  ('v20', '32', 'Social Work Services',                                           '30', 'Student Support Services', true),
  ('v20', '33', 'Health Services',                                                '30', 'Student Support Services', true),
  ('v20', '34', 'Student Transportation',                                         '30', 'Student Support Services', true),
  ('v20', '35', 'Food Services',                                                  '30', 'Student Support Services', true),
  ('v20', '36', 'Extracurricular Activities',                                     '30', 'Student Support Services', true),
  ('v20', '41', 'General Administration',                                          '40', 'Administrative Support Services', true),
  ('v20', '51', 'Facilities Maintenance and Operations',                           '50', 'Support Services', true),
  ('v20', '52', 'Security and Monitoring Services',                                '50', 'Support Services', true),
  ('v20', '53', 'Data Processing Services',                                        '50', 'Support Services', true),
  ('v20', '61', 'Community Services',                                              '60', 'Ancillary Services', true),
  ('v20', '62', 'School District Administrative Support Services (for Use by Regional Education Service Centers Only)', '60', 'Ancillary Services', true),
  ('v20', '71', 'Debt Service',                                                    '70', 'Debt Service', true),
  ('v20', '81', 'Facilities Acquisition and Construction',                         '80', 'Capital Outlay', true),
  ('v20', '91', 'Purchase of WADA to Reduce Excess Local Revenue',                 '90', 'Intergovernmental Charges', true),
  ('v20', '92', 'Unavailable',                                                     '90', 'Intergovernmental Charges', false),
  ('v20', '93', 'Payments to the Fiscal Agent or Member Districts of Shared Services Arrangements', '90', 'Intergovernmental Charges', true),
  ('v20', '95', 'Payments to Juvenile Justice Alternative Education Programs',     '90', 'Intergovernmental Charges', true),
  ('v20', '97', 'Payments to Tax Increment Fund',                                  '90', 'Intergovernmental Charges', true),
  ('v20', '99', 'Other Intergovernmental Charges',                                 '90', 'Intergovernmental Charges', true);

-- Exhibit A.4.
insert into fasrg_object_classes (edition, first_digit, class, name) values
  ('v20', '1', 'asset',        'Assets'),
  ('v20', '2', 'liability',    'Liabilities'),
  ('v20', '3', 'fund_balance', 'Fund Balances or Net Position'),
  ('v20', '4', 'clearing',     'Clearing Accounts'),
  ('v20', '5', 'revenue',      'Revenues'),
  ('v20', '6', 'expenditure',  'Expenditures or Expenses'),
  ('v20', '7', 'other_source', 'Other Resources & Nonoperating Revenues'),
  ('v20', '8', 'other_use',    'Other Uses & Nonoperating Expenses');

-- A.8 summary table; A.8.5 for what is unavailable or reserved.
insert into fasrg_program_intents (edition, low, high, name, status) values
  ('v20', 11, 11, 'Basic Education Services',                                                  'available'),
  ('v20', 21, 21, 'Gifted and Talented',                                                       'available'),
  ('v20', 22, 22, 'Career and Technical',                                                      'available'),
  ('v20', 23, 23, 'Services to Students with Disabilities (Special Education)',                'available'),
  ('v20', 24, 24, 'Compensatory Education Services and Accelerated Instruction',               'available'),
  ('v20', 25, 25, 'Bilingual Education and Special Language Programs',                         'available'),
  ('v20', 33, 33, 'Services to Prekindergarten (pre-K) Students-Special Education',            'available'),
  ('v20', 36, 36, 'Early Education Allotment',                                                 'available'),
  ('v20', 37, 37, 'Dyslexia or Related Disorders - Screening, Evaluation, and Identification', 'available'),
  ('v20', 38, 38, 'College, Career, and Military Readiness',                                   'available'),
  ('v20', 43, 43, 'Dyslexia or Related Disorders - Special Education',                         'available'),
  ('v20', 71, 89, 'Reserved for use by Education Service Centers',                             'esc_only'),
  ('v20', 91, 91, 'Athletics and Related Activities',                                          'available'),
  ('v20', 99, 99, 'Undistributed',                                                             'available'),
  -- A.8.5 Unavailable
  ('v20', 26, 26, 'Unavailable',                                                               'unavailable'),
  ('v20', 28, 32, 'Unavailable',                                                               'unavailable'),
  ('v20', 34, 35, 'Unavailable',                                                               'unavailable'),
  -- A.8.5 Reserved for future state definition
  ('v20', 12, 19, 'Reserved for future state definition',                                      'reserved'),
  ('v20', 27, 27, 'Reserved for future state definition',                                      'reserved'),
  ('v20', 39, 42, 'Reserved for future state definition',                                      'reserved'),
  ('v20', 44, 70, 'Reserved for future state definition',                                      'reserved'),
  ('v20', 92, 98, 'Reserved for future state definition',                                      'reserved');

-- A.8.5 prints the unavailable codes as "26, 28-30, 31, 32, 34, 35"; 28 to 32 is contiguous, so it is stored as
-- one row. Where a range and a single code both cover a number, fasrg_pic_status() takes the narrower row.

-- ---------------------------------------------------------------- 3. the validator

-- The edition this stack validates against. One setting, so a district is never silently moved to a new edition.
insert into settings (key, value, basis, category, label, description, value_type, owner, org_id)
select 'fasrg_edition', '"v20"'::jsonb,
       'TEA FASRG Version 20, adopted by 19 Tex. Admin. Code § 109.41 and § 109.5001. Read 2026-11-30.',
       'Finance', 'FASRG edition for account codes',
       'Which edition of the state''s account code lists this district''s chart of accounts is checked against. Changing it needs a new code list loaded by a migration.',
       'text', 'board', o.id
from organizations o
where not exists (select 1 from settings x where x.org_id = o.id and x.key = 'fasrg_edition');

-- Trusted code (a migration, a seed) runs outside the organization wall and can therefore see this setting in
-- every district, so take the caller's own district where there is one and any row otherwise: the edition is the
-- same list of state codes either way.
create or replace function fasrg_edition() returns text
language sql stable set search_path = public, pg_temp as $$
  select coalesce(
    (select s.value #>> '{}' from settings s where s.key = 'fasrg_edition'
      order by (s.org_id is distinct from current_org()) limit 1),
    'v20')
$$;

-- The narrowest program intent row that covers a code: a one-code row beats a range.
create or replace function fasrg_pic_status(p_edition text, p_code int, out status text, out name text)
language sql stable set search_path = public, pg_temp as $$
  select p.status, p.name from fasrg_program_intents p
   where p.edition = p_edition and p_code between p.low and p.high
   order by (p.high - p.low) limit 1
$$;

-- Checks one account's segments, segment by segment, and says which rule refused each one.
-- Plain (security invoker): it reads only the global, read-only tables above and the settings of the caller's
-- own district, so it needs no definer rights and stays out of the reviewed cross-district list (0067's note).
create or replace function fasrg_check(p_fasrg jsonb) returns jsonb
language plpgsql stable set search_path = public, pg_temp as $$
declare
  ed text := fasrg_edition();
  bad jsonb := '[]'::jsonb;
  fund text := p_fasrg ->> 'fund'; fn text := p_fasrg ->> 'function'; obj text := p_fasrg ->> 'object';
  sub text := nullif(p_fasrg ->> 'sub', ''); org text := p_fasrg ->> 'org'; pic text := p_fasrg ->> 'pic';
  cls text; cls_name text; fund_name text; fn_row fasrg_functions; pic_status text; pic_name text;
  is_cost boolean;
begin
  if p_fasrg is null or jsonb_typeof(p_fasrg) <> 'object' then
    return jsonb_build_object('ok', false, 'edition', ed, 'combination_checked', false,
      'refusals', jsonb_build_array(jsonb_build_object('segment', 'fasrg', 'value', null,
        'rule', 'TEA FASRG ' || ed || ', Module 1 FAR Appendices, Exhibit A.1',
        'reason', 'This account has no state account code. Add the fund, function, object, organization and program intent.')));
  end if;

  -- widths and format (Exhibit A.1)
  if fund is null or fund !~ '^[0-9]{3}$' then
    bad := bad || jsonb_build_object('segment', 'fund', 'value', fund, 'rule', 'Exhibit A.1', 'reason', 'The fund code is three digits.');
  end if;
  if fn is null or fn !~ '^[0-9]{2}$' then
    bad := bad || jsonb_build_object('segment', 'function', 'value', fn, 'rule', 'Exhibit A.1', 'reason', 'The function code is two digits.');
  end if;
  if obj is null or obj !~ '^[0-9]{4}$' then
    bad := bad || jsonb_build_object('segment', 'object', 'value', obj, 'rule', 'Exhibit A.1', 'reason', 'The object code is four digits.');
  end if;
  if org is null or org !~ '^[0-9]{3}$' then
    bad := bad || jsonb_build_object('segment', 'organization', 'value', org, 'rule', 'Exhibit A.1', 'reason', 'The organization code is three digits.');
  end if;
  if pic is null or pic !~ '^[0-9]{2}$' then
    bad := bad || jsonb_build_object('segment', 'program_intent', 'value', pic, 'rule', 'Exhibit A.1', 'reason', 'The program intent code is two digits.');
  end if;
  if sub is not null and sub !~ '^[0-9]{1,2}$' then
    bad := bad || jsonb_build_object('segment', 'sub', 'value', sub, 'rule', 'Exhibit A.1',
      'reason', 'The sub-object is local option code 1: one or two digits, and the district may leave it out.');
  end if;
  if jsonb_array_length(bad) > 0 then
    return jsonb_build_object('ok', false, 'edition', ed, 'combination_checked', false, 'refusals', bad);
  end if;

  -- object class, from the first digit (Exhibit A.4)
  select c.class, c.name into cls, cls_name from fasrg_object_classes c
   where c.edition = ed and c.first_digit = left(obj, 1);
  if cls is null then
    bad := bad || jsonb_build_object('segment', 'object', 'value', obj, 'rule', 'TEA FASRG ' || ed || ', Module 1 FAR Appendices, Exhibit A.4',
      'reason', format('An object code cannot start with %s. A.4.9 keeps that range unavailable or reserved.', left(obj, 1)));
  end if;
  is_cost := cls in ('expenditure', 'other_use');

  -- fund (A.2)
  select f.name into fund_name from fasrg_funds f
   where f.edition = ed and fund::int between f.low and f.high
   order by (f.high - f.low) limit 1;
  if fund_name is null then
    bad := bad || jsonb_build_object('segment', 'fund', 'value', fund, 'rule', 'TEA FASRG ' || ed || ', Module 1 FAR Appendices, A.2',
      'reason', format('Fund %s is not in any fund group the state defines.', fund));
  end if;

  -- function (A.3). 00 is this stack's reading for an account that is not a cost; see the header.
  if fn = '00' then
    if is_cost then
      bad := bad || jsonb_build_object('segment', 'function', 'value', fn, 'rule', 'TEA FASRG ' || ed || ', Module 1 FAR Appendices, Exhibit A.1',
        'reason', format('A %s account is a cost, so it needs a real function code. The function code identifies the purpose of a cost.', cls_name));
    end if;
  else
    select * into fn_row from fasrg_functions f where f.edition = ed and f.code = fn;
    if not found then
      bad := bad || jsonb_build_object('segment', 'function', 'value', fn, 'rule', 'TEA FASRG ' || ed || ', Module 1 FAR Appendices, A.3',
        'reason', format('Function %s is not in the state''s function code list.', fn));
    elsif not fn_row.available then
      bad := bad || jsonb_build_object('segment', 'function', 'value', fn, 'rule', 'TEA FASRG ' || ed || ', Module 1 FAR Appendices, A.3.1',
        'reason', format('Function %s is unavailable.', fn));
    end if;
  end if;

  -- program intent (A.8, A.8.5)
  select s.status, s.name into pic_status, pic_name from fasrg_pic_status(ed, pic::int) s;
  if pic_status is null then
    bad := bad || jsonb_build_object('segment', 'program_intent', 'value', pic, 'rule', 'TEA FASRG ' || ed || ', Module 1 FAR Appendices, A.8',
      'reason', format('Program intent code %s is not in the state''s list.', pic));
  elsif pic_status = 'unavailable' then
    bad := bad || jsonb_build_object('segment', 'program_intent', 'value', pic, 'rule', 'TEA FASRG ' || ed || ', Module 1 FAR Appendices, A.8.5',
      'reason', format('Program intent code %s is unavailable in %s.', pic, upper(ed)));
  elsif pic_status = 'reserved' then
    bad := bad || jsonb_build_object('segment', 'program_intent', 'value', pic, 'rule', 'TEA FASRG ' || ed || ', Module 1 FAR Appendices, A.8.5',
      'reason', format('Program intent code %s is reserved for future state definition.', pic));
  elsif pic_status = 'esc_only' then
    bad := bad || jsonb_build_object('segment', 'program_intent', 'value', pic, 'rule', 'TEA FASRG ' || ed || ', Module 1 FAR Appendices, A.8',
      'reason', format('Program intent codes 71 to 89 are reserved for use by Education Service Centers.'));
  end if;

  return jsonb_build_object(
    'ok', jsonb_array_length(bad) = 0,
    'edition', ed,
    'class', cls,
    'class_name', cls_name,
    'fund_group', fund_name,
    'refusals', bad,
    -- Appendix B was not read. Nothing here says a combination of segments is allowed.
    'combination_checked', false,
    'combination_note', 'Whether these segments are allowed together comes from the account code matrices in Appendix B, which have not been verified. Pause and confirm.');
end $$;

-- The class this stack files an account under, for the ledger in BF-02.
create or replace function fasrg_class(p_fasrg jsonb) returns text
language sql stable set search_path = public, pg_temp as $$
  select c.class from fasrg_object_classes c
   where c.edition = fasrg_edition() and c.first_digit = left(p_fasrg ->> 'object', 1)
$$;

-- The full state account code as people read it, for one place to format it.
create or replace function fasrg_code(p_fasrg jsonb, p_fiscal_year int default null) returns text
language sql stable set search_path = public, pg_temp as $$
  select case when p_fasrg ->> 'fund' is null then null else concat(
    p_fasrg ->> 'fund', '-', p_fasrg ->> 'function', '-', p_fasrg ->> 'object',
    case when nullif(p_fasrg ->> 'sub', '') is null then '' else '.' || (p_fasrg ->> 'sub') end,
    '-', p_fasrg ->> 'org',
    '-', coalesce(right(coalesce(p_fiscal_year, fiscal_year())::text, 1), ''), p_fasrg ->> 'pic') end
$$;

-- ---------------------------------------------------------------- 4. the requirement, at the table

-- Every path into an account code goes through this, including a migration, a seed and the importer, so no
-- account can exist without its segments. The refusal names the rule, not the function.
create or replace function _fasrg_account_guard() returns trigger
language plpgsql set search_path = public, pg_temp as $$
declare res jsonb; first_bad jsonb;
begin
  if new.kind <> 'account_code' then return new; end if;
  res := fasrg_check(new.data -> 'fasrg');
  if (res ->> 'ok')::boolean then return new; end if;
  first_bad := (res -> 'refusals') -> 0;
  raise exception 'Account % is not a state account code: %  (%, %)',
        new.key, first_bad ->> 'reason', first_bad ->> 'segment', first_bad ->> 'rule'
    using errcode = 'check_violation';
end $$;

create trigger records_fasrg_guard before insert or update of data, kind on records
  for each row when (new.kind = 'account_code') execute function _fasrg_account_guard();

-- ---------------------------------------------------------------- 5. the official action

insert into authority_rules (action, role_min, note, org_id)
select 'finance.account.save', 'Specialist', 'Accounts Payable: add or correct an account in the chart of accounts', o.id
from organizations o
where not exists (select 1 from authority_rules r where r.org_id = o.id and r.action = 'finance.account.save');

-- Saving an account code is an official action: it decides where money is coded for the rest of the year.
-- Specialist and above, checked on the server, audited, and refused with the segment and the rule.
create or replace function save_account_code(p_key text, p_name text, p_fund text, p_function text, p_object text,
  p_org text, p_pic text, p_sub text default null, p_caused_by bigint default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare fasrg jsonb; res jsonb; a jsonb; bad jsonb; saved jsonb;
begin
  a := authorize('finance.account.save', dept_for('accounts_payable'), null, array[]::uuid[]);
  if not (a ->> 'allowed')::boolean then return a; end if;
  fasrg := jsonb_strip_nulls(jsonb_build_object('fund', p_fund, 'function', p_function, 'object', p_object,
                                                'sub', nullif(p_sub, ''), 'org', p_org, 'pic', p_pic));
  res := fasrg_check(fasrg);
  if not (res ->> 'ok')::boolean then
    bad := (res -> 'refusals') -> 0;
    return refuse('finance.account.save',
                  format('%s (%s)', bad ->> 'reason', bad ->> 'rule'),
                  format('%s: %s = %s', p_key, bad ->> 'segment', coalesce(bad ->> 'value', 'missing')));
  end if;
  saved := save_record('account_code', p_key, p_name, jsonb_build_object('fasrg', fasrg), 'finance', p_caused_by);
  if not (saved ->> 'allowed')::boolean then return saved; end if;
  return saved || jsonb_build_object('code', fasrg_code(fasrg), 'class', res ->> 'class',
                                     'combination_checked', false);
end $$;

-- ---------------------------------------------------------------- 6. bulk load

do $$ declare d text; begin
  d := pg_get_functiondef('_import_row'::regproc);
  if position('when ''account_codes''' in d) = 0 then
    d := replace(d, $x$  when 'records' then$x$, $x$  when 'account_codes' then
    declare seg text[]; f jsonb;
    begin
      if _cell(r,'code') is not null then
        -- fund-function-object[.sub]-org[-Ypic] as a district exports it; the fiscal year digit is ignored
        seg := regexp_match(regexp_replace(_cell(r,'code'), '\s.*$', ''),
                            '^([0-9]{3})-([0-9]{2})-([0-9]{4})(?:\.([0-9]{1,2}))?-([0-9]{3})(?:-[0-9]?([0-9]{2}))?');
        if seg is null then raise exception 'code % is not fund-function-object[.sub]-organization-program intent', _cell(r,'code'); end if;
        f := jsonb_build_object('fund', seg[1], 'function', seg[2], 'object', seg[3], 'sub', seg[4],
                                'org', seg[5], 'pic', coalesce(seg[6], _cell(r,'pic')));
      else
        f := jsonb_build_object('fund', _cell(r,'fund'), 'function', _cell(r,'function'), 'object', _cell(r,'object'),
                                'sub', _cell(r,'sub'), 'org', _cell(r,'organization'), 'pic', _cell(r,'pic'));
      end if;
      perform _ok(save_account_code(_cell(r,'key'), _cell(r,'name'), f ->> 'fund', f ->> 'function', f ->> 'object',
                                    f ->> 'org', f ->> 'pic', f ->> 'sub'));
      return 'Saved account ' || _cell(r,'key');
    end;
  when 'records' then$x$);
    execute d;
  end if;
end $$;

-- Generated from scripts/import_spec.py (scripts/build_templates.py)
insert into import_kinds (kind, title, description, who, columns, sort) values
  ('account_codes', 'Chart of accounts', 'Every account the district codes money to, with its state account code. Give the whole code in one column, or a column per segment. Checked against the state''s fund, function, object and program intent code lists before anything loads.', 'Accounting', '[{"name": "key", "required": true, "type": "text", "help": "The district''s own short key for the account.", "example": "SUP"}, {"name": "name", "required": true, "type": "text", "help": "", "example": "Maintenance supplies"}, {"name": "code", "required": false, "type": "text", "help": "The whole state code: fund-function-object[.sub]-organization-Yprogram intent. Use this or the segment columns.", "example": "199-51-6319.00-999-799"}, {"name": "fund", "required": false, "type": "3 digits", "help": "", "example": "199"}, {"name": "function", "required": false, "type": "2 digits", "help": "00 for an account that is not a cost.", "example": "51"}, {"name": "object", "required": false, "type": "4 digits", "help": "The first digit sets the class: 1 asset, 2 liability, 3 fund balance, 4 clearing, 5 revenue, 6 expenditure, 7 other resource, 8 other use.", "example": "6319"}, {"name": "sub", "required": false, "type": "1-2 digits", "help": "Local option code 1. The district may leave it out.", "example": "00"}, {"name": "organization", "required": false, "type": "3 digits", "help": "Campus or department. 999 is undistributed.", "example": "999"}, {"name": "pic", "required": false, "type": "2 digits", "help": "Program intent. 99 is undistributed.", "example": "99"}]'::jsonb, 7)
on conflict (kind) do update set title = excluded.title, description = excluded.description, who = excluded.who,
  columns = excluded.columns, sort = excluded.sort;

-- fasrg_check, fasrg_class, fasrg_code and fasrg_edition stay open to signed-in users: the Chart of accounts
-- screen checks a code before anyone saves it, and fasrg_check runs with the caller's own rights.
select _hand_functions_to_app();
