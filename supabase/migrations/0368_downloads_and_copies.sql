-- 0368: taking data out, safely (docs/work-orders/2026-12-23-downloads-and-copies.md).
--
-- What was wrong, each checked on a copy of the demo before this file:
--   - a list could not be downloaded. The shared table on the website has no such button, so people would copy rows by hand,
--     and nothing would say who took what;
--   - a district that leaves had no copy it could read without our tools. The district backup (0289) is one sealed file that
--     only a restore script opens, any of four people may start it alone, and nothing records why or for whom;
--   - a reporting tool had nothing to read but the records themselves, names and all.
--
-- What is built:
--   1. Downloads. The website and the phone make the file from the rows already on the screen, so nothing new is read. They
--      ask log_list_download first: it refuses lists of students and restricted fields, and writes who, which list and how
--      many rows to the audit log. No answer, no file.
--   2. A full copy. The System Architect asks, with a reason and a named receiver; a second person approves after seeing what
--      would be in it; the district-backup Edge Function seals one file for each table to the district's own backup keys,
--      with a manifest. It reuses the backup engine: the same reader behind the wall, the same keys, the same bucket.
--   3. A reporting copy: ten read-only views of counts and amounts in a schema of their own, off until the district turns
--      them on. No key and no address is opened here.
--
-- Who may hold a full copy, and why. The System Architect never reads records (CLAUDE.md, Authority model), so they may ask
-- and never receive. The receiver is someone who may already download a backup: the Superintendent, the CTO or the Director
-- of IT. The approver is another one of those three, and the Superintendent is always one of the two. So three different
-- people take part, and the file still opens only with a backup key file the district keeps offline.

create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text, p_times int default 1) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> p_times then raise exception 'copies: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;

insert into settings (org_id, key, value, basis, category, label, description, value_type, owner, min_value, max_value)
select o.id, x.key, x.value::jsonb, x.basis, 'Security', x.label, x.descr, x.vtype, 'architect', x.lo, x.hi
  from organizations o, (values
  ('list_downloads_on', 'true', 'District choice.', 'Staff may download the lists they can see',
   'A Download button under the lists cleared for it, on the website and the phone. The file holds only what is on the screen, and each download is in the audit log. Only screens cleared for it have the button: never lists of students, private facts about employees or restricted fields. Student Records has its own export, with a reason and a second person.', 'boolean', null, null),
  ('district_copy_days', '7', 'District choice.', 'Days a full copy stays on the server',
   'After this many days the sealed files of an approved full copy are deleted from the server, downloaded or not.', 'number', 1, 30),
  ('reporting_copy_on', 'false', 'District choice. Off until the district turns it on.', 'Reporting copy',
   'Read-only counts and amounts by campus, month and department for a reporting tool the district already owns. No names, no student or employee records. While this is off, every reporting view is empty.', 'boolean', null, null),
  ('reporting_small_group', '10', 'UNVERIFIED — LEGAL REVIEW REQUIRED. No figure is set in law that K12 Stack has read; 10 is a cautious starting point.', 'Hide groups smaller than',
   'In the reporting copy, a count of students or staff below this number is left blank, so nobody can be picked out of a small group.', 'number', 5, 100)
  ) x(key, value, basis, label, descr, vtype, lo, hi)
on conflict do nothing;

