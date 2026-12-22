-- Who may change a message draft, and who sees the names in an audience (migration 0302), on the demo district.
-- A department director outside Communications (the Director of Maintenance) is refused changing anyone else's
-- message, approving a language version of it, writing over an alert template or a saved audience, and drafting to
-- people they may not send to, each with a plain reason; they get the count of an audience and never its names, and
-- they can still draft, change and send their own message to their own staff. The people in Communications who build,
-- approve and send keep every step: draft to anyone, change any draft, see the names, approve, send (on the demo
-- district every email is logged and skipped, so nothing reaches anyone real) and send an emergency alert.
-- Fixture: demo.sql, demo_campus.sql, demo_students.sql and demo_comms.sql.
-- Run from the repo root, on a database with 0302 and core/tests/helpers.sql:
--   psql -X -q -t -A -v ON_ERROR_STOP=1 -d $db -f core/tests/message_access_demo.test.sql
\i supabase/seed/demo.sql
\i supabase/seed/demo_campus.sql
\i supabase/seed/demo_students.sql
\i supabase/seed/demo_comms.sql

select set_config('k12.org', 'a0000000-0000-0000-0000-000000000001', false);
insert into auth.users (id, is_anonymous) select md5('ma8' || key)::uuid, true from demo_personas where person is not null;
insert into demo_sessions (auth_user_id, persona) select md5('ma8' || key)::uuid, key from demo_personas where person is not null;
create function ma8_as(p_persona text) returns void language sql as $$
  select set_config('request.jwt.claim.sub', md5('ma8' || p_persona)::uuid::text, false) $$;
-- What the district holds, read as the test's owner.
create function ma8_one(p_sql text) returns text language plpgsql security definer as $$
declare v text;
begin
  execute p_sql into v;
  return v;
end $$;
create function ma8_msg(p_title text) returns text language sql security definer as $$
  select id from comm_messages where title = p_title order by drafted_at desc limit 1 $$;
-- A refusal in the district's words: not allowed, and two plain sentences.
create function ma8_refused(r jsonb, p_like text) returns boolean language sql as $$
  select coalesce((r ->> 'allowed')::boolean, true) = false and r ->> 'reason' like p_like
         and array_length(regexp_split_to_array(trim(r ->> 'reason'), '(?<=\.)\s+'), 1) = 2 $$;
-- Whether a reply names any guardian (or student) of the demo district.
create function ma8_names_family(r jsonb) returns boolean language sql security definer as $$
  select exists (select 1 from guardians g where length(g.full_name) > 3 and r::text like '%' || g.full_name || '%')
      or exists (select 1 from students s where r::text like '%' || s.first_name || ' ' || s.last_name || '%') $$;
grant execute on function ma8_as(text), ma8_one(text), ma8_msg(text), ma8_refused(jsonb, text), ma8_names_family(jsonb) to authenticated;
create temp table ma8_v (k text primary key, v text);
grant select, insert, update on ma8_v to authenticated;

select t_ok(ma8_one($$select count(*) from demo_personas where key in ('wo_director', 'comm_director', 'comm_specialist', 'supt_communications') and person is not null$$)::int = 4,
            'The demo has an unrelated director, the Director and the Specialist in Communications, and the Superintendent');

-- The counts as the Director of Communications sees them, to compare.
set role authenticated;
select ma8_as('comm_director');
insert into ma8_v values
  ('families', preview_audience('guardians_campus', 'RBE') ->> 'count'),
  ('maint', preview_audience('staff_department', 'maintenance') ->> 'count'),
  ('all', preview_audience('staff_all') ->> 'count');
select t_ok((select v from ma8_v where k = 'families')::int > 0 and (select v from ma8_v where k = 'maint')::int > 0,
            'Riverbend''s families and the Maintenance staff are counted for the Director of Communications');
select t_ok(ma8_names_family(preview_audience('guardians_campus', 'RBE'))
              and jsonb_array_length(preview_audience('guardians_campus', 'RBE') -> 'recipients') = (select v from ma8_v where k = 'families')::int,
            'and the Director of Communications, who approves family messages, sees who the families are');

-- ===================================================================== an unrelated department director
select ma8_as('wo_director');
select t_ok((preview_audience('staff_department', 'maintenance') ->> 'count') = (select v from ma8_v where k = 'maint')
              and (select v from ma8_v where k = 'all')::int > 0
              and ma8_refused(preview_audience('staff_all'), 'You can message staff of your own campus or department.%'),
            'The Director of Maintenance counts their own staff: the same number the phone''s send confirmation shows (all staff is Communications'', 0303)');
