-- Live class, videos on a page, locked-down tests and checks for copying: each is a connection to something the district already
-- pays for, never a version of our own (2026-12-24). Work order: docs/work-orders/2026-12-24-outside-tools.md
--
-- 1. A teacher puts a video meeting on the class for a time, or for every week. Students see Join from ten minutes before until it ends.
--    The address is a key to the room: it is handed out only on that press, never listed, never written to the log, and never put in
--    a notice or an email. Families see when the class meets, and not the address. K12 Stack doesn't note who joined and records nothing.
-- 2. A video from a service the district switched on plays inside a page once someone presses Play. The check for captions (0682) asks
--    about videos on other sites too.
-- 3. A test can open in a locked-down testing tool, and work can go to a copying checker, both by LTI (0694). A copying check can never
--    send a score, so it can't change a grade.

create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text, p_times int default 1) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> p_times then raise exception 'live class: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;

-- ===========================================================================
-- 1. A video meeting on a class
-- ===========================================================================
-- Which service an address belongs to, by its host, or null
create function _meeting_service(p_url text) returns text language sql immutable set search_path = public as $$
  select case when p_url ~* '^https://([a-z0-9-]+\.)*(zoom\.us|zoomgov\.com)/(j|my|s|w)/[^\s/]' then 'zoom'
              when p_url ~* '^https://meet\.google\.com/(lookup/)?[a-z0-9-]{6,}(\?\S*)?$' then 'google_meet'
              when p_url ~* '^https://(teams\.microsoft\.com|teams\.live\.com|teams\.cloud\.microsoft|gov\.teams\.microsoft\.us)/(l/meetup-join|meet|meetup-join)/\S+$' then 'teams' end
$$;
create table class_meetings (
  id         uuid primary key default gen_random_uuid(),
  class      uuid not null references classes(id),
  title      text not null check (length(trim(title)) between 1 and 200),
  service    text not null check (service in ('zoom', 'google_meet', 'teams')),
  url        text not null check (length(url) <= 1000 and _meeting_service(url) = service),
  starts_at  timestamptz not null,                                                -- the first time
  minutes    int not null check (minutes between 5 and 480),
  weekly     boolean not null default false,
  until      date,                                                                -- the last day it may meet, for every week
  made_by    uuid not null references people(id),
  made_at    timestamptz not null default now(),
  stopped_at timestamptz
);
select _org_table('class_meetings');
create index on class_meetings (class) where stopped_at is null;
comment on column class_meetings.url is 'A key to the room. Only join_class_meeting and the teacher''s own form read it.';

-- The meeting going on now, or the next one. A weekly class keeps its hour when the clocks change and skips days the school calendar closes.
create function _meeting_next(m class_meetings) returns table (starts timestamptz, ends timestamptz) language plpgsql stable security definer set search_path = public as $$
declare tz text := _tz(); first_ timestamp := m.starts_at at time zone tz; k int; d timestamp; kind_ text; camp uuid := (select campus from classes where id = m.class);
begin
  if m.stopped_at is not null then return; end if;
  if not m.weekly then
    if m.starts_at + make_interval(mins => m.minutes) > now() then return query select m.starts_at, m.starts_at + make_interval(mins => m.minutes); end if;
    return;
  end if;
  k := greatest(0, floor(extract(epoch from (now() at time zone tz) - first_ - make_interval(mins => m.minutes)) / 604800)::int);
  for i in 0..30 loop
    d := first_ + make_interval(days => 7 * (k + i));
    exit when m.until is not null and d::date > m.until;
    continue when (d at time zone tz) + make_interval(mins => m.minutes) <= now();
    kind_ := calendar_day_kind(d::date, camp);
    continue when kind_ is not null and kind_ <> 'instruction';
    return query select d at time zone tz, (d at time zone tz) + make_interval(mins => m.minutes); return;
  end loop;
end $$;

