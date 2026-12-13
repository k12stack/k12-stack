-- Demo district: students, families and court orders for the parent rights engine (migration 0073).
-- Synthetic only; never run in a real district. Run after demo_campus.sql (it uses the demo campuses and office staff).
-- Shows: two verified parents with a primary caregiver, a reviewed pickup order (CF-001 flagged), a pending order
-- awaiting review, a confidential address, a grandparent invited by the primary caregiver, a restricted address,
-- and a senior who just turned 18 with an open rights review.
do $seed$
declare
  t uuid := 'a0000000-0000-0000-0000-000000000001';
  rbe uuid; lms uuid; fhs uuid;
  sec uuid := 'd2000000-0000-0000-0000-000000000003';        -- Riverbend administrative assistant (demo_campus)
  counsel uuid := 'd0000000-0000-0000-0000-000000000040';
  -- students
  s_mia uuid := 'd5000000-0000-0000-0000-000000000001'; s_eli uuid := 'd5000000-0000-0000-0000-000000000002';
  s_nora uuid := 'd5000000-0000-0000-0000-000000000003'; s_jay uuid := 'd5000000-0000-0000-0000-000000000004';
  s_ana uuid := 'd5000000-0000-0000-0000-000000000005'; s_ben uuid := 'd5000000-0000-0000-0000-000000000006';
  -- guardians
  g_rivera_m uuid := 'd6000000-0000-0000-0000-000000000001'; g_rivera_d uuid := 'd6000000-0000-0000-0000-000000000002';
  g_grandma uuid := 'd6000000-0000-0000-0000-000000000003'; g_okafor uuid := 'd6000000-0000-0000-0000-000000000004';
  g_chen uuid := 'd6000000-0000-0000-0000-000000000005'; g_chen_b uuid := 'd6000000-0000-0000-0000-000000000006';
  g_patel uuid := 'd6000000-0000-0000-0000-000000000007'; g_lopez uuid := 'd6000000-0000-0000-0000-000000000008';
  o1 uuid := 'd7000000-0000-0000-0000-000000000001'; o2 uuid := 'd7000000-0000-0000-0000-000000000002';
  inv uuid := 'd8000000-0000-0000-0000-000000000001';
