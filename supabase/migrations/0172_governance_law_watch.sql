-- 0172 Board and Governance Stack, phase 6: law changes, impact assessments and the policy audit
-- (docs/work-orders/2026-12-05-governance.md).
--
-- A place to record a change in law, rule or guidance from a named source, say what it means for the district, send that
-- to legal review, and see which adopted policies cite the words that changed.
--
--   * Nothing here watches the internet. A person records a change after reading it at its source, and gives the address.
--     A second person, a Manager, verifies it by reading the same source. A change from a source that is not on the list of
--     official sources can be recorded and assessed, and can never be verified.
--   * What kind of thing it is stays visible everywhere: a proposed bill, an enacted law, an adopted rule, agency guidance, a
--     court decision, a model policy update. Only a verified enacted law or adopted rule reaches the command center as
--     something to act on. A proposed bill, guidance and a model policy update never do. A model policy update is an
--     association's suggestion, not law.
--   * The system says nothing about what a change means. A person writes the impact assessment. Legal review is recorded
--     by someone other than its author, with who reviewed it and what they concluded.
--   * The policy audit is a word search, and says so. It finds adopted policies whose text contains the words a person
--     gave for a verified change ("551.043"), quotes the passage, and calls the result "possible". Whether a policy
--     conflicts with the law is counsel's answer, recorded by a person. Nothing rewrites a policy: a confirmed finding
--     leads to a revision a person drafts in the policy library (0169).
--   * No model is used anywhere in this phase.

insert into authority_rules (action, role_min, level_min, note, org_id)
select v.action, v.role_min, null, v.note, o.id from organizations o, (values
  ('governance.watch.record', 'Specialist', 'Board Services: record a change in law from its source, write the impact assessment, run the policy audit'),
  ('governance.watch.verify', 'Manager', 'Board Services Manager and above verify a recorded change by reading the source; not the person who recorded it')
  ) v(action, role_min, note)
 where not exists (select 1 from authority_rules r where r.org_id = o.id and r.action = v.action);
update authority_rules set department = 'board_services' where action in ('governance.watch.record', 'governance.watch.verify') and department is null
   and exists (select 1 from org_units u where u.org_id = authority_rules.org_id and u.id = 'board_services');

-- ------------------------------------------------------------------ official sources (global)
-- Universal data: where law, rules and guidance for a Texas school district are published. The same for every district,
-- written only by migrations. Each address is the publisher's front page; nothing is fetched from it.
create table governance_sources (
  key text primary key, name text not null, jurisdiction text not null default 'US-TX',
  publishes text not null,                         -- what a reader finds there
  official boolean not null,                       -- false: an association. Its model policies and updates are not law.
  url text not null check (url ~ '^https://'), sort int not null default 0
);
insert into governance_sources (key, name, jurisdiction, publishes, official, url, sort) values
  ('tx.legislature', 'Texas Legislature Online', 'US-TX', 'Bills as filed, as amended and as enrolled, with their history and effective dates', true, 'https://capitol.texas.gov', 1),
  ('tx.statutes', 'Texas Constitution and Statutes', 'US-TX', 'The codes as currently in force', true, 'https://statutes.capitol.texas.gov', 2),
  ('tx.sos', 'Texas Secretary of State', 'US-TX', 'The Texas Administrative Code and the Texas Register, where agency rules are proposed and adopted', true, 'https://www.sos.state.tx.us', 3),
  ('tx.tea', 'Texas Education Agency', 'US-TX', 'Commissioner''s rules, correspondence to districts and agency guidance', true, 'https://tea.texas.gov', 4),
  ('tx.oag', 'Texas Attorney General', 'US-TX', 'Opinions, open government guidance and open records decisions', true, 'https://www.texasattorneygeneral.gov', 5),
  ('tx.courts', 'Texas Judicial Branch', 'US-TX', 'Opinions of the Supreme Court of Texas and the courts of appeals', true, 'https://www.txcourts.gov', 6),
  ('us.register', 'Federal Register', 'US', 'Proposed and final federal rules and agency notices', true, 'https://www.federalregister.gov', 7),
  ('us.ed', 'U.S. Department of Education', 'US', 'Federal guidance and letters to districts', true, 'https://www.ed.gov', 8),
  ('tx.tasb', 'Texas Association of School Boards', 'US-TX', 'Model policies and policy updates for member districts. An association''s suggestion, not law', false, 'https://www.tasb.org', 9);
alter table governance_sources enable row level security;
create policy read_all on governance_sources for select to authenticated using (true);
grant select on governance_sources to authenticated;

