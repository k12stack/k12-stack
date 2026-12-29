-- 0813: families hear in time about a form a school team needs, and people with tickets hear when an event moves or is cancelled.
-- (Build 1, notices that arrive)
--
-- Athletics (0374). A team can now carry the first day of its season. Two reasons to write to a family, once for each:
--   * a form on file runs out within the district's days (athletics_remind_days);
--   * the season starts within those days and a form is missing, or will have run out by then.
-- The email says "a form". It never says which one, names no student and says nothing about health. The campus office says which.
-- Only the adults Student Records lets receive information hear (student_guardians_audience: orders and restricted contacts hold).
-- A form that ran out before this started is not brought up until a season ahead needs it.
--
-- Game tickets (0280). A ticket could name its holder and nothing else, so nobody could be told anything. Handing out tickets can
-- now take an email. When an event moves (day, time or place), is cancelled or is on again, each address with a ticket that can still
-- be used gets one email. Nothing goes out for an event already past, and none for a sample.
--
-- A parent whose language is Spanish reads both in Spanish. Each notice is one row in the outbox; the marks are one small row each.
create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text, p_times int default 1) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> p_times then raise exception '0813: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;

-- ------------------------------------------------------------------ settings
insert into sis_setting_defaults (key, value, basis, category, label, value_type, owner) values
  ('athletics_notices_on', 'true', 'District choice.', 'Athletics', 'Email families about a form a school team needs', 'boolean', 'department:student_services'),
  ('athletics_remind_days', '14', 'District choice.', 'Athletics', 'Days ahead to email a family about a form', 'number', 'department:student_services')
on conflict (key) do nothing;
select _sis_setup(id) from organizations;
select set_config('k12.org', '', false);
update settings set description = 'One email when a form is about to run out, and one when a season is near and a form is missing. It says only that a form is needed: never which one, and no name.' where key = 'athletics_notices_on';
update settings set description = 'How many days before a form runs out, or before the first day of the season, the family hears. From 1 to 90.', min_value = 1, max_value = 90 where key = 'athletics_remind_days';
insert into settings (org_id, key, value, basis, category, label, description, value_type, owner)
select o.id, 'rental_ticket_notices_on', 'true'::jsonb, 'A district choice.', 'Facility Rentals', 'Email people with tickets when an event changes',
       'When an event moves, is cancelled or is on again, everyone who gave an email with their tickets gets one short email.', 'boolean', 'department:rentals'
  from organizations o where not exists (select 1 from settings s where s.org_id = o.id and s.key = 'rental_ticket_notices_on');

-- ------------------------------------------------------------------ words
-- A day, or a day and a time, in the district's own zone, in English or in Spanish
create function _day_words(p_day date, p_es boolean) returns text language sql immutable set search_path = public as $$
  select case when p_es then extract(day from p_day)::int || ' de ' || (array['enero', 'febrero', 'marzo', 'abril', 'mayo', 'junio', 'julio', 'agosto', 'septiembre', 'octubre', 'noviembre', 'diciembre'])[extract(month from p_day)::int]
              || ' de ' || extract(year from p_day)::int else to_char(p_day, 'FMMonth FMDD, YYYY') end
$$;
create function _when_words(p_at timestamptz, p_es boolean) returns text language sql stable set search_path = public as $$
  select case when p_es then (array['lunes', 'martes', 'miércoles', 'jueves', 'viernes', 'sábado', 'domingo'])[extract(isodow from l)::int] || ' ' || _day_words(l::date, true) || ' a las ' || to_char(l, 'FMHH12:MI') || case when extract(hour from l) < 12 then ' a. m.' else ' p. m.' end
              else to_char(l, 'FMDay') || ', ' || _day_words(l::date, false) || ' at ' || to_char(l, 'FMHH12:MI AM') end from (select p_at at time zone _tz() as l) z
$$;

