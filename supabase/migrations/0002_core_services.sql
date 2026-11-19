-- K12 Stack Core services (build step 2)
-- Authority checks, events with fan-out and trace, shared records, the task engine,
-- document filing and audit-chain verification.
--
-- Every write goes through a server function below. Tables have no insert or update
-- policies, so the browser can read what row-level security allows and nothing more.
-- Every official action calls authorize(), and every refusal is written to the audit log.

-- ---------------------------------------------------------------------------
-- 0. Housekeeping on 0001
-- ---------------------------------------------------------------------------

-- Assignees used to be able to update their own assignment row directly. That allowed
-- edits to any column, so all changes now go through complete_assignment() and delegate_task().
drop policy if exists assignee_updates_own on task_assignments;

-- Everyone can read their own person row, including trustees.
create policy read_self on people for select to authenticated using (auth_user_id = auth.uid());

-- Audit hashes used the session time zone, so the same row could hash differently on
-- two servers. Hash a fixed UTC format instead.
create or replace function audit_row_hash(p_prev text, p_at timestamptz, p_actor uuid, p_action text, p_outcome text, p_detail text)
returns text language sql immutable set search_path = public, extensions as $$
  select encode(extensions.digest(
    coalesce(p_prev,'') ||
    to_char(p_at at time zone 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS.US"Z"') ||
    coalesce(p_actor::text,'') || p_action || p_outcome || coalesce(p_detail,''), 'sha256'), 'hex')
$$;

create or replace function audit_chain() returns trigger language plpgsql set search_path = public, extensions as $$
declare prev text;
begin
  perform pg_advisory_xact_lock(4242);
  select hash into prev from audit_log order by id desc limit 1;
  new.prev_hash := coalesce(prev, '');
  new.hash := audit_row_hash(new.prev_hash, new.at, new.actor, new.action, new.outcome, new.detail);
  return new;
end $$;

-- ---------------------------------------------------------------------------
-- 1. District settings (validated policy)
-- ---------------------------------------------------------------------------
create table settings (
  key text primary key,
  value jsonb not null,
  basis text not null,             -- the law or policy behind it
  board_action text,               -- e.g. 'MIN-2024-06-13 item 14'; required for board-governed settings
  set_by uuid references people(id),
  set_at timestamptz not null default now()
);
alter table settings enable row level security;
create policy read_settings on settings for select to authenticated using (true);

insert into settings (key, value, basis) values
  ('board_threshold', '50000', 'CH(LOCAL); TEC 44.031. Purchases and contracts at or above this amount need board approval.'),
  ('default_limits', '{"Manager":25000,"Assistant Director":50000}', 'District default approval limits. Directors default to the board threshold. Set by the CFO.');

create or replace function board_threshold() returns numeric
language sql stable security definer set search_path = public as $$
  select (value #>> '{}')::numeric from settings where key = 'board_threshold'
$$;

-- ---------------------------------------------------------------------------
-- 2. Ranks, limits and delegation
-- ---------------------------------------------------------------------------
create or replace function role_rank(p_base text) returns int
language sql immutable as $$
  select case p_base when 'Clerk' then 1 when 'Specialist' then 2 when 'Manager' then 3
                     when 'Assistant Director' then 4 when 'Director' then 5 else 0 end
$$;

create or replace function assignment_active(a role_assignments) returns boolean
language sql stable as $$
  select a.starts <= current_date and (a.ends is null or a.ends >= current_date)
$$;

-- Highest base-role rank a person holds in a department (any department when p_dept is null)
create or replace function person_rank(p_person uuid, p_dept text default null) returns int
language sql stable security definer set search_path = public as $$
  select coalesce(max(role_rank(r.base)), 0)
  from role_assignments a join roles r on r.name = a.role
  where a.person_id = p_person and (p_dept is null or a.department_id = p_dept) and assignment_active(a)
$$;

-- True when p_person heads the chief's office the department reports to (any department when p_dept is null)
create or replace function chief_over(p_person uuid, p_dept text default null) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from org_units d join org_units c on c.id = d.reports_to
                 where (p_dept is null or d.id = p_dept) and d.kind = 'department'
                   and c.kind = 'chief' and c.head_person = p_person)
$$;

-- Approval limit for a person in a department. Never above the board threshold.
create or replace function approval_limit(p_person uuid, p_dept text default null) returns numeric
language plpgsql stable security definer set search_path = public as $$
declare thr numeric := board_threshold(); lim numeric; lvl int;
begin
  select level into lvl from people where id = p_person and active;
  if lvl = 5 then return thr; end if;                       -- Superintendent: approvals named in policy
  if chief_over(p_person, p_dept) then return thr; end if; -- a chief, over their own departments
  select max(least(coalesce(r.approval_limit,
                            (s.value ->> r.base)::numeric,
                            case when r.base = 'Director' then thr end, 0), thr))
    into lim
  from role_assignments a
  join roles r on r.name = a.role
  cross join settings s
  where s.key = 'default_limits' and a.person_id = p_person
    and (p_dept is null or a.department_id = p_dept)
    and assignment_active(a) and role_rank(r.base) >= 3;
  return coalesce(lim, 0);
end $$;

-- Delegation always has an end date.
create table delegations (
  id uuid primary key default gen_random_uuid(),
  from_person uuid not null references people(id),
  to_person uuid not null references people(id),
  action text,                                 -- null = every action the delegator holds
  starts date not null default current_date,
  ends date not null,
  reason text,
  created_by uuid references people(id),
  created_at timestamptz not null default now(),
  check (from_person <> to_person),
  check (ends >= starts)
);
alter table delegations enable row level security;
create policy delegations_visible on delegations for select to authenticated
  using (from_person = current_person_id() or to_person = current_person_id() or current_level() = 6);

-- True when p_person reports (directly or up the chain) to p_boss
create or replace function reports_to(p_person uuid, p_boss uuid) returns boolean
language sql stable security definer set search_path = public as $$
  with recursive up(pid, depth) as (
    select a.supervisor, 1 from role_assignments a
      where a.person_id = p_person and a.supervisor is not null and assignment_active(a)
    union
    select a.supervisor, up.depth + 1 from role_assignments a join up on a.person_id = up.pid
      where a.supervisor is not null and assignment_active(a) and up.depth < 20
  )
  select exists (select 1 from up where pid = p_boss)
$$;

-- ---------------------------------------------------------------------------
-- 3. Authority: one check for every official action
-- ---------------------------------------------------------------------------
-- Returns null when allowed, or the plain-language reason for the refusal.
-- p_creators: people who created the work or the vendor/employee record it pays.
create or replace function check_authority(
  p_person uuid, p_action text, p_department text default null,
  p_amount numeric default null, p_creators uuid[] default '{}')
returns text language plpgsql stable security definer set search_path = public as $$
declare lvl int; via uuid; thr numeric := board_threshold(); lim numeric;
begin
  select level into lvl from people where id = p_person and active;
  if lvl is null then return 'You are not an active user.'; end if;

  if p_action like 'system.%' then
    if lvl = 6 then return null; end if;
    return 'Only the System Architect can change system structure.';
  end if;
  if lvl = 6 then return 'The System Architect can''t approve district actions.'; end if;

  if p_person = any(coalesce(p_creators, '{}')) then
    return 'No one approves their own work, and whoever creates a vendor or employee record can''t pay it.';
  end if;

  if not exists (select 1 from authority_rules where action = p_action) then
    return format('No approver list is set for %s.', p_action);
  end if;

  -- The person, or someone who delegated this action to them (delegator must also qualify)
  select c.who into via
  from (
    select p_person as who, 0 as pref
    union all
    select d.from_person, 1 from delegations d
    where d.to_person = p_person and (d.action is null or d.action = p_action)
      and current_date between d.starts and d.ends
  ) c
  join people pp on pp.id = c.who and pp.active and pp.level < 6
  where c.who <> all(coalesce(p_creators, '{}'))
    and exists (
      select 1 from authority_rules r
      where r.action = p_action and (
           r.person_id = c.who
        or (r.level_min is not null and pp.level >= r.level_min)
        or (r.role_min is not null and (chief_over(c.who, p_department)
              or person_rank(c.who, p_department) >= role_rank((select base from roles where name = r.role_min))))))
  order by c.pref
  limit 1;

  if via is null then return format('You are not on the approver list for %s.', p_action); end if;

  if p_amount is not null then
    if p_amount >= thr then
      return format('Amounts of $%s or more need board approval (CH(LOCAL)).', to_char(thr, 'FM999,999,999,990'));
    end if;
    lim := approval_limit(via, p_department);
    if p_amount > lim then
      return format('$%s is over the approval limit of $%s.', to_char(p_amount, 'FM999,999,999,990.00'), to_char(lim, 'FM999,999,999,990.00'));
    end if;
  end if;
  return null;
end $$;

-- Internal: write one audit row
create or replace function write_audit(p_action text, p_outcome text, p_detail text default null)
returns void language sql security definer set search_path = public as $$
  insert into audit_log (actor, action, outcome, detail) values (current_person_id(), p_action, p_outcome, p_detail)
$$;

-- Callable from the app. Checks, logs the outcome (refusals included) and returns
-- {allowed, reason}. It does not raise, so the refusal stays in the audit log.
create or replace function authorize(
  p_action text, p_department text default null,
  p_amount numeric default null, p_creators uuid[] default '{}')
returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); reason text;
begin
  reason := case when me is null then 'You are not signed in.'
                 else check_authority(me, p_action, p_department, p_amount, p_creators) end;
  perform write_audit(p_action, case when reason is null then 'Allowed' else 'Denied' end,
    concat_ws('; ', reason, 'dept=' || p_department, 'amount=' || p_amount));
  return jsonb_build_object('allowed', reason is null, 'reason', reason);
