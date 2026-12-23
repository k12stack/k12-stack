-- Demo district: Public Information, records on their way out (0371) and the public request page (0372). Synthetic only; never
-- run in a real district. Run after demo_public_information.sql. Adds rows and can be loaded twice; the one thing it changes is the demo's own
-- setting that opens the public request page. The papers are app/samples/pir-*.pdf (scripts/build-pir-samples.py).
--   - the routing software request: a draft set with one email that names a student, nothing marked yet: open it and mark it
--   - the salary schedule request: a set the Records Specialist prepared, waiting for the Public Information Officer
--   - a request filed online about a bus stop: marked, approved by the Officer, sent, opened and downloaded
do $seed$
declare
  t uuid := 'a0000000-0000-0000-0000-000000000001'; pio uuid := 'd7000000-0000-0000-0000-000000000001'; spec uuid := 'd7000000-0000-0000-0000-000000000002';
  yr int := extract(year from now() at time zone 'America/Chicago')::int; pages1 jsonb := '[{"w":612,"h":792}]'; r uuid; s uuid; f uuid; d uuid; tid uuid; n int; tno text; c jsonb; rec timestamptz := date_trunc('hour', now()) - interval '12 days';
  body text := 'Notes and messages about moving the bus stop at Cedar and 4th this fall, and who decided it.';
  email_sha text := '0520109e3a29bc7b94b03e28575ef0a9de8733244cf216f8077540f0610919de'; salary_sha text := 'e3d5c54a00d89da47fce0a1e49042e29f1564ce24770a951a93b86f346228a9e'; notes_sha text := '2a360c6888b355381602c38afc63b31d022fc5b731c9a73ece796c6655ec6210'; out_sha text := '1ba71f1d197be94538f282bb16b7bb71a7d1fddf1a80a10f6ac5add8fc2f3f9c';
