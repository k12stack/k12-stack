-- Public Information Stack, phase 3: the Texas rules, the business-day calendar, and dates counted from them.
-- Work order docs/work-orders/2026-12-06-public-information.md (row 3); design docs/design/public-information.md;
-- decisions D2 (verified or not counted), D3 (code holds no day counts), P2 (the legal administrator is the holder of
-- the legal counsel role) and P8 (counsel confirms the readings) in docs/decisions/0007-public-information.md.
--
-- What was read, and when. Government Code chapter 552, subchapters D to K and section 552.0031, and section 662.003,
-- were read at statutes.capitol.texas.gov on 2026-12-07 (the site said it was current through the 89th Legislature,
-- 2nd Called Session, 2025). Every rule below states only what that text says, with its subsection. Nothing here comes
-- from a summary, a handbook or memory. What was not read is listed as UNVERIFIED and counts nothing:
-- subchapters B and C (the exceptions), the Attorney General's cost rules, and all case law.
--
-- How it is used.
--   * pir_rules is the register: one row per rule, with its citation, the day it was read, the day its section last
--     changed, and its numbers in `params`. No function in this file contains a day count. A function reads the row.
--   * A date is counted only when the rule is VERIFIED, the district's legal administrator has not paused it, and the
--     request is not older than the section's last amendment (the earlier wording was not read).
--   * A business day is what section 552.0031 says: not a weekend, not a holiday in section 662.003(a) or (b), and not a
--     day the district has entered under subsections (c), (e) or (f).
--   * Nothing is decided here. A date is shown; a person records what was done; a person closes or withdraws a request.
--   * This is not legal advice. The district's counsel confirms each reading (P8) before the district relies on it.

-- ------------------------------------------------------------------ the register (universal: global, written by migrations)
create table pir_rules (
  key text not null, version int not null default 1, title text not null,
  kind text not null check (kind in ('calendar', 'receipt', 'deadline', 'consequence', 'duty', 'not read')),
  who text check (who in ('district', 'requestor', 'attorney general', 'third party')),
  citation text, source_url text,
  status text not null check (status in ('VERIFIED', 'LEGAL REVIEW REQUIRED', 'UNVERIFIED')),
  read_on date, in_force_since date,              -- the effective date of the last amendment the section's history shows
  amended_by text, superseded_on date,
  says text not null, note text,
  params jsonb not null default '{}',             -- count, unit (business_day or calendar_day), from, wording; never in code
  counted boolean not null default false,         -- whether K12 Stack computes a date from it
  sort int not null default 0,
  primary key (key, version),
  check (status <> 'VERIFIED' or (citation is not null and source_url is not null and read_on is not null and in_force_since is not null)),
  check (not counted or (status = 'VERIFIED' and params ? 'count' and params ->> 'unit' in ('business_day', 'calendar_day')))
);
create table pir_holidays (
  key text primary key, name text not null, class text not null check (class in ('national', 'state')),
  citation text not null, source_url text not null, read_on date not null,
  month int not null check (month between 1 and 12), day int check (day between 1 and 31),
  weekday int check (weekday between 1 and 7), nth int check (nth in (-1, 1, 2, 3, 4)), plus_days int not null default 0, sort int not null,
  check ((day is not null) <> (weekday is not null and nth is not null))
);
-- Code: the events a person can record on a request that a rule counts from or is met by.
create table pir_clock_kinds (
  kind text primary key, says text not null, rule_key text, fields jsonb not null default '[]', status_to text, sort int not null
);
-- The law is the same for every district and no secret: staff and server functions read it; only a migration writes it.
alter table pir_rules enable row level security;
alter table pir_holidays enable row level security;
alter table pir_clock_kinds enable row level security;
create policy read_all on pir_rules for select to authenticated using (true);
create policy read_all on pir_holidays for select to authenticated using (true);
create policy read_all on pir_clock_kinds for select to authenticated using (true);
grant select on pir_rules, pir_holidays, pir_clock_kinds to authenticated;

insert into pir_holidays (key, name, class, citation, source_url, read_on, month, day, weekday, nth, plus_days, sort) values
  ('new_year',       'New Year''s Day',                 'national', 'Tex. Gov''t Code §662.003(a)(1)', 'https://statutes.capitol.texas.gov/Docs/GV/htm/GV.662.htm#662.003', '2026-12-07', 1, 1, null, null, 0, 1),
  ('mlk',            'Martin Luther King, Jr., Day',    'national', 'Tex. Gov''t Code §662.003(a)(2)', 'https://statutes.capitol.texas.gov/Docs/GV/htm/GV.662.htm#662.003', '2026-12-07', 1, null, 1, 3, 0, 2),
  ('presidents',     'Presidents'' Day',                'national', 'Tex. Gov''t Code §662.003(a)(3)', 'https://statutes.capitol.texas.gov/Docs/GV/htm/GV.662.htm#662.003', '2026-12-07', 2, null, 1, 3, 0, 3),
  ('memorial',       'Memorial Day',                    'national', 'Tex. Gov''t Code §662.003(a)(4)', 'https://statutes.capitol.texas.gov/Docs/GV/htm/GV.662.htm#662.003', '2026-12-07', 5, null, 1, -1, 0, 4),
  ('independence',   'Independence Day',                'national', 'Tex. Gov''t Code §662.003(a)(5)', 'https://statutes.capitol.texas.gov/Docs/GV/htm/GV.662.htm#662.003', '2026-12-07', 7, 4, null, null, 0, 5),
  ('labor',          'Labor Day',                       'national', 'Tex. Gov''t Code §662.003(a)(6)', 'https://statutes.capitol.texas.gov/Docs/GV/htm/GV.662.htm#662.003', '2026-12-07', 9, null, 1, 1, 0, 6),
  ('veterans',       'Veterans Day',                    'national', 'Tex. Gov''t Code §662.003(a)(7)', 'https://statutes.capitol.texas.gov/Docs/GV/htm/GV.662.htm#662.003', '2026-12-07', 11, 11, null, null, 0, 7),
  ('thanksgiving',   'Thanksgiving Day',                'national', 'Tex. Gov''t Code §662.003(a)(8)', 'https://statutes.capitol.texas.gov/Docs/GV/htm/GV.662.htm#662.003', '2026-12-07', 11, null, 4, 4, 0, 8),
  ('christmas',      'Christmas Day',                   'national', 'Tex. Gov''t Code §662.003(a)(9)', 'https://statutes.capitol.texas.gov/Docs/GV/htm/GV.662.htm#662.003', '2026-12-07', 12, 25, null, null, 0, 9),
  ('confederate',    'Confederate Heroes Day',          'state',    'Tex. Gov''t Code §662.003(b)(1)', 'https://statutes.capitol.texas.gov/Docs/GV/htm/GV.662.htm#662.003', '2026-12-07', 1, 19, null, null, 0, 11),
  ('tx_independence','Texas Independence Day',          'state',    'Tex. Gov''t Code §662.003(b)(2)', 'https://statutes.capitol.texas.gov/Docs/GV/htm/GV.662.htm#662.003', '2026-12-07', 3, 2, null, null, 0, 12),
  ('san_jacinto',    'San Jacinto Day',                 'state',    'Tex. Gov''t Code §662.003(b)(3)', 'https://statutes.capitol.texas.gov/Docs/GV/htm/GV.662.htm#662.003', '2026-12-07', 4, 21, null, null, 0, 13),
  ('emancipation',   'Emancipation Day in Texas',       'state',    'Tex. Gov''t Code §662.003(b)(4)', 'https://statutes.capitol.texas.gov/Docs/GV/htm/GV.662.htm#662.003', '2026-12-07', 6, 19, null, null, 0, 14),
  ('lbj',            'Lyndon Baines Johnson Day',       'state',    'Tex. Gov''t Code §662.003(b)(5)', 'https://statutes.capitol.texas.gov/Docs/GV/htm/GV.662.htm#662.003', '2026-12-07', 8, 27, null, null, 0, 15),
  ('thanksgiving_fri','The Friday after Thanksgiving Day','state',  'Tex. Gov''t Code §662.003(b)(6)', 'https://statutes.capitol.texas.gov/Docs/GV/htm/GV.662.htm#662.003', '2026-12-07', 11, null, 4, 4, 1, 16),
  ('dec_24',         'December 24',                     'state',    'Tex. Gov''t Code §662.003(b)(7)', 'https://statutes.capitol.texas.gov/Docs/GV/htm/GV.662.htm#662.003', '2026-12-07', 12, 24, null, null, 0, 17),
  ('dec_26',         'December 26',                     'state',    'Tex. Gov''t Code §662.003(b)(8)', 'https://statutes.capitol.texas.gov/Docs/GV/htm/GV.662.htm#662.003', '2026-12-07', 12, 26, null, null, 0, 18);

-- One insert per rule keeps each rule's words beside its numbers. u() is the anchor on the Legislature's site.
create function pg_temp.u(s text) returns text language sql immutable as $$ select 'https://statutes.capitol.texas.gov/Docs/GV/htm/GV.552.htm#' || s $$;
insert into pir_rules (key, title, kind, who, citation, source_url, status, read_on, in_force_since, amended_by, says, note, params, counted, sort) values
-- the calendar
('tx.pia.business_day', 'What a business day is', 'calendar', null, 'Tex. Gov''t Code §552.0031(a)–(b)', pg_temp.u('552.0031'), 'VERIFIED', '2026-12-07', '2023-09-01', 'Acts 2023, 88th Leg., ch. 847 (H.B. 3033)',
 'In chapter 552 a business day is a day other than a Saturday or Sunday, a national holiday under section 662.003(a), or a state holiday under section 662.003(b). Working from another site does not change whether a day is a business day.',
 'The section took effect September 1, 2023. K12 Stack counts no business days for a request received before then: the chapter did not define the term and the practice before was not read.', '{}', false, 1),
('tx.pia.optional_holiday', 'Optional holidays', 'calendar', 'district', 'Tex. Gov''t Code §552.0031(c); §662.003(c)', pg_temp.u('552.0031'), 'VERIFIED', '2026-12-07', '2023-09-01', 'Acts 2023, 88th Leg., ch. 847 (H.B. 3033)',
 'An optional holiday (the days on which Rosh Hashanah, Yom Kippur or Good Friday falls) is not a business day of the district if its officer for public information observes it.',
 'The dates are not in the statute. The district enters each day its officer observes.', '{"names": ["Rosh Hashanah", "Yom Kippur", "Good Friday"]}', false, 2),
('tx.pia.observed_holiday', 'A weekend holiday observed on Friday or Monday', 'calendar', 'district', 'Tex. Gov''t Code §552.0031(e)', pg_temp.u('552.0031'), 'VERIFIED', '2026-12-07', '2023-09-01', 'Acts 2023, 88th Leg., ch. 847 (H.B. 3033)',
 'When a national or state holiday falls on a Saturday or Sunday, the Friday before or the Monday after is not a business day if the district observes the holiday on that day.',
 'Only if the district observes it. The district enters the day; K12 Stack checks that it is the Friday before or the Monday after such a holiday.', '{}', false, 3),
