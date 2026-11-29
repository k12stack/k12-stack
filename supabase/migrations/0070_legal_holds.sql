-- Core Legal & Governance Engine, phase 3: record classification, data lineage and legal holds.
-- Spec: docs/knowledge-base/legal-governance/06-legal-holds.md, 03-retention-schedules.md, 08-electronic-records.md,
--       15-implementation-plan.md (phase 3).
--
-- One hold service for every module. A hold blocks deletion AT THE DATABASE: guarded tables get a
-- BEFORE DELETE trigger that refuses to delete a row any active hold covers (LGC §202.002; 13 TAC §7.131).
-- Holds don't block updates or unrelated work. Releasing a hold never destroys anything.

-- ---------------------------------------------------------------- classification and lineage
-- One record can carry several series (a work order and the damage report inside it).
create table record_classifications (
  id            uuid primary key default gen_random_uuid(),
  table_name    text not null,
  record_id     text not null,
  series_number text not null,
  trigger_dates jsonb not null default '{}',     -- e.g. {"created":"2027-01-10","separation":null}
  source        text not null default 'person' check (source in ('person', 'default_map', 'ai_suggestion_confirmed')),
  classified_by uuid references people(id),
  classified_at timestamptz not null default now()
);
select _org_table('record_classifications');
create unique index record_classifications_one on record_classifications (org_id, table_name, record_id, series_number);
create index record_classifications_series on record_classifications (org_id, series_number);

-- Every system and copy a record reached, so disposition can find them all (spec §7).
create table record_lineage (
  id         uuid primary key default gen_random_uuid(),
  table_name text not null,
  record_id  text not null,
  system     text not null,                      -- 'k12stack', 'search_index', 'nightly_backup', 'sis_sync'...
  copy_ref   text,
  kind       text not null check (kind in ('primary', 'derived', 'export', 'backup', 'integration', 'index')),
  created_at timestamptz not null default now()
);
select _org_table('record_lineage');
create index record_lineage_record on record_lineage (org_id, table_name, record_id);

-- ---------------------------------------------------------------- holds
create table legal_holds (
  id                    uuid primary key default gen_random_uuid(),
  hold_no               int not null,
  matter_name           text not null,
  matter_type           text not null,           -- a key of the holds.triggers setting, or 'other'
  responsible_contact   uuid not null references people(id),
  initiating_department text,
  scope                 jsonb not null,          -- legal-hold.schema.json: tables, records, series, departments, custodians, date_from, date_to
  reason                text not null,
  source_task           uuid references tasks(id),
  status                text not null default 'active' check (status in ('active', 'released')),
  date_initiated        date not null default current_date,
  review_interval_days  int not null default 90,
  next_review_date      date,
  placed_by             uuid references people(id),
  released_by           uuid references people(id),
  released_at           timestamptz,
  release_note          text
);
select _org_table('legal_holds');
create unique index legal_holds_number on legal_holds (org_id, hold_no);
create index legal_holds_active on legal_holds (org_id) where status = 'active';

create table legal_hold_notices (
  id              uuid primary key default gen_random_uuid(),
  hold_id         uuid not null references legal_holds(id) on delete cascade,
  custodian       uuid not null references people(id),
  sent_at         timestamptz not null default now(),
  acknowledged_at timestamptz
);
select _org_table('legal_hold_notices');
create unique index legal_hold_notices_one on legal_hold_notices (hold_id, custodian);

create policy record_classifications_read on record_classifications for select to authenticated using ((select current_level()) between 1 and 5);
create policy record_lineage_read on record_lineage for select to authenticated using ((select current_level()) between 1 and 5);
create policy legal_holds_read on legal_holds for select to authenticated using ((select current_level()) between 1 and 5);
create policy legal_hold_notices_read on legal_hold_notices for select to authenticated
  using (custodian = (select current_person_id()) or (select current_level()) between 4 and 5
         or exists (select 1 from legal_role_holders r where r.person_id = (select current_person_id()) and r.ended_at is null));
grant select on record_classifications, record_lineage, legal_holds, legal_hold_notices to authenticated;