begin
  perform set_config('k12.org', t::text, true);
  select id into rbe from records where org_id = t and kind = 'location' and name like 'Riverbend Elementary%';
  select id into lms from records where org_id = t and kind = 'location' and name like 'Lakeview Middle%';
  select id into fhs from records where org_id = t and kind = 'location' and name like 'Founders High%';

  -- District counsel reviews court orders (a legal role, not a department role)
  insert into people (id, full_name, title, level, email, demo, org_id)
  values (counsel, 'Demo District Counsel', 'General Counsel', 3, 'counsel@demo.k12stack.org', true, t)
  on conflict (id) do update set full_name = excluded.full_name, title = excluded.title, demo = true;
  insert into legal_role_holders (role, person_id, reference, assigned_by, org_id)
  select 'legal_counsel', counsel, 'Demo: board minutes, counsel engagement', counsel, t
   where not exists (select 1 from legal_role_holders where org_id = t and role = 'legal_counsel' and person_id = counsel and ended_at is null);

  insert into students (id, local_id, first_name, last_name, birth_date, grade, campus, org_id) values
    (s_mia,  'DEMO-S0101', 'Mia',  'Rivera', current_date - interval '9 years 3 months',  '3',  rbe, t),
    (s_eli,  'DEMO-S0102', 'Eli',  'Rivera', current_date - interval '6 years 8 months',  'K',  rbe, t),
    (s_nora, 'DEMO-S0201', 'Nora', 'Okafor', current_date - interval '12 years 1 month',  '6',  lms, t),
    (s_jay,  'DEMO-S0202', 'Jay',  'Chen',   current_date - interval '13 years 6 months', '7',  lms, t),
    (s_ana,  'DEMO-S0301', 'Ana',  'Patel',  current_date - interval '18 years 3 days',   '12', fhs, t),
    (s_ben,  'DEMO-S0302', 'Ben',  'Lopez',  current_date - interval '16 years 2 months', '10', fhs, t)
  on conflict (id) do nothing;

  insert into guardians (id, full_name, email, phone, address, org_id) values
    (g_rivera_m, 'Maria Rivera',  'maria.rivera@demo.example',  '281-555-0101', '410 Demo Lane',      t),
    (g_rivera_d, 'Daniel Rivera', 'daniel.rivera@demo.example', '281-555-0102', '77 Sample Court',    t),
    (g_grandma,  'Rosa Rivera',   'rosa.rivera@demo.example',   '281-555-0103', null,                 t),
    (g_okafor,   'Grace Okafor',  'grace.okafor@demo.example',  '281-555-0201', '12 Example Ave',     t),
    (g_chen,     'Wei Chen',      'wei.chen@demo.example',      '281-555-0202', '5 Placeholder St',   t),
    (g_chen_b,   'Lily Chen',     'lily.chen@demo.example',     '281-555-0203', '88 Fictional Blvd',  t),
    (g_patel,    'Raj Patel',     'raj.patel@demo.example',     '281-555-0301', '19 Testing Way',     t),
    (g_lopez,    'Carmen Lopez',  'carmen.lopez@demo.example',  '281-555-0302', '301 Mock Road',      t)
  on conflict (id) do nothing;

  insert into student_guardians (student, guardian, relationship, identity_verified, verified_by, verified_at,
                                 is_primary, pickup, emergency_contact, address_confidential, org_id)
  select x.s, x.g, x.rel, true, sec, now() - interval '200 days', x.prim, x.pick, x.emer, x.conf, t
    from (values
      (s_mia,  g_rivera_m, 'parent', true,  true,  true,  true),    -- primary; address confidential by order
      (s_mia,  g_rivera_d, 'parent', false, false, false, false),   -- noncustodial: records yes, pickup no
      (s_eli,  g_rivera_m, 'parent', true,  true,  true,  true),
      (s_eli,  g_rivera_d, 'parent', false, false, false, false),
      (s_nora, g_okafor,   'legal_guardian', true, true, true, false),
      (s_jay,  g_chen,     'parent', true,  true,  true,  false),
      (s_jay,  g_chen_b,   'parent', false, true,  false, false),
      (s_ana,  g_patel,    'parent', true,  true,  true,  false),
      (s_ben,  g_lopez,    'parent', true,  true,  true,  false)) x(s, g, rel, prim, pick, emer, conf)
  on conflict (org_id, student, guardian) do nothing;

  -- A reviewed order: Daniel may not pick up Mia, and Maria's residence is confidential. Records access unchanged (CF-001).
  insert into court_orders (id, order_no, student, document_sha256, court, cause_number, review_status, uploaded_by, uploaded_at,
                            reviewed_by, reviewed_at, review_note, effective_date, expiration_date, address_redaction, redact_address_of, next_review_date, org_id)
  values (o1, 1, s_mia, repeat('1', 64), 'Demo County District Court', 'DEMO-FAM-0001', 'reviewed', sec, now() - interval '120 days',
          counsel, now() - interval '118 days', 'Demo: possession schedule §4 limits pickup by Daniel; §9 keeps Maria''s residence confidential.',
          current_date - 120, current_date + 25, true, array[g_rivera_m], current_date - 5, t)
  on conflict (id) do nothing;
  -- The effects table has no key to conflict on, so "on conflict do nothing" added these rows again on every load.
  -- Clear the extra copies earlier loads left in the demo district (exact copies only, one of each kept; sandboxes
  -- are not touched), then add an effect only where the order has none for that parent and permission.
  delete from court_order_effects e
   where e.org_id = t and e.court_order in (o1, o2)
     and exists (select 1 from court_order_effects k
                  where k.org_id = t and k.court_order = e.court_order and k.guardian = e.guardian
                    and k.permission = e.permission and k.effect = e.effect
                    and k.conditions is not distinct from e.conditions
                    and k.order_reference is not distinct from e.order_reference and k.id < e.id);
  insert into court_order_effects (court_order, guardian, permission, effect, conditions, order_reference, org_id)
  select o1, x.g, x.perm, x.eff, x.cond, x.ref, t
    from (values
      (g_rivera_d, 'authorized_pickup', 'deny', null::text, '§4'),
      (g_rivera_d, 'contact_restrictions', 'limit', 'Contact through the campus office only', '§9')) x(g, perm, eff, cond, ref)
   where not exists (select 1 from court_order_effects e
                      where e.org_id = t and e.court_order = o1 and e.guardian = x.g and e.permission = x.perm);
  insert into record_classifications (table_name, record_id, series_number, source, org_id)
  values ('court_orders', o1::text, 'SD3200-03', 'default_map', t) on conflict do nothing;

  -- A pending order for Jay: filed, not yet reviewed. Nothing has changed; the category shows LEGAL REVIEW REQUIRED.
  insert into court_orders (id, order_no, student, document_sha256, court, cause_number, review_status, uploaded_by, uploaded_at,
                            effective_date, expiration_date, org_id)
  values (o2, 2, s_jay, repeat('2', 64), 'Demo County District Court', 'DEMO-FAM-0002', 'uploaded', sec, now() - interval '2 days',
          current_date - 2, null, t)
  on conflict (id) do nothing;
  insert into court_order_effects (court_order, guardian, permission, effect, order_reference, org_id)
  select o2, g_chen_b, 'educational_decisions', 'unclear', '§3 (joint managing conservators?)', t
   where not exists (select 1 from court_order_effects e
                      where e.org_id = t and e.court_order = o2 and e.guardian = g_chen_b and e.permission = 'educational_decisions');
  insert into record_classifications (table_name, record_id, series_number, source, org_id)
  values ('court_orders', o2::text, 'SD3200-03', 'default_map', t) on conflict do nothing;

  -- Maria invited Grandma Rosa for grades and attendance; Rosa accepted
  insert into family_invitations (id, student, invited_by, email, relationship, scopes, token_sha256, expires_at, status, accepted_by, accepted_at, org_id)
  values (inv, s_mia, g_rivera_m, 'rosa.rivera@demo.example', 'grandparent', array['grades', 'attendance'],
          encode(sha256(convert_to('demo-invitation-used', 'UTF8')), 'hex'), now() - interval '23 days', 'accepted', g_grandma, now() - interval '29 days', t)
  on conflict (id) do nothing;
  insert into family_access_grants (id, student, guardian, scopes, granted_by, invitation, created_at, org_id)
  values ('d8000000-0000-0000-0000-000000000002', s_mia, g_grandma, array['grades', 'attendance'], g_rivera_m, inv, now() - interval '29 days', t)
  on conflict (id) do nothing;
  insert into record_classifications (table_name, record_id, series_number, source, org_id)
  values ('family_access_grants', 'd8000000-0000-0000-0000-000000000002', 'SD3225-02c', 'default_map', t) on conflict do nothing;

  -- A restricted address for Ben (protective order on file)
  insert into student_restricted_contacts (student, email, reason, set_by, org_id)
  select s_ben, 'restricted.person@demo.example', 'Demo: protective order on file', sec, t
   where not exists (select 1 from student_restricted_contacts where org_id = t and student = s_ben);

  -- A few portal views, so the disclosure log isn't empty
  if not exists (select 1 from disclosure_log where org_id = t and student = s_mia) then
    insert into disclosure_log (student, guardian, area, basis, at, org_id) values
      (s_mia, g_rivera_m, 'grades', 'parent rights', now() - interval '3 days', t),
      (s_mia, g_rivera_d, 'grades', 'parent rights', now() - interval '2 days', t),
      (s_mia, g_grandma,  'attendance', 'invitation ' || inv, now() - interval '1 day', t);
  end if;

  -- Demo logins for the Student Records Stack (0099). Two, because the separation is the point: the campus office
  -- verifies who an adult is and records what they may do, and counsel reads a court order before any permission
  -- changes. Neither does the other's job.
  insert into demo_personas (key, label, description, person, sort, stack, role_label, is_default) values
    ('student_records_office', 'Student Records Stack',
     'Students and the adults recorded against them: identity verification, who may collect a child, and family portal registration.',
     sec, 86, 'student_records', 'Campus office', true),
    ('student_records_counsel', 'Student Records Stack',
     'Court orders waiting to be read, what each one changes, and the disclosure log. Nothing changes until counsel has reviewed it.',
     counsel, 87, 'student_records', 'General Counsel', false)
  on conflict (key) do nothing;

  -- Ana turned 18 this week: the rights review is open
  perform open_age18_reviews();
  perform set_config('k12.org', '', true);
end $seed$;