create function save_class_meeting(p_class uuid, p_title text, p_url text, p_day date, p_time time, p_minutes int default 45, p_weekly boolean default false, p_until date default null, p_id uuid default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); u text := trim(coalesce(p_url, '')); sv text := _meeting_service(trim(coalesce(p_url, ''))); off text := _outside_off('live_class'); at_ timestamptz; i uuid; was class_meetings;
begin
  if not _teaches(p_class) then return refuse('learning.meeting.save', 'Only the class''s teachers set up its live class.', p_class::text); end if;
  if off is not null then return jsonb_build_object('allowed', false, 'reason', off); end if;
  if p_id is not null then
    select * into was from class_meetings where id = p_id and class = p_class and stopped_at is null;
    if was.id is null then return jsonb_build_object('allowed', false, 'reason', 'That meeting isn''t on this class.'); end if;
    if u = '' then u := was.url; sv := was.service; end if;                      -- left empty: the address it has
  end if;
  if sv is null then return jsonb_build_object('allowed', false, 'reason', 'Paste the meeting''s own address from Zoom, Google Meet or Microsoft Teams. It starts with https://.'); end if;
  if not sv = any (_outside_on('live_class')) then return jsonb_build_object('allowed', false, 'reason', format('Your district hasn''t switched on %s for live class.', _outside_name(sv))); end if;
  if coalesce(trim(p_title), '') = '' then return jsonb_build_object('allowed', false, 'reason', 'Give it a title.'); end if;
  if p_day is null or p_time is null then return jsonb_build_object('allowed', false, 'reason', 'Choose the day and the time.'); end if;
  if coalesce(p_minutes, 0) not between 5 and 480 then return jsonb_build_object('allowed', false, 'reason', 'A meeting is 5 minutes to 8 hours long.'); end if;
  if coalesce(p_weekly, false) and p_until < p_day then return jsonb_build_object('allowed', false, 'reason', 'The last day is before the first one.'); end if;
  at_ := (p_day + p_time) at time zone _tz();
  if p_id is null and at_ + make_interval(mins => p_minutes) <= now() then return jsonb_build_object('allowed', false, 'reason', 'That time has passed.'); end if;
  if p_id is null then
    if (select count(*) from class_meetings where class = p_class and stopped_at is null) >= 40 then return jsonb_build_object('allowed', false, 'reason', 'This class has 40 meetings. Stop the old ones first.'); end if;
    insert into class_meetings (class, title, service, url, starts_at, minutes, weekly, until, made_by) values (p_class, left(trim(p_title), 200), sv, u, at_, p_minutes, coalesce(p_weekly, false), case when p_weekly then p_until end, me) returning id into i;
  else
    update class_meetings set title = left(trim(p_title), 200), service = sv, url = u, starts_at = at_, minutes = p_minutes, weekly = coalesce(p_weekly, false), until = case when p_weekly then p_until end where id = p_id returning id into i;
  end if;
  perform write_audit('learning.meeting.save', 'Allowed', format('%s on %s', i, sv));      -- never the address
  return jsonb_build_object('allowed', true, 'id', i);