-- ================================================================== 1. Downloading a list
-- Which screens' lists may be downloaded. A list is here only after someone read what it shows: a screen that isn't named, or
-- that a later change adds, is refused until it is added on purpose. Left out: anything that can name a student or a family;
-- leave, pay, clearances, appraisals and other private facts about employees; people outside the district and how to reach
-- them; closed, legal or unreleased matters; and how the district is protected.
create function _list_download_offered(p_stack text, p_screen text) returns boolean
language sql immutable set search_path = public as $$
  select coalesce(p_screen = any (case p_stack
    when 'core' then array['Org chart', 'Job titles', 'Approval paths', 'Stacks']
    when 'work_orders' then array['Overview', 'Work orders', 'Assets and PM', 'Parts', 'Inspections', 'Cleanliness', 'Campus health']
    when 'facility_rentals' then array['Overview', 'Venues', 'Blackouts', 'Organizations']
    when 'projects' then array['Overview', 'Projects', 'Funding', 'Change orders', 'Pay applications', 'RFIs and submittals', 'Board report']
    when 'energy' then array['Command center', 'Accounts and meters', 'Bills', 'Budget and forecast', 'Equipment']
    when 'business_office' then array['Overview', 'Budget', 'Chart of accounts', 'Requisitions', 'Purchase orders', 'Contracts', 'Procurements', 'Vendors', 'Inventory', 'Accounts payable', 'Payment runs',
      'Payments by year', 'Journal', 'General ledger', 'Financial statements', 'Year end', 'Capital assets', 'Old checks', 'Leases', 'Debt', 'Investments', 'Grants', 'Working papers', 'Board report', 'Contract review']
    when 'technology' then array['Equipment', 'Replacement plan', 'Supplies', 'Purchasing']
    when 'planning_funding' then array['Overview', 'Priorities', 'Plans', 'Funding', 'Progress', 'Reviews', 'Grants', 'Compliance', 'Requirement library', 'What the law asks']
    when 'governance' then array['Calendar', 'Meetings', 'Agendas', 'Directives', 'Policies', 'Policy audit', 'Law changes', 'Training']
    when 'hr' then array['Positions', 'Jobs', 'Calendars', 'Credentials']
    when 'transportation' then array['Fleet', 'State reports', 'What the rules ask']
    when 'safety' then array['Calendar', 'Drills', 'Equipment', 'What the rules ask']
  end), false)
$$;
-- Why a list may not be downloaded, or null. Two tests, because one screen may show several lists: the screen, and the
-- names of the columns.
create function _list_download_why_not(p_stack text, p_screen text, p_columns text[]) returns text
language sql immutable set search_path = public as $$
  select case
    when p_stack in ('student_records', 'learning') or exists (select 1 from unnest(p_columns) c where c ~* '\m(students?|pupils?|riders?|parents?|guardians?|child|children|family|families)\M')
      then 'This list can name students or their families, so it isn''t downloaded from the screen. Student Records exports student lists, under Data protection, with a reason and a second person.'
    when not _list_download_offered(p_stack, p_screen)
      then 'This list can hold private or protected facts, so it is read on the screen and not downloaded.'
    when exists (select 1 from unnest(p_columns) c where c ~* '\m(ssn|social security|employee id|birth|born|birthday|age group|routing|account number|bank details|tax id|tin|medical|health|diagnosis|disability|doctor|accommodations?|race|ethnicity|gender|sex|religion|immigration|garnishment|withholding|deductions?|background|clearance|pin|password|badge|home address|phone|cell|mobile|e-?mail)\M')
      then 'This list holds a restricted field, so it is read on the screen and not downloaded.'
  end
$$;