-- ---------------------------------------------------------------- matching
-- The column that identifies a row: 'id', or 'person' for tables keyed by person (hr_employees).
create or replace function _record_key_column(p_table text) returns text
language sql stable security definer set search_path = public as $$
  select case when exists (select 1 from pg_attribute where attrelid = to_regclass('public.' || p_table) and attname = 'id' and not attisdropped) then 'id'
              when exists (select 1 from pg_attribute where attrelid = to_regclass('public.' || p_table) and attname = 'person' and not attisdropped) then 'person' end
$$;

-- Does one hold cover one record? Records the hold names one by one are always covered. Otherwise a record
-- is in scope only if it matches EVERY other dimension the hold lists; dimensions the hold doesn't list don't
-- narrow it. A hold with no dimensions covers nothing.
create or replace function _hold_covers(p_scope jsonb, p_table text, p_id text, p_meta jsonb) returns boolean
language plpgsql stable security definer set search_path = public as $$
declare dims int := 0; created date := nullif(left(p_meta ->> 'created_at', 10), '')::date;
begin
  -- Records named one by one are always covered. The other dimensions describe a set and intersect.
  if (coalesce(p_scope -> 'records', '[]')) ? (p_table || ':' || p_id) then return true; end if;
  if jsonb_array_length(coalesce(p_scope -> 'tables', '[]')) > 0 then
    dims := dims + 1;
    if not (p_scope -> 'tables') ? p_table then return false; end if;
  end if;
  if jsonb_array_length(coalesce(p_scope -> 'series', '[]')) > 0 then
    dims := dims + 1;
    if not exists (select 1 from record_classifications c where c.table_name = p_table and c.record_id = p_id
                    and (p_scope -> 'series') ? c.series_number) then return false; end if;
  end if;
  if jsonb_array_length(coalesce(p_scope -> 'departments', '[]')) > 0 then
    dims := dims + 1;
    if not (p_scope -> 'departments') ?| array[p_meta ->> 'department', p_meta ->> 'department_id'] then return false; end if;
  end if;
  if jsonb_array_length(coalesce(p_scope -> 'custodians', '[]')) > 0 then
    dims := dims + 1;
    if not (p_scope -> 'custodians') ?| array[p_meta ->> 'created_by', p_meta ->> 'custodian', p_meta ->> 'person_id', p_meta ->> 'person'] then return false; end if;
  end if;
  if p_scope ? 'date_from' then
    dims := dims + 1;
    if created is null or created < (p_scope ->> 'date_from')::date then return false; end if;
  end if;
  if p_scope ? 'date_to' then
    dims := dims + 1;
    if created is null or created > (p_scope ->> 'date_to')::date then return false; end if;
  end if;
  return dims > 0;
end $$;

-- Active holds covering a row, given its table, id and row data.
create or replace function _holds_on(p_table text, p_id text, p_meta jsonb) returns uuid[]
language sql stable security definer set search_path = public as $$
  select coalesce(array_agg(h.id order by h.hold_no), '{}') from legal_holds h
   where h.status = 'active' and _hold_covers(h.scope, p_table, p_id, p_meta)
$$;

-- Active holds on a stored record (looks the row up so every dimension can be checked).
create or replace function record_holds(p_table text, p_id text) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare meta jsonb;
begin
  if (select current_level()) not between 1 and 5 then return '[]'; end if;
  if not exists (select 1 from pg_attribute where attrelid = to_regclass('public.' || p_table) and attname = 'org_id' and not attisdropped) then
    return '[]';
  end if;
  if _record_key_column(p_table) is null then return '[]'; end if;
  execute format('select to_jsonb(t) from %I t where t.%I::text = $1', p_table, _record_key_column(p_table)) into meta using p_id;
  return coalesce((select jsonb_agg(jsonb_build_object('hold_id', h.id, 'hold_no', h.hold_no, 'matter_name', h.matter_name, 'matter_type', h.matter_type))
                     from legal_holds h where h.id = any (_holds_on(p_table, p_id, coalesce(meta, '{}')))), '[]');
end $$;