begin
  perform set_config('k12.org', t::text, true);
  if exists (select 1 from pir_sets where org_id = t) or not exists (select 1 from people where id = spec) then return; end if;
  update settings set value = 'true' where org_id = t and key = 'pir_public_page';
  update settings set value = '"Sample address: Public Information Office, Demo ISD, 100 Example Street. Or records@demo.example."' where org_id = t and key = 'pir_public_ways' and value = '""';

  -- 1. a draft: an email that names a student, for a visitor to mark
  select id into r from pir_requests where org_id = t and tracking_no = 'PIR-' || yr || '-0004' and status not in ('Closed', 'Withdrawn');
  if r is not null then
    insert into pir_sets (request, no, prepared_by, prepared_at, sample, org_id) values (r, 1, spec, now() - interval '1 day', true, t) returning id into s;
    insert into pir_set_files (set_id, request, title, original_path, original_sha256, original_bytes, pages, added_by, added_at, sample, org_id)
      values (s, r, 'Email: routing software contract terms', 'sample:pir-routing-email.pdf', email_sha, 2890, '[{"w":612,"h":792},{"w":612,"h":792}]', spec, now() - interval '1 day', true, t);
  end if;

  -- 2. waiting for a second person
  select id into r from pir_requests where org_id = t and tracking_no = 'PIR-' || yr || '-0006' and status not in ('Closed', 'Withdrawn');
  if r is not null then
    insert into pir_sets (request, no, status, prepared_by, prepared_at, submitted_by, submitted_at, note, sample, org_id)
      values (r, 1, 'Draft', spec, now() - interval '5 hours', null, null, null, true, t) returning id into s;
    insert into pir_set_files (set_id, request, found, title, original_path, original_sha256, original_bytes, pages, treatment, added_by, added_at, sample, org_id)
      values (s, r, (select x.id from pir_found x where x.request = r order by x.found_at limit 1), 'Teacher salary schedule and coaching stipends', 'sample:pir-salary-schedule.pdf', salary_sha, 1858, pages1, 'As it is', spec, now() - interval '5 hours', true, t);
    update pir_sets set status = 'Waiting for approval', submitted_by = spec, submitted_at = now() - interval '4 hours', note = 'Sample: the adopted schedule, nothing withheld.' where id = s;
    insert into pir_events (request, kind, detail, data, by, at, org_id) values (r, 'Set sent for approval', 'Set 1 was sent for a second person to approve.', jsonb_build_object('set', s), spec, now() - interval '4 hours', t);
  end if;

  -- 3. filed online, answered, sent and opened
  insert into pir_counters (year, last_no, org_id) values (yr, 1, t) on conflict (org_id, year) do update set last_no = pir_counters.last_no + 1 returning last_no into n;
  tno := format('PIR-%s-%s', yr, lpad(n::text, 4, '0'));
  insert into pir_requests (tracking_no, request_text, received_at, channel, original_sha256, requestor_name, requestor_email, delivery, category, summary, status, coordinator, sample, created_at, org_id)
    values (tno, body, rec, 'Online', encode(sha256(convert_to(concat_ws(E'\n', tno, to_char(rec at time zone 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS"Z"'), 'Online', body), 'UTF8')), 'hex'), 'Noor Haddad (demo)', 'noor.haddad@families.example', 'Electronic copies', 'Transportation',
      'Bus stop change at Cedar and 4th', 'In progress', spec, true, rec, t) returning id into r;
  insert into tasks (kind, title, details, requestor, status, created_by, org_id) values ('public_information', tno || ': ' || left(body, 80), 'Sample public information request for the demo, filed online.', 'Noor Haddad (demo)', 'Open', spec, t) returning id into tid;
  insert into task_assignments (task_id, assignee, assigned_by, org_id) values (tid, spec, spec, t);
  update pir_requests set task = tid where id = r;
  insert into pir_online (request, follow_hash, filed_at, looks, last_looked_at, org_id) values (r, _sig_hash(r::text || upper(left(replace(gen_random_uuid()::text, '-', ''), 12))), rec, 2, now() - interval '3 days', t);
  insert into pir_events (request, kind, detail, data, by, at, org_id) values
    (r, 'Received', format('Filed online by the requestor on %s.', to_char(rec at time zone 'America/Chicago', 'FMMonth FMDD, YYYY "at" FMHH12:MI am')), jsonb_build_object('channel', 'Online', 'received_at', rec), null, rec, t),
    (r, 'Status changed', 'In progress. ', '{}', spec, rec + interval '1 day', t);
  insert into pir_sets (request, no, prepared_by, prepared_at, sample, org_id) values (r, 1, spec, rec + interval '4 days', true, t) returning id into s;
  insert into pir_set_files (set_id, request, title, original_path, original_sha256, original_bytes, pages, treatment, released_path, released_sha256, released_bytes, released_at, released_by, added_by, added_at, sample, org_id)
    values (s, r, 'Bus stop change notes, Cedar and 4th', 'sample:pir-bus-stop-notes.pdf', notes_sha, 1965, pages1, 'Pictures', 'sample:pir-bus-stop-notes-released.pdf', out_sha, 53267, rec + interval '5 days', spec, spec, rec + interval '4 days', true, t) returning id into f;
  insert into pir_marks (file, request, page, x, y, w, h, reason, origin, kind, by, at, org_id) values (f, r, 1, 0.095, 0.2055, 0.475, 0.022, 'baseline:R-TX-PIA-005', 'suggested', 'name', spec, rec + interval '5 days', t);
  update pir_set_files set released_marks = _pir_marks_hash(f) where id = f;
  update pir_sets set status = 'Waiting for approval', submitted_by = spec, submitted_at = rec + interval '5 days' where id = s;
  insert into pir_release_log (request, set_id, file, kind, detail, by, at, org_id) values (r, s, f, 'Original opened', notes_sha, pio, rec + interval '6 days', t), (r, s, f, 'Released copy opened', out_sha, pio, rec + interval '6 days 2 minutes', t);
  c := _pir_set_contents(s) || jsonb_build_object('request', tno, 'set', 1, 'prepared_by', 'Isaac Mbeki', 'approved_by', 'Renata Vasquez', 'approved_at', rec + interval '6 days 5 minutes');
  update pir_sets set status = 'Approved', approved_by = pio, approved_at = rec + interval '6 days 5 minutes', sealed = c, seal = _sig_hash(c::text) where id = s;
  -- the link: its secret is not kept by anyone, so this one opens for no one. Send a new link to try it.
  insert into pir_deliveries (set_id, request, to_email, token_hash, expires_at, sent_by, sent_at, codes_sent, sample, org_id)
    values (s, r, 'noor.haddad@families.example', _sig_hash(gen_random_uuid()::text || gen_random_uuid()::text), rec + interval '21 days', spec, rec + interval '7 days', 1, true, t) returning id into d;
  insert into pir_release_log (request, set_id, file, delivery, kind, detail, by, at, org_id) values
    (r, s, null, d, 'Sent', 'A link was emailed.', spec, rec + interval '7 days', t), (r, s, null, d, 'Code sent', null, null, rec + interval '7 days 3 hours', t),
    (r, s, null, d, 'Opened', 'The list of records was opened with the code.', null, rec + interval '7 days 3 hours 1 minute', t), (r, s, f, d, 'Downloaded', 'Bus stop change notes, Cedar and 4th', null, rec + interval '7 days 3 hours 2 minutes', t);
  insert into pir_events (request, kind, detail, data, by, at, org_id) values
    (r, 'Set sent for approval', 'Set 1 was sent for a second person to approve.', jsonb_build_object('set', s), spec, rec + interval '5 days', t), (r, 'Set approved', 'Set 1 was approved. It can be sent.', jsonb_build_object('set', s), pio, rec + interval '6 days 5 minutes', t),
    (r, 'Records delivered', 'Set 1 was sent to the requestor by a private link.', jsonb_build_object('set', s, 'delivery', d), spec, rec + interval '7 days', t),
    (r, 'Made available', format('The information was produced, or the requestor was told it is ready. On %s.', to_char(rec + interval '7 days', 'FMMonth FMDD, YYYY')), jsonb_build_object('on', ((rec + interval '7 days') at time zone 'America/Chicago')::date, 'rule', 'tx.pia.ten_day_certify'), spec, rec + interval '7 days', t);
end $seed$;
