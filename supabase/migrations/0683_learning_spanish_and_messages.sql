-- A family's language, and reading a message from the other side of it (2026-12-24).
-- Work order: docs/work-orders/2026-12-24-accessible-and-spanish.md
--
-- 1. A parent picks English or Spanish on the website or the phone, and it is kept on their own record (guardians.language, 0147).
--    Only they can change it here, and only their own.
-- 2. A message to or from a family who reads Spanish says so (`translate`), so either side can ask for it in their own language.
--    The words are never translated here, never sent anywhere and never stored. The iPhone does it on the phone. The website offers
--    it only when the district turns it on, and only with a translator inside the person's own browser. The words that were sent
--    always stay on the screen, and the other ones say that a computer made them.
-- 3. The short emails this app writes to families are in Spanish for a family who picked it. What a person at the district wrote
--    is never changed.
-- When the law asks for a translation made by a person: UNVERIFIED — LEGAL REVIEW REQUIRED.

create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text, p_times int default 1) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> p_times then raise exception 'spanish and messages: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;

insert into sis_setting_defaults (key, value, basis, category, label, value_type, owner) values
  ('family_translate_in_browser', 'false', 'Off until the district has looked at it. The words stay in the person''s own browser. When a person must translate instead: UNVERIFIED — LEGAL REVIEW REQUIRED.',
   'Parent portal', 'On the website, offer a computer translation of family messages, made inside the reader''s own browser', 'boolean', 'department:student_services')
on conflict (key) do nothing;
select _sis_setup(id) from organizations;
select set_config('k12.org', '', false);
-- A new district decides for itself, whatever the demo has on
select pg_temp.swap('_settings_start_unanswered()', $x$('public_bond_dashboard', 'false'),$x$, $x$('public_bond_dashboard', 'false'), ('family_translate_in_browser', 'false'),$x$);

-- ===========================================================================
-- 1. The language a parent picked
-- ===========================================================================
create function set_family_language(p_language text) returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_guardian_id(); l text := lower(trim(coalesce(p_language, '')));
begin
  if me is null then return jsonb_build_object('allowed', false, 'reason', 'Sign in to the family portal.'); end if;
  if l not in ('en', 'es') then return jsonb_build_object('allowed', false, 'reason', 'Choose English or Spanish.'); end if;
  update guardians set language = l where id = me and language <> l;
  if found then perform write_audit('family.language.set', 'Allowed', case l when 'es' then 'Spanish' else 'English' end); end if;
  return jsonb_build_object('allowed', true, 'language', l);
end $$;
select pg_temp.swap('family_app()', $x$'name', g.full_name, 'district'$x$, $x$'name', g.full_name, 'language', g.language, 'district'$x$);

