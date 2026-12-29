-- District portals (links for the district website) and family welcome emails (0075).
\set SUPT '00000000-0000-0000-0000-000000000002'
\set TOM  '00000000-0000-0000-0000-000000000011'
\set TIA  '00000000-0000-0000-0000-000000000009'
\set PRIN '00000000-0000-0000-0000-000000000020'
\set SEC  '00000000-0000-0000-0000-000000000021'
\set OTHER '00000000-0000-0000-0000-000000000022'
\set GA   'e0000000-0000-0000-0000-000000000001'
\set GB   'e0000000-0000-0000-0000-000000000002'
\set GN   'e0000000-0000-0000-0000-000000000005'
\set UA   'e1000000-0000-0000-0000-000000000001'
\set UB   'e1000000-0000-0000-0000-000000000002'
\set UX   'e1000000-0000-0000-0000-000000000009'
\set AVA  'f0000000-0000-0000-0000-000000000001'
select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
select slug as dslug from organizations where id = 'a0000000-0000-0000-0000-000000000001' \gset

insert into auth.users (id) values (:'PRIN'), (:'SEC'), (:'OTHER'), (:'UA'), (:'UB'), (:'UX');
insert into people (id, auth_user_id, full_name, title, level) values
  (:'PRIN', :'PRIN', 'Pat Principal', 'Principal', 3), (:'SEC', :'SEC', 'Sue Office', 'Administrative Assistant', 2),
  (:'OTHER', :'OTHER', 'Olu Other', 'Principal', 3);
insert into records (id, kind, key, name) values
  ('c0000000-0000-0000-0000-000000000001', 'location', 'RBE', 'Riverbend Elementary'),
  ('c0000000-0000-0000-0000-000000000002', 'location', 'LMS', 'Lakeview Middle');
insert into org_units (id, name, kind, reports_to, head_person, location) values
  ('campus_rbe', 'Riverbend Elementary', 'campus', 'supt', :'PRIN', 'c0000000-0000-0000-0000-000000000001'),
  ('campus_lms', 'Lakeview Middle', 'campus', 'supt', :'OTHER', 'c0000000-0000-0000-0000-000000000002');
insert into role_assignments (person_id, department_id, role, supervisor) values
  (:'PRIN', 'campus_rbe', 'Principal', :'SUPT'), (:'SEC', 'campus_rbe', 'Administrative Assistant', :'PRIN'),
  (:'OTHER', 'campus_lms', 'Principal', :'SUPT');
insert into students (id, local_id, first_name, last_name, birth_date, grade, campus) values
  (:'AVA', 'S-1001', 'Ava', 'Sample', current_date - interval '10 years', '4', 'c0000000-0000-0000-0000-000000000001');
insert into guardians (id, full_name, email) values
  (:'GA', 'Parent A', 'a@example.org'), (:'GB', 'Parent B', 'b@example.org'), (:'GN', 'Parent New', 'new@example.org');
insert into org_stacks (org_id, stack_id) values ('a0000000-0000-0000-0000-000000000001', 'student') on conflict do nothing;

-- ===== The public directory =====
set role authenticated;
select set_config('request.jwt.claim.sub', :'UX', false);   -- a visitor's anonymous session
select t_ok(not (district_portals('no-such-district') ->> 'found')::boolean, 'An unknown district isn''t found');
select district_portals(:'dslug') as dir \gset
select t_ok((:'dir'::jsonb ->> 'found')::boolean, 'Any visitor can open a district''s portal directory');
select t_ok((select count(*) from jsonb_array_elements(:'dir'::jsonb -> 'portals')) = 18, 'It lists family, students, teachers, staff, jobs, rentals, the spending page, the budget (0841), board meetings, Board policies, filing a grievance, improvement plans, the trustee portal, public information requests, contractors, bids, vendors and the bond dashboard');
select t_ok((select p ->> 'open' from jsonb_array_elements(:'dir'::jsonb -> 'portals') p where p ->> 'key' = 'teacher') = 'true',
  'The teacher portal is open where Teaching and Learning is on (0097)');