end $$;
create function stop_class_meeting(p_id uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare m class_meetings;
begin
  select * into m from class_meetings where id = p_id;
  if m.id is null or not _teaches(m.class) then return refuse('learning.meeting.save', 'Only the class''s teachers set up its live class.', p_id::text); end if;
  update class_meetings set stopped_at = coalesce(stopped_at, now()) where id = p_id;
  perform write_audit('learning.meeting.save', 'Allowed', format('%s stopped', p_id));
  return jsonb_build_object('allowed', true);
end $$;

-- Ten minutes before, until it ends. A teacher any time.
create function _meeting_why(m class_meetings, p_teacher boolean) returns text language plpgsql stable security definer set search_path = public as $$
declare n record; off text := _outside_off('live_class');
begin
  if off is not null then return case when p_teacher or off = 'Not connected in this demo.' then off else 'Your district hasn''t connected this.' end; end if;
  if not m.service = any (_outside_on('live_class')) then return format('Your district has switched off %s.', _outside_name(m.service)); end if;
  select * into n from _meeting_next(m);
  if m.stopped_at is not null or n.starts is null then return 'This meeting is over.'; end if;
  if not p_teacher and now() < n.starts - interval '10 minutes' then return format('You can join from %s.', to_char((n.starts - interval '10 minutes') at time zone _tz(), 'FMHH12:MI AM')); end if;
  return null;
end $$;
create function join_class_meeting(p_id uuid) returns jsonb language plpgsql security definer set search_path = public as $$
declare m class_meetings; teach boolean; why text;
begin
  select * into m from class_meetings where id = p_id;
  teach := m.id is not null and _teaches(m.class);
  if m.id is null or not (teach or (current_student_id() is not null and _enrolled(m.class, current_student_id()) and exists (select 1 from classes where id = m.class and status = 'active'))) then
    return refuse('learning.meeting.join', 'Only the class''s teachers and students join its live class.', p_id::text); end if;
  why := _meeting_why(m, teach);
  if why is not null then return jsonb_build_object('allowed', false, 'reason', why); end if;
  return jsonb_build_object('allowed', true, 'url', m.url, 'away', true);        -- opens in the service's own app or page
end $$;

create function _meeting_line(m class_meetings) returns text language sql stable security definer set search_path = public as $$
  select format('%s, %s.', _fs_time(n.starts), _n_words(m.minutes::bigint, 'minute', 'minutes')) || case when m.weekly then ' Every week' || coalesce(' until ' || _fs_date(m.until), '') || '.' else '' end from _meeting_next(m) n
$$;
-- Live class stands beside the tools on the class page. A family reads when it is, with no way in.
create or replace function _doors(p_viewer text, p_class uuid, p_student uuid, p_assignment uuid default null, p_item uuid default null) returns jsonb language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(j order by o, at), '[]') from (
    select 1 o, n.starts at, jsonb_strip_nulls(jsonb_build_object('id', m.id, 'title', m.title, 'meeting', true, 'line', _meeting_line(m), 'label', case when p_viewer <> 'family' then 'Join' end, 'call', case when p_viewer <> 'family' then 'join_class_meeting' end,
        'args', case when p_viewer <> 'family' then jsonb_build_object('p_id', m.id) end, 'why', case when p_viewer <> 'family' then _meeting_why(m, p_viewer = 'teacher') end)) j
      from class_meetings m cross join lateral _meeting_next(m) n where p_viewer in ('teacher', 'student', 'family') and p_assignment is null and p_item is null and m.class = p_class and m.stopped_at is null and n.starts < now() + interval '14 days'
    union all
    select 2, l.created_at, _lti_door(l, t, p_student) from lti_links l join lti_tools t on t.id = l.tool
     where p_viewer in ('teacher', 'student') and l.class = p_class and l.status = 'active' and l.assignment is not distinct from p_assignment and l.item is not distinct from p_item and (p_student is null or t.student_launch)) z
$$;
select pg_temp.swap('_fs_class_page(jsonb,jsonb)', $x$_gc_sec('Outside K12 Stack', _fs_doors(d -> 'doors'))$x$, $x$_gc_sec('Live class and tools', _fs_doors(d -> 'doors'))$x$);
-- A class whose page isn't shared with families keeps its meetings to itself too
select pg_temp.swap('family_class_page(uuid,uuid)', $x$jsonb_build_object('page_shared', false)$x$, $x$jsonb_build_object('page_shared', false, 'doors', '[]'::jsonb)$x$);
-- An update goes out in notices, so the address of a meeting doesn't go in one, once there is a better place for it
select pg_temp.swap('post_class_update(uuid[],text,jsonb,jsonb,boolean)', $x$  if l is null then return$x$, $x$  if _outside_off('live_class') is null and (exists (select 1 from regexp_matches(p_body, 'https://[^\s)>\]]+', 'gi') m where _meeting_service(m[1]) is not null) or exists (select 1 from jsonb_array_elements(coalesce(l, '[]')) y where _meeting_service(y ->> 'url') is not null)) then
    return jsonb_build_object('allowed', false, 'reason', 'That is the address of a video meeting. Put it in Live class instead: students get Join when it starts, and the address stays out of notices and email.'); end if;
  if l is null then return$x$);

