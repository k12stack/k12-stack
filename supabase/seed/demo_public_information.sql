-- Demo district: the Public Information Stack, phases 2 and 3. Synthetic only; never run in a real district.
-- Run after demo.sql. Every request here is invented and marked `sample`; no real person asked for anything.
-- Shows an office mid-week: one request just in, two under way, one waiting on the requestor, one seventeen days old
-- with nobody's summary on it, and two closed. Phase 3 adds steps recorded on some of them, two days the board designated,
-- and counsel's reading of a few rules (one paused), so the dates and the Legal screen have something to show. Phase 4 adds
-- what the office asked of three departments: one certified with something it did not search, one past due, one due soon.
-- Phase 5 adds a Microsoft 365 connector on the simulator (never a live tenant), three places a person searches, and
-- searches on two requests: one with a failed file search still open, one with every source searched or explained.
do $seed$
declare
  t uuid := 'a0000000-0000-0000-0000-000000000001';
  pio uuid := 'd7000000-0000-0000-0000-000000000001'; spec uuid := 'd7000000-0000-0000-0000-000000000002';
  counsel uuid := (select person_id from legal_role_holders where org_id = t and role = 'legal_counsel' and ended_at is null order by assigned_at limit 1);
  r record; rid uuid; tid uuid; d date; ta uuid; aid uuid; cid bigint; asg record; n int := 0; yr int := extract(year from now() at time zone 'America/Chicago')::int; tno text; rec timestamptz;
