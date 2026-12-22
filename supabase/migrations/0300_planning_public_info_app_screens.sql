-- 0300: the Planning and Funding Stack's and the Public Information Stack's screens on the phone (batch 7 of the
-- native rebuild plan, 2026-12-22). Planning and Funding: Overview, Plans, Funding, Progress, Reviews, Committees,
-- What the law asks, Compliance, Grants, Evidence, Requirement library and Priorities. Public Information: Overview,
-- Requests, Discovery, Review, Department work, Legal and Connectors. Nineteen screens, each rebuilt for the phone.
--
-- How a screen is read. The website's screens in these two stacks never read a table: each reads one of the stacks'
-- own server functions (pf_*, fp_* and pir_*), and each of those checks who may and returns only what the person may
-- see. The phone calls the same functions, through two readers here, planning_app_screen and pir_app_screen.
-- Each first applies the website's menu rule for the screen (0281, _app_menu_may) and refuses with a plain reason, then
-- reads the website's function for the screen and lays its answer out for the phone in one shape: tiles, sections of
-- records with their facts and lines, and the steps the person may take. Nothing is worked out here that the website's
-- function did not already work out: Public Information's dates (the Texas Public Information Act's business-day
-- clocks) are the dates pir_request, pir_request_list, pir_overview and pir_department_work counted, the same dates the
-- website shows; a plan's standing is pf_plan's.
--
-- Who sees a screen. The website's menu rule, and four screens also to the people whose own work is there: Plans to
-- whoever may start a plan for their campus or department (a principal, a department head), Committees to whoever
-- keeps a campus committee (the principal), Evidence to whoever has a compliance requirement to document or review, and
-- Department work to a department head a records search was asked of. On the website these people reach the same
-- screens from their to-do list.
--
-- How a step is taken. Every step the website offers on these screens comes to the phone as the same step, with the
-- same fields, and the phone calls the website's own function for it by name (each a ServerCall case in the app, so
-- the phone can call nothing else). Each function checks again who may. Two small additions: recording a committee
-- meeting with what it did about the plan (planning_app_record_meeting, which builds pf_record_meeting's list), and
-- attaching the file of a request's original from the phone (pir_attach_upload, as fp_attach_upload does for federal
-- evidence). Running a connector's search, checking a connector, and asking for a suggested reading or a first look
-- call the same district services the website calls (pir-discovery and pir-assist); when the drafting service does not
-- answer, keyword rules draft it, as on the website.
--
-- Kept off the phone on purpose. Nothing on these screens sends money: planned funding is a plan ("It creates no
-- purchase order and moves no money"), and a grant's award, amendments and campus allocations are the compliance
-- record's amounts as entered, with the award of record, its budget and its spending in Business and Finance. A
-- connector's client secret is entered on the website by the System Architect and is never shown; the phone says so.
-- Nothing here goes to Siri, Spotlight, a widget or a notification: requests carry requestors' names and contact
-- details, review decides what in the records is responsive, and committees list parents and community members by name.

-- ------------------------------------------------------------------------------------------------ the shape
-- A field of a step's form. key is where its value goes in the call's arguments ("p_note", or "p_fields.title");
-- kind is text, long, number, date, time, datetime, select, multi, toggle, list (words one to a line) or file.
create or replace function _pp_f(p_key text, p_label text, p_kind text default 'text', p_required boolean default false,
                                 p_value jsonb default null, p_options jsonb default null, p_help text default null) returns jsonb
language sql immutable set search_path = public as $$
  select jsonb_build_object('key', p_key, 'label', p_label, 'kind', p_kind, 'required', p_required, 'value', p_value,
                            'options', p_options, 'help', p_help)
$$;

-- Choices from plain words, or from words and their labels.
create or replace function _pp_o(p_values text[], p_labels text[] default null) returns jsonb
language sql immutable set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object('value', v, 'label', coalesce(p_labels[i], v)) order by i), '[]')
    from unnest(p_values) with ordinality u(v, i)
$$;

-- Choices of people from a reader's people list: id, name and title.
create or replace function _pp_people(p jsonb) returns jsonb
language sql immutable set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object('value', x ->> 'id', 'label', (x ->> 'name') || coalesce(', ' || nullif(x ->> 'title', ''), ''))
                            order by i), '[]')
    from jsonb_array_elements(coalesce(p, '[]')) with ordinality e(x, i)
$$;

-- A step: what it is called, the website's function it calls, the arguments it always sends, its form, the line under
-- the form, what to say when it is done, and a question to confirm first when the website asks one.
create or replace function _pp_a(p_id text, p_label text, p_call text, p_args jsonb, p_fields jsonb default '[]',
                                 p_help text default null, p_done text default null, p_confirm text default null,
                                 p_style text default null, p_group text default null) returns jsonb
language sql immutable set search_path = public as $$
  select jsonb_build_object('id', p_id, 'label', p_label, 'call', p_call, 'args', coalesce(p_args, '{}'), 'fields', coalesce(p_fields, '[]'),
                            'help', p_help, 'done', p_done, 'confirm', p_confirm, 'style', p_style, 'group', p_group)
$$;

-- A record's row.
create or replace function _pp_r(p_id text, p_title text, p_detail text default null, p_value text default null,
                                 p_status text default null, p_tone text default null) returns jsonb
language sql immutable set search_path = public as $$
  select jsonb_build_object('id', p_id, 'title', coalesce(nullif(p_title, ''), '—'), 'detail', nullif(p_detail, ''), 'value', nullif(p_value, ''),
                            'status', nullif(p_status, ''), 'tone', p_tone)
$$;

-- Labeled facts, in pairs; a fact with no value is left out.
create or replace function _pp_facts(variadic p text[]) returns jsonb
language sql immutable set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_array(p[i], p[i + 1]) order by i), '[]')
    from generate_series(1, coalesce(array_length(p, 1), 0) - 1, 2) i
   where nullif(trim(coalesce(p[i + 1], '')), '') is not null
$$;

-- A record's own line.
create or replace function _pp_l(p_title text, p_detail text default null, p_value text default null) returns jsonb
language sql immutable set search_path = public as $$
  select jsonb_build_object('title', coalesce(nullif(p_title, ''), '—'), 'detail', nullif(p_detail, ''), 'value', nullif(p_value, ''))
$$;

-- Another screen to open: one of these stacks' screens with its arguments (a plan, a request).
create or replace function _pp_open(p_screen text, p_args jsonb) returns jsonb
language sql immutable set search_path = public as $$
  select jsonb_build_object('screen', p_screen, 'args', p_args)
$$;

create or replace function _pp_t(p_label text, p_value text, p_detail text default null, p_tone text default null) returns jsonb
language sql immutable set search_path = public as $$
  select jsonb_build_object('label', p_label, 'value', coalesce(p_value, '0'), 'detail', nullif(p_detail, ''), 'tone', p_tone)
$$;

create or replace function _pp_s(p_title text, p_rows jsonb, p_empty text default 'Nothing here.', p_footer text default null) returns jsonb
language sql immutable set search_path = public as $$
  select jsonb_build_object('title', p_title, 'rows', coalesce(p_rows, '[]'), 'empty', p_empty, 'footer', nullif(p_footer, ''))
$$;

