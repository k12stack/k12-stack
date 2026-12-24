-- Demo district: outside tools and live class (0694, 0695). Who approved the made-up Fluency Lab and for whom, one tool that waits for
-- approval, one whose contract has run out, two things a teacher asked for, and a class that meets by video every week. Nothing is connected:
-- every door says "Not connected in this demo." The room's address is made up and opens nothing. Synthetic only; never run in a real
-- district. Run after demo_everyday_grading.sql. Safe to run again.
do $seed$
declare t uuid := 'a0000000-0000-0000-0000-000000000001'; t3 uuid := 'd0000000-0000-0000-0000-000000000012'; arch uuid; office uuid; m3 uuid; lab uuid; rbe uuid; d date; quiz_ uuid;
begin
  perform set_config('k12.org', t::text, true);
  select id into arch from people where org_id = t and level = 6 order by created_at limit 1;
  select id into office from people where org_id = t and id = 'd2000000-0000-0000-0000-000000000030';      -- the demo's academic chief
  select k.id, k.campus into m3, rbe from classes k join courses co on co.id = k.course where k.org_id = t and co.code = 'DEMO-MATH3' and k.status = 'active' order by k.name limit 1;
  select id into lab from lti_tools where org_id = t and name = 'Fluency Lab (synthetic)';
  if lab is null or m3 is null or office is null then perform set_config('k12.org', '', true); return; end if;
  update lti_tools set approved_by = office, approved_at = now() - interval '60 days', grades = '{2,3,4}', contract_ends = _lti_today() + 21, gets = 'How fast and how well a student reads aloud, and when they practiced (made up for the demo).',
         pick_uri = 'https://fluency.demo.example/lti/pick' where id = lab and approved_at is null;
  insert into lti_tools (id, name, vendor, client_id, deployment_id, oidc_login_url, target_link_uri, jwks_url, redirect_uris, scopes, purpose, gets, student_launch, dpa_reference, contract_ends, approved_by, approved_at, created_by, created_at) values
    ('0e694000-0000-0000-0000-000000000002', 'Quiet Test (synthetic)', 'Demo vendor', t::text || '.0e000000-0000-0000-0000-000000000002', 'demo-2', 'https://quiet.demo.example/login', 'https://quiet.demo.example/launch', 'https://quiet.demo.example/jwks', array['https://quiet.demo.example/launch'],
      '{ags_lineitem,ags_score}', 'locked_test', 'Which pages a device tried to open during a test (made up for the demo).', false, null, null, null, null, arch, now() - interval '3 days'),
    ('0e694000-0000-0000-0000-000000000003', 'Number Garden (synthetic)', 'Demo vendor', t::text || '.0e000000-0000-0000-0000-000000000003', 'demo-3', 'https://garden.demo.example/login', 'https://garden.demo.example/launch', 'https://garden.demo.example/jwks', array['https://garden.demo.example/launch'],
      '{}', 'learning', null, true, 'Demo agreement (synthetic)', _lti_today() - 9, office, now() - interval '300 days', arch, now() - interval '301 days')
  on conflict (id) do nothing;
  insert into lti_tool_requests (id, name, address, why, asked_by, asked_at, status, answer, answered_by, answered_at) values
    ('0e694100-0000-0000-0000-000000000001', 'Story Maker (synthetic)', 'https://story.demo.example', 'My third graders would record themselves reading the stories they write.', t3, now() - interval '2 days', 'waiting', null, null, null),
    ('0e694100-0000-0000-0000-000000000002', 'Quick Polls (synthetic)', null, 'A fast check at the end of a lesson.', t3, now() - interval '40 days', 'declined', 'It asks students for their own email address. Quizzes here do the same job without that.', office, now() - interval '33 days')
  on conflict (id) do nothing;
  -- Every Wednesday at 10
  d := _lti_today() - ((extract(isodow from _lti_today())::int + 4) % 7);
  insert into class_meetings (id, class, title, service, url, starts_at, minutes, weekly, until, made_by) values
    ('0e695000-0000-0000-0000-000000000001', m3, 'Math help by video', 'zoom', 'https://zoom.us/j/00000000000', (d + time '10:00') at time zone _tz(), 30, true, _lti_today() + 120, t3) on conflict (id) do nothing;
  perform set_config('k12.org', '', true);
end $seed$;
