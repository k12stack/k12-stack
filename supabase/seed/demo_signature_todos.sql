-- Signatures in the work list (0299), demo. Synthetic. Load after supabase/seed/demo_signatures.sql; never run in a real
-- district. Two more papers waiting on demo logins, from two more stacks, so "Sign: ..." shows in their Waiting on you:
--   * a construction change order (Projects): the Demo Construction Director signs first, then the Demo Operations
--     Chief; signing closes in five days (green);
--   * an offer letter (Human Resource): the Demo HR Director signs for the district, then the candidate by emailed
--     link; signing closes at the end of the district's day (yellow), or two hours from loading if that is later.
-- With the vendor agreement in demo_signatures.sql (Business and Finance, waiting on the Demo Operations Chief), three
-- stacks' papers are waiting on staff. The trail is written through _sig_log, so its hash chain is real.
do $$
declare o uuid := 'a0000000-0000-0000-0000-000000000001';
  pm uuid := 'd0000000-0000-0000-0000-00000000000d'; director uuid := 'd0000000-0000-0000-0000-000000000008'; coo uuid := 'd0000000-0000-0000-0000-000000000003';
  hr_spec uuid := 'd0000000-0000-0000-0000-000000000010'; hr_dir uuid := 'd0000000-0000-0000-0000-00000000000f';
  e3 uuid := '5a9e0000-0000-4000-8000-000000000003'; e4 uuid := '5a9e0000-0000-4000-8000-000000000004';
  r31 uuid := '5a9e0000-0000-4000-8000-0000000000b1'; r32 uuid := '5a9e0000-0000-4000-8000-0000000000b2';
  r41 uuid := '5a9e0000-0000-4000-8000-0000000000c1'; r42 uuid := '5a9e0000-0000-4000-8000-0000000000c2';
  app_id text; app_name text; closes timestamptz;
