-- 0874: new hires the State has to hear about, and by when (rivals audit, December 2026).
-- What it is   a list on New hires: each person hired or hired again, the day the State must hear by, whether what the report asks for is on file,
--              and when it was reported, how and by whom. A step goes on the list by itself when someone is hired (0870).
-- What it isn't a file. The State publishes a layout for one (employer.oag.texas.gov, New Hire Internet Upload Instructions), at an address that did not
--              answer when it was tried three times on Dec 29 and 30, 2026: portal.cs.oag.state.tx.us, layout_reporting_specs.pdf. No layout was guessed.
--              Until it can be read, the district reports on the State's own website, and writes down here that it did. K12 Stack never sends it.
-- No number shows. The list says whether a Social Security number is on file (0606), never any of its digits.
-- OFF IN REAL DISTRICTS until counsel agrees (_newhire_mode, 0870).
--
-- Rules used. Read Dec 29, 2026. NOT CONFIRMED BY COUNSEL.
--   Rule                                                                   Where here              Source
--   Every new hire and rehire is reported within 20 calendar days          _hire_report_start      1 Tex. Admin. Code 55.303, law.cornell.edu/regulations/texas/1-Tex-Admin-Code-SS-55-303 and
--     of the hire date, the first day they earn wages                                              regulations.justia.com/states/texas/title-1/part-3/chapter-55/subchapter-i/section-55-303;
--                                                                                                  texasattorneygeneral.gov/child-support/employers/new-hire-reporting
--   Newly hired: never worked here, or away at least 60 days in a row      _hire_report_start      Tex. Fam. Code 234.101(3), texas.public.law/statutes/tex._fam._code_section_234.101
--   What it holds: name, address, Social Security number, day hired;       _hire_report_has        1 Tex. Admin. Code 55.303, and the State's Form 1856e (05/23)
--     the employer's name, address and federal number
--   A penalty of up to $25 for each one knowingly missed                   not on a screen         Tex. Fam. Code 234.105, tcss.legis.texas.gov/resources/FA/htm/FA.234.htm
-- Space: one small row for each hire. No timed job of its own.
-- Checks: stacks/people/tests/new_hires_for_the_state.test.sql.
create or replace function pg_temp.swap(p_fn regprocedure, p_from text, p_to text) returns void language plpgsql as $$
declare def text := replace(pg_get_functiondef(p_fn), E'\r', ''); n int;
begin
  n := (length(def) - length(replace(def, p_from, ''))) / length(p_from);
  if n <> 1 then raise exception '0874: % changed (found % of "%"); update this migration', p_fn, n, left(p_from, 60); end if;
  execute replace(def, p_from, p_to);
end $$;
create table hire_reports (
  id uuid primary key default gen_random_uuid(), person uuid not null references people(id), first_day date not null, due date not null, back boolean not null default false,
  reported_on date, how text check (how in ('The State''s website', 'Mail', 'Fax', 'Phone')), number text, reported_by uuid references people(id), marked_at timestamptz, told jsonb not null default '{}', check ((reported_on is null) = (how is null))
);
select _org_table('hire_reports');
select _legal_hold_guard_on('hire_reports');
create unique index hire_reports_once on hire_reports (org_id, person, first_day);
create index hire_reports_waiting on hire_reports (org_id, due) where reported_on is null;
revoke all on hire_reports from anon, authenticated;
insert into authority_rules (action, role_min, level_min, note, org_id) select 'people.newhire.report', 'Specialist', null, 'Human Resources: write down that a new hire was reported to the State', o.id from organizations o
 where not exists (select 1 from authority_rules r where r.org_id = o.id and r.action = 'people.newhire.report');

create function _hire_report_start(p_person uuid, p_starts date) returns void language plpgsql security definer set search_path = public as $$
declare left_ date;
begin
  if _newhire_mode('hr_newhire_report_here') = 'off' then return; end if;
  select max(last_day) into left_ from staff_departures where person = p_person and status in ('Ended', 'Rehired') and last_day < p_starts;
  if left_ is not null and p_starts - left_ < 60 then return; end if;   -- away less than sixty days: not newly hired
  insert into hire_reports (person, first_day, due, back) values (p_person, p_starts, p_starts + 20, left_ is not null) on conflict do nothing;
end $$;
select pg_temp.swap('_hire_papers(uuid,date)', $x$  if _w4_here() then$x$, $x$  perform _hire_report_start(p_person, p_starts);
  if _w4_here() then$x$);

-- What the report asks for that is not on file yet, or null. Yes or no only, never what it says.
create function _hire_report_has(p_person uuid) returns text language sql stable security definer set search_path = public as $$
  select nullif(concat_ws(', ', case when not exists (select 1 from locked_numbers where person = p_person and kind = 'tax' and status in ('Entered', 'Verified')) then 'their Social Security number' end,
    case when not exists (select 1 from locked_numbers where person = p_person and kind = 'facts' and status in ('Entered', 'Verified')) then 'their legal name and address' end,
    case when not exists (select 1 from district_filing) then 'the district''s federal number and address' end), '')
