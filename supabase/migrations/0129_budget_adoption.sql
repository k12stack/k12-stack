-- 0129 BF-18: adopting the budget.
--
-- Source: Tex. Educ. Code ch. 44, supplied 2026-12-02 (docs/knowledge-base/business-finance-sources/TEC-44/SOURCE.md).
-- The steps and the one date this checks come from the statute. The SBOE dates for preparing and filing the budget,
-- and the Comptroller's notice form, are not in that file: UNVERIFIED — LEGAL REVIEW REQUIRED, and nothing is computed
-- from them.
--
--   propose_budget(working)        the open working version becomes the proposed budget (§ 44.002); the working
--                                  version is locked
--   record_budget_notice(...)      the meeting, the newspaper notice (§ 44.004(b)) and the posted summary (§ 44.0041)
--   adopt_budget(v, on, action)    the board's adoption (§ 44.004(f), (g), (j)): the version is locked as Adopted, the
--                                  adopted budget is written as a document, hashed, filed and sealed (principle 4), and
--                                  its lines become budget_lines for that fiscal year
--   record_adopted_budget_step     posted on the website (§ 44.0051) and filed with TEA (§ 44.005)
--   budget_adoption_steps(v)       the checklist, each step with its law, whether it is done, and what is wrong
--
-- A locked version cannot change, at the database: a trigger refuses any change to its lines, and an adopted version
-- cannot be reopened. Changes after adoption are amendments (§ 44.006, BF-19).

create table budget_adoptions (
  version             text not null,
  fiscal_year         int not null,
  meeting_at          timestamptz,
  meeting_place       text,
  notice_published_on date,
  notice_newspaper    text,
  summary_posted_on   date,
  summary_where       text,
  tax_rate_first      boolean not null default false,   -- § 44.004(j): the district adopted its tax rate first
  tax_rate_adopted_on date,
  adopted_on          date,
  board_action        text,
  adopted_recorded_by uuid references people(id),
  document            uuid references documents(id),
  document_sha256     text check (document_sha256 ~ '^[0-9a-f]{64}$'),
  document_text       text,
  posted_on           date,
  posted_where        text,
  filed_on            date,
  updated_by          uuid references people(id),
  updated_at          timestamptz not null default now()
);
select _org_table('budget_adoptions');
select _legal_hold_guard_on('budget_adoptions');
alter table budget_adoptions add primary key (org_id, version);
alter table budget_adoptions add foreign key (org_id, version) references budget_versions (org_id, id);
create unique index budget_adoptions_one_per_year on budget_adoptions (org_id, fiscal_year) where adopted_on is not null;
create policy budget_adoptions_staff on budget_adoptions for select to authenticated using ((select coalesce(current_level(), 0)) between 1 and 5);

create unique index budget_versions_one_proposed on budget_versions (org_id, fiscal_year) where kind = 'Proposed' and status = 'Open';

insert into authority_rules (action, role_min, note, org_id)
select 'finance.budget.adopt', 'Director', 'Accounts Payable: record the board''s adoption of the budget (Tex. Educ. Code § 44.004(f))', o.id
  from organizations o where not exists (select 1 from authority_rules r where r.org_id = o.id and r.action = 'finance.budget.adopt');

-- A locked version's lines never change. This holds for every writer, including finance and direct SQL.
create or replace function _budget_version_lines_locked() returns trigger
language plpgsql security definer set search_path = public as $$
declare v text := coalesce(new.version, old.version); st text;
begin
  if current_setting('k12.cloning', true) = 'on' then return coalesce(new, old); end if;
  select status into st from budget_versions where id = v and org_id = coalesce(new.org_id, old.org_id);
  if st = 'Locked' then
    raise exception 'Budget version % is locked. Its lines cannot change.', v using errcode = 'check_violation', hint = 'locked';
  end if;
  return coalesce(new, old);
end $$;
create trigger budget_version_lines_locked before insert or update or delete on budget_version_lines
  for each row execute function _budget_version_lines_locked();

-- An adopted version stays adopted and locked.
create or replace function _budget_version_adopted_stays() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if current_setting('k12.cloning', true) = 'on' then return new; end if;
  if old.kind = 'Adopted' and (new.kind, new.status, new.fiscal_year) is distinct from (old.kind, old.status, old.fiscal_year) then
    raise exception 'Budget version % was adopted by the board. It cannot be reopened; change it by amendment.', old.id
      using errcode = 'check_violation', hint = 'adopted';
  end if;
  if old.status = 'Locked' and new.status = 'Open' then
    raise exception 'Budget version % is locked. Start a new version from it instead.', old.id using errcode = 'check_violation', hint = 'locked';
  end if;
  return new;