-- Days, times, numbers and money as the website shows them.
create or replace function _pp_d(p jsonb) returns text
language sql stable set search_path = public as $$
  select case when p is null or jsonb_typeof(p) <> 'string' or p #>> '{}' = '' then null
              else business_app_day(left(p #>> '{}', 10)::date) end
$$;

create or replace function _pp_w(p jsonb) returns text
language sql stable set search_path = public as $$
  select case when p is null or jsonb_typeof(p) <> 'string' or p #>> '{}' = '' then null
              else to_char((p #>> '{}')::timestamptz at time zone _tz(), 'FMMon FMDD, YYYY, FMHH12:MI AM') end
$$;

create or replace function _pp_n(p jsonb) returns text
language sql immutable set search_path = public as $$
  select case when p is null or jsonb_typeof(p) not in ('number', 'string') or p #>> '{}' = '' then null
              else trim(to_char((p #>> '{}')::numeric, 'FM999,999,999,990.##')) end
$$;

create or replace function _pp_m(p jsonb) returns text
language sql immutable set search_path = public as $$
  select case when p is null or jsonb_typeof(p) not in ('number', 'string') or p #>> '{}' = '' then null
              else business_app_money((p #>> '{}')::numeric) end
$$;

-- A measurement with its unit: "64%", "93.3 days".
create or replace function _pp_val(p jsonb, p_unit text) returns text
language sql immutable set search_path = public as $$
  select case when _pp_n(p) is null then null
              else _pp_n(p) || case when p_unit = '%' then '%' when coalesce(p_unit, '') = '' then '' else ' ' || p_unit end end
$$;

create or replace function _pp_plural(p_n bigint, p_one text, p_many text) returns text
language sql immutable set search_path = public as $$
  select trim(to_char(p_n, 'FM999,999,990')) || ' ' || case when p_n = 1 then p_one else p_many end
$$;

-- Yes or no choices, whose values are true and false (and, with p_unknown, "Not recorded").
create or replace function _pp_yn(p_yes text default 'Yes', p_no text default 'No', p_unknown text default null) returns jsonb
language sql immutable set search_path = public as $$
  select case when p_unknown is null then '[]'::jsonb else jsonb_build_array(jsonb_build_object('value', null, 'label', p_unknown)) end
         || jsonb_build_array(jsonb_build_object('value', true, 'label', p_yes), jsonb_build_object('value', false, 'label', p_no))
$$;

-- Who sees a screen: the website's menu rule (0281), and four screens to the people whose own work is on them (see
-- the top of this file). Each asks the same question the website's own function for the screen asks, and only that,
-- so a screen shows exactly when the website's screen would have something of the person's on it: a campus or
-- department they may start a plan for (pf_plan_list's units), a campus committee they keep (pf_committees_overview's
-- units), a requirement theirs to document or review (fp_my_evidence), a search asked of them (pir_department_work).
create or replace function _pp_may(p_stack text, p_screen text) returns boolean
language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id();
begin
  if coalesce(_app_menu_may(p_stack, p_screen), false) then return true; end if;
  if me is null or not coalesce(current_level(), 0) between 1 and 5 then return false; end if;
  if p_stack = 'planning_funding' and p_screen = 'Plans' then
    return _pf_can('planning.plan.manage')
        or exists (select 1 from org_units u where u.kind in ('campus', 'department') and _pf_leads(u.id));
  elsif p_stack = 'planning_funding' and p_screen = 'Committees' then
    return _pf_can('planning.committee.manage')
        or exists (select 1 from org_units u where u.kind = 'campus' and _pf_leads(u.id));
  elsif p_stack = 'planning_funding' and p_screen = 'Evidence' then
    return exists (select 1 from fp_requirements r join fp_grants g on g.id = r.grant_id
                    where g.status = 'Active' and (r.responsible = me or _pf_leads(r.unit)))
        or exists (select 1 from fp_requirements r where r.status in ('Submitted', 'Resubmitted', 'Under review')
                      and check_authority(me, 'federal.evidence.review', 'federal_programs', null, array[r.submitted_by]) is null);
  elsif p_stack = 'public_information' and p_screen = 'Department work' then
    return exists (select 1 from pir_assignments x where x.status <> 'Cancelled' and _pir_answers_for(x));
  end if;
  return false;
end $$;

revoke all on function _pp_f(text, text, text, boolean, jsonb, jsonb, text), _pp_o(text[], text[]), _pp_people(jsonb),
  _pp_a(text, text, text, jsonb, jsonb, text, text, text, text, text), _pp_r(text, text, text, text, text, text), _pp_facts(text[]),
  _pp_l(text, text, text), _pp_open(text, jsonb), _pp_t(text, text, text, text), _pp_s(text, jsonb, text, text), _pp_d(jsonb), _pp_w(jsonb),
  _pp_n(jsonb), _pp_m(jsonb), _pp_val(jsonb, text), _pp_plural(bigint, text, text), _pp_yn(text, text, text), _pp_may(text, text)
  from public, anon, authenticated;

-- ================================================================================================ Planning and Funding
-- The plan's chain, said once at the top of a plan, as on the website.
create or replace function _pp_pf_sample(o jsonb) returns text
language sql immutable set search_path = public as $$
  select case when coalesce((o ->> 'sample')::boolean, false)
              then 'These plans, numbers and names are made up for the demo. They are sample data.' end
$$;

-- A plan's row, as the website's plan tables list it.
create or replace function _pp_pf_plan_row(p jsonb) returns jsonb
language sql stable set search_path = public as $$
  select _pp_r(p ->> 'id', (p ->> 'title') || case when (p ->> 'version')::int > 1 then ', version ' || (p ->> 'version') else '' end,
               concat_ws(' · ', p ->> 'unit_name', p ->> 'school_year', 'Owner: ' || coalesce(p ->> 'owner_name', 'no one')),
               _pp_m(p -> 'planned'), p ->> 'status',
               case p ->> 'status' when 'Approved' then 'ok' when 'Submitted' then 'warn' when 'Returned' then 'bad' end)
         || jsonb_build_object('badge', case when (p ->> 'sample')::boolean then 'Sample data' end,
                               'facts', _pp_facts('Objectives', p ->> 'objectives', 'Strategies', p ->> 'strategies', 'Planned', _pp_m(p -> 'planned')),
                               'open', _pp_open('Plans', jsonb_build_object('plan', p ->> 'id')))
$$;

-- Where an objective stands, with the numbers it was worked out from, as the website says it.
create or replace function _pp_pf_standing(o jsonb) returns text
language sql stable set search_path = public as $$
  select case when jsonb_array_length(coalesce(o -> 'still_needs', '[]')) > 0
              then 'Not measurable yet. Still needs ' || (select string_agg(x #>> '{}', '; ') from jsonb_array_elements(o -> 'still_needs') x) || '.'
              when coalesce(o #>> '{standing,label}', 'Not measured') = 'Not measured' then 'Not measured. No measurement has been recorded.'
              else (o #>> '{standing,label}') || '. ' || coalesce(_pp_val(o #> '{standing,latest}', o ->> 'unit'), '') || ' on '
                   || coalesce(_pp_d(o #> '{standing,latest_on}'), '') || ': '
                   || round(coalesce((o #>> '{standing,progress}')::numeric, 0) * 100) || '% of the way from baseline to target'
                   || case when o #> '{standing,elapsed}' is not null and jsonb_typeof(o #> '{standing,elapsed}') = 'number'
                           then ', with ' || round((o #>> '{standing,elapsed}')::numeric * 100) || '% of the time gone' else '' end || '.' end
$$;

create or replace function _pp_pf_tone(p_label text) returns text
language sql immutable set search_path = public as $$
  select case when p_label in ('Met', 'On track') then 'ok' when p_label = 'Behind' then 'bad' else 'warn' end
$$;

-- The website's measurement form (Record a measurement).
create or replace function _pp_pf_measure(o jsonb) returns jsonb
language sql stable set search_path = public as $$
  select _pp_a('measure:' || (o ->> 'id'), 'Record a measurement', 'pf_record_measurement', jsonb_build_object('p_objective', o ->> 'id'),
           jsonb_build_array(_pp_f('p_value', 'Value' || coalesce(' (' || nullif(o ->> 'unit', '') || ')', ''), 'number', true),
                             _pp_f('p_on_date', 'Measured on', 'date', true, to_jsonb((now() at time zone _tz())::date)),
                             _pp_f('p_note', 'Where the number comes from')),
           (o ->> 'statement') || ' Baseline ' || coalesce(_pp_val(o -> 'baseline', o ->> 'unit'), '—') || ', target '
             || coalesce(_pp_val(o -> 'target', o ->> 'unit'), '—') || '. Measurements are added, never changed.',
           'Recorded.')
$$;

-- ------------------------------------------------------------------------------------------------ Overview
create or replace function _pp_pf_overview(a jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare o jsonb := pf_overview(); st jsonb; bs jsonb;
begin
  if o is null or not coalesce((o ->> 'allowed')::boolean, true) then
    return coalesce(o, '{}') || jsonb_build_object('allowed', false, 'reason', coalesce(o ->> 'reason', 'Your role does not include Planning and Funding.'));
  end if;
  st := coalesce(o -> 'by_standing', '{}'); bs := coalesce(o -> 'by_status', '{}');
  return jsonb_build_object('allowed', true, 'title', 'Planning and funding overview',
    'intro', concat_ws(' ', 'One record from a district priority to a measured outcome: priority, goal, objective, strategy, action step, person, funding, outcome.', _pp_pf_sample(o)),
    'tiles', jsonb_build_array(
      _pp_t('Waiting for approval', coalesce(bs ->> 'Submitted', '0'), format('%s approved, %s in draft', coalesce(bs ->> 'Approved', '0'),
            coalesce((bs ->> 'Draft')::int, 0) + coalesce((bs ->> 'Returned')::int, 0)), case when coalesce((bs ->> 'Submitted')::int, 0) > 0 then 'warn' else 'ok' end),
      _pp_t('Objectives on track or met', (coalesce((st ->> 'On track')::int, 0) + coalesce((st ->> 'Met')::int, 0))::text, 'of ' || coalesce(o ->> 'objectives', '0') || ' objectives', 'ok'),
      _pp_t('Objectives behind', coalesce(st ->> 'Behind', '0'),
            (coalesce((st ->> 'Not measured')::int, 0) + coalesce((st ->> 'Not measurable yet')::int, 0)) || ' not measured yet',
            case when coalesce((st ->> 'Behind')::int, 0) > 0 then 'bad' else 'ok' end),
      _pp_t('Need a new measurement', coalesce(o ->> 'stale', '0'), 'no recent measurement', case when coalesce((o ->> 'stale')::int, 0) > 0 then 'warn' else 'ok' end),
      _pp_t('Strategies with no funding', coalesce(o ->> 'unfunded', '0'), 'of ' || coalesce(o ->> 'strategies', '0') || ' strategies',
            case when coalesce((o ->> 'unfunded')::int, 0) > 0 then 'warn' else 'ok' end),
      _pp_t('Planned funding', _pp_m(o -> 'planned'), 'planned, not spent'),
      _pp_t('Action steps overdue', coalesce(o ->> 'overdue', '0'), 'open past their due date', case when coalesce((o ->> 'overdue')::int, 0) > 0 then 'bad' else 'ok' end)),
    'sections', jsonb_build_array(
      case when coalesce((o ->> 'can_approve')::boolean, false) and jsonb_array_length(coalesce(o -> 'waiting', '[]')) > 0 then
        _pp_s('Waiting for your decision', (select jsonb_agg(_pp_r(w ->> 'id', w ->> 'title', 'Submitted ' || coalesce(_pp_d(w -> 'submitted_at'), '') || coalesce(' · Owner: ' || (w ->> 'owner_name'), ''), null, 'Open and decide', 'warn')
                                                        || jsonb_build_object('open', _pp_open('Plans', jsonb_build_object('plan', w ->> 'id'))))
                                             from jsonb_array_elements(o -> 'waiting') w)) end,
      _pp_s('Assigned to you', (select jsonb_agg(_pp_r(m ->> 'id', m ->> 'title', concat_ws(' · ', m ->> 'kind', m ->> 'plan_title'),
                                                       null, case when m ->> 'due' is not null then case when (m ->> 'late')::boolean then 'Late. ' else '' end || 'Due ' || _pp_d(m -> 'due') end,
                                                       case when (m ->> 'late')::boolean then 'bad' end)
                                                 || jsonb_build_object('due', m ->> 'due', 'open', _pp_open('Plans', jsonb_build_object('plan', m ->> 'plan'))))
                                  from jsonb_array_elements(coalesce(o -> 'mine', '[]')) m), 'Nothing is assigned to you.'),
      _pp_s('Plans', (select jsonb_agg(_pp_pf_plan_row(p)) from jsonb_array_elements(coalesce(o -> 'plans', '[]')) p), 'No plans yet.')));
end $$;

-- ------------------------------------------------------------------------------------------------ Plans
create or replace function _pp_pf_plans(a jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare o jsonb := pf_plan_list(); whats jsonb;
begin
  if o is null or not coalesce((o ->> 'allowed')::boolean, true) then
    return jsonb_build_object('allowed', false, 'reason', coalesce(o ->> 'reason', 'Your role does not include Planning and Funding.'));
  end if;
  whats := (case when coalesce((o ->> 'office')::boolean, false)
                 then jsonb_build_array(jsonb_build_object('value', jsonb_build_object('p_kind', 'District', 'p_unit', null), 'label', 'The district')) else '[]' end)
           || coalesce((select jsonb_agg(jsonb_build_object('value', jsonb_build_object('p_kind', case when u ->> 'kind' = 'campus' then 'Campus' else 'Department' end, 'p_unit', u ->> 'id'),
                                                            'label', (u ->> 'name') || case when u ->> 'kind' = 'campus' then ' (campus)' else ' (department)' end) order by i)
                          from jsonb_array_elements(coalesce(o -> 'units', '[]')) with ordinality e(u, i)), '[]');
  return jsonb_build_object('allowed', true, 'title', 'Plans',
    'intro', 'District, campus and department improvement plans. You see the plans you lead or have work in, and every approved plan.',
    'actions', case when jsonb_array_length(whats) > 0 then jsonb_build_array(
        _pp_a('start', 'Start a plan', 'pf_create_plan', jsonb_build_object('p_title', null, 'p_owner', null),
              jsonb_build_array(_pp_f('', 'Plan for', 'select', true, whats -> 0 -> 'value', whats) || jsonb_build_object('merge', true),
                                _pp_f('p_school_year', 'School year', 'text', true, to_jsonb(o ->> 'this_year'), null, 'Written like 2026-27.')),
              'Educ. Code 11.252(a): the superintendent develops the district plan with the district-level committee. 11.253(c): the principal develops the campus plan with the campus-level committee.',
              'Plan started.', null, 'primary') || jsonb_build_object('opens', jsonb_build_object('screen', 'Plans', 'key', 'plan', 'from', 'id')))
      else '[]'::jsonb end,
    'sections', jsonb_build_array(_pp_s('Plans', (select jsonb_agg(_pp_pf_plan_row(p)) from jsonb_array_elements(coalesce(o -> 'plans', '[]')) p), 'No plans yet.')));
end $$;

-- ------------------------------------------------------------------------------------------------ one plan
create or replace function _pp_pf_plan(a jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare id_ uuid; p jsonb; more jsonb; com jsonb; e boolean; l boolean; me text; reqs jsonb; law jsonb; who jsonb; secs jsonb := '[]'; acts jsonb := '[]';
        flow text; g jsonb; o jsonb; s jsonb; rows jsonb; fy int; cats text[] := array['Student achievement', 'Student growth', 'Attendance', 'Discipline',
        'Graduation and dropout', 'Demographics', 'Special populations', 'Staffing', 'Stakeholder feedback', 'Campus processes', 'Program evaluation', 'Other'];
        need_fields jsonb; versions jsonb;
begin
  begin id_ := (a ->> 'plan')::uuid; exception when others then id_ := null; end;
  p := case when id_ is null then null else pf_plan(id_) end;
  if p is null or not coalesce((p ->> 'allowed')::boolean, true) then
    return jsonb_build_object('allowed', false, 'reason', 'This plan is not one you can open, or it does not exist.');
  end if;
  more := coalesce(pf_plan_more(id_), '{}'); com := coalesce(pf_plan_committee(id_), '{}');
  e := coalesce((p ->> 'can_edit')::boolean, false); l := coalesce((p ->> 'leads')::boolean, false); me := p ->> 'me';
  reqs := coalesce(p -> 'requirements', '[]');
  law := (select coalesce(jsonb_agg(jsonb_build_object('value', r ->> 'code', 'label', (r ->> 'label') || ' (Educ. Code ' || (r ->> 'cite') || ')') order by i), '[]')
            from jsonb_array_elements(reqs) with ordinality x(r, i));
  who := _pp_people(p -> 'people');
  fy := 2000 + coalesce(nullif(substr(p ->> 'school_year', 6), '')::int, 0);
  flow := case p ->> 'status'
    when 'Approved' then format('Approved by %s on %s and sealed. Fingerprint %s. A change is a new version.', coalesce(p ->> 'approved_by', ''), coalesce(_pp_d(p -> 'approved_at'), ''), left(coalesce(p ->> 'sha256', ''), 12))
    when 'Superseded' then format('This is version %s, replaced by a newer version. It is kept as it was approved, fingerprint %s, and does not change.', p ->> 'version', left(coalesce(p ->> 'sha256', ''), 12))
    when 'Submitted' then format('Submitted by %s on %s. It is approved by someone other than the person who submitted it.', coalesce(p ->> 'submitted_by', ''), coalesce(_pp_d(p -> 'submitted_at'), ''))
    when 'Returned' then 'Returned: ' || coalesce(p ->> 'return_reason', '')
    else 'A draft decides nothing. Submit it when the list below is clear.' end;

  -- Where it stands, and what is still missing before it can be submitted.
  rows := jsonb_build_array(_pp_r('flow', p ->> 'status', flow, null, null, case p ->> 'status' when 'Approved' then 'ok' when 'Returned' then 'bad' when 'Submitted' then 'warn' end));
  if more -> 'draft_version' is not null and jsonb_typeof(more -> 'draft_version') = 'object' then
    rows := rows || jsonb_build_array(_pp_r('draft', 'New version in draft', format('Version %s is being drafted. This version stays in force until that one is approved.', more #>> '{draft_version,version}'), null, null, 'warn')
                                      || jsonb_build_object('open', _pp_open('Plans', jsonb_build_object('plan', more #>> '{draft_version,id}'))));
  end if;
  if p ->> 'revises' is not null then
    rows := rows || jsonb_build_array(_pp_r('revises', 'Version ' || (p ->> 'version'), 'An earlier version is kept as it was approved.')
                                      || jsonb_build_object('open', _pp_open('Plans', jsonb_build_object('plan', p ->> 'revises'))));
  end if;
  if more ->> 'copied_from' is not null then
    rows := rows || jsonb_build_array(_pp_r('copied', 'Copied forward from ' || coalesce(more ->> 'copied_from_title', 'last year''s plan'),
                                            'Dates and fiscal years were moved a year. Check each baseline against this year''s data before submitting.')
                                      || jsonb_build_object('open', _pp_open('Plans', jsonb_build_object('plan', more ->> 'copied_from'))));
  end if;
  if p ->> 'board_action' is not null then
    rows := rows || jsonb_build_array(_pp_r('board', 'Board action recorded', (p ->> 'board_action') || ', ' || coalesce(_pp_d(p -> 'board_action_on'), ''))
                                      || jsonb_build_object('facts', _pp_facts('Law', 'Educ. Code 11.251(a) has the board approve performance objectives each year.')));
  end if;
  if e or p ->> 'status' = 'Submitted' then
    if jsonb_array_length(coalesce(p -> 'gaps', '[]')) > 0 then
      rows := rows || (select jsonb_agg(_pp_r('gap:' || i, 'Before it can be submitted', x #>> '{}', null, 'Missing', 'bad')) from jsonb_array_elements(p -> 'gaps') with ordinality y(x, i));
    else
      rows := rows || jsonb_build_array(_pp_r('nogaps', 'Nothing is missing', 'Every objective is measurable and every strategy has a responsible person.', null, null, 'ok'));
    end if;
  end if;
  if not e and p ->> 'edit_note' is not null and p ->> 'status' <> 'Approved' then
    rows := rows || jsonb_build_array(_pp_r('note', 'Who edits it', p ->> 'edit_note'));
  end if;
  secs := secs || jsonb_build_array(_pp_s('Where this plan stands', rows));

  -- The plan's own steps.
  if e and jsonb_array_length(coalesce(p -> 'gaps', '[]')) = 0 then
    acts := acts || jsonb_build_array(_pp_a('submit', 'Submit for approval', 'pf_submit_plan', jsonb_build_object('p_id', id_), '[]', null, 'Submitted for approval.', 'Submit this plan for approval?', 'primary'));
  end if;
  if coalesce((p ->> 'can_approve')::boolean, false) then
    acts := acts || jsonb_build_array(
      _pp_a('approve', 'Approve and seal', 'pf_decide_plan', jsonb_build_object('p_id', id_, 'p_approve', true, 'p_reason', null), '[]', null, 'Approved and sealed.',
            'Approve this plan? Its needs, goals, objectives, strategies and planned funding are sealed and cannot be edited afterwards.', 'primary'),
      _pp_a('return', 'Return with a reason', 'pf_decide_plan', jsonb_build_object('p_id', id_, 'p_approve', false),
            jsonb_build_array(_pp_f('p_reason', 'What needs to change', 'long', true)), 'The person who submitted it reads this.', 'Returned.', null, 'destructive'));
  end if;
  if coalesce((p ->> 'can_board')::boolean, false) and p ->> 'status' <> 'Superseded' then
    acts := acts || jsonb_build_array(_pp_a('board', 'Record the board''s action', 'pf_record_board_action', jsonb_build_object('p_id', id_),
            jsonb_build_array(_pp_f('p_action', 'The action, as the minutes read', 'text', true, to_jsonb(p ->> 'board_action')),
                              _pp_f('p_on', 'Meeting date', 'date', true, p -> 'board_action_on')),
            'Educ. Code 11.251(a): the board approves district and campus performance objectives each year. This records that it did; it does not hold the plan back.', 'Saved.'));
  end if;
  if coalesce((more ->> 'can_revise')::boolean, false) then
    acts := acts || jsonb_build_array(_pp_a('revise', 'Start a new version', 'pf_revise_plan', jsonb_build_object('p_id', id_), '[]', null, 'New version started.',
            'Start a new version? You get a draft copy to change. This version stays in force and sealed until the new one is approved; then the action steps, measurements and reviews move to it.')
            || jsonb_build_object('opens', jsonb_build_object('screen', 'Plans', 'key', 'plan', 'from', 'id')));
  end if;
  if coalesce((more ->> 'can_copy_forward')::boolean, false) then
    acts := acts || jsonb_build_array(_pp_a('forward', 'Copy to next year', 'pf_copy_plan_forward', jsonb_build_object('p_id', id_), '[]', null, 'Copied to next year.',
            'Copy this plan to next school year as a draft? Dates and fiscal years move a year. This year''s plan and its measurements are not touched.')
            || jsonb_build_object('opens', jsonb_build_object('screen', 'Plans', 'key', 'plan', 'from', 'id')));
  end if;
  if e then
    acts := acts || jsonb_build_array(
      _pp_a('addneed', 'Add a finding', 'pf_save_need', jsonb_build_object('p_plan', id_, 'p_id', null),
            jsonb_build_array(_pp_f('p_fields.category', 'Category', 'select', true, '"Student achievement"', _pp_o(cats)),
                              _pp_f('p_fields.kind', 'Need or strength', 'select', true, '"Need"', _pp_o(array['Need', 'Strength'])),
                              _pp_f('p_fields.statement', 'What the data shows', 'long', true, null, null, 'About groups of students or staff. Never name a student.'),
                              _pp_f('p_fields.data_source', 'Where it comes from', 'text', true, null, null, 'The report, assessment or survey. A finding with no source is not kept.'),
                              _pp_f('p_fields.root_cause', 'Root cause, if known'),
                              _pp_f('p_fields.priority', 'A priority need', 'toggle', false, 'false')), null, 'Saved.', null, null, 'Add'),
      _pp_a('addgoal', 'Add a goal', 'pf_save_goal', jsonb_build_object('p_plan', id_, 'p_id', null),
            jsonb_build_array(_pp_f('p_fields.title', 'Goal', 'text', true), _pp_f('p_fields.description', 'Description', 'long'),
                              _pp_f('p_fields.priority', 'District priority it serves', 'select', false, '""',
                                    '[{"value": "", "label": "None"}]'::jsonb || coalesce((select jsonb_agg(jsonb_build_object('value', x ->> 'id', 'label', x ->> 'name')) from jsonb_array_elements(coalesce(p -> 'priorities', '[]')) x), '[]')))
            || case when p ->> 'kind' = 'District'
                    then jsonb_build_array(_pp_f('p_fields.required_for_campuses', 'Required for every campus', 'toggle', false, 'false', null, 'Every campus plan carries a goal under it.'))
                    else jsonb_build_array(_pp_f('p_fields.supports', 'District goal it supports', 'select', false, '""',
                                                 '[{"value": "", "label": "None"}]'::jsonb || coalesce((select jsonb_agg(jsonb_build_object('value', x ->> 'id', 'label', (x ->> 'title') || case when (x ->> 'required')::boolean then ' (required)' else '' end)) from jsonb_array_elements(coalesce(p -> 'district_goals', '[]')) x), '[]'))) end,
            null, 'Saved.', null, null, 'Add'));
  end if;

  -- Needs assessment.
  rows := coalesce((select jsonb_agg(
      _pp_r(n ->> 'id', n ->> 'category', n ->> 'statement', null, (n ->> 'kind') || case when (n ->> 'priority')::boolean then ', a priority' else '' end,
            case when n ->> 'kind' = 'Strength' then 'ok' else 'warn' end)
      || jsonb_build_object('facts', _pp_facts('Source', n ->> 'data_source', 'Root cause', n ->> 'root_cause',
                                               'Points at', (select string_agg('Educ. Code ' || coalesce((select r ->> 'cite' from jsonb_array_elements(reqs) r where r ->> 'code' = c #>> '{}'), c #>> '{}'), '; ') from jsonb_array_elements(coalesce(n -> 'addresses', '[]')) c)),
                            'actions', case when e then jsonb_build_array(
                               _pp_a('need:' || (n ->> 'id'), 'Edit', 'pf_save_need', jsonb_build_object('p_plan', id_, 'p_id', n ->> 'id'),
                                     jsonb_build_array(_pp_f('p_fields.category', 'Category', 'select', true, n -> 'category', _pp_o(cats)),
                                                       _pp_f('p_fields.kind', 'Need or strength', 'select', true, n -> 'kind', _pp_o(array['Need', 'Strength'])),
                                                       _pp_f('p_fields.statement', 'What the data shows', 'long', true, n -> 'statement', null, 'About groups of students or staff. Never name a student.'),
                                                       _pp_f('p_fields.data_source', 'Where it comes from', 'text', true, n -> 'data_source'),
                                                       _pp_f('p_fields.root_cause', 'Root cause, if known', 'text', false, n -> 'root_cause'),
                                                       _pp_f('p_fields.priority', 'A priority need', 'toggle', false, coalesce(n -> 'priority', 'false'))), null, 'Saved.'))
                               || case when jsonb_array_length(law) > 0 then jsonb_build_array(_pp_a('needlaw:' || (n ->> 'id'), 'What the law asks', 'pf_set_addresses',
                                     jsonb_build_object('p_kind', 'need', 'p_id', n ->> 'id'), jsonb_build_array(_pp_f('p_codes', 'What this addresses', 'multi', false, coalesce(n -> 'addresses', '[]'), law)),
                                     'It records what you pointed at. It does not decide whether the plan meets the law.', 'Saved.')) else '[]' end
                             else '[]' end))
      from jsonb_array_elements(coalesce(p -> 'needs', '[]')) n), '[]');
  secs := secs || jsonb_build_array(_pp_s('Needs assessment', rows, 'No findings yet. Each finding names the data it comes from.'));

  -- Goals, objectives and strategies: one section for each goal.
  for g in select x from jsonb_array_elements(coalesce(p -> 'goals', '[]')) x loop
    rows := jsonb_build_array(_pp_r(g ->> 'id', g ->> 'title', g ->> 'description', null,
                                    case when (g ->> 'required_for_campuses')::boolean then 'Required for every campus' end)
      || jsonb_build_object('facts', _pp_facts('Priority', g ->> 'priority_name', 'Supports the district goal', g ->> 'supports_title'),
                            'actions', case when e then jsonb_build_array(
                               _pp_a('goal:' || (g ->> 'id'), 'Edit goal', 'pf_save_goal', jsonb_build_object('p_plan', id_, 'p_id', g ->> 'id'),
                                     jsonb_build_array(_pp_f('p_fields.title', 'Goal', 'text', true, g -> 'title'), _pp_f('p_fields.description', 'Description', 'long', false, g -> 'description'),
                                                       _pp_f('p_fields.priority', 'District priority it serves', 'select', false, coalesce(g -> 'priority', '""'),
                                                             '[{"value": "", "label": "None"}]'::jsonb || coalesce((select jsonb_agg(jsonb_build_object('value', x ->> 'id', 'label', x ->> 'name')) from jsonb_array_elements(coalesce(p -> 'priorities', '[]')) x), '[]')))
                                     || case when p ->> 'kind' = 'District'
                                             then jsonb_build_array(_pp_f('p_fields.required_for_campuses', 'Required for every campus', 'toggle', false, coalesce(g -> 'required_for_campuses', 'false')))
                                             else jsonb_build_array(_pp_f('p_fields.supports', 'District goal it supports', 'select', false, coalesce(g -> 'supports', '""'),
                                                                          '[{"value": "", "label": "None"}]'::jsonb || coalesce((select jsonb_agg(jsonb_build_object('value', x ->> 'id', 'label', x ->> 'title')) from jsonb_array_elements(coalesce(p -> 'district_goals', '[]')) x), '[]'))) end,
                                     null, 'Saved.'),
                               _pp_a('addobj:' || (g ->> 'id'), 'Add an objective', 'pf_save_objective', jsonb_build_object('p_goal', g ->> 'id', 'p_id', null),
                                     jsonb_build_array(_pp_f('p_fields.statement', 'Objective', 'long', true, null, null, 'For example: raise grade 3 reading at Meets or above from 58 percent to 70 percent.'),
                                                       _pp_f('p_fields.baseline', 'Baseline: where things stand', 'number'), _pp_f('p_fields.target', 'Target: the number to reach', 'number'),
                                                       _pp_f('p_fields.unit', 'Unit', 'text', false, '"%"', null, '%, days, students'), _pp_f('p_fields.measure', 'How it is measured'),
                                                       _pp_f('p_fields.population', 'Which students or staff', 'text', false, null, null, 'A group. Never a named student.'),
                                                       _pp_f('p_fields.owner', 'Responsible person', 'select', false, '""', '[{"value": "", "label": "Choose"}]'::jsonb || who),
                                                       _pp_f('p_fields.starts_on', 'Start', 'date'), _pp_f('p_fields.due_on', 'Reach it by', 'date')),
                                     'An objective is measurable when it has a baseline, a target, a measure, a group, a date and a responsible person. Save what you have; the plan lists what is missing.', 'Saved.'))
                             else '[]' end));
    for o in select x from jsonb_array_elements(coalesce(g -> 'objectives', '[]')) x loop
      rows := rows || jsonb_build_array(_pp_r(o ->> 'id', o ->> 'statement', _pp_pf_standing(o), null,
                                              case when jsonb_array_length(coalesce(o -> 'still_needs', '[]')) > 0 then 'Not measurable yet' else coalesce(o #>> '{standing,label}', 'Not measured') end,
                                              case when jsonb_array_length(coalesce(o -> 'still_needs', '[]')) > 0 then 'warn' else _pp_pf_tone(o #>> '{standing,label}') end)
        || jsonb_build_object('kind', 'Objective',
             'facts', _pp_facts('Baseline', _pp_val(o -> 'baseline', o ->> 'unit'), 'Target', _pp_val(o -> 'target', o ->> 'unit'), 'By', _pp_d(o -> 'due_on'),
                                'Measured by', o ->> 'measure', 'For', o ->> 'population', 'Responsible', o ->> 'owner_name',
                                'Points at', (select string_agg('Educ. Code ' || coalesce((select r ->> 'cite' from jsonb_array_elements(reqs) r where r ->> 'code' = c #>> '{}'), c #>> '{}'), '; ') from jsonb_array_elements(coalesce(o -> 'addresses', '[]')) c)),
             'lines', coalesce((select jsonb_agg(_pp_l(_pp_d(m -> 'on_date'), concat_ws(' · ', m ->> 'note', m ->> 'by'), _pp_val(m -> 'value', o ->> 'unit')) order by m ->> 'on_date' desc)
                                  from jsonb_array_elements(coalesce(o -> 'measurements', '[]')) m), '[]')
                      || coalesce((select jsonb_agg(_pp_l(coalesce(r ->> 'window_name', (r ->> 'kind') || ' review'),
                                                          concat_ws(' · ', 'Expected ' || _pp_val(r -> 'expected', o ->> 'unit'), 'Latest on file ' || _pp_val(r -> 'actual', o ->> 'unit'),
                                                                    'Implementation ' || (r ->> 'implementation'), 'Evidence: ' || (r ->> 'evidence'), 'Obstacles: ' || (r ->> 'obstacles'),
                                                                    'Corrective actions: ' || (r ->> 'corrective'), 'Recommended changes: ' || (r ->> 'changes'),
                                                                    case when r ->> 'status' = 'Filed' then 'Filed ' || _pp_d(r -> 'filed_at') || ' by ' || coalesce(r ->> 'reviewer', '') else 'Draft, not filed' end),
                                                          r ->> 'status'))
                                     from jsonb_array_elements(coalesce(more -> 'reviews', '[]')) r where r ->> 'objective' = o ->> 'id'), '[]'),
             'actions', (case when e then jsonb_build_array(
                           _pp_a('obj:' || (o ->> 'id'), 'Edit', 'pf_save_objective', jsonb_build_object('p_goal', g ->> 'id', 'p_id', o ->> 'id'),
                                 jsonb_build_array(_pp_f('p_fields.statement', 'Objective', 'long', true, o -> 'statement'),
                                                   _pp_f('p_fields.baseline', 'Baseline: where things stand', 'number', false, o -> 'baseline'), _pp_f('p_fields.target', 'Target: the number to reach', 'number', false, o -> 'target'),
                                                   _pp_f('p_fields.unit', 'Unit', 'text', false, coalesce(o -> 'unit', '""'), null, '%, days, students'), _pp_f('p_fields.measure', 'How it is measured', 'text', false, o -> 'measure'),
                                                   _pp_f('p_fields.population', 'Which students or staff', 'text', false, o -> 'population', null, 'A group. Never a named student.'),
                                                   _pp_f('p_fields.owner', 'Responsible person', 'select', false, coalesce(o -> 'owner', '""'), '[{"value": "", "label": "Choose"}]'::jsonb || who),
                                                   _pp_f('p_fields.starts_on', 'Start', 'date', false, o -> 'starts_on'), _pp_f('p_fields.due_on', 'Reach it by', 'date', false, o -> 'due_on')),
                                 null, 'Saved.'),
                           _pp_a('addstr:' || (o ->> 'id'), 'Add a strategy', 'pf_save_strategy', jsonb_build_object('p_objective', o ->> 'id', 'p_id', null),
                                 jsonb_build_array(_pp_f('p_fields.description', 'Strategy', 'long', true),
                                                   _pp_f('p_fields.owner', 'Responsible person', 'select', false, '""', '[{"value": "", "label": "Choose"}]'::jsonb || who),
                                                   _pp_f('p_fields.department', 'Supporting department'), _pp_f('p_fields.starts_on', 'Start', 'date'), _pp_f('p_fields.ends_on', 'End', 'date'),
                                                   _pp_f('p_fields.monitoring', 'When it is monitored', 'text', false, null, null, 'For example: every six weeks.'),
                                                   _pp_f('p_fields.formative', 'What shows it is working')), null, 'Saved.'))
                         else '[]' end)
                      || case when jsonb_array_length(coalesce(o -> 'still_needs', '[]')) = 0 and (l or o ->> 'owner' = me) then jsonb_build_array(_pp_pf_measure(o)) else '[]' end
                      || case when e and jsonb_array_length(law) > 0 then jsonb_build_array(_pp_a('objlaw:' || (o ->> 'id'), 'What the law asks', 'pf_set_addresses',
                               jsonb_build_object('p_kind', 'objective', 'p_id', o ->> 'id'), jsonb_build_array(_pp_f('p_codes', 'What this addresses', 'multi', false, coalesce(o -> 'addresses', '[]'), law)),
                               'It records what you pointed at. It does not decide whether the plan meets the law.', 'Saved.')) else '[]' end));
      for s in select x from jsonb_array_elements(coalesce(o -> 'strategies', '[]')) x loop
        rows := rows || jsonb_build_array(_pp_r(s ->> 'id', s ->> 'description', 'Strategy under: ' || left(o ->> 'statement', 80), _pp_m(s -> 'planned'), s ->> 'status',
                                                case s ->> 'status' when 'Done' then 'ok' when 'Stopped' then 'bad' end)
          || jsonb_build_object('kind', 'Strategy',
               'facts', _pp_facts('Responsible', coalesce(s ->> 'owner_name', 'no one yet'), 'Department', s ->> 'department',
                                  'Dates', case when s ->> 'starts_on' is not null or s ->> 'ends_on' is not null then concat_ws(' to ', _pp_d(s -> 'starts_on'), _pp_d(s -> 'ends_on')) end,
                                  'Monitored', s ->> 'monitoring', 'Formative check', s ->> 'formative', 'Planned in all', _pp_m(s -> 'planned'),
                                  'Points at', (select string_agg('Educ. Code ' || coalesce((select r ->> 'cite' from jsonb_array_elements(reqs) r where r ->> 'code' = c #>> '{}'), c #>> '{}'), '; ') from jsonb_array_elements(coalesce(s -> 'addresses', '[]')) c)),
               'lines', coalesce((select jsonb_agg(_pp_l((f ->> 'source') || ', planned for ' || (f ->> 'fiscal_year'),
                                                         concat_ws(' · ', 'Account ' || (f ->> 'account_key'), 'Grant ' || (f ->> 'grant_ref'), f ->> 'note'), _pp_m(f -> 'planned')))
                                    from jsonb_array_elements(coalesce(s -> 'funding', '[]')) f), '[]')
                        || coalesce((select jsonb_agg(_pp_l(a2 ->> 'title', concat_ws(' · ', coalesce(a2 ->> 'owner_name', 'unassigned'), 'due ' || _pp_d(a2 -> 'due_on'), a2 ->> 'note'),
                                                            case when a2 ->> 'status' = 'Done' then 'Done' when (a2 ->> 'late')::boolean then 'Late' else 'Open' end))
                                       from jsonb_array_elements(coalesce(s -> 'actions', '[]')) a2), '[]'),
               'actions', (case when e then jsonb_build_array(
                             _pp_a('str:' || (s ->> 'id'), 'Edit', 'pf_save_strategy', jsonb_build_object('p_objective', o ->> 'id', 'p_id', s ->> 'id'),
                                   jsonb_build_array(_pp_f('p_fields.description', 'Strategy', 'long', true, s -> 'description'),
                                                     _pp_f('p_fields.owner', 'Responsible person', 'select', false, coalesce(s -> 'owner', '""'), '[{"value": "", "label": "Choose"}]'::jsonb || who),
                                                     _pp_f('p_fields.department', 'Supporting department', 'text', false, s -> 'department'),
                                                     _pp_f('p_fields.starts_on', 'Start', 'date', false, s -> 'starts_on'), _pp_f('p_fields.ends_on', 'End', 'date', false, s -> 'ends_on'),
                                                     _pp_f('p_fields.monitoring', 'When it is monitored', 'text', false, s -> 'monitoring'),
                                                     _pp_f('p_fields.formative', 'What shows it is working', 'text', false, s -> 'formative')), null, 'Saved.'),
                             _pp_a('fund:' || (s ->> 'id'), 'Add planned funding', 'pf_save_funding', jsonb_build_object('p_strategy', s ->> 'id'),
                                   jsonb_build_array(_pp_f('p_source', 'Funding source', 'text', true, '"General Fund"', null, 'General Fund, Title I, Part A, and so on.'),
                                                     _pp_f('p_planned', 'Planned amount', 'number', true), _pp_f('p_fiscal_year', 'Fiscal year', 'number', true, to_jsonb(fy)),
                                                     _pp_f('p_account_key', 'Account code, if known', 'text', false, null, null, 'The code as Business and Finance lists it.'),
                                                     _pp_f('p_grant_ref', 'Grant id, if there is one'), _pp_f('p_note', 'What it pays for')),
                                   'This is a plan, not a budget entry. It creates no purchase order and moves no money. Actual spending stays in Business and Finance.', 'Saved.'))
                           || case when jsonb_array_length(coalesce(s -> 'funding', '[]')) > 0 then jsonb_build_array(_pp_a('unfund:' || (s ->> 'id'), 'Withdraw planned funding', 'pf_withdraw_funding', '{}',
                                 jsonb_build_array(_pp_f('p_id', 'Which amount', 'select', true, s #> '{funding,0,id}',
                                   (select jsonb_agg(jsonb_build_object('value', f ->> 'id', 'label', _pp_m(f -> 'planned') || ', ' || (f ->> 'source') || ', ' || (f ->> 'fiscal_year'))) from jsonb_array_elements(s -> 'funding') f))),
                                 null, 'Withdrawn.', 'Withdraw this planned amount?', 'destructive')) else '[]' end
                           else '[]' end)
                        || case when l or s ->> 'owner' = me then jsonb_build_array(
                             _pp_a('act:' || (s ->> 'id'), 'Add an action step', 'pf_save_action', jsonb_build_object('p_strategy', s ->> 'id', 'p_id', null),
                                   jsonb_build_array(_pp_f('p_title', 'The step', 'text', true), _pp_f('p_owner', 'Who does it', 'select', false, null, '[{"value": null, "label": "Choose"}]'::jsonb || who),
                                                     _pp_f('p_due_on', 'Due', 'date')), null, 'Saved. The person is told.'),
                             _pp_a('sstatus:' || (s ->> 'id'), 'Set status', 'pf_set_strategy_status', jsonb_build_object('p_id', s ->> 'id'),
                                   jsonb_build_array(_pp_f('p_status', 'Status', 'select', true, s -> 'status', _pp_o(array['Not started', 'Under way', 'Done', 'Stopped']))), null, 'Saved.'))
                           else '[]' end
                        || coalesce((select jsonb_build_array(_pp_a('done:' || (s ->> 'id'), 'Mark a step done', 'pf_complete_action', '{}',
                                 jsonb_build_array(_pp_f('p_id', 'Which step', 'select', true, (array_agg(a2 -> 'id'))[1], jsonb_agg(jsonb_build_object('value', a2 ->> 'id', 'label', a2 ->> 'title'))),
                                                   _pp_f('p_note', 'What was done', 'long')), null, 'Done.'))
                                       from jsonb_array_elements(coalesce(s -> 'actions', '[]')) a2
                                      where a2 ->> 'status' = 'Open' and (l or a2 ->> 'owner' = me or s ->> 'owner' = me)
                                     having count(*) > 0), '[]')
                        || case when e and jsonb_array_length(law) > 0 then jsonb_build_array(_pp_a('strlaw:' || (s ->> 'id'), 'What the law asks', 'pf_set_addresses',
                                 jsonb_build_object('p_kind', 'strategy', 'p_id', s ->> 'id'), jsonb_build_array(_pp_f('p_codes', 'What this addresses', 'multi', false, coalesce(s -> 'addresses', '[]'), law)),
                                 'It records what you pointed at. It does not decide whether the plan meets the law.', 'Saved.')) else '[]' end));
      end loop;
    end loop;
    secs := secs || jsonb_build_array(_pp_s(g ->> 'title', rows));
  end loop;
  if jsonb_array_length(coalesce(p -> 'goals', '[]')) = 0 then secs := secs || jsonb_build_array(_pp_s('Goals, objectives and strategies', '[]', 'No goals yet.')); end if;

  -- What the law asks of this plan.
  if jsonb_array_length(reqs) > 0 then
    secs := secs || jsonb_build_array(_pp_s('What the law asks of this plan',
      (select jsonb_agg(_pp_r(r ->> 'code', r ->> 'label', r ->> 'asks', null,
                              case when r ->> 'addressed_by' is not null then (r ->> 'addressed_by') || ' pointed here' else 'Nothing points here' end,
                              case when r ->> 'addressed_by' is not null then 'ok' else 'warn' end)
                        || jsonb_build_object('facts', _pp_facts('Law', 'Educ. Code ' || (r ->> 'cite'))))
         from jsonb_array_elements(reqs) r), 'Nothing listed.',
      'Educ. Code ' || case when p ->> 'kind' = 'District' then '11.252(a)' else '11.253(d)' end || ', read on the State''s page on Dec 11, 2026. This shows what a person pointed a finding, objective or strategy at. It does not say the plan meets the law, and no attorney has reviewed the reading.'));
  end if;
  -- The committee and this plan.
  if com -> 'committee' is not null and jsonb_typeof(com -> 'committee') = 'object' or jsonb_array_length(coalesce(com -> 'actions', '[]')) > 0 then
    secs := secs || jsonb_build_array(_pp_s('The committee and this plan',
      coalesce((select jsonb_agg(_pp_r('cact:' || i, x ->> 'kind', x ->> 'detail', null, (x ->> 'meeting_kind') || ' meeting, ' || coalesce(_pp_d(x -> 'held_on'), '')))
                  from jsonb_array_elements(coalesce(com -> 'actions', '[]')) with ordinality y(x, i)), '[]')
      || case when jsonb_typeof(com -> 'committee') = 'object' then jsonb_build_array(_pp_r('committee', com #>> '{committee,name}', 'Open the committee')
                                                                         || jsonb_build_object('open', _pp_open('Committees', jsonb_build_object('committee', com #>> '{committee,id}')))) else '[]' end,
      'No committee action on this plan is recorded yet.',
      'Educ. Code ' || case when p ->> 'kind' = 'District' then '11.252(a): the superintendent develops the district plan with the district-level committee.'
                            else '11.253(e): the campus-level committee approves the parts of the campus plan that address campus staff development needs.' end));
  end if;
  -- Versions.
  versions := coalesce(more -> 'versions', '[]');
  if jsonb_array_length(versions) > 1 then
    secs := secs || jsonb_build_array(_pp_s('Versions', (select jsonb_agg(_pp_r(v ->> 'id', 'Version ' || (v ->> 'version') || case when v ->> 'id' = id_::text then ' (this one)' else '' end,
                                                                               case when v ->> 'approved_at' is not null then 'Approved ' || _pp_d(v -> 'approved_at') || ' by ' || coalesce(v ->> 'approved_by', '') end,
                                                                               null, case when v ->> 'status' = 'Approved' then 'In force' else v ->> 'status' end)
                                                                         || jsonb_build_object('facts', _pp_facts('Fingerprint', left(v ->> 'sha256', 12)),
                                                                                               'open', case when v ->> 'id' <> id_::text then _pp_open('Plans', jsonb_build_object('plan', v ->> 'id')) end))
                                                           from jsonb_array_elements(versions) v)));
  end if;
  return jsonb_build_object('allowed', true, 'title', p ->> 'title',
    'intro', concat_ws(' ', (p ->> 'status') || '. ' || case when p ->> 'kind' = 'District' then 'District plan' else (p ->> 'kind') || ' plan for ' || coalesce(p ->> 'unit_name', '') end
                            || ', ' || (p ->> 'school_year') || '. Owner: ' || coalesce(p ->> 'owner_name', 'no one') || '.',
                       case when (p ->> 'sample')::boolean then 'Sample data.' end),
    'actions', acts, 'sections', secs);
end $$;

-- ------------------------------------------------------------------------------------------------ Funding
create or replace function _pp_pf_funding(a jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare o jsonb := pf_funding_overview();
begin
  if o is null or not coalesce((o ->> 'allowed')::boolean, true) then return jsonb_build_object('allowed', false, 'reason', coalesce(o ->> 'reason', 'Your role does not include Planning and Funding.')); end if;
  return jsonb_build_object('allowed', true, 'title', 'Funding',
    'intro', concat_ws(' ', 'Money planned behind each strategy. These are planned amounts entered in the plans. Actual spending, encumbrances and balances stay in Business and Finance and are not connected to this screen yet.', case when (o ->> 'sample')::boolean then 'Sample data.' end),
    'tiles', jsonb_build_array(_pp_t('Planned in all', _pp_m(o -> 'planned'), 'across the plans you can see'),
                               _pp_t('Funding sources', jsonb_array_length(coalesce(o -> 'by_source', '[]'))::text),
                               _pp_t('Strategies with no funding', jsonb_array_length(coalesce(o -> 'unfunded', '[]'))::text, null,
                                     case when jsonb_array_length(coalesce(o -> 'unfunded', '[]')) > 0 then 'warn' else 'ok' end)),
    'sections', jsonb_build_array(
      _pp_s('By funding source', (select jsonb_agg(_pp_r('src:' || i, x ->> 'source', _pp_plural((x ->> 'lines')::bigint, 'line', 'lines'), _pp_m(x -> 'planned')))
                                    from jsonb_array_elements(coalesce(o -> 'by_source', '[]')) with ordinality y(x, i)), 'No funding planned yet.'),
      _pp_s('By plan', (select jsonb_agg(_pp_r('plan:' || (x ->> 'plan'), x ->> 'title', concat_ws(' · ', x ->> 'unit_name', x ->> 'school_year'), _pp_m(x -> 'planned'))
                                         || jsonb_build_object('open', _pp_open('Plans', jsonb_build_object('plan', x ->> 'plan'))))
                          from jsonb_array_elements(coalesce(o -> 'by_plan', '[]')) x), 'No funding planned yet.'),
      _pp_s('Every planned line', (select jsonb_agg(_pp_r(x ->> 'id', x ->> 'strategy', concat_ws(' · ', x ->> 'source', 'Fiscal year ' || (x ->> 'fiscal_year'), x ->> 'plan_title'), _pp_m(x -> 'planned'))
                                                    || jsonb_build_object('facts', _pp_facts('Plan', x ->> 'plan_title', 'Source', x ->> 'source', 'Fund', x ->> 'fund', 'Account', x ->> 'account_key',
                                                                                             'Grant', x ->> 'grant_ref', 'Fiscal year', x ->> 'fiscal_year', 'Planned', _pp_m(x -> 'planned')),
                                                                          'open', _pp_open('Plans', jsonb_build_object('plan', x ->> 'plan'))))
                                     from jsonb_array_elements(coalesce(o -> 'lines', '[]')) x), 'No funding planned yet.'),
      _pp_s('Strategies with no funding planned', (select jsonb_agg(_pp_r('un:' || i, x ->> 'strategy', concat_ws(' · ', x ->> 'plan_title', 'Responsible: ' || (x ->> 'owner_name')))
                                                                    || jsonb_build_object('open', _pp_open('Plans', jsonb_build_object('plan', x ->> 'plan'))))
                                                     from jsonb_array_elements(coalesce(o -> 'unfunded', '[]')) with ordinality y(x, i)), 'Every strategy has funding planned.')));
end $$;

-- ------------------------------------------------------------------------------------------------ Progress
create or replace function _pp_pf_progress(a jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare o jsonb := pf_progress_overview();
begin
  if o is null or not coalesce((o ->> 'allowed')::boolean, true) then return jsonb_build_object('allowed', false, 'reason', coalesce(o ->> 'reason', 'Your role does not include Planning and Funding.')); end if;
  return jsonb_build_object('allowed', true, 'title', 'Progress',
    'intro', concat_ws(' ', format('Every objective, where it started, where it is going and the latest measurement. An objective with no measurement in %s days needs an update.', o ->> 'stale_days'),
                       case when (o ->> 'sample')::boolean then 'Sample data.' end),
    'sections', jsonb_build_array(_pp_s('Objectives', (select jsonb_agg(
        _pp_r(x ->> 'id', x ->> 'statement', concat_ws(' · ', x ->> 'unit_name', x ->> 'goal'), _pp_val(x #> '{standing,latest}', x ->> 'unit'),
              coalesce(x #>> '{standing,label}', 'Not measured') || case when coalesce((x #>> '{standing,stale}')::boolean, false) and coalesce(x #>> '{standing,label}', '') not in ('Met', 'Not measurable yet') then '. Needs an update' else '' end,
              _pp_pf_tone(x #>> '{standing,label}'))
        || jsonb_build_object('facts', _pp_facts('Baseline', _pp_val(x -> 'baseline', x ->> 'unit'), 'Latest', concat_ws(' on ', _pp_val(x #> '{standing,latest}', x ->> 'unit'), _pp_d(x #> '{standing,latest_on}')),
                                                 'Target', _pp_val(x -> 'target', x ->> 'unit'), 'By', _pp_d(x -> 'due_on'), 'Measured by', x ->> 'measure',
                                                 'Responsible', x ->> 'owner_name', 'Plan', x ->> 'plan_title', 'Where it stands', _pp_pf_standing(x)),
                              'open', _pp_open('Plans', jsonb_build_object('plan', x ->> 'plan')),
                              'actions', case when coalesce((x ->> 'can_measure')::boolean, false) and coalesce(x #>> '{standing,label}', '') <> 'Not measurable yet'
                                              then jsonb_build_array(_pp_pf_measure(x)) else '[]' end))
      from jsonb_array_elements(coalesce(o -> 'objectives', '[]')) x), 'No objectives yet.')));
end $$;

-- ------------------------------------------------------------------------------------------------ Reviews
create or replace function _pp_pf_review_fields(r jsonb) returns jsonb
language sql stable set search_path = public as $$
  select jsonb_build_array(
    _pp_f('p_fields.implementation', 'Implementation', 'select', false, coalesce(r -> 'implementation', '""'),
          '[{"value": "", "label": "Choose"}]'::jsonb || _pp_o(array['Not started', 'Under way', 'Done', 'Stopped'])),
    _pp_f('p_fields.next_review_on', 'Next review', 'date', false, r -> 'next_review_on'),
    _pp_f('p_fields.evidence', 'Evidence the review rests on', 'long', false, r -> 'evidence', null, 'The report, benchmark or record. Needed to file.'),
    _pp_f('p_fields.obstacles', 'Obstacles', 'long', false, r -> 'obstacles'),
    _pp_f('p_fields.corrective', 'Corrective actions', 'long', false, r -> 'corrective'),
    _pp_f('p_fields.changes', 'Recommended changes to the plan', 'long', false, r -> 'changes', null, 'A change to an approved plan is made in a new version.'))
$$;

create or replace function _pp_pf_reviews(a jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare o jsonb := pf_reviews_overview(); rows jsonb; due jsonb; manage boolean; win jsonb;
begin
  if o is null or not coalesce((o ->> 'allowed')::boolean, true) then return jsonb_build_object('allowed', false, 'reason', coalesce(o ->> 'reason', 'Your role does not include Planning and Funding.')); end if;
  rows := coalesce(o -> 'reviews', '[]'); manage := coalesce((o ->> 'can_manage')::boolean, false);
  due := (select coalesce(jsonb_agg(r), '[]') from jsonb_array_elements(rows) r where r ->> 'status' <> 'Filed' and coalesce((r ->> 'can_write')::boolean, false));
  win := jsonb_build_array(_pp_f('p_name', 'Name', 'text', true, null, null, 'For example: Fall formative review'),
                           _pp_f('p_school_year', 'School year', 'text', true, to_jsonb(o ->> 'this_year')),
                           _pp_f('p_kind', 'Kind', 'select', true, '"Formative"', _pp_o(array['Formative', 'Summative'])),
                           _pp_f('p_opens_on', 'Opens', 'date', true), _pp_f('p_due_on', 'Due', 'date', true));
  return jsonb_build_object('allowed', true, 'title', 'Reviews',
    'intro', concat_ws(' ', 'Formative and summative reviews of each objective, on the dates the district sets. Educ. Code 11.252(a)(8) asks a district plan for formative evaluation criteria and 11.253(d)(7) asks a campus to measure progress periodically. Neither sets dates: these are the district''s own.',
                       case when (o ->> 'sample')::boolean then 'Sample data.' end),
    'tiles', jsonb_build_array(
      _pp_t('Reviews for you to write', jsonb_array_length(due)::text, (select count(*) from jsonb_array_elements(due) r where (r ->> 'late')::boolean) || ' past due',
            case when jsonb_array_length(due) > 0 then 'warn' else 'ok' end),
      _pp_t('Filed', (select count(*) from jsonb_array_elements(rows) r where r ->> 'status' = 'Filed')::text, 'of ' || jsonb_array_length(rows) || ' open reviews'),
      _pp_t('Action steps long overdue', jsonb_array_length(coalesce(o -> 'overdue', '[]'))::text, (o ->> 'escalate_days') || ' days or more past due',
            case when jsonb_array_length(coalesce(o -> 'overdue', '[]')) > 0 then 'bad' else 'ok' end)),
    'actions', case when manage then jsonb_build_array(_pp_a('addwin', 'Add a review window', 'pf_save_review_window', jsonb_build_object('p_id', null), win,
                 'The dates are the district''s choice. Every objective in an approved plan for that year gets a review in the window.', 'Saved.', null, 'primary')) else '[]' end,
    'sections', jsonb_build_array(
      _pp_s('Reviews', (select jsonb_agg(
          _pp_r((r ->> 'objective') || ':' || (r ->> 'window'), r ->> 'window_name', r ->> 'statement', null,
                case when r ->> 'status' = 'Filed' then 'Filed' else case when (r ->> 'late')::boolean then 'Past due. ' else '' end || (r ->> 'status') end,
                case when r ->> 'status' = 'Filed' then 'ok' when (r ->> 'late')::boolean then 'bad' when r ->> 'status' = 'Draft' then 'warn' end)
          || jsonb_build_object('due', case when r ->> 'status' <> 'Filed' then r ->> 'due_on' end,
               'facts', _pp_facts('Kind', r ->> 'kind', 'Due', _pp_d(r -> 'due_on'), 'For', concat_ws(' · ', r ->> 'unit_name', coalesce(r ->> 'owner_name', 'no owner')),
                                  'Baseline', _pp_val(r -> 'baseline', r ->> 'unit'), 'Expected by now', _pp_val(r -> 'expected', r ->> 'unit'),
                                  'Latest measurement', coalesce(concat_ws(' on ', _pp_val(r -> 'actual', r ->> 'unit'), _pp_d(r -> 'actual_on')), 'none'),
                                  'Target', _pp_val(r -> 'target', r ->> 'unit'), 'Implementation', r ->> 'implementation', 'Evidence', r ->> 'evidence',
                                  'Obstacles', r ->> 'obstacles', 'Corrective actions', r ->> 'corrective', 'Recommended changes', r ->> 'changes',
                                  'Next review', _pp_d(r -> 'next_review_on'),
                                  'Filed', case when r ->> 'status' = 'Filed' then _pp_d(r -> 'filed_at') || ' by ' || coalesce(r ->> 'reviewer', '') end),
               'open', _pp_open('Plans', jsonb_build_object('plan', r ->> 'plan')),
               'actions', case when r ->> 'status' <> 'Filed' and coalesce((r ->> 'can_write')::boolean, false) then jsonb_build_array(
                   _pp_a('draft:' || (r ->> 'objective') || ':' || (r ->> 'window'), case when r ->> 'status' = 'Draft' then 'Continue the draft' else 'Write a draft' end, 'pf_save_review',
                         jsonb_build_object('p_objective', r ->> 'objective', 'p_window', r ->> 'window', 'p_file', false), _pp_pf_review_fields(r),
                         'The review records the latest measurement on file as its actual value. To change it, record a new measurement first.', 'Draft saved.'),
                   _pp_a('file:' || (r ->> 'objective') || ':' || (r ->> 'window'), 'File the review', 'pf_save_review',
                         jsonb_build_object('p_objective', r ->> 'objective', 'p_window', r ->> 'window', 'p_file', true), _pp_pf_review_fields(r),
                         'The review records the latest measurement on file as its actual value. A filed review is not edited.', 'Filed. It is not edited from here on.',
                         'File this review? A filed review is not edited.', 'primary')) else '[]' end))
        from jsonb_array_elements(rows) r),
        case when jsonb_array_length(coalesce(o -> 'windows', '[]')) > 0 then 'No review is open yet.' else 'No review windows yet. Planning and Accountability sets them.' end,
        '"Expected by now" is a straight line from baseline to target; it is arithmetic, not a judgment.'),
      _pp_s('Review windows', (select jsonb_agg(
          _pp_r(w ->> 'id', w ->> 'name', concat_ws(' · ', w ->> 'school_year', w ->> 'kind', 'Opens ' || _pp_d(w -> 'opens_on'), 'Due ' || _pp_d(w -> 'due_on')), null,
                case when (w ->> 'open')::boolean then (w ->> 'filed') || ' of ' || (w ->> 'objectives') || ' filed' else 'Not open yet' end)
          || jsonb_build_object('badge', case when (w ->> 'sample')::boolean then 'Sample data' end,
               'actions', case when manage then jsonb_build_array(_pp_a('win:' || (w ->> 'id'), 'Edit', 'pf_save_review_window', jsonb_build_object('p_id', w ->> 'id'),
                   jsonb_build_array(_pp_f('p_name', 'Name', 'text', true, w -> 'name'), _pp_f('p_school_year', 'School year', 'text', true, w -> 'school_year'),
                                     _pp_f('p_kind', 'Kind', 'select', true, w -> 'kind', _pp_o(array['Formative', 'Summative'])),
                                     _pp_f('p_opens_on', 'Opens', 'date', true, w -> 'opens_on'), _pp_f('p_due_on', 'Due', 'date', true, w -> 'due_on')),
                   'The dates are the district''s choice.', 'Saved.')) else '[]' end))
        from jsonb_array_elements(coalesce(o -> 'windows', '[]')) w), 'No review windows yet.'),
      _pp_s('Action steps long overdue in plans you lead', (select jsonb_agg(
          _pp_r(x ->> 'id', x ->> 'title', concat_ws(' · ', 'Assigned to ' || coalesce(x ->> 'owner_name', 'no one'), x ->> 'plan_title'), (x ->> 'days') || ' days late',
                'Due ' || _pp_d(x -> 'due_on'), 'bad')
          || jsonb_build_object('open', _pp_open('Plans', jsonb_build_object('plan', x ->> 'plan'))))
        from jsonb_array_elements(coalesce(o -> 'overdue', '[]')) x), 'Nothing is long overdue.', 'Shown to whoever leads the plan. Nothing is reassigned by the system.')));
end $$;

-- ------------------------------------------------------------------------------------------------ Committees
create or replace function _pp_pf_committees(a jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare o jsonb; whats jsonb;
begin
  if a ->> 'committee' is not null then return _pp_pf_committee(a); end if;
  o := pf_committees_overview();
  if o is null or not coalesce((o ->> 'allowed')::boolean, true) then return jsonb_build_object('allowed', false, 'reason', coalesce(o ->> 'reason', 'Your role does not include Planning and Funding.')); end if;
  whats := (case when coalesce((o ->> 'office')::boolean, false)
                 then jsonb_build_array(jsonb_build_object('value', jsonb_build_object('p_kind', 'District', 'p_unit', null), 'label', 'The district (district-level committee)')) else '[]' end)
           || coalesce((select jsonb_agg(jsonb_build_object('value', jsonb_build_object('p_kind', 'Campus', 'p_unit', u ->> 'id'), 'label', (u ->> 'name') || ' (campus-level committee)') order by i)
                          from jsonb_array_elements(coalesce(o -> 'units', '[]')) with ordinality e(u, i)), '[]');
  return jsonb_build_object('allowed', true, 'title', 'Committees',
    'intro', concat_ws(' ', 'The district-level committee and each campus-level committee: who is on it, when it met and what it did.', case when (o ->> 'sample')::boolean then 'Sample data.' end),
    'actions', case when jsonb_array_length(whats) > 0 then jsonb_build_array(
        _pp_a('newcom', 'Set up a committee', 'pf_save_committee', jsonb_build_object('p_id', null, 'p_name', null, 'p_report_received_on', null),
              jsonb_build_array(_pp_f('', 'Committee for', 'select', true, whats -> 0 -> 'value', whats) || jsonb_build_object('merge', true),
                                _pp_f('p_school_year', 'School year', 'text', true, to_jsonb(o ->> 'this_year'))),
              'Educ. Code 11.251(b): each committee includes professional staff, parents of enrolled students, business representatives and community members. How members are nominated, elected and selected is set by board policy.',
              'Committee set up.', null, 'primary') || jsonb_build_object('opens', jsonb_build_object('screen', 'Committees', 'key', 'committee', 'from', 'id')))
      else '[]'::jsonb end,
    'sections', jsonb_build_array(_pp_s('Committees', (select jsonb_agg(
        _pp_r(c ->> 'id', c ->> 'name', concat_ws(' · ', c ->> 'school_year', _pp_plural((c ->> 'members')::bigint, 'member', 'members'), _pp_plural((c ->> 'held')::bigint, 'meeting held', 'meetings held'),
                                                  'Next meeting ' || _pp_d(c -> 'next')), null,
              case when coalesce((c ->> 'to_look_at')::int, 0) > 0 then (c ->> 'to_look_at') || ' to look at' else 'Nothing flagged' end,
              case when coalesce((c ->> 'to_look_at')::int, 0) > 0 then 'warn' else 'ok' end)
        || jsonb_build_object('badge', case when (c ->> 'sample')::boolean then 'Sample data' end, 'open', _pp_open('Committees', jsonb_build_object('committee', c ->> 'id'))))
      from jsonb_array_elements(coalesce(o -> 'committees', '[]')) c), 'No committees yet.')));
end $$;

-- Recording a meeting with what the committee did about its plan: pf_record_meeting takes that as a list, which the
-- phone's form sends as three fields.
create or replace function planning_app_record_meeting(p_id uuid, p_minutes text, p_present uuid[] default '{}', p_kind text default null,
                                                       p_plan uuid default null, p_detail text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
begin
  return pf_record_meeting(p_id, p_minutes, coalesce(p_present, '{}'),
                           case when nullif(trim(coalesce(p_kind, '')), '') is not null and p_plan is not null
                                then jsonb_build_array(jsonb_build_object('kind', p_kind, 'plan', p_plan, 'detail', nullif(trim(coalesce(p_detail, '')), '')))
                                else '[]'::jsonb end);
end $$;

create or replace function _pp_pf_member_fields(m jsonb, who jsonb) returns jsonb
language sql stable set search_path = public as $$
  select jsonb_build_array(
    _pp_f('p_fields.seat', 'Seat', 'select', true, coalesce(m -> 'seat', '"Classroom teacher"'),
          _pp_o(array['Classroom teacher', 'Campus professional staff', 'District professional staff', 'Parent', 'Community member', 'Business representative', 'Other'])),
    _pp_f('p_fields.person', 'Staff member', 'select', false, coalesce(m -> 'person', 'null'), '[{"value": null, "label": "Not staff"}]'::jsonb || who, 'Required for a professional staff seat.'),
    _pp_f('p_fields.member_name', 'Name, if not staff', 'text', false, case when m is not null and m ->> 'person' is null then m -> 'name' end, null, 'A name only. No address, phone or email.')
      || jsonb_build_object('blank', 'null'),
    _pp_f('p_fields.elected', 'Elected by professional staff', 'toggle', false, coalesce(m -> 'elected', 'false')),
    _pp_f('p_fields.special_education', 'Primary responsibility is students with disabilities', 'toggle', false, coalesce(m -> 'special_education', 'false')),
    _pp_f('p_fields.district_employee', 'A parent who works for the district', 'toggle', false, coalesce(m -> 'district_employee', 'false')),
    _pp_f('p_fields.also_parent', 'A community seat held by a parent', 'toggle', false, coalesce(m -> 'also_parent', 'false')),
    _pp_f('p_fields.lives_in_district', 'Community member lives in the district', 'select', false, coalesce(m -> 'lives_in_district', 'null'), _pp_yn('Yes', 'No', 'Not recorded')),
    _pp_f('p_fields.adult', 'Community member is 18 or older', 'select', false, coalesce(m -> 'adult', 'null'), _pp_yn('Yes', 'No', 'Not recorded')),
    _pp_f('p_fields.note', 'Note', 'text', false, m -> 'note') || jsonb_build_object('blank', 'null'))
$$;

create or replace function _pp_pf_meeting_fields(t jsonb) returns jsonb
language sql stable set search_path = public as $$
  select jsonb_build_array(
    _pp_f('p_fields.held_on', 'Date', 'date', true, t -> 'held_on'),
    _pp_f('p_fields.starts_at', 'Time', 'time', false, case when t ->> 'starts_at' is not null then to_jsonb(left(t ->> 'starts_at', 5)) end),
    _pp_f('p_fields.place', 'Place', 'text', false, t -> 'place'),
    _pp_f('p_fields.kind', 'Kind', 'select', true, coalesce(t -> 'kind', '"Regular"'), _pp_o(array['Regular', 'Public meeting on performance'])),
    _pp_f('p_fields.agenda', 'Agenda', 'long', false, t -> 'agenda'),
    _pp_f('p_fields.public_notice', 'How the public was told', 'text', false, t -> 'public_notice', null, 'For a public meeting. In the district''s own words.'))
  || case when t is not null then jsonb_build_array(_pp_f('p_fields.cancelled', 'Cancel this meeting', 'toggle', false, 'false')) else '[]'::jsonb end
$$;

create or replace function _pp_pf_committee(a jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare id_ uuid; c jsonb; k boolean; who jsonb; law text; rpt text; plan jsonb; cur jsonb;
begin
  begin id_ := (a ->> 'committee')::uuid; exception when others then id_ := null; end;
  c := case when id_ is null then null else pf_committee(id_) end;
  if c is null or not coalesce((c ->> 'allowed')::boolean, true) then
    return jsonb_build_object('allowed', false, 'reason', 'This committee is not one you can open, or it does not exist.');
  end if;
  k := coalesce((c ->> 'can_keep')::boolean, false); who := _pp_people(c -> 'people');
  law := case when c ->> 'kind' = 'District' then '11.252(e)' else '11.253(g)' end;
  rpt := case when c ->> 'kind' = 'District' then 'district performance report' else 'campus rating' end;
  plan := c -> 'plans' -> 0;
  cur := (select coalesce(jsonb_agg(jsonb_build_object('value', m ->> 'id', 'label', (m ->> 'name') || ', ' || (m ->> 'seat'))), '[]')
            from jsonb_array_elements(coalesce(c -> 'members', '[]')) m where m ->> 'ended_on' is null);
  return jsonb_build_object('allowed', true, 'title', c ->> 'name',
    'intro', concat_ws(' ', (c ->> 'kind') || '-level committee, ' || (c ->> 'school_year') || '.', case when (c ->> 'sample')::boolean then 'Sample data.' end),
    'actions', case when k then jsonb_build_array(
        _pp_a('addmem', 'Add a member', 'pf_save_committee_member', jsonb_build_object('p_committee', id_, 'p_id', null), _pp_pf_member_fields(null, who),
              'Educ. Code 11.251(c): a parent who is a district employee is not a parent representative; a parent is not a community-member representative; a community member lives in the district and is at least 18.', 'Saved.', null, 'primary'),
        _pp_a('addmeet', 'Plan a meeting', 'pf_save_meeting', jsonb_build_object('p_committee', id_, 'p_id', null), _pp_pf_meeting_fields(null), null, 'Saved.'),
        _pp_a('rpt', 'Record when the ' || case when c ->> 'kind' = 'District' then 'report' else 'rating' end || ' arrived', 'pf_save_committee',
              jsonb_build_object('p_id', id_, 'p_kind', null, 'p_unit', null, 'p_school_year', null, 'p_name', null),
              jsonb_build_array(_pp_f('p_report_received_on', 'Date it arrived from the agency', 'date', true, c -> 'report_received_on')),
              'Educ. Code ' || law || ' holds the public meeting after this day.', 'Saved.')) else '[]' end,
    'sections', jsonb_build_array(
      _pp_s('What the roster and the meetings show', (select jsonb_agg(_pp_r('check:' || i, x ->> 'name', concat_ws(' ', x ->> 'text', x ->> 'fix'), null,
                                                                             case when (x ->> 'ok')::boolean then 'Shows it' else 'To look at' end,
                                                                             case when (x ->> 'ok')::boolean then 'ok' else 'warn' end))
                                                       from jsonb_array_elements(coalesce(c -> 'checks', '[]')) with ordinality y(x, i)), 'Nothing to show.',
            'Set beside Educ. Code 11.251 and ' || law || ', read on the State''s page on Dec 11, 2026. This is a reading aid. It does not say the committee meets the law, and it blocks nothing: how members are nominated, elected and selected is the board''s policy, which this system has not read.'),
      _pp_s('Members', (select jsonb_agg(
          _pp_r(m ->> 'id', m ->> 'name', m ->> 'note', null, m ->> 'seat' || case when m ->> 'ended_on' is not null then ', seat ended ' || _pp_d(m -> 'ended_on') else '' end,
                case when (m ->> 'seat' = 'Parent' and coalesce((m ->> 'district_employee')::boolean, false)) or (m ->> 'seat' = 'Community member' and coalesce((m ->> 'also_parent')::boolean, false)) then 'bad' end)
          || jsonb_build_object('facts', _pp_facts('Since', _pp_d(m -> 'starts_on'), 'Elected', case when (m ->> 'elected')::boolean then 'Yes' end,
                                                   'Special education', case when (m ->> 'special_education')::boolean then 'Yes' end,
                                                   'District employee', case when m ->> 'seat' = 'Parent' and (m ->> 'district_employee')::boolean then 'Yes, so not a parent representative' end,
                                                   'Also a parent', case when m ->> 'seat' = 'Community member' and (m ->> 'also_parent')::boolean then 'Yes, so not a community representative' end,
                                                   'Lives in district', case when m ->> 'seat' = 'Community member' then coalesce(case (m ->> 'lives_in_district')::boolean when true then 'Yes' when false then 'No' end, 'Not recorded') end,
                                                   '18 or older', case when m ->> 'seat' = 'Community member' then coalesce(case (m ->> 'adult')::boolean when true then 'Yes' when false then 'No' end, 'Not recorded') end),
                                'actions', case when k and m ->> 'ended_on' is null then jsonb_build_array(
                                    _pp_a('mem:' || (m ->> 'id'), 'Edit', 'pf_save_committee_member', jsonb_build_object('p_committee', id_, 'p_id', m ->> 'id'), _pp_pf_member_fields(m, who), null, 'Saved.'),
                                    _pp_a('end:' || (m ->> 'id'), 'End seat', 'pf_end_committee_member', jsonb_build_object('p_id', m ->> 'id'), jsonb_build_array(_pp_f('p_note', 'Why')),
                                          'The seat stays on the roster with its end date. It is not deleted.', 'Seat ended.', null, 'destructive')) else '[]' end))
        from jsonb_array_elements(coalesce(c -> 'members', '[]')) m), 'No members yet.', 'A parent or community member is a name and a seat. No address, phone or email is kept here.'),
      _pp_s('Meetings', (select jsonb_agg(
          _pp_r(t ->> 'id', _pp_d(t -> 'held_on') || coalesce(' ' || left(t ->> 'starts_at', 5), ''), concat_ws(' · ', t ->> 'place', case when t ->> 'kind' = 'Regular' then 'Regular' else 'Public meeting on performance' end),
                case when t ->> 'status' = 'Held' then (t ->> 'present') || ' of ' || (t ->> 'expected') || ' present' end, t ->> 'status',
                case t ->> 'status' when 'Held' then 'ok' when 'Cancelled' then null else 'warn' end)
          || jsonb_build_object('facts', _pp_facts('Agenda', t ->> 'agenda', 'Minutes', t ->> 'minutes', 'Public notice', t ->> 'public_notice',
                                                   'Recorded', case when t ->> 'recorded_at' is not null then _pp_d(t -> 'recorded_at') || ' by ' || coalesce(t ->> 'recorded_by', '') end),
                                'lines', coalesce((select jsonb_agg(_pp_l(x ->> 'kind', concat_ws(' · ', x ->> 'detail', x ->> 'plan_title'))) from jsonb_array_elements(coalesce(t -> 'actions', '[]')) x), '[]'),
                                'actions', case when k and t ->> 'status' = 'Planned' then jsonb_build_array(
                                    _pp_a('rec:' || (t ->> 'id'), 'Record the meeting', 'planning_app_record_meeting', jsonb_build_object('p_id', t ->> 'id', 'p_plan', plan ->> 'id'),
                                          jsonb_build_array(_pp_f('p_present', 'Who was present', 'multi', false, (select coalesce(jsonb_agg(x -> 'value'), '[]') from jsonb_array_elements(cur) x), cur),
                                                            _pp_f('p_minutes', 'Minutes, or a summary of them', 'long', true))
                                          || case when plan is not null then jsonb_build_array(
                                               _pp_f('p_kind', 'What the committee did about ' || (plan ->> 'title'), 'select', false, null,
                                                     '[{"value": null, "label": "Nothing to record"}]'::jsonb
                                                     || _pp_o(array['Reviewed the plan'] || case when c ->> 'kind' = 'Campus' then array['Approved the staff development portions of the plan'] else '{}'::text[] end || array['Recommendation'])),
                                               _pp_f('p_detail', 'Detail, such as the vote')) else '[]' end,
                                          'Its record is not edited afterwards.', 'Recorded.', 'Record this meeting? Its record is not edited afterwards.', 'primary'),
                                    _pp_a('meet:' || (t ->> 'id'), 'Edit', 'pf_save_meeting', jsonb_build_object('p_committee', id_, 'p_id', t ->> 'id'), _pp_pf_meeting_fields(t), null, 'Saved.'))
                                  else '[]' end))
        from jsonb_array_elements(coalesce(c -> 'meetings', '[]')) t), 'No meetings yet.',
        'Educ. Code ' || law || ': at least one public meeting a year, held after the ' || rpt || ' arrives from the agency'
          || coalesce(' (recorded as ' || _pp_d(c -> 'report_received_on') || ')', ' (not recorded yet)') || '. A meeting that was held is not edited.')));
end $$;

-- ------------------------------------------------------------------------------------------------ What the law asks
create or replace function _pp_pf_law(a jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare o jsonb := pf_requirements_overview();
begin
  if o is null or not coalesce((o ->> 'allowed')::boolean, true) then return jsonb_build_object('allowed', false, 'reason', coalesce(o ->> 'reason', 'Your role does not include Planning and Funding.')); end if;
  return jsonb_build_object('allowed', true, 'title', 'What the law asks',
    'intro', 'What a district and a campus improvement plan must provide for, as read at the source. A plan shows which of these a person has pointed a finding, an objective or a strategy at. This is a reading aid, not a compliance finding. It never says a plan meets the law. No attorney has reviewed these readings and they are not legal advice. Pause and confirm with your board policy and counsel.',
    'sections', (select jsonb_agg(_pp_s(t, (select jsonb_agg(_pp_r(r ->> 'code', r ->> 'label', r ->> 'asks', null,
                                                                      case when coalesce((r ->> 'plans')::int, 0) > 0 then (r ->> 'plans_addressing') || ' of ' || (r ->> 'plans') || ' plans point here' else 'No plans yet' end)
                                                                || jsonb_build_object('facts', _pp_facts('Law', 'Educ. Code ' || (r ->> 'cite'))))
                                              from jsonb_array_elements(coalesce(o -> 'requirements', '[]')) r where r ->> 'applies_to' = k), 'Nothing listed.') order by n)
                   from (values (1, 'District', 'A district improvement plan: Educ. Code 11.252(a)'), (2, 'Campus', 'A campus improvement plan: Educ. Code 11.253(d)')) v(n, k, t))
                || jsonb_build_array(_pp_s('Sources, and what was read', (select jsonb_agg(_pp_r(s ->> 'id', s ->> 'citation', s ->> 'title', null, s ->> 'kind', case when s ->> 'kind' = 'Agency guidance' then 'warn' end)
                                                                                     || jsonb_build_object('facts', _pp_facts('Read on', _pp_d(s -> 'read_on'), 'What was read', s ->> 'read', 'What the system takes from it', s ->> 'says', 'Where', s ->> 'url')))
                                                                    from jsonb_array_elements(coalesce(o -> 'sources', '[]')) s))));
end $$;

-- ------------------------------------------------------------------------------------------------ Priorities
create or replace function _pp_pf_priorities(a jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare o jsonb := pf_priorities_overview(); manage boolean;
begin
  if o is null or not coalesce((o ->> 'allowed')::boolean, true) then return jsonb_build_object('allowed', false, 'reason', coalesce(o ->> 'reason', 'Your role does not include Planning and Funding.')); end if;
  manage := coalesce((o ->> 'can_manage')::boolean, false);
  return jsonb_build_object('allowed', true, 'title', 'Priorities',
    'intro', 'The district''s strategic priorities. A goal in any plan can serve one, so the money and the results under a priority add up.',
    'actions', case when manage then jsonb_build_array(_pp_a('addpri', 'Add a priority', 'pf_save_priority', jsonb_build_object('p_id', null),
        jsonb_build_array(_pp_f('p_name', 'Priority', 'text', true), _pp_f('p_description', 'What it means', 'long'),
                          _pp_f('p_sort', 'Order', 'number', false, to_jsonb(jsonb_array_length(coalesce(o -> 'priorities', '[]')) + 1)),
                          _pp_f('p_active', 'In use', 'toggle', false, 'true')), null, 'Saved.', null, 'primary')) else '[]' end,
    'sections', jsonb_build_array(_pp_s('Priorities', (select jsonb_agg(
        _pp_r(r ->> 'id', r ->> 'name', r ->> 'description', _pp_m(r -> 'planned'), case when (r ->> 'active')::boolean then 'Active' else 'Retired' end,
              case when (r ->> 'active')::boolean then 'ok' end)
        || jsonb_build_object('badge', case when (r ->> 'sample')::boolean then 'Sample data' end,
                              'facts', _pp_facts('Goals under it', r ->> 'goals', 'Planned funding', _pp_m(r -> 'planned'), 'Order', r ->> 'sort'),
                              'actions', case when manage then jsonb_build_array(_pp_a('pri:' || (r ->> 'id'), 'Edit', 'pf_save_priority', jsonb_build_object('p_id', r ->> 'id'),
                                  jsonb_build_array(_pp_f('p_name', 'Priority', 'text', true, r -> 'name'), _pp_f('p_description', 'What it means', 'long', false, r -> 'description'),
                                                    _pp_f('p_sort', 'Order', 'number', false, r -> 'sort'), _pp_f('p_active', 'In use', 'toggle', false, coalesce(r -> 'active', 'true'))), null, 'Saved.')) else '[]' end))
      from jsonb_array_elements(coalesce(o -> 'priorities', '[]')) r), 'No priorities yet.')));
end $$;

-- ------------------------------------------------------------------------------------------------ Grants and compliance
-- "A requirement is accepted when a reviewer in this district accepts its documentation. That is administrative
-- completion. Whether the district met the law is for the agency or an auditor to decide."
create or replace function _pp_fp_limit() returns text
language sql immutable set search_path = public as $$
  select 'A requirement is accepted when a reviewer in this district accepts its documentation. That is administrative completion. Whether the district met the law is for the agency or an auditor to decide.'::text
$$;

create or replace function _pp_fp_tone(r jsonb) returns text
language sql immutable set search_path = public as $$
  select case when r ->> 'flag' = 'Overdue' or r ->> 'status' = 'Returned' then 'bad' when r ->> 'status' = 'Accepted' then 'ok'
              when r ->> 'status' in ('Assigned', 'In progress') and r ->> 'flag' is null then null else 'warn' end
$$;

-- A requirement's row, as the website's requirement tables list it.
create or replace function _pp_fp_req_row(r jsonb, p_grant boolean default true) returns jsonb
language sql stable set search_path = public as $$
  select _pp_r(r ->> 'id', r ->> 'name', concat_ws(' · ', case when p_grant then r ->> 'grant_name' end, coalesce(r ->> 'unit_name', 'District'), r ->> 'topic', r ->> 'citation'), null,
               (r ->> 'status') || coalesce('. ' || (r ->> 'flag'), ''), _pp_fp_tone(r))
         || jsonb_build_object('due', case when r ->> 'status' not in ('Accepted', 'Archived', 'Not applicable') then r ->> 'due_on' end,
                               'facts', _pp_facts('Responsible', coalesce(r ->> 'responsible_name', 'no one yet'), 'Due', _pp_d(r -> 'due_on'), 'Files', r ->> 'files'),
                               'open', _pp_open('Evidence', jsonb_build_object('requirement', r ->> 'id')))
$$;

create or replace function _pp_fp_compliance(a jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare o jsonb := fp_overview();
begin
  if o is null or not coalesce((o ->> 'allowed')::boolean, true) or (not coalesce((o ->> 'office')::boolean, false) and coalesce((o ->> 'total')::int, 0) = 0) then
    return jsonb_build_object('allowed', false, 'reason', 'Nothing here is assigned to you, and your role does not include Federal Programs.');
  end if;
  return jsonb_build_object('allowed', true, 'title', 'Grant compliance',
    'intro', concat_ws(' ', 'Each requirement, who is responsible, what is on file and who reviewed it.', case when (o ->> 'sample')::boolean then 'Sample data: these grants, names and files are made up for the demo.' end),
    'note', _pp_fp_limit(),
    'tiles', jsonb_build_array(
      _pp_t('Requirements', o ->> 'total', (o ->> 'not_applicable') || ' more marked not applicable'),
      _pp_t('Accepted', o ->> 'accepted', 'documentation accepted by a reviewer', 'ok'),
      _pp_t('Waiting for review', o ->> 'waiting', null, case when coalesce((o ->> 'waiting')::int, 0) > 0 then 'warn' else 'ok' end),
      _pp_t('Returned for correction', o ->> 'returned', null, case when coalesce((o ->> 'returned')::int, 0) > 0 then 'bad' else 'ok' end),
      _pp_t('Overdue', o ->> 'overdue', 'open past the district''s due date', case when coalesce((o ->> 'overdue')::int, 0) > 0 then 'bad' else 'ok' end),
      _pp_t('Due soon', o ->> 'due_soon', null, case when coalesce((o ->> 'due_soon')::int, 0) > 0 then 'warn' else 'ok' end)),
    'sections', jsonb_build_array(
      _pp_s('Needs attention', (select jsonb_agg(_pp_fp_req_row(r)) from jsonb_array_elements(coalesce(o -> 'attention', '[]')) r), 'Nothing is waiting, returned, overdue or due soon.'),
      _pp_s('By grant', (select jsonb_agg(_pp_r(g ->> 'grant', g ->> 'name', g ->> 'program', (g ->> 'accepted') || ' of ' || (g ->> 'total') || ' accepted',
                                                concat_ws(', ', (g ->> 'waiting') || ' waiting', (g ->> 'overdue') || ' overdue'), case when coalesce((g ->> 'overdue')::int, 0) > 0 then 'bad' end)
                                          || jsonb_build_object('open', _pp_open('Grants', jsonb_build_object('grant', g ->> 'grant'))))
                           from jsonb_array_elements(coalesce(o -> 'by_grant', '[]')) g), 'No grants yet.'),
      _pp_s('By campus', (select jsonb_agg(_pp_r('unit:' || i, coalesce(c ->> 'unit_name', 'District'), null, (c ->> 'accepted') || ' of ' || (c ->> 'total') || ' accepted',
                                                 concat_ws(', ', (c ->> 'waiting') || ' waiting', (c ->> 'overdue') || ' overdue'), case when coalesce((c ->> 'overdue')::int, 0) > 0 then 'bad' end))
                            from jsonb_array_elements(coalesce(o -> 'by_campus', '[]')) with ordinality y(c, i)), 'Nothing yet.')));
end $$;

create or replace function _pp_fp_grant_fields(g jsonb, people jsonb) returns jsonb
language sql stable set search_path = public as $$
  select jsonb_build_array(
    _pp_f('p_fields.name', 'Name', 'text', true, g -> 'name'), _pp_f('p_fields.program', 'Program', 'text', true, coalesce(g -> 'program', '"Title I, Part A"')),
    _pp_f('p_fields.school_year', 'School year', 'text', true, g -> 'school_year', null, 'Written like 2026-27.'),
    _pp_f('p_fields.agency', 'Awarding agency', 'text', false, g -> 'agency'), _pp_f('p_fields.identifier', 'Award or application number', 'text', false, g -> 'identifier'),
    _pp_f('p_fields.period_start', 'Period starts', 'date', false, g -> 'period_start'), _pp_f('p_fields.period_end', 'Period ends', 'date', false, g -> 'period_end'),
    _pp_f('p_fields.award', 'Award, as entered', 'number', false, g -> 'award'), _pp_f('p_fields.grant_ref', 'Grant id in Business and Finance', 'text', false, g -> 'grant_ref'),
    _pp_f('p_fields.director', 'Responsible administrator', 'select', false, coalesce(g -> 'director', '""'), '[{"value": "", "label": "Not set"}]'::jsonb || _pp_people(people)),
    _pp_f('p_fields.restrictions', 'Restrictions', 'long', false, g -> 'restrictions'))
$$;

create or replace function _pp_fp_grants(a jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare o jsonb;
begin
  if a ->> 'grant' is not null and coalesce((a ->> 'package')::boolean, false) then return _pp_fp_package(a); end if;
  if a ->> 'grant' is not null then return _pp_fp_grant(a); end if;
  o := fp_grant_list();
  if o is null or not coalesce((o ->> 'allowed')::boolean, true) or (not coalesce((o ->> 'can_manage')::boolean, false) and jsonb_array_length(coalesce(o -> 'grants', '[]')) = 0) then
    return jsonb_build_object('allowed', false, 'reason', 'Nothing here is assigned to you, and your role does not include Federal Programs.');
  end if;
  return jsonb_build_object('allowed', true, 'title', 'Grants',
    'intro', 'The compliance record of each grant. The award, its budget and its spending are kept in Business and Finance.',
    'actions', case when coalesce((o ->> 'can_manage')::boolean, false) then jsonb_build_array(
        _pp_a('newgrant', 'Add a grant', 'fp_save_grant', jsonb_build_object('p_id', null),
              (select jsonb_agg(f) from jsonb_array_elements(_pp_fp_grant_fields(jsonb_build_object('school_year', o ->> 'this_year'), o -> 'people')) f
                where f ->> 'key' in ('p_fields.name', 'p_fields.program', 'p_fields.school_year', 'p_fields.agency', 'p_fields.identifier', 'p_fields.award', 'p_fields.director')),
              'This is the compliance record. Enter the award for reference; the award of record stays in Business and Finance.', 'Added.', null, 'primary')
        || jsonb_build_object('opens', jsonb_build_object('screen', 'Grants', 'key', 'grant', 'from', 'id'))) else '[]' end,
    'sections', jsonb_build_array(_pp_s('Grants', (select jsonb_agg(
        _pp_r(g ->> 'id', g ->> 'name', concat_ws(' · ', g ->> 'program', g ->> 'school_year', 'Responsible: ' || (g ->> 'director_name')), _pp_m(g -> 'current'),
              (g ->> 'accepted') || ' of ' || (g ->> 'requirements') || ' accepted. ' || (g ->> 'status'))
        || jsonb_build_object('badge', case when (g ->> 'sample')::boolean then 'Sample data' end, 'open', _pp_open('Grants', jsonb_build_object('grant', g ->> 'id'))))
      from jsonb_array_elements(coalesce(o -> 'grants', '[]')) g), 'No grants yet.')));
end $$;

create or replace function _pp_fp_grant(a jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare id_ uuid; g jsonb; rq jsonb; live jsonb; units jsonb; acts jsonb := '[]'; by_campus boolean := coalesce(a ->> 'by', '') = 'campus';
begin
  begin id_ := (a ->> 'grant')::uuid; exception when others then id_ := null; end;
  g := case when id_ is null then null else fp_grant(id_) end;
  if g is null or not coalesce((g ->> 'allowed')::boolean, true) then
    return jsonb_build_object('allowed', false, 'reason', 'This grant is not one you can open, or it does not exist.');
  end if;
  rq := coalesce(g -> 'requirements', '[]');
  live := (select coalesce(jsonb_agg(r), '[]') from jsonb_array_elements(rq) r where r ->> 'status' not in ('Not applicable', 'Archived'));
  units := (select coalesce(jsonb_agg(jsonb_build_object('value', u ->> 'id', 'label', u ->> 'name')), '[]') from jsonb_array_elements(coalesce(g -> 'units', '[]')) u);
  if coalesce((g ->> 'can_manage')::boolean, false) then
    acts := acts || jsonb_build_array(
      _pp_a('tmpl', 'Turn on a compliance template', 'fp_activate_template', jsonb_build_object('p_grant', id_, 'p_responsible', null),
            jsonb_build_array(_pp_f('p_template', 'Template', 'select', true, g #> '{templates,0,id}',
                                    (select coalesce(jsonb_agg(jsonb_build_object('value', t ->> 'id', 'label', (t ->> 'name') || ', ' || (t ->> 'version') || ', ' || (t ->> 'items') || ' items, ' || (t ->> 'campus_items') || ' of them for each campus')), '[]')
                                       from jsonb_array_elements(coalesce(g -> 'templates', '[]')) t)),
                              _pp_f('p_units', 'Campuses this grant serves', 'multi', false, '[]', units),
                              _pp_f('p_due_on', 'Due date for all of them', 'date')),
            'This is the agency''s guidance, not the statute. It calls its items a selection, not a full list. Turning it on makes one requirement for each district item and one for each campus you tick. Nothing is made twice. A campus requirement goes to the campus''s leader, a district one to the grant''s administrator. The due date is the district''s own.',
            'Requirements made.', null, 'primary'),
      _pp_a('edit', 'Edit the grant', 'fp_save_grant', jsonb_build_object('p_id', id_), _pp_fp_grant_fields(g, g -> 'people'),
            'The amount is what you enter for the compliance record. The award of record stays in Business and Finance.', 'Saved.'),
      _pp_a('alloc', 'Campus allocation', 'fp_set_allocation', jsonb_build_object('p_grant', id_),
            jsonb_build_array(_pp_f('p_unit', 'Campus', 'select', true, units -> 0 -> 'value', units), _pp_f('p_amount', 'Allocation', 'number', true), _pp_f('p_note', 'Note')),
            'Entered by a person. The system does not rank campuses or work out an allocation. It records an amount; it moves no money.', 'Saved.'),
      _pp_a('amend', 'Record an amendment', 'fp_add_amendment', jsonb_build_object('p_grant', id_),
            jsonb_build_array(_pp_f('p_on', 'Date', 'date', true), _pp_f('p_change', 'Change to the award (a minus sign for a decrease)', 'number', true), _pp_f('p_note', 'Note')),
            'An amendment is added. Earlier amounts are kept. It records the award as entered; it moves no money.', 'Recorded.'));
  end if;
  if coalesce((g ->> 'can_assign')::boolean, false) then
    acts := acts || jsonb_build_array(_pp_a('addreq', 'Add a requirement', 'fp_save_requirement', jsonb_build_object('p_grant', id_, 'p_id', null),
            jsonb_build_array(_pp_f('p_fields.name', 'Name', 'text', true), _pp_f('p_fields.topic', 'Area', 'text', false, '"Added by the district"'),
                              _pp_f('p_fields.citation', 'Citation, if any', 'text', false, null, null, 'Write it as the source prints it.'),
                              _pp_f('p_fields.asks', 'What it asks', 'long'),
                              _pp_f('p_fields.unit', 'Campus', 'select', false, '""', '[{"value": "", "label": "District"}]'::jsonb || units),
                              _pp_f('p_fields.responsible', 'Responsible', 'select', false, '""', '[{"value": "", "label": "No one yet"}]'::jsonb || _pp_people(g -> 'people')),
                              _pp_f('p_fields.due_on', 'Due', 'date')),
            'This is the district''s own requirement. It is shown as added by the district, not as part of a published library.', 'Added.'));
  end if;
  return jsonb_build_object('allowed', true, 'title', g ->> 'name',
    'intro', concat_ws(' ', (g ->> 'program') || ', ' || (g ->> 'school_year') || '. ' || (g ->> 'status') || '.', case when (g ->> 'sample')::boolean then 'Sample data.' end),
    'note', _pp_fp_limit(),
    'tiles', jsonb_build_array(
      _pp_t('Requirements', jsonb_array_length(live)::text, (jsonb_array_length(rq) - jsonb_array_length(live)) || ' not applicable or archived'),
      _pp_t('Accepted', (select count(*) from jsonb_array_elements(live) r where r ->> 'status' = 'Accepted')::text, 'documentation accepted by a reviewer', 'ok'),
      _pp_t('Waiting for review', (select count(*) from jsonb_array_elements(live) r where r ->> 'status' in ('Submitted', 'Resubmitted', 'Under review'))::text, null, 'warn'),
      _pp_t('Overdue', (select count(*) from jsonb_array_elements(live) r where r ->> 'flag' = 'Overdue')::text, null,
            case when exists (select 1 from jsonb_array_elements(live) r where r ->> 'flag' = 'Overdue') then 'bad' else 'ok' end)),
    'choices', jsonb_build_object('key', 'by', 'value', case when by_campus then 'campus' else 'topic' end,
                                  'options', _pp_o(array['topic', 'campus'], array['By requirement area', 'By campus'])),
    'actions', acts || case when coalesce((g ->> 'office')::boolean, false) then jsonb_build_array(
                         jsonb_build_object('id', 'pack', 'label', 'Audit package', 'open', _pp_open('Grants', jsonb_build_object('grant', id_, 'package', true)))) else '[]' end,
    'sections', jsonb_build_array(_pp_s('The award', jsonb_build_array(
        _pp_r('award', coalesce(g ->> 'agency', 'The award'), concat_ws(' · ', g ->> 'identifier', case when g ->> 'period_start' is not null then _pp_d(g -> 'period_start') || ' to ' || _pp_d(g -> 'period_end') end),
              case when coalesce((g ->> 'office')::boolean, false) then _pp_m(g -> 'current') end, 'Responsible: ' || coalesce(g ->> 'director_name', 'not set'))
        || jsonb_build_object('facts', _pp_facts('Award as entered here', case when coalesce((g ->> 'office')::boolean, false) then _pp_m(g -> 'current') end,
                                                 'First entered', case when coalesce((g ->> 'office')::boolean, false) and jsonb_array_length(coalesce(g -> 'amendments', '[]')) > 0 then _pp_m(g -> 'award') end,
                                                 'Grant in Business and Finance', g ->> 'grant_ref', 'Restrictions', g ->> 'restrictions'),
                              'lines', coalesce((select jsonb_agg(_pp_l(coalesce(x ->> 'unit_name', 'Campus'), coalesce(x ->> 'note', 'Allocation, as entered'), _pp_m(x -> 'amount'))) from jsonb_array_elements(coalesce(g -> 'allocations', '[]')) x), '[]')
                                    || coalesce((select jsonb_agg(_pp_l('Amendment, ' || _pp_d(x -> 'on_date'), concat_ws(' · ', x ->> 'note', x ->> 'by'), _pp_m(x -> 'change'))) from jsonb_array_elements(coalesce(g -> 'amendments', '[]')) x), '[]'))),
        'Nothing here.', 'The award of record, its budget and what has been spent are in Business and Finance. They are not connected to this screen yet.'))
      || coalesce((select jsonb_agg(_pp_s(k || ': ' || (select count(*) from jsonb_array_elements(rq) r2 where case when by_campus then coalesce(r2 ->> 'unit_name', 'District') else r2 ->> 'topic' end = k and r2 ->> 'status' = 'Accepted')
                                         || ' of ' || (select count(*) from jsonb_array_elements(rq) r2 where case when by_campus then coalesce(r2 ->> 'unit_name', 'District') else r2 ->> 'topic' end = k and r2 ->> 'status' not in ('Not applicable', 'Archived')) || ' accepted',
                                         (select jsonb_agg(_pp_fp_req_row(r, false)) from jsonb_array_elements(rq) r where case when by_campus then coalesce(r ->> 'unit_name', 'District') else r ->> 'topic' end = k)) order by first)
                     from (select case when by_campus then coalesce(r ->> 'unit_name', 'District') else r ->> 'topic' end k, min(i) first
                             from jsonb_array_elements(rq) with ordinality y(r, i) group by 1) groups),
                  jsonb_build_array(_pp_s('Requirements', '[]', 'No requirements yet.' || case when coalesce((g ->> 'can_manage')::boolean, false) then ' Turn on a compliance template, or add a requirement of the district''s own.' else '' end))));
end $$;

-- The audit package: an index of what is on file and who decided what, for one grant (and one campus).
create or replace function _pp_fp_package(a jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare p jsonb; rq jsonb; out_ jsonb;
begin
  begin p := fp_audit_package((a ->> 'grant')::uuid, nullif(a ->> 'unit', '')); exception when invalid_text_representation then p := null; end;
  if p is null or not coalesce((p ->> 'allowed')::boolean, true) then
    return jsonb_build_object('allowed', false, 'reason', 'The audit package is for Federal Programs staff.');
  end if;
  rq := coalesce(p -> 'requirements', '[]');
  out_ := (select coalesce(jsonb_agg(r), '[]') from jsonb_array_elements(rq) r where r ->> 'status' not in ('Accepted', 'Archived', 'Not applicable'));
  return jsonb_build_object('allowed', true, 'title', 'Audit package',
    'intro', concat_ws(' ', (p #>> '{grant,name}') || ', ' || (p #>> '{grant,school_year}') || coalesce(' · ' || (p ->> 'unit_name'), '') || '.',
                       concat_ws(' · ', p #>> '{grant,program}', p #>> '{grant,agency}', p #>> '{grant,identifier}') || '.',
                       'Award as entered here: ' || coalesce(_pp_m(p #> '{grant,current}'), '—') || '.',
                       'Made ' || coalesce(_pp_d(p -> 'made_at'), '') || ' by ' || coalesce(p ->> 'made_by', '') || '.'),
    'note', 'This index lists what is on file and who decided what. It is not a finding of compliance. Each file opens from its requirement.',
    'tiles', jsonb_build_array(_pp_t('Accepted or not applicable', (jsonb_array_length(rq) - jsonb_array_length(out_)) || ' of ' || jsonb_array_length(rq)),
                               _pp_t('Outstanding', jsonb_array_length(out_)::text, null, case when jsonb_array_length(out_) > 0 then 'warn' else 'ok' end)),
    'sections', jsonb_build_array(_pp_s('Requirements', (select jsonb_agg(
        _pp_r('pk:' || i, r ->> 'name', concat_ws(' · ', r ->> 'topic', r ->> 'citation', r ->> 'unit_name'), null, (r ->> 'status'), _pp_fp_tone(r))
        || jsonb_build_object('facts', _pp_facts('Not applicable', r ->> 'not_applicable_reason',
                                                 'Reviewed', case when r ->> 'reviewed_by' is not null then 'By ' || (r ->> 'reviewed_by') || ' on ' || coalesce(_pp_d(r -> 'reviewed_at'), '') end,
                                                 'Submitted', case when r ->> 'submitted_by' is not null then 'By ' || (r ->> 'submitted_by') || ' on ' || coalesce(_pp_d(r -> 'submitted_at'), '') end),
                              'lines', coalesce((select jsonb_agg(_pp_l(f ->> 'title', concat_ws(' · ', 'dated ' || _pp_d(f -> 'dated_on'), 'filed ' || _pp_d(f -> 'added_at') || ' by ' || coalesce(f ->> 'added_by', ''), 'SHA-256 ' || (f ->> 'sha256'))))
                                                  from jsonb_array_elements(coalesce(r -> 'files', '[]')) f), '[]')
                                       || coalesce((select jsonb_agg(_pp_l(_pp_d(h -> 'at') || ' ' || coalesce(h ->> 'by', ''), (h ->> 'became') || '. ' || (h ->> 'note')))
                                                      from jsonb_array_elements(coalesce(r -> 'history', '[]')) h where h ->> 'note' is not null), '[]')))
      from jsonb_array_elements(rq) with ordinality y(r, i)), 'No requirements.')));
end $$;

-- ------------------------------------------------------------------------------------------------ Evidence
create or replace function _pp_fp_evidence(a jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare o jsonb; mine jsonb;
begin
  if a ->> 'requirement' is not null then return _pp_fp_requirement(a); end if;
  o := fp_my_evidence();
  if o is null or not coalesce((o ->> 'allowed')::boolean, true) then return jsonb_build_object('allowed', false, 'reason', 'Nothing here is assigned to you, and your role does not include Federal Programs.'); end if;
  mine := coalesce(o -> 'mine', '[]');
  return jsonb_build_object('allowed', true, 'title', 'Evidence',
    'intro', concat_ws(' ', 'What is assigned to you or to the campus you lead, and what waits for your review. Open a requirement to see what it asks, file a document and submit it.',
                       case when (o ->> 'sample')::boolean then 'Sample data.' end),
    'note', _pp_fp_limit(),
    'sections', case when jsonb_array_length(coalesce(o -> 'to_review', '[]')) > 0
                     then jsonb_build_array(_pp_s('Waiting for your review', (select jsonb_agg(_pp_fp_req_row(r)) from jsonb_array_elements(o -> 'to_review') r))) else '[]' end
                || jsonb_build_array(_pp_s('Yours to document: ' || (select count(*) from jsonb_array_elements(mine) r where r ->> 'status' in ('Assigned', 'In progress', 'Returned')) || ' open',
                                           (select jsonb_agg(_pp_fp_req_row(r)) from jsonb_array_elements(mine) r), 'Nothing is assigned to you.')));
end $$;

create or replace function _pp_fp_requirement(a jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare id_ uuid; r jsonb; li jsonb; acts jsonb := '[]'; last jsonb;
begin
  begin id_ := (a ->> 'requirement')::uuid; exception when others then id_ := null; end;
  r := case when id_ is null then null else fp_requirement(id_) end;
  if r is null or not coalesce((r ->> 'allowed')::boolean, true) then
    return jsonb_build_object('allowed', false, 'reason', 'This requirement is not one you can open, or it does not exist.');
  end if;
  li := r -> 'library_item';
  last := (select h from jsonb_array_elements(coalesce(r -> 'history', '[]')) with ordinality y(h, i) where h ->> 'became' = 'Returned' order by i desc limit 1);
  if coalesce((r ->> 'can_work')::boolean, false) then
    acts := acts || jsonb_build_array(_pp_a('file', 'File a document', 'fp_attach_upload', jsonb_build_object('p_requirement', id_),
            jsonb_build_array(_pp_f('p_doc', 'The file', 'file', true), _pp_f('p_title', 'Title', 'text', false, null, null, 'Leave blank to use the requirement''s name. Do not name a student.')),
            'The same file can answer several requirements. It is stored once.', 'Filed.', null, 'primary'));
    if jsonb_array_length(coalesce(r -> 'my_files', '[]')) > 0 then
      acts := acts || jsonb_build_array(_pp_a('reuse', 'File one already on this grant', 'fp_attach_evidence', jsonb_build_object('p_requirement', id_),
              jsonb_build_array(_pp_f('p_document', 'The file', 'select', true, r #> '{my_files,0,document}',
                                      (select jsonb_agg(jsonb_build_object('value', f ->> 'document', 'label', f ->> 'title')) from jsonb_array_elements(r -> 'my_files') f)),
                                _pp_f('p_title', 'Title', 'text', false, null, null, 'Leave blank to keep the file''s title.'), _pp_f('p_dated_on', 'Date of the document', 'date'), _pp_f('p_note', 'Note')),
              'The same file can answer several requirements. It is stored once.', 'Filed.'));
    end if;
    if jsonb_array_length(coalesce(r -> 'evidence', '[]')) > 0 then
      acts := acts || jsonb_build_array(_pp_a('submit', 'Submit for review', 'fp_submit', jsonb_build_object('p_requirement', id_), jsonb_build_array(_pp_f('p_note', 'Note to the reviewer')),
              'Someone other than you reviews it. You can add a file again only if it is returned.', 'Submitted.'));
    end if;
  end if;
  if coalesce((r ->> 'can_review')::boolean, false) then
    acts := acts || jsonb_build_array(
      _pp_a('accept', 'Accept', 'fp_review', jsonb_build_object('p_requirement', id_, 'p_accept', true), jsonb_build_array(_pp_f('p_note', 'Note')),
            'You are accepting the documentation as this district''s reviewer. It records your decision and your name. It is not a finding that the district met the law.', 'Accepted.', null, 'primary'),
      _pp_a('return', 'Return for correction', 'fp_review', jsonb_build_object('p_requirement', id_, 'p_accept', false), jsonb_build_array(_pp_f('p_note', 'What is missing or wrong', 'long', true)),
            'The person who submitted it reads this.', 'Returned.', null, 'destructive'));
  end if;
  if coalesce((r ->> 'can_assign')::boolean, false) and r ->> 'status' not in ('Accepted', 'Archived') then
    acts := acts || jsonb_build_array(
      _pp_a('assign', 'Assign', 'fp_save_requirement', jsonb_build_object('p_grant', null, 'p_id', id_),
            jsonb_build_array(_pp_f('p_fields.responsible', 'Responsible', 'select', false, coalesce(r -> 'responsible', 'null'), '[{"value": null, "label": "No one yet"}]'::jsonb || _pp_people(r -> 'people')),
                              _pp_f('p_fields.due_on', 'Due', 'date', false, r -> 'due_on') || jsonb_build_object('blank', 'null')),
            'The due date is the district''s own. The guide sets none.', 'Saved.'),
      _pp_a('na', 'Not applicable', 'fp_mark_not_applicable', jsonb_build_object('p_requirement', id_),
            jsonb_build_array(_pp_f('p_reason', 'Reason', 'long', true, li -> 'not_applicable')),
            case when li ->> 'not_applicable' is not null then 'The guide prints the only reason it accepts for this item. It is filled in; confirm it is true of this district.'
                 else 'The guide prints no "not applicable" reason for this item. The reason is the district''s own and is kept with your name.' end, 'Marked.'),
      _pp_a('link', 'Link to the plan', 'fp_link_plan', jsonb_build_object('p_requirement', id_, 'p_strategy', null),
            jsonb_build_array(_pp_f('p_objective', 'Objective this supports', 'select', false, null,
                                    '[{"value": null, "label": "None"}]'::jsonb || coalesce((select jsonb_agg(jsonb_build_object('value', x ->> 'id', 'label', x ->> 'label')) from jsonb_array_elements(coalesce(r -> 'objectives', '[]')) x), '[]'))),
            'One record, not a copy: the plan stays where it is and this requirement points at it.', 'Linked.'));
  end if;
  return jsonb_build_object('allowed', true, 'title', r ->> 'name',
    'intro', concat_ws(' · ', r ->> 'grant_name', coalesce(r ->> 'unit_name', 'District'), (r ->> 'status') || coalesce(', ' || lower(r ->> 'flag'), '')),
    'note', _pp_fp_limit(),
    'actions', acts,
    'sections', jsonb_build_array(
      _pp_s('What it asks', jsonb_build_array(
          _pp_r('asks', coalesce(r ->> 'asks', 'The district added this requirement. It has no description yet.'), null, null,
                (r ->> 'status') || coalesce('. ' || (r ->> 'flag'), ''), _pp_fp_tone(r))
          || jsonb_build_object('facts', _pp_facts('Responsible', coalesce(r ->> 'responsible_name', 'no one yet'), 'Due', coalesce(_pp_d(r -> 'due_on'), 'no due date'),
                                                   'Citation', r ->> 'citation', 'Supports', concat_ws(': ', r #>> '{plan_link,plan_title}', coalesce(r #>> '{plan_link,strategy}', r #>> '{plan_link,objective}')),
                                                   'Returned', case when r ->> 'status' = 'Returned' and last is not null then 'By ' || coalesce(last ->> 'by', '') || '. ' || coalesce(last ->> 'note', '') end,
                                                   'Not applicable', case when r ->> 'status' = 'Not applicable' then r ->> 'not_applicable_reason' end),
                                'open', case when r #>> '{plan_link,plan}' is not null then _pp_open('Plans', jsonb_build_object('plan', r #>> '{plan_link,plan}')) end))
        || case when li is not null and jsonb_typeof(li) = 'object' then jsonb_build_array(
             _pp_r('library', (li ->> 'item') || ' of the ' || (li ->> 'template_name') || ', ' || (li ->> 'version'),
                   'This is the agency''s guidance, read on ' || coalesce(_pp_d(li #> '{source,read_on}'), '') || '. It is not the statute.', null, li ->> 'standing', 'warn')
             || jsonb_build_object('facts', _pp_facts('The law it points to', case when li -> 'law' is not null and jsonb_typeof(li -> 'law') = 'object' then (li #>> '{law,citation}') || ', read ' || coalesce(_pp_d(li #> '{law,read_on}'), '') else 'Not read for K12 Stack' end,
                                                      'Where the guide and the statute differ', li ->> 'note',
                                                      'Documentation the guide lists', (select string_agg(x #>> '{}', '; ') from jsonb_array_elements(coalesce(li -> 'evidence', '[]')) x),
                                                      'The only reason the guide accepts for "not applicable"', li ->> 'not_applicable')))
           else jsonb_build_array(_pp_r('library', 'Added by the district', 'It is not from a published library.')) end),
      _pp_s('Documentation on file', (select jsonb_agg(_pp_r(e ->> 'id', e ->> 'title', e ->> 'note', null, 'Filed ' || coalesce(_pp_d(e -> 'added_at'), ''))
                                                       || jsonb_build_object('facts', _pp_facts('Dated', _pp_d(e -> 'dated_on'), 'Filed by', e ->> 'added_by', 'Fingerprint', e ->> 'sha256',
                                                                                                'Also answers', (select string_agg((x ->> 'name') || case when coalesce(x ->> 'unit_name', 'District') <> 'District' then ' (' || (x ->> 'unit_name') || ')' else '' end, '; ')
                                                                                                                   from jsonb_array_elements(coalesce(e -> 'also_answers', '[]')) x))))
                                        from jsonb_array_elements(coalesce(r -> 'evidence', '[]')) e), 'Nothing filed yet.',
            'A file is stored once and linked wherever it answers a requirement. A newer file is added beside the older one; nothing filed is removed. Do not name a student in a title or a note.'),
      _pp_s('History', (select jsonb_agg(_pp_r('h:' || i, case when h ->> 'was' is not null and h ->> 'was' <> h ->> 'became' then (h ->> 'was') || ' to ' || (h ->> 'became') else h ->> 'became' end,
                                               h ->> 'note', null, concat_ws(', ', _pp_d(h -> 'at'), h ->> 'by')))
                          from jsonb_array_elements(coalesce(r -> 'history', '[]')) with ordinality y(h, i)), 'No history yet.')));
end $$;

-- ------------------------------------------------------------------------------------------------ Requirement library
create or replace function _pp_fp_library(a jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare o jsonb := fp_library_overview(); items jsonb; t0 jsonb;
begin
  if o is null or not coalesce((o ->> 'allowed')::boolean, true) then return jsonb_build_object('allowed', false, 'reason', 'Nothing here is assigned to you, and your role does not include Federal Programs.'); end if;
  items := coalesce(o -> 'items', '[]'); t0 := items -> 0;
  return jsonb_build_object('allowed', true, 'title', 'Requirement library',
    'intro', concat_ws(' ', 'The published compliance items K12 Stack holds, each with its source, its standing and the day it was read. A district cannot change them; it adds requirements of its own on a grant.',
                       case when t0 is not null then format('%s, %s. %s. %s items. The guide calls them a selection, not a full list, and says agency or audit staff decide whether documentation is enough. A newer version is added beside this one. Nothing here is overwritten.',
                                                            t0 ->> 'template_name', t0 ->> 'version', t0 ->> 'standing', jsonb_array_length(items)) end),
    'sections', coalesce((select jsonb_agg(_pp_s(t, (select jsonb_agg(_pp_r(i ->> 'id', (i ->> 'item') || ' ' || (i ->> 'name'), i ->> 'asks', null,
                                                                             i ->> 'level' || case when coalesce((i ->> 'in_use')::int, 0) > 0 then ', ' || (i ->> 'in_use') || ' in use' else '' end)
                                                                       || jsonb_build_object('facts', _pp_facts('The guide cites', coalesce(i ->> 'citation', 'No section'), 'The law', coalesce(i ->> 'law', 'The law it points to was not read.'),
                                                                                                                'Note', i ->> 'note', 'Not applicable only if', i ->> 'not_applicable',
                                                                                                                'Documentation it lists', (select string_agg(x #>> '{}', '; ') from jsonb_array_elements(coalesce(i -> 'evidence', '[]')) x))))
                                                      from jsonb_array_elements(items) i where i ->> 'topic' = t)) order by first)
                            from (select i ->> 'topic' t, min(n) first from jsonb_array_elements(items) with ordinality y(i, n) group by 1) topics), '[]')
                || jsonb_build_array(_pp_s('Sources read', (select jsonb_agg(_pp_r(s ->> 'id', s ->> 'citation', s ->> 'title', null, s ->> 'kind', case when s ->> 'kind' not in ('Statute', 'Regulation') then 'warn' end)
                                                                       || jsonb_build_object('facts', _pp_facts('Read', _pp_d(s -> 'read_on'), 'What was read', s ->> 'read', 'Where', s ->> 'url')))
                                                      from jsonb_array_elements(coalesce(o -> 'sources', '[]')) s), 'None.',
                                            'Not read, so nothing is built on them: the rest of the guide (Title II onward), 20 U.S.C. 7901 (maintenance of effort), ESEA section 1119, the McKinney-Vento Act, the Title I, Part A Program Guide, and the rest of 2 CFR part 200.')));
end $$;

-- ------------------------------------------------------------------------------------------------ the reader
-- One Planning and Funding screen for the phone, after the website's menu rule for it.
create or replace function planning_app_screen(p_screen text, p_args jsonb default '{}') returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb := coalesce(p_args, '{}'); out_ jsonb;
begin
  if current_person_id() is null then
    return jsonb_build_object('allowed', false, 'reason', 'Sign in to see Planning and Funding. It shows the district''s improvement plans and grant compliance.');
  end if;
  if p_screen is null or not exists (select 1 from app_menu_screens where stack = 'planning_funding' and screen = p_screen and screen not in ('Settings', 'Import')) then
    return jsonb_build_object('allowed', false, 'reason', 'There is no Planning and Funding screen by that name on the phone. Pull to refresh your Areas.');
  end if;
  if not _pp_may('planning_funding', p_screen) then
    return refuse('planning.view', 'This screen is for Planning and Accountability, Federal Programs and the cabinet. Ask the Director of Planning and Accountability if your work needs it.', 'phone ' || p_screen);
  end if;
  out_ := case p_screen
    when 'Overview' then _pp_pf_overview(a)
    when 'Plans' then case when a ->> 'plan' is not null then _pp_pf_plan(a) else _pp_pf_plans(a) end
    when 'Funding' then _pp_pf_funding(a)
    when 'Progress' then _pp_pf_progress(a)
    when 'Reviews' then _pp_pf_reviews(a)
    when 'Committees' then _pp_pf_committees(a)
    when 'What the law asks' then _pp_pf_law(a)
    when 'Compliance' then _pp_fp_compliance(a)
    when 'Grants' then _pp_fp_grants(a)
    when 'Evidence' then _pp_fp_evidence(a)
    when 'Requirement library' then _pp_fp_library(a)
    when 'Priorities' then _pp_pf_priorities(a) end;
  return coalesce(out_, jsonb_build_object('allowed', false, 'reason', 'This screen could not be read. Pull to try again.'))
         || jsonb_build_object('screen', p_screen, 'stack', 'planning_funding');
end $$;

-- ================================================================================================ Public Information
-- The 10th business day, as every list shows it: the date pir_* counted, and where it stands.
create or replace function _pp_pi_tenth(t jsonb) returns text
language sql stable set search_path = public as $$
  select case when t is null or jsonb_typeof(t) <> 'object' then null
              when t ->> 'state' = 'not counted' then 'Not counted. Pause and confirm.'
              else _pp_d(t -> 'due') || ': ' || case t ->> 'state'
                     when 'met' then case when (t ->> 'late')::boolean then 'met late' else 'met' end
                     when 'passed' then 'passed, nothing recorded'
                     when 'ended' then 'closed'
                     else _pp_plural(coalesce((t ->> 'left')::bigint, 0), 'business day', 'business days') || ' left' end end
$$;

create or replace function _pp_pi_tenth_tone(t jsonb) returns text
language sql immutable set search_path = public as $$
  select case t ->> 'state' when 'passed' then 'bad' when 'met' then case when (t ->> 'late')::boolean then 'warn' else 'ok' end
                            when 'open' then case when coalesce((t ->> 'left')::int, 99) <= 2 then 'warn' end end
$$;

-- Where one of a request's dates stands, as the website says it.
create or replace function _pp_pi_stands(d jsonb) returns text
language sql stable set search_path = public as $$
  select case d ->> 'state'
    when 'not counted' then coalesce(d ->> 'why', 'Not counted.')
    when 'met' then case when (d ->> 'late')::boolean then 'Done late' else 'Done' end || coalesce(', ' || (d ->> 'met_by'), '') || coalesce(', ' || _pp_d(d -> 'met_on'), '')
    when 'passed' then case when d ->> 'who' = 'requestor' then 'Passed, no answer recorded' when d ->> 'who' = 'attorney general' then 'Passed' else 'Passed, nothing recorded' end
    when 'ended' then 'The request was closed first.'
    else _pp_plural(coalesce((d ->> 'left')::bigint, 0), case when d ->> 'unit' = 'business_day' then 'business day' else 'day' end,
                    case when d ->> 'unit' = 'business_day' then 'business days' else 'days' end) || ' left' end
$$;

create or replace function _pp_pi_age(n jsonb) returns text
language sql immutable set search_path = public as $$
  select case when n is null then null when (n #>> '{}')::int = 0 then 'today' when (n #>> '{}')::int = 1 then '1 day ago' else (n #>> '{}') || ' days ago' end
$$;

create or replace function _pp_pi_status_tone(s text) returns text
language sql immutable set search_path = public as $$
  select case s when 'Received' then 'warn' when 'Awaiting requestor' then 'warn' when 'Closed' then 'ok' end
$$;

-- A request's row in the lists: number, words, requestor, when it came, its 10th business day.
create or replace function _pp_pi_request_row(r jsonb, p_screen text default 'Requests') returns jsonb
language sql stable set search_path = public as $$
  select _pp_r(r ->> 'id', r ->> 'tracking_no', r ->> 'summary', null,
               concat_ws('. ', r ->> 'status', case when r -> 'tenth' is not null and r ->> 'status' not in ('Closed', 'Withdrawn') then '10th business day ' || _pp_pi_tenth(r -> 'tenth') end),
               coalesce(_pp_pi_tenth_tone(r -> 'tenth'), _pp_pi_status_tone(r ->> 'status')))
         || jsonb_build_object('badge', case when (r ->> 'sample')::boolean then 'Sample data' end,
                               'due', case when r ->> 'status' not in ('Closed', 'Withdrawn') and r #>> '{tenth,state}' = 'open' then r #>> '{tenth,due}' end,
                               'facts', _pp_facts('Requestor', concat_ws(', ', r ->> 'requestor', r ->> 'organization'),
                                                  'Received', concat_ws(', ', _pp_d(r -> 'received_at'), lower(r ->> 'channel'), _pp_pi_age(r -> 'age')),
                                                  '10th business day', _pp_pi_tenth(r -> 'tenth'), 'Coordinator', r ->> 'coordinator',
                                                  'Original', case when r ? 'has_original' then case when (r ->> 'has_original')::boolean then 'File attached' else 'Text only' end end,
                                                  'Ended', r ->> 'close_reason'),
                               'open', _pp_open(p_screen, jsonb_build_object('r', r ->> 'id')))
$$;

-- The website's intake form: a request entered exactly as it arrived.
create or replace function _pp_pi_intake() returns jsonb
language sql stable set search_path = public as $$
  select _pp_a('intake', 'Enter a request', 'pir_intake', '{}',
    jsonb_build_array(
      _pp_f('p_fields.request_text', 'The request, in the requestor''s own words', 'long', true, null, null, 'Type or paste it exactly as written. It cannot be edited after you save; your own summary goes elsewhere.'),
      _pp_f('p_fields.channel', 'How it arrived', 'select', true, '"Email"', _pp_o(array['Email', 'Mail', 'In person', 'Fax', 'Other'])),
      _pp_f('p_fields.received_at', 'When the district received it', 'datetime', true, to_jsonb(now()), null, 'The day and time it reached the district, not when you are entering it.'),
      _pp_f('p_fields.late_entry_reason', 'If it arrived more than a day ago, why it is entered now'),
      _pp_f('p_fields.requestor_name', 'Requestor''s name (if given)', 'text', false, null, null, 'A requestor does not have to give a name.'),
      _pp_f('p_fields.requestor_organization', 'Organization (if given)'), _pp_f('p_fields.requestor_email', 'Email (if given)'),
      _pp_f('p_fields.requestor_phone', 'Phone (if given)'), _pp_f('p_fields.requestor_address', 'Mailing address (if given)'),
      _pp_f('p_fields.delivery', 'How they want the records', 'select', false, '"No preference stated"', _pp_o(array['No preference stated', 'Electronic copies', 'Paper copies', 'Inspection in person'])),
      _pp_f('p_fields.date_from', 'Records from (if stated)', 'date'), _pp_f('p_fields.date_to', 'Records to (if stated)', 'date')),
    'Do not ask why the records are wanted. Enter only what the requestor wrote.', 'Saved. A legal hold is placed and the task is with the coordinator.', null, 'primary')
  || jsonb_build_object('opens', jsonb_build_object('screen', 'Requests', 'key', 'r', 'from', 'id'))
$$;

-- ------------------------------------------------------------------------------------------------ Overview
create or replace function _pp_pi_overview(a jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare o jsonb := pir_overview(); c jsonb; g jsonb;
begin
  if o is null or not coalesce((o ->> 'allowed')::boolean, true) then
    return jsonb_build_object('allowed', false, 'reason', 'Your role does not include the Public Information Office. A records search the office has asked of you or your department is under Department work.');
  end if;
  c := coalesce(o -> 'counts', '{}'); g := coalesce(o -> 'ages', '{}');
  return jsonb_build_object('allowed', true, 'title', 'Public information requests',
    'intro', 'Every request the district has received, where each stands, and what was done. ' || coalesce(o ->> 'deadlines', ''),
    'actions', case when coalesce((o ->> 'can_intake')::boolean, false) then jsonb_build_array(_pp_pi_intake()) else '[]' end,
    'tiles', jsonb_build_array(
      _pp_t('Open', coalesce(c ->> 'open', '0'), coalesce(c ->> 'received', '0') || ' not yet started'),
      _pp_t('Waiting on the requestor', coalesce(c ->> 'awaiting_requestor', '0')),
      _pp_t('Received this month', coalesce(c ->> 'new_this_month', '0'), coalesce(c ->> 'closed_this_month', '0') || ' closed'),
      _pp_t('Past the 10th business day', coalesce(c ->> 'tenth_passed', '0'), 'open, with nothing recorded', case when coalesce((c ->> 'tenth_passed')::int, 0) > 0 then 'bad' end),
      _pp_t('Searches past due', coalesce(c ->> 'searches_overdue', '0'), coalesce(c ->> 'searches_open', '0') || ' asked of departments and not yet certified', case when coalesce((c ->> 'searches_overdue')::int, 0) > 0 then 'bad' end),
      _pp_t('Found items to decide', coalesce(c ->> 'to_review', '0'), 'requests, on Review', case when coalesce((c ->> 'to_review')::int, 0) > 0 then 'warn' end),
      _pp_t('A source to search or explain', coalesce(c ->> 'sources_open', '0'),
            case when coalesce((c ->> 'connectors_failing')::int, 0) > 0 then _pp_plural((c ->> 'connectors_failing')::bigint, 'connector', 'connectors') || ' failing' else 'requests, on Discovery' end,
            case when coalesce((c ->> 'sources_open')::int, 0) > 0 then 'warn' end),
      _pp_t('10th business day coming up', coalesce(c ->> 'tenth_soon', '0'), 'within ' || _pp_plural(coalesce((o ->> 'soon_days')::bigint, 0), 'business day', 'business days'),
            case when coalesce((c ->> 'tenth_soon')::int, 0) > 0 then 'warn' end),
      _pp_t('No coordinator', coalesce(c ->> 'no_coordinator', '0'), null, case when coalesce((c ->> 'no_coordinator')::int, 0) > 0 then 'warn' end)),
    'sections', jsonb_build_array(
      _pp_s('Open requests, by their 10th business day', (select jsonb_agg(_pp_pi_request_row(r || jsonb_build_object('requestor', null))) from jsonb_array_elements(coalesce(o -> 'oldest', '[]')) r), 'No request is open.',
            case when coalesce((c ->> 'tenth_not_counted')::int, 0) > 0 then _pp_plural((c ->> 'tenth_not_counted')::bigint, 'open request has', 'open requests have') || ' no counted date. ' else '' end
            || 'The 10th business day is from Tex. Gov''t Code §552.221(d), counted on the district''s calendar on Legal.'),
      _pp_s('How long open requests have been here', jsonb_build_array(
          _pp_r('a1', '3 days or fewer', null, coalesce(g ->> 'd0_3', '0')), _pp_r('a2', '4 to 7 days', null, coalesce(g ->> 'd4_7', '0')),
          _pp_r('a3', '8 to 14 days', null, coalesce(g ->> 'd8_14', '0')), _pp_r('a4', '15 days or more', null, coalesce(g ->> 'd15', '0'))), 'None.',
            'Calendar days since each request was received, as a fact. The dates the law sets are in the list above and on each request.'),
      _pp_s('How requests arrived, last 12 months', (select jsonb_agg(_pp_r('ch:' || i, x ->> 'channel', null, x ->> 'n')) from jsonb_array_elements(coalesce(o -> 'by_channel', '[]')) with ordinality y(x, i)), 'None yet.'),
      _pp_s('By category, last 12 months', (select jsonb_agg(_pp_r('cat:' || i, x ->> 'category', null, x ->> 'n')) from jsonb_array_elements(coalesce(o -> 'by_category', '[]')) with ordinality y(x, i)), 'None yet.'),
      _pp_s('Latest activity', (select jsonb_agg(_pp_r('ev:' || i, (x ->> 'tracking_no') || ': ' || (x ->> 'kind'), x ->> 'detail', null, concat_ws(', ', _pp_w(x -> 'at'), x ->> 'by'))
                                                 || jsonb_build_object('open', _pp_open('Requests', jsonb_build_object('r', x ->> 'request'))))
                                  from jsonb_array_elements(coalesce(o -> 'recent', '[]')) with ordinality y(x, i)), 'Nothing yet.')));
end $$;

-- ------------------------------------------------------------------------------------------------ Requests
create or replace function _pp_pi_requests(a jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare o jsonb; s text := coalesce(nullif(a ->> 's', ''), 'open'); q text := nullif(trim(coalesce(a ->> 'q', '')), '');
begin
  if a ->> 'r' is not null then return _pp_pi_request(a); end if;
  if s not in ('open', 'soon', 'passed', 'closed', 'all') then s := 'open'; end if;
  o := pir_request_list(s, q);
  if o is null or not coalesce((o ->> 'allowed')::boolean, true) then
    return jsonb_build_object('allowed', false, 'reason', 'Your role does not include the Public Information Office. A records search the office has asked of you or your department is under Department work.');
  end if;
  return jsonb_build_object('allowed', true, 'title', 'Requests',
    'intro', 'Each request keeps its original words, when and how it arrived, and everything done since.',
    'actions', case when coalesce((o ->> 'can_intake')::boolean, false) then jsonb_build_array(_pp_pi_intake()) else '[]' end,
    'choices', jsonb_build_object('key', 's', 'value', s, 'options', _pp_o(array['open', 'soon', 'passed', 'closed', 'all'],
                                  array['Open', '10th business day coming up', 'Past the 10th business day', 'Closed and withdrawn', 'All'])),
    'search', jsonb_build_object('key', 'q', 'value', q, 'prompt', 'Search the number, the words or the name'),
    'sections', jsonb_build_array(_pp_s('Requests', (select jsonb_agg(_pp_pi_request_row(r)) from jsonb_array_elements(coalesce(o -> 'requests', '[]')) r),
      case when q is not null then 'No request matches that search.' when s = 'open' then 'No request is open. When one arrives by mail, email or in person, enter it here.' else 'None.' end)));
end $$;

-- Attaching the file of a request's original from the phone: the file is stored as the person, as on the website,
-- then pir_attach_original attaches it and checks who may.
create or replace function pir_attach_upload(p_id uuid, p_doc jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb := authorize('pir.intake', 'public_information_office'); r pir_requests; d jsonb;
begin
  if not (a ->> 'allowed')::boolean then return a; end if;
  select * into r from pir_requests where id = p_id;
  if not found then return refuse('pir.intake', 'No such request.'); end if;
  if r.original_document is not null then return refuse('pir.intake', 'The original is already attached. It is not replaced.'); end if;
  if p_doc is null then return jsonb_build_object('allowed', false, 'reason', 'Choose a file to send.'); end if;
  d := _uploaded_doc(p_doc, r.tracking_no || ' original', 'public_information_request', jsonb_build_array(jsonb_build_object('table', 'pir_requests', 'id', p_id)));
  if d is null or not coalesce((d ->> 'allowed')::boolean, false) then
    return coalesce(d, jsonb_build_object('allowed', false, 'reason', 'The file did not finish uploading. Try again.'));
  end if;
  return pir_attach_original(p_id, (d ->> 'id')::uuid);
end $$;

-- One certification, as the office and the department both read it.
create or replace function _pp_pi_cert(c jsonb) returns jsonb
language sql stable set search_path = public as $$
  select case when c is null or jsonb_typeof(c) <> 'object' then '[]'::jsonb else
    _pp_facts('Answer', case when c ->> 'found' = 'Records found' then 'Records found: ' || coalesce(c ->> 'record_count', '') else 'Nothing responsive' end,
              'Certified', concat_ws(', ', c ->> 'by', _pp_d(c -> 'at')), 'Searched', c ->> 'places', 'How', c ->> 'method',
              'Not searched', coalesce(c ->> 'not_searched', 'Lists nothing as not searched.'), 'Hours', c ->> 'hours') end
$$;

create or replace function _pp_pi_request(a jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare id_ uuid; r jsonb; q jsonb; open_ boolean; m boolean; cl boolean; s4 jsonb; acts jsonb := '[]'; units jsonb; k jsonb; people jsonb;
begin
  begin id_ := (a ->> 'r')::uuid; exception when others then id_ := null; end;
  r := case when id_ is null then null else pir_request(id_) end;
  if r is null or not coalesce((r ->> 'allowed')::boolean, true) then
    return jsonb_build_object('allowed', false, 'reason', coalesce(r ->> 'reason', 'That request is not available.'));
  end if;
  q := coalesce(r -> 'requestor', '{}'); open_ := r ->> 'status' not in ('Closed', 'Withdrawn');
  m := coalesce((r ->> 'can_manage')::boolean, false); cl := coalesce((r ->> 'can_close')::boolean, false); s4 := coalesce(r -> 'search', '{}');
  people := (select coalesce(jsonb_agg(jsonb_build_object('value', p ->> 'id', 'label', p ->> 'name')), '[]') from jsonb_array_elements(coalesce(r -> 'people', '[]')) p);
  units := (select coalesce(jsonb_agg(jsonb_build_object('value', u ->> 'id', 'label', (u ->> 'name') || coalesce(' (' || (u ->> 'lead') || ')', ' (no one to ask yet)'))), '[]')
              from jsonb_array_elements(coalesce(r -> 'units', '[]')) u
             where not exists (select 1 from jsonb_array_elements(coalesce(r -> 'assignments', '[]')) x where x ->> 'unit' = u ->> 'id' and x ->> 'status' <> 'Cancelled'));
  if open_ and m then
    -- Record a step: one form for each kind of step the rules know, with its own fields.
    for k in select x from jsonb_array_elements(coalesce(r -> 'clock_kinds', '[]')) x loop
      acts := acts || jsonb_build_array(_pp_a('step:' || (k ->> 'kind'), k ->> 'kind', 'pir_record_event', jsonb_build_object('p_id', id_, 'p_kind', k ->> 'kind'),
              jsonb_build_array(_pp_f('p_on', 'The day it happened', 'date', true, r -> 'today'))
              || coalesce((select jsonb_agg(_pp_f('p_fields.' || (f ->> 'name'), f ->> 'label',
                                                  case coalesce(f ->> 'type', 'text') when 'date' then 'date' when 'number' then 'number' when 'select' then 'select' when 'textarea' then 'long' else 'text' end,
                                                  coalesce((f ->> 'required')::boolean, false), null,
                                                  case when f -> 'options' is not null then (select jsonb_agg(jsonb_build_object('value', coalesce(o2 ->> 'value', o2 #>> '{}'), 'label', coalesce(o2 ->> 'label', o2 #>> '{}'))) from jsonb_array_elements(f -> 'options') o2) end))
                             from jsonb_array_elements(coalesce(k -> 'fields', '[]')) f), '[]')
              || jsonb_build_array(_pp_f('p_note', 'Note (optional)')),
              (k ->> 'says') || coalesce(' (' || (k ->> 'citation') || ')', '') || ' Record what was done and the day it was done. Recording it sends nothing.',
              'Recorded in the history.', null, null, 'Record a step'));
    end loop;
    if jsonb_array_length(units) > 0 then
      acts := acts || jsonb_build_array(_pp_a('ask', 'Ask a department', 'pir_assign', jsonb_build_object('p_request', id_, 'p_person', null),
              jsonb_build_array(_pp_f('p_unit', 'Department or campus', 'select', true, units -> 0 -> 'value', units),
                                _pp_f('p_due', 'Due', 'date', true, r -> 'default_due'),
                                _pp_f('p_asked', 'What they are asked to find', 'long', true, null, null, 'Write what this department needs to act on. They do not see the request or who asked.'),
                                _pp_f('p_where', 'Where to look (optional)', 'long')),
              'It goes to the head of the department and shows among their tasks.' || coalesce(' The district''s own next date on this request is ' || _pp_d(r -> 'next_date') || '; ask for an answer before it.', '')
                || ' The due date is the district''s practice, not law.', 'Asked. They have been told.'));
    end if;
    acts := acts || jsonb_build_array(
      _pp_a('edit', 'Change the working details', 'pir_update', jsonb_build_object('p_id', id_),
            jsonb_build_array(_pp_f('p_fields.summary', 'Working summary', 'long', false, r -> 'summary', null, 'Your reading of the request. The original is not changed.'),
                              _pp_f('p_fields.category', 'Category', 'text', false, r -> 'category', null, 'For example: Finance, Personnel, Student, Construction.'),
                              _pp_f('p_fields.coordinator', 'Coordinator', 'select', false, coalesce(r -> 'coordinator', '""'), '[{"value": "", "label": "No one"}]'::jsonb || people),
                              _pp_f('p_fields.delivery', 'How they want the records', 'select', false, r -> 'delivery', _pp_o(array['No preference stated', 'Electronic copies', 'Paper copies', 'Inspection in person'])),
                              _pp_f('p_fields.date_from', 'Records from', 'date', false, r -> 'date_from'), _pp_f('p_fields.date_to', 'Records to', 'date', false, r -> 'date_to'),
                              _pp_f('p_fields.requestor_name', 'Requestor''s name', 'text', false, q -> 'name'), _pp_f('p_fields.requestor_organization', 'Organization', 'text', false, q -> 'organization'),
                              _pp_f('p_fields.requestor_email', 'Email', 'text', false, q -> 'email'), _pp_f('p_fields.requestor_phone', 'Phone', 'text', false, q -> 'phone'),
                              _pp_f('p_fields.requestor_address', 'Mailing address', 'text', false, q -> 'address')),
            'Each change is written to the history with what it was before.', 'Saved. The change is in the history.'));
    if r ->> 'status' <> 'In progress' then
      acts := acts || jsonb_build_array(_pp_a('underway', 'Work is under way', 'pir_set_status', jsonb_build_object('p_id', id_, 'p_to', 'In progress', 'p_note', null, 'p_reason', null), '[]', null, 'Saved.', null, null, 'Where it stands'));
    end if;
    if r ->> 'status' <> 'Awaiting requestor' then
      acts := acts || jsonb_build_array(_pp_a('waiting', 'Waiting on the requestor', 'pir_set_status', jsonb_build_object('p_id', id_, 'p_to', 'Awaiting requestor', 'p_reason', null),
              jsonb_build_array(_pp_f('p_note', 'What the office is waiting on', 'long', true)),
              'This is the office''s bookkeeping. Whether a clock is paused is a question of law this screen does not answer.', 'Saved.', null, null, 'Where it stands'));
    end if;
  end if;
  if coalesce((r ->> 'can_intake')::boolean, false) then
    acts := acts || jsonb_build_array(_pp_a('note', 'Add a note', 'pir_note', jsonb_build_object('p_id', id_), jsonb_build_array(_pp_f('p_note', 'Note', 'long', true)), null, 'Added to the history.'));
    if r -> 'original' is null or jsonb_typeof(r -> 'original') <> 'object' then
      acts := acts || jsonb_build_array(_pp_a('orig', 'Attach the original', 'pir_attach_upload', jsonb_build_object('p_id', id_),
              jsonb_build_array(_pp_f('p_doc', 'The letter, the email or the counter form', 'file', true)),
              'It is attached once, kept with its own fingerprint, and not replaced.', 'Attached.'));
    end if;
  end if;
  if open_ and cl then
    acts := acts || jsonb_build_array(
      _pp_a('close', 'Close', 'pir_set_status', jsonb_build_object('p_id', id_, 'p_to', 'Closed'),
            jsonb_build_array(_pp_f('p_reason', 'How it ended', 'select', true, '"Released in full"', _pp_o(array['Released in full', 'Released in part', 'No responsive information', 'Duplicate of another request', 'Other'])),
                              _pp_f('p_note', 'How the request was answered', 'long', true)),
            'Closing records what happened. It releases nothing and sends nothing.', 'Closed. The legal hold stays until a person releases it.', null, 'primary', 'Where it stands'),
      _pp_a('withdraw', 'Record a withdrawal', 'pir_set_status', jsonb_build_object('p_id', id_, 'p_to', 'Withdrawn', 'p_reason', null),
            jsonb_build_array(_pp_f('p_note', 'How and when the requestor withdrew it', 'long', true)),
            'Record only what the requestor did. Whether a request is treated as withdrawn by law is not decided here.', 'Recorded.', null, null, 'Where it stands'));
  end if;
  if not open_ and cl then
    acts := acts || jsonb_build_array(_pp_a('reopen', 'Reopen', 'pir_set_status', jsonb_build_object('p_id', id_, 'p_to', 'In progress', 'p_reason', null),
            jsonb_build_array(_pp_f('p_note', 'Why', 'long', true)), null, 'Reopened.', null, null, 'Where it stands'));
  end if;
  acts := acts || jsonb_build_array(jsonb_build_object('id', 'discovery', 'label', 'Discovery', 'open', _pp_open('Discovery', jsonb_build_object('r', id_))),
                                    jsonb_build_object('id', 'review', 'label', 'Review', 'open', _pp_open('Review', jsonb_build_object('r', id_))));
  return jsonb_build_object('allowed', true, 'title', r ->> 'tracking_no', 'sensitive', true,
    'intro', concat_ws(' ', (r ->> 'status') || '.', case when (r ->> 'sample')::boolean then 'Sample data.' end,
                       'Received ' || coalesce(_pp_w(r -> 'received_at'), '') || ' by ' || lower(coalesce(r ->> 'channel', '')) || ', ' || coalesce(_pp_pi_age(r -> 'age'), '') || '.'),
    'actions', acts,
    'sections', jsonb_build_array(
      _pp_s('The request, as it arrived', jsonb_build_array(_pp_r('text', 'The original', null, null, 'No one can edit it')
          || jsonb_build_object('text', r ->> 'request_text',
               'facts', _pp_facts('Fingerprint (SHA-256)', r ->> 'fingerprint',
                                  'File of the original', case when jsonb_typeof(r -> 'original') = 'object' then (r #>> '{original,title}') || '. It is attached once and not replaced.' else 'None attached (the letter, the email or the counter form).' end,
                                  'Entered late', r ->> 'late_entry_reason')))),
      _pp_s('Dates under chapter 552', (select jsonb_agg(
          _pp_r(d ->> 'key', d ->> 'title', d ->> 'says',
                case when d ->> 'due' is not null then _pp_d(d -> 'due') end, _pp_pi_stands(d),
                case d ->> 'state' when 'passed' then case when d ->> 'who' = 'district' and not coalesce((d ->> 'optional')::boolean, false) then 'bad' else 'warn' end
                                   when 'met' then case when (d ->> 'late')::boolean then 'warn' else 'ok' end
                                   when 'open' then case when coalesce((d ->> 'left')::int, 99) <= 2 then 'warn' end end)
          || jsonb_build_object('due', case when d ->> 'state' = 'open' then d ->> 'due' end,
               'facts', _pp_facts('Whose date', case d ->> 'who' when 'requestor' then 'The requestor''s' when 'attorney general' then 'The Attorney General''s' when 'third party' then 'A third party''s' end,
                                  'Only if the district sues', case when (d ->> 'optional')::boolean then 'Yes' end,
                                  'Law', d ->> 'citation',
                                  'Counsel', case when d ->> 'reading' = 'confirmed' then 'Confirmed by the district''s counsel' when d ->> 'state' = 'not counted' then null else 'Not yet confirmed by the district''s counsel' end,
                                  'Date', case when d ->> 'due' is not null then concat_ws(' ', d ->> 'wording', _pp_d(d -> 'due')) || case when (d ->> 'extended')::boolean then ', with the 10 more days' else '' end end,
                                  'Counted', case when d ->> 'due' is not null then (d ->> 'count') || ' ' || case d ->> 'unit' when 'business_day' then 'business days' else 'calendar days' end || ' from ' || coalesce(_pp_d(d -> 'from'), '') end,
                                  'Met by any of', (select string_agg(lower(w ->> 'kind') || ' (' || replace(w ->> 'citation', 'Tex. Gov''t Code ', '') || ')', '; ') from jsonb_array_elements(coalesce(d -> 'ways', '[]')) w),
                                  'Note', d ->> 'note'),
               'lines', coalesce((select jsonb_agg(_pp_l(c2 ->> 'text', replace(c2 ->> 'citation', 'Tex. Gov''t Code ', ''),
                                                         case when (c2 ->> 'ok')::boolean then 'On record' when (c2 ->> 'ok')::boolean = false then 'Not on record' else 'Confirm' end))
                                    from jsonb_array_elements(coalesce(d -> 'conditions', '[]')) c2), '[]'),
               'actions', case when d ->> 'who' = 'requestor' and d ->> 'state' = 'passed' and cl and open_ then jsonb_build_array(
                   _pp_a('wd:' || (d ->> 'key'), 'Record as withdrawn', 'pir_withdraw_by_rule', jsonb_build_object('p_id', id_, 'p_rule', d ->> 'key'),
                         jsonb_build_array(_pp_f('p_note', 'Note (optional)', 'long')),
                         coalesce(d ->> 'says', '') || ' (' || coalesce(d ->> 'citation', '') || ') The server checks that the date has passed with no answer on record and that each condition is on record. You are recording the district''s decision; the software does not make it.',
                         'Recorded as withdrawn. The legal hold stays until a person releases it.')) else '[]' end))
        from jsonb_array_elements(coalesce(r -> 'dates', '[]')) d), 'No date is counted.',
        'Counted from ' || lower(coalesce(r #>> '{start,basis}', '')) || ', ' || coalesce(_pp_d(r #> '{start,day}'), '') || coalesce(' (' || (r #>> '{start,citation}') || ')', '')
          || ', in business days as the district''s calendar on Legal has them. A date is counted only from a rule read from the statute. This is not legal advice. Nothing here is decided by the software: a person records each step.'),
      _pp_s('Departments', (select jsonb_agg(
          _pp_r(x ->> 'id', x ->> 'unit_name', x ->> 'asked', case when x ->> 'status' <> 'Cancelled' then 'Due ' || _pp_d(x -> 'due') end,
                case when x ->> 'status' = 'Assigned' then 'Not yet certified' || case when (x ->> 'overdue')::boolean then '. Past due' else '. ' || _pp_plural(coalesce((x ->> 'left')::bigint, 0), 'business day', 'business days') || ' left' end else x ->> 'status' end,
                case when x ->> 'status' = 'Certified' then 'ok' when (x ->> 'overdue')::boolean then 'bad' when x ->> 'status' = 'Assigned' then 'warn' end)
          || jsonb_build_object('due', case when x ->> 'status' = 'Assigned' then x ->> 'due' end,
               'facts', _pp_facts('Asked of', concat_ws(', handed to ', x ->> 'person_name', x ->> 'handed_to'), 'Where to look', x ->> 'where_to_look', 'Sent back', x ->> 'sent_back_reason',
                                  'Cancelled', x ->> 'cancelled_reason', 'On or after the request''s own next date', case when (x ->> 'late_for_request')::boolean then 'Yes' end,
                                  'Earlier certifications kept', case when jsonb_array_length(coalesce(x -> 'earlier', '[]')) > 0 then jsonb_array_length(x -> 'earlier')::text end)
                        || _pp_pi_cert(x -> 'certification'),
               'open', _pp_open('Department work', jsonb_build_object('a', x ->> 'id')),
               'actions', case when not open_ or not m then '[]'::jsonb
                               when x ->> 'status' = 'Assigned' then jsonb_build_array(
                                 _pp_a('chg:' || (x ->> 'id'), 'Change', 'pir_update_assignment', jsonb_build_object('p_id', x ->> 'id'),
                                       jsonb_build_array(_pp_f('p.due', 'Due', 'date', true, x -> 'due'), _pp_f('p.asked', 'What they are asked to find', 'long', true, x -> 'asked'),
                                                         _pp_f('p.where_to_look', 'Where to look', 'long', false, x -> 'where_to_look')), null, 'Changed. The change is in the request''s history.'),
                                 _pp_a('cxl:' || (x ->> 'id'), 'Cancel', 'pir_cancel_assignment', jsonb_build_object('p_id', x ->> 'id'),
                                       jsonb_build_array(_pp_f('p_reason', 'Why this department''s search is not needed', 'long', true)),
                                       'A cancelled assignment is not a search. The reason is kept.', 'Cancelled. The reason is kept with the request.', null, 'destructive'))
                               when x ->> 'status' = 'Certified' then jsonb_build_array(
                                 _pp_a('back:' || (x ->> 'id'), 'Send back', 'pir_send_back', jsonb_build_object('p_id', x ->> 'id'),
                                       jsonb_build_array(_pp_f('p_reason', 'What more is asked', 'long', true), _pp_f('p_due', 'New due date', 'date', true, r -> 'default_due')),
                                       'The department reads this. Their first certification stays on record; the next is a new one.', 'Sent back. The first certification is kept.'))
                               else '[]'::jsonb end))
        from jsonb_array_elements(coalesce(r -> 'assignments', '[]')) x), 'No department has been asked to search.',
        case when not coalesce((s4 ->> 'asked')::int, 0) > 0 then 'A search is on record only when a department certifies it.'
             when coalesce((s4 ->> 'complete')::boolean, false) then _pp_plural((s4 ->> 'certified')::bigint, 'department has', 'departments have') || ' certified. That is each department''s own account of where it searched; it is not a finding that nothing else exists.'
             else 'The search is not complete. ' || (s4 ->> 'certified') || ' of ' || (s4 ->> 'asked') || ' asked have certified' || case when coalesce((s4 ->> 'overdue')::int, 0) > 0 then '; ' || (s4 ->> 'overdue') || ' past due' else '' end
                  || '. The request cannot be closed as released or as having nothing responsive until each has certified or its assignment is cancelled.' end
        || ' Discovery lists every source for this request: ' || coalesce(s4 ->> 'sources_searched', '0') || ' searched there, ' || coalesce(s4 ->> 'found', '0') || ' found. A department sees what is written for it here, not who asked or the request as it arrived. Internal due dates are the district''s practice, not law.'),
      _pp_s('Requestor', jsonb_build_array(_pp_r('requestor', coalesce(q ->> 'name', 'No name given'), q ->> 'organization')
          || jsonb_build_object('facts', _pp_facts('Email', q ->> 'email', 'Phone', q ->> 'phone', 'Address', q ->> 'address',
                                                   'Wants', lower(coalesce(r ->> 'delivery', '')),
                                                   'Records from', _pp_d(r -> 'date_from'), 'Records to', _pp_d(r -> 'date_to'),
                                                   'Contact details', case when q ->> 'email' is null and q ->> 'phone' is null and q ->> 'address' is null then 'None given. A requestor does not have to give any.' end)))),
      _pp_s('The office''s working file', jsonb_build_array(_pp_r('file', coalesce(r ->> 'summary', 'No working summary yet.'), null, null, r ->> 'status', _pp_pi_status_tone(r ->> 'status'))
          || jsonb_build_object('facts', _pp_facts('Category', coalesce(r ->> 'category', 'not set'), 'Coordinator', coalesce(r ->> 'coordinator_name', 'no one'),
                                                   'Entered', concat_ws(' on ', 'by ' || (r ->> 'entered_by'), _pp_d(r -> 'entered_at')),
                                                   'Task', case when jsonb_typeof(r -> 'task') = 'object' then lower(r #>> '{task,status}') || ', with ' || coalesce((select string_agg(x #>> '{}', ', ') from jsonb_array_elements(coalesce(r #> '{task,assignees}', '[]')) x), 'no one') else 'none' end,
                                                   'Legal hold', case when jsonb_typeof(r -> 'hold') = 'object' then 'H-' || (r #>> '{hold,hold_no}') || ' ' || (r #>> '{hold,status}') || coalesce('. ' || (r #>> '{hold,reason}'), '')
                                                                      else 'None placed (the district has turned the automatic hold off, or no one could be named on it)' end,
                                                   'Ended', r ->> 'close_reason'))),
        'Nothing here.', 'A status is the office''s own bookkeeping. Dates are counted from the steps recorded, never from a status.'),
      _pp_s('History', (select jsonb_agg(_pp_r(coalesce(e ->> 'id', 'h' || i), e ->> 'kind', e ->> 'detail', null,
                                               concat_ws(', ', _pp_w(e -> 'at'), e ->> 'by') || case when (e ->> 'corrected')::boolean then '. Does not count' else '' end,
                                               case when (e ->> 'corrected')::boolean then 'warn' end)
                                         || jsonb_build_object('actions', case when coalesce((e ->> 'dated')::boolean, false) and not coalesce((e ->> 'corrected')::boolean, false) and cl and open_
                                             then jsonb_build_array(_pp_a('fix:' || (e ->> 'id'), 'Correct', 'pir_correct_event', jsonb_build_object('p_event', (e ->> 'id')::bigint),
                                                    jsonb_build_array(_pp_f('p_reason', 'Why this entry does not count', 'long', true)),
                                                    'The entry is not removed. A second entry says it does not count, and why.', 'Corrected. The entry stays in the history and no longer counts.')) else '[]' end))
                          from jsonb_array_elements(coalesce(r -> 'history', '[]')) with ordinality y(e, i)), 'Nothing yet.',
            'The history only grows. No entry is edited or removed. A mistaken step is corrected by a second entry that says it does not count.')));
end $$;

-- ------------------------------------------------------------------------------------------------ Department work
create or replace function _pp_pi_assignment_row(x jsonb, office boolean) returns jsonb
language sql stable set search_path = public as $$
  select _pp_r(x ->> 'id', (x ->> 'tracking_no') || ': ' || (x ->> 'unit_name'), x ->> 'asked', 'Due ' || _pp_d(x -> 'due'),
               case when x ->> 'status' = 'Assigned' then case when (x ->> 'sent_back')::boolean then 'Sent back: more is asked' else 'Not yet certified' end
                                                       || case when (x ->> 'overdue')::boolean then '. Past due' else '. ' || _pp_plural(coalesce((x ->> 'left')::bigint, 0), 'business day', 'business days') || ' left' end
                    else (x ->> 'status') || coalesce('. ' || (x #>> '{certification,found}') || coalesce(': ' || (x #>> '{certification,record_count}'), ''), '') end,
               case when x ->> 'status' = 'Certified' then 'ok' when (x ->> 'overdue')::boolean then 'bad' when x ->> 'status' = 'Assigned' then 'warn' end)
         || jsonb_build_object('badge', case when (x ->> 'sample')::boolean then 'Sample data' end,
                               'due', case when x ->> 'status' = 'Assigned' then x ->> 'due' end,
                               'facts', _pp_facts('Asked of', concat_ws(', handed to ', x ->> 'person_name', x ->> 'handed_to'),
                                                  'On or after the request''s own next date', case when (x ->> 'late_for_request')::boolean then 'Yes' end),
                               'open', _pp_open('Department work', jsonb_build_object('a', x ->> 'id')))
$$;

create or replace function _pp_pi_department_work(a jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare o jsonb; all_ boolean; mine jsonb; every jsonb;
begin
  if a ->> 'a' is not null then return _pp_pi_assignment(a); end if;
  o := pir_department_work(case when a ->> 'scope' = 'all' then 'all' else 'mine' end);
  if o is null or not coalesce((o ->> 'allowed')::boolean, true) then return jsonb_build_object('allowed', false, 'reason', coalesce(o ->> 'reason', 'Sign in as district staff to see what is asked of you.')); end if;
  all_ := o ->> 'scope' = 'all'; mine := coalesce(o -> 'mine', '[]'); every := coalesce(o -> 'all', '[]');
  return jsonb_build_object('allowed', true, 'title', 'Department work',
    'intro', 'Records searches the Public Information Office has asked of you or your department, and what you certified.',
    'note', 'A certification is your own account: where you searched, how, what you found, and anything you did not search. It is kept as you wrote it. You are not shown who asked for the records, and you do not need to know why: every request is treated alike (Tex. Gov''t Code §552.223). Due dates here are the district''s practice; the dates the law sets are the office''s to track.',
    'choices', case when coalesce((o ->> 'office')::boolean, false) then jsonb_build_object('key', 'scope', 'value', case when all_ then 'all' else 'mine' end,
                                                                                           'options', _pp_o(array['mine', 'all'], array['Asked of me', 'Every department'])) end,
    'tiles', case when all_ then jsonb_build_array(
        _pp_t('Not yet certified', (select count(*) from jsonb_array_elements(every) x where x ->> 'status' = 'Assigned')::text),
        _pp_t('Past due', (select count(*) from jsonb_array_elements(every) x where (x ->> 'overdue')::boolean)::text, null,
              case when exists (select 1 from jsonb_array_elements(every) x where (x ->> 'overdue')::boolean) then 'bad' end),
        _pp_t('Certified, request still open', (select count(*) from jsonb_array_elements(every) x where x ->> 'status' = 'Certified')::text)) else '[]' end,
    'sections', case when all_ then jsonb_build_array(
        _pp_s('Every department', (select jsonb_agg(_pp_pi_assignment_row(x, true)) from jsonb_array_elements(every) x), 'Nothing is asked of any department.'),
        _pp_s('By department', (select jsonb_agg(_pp_r('u:' || i, u ->> 'name', null, null, concat_ws(', ', (u ->> 'open') || ' not yet certified', (u ->> 'overdue') || ' past due', (u ->> 'certified') || ' certified'),
                                                       case when coalesce((u ->> 'overdue')::int, 0) > 0 then 'bad' end))
                                  from jsonb_array_elements(coalesce(o -> 'by_unit', '[]')) with ordinality y(u, i)), 'None.'))
      else jsonb_build_array(
        _pp_s('Asked of you', (select jsonb_agg(_pp_pi_assignment_row(x, false)) from jsonb_array_elements(mine) x where x ->> 'status' = 'Assigned'), 'Nothing is asked of you now.'),
        _pp_s('Certified', (select jsonb_agg(_pp_pi_assignment_row(x, false)) from jsonb_array_elements(mine) x where x ->> 'status' = 'Certified'), 'Nothing certified on an open request.')) end);
end $$;

create or replace function _pp_pi_assignment(a jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare id_ uuid; x jsonb; can boolean; acts jsonb := '[]';
begin
  begin id_ := (a ->> 'a')::uuid; exception when others then id_ := null; end;
  x := case when id_ is null then null else pir_assignment(id_) end;
  if x is null or not coalesce((x ->> 'allowed')::boolean, true) then
    return jsonb_build_object('allowed', false, 'reason', coalesce(x ->> 'reason', 'This search was not asked of you or your department.'));
  end if;
  can := coalesce((x ->> 'mine')::boolean, false) and x ->> 'status' = 'Assigned' and coalesce((x ->> 'request_open')::boolean, false);
  if can then
    acts := acts || jsonb_build_array(_pp_a('certify', 'Certify your search', 'pir_certify', jsonb_build_object('p_id', id_),
      jsonb_build_array(_pp_f('p.places', 'Where you searched', 'long', true, null, null, 'The mailboxes, shared drives, systems, cabinets and people'),
                        _pp_f('p.method', 'How you searched', 'long', true, null, null, 'The words, the dates, who you asked'),
                        _pp_f('p.not_searched', 'Anything that may hold records and that you did not search, and why', 'long', false, null, null, 'Leave empty only if there is nothing'),
                        _pp_f('p.found', 'What you found', 'select', true, '""', '[{"value": "", "label": "Choose"}]'::jsonb || _pp_o(array['Records found', 'Nothing responsive'])),
                        _pp_f('p.record_count', 'How many records (an estimate is fine; say so above)', 'number') || jsonb_build_object('blank', 'null'),
                        _pp_f('p.hours', 'Hours spent (optional)', 'number') || jsonb_build_object('blank', 'null'),
                        _pp_f('p.agree', coalesce(x ->> 'statement', 'I certify this search.'), 'toggle', true, 'false')),
      'This is kept as you write it, under your name, and cannot be edited afterwards. If the office asks for more, you certify again and both stay on record.',
      'Certified. The Public Information Office has been told.', 'Certify this search? It is kept under your name and cannot be edited afterwards.', 'primary'));
    if x ->> 'task_assignment' is not null and jsonb_array_length(coalesce(x -> 'people', '[]')) > 0 then
      acts := acts || jsonb_build_array(_pp_a('hand', 'Hand to someone in my department', 'delegate_task', jsonb_build_object('p_assignment', x ->> 'task_assignment'),
              jsonb_build_array(_pp_f('p_to', 'Who', 'select', true, x #> '{people,0,id}', (select jsonb_agg(jsonb_build_object('value', p ->> 'id', 'label', p ->> 'name')) from jsonb_array_elements(x -> 'people') p)),
                                _pp_f('p_note', 'Note (optional)')),
              'Only someone who reports to you. It stays your department''s search: either of you can certify it.', 'Handed over. They can certify the search; so can you.'));
    end if;
  end if;
  if coalesce((x ->> 'office')::boolean, false) and x ->> 'request' is not null then
    acts := acts || jsonb_build_array(jsonb_build_object('id', 'request', 'label', 'The request', 'open', _pp_open('Requests', jsonb_build_object('r', x ->> 'request'))));
  end if;
  return jsonb_build_object('allowed', true, 'title', (x ->> 'tracking_no') || ': ' || (x ->> 'unit_name'),
    'intro', concat_ws(' ', 'Asked of ' || coalesce(x ->> 'person_name', '') || coalesce(', handed to ' || (x ->> 'handed_to'), '') || '. Due ' || coalesce(_pp_d(x -> 'due'), '') || '.',
                       case when (x ->> 'sample')::boolean then 'Sample data.' end),
    'actions', acts,
    'sections', jsonb_build_array(
      _pp_s('What is asked', jsonb_build_array(_pp_r('asked', 'What is asked', null, 'Due ' || _pp_d(x -> 'due'),
                                                     case when x ->> 'status' = 'Assigned' then 'Not yet certified' || case when (x ->> 'overdue')::boolean then '. Past due' else '. ' || _pp_plural(coalesce((x ->> 'left')::bigint, 0), 'business day', 'business days') || ' left' end else x ->> 'status' end,
                                                     case when x ->> 'status' = 'Certified' then 'ok' when (x ->> 'overdue')::boolean then 'bad' when x ->> 'status' = 'Assigned' then 'warn' end)
          || jsonb_build_object('text', x ->> 'asked', 'due', case when x ->> 'status' = 'Assigned' then x ->> 'due' end,
               'facts', _pp_facts('Where to look', x ->> 'where_to_look',
                                  'Dates', case when x ->> 'date_from' is not null or x ->> 'date_to' is not null then coalesce(_pp_d(x -> 'date_from'), 'Any') || ' to ' || coalesce(_pp_d(x -> 'date_to'), 'today') end,
                                  'Sent back by the Public Information Office', x ->> 'sent_back_reason', 'Cancelled', x ->> 'cancelled_reason',
                                  'On or after the request''s own next date', case when (x ->> 'late_for_request')::boolean then 'Yes' end))),
        'Nothing here.', 'Search for what is written here. Do not delete, move or change anything while you search: the records are on legal hold. If what is asked is unclear, ask the Public Information Office, not the requestor.'),
      _pp_s('The certification that stands', case when jsonb_typeof(x -> 'certification') = 'object' then jsonb_build_array(
          _pp_r('cert', x #>> '{certification,found}', '"' || coalesce(x #>> '{certification,statement}', '') || '"', null, 'Certified', 'ok') || jsonb_build_object('facts', _pp_pi_cert(x -> 'certification'))) else '[]' end,
        'Not certified yet.'),
      _pp_s('Earlier certifications', (select jsonb_agg(_pp_r('earlier:' || i, c ->> 'found', null, null, 'Sent back') || jsonb_build_object('facts', _pp_pi_cert(c)))
                                         from jsonb_array_elements(coalesce(x -> 'earlier', '[]')) with ordinality y(c, i)), 'None.', 'Kept as written. Each was sent back and answered again.')));
end $$;

-- ------------------------------------------------------------------------------------------------ Legal
create or replace function _pp_pi_legal(a jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare o jsonb := pir_legal(); admin boolean; cal boolean;
begin
  if o is null or not coalesce((o ->> 'allowed')::boolean, true) then
    return jsonb_build_object('allowed', false, 'reason', 'Your role does not include the Public Information Office. A records search the office has asked of you or your department is under Department work.');
  end if;
  admin := coalesce((o ->> 'is_legal_admin')::boolean, false); cal := coalesce((o ->> 'can_calendar')::boolean, false);
  return jsonb_build_object('allowed', true, 'title', 'Legal',
    'intro', 'The rules every date is counted from, the calendar they are counted on, and the district''s own reading of each. '
             || format('%s rules were read from Government Code chapter 552 and section 662.003 at %s on %s; %s are counted. %s subjects were not read and say so. Each rule states only what the subsection says. This is not legal advice: the district''s counsel confirms each reading before the district relies on it.',
                       o #>> '{read,verified}', o #>> '{read,where}', _pp_d(o #> '{read,on}'), o #>> '{read,counted}', o #>> '{read,not_read}'),
    'tiles', jsonb_build_array(
      _pp_t('Rules read from the statute', o #>> '{read,verified}'), _pp_t('Counted', o #>> '{read,counted}'),
      _pp_t('Confirmed by counsel', (select count(*) from jsonb_array_elements(coalesce(o -> 'rules', '[]')) r where r ->> 'reading' = 'confirmed')::text,
            (select count(*) from jsonb_array_elements(coalesce(o -> 'rules', '[]')) r where r ->> 'reading' = 'paused') || ' paused'),
      _pp_t('Days the board designated', (o #>> '{designated,used}') || ' of ' || (o #>> '{designated,max}'), 'in ' || (o #>> '{designated,year}') || ', Tex. Gov''t Code §552.0031(f)')),
    'actions', case when cal then jsonb_build_array(_pp_a('addday', 'Add a nonbusiness day', 'pir_save_nonbusiness_day', '{}',
        jsonb_build_array(_pp_f('p_day', 'Day', 'date', true),
                          _pp_f('p_kind', 'Kind', 'select', true, '"designated"', _pp_o(array['designated', 'optional holiday', 'observed holiday'],
                                array['Designated by the board (§552.0031(f))', 'Optional holiday the officer observes (§552.0031(c))', 'Weekend holiday observed on a Friday or Monday (§552.0031(e))'])),
                          _pp_f('p_label', 'Name', 'text', false, null, null, 'For an optional holiday: Rosh Hashanah, Yom Kippur or Good Friday.'),
                          _pp_f('p_reference', 'Board action', 'text', false, null, null, 'For a designated day: the meeting date and the item.')),
        format('Not more than %s days may be designated in a calendar year; %s are entered for %s.', o #>> '{designated,max}', o #>> '{designated,used}', o #>> '{designated,year}'),
        'Added. Open dates counted in business days have moved with it.', null, 'primary')) else '[]' end,
    'sections', jsonb_build_array(
      _pp_s('The legal administrator', coalesce((select jsonb_agg(_pp_r('admin:' || i, x ->> 'name', coalesce(x ->> 'title', 'legal counsel'), null, x ->> 'reference'))
                                                   from jsonb_array_elements(coalesce(o -> 'legal_admins', '[]')) with ordinality y(x, i)), '[]'),
            'No legal counsel is named for this district. Readings stay unconfirmed until one is named under the legal roles in Core.',
            'Only the district''s legal counsel confirms a reading or pauses a rule. A pause stops the date being counted and shows the reason in its place. Neither changes what a rule says or its numbers; those change only when the statute is read again.'),
      _pp_s('The district''s nonbusiness days', (select jsonb_agg(_pp_r(d ->> 'day', _pp_d(d -> 'day'), d ->> 'label', null, initcap(d ->> 'kind'))
                                                                  || jsonb_build_object('badge', case when (d ->> 'sample')::boolean then 'Sample data' end,
                                                                       'facts', _pp_facts('Board action', d ->> 'reference', 'Entered by', d ->> 'by'),
                                                                       'actions', case when cal then jsonb_build_array(_pp_a('rm:' || (d ->> 'day'), 'Remove', 'pir_remove_nonbusiness_day', jsonb_build_object('p_day', d ->> 'day'),
                                                                           jsonb_build_array(_pp_f('p_reason', 'Why', 'long', true)), 'The day is kept in the record with who removed it and why.',
                                                                           'Removed. Open dates have moved with it.', null, 'destructive')) else '[]' end))
                                                   from jsonb_array_elements(coalesce(o -> 'days', '[]')) d), 'None entered. Only weekends and the holidays below are skipped.',
            format('A day here is not a business day for this district. Adding or removing one moves every open date counted in business days (%s open). A school break is not a nonbusiness day unless the board designates its days.',
                   _pp_plural(coalesce((o ->> 'open_requests')::bigint, 0), 'request', 'requests'))),
      _pp_s('National and state holidays', (select jsonb_agg(_pp_r(h ->> 'day', to_char((h ->> 'day')::date, 'Dy, FMMon FMDD, YYYY'), h ->> 'name', null, h ->> 'citation')
                                                             || jsonb_build_object('facts', _pp_facts('On a weekend', case when (h ->> 'weekend')::boolean then 'The Friday before or Monday after is a business day unless the district enters it as observed.' end)))
                                              from jsonb_array_elements(coalesce(o -> 'holidays', '[]')) h), 'None.'))
    || (select jsonb_agg(_pp_s(t, coalesce((select jsonb_agg(
            _pp_r(r ->> 'key', r ->> 'title', r ->> 'says', case when (r ->> 'counted')::boolean then (r ->> 'count') || ' ' || case r ->> 'unit' when 'business_day' then 'business days' else 'calendar days' end end,
                  case when r ->> 'status' <> 'VERIFIED' then 'Not read' when r ->> 'reading' = 'confirmed' then 'Confirmed' when r ->> 'reading' = 'paused' then 'Paused' else 'Not yet confirmed' end,
                  case when r ->> 'status' <> 'VERIFIED' then 'warn' when r ->> 'reading' = 'confirmed' then 'ok' when r ->> 'reading' = 'paused' then 'warn' end)
            || jsonb_build_object('facts', _pp_facts('Law', case when r ->> 'status' = 'VERIFIED' then r ->> 'citation' end,
                                                     'Read', case when r ->> 'status' = 'VERIFIED' then _pp_d(r -> 'read_on') || '. Section last changed ' || coalesce(_pp_d(r -> 'in_force_since'), '') || coalesce(', ' || (r ->> 'amended_by'), '') end,
                                                     'Note', r ->> 'note', 'This district''s reading', case when r ->> 'reading_by' is not null then (r ->> 'reading_by') || ', ' || coalesce(_pp_d(r -> 'reading_at'), '') || coalesce(': ' || (r ->> 'reading_note'), '') end),
                                  'actions', case when admin and r ->> 'status' = 'VERIFIED' then
                                      (case when r ->> 'reading' <> 'confirmed' then jsonb_build_array(_pp_a('confirm:' || (r ->> 'key'), 'Confirm', 'pir_set_reading', jsonb_build_object('p_rule', r ->> 'key', 'p_decision', 'confirmed', 'p_note', null), '[]', null, 'Confirmed.', 'Confirm the district''s reading of this rule?')) else '[]' end)
                                      || (case when r ->> 'reading' <> 'paused' then jsonb_build_array(_pp_a('pause:' || (r ->> 'key'), 'Pause', 'pir_set_reading', jsonb_build_object('p_rule', r ->> 'key', 'p_decision', 'paused'),
                                             jsonb_build_array(_pp_f('p_note', 'Why', 'long', true)), 'While a rule is paused no date is counted from it on any request. The office tracks that date by hand.',
                                             'Paused. Its date is no longer counted, and your reason is shown in its place.', null, 'destructive')) else '[]' end)
                                      || (case when r ->> 'reading' <> 'unconfirmed' then jsonb_build_array(_pp_a('clear:' || (r ->> 'key'), 'Clear', 'pir_set_reading', jsonb_build_object('p_rule', r ->> 'key', 'p_decision', 'unconfirmed', 'p_note', null), '[]', null, 'Cleared.', 'Clear the district''s reading of this rule?')) else '[]' end)
                                    else '[]' end))
          from jsonb_array_elements(coalesce(o -> 'rules', '[]')) r where r ->> 'kind' = k), '[]'), 'None.') order by n)
        from (values (1, 'calendar', 'The business-day calendar'), (2, 'receipt', 'When a request is received'), (3, 'deadline', 'Dates'), (4, 'consequence', 'What a missed date does'),
                     (5, 'duty', 'Other duties, shown and not counted'), (6, 'not read', 'Not read')) v(n, k, t)));
end $$;

-- ------------------------------------------------------------------------------------------------ Discovery
create or replace function _pp_pi_discovery(a jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare o jsonb; c jsonb; f text := coalesce(a ->> 'f', 'all');
begin
  if a ->> 'r' is not null then return _pp_pi_request_discovery(a); end if;
  o := pir_discovery_overview();
  if o is null or not coalesce((o ->> 'allowed')::boolean, true) then
    return jsonb_build_object('allowed', false, 'reason', 'Your role does not include the Public Information Office. A records search the office has asked of you or your department is under Department work.');
  end if;
  c := coalesce(o -> 'counts', '{}');
  return jsonb_build_object('allowed', true, 'title', 'Discovery',
    'intro', 'Where the district has looked for each open request''s records, and what is still to search or explain. ' || coalesce(o ->> 'says', ''),
    'tiles', jsonb_build_array(
      _pp_t('Open requests', coalesce(c ->> 'open', '0'), coalesce(c ->> 'not_started', '0') || ' with no search yet'),
      _pp_t('A source neither searched nor explained', coalesce(c ->> 'unexplained', '0'), null, case when coalesce((c ->> 'unexplained')::int, 0) > 0 then 'warn' end),
      _pp_t('Every source accounted for', coalesce(c ->> 'covered', '0'), null, case when coalesce((c ->> 'covered')::int, 0) > 0 then 'ok' end),
      _pp_t('Searches waiting or failed', (coalesce((c ->> 'running')::int, 0) + coalesce((c ->> 'failed')::int, 0))::text,
            coalesce(c ->> 'running', '0') || ' waiting, ' || coalesce(c ->> 'failed', '0') || ' failed',
            case when coalesce((c ->> 'failed')::int, 0) > 0 then 'bad' when coalesce((c ->> 'running')::int, 0) > 0 then 'warn' end),
      _pp_t('Items found', coalesce(c ->> 'found', '0'), 'on open requests')),
    'choices', jsonb_build_object('key', 'f', 'value', f, 'options', _pp_o(array['all', 'unexplained', 'covered'], array['Open requests', 'To search or explain', 'Accounted for'])),
    'sections', jsonb_build_array(
      _pp_s(case f when 'unexplained' then 'Requests with a source neither searched nor explained' when 'covered' then 'Requests with every source accounted for' else 'Open requests' end,
            (select jsonb_agg(_pp_r(r ->> 'id', r ->> 'tracking_no', r ->> 'summary', coalesce(r ->> 'found', '0') || ' found',
                                    ((r ->> 'sources')::int - (r ->> 'open')::int) || ' of ' || (r ->> 'sources') || ' accounted for'
                                      || case when coalesce((r ->> 'unexplained')::int, 0) > 0 then '. ' || (r ->> 'unexplained') || ' to search or explain' else '' end,
                                    case when coalesce((r ->> 'unexplained')::int, 0) > 0 then 'warn' when coalesce((r ->> 'open')::int, 0) = 0 then 'ok' end)
                              || jsonb_build_object('badge', case when (r ->> 'sample')::boolean then 'Sample data' end, 'due', r ->> 'next_date',
                                   'facts', _pp_facts('Copies', r ->> 'duplicates', 'Last search', coalesce(_pp_d(r -> 'last_search'), 'None'), 'District''s next date', _pp_d(r -> 'next_date')),
                                   'open', _pp_open('Discovery', jsonb_build_object('r', r ->> 'id'))))
               from jsonb_array_elements(coalesce(o -> 'requests', '[]')) r
              where case f when 'unexplained' then coalesce((r ->> 'unexplained')::int, 0) > 0 when 'covered' then coalesce((r ->> 'open')::int, 0) = 0 else true end), 'No open request.'),
      _pp_s('Recent searches', (select jsonb_agg(_pp_r(q ->> 'id', (q ->> 'tracking_no') || ': ' || (q ->> 'name'), '"' || coalesce(q ->> 'terms', '') || '"', null,
                                                        case when q ->> 'status' = 'Done' then _pp_plural(coalesce((q ->> 'found')::bigint, 0), 'item', 'items') else q ->> 'status' end || coalesce(', ' || (q ->> 'by'), '') || coalesce(', ' || _pp_w(q -> 'at'), ''),
                                                        case when q ->> 'status' = 'Failed' then 'bad' when q ->> 'status' <> 'Done' then 'warn' end)
                                                  || jsonb_build_object('badge', case when (q ->> 'simulated')::boolean then 'Simulator' end, 'open', _pp_open('Discovery', jsonb_build_object('r', q ->> 'request'))))
                                  from jsonb_array_elements(coalesce(o -> 'recent', '[]')) q), 'No search has been run.')));
end $$;

create or replace function _pp_pi_request_discovery(a jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare id_ uuid; o jsonb; rd jsonb; plan jsonb; r jsonb; s jsonb; live boolean; acts jsonb := '[]'; openrefs jsonb; words jsonb; range_ jsonb;
begin
  begin id_ := (a ->> 'r')::uuid; exception when others then id_ := null; end;
  o := case when id_ is null then null else pir_discovery(id_) end;
  if o is null or not coalesce((o ->> 'allowed')::boolean, true) then
    return jsonb_build_object('allowed', false, 'reason', coalesce(o ->> 'reason', 'Your role does not include the Public Information Office.'));
  end if;
  rd := pir_reading(id_) -> 'suggestion'; if jsonb_typeof(rd) <> 'object' then rd := null; end if;
  plan := coalesce(rd -> 'content', '{}');
  r := o -> 'request'; s := coalesce(o -> 'search', '{}');
  live := r ->> 'status' not in ('Closed', 'Withdrawn') and coalesce((o ->> 'can_manage')::boolean, false);
  openrefs := (select coalesce(jsonb_agg(c -> 'ref'), '[]') from jsonb_array_elements(coalesce(o -> 'coverage', '[]')) c where (c ->> 'open')::boolean and c ->> 'kind' <> 'unit');
  words := _pp_f('p_terms', 'Words to search for', 'text', true, null, null, 'Every word must appear. Run a second search for other words.');
  range_ := jsonb_build_array(_pp_f('p_from', 'From (optional)', 'date', false, r -> 'date_from'), _pp_f('p_to', 'To (optional)', 'date', false, r -> 'date_to'));
  if live then
    if rd is not null and rd ->> 'status' = 'Offered' then
      acts := acts || jsonb_build_array(_pp_a('rdused', 'Record how the reading was used', 'pir_decide_suggestion', jsonb_build_object('p_id', rd ->> 'id'),
              jsonb_build_array(_pp_f('p_decision', 'It was', 'select', true, '"Accepted"', _pp_o(array['Accepted', 'Changed', 'Dismissed'], array['Used as it stood', 'Used with changes', 'Set aside'])),
                                _pp_f('p_note', 'What was changed, or why it was set aside (optional)', 'long')),
              'This records how useful the draft was. It searches nothing.', 'Recorded.', null, null, 'Suggested reading'));
    end if;
    acts := acts || jsonb_build_array(_pp_a('rdask', case when rd is null then 'Suggest a reading' else 'Suggest again' end, 'pir_suggest',
              jsonb_build_object('p_request', id_, 'p_kind', 'reading', 'p_note', null), '[]',
              'A reading suggests words to search for and who might hold records. It is a draft: nothing is searched until a person runs a search.', 'A reading was drafted.', null, null, 'Suggested reading')
            || jsonb_build_object('service', jsonb_build_object('name', 'pir-assist/suggest', 'body', jsonb_build_object('request', id_, 'kind', 'reading'), 'first', true)));
    acts := acts || jsonb_build_array(_pp_a('k12', 'Search the records in K12 Stack', 'pir_search_records', jsonb_build_object('p_request', id_),
              jsonb_build_array(words || jsonb_build_object('value', plan #> '{terms,0}'), _pp_f('p_from', 'From (optional)', 'date', false, coalesce(plan -> 'date_from', r -> 'date_from')),
                                _pp_f('p_to', 'To (optional)', 'date', false, coalesce(plan -> 'date_to', r -> 'date_to'))),
              'This searches the titles of filed documents, as you: not what is inside a file, and not another stack''s own records unless that stack has registered a search.', 'Searched.', null, 'primary', 'Search'));
    if jsonb_array_length(openrefs) > 1 then
      acts := acts || jsonb_build_array(_pp_a('expall', 'Explain every open source', 'pir_explain_sources', jsonb_build_object('p_request', id_, 'p_refs', openrefs),
              jsonb_build_array(_pp_f('p_decision', 'What happened', 'select', true, '"Not searched"', _pp_o(array['Not searched', 'Searched by a person', 'Open again'])),
                                _pp_f('p_explanation', 'Who searched and how, or why it was not searched', 'long', true)),
              'This is shown in the coverage report with your name. It does not replace a search: it says why one was not run here.', 'Recorded. It is kept with the request.', null, null, 'Search'));
    end if;
  end if;
  acts := acts || jsonb_build_array(jsonb_build_object('id', 'request', 'label', 'The request', 'open', _pp_open('Requests', jsonb_build_object('r', id_))),
                                    jsonb_build_object('id', 'review', 'label', 'Review', 'open', _pp_open('Review', jsonb_build_object('r', id_))));
  return jsonb_build_object('allowed', true, 'title', 'Discovery: ' || (r ->> 'tracking_no'), 'sensitive', true,
    'intro', concat_ws(' ', r ->> 'summary', case when (r ->> 'sample')::boolean then 'Sample data.' end, o ->> 'says'),
    'tiles', jsonb_build_array(
      _pp_t('Sources', coalesce(s ->> 'sources', '0'), coalesce(s ->> 'sources_searched', '0') || ' searched here, ' || coalesce(s ->> 'sources_left_out', '0') || ' not searched, with a reason'),
      _pp_t('Neither searched nor explained', coalesce(s ->> 'sources_unexplained', '0'),
            case when coalesce((s ->> 'sources_unexplained')::int, 0) > 0 then 'The request cannot be closed as released' else 'Every source is accounted for' end,
            case when coalesce((s ->> 'sources_unexplained')::int, 0) > 0 then 'bad' else 'ok' end),
      _pp_t('Departments still to certify', coalesce(s ->> 'open', '0'), coalesce(s ->> 'certified', '0') || ' certified', case when coalesce((s ->> 'open')::int, 0) > 0 then 'warn' end),
      _pp_t('Found', coalesce(s ->> 'found', '0'), coalesce(s ->> 'duplicates', '0') || ' of them a copy of another')),
    'actions', acts,
    'sections', jsonb_build_array(
      _pp_s('A suggested reading of the request', case when rd is null then '[]'::jsonb else jsonb_build_array(
          _pp_r('reading', coalesce(plan ->> 'summary', 'A suggested reading'), rd ->> 'reason', null,
                case rd ->> 'status' when 'Offered' then 'A draft' when 'Dismissed' then 'Set aside' when 'Changed' then 'Used with changes' else 'Used as it stood' end, case when rd ->> 'status' = 'Offered' then 'warn' end)
          || jsonb_build_object('facts', _pp_facts('Made by', case when rd ->> 'made_by' = 'model' then 'Model: ' || coalesce(rd ->> 'model', '') else 'Keyword rules' end,
                                                   'Confidence', (rd ->> 'confidence') || ', ' || coalesce(_pp_d(rd -> 'at'), ''),
                                                   'Words to try', (select string_agg(t #>> '{}', ', ') from jsonb_array_elements(coalesce(plan -> 'terms', '[]')) t),
                                                   'Dates', case when plan ->> 'date_from' is not null or plan ->> 'date_to' is not null then coalesce(_pp_d(plan -> 'date_from'), 'any') || ' to ' || coalesce(_pp_d(plan -> 'date_to'), 'any') end,
                                                   'Who might hold records', (select string_agg((d ->> 'name') || ' (' || (d ->> 'why') || ')', '; ') from jsonb_array_elements(coalesce(plan -> 'departments', '[]')) d),
                                                   'Possible questions for the requestor', (select string_agg(q #>> '{}', ' ') from jsonb_array_elements(coalesce(plan -> 'questions', '[]')) q),
                                                   'What it needs', rd ->> 'needs'))) end,
        'None yet. A reading suggests words to search for and who might hold records. It is a draft: nothing is searched until a person runs a search.'),
      _pp_s('Coverage report', (select jsonb_agg(
          _pp_r(coalesce(c ->> 'ref', 'c' || i), c ->> 'name', c ->> 'covers',
                case when c ->> 'state' = 'Searched' then _pp_plural(coalesce((c ->> 'found')::bigint, 0), 'item', 'items') end, c ->> 'state',
                case c ->> 'state' when 'Searched' then 'ok' when 'Searched by a person' then 'ok' when 'Search failed' then 'bad' when 'Open' then 'warn' when 'Search running' then 'warn' when 'Waiting for the department' then 'warn' end)
          || jsonb_build_object('badge', case when (c ->> 'simulated')::boolean then 'Simulator' when (c ->> 'unverified')::boolean then 'Connector not proven' when (c ->> 'truncated')::boolean then 'Cut short' end,
               'due', case when c ->> 'kind' = 'unit' and c ->> 'state' <> 'Searched by a person' then c ->> 'due' end,
               'facts', _pp_facts('What was done', case when c ->> 'kind' = 'unit' then case when c ->> 'state' = 'Searched by a person' then concat_ws('. ', c ->> 'reported', c ->> 'explanation') else 'Due ' || coalesce(_pp_d(c -> 'due'), '') end
                                                        when c ->> 'state' in ('Searched', 'Search running') then '"' || coalesce(c ->> 'terms', '') || '"'
                                                             || case when c ->> 'date_from' is not null or c ->> 'date_to' is not null then ', ' || coalesce(_pp_d(c -> 'date_from'), 'any date') || ' to ' || coalesce(_pp_d(c -> 'date_to'), 'any date') else '' end
                                                             || case when jsonb_array_length(coalesce(c -> 'custodians', '[]')) > 0 then ', ' || _pp_plural(jsonb_array_length(c -> 'custodians'), 'mailbox', 'mailboxes') else '' end
                                                        when c ->> 'state' = 'Search failed' then c ->> 'failed' else coalesce(c ->> 'explanation', c ->> 'why_not') end,
                                  'By', concat_ws(', ', c ->> 'by', _pp_d(c -> 'at'))),
               'open', case when c ->> 'kind' = 'unit' then _pp_open('Requests', jsonb_build_object('r', id_)) end,
               'actions', case when not live then '[]'::jsonb
                 when c ->> 'kind' = 'k12' then jsonb_build_array(_pp_a('k12:' || i, 'Search', 'pir_search_records', jsonb_build_object('p_request', id_), jsonb_build_array(words) || range_,
                      'This searches the titles of filed documents, as you: not what is inside a file.', 'Searched.'))
                 when c ->> 'kind' = 'connector' then
                   (case when coalesce((c ->> 'can_search')::boolean, false) then jsonb_build_array(
                      _pp_a('conn:' || i, 'Search', 'pir_queue_search', jsonb_build_object('p_request', id_, 'p_connector', c ->> 'connector', 'p_part', c ->> 'part'),
                            jsonb_build_array(words) || range_
                              || case when c ->> 'part' = 'mail' then jsonb_build_array(_pp_f('p_custodians', 'Mailboxes to search', 'list', true, '[]', null, 'Email addresses, one to a line. Mail is searched one mailbox at a time.')) else '[]' end,
                            'It reads; it changes nothing. It brings back where each item is, not the item.', 'Asked. Waiting for the connector.')
                      || jsonb_build_object('service', jsonb_build_object('name', 'pir-discovery/run', 'after', true, 'id_key', 'search'))) else '[]' end)
                   || (case when c ->> 'state' <> 'Searched' then jsonb_build_array(_pp_a('exp:' || i, 'Explain', 'pir_explain_sources', jsonb_build_object('p_request', id_, 'p_refs', jsonb_build_array(c ->> 'ref')),
                            jsonb_build_array(_pp_f('p_decision', 'What happened', 'select', true, '"Not searched"', _pp_o(array['Not searched', 'Searched by a person', 'Open again'])),
                                              _pp_f('p_explanation', 'Who searched and how, or why it was not searched', 'long', true)),
                            'This is shown in the coverage report with your name. It does not replace a search: it says why one was not run here.', 'Recorded. It is kept with the request.')) else '[]' end)
                   || (case when c ->> 'state' = 'Search running' and c ->> 'search' is not null then jsonb_build_array(_pp_a('cxl:' || i, 'Cancel the search', 'pir_cancel_search', jsonb_build_object('p_search', c ->> 'search'),
                            jsonb_build_array(_pp_f('p_reason', 'Why', 'long', true)), null, 'Cancelled.', null, 'destructive')) else '[]' end)
                 when c ->> 'kind' = 'source' then jsonb_build_array(_pp_a('src:' || i, case when (c ->> 'open')::boolean then 'Record' else 'Change' end, 'pir_explain_sources',
                      jsonb_build_object('p_request', id_, 'p_refs', jsonb_build_array(c ->> 'ref')),
                      jsonb_build_array(_pp_f('p_decision', 'What happened', 'select', true, '"Searched by a person"', _pp_o(array['Not searched', 'Searched by a person', 'Open again'])),
                                        _pp_f('p_explanation', 'Who searched and how, or why it was not searched', 'long', true)),
                      'This is shown in the coverage report with your name.', 'Recorded. It is kept with the request.'))
                 else '[]'::jsonb end))
        from jsonb_array_elements(coalesce(o -> 'coverage', '[]')) with ordinality y(c, i)), 'No sources.'),
      _pp_s('Found: ' || coalesce(s ->> 'found', '0'), (select jsonb_agg(
          _pp_r(x ->> 'id', x ->> 'title', concat_ws(', ', x ->> 'kind', 'from ' || (x ->> 'from'), case when (x ->> 'attachments')::boolean then 'has attachments' end), null,
                case when x ->> 'duplicate_of' is not null then 'Copy of another item' when coalesce((x ->> 'copies')::int, 0) > 0 then _pp_plural((x ->> 'copies')::bigint, 'copy', 'copies') || ' elsewhere' end)
          || jsonb_build_object('badge', case when (x ->> 'sample')::boolean then 'Sample data' end,
               'facts', _pp_facts('Source', case x ->> 'source' when 'k12:core.documents' then 'K12 Stack: filed documents' when 'microsoft_365:mail' then 'Microsoft 365: mail' when 'microsoft_365:files' then 'Microsoft 365: files' else x ->> 'source' end,
                                  'Held by', concat_ws(', ', x ->> 'held_by', x ->> 'location'), 'Dated', _pp_d(x -> 'at'))))
        from jsonb_array_elements(coalesce(o -> 'found', '[]')) x), 'Nothing found yet.',
        'Review is where a person decides which of these are responsive. A duplicate is marked, not removed: the same message in two mailboxes is two records the district holds.'
          || case when coalesce((s ->> 'found')::int, 0) > jsonb_array_length(coalesce(o -> 'found', '[]')) then ' The ' || jsonb_array_length(coalesce(o -> 'found', '[]')) || ' newest are listed.' else '' end),
      _pp_s('Searches', (select jsonb_agg(
          _pp_r(q ->> 'id', q ->> 'name', '"' || coalesce(q ->> 'terms', '') || '"' || case when q ->> 'date_from' is not null or q ->> 'date_to' is not null then ', ' || coalesce(_pp_d(q -> 'date_from'), 'any date') || ' to ' || coalesce(_pp_d(q -> 'date_to'), 'any date') else '' end,
                null, case when q ->> 'status' = 'Done' then _pp_plural(coalesce((q ->> 'found')::bigint, 0), 'item', 'items') || ', ' || coalesce(q ->> 'added', '0') || ' new, ' || _pp_plural(coalesce((q ->> 'duplicates')::bigint, 0), 'copy', 'copies') else q ->> 'status' end,
                case when q ->> 'status' = 'Failed' then 'bad' when q ->> 'status' not in ('Done', 'Cancelled') then 'warn' end)
          || jsonb_build_object('badge', case when (q ->> 'simulated')::boolean then 'Simulator' end,
               'facts', _pp_facts('When', concat_ws(', ', _pp_w(q -> 'at'), q ->> 'by'), 'Mailboxes', (select string_agg(m #>> '{}', ', ') from jsonb_array_elements(coalesce(q -> 'custodians', '[]')) m), 'Detail', q ->> 'detail'),
               'lines', coalesce((select jsonb_agg(_pp_l(p ->> 'where', case when (p ->> 'more')::boolean then 'more than listed' end, coalesce(p ->> 'error', p ->> 'found'))) from jsonb_array_elements(coalesce(q -> 'searched', '[]')) p), '[]')))
        from jsonb_array_elements(coalesce(o -> 'searches', '[]')) q), 'No search has been run.')));
end $$;

-- ------------------------------------------------------------------------------------------------ Review
create or replace function _pp_pi_review(a jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare o jsonb; c jsonb; f text := coalesce(a ->> 'f', 'all');
begin
  if a ->> 'r' is not null then return _pp_pi_request_review(a); end if;
  o := pir_review_overview();
  if o is null or not coalesce((o ->> 'allowed')::boolean, true) then
    return jsonb_build_object('allowed', false, 'reason', 'Your role does not include the Public Information Office. A records search the office has asked of you or your department is under Department work.');
  end if;
  c := coalesce(o -> 'counts', '{}');
  return jsonb_build_object('allowed', true, 'title', 'Review',
    'intro', 'What was found for each open request, and what a person has decided about it. ' || coalesce(o ->> 'says', ''),
    'tiles', jsonb_build_array(
      _pp_t('Requests with found items', coalesce(c ->> 'requests', '0')),
      _pp_t('Requests waiting on a decision', coalesce(c ->> 'waiting', '0'), _pp_plural(coalesce((c ->> 'to_review')::bigint, 0), 'item', 'items') || ' to decide',
            case when coalesce((c ->> 'waiting')::int, 0) > 0 then 'warn' end),
      _pp_t('Requests fully decided', coalesce(c ->> 'done', '0'), null, case when coalesce((c ->> 'done')::int, 0) > 0 then 'ok' end),
      _pp_t('Responsive items flagged', coalesce(c ->> 'flagged', '0'), 'for particular care before release')),
    'choices', jsonb_build_object('key', 'f', 'value', f, 'options', _pp_o(array['all', 'waiting', 'done'], array['With found items', 'Waiting on a decision', 'Fully decided'])),
    'sections', jsonb_build_array(
      _pp_s(case f when 'waiting' then 'Requests waiting on a decision' when 'done' then 'Requests fully decided' else 'Requests with found items' end,
            (select jsonb_agg(_pp_r(r ->> 'id', r ->> 'tracking_no', r ->> 'summary', null,
                                    case when coalesce((r ->> 'to_review')::int, 0) > 0 then (r ->> 'to_review') || ' of ' || (r ->> 'items') || ' to decide' else 'All decided' end,
                                    case when coalesce((r ->> 'to_review')::int, 0) > 0 then 'warn' else 'ok' end)
                              || jsonb_build_object('badge', case when (r ->> 'sample')::boolean then 'Sample data' end, 'due', case when coalesce((r ->> 'to_review')::int, 0) > 0 then r ->> 'next_date' end,
                                   'facts', _pp_facts('Responsive', (r ->> 'responsive') || case when coalesce((r ->> 'flagged')::int, 0) > 0 then ', ' || (r ->> 'flagged') || ' flagged' else '' end,
                                                      'Not responsive', r ->> 'not_responsive', 'District''s next date', _pp_d(r -> 'next_date')),
                                   'open', _pp_open('Review', jsonb_build_object('r', r ->> 'id'))))
               from jsonb_array_elements(coalesce(o -> 'requests', '[]')) r
              where case f when 'waiting' then coalesce((r ->> 'to_review')::int, 0) > 0 when 'done' then coalesce((r ->> 'to_review')::int, 0) = 0 else true end),
            'No open request has found items.'),
      _pp_s('How the suggestions have held up', (select jsonb_agg(_pp_r('sg:' || i, case s ->> 'made_by' when 'rules' then 'Keyword rules' when 'model' then 'Models' else s ->> 'made_by' end, null, null,
                                                                        format('%s kept as suggested, %s changed by a person, %s set aside, %s waiting', s ->> 'kept', s ->> 'changed', s ->> 'set_aside', s ->> 'waiting')))
                                                   from jsonb_array_elements(coalesce(o -> 'suggestions', '[]')) with ordinality y(s, i)), 'No suggestion has been made.',
            'Counted from this district''s own decisions. It measures the suggestions, not the people.')));
end $$;

create or replace function _pp_pi_request_review(a jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare id_ uuid; o jsonb; r jsonb; c jsonb; cats jsonb; live boolean; f text := coalesce(a ->> 'f', 'waiting'); acts jsonb := '[]';
begin
  begin id_ := (a ->> 'r')::uuid; exception when others then id_ := null; end;
  o := case when id_ is null then null else pir_review(id_) end;
  if o is null or not coalesce((o ->> 'allowed')::boolean, true) then
    return jsonb_build_object('allowed', false, 'reason', coalesce(o ->> 'reason', 'Your role does not include the Public Information Office.'));
  end if;
  r := o -> 'request'; c := coalesce(o -> 'counts', '{}'); cats := coalesce(o -> 'categories', '[]');
  live := r ->> 'status' not in ('Closed', 'Withdrawn') and coalesce((o ->> 'can_manage')::boolean, false);
  if live and coalesce((c ->> 'no_first_look')::int, 0) > 0 then
    acts := acts || jsonb_build_array(_pp_a('look', 'Suggest a first look (' || (c ->> 'no_first_look') || ')', 'pir_suggest', jsonb_build_object('p_request', id_, 'p_kind', 'item', 'p_note', null), '[]',
              'A suggestion decides nothing; a flag withholds nothing. The decision on each item is a person''s.', 'Each item was given a first look.')
            || jsonb_build_object('service', jsonb_build_object('name', 'pir-assist/suggest', 'body', jsonb_build_object('request', id_, 'kind', 'item'), 'first', true)));
  end if;
  acts := acts || jsonb_build_array(jsonb_build_object('id', 'discovery', 'label', 'Discovery', 'open', _pp_open('Discovery', jsonb_build_object('r', id_))),
                                    jsonb_build_object('id', 'request', 'label', 'The request', 'open', _pp_open('Requests', jsonb_build_object('r', id_))));
  return jsonb_build_object('allowed', true, 'title', 'Review: ' || (r ->> 'tracking_no'), 'sensitive', true,
    'intro', concat_ws(' ', r ->> 'summary', case when (r ->> 'sample')::boolean then 'Sample data.' end, o ->> 'says'),
    'tiles', jsonb_build_array(
      _pp_t('Waiting for a decision', coalesce(c ->> 'to_review', '0'), case when coalesce((c ->> 'to_review')::int, 0) > 0 then 'The request cannot be closed as released' else 'Every item is decided' end,
            case when coalesce((c ->> 'to_review')::int, 0) > 0 then 'warn' else 'ok' end),
      _pp_t('Responsive', coalesce(c ->> 'responsive', '0'), coalesce(c ->> 'flagged', '0') || ' flagged for particular care'),
      _pp_t('Not responsive', coalesce(c ->> 'not_responsive', '0'), 'each with its reason'),
      _pp_t('Found', coalesce(c ->> 'items', '0'), case when coalesce((c ->> 'no_first_look')::int, 0) > 0 then (c ->> 'no_first_look') || ' with no first look yet' else 'each has a suggestion or a decision' end)),
    'choices', jsonb_build_object('key', 'f', 'value', f, 'options', _pp_o(array['waiting', 'responsive', 'flagged', 'not', 'all'],
                                  array['Waiting (' || coalesce(c ->> 'to_review', '0') || ')', 'Responsive (' || coalesce(c ->> 'responsive', '0') || ')', 'Flagged (' || coalesce(c ->> 'flagged', '0') || ')',
                                        'Not responsive (' || coalesce(c ->> 'not_responsive', '0') || ')', 'All (' || coalesce(c ->> 'items', '0') || ')'])),
    'actions', acts,
    'sections', jsonb_build_array(
      _pp_s('The request', jsonb_build_array(_pp_r('text', 'The request, as it arrived') || jsonb_build_object('text', r ->> 'request_text'))),
      _pp_s('Found items', (select jsonb_agg(
          _pp_r(i ->> 'id', i ->> 'title',
                concat_ws(', ', case i ->> 'source' when 'k12:core.documents' then 'K12 Stack: filed documents' when 'microsoft_365:mail' then 'Microsoft 365: mail' when 'microsoft_365:files' then 'Microsoft 365: files' else i ->> 'source' end,
                          i ->> 'kind', 'from ' || (i ->> 'from'), _pp_d(i -> 'at'), 'held by ' || (i ->> 'held_by')), null,
                case when jsonb_typeof(i -> 'review') = 'object' then case when i #>> '{review,responsive}' = 'Unsure' then 'Not yet sure' else i #>> '{review,responsive}' end else 'Waiting' end,
                case when jsonb_typeof(i -> 'review') <> 'object' then 'warn' when i #>> '{review,responsive}' = 'Responsive' then 'ok' when i #>> '{review,responsive}' = 'Unsure' then 'warn' end)
          || jsonb_build_object('badge', case when i ->> 'duplicate_of' is not null then 'Copy of another item' when (i ->> 'sample')::boolean then 'Sample data' end,
               'facts', _pp_facts('Suggestion (a draft)', case when jsonb_typeof(i -> 'suggestion') = 'object' then (i #>> '{suggestion,responsive}') || ', by ' || case when i #>> '{suggestion,made_by}' = 'model' then 'model ' || coalesce(i #>> '{suggestion,model}', '') else 'keyword rules' end
                                                                       || ', ' || coalesce(i #>> '{suggestion,confidence}', '') || ' confidence. ' || coalesce(i #>> '{suggestion,reason}', '') else 'No first look yet.' end,
                                  'Suggested flags', (select string_agg(coalesce((select k ->> 'label' from jsonb_array_elements(cats) k where k ->> 'key' = x #>> '{}'), x #>> '{}'), ', ') from jsonb_array_elements(coalesce(i #> '{suggestion,categories}', '[]')) x),
                                  'Decision', case when jsonb_typeof(i -> 'review') = 'object' then concat_ws(', ', i #>> '{review,by}', _pp_d(i #> '{review,at}')) || coalesce('. ' || (i #>> '{review,note}'), '') end,
                                  'Flags', (select string_agg(coalesce((select k ->> 'label' from jsonb_array_elements(cats) k where k ->> 'key' = x #>> '{}'), x #>> '{}'), ', ') from jsonb_array_elements(coalesce(i #> '{review,categories}', '[]')) x)),
               'actions', case when live then jsonb_build_array(_pp_a('decide:' || (i ->> 'id'), case when jsonb_typeof(i -> 'review') = 'object' then 'Change' else 'Decide' end, 'pir_review_items',
                   jsonb_build_object('p_founds', jsonb_build_array(i ->> 'id')),
                   jsonb_build_array(
                     _pp_f('p_responsive', 'Is it responsive to the request?', 'select', true, coalesce(i #> '{review,responsive}', '""'),
                           '[{"value": "", "label": "Choose"}]'::jsonb || _pp_o(array['Responsive', 'Not responsive', 'Unsure'], array['Responsive', 'Not responsive', 'Not yet sure'])),
                     _pp_f('p_categories', 'Flags', 'multi', false,
                           coalesce(i #> '{review,categories}', i #> '{suggestion,categories}', '[]'),
                           (select coalesce(jsonb_agg(jsonb_build_object('value', k ->> 'key', 'label', k ->> 'label')), '[]') from jsonb_array_elements(cats) k)),
                     _pp_f('p_note', 'Why (needed when it is not responsive)', 'long', false, i #> '{review,note}')),
                   case when jsonb_typeof(i -> 'suggestion') = 'object' then 'Suggested: ' || lower(i #>> '{suggestion,responsive}') || ', by ' || case when i #>> '{suggestion,made_by}' = 'model' then 'a model' else 'keyword rules' end || '. ' || coalesce(i #>> '{suggestion,reason}', '') || ' ' else '' end
                     || 'The decision is yours and is kept under your name. The flags start where the suggestion put them; change any that are wrong.', 'Recorded under your name.')) else '[]' end))
        from jsonb_array_elements(coalesce(o -> 'items', '[]')) i
       where case f when 'all' then true when 'responsive' then i #>> '{review,responsive}' = 'Responsive' when 'not' then i #>> '{review,responsive}' = 'Not responsive'
                    when 'flagged' then i #>> '{review,responsive}' = 'Responsive' and jsonb_array_length(coalesce(i #> '{review,categories}', '[]')) > 0
                    else jsonb_typeof(i -> 'review') is distinct from 'object' or i #>> '{review,responsive}' = 'Unsure' end),
        case when f = 'waiting' then 'Nothing is waiting for a decision.' else 'None.' end),
      _pp_s('The flags', (select jsonb_agg(_pp_r(k ->> 'key', k ->> 'label', k ->> 'says')) from jsonb_array_elements(cats) k), 'None.',
            'A flag is raised by a listed word or by a model''s guess. It names no exception and withholds nothing; exceptions and approvals come with redaction. '
            || case when o ->> 'flagged_setting' = 'policy' then 'The district lets its AI policy decide whether a flagged item may be shown to a model.' else 'An item that raises a flag is not shown to a model.' end)));
end $$;

-- ------------------------------------------------------------------------------------------------ Connectors
create or replace function _pp_pi_connectors(a jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare o jsonb := pir_connectors_state(); arch boolean; srcs boolean; secs jsonb := '[]'; c jsonb; on_ boolean; soon boolean; acts jsonb; units jsonb;
begin
  if o is null or not coalesce((o ->> 'allowed')::boolean, true) then
    return jsonb_build_object('allowed', false, 'reason', 'Your role does not include the Public Information Office. A records search the office has asked of you or your department is under Department work.');
  end if;
  arch := coalesce((o ->> 'architect')::boolean, false); srcs := coalesce((o ->> 'can_sources')::boolean, false);
  units := '[{"value": null, "label": "No one department"}]'::jsonb || (select coalesce(jsonb_agg(jsonb_build_object('value', u ->> 'id', 'label', u ->> 'name')), '[]') from jsonb_array_elements(coalesce(o -> 'units', '[]')) u);
  secs := secs || jsonb_build_array(_pp_s('Inside K12 Stack', (select jsonb_agg(_pp_r(k ->> 'key', k ->> 'label', null, null, case when k ->> 'module' = 'core' then 'Core' else k ->> 'module' end))
                                                              from jsonb_array_elements(coalesce(o -> 'k12', '[]')) k), 'None.',
                                           'A search runs as the person who asks, and finds what that person may see. A stack''s own records are covered only where it has registered a search here; until then, ask its department.'));
  for c in select x from jsonb_array_elements(coalesce(o -> 'connectors', '[]')) x loop
    on_ := c ->> 'status' = 'on'; soon := c ->> 'kind_status' = 'coming_soon'; acts := '[]';
    if not soon then
      if on_ and c ->> 'id' is not null then
        acts := acts || jsonb_build_array(jsonb_build_object('id', 'check:' || (c ->> 'kind'), 'label', 'Check now', 'done', 'Checked.',
                                                             'service', jsonb_build_object('name', 'pir-discovery/check', 'body', jsonb_build_object('connector', c ->> 'id'))));
      end if;
      if arch then
        acts := acts || jsonb_build_array(_pp_a('set:' || (c ->> 'kind'), case when on_ then 'Change' else 'Turn on' end, 'pir_save_connector', jsonb_build_object('p_kind', c ->> 'kind', 'p_on', true),
                jsonb_build_array(_pp_f('p_mode', 'Connect to', 'select', true, coalesce(c -> 'mode', '"simulator"'), _pp_o(array['simulator', 'live'], array['The simulator (sample data)', 'The district''s own tenant'])))
                || coalesce((select jsonb_agg(_pp_f('p_config.' || (f #>> '{}'), replace(f #>> '{}', '_', ' '), 'text', false, c #> array['config', f #>> '{}']) || jsonb_build_object('blank', 'omit'))
                               from jsonb_array_elements(coalesce(c -> 'fields', '[]')) f), '[]'),
                'These are public settings: the tenant id, the application id, the region. The client secret is entered on the K12 Stack website by the System Architect and is kept encrypted. A different tenant or application is a different connection: it must be checked and proven again.',
                'Saved.', null, 'primary'));
        if on_ then
          acts := acts || jsonb_build_array(_pp_a('off:' || (c ->> 'kind'), 'Turn off', 'pir_save_connector', jsonb_build_object('p_kind', c ->> 'kind', 'p_on', false, 'p_mode', c ->> 'mode', 'p_config', coalesce(c -> 'config', '{}')),
                  '[]', null, 'Turned off.', 'Turn this connector off? Searches through it stop until it is turned on again.', 'destructive'));
          if c ->> 'mode' = 'live' and c ->> 'verified_at' is null then
            acts := acts || jsonb_build_array(_pp_a('verify:' || (c ->> 'kind'), 'Record that it was proven', 'pir_verify_connector', jsonb_build_object('p_id', c ->> 'id'),
                    jsonb_build_array(_pp_f('p_note', 'How it was proven', 'long', true, null, null, 'What was searched for, in which mailbox or site, and what a person confirmed came back.')),
                    coalesce(c ->> 'name', 'The connector') || ' must have passed a check against the tenant first.', 'Recorded.'));
          end if;
        end if;
      end if;
    end if;
    secs := secs || jsonb_build_array(_pp_s(c ->> 'name', jsonb_build_array(
        _pp_r('conn:' || (c ->> 'kind'), c ->> 'name', c ->> 'note', null,
              case when soon then 'Not built' else concat_ws('. ', case when on_ then 'On' else 'Off' end, case when on_ then c ->> 'health' end,
                                                             case when on_ then case when c ->> 'mode' = 'simulator' then 'Simulator: sample data' when c ->> 'verified_at' is not null then 'Proven against the tenant' else 'Not proven against a live tenant' end end) end,
              case when soon or not on_ then null when c ->> 'health' = 'Healthy' then 'ok' when c ->> 'health' = 'Failing' then 'bad' else 'warn' end)
        || jsonb_build_object('badge', case when (c ->> 'sample')::boolean then 'Sample data' end,
             'facts', case when soon then '[]'::jsonb else _pp_facts('What it may read', c ->> 'permissions',
                                  'Last heard from', case when on_ then coalesce(_pp_w(c -> 'health_at') || coalesce(', ' || (c ->> 'health_age') || ' days ago', '') || coalesce(': ' || (c ->> 'health_detail'), ''), 'Never checked') end,
                                  'Searches', case when on_ then (c ->> 'searches') || ' answered, ' || (c ->> 'failed') || ' failed' end,
                                  'Proven', case when c ->> 'verified_at' is not null then _pp_d(c -> 'verified_at') || ' by ' || coalesce(c ->> 'verified_by', '') || coalesce(': ' || (c ->> 'verified_note'), '') end,
                                  'Set by', case when c ->> 'set_by' is not null then (c ->> 'set_by') || ', ' || coalesce(_pp_d(c -> 'set_at'), '') end,
                                  'Policy', 'District policy lists it as "' || coalesce(c ->> 'policy_name', '') || '" in ' || coalesce(o ->> 'policy_key', '') || '.',
                                  'Client secret', case when on_ and c ->> 'mode' = 'live' then 'Entered on the K12 Stack website by the System Architect. It is kept encrypted and never shown, on the website or the phone.' end) end,
             'lines', case when soon then '[]'::jsonb else coalesce((select jsonb_agg(_pp_l(p ->> 'label', p ->> 'reads',
                                                                         case when c ->> 'id' is null then 'Off' when jsonb_array_length(coalesce(c #> array['part_reasons', p ->> 'key'], '[]')) > 0
                                                                              then (select string_agg(x #>> '{}', ' ') from jsonb_array_elements(c #> array['part_reasons', p ->> 'key']) x) else 'Open' end))
                                                         from jsonb_array_elements(coalesce(c -> 'parts', '[]')) p), '[]')
                                                || coalesce((select jsonb_agg(_pp_l('Checked ' || coalesce(_pp_w(h -> 'at'), ''), concat_ws(' · ', h ->> 'detail', 'asked by ' || (h ->> 'by')),
                                                                                    case when (h ->> 'ok')::boolean then 'Answered' else 'Failed' end || case when (h ->> 'simulated')::boolean then ', simulator' else '' end))
                                                               from jsonb_array_elements(coalesce(c -> 'checks', '[]')) h), '[]') end,
             'actions', acts))));
  end loop;
  secs := secs || jsonb_build_array(_pp_s('Places a person searches', (select jsonb_agg(
      _pp_r(s ->> 'id', s ->> 'name', s ->> 'holds', null, case when s ->> 'retired_at' is not null then 'No longer used' end)
      || jsonb_build_object('badge', case when (s ->> 'sample')::boolean then 'Sample data' end,
           'facts', _pp_facts('Kept by', s ->> 'unit_name', 'Why it is no longer used', s ->> 'retired_reason'),
           'actions', case when srcs and s ->> 'retired_at' is null then jsonb_build_array(
               _pp_a('src:' || (s ->> 'id'), 'Change', 'pir_save_source', jsonb_build_object('p_id', s ->> 'id'),
                     jsonb_build_array(_pp_f('p_fields.name', 'Place', 'text', true, s -> 'name'), _pp_f('p_fields.unit', 'Kept by (optional)', 'select', false, coalesce(s -> 'unit', 'null'), units),
                                       _pp_f('p_fields.holds', 'What is kept there', 'long', true, s -> 'holds')), null, 'Saved.'),
               _pp_a('ret:' || (s ->> 'id'), 'No longer used', 'pir_retire_source', jsonb_build_object('p_id', s ->> 'id'),
                     jsonb_build_array(_pp_f('p_reason', 'Why it is no longer searched', 'long', true)), 'It stays on the requests that already recorded a decision about it.', 'Recorded.', null, 'destructive'))
             else '[]' end))
    from jsonb_array_elements(coalesce(o -> 'sources', '[]')) s), 'None listed. Paper files, a camera system, a vendor''s portal: anything no connector reaches.',
    'Each place here is a line in every open request''s coverage report until someone records that it was searched, or why it was not.'));
  return jsonb_build_object('allowed', true, 'title', 'Connectors',
    'intro', 'The outside systems a search can reach, and the places a person searches. A connector reads; it changes nothing in the system it reaches. Two keys open a connector: the System Architect turns it on, and district policy lists it with what it may read (set by the Chief of Staff in Legal settings). Credentials are never kept in the database in the clear, and never shown.',
    'actions', case when srcs then jsonb_build_array(_pp_a('addsrc', 'Add a place', 'pir_save_source', jsonb_build_object('p_id', null),
        jsonb_build_array(_pp_f('p_fields.name', 'Place', 'text', true, null, null, 'Personnel files, HR vault'), _pp_f('p_fields.unit', 'Kept by (optional)', 'select', false, 'null', units),
                          _pp_f('p_fields.holds', 'What is kept there', 'long', true)), null, 'Saved.', null, 'primary')) else '[]' end,
    'sections', secs);
end $$;

-- ------------------------------------------------------------------------------------------------ the reader
-- One Public Information screen for the phone, after the website's menu rule for it.
create or replace function pir_app_screen(p_screen text, p_args jsonb default '{}') returns jsonb
language plpgsql security definer set search_path = public as $$
declare a jsonb := coalesce(p_args, '{}'); out_ jsonb;
begin
  if current_person_id() is null then
    return jsonb_build_object('allowed', false, 'reason', 'Sign in to see Public Information. It shows the district''s public information requests.');
  end if;
  if p_screen is null or not exists (select 1 from app_menu_screens where stack = 'public_information' and screen = p_screen and screen not in ('Settings', 'Import')) then
    return jsonb_build_object('allowed', false, 'reason', 'There is no Public Information screen by that name on the phone. Pull to refresh your Areas.');
  end if;
  if not _pp_may('public_information', p_screen) then
    return refuse('pir.view', case when p_screen = 'Department work' then 'Nothing has been asked of you or your department. The Public Information Office asks a department head when it needs a records search.'
                                   else 'This screen is for the Public Information Office and the district''s counsel. A records search the office asks of you shows under Department work.' end, 'phone ' || p_screen);
  end if;
  out_ := case p_screen
    when 'Overview' then _pp_pi_overview(a)
    when 'Requests' then _pp_pi_requests(a)
    when 'Discovery' then _pp_pi_discovery(a)
    when 'Review' then _pp_pi_review(a)
    when 'Department work' then _pp_pi_department_work(a)
    when 'Legal' then _pp_pi_legal(a)
    when 'Connectors' then _pp_pi_connectors(a) end;
  return coalesce(out_, jsonb_build_object('allowed', false, 'reason', 'This screen could not be read. Pull to try again.'))
         || jsonb_build_object('screen', p_screen, 'stack', 'public_information', 'sensitive', true);
end $$;

grant execute on function planning_app_screen(text, jsonb), pir_app_screen(text, jsonb),
                          planning_app_record_meeting(uuid, text, uuid[], text, uuid, text), pir_attach_upload(uuid, jsonb) to authenticated;
revoke execute on function planning_app_screen(text, jsonb), pir_app_screen(text, jsonb),
                           planning_app_record_meeting(uuid, text, uuid[], text, uuid, text), pir_attach_upload(uuid, jsonb) from public, anon;

-- The screens' own pieces are not called directly: only the two readers are.
do $$
declare f regprocedure;
begin
  for f in select p.oid::regprocedure from pg_proc p where p.pronamespace = 'public'::regnamespace and (p.proname like '\_pp\_%') loop
    execute format('revoke all on function %s from public, anon, authenticated', f);
  end loop;
end $$;

-- ------------------------------------------------------------------------------------------------ the phone's screens
-- In the website's menu order, shown to the same people as the website's menu (0281), and Plans, Committees, Evidence
-- and Department work also to the people whose own work is on them (_pp_may). Settings and Import (0278) stay at 900.
select _register_app_screen('planning_funding', 'Overview', 'Planning and Funding', 'Planning overview', 'chart.bar.doc.horizontal', '_app_menu_may(text,text)', 10);
select _register_app_screen('planning_funding', 'Plans', 'Planning and Funding', 'Plans', 'list.bullet.clipboard', '_pp_may(text,text)', 20);
select _register_app_screen('planning_funding', 'Funding', 'Planning and Funding', 'Funding', 'dollarsign.circle', '_app_menu_may(text,text)', 30);
select _register_app_screen('planning_funding', 'Progress', 'Planning and Funding', 'Progress', 'chart.line.uptrend.xyaxis', '_app_menu_may(text,text)', 40);
select _register_app_screen('planning_funding', 'Reviews', 'Planning and Funding', 'Reviews', 'checklist', '_app_menu_may(text,text)', 50);
select _register_app_screen('planning_funding', 'Committees', 'Planning and Funding', 'Committees', 'person.3', '_pp_may(text,text)', 60);
select _register_app_screen('planning_funding', 'What the law asks', 'Planning and Funding', 'What the law asks', 'building.columns', '_app_menu_may(text,text)', 70);
select _register_app_screen('planning_funding', 'Compliance', 'Planning and Funding', 'Grant compliance', 'checkmark.seal', '_app_menu_may(text,text)', 80);
select _register_app_screen('planning_funding', 'Grants', 'Planning and Funding', 'Grants', 'doc.text', '_app_menu_may(text,text)', 90);
select _register_app_screen('planning_funding', 'Evidence', 'Planning and Funding', 'Evidence', 'tray.full', '_pp_may(text,text)', 100);
select _register_app_screen('planning_funding', 'Requirement library', 'Planning and Funding', 'Requirement library', 'books.vertical', '_app_menu_may(text,text)', 110);
select _register_app_screen('planning_funding', 'Priorities', 'Planning and Funding', 'Priorities', 'flag', '_app_menu_may(text,text)', 120);

select _register_app_screen('public_information', 'Overview', 'Public Information', 'Public information overview', 'tray.2', '_app_menu_may(text,text)', 10);
select _register_app_screen('public_information', 'Requests', 'Public Information', 'Requests', 'envelope.open', '_app_menu_may(text,text)', 20);
select _register_app_screen('public_information', 'Discovery', 'Public Information', 'Discovery', 'magnifyingglass', '_app_menu_may(text,text)', 30);
select _register_app_screen('public_information', 'Review', 'Public Information', 'Review', 'doc.text.magnifyingglass', '_app_menu_may(text,text)', 40);
select _register_app_screen('public_information', 'Department work', 'Public Information', 'Department work', 'person.crop.rectangle.stack', '_pp_may(text,text)', 50);
select _register_app_screen('public_information', 'Legal', 'Public Information', 'Legal', 'building.columns', '_app_menu_may(text,text)', 60);
select _register_app_screen('public_information', 'Connectors', 'Public Information', 'Connectors', 'point.3.connected.trianglepath.dotted', '_app_menu_may(text,text)', 70);

select _hand_functions_to_app();
