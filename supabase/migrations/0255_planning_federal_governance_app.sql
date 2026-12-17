-- Planning, federal programs and governance on the phone (the app's native audit, Dec 16).
--
-- Each of these to-dos opened the website. Now the phone decides them on its one decision card, or opens a screen
-- of its own, through the stacks' existing functions, which check the person's role and separation of duties again:
--   planning.approve          pf_decide_plan (approve, or return with what needs to change)
--   planning.action           pf_complete_action (mark the step done, with a note)
--   planning.review           pf_save_review (save a draft, or file it), on a form read from planning_review_form
--   federal_programs.review   fp_review (accept, take it under review, or return with what is missing)
--   federal_programs.evidence fp_attach_evidence / fp_attach_upload / fp_submit, on federal_requirement_card
--   governance.owned          save_directive / save_priority (done or dropped with a note), for whoever may
-- The review functions below are the cards' checks and facts; they read only what the to-do already showed its owner.
-- Every card says who is on first. Nothing here sends a notice the website's own step does not already send.

-- ---------------------------------------------------------------- planning: approving a submitted plan
create or replace function planning_approve_review(p_args jsonb) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare pl pf_plans; gaps text[]; ngoals int; nobj int; nstrat int; nneeds int; reasons jsonb; rec jsonb;
begin
  select * into pl from pf_plans where id::text = p_args ->> 'key';
  if not found then return null; end if;
  gaps := _pf_plan_gaps(pl.id);
  select count(*) into nneeds from pf_needs where plan = pl.id;
  select count(*) into ngoals from pf_goals where plan = pl.id;
  select count(*) into nobj from pf_objectives o join pf_goals g on g.id = o.goal where g.plan = pl.id;
  select count(*) into nstrat from pf_strategies s join pf_objectives o on o.id = s.objective join pf_goals g on g.id = o.goal where g.plan = pl.id;
  reasons := jsonb_build_array(
    case when cardinality(gaps) = 0
         then jsonb_build_object('name', 'Complete', 'ok', true, 'text', format('%s finding(s), %s goal(s), %s objective(s) and %s strategy(ies), each measurable.', nneeds, ngoals, nobj, nstrat))
         else jsonb_build_object('name', 'Complete', 'ok', false, 'text', 'Still missing: ' || array_to_string(gaps, '; ') || '.',
                                 'fix', 'Return it and say what to add.') end,
    jsonb_build_object('name', 'Submitted by', 'ok', true,
                       'text', format('%s submitted it, so you are not approving your own plan.', coalesce(_pf_person(pl.submitted_by), 'Someone else'))),
    jsonb_build_object('name', 'Version', 'ok', null,
                       'text', format('Version %s for %s. Once approved, its content is sealed and does not change.', pl.version, pl.school_year)));
  rec := _review_rec(reasons, 'Approve', 'Read it, then decide', 'Return it');
  return jsonb_build_object(
    'facts', jsonb_build_array(jsonb_build_array('Plan', pl.title), jsonb_build_array('For', _pf_unit_name(pl.unit)),
                               jsonb_build_array('School year', pl.school_year), jsonb_build_array('Goals', ngoals::text),
                               jsonb_build_array('Objectives', nobj::text), jsonb_build_array('Strategies', nstrat::text)),
    'rec', rec || jsonb_build_object('recommend', case when cardinality(gaps) > 0 then 'decline' else 'approve' end),
    'next', jsonb_build_object('who', 'You', 'mine', true,
              'text', 'Approve it, or return it with what needs to change. Whoever submitted it is told either way.'));
end $$;

-- ---------------------------------------------------------------- planning: an action step assigned to me
create or replace function planning_action_review(p_args jsonb) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare x pf_actions; s pf_strategies; pl pf_plans; reasons jsonb; rec jsonb;
begin
  select * into x from pf_actions where id::text = p_args ->> 'key';
  if not found then return null; end if;
  select * into s from pf_strategies where id = x.strategy;
  select * into pl from pf_plans where id = _pf_plan_of('strategy', x.strategy);
  reasons := jsonb_build_array(
    case when x.due_on is null then jsonb_build_object('name', 'Due', 'ok', null, 'text', 'No due date is set.')
         when x.due_on < _pf_today() then jsonb_build_object('name', 'Due', 'ok', false,
                'text', format('It was due %s.', to_char(x.due_on, 'FMMon FMDD')), 'fix', 'Mark it done if it is, with a note on how it went.')
         else jsonb_build_object('name', 'Due', 'ok', true, 'text', format('Due %s.', to_char(x.due_on, 'FMMon FMDD'))) end,
    jsonb_build_object('name', 'Strategy', 'ok', null, 'text', coalesce(s.description, 'No strategy text.')));
  rec := _review_rec(reasons, 'Mark it done', 'Mark it done when it is', 'Mark it done when it is');
  return jsonb_build_object(
    'facts', jsonb_build_array(jsonb_build_array('Step', x.title), jsonb_build_array('Plan', coalesce(pl.title, '?')),
                               jsonb_build_array('Strategy status', coalesce(s.status, '?'))),
    'rec', rec || jsonb_build_object('recommend', 'approve'),
    'next', jsonb_build_object('who', 'You', 'mine', true, 'text', 'Mark it done when it is. The plan''s strategy shows it under way.'));
end $$;

-- ---------------------------------------------------------------- federal programs: reviewing submitted documentation
create or replace function federal_review_review(p_args jsonb) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare r fp_requirements; g fp_grants; nfiles int; reasons jsonb; rec jsonb; files jsonb;
begin
  select * into r from fp_requirements where id::text = p_args ->> 'key';
  if not found then return null; end if;
  select * into g from fp_grants where id = r.grant_id;
  select count(*), coalesce(jsonb_agg(jsonb_build_object('title', e.title, 'dated_on', e.dated_on, 'path', d.storage_path, 'note', e.note) order by e.added_at), '[]')
    into nfiles, files from fp_evidence e join documents d on d.id = e.document where e.requirement = r.id;
  reasons := jsonb_build_array(
    case when nfiles = 0 then jsonb_build_object('name', 'Files', 'ok', false, 'text', 'Nothing is filed against it.', 'fix', 'Return it and say what to file.')
         else jsonb_build_object('name', 'Files', 'ok', null, 'text', format('%s file(s) filed. Open each before you accept it.', nfiles)) end,
    jsonb_build_object('name', 'What it asks', 'ok', null, 'text', coalesce(r.asks, r.name)),
    jsonb_build_object('name', 'Submitted by', 'ok', true,
                       'text', format('%s submitted it, so you are not reviewing your own.', coalesce(_pf_person(r.submitted_by), 'Someone else'))));
  rec := _review_rec(reasons, 'Accept', 'Open the files, then decide', 'Return it');
  return jsonb_build_object(
    'facts', jsonb_build_array(jsonb_build_array('Requirement', r.name), jsonb_build_array('Grant', coalesce(g.name, '?')),
                               jsonb_build_array('For', _pf_unit_name(r.unit)), jsonb_build_array('Status', r.status),
                               jsonb_build_array('Due', coalesce(to_char(r.due_on, 'FMMon FMDD, YYYY'), 'No date'))),
    'files', files,
    'rec', rec || jsonb_build_object('recommend', case when nfiles = 0 then 'decline' else 'hold' end),
    'next', jsonb_build_object('who', 'You', 'mine', true,
              'text', 'Open the files. Accept it, or return it with what is missing. Whoever submitted it is told.'));
end $$;

-- ---------------------------------------------------------------- governance: a board directive or priority I own
create or replace function governance_owned_review(p_args jsonb) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare k text := p_args ->> 'key'; d board_directives; g governance_priorities; mtg date; reasons jsonb; rec jsonb; may boolean;
begin
  if k like 'directive:%' then
    select * into d from board_directives where id::text = substr(k, 11);
    if not found then return null; end if;
    mtg := (select meeting_date from board_meetings where id = d.meeting);
    may := _gov_can('governance.item.prepare');
    reasons := jsonb_build_array(
      case when d.due_on is null then jsonb_build_object('name', 'Due', 'ok', null, 'text', 'No due date is set.')
           when d.due_on < current_date then jsonb_build_object('name', 'Due', 'ok', false, 'text', format('It was due %s.', to_char(d.due_on, 'FMMon FMDD')))
           else jsonb_build_object('name', 'Due', 'ok', true, 'text', format('Due %s.', to_char(d.due_on, 'FMMon FMDD'))) end,
      case when d.report_meeting is null then jsonb_build_object('name', 'Report back', 'ok', null, 'text', 'No meeting is set to report back at.')
           else jsonb_build_object('name', 'Report back', 'ok', null,
                  'text', format('Report back at the %s meeting.', to_char((select meeting_date from board_meetings where id = d.report_meeting), 'FMMonth FMDD'))) end,
      case when may then jsonb_build_object('name', 'Who closes it', 'ok', true, 'text', 'You may close it, with a note on how it was completed.')
           else jsonb_build_object('name', 'Who closes it', 'ok', null, 'text', 'Board Services closes it once you have reported back.') end);
    rec := _review_rec(reasons, 'Report back, then close it', 'Report back, then close it', 'Report back now, or ask for a new date');
    return jsonb_build_object(
      'facts', jsonb_build_array(jsonb_build_array('Directive', left(d.description, 160)), jsonb_build_array('Status', d.status),
                                 jsonb_build_array('From', 'The ' || to_char(mtg, 'FMMonth FMDD') || ' meeting')),
      'rec', rec || jsonb_build_object('recommend', 'hold'),
      'next', jsonb_build_object('who', 'You', 'mine', true,
                'text', case when d.status = 'Open' then 'Start it, then report back to the Board.' else 'Report back to the Board, then close it.' end));
  elsif k like 'priority:%' then
    select * into g from governance_priorities where id::text = substr(k, 10);
    if not found then return null; end if;
    may := _gov_can('governance.workspace.manage');
    reasons := jsonb_build_array(
      case when g.due_on is null then jsonb_build_object('name', 'Due', 'ok', null, 'text', 'No due date is set.')
           when g.due_on < current_date then jsonb_build_object('name', 'Due', 'ok', false, 'text', format('It was due %s.', to_char(g.due_on, 'FMMon FMDD')))
           else jsonb_build_object('name', 'Due', 'ok', true, 'text', format('Due %s.', to_char(g.due_on, 'FMMon FMDD'))) end,
      case when may then jsonb_build_object('name', 'Who closes it', 'ok', true, 'text', 'You may mark it done or dropped, with a note.')
           else jsonb_build_object('name', 'Who closes it', 'ok', null, 'text', 'Board Services marks it done once it is.') end);
    rec := _review_rec(reasons, 'Keep it going', 'Keep it going', 'Mark it done, or give it a new date');
    return jsonb_build_object(
      'facts', jsonb_build_array(jsonb_build_array(g.kind, g.title), jsonb_build_array('Department', coalesce(g.department, 'None')),
                                 jsonb_build_array('Status', g.status)),
      'rec', rec || jsonb_build_object('recommend', 'hold'),
      'next', jsonb_build_object('who', 'You', 'mine', true, 'text', 'It stays on your list while it is active.'));
  end if;
  return null;
end $$;

revoke all on function planning_approve_review(jsonb), planning_action_review(jsonb), federal_review_review(jsonb), governance_owned_review(jsonb)
  from public, anon, authenticated;
select _register_provider('review', 'planning.approve', 'planning', 'planning_approve_review(jsonb)', 'Deciding a submitted improvement plan');
select _register_provider('review', 'planning.action', 'planning', 'planning_action_review(jsonb)', 'Marking an action step done');
select _register_provider('review', 'federal_programs.review', 'federal_programs', 'federal_review_review(jsonb)', 'Reviewing compliance documentation');
select _register_provider('review', 'governance.owned', 'governance', 'governance_owned_review(jsonb)', 'Closing a board directive or priority');

-- ---------------------------------------------------------------- planning: an objective review, on the phone
-- The form for one objective in one review window: what it measures, where it stands, and the draft so far.
-- pf_save_review saves or files it and checks again who may.
create or replace function planning_review_form(p_objective uuid, p_window uuid) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare o pf_objectives; pl pf_plans; w pf_review_windows; r pf_reviews; m record; may boolean;
begin
  if coalesce(current_level(), -1) not between 1 and 5 then
    return jsonb_build_object('allowed', false, 'reason', 'Sign in with your own staff account.');
  end if;
  select * into o from pf_objectives where id = p_objective;
  select * into w from pf_review_windows where id = p_window;
  if o.id is null or w.id is null then return jsonb_build_object('allowed', false, 'reason', 'No review like that is open to you.'); end if;
  select * into pl from pf_plans where id = _pf_plan_of('objective', p_objective);
  may := o.owner = current_person_id() or pl.owner = current_person_id() or _pf_leads(pl.unit) or _pf_can('planning.plan.manage');
  if not may or pl.status <> 'Approved' or w.school_year <> pl.school_year then
    return jsonb_build_object('allowed', false, 'reason', 'No review like that is open to you.');
  end if;
  select * into r from pf_reviews where objective = o.id and review_window = w.id;
  select value, on_date into m from pf_measurements where objective = o.id order by on_date desc, created_at desc limit 1;
  return jsonb_build_object('allowed', true, 'objective', o.id, 'window', w.id,
    'statement', o.statement, 'plan_title', pl.title, 'unit_name', _pf_unit_name(pl.unit),
    'window_name', w.name, 'kind', w.kind, 'due_on', w.due_on, 'opens_on', w.opens_on,
    'baseline', o.baseline, 'target', o.target, 'unit', o.unit,
    'expected', _pf_expected(o.baseline, o.target, o.starts_on, o.due_on, least(w.due_on, _pf_today())),
    'actual', m.value, 'actual_on', m.on_date,
    'status', coalesce(r.status, 'Not started'),
    'fields', jsonb_build_object('implementation', r.implementation, 'evidence', r.evidence, 'obstacles', r.obstacles,
                                 'corrective', r.corrective, 'changes', r.changes, 'next_review_on', r.next_review_on),
    'implementations', jsonb_build_array('Not started', 'Under way', 'Done', 'Stopped'),
    'may_write', w.opens_on <= _pf_today() and coalesce(r.status, '') <> 'Filed',
    'next', case when r.status = 'Filed'
                 then jsonb_build_object('who', 'Planning and Accountability', 'mine', false, 'text', 'Filed. It is part of the plan''s record now.')
                 else jsonb_build_object('who', 'You', 'mine', true,
                        'text', format('Say where implementation stands and name the evidence, then file it by %s.', to_char(w.due_on, 'FMMon FMDD'))) end);
end $$;
grant execute on function planning_review_form(uuid, uuid) to authenticated;
revoke execute on function planning_review_form(uuid, uuid) from public, anon;

-- ---------------------------------------------------------------- federal programs: filing documentation
-- The requirement as fp_requirement shows it, with who is on first and what this person may do on the phone.
create or replace function federal_requirement_card(p_id uuid) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare c jsonb; r fp_requirements; works boolean; nfiles int;
begin
  if coalesce(current_level(), -1) not between 1 and 5 then
    return jsonb_build_object('allowed', false, 'reason', 'Sign in with your own staff account.');
  end if;
  c := fp_requirement(p_id);
  if c is null then return jsonb_build_object('allowed', false, 'reason', 'No requirement like that is open to you.'); end if;
  select * into r from fp_requirements where id = p_id;
  works := _fp_works(r) and _fp_can('federal.contribute');
  select count(*) into nfiles from fp_evidence where requirement = p_id;
  return c || jsonb_build_object(
    'may_attach', works and r.status in ('Assigned', 'In progress', 'Returned'),
    'may_submit', works and r.status in ('Assigned', 'In progress', 'Returned') and nfiles > 0,
    'return_note', case when r.status = 'Returned' then (select note from fp_history where requirement = p_id and became = 'Returned' order by at desc, id desc limit 1) end,
    'next', case
      when r.status in ('Assigned', 'In progress') and nfiles = 0 then jsonb_build_object('who', coalesce(_pf_person(r.responsible), 'The campus'), 'mine', works,
             'text', 'File the documentation it asks for, then submit it for review.')
      when r.status in ('Assigned', 'In progress') then jsonb_build_object('who', coalesce(_pf_person(r.responsible), 'The campus'), 'mine', works,
             'text', 'Submit it for review, or add another file first.')
      when r.status = 'Returned' then jsonb_build_object('who', coalesce(_pf_person(r.responsible), 'The campus'), 'mine', works,
             'text', 'Correct what the reviewer asked for, then submit it again.')
      when r.status in ('Submitted', 'Resubmitted', 'Under review') then jsonb_build_object('who', 'Federal Programs', 'mine', false,
             'text', 'With the reviewer. You are told when it is accepted or returned.')
      else jsonb_build_object('who', 'Nobody', 'mine', false, 'text', format('It is %s. Nothing more is filed against it.', lower(r.status))) end);
end $$;
grant execute on function federal_requirement_card(uuid) to authenticated;
revoke execute on function federal_requirement_card(uuid) from public, anon;

-- A file sent from the phone, filed as documentation against the requirement. The file is checked first, so nothing
-- is filed that never arrived; fp_attach_evidence checks again that this person may.
create or replace function fp_attach_upload(p_requirement uuid, p_doc jsonb, p_title text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare r fp_requirements; d jsonb; title text;
begin
  select * into r from fp_requirements where id = p_requirement;
  if not found or not _fp_works(r) or not _fp_can('federal.contribute') then
    return jsonb_build_object('allowed', false, 'reason', 'You can file documentation only for a requirement assigned to you, or for the campus you lead.');
  end if;
  if r.status not in ('Assigned', 'In progress', 'Returned') then
    return jsonb_build_object('allowed', false, 'reason', 'This requirement is ' || lower(r.status) || '. Nothing more is filed against it now.');
  end if;
  if p_doc is null then return jsonb_build_object('allowed', false, 'reason', 'Choose a file to send.'); end if;
  title := coalesce(nullif(trim(p_title), ''), r.name);
  d := _uploaded_doc(p_doc, title, 'federal_evidence', jsonb_build_array(jsonb_build_object('kind', 'federal_requirement', 'id', p_requirement)));
  if d is null or not coalesce((d ->> 'allowed')::boolean, false) then
    return coalesce(d, jsonb_build_object('allowed', false, 'reason', 'The file did not finish uploading. Try again.'));
  end if;
  return fp_attach_evidence(p_requirement, (d ->> 'id')::uuid, title);
end $$;
grant execute on function fp_attach_upload(uuid, jsonb, text) to authenticated;
revoke execute on function fp_attach_upload(uuid, jsonb, text) from public, anon;

select _hand_functions_to_app();