end $$;
create trigger budget_versions_adopted_stays before update on budget_versions
  for each row execute function _budget_version_adopted_stays();

-- The meeting's calendar day where the district is, not in UTC.
create or replace function _district_day(p_at timestamptz)
returns date language sql stable security definer set search_path = public as $$
  select (p_at at time zone coalesce((select value #>> '{}' from settings where key = 'district_timezone'), 'America/Chicago'))::date
$$;

-- Step 1: the working version becomes the proposed budget.
create or replace function propose_budget(p_version text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; v budget_versions; pid text;
begin
  a := authorize('finance.budget.prepare', dept_for('accounts_payable'));
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into v from budget_versions where id = p_version;
  if not found then return jsonb_build_object('allowed', false, 'reason', format('There is no budget version %s. Check it on Next year''s budget.', p_version)); end if;
  if v.kind <> 'Working' or v.status <> 'Open' then
    return jsonb_build_object('allowed', false, 'reason', format('%s is %s and %s. Only an open working version can become the proposed budget.', v.id, lower(v.kind), lower(v.status)));
  end if;
  if exists (select 1 from budget_versions where fiscal_year = v.fiscal_year and kind in ('Proposed', 'Adopted') and (status = 'Open' or kind = 'Adopted')) then
    return jsonb_build_object('allowed', false, 'reason', format('Fiscal year %s already has a proposed or adopted budget. Work in that one.', v.fiscal_year));
  end if;
  if not exists (select 1 from budget_version_lines where version = v.id) then
    return jsonb_build_object('allowed', false, 'reason', format('%s has no lines. Add the lines the district needs first.', v.id));
  end if;
  insert into budget_versions (fiscal_year, kind, built_from, source, created_by, note)
    values (v.fiscal_year, 'Proposed', 'version', v.id, current_person_id(),
            format('The proposed budget, from %s (Tex. Educ. Code § 44.002).', v.id))
    returning id into pid;
  insert into budget_version_lines (version, account, organization, amount, justification, requested_by, requested_at)
    select pid, account, organization, amount, justification, requested_by, requested_at from budget_version_lines where version = v.id;
  update budget_versions set status = 'Locked' where id = v.id;
  insert into budget_adoptions (version, fiscal_year, updated_by) values (pid, v.fiscal_year, current_person_id());
  perform write_audit('finance.budget.prepare', 'Allowed', format('%s proposed from %s for %s', pid, v.id, v.fiscal_year));
  return a || jsonb_build_object('id', pid, 'from', v.id);
end $$;

-- Steps 2 to 4: the meeting, the newspaper notice and the posted summary. Recorded as they happened; whether they
-- meet the statute is shown in budget_adoption_steps and checked again at adoption.
create or replace function record_budget_notice(p_version text, p_meeting_at timestamptz, p_meeting_place text,
  p_published_on date, p_newspaper text, p_summary_posted_on date default null, p_summary_where text default null,
  p_tax_rate_first boolean default false, p_tax_rate_adopted_on date default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; v budget_versions; days int; warn text[] := '{}';
begin
  a := authorize('finance.budget.prepare', dept_for('accounts_payable'));
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into v from budget_versions where id = p_version;
  if not found or v.kind <> 'Proposed' or v.status <> 'Open' then
    return jsonb_build_object('allowed', false, 'reason', format('%s is not an open proposed budget. Propose the working version first.', p_version));
  end if;
  if p_meeting_at is null or coalesce(trim(p_meeting_place), '') = '' or p_published_on is null or coalesce(trim(p_newspaper), '') = '' then
    return jsonb_build_object('allowed', false, 'reason', 'Something is missing. Enter the meeting date and place, the date the notice ran, and the newspaper.');
  end if;
  days := _district_day(p_meeting_at) - p_published_on;
  if days > 30 or days < 10 then
    warn := warn || format('The notice ran %s days before the meeting. Tex. Educ. Code § 44.004(b) requires 10 to 30 days. The budget cannot be adopted at this meeting; set a new meeting date or publish again.', days);
  end if;
  if p_summary_posted_on is not null and p_summary_posted_on <> p_published_on then
    warn := warn || 'The summary was posted on a different day from the notice. Tex. Educ. Code § 44.0041 asks for it concurrently; what that allows is UNVERIFIED — LEGAL REVIEW REQUIRED.';
  end if;
  if p_tax_rate_first and p_tax_rate_adopted_on is null then
    return jsonb_build_object('allowed', false, 'reason', 'Enter the date the tax rate was adopted, if the district adopted it first (Tex. Educ. Code § 44.004(j)).');
  end if;
  update budget_adoptions set meeting_at = p_meeting_at, meeting_place = trim(p_meeting_place), notice_published_on = p_published_on,
         notice_newspaper = trim(p_newspaper), summary_posted_on = p_summary_posted_on, summary_where = nullif(trim(p_summary_where), ''),
         tax_rate_first = coalesce(p_tax_rate_first, false), tax_rate_adopted_on = p_tax_rate_adopted_on,
         updated_by = current_person_id(), updated_at = now()
   where version = p_version;
  perform write_audit('finance.budget.prepare', 'Allowed', format('%s: meeting %s, notice %s in %s', p_version, p_meeting_at, p_published_on, trim(p_newspaper)));
  return a || jsonb_build_object('version', p_version, 'days_before', days, 'warnings', to_jsonb(warn));
end $$;

-- The adopted budget as a document: plain text, one line per account, so anyone can hash it again and compare.
create or replace function _adopted_budget_text(p_version text, p_adopted_on date, p_board_action text)
returns text language sql stable security definer set search_path = public as $$
  select concat_ws(E'\n',
    'Adopted budget',
    'District: ' || (select name from organizations where id = v.org_id),
    'Fiscal year: ' || v.fiscal_year,
    'Version: ' || v.id,
    'Adopted on: ' || to_char(p_adopted_on, 'YYYY-MM-DD'),
    'Board action: ' || p_board_action,
    'Law: Tex. Educ. Code § 44.004(f)',
    '',
    'account,organization,amount',
    (select string_agg(format('%s,%s,%s', r.key, coalesce(l.organization, ''), to_char(l.amount, 'FM999999999990.00')), E'\n' order by r.key)
       from budget_version_lines l join records r on r.id = l.account where l.version = v.id),
    '',
    'Total: ' || (select to_char(coalesce(sum(amount), 0), 'FM999999999990.00') from budget_version_lines where version = v.id)) || E'\n'
  from budget_versions v where v.id = p_version
$$;

-- Step 5: the board adopts.
create or replace function adopt_budget(p_version text, p_adopted_on date, p_board_action text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; v budget_versions; ad budget_adoptions; me uuid := current_person_id(); doc text; sha text; f jsonb; did uuid; n int; tot numeric;
begin
  a := authorize('finance.budget.adopt', dept_for('accounts_payable'));
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into v from budget_versions where id = p_version;
  if not found or v.kind <> 'Proposed' or v.status <> 'Open' then
    return jsonb_build_object('allowed', false, 'reason', format('%s is not an open proposed budget. Only the proposed budget can be adopted.', p_version));
  end if;
  select * into ad from budget_adoptions where version = p_version;
  if coalesce(trim(p_board_action), '') = '' or p_adopted_on is null then
    return jsonb_build_object('allowed', false, 'reason', 'The adoption date or the board action is missing. Enter both; the board action is usually the minutes item.');
  end if;
  if ad.meeting_at is null or ad.notice_published_on is null then
    return refuse('finance.budget.adopt', 'Record the meeting and the newspaper notice first. The board adopts the budget at a meeting called and noticed for it (Tex. Educ. Code § 44.004(a), (b), (f)).', p_version);
  end if;
  if (_district_day(ad.meeting_at) - ad.notice_published_on) not between 10 and 30 then
    return refuse('finance.budget.adopt', format('The notice ran %s days before the meeting. Tex. Educ. Code § 44.004(b) requires 10 to 30 days, and a property owner may enjoin tax collection when it is not met (§ 44.004(e)). Notice a new meeting and record it.',
      _district_day(ad.meeting_at) - ad.notice_published_on), p_version);
  end if;
  if ad.summary_posted_on is null then
    return refuse('finance.budget.adopt', 'Record when the summary of the proposed budget was posted. Tex. Educ. Code § 44.0041 requires it with the notice.', p_version);
  end if;
  if p_adopted_on > current_date then
    return jsonb_build_object('allowed', false, 'reason', 'The adoption date is in the future. Record the adoption after the board votes.');
  end if;
  if p_adopted_on < _district_day(ad.meeting_at) then
    return refuse('finance.budget.adopt', format('The adoption date is before the meeting on %s. The board adopts the budget at that meeting (Tex. Educ. Code § 44.004(f)).', to_char(_district_day(ad.meeting_at), 'FMMonth FMDD, YYYY')), p_version);
  end if;
  if ad.tax_rate_first then
    if _district_day(ad.meeting_at) <= ad.tax_rate_adopted_on then
      return refuse('finance.budget.adopt', 'The district adopted its tax rate first, so the budget needs its own noticed meeting after that date (Tex. Educ. Code § 44.004(j)). Record that meeting.', p_version);
    end if;
  elsif ad.tax_rate_adopted_on is not null and ad.tax_rate_adopted_on < p_adopted_on then
    return refuse('finance.budget.adopt', 'The tax rate was adopted before the budget. Tex. Educ. Code § 44.004(g) requires the budget first, unless the district elected to adopt the rate first under § 44.004(j). If it did, record that.', p_version);
  end if;
  if exists (select 1 from budget_lines where fiscal_year = v.fiscal_year) then
    return refuse('finance.budget.adopt', format('Fiscal year %s already has an adopted budget. A change to it is an amendment (Tex. Educ. Code § 44.006).', v.fiscal_year), p_version);
  end if;
  if exists (select 1 from budget_version_lines where version = v.id and amount < 0) then
    return jsonb_build_object('allowed', false, 'reason', 'A line is below zero. Correct it before adoption.');
  end if;

  -- The document: written, hashed, filed once, and sealed with the adoption.
  doc := _adopted_budget_text(v.id, p_adopted_on, trim(p_board_action));
  sha := encode(sha256(convert_to(doc, 'UTF8')), 'hex');
  f := file_document(format('Adopted budget, fiscal year %s (%s)', v.fiscal_year, v.id), 'adopted_budget', sha, null,
                     jsonb_build_array(jsonb_build_object('kind', 'budget_version', 'id', v.id)));
  if not coalesce((f ->> 'allowed')::boolean, false) then return f; end if;
  did := (f ->> 'id')::uuid;
  insert into approval_documents (record_kind, record_id, step, document, sha256, approved_by)
    values ('budget_version', v.id, 'adopted', did, sha, me) on conflict do nothing;

  update budget_versions set kind = 'Adopted', status = 'Locked',
         note = format('Adopted by the board on %s (%s).', to_char(p_adopted_on, 'YYYY-MM-DD'), trim(p_board_action))
   where id = v.id;
  insert into budget_lines (account, fiscal_year, amount, is_grant)
    select l.account, v.fiscal_year, l.amount,
           coalesce((select b.is_grant from budget_lines b where b.account = l.account and b.fiscal_year = v.fiscal_year - 1), false)
      from budget_version_lines l where l.version = v.id;
  get diagnostics n = row_count;
  select coalesce(sum(amount), 0) into tot from budget_version_lines where version = v.id;
  update budget_adoptions set adopted_on = p_adopted_on, board_action = trim(p_board_action), adopted_recorded_by = me,
         document = did, document_sha256 = sha, document_text = doc, updated_by = me, updated_at = now()
   where version = v.id;
  perform _publish('finance.budget.adopted', jsonb_build_object('version', v.id, 'fiscal_year', v.fiscal_year, 'total', tot,
    'board_action', trim(p_board_action), 'adopted_on', p_adopted_on, 'sha256', sha), null);
  perform write_audit('finance.budget.adopt', 'Allowed', format('%s adopted for %s on %s (%s): %s lines, %s, sha256 %s',
    v.id, v.fiscal_year, p_adopted_on, trim(p_board_action), n, tot, sha));
  return a || jsonb_build_object('version', v.id, 'fiscal_year', v.fiscal_year, 'lines', n, 'total', tot, 'document', did, 'sha256', sha,
    'keep_posted_until', (p_adopted_on + interval '3 years')::date);
end $$;

-- Steps 6 and 7, after adoption: posted on the website (§ 44.0051) and filed with TEA (§ 44.005).
create or replace function record_adopted_budget_step(p_version text, p_step text, p_on date, p_where text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; ad budget_adoptions;
begin
  a := authorize('finance.budget.prepare', dept_for('accounts_payable'));
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into ad from budget_adoptions where version = p_version;
  if not found or ad.adopted_on is null then
    return jsonb_build_object('allowed', false, 'reason', format('%s has not been adopted. Record the adoption first.', p_version));
  end if;
  if p_on is null or p_on < ad.adopted_on or p_on > current_date then
    return jsonb_build_object('allowed', false, 'reason', format('The date is before the adoption on %s, or in the future. Enter the day it actually happened.', to_char(ad.adopted_on, 'FMMonth FMDD, YYYY')));
  end if;
  if p_step = 'posted' then
    if coalesce(trim(p_where), '') = '' then
      return jsonb_build_object('allowed', false, 'reason', 'The web address is missing. Enter where the adopted budget is posted.');
    end if;
    update budget_adoptions set posted_on = p_on, posted_where = trim(p_where), updated_by = current_person_id(), updated_at = now() where version = p_version;
  elsif p_step = 'filed' then
    update budget_adoptions set filed_on = p_on, updated_by = current_person_id(), updated_at = now() where version = p_version;
  else
    return jsonb_build_object('allowed', false, 'reason', 'That is not a step recorded here. Choose posted or filed.');
  end if;
  perform write_audit('finance.budget.prepare', 'Allowed', format('%s %s on %s %s', p_version, p_step, p_on, coalesce(trim(p_where), '')));
  return a || jsonb_build_object('version', p_version, 'step', p_step, 'on', p_on);
end $$;

-- The checklist. Runs as the caller; staff read budget_adoptions.
create or replace function budget_adoption_steps(p_version text)
returns table (step int, name text, law text, done boolean, on_date date, detail text, problem text, note text)
language sql stable set search_path = public as $$
  with tz as (select coalesce((select value #>> '{}' from settings where key = 'district_timezone'), 'America/Chicago') as z),
       v as (select * from budget_versions where id = p_version),
       ad as (select * from budget_adoptions where version = p_version),
       d as (select (select (meeting_at at time zone (select z from tz))::date from ad) - (select notice_published_on from ad) as days)
  select 1, 'Proposed budget prepared', 'Tex. Educ. Code § 44.002', exists (select 1 from v where kind in ('Proposed', 'Adopted')),
         (select created_at::date from v), (select note from v), null::text,
         'The SBOE date for this step is not in the supplied law: UNVERIFIED — LEGAL REVIEW REQUIRED.'::text
  union all
  select 2, 'Notice published 10 to 30 days before the meeting', 'Tex. Educ. Code § 44.004(b)',
         coalesce((select days between 10 and 30 from d), false), (select notice_published_on from ad),
         (select format('%s, %s days before the meeting', notice_newspaper, (select days from d)) from ad where notice_published_on is not null),
         case when (select days from d) not between 10 and 30 then format('%s days before the meeting. The law requires 10 to 30.', (select days from d)) end,
         'The notice''s wording and format are the Comptroller''s (§ 44.004(d)). This records that it ran, not what it said.'
  union all
  select 3, 'Summary of the proposed budget posted', 'Tex. Educ. Code § 44.0041',
         coalesce((select summary_posted_on is not null from ad), false), (select summary_posted_on from ad), (select summary_where from ad),
         (select 'Posted on a different day from the notice. What "concurrently" allows is UNVERIFIED — LEGAL REVIEW REQUIRED.'
            from ad where summary_posted_on is not null and summary_posted_on <> notice_published_on), null
  union all
  select 4, 'Public meeting to discuss and adopt', 'Tex. Educ. Code § 44.004(a), (f)',
         coalesce((select meeting_at is not null and (meeting_at <= now() or adopted_on is not null) from ad), false), (select (meeting_at at time zone (select z from tz))::date from ad),
         (select format('%s, %s', to_char(meeting_at at time zone (select z from tz), 'FMHH12:MI AM'), meeting_place) from ad where meeting_at is not null), null, null
  union all
  select 5, 'Adopted by the board', 'Tex. Educ. Code § 44.004(f), (g)',
         coalesce((select adopted_on is not null from ad), false), (select adopted_on from ad),
         (select format('%s. Document hash %s', board_action, document_sha256) from ad where adopted_on is not null),
         (select 'The tax rate was adopted before the budget, and the district did not elect to adopt it first (§ 44.004(g), (j)).'
            from ad where not tax_rate_first and tax_rate_adopted_on < coalesce(adopted_on, current_date)), null
  union all
  select 6, 'Adopted budget posted on the website', 'Tex. Educ. Code § 44.0051',
         coalesce((select posted_on is not null from ad), false), (select posted_on from ad),
         (select format('%s. Keep it posted until %s.', coalesce(posted_where, 'Not posted yet'), to_char((adopted_on + interval '3 years')::date, 'FMMonth FMDD, YYYY'))
            from ad where adopted_on is not null), null, null
  union all
  select 7, 'Filed with TEA', 'Tex. Educ. Code § 44.005',
         coalesce((select filed_on is not null from ad), false), (select filed_on from ad), null, null,
         'The SBOE date for filing is not in the supplied law: UNVERIFIED — LEGAL REVIEW REQUIRED.'::text
  order by 1
$$;
grant execute on function budget_adoption_steps(text) to authenticated;

select _hand_functions_to_app();
