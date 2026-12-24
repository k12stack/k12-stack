-- Young children: a picture sign-in, and a picture view of today's class work (2026-12-24).
-- Work order: docs/work-orders/2026-12-24-young-children.md (the design, and how someone could try to misuse it)
--
-- Off in every district until its counsel agrees. UNVERIFIED — LEGAL REVIEW REQUIRED: the consent or notice a school must give
-- for a child under 13, whether the school may agree for the parent, recordings of children, and how long to keep them.
--
-- A child here has no account: no e-mail, no phone, no password, no sign-in with any company, and no Supabase user. They hold a
-- class session token instead, made when their badge is scanned or their picture is tapped on a device their teacher opened.
-- The token is a long random word whose hash is kept in picture_sessions. Only the public_picture_* functions in this file read it,
-- and each one looks at the switch, the hours, the class, the grade and the badge again. current_student_id() is not touched and
-- never answers for a token, so every ordinary student function, table and file goes on refusing a child who came in this way.

create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text, p_times int default 1) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> p_times then raise exception 'picture sign-in: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;

-- ===========================================================================
-- 1. The district's choices. Everything is off.
-- ===========================================================================
insert into settings (org_id, key, value, basis, category, label, description, value_type, owner, min_value, max_value)
select o.id, s.k, s.v, s.b, 'Teaching and Learning', s.l, s.d, s.t, 'department:curriculum_instruction', s.lo, s.hi
  from organizations o, (values
  ('lms_picture_sign_in', 'false'::jsonb, 'boolean', null::numeric, null::numeric, 'District choice. UNVERIFIED — LEGAL REVIEW REQUIRED: the consent or notice a school must give for a child under 13, and whether the school may agree for the parent.',
   'Picture sign-in for young children', 'A class of young children may sign in with a badge or a picture and see only that day''s class work. It stays off until the next line says who at counsel agreed.'),
  ('lms_picture_counsel', '""', 'text', null, null, 'UNVERIFIED — LEGAL REVIEW REQUIRED. The district''s counsel decides before this is turned on.',
   'Picture sign-in: who at counsel agreed, and the day', 'For example: J. Rivera, district counsel, August 3. While this is blank, picture sign-in stays off whatever the switch says.'),
  ('lms_picture_grades', '["PK", "K", "1", "2"]', 'list', null, null, 'District choice.',
   'Picture sign-in: which grades', 'A student in any other grade can''t use a badge or a picture, even in a class that does.'),
  ('lms_picture_from', '"07:30"', 'text', null, null, 'District choice.', 'Picture sign-in: opens at', 'A time of day, like 07:30.'),
  ('lms_picture_until', '"16:00"', 'text', null, null, 'District choice.', 'Picture sign-in: closes at', 'Everyone is signed out at this time. Like 16:00.'),
  ('lms_picture_school_days', 'true', 'boolean', null, null, 'District choice.', 'Picture sign-in: school days only', 'Yes keeps it closed on weekends, and on days the district calendar says are not for instruction.'),
  ('lms_picture_minutes', '60', 'number', 10, 480, 'District choice.', 'Picture sign-in: minutes before a child signs in again', 'Never past closing time that day.'),
  ('lms_picture_names', 'false', 'boolean', null, null, 'District choice.', 'Picture sign-in: first names', 'Yes shows a first name beside the picture, on the badge and on the class''s device. No shows the picture alone.'),
  ('lms_picture_photo', 'false', 'boolean', null, null, 'District choice. UNVERIFIED — LEGAL REVIEW REQUIRED: photos taken by a child under 13.',
   'Picture sign-in: a photo of the page', 'Yes lets a child turn in a photo of work on paper. A drawing and a tap on an answer need no camera.'),
  ('lms_picture_voice', 'false', 'boolean', null, null, 'District choice. UNVERIFIED — LEGAL REVIEW REQUIRED: recordings of children.',
   'Picture sign-in: a child''s voice', 'Yes lets a child turn in up to one minute of their own voice. Only the class''s teachers and the child''s family can hear it.'),
  ('lms_picture_voice_days', '14', 'number', 1, 180, 'District choice. UNVERIFIED — LEGAL REVIEW REQUIRED: how long recordings of children are kept.',
   'Picture sign-in: days a child''s recording is kept', 'After that nobody can hear it, and it is deleted. A legal hold keeps it stored, still closed.')
  ) s(k, v, t, lo, hi, b, l, d)
on conflict do nothing;
-- A new district starts with all of it off, whatever the demo shows (0352)
select pg_temp.swap('_settings_start_unanswered()', $x$('public_bond_dashboard', 'false'),$x$, $x$('public_bond_dashboard', 'false'), ('lms_picture_sign_in', 'false'), ('lms_picture_counsel', '""'), ('lms_picture_from', '"07:30"'), ('lms_picture_until', '"16:00"'),
    ('lms_picture_school_days', 'true'), ('lms_picture_minutes', '60'), ('lms_picture_names', 'false'), ('lms_picture_photo', 'false'), ('lms_picture_voice', 'false'), ('lms_picture_voice_days', '14'),$x$);

