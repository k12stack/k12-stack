-- 0173 Board and Governance Stack, phase 7: the Chief of Staff workspace (docs/work-orders/2026-12-05-governance.md).
--
-- A morning briefing, a briefing before each meeting, a risk radar, checks on a packet before it is published, and a view
-- of the work already scheduled. All of it is assembled from the district's own records by fixed rules.
--
--   * No model writes any of this. Each line is a count or a record, and each risk names the rule that raised it and the
--     records behind it. Where a rule rests on law, the citation comes from the requirements register, and only while the
--     register holds it as verified.
--   * Nothing here predicts. "Workload" is what is already on the calendar, set beside what recent meetings carried.
--     "Questions" are the ones trustees have actually asked. Nothing scores, ranks or profiles a trustee.
--   * Nothing here acts. It publishes no agenda, approves nothing and sends nothing but one notice a morning to the people
--     who run Board Services, saying how many things need attention. They can turn it off like any other notice.
--   * The directive's AI agent, its autonomy levels and provider settings are not built: the platform already decides which
--     provider may see which data (ai_check, 0072), and no agent has anything it is allowed to do here yet.

insert into authority_rules (action, role_min, level_min, note, org_id)
select v.action, v.role_min, v.level_min, v.note, o.id from organizations o, (values
  ('governance.workspace.manage', 'Director', null::int, 'The head of Board Services keeps the list of executive priorities'),
  ('governance.workspace.manage', null, 4, 'A chief or the superintendent keeps the list of executive priorities')
  ) v(action, role_min, level_min, note)
 where not exists (select 1 from authority_rules r where r.org_id = o.id and r.action = v.action);
update authority_rules set department = 'board_services' where action = 'governance.workspace.manage' and role_min is not null and department is null
   and exists (select 1 from org_units u where u.org_id = authority_rules.org_id and u.id = 'board_services');

insert into notification_topics (topic, module, label, required, default_channels, subject, body, link) values
  ('governance.morning', 'governance', 'Governance: the morning briefing', false, '{inapp}', 'Governance this morning: {attention} to look at',
   '{attention} need attention and {deadlines} fall due in the next two weeks. Open the workspace for the list and the records behind each.', '#/governance/workspace')
on conflict (topic) do nothing;
insert into notification_templates (org_id, topic, subject, body)
select o.id, t.topic, t.subject, t.body from organizations o, notification_topics t where t.topic = 'governance.morning' on conflict do nothing;

