-- Public Information Stack, phase 3: the Texas rules, the business-day calendar, and dates counted from them.
-- Work order docs/work-orders/2026-12-06-public-information.md (row 3); design docs/design/public-information.md;
-- decisions D2 (verified or not counted), D3 (code holds no day counts), P2 (the legal administrator is the holder of
-- the legal counsel role) and P8 (counsel confirms the readings) in docs/decisions/0007-public-information.md.
--
-- What was read, and when. Government Code chapter 552, subchapters D to K and section 552.0031, and section 662.003,
-- were read at statutes.capitol.texas.gov on 2026-12-07 (the site said it was current through the 89th Legislature,
-- 2nd Called Session, 2025). Every rule states only what that text says, with its subsection. Nothing here comes
-- from a summary, a handbook or memory. What was not read is listed as UNVERIFIED and counts nothing:
-- subchapters B and C (the exceptions), the Attorney General's cost rules, and all case law.
--
-- How it is used.
--   * The rules are in the legal baseline (TX-2026.12.0, migration 0176): one rule per row, with its citation, the day
--     it was read, the day its section last changed, and its numbers. pir_rules is a view of them. No function in this
--     file contains a day count. A function reads the row.
--   * A date is counted only when the rule is VERIFIED, the district's legal administrator has not paused it, and the
--     request is not older than the section's last amendment (the earlier wording was not read).
--   * A business day is what section 552.0031 says: not a weekend, not a holiday in section 662.003(a) or (b), and not a
--     day the district has entered under subsections (c), (e) or (f).
--   * Nothing is decided here. A date is shown; a person records what was done; a person closes or withdraws a request.
--   * This is not legal advice. The district's counsel confirms each reading (P8) before the district relies on it.

-- ------------------------------------------------------------------ the rules: the legal baseline, read as a register
-- The rules are baseline rules (legal_rules), published with the Texas baseline TX-2026.12.0 in migration 0176 from
-- docs/knowledge-base/legal-governance/data/pia_procedures.py. A rule that states a procedure carries a `procedure`
-- object: its key, its count and unit, the day its section last changed. This view is that part of the district's
-- current baseline in the shape the functions below read. There is one register, the baseline; nothing is copied.
-- A district on another state's baseline sees no rows here, and nothing is counted for it.
create view pir_rules with (security_invoker = true) as
select r.data #>> '{procedure,key}' as key, r.rule_id, r.rule_name as title, r.data #>> '{procedure,kind}' as kind, r.data #>> '{procedure,who}' as who,
       case when r.verification_status = 'VERIFIED' then r.citation end as citation,
       case when r.verification_status = 'VERIFIED' then r.data #>> '{procedure,url}' end as source_url,
       r.verification_status as status,
       case when r.verification_status = 'VERIFIED' then (r.data ->> 'last_verified_date')::date end as read_on,
       (r.data #>> '{procedure,in_force_since}')::date as in_force_since,   -- the effective date of the last amendment the section's history shows
       r.data #>> '{procedure,amended_by}' as amended_by, r.superseded_date as superseded_on,
       r.data ->> 'description' as says, r.data #>> '{procedure,note}' as note,
       coalesce(r.data #> '{procedure,params}', '{}'::jsonb) as params,     -- count, unit (business_day or calendar_day), from, wording; never in code
       coalesce((r.data #>> '{procedure,counted}')::boolean, false) as counted,   -- whether K12 Stack computes a date from it
       (r.data #>> '{procedure,sort}')::int as sort
  from legal_rules r
 where r.baseline_version = current_legal_baseline() and r.data ? 'procedure';
revoke all on pir_rules from public, anon;
grant select on pir_rules to authenticated, k12_app;

-- The holidays section 662.003 names, each as the section gives it (universal: global, written by migrations).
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
alter table pir_holidays enable row level security;
alter table pir_clock_kinds enable row level security;
create policy read_all on pir_holidays for select to authenticated using (true);
create policy read_all on pir_clock_kinds for select to authenticated using (true);
grant select on pir_holidays, pir_clock_kinds to authenticated;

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
  select * from pir_rules where key = p_key and superseded_on is null limit 1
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