create function _picture_on() returns boolean language sql stable security definer set search_path = public as $$
  select _class_yes('lms_picture_sign_in', false) and length(trim(coalesce(_setting('lms_picture_counsel') #>> '{}', ''))) >= 3
$$;
-- A time of day as the district wrote it. One that can't be read closes the door instead of opening it.
create function _picture_clock(p_key text) returns time language plpgsql stable security definer set search_path = public as $$
declare v text := trim(coalesce(_setting(p_key) #>> '{}', ''));
begin
  if v !~ '^(([01]?[0-9]|2[0-3]):[0-5][0-9]|24:00)$' then return null; end if;
  return v::time;
end $$;
create function _picture_closes() returns timestamptz language sql stable security definer set search_path = public as $$
  select ((now() at time zone _tz())::date + _picture_clock('lms_picture_until')) at time zone _tz()
$$;
-- Why the door is shut right now for this campus, in words. Null when it is open.
create function _picture_shut(p_campus uuid) returns text language plpgsql stable security definer set search_path = public as $$
declare here timestamp := now() at time zone _tz(); a time := _picture_clock('lms_picture_from'); b time := _picture_clock('lms_picture_until');
begin
  if not _picture_on() then return 'Picture sign-in is not turned on in this district.'; end if;
  if a is null or b is null or here::time < a or here::time >= b then return 'Class work here is closed right now. Come back during the school day.'; end if;
  if _class_yes('lms_picture_school_days', true)
     and (extract(isodow from here) > 5 or coalesce(calendar_day_kind(here::date, p_campus), 'instruction') <> 'instruction') then
    return 'There is no school today. Come back on a school day.';
  end if;
  return null;
end $$;

-- ===========================================================================
-- 2. What is kept
-- ===========================================================================
-- Pictures that are the same for every district: an animal or a thing, a word for it, and never a photo of a child. The second
-- list is what a picture password is made of.
create function _picture_icons() returns table (key text, icon text, en text, es text, sort int) language sql immutable set search_path = public as $$
  select v.key, v.icon, v.en, v.es, (row_number() over ())::int from (values
    ('dog', '🐶', 'Dog', 'Perro'), ('cat', '🐱', 'Cat', 'Gato'), ('rabbit', '🐰', 'Rabbit', 'Conejo'), ('bear', '🐻', 'Bear', 'Oso'), ('fox', '🦊', 'Fox', 'Zorro'),
    ('panda', '🐼', 'Panda', 'Panda'), ('lion', '🦁', 'Lion', 'León'), ('tiger', '🐯', 'Tiger', 'Tigre'), ('frog', '🐸', 'Frog', 'Rana'), ('chick', '🐥', 'Chick', 'Pollito'),
    ('penguin', '🐧', 'Penguin', 'Pingüino'), ('duck', '🦆', 'Duck', 'Pato'), ('owl', '🦉', 'Owl', 'Búho'), ('bee', '🐝', 'Bee', 'Abeja'), ('butterfly', '🦋', 'Butterfly', 'Mariposa'),
    ('snail', '🐌', 'Snail', 'Caracol'), ('ladybug', '🐞', 'Ladybug', 'Mariquita'), ('turtle', '🐢', 'Turtle', 'Tortuga'), ('octopus', '🐙', 'Octopus', 'Pulpo'), ('fish', '🐟', 'Fish', 'Pez'),
    ('dolphin', '🐬', 'Dolphin', 'Delfín'), ('elephant', '🐘', 'Elephant', 'Elefante'), ('horse', '🐴', 'Horse', 'Caballo'), ('sheep', '🐑', 'Sheep', 'Oveja'), ('unicorn', '🦄', 'Unicorn', 'Unicornio'),
    ('dinosaur', '🦕', 'Dinosaur', 'Dinosaurio'), ('giraffe', '🦒', 'Giraffe', 'Jirafa'), ('zebra', '🦓', 'Zebra', 'Cebra'), ('koala', '🐨', 'Koala', 'Koala'), ('hedgehog', '🦔', 'Hedgehog', 'Erizo'),
    ('squirrel', '🐿️', 'Squirrel', 'Ardilla'), ('parrot', '🦜', 'Parrot', 'Loro'), ('crab', '🦀', 'Crab', 'Cangrejo'), ('swan', '🦢', 'Swan', 'Cisne'), ('kangaroo', '🦘', 'Kangaroo', 'Canguro'),
    ('tree', '🌳', 'Tree', 'Árbol'), ('rainbow', '🌈', 'Rainbow', 'Arcoíris'), ('strawberry', '🍓', 'Strawberry', 'Fresa'), ('banana', '🍌', 'Banana', 'Plátano'), ('cloud', '☁️', 'Cloud', 'Nube')
  ) v(key, icon, en, es)
$$;
create function _picture_words() returns table (key text, icon text, en text, es text, sort int) language sql immutable set search_path = public as $$
  select v.key, v.icon, v.en, v.es, (row_number() over ())::int from (values
    ('apple', '🍎', 'Apple', 'Manzana'), ('ball', '⚽', 'Ball', 'Pelota'), ('car', '🚗', 'Car', 'Carro'), ('boat', '⛵', 'Boat', 'Barco'), ('train', '🚂', 'Train', 'Tren'), ('rocket', '🚀', 'Rocket', 'Cohete'),
    ('balloon', '🎈', 'Balloon', 'Globo'), ('star', '⭐', 'Star', 'Estrella'), ('moon', '🌙', 'Moon', 'Luna'), ('sun', '☀️', 'Sun', 'Sol'), ('flower', '🌻', 'Flower', 'Flor'), ('key', '🔑', 'Key', 'Llave')
  ) v(key, icon, en, es)
$$;

create table picture_classes (
  id         uuid primary key default gen_random_uuid(),
  class      uuid not null references classes(id),
  open       boolean not null default true,          -- the class uses it
  tap        boolean not null default true,          -- Tap your picture, on a device the teacher opened
  password   boolean not null default false,         -- and two pictures only that child was shown
  set_by     uuid references people(id),
  set_at     timestamptz not null default now()
);
select _org_table('picture_classes');
create unique index picture_classes_one on picture_classes (org_id, class);

create table picture_students (
  id         uuid primary key default gen_random_uuid(),
  class      uuid not null references classes(id),
  student    uuid not null references students(id),
  icon       text not null check (icon ~ '^[a-z]{2,20}$'),
  password   bytea,                                  -- sis_encrypt: the teacher can show it again to a child who forgot
  older_ok   boolean not null default false,         -- old enough for their own sign-in, and the teacher gave them this one anyway
  no_voice   boolean not null default false,         -- the family said no recordings
  wrong      int not null default 0,                 -- picture passwords tried in a row
  wrong_at   timestamptz,
  locked_at  timestamptz,                            -- until the teacher lets them try again
  updated_at timestamptz not null default now()
);
select _org_table('picture_students');
create unique index picture_students_one on picture_students (org_id, class, student);
alter table picture_students add constraint picture_students_icon unique (org_id, class, icon) deferrable initially immediate;   -- two children can trade pictures in one step
create index on picture_students (student);

-- A badge's secret is kept twice: as a hash, to find it, and sealed with the district's key, to print it again.
create table picture_badges (
  id           uuid primary key default gen_random_uuid(),
  class        uuid not null references classes(id),
  student      uuid not null references students(id),
  secret_hash  text not null check (secret_hash ~ '^[0-9a-f]{64}$'),
  secret       bytea,
  made_by      uuid references people(id),
  made_at      timestamptz not null default now(),
  used_at      timestamptz,
  stopped_at   timestamptz,
  stopped_by   uuid references people(id),
  told_at      timestamptz                            -- when the teacher was last told someone tried it after it stopped
);
select _org_table('picture_badges');
create unique index picture_badges_hash on picture_badges (org_id, secret_hash);
create unique index picture_badges_one on picture_badges (org_id, class, student) where stopped_at is null;
create index on picture_badges (class);

-- A device a teacher opened the class on, for the rest of that school day
create table picture_devices (
  id         uuid primary key default gen_random_uuid(),
  class      uuid not null references classes(id),
  token_hash text not null check (token_hash ~ '^[0-9a-f]{64}$'),
  opened_by  uuid references people(id),
  opened_at  timestamptz not null default now(),
  ends_at    timestamptz not null,
  closed_at  timestamptz,
  why        text
);
select _org_table('picture_devices');
create unique index picture_devices_token on picture_devices (org_id, token_hash);
create index on picture_devices (class);

create table picture_sessions (
  id         uuid primary key default gen_random_uuid(),
  class      uuid not null references classes(id),
  student    uuid not null references students(id),
  token_hash text not null check (token_hash ~ '^[0-9a-f]{64}$'),
  way        text not null check (way in ('badge', 'picture')),
  badge      uuid references picture_badges(id),
  device     uuid references picture_devices(id),
  started_at timestamptz not null default now(),
  ends_at    timestamptz not null,
  ended_at   timestamptz
);
select _org_table('picture_sessions');
create unique index picture_sessions_token on picture_sessions (org_id, token_hash);
create index on picture_sessions (class, student);

-- Every try that was turned away. who is a keyed hash of where it came from, never an address.
create table picture_tries (
  id       uuid primary key default gen_random_uuid(),
  kind     text not null check (kind in ('badge', 'picture')),
  class    uuid references classes(id),
  student  uuid references students(id),
  device   uuid references picture_devices(id),
  who      text,
  code     text,                                     -- a hash of the code tried, so one wrong badge scanned ten times is one
  why      text not null check (length(why) between 1 and 200),
  at       timestamptz not null default now()
);
select _org_table('picture_tries');
create index on picture_tries (org_id, at);
create index on picture_tries (class);
create index on picture_tries (device);

select _legal_hold_guard_on('picture_students'), _legal_hold_guard_on('picture_badges'), _legal_hold_guard_on('picture_devices'), _legal_hold_guard_on('picture_sessions'), _legal_hold_guard_on('picture_tries');
revoke all on picture_classes, picture_students, picture_badges, picture_devices, picture_sessions, picture_tries from authenticated, anon;

-- A child's own recording is not like other work: its teachers and its family, and nobody else, until the day it closes
alter table learning_files add column child_voice boolean not null default false, add column delete_after timestamptz,
  add constraint learning_files_child_voice check (not child_voice or (student is not null and delete_after is not null));
create index learning_files_delete_after on learning_files (org_id, delete_after) where child_voice;
select pg_temp.swap('learning_file_access(text,boolean)', $x$    if _teaches(f.class) or (_campus_learning(f.class, 'learning.campus.view') and record_notice_pass('student')) then return true; end if;$x$,
  $x$    -- A young child's voice (0692): the class's teachers and the family, until its last day
    if f.child_voice then return f.delete_after > now() and (_teaches(f.class) or _portal_may(f.student, 'grades')); end if;
    if _teaches(f.class) or (_campus_learning(f.class, 'learning.campus.view') and record_notice_pass('student')) then return true; end if;$x$);

insert into notification_topics (topic, module, label, required, default_channels, subject, body, link) values
  ('learning.picture_tries', 'learning', 'Picture sign-in: someone needs a look', true, '{inapp}', 'Picture sign-in: please look', '{words}', '#/learning/picture-sign-in?ref={class}')
on conflict (topic) do update set label = excluded.label, subject = excluded.subject, body = excluded.body, link = excluded.link;

-- ===========================================================================
-- 3. The parts every door uses
-- ===========================================================================
create function _picture_hash(p_kind text, p_secret text) returns text language sql stable set search_path = public as $$
  -- A badge belongs to a district's copy of its records, a token to one district only
  select encode(sha256(convert_to(concat_ws('|', 'picture', p_kind, case when p_kind <> 'badge' then current_org()::text end, p_secret), 'UTF8')), 'hex')
$$;
-- 160 random bits in letters and digits a scanner can type: no 0, O, 1 or I
create function _picture_secret() returns text language sql volatile set search_path = public, extensions as $$
  select string_agg(substr('ABCDEFGHJKLMNPQRSTUVWXYZ23456789', 1 + (get_byte(b, i) % 32), 1), '' order by i) from (select gen_random_bytes(32) b) x, generate_series(0, 31) i
$$;
-- What the square code on a badge holds: K12P, which district's records it opens, and the secret. Nothing about the child.
create function _picture_code(p_secret text) returns text language sql stable set search_path = public as $$
  select 'K12P' || upper(replace(current_org()::text, '-', '')) || p_secret
$$;
create function _picture_open_secret(p bytea) returns text language sql stable security definer set search_path = public as $$
  select case when p is null then null else extensions.pgp_sym_decrypt(p, _sis_key()) end
$$;
create function _picture_new_badge(p_class uuid, p_student uuid) returns uuid language plpgsql security definer set search_path = public as $$
declare s text := _picture_secret(); b uuid;
begin
  update picture_badges set stopped_at = now(), stopped_by = current_person_id() where class = p_class and student = p_student and stopped_at is null;
  update picture_sessions set ended_at = now() where class = p_class and student = p_student and ended_at is null and way = 'badge';
  insert into picture_badges (class, student, secret_hash, secret, made_by) values (p_class, p_student, _picture_hash('badge', s), sis_encrypt(s), current_person_id()) returning id into b;
  return b;
end $$;
create function _picture_new_password() returns bytea language sql volatile security definer set search_path = public as $$
  select sis_encrypt((select string_agg(key, ' ' order by key) from (select key from _picture_words() order by gen_random_uuid() limit 2) x))
$$;

-- May this student use this class this way, today? Asked at every step, so a change anywhere shuts the door at once.
create function _picture_grade(p text) returns text language sql immutable set search_path = public as $$ select upper(regexp_replace(trim(coalesce(p, '')), '^0+(?=.)', '')) $$;
create function _picture_may(p_class uuid, p_student uuid) returns boolean language sql stable security definer set search_path = public as $$
  select exists (select 1 from picture_classes k join classes c on c.id = k.class join students s on s.id = p_student
      left join picture_students x on x.class = k.class and x.student = s.id
    where k.class = p_class and k.open and c.status = 'active' and s.status = 'enrolled' and _enrolled(c.id, s.id)
      and _picture_grade(s.grade) in (select _picture_grade(g) from jsonb_array_elements_text(case when jsonb_typeof(_setting('lms_picture_grades')) = 'array' then _setting('lms_picture_grades') else '[]' end) g)
      and (not _student_old_enough(s.birth_date) or coalesce(x.older_ok, false)))
$$;
-- Everyone in the class who may, with a picture and a badge. Anyone who has them already keeps them.
create function _picture_fill(p_class uuid) returns int language plpgsql security definer set search_path = public as $$
declare r record; pic text; n int := 0; pw boolean := (select password from picture_classes where class = p_class);
begin
  for r in select s.id from class_enrollments e join students s on s.id = e.student where e.class = p_class and _picture_may(p_class, s.id) order by s.last_name, s.first_name, s.id loop
    if not exists (select 1 from picture_students where class = p_class and student = r.id) then
      select i.key into pic from _picture_icons() i where not exists (select 1 from picture_students x where x.class = p_class and x.icon = i.key) order by i.sort limit 1;
      -- Someone who left the class gives their picture up when there is no other left
      if pic is null then
        delete from picture_students where class = p_class and not _enrolled(p_class, student);
        select i.key into pic from _picture_icons() i where not exists (select 1 from picture_students x where x.class = p_class and x.icon = i.key) order by i.sort limit 1;
      end if;
      continue when pic is null;
      insert into picture_students (class, student, icon) values (p_class, r.id, pic); n := n + 1;
    end if;
    if pw then update picture_students set password = _picture_new_password() where class = p_class and student = r.id and password is null; end if;
    if not exists (select 1 from picture_badges where class = p_class and student = r.id and stopped_at is null) then perform _picture_new_badge(p_class, r.id); end if;
  end loop;
  return n;
end $$;
create function _picture_tell(p_class uuid, p_words text) returns void language plpgsql security definer set search_path = public as $$
declare t uuid;
begin
  for t in select distinct s.person from class_staff s where s.class = p_class and s.role in ('teacher', 'co_teacher', 'substitute') and s.starts_on <= current_date and (s.ends_on is null or s.ends_on >= current_date) loop
    perform notify(t, 'learning.picture_tries', jsonb_build_object('words', p_words, 'class', p_class));
  end loop;
end $$;

-- Where a try came from, as a keyed hash: enough to count tries, not enough to say where
create function _picture_from() returns text language sql stable security definer set search_path = public as $$
  select encode(extensions.hmac(coalesce(nullif(h ->> 'cf-connecting-ip', ''), nullif(h ->> 'x-real-ip', ''), nullif(split_part(coalesce(h ->> 'x-forwarded-for', ''), ',', 1), ''), 'unknown'), _sis_key(), 'sha256'), 'hex')
    from (select coalesce(nullif(current_setting('request.headers', true), ''), '{}')::jsonb h) r
$$;

-- A token: which district, then 256 random bits. The district half only says behind which wall to look.
create function _picture_token() returns text language sql volatile set search_path = public, extensions as $$ select replace(current_org()::text, '-', '') || encode(gen_random_bytes(32), 'hex') $$;
create function _picture_wall(p_token text) returns boolean language plpgsql security definer set search_path = public as $$
declare o uuid;
begin
  if coalesce(p_token, '') !~ '^[0-9a-f]{96}$' then return false; end if;
  o := left(p_token, 32)::uuid;
  perform set_config('k12.org', o::text, true);
  return exists (select 1 from organizations where id = o and status = 'Active');
end $$;
create function _picture_device(p_token text) returns picture_devices language plpgsql security definer set search_path = public as $$
declare d picture_devices; was text := coalesce(current_setting('k12.org', true), '');
begin
  if _picture_wall(p_token) then
    select * into d from picture_devices where token_hash = _picture_hash('device', p_token);
    if d.id is not null and d.closed_at is null and d.ends_at > now() and exists (select 1 from picture_classes k where k.class = d.class and k.open)
       and _picture_shut((select campus from classes where id = d.class)) is null then return d; end if;
  end if;
  perform set_config('k12.org', was, true);
  return null;
end $$;
-- The child a token stands for, checked from the ground up. Null, and the wall put back, when it is worth nothing now.
create function _picture_child(p_token text) returns picture_sessions language plpgsql security definer set search_path = public as $$
declare s picture_sessions; was text := coalesce(current_setting('k12.org', true), '');
begin
  if _picture_wall(p_token) then
    select * into s from picture_sessions where token_hash = _picture_hash('session', p_token);
    if s.id is not null and s.ended_at is null and s.ends_at > now() and _picture_may(s.class, s.student)
       and _picture_shut((select campus from classes where id = s.class)) is null
       and (s.badge is null or exists (select 1 from picture_badges b where b.id = s.badge and b.stopped_at is null))
       and (s.device is null or exists (select 1 from picture_devices d where d.id = s.device and d.closed_at is null and d.ends_at > now())) then return s; end if;
  end if;
  perform set_config('k12.org', was, true);
  return null;
end $$;
create function _picture_over() returns jsonb language sql immutable set search_path = public as $$ select jsonb_build_object('allowed', false, 'over', true, 'reason', 'Time to sign in again.') $$;
create function _picture_let_in(p_class uuid, p_student uuid, p_way text, p_badge uuid, p_device uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare t text := _picture_token(); ends timestamptz := least(_picture_closes(), now() + make_interval(mins => greatest(10, least(480, coalesce((_setting('lms_picture_minutes') #>> '{}')::numeric, 60)))::int));
begin
  -- One child at a time on a device: whoever was there before is signed out
  if p_device is not null then update picture_sessions set ended_at = now() where device = p_device and ended_at is null; end if;
  insert into picture_sessions (class, student, token_hash, way, badge, device, ends_at) values (p_class, p_student, _picture_hash('session', t), p_way, p_badge, p_device, ends);
  if p_badge is not null then update picture_badges set used_at = now() where id = p_badge; end if;
  perform write_audit('learning.picture.sign_in', 'Allowed', format('student %s, class %s, by %s', p_student, p_class, p_way));
  return jsonb_build_object('allowed', true, 'session', t, 'ends_at', ends);
end $$;

-- ===========================================================================
-- 4. The door. No sign-in is needed to call these: the badge, the device and the session are what they check.
-- ===========================================================================
-- The pictures of the class, on a device its teacher opened. Pictures and words, and a first name when the district shows names.
create function public_picture_faces(p_device text) returns jsonb language plpgsql security definer set search_path = public as $$
declare d picture_devices := _picture_device(p_device);
begin
  if d.id is null then return jsonb_build_object('allowed', false, 'over', true, 'reason', 'Ask your teacher to open the class on this device.'); end if;
  return jsonb_build_object('allowed', true, 'ends_at', d.ends_at, 'tap', (select tap from picture_classes where class = d.class),
    'faces', case when (select tap from picture_classes where class = d.class) then (select coalesce(jsonb_agg(jsonb_strip_nulls(jsonb_build_object('key', i.key, 'icon', i.icon, 'en', i.en, 'es', i.es,
        'name', case when _class_yes('lms_picture_names', false) then s.first_name end)) order by i.sort), '[]')
      from picture_students x join _picture_icons() i on i.key = x.icon join students s on s.id = x.student where x.class = d.class and _picture_may(d.class, x.student)) else '[]'::jsonb end);
end $$;

create function public_picture_tap(p_device text, p_icon text, p_password text[] default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare d picture_devices := _picture_device(p_device); x picture_students; k picture_classes; left_ int;
begin
  if d.id is null then return jsonb_build_object('allowed', false, 'over', true, 'reason', 'Ask your teacher to open the class on this device.'); end if;
  select * into k from picture_classes where class = d.class;
  select * into x from picture_students where class = d.class and icon = p_icon for update;
  if not k.tap or x.id is null or not _picture_may(d.class, x.student) then return jsonb_build_object('allowed', false, 'reason', 'Ask your teacher for help.'); end if;
  if x.locked_at is not null then return jsonb_build_object('allowed', false, 'locked', true, 'reason', 'Ask your teacher for help. They can open your picture again.'); end if;
  if k.password then
    if x.password is null then return jsonb_build_object('allowed', false, 'reason', 'Ask your teacher for help.'); end if;
    if p_password is null then
      return jsonb_build_object('allowed', true, 'needs', true, 'pictures', (select jsonb_agg(jsonb_build_object('key', key, 'icon', icon, 'en', en, 'es', es) order by gen_random_uuid()) from _picture_words()));
    end if;
    if x.wrong >= 3 and x.wrong_at > now() - interval '30 seconds' then
      return jsonb_build_object('allowed', false, 'wait', 30, 'reason', 'Wait a little, then try again.');
    end if;
    if (select string_agg(w, ' ' order by w) from (select distinct w from unnest(p_password) w) y) is distinct from _picture_open_secret(x.password) then
      update picture_students set wrong = wrong + 1, wrong_at = now(), locked_at = case when wrong + 1 >= 6 then now() end where id = x.id returning wrong into left_;
      insert into picture_tries (kind, class, student, device, why) values ('picture', d.class, x.student, d.id, 'The two pictures were not right');
      perform write_audit('learning.picture.sign_in', 'Denied', format('student %s, class %s, wrong pictures, %s in a row', x.student, d.class, left_));
      if left_ >= 6 then
        perform _picture_tell(d.class, format('The %s picture is locked after six wrong tries on the class device. Open Picture sign-in to let that child try again.', (select lower(en) from _picture_icons() where key = x.icon)));
        return jsonb_build_object('allowed', false, 'locked', true, 'reason', 'Ask your teacher for help. They can open your picture again.');
      end if;
      return jsonb_build_object('allowed', false, 'wrong', true, 'wait', case when left_ >= 3 then 30 end, 'reason', case when left_ >= 3 then 'Not those two. Wait a little, then try again.' else 'Not those two. Try again.' end);
    end if;
  end if;
  update picture_students set wrong = 0, wrong_at = null where id = x.id and wrong > 0;
  return _picture_let_in(d.class, x.student, 'picture', null, d.id);
end $$;

-- A badge: on a device the teacher opened, or on a child's own school device. What slows and stops someone is trying many
-- codes: different ones, shaped like a badge, that no badge has. One old badge scanned ten times is one badge, and a class full
-- of old badges is not somebody guessing. They are counted by device, or by where they came from: after five in an hour, one
-- try each half minute; after ten the device closes and the teachers are told, and anywhere else that place is shut out until
-- the hour has passed.
create function public_picture_badge(p_code text, p_device text default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare d picture_devices; code text := upper(regexp_replace(left(coalesce(p_code, ''), 200), '[^A-Za-z0-9]', '', 'g')); o uuid; b picture_badges; shut text; from_ text; wrong_ int; last_ timestamptz; why_ text; hash_ text;
begin
  if nullif(p_device, '') is not null then
    d := _picture_device(p_device);
    if d.id is null then return jsonb_build_object('allowed', false, 'over', true, 'reason', 'Ask your teacher to open the class on this device.'); end if;
  end if;
  -- Anything else a camera or a scanner may read (a book, a snack) is not a badge, and not somebody guessing
  if code !~ '^K12P[0-9A-F]{32}[A-Z2-9]{32}$' then return jsonb_build_object('allowed', false, 'reason', 'That is not a class badge. Ask your teacher.'); end if;
  o := lower(substr(code, 5, 32))::uuid; hash_ := _picture_hash('badge', substr(code, 37));
  if d.id is null then
    perform set_config('k12.org', o::text, true);
    if not exists (select 1 from organizations where id = o and status = 'Active') or not _picture_on() then
      perform set_config('k12.org', '', true);
      return jsonb_build_object('allowed', false, 'reason', 'That badge isn''t for here. Ask your teacher.');
    end if;
    from_ := _picture_from();
  end if;
  perform pg_advisory_xact_lock(hashtextextended('picture ' || coalesce(d.id::text, from_), 0));
  select count(distinct t.code), max(t.at) into wrong_, last_ from picture_tries t where t.kind = 'badge' and t.code is not null and t.at > now() - interval '1 hour'
     and (case when d.id is not null then t.device = d.id else t.device is null and t.who = from_ end);
  if o = current_org() then select * into b from picture_badges where secret_hash = hash_; end if;
  why_ := case when b.id is null then 'No badge has that code' when b.stopped_at is not null then 'A badge that was replaced or stopped'
               when d.id is not null and d.class <> b.class then 'A badge for another class' end;
  -- A whole school may come from one address, so a right badge is never shut out by somebody else's wrong ones there
  if d.id is null and why_ is not null and wrong_ >= 10 then return jsonb_build_object('allowed', false, 'stopped', true, 'reason', 'Too many badges were tried here. Ask your teacher.'); end if;
  if (d.id is not null or why_ is not null) and wrong_ >= 5 and last_ > now() - interval '30 seconds' then return jsonb_build_object('allowed', false, 'wait', 30, 'reason', 'Wait a little, then try again.'); end if;
  if why_ is not null then
    insert into picture_tries (kind, class, student, device, who, code, why) values ('badge', coalesce(d.class, b.class), b.student, d.id, from_, case when b.id is null then hash_ end, why_);
    perform write_audit('learning.picture.sign_in', 'Denied', concat_ws(', ', 'badge', why_, 'class ' || coalesce(d.class, b.class)));
    if b.stopped_at is not null and (b.told_at is null or b.told_at < now() - interval '1 hour') then
      update picture_badges set told_at = now() where id = b.id;
      perform _picture_tell(b.class, format('Someone tried an old badge, the %s one. It did not open anything.', coalesce((select lower(i.en) from picture_students x join _picture_icons() i on i.key = x.icon where x.class = b.class and x.student = b.student), 'replaced')));
    end if;
    if b.id is null then select count(distinct t.code) into wrong_ from picture_tries t where t.kind = 'badge' and t.code is not null and t.at > now() - interval '1 hour' and (case when d.id is not null then t.device = d.id else t.device is null and t.who = from_ end); end if;
    if d.id is not null and wrong_ >= 10 then
      update picture_devices set closed_at = now(), why = 'Too many wrong badges' where id = d.id;
      update picture_sessions set ended_at = now() where device = d.id and ended_at is null;
      perform _picture_tell(d.class, 'Ten wrong badges were tried on a class device, so it closed. Open the class on it again when you have looked.');
      return jsonb_build_object('allowed', false, 'over', true, 'reason', 'Too many badges were tried here. Ask your teacher.');
    end if;
    return jsonb_strip_nulls(jsonb_build_object('allowed', false, 'wait', case when b.id is null and wrong_ >= 5 then 30 end,
      'reason', case when b.stopped_at is not null then 'This badge was replaced. Ask your teacher for your new one.' when b.id is not null then 'This badge is for another class. Ask your teacher.' else 'That badge didn''t work. Ask your teacher.' end));
  end if;
  shut := _picture_shut((select campus from classes where id = b.class));
  if shut is not null then return jsonb_build_object('allowed', false, 'reason', shut); end if;
  if not _picture_may(b.class, b.student) then
    perform write_audit('learning.picture.sign_in', 'Denied', format('student %s, class %s, badge, not open to them', b.student, b.class));
    return jsonb_build_object('allowed', false, 'reason', 'This badge isn''t open right now. Ask your teacher.');
  end if;
  return _picture_let_in(b.class, b.student, 'badge', b.id, d.id);
end $$;

-- ===========================================================================
-- 5. What a signed-in child may do: today's work, one piece at a time. Nothing else reads the token.
-- ===========================================================================
-- Why a piece of work is not in the picture view. Null: it is a kind a young child can do there.
create function _picture_no(a assignments) returns text language sql stable security definer set search_path = public as $$
  select case when a.submission_type <> 'online' then 'Done in class'
              when a.group_work then 'Group work'
              when a.kind = 'quiz' and not exists (select 1 from quizzes z where z.assignment = a.id and z.code is null and z.minutes is null and jsonb_array_length(z.items) between 1 and 20
                and not exists (select 1 from jsonb_array_elements(z.items) q where coalesce(q ->> 'kind', '') not in ('choice', 'true_false'))) then 'A quiz here has 20 questions or fewer, all of them choices or true and false, with no time limit and no code' end
$$;
-- Today's: due today, or opened today, or sent back today to do again
create function _picture_work(p_class uuid, p_student uuid) returns setof assignments language sql stable security definer set search_path = public as $$
  select a.* from assignments a left join submissions s on s.assignment = a.id and s.student = p_student, (select (now() at time zone _tz())::date as day) t
   where a.class = p_class and a.status = 'published' and _open_to(a, p_student) and _picture_no(a) is null and _work_state(a.id, p_student) not in ('excused')
     and (_due_for(a.id, p_student) is null or _due_for(a.id, p_student) >= now() or a.late_allowed)
     -- A made-up district's work was dated the day it was made, so all of it shows there
     and (exists (select 1 from organizations where id = current_org() and kind <> 'district')
       or (_due_for(a.id, p_student) at time zone _tz())::date = t.day or (coalesce(a.publish_at, a.created_at) at time zone _tz())::date = t.day or (s.redo and (s.returned_at at time zone _tz())::date = t.day))
   order by _due_for(a.id, p_student) nulls last, a.created_at, a.id limit 20
$$;
create function _picture_done(p_assignment uuid, p_student uuid) returns boolean language sql stable security definer set search_path = public as $$
  select coalesce((select s.state = 'submitted' or (not s.redo and _work_state(p_assignment, p_student) = 'graded') from submissions s where s.assignment = p_assignment and s.student = p_student), false)
$$;
-- Pictures only, with the teacher's words for each: no address in the store, so a token can't be used to ask for another file
create function _picture_pics(p_files jsonb) returns jsonb language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_strip_nulls(jsonb_build_object('id', f.id, 'words', f.words, 'url', f.sample_url)) order by e.o), '[]')
    from jsonb_array_elements(case when jsonb_typeof(p_files) = 'array' then p_files else '[]' end) with ordinality e(x, o) join learning_files f on f.id::text = e.x ->> 'id'
   where f.ext in ('png', 'jpg', 'jpeg', 'webp', 'gif') and f.student is null
$$;

create function public_picture_today(p_session text) returns jsonb language plpgsql security definer set search_path = public as $$
declare s picture_sessions := _picture_child(p_session); x picture_students;
begin
  if s.id is null then return _picture_over(); end if;
  select * into x from picture_students where class = s.class and student = s.student;
  return jsonb_strip_nulls(jsonb_build_object('allowed', true, 'ends_at', s.ends_at, 'shared', s.device is not null,
    'me', (select jsonb_build_object('icon', i.icon, 'en', i.en, 'es', i.es) from _picture_icons() i where i.key = x.icon),
    'name', case when _class_yes('lms_picture_names', false) then (select first_name from students where id = s.student) end,
    'photo', _class_yes('lms_picture_photo', false), 'voice', _class_yes('lms_picture_voice', false) and not coalesce(x.no_voice, false), 'seconds', 60,
    'made_up', demo_files_closed(),
    'items', (select coalesce(jsonb_agg(jsonb_strip_nulls(jsonb_build_object('id', w.id, 'title', w.title, 'words', left(_fs_text(w.instructions), 1000), 'quiz', w.kind = 'quiz', 'pictures', _picture_pics(w.files),
        'done', _picture_done(w.id, s.student), 'again', (select case when b.redo and b.state <> 'submitted' then true end from submissions b where b.assignment = w.id and b.student = s.student),
        'note', (select case when b.redo and b.state <> 'submitted' then left(b.returned_note, 500) end from submissions b where b.assignment = w.id and b.student = s.student))) order by w.o), '[]')
      from (select z.*, row_number() over () o from _picture_work(s.class, s.student) z) w)));
end $$;

-- One picture to show: a file of the class that is on a piece of today's work, or on a question of a quiz they have open
create function public_picture_file(p_session text, p_file uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare s picture_sessions := _picture_child(p_session); f learning_files; ref jsonb := jsonb_build_array(jsonb_build_object('id', p_file));
begin
  if s.id is null then return _picture_over(); end if;
  select * into f from learning_files where id = p_file and class = s.class and student is null and ext in ('png', 'jpg', 'jpeg', 'webp', 'gif');
  if f.id is null or not exists (select 1 from _picture_work(s.class, s.student) w where w.files @> ref
       or exists (select 1 from quiz_attempts t where t.assignment = w.id and t.student = s.student and t.paper @> jsonb_build_array(jsonb_build_object('files', ref)))) then
    return jsonb_build_object('allowed', false, 'reason', 'That picture isn''t part of today''s work.');
  end if;
  return jsonb_build_object('allowed', true, 'path', f.path, 'sha256', f.sha256, 'ext', f.ext);
end $$;

-- Something a child made: a photo of the page, a drawing or their voice. The first call only says where it goes. The picture-files
-- function has the key to the store: it puts the file there and then writes it down with _picture_file_in, which nobody else can
-- call. In the demo nothing is stored: one of our own made-up files is written down at once (0548).
create function _picture_put(p_session text, p_item uuid, p_kind text, p_ext text, p_sha256 text, p_bytes bigint, p_seconds int, p_there boolean) returns jsonb language plpgsql security definer set search_path = public as $$
declare s picture_sessions := _picture_child(p_session); a assignments; x text := lower(coalesce(p_ext, '')); at_ text; f learning_files; days int := greatest(1, least(180, coalesce((_setting('lms_picture_voice_days') #>> '{}')::numeric, 14)))::int; n int;
begin
  if s.id is null then return _picture_over(); end if;
  select * into a from _picture_work(s.class, s.student) w where w.id = p_item and w.kind = 'work';
  if a.id is null or _picture_done(a.id, s.student) then return jsonb_build_object('allowed', false, 'reason', 'That work isn''t open right now.'); end if;
  if coalesce(p_kind, '') not in ('photo', 'drawing', 'voice') or (p_kind = 'photo' and not _class_yes('lms_picture_photo', false))
     or (p_kind = 'voice' and (not _class_yes('lms_picture_voice', false) or coalesce((select no_voice from picture_students where class = s.class and student = s.student), false))) then
    return refuse('learning.picture.add', 'That isn''t turned on here.', coalesce(p_kind, '') || ', student ' || s.student);
  end if;
  if coalesce(p_sha256, '') !~ '^[0-9a-f]{64}$' or not (x = any (case p_kind when 'photo' then array['jpg'] when 'drawing' then array['png'] else array['wav', 'm4a'] end))
     or coalesce(p_bytes, 0) not between 1 and (case p_kind when 'voice' then 3 * 1048576 else 8 * 1048576 end) or (p_kind = 'voice' and coalesce(p_seconds, 0) not between 1 and 60) then
    return jsonb_build_object('allowed', false, 'reason', 'That didn''t work. Try again.');
  end if;
  at_ := concat_ws('/', current_org(), s.class, 'work', a.id, s.student, p_sha256 || '.' || x);
  select * into f from learning_files where path = at_ and class = s.class;
  if f.id is null then
    select count(*) into n from learning_files where assignment = a.id and student = s.student and not voice;
    if n >= 20 then return jsonb_build_object('allowed', false, 'reason', 'That is plenty for this one. Turn it in.'); end if;
    if demo_files_closed() and not exists (select 1 from made_up_files where sha256 = p_sha256) then return _demo_files_say(); end if;
    if not p_there and not demo_files_closed() then return jsonb_build_object('allowed', true, 'stored', false, 'path', at_); end if;
    insert into learning_files (class, assignment, student, name, ext, path, sha256, bytes, child_voice, delete_after)
      values (s.class, a.id, s.student, case p_kind when 'photo' then 'Photo.jpg' when 'drawing' then 'Drawing.png' else 'My voice.' || x end, x, at_, p_sha256, p_bytes, p_kind = 'voice', case when p_kind = 'voice' then now() + make_interval(days => days) end)
      returning * into f;
  end if;
  return jsonb_build_object('allowed', true, 'stored', true, 'id', f.id);
end $$;
create function public_picture_add(p_session text, p_item uuid, p_kind text, p_ext text, p_sha256 text, p_bytes bigint, p_seconds int default null) returns jsonb language sql security definer set search_path = public as $$
  select _picture_put(p_session, p_item, p_kind, p_ext, p_sha256, p_bytes, p_seconds, false)
$$;
create function _picture_file_in(p_session text, p_item uuid, p_kind text, p_ext text, p_sha256 text, p_bytes bigint, p_seconds int default null) returns jsonb language sql security definer set search_path = public as $$
  select _picture_put(p_session, p_item, p_kind, p_ext, p_sha256, p_bytes, p_seconds, true)
$$;

create function public_picture_turn_in(p_session text, p_item uuid, p_files uuid[]) returns jsonb language plpgsql security definer set search_path = public as $$
declare s picture_sessions := _picture_child(p_session); a assignments; b submissions; due timestamptz; fixing boolean; is_late boolean; f jsonb; rc text;
begin
  if s.id is null then return _picture_over(); end if;
  select * into a from _picture_work(s.class, s.student) w where w.id = p_item and w.kind = 'work';
  if a.id is null then return jsonb_build_object('allowed', false, 'reason', 'That work isn''t open right now.'); end if;
  -- The rows are locked in the order the ordinary door locks them
  perform _group_lock(a.id, s.student);
  select * into b from submissions where assignment = a.id and student = s.student for update;
  if _picture_done(a.id, s.student) then return jsonb_build_object('allowed', true, 'already', true); end if;
  f := _work_files((select jsonb_agg(jsonb_build_object('id', q)) from unnest(p_files) q), a.id, s.student);
  if f is null or jsonb_array_length(f) = 0 then return jsonb_build_object('allowed', false, 'reason', 'Make something first, then turn it in.'); end if;
  due := _due_for(a.id, s.student);
  fixing := coalesce(b.redo, false) and (due is null or due <= b.returned_at);
  is_late := case when fixing then b.late else due is not null and now() > due end;
  insert into submissions (assignment, student, files) values (a.id, s.student, f)
    on conflict (org_id, assignment, student) do update set files = f returning * into b;
  rc := encode(sha256(convert_to(b.id::text || coalesce(b.body, '') || b.files::text || b.links::text || now()::text, 'UTF8')), 'hex');
  update submissions set state = 'submitted', submitted_at = now(), late = is_late, late_at = case when fixing then late_at when is_late then now() end, said_at = null, said_by = null, attempt = attempt + 1, receipt = rc, updated_at = now() where id = b.id returning * into b;
  insert into submission_versions (submission, assignment, student, attempt, body, files, links, note, submitted_at, late, receipt)
    values (b.id, a.id, s.student, b.attempt, b.body, b.files, b.links, b.note, b.submitted_at, b.late, b.receipt);
  perform _publish('learning.work.submitted', jsonb_build_object('assignment', a.id, 'student', s.student, 'late', is_late), null);
  perform write_audit('learning.picture.turn_in', 'Allowed', format('student %s, work %s', s.student, a.id));
  return jsonb_build_object('allowed', true);
end $$;

-- A quiz a child taps through: the questions, with no key, and never a score back
create function public_picture_quiz(p_session text, p_item uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare s picture_sessions := _picture_child(p_session); a assignments; z quizzes; t quiz_attempts; used int;
begin
  if s.id is null then return _picture_over(); end if;
  select * into a from _picture_work(s.class, s.student) w where w.id = p_item and w.kind = 'quiz';
  if a.id is null then return jsonb_build_object('allowed', false, 'reason', 'That work isn''t open right now.'); end if;
  select * into z from quizzes where assignment = a.id for update;
  select * into t from quiz_attempts where assignment = a.id and student = s.student and submitted_at is null;
  if t.id is null then
    select count(*) into used from quiz_attempts where assignment = a.id and student = s.student;
    if used > 0 and (_picture_done(a.id, s.student) or used >= _tries_allowed(a.id, s.student)) then return jsonb_build_object('allowed', false, 'done', true, 'reason', 'You did this one.'); end if;
    insert into quiz_attempts (assignment, student, number, paper) values (a.id, s.student, used + 1,
      (select jsonb_agg(q || jsonb_build_object('salt', gen_random_uuid()) || case when z.shuffle_choices and q ->> 'kind' = 'choice' then jsonb_build_object('choices', _mixed(q -> 'choices')) else '{}'::jsonb end
                order by case when z.shuffle_questions then md5(n || ':' || gen_random_uuid()) end, n) from jsonb_array_elements(z.items) with ordinality e(q, n))) returning * into t;
    insert into submissions (assignment, student) values (a.id, s.student) on conflict (org_id, assignment, student) do nothing;
  end if;
  return jsonb_build_object('allowed', true, 'questions', (select jsonb_agg(jsonb_strip_nulls(jsonb_build_object('id', q ->> 'id', 'kind', q ->> 'kind', 'words', _fs_text(q ->> 'prompt'), 'pictures', _picture_pics(q -> 'files'),
      'choices', case when q ->> 'kind' = 'choice' then (select jsonb_agg(jsonb_build_object('id', c -> 'id', 'words', c ->> 'text') order by m) from jsonb_array_elements(_question_shown(q) -> 'choices') with ordinality y(c, m)) end)) order by n)
    from jsonb_array_elements(t.paper) with ordinality e(q, n)));
end $$;
create function public_picture_quiz_in(p_session text, p_item uuid, p_answers jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare s picture_sessions := _picture_child(p_session); t quiz_attempts; missing_ int;
begin
  if s.id is null then return _picture_over(); end if;
  if not exists (select 1 from _picture_work(s.class, s.student) w where w.id = p_item and w.kind = 'quiz') then return jsonb_build_object('allowed', false, 'reason', 'That work isn''t open right now.'); end if;
  select * into t from quiz_attempts where assignment = p_item and student = s.student and submitted_at is null for update;
  if t.id is null then return jsonb_build_object('allowed', _picture_done(p_item, s.student), 'already', true, 'reason', 'You did this one.'); end if;
  if jsonb_typeof(p_answers) is distinct from 'object' or length(p_answers::text) > 20000 then return jsonb_build_object('allowed', false, 'reason', 'That didn''t work. Try again.'); end if;
  select count(*) into missing_ from jsonb_array_elements(t.paper) q where not p_answers ? (q ->> 'id');
  if missing_ > 0 then return jsonb_build_object('allowed', false, 'reason', 'Answer each one, then turn it in.'); end if;
  update quiz_attempts set answers = _answers_in(t, p_answers) where id = t.id;
  perform _attempt_close(t.id, false);
  perform write_audit('learning.picture.turn_in', 'Allowed', format('student %s, quiz %s', s.student, p_item));
  return jsonb_build_object('allowed', true);
end $$;
-- Bye: with a session's word, that child is out. With a device's word, the class closes on that device (the Teachers button).
create function public_picture_bye(p_session text) returns jsonb language plpgsql security definer set search_path = public as $$
declare s picture_sessions := _picture_child(p_session); d picture_devices;
begin
  if s.id is not null then update picture_sessions set ended_at = now() where id = s.id; return jsonb_build_object('allowed', true); end if;
  d := _picture_device(p_session);
  if d.id is not null then
    perform _picture_close(d.class, 'Closed on the device', d.id);
    perform write_audit('learning.picture.device', 'Allowed', format('class %s closed on the device', d.class));
  end if;
  return jsonb_build_object('allowed', true);
end $$;

-- ===========================================================================
-- 6. A child's recording goes on its last day
-- ===========================================================================
-- Under a hold: the recording itself, or anything it was turned in with or marked on
create function _picture_held(f learning_files) returns boolean language sql stable security definer set search_path = public as $$
  select cardinality(_holds_on('learning_files', f.id::text, to_jsonb(f))) > 0
    or exists (select 1 from submissions s where s.assignment = f.assignment and s.student = f.student and cardinality(_holds_on('submissions', s.id::text, to_jsonb(s))) > 0)
    or exists (select 1 from submission_versions v where v.assignment = f.assignment and v.student = f.student and cardinality(_holds_on('submission_versions', v.id::text, to_jsonb(v))) > 0)
    or exists (select 1 from work_comments w where w.file = f.id and cardinality(_holds_on('work_comments', w.id::text, to_jsonb(w))) > 0)
    or exists (select 1 from work_marks w where w.file = f.id and cardinality(_holds_on('work_marks', w.id::text, to_jsonb(w))) > 0)
$$;
-- For the picture-files function: what is past its day in one district and not under a hold
create function _picture_recordings_due(p_org uuid) returns jsonb language plpgsql security definer set search_path = public as $$
begin
  perform set_config('k12.org', p_org::text, true);
  return (select coalesce(jsonb_agg(jsonb_build_object('id', f.id, 'path', f.path)), '[]') from (select * from learning_files l where child_voice and delete_after <= now() and not _picture_held(l) order by delete_after limit 200) f);
end $$;
-- The sound is gone from the store: take the row away too, and say so on the work it was turned in with
create function _picture_recording_gone(p_org uuid, p_file uuid) returns boolean language plpgsql security definer set search_path = public as $$
declare f learning_files; ref jsonb := jsonb_build_array(jsonb_build_object('id', p_file)); said text := format('A voice recording turned in here was deleted on %s, as the district set.', to_char(now() at time zone 'America/Chicago', 'FMMonth FMDD, YYYY'));
begin
  perform set_config('k12.org', p_org::text, true);
  select * into f from learning_files where id = p_file and child_voice and delete_after <= now();
  if f.id is null or _picture_held(f) then return false; end if;
  begin
    update work_comments set file = null, page = null, x = null, y = null where file = f.id;
    delete from work_marks where file = f.id;
    delete from learning_files where id = f.id;
    update submissions set files = (select coalesce(jsonb_agg(e.x order by e.o), '[]') from jsonb_array_elements(files) with ordinality e(x, o) where e.x ->> 'id' <> p_file::text), note = concat_ws(' ', note, said) where assignment = f.assignment and student = f.student and files @> ref;
    update submission_versions set files = (select coalesce(jsonb_agg(e.x order by e.o), '[]') from jsonb_array_elements(files) with ordinality e(x, o) where e.x ->> 'id' <> p_file::text), note = concat_ws(' ', note, said) where assignment = f.assignment and student = f.student and files @> ref;
  exception when raise_exception then
    perform write_audit('learning.picture.recording', 'Denied', format('file %s: %s', p_file, sqlerrm));
    return false;
  end;
  perform write_audit('learning.picture.recording', 'Allowed', format('file %s deleted, its last day was %s', p_file, f.delete_after::date));
  return true;
end $$;
-- Each hour, in each district (sweep_all_organizations): ask for the recordings past their day to be deleted, and let go of the
-- log of tries, devices and sessions after 30 days. The audit log keeps who signed in. A legal hold keeps the rows.
create function _picture_sweep() returns int language plpgsql security definer set search_path = public, extensions as $$
declare n int := (select count(*) from learning_files where child_voice and delete_after <= now()); t text;
begin
  if n > 0 then
    begin
      perform net.http_post(url := 'https://agdgpcvfdscmdfodtlsn.supabase.co/functions/v1/picture-files/sweep', body := jsonb_build_object('org', current_org()), headers := public._kick_headers(), timeout_milliseconds := 5000);
    exception when others then null; end;
  end if;
  foreach t in array array['delete from picture_sessions s where ends_at < now() - interval ''30 days'' and cardinality(_holds_on(''picture_sessions'', s.id::text, to_jsonb(s))) = 0',
                           'delete from picture_tries y where at < now() - interval ''30 days'' and cardinality(_holds_on(''picture_tries'', y.id::text, to_jsonb(y))) = 0',
                           'delete from picture_devices d where ends_at < now() - interval ''30 days'' and not exists (select 1 from picture_sessions s where s.device = d.id) and not exists (select 1 from picture_tries y where y.device = d.id) and cardinality(_holds_on(''picture_devices'', d.id::text, to_jsonb(d))) = 0'] loop
    begin execute t; exception when others then null; end;
  end loop;
  return n;
end $$;
select pg_temp.swap('sweep_all_organizations()', $x$'hiring', hiring_sweep()$x$, $x$'hiring', hiring_sweep(), 'picture_recordings', _picture_sweep()$x$);

-- ===========================================================================
-- 7. What the teacher does
-- ===========================================================================
-- The word for a refusal, one place: a teacher of the class, the district's switch, and the class turned on
create function _picture_teacher(p_class uuid, p_action text, p_open boolean default true) returns jsonb language plpgsql security definer set search_path = public as $$
begin
  if not _teaches(p_class) then return refuse(p_action, 'Only the class''s teachers set up its picture sign-in.', p_class::text); end if;
  if not _picture_on() then return jsonb_build_object('allowed', false, 'reason', 'Picture sign-in is not turned on in this district.'); end if;
  if p_open and not exists (select 1 from picture_classes where class = p_class and open) then return jsonb_build_object('allowed', false, 'reason', 'Turn it on for this class first.'); end if;
  return null;
end $$;
create function _picture_close(p_class uuid, p_why text, p_device uuid default null) returns int language plpgsql security definer set search_path = public as $$
declare n int;
begin
  update picture_sessions set ended_at = now() where class = p_class and ended_at is null and (p_device is null or device = p_device);
  update picture_devices set closed_at = now(), why = p_why where class = p_class and closed_at is null and ends_at > now() and (p_device is null or id = p_device);
  get diagnostics n = row_count; return n;
end $$;

create function save_picture_class(p_class uuid, p_open boolean default true, p_tap boolean default true, p_password boolean default false) returns jsonb language plpgsql security definer set search_path = public as $$
declare no_ jsonb := _picture_teacher(p_class, 'learning.picture.class', false); g text[]; n int; was picture_classes;
begin
  if no_ is not null then return no_; end if;
  select array_agg(_picture_grade(x)) into g from jsonb_array_elements_text(case when jsonb_typeof(_setting('lms_picture_grades')) = 'array' then _setting('lms_picture_grades') else '[]' end) x;
  if coalesce(p_open, false) and not exists (select 1 from class_enrollments e join students s on s.id = e.student where e.class = p_class and _enrolled(p_class, s.id) and _picture_grade(s.grade) = any (g)) then
    return jsonb_build_object('allowed', false, 'reason', 'Nobody in this class is in a grade the district chose for picture sign-in.');
  end if;
  select * into was from picture_classes where class = p_class;
  insert into picture_classes (class, open, tap, password, set_by) values (p_class, coalesce(p_open, false), coalesce(p_tap, true), coalesce(p_password, false), current_person_id())
    on conflict (org_id, class) do update set open = excluded.open, tap = excluded.tap, password = excluded.password, set_by = excluded.set_by, set_at = now();
  -- Turning the two pictures on, or anything off, signs out who came in the old way
  if not coalesce(p_open, false) then perform _picture_close(p_class, 'The class stopped using it');
  elsif was.id is not null and (was.tap and not coalesce(p_tap, true) or coalesce(p_password, false) and not was.password) then update picture_sessions set ended_at = now() where class = p_class and way = 'picture' and ended_at is null; end if;
  if coalesce(p_open, false) then n := _picture_fill(p_class); end if;
  perform write_audit('learning.picture.class', 'Allowed', format('class %s, open %s, tap %s, pictures %s', p_class, coalesce(p_open, false), coalesce(p_tap, true), coalesce(p_password, false)));
  return jsonb_build_object('allowed', true, 'added', coalesce(n, 0));
end $$;

-- A child's picture. When another child has it, the two trade.
create function set_child_picture(p_class uuid, p_student uuid, p_icon text) returns jsonb language plpgsql security definer set search_path = public as $$
declare no_ jsonb := _picture_teacher(p_class, 'learning.picture.icon'); x picture_students;
begin
  if no_ is not null then return no_; end if;
  if not exists (select 1 from _picture_icons() where key = p_icon) then return jsonb_build_object('allowed', false, 'reason', 'Choose a picture from the list.'); end if;
  perform 1 from picture_students where class = p_class order by id for update;
  select * into x from picture_students where class = p_class and student = p_student;
  if x.id is null then return jsonb_build_object('allowed', false, 'reason', 'That child has no picture in this class yet.'); end if;
  update picture_students set icon = case when id = x.id then p_icon else x.icon end, updated_at = now() where class = p_class and (id = x.id or icon = p_icon);
  update picture_sessions set ended_at = now() where class = p_class and ended_at is null and way = 'picture' and student in (select student from picture_students where class = p_class and icon in (p_icon, x.icon));
  return jsonb_build_object('allowed', true);
end $$;

-- A lost badge: one press makes a new one, and the old one opens nothing from that moment
create function new_picture_badge(p_class uuid, p_student uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare no_ jsonb := _picture_teacher(p_class, 'learning.picture.badge');
begin
  if no_ is not null then return no_; end if;
  if not _picture_may(p_class, p_student) then return jsonb_build_object('allowed', false, 'reason', 'This student can''t use a badge in this class.'); end if;
  perform _picture_fill(p_class), _picture_new_badge(p_class, p_student);
  perform write_audit('learning.picture.badge', 'Allowed', format('new badge, student %s, class %s', p_student, p_class));
  return jsonb_build_object('allowed', true);
end $$;
create function stop_picture_badge(p_class uuid, p_student uuid) returns jsonb language plpgsql security definer set search_path = public as $$
begin
  -- Stopping one is allowed even when the district has just turned everything off
  if not _teaches(p_class) then return refuse('learning.picture.badge', 'Only the class''s teachers stop a badge.', p_class::text); end if;
  update picture_badges set stopped_at = now(), stopped_by = current_person_id() where class = p_class and student = p_student and stopped_at is null;
  if not found then return jsonb_build_object('allowed', false, 'reason', 'No badge is working for this child.'); end if;
  update picture_sessions set ended_at = now() where class = p_class and student = p_student and ended_at is null and way = 'badge';
  perform write_audit('learning.picture.badge', 'Allowed', format('stopped, student %s, class %s', p_student, p_class));
  return jsonb_build_object('allowed', true);
end $$;

-- After six wrong tries, or when a child forgot: open the picture again, with two new pictures when the teacher says so
create function let_picture_try(p_class uuid, p_student uuid, p_new boolean default false) returns jsonb language plpgsql security definer set search_path = public as $$
declare no_ jsonb := _picture_teacher(p_class, 'learning.picture.open');
begin
  if no_ is not null then return no_; end if;
  update picture_students set wrong = 0, wrong_at = null, locked_at = null, password = case when coalesce(p_new, false) then _picture_new_password() else password end, updated_at = now() where class = p_class and student = p_student;
  if not found then return jsonb_build_object('allowed', false, 'reason', 'That child has no picture in this class yet.'); end if;
  perform write_audit('learning.picture.open', 'Allowed', format('student %s, class %s, new pictures %s', p_student, p_class, coalesce(p_new, false)));
  return jsonb_build_object('allowed', true);
end $$;

-- A student old enough for their own sign-in has no badge until the teacher gives one, and it can be taken back
create function give_picture_badge(p_class uuid, p_student uuid, p_give boolean default true) returns jsonb language plpgsql security definer set search_path = public as $$
declare no_ jsonb := _picture_teacher(p_class, 'learning.picture.older'); pic text; g text[];
begin
  if no_ is not null then return no_; end if;
  select array_agg(_picture_grade(x)) into g from jsonb_array_elements_text(case when jsonb_typeof(_setting('lms_picture_grades')) = 'array' then _setting('lms_picture_grades') else '[]' end) x;
  if not _enrolled(p_class, p_student) or not exists (select 1 from students where id = p_student and _picture_grade(grade) = any (g)) then
    return jsonb_build_object('allowed', false, 'reason', 'This student isn''t in this class, or not in a grade the district chose.'); end if;
  if coalesce(p_give, false) then
    select i.key into pic from _picture_icons() i where not exists (select 1 from picture_students x where x.class = p_class and x.icon = i.key) order by i.sort limit 1;
    if not exists (select 1 from picture_students where class = p_class and student = p_student) then
      if pic is null then return jsonb_build_object('allowed', false, 'reason', 'Every picture is in use in this class.'); end if;
      insert into picture_students (class, student, icon, older_ok) values (p_class, p_student, pic, true);
    else update picture_students set older_ok = true, updated_at = now() where class = p_class and student = p_student; end if;
    perform _picture_fill(p_class);
  else
    update picture_students set older_ok = false, updated_at = now() where class = p_class and student = p_student;
    update picture_badges set stopped_at = now(), stopped_by = current_person_id() where class = p_class and student = p_student and stopped_at is null and not _picture_may(p_class, p_student);
    update picture_sessions set ended_at = now() where class = p_class and student = p_student and ended_at is null;
  end if;
  perform write_audit('learning.picture.older', 'Allowed', format('student %s, class %s, given %s', p_student, p_class, coalesce(p_give, false)));
  return jsonb_build_object('allowed', true);
end $$;

create function set_child_voice(p_class uuid, p_student uuid, p_ok boolean) returns jsonb language plpgsql security definer set search_path = public as $$
declare no_ jsonb := _picture_teacher(p_class, 'learning.picture.voice');
begin
  if no_ is not null then return no_; end if;
  update picture_students set no_voice = not coalesce(p_ok, false), updated_at = now() where class = p_class and student = p_student;
  if not found then return jsonb_build_object('allowed', false, 'reason', 'That child has no picture in this class yet.'); end if;
  perform write_audit('learning.picture.voice', 'Allowed', format('student %s, class %s, may record %s', p_student, p_class, coalesce(p_ok, false)));
  return jsonb_build_object('allowed', true);
end $$;

-- Open the class on this device until closing time today. The website and the app sign the teacher out of it first, so the only
-- thing on it is this word, and the word opens nothing but the class's pictures.
create function open_picture_device(p_class uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare no_ jsonb := _picture_teacher(p_class, 'learning.picture.device'); shut text; t text;
begin
  if no_ is not null then return no_; end if;
  shut := _picture_shut((select campus from classes where id = p_class));
  if shut is not null then return jsonb_build_object('allowed', false, 'reason', shut); end if;
  if (select count(*) from picture_devices where class = p_class and closed_at is null and ends_at > now()) >= 40 then return jsonb_build_object('allowed', false, 'reason', 'This class is open on 40 devices. Close some first.'); end if;
  perform _picture_fill(p_class);
  t := _picture_token();
  insert into picture_devices (class, token_hash, opened_by, ends_at) values (p_class, _picture_hash('device', t), current_person_id(), _picture_closes());
  perform write_audit('learning.picture.device', 'Allowed', format('class %s opened on a device', p_class));
  return jsonb_build_object('allowed', true, 'device', t, 'ends_at', _picture_closes(), 'made_up', demo_files_closed());
end $$;
create function close_picture_devices(p_class uuid, p_device uuid default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare n int;
begin
  if not _teaches(p_class) then return refuse('learning.picture.device', 'Only the class''s teachers close its devices.', p_class::text); end if;
  n := _picture_close(p_class, 'Closed by the teacher', p_device);
  perform write_audit('learning.picture.device', 'Allowed', format('class %s, %s closed', p_class, n));
  return jsonb_build_object('allowed', true, 'closed', n);
end $$;

-- The badges to print or show: the picture, its word, the square code, and a first name only when the district shows names
create function picture_badge_sheet(p_class uuid, p_student uuid default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare no_ jsonb := _picture_teacher(p_class, 'learning.picture.print'); names boolean := _class_yes('lms_picture_names', false); b jsonb;
begin
  if no_ is not null then return no_; end if;
  perform _picture_fill(p_class);
  select jsonb_agg(jsonb_strip_nulls(jsonb_build_object('icon', i.icon, 'en', i.en, 'es', i.es, 'name', case when names then s.first_name end, 'code', _picture_code(_picture_open_secret(y.secret)))) order by i.sort) into b
    from picture_badges y join picture_students x on x.class = y.class and x.student = y.student join _picture_icons() i on i.key = x.icon join students s on s.id = y.student
   where y.class = p_class and y.stopped_at is null and (p_student is null or y.student = p_student) and _picture_may(y.class, y.student);
  if b is null then return jsonb_build_object('allowed', false, 'reason', 'There is no working badge to print. Make a new one first.'); end if;
  perform write_audit('learning.picture.print', 'Allowed', concat_ws(', ', 'class ' || p_class, 'student ' || p_student));
  return jsonb_build_object('allowed', true, 'title', case when p_student is null then 'Class badges' else 'Class badge' end, 'made_at', now(),
    'blocks', jsonb_build_array(jsonb_build_object('k', 'note', 'x', 'A badge opens this class''s work for today, and nothing else. Treat it like a key. If one is lost, press New badge and the old one stops working.'), jsonb_build_object('k', 'badges', 'x', b)),
    'foot', case when names then null else 'No names are printed. The class list on the Picture sign-in page says whose picture is whose.' end);
end $$;

-- ===========================================================================
-- 8. The teacher's page (0450), drawn by the website and the iPhone
-- ===========================================================================
create function learning_picture_sign_in_screen(p_args jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); teach boolean := has_capability(me, 'learning.class.teach'); lead boolean := has_capability(me, 'learning.campus.view'); office boolean := has_capability(me, 'learning.content.manage');
        cls uuid; opts jsonb; k picture_classes; s jsonb := '[]'; a jsonb := '[]'; tiles jsonb := '[]'; g text[]; shut text; icons jsonb; yesno constant jsonb := '[{"value":"true","label":"Yes"},{"value":"false","label":"No"}]';
        voice boolean := _class_yes('lms_picture_voice', false); kids jsonb; older jsonb; n int := 0; form jsonb; note_ text; work jsonb; r record; tz text := _tz();
begin
  if me is null or not (teach or lead or office) then return null; end if;
  if teach then
    select jsonb_agg(jsonb_build_object('value', c.id, 'label', c.name) order by c.name), coalesce((array_agg(c.id order by c.name) filter (where c.id::text = p_args ->> 'ref'))[1],
        (array_agg(c.id order by (select p.open from picture_classes p where p.class = c.id) desc nulls last, c.name))[1]) into opts, cls
      from classes c where c.id in (select _classes_of(me)) and c.status = 'active' and _teaches(c.id);
    if p_args ->> 'ref' is not null and cls::text is distinct from p_args ->> 'ref' then return null; end if;
  end if;
  if not _picture_on() then
    return jsonb_build_object('intro', 'Young children sign in to their class with a badge or a picture, with no email and no password.', 'actions', '[]'::jsonb,
      'sections', jsonb_build_array(_gc_sec('Not turned on', '[]', null, jsonb_build_object('text', 'Your district has not turned this on. Its counsel decides first, because these children are under 13. The curriculum office turns it on in Settings, and writes down who at counsel agreed.'))));
  end if;
  select array_agg(_picture_grade(x)) into g from jsonb_array_elements_text(case when jsonb_typeof(_setting('lms_picture_grades')) = 'array' then _setting('lms_picture_grades') else '[]' end) x;
  if cls is not null then
    select * into k from picture_classes where class = cls;
    if k.open then perform _picture_fill(cls); end if;
    shut := _picture_shut((select campus from classes where id = cls));
    form := jsonb_build_array(
      _gc_f('p_tap', 'Can children tap their picture on a class device?', 'choice', true, coalesce(k.tap, true)::text, jsonb_build_object('as', 'bool', 'options', yesno, 'help', 'You open the class on the device first. Badges work either way.')),
      _gc_f('p_password', 'Ask for two secret pictures after they tap?', 'choice', true, coalesce(k.password, false)::text, jsonb_build_object('as', 'bool', 'options', yesno, 'help', 'Each child gets two pictures to remember, and you can see them here. It keeps children from opening each other''s work.')));
    if not coalesce(k.open, false) then
      n := (select count(*) from class_enrollments e join students st on st.id = e.student where e.class = cls and _enrolled(cls, st.id) and _picture_grade(st.grade) = any (g));
      s := s || jsonb_build_array(_gc_sec('This class', '[]', null, jsonb_build_object('text', case when n = 0 then 'Nobody in this class is in a grade the district chose for picture sign-in.' else 'This class doesn''t use picture sign-in yet. When you turn it on, each child gets a picture and a badge to print.' end)
          || case when n > 0 then jsonb_build_object('actions', jsonb_build_array(_gc_a('on', 'Use it in this class', 'save_picture_class', jsonb_build_object('p_class', cls, 'p_open', true), form, '{"style":"primary","done":"It is on. Print the badges, or open the class on a device."}'))) else '{}'::jsonb end));
    else
      a := jsonb_build_array(
        _gc_a('open', 'Open the class on this device', 'open_picture_device', jsonb_build_object('p_class', cls), '[]', jsonb_strip_nulls(jsonb_build_object('kind', 'picture_open', 'style', 'primary', 'disabled', shut, 'submit', 'Open it here',
          'confirm', 'You are signed out on this device, and it shows only the children''s pictures until the school day closes. Use it on a device children share.'))),
        _gc_a('print', 'Print the badges', 'picture_badge_sheet', jsonb_build_object('p_class', cls), '[]', '{"kind":"print"}'),
        _gc_a('how', 'Change how it works', 'save_picture_class', jsonb_build_object('p_class', cls, 'p_open', true), form, '{"done":"Saved."}'),
        _gc_a('off', 'Stop using it', 'save_picture_class', jsonb_build_object('p_class', cls, 'p_open', false, 'p_tap', k.tap, 'p_password', k.password), '[]', '{"style":"destructive","confirm":"Every child is signed out and every device closes. Badges stop working until you turn it on again.","done":"It is off for this class."}'));
      select jsonb_agg(jsonb_build_object('value', i.key, 'label', i.icon || ' ' || i.en) order by i.sort) into icons from _picture_icons() i;
      with w as materialized (select st.id, st.first_name, st.last_name, x.icon, x.password, x.no_voice, x.locked_at, x.older_ok, i.icon pic, i.en, i.sort, b.id badge, b.used_at,
              (select count(*) from _picture_work(cls, st.id)) work, (select count(*) from _picture_work(cls, st.id) q where _picture_done(q.id, st.id)) done
            from class_enrollments e join students st on st.id = e.student join picture_students x on x.class = cls and x.student = st.id join _picture_icons() i on i.key = x.icon
              left join picture_badges b on b.class = cls and b.student = st.id and b.stopped_at is null
           where e.class = cls and _picture_may(cls, st.id))
      select jsonb_agg(_gc_row(jsonb_build_object('id', w.id, 'title', w.pic || ' ' || w.first_name || ' ' || w.last_name,
          'detail', concat_ws(' · ', w.en, case when w.badge is null then 'No badge is working' when w.used_at is not null then 'Badge used ' || to_char(w.used_at at time zone tz, 'FMMon FMDD, FMHH12:MI am') end, case when w.no_voice then 'No voice recordings' end),
          'value', case when w.work > 0 then format('%s of %s in', w.done, w.work) end,
          'status', case when w.locked_at is not null then 'Needs you' when w.work > 0 and w.done = w.work then 'All in' end, 'tone', case when w.locked_at is not null then 'bad' when w.work > 0 and w.done = w.work then 'ok' end,
          'facts', case when k.password and w.password is not null then jsonb_build_array(jsonb_build_array('Their two pictures', (select string_agg(z.icon || ' ' || z.en, ' · ' order by z.sort) from _picture_words() z where z.key = any (string_to_array(_picture_open_secret(w.password), ' '))))) end,
          'actions', case when w.locked_at is not null then jsonb_build_array(_gc_a('try', 'Let them try again', 'let_picture_try', jsonb_build_object('p_class', cls, 'p_student', w.id), '[]', '{"style":"primary","done":"They can tap their picture again."}')) else '[]'::jsonb end
            || case when w.badge is not null then jsonb_build_array(_gc_a('show', 'Show the badge', 'picture_badge_sheet', jsonb_build_object('p_class', cls, 'p_student', w.id), '[]', '{"kind":"print"}')) else '[]'::jsonb end
            || jsonb_build_array(_gc_a('new', 'New badge', 'new_picture_badge', jsonb_build_object('p_class', cls, 'p_student', w.id), '[]', '{"done":"The new badge is ready. The old one stopped working."}'),
                 _gc_a('icon', 'Change the picture', 'set_child_picture', jsonb_build_object('p_class', cls, 'p_student', w.id), jsonb_build_array(_gc_f('p_icon', 'Picture', 'choice', true, w.icon, jsonb_build_object('options', icons, 'help', 'If another child has it, the two trade. A picture that changed means a badge to print again.'))), '{"done":"Changed."}'))
            || case when k.password then jsonb_build_array(_gc_a('two', 'Give two new pictures', 'let_picture_try', jsonb_build_object('p_class', cls, 'p_student', w.id, 'p_new', true), '[]', '{"done":"They have two new pictures. Show them which."}')) else '[]'::jsonb end
            || case when voice then jsonb_build_array(_gc_a('voice', case when w.no_voice then 'Allow voice recordings' else 'No voice recordings' end, 'set_child_voice', jsonb_build_object('p_class', cls, 'p_student', w.id, 'p_ok', w.no_voice), '[]', '{"done":"Saved."}')) else '[]'::jsonb end
            || case when w.badge is not null then jsonb_build_array(_gc_a('stop', 'Stop the badge', 'stop_picture_badge', jsonb_build_object('p_class', cls, 'p_student', w.id), '[]', '{"style":"destructive","confirm":"This badge stops working now. You can make a new one when you want.","done":"The badge stopped working."}')) else '[]'::jsonb end
            || case when w.older_ok then jsonb_build_array(_gc_a('back', 'Take it back', 'give_picture_badge', jsonb_build_object('p_class', cls, 'p_student', w.id, 'p_give', false), '[]', '{"done":"Taken back. They use their own sign-in."}')) else '[]'::jsonb end)) order by w.sort), count(*) into kids, n from w;
      s := s || jsonb_build_array(_gc_sec('Children', kids, 'Nobody here can use it. It is for the grades the district chose.', jsonb_build_object('footer', case when _class_yes('lms_picture_names', false) then 'Badges and class devices show a first name with the picture.' else 'Badges and class devices show no names, so keep this list.' end)));
      -- Students old enough for a sign-in of their own have no badge until the teacher says so
      select jsonb_agg(_gc_row(jsonb_build_object('id', 'older' || st.id, 'title', st.first_name || ' ' || st.last_name, 'detail', 'Has a sign-in of their own', 'actions', jsonb_build_array(_gc_a('give', 'Give a badge too', 'give_picture_badge', jsonb_build_object('p_class', cls, 'p_student', st.id), '[]', '{"done":"They have a picture and a badge now."}')))) order by st.last_name, st.first_name) into older
        from class_enrollments e join students st on st.id = e.student where e.class = cls and _enrolled(cls, st.id) and _picture_grade(st.grade) = any (g) and _student_old_enough(st.birth_date) and not _picture_may(cls, st.id);
      if older is not null then s := s || jsonb_build_array(_gc_sec('Old enough for their own sign-in', older)); end if;
      -- Today's work, and why something is not there
      select jsonb_agg(_gc_row(jsonb_build_object('id', z.id, 'title', z.title, 'detail', case when z.no_ is not null then z.no_ || ', so it isn''t in the picture view' when z.kind = 'quiz' then 'Quiz' end, 'value', case when z.no_ is null then format('%s of %s in', z.done, z.for_) end,
          'open', jsonb_build_object('screen', case when z.kind = 'quiz' then 'Quizzes' else 'Grade work' end, 'ref', z.id || case when z.kind = 'quiz' then '' else coalesce('/' || z.first_, '') end))) order by z.no_ nulls first, z.created_at) into work
        from (select q.*, _picture_no(q) no_, (select count(*) from picture_students x where x.class = cls and _picture_may(cls, x.student) and _picture_done(q.id, x.student)) done, (select count(*) from picture_students x where x.class = cls and _picture_may(cls, x.student) and _assigned(q, x.student)) for_,
                  -- Opens on a child who turned something in, or the first one it was given to
                  (select x.student from picture_students x where x.class = cls and _picture_may(cls, x.student) and _assigned(q, x.student) order by _picture_done(q.id, x.student) desc, x.student limit 1) first_
                from assignments q where q.class = cls and q.status = 'published' and _visible(q) and (exists (select 1 from organizations where id = current_org() and kind <> 'district') or (q.due_at at time zone tz)::date = (now() at time zone tz)::date or (coalesce(q.publish_at, q.created_at) at time zone tz)::date = (now() at time zone tz)::date) limit 40) z;
      s := s || jsonb_build_array(_gc_sec('Today''s work', work, 'Nothing is due or opens today. Children see work on the day it opens and the day it is due.'));
      s := s || jsonb_build_array(_gc_sec('Devices open now', (select jsonb_agg(_gc_row(jsonb_build_object('id', d.id, 'title', 'Opened ' || to_char(d.opened_at at time zone tz, 'FMHH12:MI am'), 'detail', concat_ws(' · ', 'By ' || p.full_name, 'Closes ' || case when _picture_clock('lms_picture_until') = '24:00' then 'at midnight' else to_char(d.ends_at at time zone tz, 'FMHH12:MI am') end, (select 'In use' from picture_sessions x where x.device = d.id and x.ended_at is null and x.ends_at > now() limit 1)),
          'actions', jsonb_build_array(_gc_a('close', 'Close it', 'close_picture_devices', jsonb_build_object('p_class', cls, 'p_device', d.id), '[]', '{"done":"Closed."}')))) order by d.opened_at) from picture_devices d left join people p on p.id = d.opened_by where d.class = cls and d.closed_at is null and d.ends_at > now()), 'No device has this class open.'));
      select jsonb_agg(_gc_row(jsonb_build_object('id', y.id, 'title', y.why, 'detail', concat_ws(' · ', to_char(y.at at time zone tz, 'FMMon FMDD, FMHH12:MI am'), (select st.first_name || '''s ' || case y.kind when 'badge' then 'badge' else 'picture' end from students st where st.id = y.student), case when y.device is null then 'Not on a class device' end))) order by y.at desc) into work
        from (select * from picture_tries t where t.class = cls and t.at > now() - interval '7 days' order by t.at desc limit 25) y;
      if work is not null then s := s || jsonb_build_array(_gc_sec('Tries that did not work, last 7 days', work, null, '{"footer":"None of these opened anything."}')); end if;
      tiles := jsonb_build_array(_gc_tile('Children', coalesce(n, 0)::text), _gc_tile('Need you', (select count(*) from picture_students x where x.class = cls and x.locked_at is not null and _picture_may(cls, x.student))::text, case when exists (select 1 from picture_students x where x.class = cls and x.locked_at is not null and _picture_may(cls, x.student)) then 'bad' else 'ok' end));
      note_ := coalesce(shut, case when _picture_clock('lms_picture_until') = '24:00' then 'Open all day today.' else format('Open until %s today.', to_char(_picture_closes() at time zone tz, 'FMHH12:MI am')) end);
    end if;
  end if;
  if lead or office then
    s := s || jsonb_build_array(_gc_sec('By campus', (select jsonb_agg(_gc_row(jsonb_build_object('id', z.id, 'title', z.name, 'value', z.classes::text, 'detail', concat_ws(' · ', _n_words(z.classes, 'class uses it', 'classes use it'), _n_words(z.kids, 'child', 'children'), _n_words(nullif(z.tries, 0), 'try that did not work this week', 'tries that did not work this week')))) order by z.name)
        from (select r2.id, r2.name, count(*)::int classes, sum((select count(*) from picture_students x where x.class = c.id and _picture_may(c.id, x.student)))::int kids, sum((select count(*) from picture_tries t where t.class = c.id and t.at > now() - interval '7 days'))::int tries
                from picture_classes p join classes c on c.id = p.class and c.status = 'active' join records r2 on r2.id = c.campus where p.open and (office or c.campus = any (campus_scope(me))) group by r2.id, r2.name) z), 'No class uses it yet.'));
    perform write_audit('learning.picture.view', 'Allowed', 'counts by campus');
  end if;
  return jsonb_strip_nulls(jsonb_build_object('intro', 'Young children sign in to this class with a badge or a picture, with no email and no password. They see today''s class work and nothing else.', 'note', note_,
      'pick', case when jsonb_array_length(coalesce(opts, '[]')) > 0 then jsonb_build_object('label', 'Class', 'ref', cls, 'options', opts) end)) || jsonb_build_object('tiles', tiles, 'sections', s, 'actions', a);
end $$;
select _register_provider('screen', 'learning.picture_sign_in', 'learning', 'learning_picture_sign_in_screen(jsonb)', 'learning/Picture sign-in');
insert into app_menu_screens (stack, screen, needs) values
  ('learning', 'Picture sign-in', array['cap:learning.class.teach', 'cap:learning.campus.view', 'cap:learning.content.manage']::text[]);
select _register_app_screen('learning', 'Picture sign-in', 'Teaching and Learning', 'Picture sign-in', 'person.crop.square.badge.camera', '_app_menu_may(text,text)', 23);

-- ===========================================================================
-- 9. Who may call what
-- ===========================================================================
do $do$ declare f text; begin
  for f in select p.oid::regprocedure::text from pg_proc p where p.pronamespace = 'public'::regnamespace and (p.proname like '\_picture\_%' or p.proname = 'learning_picture_sign_in_screen') loop
    execute format('revoke all on function %s from public, anon, authenticated', f); end loop;
  for f in select p.oid::regprocedure::text from pg_proc p where p.pronamespace = 'public'::regnamespace and p.proname in ('save_picture_class', 'set_child_picture', 'new_picture_badge', 'stop_picture_badge', 'let_picture_try', 'give_picture_badge', 'set_child_voice',
             'open_picture_device', 'close_picture_devices', 'picture_badge_sheet') loop
    execute format('revoke all on function %s from public, anon', f); execute format('grant execute on function %s to authenticated', f); end loop;
  -- A child has no sign-in, so these are open to anyone who holds a badge, a device's word or a session's word. Nothing else is.
  for f in select p.oid::regprocedure::text from pg_proc p where p.pronamespace = 'public'::regnamespace and p.proname like 'public\_picture\_%' loop
    execute format('revoke all on function %s from public', f); execute format('grant execute on function %s to anon, authenticated', f); end loop;
  if exists (select 1 from pg_roles where rolname = 'service_role') then
    grant execute on function _picture_file_in(text, uuid, text, text, text, bigint, int), _picture_recordings_due(uuid), _picture_recording_gone(uuid, uuid) to service_role;
  end if;
end $do$;
-- Three made-up papers for the demo: a child's drawing, a tune in place of a voice, and a teacher's picture (0548)
insert into made_up_files (sha256, file) values
  ('5b8a4ead9c62eabb7c63a2a0b5ff9accd9ef2741ebce4714bcfd3bd676c8c1d5', 'class-child-drawing.png'),
  ('94f84ef423bc241aa6a43510cacefd97e1844f049ff48c812106a53f5a7ba622', 'class-child-tune.wav'),
  ('fdad107626c97877acf7dd6c116628fe82d960e295a293e589072e4375c24fff', 'class-five-apples.png')
on conflict do nothing;
select _hand_functions_to_app();
