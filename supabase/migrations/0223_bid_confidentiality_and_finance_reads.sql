-- 0223 Bids stay with Purchasing and the evaluators until award; the last finance and purchasing tables open to any
-- staff sign-in get need-to-know reads (work order 2026-12-10, follow-on to 0217).
--
-- Owner decision 2026-12-12: "Limit until award". Bid responses and scores are read by Purchasing and the evaluation
-- committee while a procurement is open. Once it is awarded, the requesting department and Business and Finance staff
-- read them too. A cancelled procurement stays closed, because it may be bid again.
-- Pause and confirm: owner and counsel. Proposals are commonly kept confidential until award; the citation for that
-- (and for what may be released afterwards) is UNVERIFIED — LEGAL REVIEW REQUIRED before a screen names one.
--
-- Why this was missed: 0131 to 0133, 0123, 0126 and 0127 wrote their read rules as
-- "coalesce(current_level(), 0) between 1 and 5". The guard in core/tests/need_to_know_demo.test.sql matched only the
-- "current_level() between 1 and 5" spelling, so these sixteen tables passed it while any employee could read them.
-- The guard now matches every spelling of a level-only rule.
--
--   solicitation_evaluators         who is on a procurement's evaluation committee (new). Purchasing adds and removes
--                                   them while the procurement is open (procurement.solicitation.manage).
--   solicitation_read(id, part)     the one rule for the three bid tables, so the policies cannot drift apart
--   score_solicitation_response     now needs a seat on the committee, or a Purchasing role. Before, any staff member
--                                   with a department role could score a procurement they could not see.
--
-- Everything else here is a read rule only. Writes are still server functions, unchanged.

-- ===== The evaluation committee =====
create table if not exists solicitation_evaluators (
  solicitation text not null,
  person       uuid not null references people(id),
  added_by     uuid references people(id),
  added_at     timestamptz not null default now()
);
select _org_table('solicitation_evaluators');
select _legal_hold_guard_on('solicitation_evaluators');
alter table solicitation_evaluators add primary key (org_id, solicitation, person);
alter table solicitation_evaluators add foreign key (org_id, solicitation) references solicitations (org_id, id);

-- Purchasing, or the person on the committee.
create or replace function solicitation_purchasing() returns boolean
language sql stable security definer set search_path = public as $$
  select dept_staff(dept_for('purchasing'))
$$;

-- p_part: 'header' (the solicitation row), 'responses', 'scores'. Scores are read by their own scorer in the policy.
create or replace function solicitation_read(p_id text, p_part text) returns boolean
language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id(); s solicitations; evaluator boolean; requester boolean; awarded boolean;
begin
  if me is null or coalesce(current_level(), 0) not between 1 and 5 then return false; end if;
  if solicitation_purchasing() then return true; end if;
  select * into s from solicitations where org_id = current_org() and id = p_id;
  if not found then return false; end if;
  awarded := s.status in ('Awarded', 'Contracted');
  evaluator := exists (select 1 from solicitation_evaluators e where e.org_id = s.org_id and e.solicitation = s.id and e.person = me);
  requester := exists (select 1 from requisitions q where q.org_id = s.org_id and q.id = s.requisition
                         and (q.requested_by = me or dept_staff(q.department)));
  if p_part = 'header' then
    return evaluator or requester or s.created_by = me or (awarded and app_staff('business_office'));
  elsif p_part = 'responses' then
    return evaluator or (awarded and (requester or app_staff('business_office')));
  elsif p_part = 'scores' then
    -- Evaluators score on their own until award: before it, each reads only their own scores (in the policy).
    return awarded and (evaluator or requester or app_staff('business_office'));
  end if;
  return false;
end $$;

revoke all on function solicitation_purchasing(), solicitation_read(text, text) from public, anon;
grant execute on function solicitation_purchasing(), solicitation_read(text, text) to authenticated;

drop policy if exists solicitations_staff on solicitations;
create policy solicitations_staff on solicitations for select to authenticated using (
  (select solicitation_read(id, 'header')));