begin
  perform set_config('k12.org', t::text, true);
  insert into org_units (id, name, kind, reports_to, org_id) values ('public_information_office', 'Public Information Office', 'department', 'cos', t) on conflict do nothing;
  insert into department_stacks (department_id, stack_id, org_id) values ('public_information_office', 'public_information', t) on conflict do nothing;
  insert into org_stacks (org_id, stack_id) values (t, 'public_information') on conflict do nothing;
  insert into people (id, full_name, title, level, email, demo, org_id) values
    (pio, 'Renata Vasquez', 'Public Information Officer', 3, 'renata.vasquez@demo.example', true, t), (spec, 'Isaac Mbeki', 'Records Specialist', 2, 'isaac.mbeki@demo.example', true, t)
  on conflict (id) do nothing;
  update org_units set head_person = pio where org_id = t and id = 'public_information_office';
  insert into role_assignments (person_id, department_id, role, org_id) values (pio, 'public_information_office', 'Director', t), (spec, 'public_information_office', 'Specialist', t) on conflict (person_id, department_id) do nothing;
  update authority_rules set department = 'public_information_office' where org_id = t and action like 'pir.%' and role_min is not null;
  insert into demo_personas (key, label, description, person, sort, stack, role_label, is_default) values
    ('pio', 'Public Information Stack', 'Open the overview: what is open, how long each request has been here, and what was done on each.', pio, 99, 'public_information', 'Public Information Officer', true),
    ('records_specialist', 'Public Information Stack', 'Enter a request that came by mail, keep its working file and move it along.', spec, 100, 'public_information', 'Records Specialist', false)
  on conflict (key) do nothing;
  if counsel is not null then
    insert into demo_personas (key, label, description, person, sort, stack, role_label, is_default) values
      ('pir_counsel', 'Public Information Stack', 'Open Legal: confirm the district''s reading of a rule, or pause one so that nothing is counted from it.', counsel, 101, 'public_information', 'District Counsel', false)
    on conflict (key) do nothing;
  end if;
  insert into demo_personas (key, label, description, person, sort, stack, role_label, is_default)
  select 'pir_department', 'Public Information Stack', 'Open Department work: see what the office asked your department to find, and certify where you searched and what you found.', u.head_person, 102, 'public_information', 'Department Head', false
    from org_units u where u.org_id = t and u.id = 'human_resources' and u.head_person is not null
  on conflict (key) do nothing;
  if exists (select 1 from pir_requests where org_id = t) then return; end if;

  for r in select * from (values
      (17, 'Mail',      'Dana Whitfield (demo)', null, 'Citizens for Open Schools (demo)', 'All contracts, change orders and payment applications for the Founders High science wing, from the start of the project to today.', 'Received', null, null, null, null),
      (9,  'Email',     'Marcus Oyelaran (demo)', 'marcus.oyelaran@press.example', 'The County Ledger (demo)', 'Emails between the purchasing director and the routing software vendor about the transportation routing contract, July through October.', 'In progress', 'Purchasing', 'Emails with the routing software vendor, July to October', null, null),
      (6,  'In person', 'Jo Lindqvist (demo)', 'jo.lindqvist@families.example', null, 'I would like to see the bus video from route 14 on the afternoon of the incident last week.', 'Awaiting requestor', 'Transportation', 'Bus video, route 14; date not given', null, 'Asked the requestor for the date of the incident.'),
      (3,  'Email',     'Priya Raman (demo)', 'priya.raman@parents.example', null, 'The current salary schedule for teachers and the stipends paid for coaching.', 'Awaiting requestor', 'Personnel', 'Teacher salary schedule and coaching stipends', null, 'Waiting for an answer to the cost estimate.'),
      (0,  'Fax',       'Lyle Brandt (demo)', null, 'Brandt Mechanical (demo)', 'The bid tabulation and winning proposal for solicitation DEMO-SOL-22, HVAC controls service.', 'Received', null, null, null, null),
      (40, 'Email',     'Priya Raman (demo)', 'priya.raman@parents.example', null, 'The adopted budget for this school year.', 'Closed', 'Finance', 'Adopted budget, current year', 'Released in full', 'Sent the adopted budget book by email.'),
      (25, 'Mail',      'Owen Castellanos (demo)', null, null, 'Any and all records about the district.', 'Withdrawn', null, 'Very broad; requestor narrowed then withdrew', 'Withdrawn by the requestor', 'The requestor wrote that the request is withdrawn.')
    ) v(days_ago, channel, name, email, org, body, status, category, summary, outcome, note) order by days_ago desc loop
    n := n + 1; rec := date_trunc('hour', now()) - make_interval(days => r.days_ago) - interval '2 hours';
    tno := format('PIR-%s-%s', yr, lpad(n::text, 4, '0'));
    insert into pir_requests (tracking_no, request_text, received_at, channel, original_sha256, requestor_name, requestor_email, requestor_organization, category, summary, status, close_reason,
        closed_at, closed_by, coordinator, sample, entered_by, created_at, org_id)
      values (tno, r.body, rec, r.channel, encode(sha256(convert_to(concat_ws(E'\n', tno, to_char(rec at time zone 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS"Z"'), r.channel, r.body), 'UTF8')), 'hex'),
        r.name, r.email, r.org, r.category, r.summary, r.status, r.outcome, case when r.status in ('Closed', 'Withdrawn') then rec + interval '4 days' end, case when r.status in ('Closed', 'Withdrawn') then pio end,
        case when r.days_ago = 17 then null else spec end, true, spec, rec + interval '1 hour', t)
      returning id into rid;
    insert into tasks (kind, title, details, requestor, status, created_by, org_id)
      values ('public_information', tno || ': ' || left(r.body, 80), 'Sample public information request for the demo.', coalesce(r.name, 'A requestor who gave no name'), case when r.status in ('Closed', 'Withdrawn') then 'Complete' else 'Open' end, spec, t)
      returning id into tid;
    insert into task_assignments (task_id, assignee, assigned_by, org_id) values (tid, case when r.days_ago = 17 then pio else spec end, spec, t);
    update pir_requests set task = tid where id = rid;
    insert into pir_events (request, kind, detail, by, at, org_id) values (rid, 'Received', format('Received by %s on %s. Entered by staff.', lower(r.channel), to_char(rec at time zone 'America/Chicago', 'FMMonth FMDD, YYYY "at" FMHH12:MI am')), spec, rec + interval '1 hour', t);
    if r.status = 'In progress' then insert into pir_events (request, kind, detail, by, at, org_id) values (rid, 'Status changed', 'In progress. ', spec, rec + interval '1 day', t); end if;
    -- steps recorded on the clock (phase 3), each with the day it happened
    d := (rec at time zone 'America/Chicago')::date;
    if r.days_ago = 9 then
      insert into pir_events (request, kind, detail, data, by, at, org_id) values
        (rid, 'Third party involved', format('A third party''s proprietary information may be involved. On %s. The routing software vendor.', to_char(d + 2, 'FMMonth FMDD, YYYY')), jsonb_build_object('on', d + 2, 'party', 'Routewise Software (demo)', 'rule', 'tx.pia.third_party_notice'), spec, rec + interval '2 days', t),
        (rid, 'Ruling requested', format('The district asked the Attorney General for a decision and stated the exceptions. On %s.', to_char(d + 7, 'FMMonth FMDD, YYYY')), jsonb_build_object('on', d + 7, 'reference', 'DEMO-AG-01', 'rule', 'tx.pia.ruling_request'), spec, rec + interval '7 days', t),
        (rid, 'Requestor told of ruling request', format('The requestor was sent the written statement and a copy of the district''s letter to the Attorney General. On %s.', to_char(d + 7, 'FMMonth FMDD, YYYY')), jsonb_build_object('on', d + 7, 'rule', 'tx.pia.ruling_tell_requestor'), spec, rec + interval '7 days 1 hour', t);
    elsif r.days_ago = 6 then
      insert into pir_events (request, kind, detail, data, by, at, org_id) values
        (rid, 'Clarification sent', format('The requestor was asked in writing to clarify or to discuss narrowing the request. On %s.', to_char(d + 1, 'FMMonth FMDD, YYYY')), jsonb_build_object('on', d + 1, 'method', 'Email to another address the requestor gave', 'consequences_stated', 'Yes', 'rule', 'tx.pia.clarification'), spec, rec + interval '1 day 1 hour', t);
    elsif r.days_ago = 3 then
      insert into pir_events (request, kind, detail, data, by, at, org_id) values
        (rid, 'Cost estimate sent', format('The written itemized statement of estimated charges was sent. On %s.', to_char(d + 2, 'FMMonth FMDD, YYYY')), jsonb_build_object('on', d + 2, 'amount', '62', 'rule', 'tx.pia.estimate_response'), spec, rec + interval '2 days', t);
    elsif r.days_ago = 40 then
      insert into pir_events (request, kind, detail, data, by, at, org_id) values
        (rid, 'Made available', format('The information was produced, or the requestor was told it is ready. On %s.', to_char(d + 4, 'FMMonth FMDD, YYYY')), jsonb_build_object('on', d + 4, 'rule', 'tx.pia.ten_day_certify'), spec, rec + interval '3 days 23 hours', t);
    end if;
    if r.status = 'Awaiting requestor' then insert into pir_events (request, kind, detail, by, at, org_id) values (rid, 'Status changed', 'Awaiting requestor. ' || r.note, spec, rec + interval '1 day', t); end if;
    if r.status = 'Closed' then insert into pir_events (request, kind, detail, by, at, org_id) values (rid, 'Closed', format('Closed: %s. %s', lower(r.outcome), r.note), pio, rec + interval '4 days', t); end if;
    if r.status = 'Withdrawn' then insert into pir_events (request, kind, detail, by, at, org_id) values (rid, 'Withdrawn', 'Withdrawn by the requestor. ' || r.note, pio, rec + interval '4 days', t); end if;
  end loop;
  -- what the office asked of departments (phase 4). Each is also an assignment on the request's task.
  for asg in select * from (values
      ('PIR-' || yr || '-0004', 'technology',      6,  -2, 'Emails between the purchasing director and the routing software vendor, July through October, from the mail archive.', 'The mail archive and the purchasing shared mailbox.', 'Certified'),
      ('PIR-' || yr || '-0004', 'purchasing',      6,  -1, 'The routing software contract file: the solicitation, the vendor''s proposal, the contract and any amendments.', 'The contract file and the purchasing system.', 'Assigned'),
      ('PIR-' || yr || '-0006', 'human_resources', 1,   2, 'The current teacher salary schedule and the stipend schedule for coaching assignments.', 'The compensation manual and the board-adopted pay plan.', 'Assigned')
    ) v(tno, unit, asked_ago, due_in, asked, look, status) loop
    select q.id, q.task into rid, tid from pir_requests q where q.org_id = t and q.tracking_no = asg.tno;
    continue when rid is null or _pir_unit_lead(asg.unit) is null;
    insert into task_assignments (task_id, assignee, assigned_by, note, status, records_found, completed_at, assigned_at, org_id)
      values (tid, _pir_unit_lead(asg.unit), spec, 'Records search for ' || asg.tno, case when asg.status = 'Certified' then 'Records submitted' else 'Assigned' end, case when asg.status = 'Certified' then 214 end,
              case when asg.status = 'Certified' then now() - interval '2 days' end, now() - make_interval(days => asg.asked_ago), t) returning id into ta;
    insert into pir_assignments (request, unit, person, task_assignment, asked, where_to_look, due, status, assigned_by, assigned_at, sample, org_id)
      values (rid, asg.unit, _pir_unit_lead(asg.unit), ta, asg.asked, asg.look, _pir_today() + asg.due_in, asg.status, spec, now() - make_interval(days => asg.asked_ago), true, t) returning id into aid;
    insert into pir_events (request, kind, detail, data, by, at, org_id) values (rid, 'Department asked', format('%s was asked to search, due %s.', (select name from org_units where org_id = t and id = asg.unit), to_char(_pir_today() + asg.due_in, 'FMMonth FMDD, YYYY')),
      jsonb_build_object('assignment', aid, 'unit', asg.unit), spec, now() - make_interval(days => asg.asked_ago), t);
    if asg.status = 'Certified' then
      insert into pir_certifications (assignment, request, places, method, not_searched, found, record_count, hours, statement, by, at, org_id)
        values (aid, rid, 'The mail archive for the purchasing director''s mailbox and the purchasing shared mailbox.', 'Searched the vendor''s domain and the contract number, July 1 to October 31. The count is from the archive''s export.',
                'Sample: the mailbox of a buyer who left in September was closed and is not in the archive search. Its backup has not been restored.', 'Records found', 214, 2.5, _pir_statement(), _pir_unit_lead(asg.unit), now() - interval '2 days', t)
        returning id into cid;
      update pir_assignments set certification = cid where id = aid;
      insert into pir_events (request, kind, detail, data, by, at, org_id) values (rid, 'Search certified', 'Information Technology certified its search: records found (214). It listed something it did not search.',
        jsonb_build_object('assignment', aid, 'certification', cid, 'found', 'Records found'), _pir_unit_lead(asg.unit), now() - interval '2 days', t);
    end if;
  end loop;

  -- two days the board designated, and counsel's reading of a few rules
  insert into pir_nonbusiness_days (day, kind, label, reference, entered_by, sample, org_id)
  select x, 'designated', 'Winter break, offices closed', 'Sample: Board meeting, calendar item', pio, true, t
    from unnest(array[make_date(yr, 12, 22), make_date(yr, 12, 23)]) x where extract(isodow from x) < 6 and not exists (select 1 from pir_nonbusiness_days n where n.org_id = t and n.day = x);
  if counsel is not null then
    insert into pir_readings (rule_key, decision, note, by, at, org_id) values
      ('tx.pia.business_day', 'confirmed', null, counsel, now() - interval '20 days', t), ('tx.pia.ten_day_certify', 'confirmed', null, counsel, now() - interval '20 days', t),
      ('tx.pia.ruling_request', 'confirmed', null, counsel, now() - interval '20 days', t),
      ('tx.pia.deposit', 'paused', 'Sample: the subsection says "before the 10th business day". Until we settle whether the 10th day itself is in time, track deposits by hand.', counsel, now() - interval '19 days', t);
  end if;
  insert into pir_counters (year, last_no, org_id) values (yr, n, t) on conflict (org_id, year) do update set last_no = greatest(pir_counters.last_no, excluded.last_no);
end $seed$;

-- ------------------------------------------------------------------ phase 5: discovery and connectors (sample)
do $seed$
declare
  t uuid := 'a0000000-0000-0000-0000-000000000001';
  pio uuid := 'd7000000-0000-0000-0000-000000000001'; spec uuid := 'd7000000-0000-0000-0000-000000000002';
  arch uuid; cid uuid; r4 uuid; r6 uuid; q uuid; doc uuid; vid uuid; pol jsonb; yr int := extract(year from now() at time zone 'America/Chicago')::int; f1 uuid; f2 uuid;
begin
  perform set_config('k12.org', t::text, true);
  if exists (select 1 from pir_connectors where org_id = t) or not exists (select 1 from pir_requests where org_id = t) then return; end if;
  select id into arch from people where org_id = t and level = 6 order by id limit 1;
  select id into r4 from pir_requests where org_id = t and tracking_no = 'PIR-' || yr || '-0004';
  select id into r6 from pir_requests where org_id = t and tracking_no = 'PIR-' || yr || '-0006';

  -- the connector: on, pointed at the simulator, and listed in district policy as if approved through Legal settings
  insert into pir_connectors (kind, status, mode, config, secret_names, health, health_at, health_detail, set_by, set_at, sample, org_id)
    values ('microsoft_365', 'on', 'simulator', '{}', '{TOKEN_ENCRYPTION_KEY}', 'Failing', now() - interval '1 day', 'OneDrive and SharePoint: 403 ErrorAccessDenied', arch, now() - interval '12 days', true, t) returning id into cid;
  insert into pir_connector_checks (connector, at, ok, detail, ms, simulated, asked_by, org_id) values
    (cid, now() - interval '12 days', true, 'The tenant answered as Sample ISD (simulator).', 14, true, arch, t), (cid, now() - interval '3 days', true, 'The tenant answered as Sample ISD (simulator).', 11, true, spec, t);
  pol := coalesce(legal_value('ai.connectors'), '{}'::jsonb);
  if jsonb_typeof(pol) = 'object' and not pol ? 'microsoft_365_discovery' then
    insert into legal_config_versions (version, baseline_version, setting_key, status, effective_date, change_reason, impact, proposed_by, decided_at, org_id)
      values ((select coalesce(max(version), 0) + 1 from legal_config_versions where org_id = t), current_legal_baseline(), 'ai.connectors', 'approved', current_date - 12,
              'List the Microsoft 365 records search for mail and files (demo)', '{}', pio, now() - interval '12 days', t) returning id into vid;
    insert into legal_config_values (version_id, setting_key, value, decision_reference, org_id)
      values (vid, 'ai.connectors', pol || '{"microsoft_365_discovery":{"data":["mail","files"]}}'::jsonb, 'Demo board item (synthetic)', t);
  end if;

  -- places a person searches
  insert into pir_sources (name, holds, unit, added_by, added_at, sample, org_id)
  select v.name, v.holds, (select u.id from org_units u where u.org_id = t and u.id = v.unit), pio, now() - interval '30 days', true, t from (values
    ('Personnel files, HR vault', 'Sample: paper personnel files for current and former staff.', 'human_resources'),
    ('Contract files, Purchasing', 'Sample: signed paper contracts and bid files older than the purchasing system.', 'purchasing'),
    ('Bus camera system', 'Sample: video from bus cameras, kept on the vendor''s recorder for a short time.', 'transportation')) v(name, holds, unit);

  -- PIR-0004, the routing software emails: K12 Stack searched (nothing by that title), mail searched on the simulator, files failed
  if r4 is not null then
    insert into pir_searches (request, origin, part, terms, date_from, date_to, status, found, added, duplicates, searched, asked_by, asked_at, started_at, finished_at, sample, org_id)
      values (r4, 'k12', 'records', 'routing software', null, null, 'Done', 0, 0, 0, '[{"where":"Filed documents (titles, not contents)","found":0,"more":false}]', spec, now() - interval '5 days', now() - interval '5 days', now() - interval '5 days', true, t) returning id into q;
    insert into pir_events (request, kind, detail, data, by, at, org_id) values (r4, 'Search run', 'Records in K12 Stack searched for "routing software": 0 found, 0 new to this request.', jsonb_build_object('search', q), spec, now() - interval '5 days', t);
    insert into pir_searches (request, origin, connector, part, terms, date_from, date_to, custodians, status, found, added, duplicates, searched, simulated, asked_by, asked_at, started_at, finished_at, sample, org_id)
      values (r4, 'connector', cid, 'mail', 'routing software', make_date(yr, 7, 1), make_date(yr, 10, 31), '{purchasing@sample-isd.example,transportation@sample-isd.example}', 'Done', 5, 5, 2,
              '[{"where":"purchasing@sample-isd.example","found":3,"more":false},{"where":"transportation@sample-isd.example","found":2,"more":false}]', true, spec, now() - interval '4 days', now() - interval '4 days', now() - interval '4 days', true, t) returning id into q;
    insert into pir_found (request, search, source_key, ref, title, kind, at, held_by, location, dup_key, meta, found_at, sample, org_id) values
      (r4, q, 'microsoft_365:mail', 'purchasing@sample-isd.example:s1', 'Routing software renewal quote (sample)', 'Email', make_timestamptz(yr, 7, 14, 15, 5, 0), 'purchasing@sample-isd.example', 'Mailbox purchasing@sample-isd.example', 'mid:<quote@sample-vendor.example>', '{"from":"sales@sample-vendor.example","has_attachments":true}', now() - interval '4 days', true, t) returning id into f1;
    insert into pir_found (request, search, source_key, ref, title, kind, at, held_by, location, dup_key, meta, found_at, sample, org_id) values
      (r4, q, 'microsoft_365:mail', 'purchasing@sample-isd.example:s2', 'RE: Routing software contract terms (sample)', 'Email', make_timestamptz(yr, 8, 2, 10, 30, 0), 'purchasing@sample-isd.example', 'Mailbox purchasing@sample-isd.example', 'mid:<terms@sample-isd.example>', '{"from":"purchasing@sample-isd.example","has_attachments":false}', now() - interval '4 days' + interval '1 second', true, t) returning id into f2;
    insert into pir_found (request, search, source_key, ref, title, kind, at, held_by, location, dup_key, duplicate_of, meta, found_at, sample, org_id) values
      (r4, q, 'microsoft_365:mail', 'purchasing@sample-isd.example:s3', 'Routing software go-live date (sample)', 'Email', make_timestamptz(yr, 9, 19, 9, 0, 0), 'purchasing@sample-isd.example', 'Mailbox purchasing@sample-isd.example', 'mid:<golive@sample-vendor.example>', null, '{"from":"support@sample-vendor.example","has_attachments":false}', now() - interval '4 days' + interval '2 seconds', true, t),
      (r4, q, 'microsoft_365:mail', 'transportation@sample-isd.example:s4', 'Routing software renewal quote (sample)', 'Email', make_timestamptz(yr, 7, 14, 15, 5, 0), 'transportation@sample-isd.example', 'Mailbox transportation@sample-isd.example', 'mid:<quote@sample-vendor.example>', f1, '{"from":"sales@sample-vendor.example","has_attachments":true}', now() - interval '4 days' + interval '3 seconds', true, t),
      (r4, q, 'microsoft_365:mail', 'transportation@sample-isd.example:s5', 'RE: Routing software contract terms (sample)', 'Email', make_timestamptz(yr, 8, 2, 10, 30, 0), 'transportation@sample-isd.example', 'Mailbox transportation@sample-isd.example', 'mid:<terms@sample-isd.example>', f2, '{"from":"purchasing@sample-isd.example","has_attachments":false}', now() - interval '4 days' + interval '4 seconds', true, t);
    insert into pir_events (request, kind, detail, data, by, at, org_id) values (r4, 'Search run', 'Microsoft 365 mail (simulator) searched for "routing software" in 2 mailboxes: 5 found, 5 new to this request, 2 of them a copy of something already found.', jsonb_build_object('search', q), spec, now() - interval '4 days', t);
    insert into pir_searches (request, origin, connector, part, terms, date_from, date_to, status, searched, detail, simulated, asked_by, asked_at, started_at, finished_at, sample, org_id)
      values (r4, 'connector', cid, 'files', 'routing software', make_date(yr, 7, 1), make_date(yr, 10, 31), 'Failed', '[{"where":"OneDrive and SharePoint","found":0,"more":false,"error":"403 ErrorAccessDenied"}]',
              'OneDrive and SharePoint: 403 ErrorAccessDenied', true, spec, now() - interval '1 day', now() - interval '1 day', now() - interval '1 day', true, t) returning id into q;
    insert into pir_events (request, kind, detail, data, by, at, org_id) values (r4, 'Search failed', 'Microsoft 365 files (simulator) could not be searched: OneDrive and SharePoint: 403 ErrorAccessDenied Nothing from it was kept.', jsonb_build_object('search', q), spec, now() - interval '1 day', t);
  end if;

  -- PIR-0006, the salary schedule: one filed document found; every other source explained
  if r6 is not null then
    insert into documents (title, kind, sha256, links, created_by, created_at, org_id)
      values ('Teacher salary schedule and stipends, adopted (sample)', 'pay_plan', encode(sha256('demo-pir-salary-schedule'::bytea), 'hex'), '[]', pio, now() - interval '120 days', t)
      on conflict do nothing returning id into doc;
    if doc is null then select id into doc from documents where org_id = t and sha256 = encode(sha256('demo-pir-salary-schedule'::bytea), 'hex'); end if;
    insert into pir_searches (request, origin, part, terms, status, found, added, duplicates, searched, asked_by, asked_at, started_at, finished_at, sample, org_id)
      values (r6, 'k12', 'records', 'salary schedule', 'Done', 1, 1, 0, '[{"where":"Filed documents (titles, not contents)","found":1,"more":false}]', spec, now() - interval '2 days', now() - interval '2 days', now() - interval '2 days', true, t) returning id into q;
    insert into pir_found (request, search, source_key, ref, title, kind, at, held_by, dup_key, meta, found_at, sample, org_id)
      values (r6, q, 'k12:core.documents', doc::text, 'Teacher salary schedule and stipends, adopted (sample)', 'pay_plan', now() - interval '120 days', 'Renata Vasquez', 'sha256:' || encode(sha256('demo-pir-salary-schedule'::bytea), 'hex'), '{}', now() - interval '2 days', true, t);
    insert into pir_events (request, kind, detail, data, by, at, org_id) values (r6, 'Search run', 'Records in K12 Stack searched for "salary schedule": 1 found, 1 new to this request.', jsonb_build_object('search', q), spec, now() - interval '2 days', t);
    insert into pir_coverage_notes (request, source_ref, decision, explanation, by, at, org_id)
    select r6, x.ref, 'Not searched', 'Sample: the request is for one adopted document, which was found in filed documents. Mail, shared files and paper files hold no other version of it.', spec, now() - interval '2 days', t
      from (select 'connector:' || cid || ':mail' ref union all select 'connector:' || cid || ':files' union all select 'source:' || s.id from pir_sources s where s.org_id = t) x;
    insert into pir_events (request, kind, detail, data, by, at, org_id) values (r6, 'Source explained', 'Microsoft 365 mail and files, and the places a person searches: not searched. Sample: the request is for one adopted document, which was found in filed documents.', '{}', spec, now() - interval '2 days', t);
  end if;
end $seed$;

-- ------------------------------------------------------------------ phase 6: suggestions and review (sample)
-- Keyword rules only: no model is connected in the demo. Two of five items on the routing software request are decided.
do $seed$
declare
  t uuid := 'a0000000-0000-0000-0000-000000000001'; spec uuid := 'd7000000-0000-0000-0000-000000000002';
  r pir_requests; f pir_found; c jsonb; sid uuid; yr int := extract(year from now() at time zone 'America/Chicago')::int; n int := 0;
begin
  perform set_config('k12.org', t::text, true);
  if exists (select 1 from pir_suggestions where org_id = t) or not exists (select 1 from pir_found where org_id = t) then return; end if;
  for r in select * from pir_requests where org_id = t and tracking_no in ('PIR-' || yr || '-0004', 'PIR-' || yr || '-0006') order by tracking_no loop
    if r.tracking_no like '%0004' then
      c := _pir_clean_reading(jsonb_build_object('terms', to_jsonb(_pir_words(concat_ws(' ', r.summary, r.request_text), 8)), 'date_from', r.date_from, 'date_to', r.date_to,
        'departments', (select coalesce(jsonb_agg(jsonb_build_object('unit', u.id, 'why', 'The request uses the word "purchasing".')), '[]') from org_units u where u.org_id = t and u.id = 'purchasing'),
        'reason', 'Keyword rules, not a model. The words are the less common ones in the request, in the order they appear. A department is listed when its name is in the request.', 'confidence', 'low'));
      insert into pir_suggestions (request, kind, made_by, content, reason, confidence, needs, status, decided_by, decided_at, decided_note, asked_by, at, sample, org_id)
      values (r.id, 'reading', 'rules', c, c ->> 'reason', 'low', _pir_needs('reading'), 'Changed', spec, now() - interval '5 days', 'Searched for "routing software" as a phrase.', spec, now() - interval '5 days', true, t);
    end if;
    for f in select * from pir_found x where x.request = r.id order by x.found_at, x.id loop
      n := n + 1;
      c := _pir_item_by_rules(f, _pir_words(concat_ws(' ', r.summary, r.request_text), 12));
      insert into pir_suggestions (request, kind, found, made_by, content, reason, confidence, needs, asked_by, at, sample, org_id)
      values (r.id, 'item', f.id, 'rules', c - 'reason' - 'confidence', 'Keyword rules, not a model. ' || (c ->> 'reason'), c ->> 'confidence', _pir_needs('item'), spec, now() - interval '2 days', true, t) returning id into sid;
      -- the salary schedule, and the first two routing software messages, have a person's decision
      if r.tracking_no like '%0006' or f.ref in ('purchasing@sample-isd.example:s1', 'purchasing@sample-isd.example:s3') then
        insert into pir_reviews (request, found, responsive, categories, note, suggestion, agreed, by, at, org_id)
        values (r.id, f.id, case when f.ref like '%:s3' then 'Not responsive' else 'Responsive' end, '{}',
                case when f.ref like '%:s3' then 'Sample: about the go-live date, after the period the request covers.' end, sid,
                (c ->> 'responsive' = 'Likely responsive') = (f.ref not like '%:s3') and c -> 'categories' = '[]', spec, now() - interval '1 day', t);
        update pir_suggestions set status = case when (c ->> 'responsive' = 'Likely responsive') = (f.ref not like '%:s3') and c -> 'categories' = '[]' then 'Accepted' else 'Changed' end, decided_by = spec, decided_at = now() - interval '1 day' where id = sid;
      end if;
    end loop;
  end loop;
  if n > 0 then
    insert into pir_events (request, kind, detail, data, by, at, org_id)
    select id, 'Items reviewed', '2 found items decided: one responsive, one not responsive. Sample: about the go-live date, after the period the request covers.', '{}', spec, now() - interval '1 day', t
      from pir_requests where org_id = t and tracking_no = 'PIR-' || yr || '-0004';
  end if;
end $seed$;

