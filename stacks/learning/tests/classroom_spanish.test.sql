-- fixture: none
-- Spanish for families, and messages read from the other side of it (0683).
\i stacks/learning/tests/classroom_setup.sql
-- The class began yesterday, so this holds at any hour of the day
select set_config('k12.sis_key', 'test-key-that-is-32-characters-long!!', false);
reset role; update class_staff set starts_on = starts_on - 1; set role authenticated;

-- ===== The language a parent picked is theirs to change, and only theirs =====
select who(:'GA');
select t_ok(family_app() ->> 'language' = 'en', 'Ava''s parent starts in English');
select t_ok(not t_allowed(set_family_language('fr')) and not t_allowed(set_family_language(null)), 'Only English or Spanish');
select t_ok(t_allowed(set_family_language(' ES ')), 'She picks Spanish');
select t_ok(family_app() ->> 'language' = 'es', 'and it is kept');
select who(:'TCH');
select t_ok(not t_allowed(set_family_language('en')), 'A teacher has no family record to change');
select who(:'SA');
select t_ok(not t_allowed(set_family_language('en')), 'nor has a student');
reset role;
select t_ok((select count(*) from guardians where language = 'es') = 1, 'One record changed, no one else''s');
select t_ok((select count(*) from audit_log where action = 'family.language.set') = 1, 'and it is on the log once');
select id as gid from guardians where language = 'es' \gset
set role authenticated;

-- ===== Each side can ask for the other's words, and nothing is translated or stored here =====
select who(:'TCH');
select write_to_family(:'AVA', :'gid', 'Please sign the reading log.', 'm1') ->> 'thread' as th \gset
select who(:'GA');
select t_ok(t_allowed(write_to_teacher(:'AVA', :'TCH', 'Gracias. ¿Dónde firmo?', 'm2')), 'She writes back in Spanish');
select jsonb_path_query_array(family_screen(:'AVA', 'Messages', :'th'), '$.sections[0].rows[*]') as r \gset
select t_ok(:'r'::jsonb -> 0 ->> 'body' = 'Gracias. ¿Dónde firmo?' and :'r'::jsonb -> 0 -> 'translate' is null, 'Her own words are hers');
select t_ok(:'r'::jsonb -> 1 ->> 'body' = 'Please sign the reading log.' and :'r'::jsonb -> 1 -> 'translate' = '{"from":"en","to":"es","web":false}'::jsonb, 'The teacher''s are as they were sent, and can be read in Spanish on the phone');
select who(:'TCH');
select shared_screen('learning', 'Family messages', :'th') as s \gset
select t_ok(:'s'::jsonb ->> 'intro' ~ 'reads Spanish' and :'s'::jsonb -> 'sections' -> 0 ->> 'footer' ~ 'a person who translates', 'The teacher is told, and told when to ask for a person');
select t_ok(:'s'::jsonb #> '{sections,0,rows,0,translate}' = '{"from":"es","to":"en","web":false}'::jsonb and :'s'::jsonb #> '{sections,0,rows,1,translate}' is null, 'and can ask for hers in English');
reset role;
insert into settings (key, value, basis) values ('family_translate_in_browser', 'true', 'Test') on conflict (org_id, key) do update set value = 'true';
set role authenticated;
select t_ok(shared_screen('learning', 'Family messages', :'th') #>> '{sections,0,rows,0,translate,web}' = 'true', 'On the website only once the district turns it on');
select who(:'GA');
select t_ok(t_allowed(set_family_language('en')), 'Back to English');
select t_ok(family_screen(:'AVA', 'Messages', :'th')::text !~ '"translate"', 'and nothing offers to translate');
select t_ok(t_allowed(set_family_language('es')), 'and to Spanish again');

-- ===== The emails this app writes =====
reset role;
select t_ok(exists (select 1 from email_outbox where kind = 'family_message' and subject = 'Tiene un mensaje de la escuela' and body !~ 'log|Ava' and link_label = 'Leerlo'), 'She is told in Spanish that something is waiting, with no name and no words from it');
create function pg_temp.es(k text, s text, b text, l text default null) returns text language sql as $$ select array_to_string(_family_email_spanish(k, s, b, l), '|') $$;
select t_ok(pg_temp.es('progress_notice', 'Progress notice for Ava: Math, Grade 3', E'Hello Rosa,\n\nAva''s average in Math, Grade 3 is 64.5, below the district''s 70. Please review it and sign in the family portal within 5 days. You can also ask for a conference with the teacher.\n\nTexas law', 'Review and sign')
  ~ '^Aviso de progreso de Ava: Math, Grade 3\|Hola, Rosa:\n\nEl promedio de Ava en Math, Grade 3 es 64.5, por debajo del mínimo del distrito, que es 70. .*5 días.*TEC §28.022.*\|Revisar y firmar$', 'A progress notice, with the same numbers');
select t_ok(pg_temp.es('progress_notice', '12-week progress report for Ava', E'Hello Rosa,\n\nAva''s 12-week progress report is ready. Please review it and sign in the family portal within 5 days. You can') ~ 'El informe de progreso de 12 semanas de Ava está listo', 'and the 12-week one');
select t_ok(pg_temp.es('transportation_late', 'Bus 12 is running late', E'Bus 12 is running about 15 minutes late. It last reported at 7:05 AM.\n\nYour child''s card') ~ '^El autobús 12 va tarde\|El autobús 12 va unos 15 minutos tarde. Su último reporte fue a las 7:05 a. m.', 'A late bus');
select t_ok(pg_temp.es('family_welcome', 'Welcome to the Test ISD family portal', E'Hello Rosa,\n\nTest ISD has set up your family portal account for Ava, Ben. Register with this email address (rosa@example.com) to see your students and invite family members.\n\nOffice hours are 8 to 4.\n\nThe link works once and expires in 14 days. If it expires, ask', 'Register for the family portal')
  ~ E'^Bienvenido al portal para familias de Test ISD\\|Hola, Rosa:.*para Ava, Ben\\. Regístrese con este correo \\(rosa@example\\.com\\).*Office hours are 8 to 4\\.\n\nEl enlace sirve una vez y vence en 14 días', 'The welcome, with the district''s own words left as they wrote them');
select t_ok(pg_temp.es('progress_notice', 'Progress notice for Ava: Math', 'Something new') is null and pg_temp.es('hiring', 'Hello', 'Hello') is null and pg_temp.es('family:form', 'x', 'Another sentence') is null, 'What it doesn''t know goes out in English, whole');
select _queue_email('progress_notice', null, 'someone.else@example.com', 'X', 'Progress notice for Ava: Math', 'b') as sent \gset
select t_ok((select subject from email_outbox where to_email = 'someone.else@example.com') = 'Progress notice for Ava: Math', 'Another person''s email stays in English');
-- Every email to a family that has a Spanish wording is still written the way this expects
select t_ok((select prosrc from pg_proc where proname = 'send_progress_notices') ~ 'Please review it and sign in the family portal%s\. ' and (select prosrc from pg_proc where proname = '_send_family_welcome') ~ 'has set up your family portal account%s\. Register with this email address \(%s\)'
  and (select prosrc from pg_proc where proname = '_tr_check_late') ~ 'minutes late. It last reported at ', 'The English these are read from has not changed');

select t_ok((_family_email_spanish('class_notice', 'News from school', _cn_outside('family'), 'Open it'))[2] ~ 'Hay algo nuevo' and (_family_email_spanish('class_notice', 'News from school', 'x', 'Open it'))[3] = 'Abrirlo', 'A notice about classes is in Spanish for a family that reads Spanish');