-- 0097: the family portal opens with EITHER the classroom or student records. Gating it on `learning` alone would
-- have closed it for a district that keeps records and has not turned the LMS on.
select t_ok((select p ->> 'open' from jsonb_array_elements(:'dir'::jsonb -> 'portals') p where p ->> 'key' = 'family') = 'true',
  'The family portal is open where both are on');
select t_ok((select string_agg(p ->> 'key', ',') from jsonb_array_elements(:'dir'::jsonb -> 'portals') p limit 3) = 'student,teacher,family'
            or (select string_agg(x, ',') from (select p ->> 'key' as x from jsonb_array_elements(:'dir'::jsonb -> 'portals') p limit 3) y) = 'student,teacher,family',
  'and the three portals a family or a teacher uses come first, as one set');
reset role;
do $$ declare o uuid := 'a0000000-0000-0000-0000-000000000001'; open_now text;
begin
  -- a district with student records and no LMS keeps its family portal
  delete from org_stacks where org_id = o and stack_id = 'learning';
  select p ->> 'open' into open_now from jsonb_array_elements(_district_portals() -> 'portals') p where p ->> 'key' = 'family';
  if open_now <> 'true' then raise exception 'FAIL - the family portal closed for a district with records and no LMS'; end if;
  raise notice 'ok - A district with student records and no LMS keeps its family portal';
  -- and a district with the LMS and no student records module still gets it
  insert into org_stacks (org_id, stack_id) values (o, 'learning') on conflict do nothing;
  delete from org_stacks where org_id = o and stack_id = 'student';
  select p ->> 'open' into open_now from jsonb_array_elements(_district_portals() -> 'portals') p where p ->> 'key' = 'family';
  if open_now <> 'true' then raise exception 'FAIL - the family portal did not open with the LMS'; end if;
  raise notice 'ok - and a district running the LMS gets it too';
  -- with neither, it is closed
  delete from org_stacks where org_id = o and stack_id in ('student', 'learning');
  select p ->> 'open' into open_now from jsonb_array_elements(_district_portals() -> 'portals') p where p ->> 'key' = 'family';
  if open_now <> 'false' then raise exception 'FAIL - the family portal stayed open with neither module on'; end if;
  raise notice 'ok - With neither on, it is closed';
  insert into org_stacks (org_id, stack_id) values (o, 'student'), (o, 'learning') on conflict do nothing;
end $$;
set role authenticated;
select set_config('request.jwt.claim.sub', :'TIA', false);
select t_ok((select p ->> 'open' from jsonb_array_elements(:'dir'::jsonb -> 'portals') p where p ->> 'key' = 'family') = 'true',
  'The family portal is open where student records are on');
select t_ok(:'dir'::jsonb ? 'portals' and not (:'dir'::jsonb ? 'students'), 'It shows only public facts');
reset role;

set role authenticated;
select set_config('request.jwt.claim.sub', :'TIA', false);
select t_ok(not t_allowed(district_portal_links()), 'Trustees don''t manage the district''s links');
select set_config('request.jwt.claim.sub', :'SEC', false);
select district_portal_links() as links \gset
select t_ok((:'links'::jsonb ->> 'directory') = 'https://app.k12stack.org/#/d/' || :'dslug', 'Staff get the directory link for the district website');
select t_ok((select p ->> 'url' from jsonb_array_elements(:'links'::jsonb -> 'portals') p where p ->> 'key' = 'family')
            = 'https://app.k12stack.org/#/d/' || :'dslug' || '/family', 'and one link per portal');
select t_ok((select p ->> 'snippet' from jsonb_array_elements(:'links'::jsonb -> 'portals') p where p ->> 'key' = 'jobs') like '<a href="https://app.k12stack.org/#/d/%/jobs"%',
  'with an HTML snippet to paste into the website');