create function _meeting_fields(m class_meetings) returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_array(_gc_f('p_title', 'What to call it', 'text', true, coalesce(m.title, 'Live class')),
    _gc_f('p_url', 'The meeting''s address', 'url', m.id is null, null, jsonb_build_object('help', case when m.id is null then 'From Zoom, Google Meet or Microsoft Teams. Students don''t see it. They get a Join button.' else 'Leave it empty to keep the one it has.' end, 'blank', 'omit')),
    _gc_f('p_day', 'Day', 'date', true, coalesce(((select starts from _meeting_next(m)) at time zone _tz())::date, _lti_today())::text), _gc_f('p_time', 'Starts at', 'time', true, to_char(coalesce(m.starts_at at time zone _tz(), timestamp '2026-01-01 10:00'), 'HH24:MI')),
    _gc_f('p_minutes', 'How many minutes', 'number', true, coalesce(m.minutes, 45)::text, '{"as":"int"}'), _gc_f('p_weekly', 'Every week', 'yesno', true, case when m.weekly then 'Yes' else 'No' end, '{"as":"bool"}'),
    _gc_f('p_until', 'The last day, for every week', 'date', false, m.until::text, '{"when":{"field":"p_weekly","is":"Yes"}}'))
$$;
create function learning_live_class_screen(p_args jsonb) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id(); cls uuid; opts jsonb; rows_ jsonb; off text := _outside_off('live_class'); on_ text := (select string_agg(_outside_name(y), ', ') from unnest(_outside_on('live_class')) y);
begin
  if me is null or not coalesce(has_capability(me, 'learning.class.teach'), false) then return null; end if;
  select jsonb_agg(jsonb_build_object('value', c.id, 'label', c.name) order by c.name), coalesce((array_agg(c.id order by c.name) filter (where c.id::text = p_args ->> 'ref'))[1], (array_agg(c.id order by c.name))[1]) into opts, cls
    from classes c where c.id in (select _classes_of(me)) and c.status = 'active' and _teaches(c.id);
  if p_args ->> 'ref' is not null and cls::text is distinct from p_args ->> 'ref' then return null; end if;
  if cls is null then return jsonb_build_object('title', 'Live class', 'intro', 'You don''t teach a class yet.', 'sections', '[]'::jsonb); end if;
  select jsonb_agg(_gc_row(jsonb_build_object('id', m.id, 'title', m.title, 'detail', concat_ws(' ', _meeting_line(m), 'On ' || _outside_name(m.service) || '.'), 'status', case when n.starts <= now() then 'Now' end, 'tone', case when n.starts <= now() then 'ok' end,
      'actions', case when off is null then jsonb_build_array(_gc_a('join', 'Open it', 'join_class_meeting', jsonb_build_object('p_id', m.id), '[]', '{"kind":"launch","style":"primary","done":""}'),
          _gc_a('change', 'Change it', 'save_class_meeting', jsonb_build_object('p_class', cls, 'p_id', m.id), _meeting_fields(m), '{"submit":"Save","done":"Changed."}')) else '[]'::jsonb end
        || jsonb_build_array(_gc_a('stop', 'Take it off', 'stop_class_meeting', jsonb_build_object('p_id', m.id), '[]', '{"confirm":"Take this meeting off the class? The room itself stays open in the service until you close it there.","done":"Taken off.","style":"destructive"}')))) order by n.starts) into rows_
    from class_meetings m cross join lateral _meeting_next(m) n where m.class = cls and m.stopped_at is null;
  return jsonb_strip_nulls(jsonb_build_object('title', 'Live class', 'intro', 'Put a video meeting on your class. Students see Join from ten minutes before it starts until it ends.', 'note', off,
    'pick', jsonb_build_object('label', 'Class', 'ref', cls, 'options', opts),
    'actions', case when off is null then jsonb_build_array(_gc_a('add', 'Add a meeting', 'save_class_meeting', jsonb_build_object('p_class', cls), _meeting_fields(null), jsonb_build_object('intro', format('Make the meeting in %s first, with your school account. Then paste its address here.', on_), 'submit', 'Add it', 'done', 'It is on the class.', 'style', 'primary'))) else '[]'::jsonb end,
    'sections', jsonb_build_array(_gc_sec('Meetings', rows_, 'No meeting is planned for this class.', '{"footer":"The address never goes in a notice or an email, and families don''t get it. K12 Stack doesn''t note who joined, and there is no recording here."}'))));