drop policy if exists solicitation_responses_staff on solicitation_responses;
create policy solicitation_responses_staff on solicitation_responses for select to authenticated using (
  (select solicitation_read(solicitation, 'responses')));

drop policy if exists solicitation_scores_staff on solicitation_scores;
create policy solicitation_scores_staff on solicitation_scores for select to authenticated using (
  scorer = (select current_person_id()) or (select solicitation_read(solicitation, 'scores')));

drop policy if exists solicitation_evaluators_staff on solicitation_evaluators;
create policy solicitation_evaluators_staff on solicitation_evaluators for select to authenticated using (
  person = (select current_person_id()) or (select solicitation_purchasing()));

create or replace function add_solicitation_evaluator(p_id text, p_person uuid)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; s solicitations; who people;
begin
  a := authorize('procurement.solicitation.manage', dept_for('purchasing'));
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into s from solicitations where id = p_id;
  if not found or s.status <> 'Open' then
    return jsonb_build_object('allowed', false, 'reason', format('%s is not open. The committee is set while it is.', p_id));
  end if;
  select * into who from people where id = p_person and active and level between 1 and 5;
  if not found or person_rank(p_person) < 1 then
    return jsonb_build_object('allowed', false, 'reason', 'An evaluator is an active employee with a department role. Choose someone on staff.');
  end if;
  insert into solicitation_evaluators (solicitation, person, added_by) values (p_id, p_person, current_person_id())
  on conflict (org_id, solicitation, person) do nothing;
  perform write_audit('procurement.solicitation.manage', 'Allowed', format('%s: %s added to the evaluation committee', p_id, who.full_name));
  return a || jsonb_build_object('id', p_id, 'person', p_person);
end $$;

create or replace function remove_solicitation_evaluator(p_id text, p_person uuid)
returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb; s solicitations;
begin
  a := authorize('procurement.solicitation.manage', dept_for('purchasing'));
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into s from solicitations where id = p_id;
  if not found or s.status <> 'Open' then
    return jsonb_build_object('allowed', false, 'reason', format('%s is not open. The committee is set while it is.', p_id));
  end if;
  if exists (select 1 from solicitation_scores where solicitation = p_id and scorer = p_person) then
    return jsonb_build_object('allowed', false, 'reason', 'This evaluator has already scored. Their scores stay on the record, so they stay on the committee.');
  end if;
  delete from solicitation_evaluators where solicitation = p_id and person = p_person;
  perform write_audit('procurement.solicitation.manage', 'Allowed', format('%s: evaluator %s removed', p_id, p_person));
  return a || jsonb_build_object('id', p_id);
end $$;

revoke all on function add_solicitation_evaluator(text, uuid), remove_solicitation_evaluator(text, uuid) from public, anon;
grant execute on function add_solicitation_evaluator(text, uuid), remove_solicitation_evaluator(text, uuid) to authenticated;

-- Scoring now needs a seat on the committee, or a Purchasing role. The rest is as 0131 wrote it.
create or replace function score_solicitation_response(p_id text, p_vendor_key text, p_criterion text, p_score numeric, p_note text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); s solicitations; v uuid;
begin
  if me is null or coalesce(current_level(), -1) not between 1 and 5 or person_rank(me) < 1 then
    return refuse('procurement.solicitation.score', 'You need a department role to score a response. Ask purchasing to add you to the committee.', p_id);
  end if;
  if not solicitation_purchasing()
     and not exists (select 1 from solicitation_evaluators e where e.solicitation = p_id and e.person = me) then
    return refuse('procurement.solicitation.score', format('You are not on the evaluation committee for %s. Ask purchasing to add you.', p_id), p_id);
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

-- ===== The other thirteen tables: the 0217 pattern =====

-- approval_documents: Business and Finance staff, and the person who approved.
drop policy if exists approval_documents_staff on approval_documents;
create policy approval_documents_staff on approval_documents for select to authenticated using (
  (select current_level()) between 1 and 5 and ((select app_staff('business_office')) or approved_by = (select current_person_id())));