('tx.pia.designated_day', 'Days the board designates', 'calendar', 'district', 'Tex. Gov''t Code §552.0031(f)', pg_temp.u('552.0031'), 'VERIFIED', '2026-12-07', '2023-09-01', 'Acts 2023, 88th Leg., ch. 847 (H.B. 3033)',
 'A governmental body may designate a day on which its administrative offices are closed or operating with minimum staffing as a nonbusiness day. For an independent school district the board of trustees must make the designation. Not more than 10 days may be designated each calendar year.',
 'K12 Stack asks for the board action behind each day and refuses an eleventh in a calendar year. A school break is not a nonbusiness day unless the board designates its days.', '{"max_per_year": 10}', false, 4),
('tx.holidays', 'National and state holidays', 'calendar', null, 'Tex. Gov''t Code §662.003(a)–(b)', 'https://statutes.capitol.texas.gov/Docs/GV/htm/GV.662.htm#662.003', 'VERIFIED', '2026-12-07', '1999-09-01', 'Acts 1999, 76th Leg., ch. 279',
 'Nine national holidays and eight state holidays, each named by date or by weekday in the section.',
 'The list holds each holiday as the section gives it. A holiday that falls on a weekend moves no other day unless the district observes it (section 552.0031(e)).', '{}', false, 5),
-- when a request is received
('tx.pia.written_methods', 'How a written request may be made', 'receipt', 'district', 'Tex. Gov''t Code §552.234(a)–(d)', pg_temp.u('552.234'), 'VERIFIED', '2026-12-07', '2025-06-20', 'Acts 2025, 89th Leg., ch. 1097 (H.B. 4214)',
 'A written request is made only by United States mail, electronic mail, hand delivery, or another appropriate method the district has approved, such as fax or its website, and has said so on its sign or website. A district may designate one mailing address and one email address for requests; if it posts them, it need not respond to a request received elsewhere, except by hand delivery or an approved method.',
 'Whether a given message was a written request under this section is the district''s call, not the software''s.', '{}', false, 10),
('tx.pia.addresses_yearly', 'Tell the Attorney General the district''s addresses each year', 'duty', 'district', 'Tex. Gov''t Code §552.234(e)', pg_temp.u('552.234'), 'VERIFIED', '2026-12-07', '2025-06-20', 'Acts 2025, 89th Leg., ch. 1097 (H.B. 4214)',
 'Not later than October 1 of each year, each governmental body notifies the Attorney General of the mailing address and email address it has designated for written requests.',
 'A yearly duty, not tied to a request. K12 Stack shows it here and does not track it yet.', '{}', false, 11),
('tx.pia.mail_receipt', 'A mailed request with no provable receipt date', 'receipt', 'district', 'Tex. Gov''t Code §552.301(a-1)', pg_temp.u('552.301'), 'VERIFIED', '2026-12-07', '2025-09-01', 'Acts 2025, 89th Leg., ch. 452 (H.B. 4219)',
 'For subchapter G, if the district receives a written request by United States mail and cannot adequately establish the actual date it received it, the request is considered received on the third business day after the date of the postmark on a properly addressed request.',
 'It applies only when the actual date cannot be established, and only to subchapter G. K12 Stack offers the date; the person entering the request decides whether it applies.', '{"count": 3, "unit": "business_day", "from": "postmark"}', true, 12),
('tx.pia.deposit_receipt', 'A required deposit resets the date of receipt', 'receipt', 'district', 'Tex. Gov''t Code §552.263(e), (e-1)', pg_temp.u('552.263'), 'VERIFIED', '2026-12-07', '2011-09-01', 'Acts 2011, 82nd Leg., ch. 1229 (S.B. 602)',
 'For subchapters F and G, when the officer for public information requires a deposit or bond under section 552.263, the request for a copy is considered received on the date the district receives the deposit or bond. A request the requestor modifies in response is a separate request, received on the date the district receives the written modified request.',
 'K12 Stack counts the district''s periods from the day the deposit is recorded as received, and says so on the request. Whether the deposit was required "in accordance with this section" is for the district to confirm.', '{}', false, 13),
('tx.pia.catastrophe', 'Suspension during a catastrophe', 'receipt', 'district', 'Tex. Gov''t Code §552.2325', pg_temp.u('552.2325'), 'VERIFIED', '2026-12-07', '2021-09-01', 'Acts 2021, 87th Leg., ch. 164 (S.B. 1225)',
 'A governmental body significantly impacted by a catastrophe may suspend the chapter for up to seven consecutive days by notice to the Attorney General on the prescribed form, and extend once for up to seven more. A request received during the suspension is considered received on the first business day after it ends; requirements for earlier requests are tolled until then. Remote work with electronic access to records is not a catastrophe.',
 'Not counted. If the district suspends, pause and confirm every open date by hand.', '{}', false, 14),
('tx.pia.custodian_return', 'Records held by a temporary custodian', 'receipt', 'district', 'Tex. Gov''t Code §552.233(b), (d)', pg_temp.u('552.233'), 'VERIFIED', '2026-12-07', '2019-09-01', 'Acts 2019, 86th Leg., ch. 1340 (S.B. 944)',
 'A temporary custodian returns public information to the district not later than the 10th day after the officer for public information asks. For subchapter G, the district is considered to receive the request for that information on the date it is returned.',
 'Not counted. It changes the receipt date for some of the information in a request and not the rest.', '{}', false, 15),
-- what the district must do, counted from receipt
('tx.pia.promptly', 'Produce promptly', 'duty', 'district', 'Tex. Gov''t Code §552.221(a)', pg_temp.u('552.221'), 'VERIFIED', '2026-12-07', '2025-09-01', 'Acts 2025, 89th Leg., ch. 452 (H.B. 4219)',
 'The officer for public information promptly produces public information on application by any person. "Promptly" means as soon as possible under the circumstances, that is, within a reasonable time, without delay.',
 'Ten business days is not a grace period. The duty is to produce promptly; the dates below are outer limits for particular steps.', '{}', false, 20),
('tx.pia.ten_day_certify', 'Produce within 10 business days, or certify a date', 'deadline', 'district', 'Tex. Gov''t Code §552.221(d)', pg_temp.u('552.221'), 'VERIFIED', '2026-12-07', '2025-09-01', 'Acts 2025, 89th Leg., ch. 452 (H.B. 4219)',
 'If the officer cannot produce the information within 10 business days after the date it is requested, the officer certifies that fact in writing to the requestor and sets a date and hour within a reasonable time when it will be available.',
 'K12 Stack counts from the day after the request was received.', '{"count": 10, "unit": "business_day", "from": "received", "wording": "within"}', true, 21),
('tx.pia.no_responsive', 'Tell the requestor there is nothing responsive', 'deadline', 'district', 'Tex. Gov''t Code §552.221(f)', pg_temp.u('552.221'), 'VERIFIED', '2026-12-07', '2025-09-01', 'Acts 2025, 89th Leg., ch. 452 (H.B. 4219)',
 'If the district determines it has no information responsive to a request, the officer notifies the requestor in writing not later than the 10th business day after the date the request is received.',
 null, '{"count": 10, "unit": "business_day", "from": "received", "wording": "not later than"}', true, 22),
('tx.pia.previous_determination', 'Tell the requestor a previous determination applies', 'deadline', 'district', 'Tex. Gov''t Code §552.221(g)', pg_temp.u('552.221'), 'VERIFIED', '2026-12-07', '2025-09-01', 'Acts 2025, 89th Leg., ch. 452 (H.B. 4219)',
 'If the requested information is subject to a previous determination that permits or requires withholding, the officer, not later than the 10th business day after the date the request is received, notifies the requestor in writing that it is being withheld and identifies the specific previous determination relied on.',
 'Whether a previous determination covers the information is a legal judgment.', '{"count": 10, "unit": "business_day", "from": "received", "wording": "not later than"}', true, 23),
('tx.pia.ruling_request', 'Ask the Attorney General for a decision', 'deadline', 'district', 'Tex. Gov''t Code §552.301(a)–(b)', pg_temp.u('552.301'), 'VERIFIED', '2026-12-07', '2025-09-01', 'Acts 2025, 89th Leg., ch. 452 (H.B. 4219)',
 'A district that wishes to withhold information it considers within an exception, where there is no previous determination, must ask the Attorney General for a decision and state the specific exceptions that apply within a reasonable time but not later than the 10th business day after the date of receiving the written request.',
 'Which exceptions apply is a legal judgment. K12 Stack records that the request was sent and when.', '{"count": 10, "unit": "business_day", "from": "received", "wording": "not later than"}', true, 24),
('tx.pia.ruling_tell_requestor', 'Tell the requestor a decision was asked for', 'deadline', 'district', 'Tex. Gov''t Code §552.301(d)', pg_temp.u('552.301'), 'VERIFIED', '2026-12-07', '2025-09-01', 'Acts 2025, 89th Leg., ch. 452 (H.B. 4219)',
 'A district that asks for a decision gives the requestor, within a reasonable time but not later than the 10th business day after receiving the request, a written statement that it wishes to withhold the information and has asked the Attorney General, and a copy of its communication to the Attorney General, redacted if that communication discloses the information.',
 null, '{"count": 10, "unit": "business_day", "from": "received", "wording": "not later than"}', true, 25),
('tx.pia.ruling_submission', 'Send the Attorney General the comments, the request and the information', 'deadline', 'district', 'Tex. Gov''t Code §552.301(e)', pg_temp.u('552.301'), 'VERIFIED', '2026-12-07', '2025-09-01', 'Acts 2025, 89th Leg., ch. 452 (H.B. 4219)',
 'Not later than the 15th business day after receiving the request, the district submits written comments stating why the exceptions apply, a copy of the request, a signed statement of the date it was received or evidence of that date, and a copy of the specific information or representative samples, labelled to show which exceptions apply to which parts.',
 null, '{"count": 15, "unit": "business_day", "from": "received", "wording": "not later than"}', true, 26),
('tx.pia.ruling_comments_copy', 'Send the requestor a copy of the comments', 'deadline', 'district', 'Tex. Gov''t Code §552.301(e-1)', pg_temp.u('552.301'), 'VERIFIED', '2026-12-07', '2025-09-01', 'Acts 2025, 89th Leg., ch. 452 (H.B. 4219)',
 'A district that submits written comments sends a copy to the requestor not later than the 15th business day after receiving the request, redacted if the comments disclose or contain the substance of the information.',
 null, '{"count": 15, "unit": "business_day", "from": "received", "wording": "not later than"}', true, 27),
('tx.pia.third_party_notice', 'Notify a third party whose proprietary information is involved', 'deadline', 'district', 'Tex. Gov''t Code §552.305(d)', pg_temp.u('552.305'), 'VERIFIED', '2026-12-07', '2020-01-01', 'Acts 2019, 86th Leg., ch. 1216 (S.B. 943)',
 'If release of a person''s proprietary information may be subject to an exception named in the subsection, the district that asks for a decision makes a good faith attempt to notify that person in writing, within a reasonable time not later than the 10th business day after the district receives the request, with a copy of the request and the Attorney General''s prescribed statement that the person may submit reasons not later than the 10th business day after receiving the notice.',
 'Shown only when a person records that a third party is involved.', '{"count": 10, "unit": "business_day", "from": "received", "wording": "not later than"}', true, 28),