-- 0303: a campus's families are their campus's and Communications', not Maintenance's (core/tests/family_message_reach_demo.test.sql).
select t_ok(ma8_refused(preview_audience('guardians_campus', 'RBE'), 'You can message families of your own campus or department.%'),
            'but not a campus''s families, which Maintenance does not serve (0303)');
select t_ok(not (preview_audience('guardians_campus', 'RBE') ? 'recipients') and not ma8_names_family(preview_audience('guardians_campus', 'RBE'))
              and not (preview_audience('guardians_student', ma8_one($$select s.id from students s join student_guardians g on g.student = s.id and g.active and g.identity_verified limit 1$$)) ? 'recipients')
              and (preview_audience('staff_department', 'maintenance') ->> 'note') like 'Only the number of people is shown.%',
            'and sees no parent''s or guardian''s name, for a campus or one student (0303: not even the count), only a count and why');

-- Someone else's message: not changed, not approved
insert into ma8_v values ('plan', ma8_msg('Inclement weather plan')), ('pic', ma8_msg('Riverbend picture day'));
select t_ok(ma8_refused(save_message_version((select v from ma8_v where k = 'plan'), 'es', 'Cambiado (demo)', 'Cambiado (demo).'),
                        'Only whoever drafted this message, or the Communications department, can change it.%'),
            'The Director of Maintenance can''t add a language to the Director of Communications'' draft, and is told why');
select t_ok(ma8_refused(save_message_version((select v from ma8_v where k = 'pic'), 'en', 'Changed (demo)', 'Changed (demo).'),
                        'Only whoever drafted this message%'),
            'nor write over the words of a family message waiting for approval');
select t_ok(ma8_refused(approve_message_version((select v from ma8_v where k = 'pic'), 'es'),
                        'Only whoever drafted this message, or the Communications department, can approve a language version of it.%'),
            'nor approve its Spanish version for the families');
select t_ok(ma8_refused(save_alert_template('LOCKOUT', 'Changed (demo)', 'Changed (demo).'), 'Emergency alert templates are written by the Communications department.%')
              and ma8_refused(save_alert_template('NEWALERT', 'New (demo)', 'New (demo).'), 'Emergency alert templates%'),
            'nor write over an emergency alert, or add one');
select t_ok(ma8_refused(save_comm_audience('Riverbend families', 'guardians_campus', 'LMS'), 'Saved audiences belong to the Communications department.%'),
            'nor point a saved audience somewhere else');
reset role;
select t_ok(ma8_one(format($$select count(*) from comm_message_versions where message = %L and language = 'es'$$, (select v from ma8_v where k = 'plan')))::int = 0
              and ma8_one(format($$select title from comm_message_versions where message = %L and language = 'en'$$, (select v from ma8_v where k = 'pic'))) = 'Riverbend picture day'
              and ma8_one(format($$select approved_at is null from comm_message_versions where message = %L and language = 'es'$$, (select v from ma8_v where k = 'pic')))::boolean
              and ma8_one($$select title || ' ' || (approved_at is not null) from alert_templates where id = 'LOCKOUT'$$) = 'Lockout in effect true'
              and ma8_one($$select count(*) from alert_templates where id = 'NEWALERT'$$)::int = 0
              and ma8_one($$select ref from comm_audiences where name = 'Riverbend families'$$) = 'RBE',
            'and nothing they were refused changed anything: the drafts, the Spanish version, the lockout alert (still approved) and the saved audience');
select t_ok(ma8_one($$select count(*) from audit_log where outcome = 'Denied' and action in ('communications.message.edit', 'communications.message.version', 'communications.alert.write', 'communications.audience.save')$$)::int >= 5,
            'Each refusal is in the audit log');

-- Their own message: still drafted, changed and sent, to their own staff
set role authenticated;
select ma8_as('wo_director');
select t_ok(ma8_refused(draft_message('All staff (demo)', 'Everyone (demo).', 'staff_all'), 'You can message staff of your own campus or department.%')
              and ma8_refused(draft_message('AP team (demo)', 'Lunch (demo).', 'staff_department', 'accounts_payable'), 'You can message staff of your own campus or department.%'),
            'The Director of Maintenance can''t draft to all staff or to another department''s staff, which they can''t send to');
select t_ok((draft_message('Shop closed Friday (demo)', 'The shop closes at noon Friday (demo).', 'staff_department', 'maintenance') ->> 'allowed')::boolean,
            'but drafts their own message to their own department''s staff, as before');
