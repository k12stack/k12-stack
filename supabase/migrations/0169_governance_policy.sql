-- 0169 Board and Governance Stack, phase 3: the policy library (docs/work-orders/2026-12-05-governance.md).
--
-- The district's policies by code and type, every version the Board adopted, a review cycle, and proposed revisions
-- that travel to the Board as agenda items.
--
--   * An adopted version is never overwritten. A change is a revision: a separate proposed text, shown against the
--     adopted text. It becomes a new version only when a person records the carried Board motion that adopted it.
--     The version it replaces stays on file, marked superseded.
--   * A revision is a proposal whatever its origin. A model policy update from an association, a change in law or an
--     audit finding is recorded as where the revision came from. None of them is treated as binding on the district.
--   * Nothing here writes policy text. A person drafts a revision. Nothing here says whether a policy is lawful.
--   * How often a policy is reviewed is the district's choice, per policy. No law is cited for it.

insert into authority_rules (action, role_min, level_min, note, org_id)
select 'governance.policy.manage', 'Specialist', null, 'Board Services: file adopted policies, set owners and review cycles, record reviews', o.id from organizations o
 where not exists (select 1 from authority_rules r where r.org_id = o.id and r.action = 'governance.policy.manage');
update authority_rules set department = 'board_services' where action = 'governance.policy.manage' and department is null
   and exists (select 1 from org_units u where u.org_id = authority_rules.org_id and u.id = 'board_services');

insert into settings (org_id, key, value, basis, category, label, value_type, owner)
select o.id, v.key, v.value, v.basis, 'Governance', v.label, v.value_type, 'department:board_services'
  from organizations o, (values
  ('governance_policy_legal_review_required', 'true'::jsonb, 'A district choice. No law sets it. When on, a proposed policy revision cannot go to the Board until a person records that legal review happened.', 'Policy revisions need a recorded legal review before they go to the Board', 'boolean'),
  ('governance_policy_review_months', '36'::jsonb, 'A district choice. No law sets it. Used for a policy that has no review cycle of its own.', 'Months between reviews of a policy, unless the policy sets its own', 'number')
  ) v(key, value, basis, label, value_type)
 where not exists (select 1 from settings s where s.org_id = o.id and s.key = v.key);