('tx.pia.presumption', 'What missing the request for a decision does', 'consequence', 'district', 'Tex. Gov''t Code §552.302', pg_temp.u('552.302'), 'VERIFIED', '2026-12-07', '2005-09-01', 'Acts 2005, 79th Leg., ch. 329 (S.B. 727)',
 'If the district does not request a decision as section 552.301 provides and give the requestor what subsections (d) and (e-1) require, the information is presumed to be subject to required public disclosure and must be released unless there is a compelling reason to withhold it.',
 'What counts as a compelling reason is for counsel.', '{}', false, 29),
('tx.pia.special_access', 'A person asking for information about themselves', 'deadline', 'district', 'Tex. Gov''t Code §552.307(b)', pg_temp.u('552.307'), 'VERIFIED', '2026-12-07', '2007-06-15', 'Acts 2007, 80th Leg., ch. 349 (S.B. 175)',
 'When information is subject to a special right of access under section 552.023 and no decision is requested, the district releases it to that person not later than the 10th business day after receiving the request.',
 'Not counted. Section 552.023 was not read.', '{}', false, 30),
-- after a decision is asked for
('tx.pia.ag_more_info', 'Send what the Attorney General asks for', 'deadline', 'district', 'Tex. Gov''t Code §552.303(c)–(e)', pg_temp.u('552.303'), 'VERIFIED', '2026-12-07', '1999-09-01', 'Acts 1999, 76th Leg., ch. 1319',
 'If the Attorney General gives written notice that more information is needed, the district submits it not later than the seventh calendar day after the date the notice is received. If it does not, the information is presumed public and must be released unless there is a compelling reason to withhold it.',
 null, '{"count": 7, "unit": "calendar_day", "from": "AG asked for more", "wording": "not later than"}', true, 40),
('tx.pia.ag_decision', 'When the Attorney General decides', 'deadline', 'attorney general', 'Tex. Gov''t Code §552.306(a)', pg_temp.u('552.306'), 'VERIFIED', '2026-12-07', '2023-09-01', 'Acts 2023, 88th Leg., ch. 847 (H.B. 3033)',
 'The Attorney General renders the decision not later than the 45th business day after the date the Attorney General received the request for a decision, and may extend that by 10 business days by informing the district and the requestor, with the reason, during the original period.',
 'The Attorney General''s date, not the district''s. K12 Stack counts from the day the district recorded sending its request, which may be earlier than the day it was received.', '{"count": 45, "unit": "business_day", "from": "Ruling requested", "wording": "not later than", "extension": 10}', true, 41),
('tx.pia.after_decision', 'Act on the decision', 'deadline', 'district', 'Tex. Gov''t Code §552.306(c)–(d)', pg_temp.u('552.306'), 'VERIFIED', '2026-12-07', '2023-09-01', 'Acts 2023, 88th Leg., ch. 847 (H.B. 3033)',
 'As soon as practicable but within a reasonable period after the Attorney General issues an opinion, the district gives any required cost estimate, produces the information, notifies the requestor in writing that it is withholding as the opinion authorizes, or notifies the requestor that it has filed suit. Voluminous information may be produced on a certified schedule, each date not later than the 15th business day after its notice. The district is presumed to have complied if it takes one of those actions not later than the 30th day after the date the opinion is issued.',
 'The 30th day is a presumption of compliance, not a grace period.', '{"count": 30, "unit": "calendar_day", "from": "AG decision received", "wording": "not later than"}', true, 42),
('tx.pia.suit', 'A suit against the Attorney General', 'deadline', 'district', 'Tex. Gov''t Code §552.324(b)', pg_temp.u('552.324'), 'VERIFIED', '2026-12-07', '2009-09-01', 'Acts 2009, 81st Leg., ch. 1377 (S.B. 1182)',
 'A district that sues to withhold must bring the suit not later than the 30th calendar day after the date it receives the Attorney General''s decision that the information must be disclosed. If it does not, it complies with the decision.',
 'Whether to sue is the Board''s and counsel''s decision. Section 552.353(b)(3) sets an earlier day, the 10th calendar day, for a suit that preserves the officer''s affirmative defense.', '{"count": 30, "unit": "calendar_day", "from": "AG decision received", "wording": "not later than"}', true, 43),
('tx.pia.suit_defense', 'A suit that preserves the officer''s defense', 'deadline', 'district', 'Tex. Gov''t Code §552.353(b)(3)', pg_temp.u('552.353'), 'VERIFIED', '2026-12-07', '2009-09-01', 'Acts 2009, 81st Leg., ch. 1377 (S.B. 1182)',
 'It is an affirmative defense to prosecution for failing to give access that, not later than the 10th calendar day after receiving the Attorney General''s decision that the information is public, the officer or the district filed for a declaratory judgment against the Attorney General in Travis County, and the cause is pending.',
 null, '{"count": 10, "unit": "calendar_day", "from": "AG decision received", "wording": "not later than"}', true, 44),
-- the requestor's periods
('tx.pia.no_purpose', 'Do not ask why', 'duty', 'district', 'Tex. Gov''t Code §552.222(a)–(b)', pg_temp.u('552.222'), 'VERIFIED', '2026-12-07', '2015-09-01', 'Acts 2015, 84th Leg., ch. 762 (H.B. 2134)',
 'The officer may not make an inquiry of a requestor except to establish proper identification, to ask the requestor to clarify an unclear request, to discuss narrowing a large one, or in the two cases subsections (c) and (c-1) name (motor vehicle records and certain photographs). The district may not inquire into the purpose for which information will be used.',
 'K12 Stack has no field for a purpose.', '{}', false, 50),
('tx.pia.uniform', 'Treat every request alike', 'duty', 'district', 'Tex. Gov''t Code §552.223', pg_temp.u('552.223'), 'VERIFIED', '2026-12-07', '1995-09-01', 'Acts 1995, 74th Leg., ch. 1035',
 'Requests are treated uniformly without regard to the position or occupation of the requestor, the person on whose behalf the request is made, or whether the requestor is a member of the media.', null, '{}', false, 51),
('tx.pia.clarification', 'No answer to a request to clarify', 'deadline', 'requestor', 'Tex. Gov''t Code §552.222(d)–(g)', pg_temp.u('552.222'), 'VERIFIED', '2026-12-07', '2015-09-01', 'Acts 2015, 84th Leg., ch. 762 (H.B. 2134)',
 'If by the 61st day after the date the district sends a written request to clarify or to discuss narrowing it has received no written response, the request is considered withdrawn. The district''s request must state the consequences of not responding. If the requestor gave a physical or mailing address, the request is not considered withdrawn unless the district sent its request to that address by certified mail; if the request for information came by email, the district may send its request by email to the same address or another the requestor provided.',
 'K12 Stack shows the date and whether each condition was recorded. A person records the withdrawal.', '{"count": 61, "unit": "calendar_day", "from": "Clarification sent", "wording": "by"}', true, 52),
('tx.pia.estimate_required', 'When an itemized estimate is required', 'duty', 'district', 'Tex. Gov''t Code §552.2615(a)', pg_temp.u('552.2615'), 'VERIFIED', '2026-12-07', '2005-09-01', 'Acts 2005, 79th Leg., ch. 329 (S.B. 727)',
 'If a request will result in a charge that exceeds $40, the district gives the requestor a written itemized statement of all estimated charges, says whether a less costly way to view the records exists, and tells the requestor the responsibilities and rights the section gives, including that the request is considered automatically withdrawn without a timely written response.',
 'No charge is computed by K12 Stack. The Attorney General''s cost rules were not read.', '{"over_dollars": 40}', false, 53),
('tx.pia.estimate_response', 'No answer to a cost estimate', 'deadline', 'requestor', 'Tex. Gov''t Code §552.2615(b), (e)–(g)', pg_temp.u('552.2615'), 'VERIFIED', '2026-12-07', '2005-09-01', 'Acts 2005, 79th Leg., ch. 329 (S.B. 727)',
 'The request is considered withdrawn if the requestor does not respond in writing within 10 business days after the date the statement is sent, by accepting the charges, modifying the request, or saying a complaint of overcharge was sent to the Attorney General. A statement is sent when delivered in person, deposited in the mail, or transmitted by email or fax if the requestor agreed to receive it that way. These deadlines do not affect a deadline on the district under subchapter G.',
 null, '{"count": 10, "unit": "business_day", "from": "Cost estimate sent", "wording": "within"}', true, 54),
('tx.pia.deposit_allowed', 'When a deposit or bond may be required', 'duty', 'district', 'Tex. Gov''t Code §552.263(a)–(d)', pg_temp.u('552.263'), 'VERIFIED', '2026-12-07', '2011-09-01', 'Acts 2011, 82nd Leg., ch. 1229 (S.B. 602)',
 'A deposit or bond for anticipated costs may be required only after the itemized statement has been given and when the estimated charge exceeds $100 for a governmental body with more than 15 full-time employees, or $50 for one with fewer than 16; or for unpaid amounts over $100 from the same requestor''s earlier requests. The district must fully document the amounts first.',
 null, '{"over_dollars": 100, "over_dollars_small": 50}', false, 55),
('tx.pia.deposit', 'A required deposit that is not made', 'deadline', 'requestor', 'Tex. Gov''t Code §552.263(f)', pg_temp.u('552.263'), 'VERIFIED', '2026-12-07', '2011-09-01', 'Acts 2011, 82nd Leg., ch. 1229 (S.B. 602)',
 'A requestor who fails to make a required deposit or post a required bond before the 10th business day after the date it is required is considered to have withdrawn the request for the copy.',
 'The subsection says "before the 10th business day", where others say "not later than". K12 Stack shows the 10th business day and the word "before". Whether a deposit made on the 10th day is in time is for counsel.', '{"count": 10, "unit": "business_day", "from": "Deposit required", "wording": "before"}', true, 56),
('tx.pia.pickup', 'Information made available and not collected', 'deadline', 'requestor', 'Tex. Gov''t Code §552.221(e)', pg_temp.u('552.221'), 'VERIFIED', '2026-12-07', '2025-09-01', 'Acts 2025, 89th Leg., ch. 452 (H.B. 4219)',
 'A request is considered withdrawn if the requestor fails to inspect or duplicate the information in the district''s offices on or before the 60th day after it is made available, or fails to pay postage and other charges on or before the 60th day after being informed of them.',
 null, '{"count": 60, "unit": "calendar_day", "from": "Made available", "wording": "on or before"}', true, 57),
('tx.pia.examination', 'Time to examine', 'deadline', 'requestor', 'Tex. Gov''t Code §552.225', pg_temp.u('552.225'), 'VERIFIED', '2026-12-07', '2005-09-01', 'Acts 2005, 79th Leg., ch. 329 (S.B. 727)',
 'A requestor completes an examination not later than the 10th business day after the information is made available, and may have two further periods of 10 business days on written request made within the period.',
 'Not counted.', '{}', false, 58),
-- section 552.231
('tx.pia.programming_statement', 'A request that needs programming or manipulation of data', 'deadline', 'district', 'Tex. Gov''t Code §552.231(a)–(c)', pg_temp.u('552.231'), 'VERIFIED', '2026-12-07', '2005-09-01', 'Acts 2005, 79th Leg., ch. 329 (S.B. 727)',
 'If responding will require programming or manipulation of data, and compliance is not feasible or would substantially interfere with operations, or the information could be provided in the requested form only at a cost covering that work, the district gives the requestor a written statement: that the information is not available in the requested form, the form it is available in, any contract or services required, the estimated cost, and the anticipated time. The statement is due within 20 days after the district receives the request, with 10 more days if the district gives written notice within the 20 that it needs them.',
 'The subsection says "days", not business days. K12 Stack counts calendar days. Whether a request needs programming or manipulation is the district''s determination.', '{"count": 20, "unit": "calendar_day", "from": "received", "wording": "within", "extension": 10}', true, 60),
