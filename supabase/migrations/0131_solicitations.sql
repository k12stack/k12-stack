-- 0131 BF-13: quotes, bids and proposals.
--
-- Source: Tex. Educ. Code § 44.031, supplied 2026-12-02 (docs/knowledge-base/business-finance-sources/TEC-44/SOURCE.md).
-- Read: (a) the methods and the $100,000 aggregate threshold (already in use since 0085), (b) what the district
-- considers in an award, (g) the newspaper notice, once a week for at least two weeks before the deadline, (j) sole
-- source. Not supplied: Gov't Code ch. 2269 and the district's CH(LOCAL) (V-09), and 2 C.F.R. part 200 (V-12).
-- So, as the work order says, no step is enforced: the district chooses the method in its own words, and the
-- statute's timing and award factors are shown as checks a person reads, not gates.
--
--   solicitations                   one procurement: method (free text), what it is for, the held requisition it
--                                   answers, timeline (notices, due, opened), award, board action, the contract
--   solicitation_responses          each vendor's response: amount, when it came in
--   solicitation_scores             each evaluator's score of a response, by criterion
--   start_solicitation              a held requisition is linked to it (procurement.solicitation.manage, Specialist)
--   award_solicitation              procurement.solicitation.award (Manager); refused when the person awarding is the
--                                   only one who scored
--   record_solicitation_contract    the board-approved contract is saved (save_contract) and the held requisition is
--                                   checked again and released
--   federal_threshold(kind)         the federal threshold in force and why. The district's own figure applies only
--                                   when its gates are met: an attested board policy, and for a raised micro-purchase
--                                   threshold also a recorded notice to the state. Until then the lower figure applies.
--
-- Quote thresholds below the state threshold are district settings with no default (quotes_required_at,
-- quotes_required_count). They are shown; nothing is enforced from them.

alter table requisitions add column if not exists solicitation text;

create sequence if not exists solicitation_seq start 100;
create table solicitations (
  id               text not null default 'SOL-' || nextval('solicitation_seq'),
  title            text not null check (length(trim(title)) > 0),
  method           text not null check (length(trim(method)) > 0),   -- the district's own words
  requisition      text,
  estimate         numeric(14,2) check (estimate is null or estimate > 0),
  federal          boolean not null default false,
  status           text not null default 'Open' check (status in ('Open', 'Awarded', 'Contracted', 'Cancelled')),
  first_notice_on  date,
  second_notice_on date,
  due_at           timestamptz,
  opened_at        timestamptz,
  award_vendor     uuid references records(id),
  award_amount     numeric(14,2),
  award_note       text,
  awarded_by       uuid references people(id),
  awarded_at       timestamptz,
  board_action     text,
  contract         uuid references records(id),
  note             text,
  created_by       uuid references people(id),
  created_at       timestamptz not null default now()
);
select _org_table('solicitations');
select _legal_hold_guard_on('solicitations');
alter table solicitations add primary key (org_id, id);
create policy solicitations_staff on solicitations for select to authenticated using ((select coalesce(current_level(), 0)) between 1 and 5);
grant usage on sequence solicitation_seq to k12_app;

create table solicitation_responses (
  solicitation text not null,
  vendor       uuid not null references records(id),
  amount       numeric(14,2) check (amount is null or amount >= 0),
  received_at  timestamptz not null default now(),
  note         text,
  entered_by   uuid references people(id)
);
select _org_table('solicitation_responses');
select _legal_hold_guard_on('solicitation_responses');
alter table solicitation_responses add primary key (org_id, solicitation, vendor);
alter table solicitation_responses add foreign key (org_id, solicitation) references solicitations (org_id, id);
create policy solicitation_responses_staff on solicitation_responses for select to authenticated using ((select coalesce(current_level(), 0)) between 1 and 5);