$$;
create function mark_new_hire_reported(p_id uuid, p_on date, p_how text, p_number text default null) returns jsonb language plpgsql security definer set search_path = public as $$
declare r hire_reports; a jsonb; today date := (now() at time zone _tz())::date;
begin
  select * into r from hire_reports where id = p_id for update;
  a := authorize('people.newhire.report', 'human_resources');
  if not (a ->> 'allowed')::boolean then return a; end if;
  if r.id is null then return refuse('people.newhire.report', 'That person is not on the list.', p_id::text); end if;
  if _newhire_mode('hr_newhire_report_here') = 'off' then return refuse('people.newhire.report', _newhire_off('The list of new hires for the State'), p_id::text); end if;
  if r.reported_on is not null then return refuse('people.newhire.report', format('It was reported on %s.', _gc_day(r.reported_on)), p_id::text); end if;
  if p_on is null or p_on > today or p_on < r.first_day - 60 then return refuse('people.newhire.report', 'Enter the day you reported it.', p_id::text); end if;
  if coalesce(p_how, '') not in ('The State''s website', 'Mail', 'Fax', 'Phone') then return refuse('people.newhire.report', 'Say how you reported it.', p_id::text); end if;
  if _i9_ssn(jsonb_build_object('n', p_number)) or regexp_replace(coalesce(p_number, ''), '\D', '', 'g') ~ '^\d{9}$' then return refuse('people.newhire.report', 'That looks like a Social Security number. Write only the number the State gave you for the file or the report.', p_id::text); end if;
  update hire_reports set reported_on = p_on, how = p_how, number = nullif(left(trim(p_number), 60), ''), reported_by = current_person_id(), marked_at = now() where id = p_id;
  return a;
end $$;

create or replace function _new_hires_more(p_person uuid) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare may boolean := _hr_at_least(2); rows_ jsonb; today date := (now() at time zone _tz())::date; n int;
begin
  if _newhire_mode('hr_newhire_report_here') = 'off' then return case when p_person is null then jsonb_build_array(_gc_sec('To report to the State', '[]', _newhire_off('The list of new hires for the State'))) else '[]'::jsonb end; end if;
  select count(*) into n from hire_reports where reported_on is null;
  select jsonb_agg(_gc_row(jsonb_build_object('id', r.id, 'title', _hire_strip(p.full_name), 'detail', concat_ws(' · ', case when r.back then 'Hired again' else 'New' end, 'First day ' || _gc_day(r.first_day), 'Not on file yet: ' || case when r.reported_on is null then _hire_report_has(r.person) end),
      'value', case when r.reported_on is null then 'Due ' || _gc_day(r.due) else 'Reported ' || _gc_day(r.reported_on) end, 'status', case when r.reported_on is not null then 'Reported' when r.due < today then 'Late' when r.due <= today + 5 then 'Due soon' end, 'tone', case when r.reported_on is not null then 'ok' when r.due < today then 'bad' when r.due <= today + 5 then 'warn' end,
      'facts', jsonb_build_array(jsonb_build_array('How', r.how), jsonb_build_array('The State''s number for it', r.number), jsonb_build_array('Written down by', _hire_strip(by_.full_name))),
      'actions', case when may and r.reported_on is null then jsonb_build_array(_gc_a('told', 'It was reported', 'mark_new_hire_reported', jsonb_build_object('p_id', r.id), jsonb_build_array(_gc_f('p_on', 'The day you reported it', 'date', true, today::text), _gc_f('p_how', 'How', 'choice', true, 'The State''s website', '{"options":["The State''s website","Mail","Fax","Phone"]}'),
          _gc_f('p_number', 'The number the State gave you, if any', 'text')), '{"done":"Written down.","intro":"K12 Stack doesn''t send the report. Report it first, then write that down here."}')) end)) order by r.reported_on is not null, r.due, p.full_name) into rows_
    from (select * from hire_reports where (p_person is null and (reported_on is null or marked_at > now() - interval '14 days')) or person = p_person order by reported_on is not null, due limit 100) r join people p on p.id = r.person left join people by_ on by_.id = r.reported_by;
  if p_person is not null and rows_ is null then return '[]'; end if;
  return jsonb_build_array(_gc_sec('To report to the State', rows_, 'Nobody is waiting to be reported.', jsonb_build_object('footer', 'Texas asks an employer to report each new hire within 20 calendar days of the first day. It is reported on the Attorney General''s employer website, by mail, by fax or by phone. K12 Stack makes no file yet and sends nothing.')));
end $$;

-- the morning's reminder: Human Resources, five days before and once when late
insert into notification_topics (topic, module, label, required, default_channels, subject, body, link) values
  ('people.newhire_report', 'people', 'A new hire has to be reported to the State', false, '{inapp,email}', '{what} to report to the State', '{list} Report each one, then write it down on New hires.', '#/hr/new-hires') on conflict (topic) do nothing;
select pg_temp.swap('_daily_newhire_notices()', $x$  return n;
end$x$, $x$  if _newhire_mode('hr_newhire_report_here') <> 'off' then
    select count(*), (array_agg(_hire_strip(p.full_name) || ', due ' || to_char(r.due, 'FMMonth FMDD') order by r.due))[1:12] into late_, names from hire_reports r join people p on p.id = r.person
     where r.reported_on is null and r.due > today - 60 and ((r.due < today and not r.told ? 'late') or (r.due between today and today + 5 and not r.told ? 'soon'));
    if late_ > 0 then
      update hire_reports r set told = r.told || case when r.due < today then '{"soon":1,"late":1}'::jsonb else '{"soon":1}'::jsonb end where r.reported_on is null and r.due > today - 60 and r.due <= today + 5;
      for who in select distinct a.person_id from role_assignments a join roles ro on ro.name = a.role join people p on p.id = a.person_id and p.active where a.department_id = 'human_resources' and assignment_active(a) and role_rank(ro.base) between 2 and 3 loop
        perform notify(who, 'people.newhire_report', jsonb_build_object('what', _n_words(late_, 'new hire', 'new hires'), 'list', array_to_string(names, '; ') || '.')); n := n + 1;
      end loop;
    end if;
  end if;
  return n;
end$x$);
revoke all on function _hire_report_start(uuid, date), _hire_report_has(uuid), mark_new_hire_reported(uuid, date, text, text) from public, anon, authenticated;
grant execute on function mark_new_hire_reported(uuid, date, text, text) to authenticated;
select _hand_functions_to_app();