-- ---------------------------------------------------------------- the database-level guard
create or replace function _legal_hold_guard() returns trigger
language plpgsql security definer set search_path = public as $$
declare meta jsonb := to_jsonb(old); held uuid[]; nums text;
begin
  -- When a whole organization is deleted the parent row is already gone; organizations has its own guard.
  if not exists (select 1 from organizations where id = (meta ->> 'org_id')::uuid) then return old; end if;
  held := _holds_on(tg_table_name, coalesce(meta ->> 'id', meta ->> 'person'), meta);
  if cardinality(held) > 0 then
    select string_agg('H-' || hold_no, ', ' order by hold_no) into nums from legal_holds where id = any (held);
    -- No audit row here: the error rolls the statement back, audit row included. Server functions that delete
    -- catch hint 'legal_hold' and log the refusal with refuse().
    raise exception 'This record is under legal hold %. It can''t be deleted until the hold is released (Local Gov''t Code §202.002).', nums
      using errcode = 'P0001', hint = 'legal_hold';
  end if;
  return old;
end $$;

-- Adds the guard to a table. Every module that deletes records calls this in its migration.
create or replace function _legal_hold_guard_on(t regclass) returns void
language plpgsql set search_path = public as $$
begin
  execute format('drop trigger if exists legal_hold_guard on %s', t);
  execute format('create trigger legal_hold_guard before delete on %s for each row execute function _legal_hold_guard()', t);
end $$;
revoke all on function _legal_hold_guard_on(regclass) from public;

-- A district with an active hold can't be deleted. Demo sandboxes can (synthetic data).
create or replace function _legal_hold_org_guard() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if old.kind = 'district' and exists (select 1 from legal_holds where org_id = old.id and status = 'active') then
    raise exception 'This district has active legal holds and can''t be deleted.' using errcode = 'P0001', hint = 'legal_hold';
  end if;
  return old;
end $$;
create trigger legal_hold_org_guard before delete on organizations for each row execute function _legal_hold_org_guard();

-- First guarded tables: Core, Business Office, Work Orders, HR, messaging and AI drafts.
select _legal_hold_guard_on(t) from unnest(array[
  'records', 'documents', 'tasks',
  'requisitions', 'purchase_orders', 'invoices', 'payment_runs', 'ledger',
  'work_orders', 'inspections', 'wo_drafts',
  'hr_employees', 'applications',
  'email_outbox']::regclass[]) t;

-- ---------------------------------------------------------------- hold service
create or replace function _may_place_hold(p_person uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from people where id = p_person and level = 5)
      or exists (select 1 from legal_role_holders where person_id = p_person and ended_at is null
                 and role in ('legal_counsel', 'records_management_officer'))
$$;

create or replace function _check_hold_scope(p_scope jsonb) returns text
language plpgsql immutable as $$
declare k text;
begin
  if jsonb_typeof(p_scope) <> 'object' then return 'Scope must be an object.'; end if;
  for k in select jsonb_object_keys(p_scope) loop
    if k not in ('tables', 'records', 'series', 'departments', 'custodians', 'date_from', 'date_to', 'keywords', 'systems', 'students', 'modules') then
      return format('Unknown scope dimension "%s".', k);
    end if;
  end loop;
  if (p_scope ? 'date_from' and (p_scope ->> 'date_from') !~ '^\d{4}-\d{2}-\d{2}$') or (p_scope ? 'date_to' and (p_scope ->> 'date_to') !~ '^\d{4}-\d{2}-\d{2}$') then
    return 'Dates are YYYY-MM-DD.';
  end if;
  return null;
end $$;

create or replace function place_hold(p_matter text, p_matter_type text, p_scope jsonb, p_reason text,
                                      p_contact uuid default null, p_custodians uuid[] default '{}', p_department text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); why text; hid uuid; n int; c uuid;