create function log_list_download(p_stack text, p_screen text, p_columns text[], p_rows int, p_from text default 'website') returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); lvl int := current_level(); cols text[]; scr text := left(regexp_replace(coalesce(p_screen, ''), '[^[:alnum:] ,''&/-]', '', 'g'), 60); why text;
begin
  if me is null or lvl is null or lvl < 1 then
    return refuse('core.list.download', 'Only district staff download lists. Ask Board Services for a copy.');
  end if;
  if not exists (select 1 from stack_catalog where app_id = p_stack) and p_stack is distinct from 'core' then
    return refuse('core.list.download', 'That screen isn''t one K12 Stack knows.');
  end if;
  if not coalesce((_setting('list_downloads_on') #>> '{}')::boolean, false) then
    return refuse('core.list.download', 'Your district has turned off downloading lists.', p_stack || '/' || scr);
  end if;
  if coalesce(p_rows, 0) < 1 or coalesce(cardinality(p_columns), 0) not between 1 and 60 then
    return jsonb_build_object('allowed', false, 'reason', 'There is nothing on this list to download.');
  end if;
  -- the person must be able to open the screen the list is on; a name that isn't a screen is nobody's
  if not coalesce(case when p_stack = 'core' then core_admin() else _app_menu_may(p_stack, p_screen) end, false) then
    return refuse('core.list.download', 'That screen isn''t part of your work, so its list isn''t yours to download.', p_stack || '/' || scr);
  end if;
  select array_agg(left(trim(c), 60) order by o) into cols from unnest(p_columns) with ordinality u(c, o);
  why := _list_download_why_not(p_stack, p_screen, cols);
  -- the same screen shows vendor checks to Accounts Payable and paychecks to Payroll: a paycheck nobody cashed is private
  if why is null and p_stack = 'business_office' and p_screen = 'Old checks' and coalesce(payroll_staff(), false) then
    why := 'Your old checks include paychecks, so the list is read on the screen and not downloaded.';
  end if;
  if why is not null then return refuse('core.list.download', why, p_stack || '/' || scr); end if;
  perform write_audit('core.list.download', 'Allowed', format('%s/%s: %s rows, from the %s. Columns: %s', p_stack, scr, p_rows,
    case when p_from = 'phone' then 'phone' else 'website' end, left(array_to_string(cols, ', '), 400)));
  return jsonb_build_object('allowed', true, 'rows', p_rows);
end $$;

-- ================================================================== 2. A full copy of the district's records
create table district_copies (
  id           uuid primary key default gen_random_uuid(),
  reason       text not null check (length(reason) between 10 and 500),
  going_to     text not null check (length(going_to) between 3 and 200),
  receiver     uuid not null references people(id),
  requested_by uuid not null references people(id),
  requested_at timestamptz not null default now(),
  contents     jsonb not null default '[]',
  row_count    bigint not null default 0,
  status       text not null default 'Waiting' check (status in ('Waiting', 'Approved', 'Refused', 'Withdrawn')),
  decided_by   uuid references people(id),
  decided_at   timestamptz,
  decision_note text,
  backup       uuid references district_backups(id) on delete set null,
  expires_at   timestamptz,
  downloaded_at timestamptz
);
select _org_table('district_copies');
create unique index district_copies_one_open on district_copies (org_id) where status = 'Waiting';
comment on table district_copies is 'Requests for a full copy of the district''s own records: who asked, why, who receives it, who approved it (0368). Read through district_copies_overview() only.';
-- No read policy: district_copies_overview() shows them to the people who may see backups.

alter table district_backups drop constraint district_backups_kind_check;
alter table district_backups add constraint district_backups_kind_check check (kind in ('scheduled', 'on_demand', 'copy'));

insert into notification_topics (topic, module, label, required, default_channels, subject, body, link) values
  ('core.copy_review', 'core', 'A full copy of the district''s records', true, '{inapp,email}',
   'Full copy of the district''s records: {what}', '{what}. Open Core › Backups to see who asked, why, and what is in it.', '#/core/backups')
on conflict (topic) do nothing;

-- What would be in it: each table with its rows, and whether it points at a student. Counts and names of tables only.
create function _copy_contents() returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare t text; n bigint; out jsonb := '[]'; red text[] := _backup_redacted(); kids oid[];
begin
  select array_agg(distinct c.conrelid) into kids from pg_constraint c where c.contype = 'f' and c.confrelid in ('students'::regclass, 'guardians'::regclass);
  foreach t in array _backup_tables() loop
    execute format('select count(*) from public.%I where org_id = $1', t) into n using current_org();
    continue when n = 0;
    out := out || jsonb_build_object('table', t, 'rows', n,
      'students', t in ('students', 'guardians') or ('public.' || quote_ident(t))::regclass = any (kids),
      'left_out', (select coalesce(jsonb_agg(a.attname order by a.attnum), '[]') from pg_attribute a
                    where a.attrelid = ('public.' || quote_ident(t))::regclass and a.attname = any (red) and not a.attisdropped));
  end loop;
  return out;
end $$;

create function _copy_receivers() returns table (id uuid, full_name text, title text)
language sql stable security definer set search_path = public as $$
  select p.id, p.full_name, p.title from people p where p.active and p.level between 1 and 5 and _backup_can(p.id, 'download') and _access_state(p.id) is null order by p.level desc, p.full_name
$$;
-- May this person decide this request? One of the three who may download a backup, not the one who asked and not the one who
-- receives it, and the Superintendent unless they are the receiver.
create function _copy_may_decide(p_person uuid, c district_copies) returns boolean
language sql stable security definer set search_path = public as $$
  select _backup_can(p_person, 'download') and not _same_person(p_person, c.requested_by) and not _same_person(p_person, c.receiver)
     and (_backup_role(p_person) = 'superintendent' or _backup_role(c.receiver) = 'superintendent')
$$;

create function request_district_copy(p_reason text, p_receiver uuid, p_going_to text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); why text; kept jsonb; cid uuid; total bigint;
begin
  why := check_authority(me, 'system.copy.request');
  if why is not null then return refuse('core.copy.request', 'Only the System Architect asks for a full copy of the district''s records.'); end if;
  if not _mfa_fresh() then return refuse('core.copy.request', 'Enter a code from your authenticator app again first.'); end if;
  if length(trim(coalesce(p_reason, ''))) < 10 or length(trim(coalesce(p_going_to, ''))) < 3 then
    return jsonb_build_object('allowed', false, 'reason', 'Say why the district needs a full copy and where it will be kept. Both stay with the request.');
  end if;
  if p_receiver is null or not exists (select 1 from _copy_receivers() r where r.id = p_receiver) then
    return refuse('core.copy.request', 'Choose who receives it: the Superintendent, the CTO or the Director of IT. They are the ones who may already download a backup.');
  end if;
  if _same_person(p_receiver, me) then
    return refuse('core.copy.request', 'You can''t receive a copy you ask for. The System Architect never reads records, so someone else receives it.');
  end if;
  if exists (select 1 from district_copies where status = 'Waiting') then return jsonb_build_object('allowed', false, 'reason', 'A request is already waiting for a decision.'); end if;
  kept := _copy_contents();
  select coalesce(sum((x ->> 'rows')::bigint), 0) into total from jsonb_array_elements(kept) x;
  insert into district_copies (reason, going_to, receiver, requested_by, contents, row_count)
    values (left(trim(p_reason), 500), left(trim(p_going_to), 200), p_receiver, me, kept, total) returning id into cid;
  perform _backup_log(null, 'copy_requested', format('%s tables, %s rows', jsonb_array_length(kept), total));
  perform write_audit('core.copy.request', 'Allowed', format('Full copy %s: %s tables, %s rows, for %s', cid, jsonb_array_length(kept), total, (select full_name from people where id = p_receiver)));
  perform notify(p.id, 'core.copy_review', jsonb_build_object('what', format('%s asked for one', (select full_name from people where id = me))))
    from people p, district_copies c where c.id = cid and p.active and p.level between 1 and 5 and _copy_may_decide(p.id, c);
  return jsonb_build_object('allowed', true, 'id', cid, 'tables', jsonb_array_length(kept), 'rows', total);
end $$;

create function decide_district_copy(p_copy uuid, p_approve boolean, p_note text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); c district_copies; bid uuid; days int := coalesce(_setting_num('district_copy_days')::int, 7);
begin
  select * into c from district_copies where id = p_copy for update;
  if c.id is null or c.status <> 'Waiting' then return jsonb_build_object('allowed', false, 'reason', 'That request is not waiting for a decision.'); end if;
  if me is null or not _copy_may_decide(me, c) then
    return refuse('core.copy.decide', case
      when _same_person(me, c.requested_by) then 'A second person decides, not the one who asked.'
      when _same_person(me, c.receiver) then 'Whoever receives the copy doesn''t approve it.'
      else 'The Superintendent decides on a full copy. When the Superintendent is the one receiving it, the CTO or the Director of IT does.' end, p_copy::text);
  end if;
  if not _mfa_fresh() then return refuse('core.copy.decide', 'Enter a code from your authenticator app again first.'); end if;
  if not coalesce(p_approve, false) then
    if coalesce(trim(p_note), '') = '' then return jsonb_build_object('allowed', false, 'reason', 'Say why, so the person who asked knows.'); end if;
    update district_copies set status = 'Refused', decided_by = me, decided_at = now(), decision_note = left(trim(p_note), 500) where id = c.id;
  else
    if not exists (select 1 from backup_keys where approved_by is not null and retired_at is null) then
      return refuse('core.copy.decide', 'There is no approved backup key, so nothing could be sealed. Add a backup key and have a second person approve it, then approve the copy.', p_copy::text);
    end if;
    insert into district_backups (kind, requested_by) values ('copy', c.requested_by) returning id into bid;
    update district_copies set status = 'Approved', decided_by = me, decided_at = now(), decision_note = nullif(left(trim(p_note), 500), ''), backup = bid,
           expires_at = now() + make_interval(days => days) where id = c.id;
  end if;
  perform _backup_log(bid, case when p_approve then 'copy_approved' else 'copy_refused' end);
  perform write_audit('core.copy.decide', 'Allowed', format('Full copy %s %s', c.id, case when p_approve then 'approved' else 'refused' end));
  perform notify(x, 'core.copy_review', jsonb_build_object('what', case when p_approve then 'approved. It is made within the hour' else 'refused' end)) from unnest(array[c.requested_by, c.receiver]) x;
  return jsonb_build_object('allowed', true, 'status', case when p_approve then 'Approved' else 'Refused' end);
end $$;

create function withdraw_district_copy(p_copy uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id();
begin
  update district_copies set status = 'Withdrawn', decided_at = now() where id = p_copy and status = 'Waiting' and _same_person(requested_by, me);
  if not found then return refuse('core.copy.request', 'Only the person who asked withdraws a waiting request.', p_copy::text); end if;
  perform write_audit('core.copy.request', 'Allowed', format('Full copy %s withdrawn', p_copy));
  return jsonb_build_object('allowed', true);
end $$;

-- The Edge Function calls this as the person; it then hands out a link that lasts one minute.
create function district_copy_download(p_copy uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); c district_copies; b district_backups;
begin
  select * into c from district_copies where id = p_copy;
  if c.id is null or me is distinct from c.receiver or not _backup_can(me, 'download') then
    return refuse('core.copy.download', 'Only the person named on the request receives the copy.', p_copy::text);
  end if;
  if not _mfa_fresh() then return refuse('core.copy.download', 'Enter a code from your authenticator app again, then download.'); end if;
  select * into b from district_backups where id = c.backup;
  if c.status <> 'Approved' or c.expires_at <= now() then return refuse('core.copy.download', 'That copy is no longer available. The System Architect can ask for a new one.', p_copy::text); end if;
  if b.id is null or b.status <> 'ready' then return refuse('core.copy.download', 'That copy is not ready yet. It is made within the hour after approval.', p_copy::text); end if;
  update district_copies set downloaded_at = coalesce(downloaded_at, now()) where id = c.id;
  perform _backup_log(b.id, 'copy_downloaded');
  perform write_audit('core.copy.download', 'Allowed', 'Full copy ' || c.id);
  perform notify(x, 'core.copy_review', jsonb_build_object('what', format('downloaded by %s', (select full_name from people where id = me)))) from unnest(array[c.requested_by, c.decided_by]) x;
  return jsonb_build_object('allowed', true, 'path', b.path, 'sha256', b.sha256, 'bytes', b.bytes,
    'name', 'district-copy-' || to_char(b.finished_at at time zone _tz(), 'YYYY-MM-DD') || '.tar');
end $$;

create function district_copies_overview() returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id();
begin
  if me is null or not _backup_can(me, 'see') then
    return jsonb_build_object('allowed', false, 'reason', 'Only the System Architect, the Superintendent, the CTO and the Director of IT see full copies.');
  end if;
  return jsonb_build_object('allowed', true,
    'can_ask', check_authority(me, 'system.copy.request') is null and not exists (select 1 from district_copies where status = 'Waiting'),
    'has_key', exists (select 1 from backup_keys where approved_by is not null and retired_at is null),
    'days', coalesce(_setting_num('district_copy_days'), 7),
    'receivers', (select coalesce(jsonb_agg(jsonb_build_object('id', r.id, 'name', r.full_name, 'title', r.title)), '[]') from _copy_receivers() r where not _same_person(r.id, me)),
    'never_in_it', 'Passwords, sign-in secrets and device enrolments, saved keys, the backup keys themselves, and uploaded files (documents and photos). Fields sealed with the district''s encryption key stay sealed.',
    'copies', (select coalesce(jsonb_agg(x order by x ->> 'requested_at' desc), '[]') from (
      select jsonb_build_object('id', c.id, 'reason', c.reason, 'going_to', c.going_to, 'requested_at', c.requested_at, 'status', c.status, 'rows', c.row_count,
        'requested_by', (select full_name from people where id = c.requested_by), 'receiver', (select full_name from people where id = c.receiver),
        'decided_by', (select full_name from people where id = c.decided_by), 'decided_at', c.decided_at, 'note', c.decision_note, 'expires_at', c.expires_at,
        'downloaded_at', c.downloaded_at, 'contents', c.contents,
        'state', case when c.status <> 'Approved' then c.status when c.expires_at <= now() then 'Deleted from the server' when b.status = 'ready' then 'Ready'
                      when b.status = 'failed' then 'Failed' when b.status = 'deleted' then 'Deleted from the server' else 'Being made' end,
        'error', b.error, 'bytes', b.bytes, 'sha256', b.sha256,
        'can_decide', c.status = 'Waiting' and _copy_may_decide(me, c), 'can_withdraw', c.status = 'Waiting' and _same_person(c.requested_by, me),
        'can_download', c.status = 'Approved' and c.expires_at > now() and b.status = 'ready' and me = c.receiver) x
        from district_copies c left join district_backups b on b.id = c.backup order by c.requested_at desc limit 20) y));
end $$;

-- The backup engine, taught what a copy is: its files go in one .tar, it isn't counted among the backups kept, it is deleted
-- when its days are up, and only its receiver downloads it.
do $$ begin
  perform pg_temp.swap('_backup_excluded()', $x$'backup_events']$x$, $x$'backup_events', 'district_copies']$x$);
  perform pg_temp.swap('_backup_claim(uuid)', $x$jsonb_build_object('id', b.id,$x$, $x$jsonb_build_object('id', b.id, 'kind', b.kind,$x$);
  perform pg_temp.swap('_backup_finish(uuid,uuid,boolean,text,text,bigint,integer,bigint,text[],text)',
    $x$  if p_ok and p_path is distinct from (p_org::text || '/' || p_backup::text || '.k12b') then
    raise exception 'A backup is stored only at <district>/<backup>.k12b';
  end if;
  perform set_config('k12.org', p_org::text, true);$x$,
    $x$  perform set_config('k12.org', p_org::text, true);
  if p_ok and p_path is distinct from (p_org::text || '/' || p_backup::text
       || case when (select kind from district_backups where id = p_backup and org_id = p_org) = 'copy' then '.tar' else '.k12b' end) then
    raise exception 'A backup is stored only at <district>/<backup>.k12b, and a full copy at <district>/<backup>.tar';
  end if;$x$);
  perform pg_temp.swap('_backups_to_prune(uuid)', $x$    select id, path from district_backups where org_id = p_org and status = 'ready'
     order by finished_at desc offset keep) x), '[]'::jsonb);$x$,
    $x$    (select id, path from district_backups where org_id = p_org and status = 'ready' and kind <> 'copy'
     order by finished_at desc offset keep)
    union all
    select b.id, b.path from district_backups b where b.org_id = p_org and b.status = 'ready' and b.kind = 'copy'
       and not exists (select 1 from district_copies c where c.backup = b.id and c.expires_at > now())) x), '[]'::jsonb);$x$);
  perform pg_temp.swap('backup_download(uuid)', $x$if not found or b.status <> 'ready' then$x$, $x$if not found or b.status <> 'ready' or b.kind = 'copy' then$x$);
  perform pg_temp.swap('backup_overview()', $x$where b.status <> 'deleted' order by$x$, $x$where b.status <> 'deleted' and b.kind <> 'copy' order by$x$);