create table solicitation_scores (
  solicitation text not null,
  vendor       uuid not null references records(id),
  scorer       uuid not null references people(id),
  criterion    text not null check (length(trim(criterion)) > 0),
  score        numeric(6,2) not null check (score >= 0),
  note         text,
  scored_at    timestamptz not null default now()
);
select _org_table('solicitation_scores');
select _legal_hold_guard_on('solicitation_scores');
alter table solicitation_scores add primary key (org_id, solicitation, vendor, scorer, criterion);
alter table solicitation_scores add foreign key (org_id, solicitation) references solicitations (org_id, id);
create policy solicitation_scores_staff on solicitation_scores for select to authenticated using ((select coalesce(current_level(), 0)) between 1 and 5);

-- The gates on a district's own federal threshold.
create table procurement_threshold_gates (
  kind             text not null check (kind in ('micro_purchase', 'simplified_acquisition')),
  policy_reference text,
  policy_document  uuid references documents(id),
  attested_by      uuid references people(id),
  attested_at      timestamptz,
  state_notice_on  date,
  state_notice_ref text,
  updated_at       timestamptz not null default now()
);
select _org_table('procurement_threshold_gates');
alter table procurement_threshold_gates add primary key (org_id, kind);
create policy procurement_threshold_gates_staff on procurement_threshold_gates for select to authenticated using ((select coalesce(current_level(), 0)) between 1 and 5);

insert into authority_rules (action, role_min, note, org_id)
select x.a, x.r, x.n, o.id from organizations o, (values
  ('procurement.solicitation.manage', 'Specialist', 'Purchasing: run a quote, bid or proposal, record responses'),
  ('procurement.solicitation.award', 'Manager', 'Purchasing: award a quote, bid or proposal')) x(a, r, n)
 where not exists (select 1 from authority_rules r where r.org_id = o.id and r.action = x.a);

insert into settings (org_id, key, value, basis, category, label, description, value_type, owner)
select o.id, x.k, 'null'::jsonb, x.b, 'Finance', x.l, x.d, 'number', 'cfo'
  from organizations o, (values
    ('quotes_required_at', 'A district choice in CH(LOCAL) (not uploaded). State law sets only the competitive threshold (Tex. Educ. Code § 44.031(a)).',
     'Quotes asked for at or above', 'The amount at which the district asks for written quotes, below the state competitive threshold. Empty until the district sets it; shown on each procurement, not enforced.'),
    ('quotes_required_count', 'A district choice in CH(LOCAL) (not uploaded).',
     'How many quotes', 'How many written quotes the district asks for at that amount. Empty until the district sets it; shown, not enforced.'),
    ('federal_micro_purchase', '2 C.F.R. part 200 (source V-12, not supplied): UNVERIFIED — LEGAL REVIEW REQUIRED. The district enters the federal figure and its source.',
     'Federal micro-purchase threshold', 'The federal micro-purchase threshold for purchases paid with federal funds. Empty until entered from the regulation.'),
    ('federal_micro_purchase_local', 'The district''s own micro-purchase threshold for federal funds. It applies only with an attested board policy and a recorded notice to the state; until then the lower figure applies.',
     'District micro-purchase threshold (federal funds)', 'A figure the district has self-certified. Shown as in force only once both gates are recorded.'),
    ('federal_simplified_acquisition', '2 C.F.R. part 200 (source V-12, not supplied): UNVERIFIED — LEGAL REVIEW REQUIRED. The district enters the federal figure and its source.',
     'Federal simplified acquisition threshold', 'The federal simplified acquisition threshold for purchases paid with federal funds. Empty until entered from the regulation.'),
    ('federal_simplified_acquisition_local', 'The district''s own simplified acquisition threshold for federal funds. It applies only with an attested board policy; until then the lower figure applies.',
     'District simplified acquisition threshold (federal funds)', 'Shown as in force only once the board policy is attested.')) x(k, b, l, d)
 where not exists (select 1 from settings s where s.org_id = o.id and s.key = x.k);