begin
  if not _may_place_hold(me) then
    return refuse('legal.hold.place', 'Only district counsel, the RMO or the Superintendent places legal holds.', p_matter);
  end if;
  if coalesce(trim(p_matter), '') = '' or coalesce(trim(p_reason), '') = '' then
    return jsonb_build_object('allowed', false, 'reason', 'Name the matter and say why it needs a hold.');
  end if;
  why := _check_hold_scope(p_scope);
  if why is not null then return jsonb_build_object('allowed', false, 'reason', why); end if;
  if not (legal_value('holds.triggers') ? p_matter_type or p_matter_type = 'other') then
    return jsonb_build_object('allowed', false, 'reason', 'Choose a hold trigger from the district''s list, or "other".');
  end if;
  select coalesce(max(hold_no), 0) + 1 into n from legal_holds;
  insert into legal_holds (hold_no, matter_name, matter_type, responsible_contact, initiating_department, scope, reason,
                           review_interval_days, next_review_date, placed_by)
  values (n, p_matter, p_matter_type, coalesce(p_contact, me), p_department, p_scope, p_reason,
          (legal_value('holds.review_interval_days'))::int, current_date + (legal_value('holds.review_interval_days'))::int, me)
  returning id into hid;
  foreach c in array coalesce(p_custodians, '{}') loop
    insert into legal_hold_notices (hold_id, custodian) values (hid, c) on conflict do nothing;
  end loop;
  perform write_audit('legal.hold.place', 'Allowed', format('H-%s %s (%s) %s', n, p_matter, p_matter_type, p_scope));
  perform _publish('governance.hold.placed', jsonb_build_object('hold_id', hid, 'hold_no', n, 'matter_type', p_matter_type), null);
  return jsonb_build_object('allowed', true, 'id', hid, 'hold_no', n);
end $$;