end $$;

-- ================================================================== 3. The reporting copy
-- Counts and amounts only. The views belong to k12_app, so each reads behind the district's wall, and each is empty while
-- the district keeps the setting off. They are in a schema the browser's API doesn't serve, and nobody is given the right to
-- read them here: a later way in (a key, or a reading account on the district's own server) grants that on purpose.
create function _reporting_on() returns boolean
language sql stable security definer set search_path = public as $$ select coalesce((select (value #>> '{}')::boolean from settings where key = 'reporting_copy_on'), false) $$;
create function _reporting_least() returns int
language sql stable security definer set search_path = public as $$ select greatest(5, coalesce(_setting_num('reporting_small_group')::int, 10)) $$;
create function _reporting_ticket_kind(p_kind text) returns boolean
language sql stable security definer set search_path = public as $$ select coalesce((select case when jsonb_typeof(value) = 'array' then value ? p_kind end from settings where key = 'it_categories'), false) $$;
-- Text a person typed as a title or a note is never carried: only campuses, departments, account codes, the district's own
-- lists and the software's own words for a state. A project goes by its number, because its name is typed.

create schema if not exists reporting;
revoke all on schema reporting from public;
grant usage, create on schema reporting to k12_app;
comment on schema reporting is 'The reporting copy (0368): counts and amounts by campus, month and department, with no names. Empty until the district turns it on. docs/reporting-copy.md.';

create view reporting.work_orders_by_month as
  select l.name as campus, date_trunc('month', w.created_at)::date as month, w.priority, w.status, count(*) as work_orders,
         round(avg(extract(epoch from w.completed_at - w.created_at) / 86400)::numeric, 1) as average_days_to_finish
    from work_orders w left join records l on l.id = w.location where (select _reporting_on()) group by 1, 2, 3, 4;
-- When a campus has a small grade, the next smallest is hidden too, until the hidden ones together reach the least. Otherwise
-- the campus's total, which is easy to come by, less the grades that show would give the small one away.
create view reporting.students_by_campus as
  select g.campus, g.grade, case when g.shown then g.n end as students, not g.shown as hidden
    from (select x.*, x.n >= x.least and (x.fewest >= x.least or coalesce(sum(x.n) over (partition by x.campus order by x.n, x.grade rows between unbounded preceding and 1 preceding), 0) >= x.least) as shown
            from (select l.name as campus, s.grade, count(*) as n, (select _reporting_least()) as least, min(count(*)) over (partition by l.name) as fewest
                    from students s left join records l on l.id = s.campus where (select _reporting_on()) and s.status = 'enrolled' group by 1, 2) x) g;
-- One row for each campus, month and kind of mark. Hidden when fewer students than the least stand behind any kind that month,
-- so a hidden count can't be worked out from the others.
create view reporting.attendance_by_month as
  select x.campus, x.month, x.kind, case when x.fewest >= (select _reporting_least()) then x.marks end as marks, x.fewest < (select _reporting_least()) as hidden
    from (select l.name as campus, date_trunc('month', a.day)::date as month, coalesce(c.kind, 'other') as kind, count(*) as marks,
                 min(count(distinct a.student)) over (partition by l.name, date_trunc('month', a.day)) as fewest
            from attendance a join students s on s.id = a.student left join records l on l.id = s.campus left join attendance_codes c on c.code = a.code
           where (select _reporting_on()) group by l.name, date_trunc('month', a.day), coalesce(c.kind, 'other')) x;
create view reporting.staff_by_department as
  select u.name as department, case when count(distinct a.person_id) >= (select _reporting_least()) then count(distinct a.person_id) end as staff,
         count(distinct a.person_id) < (select _reporting_least()) as hidden
    from role_assignments a join org_units u on u.id = a.department_id where (select _reporting_on()) and assignment_active(a) group by u.name;
-- Pay and benefits (the 61 objects) are one line a month for the whole district: a fund and function with one person in it
-- would otherwise show that person's pay, and what they pay for insurance.
create view reporting.spending_by_month as
  select x.month, case when x.pay then 'All funds' else x.fund end as fund, case when x.pay then 'All functions' else x.function end as function,
         case when x.pay then 'Pay and benefits' else x.object end as object, sum(x.spent) as spent
    from (select date_trunc('month', e.entry_date)::date as month, r.data -> 'fasrg' ->> 'fund' as fund, r.data -> 'fasrg' ->> 'function' as function, r.data -> 'fasrg' ->> 'object' as object,
                 r.data -> 'fasrg' ->> 'object' like '61%' as pay, l.debit - l.credit as spent
            from journal_lines l join journal_entries e on e.id = l.entry join records r on r.id = l.account
           where (select _reporting_on()) and journal_in_books(e.status) and r.data -> 'fasrg' ->> 'object' like '6%') x group by 1, 2, 3, 4;
create view reporting.purchase_orders_by_month as
  select date_trunc('month', p.issued_at)::date as month, u.name as department, p.status, count(*) as purchase_orders, sum(p.amount) as amount
    from purchase_orders p left join org_units u on u.id = p.department where (select _reporting_on()) group by 1, 2, 3;
create view reporting.utilities_by_month as
  select date_trunc('month', b.period_end)::date as month, a.commodity, count(*) as bills, sum(b.usage) as usage, sum(b.amount) as amount
    from utility_bills b join utility_accounts a on a.id = b.account where (select _reporting_on()) group by 1, 2;
-- A ticket's kind is one of the district's own list, or Other: nothing a person typed is carried.
create view reporting.technology_tickets_by_month as
  select l.name as campus, date_trunc('month', t.created_at)::date as month, case when _reporting_ticket_kind(t.category) then t.category else 'Other' end as category, t.priority, count(*) as tickets,
         count(*) filter (where t.resolved_at is not null) as resolved, round(avg(extract(epoch from t.resolved_at - t.created_at) / 3600)::numeric, 1) as average_hours_to_resolve
    from it_tickets t left join records l on l.id = t.location where (select _reporting_on()) group by 1, 2, 3, 4;
create view reporting.rentals_by_month as
  select l.name as campus, date_trunc('month', lower(r.during))::date as month, r.status, count(*) as reservations
    from reservations r join venues v on v.id = r.venue left join records l on l.id = v.location where (select _reporting_on()) group by 1, 2, 3;
create view reporting.capital_projects as
  select p.id as project, p.phase, l.name as campus, p.starts, p.substantial_completion,
         (select sum(amount) from project_budget b where b.project = p.id) as budget, (select sum(amount) from project_actuals x where x.project = p.id) as spent
    from capital_projects p left join records l on l.id = p.location where (select _reporting_on());

do $$ declare v text; begin
  for v in select viewname from pg_views where schemaname = 'reporting' loop
    execute format('alter view reporting.%I owner to k12_app', v);
    execute format('alter view reporting.%I set (security_barrier = true)', v);   -- a reader's own function runs on the answer, never on the rows behind it
    execute format('revoke all on reporting.%I from public', v);
  end loop;
end $$;
revoke create on schema reporting from k12_app;

comment on view reporting.work_orders_by_month is 'Work orders opened each month at each campus, by priority and state, with the average days to finish.';
comment on view reporting.students_by_campus is 'Students enrolled today at each campus and grade. Small groups are blank, and enough of the others that a small one can''t be worked out.';
comment on view reporting.attendance_by_month is 'Attendance marks each month at each campus: present, absent, tardy. A month is blank when few students stand behind any one of them.';
comment on view reporting.staff_by_department is 'People working in each department today. Small departments are blank.';
comment on view reporting.spending_by_month is 'Posted spending each month by fund, function and object. Pay and benefits are one line for the whole district.';
comment on view reporting.purchase_orders_by_month is 'Purchase orders issued each month by department and state, with their total.';
comment on view reporting.utilities_by_month is 'Utility bills by the month they end: how many, how much was used and what it cost.';
comment on view reporting.technology_tickets_by_month is 'Technology tickets each month at each campus, by kind and priority, with the hours to resolve.';
comment on view reporting.rentals_by_month is 'Facility reservations each month at each campus, by state.';
comment on view reporting.capital_projects is 'Each capital project by number, with its phase, dates, budget and spending.';

-- A new district starts with a copy of the demo's settings (0352). This one never comes along turned on.
do $$ begin perform pg_temp.swap('_settings_start_unanswered()', $x$('public_bond_dashboard', 'false'),$x$, $x$('public_bond_dashboard', 'false'), ('reporting_copy_on', 'false'),$x$); end $$;

-- What a tool would find, for the people who decide. The rows themselves go to the ones who may download a backup; the
-- System Architect turns it on and sees what is in it, not the figures.
create function reporting_copy_overview(p_view text default null) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id(); rows_ jsonb; may_rows boolean := _backup_can(me, 'download');
begin
  if me is null or not _backup_can(me, 'see') then
    return jsonb_build_object('allowed', false, 'reason', 'Only the System Architect, the Superintendent, the CTO and the Director of IT see the reporting copy.');
  end if;
  if p_view is not null then
    if not exists (select 1 from pg_views where schemaname = 'reporting' and viewname = p_view) then return jsonb_build_object('allowed', false, 'reason', 'There is no reporting view by that name.'); end if;
    if not may_rows then return jsonb_build_object('allowed', false, 'reason', 'The System Architect turns the reporting copy on and doesn''t read what is in it.'); end if;
    execute format('select coalesce(jsonb_agg(to_jsonb(x)), ''[]'') from (select * from reporting.%I limit 100) x', p_view) into rows_;
  end if;
  return jsonb_strip_nulls(jsonb_build_object('allowed', true, 'on', _reporting_on(), 'least', _reporting_least(), 'may_change', setting_problem('reporting_copy_on') is null, 'may_read', may_rows, 'rows', rows_,
    'views', (select jsonb_agg(jsonb_build_object('name', c.relname, 'what', obj_description(c.oid, 'pg_class'),
                'columns', (select jsonb_agg(a.attname order by a.attnum) from pg_attribute a where a.attrelid = c.oid and a.attnum > 0 and not a.attisdropped)) order by c.relname)
                from pg_class c where c.relnamespace = 'reporting'::regnamespace and c.relkind = 'v')));
end $$;

-- The views run as k12_app inside reporting_copy_overview(). Whoever grants a reading account the views later grants these too.
revoke all on function _reporting_on(), _reporting_least(), _reporting_ticket_kind(text) from public, anon, authenticated;
select _hand_functions_to_app();