end $$;

-- Delegate an action (or everything you hold) to someone, with an end date
create or replace function delegate_authority(p_to uuid, p_ends date, p_action text default null, p_reason text default null)
returns uuid language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); new_id uuid;
begin
  if me is null then raise exception 'You are not signed in.'; end if;
  if (select level from people where id = me) = 6 then
    perform write_audit('core.delegation.create', 'Denied', 'The System Architect holds no approvals to delegate.');
    return null;
  end if;
  insert into delegations (from_person, to_person, action, ends, reason, created_by)
    values (me, p_to, p_action, p_ends, p_reason, me) returning delegations.id into new_id;
  perform write_audit('core.delegation.create', 'Allowed', format('to=%s; action=%s; ends=%s', p_to, coalesce(p_action,'all'), p_ends));
  return new_id;
end $$;

-- CFO settings. Board-governed values need a board action reference.
create or replace function set_board_threshold(p_value numeric, p_board_action text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare r jsonb;
begin
  r := authorize('finance.board_threshold.set');
  if not (r ->> 'allowed')::boolean then return r; end if;
  if coalesce(trim(p_board_action), '') = '' then
    perform write_audit('finance.board_threshold.set', 'Denied', 'Needs a validated board action.');
    return jsonb_build_object('allowed', false, 'reason', 'Changing the threshold changes board policy, so it needs a board action.');
  end if;
  if p_value <= 0 or p_value > 100000 then
    perform write_audit('finance.board_threshold.set', 'Denied', 'Out of range: ' || p_value);
    return jsonb_build_object('allowed', false, 'reason', 'The threshold must be above $0 and no more than $100,000.');
  end if;
  update settings set value = to_jsonb(p_value), board_action = p_board_action, set_by = current_person_id(), set_at = now()
    where key = 'board_threshold';
  -- No limit can exceed the board threshold
  update roles set approval_limit = p_value where approval_limit > p_value;
  perform _publish('finance.board_threshold.changed', jsonb_build_object('value', p_value, 'board_action', p_board_action), null);
  return r;
end $$;

create or replace function set_role_limit(p_role text, p_limit numeric)
returns jsonb language plpgsql security definer set search_path = public as $$
declare r jsonb;
begin
  r := authorize('finance.approval_limit.set');
  if not (r ->> 'allowed')::boolean then return r; end if;
  if p_limit > board_threshold() then
    perform write_audit('finance.approval_limit.set', 'Denied', format('%s above board threshold', p_limit));
    return jsonb_build_object('allowed', false, 'reason', 'No limit can exceed the board threshold.');
  end if;
  update roles set approval_limit = p_limit where name = p_role;
  return r;
end $$;

-- System Architect: role assignments and approver lists
create or replace function assign_role(p_person uuid, p_department text, p_role text, p_supervisor uuid default null, p_ends date default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare r jsonb;
begin
  r := authorize('system.role.assign');
  if not (r ->> 'allowed')::boolean then return r; end if;
  if (select level from people where id = p_person) = 6 then
    perform write_audit('system.role.assign', 'Denied', 'The System Architect can''t hold a department role.');
    return jsonb_build_object('allowed', false, 'reason', 'The System Architect can''t hold a department role.');
  end if;
  insert into role_assignments (person_id, department_id, role, supervisor, ends, assigned_by)
    values (p_person, p_department, p_role, p_supervisor, p_ends, current_person_id())
    on conflict (person_id, department_id) do update
      set role = excluded.role, supervisor = excluded.supervisor, ends = excluded.ends, assigned_by = excluded.assigned_by;
  return r;
end $$;

create or replace function add_authority_rule(p_action text, p_person uuid default null, p_role_min text default null, p_level_min int default null, p_note text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare r jsonb;
begin
  r := authorize('system.authority.add');
  if not (r ->> 'allowed')::boolean then return r; end if;
  insert into authority_rules (action, person_id, role_min, level_min, note) values (p_action, p_person, p_role_min, p_level_min, p_note);
  return r;
end $$;

-- ---------------------------------------------------------------------------
-- 4. Events: publish, fan out to subscribing stacks, trace
-- ---------------------------------------------------------------------------
create table subscriptions (
  stack text not null references stacks(id) on delete cascade,
  pattern text not null,                      -- 'procurement.stock.low' or 'procurement.*'
  purpose text,
  primary key (stack, pattern)
);

create table event_inbox (
  event_id bigint not null references events(id) on delete cascade,
  stack text not null references stacks(id) on delete cascade,
  status text not null default 'Pending' check (status in ('Pending','Handled','Failed')),
  note text,
  handled_at timestamptz,
  primary key (event_id, stack)
);

alter table subscriptions enable row level security;
alter table event_inbox enable row level security;
create policy read_subscriptions on subscriptions for select to authenticated using (true);
-- Staff (levels 1-5) can see events. Trustees and the System Architect can't read district records.
create policy events_staff on events for select to authenticated using (current_level() between 1 and 5);
create policy inbox_staff on event_inbox for select to authenticated using (current_level() between 1 and 5);

create or replace function event_fanout() returns trigger language plpgsql security definer set search_path = public as $$
begin
  insert into event_inbox (event_id, stack)
    select distinct new.id, s.stack from subscriptions s
    where new.name like replace(s.pattern, '*', '%')
  on conflict do nothing;
  perform pg_notify('k12_events', json_build_object('id', new.id, 'name', new.name)::text);
  return new;
end $$;
create trigger events_fanout after insert on events for each row execute function event_fanout();

-- Internal publisher (used by other server functions)
create or replace function _publish(p_name text, p_payload jsonb, p_caused_by bigint)
returns bigint language plpgsql security definer set search_path = public as $$
declare st text := split_part(p_name, '.', 1); new_id bigint;
begin
  if p_name !~ '^[a-z][a-z_]*\.[a-z][a-z_]*\.[a-z][a-z_]*$' then
    raise exception 'Event names look like stack.thing.happened (got %)', p_name;
  end if;
  if st <> 'core' and not exists (select 1 from stacks where stacks.id = st) then
    raise exception 'Unknown stack: %', st;
  end if;
  insert into events (name, stack, payload, actor, caused_by)
    values (p_name, st, coalesce(p_payload, '{}'), current_person_id(), p_caused_by)
    returning events.id into new_id;
  return new_id;
end $$;

-- Callable from the app by signed-in staff
create or replace function publish(p_name text, p_payload jsonb default '{}', p_caused_by bigint default null)
returns bigint language plpgsql security definer set search_path = public as $$
begin
  if coalesce(current_level(), -1) not between 1 and 5 then
    perform write_audit('core.event.publish', 'Denied', p_name);
    return null;
  end if;
  return _publish(p_name, p_payload, p_caused_by);
end $$;

-- A stack marks an event handled (or failed) in its inbox
create or replace function ack_event(p_event bigint, p_stack text, p_status text default 'Handled', p_note text default null)
returns void language plpgsql security definer set search_path = public as $$
begin
  if coalesce(current_level(), -1) not between 1 and 5 then raise exception 'Not allowed'; end if;
  update event_inbox set status = p_status, note = p_note, handled_at = now()
    where event_id = p_event and stack = p_stack;
end $$;

-- Why does this exist? Walk caused_by back to the first event. Runs with the caller's rights.
create or replace function event_trace(p_event bigint)
returns table (id bigint, name text, stack text, payload jsonb, actor uuid, created_at timestamptz, depth int)
language sql stable set search_path = public as $$
  with recursive t as (
    select e.*, 0 as depth from events e where e.id = p_event
    union all
    select e.*, t.depth + 1 from events e join t on e.id = t.caused_by where t.depth < 100
  )
  select t.id, t.name, t.stack, t.payload, t.actor, t.created_at, t.depth from t order by depth desc
$$;

-- ---------------------------------------------------------------------------
-- 5. Shared records (one copy of each vendor, item, contract, ...)
-- ---------------------------------------------------------------------------
-- People live in `people`. Students belong to the Student stack and are added there.
create table records (
  id uuid primary key default gen_random_uuid(),
  kind text not null check (kind in ('vendor','item','contract','account_code','asset','location')),
  key text not null,                          -- the district's number for it
  name text not null,
  data jsonb not null default '{}',
  owner_stack text references stacks(id),
  trace bigint references events(id),         -- the event that created or last changed it
  created_by uuid references people(id),
  created_at timestamptz not null default now(),
  updated_by uuid references people(id),
  updated_at timestamptz,
  unique (kind, key)
);
alter table records enable row level security;
create policy records_staff on records for select to authenticated using (current_level() between 1 and 5);

-- Clerks enter records and fix their own; Specialists and up correct anyone's (CLAUDE.md).
create or replace function save_record(p_kind text, p_key text, p_name text, p_data jsonb default '{}', p_owner_stack text default null, p_caused_by bigint default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); existing records; ev bigint; rid uuid; action text;
begin
  action := 'core.record.save';
  if me is null or coalesce(current_level(), -1) not between 1 and 5 or person_rank(me) < 1 then
    perform write_audit(action, 'Denied', format('%s %s: needs a department role', p_kind, p_key));
    return jsonb_build_object('allowed', false, 'reason', 'You need a department role to enter records.');
  end if;
  select * into existing from records where kind = p_kind and key = p_key;
  if found and existing.created_by is distinct from me and person_rank(me) < 2 then
    perform write_audit(action, 'Denied', format('%s %s: clerk editing another''s entry', p_kind, p_key));
    return jsonb_build_object('allowed', false, 'reason', 'Clerks can change only their own entries. Ask a Specialist to correct it.');
  end if;
  ev := _publish('core.record.' || case when found then 'updated' else 'created' end,
                 jsonb_build_object('kind', p_kind, 'key', p_key), p_caused_by);
  if found then
    update records set name = p_name, data = coalesce(p_data, '{}'), owner_stack = coalesce(p_owner_stack, owner_stack),
      trace = ev, updated_by = me, updated_at = now() where id = existing.id returning id into rid;
  else
    insert into records (kind, key, name, data, owner_stack, trace, created_by)
      values (p_kind, p_key, p_name, coalesce(p_data, '{}'), p_owner_stack, ev, me) returning id into rid;
  end if;
  perform write_audit(action, 'Allowed', format('%s %s', p_kind, p_key));
  return jsonb_build_object('allowed', true, 'id', rid, 'event', ev);
end $$;

-- ---------------------------------------------------------------------------
-- 6. Documents: file once, reuse everywhere
-- ---------------------------------------------------------------------------
create unique index documents_sha256_key on documents (sha256);
alter table documents add constraint documents_sha256_format check (sha256 ~ '^[0-9a-f]{64}$');
create policy documents_staff on documents for select to authenticated using (current_level() between 1 and 5);

-- Files a document, or returns the existing one when the same file was filed before.
create or replace function file_document(p_title text, p_kind text, p_sha256 text, p_storage_path text default null, p_links jsonb default '[]')
returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); d documents;
begin
  if coalesce(current_level(), -1) not between 1 and 5 then
    perform write_audit('core.document.file', 'Denied', p_title);
    return jsonb_build_object('allowed', false, 'reason', 'Only district staff can file documents.');
  end if;
  p_sha256 := lower(p_sha256);
  select * into d from documents where sha256 = p_sha256;
  if found then
    update documents set reuse_count = reuse_count + 1,
      links = (select coalesce(jsonb_agg(distinct x), '[]') from jsonb_array_elements(links || coalesce(p_links, '[]')) x)
      where id = d.id;
    perform write_audit('core.document.reuse', 'Allowed', d.title);
    return jsonb_build_object('allowed', true, 'id', d.id, 'reused', true);
  end if;
  insert into documents (title, kind, sha256, storage_path, links, created_by)
    values (p_title, p_kind, p_sha256, p_storage_path, coalesce(p_links, '[]'), me) returning * into d;
  perform write_audit('core.document.file', 'Allowed', p_title);
  perform _publish('core.document.filed', jsonb_build_object('id', d.id, 'kind', p_kind), null);
  return jsonb_build_object('allowed', true, 'id', d.id, 'reused', false);
end $$;

-- ---------------------------------------------------------------------------
-- 7. Tasks: one engine (public information, board questions, trustee requests, other)
-- ---------------------------------------------------------------------------
create or replace function create_task(p_kind text, p_title text, p_assignees uuid[], p_details text default null,
                                       p_requestor text default null, p_due date default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); tid uuid; a uuid;
begin
  if coalesce(current_level(), -1) not between 1 and 5 then
    perform write_audit('core.task.create', 'Denied', p_title);
    return jsonb_build_object('allowed', false, 'reason', 'Only district staff can create tasks.');
  end if;
  if coalesce(array_length(p_assignees, 1), 0) = 0 then raise exception 'Assign the task to at least one person.'; end if;
  insert into tasks (kind, title, details, requestor, due, created_by)
    values (p_kind, p_title, p_details, p_requestor, p_due, me) returning id into tid;
  foreach a in array p_assignees loop
    insert into task_assignments (task_id, assignee, assigned_by) values (tid, a, me);
    perform _publish('core.task.assigned', jsonb_build_object('task', tid, 'assignee', a), null);
  end loop;
  perform write_audit('core.task.create', 'Allowed', p_title);
  return jsonb_build_object('allowed', true, 'id', tid);
end $$;

-- Delegate your assignment to someone below you on the org chart
create or replace function delegate_task(p_assignment uuid, p_to uuid, p_note text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); a task_assignments; nid uuid;
begin
  select * into a from task_assignments where id = p_assignment;
  if not found or a.assignee is distinct from me then
    perform write_audit('core.task.delegate', 'Denied', 'Not your assignment');
    return jsonb_build_object('allowed', false, 'reason', 'You can delegate only your own assignment.');
  end if;
  if a.status <> 'Assigned' then
    return jsonb_build_object('allowed', false, 'reason', 'This assignment is already ' || lower(a.status) || '.');
  end if;
  if not reports_to(p_to, me) then
    perform write_audit('core.task.delegate', 'Denied', format('%s is not below %s', p_to, me));
    return jsonb_build_object('allowed', false, 'reason', 'You can delegate only to people who report to you.');
  end if;
  update task_assignments set status = 'Delegated', note = coalesce(p_note, note) where id = a.id;
  insert into task_assignments (task_id, assignee, parent_id, assigned_by, note)
    values (a.task_id, p_to, a.id, me, p_note) returning id into nid;
  perform _publish('core.task.assigned', jsonb_build_object('task', a.task_id, 'assignee', p_to, 'delegated_from', me), null);
  perform write_audit('core.task.delegate', 'Allowed', format('task=%s to=%s', a.task_id, p_to));
  return jsonb_build_object('allowed', true, 'id', nid);
end $$;

-- Record your response. The task completes when no one still has it open.
create or replace function complete_assignment(p_assignment uuid, p_status text, p_records_found int default null, p_note text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); a task_assignments; p uuid;
begin
  if p_status not in ('Records submitted','Nothing responsive','Done') then
    raise exception 'Status must be Records submitted, Nothing responsive or Done.';
  end if;
  select * into a from task_assignments where id = p_assignment;
  if not found or a.assignee is distinct from me then
    perform write_audit('core.task.complete', 'Denied', 'Not your assignment');
    return jsonb_build_object('allowed', false, 'reason', 'You can respond only to your own assignment.');
  end if;
  if a.status <> 'Assigned' then
    return jsonb_build_object('allowed', false, 'reason', 'This assignment is already ' || lower(a.status) || '.');
  end if;
  update task_assignments set status = p_status, records_found = p_records_found,
    note = coalesce(p_note, note), completed_at = now() where id = a.id;

  -- Close delegated parents whose children are all finished
  p := a.parent_id;
  while p is not null loop
    exit when exists (select 1 from task_assignments c where c.parent_id = p and c.completed_at is null);
    update task_assignments set completed_at = now() where id = p and completed_at is null;
    select parent_id into p from task_assignments where id = p;
  end loop;

  if not exists (select 1 from task_assignments where task_id = a.task_id and completed_at is null) then
    update tasks set status = 'Complete' where id = a.task_id;
    perform _publish('core.task.completed', jsonb_build_object('task', a.task_id), null);
  end if;
  perform write_audit('core.task.complete', 'Allowed', format('task=%s status=%s', a.task_id, p_status));
  return jsonb_build_object('allowed', true);
end $$;

-- ---------------------------------------------------------------------------
-- 8. Audit chain verification
-- ---------------------------------------------------------------------------
-- Recomputes every hash. Returns ok = false and the first broken row if anything was altered.
create or replace function verify_audit_chain()
returns table (ok boolean, rows_checked bigint, first_broken bigint)
language plpgsql stable security definer set search_path = public as $$
declare r record; prev text := ''; n bigint := 0;
begin
  -- Signed-in users need level 5 or 6; server jobs (no signed-in user) may run it
  if auth.uid() is not null and coalesce(current_level(), -1) < 5 then
    raise exception 'Only the Superintendent or System Architect can verify the audit chain.';
  end if;
  for r in select * from audit_log order by id loop
    n := n + 1;
    if r.prev_hash is distinct from prev
       or r.hash is distinct from audit_row_hash(r.prev_hash, r.at, r.actor, r.action, r.outcome, r.detail) then
      return query select false, n, r.id; return;
    end if;
    prev := r.hash;
  end loop;
  return query select true, n, null::bigint;
end $$;

-- ---------------------------------------------------------------------------
-- 9. Function access: helpers stay on the server; the app gets the RPCs
-- ---------------------------------------------------------------------------
-- Postgres lets everyone run new functions, and Supabase also grants them to anon.
-- Start from nothing, then grant only what signed-in users need.
do $$ begin
  execute 'revoke execute on all functions in schema public from public';
  if exists (select 1 from pg_roles where rolname = 'anon') then
    execute 'revoke execute on all functions in schema public from anon';
  end if;
end $$;

-- Used by row-level security policies, so signed-in users must be able to run them
grant execute on function current_person_id(), current_level(), on_task(uuid) to authenticated;

grant execute on function
  authorize(text, text, numeric, uuid[]),
  delegate_authority(uuid, date, text, text),
  set_board_threshold(numeric, text),
  set_role_limit(text, numeric),
  assign_role(uuid, text, text, uuid, date),
  add_authority_rule(text, uuid, text, int, text),
  publish(text, jsonb, bigint),
  ack_event(bigint, text, text, text),
  event_trace(bigint),
  save_record(text, text, text, jsonb, text, bigint),
  file_document(text, text, text, text, jsonb),
  create_task(text, text, uuid[], text, text, date),
  delegate_task(uuid, uuid, text),
  complete_assignment(uuid, text, int, text),
  verify_audit_chain()
to authenticated;
do $$ begin
  if exists (select 1 from pg_roles where rolname = 'service_role') then
    execute 'grant execute on all functions in schema public to service_role';
  end if;
end $$;

-- ---------------------------------------------------------------------------
-- 10. Starter wiring from docs/stack-map.md
-- ---------------------------------------------------------------------------
insert into subscriptions (stack, pattern, purpose) values
  ('procurement', 'facilities.part.issued', 'Decrement inventory'),
  ('finance', 'facilities.part.issued', 'Post cost to the work order and asset'),
  ('procurement', 'procurement.stock.low', 'Draft a reorder from usage'),
  ('procurement', 'procurement.po.drafted', 'Check the contract: vendor, price, remaining limit, end date'),
  ('procurement', 'procurement.contract.limit_reached', 'Draft an amendment from a 12-month forecast; suggest an alternate vendor'),
  ('governance', 'procurement.contract.limit_reached', 'Add a board item'),
  ('procurement', 'governance.item.approved', 'Raise the contract limit and release the held PO'),
  ('finance', 'procurement.po.released', 'Encumber budget'),
  ('procurement', 'procurement.goods.received', 'Restock inventory'),
  ('finance', 'procurement.goods.received', 'Enable the three-way match'),
  ('finance', 'finance.invoice.matched', 'Queue payment for the next run'),
  ('people', 'people.employee.terminated', 'Disable badge; TRS ED90; COBRA'),
  ('technology', 'people.employee.terminated', 'Remove access');

-- Starter approver lists. Districts edit these with add_authority_rule().
insert into authority_rules (action, role_min, note) values
  ('procurement.po.approve', 'Manager', 'Within the approver''s limit; at or above the board threshold goes to the board'),
  ('finance.invoice.approve', 'Manager', 'Three-way match required first'),
  ('finance.payment.release', 'Manager', 'Not by whoever created the vendor');