-- Add records, series or other scope to a hold (e.g. once a PIA request's responsive records are found).
create or replace function extend_hold_scope(p_hold uuid, p_add jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare h legal_holds; why text := _check_hold_scope(p_add); k text; merged jsonb;
begin
  select * into h from legal_holds where id = p_hold for update;
  if not found or h.status <> 'active' then return jsonb_build_object('allowed', false, 'reason', 'No active hold with that id.'); end if;
  if not (_may_place_hold(current_person_id()) or h.responsible_contact = current_person_id()) then
    return refuse('legal.hold.scope', 'Only the hold''s contact, counsel, the RMO or the Superintendent changes its scope.', h.matter_name);
  end if;
  if why is not null then return jsonb_build_object('allowed', false, 'reason', why); end if;
  merged := h.scope;
  for k in select jsonb_object_keys(p_add) loop
    if jsonb_typeof(p_add -> k) = 'array' then
      merged := jsonb_set(merged, array[k], (select coalesce(jsonb_agg(distinct x), '[]') from jsonb_array_elements(coalesce(merged -> k, '[]') || (p_add -> k)) x));
    else
      merged := jsonb_set(merged, array[k], p_add -> k);
    end if;
  end loop;
  update legal_holds set scope = merged where id = p_hold;
  perform write_audit('legal.hold.scope', 'Allowed', format('H-%s + %s', h.hold_no, p_add));
  return jsonb_build_object('allowed', true, 'scope', merged);
end $$;

create or replace function acknowledge_hold(p_hold uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
begin
  update legal_hold_notices set acknowledged_at = coalesce(acknowledged_at, now())
   where hold_id = p_hold and custodian = current_person_id();
  if not found then return jsonb_build_object('allowed', false, 'reason', 'You have no notice for this hold.'); end if;
  perform write_audit('legal.hold.acknowledge', 'Allowed', p_hold::text);
  return jsonb_build_object('allowed', true);
end $$;

-- Release ends the suspension. It never destroys anything: records simply return to normal retention review.
create or replace function release_hold(p_hold uuid, p_note text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); h legal_holds; allowed jsonb := legal_value('holds.release_authority'); ok boolean; recalc jsonb;
begin
  select * into h from legal_holds where id = p_hold for update;
  if not found or h.status <> 'active' then return jsonb_build_object('allowed', false, 'reason', 'No active hold with that id.'); end if;
  if exists (select 1 from people where id = me and level = 6) then
    return refuse('legal.hold.release', 'The System Architect never releases holds.', 'H-' || h.hold_no);
  end if;
  ok := (allowed ? 'superintendent' and exists (select 1 from people where id = me and level = 5))
     or exists (select 1 from legal_role_holders r where r.person_id = me and r.ended_at is null and allowed ? r.role);
  if not ok then
    return refuse('legal.hold.release', format('Only %s may release holds (holds.release_authority).',
                  (select string_agg(replace(x, '_', ' '), ' or ') from jsonb_array_elements_text(allowed) x)), 'H-' || h.hold_no);
  end if;
  if coalesce(trim(p_note), '') = '' then
    return jsonb_build_object('allowed', false, 'reason', 'Record why the matter is resolved.');
  end if;
  update legal_holds set status = 'released', released_by = me, released_at = now(), release_note = p_note where id = p_hold;
  -- Classified records the hold covered and that no other hold still covers: back to normal retention review.
  select coalesce(jsonb_agg(distinct jsonb_build_object('table', c.table_name, 'id', c.record_id)), '[]') into recalc
    from record_classifications c
   where _hold_covers(h.scope, c.table_name, c.record_id, '{}')
     and cardinality(_holds_on(c.table_name, c.record_id, '{}')) = 0;
  perform write_audit('legal.hold.release', 'Allowed', format('H-%s: %s', h.hold_no, p_note));
  perform _publish('governance.hold.released', jsonb_build_object('hold_id', h.id, 'hold_no', h.hold_no), null);
  return jsonb_build_object('allowed', true, 'recalculate', recalc, 'destroyed', '[]'::jsonb);
end $$;

-- ---------------------------------------------------------------- classification service
create or replace function classify_record(p_table text, p_id text, p_series text[], p_triggers jsonb default '{}')
returns jsonb language plpgsql security definer set search_path = public as $$
declare s text; me uuid := current_person_id();
begin
  if (select current_level()) not between 1 and 5 then
    return refuse('records.classify', 'Only district staff classify records.', p_table || ':' || p_id);
  end if;
  if cardinality(coalesce(p_series, '{}')) = 0 then return jsonb_build_object('allowed', false, 'reason', 'Choose at least one series.'); end if;
  foreach s in array p_series loop
    if not exists (select 1 from retention_series where series_number = s and record_type = 'series') then
      return jsonb_build_object('allowed', false, 'reason', format('%s isn''t a retention series in an adopted schedule.', s));
    end if;
  end loop;
  if not exists (select 1 from pg_attribute where attrelid = to_regclass('public.' || p_table) and attname = 'org_id' and not attisdropped) then
    return jsonb_build_object('allowed', false, 'reason', 'Unknown record table.');
  end if;
  foreach s in array p_series loop
    insert into record_classifications (table_name, record_id, series_number, trigger_dates, classified_by)
    values (p_table, p_id, s, coalesce(p_triggers, '{}'), me)
    on conflict (org_id, table_name, record_id, series_number)
    do update set trigger_dates = record_classifications.trigger_dates || excluded.trigger_dates, classified_by = me, classified_at = now();
  end loop;
  perform write_audit('records.classify', 'Allowed', format('%s:%s → %s', p_table, p_id, p_series));
  return jsonb_build_object('allowed', true);
end $$;

-- Lineage is written by server code (exports, integrations, indexing), not by people.
create or replace function _record_copy(p_table text, p_id text, p_system text, p_kind text, p_ref text default null) returns void
language sql security definer set search_path = public as $$
  insert into record_lineage (table_name, record_id, system, kind, copy_ref) values (p_table, p_id, p_system, p_kind, p_ref)
$$;

-- ---------------------------------------------------------------- automatic hold for public information requests
create or replace function _pia_auto_hold() returns trigger
language plpgsql security definer set search_path = public as $$
declare n int; contact uuid;
begin
  if new.kind <> 'public_information' or coalesce(legal_value('holds.triggers') ->> 'public_information_request', 'automatic') <> 'automatic' then
    return new;
  end if;
  select person_id into contact from legal_role_holders where role = 'legal_counsel' and ended_at is null order by assigned_at limit 1;
  contact := coalesce(contact, new.created_by, (select id from people where level = 5 order by full_name limit 1));
  if contact is null then return new; end if;
  select coalesce(max(hold_no), 0) + 1 into n from legal_holds;
  -- The request itself is held at once. Responsive records join the scope as they're found (extend_hold_scope).
  insert into legal_holds (hold_no, matter_name, matter_type, responsible_contact, scope, reason, source_task, placed_by, next_review_date)
  values (n, 'Public information request: ' || new.title, 'public_information_request', contact,
          jsonb_build_object('records', jsonb_build_array('tasks:' || new.id)),
          'Records subject to a Public Information Act request may not be destroyed until the request is resolved (Local Gov''t Code §202.002(b)).',
          new.id, new.created_by, current_date + 30);
  perform write_audit('legal.hold.place', 'Allowed', format('H-%s automatic for PIA task %s', n, new.id));
  perform _publish('governance.hold.placed', jsonb_build_object('hold_no', n, 'matter_type', 'public_information_request', 'task', new.id), null);
  return new;
end $$;
create trigger pia_auto_hold after insert on tasks for each row execute function _pia_auto_hold();

-- Records submitted to a PIA task through the task engine join that task's hold.
create or replace function hold_pia_records(p_task uuid, p_table text, p_ids text[]) returns jsonb
language plpgsql security definer set search_path = public as $$
declare h uuid;
begin
  if (select current_level()) not between 1 and 5 then return refuse('legal.hold.scope', 'Only district staff add responsive records.', p_task::text); end if;
  select id into h from legal_holds where source_task = p_task and status = 'active';
  if h is null then return jsonb_build_object('allowed', false, 'reason', 'This request has no active hold.'); end if;
  update legal_holds set scope = jsonb_set(scope, '{records}',
           (select coalesce(jsonb_agg(distinct x), '[]') from jsonb_array_elements(coalesce(scope -> 'records', '[]') ||
              (select jsonb_agg(p_table || ':' || i) from unnest(p_ids) i)) x))
   where id = h;
  perform write_audit('legal.hold.scope', 'Allowed', format('PIA %s + %s %s', p_task, p_table, p_ids));
  return jsonb_build_object('allowed', true, 'hold_id', h);
end $$;

-- ---------------------------------------------------------------- impact preview: real record counts
create or replace function _legal_affected_records(p_key text, p_value jsonb) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare series text[]; total int; held int;
begin
  if p_key in ('records.local_extensions', 'records.av_interpretations') and jsonb_typeof(p_value) = 'object' then
    series := array(select jsonb_object_keys(p_value));
  elsif p_key in ('records.schedule_sd.adopted', 'records.schedule_gr.adopted', 'records.schedule_tx.adopted') then
    series := array(select series_number from retention_series where schedule_code = upper(split_part(split_part(p_key, '.', 2), '_', 2)));
  elsif p_key = 'records.schedule_editions' then
    series := array(select series_number from retention_series);
  else
    return jsonb_build_object('count', null, 'note', 'This setting doesn''t change retention of classified records.');
  end if;
  select count(distinct (table_name, record_id)) into total from record_classifications where series_number = any (series);
  select count(distinct (c.table_name, c.record_id)) into held from record_classifications c
   where c.series_number = any (series) and cardinality(_holds_on(c.table_name, c.record_id, '{}')) > 0;
  return jsonb_build_object('count', total, 'under_active_hold', held, 'series', to_jsonb(series[1:50]),
                            'scheduled_for_disposition', null,
                            'note', 'Scheduled dispositions are counted once disposition (phase 4) is built.');
end $$;

revoke all on function _record_key_column(text), _hold_covers(jsonb, text, text, jsonb), _holds_on(text, text, jsonb), record_holds(text, text),
  _legal_hold_guard(), _legal_hold_org_guard(), _may_place_hold(uuid), _check_hold_scope(jsonb),
  place_hold(text, text, jsonb, text, uuid, uuid[], text), extend_hold_scope(uuid, jsonb), acknowledge_hold(uuid),
  release_hold(uuid, text), classify_record(text, text, text[], jsonb), _record_copy(text, text, text, text, text),
  _pia_auto_hold(), hold_pia_records(uuid, text, text[]), _legal_affected_records(text, jsonb) from public, anon;
grant execute on function record_holds(text, text), place_hold(text, text, jsonb, text, uuid, uuid[], text),
  extend_hold_scope(uuid, jsonb), acknowledge_hold(uuid), release_hold(uuid, text), classify_record(text, text, text[], jsonb),
  hold_pia_records(uuid, text, text[]) to authenticated;

select _hand_functions_to_app();