-- ===========================================================================
-- 2. A message from the other side of the language
-- ===========================================================================
create function _translates_in_browser() returns boolean language sql stable security definer set search_path = public as $$
  select coalesce((select (value #>> '{}')::boolean from settings where key = 'family_translate_in_browser'), false)
$$;
-- Which way a message would be read: Spanish for the family, English for the school. Null when both read English.
create function _message_translate(p_language text, p_sent_from text, p_side text) returns jsonb language sql stable set search_path = public as $$
  select case when p_language is distinct from 'es' then null
              when p_side = 'family' and p_sent_from = 'staff' then jsonb_build_object('from', 'en', 'to', 'es', 'web', _translates_in_browser())
              when p_side <> 'family' and p_sent_from = 'family' then jsonb_build_object('from', 'es', 'to', 'en', 'web', _translates_in_browser()) end
$$;
select pg_temp.swap('_family_thread_rows(uuid,text)', $x$join family_threads t on t.id = m.thread$x$, $x$join family_threads t on t.id = m.thread join guardians tg on tg.id = t.guardian$x$);
select pg_temp.swap('_family_thread_rows(uuid,text)', $x$'body', _family_words(m.body_enc),$x$, $x$'body', _family_words(m.body_enc), 'translate', _message_translate(tg.language, m.sent_from, p_side),$x$);
-- The teacher is told, so a message can be kept short and plain, and a person asked to translate when it matters
select pg_temp.swap('learning_family_messages_screen(jsonb)', $x$'intro', format('About %s %s, grade %s.', s.first_name, s.last_name, s.grade), 'private', true,$x$,
  $x$'intro', format('About %s %s, grade %s.', s.first_name, s.last_name, s.grade) || case when g.language = 'es' then ' This parent reads Spanish.' else '' end, 'private', true,$x$);
select pg_temp.swap('learning_family_messages_screen(jsonb)', $x$'{"read":true,"footer":"This stays with the school. Your campus leaders can read it."}'$x$,
  $x$case when g.language = 'es' then '{"read":true,"footer":"This stays with the school. Your campus leaders can read it. A computer translation can be wrong. For something that matters, such as a meeting about services, ask the campus office for a person who translates."}'::jsonb
      else '{"read":true,"footer":"This stays with the school. Your campus leaders can read it."}'::jsonb end$x$);

-- ===========================================================================
-- 3. The emails this app writes to a family, in Spanish
-- ===========================================================================
-- Every one of them goes through _queue_email, so the Spanish is there, once. One whose English it doesn't know goes out in English.
create function _family_email_spanish(p_kind text, p_subject text, p_body text, p_label text) returns text[] language plpgsql immutable set search_path = public as $$
declare s text; b text; m text[]; w text[];
begin
  if p_kind = 'family_message' then s := 'Tiene un mensaje de la escuela'; b := 'Un maestro le escribió. Inicie sesión para leerlo y responder.';
  elsif p_kind = 'family:form' and p_body like 'Your school or district has a form%' then
    s := 'Un formulario de su escuela está esperando'; b := 'Su escuela o distrito tiene un formulario para que lo lea y lo conteste. Inicie sesión en el portal para familias para abrirlo.';
  elsif p_kind = 'family:form' and p_body like 'The school looked at a form you sent.%' then
    s := 'Su formulario tiene respuesta'; b := 'La escuela revisó un formulario que usted envió. Inicie sesión en el portal para familias para leer lo que dijo.';
  elsif p_kind = 'progress_notice' then
    w := regexp_match(p_body, '^Hello (.*?),\n\n(.*) Please review it and sign in the family portal within (\S+) days\. ');
    if w is null then return null; end if;
    m := regexp_match(p_subject, '^Progress notice for (.+?): (.+)$');
    if m is not null then
      s := format('Aviso de progreso de %s: %s', m[1], m[2]);
      m := regexp_match(w[2], '^(.+?)''s average in (.+) is (.*), below the district''s (.*)\.$'); if m is null then return null; end if;
      b := format('El promedio de %s en %s es %s, por debajo del mínimo del distrito, que es %s.', m[1], m[2], m[3], m[4]);
    else
      m := regexp_match(p_subject, '^12-week progress report for (.+)$'); if m is null then return null; end if;
      s := format('Informe de progreso de 12 semanas de %s', m[1]); b := format('El informe de progreso de 12 semanas de %s está listo.', m[1]);
    end if;
    b := format(E'Hola, %s:\n\n%s Por favor, revíselo y fírmelo en el portal para familias dentro de %s días. También puede pedir una reunión con el maestro.\n\nLa ley de Texas pide que el distrito envíe este aviso y solicite su firma (TEC §28.022). Si prefiere firmar en papel, imprímalo desde el portal o pida una copia en la oficina de la escuela.', w[1], b, w[3]);
  elsif p_kind = 'family_welcome' then
    m := regexp_match(p_subject, '^Welcome to the (.+) family portal$');
    w := regexp_match(p_body, '^Hello (.*?),\n\n(.*?) has set up your family portal account(?: for (.*?))?\. Register with this email address \((.*?)\) to see your students and invite family members\.\n\n(.*)The link works once and expires in (\S+) days\. If it expires, ');
    if m is null or w is null then return null; end if;
    s := format('Bienvenido al portal para familias de %s', m[1]);
    b := format(E'Hola%s:\n\n%s preparó su cuenta del portal para familias%s. Regístrese con este correo (%s) para ver a sus estudiantes e invitar a familiares.\n\n%sEl enlace sirve una vez y vence en %s días. Si vence, pida uno nuevo en la oficina de la escuela.\n\nSi no esperaba este correo, puede ignorarlo.',
      case when w[1] = 'there' then '' else ', ' || w[1] end, w[2], coalesce(' para ' || w[3], ''), w[4], w[5], w[6]);
  elsif p_kind = 'transportation_late' then
    w := regexp_match(p_body, '^Bus (.+?) is running about (\S+) minutes late\. It last reported at (\S+) ([AP])M\.'); if w is null then return null; end if;
    s := format('El autobús %s va tarde', w[1]);
    b := format(E'El autobús %s va unos %s minutos tarde. Su último reporte fue a las %s %s. m.\n\nLa tarjeta de su hijo en el portal para familias muestra el autobús cuando se acerca.', w[1], w[2], w[3], lower(w[4]));
  elsif p_kind = 'class_notice' and p_subject = 'News from school' then s := 'Noticias de la escuela'; b := 'Hay algo nuevo de la escuela. Abra K12 Stack.';
  else return null; end if;
  return array[s, b, case p_label when 'Read it' then 'Leerlo' when 'Open the family portal' then 'Abrir el portal para familias' when 'Review and sign' then 'Revisar y firmar'
    when 'Register for the family portal' then 'Registrarse en el portal para familias' when 'Open K12 Stack' then 'Abrir K12 Stack' when 'Open it' then 'Abrirlo' else p_label end];
end $$;
select pg_temp.swap('_queue_email(text,uuid,text,text,text,text,text,text,text)', $x$lim int; id_ uuid;$x$, $x$lim int; id_ uuid; es text[];$x$);
select pg_temp.swap('_queue_email(text,uuid,text,text,text,text,text,text,text)', $x$  insert into email_outbox ($x$, $x$  if exists (select 1 from guardians g where lower(g.email) = lower(trim(p_to)) and g.language = 'es' and g.org_id = o.id) then
    es := _family_email_spanish(p_kind, p_subject, p_body, p_link_label);
    if es is not null then p_subject := es[1]; p_body := es[2]; p_link_label := es[3]; end if;
  end if;
  insert into email_outbox ($x$);

revoke all on function set_family_language(text) from public, anon;
grant execute on function set_family_language(text) to authenticated;
revoke all on function _translates_in_browser(), _message_translate(text, text, text), _family_email_spanish(text, text, text, text) from public, anon, authenticated;

select _hand_functions_to_app();