('tx.pia.programming_response', 'No answer to a programming statement', 'deadline', 'requestor', 'Tex. Gov''t Code §552.231(d), (d-1)', pg_temp.u('552.231'), 'VERIFIED', '2026-12-07', '2005-09-01', 'Acts 2005, 79th Leg., ch. 329 (S.B. 727)',
 'After the statement, the district has no further obligation unless within 30 days the requestor states in writing that the requestor wants the information on the stated terms or others agreed, or in the form in which it is available. A requestor who does not is considered to have withdrawn the request.',
 null, '{"count": 30, "unit": "calendar_day", "from": "Programming statement sent", "wording": "within"}', true, 61),
-- other duties, shown and not counted
('tx.pia.personnel_time', 'Limits on personnel time', 'duty', 'district', 'Tex. Gov''t Code §552.275', pg_temp.u('552.275'), 'VERIFIED', '2026-12-07', '2023-09-01', 'Acts 2023, 88th Leg., ch. 847 (H.B. 3033)',
 'A governmental body may set monthly and yearly limits on personnel time spent on one requestor''s requests without recovering costs: not less than 36 hours in its fiscal year and not less than 15 hours in a month. With a limit in place it gives a written statement of time with each response, and a written cost estimate on or before the 10th day after a request that reaches the limit. The section does not apply to the news media, elected officials and publicly funded legal services organizations as it defines them.',
 'Not counted. K12 Stack does not track personnel time against a limit yet.', '{}', false, 70),
('tx.pia.school_unpaid', 'A requestor with unpaid estimates at a school district', 'duty', 'district', 'Tex. Gov''t Code §552.2661', pg_temp.u('552.2661'), 'VERIFIED', '2026-12-07', '2011-09-28', 'Acts 2011, 82nd Leg., 1st C.S., ch. 8 (S.B. 8)',
 'A school district may require a requestor who, within the preceding 180 days, accepted but failed to pay written itemized statements of estimated charges to pay the estimated charges for a new request before it is fulfilled.', null, '{}', false, 71),
('tx.pia.contracting_information', 'Contracting information held by a contractor', 'duty', 'district', 'Tex. Gov''t Code §552.371', pg_temp.u('552.371'), 'VERIFIED', '2026-12-07', '2020-01-01', 'Acts 2019, 86th Leg., ch. 1216 (S.B. 943)',
 'For contracting information held by an entity under a contract of at least $1 million and not maintained by the district, the district asks the entity for it in writing not later than the third business day after receiving the request. For that information the 10th and 15th business days of section 552.301 become the 13th and 18th.',
 'Not counted. If it applies, pause and confirm the dates on the request by hand.', '{}', false, 72),
('tx.pia.failure_complaint', 'A complaint that the district did not respond', 'consequence', 'district', 'Tex. Gov''t Code §552.328', pg_temp.u('552.328'), 'VERIFIED', '2026-12-07', '2025-09-01', 'Acts 2025, 89th Leg., ch. 452 (H.B. 4219)',
 'A requestor may complain in writing to the Attorney General that the district failed to respond as section 552.221 requires. If the Attorney General finds it did, the officer for public information or a designee completes open records training not later than six months after the notice; the district may not charge the requestor for that request; and if it seeks to withhold, it asks for a decision not later than the fifth business day after the notice and releases the information unless there is a compelling reason.',
 'Not counted. Added in 2025.', '{}', false, 73),
('tx.pia.board_member_access', 'A trustee''s right of access', 'duty', 'district', 'Tex. Gov''t Code §§552.401–552.407', pg_temp.u('552.403'), 'VERIFIED', '2026-12-07', '2025-09-01', 'Acts 2025, 89th Leg., ch. 1045 (H.B. 4310)',
 'A member of a governing board acting in the member''s official capacity may inspect and duplicate public information the body maintains, promptly and without charge. Confidential information is redacted if the member asks. Attorney-client privileged information is not disclosed unless the relationship applies to the member, and the member is told it was withheld. The body may ask for a confidentiality agreement.',
 'Not a public information request. A trustee''s request is handled in Board and Governance; this row is here so the office knows the difference.', '{}', false, 74);
-- what was not read: no citation, no number, nothing counted
insert into pir_rules (key, title, kind, status, says, note, sort) values
('tx.pia.clarification_clock', 'What a request to clarify does to the district''s 10 business days', 'not read', 'UNVERIFIED',
 'UNVERIFIED — LEGAL REVIEW REQUIRED. The text of chapter 552 that was read does not say whether asking a requestor to clarify or narrow a request stops or restarts the district''s periods.',
 'K12 Stack keeps counting from the day the request was received. If counsel advises that a clarification changes the date, pause the rules concerned and track the date by hand.', 90),
('tx.pia.exceptions', 'The exceptions to disclosure', 'not read', 'UNVERIFIED',
 'UNVERIFIED — LEGAL REVIEW REQUIRED. Subchapters B and C of chapter 552 were not read for this stack, beyond what the records knowledge base already holds for sections 552.026 and 552.114.',
 'No exception is offered, suggested or applied by K12 Stack in this phase.', 91),
('tx.pia.cost_rules', 'The Attorney General''s rules on charges', 'not read', 'UNVERIFIED',
 'UNVERIFIED — LEGAL REVIEW REQUIRED. The rules the Attorney General adopts under section 552.262 were not read.',
 'No charge is computed. A person enters any estimate.', 92),
('tx.pia.case_law', 'Court decisions and Attorney General rulings', 'not read', 'UNVERIFIED',
 'UNVERIFIED — LEGAL REVIEW REQUIRED. No court decision, open records decision or handbook was read.',
 'How a rule has been applied is for counsel.', 93);

drop function pg_temp.u(text);

insert into pir_clock_kinds (kind, says, rule_key, fields, status_to, sort) values
  ('Made available',                    'The information was produced, or the requestor was told it is ready.', 'tx.pia.ten_day_certify', '[]', null, 1),
  ('Certified a later date',            'The requestor was told in writing that it cannot be produced within 10 business days, with the date and hour it will be.', 'tx.pia.ten_day_certify', '[{"name": "available_on", "label": "Date it will be available", "type": "date", "required": true}]', null, 2),
  ('No responsive information notice',  'The requestor was told in writing that the district has nothing responsive.', 'tx.pia.no_responsive', '[]', null, 3),
  ('Previous determination notice',     'The requestor was told in writing that information is withheld under a previous determination, which the notice names.', 'tx.pia.previous_determination', '[{"name": "determination", "label": "The previous determination named", "required": true}]', null, 4),
  ('Ruling requested',                  'The district asked the Attorney General for a decision and stated the exceptions.', 'tx.pia.ruling_request', '[{"name": "reference", "label": "The district''s reference for the request"}]', null, 10),
  ('Requestor told of ruling request',  'The requestor was sent the written statement and a copy of the district''s letter to the Attorney General.', 'tx.pia.ruling_tell_requestor', '[]', null, 11),
  ('Ruling submission sent',            'The comments, the request, the receipt date and the information or samples were sent to the Attorney General.', 'tx.pia.ruling_submission', '[]', null, 12),
  ('Comments copied to requestor',      'The requestor was sent a copy of the written comments.', 'tx.pia.ruling_comments_copy', '[]', null, 13),
  ('Third party involved',              'A third party''s proprietary information may be involved.', 'tx.pia.third_party_notice', '[{"name": "party", "label": "Who", "required": true}]', null, 14),
  ('Third party notified',              'The third party was sent the written notice, with the request and the Attorney General''s statement.', 'tx.pia.third_party_notice', '[{"name": "party", "label": "Who"}]', null, 15),
  ('AG asked for more',                 'The Attorney General''s written notice asking for more information was received.', 'tx.pia.ag_more_info', '[]', null, 16),
  ('More sent to AG',                   'The additional information was sent to the Attorney General.', 'tx.pia.ag_more_info', '[]', null, 17),
  ('AG decision received',              'The Attorney General''s decision was received.', 'tx.pia.after_decision', '[{"name": "decision", "label": "The decision''s number"}, {"name": "issued_on", "label": "Date the decision was issued", "type": "date"}]', null, 18),
  ('Acted on AG decision',              'The district produced the information, told the requestor it is withholding as the decision allows, or told the requestor it has filed suit.', 'tx.pia.after_decision', '[{"name": "action", "label": "What was done", "type": "select", "options": ["Produced the information", "Notified the requestor it is withholding", "Notified the requestor of a suit", "Gave a cost estimate"], "required": true}]', null, 19),
  ('Clarification sent',                'The requestor was asked in writing to clarify or to discuss narrowing the request.', 'tx.pia.clarification', '[{"name": "method", "label": "How it was sent", "type": "select", "options": ["Certified mail to the address on the request", "Email to the address the request came from", "Email to another address the requestor gave", "Another way"], "required": true}, {"name": "consequences_stated", "label": "It said what happens if there is no answer", "type": "select", "options": ["Yes", "No"], "required": true}]', 'Awaiting requestor', 20),
  ('Clarification answered',            'The requestor answered in writing.', 'tx.pia.clarification', '[]', 'In progress', 21),
  ('Cost estimate sent',                'The written itemized statement of estimated charges was sent.', 'tx.pia.estimate_response', '[{"name": "amount", "label": "Estimated total, in dollars", "type": "number"}]', 'Awaiting requestor', 22),
  ('Cost estimate answered',            'The requestor accepted, modified the request, or said a complaint was sent to the Attorney General.', 'tx.pia.estimate_response', '[{"name": "answer", "label": "The answer", "type": "select", "options": ["Accepted the charges", "Modified the request", "Complained to the Attorney General"], "required": true}]', 'In progress', 23),
  ('Deposit required',                  'A deposit or bond was required, after the itemized statement.', 'tx.pia.deposit', '[{"name": "amount", "label": "Deposit, in dollars", "type": "number"}]', 'Awaiting requestor', 24),
  ('Deposit received',                  'The deposit or bond was received.', 'tx.pia.deposit_receipt', '[]', 'In progress', 25),
  ('Programming or manipulation needed','The district determined that responding needs programming or manipulation of data.', 'tx.pia.programming_statement', '[]', null, 30),
  ('Programming extension noticed',     'The requestor was told in writing that 10 more days are needed for the statement.', 'tx.pia.programming_statement', '[]', null, 31),
  ('Programming statement sent',        'The written statement under section 552.231 was given to the requestor.', 'tx.pia.programming_statement', '[]', 'Awaiting requestor', 32),
  ('Programming statement answered',    'The requestor said in writing which way to proceed.', 'tx.pia.programming_response', '[]', 'In progress', 33);