-- ------------------------------------------------------------------ athletics
alter table athletic_teams add column season_on date;
comment on column athletic_teams.season_on is 'The first day of the team''s season, if someone entered it. A family hears of a missing form in the days before it (0813).';
create table athletic_told (
  student uuid not null references students(id) on delete cascade,
  item text not null,
  why text not null check (why in ('ending', 'missing')),
  on_day date not null,                   -- the day it runs out, or the first day of the season
  at timestamptz not null default now()
);
select _org_table('athletic_told');
alter table athletic_told add primary key (org_id, student, item, why, on_day);
select _legal_hold_guard_on('athletic_told');
revoke all on athletic_told from anon, authenticated;

-- The first day of the season: left out leaves it as it is, empty takes it off
do $$
declare def text := replace(pg_get_functiondef('save_athletic_team(uuid,uuid,uuid,text,text,text)'::regprocedure), E'\r', ''); x text; y text;
begin
  for x, y in select * from (values
    ($x$p_status text DEFAULT 'Active'::text)$x$, $x$p_status text DEFAULT 'Active'::text, p_season text DEFAULT NULL::text)$x$),
    ($x$declare t athletic_teams; id_ uuid := p_id;$x$, $x$declare t athletic_teams; id_ uuid := p_id; day_ date;$x$),
    ($x$  if p_id is null then insert into athletic_teams$x$, $x$  begin day_ := nullif(trim(coalesce(p_season, '')), '')::date;
  exception when others then return jsonb_build_object('allowed', false, 'reason', 'The first day of the season could not be read. Choose a date.'); end;
  if p_id is null then insert into athletic_teams$x$),
    ($x$  perform write_audit('sis.athletics.team'$x$, $x$  if p_season is not null then update athletic_teams set season_on = day_ where id = id_; end if;
  perform write_audit('sis.athletics.team'$x$)) v(a, b)
  loop
    if (length(def) - length(replace(def, x, ''))) / length(x) <> 1 then raise exception '0813: save_athletic_team changed ("%"); update this migration', left(x, 50); end if;
    def := replace(def, x, y);
  end loop;
  drop function save_athletic_team(uuid, uuid, uuid, text, text, text);
  execute def;
end $$;
select pg_temp.swap('athletics_overview()', $x$'year_id', t.year, 'status', t.status$x$, $x$'year_id', t.year, 'status', t.status, 'season_on', t.season_on$x$);

create function _daily_athletics_notices() returns int language plpgsql security definer set search_path = public as $$
declare today date := (now() at time zone _tz())::date; ahead int := least(90, greatest(1, coalesce((_setting('athletics_remind_days') #>> '{}')::int, 14))); g record; es boolean; n int := 0; todo jsonb;
begin
  if not coalesce((_setting('athletics_notices_on') #>> '{}')::boolean, true) then return 0; end if;
  -- what is about to run out, and what a season close at hand still needs
  select jsonb_agg(jsonb_build_object('student', w.student, 'item', w.item, 'why', w.why, 'on', w.on_day)) into todo from (
    with players as (select distinct r.student, t.season_on from athletic_rosters r join athletic_teams t on t.id = r.team and t.status = 'Active' join school_years y on y.id = t.year and y.status <> 'Closed'
                       join students s on s.id = r.student and s.status = 'enrolled' where r.left_on is null),
    items as (select p.student, i ->> 'item' as item, i ->> 'state' as state, (i ->> 'ends')::date as ends from (select distinct student from players) p, jsonb_array_elements(_athletic_items(p.student, true)) i),
    due as (select student, item, 'ending' as why, ends as on_day from items where state = 'On file' and ends between today and today + ahead
      union select i.student, i.item, 'missing', p.season_on from items i join players p on p.student = i.student where p.season_on between today and today + ahead and (i.state <> 'On file' or i.ends < p.season_on))
    select d.* from due d where not exists (select 1 from athletic_told a where a.student = d.student and a.item = d.item and a.why = d.why and a.on_day = d.on_day)) w;
  if todo is null then return 0; end if;
  -- one email for each adult, whatever the number of forms or children
  for g in select a.person, a.channel_hints ->> 'email' as email, a.channel_hints ->> 'name' as name, a.channel_hints ->> 'language' as lang,
                  min((x ->> 'on')::date) filter (where x ->> 'why' = 'missing') as season, min((x ->> 'on')::date) filter (where x ->> 'why' = 'ending') as ends
             from (select distinct (z ->> 'student')::uuid as student from jsonb_array_elements(todo) z) k
             cross join lateral student_guardians_audience(jsonb_build_object('students', jsonb_build_array(k.student))) a
             join jsonb_array_elements(todo) x on (x ->> 'student')::uuid = k.student group by 1, 2, 3, 4
  loop
    es := g.lang = 'es';
    if _queue_email('athletics:form', null, g.email, g.name, case when es then 'Hace falta un formulario para un equipo escolar' else 'A form is needed for a school team' end,
         concat_ws(E'\n\n',
           case when g.season is not null then case when es then format('A la escuela le falta un formulario que necesita antes de que empiece la temporada, el %s.', _day_words(g.season, true)) else format('The school is missing a form it needs before the season starts on %s.', _day_words(g.season, false)) end end,
           case when g.ends is not null then case when es then format('Un formulario que la escuela tiene para un equipo vence el %s.', _day_words(g.ends, true)) else format('A form the school has on file for a school team runs out on %s.', _day_words(g.ends, false)) end end,
           case when es then 'Llame a la oficina de la escuela para saber cuál es y entregarlo.' else 'Contact the campus office to find out which form it is and turn it in.' end)) is not null then n := n + 1; end if;
  end loop;
  -- told, for the students somebody could be told about; for the rest it waits until an adult is on file
  insert into athletic_told (student, item, why, on_day) select (x ->> 'student')::uuid, x ->> 'item', x ->> 'why', (x ->> 'on')::date from jsonb_array_elements(todo) x
   where exists (select 1 from student_guardians_audience(jsonb_build_object('students', jsonb_build_array(x ->> 'student')))) on conflict do nothing;
  return n;
end $$;

-- ------------------------------------------------------------------ tickets
alter table event_tickets add column email text check (email is null or email ~ '^[^@[:space:]]+@[^@[:space:]]+\.[^@[:space:]]+$' and length(email) <= 200);
comment on column event_tickets.email is 'Where to say the event moved or was cancelled, if the holder gave one. Shown to the staff who hand out tickets (0813).';
do $$
declare def text := replace(pg_get_functiondef('ticket_issue(uuid,text,integer)'::regprocedure), E'\r', ''); x text; y text;
begin
  for x, y in select * from (values
    ($x$p_count integer DEFAULT 1)$x$, $x$p_count integer DEFAULT 1, p_email text DEFAULT NULL::text)$x$),
    ($x$t event_tickets; i int;$x$, $x$t event_tickets; i int; mail text := lower(nullif(trim(coalesce(p_email, '')), ''));$x$),
    ($x$  if coalesce(p_count, 0) not between 1 and 20$x$, $x$  if mail is not null and (length(mail) > 200 or mail !~ '^[^@[:space:]]+@[^@[:space:]]+\.[^@[:space:]]+$') then return refuse('rentals.tickets.manage', 'That email address does not look right. Fix it, or leave it empty.'); end if;
  if coalesce(p_count, 0) not between 1 and 20$x$),
    ($x$insert into event_tickets (event, serial, holder, kind, issued_by) values (p_event, _tk_serial(), trim(p_holder), 'Comp', current_person_id())$x$,
     $x$insert into event_tickets (event, serial, holder, kind, issued_by, email) values (p_event, _tk_serial(), trim(p_holder), 'Comp', current_person_id(), mail)$x$)) v(a, b)
  loop
    if (length(def) - length(replace(def, x, ''))) / length(x) <> 1 then raise exception '0813: ticket_issue changed ("%"); update this migration', left(x, 50); end if;
    def := replace(def, x, y);
  end loop;
  drop function ticket_issue(uuid, text, int);
  execute def;
end $$;
select pg_temp.swap('ticket_event(uuid)', $x$'holder', t.holder, 'kind', t.kind$x$, $x$'holder', t.holder, 'email', t.email, 'kind', t.kind$x$);

-- What changed, told once to each address that holds a ticket that can still be used
create function _tk_tell(p_was ticket_events, p_now ticket_events) returns int language plpgsql security definer set search_path = public as $$
declare what text; m record; n int := 0; es boolean; now_ text; was_ text;
begin
  if p_now.sample or greatest(p_was.starts_at, p_now.starts_at) <= now() or not coalesce((_setting('rental_ticket_notices_on') #>> '{}')::boolean, true) then return 0; end if;
  what := case when p_now.status = 'Cancelled' and p_was.status <> 'Cancelled' then 'cancelled' when p_now.status = 'Cancelled' then null when p_was.status = 'Cancelled' then 'on again'
               when (p_was.starts_at, p_was.location, p_was.venue) is distinct from (p_now.starts_at, p_now.location, p_now.venue) then 'moved' end;
  if what is null then return 0; end if;
  for m in select t.email, max(t.holder) as holder from event_tickets t where t.event = p_now.id and t.email is not null and t.voided_at is null and t.scanned_at is null group by t.email loop
    es := exists (select 1 from guardians g where lower(g.email) = m.email and g.language = 'es');
    now_ := _when_words(p_now.starts_at, es) || ', ' || coalesce((select name || ', ' from records where id = p_now.location), '') || p_now.venue;
    was_ := _when_words(p_was.starts_at, es) || ', ' || coalesce((select name || ', ' from records where id = p_was.location), '') || p_was.venue;
    if _queue_email('tickets:event', null, m.email, m.holder,
         case what when 'cancelled' then case when es then 'Cancelado: ' else 'Cancelled: ' end when 'moved' then case when es then 'Cambió: ' else 'Changed: ' end else case when es then 'Sí se hará: ' else 'Back on: ' end end || p_now.title,
         case what
           when 'cancelled' then case when es then format('Se canceló este evento: %s, %s. Sus boletos ya no sirven. No tiene que hacer nada.', p_now.title, was_) else format('This event is cancelled: %s, %s. Your tickets no longer work. You don''t need to do anything.', p_now.title, was_) end
           when 'moved' then case when es then format(E'%s cambió.\n\nAhora es: %s.\nAntes era: %s.\n\nSus boletos siguen sirviendo.', p_now.title, now_, was_) else format(E'%s has changed.\n\nIt is now: %s.\nIt was: %s.\n\nYour tickets still work.', p_now.title, now_, was_) end
           else case when es then format('Este evento sí se hará: %s, %s. Sus boletos sirven otra vez.', p_now.title, now_) else format('This event is on after all: %s, %s. Your tickets work again.', p_now.title, now_) end end
         || E'\n\n' || _sig_district()) is not null then n := n + 1; end if;
  end loop;
  return n;
end $$;
select pg_temp.swap('ticket_event_save(jsonb)', $x$cap int; price_ numeric;$x$, $x$cap int; price_ numeric; was ticket_events; new_ ticket_events; told int := 0;$x$);
select pg_temp.swap('ticket_event_save(jsonb)', $x$    update ticket_events set title$x$, $x$    select * into was from ticket_events where id = id_ for update;
    update ticket_events set title$x$);
select pg_temp.swap('ticket_event_save(jsonb)', $x$     where id = id_;
    if not found then return refuse('rentals.tickets.manage', 'That event is not here. It may have been removed.'); end if;$x$, $x$     where id = id_ returning * into new_;
    if not found then return refuse('rentals.tickets.manage', 'That event is not here. It may have been removed.'); end if;
    told := _tk_tell(was, new_);$x$);
select pg_temp.swap('ticket_event_save(jsonb)', $x$  return a || jsonb_build_object('id', id_);$x$, $x$  return a || jsonb_build_object('id', id_, 'told', told);$x$);

revoke all on function _day_words(date, boolean), _when_words(timestamptz, boolean), _daily_athletics_notices(), _tk_tell(ticket_events, ticket_events) from public, anon, authenticated;
revoke all on function save_athletic_team(uuid, uuid, uuid, text, text, text, text), ticket_issue(uuid, text, int, text) from public, anon;
grant execute on function save_athletic_team(uuid, uuid, uuid, text, text, text, text), ticket_issue(uuid, text, int, text) to authenticated;
select _hand_functions_to_app();