-- ------------------------------------------------------------------ priorities
create table governance_priorities (
  id uuid primary key default gen_random_uuid(),
  kind text not null check (kind in ('Superintendent priority', 'Board priority', 'District initiative', 'Strategic plan commitment', 'Major project', 'Upcoming decision')),
  title text not null, department text, owner uuid references people(id), due_on date, target_meeting uuid references board_meetings(id),
  status text not null default 'Active' check (status in ('Active', 'Done', 'Dropped')), note text,
  sample boolean not null default false, created_by uuid references people(id), created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
select _org_table('governance_priorities');
select _legal_hold_guard_on('governance_priorities');
revoke select on governance_priorities from authenticated;

create or replace function save_priority(p_id uuid, p_fields jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('governance.workspace.manage', 'board_services'); f jsonb := coalesce(p_fields, '{}'); id_ uuid;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  if f ? 'kind' and f ->> 'kind' not in ('Superintendent priority', 'Board priority', 'District initiative', 'Strategic plan commitment', 'Major project', 'Upcoming decision') then
    return refuse('governance.workspace.manage', 'That is not a kind of priority.'); end if;
  if f ? 'status' and f ->> 'status' not in ('Active', 'Done', 'Dropped') then return refuse('governance.workspace.manage', 'A priority is active, done or dropped.'); end if;
  if nullif(f ->> 'owner', '') is not null and not exists (select 1 from people where id = (f ->> 'owner')::uuid) then return refuse('governance.workspace.manage', 'No such person.'); end if;
  if nullif(f ->> 'target_meeting', '') is not null and not exists (select 1 from board_meetings where id = (f ->> 'target_meeting')::uuid) then return refuse('governance.workspace.manage', 'No such meeting.'); end if;
  if p_id is null then
    if not (f ? 'kind') or length(coalesce(trim(f ->> 'title'), '')) < 3 then return refuse('governance.workspace.manage', 'A priority needs a kind and a title.'); end if;
    insert into governance_priorities (kind, title, created_by) values (f ->> 'kind', trim(f ->> 'title'), current_person_id()) returning id into id_;
  else
    id_ := p_id;
    if not exists (select 1 from governance_priorities where id = id_) then return refuse('governance.workspace.manage', 'No such priority.'); end if;
  end if;
  update governance_priorities set kind = coalesce(f ->> 'kind', kind), title = coalesce(nullif(trim(f ->> 'title'), ''), title),
    department = case when f ? 'department' then nullif(trim(f ->> 'department'), '') else department end,
    owner = case when f ? 'owner' then nullif(f ->> 'owner', '')::uuid else owner end,
    due_on = case when f ? 'due_on' then nullif(f ->> 'due_on', '')::date else due_on end,
    target_meeting = case when f ? 'target_meeting' then nullif(f ->> 'target_meeting', '')::uuid else target_meeting end,
    status = coalesce(f ->> 'status', status), note = case when f ? 'note' then nullif(trim(f ->> 'note'), '') else note end, updated_at = now()
   where id = id_;
  return a || jsonb_build_object('id', id_);
end $$;

-- ------------------------------------------------------------------ the risk radar
-- A citation from the register, only while the register holds the rule as verified.
create or replace function _gov_cite(p_key text) returns text language sql stable security definer set search_path = public as $$
  select authority from governance_requirements where key = p_key and status = 'VERIFIED'
$$;
-- Each row is one risk: the rule that raised it, in words, and the records behind it. Severity is by the rule, never a score.
create or replace function _gov_risks() returns table (area text, severity text, title text, rule text, link text, evidence jsonb)
language sql stable security definer set search_path = public as $$
  with t as (select _gov_today() d),
       up as (select m.*, _gov_post_by(m.meeting_date) post_by from board_meetings m, t where m.status in ('Planned', 'Posted') and m.meeting_date >= t.d),
       nxt as (select * from up order by meeting_date limit 1)
  -- a planned meeting whose notice is due, or can no longer be posted in time by the count this system uses
  select 'Meeting notice', case when u.post_by < t.d then 'High' else 'Medium' end,
         format('The %s %s meeting has no posted agenda; by this system''s count the notice %s', to_char(u.meeting_date, 'FMMonth FMDD'), lower(u.kind),
                case when u.post_by < t.d then 'had to be up by ' || to_char(u.post_by, 'FMMonth FMDD') when u.post_by = t.d then 'has to go up today' else 'has to be up by ' || to_char(u.post_by, 'FMMonth FMDD') end),
         concat_ws(' ', 'A planned meeting with no published agenda, three or fewer days before the last day to post.', _gov_cite('tx.oma.notice_time'), 'The count is conservative; counsel may read it otherwise.'),
         'agendas', jsonb_build_array(jsonb_build_object('label', format('%s meeting, %s', u.kind, to_char(u.meeting_date, 'FMMonth FMDD, YYYY')), 'detail', 'Last day to post: ' || to_char(u.post_by, 'FMMonth FMDD')))
    from up u, t where u.status = 'Planned' and u.kind <> 'Emergency' and u.post_by <= t.d + 3
  union all
  -- items on the next meeting that are not ready
  select 'Next meeting', case when n.meeting_date - t.d <= 7 then 'High' else 'Medium' end,
         format('%s item%s on the %s agenda %s not ready', count(*), case when count(*) = 1 then '' else 's' end, to_char(n.meeting_date, 'FMMonth FMDD'), case when count(*) = 1 then 'is' else 'are' end),
         'An item on the next meeting fails one or more of the readiness checks the district has turned on.', 'agendas',
         -- a closed-session item is counted and not named
         jsonb_agg(jsonb_build_object('label', case when i.action_type = 'closed' or s.kind = 'closed' then 'A closed-session item' else i.title end,
                   'detail', (select string_agg(x, '; ') from jsonb_array_elements_text(_gov_readiness(i.id) -> 'missing') x)) order by coalesce(s.position, 9999), i.position, i.title)
    from nxt n join agenda_items i on i.meeting = n.id left join agenda_sections s on s.id = i.section, t
   where i.status <> 'Withdrawn' and jsonb_array_length(_gov_readiness(i.id) -> 'missing') > 0
   group by n.meeting_date, t.d
  union all
  select 'Board directives', 'High', format('%s Board directive%s past due', count(*), case when count(*) = 1 then ' is' else 's are' end),
         'A directive the Board gave, with a due date that has passed, not reported back or done.', 'directives',
         jsonb_agg(jsonb_build_object('label', left(d.description, 120), 'detail', format('Due %s%s', to_char(d.due_on, 'FMMonth FMDD'), coalesce(', ' || d.department, ''))) order by d.due_on)
    from board_directives d, t where d.status in ('Open', 'In progress') and d.due_on < t.d having count(*) > 0
  union all
  select 'Governance calendar', case when bool_or(o.due_on < t.d) then 'High' else 'Medium' end,
         format('%s calendar entr%s overdue or due within two weeks', count(*), case when count(*) = 1 then 'y is' else 'ies are' end),
         'An entry on the governance calendar that is not done, due in the next 14 days or already past.', 'calendar',
         jsonb_agg(jsonb_build_object('label', o.title, 'detail', case when o.due_on < t.d then 'Was due ' else 'Due ' end || to_char(o.due_on, 'FMMonth FMDD')) order by o.due_on)
    from governance_obligations o, t where o.status not in ('Done', 'Not needed') and o.due_on <= t.d + 14 having count(*) > 0
  union all
  select 'Minutes', 'Medium', format('Minutes of %s meeting%s not approved though a later meeting has been held', count(*), case when count(*) = 1 then ' are' else 's are' end),
         'A held meeting with no approved minutes, when the Board has met again since. No deadline in law is cited for this.', 'meetings',
         jsonb_agg(jsonb_build_object('label', format('%s meeting, %s', m.kind, to_char(m.meeting_date, 'FMMonth FMDD, YYYY')),
                   'detail', coalesce((select 'Minutes: ' || lower(x.status) from meeting_minutes x where x.meeting = m.id order by x.drafted_at desc limit 1), 'No minutes drafted')) order by m.meeting_date)
    from board_meetings m where m.status = 'Held' and not exists (select 1 from meeting_minutes x where x.meeting = m.id and x.status = 'Approved')
     and exists (select 1 from board_meetings l where l.status = 'Held' and l.meeting_date > m.meeting_date) having count(*) > 0
  union all
  select 'Trustee questions', 'Medium', format('%s trustee question%s waited more than a week', count(*), case when count(*) = 1 then ' has' else 's have' end),
         'A question a trustee asked in the portal more than seven days ago, with no answer. The answer goes to every trustee.', 'trustee-questions',
         jsonb_agg(jsonb_build_object('label', left(q.question, 120), 'detail', format('Asked %s days ago', floor(extract(epoch from now() - q.asked_at) / 86400)::int)) order by q.asked_at)
    from trustee_questions q where q.status = 'Asked' and q.asked_at < now() - interval '7 days' having count(*) > 0
  union all
  select 'Change in law', case when c.effective_on <= t.d + 30 then 'High' else 'Medium' end,
         format('%s %s %s with no reviewed impact assessment', c.reference, case when c.effective_on < t.d then 'took effect' else 'takes effect' end, to_char(c.effective_on, 'FMMonth FMDD, YYYY')),
         format('A verified %s within 90 days of its effective date, with no assessment that has a recorded legal review.', lower(c.kind)), 'law-changes',
         jsonb_build_array(jsonb_build_object('label', c.title, 'detail', coalesce('Assessment: ' || (select case i.status when 'Legal review' then 'with legal review' else lower(i.status) end from governance_impacts i where i.change = c.id), 'No assessment started')))
    from governance_changes c, t where c.status = 'Verified' and _gov_change_binding(c.kind) and c.effective_on <= t.d + 90
     and not exists (select 1 from governance_impacts i where i.change = c.id and i.status in ('Reviewed', 'Closed'))
  union all
  select 'Policy', case when bool_or(f.risk = 'High') then 'High' else 'Medium' end,
         format('%s confirmed policy finding%s no revision', count(*), case when count(*) = 1 then ' has' else 's have' end),
         'Counsel''s answer was recorded as confirmed, and no revision of the policy is tied to the finding.', 'policy-audit',
         jsonb_agg(jsonb_build_object('label', p.code || ' ' || p.title, 'detail', coalesce(f.risk || ' risk. ', '') || coalesce(f.note, '')) order by p.code)
    from governance_policy_findings f join board_policies p on p.id = f.policy where f.status = 'Confirmed' and f.revision is null having count(*) > 0
  union all
  select 'Trustee training', 'Medium', format('%s trustee%s past the date for the open meetings course', count(*), case when count(*) = 1 then ' is' else 's are' end),
         concat_ws(' ', 'The course is not recorded as complete and the 90th day after the oath has passed.', _gov_cite('tx.oma.training')), 'training',
         jsonb_agg(jsonb_build_object('label', b.name, 'detail', 'Was due ' || to_char(_gov_oma_due(b.id), 'FMMonth FMDD, YYYY')) order by b.name)
    from board_members b, t where b.active and _gov_oma_due(b.id) < t.d and not _gov_oma_done(b.id) having count(*) > 0
  union all
  select 'Packets', 'Medium', format('%s published packet%s out of date', count(*), case when count(*) = 1 then ' is' else 's are' end),
         'The agenda was reopened or published again after the packet went to the trustees.', 'packets',
         jsonb_agg(jsonb_build_object('label', format('Packet %s, %s meeting', k.version, to_char(m.meeting_date, 'FMMonth FMDD')), 'detail', 'Built from agenda version ' || k.agenda_version))
    from board_packets k join board_meetings m on m.id = k.meeting, t where k.status = 'Published' and m.meeting_date >= t.d and _gov_packet_stale(k.id) having count(*) > 0
  union all
  select 'Priorities', 'Medium', format('%s priorit%s past the date set for it', count(*), case when count(*) = 1 then 'y is' else 'ies are' end),
         'An active priority whose date has passed.', 'workspace',
         jsonb_agg(jsonb_build_object('label', g.title, 'detail', g.kind || ', due ' || to_char(g.due_on, 'FMMonth FMDD')) order by g.due_on)
    from governance_priorities g, t where g.status = 'Active' and g.due_on < t.d having count(*) > 0
$$;

-- Dated things in the next p_days: one list, so the briefing and the notice count the same things.
create or replace function _gov_deadlines(p_days int) returns table (due date, what text, title text, link text)
language sql stable security definer set search_path = public as $$
  with t as (select _gov_today() d)
  select o.due_on, 'Calendar', o.title, 'calendar' from governance_obligations o, t where o.status not in ('Done', 'Not needed') and o.due_on between t.d and t.d + p_days
  union all select d.due_on, 'Board directive', left(d.description, 120), 'directives' from board_directives d, t where d.status in ('Open', 'In progress') and d.due_on between t.d and t.d + p_days
  union all select _gov_post_by(m.meeting_date), 'Last day to post', format('%s meeting of %s', m.kind, to_char(m.meeting_date, 'FMMonth FMDD')), 'agendas'
    from board_meetings m, t where m.status = 'Planned' and m.kind <> 'Emergency' and _gov_post_by(m.meeting_date) between t.d and t.d + p_days
  union all select m.meeting_date, 'Board meeting', format('%s meeting', m.kind), 'meetings' from board_meetings m, t where m.status in ('Planned', 'Posted') and m.meeting_date between t.d and t.d + p_days
  union all select c.effective_on, 'Law takes effect', c.reference || ': ' || c.title, 'law-changes' from governance_changes c, t where c.status = 'Verified' and _gov_change_binding(c.kind) and c.effective_on between t.d and t.d + p_days
  union all select p.next_review_on, 'Policy review', p.code || ' ' || p.title, 'policies' from board_policies p, t where p.status = 'In force' and p.next_review_on between t.d and t.d + p_days
  union all select _gov_oma_due(b.id), 'Trustee training', b.name || ': open meetings course', 'training' from board_members b, t where b.active and not _gov_oma_done(b.id) and _gov_oma_due(b.id) between t.d and t.d + p_days
  union all select g.due_on, g.kind, g.title, 'workspace' from governance_priorities g, t where g.status = 'Active' and g.due_on between t.d and t.d + p_days
$$;
revoke all on function _gov_cite(text), _gov_risks(), _gov_deadlines(int) from public, anon, authenticated;

-- ------------------------------------------------------------------ the workspace
create or replace function governance_workspace() returns jsonb language sql stable security definer set search_path = public as $$
  with t as (select _gov_today() d),
       nxt as (select m.* from board_meetings m, t where m.status in ('Planned', 'Posted') and m.meeting_date >= t.d order by m.meeting_date limit 1),
       up as (select m.* from board_meetings m, t where m.status in ('Planned', 'Posted') and m.meeting_date >= t.d),
       it as (select i.*, _gov_readiness(i.id) r, (i.action_type = 'closed' or coalesce(s.kind, '') = 'closed') closed, coalesce(s.position, 9999) spos
                from agenda_items i left join agenda_sections s on s.id = i.section where i.status <> 'Withdrawn' and i.meeting in (select id from up))
  select jsonb_build_object('allowed', true, 'can_manage', _gov_can('governance.workspace.manage'), 'today', (select d from t),
    'assembled', 'Assembled from the district''s records by fixed rules. No model wrote any of it, and nothing here predicts.',
    -- what changed since this time yesterday
    'changed', (select coalesce(jsonb_agg(jsonb_build_object('at', x.at, 'what', x.what, 'title', x.title, 'link', x.link) order by x.at desc), '[]') from (
        select i.created_at at, 'New item proposed' what, i.title, 'agendas' link from agenda_items i where i.created_at > now() - interval '24 hours' and i.status = 'Proposed'
        union all select q.asked_at, 'Trustee question', left(q.question, 120), 'trustee-questions' from trustee_questions q where q.asked_at > now() - interval '24 hours' and q.status = 'Asked'
        union all select m.published_at, 'Agenda published', format('%s meeting of %s', m.kind, to_char(m.meeting_date, 'FMMonth FMDD')), 'agendas' from board_meetings m where m.published_at > now() - interval '24 hours'
        union all select k.published_at, 'Packet published', format('%s meeting of %s', m.kind, to_char(m.meeting_date, 'FMMonth FMDD')), 'packets' from board_packets k join board_meetings m on m.id = k.meeting where k.published_at > now() - interval '24 hours'
        union all select x.approved_at, 'Minutes approved', format('%s meeting of %s', m.kind, to_char(m.meeting_date, 'FMMonth FMDD')), 'meetings' from meeting_minutes x join board_meetings m on m.id = x.meeting where x.approved_at > now() - interval '24 hours'
        union all select d.created_at, 'New Board directive', left(d.description, 120), 'directives' from board_directives d where d.created_at > now() - interval '24 hours'
        union all select c.verified_at, 'Change in law verified', c.reference || ': ' || c.title, 'law-changes' from governance_changes c where c.verified_at > now() - interval '24 hours'
        union all select c.created_at, 'Change in law recorded', c.reference || ': ' || c.title, 'law-changes' from governance_changes c where c.created_at > now() - interval '24 hours' and c.status = 'Recorded') x),
    'risks', (select coalesce(jsonb_agg(jsonb_build_object('area', r.area, 'severity', r.severity, 'title', r.title, 'rule', r.rule, 'link', r.link, 'evidence', r.evidence)
                order by (r.severity = 'High') desc, r.area, r.title), '[]') from _gov_risks() r),
    'deadlines', (select coalesce(jsonb_agg(jsonb_build_object('due', x.due, 'days', x.due - (select d from t), 'what', x.what, 'title', x.title, 'link', x.link) order by x.due, x.what, x.title), '[]') from _gov_deadlines(14) x),
    'next_meeting', (select jsonb_build_object('id', n.id, 'kind', n.kind, 'date', n.meeting_date, 'days', n.meeting_date - (select d from t), 'status', n.status, 'post_by', _gov_post_by(n.meeting_date),
        'items', (select count(*) from it where it.meeting = n.id), 'ready', (select count(*) from it where it.meeting = n.id and jsonb_array_length(it.r -> 'missing') = 0),
        'not_ready', (select coalesce(jsonb_agg(jsonb_build_object('id', it.id, 'title', case when it.closed then 'A closed-session item' else it.title end, 'department', it.department, 'missing', it.r -> 'missing')
                        order by it.spos, it.position, it.title), '[]') from it where it.meeting = n.id and jsonb_array_length(it.r -> 'missing') > 0),
        'packet', (select jsonb_build_object('status', k.status, 'version', k.version, 'out_of_date', _gov_packet_stale(k.id)) from board_packets k where k.meeting = n.id and k.status in ('Draft', 'Published') order by k.version desc limit 1)) from nxt n),
    'commitments', jsonb_build_object(
        'directives_open', (select count(*) from board_directives where status in ('Open', 'In progress')),
        'directives_overdue', (select count(*) from board_directives, t where status in ('Open', 'In progress') and due_on < t.d),
        'questions_waiting', (select count(*) from trustee_questions where status = 'Asked'),
        'legal_reviews', (select count(*) from governance_impacts where status = 'Legal review') + (select count(*) from governance_policy_findings where status = 'Legal review')),
    -- which departments still owe something: items not ready on a coming agenda, and open directives
    'departments', (select coalesce(jsonb_agg(jsonb_build_object('department', x.dep, 'items_not_ready', x.items, 'directives_open', x.dirs, 'directives_overdue', x.late) order by x.late desc, x.items desc, x.dep), '[]') from (
        select dep, sum(items) items, sum(dirs) dirs, sum(late) late from (
          select coalesce(nullif(trim(it.department), ''), 'No department named') dep, count(*) items, 0 dirs, 0 late from it where jsonb_array_length(it.r -> 'missing') > 0 group by 1
          union all select coalesce(nullif(trim(d.department), ''), 'No department named'), 0, count(*), count(*) filter (where d.due_on < (select d from t)) from board_directives d where d.status in ('Open', 'In progress') group by 1) u
        group by dep) x),
    'priorities', (select coalesce(jsonb_agg(jsonb_build_object('id', g.id, 'kind', g.kind, 'title', g.title, 'department', g.department, 'owner', g.owner, 'owner_name', p.full_name, 'due_on', g.due_on,
        'days', g.due_on - (select d from t), 'status', g.status, 'note', g.note, 'target_meeting', g.target_meeting, 'meeting_date', m.meeting_date, 'sample', g.sample)
        order by (g.status = 'Active') desc, g.due_on nulls last, g.title), '[]')
      from governance_priorities g left join people p on p.id = g.owner left join board_meetings m on m.id = g.target_meeting where g.status = 'Active' or g.updated_at > now() - interval '60 days'),
    -- what is already scheduled, beside what recent meetings carried. Not a prediction.
    'workload', jsonb_build_object(
        'usual_items', (select round(avg(n)) from (select (select count(*) from agenda_items i where i.meeting = m.id and i.status <> 'Withdrawn') n from board_meetings m where m.status = 'Held' order by m.meeting_date desc limit 6) x),
        'meetings_counted', (select count(*) from (select 1 from board_meetings m where m.status = 'Held' order by m.meeting_date desc limit 6) x),
        'meetings', (select coalesce(jsonb_agg(jsonb_build_object('id', u.id, 'kind', u.kind, 'date', u.meeting_date, 'status', u.status,
            'items', (select count(*) from it where it.meeting = u.id), 'approvals', (select count(*) from it where it.meeting = u.id and it.action_type = 'approval'),
            'amount', (select sum(it.amount) from it where it.meeting = u.id)) order by u.meeting_date), '[]') from up u),
        'unplaced', (select count(*) from agenda_items i where i.status in ('Proposed', 'In preparation') and i.meeting is null),
        'months', (select jsonb_agg(jsonb_build_object('month', to_char(ms, 'FMMonth YYYY'),
            'calendar', (select count(*) from governance_obligations o where o.status not in ('Done', 'Not needed') and o.due_on >= ms and o.due_on < ms + interval '1 month'),
            'directives', (select count(*) from board_directives d where d.status in ('Open', 'In progress') and d.due_on >= ms and d.due_on < ms + interval '1 month'),
            'policy_reviews', (select count(*) from board_policies p where p.status = 'In force' and p.next_review_on >= ms and p.next_review_on < ms + interval '1 month'),
            'meetings', (select count(*) from board_meetings m where m.status in ('Planned', 'Posted') and m.meeting_date >= ms and m.meeting_date < ms + interval '1 month')) order by ms)
          from (select generate_series(date_trunc('month', (select d from t)::timestamp), date_trunc('month', (select d from t)::timestamp) + interval '3 months', interval '1 month')::date ms) g)),
    'people', (select coalesce(jsonb_agg(jsonb_build_object('id', p.id, 'name', p.full_name) order by p.full_name), '[]') from people p where p.active and p.level between 2 and 5 and _gov_can('governance.workspace.manage')),
    'meeting_choices', (select coalesce(jsonb_agg(jsonb_build_object('id', u.id, 'label', u.kind || ', ' || to_char(u.meeting_date, 'FMMonth FMDD, YYYY')) order by u.meeting_date), '[]') from up u))
   where _gov_can('governance.view')
$$;

-- ------------------------------------------------------------------ the briefing before a meeting
create or replace function governance_meeting_briefing(p_meeting uuid default null) returns jsonb language sql stable security definer set search_path = public as $$
  with t as (select _gov_today() d),
       m as (select b.* from board_meetings b, t where case when p_meeting is not null then b.id = p_meeting else b.status in ('Planned', 'Posted') and b.meeting_date >= t.d end order by b.meeting_date limit 1),
       it as (select i.*, s.title section_title, s.kind section_kind, coalesce(s.position, 9999) spos, _gov_readiness(i.id) r,
                     (s.kind = 'closed' or i.action_type = 'closed') closed
                from agenda_items i left join agenda_sections s on s.id = i.section where i.meeting = (select id from m) and i.status <> 'Withdrawn')
  select coalesce((select jsonb_build_object('allowed', true,
      'assembled', 'Assembled from the district''s records by fixed rules. No model wrote any of it. It is a working paper for staff, not a record of the Board.',
      'meeting', jsonb_build_object('id', m.id, 'kind', m.kind, 'date', m.meeting_date, 'time', m.starts_at, 'place', m.place, 'status', m.status, 'days', m.meeting_date - (select d from t),
          'agenda_version', (select max(version) from agenda_versions v where v.meeting = m.id)),
      'choices', (select coalesce(jsonb_agg(jsonb_build_object('id', b.id, 'label', b.kind || ', ' || to_char(b.meeting_date, 'FMMonth FMDD, YYYY')) order by b.meeting_date), '[]')
                    from board_meetings b, t where b.status in ('Planned', 'Posted') and b.meeting_date >= t.d),
      'overview', jsonb_build_object('items', (select count(*) from it), 'approvals', (select count(*) from it where action_type = 'approval'), 'consent', (select count(*) from it where action_type = 'consent'),
          'closed', (select count(*) from it where closed), 'ready', (select count(*) from it where jsonb_array_length(r -> 'missing') = 0)),
      -- a closed-session item is counted and never described here
      'decisions', (select coalesce(jsonb_agg(jsonb_build_object('id', it.id, 'title', it.title, 'section', it.section_title, 'department', it.department, 'recommendation', it.recommendation,
            'amount', it.amount, 'funding_source', it.funding_source, 'papers', (select count(*) from agenda_item_documents d where d.item = it.id)) order by it.spos, it.position), '[]')
          from it where not closed and action_type in ('approval', 'consent')),
      'money', jsonb_build_object('total', (select sum(amount) from it where not closed), 'items', (select count(*) from it where not closed and amount is not null),
          'no_funding_source', (select coalesce(jsonb_agg(it.title order by it.position), '[]') from it where not closed and amount is not null and nullif(trim(coalesce(funding_source, '')), '') is null)),
      'policy', (select coalesce(jsonb_agg(jsonb_build_object('item', it.title, 'code', p.code, 'policy', p.title, 'origin', r.origin, 'status', r.status) order by p.code), '[]')
          from policy_revisions r join it on it.id = r.agenda_item join board_policies p on p.id = r.policy where not it.closed),
      -- why an item deserves a second look, each with the fact behind it
      'attention', (select coalesce(jsonb_agg(jsonb_build_object('item', x.title, 'why', x.why, 'fact', x.fact) order by x.pos, x.why), '[]') from (
          select it.title, it.position pos, 'Not ready' why, (select string_agg(v, '; ') from jsonb_array_elements_text(it.r -> 'missing') v) fact from it where not closed and jsonb_array_length(it.r -> 'missing') > 0
          union all select it.title, it.position, 'No papers attached', 'An item for approval with no supporting document' from it
            where not closed and action_type = 'approval' and not exists (select 1 from agenda_item_documents d where d.item = it.id)
          union all select it.title, it.position, 'A trustee has asked about it', format('%s question%s, %s waiting for an answer', count(*), case when count(*) = 1 then '' else 's' end, count(*) filter (where q.status = 'Asked'))
            from it join trustee_questions q on q.item = it.id and q.status <> 'Withdrawn' where not it.closed group by it.title, it.position
          union all select it.title, it.position, 'Added after the agenda was published', 'Placed on ' || to_char(it.updated_at, 'FMMonth FMDD') || '; the agenda was published ' || to_char(m.published_at, 'FMMonth FMDD')
            from it where not closed and m.published_at is not null and it.created_at > m.published_at
          union all select it.title, it.position, 'The largest amount on the agenda', 'Amount: ' || to_char(it.amount, 'FM$999,999,999,990') from it
            where not closed and it.amount is not null and it.amount = (select max(amount) from it where not closed) and (select count(*) from it where not closed and amount is not null) > 1) x),
      'superintendent', (select coalesce(jsonb_agg(jsonb_build_object('item', it.title, 'department', it.department) order by it.spos, it.position), '[]') from it
          where not closed and action_type = 'approval' and exec_reviewed_at is null and coalesce((_setting('governance_exec_review_required') #>> '{}')::boolean, true)),
      -- questions trustees have actually asked. Nothing here guesses what anyone will ask.
      'questions', (select coalesce(jsonb_agg(jsonb_build_object('question', q.question, 'item', i.title, 'status', q.status, 'answer', q.answer, 'asked_at', q.asked_at) order by q.asked_at), '[]')
          from trustee_questions q left join agenda_items i on i.id = q.item where q.meeting = m.id and q.status <> 'Withdrawn'),
      'directives', (select coalesce(jsonb_agg(jsonb_build_object('description', d.description, 'department', d.department, 'due_on', d.due_on, 'status', d.status, 'overdue', d.due_on < (select d from t),
            'reports_here', d.report_meeting = m.id, 'from', om.meeting_date) order by (d.report_meeting = m.id) desc, d.due_on nulls last), '[]')
          from board_directives d join board_meetings om on om.id = d.meeting where d.status in ('Open', 'In progress')),
      -- what the Board did before on the same matter: earlier items from the same source record, or with the same title
      'history', (select coalesce(jsonb_agg(jsonb_build_object('item', it.title, 'date', pm.meeting_date, 'motion', bm.motion, 'outcome', coalesce(bm.outcome, pi.outcome)) order by pm.meeting_date desc), '[]')
          from it join agenda_items pi on pi.id <> it.id and pi.status <> 'Withdrawn' and ((it.source_ref is not null and pi.source_kind = it.source_kind and pi.source_ref = it.source_ref) or lower(pi.title) = lower(it.title))
               join board_meetings pm on pm.id = pi.meeting and pm.status = 'Held' and pm.meeting_date < m.meeting_date
               left join board_motions bm on bm.item = pi.id and bm.struck_at is null
         where not it.closed and not (pi.action_type = 'closed' or exists (select 1 from agenda_sections ps where ps.id = pi.section and ps.kind = 'closed'))),
      'packet', (select jsonb_build_object('status', k.status, 'version', k.version, 'out_of_date', _gov_packet_stale(k.id)) from board_packets k where k.meeting = m.id and k.status in ('Draft', 'Published') order by k.version desc limit 1))
    from m), jsonb_build_object('allowed', false, 'reason', 'No meeting is planned.'))
   where _gov_can('governance.view')
$$;

-- ------------------------------------------------------------------ checks on a packet before it is published
-- Each check is a fixed rule, with the items that fail it. They warn; a person still decides whether to publish.
create or replace function governance_packet_checks(p_packet uuid) returns jsonb language sql stable security definer set search_path = public as $$
  with k as (select * from board_packets where id = p_packet),
       i as (select x.* from board_packet_items x where x.packet = p_packet),
       c(n, name, why, failing) as (
         select 1, 'Every item has a summary', 'A trustee reads the summary first.', (select coalesce(jsonb_agg(title order by position), '[]') from i where length(coalesce(trim(summary), '')) < 10)
         union all select 2, 'Every item for approval has a recommendation', 'The Board is asked to act on it.', (select coalesce(jsonb_agg(title order by position), '[]') from i where action_type = 'approval' and length(coalesce(trim(recommendation), '')) < 5)
         union all select 3, 'Every item for approval has a paper attached', 'The contract, the tabulation or the resolution the Board is voting on.', (select coalesce(jsonb_agg(title order by position), '[]') from i where action_type = 'approval' and jsonb_array_length(documents) = 0)
         union all select 4, 'Every amount names where the money comes from', 'An amount with no funding source draws the first question.', (select coalesce(jsonb_agg(title order by position), '[]') from i where amount is not null and length(coalesce(trim(funding_source), '')) < 2)
         union all select 5, 'No placeholder text', 'Looks for TBD, TBA, XXX, "lorem" and "insert" left in a title, summary, background or recommendation.',
           (select coalesce(jsonb_agg(title order by position), '[]') from i where concat_ws(' ', title, summary, background, recommendation) ~* '\m(tbd|tba|xxx+|lorem|insert here|to be determined)\M')
         union all select 6, 'The packet matches the agenda as published', 'The agenda has not been reopened or published again since the packet was built.',
           (select case when _gov_packet_stale(p_packet) then jsonb_build_array('The agenda changed after this packet was built') else '[]'::jsonb end)
         union all select 7, 'The packet has items', 'An empty packet gives trustees nothing to read.', (select case when (select count(*) from i) = 0 then jsonb_build_array('No open-session items') else '[]'::jsonb end))
  select coalesce((select jsonb_build_object('allowed', true, 'packet', k.id, 'status', k.status,
      'passed', (select count(*) from c where jsonb_array_length(failing) = 0), 'checks', (select count(*) from c),
      'note', 'These are fixed checks, not a judgment of the packet. A person decides whether to publish.',
      'list', (select jsonb_agg(jsonb_build_object('name', c.name, 'why', c.why, 'ok', jsonb_array_length(c.failing) = 0, 'failing', c.failing) order by c.n) from c)) from k),
    jsonb_build_object('allowed', false, 'reason', 'No such packet.'))
   where _gov_can('governance.view')
$$;

-- ------------------------------------------------------------------ one notice a morning
-- To the head of Board Services and the chief over it, only when something needs attention. Counts, never content.
create or replace function _gov_morning() returns int language plpgsql security definer set search_path = public as $$
declare a int; d int; who uuid; n int := 0;
begin
  select count(*) into a from _gov_risks();
  select count(*) into d from _gov_deadlines(14);
  if a = 0 then return 0; end if;
  for who in select distinct x from (
      select ra.person_id x from role_assignments ra where ra.department_id = 'board_services' and ra.role = 'Director' and ra.starts <= current_date and (ra.ends is null or ra.ends >= current_date)   -- role dates are the core's
      union select chief_head_over('board_services')) q where x is not null loop
    perform notify(who, 'governance.morning', jsonb_build_object('attention', a || case when a = 1 then ' thing' else ' things' end, 'deadlines', d || case when d = 1 then ' date' else ' dates' end));
    n := n + 1;
  end loop;
  return n;
end $$;
create or replace function governance_morning_all() returns int language plpgsql security definer set search_path = public as $$
declare o record; n int := 0;
begin
  -- A visitor's sandbox gets no morning notice; the workspace shows the same thing on demand.
  for o in select s.org_id from org_stacks s join organizations g on g.id = s.org_id where s.stack_id = 'governance' and g.kind <> 'sandbox' loop
    perform set_config('k12.org', o.org_id::text, true);
    n := n + _gov_morning();
  end loop;
  return n;
end $$;
revoke all on function _gov_morning(), governance_morning_all() from public, anon, authenticated;
do $$ begin
  if exists (select 1 from pg_extension where extname = 'pg_cron') then
    perform cron.unschedule(jobid) from cron.job where jobname = 'governance-morning';
    perform cron.schedule('governance-morning', '35 12 * * 1-5', 'select governance_morning_all()');   -- 6:35 am Central (7:35 in summer), Monday to Friday
  end if;
end $$;

grant execute on function save_priority(uuid, jsonb), governance_workspace(), governance_meeting_briefing(uuid), governance_packet_checks(uuid) to authenticated;
select _hand_functions_to_app();