-- ------------------------------------------------------------------ the district's calendar and readings (behind the wall)
create table pir_nonbusiness_days (
  id uuid primary key default gen_random_uuid(), day date not null,
  kind text not null check (kind in ('designated', 'optional holiday', 'observed holiday')),
  label text not null, reference text,            -- the board action, for a designated day
  entered_by uuid references people(id), entered_at timestamptz not null default now(),
  removed_at timestamptz, removed_by uuid references people(id), removed_reason text,
  sample boolean not null default false,
  check (kind <> 'designated' or reference is not null)
);
create table pir_readings (
  id bigserial primary key, rule_key text not null,
  decision text not null check (decision in ('confirmed', 'paused', 'unconfirmed')),
  note text, by uuid references people(id), at timestamptz not null default now(),
  check (decision <> 'paused' or nullif(trim(coalesce(note, '')), '') is not null)
);
select _org_table(t) from unnest(array['pir_nonbusiness_days', 'pir_readings']::regclass[]) t;
select _legal_hold_guard_on(t) from unnest(array['pir_nonbusiness_days', 'pir_readings']::regclass[]) t;
create unique index pir_nonbusiness_days_one on pir_nonbusiness_days (org_id, day) where removed_at is null;
create index on pir_readings (rule_key, at);
revoke select on pir_nonbusiness_days, pir_readings from authenticated;
create trigger pir_readings_only_grow before update or delete on pir_readings for each row execute function _pir_history_only_grows();

alter table pir_events drop constraint pir_events_kind_check;
alter table pir_events add constraint pir_events_kind_check check (kind in ('Received', 'Original attached', 'Coordinator named', 'Details changed', 'Status changed', 'Note', 'Closed', 'Withdrawn', 'Reopened',
  'Entry corrected',
  'Made available', 'Certified a later date', 'No responsive information notice', 'Previous determination notice', 'Ruling requested', 'Requestor told of ruling request', 'Ruling submission sent',
  'Comments copied to requestor', 'Third party involved', 'Third party notified', 'AG asked for more', 'More sent to AG', 'AG decision received', 'Acted on AG decision', 'Clarification sent', 'Clarification answered',
  'Cost estimate sent', 'Cost estimate answered', 'Deposit required', 'Deposit received', 'Programming or manipulation needed', 'Programming extension noticed', 'Programming statement sent', 'Programming statement answered'));
alter table pir_requests drop constraint pir_requests_close_reason_check;
alter table pir_requests add constraint pir_requests_close_reason_check check (close_reason in ('Released in full', 'Released in part', 'No responsive information', 'Withdrawn by the requestor', 'Duplicate of another request', 'Other',
  'Considered withdrawn: no answer to a request to clarify', 'Considered withdrawn: no answer to a cost estimate', 'Considered withdrawn: deposit not made',
  'Considered withdrawn: no answer to a programming statement', 'Considered withdrawn: not collected or not paid'));

insert into authority_rules (action, role_min, level_min, note, org_id)
select x.a, x.r, null, x.n, o.id from organizations o, (values
  ('pir.calendar', 'Manager', 'Public Information Manager and above enter the district''s nonbusiness days (Tex. Gov''t Code §552.0031)')) x(a, r, n)
 where not exists (select 1 from authority_rules r where r.org_id = o.id and r.action = x.a);
update authority_rules set department = 'public_information_office' where action = 'pir.calendar' and role_min is not null and department is null
   and exists (select 1 from org_units u where u.org_id = authority_rules.org_id and u.id = 'public_information_office');

insert into settings (org_id, key, value, basis, category, label, value_type, owner)
select o.id, 'pir_due_soon_days', '3'::jsonb, 'A district choice. No law sets it. A date this many business days away or fewer is listed as coming up.', 'Public Information', 'Business days ahead that count as coming up', 'number', 'department:public_information_office'
  from organizations o where not exists (select 1 from settings s where s.org_id = o.id and s.key = 'pir_due_soon_days');

-- ------------------------------------------------------------------ the calendar
create or replace function _pir_rule(p_key text) returns pir_rules language sql stable security definer set search_path = public as $$
  select * from pir_rules where key = p_key and superseded_on is null order by version desc limit 1
$$;
create or replace function _pir_holiday_date(h pir_holidays, p_year int) returns date language sql immutable set search_path = public as $$
  select case
    when h.day is not null then make_date(p_year, h.month, h.day)
    when h.nth > 0 then make_date(p_year, h.month, 1) + ((h.weekday - extract(isodow from make_date(p_year, h.month, 1))::int + 7) % 7) + 7 * (h.nth - 1)
    else (make_date(p_year, h.month, 1) + interval '1 month' - interval '1 day')::date
         - ((extract(isodow from (make_date(p_year, h.month, 1) + interval '1 month' - interval '1 day'))::int - h.weekday + 7) % 7)
  end + h.plus_days
$$;
create or replace function _pir_holiday_on(p_day date) returns text language sql stable security definer set search_path = public as $$
  select h.name from pir_holidays h where _pir_holiday_date(h, extract(year from p_day)::int) = p_day order by h.sort limit 1
$$;
create or replace function _pir_business_day(p_day date) returns boolean language sql stable security definer set search_path = public as $$
  select extract(isodow from p_day) < 6 and _pir_holiday_on(p_day) is null
     and not exists (select 1 from pir_nonbusiness_days n where n.day = p_day and n.removed_at is null)
$$;
-- The nth business day after a date: the day after is the first candidate.
create or replace function _pir_add_business_days(p_from date, p_n int) returns date language plpgsql stable security definer set search_path = public as $$
declare d date := p_from; n int := 0;
begin
  if p_from is null or p_n is null or p_n < 1 or p_n > 400 then return null; end if;
  while n < p_n loop d := d + 1; if _pir_business_day(d) then n := n + 1; end if; end loop;
  return d;
end $$;
create or replace function _pir_business_days_between(p_from date, p_to date) returns int language sql stable security definer set search_path = public as $$
  select count(*)::int from generate_series(p_from + 1, p_to, interval '1 day') g where _pir_business_day(g::date)
$$;
-- The district's latest reading of a rule: confirmed, paused or neither.
create or replace function _pir_reading(p_key text) returns pir_readings language sql stable security definer set search_path = public as $$
  select * from pir_readings where rule_key = p_key order by at desc, id desc limit 1
$$;
create or replace function _pir_is_legal_admin() returns boolean language sql stable security definer set search_path = public as $$
  select _holds_legal_role(current_person_id(), 'legal_counsel')
$$;
-- The office, level 4 and above, and the district's counsel see requests.
create or replace function _pir_can_view() returns boolean language sql stable security definer set search_path = public as $$
  select _pir_can('pir.view') or _pir_is_legal_admin()
$$;

-- ------------------------------------------------------------------ counting
-- The recorded events that count, without the ones a later entry corrected.
create or replace function _pir_clock(p_request uuid) returns table (id bigint, kind text, on_day date, data jsonb) language sql stable security definer set search_path = public as $$
  select e.id, e.kind, (e.data ->> 'on')::date, e.data from pir_events e
   where e.request = p_request and e.kind in (select kind from pir_clock_kinds)
     and not exists (select 1 from pir_events v where v.request = p_request and v.kind = 'Entry corrected' and (v.data ->> 'voids')::bigint = e.id)
$$;
-- One row of the dates on a request. Nothing is counted unless the rule is verified, in force for this request, and not paused.
create or replace function _pir_due(p_key text, p_from date, p_met date, p_met_by text, p_ended date, p_today date) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare r pir_rules := _pir_rule(p_key); rd pir_readings := _pir_reading(p_key); bd pir_rules := _pir_rule('tx.pia.business_day');
        due date; why text; state text; n int; unit text;
begin
  if r.key is null then return null; end if;
  n := (r.params ->> 'count')::int; unit := r.params ->> 'unit';
  if not r.counted or r.status <> 'VERIFIED' then why := 'Pause and confirm. K12 Stack does not count this date.';
  elsif rd.decision = 'paused' then why := format('Paused by the district''s legal administrator: %s', rd.note);
  elsif p_from is null then why := 'Nothing is recorded to count from.';
  elsif p_from < r.in_force_since then why := format('Pause and confirm. This section last changed on %s and the request is older. The earlier wording was not read.', to_char(r.in_force_since, 'FMMonth FMDD, YYYY'));
  elsif unit = 'business_day' and p_from < bd.in_force_since then why := format('Pause and confirm. Chapter 552 has defined a business day only since %s.', to_char(bd.in_force_since, 'FMMonth FMDD, YYYY'));
  elsif unit = 'business_day' then due := _pir_add_business_days(p_from, n);
  else due := p_from + n;
  end if;
  state := case when due is null then 'not counted' when p_met is not null then 'met' when p_ended is not null then 'ended' when p_today > due then 'passed' else 'open' end;
  return jsonb_build_object('key', r.key, 'title', r.title, 'who', r.who, 'citation', r.citation, 'url', r.source_url, 'says', r.says, 'note', r.note,
    'wording', r.params ->> 'wording', 'count', n, 'unit', unit, 'from', p_from, 'due', due, 'state', state, 'why', why,
    'met_on', p_met, 'met_by', case when p_met is not null then p_met_by end, 'late', p_met is not null and due is not null and (p_met > due or (r.params ->> 'wording' = 'before' and p_met >= due)),
    'left', case when state = 'open' and unit = 'business_day' then _pir_business_days_between(p_today, due) when state = 'open' then due - p_today end,
    'reading', coalesce(rd.decision, 'unconfirmed'));
end $$;
-- The day the district's periods run from: the day it was received, or the day a required deposit arrived (552.263(e)).
create or replace function _pir_start(r pir_requests) returns jsonb language sql stable security definer set search_path = public as $$
  with dep as (select max(c.on_day) d from _pir_clock(r.id) c where c.kind = 'Deposit received' and exists (select 1 from _pir_clock(r.id) q where q.kind = 'Deposit required' and q.on_day <= c.on_day))
  select case when (select d from dep) is not null and coalesce((_pir_reading('tx.pia.deposit_receipt')).decision, '') <> 'paused'
    then jsonb_build_object('day', (select d from dep), 'basis', 'The day the required deposit was received', 'citation', (_pir_rule('tx.pia.deposit_receipt')).citation)
    else jsonb_build_object('day', (r.received_at at time zone _pir_tz())::date, 'basis', 'The day the request was received', 'citation', null) end
$$;
-- The 10th business day and how it was met: the one date every list shows.
create or replace function _pir_tenth(r pir_requests) returns jsonb language sql stable security definer set search_path = public as $$
  with m as (select c.on_day, c.kind from _pir_clock(r.id) c
              where c.kind in ('Made available', 'Certified a later date', 'No responsive information notice', 'Previous determination notice', 'Ruling requested') order by c.on_day, c.id limit 1)
  select _pir_due('tx.pia.ten_day_certify', (_pir_start(r) ->> 'day')::date, (select on_day from m), (select kind from m),
                  case when r.status in ('Closed', 'Withdrawn') then (r.closed_at at time zone _pir_tz())::date end, _pir_today())
$$;
create or replace function _pir_deadlines(r pir_requests) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare s date := (_pir_start(r) ->> 'day')::date; today date := _pir_today();
        ended date := case when r.status in ('Closed', 'Withdrawn') then (r.closed_at at time zone _pir_tz())::date end;
        rows jsonb := '[]'; t jsonb; x record; q date; ext boolean; cl record; ans date;