begin
  perform set_config('k12.org', o::text, true);
  if exists (select 1 from sig_envelopes where id = e3) then return; end if;   -- once only
  if not exists (select 1 from people where id in (pm, director, coo, hr_spec, hr_dir) having count(*) = 5) then return; end if;

  -- 1. A change order on the Riverbend Elementary contract: the Construction Director, then the Operations Chief
  insert into sig_envelopes (id, title, message, status, source_stack, source_kind, source_id, source_ref, file_name, file_path, file_sha256, file_bytes, pages,
                             link_days, reminder_days, created_by, created_at, sent_at, expires_at, sample)
  values (e3, 'Change order 3 on CC-100: revise storm drain (demo)', 'The contractor and the architect agreed the price. The district signs: Construction, then Operations.', 'Sent',
          'capital', 'change_order', 'CO-302', '#/projects/change-orders', 'vendor-agreement.pdf', 'sample:vendor-agreement.pdf',
          '433ac3d8f97324d7e0a949322da752f7f6beea43367b4063ef89dda96f98d1ab', 3178, '[{"w":612,"h":792},{"w":612,"h":792}]', 7, 3,
          pm, now() - interval '2 days', now() - interval '2 days', now() + interval '5 days', true);
  insert into sig_recipients (id, envelope, role, step, person, name, email, title, verify, status, notified_at) values
    (r31, e3, 'Signer', 1, director, 'Demo Construction Director', 'capital@demo.k12stack.org', 'Director of Construction', 'Sign-in', 'Notified', now() - interval '2 days'),
    (r32, e3, 'Signer', 2, coo, 'Demo Operations Chief', 'coo@demo.k12stack.org', 'Chief Operations Officer', 'Sign-in', 'Waiting', null);
  insert into sig_fields (envelope, recipient, kind, page, x, y, w, h, required, label) values
    (e3, r31, 'Signature', 2, 0.098, 0.130, 0.30, 0.05, true, null),
    (e3, r31, 'Date signed', 2, 0.55, 0.155, 0.16, 0.025, true, null),
    (e3, r32, 'Signature', 2, 0.098, 0.297, 0.30, 0.05, true, null),
    (e3, r32, 'Date signed', 2, 0.55, 0.322, 0.16, 0.025, true, null);
  perform _sig_log(e3, 'created', 'Change order 3 on CC-100: revise storm drain (demo)', null, 'Demo Project Manager');
  perform _sig_log(e3, 'document', 'vendor-agreement.pdf, 2 pages, SHA-256 433ac3d8f97324d7e0a949322da752f7f6beea43367b4063ef89dda96f98d1ab', null, 'Demo Project Manager');
  perform _sig_log(e3, 'sent', '2 signer(s), 0 copy recipient(s)', null, 'Demo Project Manager');
  perform _sig_log(e3, 'notified', 'Demo Construction Director (capital@demo.k12stack.org)', r31, 'K12 Stack');

  -- 2. An offer letter: the HR Director signs for the district, then the candidate
  select a.id::text, nullif(a.snapshot ->> 'full_name', '') into app_id, app_name from applications a where a.app_no = 'A-2026-00005';
  closes := greatest(((now() at time zone _tz())::date + 1)::timestamp at time zone _tz() - interval '1 minute', now() + interval '2 hours');
  insert into sig_envelopes (id, title, message, status, source_stack, source_kind, source_id, source_ref, file_name, file_path, file_sha256, file_bytes, pages,
                             link_days, reminder_days, created_by, created_at, sent_at, expires_at, sample)
  values (e4, 'Offer letter: ' || case when app_name like '%(synthetic)' then app_name else coalesce(app_name, 'a candidate') || ' (demo)' end, 'The district signs first, then the offer goes to the candidate.', 'Sent',
          'people', 'offer', coalesce(app_id, 'A-2026-00005'), '#/hr/hiring', 'permission-slip.pdf', 'sample:permission-slip.pdf',
          '93cd3341384778ffecc47fe6532023859c0a9a3ec34e27adc3169a96d2f81877', 2497, '[{"w":612,"h":792}]', 3, 1,
          hr_spec, now() - interval '1 day', now() - interval '1 day', closes, true);
  insert into sig_recipients (id, envelope, role, step, person, name, email, title, verify, status, notified_at) values
    (r41, e4, 'Signer', 1, hr_dir, 'Demo HR Director', 'hr@demo.k12stack.org', 'Director of Human Resources', 'Sign-in', 'Notified', now() - interval '1 day');
  insert into sig_recipients (id, envelope, role, step, name, email, title, verify, status)
  values (r42, e4, 'Signer', 2, coalesce(app_name, 'The candidate'), 'candidate@home.example', 'Candidate', 'Email code', 'Waiting');
  insert into sig_fields (envelope, recipient, kind, page, x, y, w, h, required, label) values
    (e4, r41, 'Signature', 1, 0.098, 0.448, 0.30, 0.05, true, null),
    (e4, r41, 'Text', 1, 0.098, 0.262, 0.40, 0.027, true, 'Start date'),
    (e4, r42, 'Signature', 1, 0.55, 0.448, 0.30, 0.05, true, null),
    (e4, r42, 'Date signed', 1, 0.55, 0.475, 0.16, 0.025, true, null);
  perform _sig_log(e4, 'created', 'Offer letter (demo)', null, 'Demo HR Specialist');
  perform _sig_log(e4, 'document', 'permission-slip.pdf, 1 page, SHA-256 93cd3341384778ffecc47fe6532023859c0a9a3ec34e27adc3169a96d2f81877', null, 'Demo HR Specialist');
  perform _sig_log(e4, 'sent', '2 signer(s), 0 copy recipient(s)', null, 'Demo HR Specialist');
  perform _sig_log(e4, 'notified', 'Demo HR Director (hr@demo.k12stack.org)', r41, 'K12 Stack');
end $$;
