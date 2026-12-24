-- Demo district: class work sent later, and class notices (0680, 0681). One piece of work that waited on a phone for a signal, and what
-- a student, a parent and a teacher were told lately. Synthetic only; never run in a real district. Run after
-- demo_everyday_grading.sql and demo_family.sql's people are in place (demo_students.sql). Safe to run again.
do $seed$
declare t uuid := 'a0000000-0000-0000-0000-000000000001'; s submissions; b uuid;
begin
  perform set_config('k12.org', t::text, true);
  -- Hugo's page waited two hours for a signal: his teacher sees both times
  select x.* into s from submissions x join assignments a on a.id = x.assignment join students k on k.id = x.student
   where x.org_id = t and a.title = 'Comparing fractions: show your thinking' and k.first_name = 'Hugo' and x.state = 'submitted' and x.attempt = 1 limit 1;
  if s.id is not null and s.said_at is null then
    update submissions set said_at = s.submitted_at - interval '2 hours 10 minutes', said_by = 'phone' where id = s.id;
    update submission_versions set said_at = s.submitted_at - interval '2 hours 10 minutes', said_by = 'phone' where submission = s.id and attempt = 1;
  end if;
  insert into class_notices (id, student, guardian, counts, made_at, changed_at, read_at)
  select v.id::uuid, v.student::uuid, v.guardian::uuid, v.counts::jsonb, now() - v.ago::interval, now() - v.ago::interval, case when v.seen then now() - v.ago::interval + interval '1 hour' end
    from (values
      ('de680000-0000-0000-0000-000000000001', 'd5000000-0000-0000-0000-000000000006', null, '{"due_tomorrow": 1}', '18 hours', false),
      ('de680000-0000-0000-0000-000000000002', 'd5000000-0000-0000-0000-000000000006', null, '{"sent_back": 1}', '5 days', true),
      ('de680000-0000-0000-0000-000000000003', null, 'd6000000-0000-0000-0000-000000000001', '{"missing": 1, "grade_in": 3}', '4 days', false),
      ('de680000-0000-0000-0000-000000000004', null, 'd6000000-0000-0000-0000-000000000001', '{"grade_in": 2}', '11 days', true)) v(id, student, guardian, counts, ago, seen)
   where (v.student is null or exists (select 1 from students where id = v.student::uuid and org_id = t)) and (v.guardian is null or exists (select 1 from guardians where id = v.guardian::uuid and org_id = t))
  on conflict (id) do nothing;
  if not exists (select 1 from notifications where org_id = t and topic = 'learning.class_notice') then
    insert into notifications (person, topic, title, body, link, channels, created_at)
      select p.id, 'learning.class_notice', 'News from your classes', 'Waiting too long for a grade: 2.', '#/learning/grade-work', '{inapp}', now() - interval '4 days' from people p where p.org_id = t and p.id = 'd0000000-0000-0000-0000-000000000012' returning id into b;
    if b is not null then insert into class_notices (id, person, counts, made_at, changed_at, notification) values ('de680000-0000-0000-0000-000000000005', 'd0000000-0000-0000-0000-000000000012', '{"waiting": 2}', now() - interval '4 days', now() - interval '4 days', b) on conflict (id) do nothing; end if;
  end if;
  -- Turned on, so a visitor sees where the buttons are. No model is connected to the demo, and the screens say so
  update settings set value = 'true' where org_id = t and key = 'lms_teacher_drafts';
  perform set_config('k12.org', '', true);
end $seed$;