begin
  -- the 10th business day: one date, several ways to meet it
  t := _pir_tenth(r);
  rows := rows || jsonb_build_array(t || jsonb_build_object('title', 'The 10th business day', 'ways', (select jsonb_agg(jsonb_build_object('kind', k.kind, 'says', k.says, 'citation', ru.citation) order by k.sort)
            from pir_clock_kinds k join pir_rules ru on ru.key = k.rule_key and ru.superseded_on is null
           where k.kind in ('Made available', 'Certified a later date', 'No responsive information notice', 'Previous determination notice', 'Ruling requested'))));
  -- a decision was asked for
  select min(c.on_day) into q from _pir_clock(r.id) c where c.kind = 'Ruling requested';
  if q is not null then
    for x in select * from (values ('tx.pia.ruling_request', 'Ruling requested'), ('tx.pia.ruling_tell_requestor', 'Requestor told of ruling request'),
                                   ('tx.pia.ruling_submission', 'Ruling submission sent'), ('tx.pia.ruling_comments_copy', 'Comments copied to requestor')) v(key, kind) loop
      rows := rows || jsonb_build_array(_pir_due(x.key, s, (select min(c.on_day) from _pir_clock(r.id) c where c.kind = x.kind), x.kind, ended, today));
    end loop;
    rows := rows || jsonb_build_array(_pir_due('tx.pia.ag_decision', q, (select min(c.on_day) from _pir_clock(r.id) c where c.kind = 'AG decision received'), 'AG decision received', ended, today));
  end if;
  if exists (select 1 from _pir_clock(r.id) c where c.kind in ('Third party involved', 'Third party notified')) then
    rows := rows || jsonb_build_array(_pir_due('tx.pia.third_party_notice', s, (select min(c.on_day) from _pir_clock(r.id) c where c.kind = 'Third party notified'), 'Third party notified', ended, today));
  end if;
  for x in select c.on_day from _pir_clock(r.id) c where c.kind = 'AG asked for more' order by c.on_day loop
    rows := rows || jsonb_build_array(_pir_due('tx.pia.ag_more_info', x.on_day, (select min(c.on_day) from _pir_clock(r.id) c where c.kind = 'More sent to AG' and c.on_day >= x.on_day), 'More sent to AG', ended, today));
  end loop;
  select min(c.on_day) into q from _pir_clock(r.id) c where c.kind = 'AG decision received';
  if q is not null then
    select min(c.on_day) into ans from _pir_clock(r.id) c where c.kind = 'Acted on AG decision' and c.on_day >= q;
    rows := rows || jsonb_build_array(
      _pir_due('tx.pia.after_decision', coalesce((select min((c.data ->> 'issued_on')::date) from _pir_clock(r.id) c where c.kind = 'AG decision received' and c.data ->> 'issued_on' <> ''), q), ans, 'Acted on AG decision', ended, today),
      _pir_due('tx.pia.suit_defense', q, ans, 'Acted on AG decision', ended, today) || jsonb_build_object('optional', true),
      _pir_due('tx.pia.suit', q, ans, 'Acted on AG decision', ended, today) || jsonb_build_object('optional', true));
  end if;
  -- section 552.231
  select min(c.on_day) into q from _pir_clock(r.id) c where c.kind = 'Programming or manipulation needed';
  if q is not null then
    ext := exists (select 1 from _pir_clock(r.id) c where c.kind = 'Programming extension noticed' and c.on_day <= s + ((_pir_rule('tx.pia.programming_statement')).params ->> 'count')::int);
    t := _pir_due('tx.pia.programming_statement', s, (select min(c.on_day) from _pir_clock(r.id) c where c.kind = 'Programming statement sent'), 'Programming statement sent', ended, today);
    if ext and t ->> 'due' is not null then
      q := (t ->> 'due')::date + ((_pir_rule('tx.pia.programming_statement')).params ->> 'extension')::int;
      t := t || jsonb_build_object('due', q, 'extended', true, 'state', case when t ->> 'met_on' is not null then 'met' when ended is not null then 'ended' when today > q then 'passed' else 'open' end,
                                   'late', t ->> 'met_on' is not null and (t ->> 'met_on')::date > q, 'left', case when t ->> 'met_on' is null and ended is null and today <= q then q - today end);
    end if;
    rows := rows || jsonb_build_array(t);
  end if;
  -- the requestor's periods: each counts from the latest time the district sent the thing
  for x in select * from (values ('tx.pia.clarification', 'Clarification sent', 'Clarification answered'), ('tx.pia.estimate_response', 'Cost estimate sent', 'Cost estimate answered'),
                                 ('tx.pia.deposit', 'Deposit required', 'Deposit received'), ('tx.pia.programming_response', 'Programming statement sent', 'Programming statement answered'),
                                 ('tx.pia.pickup', 'Made available', null)) v(key, sent, answered) loop
    select c.on_day, c.data into cl from _pir_clock(r.id) c where c.kind = x.sent order by c.on_day desc, c.id desc limit 1;
    if cl.on_day is not null then
      select min(c.on_day) into ans from _pir_clock(r.id) c where c.kind = x.answered and c.on_day >= cl.on_day;
      t := _pir_due(x.key, cl.on_day, ans, x.answered, ended, today);
      if x.key = 'tx.pia.clarification' then
        t := t || jsonb_build_object('conditions', jsonb_build_array(
          jsonb_build_object('ok', cl.data ->> 'consequences_stated' = 'Yes', 'text', 'The district''s request said what happens if there is no answer', 'citation', 'Tex. Gov''t Code §552.222(e)'),
          jsonb_build_object('ok', case when nullif(trim(coalesce(r.requestor_address, '')), '') is not null and r.channel <> 'Email' then cl.data ->> 'method' = 'Certified mail to the address on the request'
                                        when r.channel = 'Email' then cl.data ->> 'method' in ('Email to the address the request came from', 'Email to another address the requestor gave', 'Certified mail to the address on the request')
                                        else null end,
            'text', case when r.channel = 'Email' then 'Sent by email to the address the request came from or another the requestor gave'
                         when nullif(trim(coalesce(r.requestor_address, '')), '') is not null then 'The request gave a mailing address, so the district''s request went there by certified mail'
                         else 'The request gave no mailing address and did not come by email. Confirm with counsel how the district''s request had to be sent' end,
            'citation', 'Tex. Gov''t Code §552.222(f)–(g)')));
      end if;
      rows := rows || jsonb_build_array(t);
    end if;
  end loop;
  return (select coalesce(jsonb_agg(e), '[]') from jsonb_array_elements(rows) e where e is not null and e <> 'null'::jsonb);
end $$;
revoke all on function _pir_rule(text), _pir_holiday_date(pir_holidays, int), _pir_holiday_on(date), _pir_business_day(date), _pir_add_business_days(date, int), _pir_business_days_between(date, date),
  _pir_reading(text), _pir_is_legal_admin(), _pir_can_view(), _pir_clock(uuid), _pir_due(text, date, date, text, date, date), _pir_start(pir_requests), _pir_tenth(pir_requests), _pir_deadlines(pir_requests)
  from public, anon, authenticated;