create table board_policies (
  id uuid primary key default gen_random_uuid(),
  code text not null, kind text not null default 'Local' check (kind in ('Legal', 'Local', 'Regulation', 'Exhibit')), title text not null,
  department text, owner uuid references people(id), review_months int check (review_months is null or review_months between 1 and 240),
  last_reviewed_on date, next_review_on date, status text not null default 'In force' check (status in ('In force', 'Retired')),
  sample boolean not null default false, created_by uuid references people(id), created_at timestamptz not null default now()
);
create table policy_versions (
  id uuid primary key default gen_random_uuid(),
  policy uuid not null references board_policies(id), version_no int not null, body text,
  adopted_on date, adopted_motion uuid references board_motions(id), document uuid references documents(id), source_note text,
  status text not null default 'In force' check (status in ('In force', 'Superseded')), superseded_at timestamptz,
  filed_by uuid references people(id), filed_at timestamptz not null default now()
);
create table policy_revisions (
  id uuid primary key default gen_random_uuid(),
  policy uuid not null references board_policies(id), base_version uuid not null references policy_versions(id), proposed_body text not null, reason text not null,
  origin text not null default 'District' check (origin in ('District', 'Model policy update', 'Change in law', 'Audit or review', 'Board directive')), origin_note text,
  status text not null default 'Draft' check (status in ('Draft', 'Legal review', 'Ready for the Board', 'With the Board', 'Adopted', 'Not adopted', 'Withdrawn')),
  legal_reviewed_by uuid references people(id), legal_reviewed_at timestamptz, legal_note text,
  agenda_item uuid references agenda_items(id), adopted_motion uuid references board_motions(id), resulting_version uuid references policy_versions(id),
  closed_note text, sample boolean not null default false, drafted_by uuid references people(id), created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
select _org_table(t) from unnest(array['board_policies', 'policy_versions', 'policy_revisions']::regclass[]) t;
select _legal_hold_guard_on(t) from unnest(array['board_policies', 'policy_versions', 'policy_revisions']::regclass[]) t;
create unique index board_policies_code on board_policies (org_id, upper(code), kind);
create unique index policy_versions_no on policy_versions (org_id, policy, version_no);
create unique index policy_versions_in_force on policy_versions (org_id, policy) where status = 'In force';
create index on policy_revisions (policy, status);
revoke select on board_policies, policy_versions, policy_revisions from authenticated;

-- What the Board adopted stays as it read. Whatever path a write takes, the text, the date and the place in the
-- sequence of a filed version do not change.
create or replace function _policy_version_fixed() returns trigger language plpgsql set search_path = public as $$
begin
  if new.body is distinct from old.body or new.adopted_on is distinct from old.adopted_on or new.policy <> old.policy or new.version_no <> old.version_no
     or new.adopted_motion is distinct from old.adopted_motion then
    raise exception 'An adopted policy version is not changed. Propose a revision.' using errcode = 'P0001';
  end if;
  return new;
end $$;
create trigger policy_version_fixed before update on policy_versions for each row execute function _policy_version_fixed();

create or replace function _gov_review_months(p_months int) returns int language sql stable security definer set search_path = public as $$
  select coalesce(p_months, (_setting('governance_policy_review_months') #>> '{}')::int, 36)
$$;

-- ------------------------------------------------------------------ filing what the Board already adopted
create or replace function file_policy(p_code text, p_kind text, p_title text, p_body text default null, p_adopted_on date default null, p_review_months int default null,
  p_department text default null, p_document uuid default null, p_source_note text default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('governance.policy.manage', 'board_services'); id_ uuid; k text := initcap(lower(coalesce(nullif(trim(p_kind), ''), 'Local')));
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if length(coalesce(trim(p_code), '')) < 1 or length(coalesce(trim(p_title), '')) < 3 then return refuse('governance.policy.manage', 'A policy needs its code and its title.'); end if;
  if k not in ('Legal', 'Local', 'Regulation', 'Exhibit') then return refuse('governance.policy.manage', 'A policy is Legal, Local, Regulation or Exhibit.'); end if;
  if p_adopted_on > current_date then return refuse('governance.policy.manage', 'The date on a filed policy is not in the future. A change that is not adopted yet is a revision.'); end if;
  if exists (select 1 from board_policies where upper(code) = upper(trim(p_code)) and kind = k) then
    return refuse('governance.policy.manage', 'That policy is already on file. A change to it is proposed as a revision and adopted by the Board; the filed text is not replaced.'); end if;
  if p_document is not null and not exists (select 1 from documents where id = p_document) then return refuse('governance.policy.manage', 'File the document first.'); end if;
  insert into board_policies (code, kind, title, department, review_months, last_reviewed_on, created_by)
    values (upper(trim(p_code)), k, trim(p_title), nullif(trim(p_department), ''), p_review_months, p_adopted_on, current_person_id()) returning id into id_;
  update board_policies p set next_review_on = (coalesce(p_adopted_on, current_date) + make_interval(months => _gov_review_months(p.review_months)))::date where p.id = id_;
  insert into policy_versions (policy, version_no, body, adopted_on, document, source_note, filed_by)
    values (id_, 1, nullif(trim(p_body), ''), p_adopted_on, p_document, nullif(trim(p_source_note), ''), current_person_id());
  return a || jsonb_build_object('id', id_);
end $$;

-- Who owns it and how often it is reviewed. Never the text.
create or replace function save_policy(p_id uuid, p_fields jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('governance.policy.manage', 'board_services'); f jsonb := coalesce(p_fields, '{}');
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if not exists (select 1 from board_policies where id = p_id) then return refuse('governance.policy.manage', 'No such policy.'); end if;
  if f ? 'body' or f ? 'text' then return refuse('governance.policy.manage', 'The text of an adopted policy is not edited. Propose a revision.'); end if;
  if f ->> 'status' = 'Retired' and length(coalesce(trim(f ->> 'note'), '')) < 5 then return refuse('governance.policy.manage', 'Say what Board action retired it.'); end if;
  update board_policies set
    title = coalesce(nullif(trim(f ->> 'title'), ''), title),
    department = case when f ? 'department' then nullif(trim(f ->> 'department'), '') else department end,
    owner = case when f ? 'owner' then nullif(f ->> 'owner', '')::uuid else owner end,
    review_months = case when f ? 'review_months' then nullif(f ->> 'review_months', '')::int else review_months end,
    next_review_on = case when f ? 'next_review_on' then nullif(f ->> 'next_review_on', '')::date else next_review_on end,
    status = case when f ->> 'status' in ('In force', 'Retired') then f ->> 'status' else status end
  where id = p_id;
  if f ->> 'status' = 'Retired' then perform write_audit('governance.policy.retired', 'Allowed', format('%s: %s', (select code || ' (' || kind || ')' from board_policies where id = p_id), trim(f ->> 'note'))); end if;
  return a;
exception when invalid_text_representation or invalid_datetime_format or datetime_field_overflow or check_violation then
  return jsonb_build_object('allowed', false, 'reason', 'One of the values can''t be read.');
end $$;

-- A person read the policy and found it needs no change. The next review moves out by the policy's cycle.
create or replace function record_policy_review(p_policy uuid, p_note text) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('governance.policy.manage', 'board_services'); p board_policies;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into p from board_policies where id = p_policy;
  if not found then return refuse('governance.policy.manage', 'No such policy.'); end if;
  if length(coalesce(trim(p_note), '')) < 5 then return refuse('governance.policy.manage', 'Say who reviewed it and what they found. K12 Stack records the review; it does not perform one.'); end if;
  update board_policies set last_reviewed_on = current_date, next_review_on = (current_date + make_interval(months => _gov_review_months(p.review_months)))::date where id = p_policy;
  perform write_audit('governance.policy.reviewed', 'Allowed', format('%s (%s): %s', p.code, p.kind, trim(p_note)));
  return a || jsonb_build_object('next_review_on', (select next_review_on from board_policies where id = p_policy));
end $$;

-- ------------------------------------------------------------------ revisions
create or replace function save_policy_revision(p_id uuid, p_fields jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('governance.item.prepare', 'board_services'); f jsonb := coalesce(p_fields, '{}'); id_ uuid; r policy_revisions; v policy_versions;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if f ? 'origin' and f ->> 'origin' not in ('District', 'Model policy update', 'Change in law', 'Audit or review', 'Board directive') then return refuse('governance.item.prepare', 'That is not an origin.'); end if;
  if p_id is null then
    select * into v from policy_versions where policy = nullif(f ->> 'policy', '')::uuid and status = 'In force';
    if not found then return refuse('governance.item.prepare', 'Pick the policy this revision would change.'); end if;
    if (select status from board_policies where id = v.policy) = 'Retired' then return refuse('governance.item.prepare', 'That policy is retired.'); end if;
    if length(coalesce(trim(f ->> 'proposed_body'), '')) < 10 or length(coalesce(trim(f ->> 'reason'), '')) < 5 then return refuse('governance.item.prepare', 'A revision needs the proposed text and the reason for it.'); end if;
    if exists (select 1 from policy_revisions where policy = v.policy and status in ('Draft', 'Legal review', 'Ready for the Board', 'With the Board')) then
      return refuse('governance.item.prepare', 'This policy already has a revision in progress. Finish or withdraw it first, so the Board sees one proposal against one adopted text.'); end if;
    insert into policy_revisions (policy, base_version, proposed_body, reason, origin, origin_note, drafted_by)
      values (v.policy, v.id, f ->> 'proposed_body', trim(f ->> 'reason'), coalesce(f ->> 'origin', 'District'), nullif(trim(f ->> 'origin_note'), ''), current_person_id()) returning id into id_;
    return a || jsonb_build_object('id', id_);
  end if;
  select * into r from policy_revisions where id = p_id;
  if not found then return refuse('governance.item.prepare', 'No such revision.'); end if;
  if r.status <> 'Draft' then return refuse('governance.item.prepare', 'Only a draft is edited. Return it to draft to change it; a review of the earlier text no longer counts.'); end if;
  update policy_revisions set proposed_body = coalesce(nullif(f ->> 'proposed_body', ''), proposed_body), reason = coalesce(nullif(trim(f ->> 'reason'), ''), reason),
    origin = coalesce(f ->> 'origin', origin), origin_note = case when f ? 'origin_note' then nullif(trim(f ->> 'origin_note'), '') else origin_note end, updated_at = now() where id = p_id;
  return a || jsonb_build_object('id', p_id);
exception when invalid_text_representation then return jsonb_build_object('allowed', false, 'reason', 'One of the ids can''t be read.');
end $$;

-- Draft -> Legal review -> Ready for the Board, back to Draft, or withdrawn. Going to the Board and adoption have their own functions.
create or replace function move_policy_revision(p_revision uuid, p_to text, p_note text default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare r policy_revisions; a jsonb; act text; need_legal boolean := coalesce((_setting('governance_policy_legal_review_required') #>> '{}')::boolean, true);
begin
  select * into r from policy_revisions where id = p_revision;
  if not found then return refuse('governance.item.prepare', 'No such revision.'); end if;
  act := case when r.status = 'Legal review' and p_to = 'Ready for the Board' then 'governance.item.legal_review' else 'governance.item.prepare' end;
  -- no one records the legal review of a revision they drafted
  a := authorize(act, 'board_services', null, case when act = 'governance.item.legal_review' then array[r.drafted_by] end);
  if not (a ->> 'allowed')::boolean then return a; end if;
  if r.status in ('Adopted', 'Not adopted', 'Withdrawn') then return refuse(act, 'That revision is closed.'); end if;
  if p_to = 'Legal review' and r.status = 'Draft' then
    update policy_revisions set status = 'Legal review', updated_at = now() where id = p_revision;
  elsif p_to = 'Ready for the Board' and r.status = 'Legal review' then
    if length(coalesce(trim(p_note), '')) < 5 then return refuse(act, 'Say who reviewed it and what they concluded. K12 Stack records the review; it does not perform one.'); end if;
    update policy_revisions set status = 'Ready for the Board', legal_reviewed_by = current_person_id(), legal_reviewed_at = now(), legal_note = trim(p_note), updated_at = now() where id = p_revision;
  elsif p_to = 'Ready for the Board' and r.status = 'Draft' then
    if need_legal then return refuse(act, 'The district requires a recorded legal review before a policy revision goes to the Board. Send it to legal review.'); end if;
    update policy_revisions set status = 'Ready for the Board', updated_at = now() where id = p_revision;
  elsif p_to = 'Draft' and r.status in ('Legal review', 'Ready for the Board') then
    update policy_revisions set status = 'Draft', legal_reviewed_by = null, legal_reviewed_at = null, legal_note = null, updated_at = now() where id = p_revision;
  elsif p_to = 'Withdrawn' then
    if length(coalesce(trim(p_note), '')) < 5 then return refuse(act, 'Say why it is withdrawn.'); end if;
    if r.agenda_item is not null and exists (select 1 from agenda_items i join board_meetings m on m.id = i.meeting where i.id = r.agenda_item and m.status in ('Posted', 'Held')) then
      return refuse(act, 'This revision is on a posted agenda. The Board disposes of it at the meeting.'); end if;
    update policy_revisions set status = 'Withdrawn', closed_note = trim(p_note), updated_at = now() where id = p_revision;
    update agenda_items set status = 'Withdrawn', meeting = null, section = null, updated_at = now() where id = r.agenda_item;
  else
    return refuse(act, format('A revision that is "%s" does not move to "%s".', r.status, coalesce(p_to, '')));
  end if;
  return a;
end $$;

-- The revision becomes an item for the Board. It is on no agenda until a person places it.
create or replace function send_revision_to_board(p_revision uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('governance.agenda.build', 'board_services'); r policy_revisions; p board_policies; id_ uuid;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into r from policy_revisions where id = p_revision;
  if not found or r.status <> 'Ready for the Board' then return refuse('governance.agenda.build', 'A revision goes to the Board once it is ready for the Board.'); end if;
  select * into p from board_policies where id = r.policy;
  insert into agenda_items (title, action_type, department, summary, recommendation, policy_refs, status, source_kind, source_ref, basis, needs_legal_review, legal_reviewed_by, legal_reviewed_at, legal_note, created_by, requested_by, sample)
    values (format('Proposed revision to policy %s (%s): %s', p.code, upper(p.kind), p.title), 'approval', coalesce(p.department, 'Board Services and Governance'), r.reason,
      format('Adopt the proposed revision to policy %s (%s).', p.code, upper(p.kind)), p.code || ' (' || upper(p.kind) || ')', 'In preparation', 'policy_revision', r.id::text,
      'A policy changes only by Board action. This item carries the proposed text against the adopted text.', r.legal_reviewed_at is not null, r.legal_reviewed_by, r.legal_reviewed_at, r.legal_note, r.drafted_by, current_person_id(), r.sample)
    returning id into id_;
  update policy_revisions set status = 'With the Board', agenda_item = id_, updated_at = now() where id = p_revision;
  perform _publish('governance.item.proposed', jsonb_build_object('item', id_, 'source', 'policy_revision', 'ref', r.id), null);
  return a || jsonb_build_object('item', id_);
end $$;

-- The Board acted. A person picks the motion recorded on this revision's agenda item. A carried motion files the
-- proposed text as the next version; the version it replaces stays, superseded. Any other outcome closes the revision.
create or replace function record_policy_action(p_revision uuid, p_motion uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare r policy_revisions; a jsonb; mo board_motions; p board_policies; v_ uuid; n int; d date;
begin
  select * into r from policy_revisions where id = p_revision;
  if not found then return refuse('governance.record', 'No such revision.'); end if;
  a := authorize('governance.record', 'board_services', null, array[r.drafted_by]);      -- not by the person who drafted it
  if not (a ->> 'allowed')::boolean then return a; end if;
  if r.status <> 'With the Board' then return refuse('governance.record', 'This revision is not with the Board.'); end if;
  select * into mo from board_motions where id = p_motion;
  if not found or mo.struck_at is not null or mo.item is distinct from r.agenda_item then
    return refuse('governance.record', 'Pick the motion recorded on this revision''s agenda item. A policy changes only by the Board''s recorded action.'); end if;
  if mo.outcome = 'Tabled' then return refuse('governance.record', 'The Board tabled it. The revision stays with the Board.'); end if;
  if mo.outcome <> 'Carried' then
    update policy_revisions set status = 'Not adopted', adopted_motion = p_motion, closed_note = 'The motion ' || lower(mo.outcome) || '.', updated_at = now() where id = p_revision;
    return a || jsonb_build_object('adopted', false);
  end if;
  select * into p from board_policies where id = r.policy;
  if (select id from policy_versions where policy = r.policy and status = 'In force') is distinct from r.base_version then
    return refuse('governance.record', 'The adopted text changed after this revision was drafted. It can''t be filed against a text the Board did not see.'); end if;
  select meeting_date into d from board_meetings where id = mo.meeting;
  select coalesce(max(version_no), 0) + 1 into n from policy_versions where policy = r.policy;
  update policy_versions set status = 'Superseded', superseded_at = now() where id = r.base_version;
  insert into policy_versions (policy, version_no, body, adopted_on, adopted_motion, source_note, filed_by)
    values (r.policy, n, r.proposed_body, d, p_motion, nullif(concat_ws(': ', r.origin, r.origin_note), ''), current_person_id()) returning id into v_;
  update policy_revisions set status = 'Adopted', adopted_motion = p_motion, resulting_version = v_, updated_at = now() where id = p_revision;
  update board_policies set last_reviewed_on = d, next_review_on = (d + make_interval(months => _gov_review_months(p.review_months)))::date where id = r.policy;
  perform _publish('governance.policy.adopted', jsonb_build_object('policy', r.policy, 'code', p.code, 'kind', p.kind, 'version', n, 'motion', p_motion, 'adopted_on', d), null);
  return a || jsonb_build_object('adopted', true, 'version', n);
end $$;

-- ------------------------------------------------------------------ what the screens read
create or replace function governance_policies(p_q text default null) returns jsonb language sql stable security definer set search_path = public as $$
  with q as (select nullif(lower(trim(p_q)), '') s)
  select jsonb_build_object('allowed', true, 'can_manage', _gov_can('governance.policy.manage'), 'can_prepare', _gov_can('governance.item.prepare'), 'q', (select s from q),
    'counts', (select jsonb_build_object('in_force', count(*) filter (where status = 'In force'), 'review_due', count(*) filter (where status = 'In force' and next_review_on < current_date),
        'review_soon', count(*) filter (where status = 'In force' and next_review_on between current_date and current_date + 90),
        'no_text', (select count(*) from policy_versions v join board_policies b on b.id = v.policy where v.status = 'In force' and b.status = 'In force' and v.body is null),
        'revisions', (select count(*) from policy_revisions where status in ('Draft', 'Legal review', 'Ready for the Board', 'With the Board'))) from board_policies),
    'policies', (select coalesce(jsonb_agg(jsonb_build_object('id', p.id, 'code', p.code, 'kind', p.kind, 'section', left(p.code, 1), 'title', p.title, 'department', p.department, 'status', p.status,
        'adopted_on', v.adopted_on, 'version', v.version_no, 'has_text', v.body is not null, 'next_review_on', p.next_review_on, 'review_days', p.next_review_on - current_date, 'sample', p.sample,
        'revision', (select r.status from policy_revisions r where r.policy = p.id and r.status in ('Draft', 'Legal review', 'Ready for the Board', 'With the Board') limit 1),
        'found_in', case when (select s from q) is null then null when position((select s from q) in lower(p.code || ' ' || p.title)) > 0 then 'title' else 'text' end) order by p.code, p.kind), '[]')
      from board_policies p join policy_versions v on v.policy = p.id and v.status = 'In force'
      where (select s from q) is null or position((select s from q) in lower(p.code || ' ' || p.title)) > 0 or position((select s from q) in lower(coalesce(v.body, ''))) > 0))
   where _gov_can('governance.view')
$$;

create or replace function governance_policy(p_id uuid default null) returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('allowed', true, 'can_manage', _gov_can('governance.policy.manage'), 'can_prepare', _gov_can('governance.item.prepare'), 'can_legal', _gov_can('governance.item.legal_review'),
    'can_build', _gov_can('governance.agenda.build'), 'can_record', _gov_can('governance.record'),
    'legal_required', coalesce((_setting('governance_policy_legal_review_required') #>> '{}')::boolean, true),
    'people', (select coalesce(jsonb_agg(jsonb_build_object('value', id, 'label', full_name || coalesce(', ' || title, '')) order by full_name), '[]') from people where active and level between 1 and 5),
    'policy', (select jsonb_build_object('id', p.id, 'code', p.code, 'kind', p.kind, 'title', p.title, 'department', p.department, 'owner_id', p.owner, 'owner', (select full_name from people where id = p.owner),
        'review_months', p.review_months, 'review_months_used', _gov_review_months(p.review_months), 'last_reviewed_on', p.last_reviewed_on, 'next_review_on', p.next_review_on, 'review_days', p.next_review_on - current_date,
        'status', p.status, 'sample', p.sample) from board_policies p where p.id = p_id),
    'versions', (select coalesce(jsonb_agg(jsonb_build_object('id', v.id, 'no', v.version_no, 'status', v.status, 'adopted_on', v.adopted_on, 'body', v.body, 'source_note', v.source_note, 'has_document', v.document is not null,
        'motion', (select mo.motion from board_motions mo where mo.id = v.adopted_motion), 'meeting', (select mo.meeting from board_motions mo where mo.id = v.adopted_motion)) order by v.version_no desc), '[]')
      from policy_versions v where v.policy = p_id),
    'revisions', (select coalesce(jsonb_agg(jsonb_build_object('id', r.id, 'status', r.status, 'reason', r.reason, 'origin', r.origin, 'origin_note', r.origin_note, 'proposed_body', r.proposed_body,
        'base_no', (select version_no from policy_versions where id = r.base_version), 'base_body', (select body from policy_versions where id = r.base_version),
        'drafted_by', (select full_name from people where id = r.drafted_by), 'mine', r.drafted_by = current_person_id(), 'created_at', r.created_at,
        'legal_note', r.legal_note, 'legal_by', (select full_name from people where id = r.legal_reviewed_by), 'legal_at', r.legal_reviewed_at, 'closed_note', r.closed_note, 'sample', r.sample,
        'item', r.agenda_item, 'item_meeting', (select i.meeting from agenda_items i where i.id = r.agenda_item),
        'item_date', (select m.meeting_date from agenda_items i join board_meetings m on m.id = i.meeting where i.id = r.agenda_item),
        'motions', (select coalesce(jsonb_agg(jsonb_build_object('value', mo.id, 'label', mo.outcome || ': ' || left(mo.motion, 80)) order by mo.recorded_at), '[]') from board_motions mo where mo.item = r.agenda_item and mo.struck_at is null))
      order by r.created_at desc), '[]') from policy_revisions r where r.policy = p_id))
   where _gov_can('governance.view')
$$;

-- the command center counts policies and puts the overdue reviews and the waiting revisions on the attention list
do $$
declare d text := pg_get_functiondef('governance_command_center()'::regprocedure); n int := length(d);
begin
  d := replace(d, $x$        union all select jsonb_build_object('rank', 6, 'kind', 'Due soon',$x$,
    $x$        union all select jsonb_build_object('rank', 5, 'kind', 'Policy', 'title', format('Policy %s (%s) was due for review %s', bp.code, upper(bp.kind), to_char(bp.next_review_on, 'FMMonth FMDD, YYYY')),
                 'why', format('The district reviews this policy every %s months. Last reviewed %s.', _gov_review_months(bp.review_months), coalesce(to_char(bp.last_reviewed_on, 'FMMonth FMDD, YYYY'), 'never')), 'link', 'policies?p=' || bp.id)
          from board_policies bp where bp.status = 'In force' and bp.next_review_on < current_date
        union all select jsonb_build_object('rank', 5, 'kind', 'Policy', 'title', format('A revision to policy %s (%s) is %s', bp.code, upper(bp.kind), lower(pr.status)),
                 'why', case pr.status when 'Legal review' then 'It waits for a person to record the legal review.' else 'It is ready and has not been sent to the Board.' end, 'link', 'policies?p=' || bp.id)
          from policy_revisions pr join board_policies bp on bp.id = pr.policy where pr.status in ('Legal review', 'Ready for the Board')
        union all select jsonb_build_object('rank', 6, 'kind', 'Due soon',$x$);
  d := replace(d, $x$    'requirements', (select jsonb_build_object('verified',$x$,
    $x$    'policies', (select jsonb_build_object('in_force', count(*) filter (where status = 'In force'), 'review_due', count(*) filter (where status = 'In force' and next_review_on < current_date),
                     'revisions', (select count(*) from policy_revisions where status in ('Draft', 'Legal review', 'Ready for the Board', 'With the Board'))) from board_policies),
    'requirements', (select jsonb_build_object('verified',$x$);
  if length(d) < n + 500 then raise exception 'governance_command_center did not take the policies'; end if;
  execute d;
end $$;

do $$
declare d text := pg_get_functiondef('_import_row'::regproc);
begin
  if position('when ''board_policies''' in d) = 0 then
    d := replace(d, $x$    when 'student_families' then$x$, $x$    when 'board_policies' then
      perform _ok(file_policy(_cell(r,'code'), _cell(r,'kind'), _cell(r,'title'), _cell(r,'text'), _cell(r,'adopted_on')::date, _cell(r,'review_months')::int, _cell(r,'department'), null, _cell(r,'source_note')));
      return 'Policy ' || _cell(r,'code');
    when 'student_families' then$x$);
    if position('when ''board_policies''' in d) = 0 then raise exception '_import_row did not take the policies kind'; end if;
    execute d;
  end if;
end $$;

insert into import_kinds (kind, title, description, who, columns, sort) values
  ('board_policies', 'Board policies', 'Policies the Board has already adopted, as they read today. A policy already on file is not replaced: a change is proposed as a revision.', 'Board Services (Specialist and above)', '[{"name": "code", "required": true, "type": "text", "help": "The policy code.", "example": "CH"}, {"name": "kind", "required": false, "type": "Legal | Local | Regulation | Exhibit", "help": "Default Local.", "example": "Local"}, {"name": "title", "required": true, "type": "text", "help": "", "example": "Purchasing and acquisition"}, {"name": "adopted_on", "required": false, "type": "date", "help": "The date on the adopted policy.", "example": "2024-08-19"}, {"name": "review_months", "required": false, "type": "number", "help": "Months between reviews. Blank uses the district setting.", "example": "36"}, {"name": "department", "required": false, "type": "text", "help": "The department that owns it.", "example": "Purchasing"}, {"name": "text", "required": false, "type": "text", "help": "The adopted text. Blank is allowed; the policy then shows as having no text on file.", "example": ""}, {"name": "source_note", "required": false, "type": "text", "help": "Where this copy came from.", "example": "Policy manual, August 2024"}]'::jsonb, 73)
on conflict (kind) do update set title = excluded.title, description = excluded.description, who = excluded.who, columns = excluded.columns, sort = excluded.sort;

grant execute on function file_policy(text, text, text, text, date, int, text, uuid, text), save_policy(uuid, jsonb), record_policy_review(uuid, text), save_policy_revision(uuid, jsonb),
  move_policy_revision(uuid, text, text), send_revision_to_board(uuid), record_policy_action(uuid, uuid), governance_policies(text), governance_policy(uuid) to authenticated;
select _hand_functions_to_app();