-- budget_adoptions: Business and Finance staff and Board Services (the board adopts the budget).
drop policy if exists budget_adoptions_staff on budget_adoptions;
create policy budget_adoptions_staff on budget_adoptions for select to authenticated using (
  (select current_level()) between 1 and 5 and (select app_staff('business_office', 'governance')));

-- budget_organizations: Business and Finance staff, and the department a budget organization belongs to.
drop policy if exists budget_organizations_staff on budget_organizations;
create policy budget_organizations_staff on budget_organizations for select to authenticated using (
  (select current_level()) between 1 and 5 and ((select app_staff('business_office')) or (select dept_staff(department))));

-- budget_versions: Business and Finance staff (as budget_lines in 0217).
drop policy if exists budget_versions_staff on budget_versions;
create policy budget_versions_staff on budget_versions for select to authenticated using (
  (select current_level()) between 1 and 5 and (select app_staff('business_office')));

-- capital_assets: Business and Finance staff, and the custodian of the asset.
drop policy if exists capital_assets_staff on capital_assets;
create policy capital_assets_staff on capital_assets for select to authenticated using (
  (select current_level()) between 1 and 5 and ((select app_staff('business_office')) or custodian = (select current_person_id())));

-- capital_asset_counts: Business and Finance staff, and the person who counted.
drop policy if exists capital_asset_counts_staff on capital_asset_counts;
create policy capital_asset_counts_staff on capital_asset_counts for select to authenticated using (
  (select current_level()) between 1 and 5 and ((select app_staff('business_office')) or counted_by = (select current_person_id())));

-- coding_rules: department staff. A requester picks what they are buying from these rules (UX-01), so every
-- department office reads them; campus roles and substitutes do not.
drop policy if exists coding_rules_staff on coding_rules;
create policy coding_rules_staff on coding_rules for select to authenticated using (
  (select current_level()) between 1 and 5 and ((select office_staff()) or (select app_staff('business_office'))));

-- cooperative_contracts: Business and Finance staff.
drop policy if exists cooperative_contracts_staff on cooperative_contracts;
create policy cooperative_contracts_staff on cooperative_contracts for select to authenticated using (
  (select current_level()) between 1 and 5 and (select app_staff('business_office')));

-- grants, grant_budget_lines: Business and Finance and Planning and Funding staff.
drop policy if exists grants_staff on grants;
create policy grants_staff on grants for select to authenticated using (
  (select current_level()) between 1 and 5 and (select app_staff('business_office', 'planning_funding')));
drop policy if exists grant_budget_lines_staff on grant_budget_lines;
create policy grant_budget_lines_staff on grant_budget_lines for select to authenticated using (
  (select current_level()) between 1 and 5 and (select app_staff('business_office', 'planning_funding')));

-- po_change_orders, po_releases: whoever may read the purchase order (Business and Finance staff and the department
-- that ordered, as purchase_orders in 0217).
drop policy if exists po_change_orders_staff on po_change_orders;
create policy po_change_orders_staff on po_change_orders for select to authenticated using (
  (select current_level()) between 1 and 5 and exists (select 1 from purchase_orders p where p.id = po_change_orders.po));
drop policy if exists po_releases_staff on po_releases;
create policy po_releases_staff on po_releases for select to authenticated using (
  (select current_level()) between 1 and 5 and exists (select 1 from purchase_orders p where p.id = po_releases.po));

-- procurement_threshold_gates: Business and Finance staff. Everyone else reads the threshold in force through
-- federal_threshold(), which is unchanged.
drop policy if exists procurement_threshold_gates_staff on procurement_threshold_gates;
create policy procurement_threshold_gates_staff on procurement_threshold_gates for select to authenticated using (
  (select current_level()) between 1 and 5 and (select app_staff('business_office')));

-- Left as they are, on purpose:
--   requisition_lines  already need-to-know: its rule requires that the reader may read the requisition (0217).
--   venues             active venues are public by design (Facility Rentals); staff also read inactive ones.
--   org_sign_in        which sign-in providers and email domains the district uses: every signed-in person's
--                      browser reads it to sign in. Holds no personal data.

select _hand_functions_to_app();