-- ------------------------------------------------------------------ what a person records
-- Something that happened on a request, and the day it happened. It is an entry in the history; it decides nothing.
create or replace function pir_record_event(p_id uuid, p_kind text, p_on date, p_fields jsonb default '{}', p_note text default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('pir.manage', 'public_information_office'); r pir_requests; k pir_clock_kinds; f jsonb := coalesce(p_fields, '{}'); fld jsonb; d jsonb; missing text;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into r from pir_requests where id = p_id;
  if r.id is null then return refuse('pir.manage', 'No such request.'); end if;
  select * into k from pir_clock_kinds where kind = p_kind;
  if k.kind is null then return refuse('pir.manage', 'That is not something recorded on a request.'); end if;
  if r.status in ('Closed', 'Withdrawn') then return refuse('pir.manage', format('%s is %s. Reopen it before recording anything more.', r.tracking_no, lower(r.status))); end if;
  if p_on is null then return refuse('pir.manage', 'Give the day it happened.'); end if;
  if p_on > _pir_today() then return refuse('pir.manage', 'That day has not happened yet. Record it when it has.'); end if;
  if p_on < (r.received_at at time zone _pir_tz())::date then return refuse('pir.manage', 'That is before the request was received.'); end if;
  select string_agg(x ->> 'label', ', ') into missing from jsonb_array_elements(k.fields) x where coalesce((x ->> 'required')::boolean, false) and nullif(trim(coalesce(f ->> (x ->> 'name'), '')), '') is null;
  if missing is not null then return refuse('pir.manage', format('Also needed: %s.', missing)); end if;
  for fld in select * from jsonb_array_elements(k.fields) loop
    if fld ? 'options' and nullif(f ->> (fld ->> 'name'), '') is not null and not (fld -> 'options') ? (f ->> (fld ->> 'name')) then
      return refuse('pir.manage', format('"%s" is not one of the choices for %s.', f ->> (fld ->> 'name'), lower(fld ->> 'label'))); end if;
    if fld ->> 'type' = 'date' and nullif(f ->> (fld ->> 'name'), '') is not null and (f ->> (fld ->> 'name')) !~ '^\d{4}-\d{2}-\d{2}$' then
      return refuse('pir.manage', format('%s must be a date.', fld ->> 'label')); end if;
  end loop;
  if p_kind = 'Deposit received' and not exists (select 1 from _pir_clock(p_id) c where c.kind = 'Deposit required' and c.on_day <= p_on) then
    return refuse('pir.manage', 'No deposit is recorded as required on this request. Record that first.'); end if;
  if p_kind = 'Deposit required' and not exists (select 1 from _pir_clock(p_id) c where c.kind = 'Cost estimate sent' and c.on_day <= p_on) then
    return refuse('pir.manage', 'A deposit may be required only after the itemized statement has been given (Tex. Gov''t Code §552.263(a)(1)). Record the cost estimate first.'); end if;
  -- keep only the fields this kind names
  select coalesce(jsonb_object_agg(x ->> 'name', f -> (x ->> 'name')), '{}') into d from jsonb_array_elements(k.fields) x where f ? (x ->> 'name') and nullif(f ->> (x ->> 'name'), '') is not null;
  perform _pir_log(p_id, p_kind, format('%s On %s.%s', k.says, to_char(p_on, 'FMMonth FMDD, YYYY'), coalesce(' ' || nullif(trim(p_note), ''), '')),
                   d || jsonb_build_object('on', p_on, 'rule', k.rule_key));
  if k.status_to is not null and r.status <> k.status_to then update pir_requests set status = k.status_to, updated_at = now() where id = p_id; end if;
  perform write_audit('pir.manage', 'Allowed', format('%s: %s on %s', r.tracking_no, p_kind, p_on));
  return a || jsonb_build_object('status', coalesce(k.status_to, r.status));
end $$;
-- An entry made by mistake is not removed. A second entry says it does not count, and why.
create or replace function pir_correct_event(p_event bigint, p_reason text) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('pir.close', 'public_information_office'); e pir_events; r pir_requests;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into e from pir_events where id = p_event;
  if e.id is null or e.kind not in (select kind from pir_clock_kinds) then return refuse('pir.close', 'Only a recorded step with a date can be corrected.'); end if;
  if nullif(trim(coalesce(p_reason, '')), '') is null then return refuse('pir.close', 'Say why the entry does not count.'); end if;
  if exists (select 1 from pir_events v where v.request = e.request and v.kind = 'Entry corrected' and (v.data ->> 'voids')::bigint = e.id) then return refuse('pir.close', 'That entry was already corrected.'); end if;
  select * into r from pir_requests where id = e.request;
  perform _pir_log(e.request, 'Entry corrected', format('"%s" on %s does not count: %s', e.kind, to_char((e.data ->> 'on')::date, 'FMMonth FMDD, YYYY'), trim(p_reason)), jsonb_build_object('voids', e.id));
  perform write_audit('pir.close', 'Allowed', format('%s: corrected "%s"', r.tracking_no, e.kind));
  return a;
end $$;

-- The district's own nonbusiness days (552.0031(c), (e), (f)). Changing the calendar moves every open date counted in business days.
create or replace function pir_save_nonbusiness_day(p_day date, p_kind text, p_label text, p_reference text default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('pir.calendar', 'public_information_office'); cap int := ((_pir_rule('tx.pia.designated_day')).params ->> 'max_per_year')::int; n int; h text;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if p_day is null or p_kind is null or p_kind not in ('designated', 'optional holiday', 'observed holiday') then return refuse('pir.calendar', 'Give the day and what kind of day it is.'); end if;
  if extract(isodow from p_day) > 5 then return refuse('pir.calendar', 'A Saturday or Sunday is already not a business day.'); end if;
  if _pir_holiday_on(p_day) is not null then return refuse('pir.calendar', format('%s is already not a business day (Tex. Gov''t Code §662.003).', _pir_holiday_on(p_day))); end if;
  if exists (select 1 from pir_nonbusiness_days where day = p_day and removed_at is null) then return refuse('pir.calendar', 'That day is already entered.'); end if;
  if p_kind = 'designated' then
    if nullif(trim(coalesce(p_reference, '')), '') is null then
      return refuse('pir.calendar', 'For a school district the board of trustees designates a nonbusiness day (Tex. Gov''t Code §552.0031(f)). Give the board action: the meeting date and the item.'); end if;
    select count(*) into n from pir_nonbusiness_days where kind = 'designated' and removed_at is null and extract(year from day) = extract(year from p_day);
    if n >= cap then return refuse('pir.calendar', format('%s nonbusiness days are already designated for %s. Not more than %s may be designated in a calendar year (Tex. Gov''t Code §552.0031(f)).', n, extract(year from p_day)::int, cap)); end if;
  elsif p_kind = 'optional holiday' then
    if not ((_pir_rule('tx.pia.optional_holiday')).params -> 'names') ? coalesce(trim(p_label), '') then
      return refuse('pir.calendar', 'An optional holiday is Rosh Hashanah, Yom Kippur or Good Friday (Tex. Gov''t Code §662.003(c)). Name which.'); end if;
  else
    -- the Friday before a Saturday holiday, or the Monday after a Sunday holiday
    h := case extract(isodow from p_day)::int when 5 then _pir_holiday_on(p_day + 1) when 1 then _pir_holiday_on(p_day - 1) end;
    if h is null then return refuse('pir.calendar', 'An observed holiday is the Friday before a national or state holiday that falls on a Saturday, or the Monday after one that falls on a Sunday (Tex. Gov''t Code §552.0031(e)). That day is neither.'); end if;
    p_label := coalesce(nullif(trim(p_label), ''), h || ', observed');
  end if;
  if nullif(trim(coalesce(p_label, '')), '') is null then return refuse('pir.calendar', 'Give the day a name.'); end if;
  insert into pir_nonbusiness_days (day, kind, label, reference, entered_by) values (p_day, p_kind, trim(p_label), nullif(trim(coalesce(p_reference, '')), ''), current_person_id());
  perform write_audit('pir.calendar', 'Allowed', format('Nonbusiness day %s (%s): %s', p_day, p_kind, trim(p_label)));
  return a;
end $$;
create or replace function pir_remove_nonbusiness_day(p_day date, p_reason text) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('pir.calendar', 'public_information_office');
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if nullif(trim(coalesce(p_reason, '')), '') is null then return refuse('pir.calendar', 'Say why the day is removed.'); end if;
  update pir_nonbusiness_days set removed_at = now(), removed_by = current_person_id(), removed_reason = trim(p_reason) where day = p_day and removed_at is null;
  if not found then return refuse('pir.calendar', 'That day is not entered.'); end if;
  perform write_audit('pir.calendar', 'Allowed', format('Nonbusiness day %s removed: %s', p_day, trim(p_reason)));
  return a;
end $$;

-- The legal administrator's reading of a rule for this district. It never changes what the rule says or its numbers:
-- it confirms the reading, or pauses the rule so that nothing is counted from it.
create or replace function pir_set_reading(p_rule text, p_decision text, p_note text default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare r pir_rules := _pir_rule(p_rule);
begin
  if current_person_id() is null or not _pir_is_legal_admin() then
    return refuse('pir.legal', 'Only the district''s legal counsel, named in Core under legal roles, confirms or pauses a reading.'); end if;
  if r.key is null then return refuse('pir.legal', 'No such rule.'); end if;
  if p_decision is null or p_decision not in ('confirmed', 'paused', 'unconfirmed') then return refuse('pir.legal', 'A reading is confirmed, paused, or set back to unconfirmed.'); end if;
  if p_decision = 'confirmed' and r.status <> 'VERIFIED' then return refuse('pir.legal', 'This rule was not read from the statute. There is no reading to confirm.'); end if;
  if p_decision = 'paused' and nullif(trim(coalesce(p_note, '')), '') is null then return refuse('pir.legal', 'Say why the rule is paused. The note is shown wherever its date would have been.'); end if;
  insert into pir_readings (rule_key, decision, note, by) values (p_rule, p_decision, nullif(trim(coalesce(p_note, '')), ''), current_person_id());
  perform write_audit('pir.legal', 'Allowed', format('%s (%s): %s', r.title, r.citation, p_decision));
  return jsonb_build_object('allowed', true);
end $$;

-- A request the law treats as withdrawn because the requestor did not answer in time. The rule's date must have passed with
-- nothing recorded, the rule must not be paused, and every condition the rule sets must be on record. A Manager records it;
-- nothing withdraws a request on its own.
create or replace function pir_withdraw_by_rule(p_id uuid, p_rule text, p_note text default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('pir.close', 'public_information_office'); r pir_requests; d jsonb; why text; unmet text;
        reason text := case p_rule when 'tx.pia.clarification' then 'Considered withdrawn: no answer to a request to clarify' when 'tx.pia.estimate_response' then 'Considered withdrawn: no answer to a cost estimate'
          when 'tx.pia.deposit' then 'Considered withdrawn: deposit not made' when 'tx.pia.programming_response' then 'Considered withdrawn: no answer to a programming statement'
          when 'tx.pia.pickup' then 'Considered withdrawn: not collected or not paid' end;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into r from pir_requests where id = p_id;
  if r.id is null then return refuse('pir.close', 'No such request.'); end if;
  if reason is null then return refuse('pir.close', 'That rule does not treat a request as withdrawn.'); end if;
  if r.status in ('Closed', 'Withdrawn') then return refuse('pir.close', format('%s is already %s.', r.tracking_no, lower(r.status))); end if;
  select e into d from jsonb_array_elements(_pir_deadlines(r)) e where e ->> 'key' = p_rule;
  if d is null then return refuse('pir.close', 'Nothing is recorded on this request that this rule counts from.'); end if;
  if d ->> 'state' <> 'passed' then
    return refuse('pir.close', case d ->> 'state' when 'met' then format('The requestor answered on %s.', to_char((d ->> 'met_on')::date, 'FMMonth FMDD, YYYY'))
      when 'open' then format('The requestor has until %s (%s).', to_char((d ->> 'due')::date, 'FMMonth FMDD, YYYY'), d ->> 'citation') else coalesce(d ->> 'why', 'No date is counted for this rule.') end); end if;
  select string_agg(c ->> 'text', '; ') into unmet from jsonb_array_elements(coalesce(d -> 'conditions', '[]')) c where c ->> 'ok' is distinct from 'true';
  if unmet is not null then return refuse('pir.close', format('The record does not show what the rule requires before a request is treated as withdrawn: %s. If counsel advises it is withdrawn, close it as "Other" with a note.', unmet)); end if;
  why := format('%s (%s). The date was %s.%s', reason, d ->> 'citation', to_char((d ->> 'due')::date, 'FMMonth FMDD, YYYY'), coalesce(' ' || nullif(trim(p_note), ''), ''));
  update pir_requests set status = 'Withdrawn', close_reason = reason, closed_at = now(), closed_by = current_person_id(), updated_at = now() where id = p_id;
  update tasks set status = 'Complete' where id = r.task and status <> 'Complete';
  perform _pir_log(p_id, 'Withdrawn', why, jsonb_build_object('was', r.status, 'rule', p_rule, 'due', d ->> 'due'));
  perform _publish('public_information.request.closed', jsonb_build_object('request', p_id, 'tracking_no', r.tracking_no, 'reason', reason), null);
  perform write_audit('pir.close', 'Allowed', format('%s: %s', r.tracking_no, reason));
  return a;
end $$;

-- The third business day after a postmark, for a mailed request whose receipt date cannot be established (552.301(a-1)).
create or replace function pir_postmark_received(p_postmark date) returns jsonb language sql stable security definer set search_path = public as $$
  select _pir_due('tx.pia.mail_receipt', p_postmark, null, null, null, _pir_today()) where _pir_can('pir.intake')
$$;

-- ------------------------------------------------------------------ the screens
create or replace function pir_legal() returns jsonb language sql stable security definer set search_path = public as $$
  with y as (select extract(year from _pir_today())::int y)
  select jsonb_build_object('allowed', true, 'today', _pir_today(), 'can_calendar', _pir_can('pir.calendar'), 'is_legal_admin', _pir_is_legal_admin(),
    'legal_admins', (select coalesce(jsonb_agg(jsonb_build_object('name', p.full_name, 'title', p.title, 'reference', h.reference) order by p.full_name), '[]')
                       from legal_role_holders h join people p on p.id = h.person_id where h.role = 'legal_counsel' and h.ended_at is null),
    'read', jsonb_build_object('on', (select max(read_on) from pir_rules), 'where', 'statutes.capitol.texas.gov', 'verified', (select count(*) from pir_rules where status = 'VERIFIED' and superseded_on is null),
        'counted', (select count(*) from pir_rules where counted and superseded_on is null), 'not_read', (select count(*) from pir_rules where status <> 'VERIFIED' and superseded_on is null)),
    'rules', (select jsonb_agg(jsonb_build_object('key', r.key, 'title', r.title, 'kind', r.kind, 'who', r.who, 'citation', r.citation, 'url', r.source_url, 'status', r.status, 'read_on', r.read_on,
          'in_force_since', r.in_force_since, 'amended_by', r.amended_by, 'says', r.says, 'note', r.note, 'counted', r.counted, 'count', r.params ->> 'count', 'unit', r.params ->> 'unit',
          'reading', coalesce(rd.decision, 'unconfirmed'), 'reading_note', rd.note, 'reading_by', p.full_name, 'reading_at', rd.at) order by r.sort)
        from pir_rules r left join lateral (select * from pir_readings x where x.rule_key = r.key order by x.at desc, x.id desc limit 1) rd on true left join people p on p.id = rd.by
       where r.superseded_on is null),
    'holidays', (select jsonb_agg(jsonb_build_object('day', d, 'name', h.name, 'class', h.class, 'citation', h.citation, 'weekend', extract(isodow from d) > 5) order by d)
        from pir_holidays h, y, lateral (select _pir_holiday_date(h, yy) d from unnest(array[y.y, y.y + 1]) yy) x),
    'days', (select coalesce(jsonb_agg(jsonb_build_object('day', n.day, 'kind', n.kind, 'label', n.label, 'reference', n.reference, 'by', p.full_name, 'sample', n.sample) order by n.day), '[]')
        from pir_nonbusiness_days n left join people p on p.id = n.entered_by, y where n.removed_at is null and extract(year from n.day) >= y.y - 1),
    'designated', (select jsonb_build_object('year', y.y, 'used', (select count(*) from pir_nonbusiness_days n where n.kind = 'designated' and n.removed_at is null and extract(year from n.day) = y.y),
        'max', ((_pir_rule('tx.pia.designated_day')).params ->> 'max_per_year')::int) from y),
    'open_requests', (select count(*) from pir_requests where status in ('Received', 'In progress', 'Awaiting requestor')))
   where _pir_can_view()
$$;

create or replace function pir_overview() returns jsonb language sql stable security definer set search_path = public as $$
  with t as (select _pir_today() d, coalesce((_setting('pir_due_soon_days') #>> '{}')::int, 3) soon),
       o as (select r.*, (select d from t) - (r.received_at at time zone _pir_tz())::date age, _pir_tenth(r) tenth from pir_requests r where r.status in ('Received', 'In progress', 'Awaiting requestor'))
  select jsonb_build_object('allowed', true, 'can_intake', _pir_can('pir.intake'), 'today', (select d from t), 'soon_days', (select soon from t),
    'deadlines', 'Dates are counted from the rules on the Legal screen, each read from Government Code chapter 552 on the day shown there. They are not legal advice. A date the district''s counsel has not confirmed says so.',
    'counts', jsonb_build_object('open', (select count(*) from o), 'received', (select count(*) from o where status = 'Received'), 'in_progress', (select count(*) from o where status = 'In progress'),
        'awaiting_requestor', (select count(*) from o where status = 'Awaiting requestor'),
        'new_this_month', (select count(*) from pir_requests r, t where date_trunc('month', r.received_at at time zone _pir_tz()) = date_trunc('month', t.d::timestamp)),
        'closed_this_month', (select count(*) from pir_requests r, t where r.status in ('Closed', 'Withdrawn') and date_trunc('month', r.closed_at at time zone _pir_tz()) = date_trunc('month', t.d::timestamp)),
        'no_coordinator', (select count(*) from o where coordinator is null), 'no_original', (select count(*) from o where original_document is null and channel <> 'Email'),
        'tenth_passed', (select count(*) from o where tenth ->> 'state' = 'passed'),
        'tenth_soon', (select count(*) from o, t where tenth ->> 'state' = 'open' and (tenth ->> 'left')::int <= t.soon),
        'tenth_not_counted', (select count(*) from o where tenth ->> 'state' = 'not counted')),
    -- how long each open request has been with the district, in calendar days: a fact, not a deadline
    'ages', (select jsonb_build_object('d0_3', count(*) filter (where age <= 3), 'd4_7', count(*) filter (where age between 4 and 7), 'd8_14', count(*) filter (where age between 8 and 14), 'd15', count(*) filter (where age >= 15)) from o),
    'oldest', (select coalesce(jsonb_agg(jsonb_build_object('id', x.id, 'tracking_no', x.tracking_no, 'age', x.age, 'status', x.status, 'summary', coalesce(x.summary, left(regexp_replace(x.request_text, '\s+', ' ', 'g'), 110)),
                 'coordinator', p.full_name, 'sample', x.sample, 'tenth', x.tenth - 'says' - 'note') order by coalesce((x.tenth ->> 'due')::date, (x.received_at at time zone _pir_tz())::date), x.tracking_no), '[]')
               from (select * from o order by coalesce((tenth ->> 'due')::date, (received_at at time zone _pir_tz())::date), tracking_no limit 8) x left join people p on p.id = x.coordinator),
    'by_channel', (select coalesce(jsonb_agg(jsonb_build_object('channel', c, 'n', n) order by n desc, c), '[]') from (select channel c, count(*) n from pir_requests r, t where r.received_at > t.d - 365 group by 1) x),
    'by_category', (select coalesce(jsonb_agg(jsonb_build_object('category', c, 'n', n) order by n desc, c), '[]') from (select coalesce(category, 'Not categorized') c, count(*) n from pir_requests r, t where r.received_at > t.d - 365 group by 1) x),
    'recent', (select coalesce(jsonb_agg(jsonb_build_object('at', e.at, 'kind', e.kind, 'detail', left(e.detail, 160), 'request', e.request, 'tracking_no', r.tracking_no, 'by', p.full_name) order by e.at desc, e.id desc), '[]')
                 from (select * from pir_events order by at desc, id desc limit 12) e join pir_requests r on r.id = e.request left join people p on p.id = e.by))
   where _pir_can_view()
$$;

create or replace function pir_request_list(p_status text default 'open', p_search text default null) returns jsonb language sql stable security definer set search_path = public as $$
  with t as (select coalesce((_setting('pir_due_soon_days') #>> '{}')::int, 3) soon),
       rs as (select r.*, _pir_tenth(r) tenth from pir_requests r
               where case coalesce(p_status, 'open') when 'open' then r.status in ('Received', 'In progress', 'Awaiting requestor') when 'closed' then r.status in ('Closed', 'Withdrawn') when 'all' then true
                          when 'passed' then r.status in ('Received', 'In progress', 'Awaiting requestor') when 'soon' then r.status in ('Received', 'In progress', 'Awaiting requestor') else r.status = p_status end
                 and (nullif(trim(coalesce(p_search, '')), '') is null or r.tracking_no ilike '%' || trim(p_search) || '%' or r.request_text ilike '%' || trim(p_search) || '%'
                      or coalesce(r.requestor_name, '') ilike '%' || trim(p_search) || '%' or coalesce(r.summary, '') ilike '%' || trim(p_search) || '%'))
  select jsonb_build_object('allowed', true, 'can_intake', _pir_can('pir.intake'), 'today', _pir_today(), 'status', p_status, 'soon_days', (select soon from t),
    'people', (select coalesce(jsonb_agg(jsonb_build_object('id', p.id, 'name', p.full_name) order by p.full_name), '[]') from people p where p.active and p.level between 1 and 5
                  and exists (select 1 from role_assignments ra where ra.person_id = p.id and ra.department_id = 'public_information_office')),
    'requests', (select coalesce(jsonb_agg(jsonb_build_object('id', r.id, 'tracking_no', r.tracking_no, 'received_at', r.received_at, 'age', _pir_today() - (r.received_at at time zone _pir_tz())::date,
        'channel', r.channel, 'requestor', coalesce(r.requestor_name, 'No name given'), 'organization', r.requestor_organization, 'status', r.status, 'close_reason', r.close_reason, 'category', r.category,
        'summary', coalesce(r.summary, left(regexp_replace(r.request_text, '\s+', ' ', 'g'), 140)), 'coordinator', p.full_name, 'has_original', r.original_document is not null, 'sample', r.sample,
        'tenth', r.tenth - 'says' - 'note')
        order by (r.status in ('Closed', 'Withdrawn')), case when r.status in ('Closed', 'Withdrawn') then null else coalesce((r.tenth ->> 'due')::date, (r.received_at at time zone _pir_tz())::date) end, r.received_at desc), '[]')
      from rs r left join people p on p.id = r.coordinator, t
     where case p_status when 'passed' then r.tenth ->> 'state' = 'passed' when 'soon' then r.tenth ->> 'state' = 'open' and (r.tenth ->> 'left')::int <= t.soon else true end))
   where _pir_can_view()
$$;

create or replace function pir_request(p_id uuid) returns jsonb language sql stable security definer set search_path = public as $$
  select coalesce((select jsonb_build_object('allowed', true, 'can_intake', _pir_can('pir.intake'), 'can_manage', _pir_can('pir.manage'), 'can_close', _pir_can('pir.close'),
      'id', r.id, 'tracking_no', r.tracking_no, 'status', r.status, 'close_reason', r.close_reason, 'closed_at', r.closed_at,
      'request_text', r.request_text, 'received_at', r.received_at, 'channel', r.channel, 'fingerprint', r.original_sha256, 'late_entry_reason', r.late_entry_reason,
      'age', _pir_today() - (r.received_at at time zone _pir_tz())::date, 'today', _pir_today(),
      'original', (select jsonb_build_object('id', d.id, 'title', d.title, 'sha256', d.sha256) from documents d where d.id = r.original_document),
      'requestor', jsonb_build_object('name', r.requestor_name, 'email', r.requestor_email, 'phone', r.requestor_phone, 'address', r.requestor_address, 'organization', r.requestor_organization),
      'date_from', r.date_from, 'date_to', r.date_to, 'delivery', r.delivery, 'category', r.category, 'summary', r.summary,
      'coordinator', r.coordinator, 'coordinator_name', cp.full_name, 'entered_by', ep.full_name, 'entered_at', r.created_at, 'sample', r.sample,
      'task', (select jsonb_build_object('id', t.id, 'status', t.status, 'assignees', (select coalesce(jsonb_agg(p.full_name order by p.full_name), '[]') from task_assignments x join people p on p.id = x.assignee where x.task_id = t.id)) from tasks t where t.id = r.task),
      'hold', (select jsonb_build_object('hold_no', h.hold_no, 'status', h.status, 'reason', h.reason) from legal_holds h where h.source_task = r.task order by h.hold_no limit 1),
      'people', (select coalesce(jsonb_agg(jsonb_build_object('id', p.id, 'name', p.full_name) order by p.full_name), '[]') from people p where p.active and p.level between 1 and 5
                    and exists (select 1 from role_assignments ra where ra.person_id = p.id and ra.department_id = 'public_information_office')),
      'start', _pir_start(r), 'dates', _pir_deadlines(r),
      'clock_kinds', (select jsonb_agg(jsonb_build_object('kind', k.kind, 'says', k.says, 'fields', k.fields, 'citation', ru.citation) order by k.sort)
                        from pir_clock_kinds k left join pir_rules ru on ru.key = k.rule_key and ru.superseded_on is null),
      'history', (select coalesce(jsonb_agg(jsonb_build_object('id', e.id, 'at', e.at, 'kind', e.kind, 'detail', e.detail, 'by', p.full_name, 'on', e.data ->> 'on',
            'dated', e.kind in (select kind from pir_clock_kinds),
            'corrected', exists (select 1 from pir_events v where v.request = r.id and v.kind = 'Entry corrected' and (v.data ->> 'voids')::bigint = e.id)) order by e.at desc, e.id desc), '[]')
          from pir_events e left join people p on p.id = e.by where e.request = r.id))
    from pir_requests r left join people cp on cp.id = r.coordinator left join people ep on ep.id = r.entered_by where r.id = p_id),
    jsonb_build_object('allowed', false, 'reason', 'No such request.'))
   where _pir_can_view()
$$;

grant execute on function pir_record_event(uuid, text, date, jsonb, text), pir_correct_event(bigint, text), pir_save_nonbusiness_day(date, text, text, text), pir_remove_nonbusiness_day(date, text),
  pir_set_reading(text, text, text), pir_withdraw_by_rule(uuid, text, text), pir_postmark_received(date), pir_legal() to authenticated;
select _hand_functions_to_app();