reset role;
update settings set value = '"https://k12.district.example/"' where key = 'portal_base_url';
set role authenticated;
select t_ok((district_portal_links() ->> 'directory') = 'https://k12.district.example/#/d/' || :'dslug', 'A district on its own server sets its own address');
reset role;
update settings set value = '"https://app.k12stack.org"' where key = 'portal_base_url';

-- ===== Welcome emails, manual mode (the default) =====
set role authenticated;
select set_config('request.jwt.claim.sub', :'SEC', false);
select verify_guardian(:'AVA', :'GA', 'parent', true, true);
select verify_guardian(:'AVA', :'GB', 'parent');
select set_primary_caregiver(:'AVA', :'GA');
reset role;
select t_ok((select value #>> '{}' from settings where key = 'family_welcome_mode') = 'manual', 'Welcome emails are manual unless the district chooses otherwise');
select t_ok(not exists (select 1 from email_outbox where kind = 'family_welcome'), 'In manual mode, verifying a parent sends nothing');
set role authenticated;
select set_config('request.jwt.claim.sub', :'TOM', false);
select t_ok(not t_allowed(send_family_welcomes()), 'Staff who don''t verify families can''t send welcome emails');
select set_config('request.jwt.claim.sub', :'OTHER', false);
select t_ok((send_family_welcomes() ->> 'queued')::int = 0, 'Another campus''s principal reaches none of these families');
select t_ok(not t_allowed(send_family_welcomes('RBE')), 'and can''t choose a campus they don''t serve');
select set_config('request.jwt.claim.sub', :'SEC', false);
select t_ok((send_family_welcomes('RBE') ->> 'queued')::int = 2, 'The campus office sends welcome emails to both verified parents');
select t_ok((send_family_welcomes('RBE') -> 'result' ->> 'link already sent')::int = 2, 'Sending again skips parents whose link is still good');
reset role;
select t_ok((select count(*) from email_outbox where kind = 'family_welcome' and to_email = 'a@example.org'
              and link like 'https://app.k12stack.org/#/d/' || :'dslug' || '/family/welcome/%' and body like '%Ava%') = 1,
  'The email names the student and links to the district''s family portal');
select t_ok(not exists (select 1 from family_welcomes w join email_outbox e on e.id = w.email where position(w.token_sha256 in e.link) > 0),
  'Only the link''s hash is stored');
select substr(link, length('https://app.k12stack.org/#/d/' || :'dslug' || '/family/welcome/') + 1) as tok_a
  from email_outbox where kind = 'family_welcome' and to_email = 'a@example.org' \gset

-- ===== Registering =====
set role authenticated;
select set_config('request.jwt.claim.sub', :'UA', false);
select set_config('request.jwt.claims', jsonb_build_object('sub', :'UA', 'email', 'someone.else@example.org')::text, false);
select t_ok(not (family_home() ->> 'registered')::boolean, 'Before registering, the family portal says how to link the account');
select t_ok(not t_allowed(claim_family_account(:'tok_a')), 'The link works only for the address it was sent to');
select set_config('request.jwt.claims', jsonb_build_object('sub', :'UA', 'email', 'A@example.org')::text, false);
select t_ok(not t_allowed(claim_family_account('bad')), 'A made-up link is refused');
select t_ok(t_allowed(claim_family_account(:'tok_a')), 'Parent A registers from the welcome link');
select t_ok(not t_allowed(claim_family_account(:'tok_a')), 'The link is single-use');
select family_home() as home \gset
select t_ok((:'home'::jsonb ->> 'registered')::boolean and (:'home'::jsonb -> 'students' -> 0 ->> 'name') = 'Ava Sample', 'Parent A''s family portal shows Ava');
select t_ok((:'home'::jsonb -> 'students' -> 0 -> 'areas' -> 'grades' ->> 'open')::boolean, 'with what Parent A may see');

-- Invitations now email the invitee, and can be taken back
select invite_family(:'AVA', 'gma@example.org', 'grandparent', '{grades}') ->> 'id' as inv \gset
reset role;
select t_ok(exists (select 1 from email_outbox where kind = 'family_invite' and to_email = 'gma@example.org'
                     and link like '%/#/d/' || :'dslug' || '/family/invite/%'), 'An invitation sends its email with the link');
set role authenticated;
select t_ok(jsonb_array_length(family_home() -> 'students' -> 0 -> 'pending') = 1, 'The primary caregiver sees the pending invitation');
select set_config('request.jwt.claim.sub', :'UB', false);
select set_config('request.jwt.claims', jsonb_build_object('sub', :'UB', 'email', 'b@example.org')::text, false);
select t_ok(not t_allowed(cancel_family_invitation(:'inv')), 'Someone else can''t cancel it');
select set_config('request.jwt.claim.sub', :'UA', false);
select set_config('request.jwt.claims', jsonb_build_object('sub', :'UA', 'email', 'a@example.org')::text, false);
select t_ok(t_allowed(cancel_family_invitation(:'inv')), 'The caregiver cancels it');

-- A parent who lost the email signs in with the address on file
select set_config('request.jwt.claim.sub', :'UX', false);
select set_config('request.jwt.claims', jsonb_build_object('sub', :'UX', 'email', 'stranger@example.org')::text, false);
select t_ok((link_family_account(:'dslug') ->> 'linked') = 'false', 'An address that isn''t on file links nothing, and says nothing more');
select set_config('request.jwt.claim.sub', :'UB', false);
select set_config('request.jwt.claims', jsonb_build_object('sub', :'UB', 'email', 'b@example.org')::text, false);
select t_ok((link_family_account(:'dslug') ->> 'linked') = 'true', 'A verified parent signing in with the email on file is linked');
select t_ok((family_home() ->> 'registered')::boolean, 'and sees the family portal');

-- The campus sees where each family stands
select set_config('request.jwt.claims', '', false);
select set_config('request.jwt.claim.sub', :'TOM', false);
select t_ok(not t_allowed(family_registration_status()), 'Other staff don''t see family registrations');
select set_config('request.jwt.claim.sub', :'SEC', false);
select t_ok((select count(*) from jsonb_array_elements(family_registration_status() -> 'families') f where f ->> 'status' = 'Registered') = 2,
  'The campus office sees both parents registered');
select t_ok(not t_allowed(send_family_welcome(:'GA')), 'A registered parent isn''t sent another welcome');

-- ===== Automatic and off =====
reset role;
update settings set value = '"on_verification"' where key = 'family_welcome_mode';
set role authenticated;
select verify_guardian(:'AVA', :'GN', 'legal_guardian');
reset role;
select t_ok(exists (select 1 from email_outbox where kind = 'family_welcome' and to_email = 'new@example.org'),
  'In automatic mode, verifying a parent sends the welcome');
update settings set value = '"off"' where key = 'family_welcome_mode';
set role authenticated;
select t_ok(not t_allowed(send_family_welcomes()), 'When the district turns welcome emails off, none are sent');
reset role;
update family_welcomes set expires_at = now() - interval '1 day';
update settings set value = '"manual"' where key = 'family_welcome_mode';
select substr(link, length('https://app.k12stack.org/#/d/' || :'dslug' || '/family/welcome/') + 1) as tok_n
  from email_outbox where kind = 'family_welcome' and to_email = 'new@example.org' \gset
set role authenticated;
select set_config('request.jwt.claim.sub', :'UX', false);
select set_config('request.jwt.claims', jsonb_build_object('sub', :'UX', 'email', 'new@example.org')::text, false);
select t_ok(not t_allowed(claim_family_account(:'tok_n')), 'An expired link can''t be used');
select set_config('request.jwt.claims', '', false);
select set_config('request.jwt.claim.sub', :'SEC', false);
select t_ok(t_allowed(send_family_welcome(:'GN')), 'The office sends that parent a new link');
reset role;