-- ------------------------------------------------------------------ a district's records
create table governance_changes (
  id uuid primary key default gen_random_uuid(),
  kind text not null check (kind in ('Proposed legislation', 'Enacted law', 'Adopted rule', 'Agency guidance', 'Court decision', 'Model policy update')),
  source text references governance_sources(key), other_source text,
  reference text not null,                         -- the bill number, section or docket, as the source gives it
  title text not null, summary text,               -- a person's words
  source_url text not null check (source_url ~ '^https://[^[:space:]]+$'),
  read_on date not null,                           -- the day the person read it at the source
  effective_on date,
  match_terms text[] not null default '{}',        -- the words the policy audit looks for
  topics text[] not null default '{}',
  status text not null default 'Recorded' check (status in ('Recorded', 'Verified', 'Set aside')),
  verified_by uuid references people(id), verified_at timestamptz, set_aside_reason text,
  sample boolean not null default false, recorded_by uuid references people(id), created_at timestamptz not null default now(), updated_at timestamptz not null default now(),
  check (source is not null or length(trim(coalesce(other_source, ''))) >= 3)
);
create table governance_impacts (
  id uuid primary key default gen_random_uuid(),
  change uuid not null references governance_changes(id),
  departments text[] not null default '{}', workflows text,
  board_action text not null default 'Not known' check (board_action in ('Yes', 'No', 'Not known')),
  assessment text, recommended text,
  status text not null default 'Draft' check (status in ('Draft', 'Legal review', 'Reviewed', 'Closed')),
  legal_task uuid references tasks(id), legal_reviewed_by uuid references people(id), legal_reviewed_at timestamptz, legal_note text,
  obligation uuid references governance_obligations(id), closed_note text,
  sample boolean not null default false, drafted_by uuid references people(id), created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create table governance_impact_policies (
  id uuid primary key default gen_random_uuid(),
  impact uuid not null references governance_impacts(id) on delete cascade, policy uuid not null references board_policies(id),
  how text not null check (how in ('Matched on words', 'Chosen by a person')), matched text, passage text, added_by uuid references people(id)
);
create table governance_policy_findings (
  id uuid primary key default gen_random_uuid(),
  policy uuid not null references board_policies(id), policy_version uuid references policy_versions(id),
  kind text not null check (kind in ('Cites a changed law', 'Raised by a person')),
  change uuid references governance_changes(id), matched text, passage text, detail text,
  risk text check (risk in ('Low', 'Medium', 'High')),          -- a person's judgment, never computed
  status text not null default 'Possible' check (status in ('Possible', 'Legal review', 'Confirmed', 'Dismissed', 'Closed')),
  note text, decided_by uuid references people(id), decided_at timestamptz, revision uuid references policy_revisions(id),
  sample boolean not null default false, raised_by uuid references people(id), created_at timestamptz not null default now(),
  check (kind <> 'Cites a changed law' or change is not null)
);
select _org_table(t) from unnest(array['governance_changes', 'governance_impacts', 'governance_impact_policies', 'governance_policy_findings']::regclass[]) t;
select _legal_hold_guard_on(t) from unnest(array['governance_changes', 'governance_impacts', 'governance_policy_findings']::regclass[]) t;
create unique index governance_impacts_one on governance_impacts (org_id, change);
create unique index governance_impact_policies_one on governance_impact_policies (org_id, impact, policy);
-- The audit raises a finding once for a policy and a change. A dismissed one does not come back.
create unique index governance_policy_findings_one on governance_policy_findings (org_id, policy, change) where kind = 'Cites a changed law';
create index on governance_changes (status, effective_on);
create index on governance_policy_findings (status);
revoke select on governance_changes, governance_impacts, governance_impact_policies, governance_policy_findings from authenticated;

-- ------------------------------------------------------------------ helpers
-- Only an enacted law or an adopted rule is something the district must act on. Guidance, a court decision, a model policy
-- update and a proposed bill are for a person and counsel to weigh.
create or replace function _gov_change_binding(p_kind text) returns boolean language sql immutable set search_path = public as $$
  select p_kind in ('Enacted law', 'Adopted rule')
$$;
-- The passage around the first place a term appears in a text, for a person to read. Plain word search, no interpretation.
create or replace function _gov_passage(p_body text, p_term text) returns text language sql immutable set search_path = public as $$
  select case when position(lower(p_term) in lower(p_body)) = 0 then null
    else trim(regexp_replace(substr(p_body, greatest(position(lower(p_term) in lower(p_body)) - 140, 1), 280 + length(p_term)), '\s+', ' ', 'g')) end
$$;
-- Adopted policies in force whose text contains one of a change's terms: the policy, the term and the passage.
create or replace function _gov_policy_matches(p_change uuid) returns table (policy uuid, version uuid, term text, passage text)
language sql stable security definer set search_path = public as $$
  select distinct on (p.id) p.id, v.id, t.term, _gov_passage(v.body, t.term)
    from governance_changes c, unnest(c.match_terms) t(term), board_policies p join policy_versions v on v.policy = p.id and v.status = 'In force'
   where c.id = p_change and p.status = 'In force' and v.body is not null and length(trim(t.term)) >= 3 and position(lower(trim(t.term)) in lower(v.body)) > 0
   order by p.id, length(t.term) desc
$$;
revoke all on function _gov_change_binding(text), _gov_passage(text, text), _gov_policy_matches(uuid) from public, anon, authenticated;

-- ------------------------------------------------------------------ changes
create or replace function save_law_change(p_id uuid, p_fields jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('governance.watch.record', 'board_services'); f jsonb := coalesce(p_fields, '{}'); c governance_changes; id_ uuid; terms text[]; tops text[];
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if p_id is not null then
    select * into c from governance_changes where id = p_id;
    if not found then return refuse('governance.watch.record', 'No such change.'); end if;
    if c.status <> 'Recorded' then return refuse('governance.watch.record', 'A verified change is not edited. If it is wrong, set it aside and record it again.'); end if;
  end if;
  if f ? 'kind' and f ->> 'kind' not in ('Proposed legislation', 'Enacted law', 'Adopted rule', 'Agency guidance', 'Court decision', 'Model policy update') then
    return refuse('governance.watch.record', 'Say what it is: proposed legislation, an enacted law, an adopted rule, agency guidance, a court decision or a model policy update.'); end if;
  if nullif(f ->> 'source', '') is not null and not exists (select 1 from governance_sources where key = f ->> 'source') then return refuse('governance.watch.record', 'That source is not on the list.'); end if;
  if f ? 'source_url' and coalesce(f ->> 'source_url', '') !~ '^https://[^[:space:]]+$' then return refuse('governance.watch.record', 'Give the https address where you read it.'); end if;
  if f ? 'read_on' and (nullif(f ->> 'read_on', '') is null or (f ->> 'read_on')::date > _gov_today()) then return refuse('governance.watch.record', 'Give the day you read it at the source. It cannot be in the future.'); end if;
  if f ? 'match_terms' then
    select coalesce(array_agg(distinct trim(x)), '{}') into terms from jsonb_array_elements_text(f -> 'match_terms') x where length(trim(x)) >= 3;
    if cardinality(terms) > 12 then return refuse('governance.watch.record', 'Twelve search terms at most.'); end if;
  end if;
  if f ? 'topics' then select coalesce(array_agg(distinct trim(x)), '{}') into tops from jsonb_array_elements_text(f -> 'topics') x where length(trim(x)) >= 2; end if;
  if p_id is null then
    if not (f ? 'kind') or length(coalesce(trim(f ->> 'reference'), '')) < 2 or length(coalesce(trim(f ->> 'title'), '')) < 5 or not (f ? 'source_url') or not (f ? 'read_on') then
      return refuse('governance.watch.record', 'A change needs what it is, its reference (a bill number or section), a title, the address where you read it and the day you read it.'); end if;
    if nullif(f ->> 'source', '') is null and length(coalesce(trim(f ->> 'other_source'), '')) < 3 then return refuse('governance.watch.record', 'Choose the source, or name it.'); end if;
    insert into governance_changes (kind, source, other_source, reference, title, summary, source_url, read_on, effective_on, match_terms, topics, recorded_by)
      values (f ->> 'kind', nullif(f ->> 'source', ''), nullif(trim(f ->> 'other_source'), ''), trim(f ->> 'reference'), trim(f ->> 'title'), nullif(trim(f ->> 'summary'), ''), f ->> 'source_url',
              (f ->> 'read_on')::date, nullif(f ->> 'effective_on', '')::date, coalesce(terms, '{}'), coalesce(tops, '{}'), current_person_id()) returning id into id_;
  else
    id_ := p_id;
    update governance_changes set
      kind = coalesce(f ->> 'kind', kind),
      source = case when f ? 'source' then nullif(f ->> 'source', '') else source end,
      other_source = case when f ? 'other_source' then nullif(trim(f ->> 'other_source'), '') else other_source end,
      reference = coalesce(nullif(trim(f ->> 'reference'), ''), reference), title = coalesce(nullif(trim(f ->> 'title'), ''), title),
      summary = case when f ? 'summary' then nullif(trim(f ->> 'summary'), '') else summary end,
      source_url = coalesce(f ->> 'source_url', source_url), read_on = coalesce((f ->> 'read_on')::date, read_on),
      effective_on = case when f ? 'effective_on' then nullif(f ->> 'effective_on', '')::date else effective_on end,
      match_terms = coalesce(terms, match_terms), topics = coalesce(tops, topics), updated_at = now()
     where id = id_;
    if exists (select 1 from governance_changes where id = id_ and source is null and length(trim(coalesce(other_source, ''))) < 3) then
      raise exception 'A change needs a source.' using errcode = 'check_violation'; end if;
  end if;
  perform write_audit('governance.watch.record', 'Allowed', format('Recorded a change in law: %s', (select reference from governance_changes where id = id_)));
  return a || jsonb_build_object('id', id_);
end $$;

-- A second person reads the source and confirms the record says what the source says. Only then can it lead to anything.
create or replace function verify_law_change(p_id uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare c governance_changes; a jsonb; n int := 0;
begin
  select * into c from governance_changes where id = p_id;
  if not found then return refuse('governance.watch.verify', 'No such change.'); end if;
  a := authorize('governance.watch.verify', 'board_services', null, array[c.recorded_by]);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if c.status <> 'Recorded' then return refuse('governance.watch.verify', format('This change is already %s.', lower(c.status))); end if;
  if c.source is null or not (select official from governance_sources where key = c.source) then
    return refuse('governance.watch.verify', 'Only a change read at one of the listed official sources can be verified. An association''s update or another website can be recorded and assessed, and stays unverified.'); end if;
  if _gov_change_binding(c.kind) and c.effective_on is null then return refuse('governance.watch.verify', 'An enacted law or adopted rule needs its effective date, from the source, before it is verified.'); end if;
  update governance_changes set status = 'Verified', verified_by = current_person_id(), verified_at = now(), updated_at = now() where id = p_id;
  -- the word search, for this change
  insert into governance_policy_findings (policy, policy_version, kind, change, matched, passage, sample)
    select m.policy, m.version, 'Cites a changed law', p_id, m.term, m.passage, c.sample from _gov_policy_matches(p_id) m
     where c.kind <> 'Proposed legislation'          -- a bill that has not passed changes no policy
    on conflict do nothing;
  get diagnostics n = row_count;
  perform write_audit('governance.watch.verify', 'Allowed', format('Verified from the source: %s', c.reference));
  perform _publish('governance.change.verified', jsonb_build_object('change', p_id, 'kind', c.kind, 'reference', c.reference, 'effective_on', c.effective_on), null);
  return a || jsonb_build_object('policies_found', n);
end $$;

create or replace function set_aside_law_change(p_id uuid, p_reason text) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('governance.watch.verify', 'board_services'); c governance_changes;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into c from governance_changes where id = p_id;
  if not found then return refuse('governance.watch.verify', 'No such change.'); end if;
  if c.status = 'Set aside' then return refuse('governance.watch.verify', 'It is already set aside.'); end if;
  if length(coalesce(trim(p_reason), '')) < 5 then return refuse('governance.watch.verify', 'Say why it is set aside: it did not pass, it was recorded wrongly, it does not apply.'); end if;
  update governance_changes set status = 'Set aside', set_aside_reason = trim(p_reason), updated_at = now() where id = p_id;
  update governance_policy_findings set status = 'Closed', note = 'The change was set aside: ' || trim(p_reason), decided_by = current_person_id(), decided_at = now()
   where change = p_id and status in ('Possible', 'Legal review');
  update governance_impacts set status = 'Closed', closed_note = 'The change was set aside: ' || trim(p_reason), updated_at = now() where change = p_id and status <> 'Closed';
  perform write_audit('governance.watch.verify', 'Allowed', format('Set aside %s: %s', c.reference, trim(p_reason)));
  return a;
end $$;

-- ------------------------------------------------------------------ the impact assessment
create or replace function save_impact(p_change uuid, p_fields jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('governance.watch.record', 'board_services'); f jsonb := coalesce(p_fields, '{}'); c governance_changes; i governance_impacts; deps text[];
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into c from governance_changes where id = p_change;
  if not found then return refuse('governance.watch.record', 'No such change.'); end if;
  if c.status = 'Set aside' then return refuse('governance.watch.record', 'That change was set aside.'); end if;
  if f ? 'board_action' and f ->> 'board_action' not in ('Yes', 'No', 'Not known') then return refuse('governance.watch.record', 'Board action is Yes, No or Not known.'); end if;
  if f ? 'departments' then select coalesce(array_agg(distinct trim(x)), '{}') into deps from jsonb_array_elements_text(f -> 'departments') x where length(trim(x)) >= 2; end if;
  select * into i from governance_impacts where change = p_change;
  if not found then
    insert into governance_impacts (change, drafted_by, sample) values (p_change, current_person_id(), c.sample) returning * into i;
    insert into governance_impact_policies (impact, policy, how, matched, passage)
      select i.id, m.policy, 'Matched on words', m.term, m.passage from _gov_policy_matches(p_change) m on conflict do nothing;
  elsif i.status <> 'Draft' then
    return refuse('governance.watch.record', format('This assessment is %s. Send it back to draft to change it.', case i.status when 'Legal review' then 'with legal review' else lower(i.status) end));
  end if;
  update governance_impacts set departments = coalesce(deps, departments),
    workflows = case when f ? 'workflows' then nullif(trim(f ->> 'workflows'), '') else workflows end,
    board_action = coalesce(f ->> 'board_action', board_action),
    assessment = case when f ? 'assessment' then nullif(trim(f ->> 'assessment'), '') else assessment end,
    recommended = case when f ? 'recommended' then nullif(trim(f ->> 'recommended'), '') else recommended end, updated_at = now()
   where id = i.id;
  return a || jsonb_build_object('id', i.id);
end $$;

-- A person adds a policy the word search missed, or removes one it should not have found.
create or replace function set_impact_policy(p_change uuid, p_policy uuid, p_on boolean) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('governance.watch.record', 'board_services'); i governance_impacts;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into i from governance_impacts where change = p_change;
  if not found then return refuse('governance.watch.record', 'Start the assessment first.'); end if;
  if i.status <> 'Draft' then return refuse('governance.watch.record', 'Send the assessment back to draft to change it.'); end if;
  if not exists (select 1 from board_policies where id = p_policy) then return refuse('governance.watch.record', 'No such policy.'); end if;
  if p_on then
    insert into governance_impact_policies (impact, policy, how, added_by) values (i.id, p_policy, 'Chosen by a person', current_person_id()) on conflict do nothing;
  else
    delete from governance_impact_policies where impact = i.id and policy = p_policy;
  end if;
  return a;
end $$;

-- Draft -> Legal review (a task goes to counsel) -> Reviewed (recorded by someone other than the author) -> Closed.
create or replace function move_impact(p_change uuid, p_to text, p_note text default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare i governance_impacts; c governance_changes; a jsonb; act text; tid uuid; who uuid[];
begin
  select * into i from governance_impacts where change = p_change;
  if not found then return refuse('governance.watch.record', 'No assessment has been started for that change.'); end if;
  select * into c from governance_changes where id = p_change;
  act := case when i.status = 'Legal review' and p_to = 'Reviewed' then 'governance.item.legal_review' else 'governance.watch.record' end;
  -- no one records the legal review of an assessment they wrote
  a := authorize(act, 'board_services', null, case when act = 'governance.item.legal_review' then array[i.drafted_by] end);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if i.status = 'Closed' then return refuse(act, 'That assessment is closed.'); end if;
  if p_to = 'Legal review' and i.status = 'Draft' then
    if length(coalesce(trim(i.assessment), '')) < 20 then return refuse(act, 'Write the assessment first: what changes for the district, in your words.'); end if;
    -- the district's counsel, where one is named; otherwise the head of Board Services
    select array_agg(distinct h.person_id) into who from legal_role_holders h where h.role = 'legal_counsel' and h.ended_at is null;
    if who is null then
      select array_agg(distinct ra.person_id) into who from role_assignments ra
       where ra.department_id = 'board_services' and ra.role = 'Director' and ra.starts <= current_date and (ra.ends is null or ra.ends >= current_date);   -- role dates are the core's
    end if;
    insert into tasks (kind, title, details, requestor, due)
      values ('legal_review', 'Legal review: ' || left(c.reference || ', ' || c.title, 100),
              concat_ws(E'\n\n', format('%s, read at the source on %s: %s', c.kind, to_char(c.read_on, 'FMMonth FMDD, YYYY'), c.source_url), i.assessment, 'K12 Stack records the review; it does not perform one.'),
              'Board Services', c.effective_on) returning id into tid;
    if who is not null then insert into task_assignments (task_id, assignee, assigned_by) select tid, x, current_person_id() from unnest(who) x; end if;
    update governance_impacts set status = 'Legal review', legal_task = tid, updated_at = now() where id = i.id;
  elsif p_to = 'Reviewed' and i.status = 'Legal review' then
    if length(coalesce(trim(p_note), '')) < 5 then return refuse(act, 'Say who reviewed it and what they concluded. K12 Stack records the review; it does not perform one.'); end if;
    update governance_impacts set status = 'Reviewed', legal_reviewed_by = current_person_id(), legal_reviewed_at = now(), legal_note = trim(p_note), updated_at = now() where id = i.id;
    update tasks set status = 'Complete' where id = i.legal_task and status <> 'Complete';
    perform _publish('governance.impact.reviewed', jsonb_build_object('change', p_change, 'reference', c.reference, 'board_action', i.board_action), null);
  elsif p_to = 'Draft' and i.status in ('Legal review', 'Reviewed') then
    update governance_impacts set status = 'Draft', legal_reviewed_by = null, legal_reviewed_at = null, legal_note = null, updated_at = now() where id = i.id;
    update tasks set status = 'Complete' where id = i.legal_task and status <> 'Complete';
  elsif p_to = 'Closed' then
    if length(coalesce(trim(p_note), '')) < 5 then return refuse(act, 'Say why it is closed: done, or no action needed.'); end if;
    update governance_impacts set status = 'Closed', closed_note = trim(p_note), updated_at = now() where id = i.id;
    update tasks set status = 'Complete' where id = i.legal_task and status <> 'Complete';
  else
    return refuse(act, format('An assessment that is "%s" does not move to "%s".', i.status, coalesce(p_to, '')));
  end if;
  perform write_audit(act, 'Allowed', format('Impact assessment for %s: %s', c.reference, p_to));
  return a;
end $$;

-- A reviewed assessment of a verified enacted law or adopted rule can put a date on the governance calendar.
create or replace function add_impact_obligation(p_change uuid, p_title text, p_due date) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('governance.item.prepare', 'board_services'); i governance_impacts; c governance_changes; oid uuid;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into i from governance_impacts where change = p_change;
  select * into c from governance_changes where id = p_change;
  if i.id is null then return refuse('governance.item.prepare', 'No assessment has been started for that change.'); end if;
  if c.status <> 'Verified' or not _gov_change_binding(c.kind) then
    return refuse('governance.item.prepare', 'Only a verified enacted law or adopted rule puts a date on the calendar from here. Proposed legislation, guidance and model policy updates do not.'); end if;
  if i.status <> 'Reviewed' then return refuse('governance.item.prepare', 'The assessment needs a recorded legal review first.'); end if;
  if i.obligation is not null then return refuse('governance.item.prepare', 'This assessment already has a calendar entry.'); end if;
  if length(coalesce(trim(p_title), '')) < 5 or p_due is null then return refuse('governance.item.prepare', 'Give the entry a title and a date.'); end if;
  insert into governance_obligations (title, category, due_on, note, created_by, sample)
    values (trim(p_title), 'Change in law', p_due, format('From %s (%s), effective %s. Source: %s', c.reference, c.kind, coalesce(to_char(c.effective_on, 'FMMonth FMDD, YYYY'), 'date not on file'), c.source_url), current_person_id(), c.sample)
    returning id into oid;
  update governance_impacts set obligation = oid, updated_at = now() where id = i.id;
  return a || jsonb_build_object('obligation', oid);
end $$;

-- ------------------------------------------------------------------ the policy audit
-- The word search across every verified change. A person runs it; verifying a change runs it for that change.
create or replace function run_policy_audit() returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('governance.watch.record', 'board_services'); n int := 0; k int; c record;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  for c in select id, sample from governance_changes where status = 'Verified' and kind <> 'Proposed legislation' and cardinality(match_terms) > 0 loop
    insert into governance_policy_findings (policy, policy_version, kind, change, matched, passage, sample)
      select m.policy, m.version, 'Cites a changed law', c.id, m.term, m.passage, c.sample from _gov_policy_matches(c.id) m on conflict do nothing;
    get diagnostics k = row_count; n := n + k;
  end loop;
  perform write_audit('governance.watch.record', 'Allowed', format('Ran the policy audit: %s new possible finding(s)', n));
  return a || jsonb_build_object('new_findings', n);
end $$;

create or replace function raise_policy_finding(p_policy uuid, p_detail text, p_change uuid default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('governance.item.prepare', 'board_services'); id_ uuid;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if not exists (select 1 from board_policies where id = p_policy) then return refuse('governance.item.prepare', 'No such policy.'); end if;
  if p_change is not null and not exists (select 1 from governance_changes where id = p_change) then return refuse('governance.item.prepare', 'No such change.'); end if;
  if length(coalesce(trim(p_detail), '')) < 10 then return refuse('governance.item.prepare', 'Say what the concern is.'); end if;
  insert into governance_policy_findings (policy, policy_version, kind, change, detail, raised_by)
    values (p_policy, (select id from policy_versions where policy = p_policy and status = 'In force'), 'Raised by a person', p_change, trim(p_detail), current_person_id()) returning id into id_;
  return a || jsonb_build_object('id', id_);
end $$;

-- Possible -> Legal review -> Confirmed or Dismissed (recorded by someone other than the person who raised it) -> Closed.
-- "Confirmed" records counsel's answer. The system never reaches it on its own.
create or replace function decide_policy_finding(p_id uuid, p_to text, p_note text default null, p_risk text default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare f governance_policy_findings; a jsonb; act text;
begin
  select * into f from governance_policy_findings where id = p_id;
  if not found then return refuse('governance.item.prepare', 'No such finding.'); end if;
  act := case when p_to in ('Confirmed', 'Dismissed') then 'governance.item.legal_review' else 'governance.item.prepare' end;
  a := authorize(act, 'board_services', null, case when act = 'governance.item.legal_review' and f.raised_by is not null then array[f.raised_by] end);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if p_risk is not null and p_risk not in ('Low', 'Medium', 'High') then return refuse(act, 'Risk is Low, Medium or High.'); end if;
  if f.status in ('Dismissed', 'Closed') then return refuse(act, 'That finding is closed.'); end if;
  if p_to = 'Legal review' and f.status = 'Possible' then
    update governance_policy_findings set status = 'Legal review' where id = p_id;
  elsif p_to in ('Confirmed', 'Dismissed') and f.status in ('Possible', 'Legal review') then
    if length(coalesce(trim(p_note), '')) < 5 then return refuse(act, 'Say who looked at it and what they concluded. K12 Stack records the answer; it does not give one.'); end if;
    if p_to = 'Confirmed' and p_risk is null then return refuse(act, 'Give the risk as the reviewer sees it: Low, Medium or High.'); end if;
    update governance_policy_findings set status = p_to, note = trim(p_note), risk = case when p_to = 'Confirmed' then p_risk end, decided_by = current_person_id(), decided_at = now() where id = p_id;
  elsif p_to = 'Closed' and f.status = 'Confirmed' then
    if length(coalesce(trim(p_note), '')) < 5 then return refuse(act, 'Say how it was resolved.'); end if;
    update governance_policy_findings set status = 'Closed', note = concat_ws(' | ', note, trim(p_note)) where id = p_id;
  else
    return refuse(act, format('A finding that is "%s" does not move to "%s".', f.status, coalesce(p_to, '')));
  end if;
  perform write_audit(act, 'Allowed', format('Policy finding: %s', p_to));
  return a;
end $$;

-- A confirmed finding is answered by a revision a person drafted in the policy library. This ties the two together.
create or replace function link_finding_revision(p_id uuid, p_revision uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('governance.item.prepare', 'board_services'); f governance_policy_findings;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into f from governance_policy_findings where id = p_id;
  if not found then return refuse('governance.item.prepare', 'No such finding.'); end if;
  if f.status <> 'Confirmed' then return refuse('governance.item.prepare', 'Only a confirmed finding is tied to a revision.'); end if;
  if not exists (select 1 from policy_revisions r where r.id = p_revision and r.policy = f.policy) then return refuse('governance.item.prepare', 'That revision is not for this policy.'); end if;
  update governance_policy_findings set revision = p_revision where id = p_id;
  return a;
end $$;

-- ------------------------------------------------------------------ the staff screens
create or replace function governance_law_changes() returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('allowed', true, 'can_record', _gov_can('governance.watch.record'), 'can_verify', _gov_can('governance.watch.verify'), 'today', _gov_today(),
    'sources', (select jsonb_agg(jsonb_build_object('key', s.key, 'name', s.name, 'publishes', s.publishes, 'official', s.official, 'url', s.url, 'jurisdiction', s.jurisdiction) order by s.sort) from governance_sources s),
    'counts', (select jsonb_build_object('recorded', count(*) filter (where c.status = 'Recorded'), 'verified', count(*) filter (where c.status = 'Verified'),
        'to_assess', count(*) filter (where c.status = 'Verified' and _gov_change_binding(c.kind) and not exists (select 1 from governance_impacts i where i.change = c.id and i.status in ('Reviewed', 'Closed'))),
        'in_legal_review', (select count(*) from governance_impacts where status = 'Legal review')) from governance_changes c),
    'changes', (select coalesce(jsonb_agg(jsonb_build_object('id', c.id, 'kind', c.kind, 'binding', _gov_change_binding(c.kind), 'reference', c.reference, 'title', c.title, 'status', c.status,
        'source', coalesce(s.name, c.other_source), 'official', coalesce(s.official, false), 'listed', c.source is not null, 'effective_on', c.effective_on, 'days', c.effective_on - _gov_today(),
        'read_on', c.read_on, 'topics', to_jsonb(c.topics), 'sample', c.sample, 'mine', c.recorded_by = current_person_id(),
        'impact', (select i.status from governance_impacts i where i.change = c.id),
        'findings', (select count(*) from governance_policy_findings f where f.change = c.id and f.status in ('Possible', 'Legal review', 'Confirmed')))
        order by (c.status = 'Set aside'), c.effective_on nulls last, c.created_at desc), '[]')
      from governance_changes c left join governance_sources s on s.key = c.source))
   where _gov_can('governance.view')
$$;

create or replace function governance_law_change(p_id uuid) returns jsonb language sql stable security definer set search_path = public as $$
  select coalesce((select jsonb_build_object('allowed', true, 'can_record', _gov_can('governance.watch.record'), 'can_verify', _gov_can('governance.watch.verify'),
      'can_legal', _gov_can('governance.item.legal_review'), 'can_prepare', _gov_can('governance.item.prepare'),
      'id', c.id, 'kind', c.kind, 'binding', _gov_change_binding(c.kind), 'reference', c.reference, 'title', c.title, 'summary', c.summary, 'status', c.status,
      'source', c.source, 'source_name', coalesce(s.name, c.other_source), 'official', coalesce(s.official, false), 'listed', c.source is not null, 'other_source', c.other_source,
      'source_url', c.source_url, 'read_on', c.read_on, 'effective_on', c.effective_on, 'days', c.effective_on - _gov_today(), 'match_terms', to_jsonb(c.match_terms), 'topics', to_jsonb(c.topics),
      'recorded_by', rp.full_name, 'mine', c.recorded_by = current_person_id(), 'verified_by', vp.full_name, 'verified_at', c.verified_at, 'set_aside_reason', c.set_aside_reason, 'sample', c.sample,
      'impact', (select jsonb_build_object('id', i.id, 'status', i.status, 'departments', to_jsonb(i.departments), 'workflows', i.workflows, 'board_action', i.board_action, 'assessment', i.assessment,
            'recommended', i.recommended, 'drafted_by', dp.full_name, 'mine', i.drafted_by = current_person_id(), 'legal_reviewed_by', lp.full_name, 'legal_reviewed_at', i.legal_reviewed_at, 'legal_note', i.legal_note,
            'closed_note', i.closed_note,
            'obligation', (select jsonb_build_object('id', o.id, 'title', o.title, 'due_on', o.due_on, 'status', o.status) from governance_obligations o where o.id = i.obligation),
            'policies', (select coalesce(jsonb_agg(jsonb_build_object('id', p.id, 'code', p.code, 'kind', p.kind, 'title', p.title, 'how', x.how, 'matched', x.matched, 'passage', x.passage) order by p.code), '[]')
                           from governance_impact_policies x join board_policies p on p.id = x.policy where x.impact = i.id))
          from governance_impacts i left join people dp on dp.id = i.drafted_by left join people lp on lp.id = i.legal_reviewed_by where i.change = c.id),
      'findings', (select coalesce(jsonb_agg(jsonb_build_object('id', f.id, 'policy', p.id, 'code', p.code, 'title', p.title, 'status', f.status, 'matched', f.matched, 'passage', f.passage) order by p.code), '[]')
                     from governance_policy_findings f join board_policies p on p.id = f.policy where f.change = c.id),
      'policy_choices', (select coalesce(jsonb_agg(jsonb_build_object('id', p.id, 'label', p.code || ' (' || p.kind || ') ' || p.title) order by p.code), '[]') from board_policies p where p.status = 'In force'))
    from governance_changes c left join governance_sources s on s.key = c.source left join people rp on rp.id = c.recorded_by left join people vp on vp.id = c.verified_by
   where c.id = p_id), jsonb_build_object('allowed', false, 'reason', 'No such change.'))
   where _gov_can('governance.view')
$$;

create or replace function governance_policy_audit() returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('allowed', true, 'can_run', _gov_can('governance.watch.record'), 'can_prepare', _gov_can('governance.item.prepare'), 'can_legal', _gov_can('governance.item.legal_review'),
    'policies_searched', (select count(*) from board_policies p join policy_versions v on v.policy = p.id and v.status = 'In force' where p.status = 'In force' and v.body is not null),
    'not_searchable', (select coalesce(jsonb_agg(jsonb_build_object('id', p.id, 'code', p.code, 'kind', p.kind, 'title', p.title) order by p.code), '[]')
                         from board_policies p join policy_versions v on v.policy = p.id and v.status = 'In force' where p.status = 'In force' and v.body is null),
    'review_overdue', (select coalesce(jsonb_agg(jsonb_build_object('id', p.id, 'code', p.code, 'kind', p.kind, 'title', p.title, 'next_review_on', p.next_review_on, 'days_late', _gov_today() - p.next_review_on) order by p.next_review_on), '[]')
                         from board_policies p where p.status = 'In force' and p.next_review_on < _gov_today()),
    'changes_searched', (select count(*) from governance_changes where status = 'Verified' and kind <> 'Proposed legislation' and cardinality(match_terms) > 0),
    'counts', (select jsonb_build_object('possible', count(*) filter (where status = 'Possible'), 'legal_review', count(*) filter (where status = 'Legal review'),
        'confirmed', count(*) filter (where status = 'Confirmed'), 'dismissed', count(*) filter (where status = 'Dismissed')) from governance_policy_findings),
    'findings', (select coalesce(jsonb_agg(jsonb_build_object('id', f.id, 'kind', f.kind, 'status', f.status, 'risk', f.risk, 'policy', p.id, 'code', p.code, 'policy_kind', p.kind, 'title', p.title,
        'department', p.department, 'matched', f.matched, 'passage', f.passage, 'detail', f.detail, 'note', f.note, 'sample', f.sample, 'mine', f.raised_by = current_person_id(),
        'stale', f.policy_version is distinct from v.id,
        'change', case when c.id is not null then jsonb_build_object('id', c.id, 'kind', c.kind, 'binding', _gov_change_binding(c.kind), 'reference', c.reference, 'title', c.title, 'effective_on', c.effective_on, 'source_url', c.source_url) end,
        'revision', (select jsonb_build_object('id', r.id, 'status', r.status) from policy_revisions r where r.id = f.revision),
        'revisions', (select coalesce(jsonb_agg(jsonb_build_object('id', r.id, 'label', r.status || ': ' || left(r.reason, 60)) order by r.created_at desc), '[]') from policy_revisions r where r.policy = p.id and r.status not in ('Not adopted', 'Withdrawn')))
        order by array_position(array['Confirmed', 'Legal review', 'Possible', 'Dismissed', 'Closed'], f.status), p.code), '[]')
      from governance_policy_findings f join board_policies p on p.id = f.policy left join policy_versions v on v.policy = p.id and v.status = 'In force' left join governance_changes c on c.id = f.change),
    'policy_choices', (select coalesce(jsonb_agg(jsonb_build_object('id', p.id, 'label', p.code || ' (' || p.kind || ') ' || p.title) order by p.code), '[]') from board_policies p where p.status = 'In force'))
   where _gov_can('governance.view')
$$;

-- ------------------------------------------------------------------ the command center
do $$
declare d text := pg_get_functiondef('governance_command_center()'::regprocedure); n int := length(d);
begin
  d := replace(d, $x$        union all select jsonb_build_object('rank', 6, 'kind', 'Due soon',$x$,
    $x$        union all select jsonb_build_object('rank', 3, 'kind', 'Change in law', 'title', format('%s %s and has no reviewed impact assessment', lc.reference,
                   case when lc.effective_on < _gov_today() then 'took effect ' else 'takes effect ' end || to_char(lc.effective_on, 'FMMonth FMDD, YYYY')),
                 'why', format('A verified %s. A person writes what it means for the district and legal review is recorded. K12 Stack does not say what the law requires.', lower(lc.kind)), 'link', 'law-changes')
          from governance_changes lc where lc.status = 'Verified' and _gov_change_binding(lc.kind) and lc.effective_on <= _gov_today() + 90
           and not exists (select 1 from governance_impacts li where li.change = lc.id and li.status in ('Reviewed', 'Closed'))
        union all select jsonb_build_object('rank', 5, 'kind', 'Policy audit', 'title', format('%s adopted polic%s contain words from a verified change in law', pf.n, case when pf.n = 1 then 'y' else 'ies' end),
                 'why', 'A word search found them. Whether a policy needs to change is for counsel; a person records the answer.', 'link', 'policy-audit')
          from (select count(distinct policy) n from governance_policy_findings where status = 'Possible') pf where pf.n > 0
        union all select jsonb_build_object('rank', 6, 'kind', 'Due soon',$x$);
  d := replace(d, $x$    'requirements', (select jsonb_build_object('verified',$x$,
    $x$    'watch', jsonb_build_object(
        'to_verify', (select count(*) from governance_changes where status = 'Recorded'),
        'in_legal_review', (select count(*) from governance_impacts where status = 'Legal review'),
        'possible_findings', (select count(*) from governance_policy_findings where status = 'Possible')),
    'requirements', (select jsonb_build_object('verified',$x$);
  if length(d) < n + 800 then raise exception 'governance_command_center did not take the law watch lines'; end if;
  execute d;
end $$;

grant execute on function save_law_change(uuid, jsonb), verify_law_change(uuid), set_aside_law_change(uuid, text), save_impact(uuid, jsonb), set_impact_policy(uuid, uuid, boolean),
  move_impact(uuid, text, text), add_impact_obligation(uuid, text, date), run_policy_audit(), raise_policy_finding(uuid, text, uuid), decide_policy_finding(uuid, text, text, text),
  link_finding_revision(uuid, uuid), governance_law_changes(), governance_law_change(uuid), governance_policy_audit() to authenticated;
select _hand_functions_to_app();