create or replace function _setting_num(p_key text) returns numeric
language sql stable security definer set search_path = public as $$
  select case when jsonb_typeof(value) = 'number' then (value #>> '{}')::numeric end from settings where key = p_key
$$;

-- Which federal threshold is in force, and why. The district's own figure needs its gates; until they are met, the
-- lower of the two figures applies.
create or replace function federal_threshold(p_kind text)
returns jsonb language plpgsql stable security definer set search_path = public as $$
declare fed numeric; loc numeric; g procurement_threshold_gates; gates_met boolean; need text;
begin
  if p_kind not in ('micro_purchase', 'simplified_acquisition') then
    return jsonb_build_object('allowed', false, 'reason', 'The kind is micro_purchase or simplified_acquisition. Choose one.');
  end if;
  if p_kind = 'micro_purchase' then
    fed := _setting_num('federal_micro_purchase'); loc := _setting_num('federal_micro_purchase_local');
  else
    fed := _setting_num('federal_simplified_acquisition'); loc := _setting_num('federal_simplified_acquisition_local');
  end if;
  select * into g from procurement_threshold_gates where kind = p_kind;
  gates_met := g.attested_at is not null and (p_kind <> 'micro_purchase' or g.state_notice_on is not null);
  need := case when p_kind = 'micro_purchase' then 'an attested board policy and a recorded notice to the state' else 'an attested board policy' end;
  if fed is null and loc is null then
    return jsonb_build_object('allowed', true, 'amount', null, 'which', 'none',
      'why', 'Neither the federal figure nor a district figure is set. Enter the federal figure from 2 C.F.R. part 200 in Settings.');
  elsif loc is null then
    return jsonb_build_object('allowed', true, 'amount', fed, 'which', 'federal', 'why', 'The district has set no figure of its own, so the federal figure applies.');
  elsif gates_met then
    return jsonb_build_object('allowed', true, 'amount', loc, 'which', 'district', 'gates_met', true,
      'why', format('The district''s figure applies: its board policy (%s) is attested%s.', g.policy_reference,
                    case when p_kind = 'micro_purchase' then format(' and the state was notified on %s', to_char(g.state_notice_on, 'FMMonth FMDD, YYYY')) else '' end));
  else
    return jsonb_build_object('allowed', true, 'amount', least(coalesce(fed, loc), loc), 'which', case when fed is not null and fed < loc then 'federal' else 'district' end,
      'gates_met', false,
      'why', format('The district''s figure needs %s, which are not all recorded. Until they are, the lower figure applies.', need));
  end if;
end $$;
grant execute on function federal_threshold(text) to authenticated;

-- The CFO, as chief over purchasing, attests the board policy and records the state notice (principle 5).
create or replace function attest_threshold_policy(p_kind text, p_policy_reference text, p_document uuid default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id();
begin
  if me is null or not chief_over(me, dept_for('purchasing')) then
    return refuse('procurement.threshold.attest', 'Only the chief over purchasing attests a board policy. Ask the CFO.', p_kind);
  end if;
  if p_kind not in ('micro_purchase', 'simplified_acquisition') or coalesce(trim(p_policy_reference), '') = '' then
    return jsonb_build_object('allowed', false, 'reason', 'Name the threshold and the board policy it rests on. Upload the adopted policy with it.');
  end if;
  insert into procurement_threshold_gates (kind, policy_reference, policy_document, attested_by, attested_at)
    values (p_kind, trim(p_policy_reference), p_document, me, now())
  on conflict (org_id, kind) do update set policy_reference = excluded.policy_reference, policy_document = excluded.policy_document,
    attested_by = excluded.attested_by, attested_at = excluded.attested_at, updated_at = now();
  perform write_audit('procurement.threshold.attest', 'Allowed', format('%s: %s', p_kind, trim(p_policy_reference)));
  return jsonb_build_object('allowed', true, 'kind', p_kind, 'in_force', federal_threshold(p_kind));
end $$;

create or replace function record_threshold_state_notice(p_kind text, p_on date, p_reference text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id();
begin
  if me is null or not chief_over(me, dept_for('purchasing')) then
    return refuse('procurement.threshold.attest', 'Only the chief over purchasing records the notice to the state. Ask the CFO.', p_kind);
  end if;
  if p_kind <> 'micro_purchase' or p_on is null or p_on > current_date or coalesce(trim(p_reference), '') = '' then
    return jsonb_build_object('allowed', false, 'reason', 'A notice to the state is recorded for the micro-purchase threshold, with the date it was sent and a reference. Enter both.');
  end if;
  insert into procurement_threshold_gates (kind, state_notice_on, state_notice_ref) values (p_kind, p_on, trim(p_reference))
  on conflict (org_id, kind) do update set state_notice_on = excluded.state_notice_on, state_notice_ref = excluded.state_notice_ref, updated_at = now();
  perform write_audit('procurement.threshold.attest', 'Allowed', format('%s: state notice %s (%s)', p_kind, p_on, trim(p_reference)));
  return jsonb_build_object('allowed', true, 'kind', p_kind, 'in_force', federal_threshold(p_kind));
end $$;

create or replace function start_solicitation(p_title text, p_method text, p_requisition text default null, p_estimate numeric default null, p_federal boolean default false)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; r requisitions; sid text;
begin
  a := authorize('procurement.solicitation.manage', dept_for('purchasing'));
  if not (a ->> 'allowed')::boolean then return a; end if;
  if coalesce(trim(p_title), '') = '' or coalesce(trim(p_method), '') = '' then
    return jsonb_build_object('allowed', false, 'reason', 'A procurement needs a title and a method. Use the district''s own name for the method.');
  end if;
  if p_requisition is not null then
    select * into r from requisitions where id = p_requisition;
    if not found or r.status <> 'Held: procurement needed' then
      return jsonb_build_object('allowed', false, 'reason', format('%s is not held for a procurement. Link only a requisition that is waiting for one.', p_requisition));
    end if;
    if r.solicitation is not null then
      return jsonb_build_object('allowed', false, 'reason', format('%s is already answered by %s. Work in that procurement.', p_requisition, r.solicitation));
    end if;
  end if;
  insert into solicitations (title, method, requisition, estimate, federal, created_by)
    values (trim(p_title), trim(p_method), p_requisition, coalesce(p_estimate, r.amount), coalesce(p_federal, false), current_person_id())
    returning id into sid;
  if p_requisition is not null then update requisitions set solicitation = sid where id = p_requisition; end if;
  perform _publish('procurement.solicitation.started', jsonb_build_object('solicitation', sid, 'requisition', p_requisition, 'method', trim(p_method)), null);
  perform write_audit('procurement.solicitation.manage', 'Allowed', format('%s: %s (%s)', sid, trim(p_title), trim(p_method)));
  return a || jsonb_build_object('id', sid);
end $$;

-- The timeline. § 44.031(g): notice once a week for at least two weeks before the deadline. Shown, not enforced.
create or replace function save_solicitation_timeline(p_id text, p_first_notice_on date, p_second_notice_on date, p_due_at timestamptz, p_opened_at timestamptz default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; s solicitations; notes text[] := '{}'; due date;
begin
  a := authorize('procurement.solicitation.manage', dept_for('purchasing'));
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into s from solicitations where id = p_id;
  if not found or s.status <> 'Open' then
    return jsonb_build_object('allowed', false, 'reason', format('%s is not open. Only an open procurement''s timeline can change.', p_id));
  end if;
  update solicitations set first_notice_on = p_first_notice_on, second_notice_on = p_second_notice_on, due_at = p_due_at, opened_at = p_opened_at where id = p_id;
  due := (p_due_at at time zone coalesce((select value #>> '{}' from settings where key = 'district_timezone'), 'America/Chicago'))::date;
  if coalesce(s.estimate, 0) >= competitive_threshold() or s.method ~* 'bid|proposal|qualification' then
    if p_first_notice_on is null or p_second_notice_on is null then
      notes := notes || 'Tex. Educ. Code § 44.031(g) asks for a newspaper notice once a week for at least two weeks before the deadline. Two notice dates are not recorded.'::text;
    elsif p_second_notice_on - p_first_notice_on < 7 or due - p_first_notice_on < 14 then
      notes := notes || 'The notices do not look like once a week for at least two weeks before the deadline (Tex. Educ. Code § 44.031(g)). Check them with purchasing''s counsel.'::text;
    end if;
  end if;
  perform write_audit('procurement.solicitation.manage', 'Allowed', format('%s timeline: notices %s and %s, due %s', p_id, p_first_notice_on, p_second_notice_on, p_due_at));
  return a || jsonb_build_object('id', p_id, 'notes', to_jsonb(notes));
end $$;

create or replace function record_solicitation_response(p_id text, p_vendor_key text, p_amount numeric, p_received_at timestamptz default now(), p_note text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; s solicitations; v uuid;
begin
  a := authorize('procurement.solicitation.manage', dept_for('purchasing'));
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into s from solicitations where id = p_id;
  if not found or s.status <> 'Open' then
    return jsonb_build_object('allowed', false, 'reason', format('%s is not open. Responses are recorded while it is.', p_id));
  end if;
  select id into v from records where kind = 'vendor' and key = p_vendor_key;
  if v is null then
    return jsonb_build_object('allowed', false, 'reason', format('There is no vendor %s. Add the vendor first, then record the response.', p_vendor_key));
  end if;
  insert into solicitation_responses (solicitation, vendor, amount, received_at, note, entered_by)
    values (p_id, v, p_amount, coalesce(p_received_at, now()), nullif(trim(p_note), ''), current_person_id())
  on conflict (org_id, solicitation, vendor) do update set amount = excluded.amount, received_at = excluded.received_at, note = excluded.note, entered_by = excluded.entered_by;
  perform write_audit('procurement.solicitation.manage', 'Allowed', format('%s response from %s: %s', p_id, p_vendor_key, p_amount));
  return a || jsonb_build_object('id', p_id, 'vendor', p_vendor_key,
    'late', s.due_at is not null and coalesce(p_received_at, now()) > s.due_at);
end $$;

-- Any staff member with a department role may score: evaluation committees cross departments.
create or replace function score_solicitation_response(p_id text, p_vendor_key text, p_criterion text, p_score numeric, p_note text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); s solicitations; v uuid;
begin
  if me is null or coalesce(current_level(), -1) not between 1 and 5 or person_rank(me) < 1 then
    return refuse('procurement.solicitation.score', 'You need a department role to score a response. Ask purchasing to add you to the committee.', p_id);
  end if;
  select * into s from solicitations where id = p_id;
  if not found or s.status <> 'Open' then
    return jsonb_build_object('allowed', false, 'reason', format('%s is not open. Scores are recorded before the award.', p_id));
  end if;
  select id into v from records where kind = 'vendor' and key = p_vendor_key;
  if v is null or not exists (select 1 from solicitation_responses where solicitation = p_id and vendor = v) then
    return jsonb_build_object('allowed', false, 'reason', format('%s has no response from %s. Record the response first.', p_id, p_vendor_key));
  end if;
  if coalesce(trim(p_criterion), '') = '' or p_score is null or p_score < 0 then
    return jsonb_build_object('allowed', false, 'reason', 'A score needs a criterion and a number of zero or more. Use the criteria in the solicitation.');
  end if;
  insert into solicitation_scores (solicitation, vendor, scorer, criterion, score, note)
    values (p_id, v, me, trim(p_criterion), p_score, nullif(trim(p_note), ''))
  on conflict (org_id, solicitation, vendor, scorer, criterion) do update set score = excluded.score, note = excluded.note, scored_at = now();
  perform write_audit('procurement.solicitation.score', 'Allowed', format('%s %s %s: %s', p_id, p_vendor_key, trim(p_criterion), p_score));
  return jsonb_build_object('allowed', true, 'id', p_id);
end $$;

create or replace function award_solicitation(p_id text, p_vendor_key text, p_amount numeric, p_note text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; s solicitations; v uuid; me uuid := current_person_id(); n int;
begin
  select * into s from solicitations where id = p_id for update;
  if not found or s.status <> 'Open' then
    return jsonb_build_object('allowed', false, 'reason', format('%s is not open. It has been awarded or cancelled already.', p_id));
  end if;
  a := authorize('procurement.solicitation.award', dept_for('purchasing'));
  if not (a ->> 'allowed')::boolean then return a; end if;
  select id into v from records where kind = 'vendor' and key = p_vendor_key;
  if v is null or not exists (select 1 from solicitation_responses where solicitation = p_id and vendor = v) then
    return jsonb_build_object('allowed', false, 'reason', format('%s has no response from %s. Award only to a vendor that responded.', p_id, p_vendor_key));
  end if;
  if coalesce(p_amount, 0) <= 0 then
    return jsonb_build_object('allowed', false, 'reason', 'The award amount is missing. Enter the amount awarded.');
  end if;
  select count(distinct scorer) into n from solicitation_scores where solicitation = p_id;
  if n > 0 and not exists (select 1 from solicitation_scores where solicitation = p_id and scorer <> me) then
    return refuse('procurement.solicitation.award', format('You are the only one who scored %s, so you cannot also award it. Another evaluator scores it, or someone else awards it.', p_id), p_id);
  end if;
  update solicitations set status = 'Awarded', award_vendor = v, award_amount = p_amount, award_note = nullif(trim(p_note), ''),
         awarded_by = me, awarded_at = now() where id = p_id;
  perform _seal_papers('solicitation', p_id, 'awarded', me);
  perform _publish('procurement.solicitation.awarded', jsonb_build_object('solicitation', p_id, 'vendor', p_vendor_key, 'amount', p_amount), null);
  perform write_audit('procurement.solicitation.award', 'Allowed', format('%s to %s for %s', p_id, p_vendor_key, p_amount));
  return a || jsonb_build_object('id', p_id, 'vendor', p_vendor_key, 'amount', p_amount);
end $$;

-- The board approves; the contract is saved; the held requisition is checked again and, if it now passes, released.
create or replace function record_solicitation_contract(p_id text, p_contract_key text, p_nte numeric, p_starts date, p_ends date, p_board_action text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare s solicitations; r jsonb; vkey text; c record; req requisitions; released boolean := false;
begin
  select * into s from solicitations where id = p_id for update;
  if not found or s.status <> 'Awarded' then
    return jsonb_build_object('allowed', false, 'reason', format('%s has not been awarded. Award it before recording the contract.', p_id));
  end if;
  select key into vkey from records where id = s.award_vendor;
  r := save_contract(p_contract_key, vkey, s.title, s.method, p_nte, p_starts, p_ends, p_board_action, 0);
  if not coalesce((r ->> 'allowed')::boolean, false) then return r; end if;
  update solicitations set status = 'Contracted', contract = (r ->> 'id')::uuid, board_action = trim(p_board_action) where id = p_id;

  if s.requisition is not null then
    select * into req from requisitions where id = s.requisition;
    if req.status = 'Held: procurement needed' then
      select * into c from requisition_checks(s.award_vendor, req.account, req.amount);
      update requisitions set vendor = s.award_vendor, status = c.status, contract = c.contract,
             note = concat_ws(' ', format('Released by %s.', p_id), c.note) where id = req.id;
      released := c.status = 'Pending approval';
      perform _publish('procurement.requisition.released', jsonb_build_object('requisition', req.id, 'solicitation', p_id, 'status', c.status), null);
    end if;
  end if;
  perform write_audit('procurement.contract.save', 'Allowed', format('%s contracted as %s under %s', p_id, p_contract_key, trim(p_board_action)));
  return r || jsonb_build_object('solicitation', p_id, 'requisition', s.requisition, 'released', released);
end $$;

create or replace function cancel_solicitation(p_id text, p_note text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; s solicitations;
begin
  a := authorize('procurement.solicitation.manage', dept_for('purchasing'));
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into s from solicitations where id = p_id for update;
  if not found or s.status not in ('Open', 'Awarded') then
    return jsonb_build_object('allowed', false, 'reason', format('%s cannot be cancelled now. Only an open or awarded procurement can.', p_id));
  end if;
  if coalesce(trim(p_note), '') = '' then
    return jsonb_build_object('allowed', false, 'reason', 'A cancellation needs a reason. Say why, for the procurement file.');
  end if;
  update solicitations set status = 'Cancelled', note = trim(p_note) where id = p_id;
  update requisitions set solicitation = null where id = s.requisition and status = 'Held: procurement needed';
  perform write_audit('procurement.solicitation.manage', 'Allowed', format('%s cancelled: %s', p_id, trim(p_note)));
  return a || jsonb_build_object('id', p_id, 'status', 'Cancelled');
end $$;

select _hand_functions_to_app();