end $$;
select _register_provider('screen', 'learning.live_class', 'learning', 'learning_live_class_screen(jsonb)', 'learning/Live class');
insert into app_menu_screens (stack, screen, needs) values
  ('learning', 'Live class', array['cap:learning.class.teach']::text[]);
select _register_app_screen('learning', 'Live class', 'Teaching and Learning', 'Live class', 'video', '_app_menu_may(text,text)', 112);

-- ===========================================================================
-- 2. A video that plays on the page
-- ===========================================================================
create function _video_service(p_url text) returns text language sql immutable set search_path = public as $$
  select case when p_url ~* '^https://(((www|m)\.)?youtube(-nocookie)?\.com|youtu\.be)/\S' then 'youtube' when p_url ~* '^https://(www\.|player\.)?vimeo\.com/\S' then 'vimeo' end
$$;
-- The address of the player alone, or null when it isn't one video
create function _video_player(p_url text) returns text language sql immutable set search_path = public as $$
  select case _video_service(p_url)
    when 'youtube' then 'https://www.youtube-nocookie.com/embed/' || coalesce((regexp_match(p_url, '^https://youtu\.be/([A-Za-z0-9_-]{11})(?:[?&#/]|$)', 'i'))[1], (regexp_match(p_url, '/watch\?(?:[^#\s]*&)?v=([A-Za-z0-9_-]{11})(?:[&#]|$)', 'i'))[1], (regexp_match(p_url, '/(?:embed|shorts|live)/([A-Za-z0-9_-]{11})(?:[?&#/]|$)', 'i'))[1])
    when 'vimeo' then 'https://player.vimeo.com/video/' || (regexp_match(p_url, 'vimeo\.com/(?:video/)?([0-9]{6,12})(?:[?#/]|$)', 'i'))[1] || '?dnt=1' end
$$;
-- A page's links as they are shown: a player beside each video from a service that is switched on
create function _play_links(p_links jsonb) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare on_ text[];
begin
  if p_links is null or jsonb_typeof(p_links) <> 'array' or not exists (select 1 from jsonb_array_elements(p_links) l where _video_service(l ->> 'url') is not null) then return p_links; end if;
  if _outside_off('class_video') is not null then return p_links; end if;
  on_ := _outside_on('class_video');
  return (select jsonb_agg(case when _video_service(l ->> 'url') = any (on_) and _video_player(l ->> 'url') is not null then l || jsonb_build_object('play', _video_player(l ->> 'url'), 'from', _outside_name(_video_service(l ->> 'url'))) else l end order by o) from jsonb_array_elements(p_links) with ordinality z(l, o));
end $$;
-- What is worked out each time is never kept with the link
select pg_temp.swap('_web_links(jsonb)', $x$(e.x - 'url' - 'label')$x$, $x$(e.x - 'url' - 'label' - 'play' - 'from')$x$);
select pg_temp.swap('_item_json(class_items,text,uuid)', $x$then i.links else$x$, $x$then _play_links(i.links) else$x$);
select pg_temp.swap('_item_json(class_items,text,uuid)', $x$then a.links else$x$, $x$then _play_links(a.links) else$x$);
select pg_temp.swap('_work_detail(uuid,uuid,text)', $x$'instructions', a.instructions, 'links', a.links,$x$, $x$'instructions', a.instructions, 'links', _play_links(a.links),$x$);

-- The captions check (0682), for a video that lives somewhere else. Only a person can look, so it asks until someone says.
create function _access_videos(p_links jsonb) returns jsonb language sql immutable set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object('rule', 'film', 'at', left(coalesce(nullif(l ->> 'label', ''), l ->> 'url'), 80), 'url', l ->> 'url') order by o), '[]')
    from jsonb_array_elements(case when jsonb_typeof(p_links) = 'array' then p_links else '[]' end) with ordinality z(l, o) where _video_service(l ->> 'url') is not null and l ->> 'captions' is distinct from 'true'