insert into ma8_v values ('own', ma8_msg('Shop closed Friday (demo)'));
select t_ok((save_message_version((select v from ma8_v where k = 'own'), 'es', 'Taller cerrado el viernes (demo)', 'El taller cierra al mediodía (demo).') ->> 'allowed')::boolean,
            'and adds a language to it');
select ma8_as('comm_specialist');
select t_ok((save_message_version((select v from ma8_v where k = 'own'), 'es', 'Taller cerrado el viernes (demo)', 'El taller cierra a las 12 (demo).') ->> 'allowed')::boolean,
            'The Communications Specialist corrects the Spanish of the director''s message');
select ma8_as('wo_director');
select t_ok((approve_message_version((select v from ma8_v where k = 'own'), 'es') ->> 'allowed')::boolean,
            'and the director, whose message it is, approves the Specialist''s Spanish');
select t_ok((submit_message((select v from ma8_v where k = 'own')) ->> 'status') in ('Sent', 'Awaiting approval'),
            'and sends their own message, as before');
select t_ok(not (cancel_message(ma8_msg('Inclement weather plan')) ->> 'allowed')::boolean
              and not (submit_message(ma8_msg('Inclement weather plan')) ->> 'allowed')::boolean
              and not (approve_message(ma8_msg('Riverbend picture day')) ->> 'allowed')::boolean
              and not (send_alert('LOCKOUT', 'staff_all', null, true) ->> 'allowed')::boolean,
            'Sending, approving, cancelling someone else''s message and alerts stay refused to them, as before');

-- The Superintendent reads every record but builds no message here: no names, and (0303) no count.
select ma8_as('supt_communications');
select t_ok(not (preview_audience('staff_department', 'maintenance') ? 'count') and not (preview_audience('staff_all') ? 'count')
              and not (preview_audience('guardians_campus', 'RBE') ? 'recipients') and not (preview_audience('staff_all') ? 'recipients'),
            'The Superintendent, who sends no message from this stack, gets no names, and since 0303 no count either');

-- ===================================================================== Communications builds, approves and sends
select ma8_as('comm_specialist');
select t_ok(ma8_names_family(preview_audience('guardians_campus', 'RBE')),
            'The Communications Specialist, who builds family messages, sees who the families are');
select t_ok((draft_message('Staff survey (demo)', 'Please answer the survey (demo).', 'staff_all') ->> 'allowed')::boolean
              and (draft_message('Riverbend book fair (demo)', 'The book fair is Thursday (demo).', 'guardians_campus', 'RBE') ->> 'allowed')::boolean,
            'and drafts to every staff member and to a campus''s families, as before');
select t_ok((save_message_version(ma8_msg('Inclement weather plan'), 'es', 'Plan para el mal tiempo (demo)', 'Cómo decidimos (demo).') ->> 'allowed')::boolean,
            'and adds a language to the Director''s draft (Communications covers every draft)');
select t_ok((save_alert_template('DRILL', 'Drill today (demo)', 'This is a drill (demo).') ->> 'allowed')::boolean
              and (save_comm_audience('Maintenance staff (demo)', 'staff_department', 'maintenance') ->> 'allowed')::boolean,
            'and writes an alert template and saves an audience');

select ma8_as('comm_director');
select t_ok((approve_message_version(ma8_msg('Inclement weather plan'), 'es') ->> 'allowed')::boolean,
            'The Director of Communications approves the Specialist''s Spanish');
select t_ok((approve_alert_template('DRILL') ->> 'allowed')::boolean, 'and the Specialist''s new alert');
insert into ma8_v select 'mails', ma8_one($$select count(*) from email_outbox where status <> 'Skipped'$$);
select t_ok((approve_message(ma8_msg('Riverbend picture day')) ->> 'status') = 'Sent',
            'and approves the family message, which goes');
select t_ok((submit_message(ma8_msg('Inclement weather plan')) ->> 'status') = 'Awaiting approval',
            'Their own all-staff message waits for a second person, as before');
select t_ok((send_alert('LOCKOUT', 'staff_all', null, true) ->> 'recipients')::int = 1
              and (send_alert('LOCKOUT', 'staff_department', 'communications') ->> 'recipients')::int
                  = (preview_audience('staff_department', 'communications') ->> 'count')::int,
            'A named sender practises an alert (to themselves only) and sends it to the people counted');
reset role;
select t_ok(ma8_one($$select count(*) from email_outbox where status <> 'Skipped'$$) = (select v from ma8_v where k = 'mails')
              and ma8_one($$select kind from organizations where id = current_org()$$) <> 'district',
            'On the demo district every email was logged and skipped: nothing reached anyone real');