$$;
select pg_temp.swap('_access_links(jsonb)', $x$where _link_says(l ->> 'label') is not null$x$, $x$where _link_says(l ->> 'label') is not null or (_video_service(l ->> 'url') is not null and l ->> 'captions' is distinct from 'true')$x$);
select pg_temp.swap('_access_say(text,text)', $x$    when 'link_here' then$x$, $x$    when 'film' then jsonb_build_object('say', format('Nobody has said whether the video "%s" has captions.', p_at), 'how', 'Play it and turn its captions on. If it has none, choose another, or write what is said on the page.')
    when 'link_here' then$x$);
select pg_temp.swap('check_class_words(uuid,text,jsonb,jsonb)', $x$jsonb_array_elements(t || k || f)$x$, $x$jsonb_array_elements(t || k || f || _access_videos(p_links))$x$);
select pg_temp.swap('learning_easy_for_everyone_screen(jsonb)', $x$|| _access_files(t.files) j) z$x$, $x$|| _access_files(t.files) || _access_videos(t.links) j) z$x$);
select pg_temp.swap('learning_easy_for_everyone_screen(jsonb)', $x$"pdf":"PDFs that$x$, $x$"film":"Videos on other sites","pdf":"PDFs that$x$);
select pg_temp.swap('learning_easy_for_everyone_screen(jsonb)', $x$array['picture', 'video', 'sound',$x$, $x$array['picture', 'video', 'film', 'sound',$x$);
select pg_temp.swap('learning_easy_for_everyone_screen(jsonb)', $x$'actions', case when rule in ('picture', 'video', 'sound', 'pdf') then$x$, $x$'link', case when rule = 'film' then x ->> 'url' end, 'link_label', 'Open the video',
            'actions', case when rule = 'film' then jsonb_build_array(_gc_a('captions', 'It has captions', 'mark_video_captions', jsonb_build_object('p_kind', x ->> 'kind', 'p_id', x ->> 'ref', 'p_url', x ->> 'url'), '[]', '{"confirm":"Did you see the captions yourself?","submit":"Yes","done":"Noted."}'))
              when rule in ('picture', 'video', 'sound', 'pdf') then$x$);
create function mark_video_captions(p_kind text, p_id uuid, p_url text) returns jsonb language plpgsql security definer set search_path = public as $$
declare c uuid; l jsonb; now_ jsonb;
begin
  case p_kind when 'page' then select class, links into c, l from class_items where id = p_id and kind = 'page' for update;
    when 'work', 'quiz' then select class, links into c, l from assignments where id = p_id for update;
    when 'update' then select class, links into c, l from class_updates where id = p_id and removed_at is null for update;
    else null; end case;
  if c is null or not _teaches(c) then return refuse('learning.words.fix', 'Only the class''s teachers change what is on its page.', p_id::text); end if;
  now_ := (select coalesce(jsonb_agg(case when y ->> 'url' = p_url and _video_service(p_url) is not null then y || '{"captions":true}' else y end order by o), '[]') from jsonb_array_elements(l) with ordinality z(y, o));
  if now_ = l then return jsonb_build_object('allowed', false, 'reason', 'That video isn''t there any more.'); end if;
  if p_kind = 'page' then update class_items set links = now_ where id = p_id; elsif p_kind = 'update' then update class_updates set links = now_ where id = p_id; else update assignments set links = now_ where id = p_id; end if;
  perform write_audit('learning.words.fix', 'Allowed', format('captions seen, %s %s', p_kind, p_id));
  return jsonb_build_object('allowed', true);
end $$;

-- ===========================================================================
-- 3. A locked-down test, and a check for copying
-- ===========================================================================
create function _check_link(p_assignment uuid, p_kind text) returns lti_links language sql stable security definer set search_path = public as $$
  select l from lti_links l where l.assignment = p_assignment and l.purpose = p_kind and l.status = 'active' order by l.created_at desc limit 1
$$;
create function set_outside_check(p_assignment uuid, p_kind text, p_tool uuid default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare a assignments; t lti_tools; was lti_links; why text;
begin
  select * into a from assignments where id = p_assignment for update;
  if a.id is null or not _teaches(a.class) then return refuse('learning.assignment.check', 'Only the class''s teachers set how its work is checked.', p_assignment::text); end if;
  if coalesce(p_kind, '') not in ('locked_test', 'copying_check') then return jsonb_build_object('allowed', false, 'reason', 'Choose a locked-down test or a check for copying.'); end if;
  if _district_lock(a.id) is not null then return jsonb_build_object('allowed', false, 'reason', _district_lock(a.id)); end if;
  was := _check_link(a.id, p_kind);
  if p_tool is null then
    update lti_links set status = 'removed' where id = was.id;
    perform write_audit('learning.assignment.check', 'Allowed', format('%s %s off', a.id, p_kind));
    return jsonb_build_object('allowed', true);
  end if;
  if (p_kind = 'locked_test') <> (a.kind = 'quiz') then return jsonb_build_object('allowed', false, 'reason', case p_kind when 'locked_test' then 'Only a quiz opens as a locked-down test.' else 'Only written work is checked for copying.' end); end if;
  if p_kind = 'copying_check' and a.submission_type <> 'online' then return jsonb_build_object('allowed', false, 'reason', 'Only work turned in online can be checked for copying.'); end if;
  if a.group_work then return jsonb_build_object('allowed', false, 'reason', 'Group work can''t open in an outside tool, which keeps each student''s own work.'); end if;
  if p_kind = 'locked_test' and exists (select 1 from quiz_attempts where assignment = a.id) then return jsonb_build_object('allowed', false, 'reason', 'Someone has started this quiz here. Make a new one to give in the tool.'); end if;
  select * into t from lti_tools where id = p_tool and purpose = p_kind;
  why := case when t.id is null then 'Choose a tool that does this.' else _lti_closed(t, a.class) end;
  if why is null and not t.student_launch then why := 'Students can''t open this tool yet.'; end if;
  if why is not null then return jsonb_build_object('allowed', false, 'reason', why); end if;
  update lti_links set status = 'removed' where assignment = a.id and purpose = p_kind and status = 'active';
  insert into lti_links (class, tool, title, assignment, purpose, created_by) values (a.class, t.id, a.title, a.id, p_kind, current_person_id());
  perform write_audit('learning.assignment.check', 'Allowed', format('%s %s', a.id, p_kind));
  return jsonb_build_object('allowed', true);
end $$;
-- A quiz its teacher gave to a locked-down tool doesn't also open here, where nothing is locked
create function _locked_in(p_assignment uuid) returns text language sql stable security definer set search_path = public as $$ select t.name from lti_links l join lti_tools t on t.id = l.tool where l.assignment = p_assignment and l.purpose = 'locked_test' and l.status = 'active' limit 1 $$;
select pg_temp.swap('my_quiz(uuid)', $x$submitted_at is null) then null$x$ || E'\n', $x$submitted_at is null) then null
              when _locked_in(a.id) is not null then format('This test opens in %s.', _locked_in(a.id))$x$ || E'\n');
select pg_temp.swap('_picture_no(assignments)', $x$  select case when$x$, $x$  select case when _locked_in(a.id) is not null then 'Opens in an outside tool' when$x$);
select pg_temp.swap('start_quiz(uuid,text)', $x$  if a.status = 'closed' then return$x$, $x$  if _locked_in(a.id) is not null then return jsonb_build_object('allowed', false, 'reason', format('This test opens in %s.', _locked_in(a.id))); end if;
  if a.status = 'closed' then return$x$);

-- One page for one piece of work: what each check does, what it is sent, and whether it is connected
create function _outside_checks_body(p_assignment text) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare a assignments; k text; l lti_links; t lti_tools; off text := _outside_off('lti'); opts jsonb; say text; why text;
begin
  select * into a from assignments where id::text = p_assignment;
  if a.id is null or not _teaches(a.class) then return null; end if;
  k := case a.kind when 'quiz' then 'locked_test' else 'copying_check' end;
  l := _check_link(a.id, k); select * into t from lti_tools where id = l.tool; why := case when t.id is not null then _lti_closed(t, a.class) end;
  select jsonb_agg(jsonb_build_object('value', x.id, 'label', x.name) order by x.name) into opts from lti_tools x where x.purpose = k and x.student_launch and _lti_closed(x, a.class) is null;
  say := case when l.id is not null then coalesce(format('Set to %s. ', t.name) || why, format('Set to %s.', t.name)) when off is not null then 'Not connected.' when opts is null then 'Your district hasn''t approved a tool that does this.' else 'Off for this one.' end;
  return jsonb_strip_nulls(jsonb_build_object('title', a.title, 'intro', case k when 'locked_test' then 'Give this quiz in a locked-down testing tool.' else 'Have this work checked for copying.' end, 'note', off, 'ref', 'work/' || a.id,
    'sections', jsonb_build_array(_gc_sec(case k when 'locked_test' then 'Locked-down test' else 'Check for copying' end, jsonb_build_array(_gc_row(jsonb_build_object('id', k, 'title', say, 'status', case when l.id is not null and why is null then 'On' else 'Off' end, 'tone', case when l.id is not null and why is null then 'ok' end,
        'body', case k when 'locked_test' then 'Students take the test in a tool your district pays for, which keeps other pages and apps closed on their device. K12 Stack locks nothing itself and can''t tell whether the lock worked. The questions you wrote here are not sent to the tool, so the test has to be set up there. A score it sends back waits for you.'
                         else 'Students also hand this work in to a tool your district pays for, which looks for words copied from somewhere else. Its report opens in the tool. It is advice for you to read and think about. It can be wrong, it doesn''t say that anyone copied, and it never changes a grade here.' end,
        'facts', jsonb_build_array(jsonb_build_array('What it is sent', case when t.id is not null then _lti_gets(t) else 'A made-up code for the student and the name of the class. No name and no email address, unless policy says so.' end),
            jsonb_build_array('What it isn''t sent', case k when 'locked_test' then 'Your questions, the key, and anything about the student.' else 'The work turned in here. The student hands it in to the tool themselves.' end)),
        'actions', case when l.id is not null then case when why is null then jsonb_build_array(_gc_a('open', 'Open it', 'lti_begin_launch', jsonb_build_object('p_link', l.id), '[]', '{"kind":"launch","style":"primary","done":""}')) else '[]'::jsonb end
              || jsonb_build_array(_gc_a('off', 'Stop using it here', 'set_outside_check', jsonb_build_object('p_assignment', a.id, 'p_kind', k), '[]', '{"confirm":"Stop using it for this one? What students did in the tool stays there.","done":"Off.","style":"destructive"}'))
          when opts is not null then jsonb_build_array(_gc_a('on', 'Use a tool', 'set_outside_check', jsonb_build_object('p_assignment', a.id, 'p_kind', k), jsonb_build_array(_gc_f('p_tool', 'Tool', 'choice', true, case when jsonb_array_length(opts) = 1 then opts -> 0 ->> 'value' end, jsonb_build_object('options', opts))), '{"submit":"Use it","done":"Set.","style":"primary"}')) end)))))));
end $$;
create or replace function learning_outside_tools_screen(p_args jsonb) returns jsonb language sql stable security definer set search_path = public as $$
  select case when p_args ->> 'ref' like 'work/%' then _outside_checks_body(substr(p_args ->> 'ref', 6)) else _outside_tools_body(p_args ->> 'ref') end
$$;

revoke all on class_meetings from authenticated, anon;
revoke all on function _meeting_service(text), _meeting_next(class_meetings), _meeting_why(class_meetings, boolean), _meeting_line(class_meetings), _meeting_fields(class_meetings), learning_live_class_screen(jsonb), _video_service(text), _video_player(text), _play_links(jsonb),
  _access_videos(jsonb), _check_link(uuid, text), _locked_in(uuid), _outside_checks_body(text) from public, anon, authenticated;
revoke all on function save_class_meeting(uuid, text, text, date, time, int, boolean, date, uuid), stop_class_meeting(uuid), join_class_meeting(uuid), mark_video_captions(text, uuid, text), set_outside_check(uuid, text, uuid) from public, anon;
grant execute on function save_class_meeting(uuid, text, text, date, time, int, boolean, date, uuid), stop_class_meeting(uuid), join_class_meeting(uuid), mark_video_captions(text, uuid, text), set_outside_check(uuid, text, uuid) to authenticated;
select _hand_functions_to_app();
